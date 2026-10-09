package com.natively.android

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.view.ViewTreeObserver
import androidx.fragment.app.Fragment

/** Native presentation container; route children retain their registry identity
 * and Dart-computed frames. The owning adapter binds this before installation.
 */
internal class NativelyRouteFragment : Fragment() {
    var onPresentationChanged: (() -> Unit)? = null
    val observedPresentation: NativelyNavigationPresentation?
        get() = if (container != null && host.registry[presentation.root]?.parent === container) presentation else null
    private lateinit var host: NativelyAndroidHost
    private lateinit var transaction: NativelyNavigationTransaction
    private val identity get() = transaction.identity
    private lateinit var presentation: NativelyNavigationPresentation
    private var container: NativelyViewGroup? = null
    private var measured: NativelyEnvironmentSnapshot? = null
    private var generation = 0L
    private var readyGeneration = 0L
    private var released = false
    private var beginRequested = false
    private var stagedInitialPage = false
    private var stagedReconciliation = false
    private var observer: ViewTreeObserver? = null
    private var sessionClosed = false
    private val beforeDraw = ViewTreeObserver.OnPreDrawListener {
        if (sessionClosed) return@OnPreDrawListener true
        publishMetrics()
        // This listener gates preparation only. A retained or hidden page may
        // request layout during another Fragment's transition; it must not veto
        // drawing for the entire window after its own preparation has finished.
        if (released) return@OnPreDrawListener true
        // Metrics dispatch has unwound. Consume ordinary scheduled framework
        // work through the existing idle frame hook, never through a route-only
        // traversal or a nested mutation flush.
        if (!released) host.eventDispatcher?.invoke(0L, "__natively_runtime_frame__", null)
        if (container?.isLayoutRequested == false && readyGeneration == generation && generation > 0) {
            transaction.contentLaidOut(presentation.presentation, generation)
        }
        // Staged route preparation must never veto the shared window or start
        // a visible navigation transition. Publication drawability has its own
        // candidate-scoped observer in the host.
        if (host.isStagedPublicationNode(identity.navigator)) return@OnPreDrawListener true
        transaction.begin(identity)?.let {
            host.eventDispatcher?.invoke(identity.navigator, "navigation", it)
        }
        releaseWhenLaidOut()
        // A staged initial page was already proven drawable before PUBLISH.
        // Its publication compartment, rather than this window-wide listener,
        // owned visibility until the handoff. Do not freeze later traversals
        // while its ordinary navigation settlement catches up.
        stagedInitialPage || stagedReconciliation || (released && container?.isLayoutRequested == false)
    }

    fun bind(host: NativelyAndroidHost, transaction: NativelyNavigationTransaction,
             presentation: NativelyNavigationPresentation, stagedInitialPage: Boolean = false,
             stagedReconciliation: Boolean = false) {
        check(!this::host.isInitialized && !isAdded)
        this.host = host
        check(presentation in transaction.desired)
        this.transaction = transaction
        this.presentation = presentation
        this.stagedInitialPage = stagedInitialPage
        this.stagedReconciliation = stagedReconciliation
    }

    override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View {
        // FragmentManager may restore a route before the new Dart session exists.
        // A restored instance has no binding and must remain an inert placeholder.
        if (!this::host.isInitialized) {
            sessionClosed = true
            return NativelyViewGroup(inflater.context).also { container = it }
        }
        // The first page has no entry animation. Its publication compartment
        // already hides it until the coherent handoff; postponement would leave
        // the prepared Fragment transparent when the compartment is removed.
        if (!stagedInitialPage && !stagedReconciliation) postponeEnterTransition()
        return NativelyViewGroup(inflater.context).also { viewport ->
            container = viewport
            if (stagedReconciliation) {
                viewport.alpha = 0f
                setCoveredByPresentation(true)
            }
            // The modal fills the presentation bounds and consumes touches
            // outside its content instead of passing them to the presenter.
            if (presentation.kind == 1) viewport.isClickable = true
            // Native presentation geometry fills the Navigator's measured bounds;
            // registry content inside this viewport retains Dart-owned frames.
            if (parent is NativelyViewGroup) {
                viewport.layoutParams = NativelyViewGroup.LayoutParams().apply {
                    fillsPresentationBounds = true
                }
            }
        }
    }

    fun setCoveredByPresentation(covered: Boolean) {
        val viewport = container ?: return
        viewport.setInputBlocked(covered)
        viewport.descendantFocusability = if (covered) ViewGroup.FOCUS_BLOCK_DESCENDANTS
            else ViewGroup.FOCUS_BEFORE_DESCENDANTS
        viewport.importantForAccessibility = if (covered) View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            else View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
    }

    fun publishReconciliation(covered: Boolean) {
        check(stagedReconciliation)
        stagedReconciliation = false
        container?.alpha = 1f
        setCoveredByPresentation(covered)
    }

    override fun onViewCreated(view: View, state: Bundle?) {
        observer = view.viewTreeObserver.also { it.addOnPreDrawListener(beforeDraw) }
    }

    override fun onResume() {
        super.onResume()
        onPresentationChanged?.invoke()
    }

    private fun publishMetrics() {
        if (sessionClosed) return
        val viewport = container ?: return
        if (viewport.width <= 0 || viewport.height <= 0) return
        val next = host.sampleEnvironment(viewport)
        if (next == measured) return
        measured = next
        generation++
        readyGeneration = 0
        if (transaction.phase == 0) transaction.measured(presentation.presentation, generation)
        host.eventDispatcher?.invoke(identity.navigator, "navigation",
            NativelyNavigationEvents.metrics(identity, presentation.presentation, generation, next))
    }

    /** Reads handshake state without publishing metrics or attaching content. */
    fun acceptsContentReady(id: NativelyNavigationIdentity, metricsGeneration: Long): Boolean {
        if (sessionClosed) return false
        if (id != identity || transaction.phase != 0 || metricsGeneration != generation || measured == null || released) return false
        val viewport = container ?: return false
        return viewport.width > 0 && viewport.height > 0 && host.sampleEnvironment(viewport) == measured
    }

    /** Called only after the ordinary mutation batch has materialized the root. */
    fun contentReady(id: NativelyNavigationIdentity, metricsGeneration: Long): Boolean {
        if (sessionClosed || id != identity || transaction.phase != 0) return false
        // Recheck geometry even when a layout occurred after the metrics callback.
        publishMetrics()
        if (!acceptsContentReady(id, metricsGeneration)) return false
        val viewport = container ?: return false
        val content = host.registry[presentation.root] ?: return false
        if (content.parent != null && content.parent !== viewport) return false
        if (content.parent == null) viewport.addView(content)
        if (!transaction.contentReady(id, presentation.presentation, generation)) return false
        readyGeneration = generation
        return true
    }

    internal fun isStagedDrawable(contentRoot: Long, metricsGeneration: Long): Boolean {
        val viewport = container ?: return false
        val content = host.registry[contentRoot] ?: return false
        return !sessionClosed && host.isStagedPublicationNode(identity.navigator) &&
            presentation.root == contentRoot && generation == metricsGeneration &&
            readyGeneration == metricsGeneration && metricsGeneration > 0 &&
            measured != null && host.sampleEnvironment(viewport) == measured &&
            viewport.isAttachedToWindow && viewport.width > 0 && viewport.height > 0 &&
            viewport.visibility == View.VISIBLE && viewport.alpha == 1f &&
            !viewport.isLayoutRequested && content.parent === viewport &&
            content.isAttachedToWindow && content.width > 0 && content.height > 0 &&
            !content.isLayoutRequested && !content.hasFocus()
    }

    fun canBegin(id: NativelyNavigationIdentity): Boolean {
        if (sessionClosed) return false
        if (id != identity || beginRequested) return false
        publishMetrics()
        return acceptsBegin(id)
    }

    fun acceptsBegin(id: NativelyNavigationIdentity, contentReadyInBatch: Boolean = false): Boolean =
        !sessionClosed && !beginRequested && acceptsContentReady(id, generation) &&
            generation > 0 && (contentReadyInBatch || readyGeneration == generation)

    fun begin(id: NativelyNavigationIdentity): Boolean {
        if (!canBegin(id)) return false
        beginRequested = true
        container?.invalidate()
        return true
    }

    private fun releaseWhenLaidOut() {
        val viewport = container ?: return
        if (!beginRequested || transaction.phase == 0 || released || viewport.isLayoutRequested ||
            readyGeneration != generation) return
        released = true
        startPostponedEnterTransition()
        onPresentationChanged?.invoke()
    }

    fun closeSession() {
        sessionClosed = true
        onPresentationChanged = null
        removeDrawObserver()
    }

    private fun removeDrawObserver() {
        container?.viewTreeObserver?.takeIf { it.isAlive }?.removeOnPreDrawListener(beforeDraw)
        observer?.takeIf { it.isAlive }?.removeOnPreDrawListener(beforeDraw)
        observer = null
    }

    override fun onDestroyView() {
        removeDrawObserver()
        // Registry disposal belongs to acknowledgement/release, not Fragment view
        // destruction. Detach only; never dispose native editing state here.
        container?.removeAllViews()
        container = null
        measured = null
        readyGeneration = 0
        released = false
        beginRequested = false
        super.onDestroyView()
        onPresentationChanged?.invoke()
    }
}

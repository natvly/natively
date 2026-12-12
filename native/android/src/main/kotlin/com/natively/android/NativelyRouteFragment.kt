package com.natively.android

import android.animation.Animator
import android.animation.AnimatorInflater
import android.animation.ValueAnimator
import android.content.res.Configuration
import android.os.Bundle
import android.view.ContextThemeWrapper
import android.graphics.Point
import android.graphics.Rect
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.view.ViewTreeObserver
import androidx.fragment.R as FragmentResources
import androidx.fragment.app.Fragment
import androidx.fragment.app.FragmentTransaction

/** Native presentation container; route children retain their registry identity
 * and Dart-computed frames. The owning adapter binds this before installation.
 */
internal class NativelyRouteFragment : Fragment() {
    var onPresentationChanged: (() -> Unit)? = null
    var prepareSheetGeometry: (() -> Boolean)? = null
    var synchronizeSheetSurface: (() -> Unit)? = null
    val reportedSheetExtent: Int?
        get() = (host.registry[presentation.root]?.layoutParams as? NativelyViewGroup.LayoutParams)
            ?.height?.takeIf { it > 0 }
    val reportedExtentFillsOffer: Boolean
        get() = reportedSheetExtent?.let { it == measuredOffer?.second } == true
    val observedPresentation: NativelyNavigationPresentation?
        get() = if (container != null && host.registry[presentation.root]?.parent === container) presentation else null

    val solidSheetSurface: Int?
        get() {
            val viewport = container ?: return null
            val root = host.registry[presentation.root] as? ViewGroup ?: return null
            if (root.parent !== viewport || root.childCount != 1 || root.width == 0 || root.height == 0) return null
            val outer = root.getChildAt(0)
            if (outer.visibility != View.VISIBLE || outer.alpha != 1f || !outer.matrix.isIdentity ||
                outer.left != 0 || outer.top != 0 || outer.right != root.width || outer.bottom != root.height) {
                return null
            }
            return (outer.background as? NativelyBoxDecorationDrawable)?.opaqueSolidFill
        }

    private lateinit var host: NativelyAndroidHost
    private lateinit var transaction: NativelyNavigationTransaction
    private val identity get() = transaction.identity
    private lateinit var presentation: NativelyNavigationPresentation
    private var container: NativelyViewGroup? = null
    private var night = Configuration.UI_MODE_NIGHT_UNDEFINED
    private var measured: NativelyEnvironmentSnapshot? = null
    private var measuredViewport: Rect? = null
    private var measuredOffer: Pair<Int, Int>? = null
    private var generation = 0L
    private var readyGeneration = 0L
    private var released = false
    internal val hasReleasedEntrance: Boolean get() = released
    private var beginRequested = false
    private var stagedInitialPage = false
    private var stagedReconciliation = false
    private var observer: ViewTreeObserver? = null
    private var sessionClosed = false

    fun hasPreparationGeneration(expected: Long): Boolean =
        generation == expected && measured != null && !released

    private val beforeDraw = ViewTreeObserver.OnPreDrawListener {
        if (sessionClosed) return@OnPreDrawListener true
        if (prepareSheetGeometry?.invoke() == false) {
            return@OnPreDrawListener released || stagedReconciliation
        }
        val metricsChanged = publishMetrics()
        // Metrics dispatch has unwound. Service changed settled-route metrics
        // through the same pending-work hook used during preparation.
        if (metricsChanged || !released) {
            host.eventDispatcher?.invoke(0L, "__natively_runtime_frame__", null)
        }
        synchronizeSheetSurface?.invoke()
        // This listener gates preparation only. A retained or hidden page may
        // request layout during another Fragment's transition; it must not veto
        // drawing for the entire window after its own preparation has finished.
        if (released) return@OnPreDrawListener true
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
            val stops = presentation.sheetOptions?.stops?.takeIf { it.isNotEmpty() }
            val offersContent = stops?.firstOrNull()?.kind == 0
            viewport.measuresSheetContent = presentation.kind == 2 && (stops == null || offersContent)
            viewport.fillsSheetViewport = offersContent && stops!!.size > 1
            viewport.measuresFloatingDialogContent = presentation.sheetOptions?.floatingDialogDismissible != null
            container = viewport
            night = viewport.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
            val background = viewport.context.obtainStyledAttributes(
                intArrayOf(android.R.attr.colorBackground)
            )
            try {
                // A sheet's Material surface belongs to its presentation parent.
                viewport.background = if (presentation.kind == 2) null else background.getDrawable(0)
            } finally {
                background.recycle()
            }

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

    /**
     * The Activity handles uiMode itself, so its theme is not re-applied on a
     * live night-mode change. Re-resolve the platform route background from the
     * same theme style under the new configuration; Dart-painted colours above
     * the viewport are unaffected.
     */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val viewport = container ?: return
        if (this::presentation.isInitialized && presentation.kind == 2) return
        val current = newConfig.uiMode and Configuration.UI_MODE_NIGHT_MASK
        if (current == night) return
        night = current
        val activity = activity ?: return
        // An Activity without its own theme inherits the application theme.
        val style = activity.packageManager.getActivityInfo(activity.componentName, 0).themeResource
            .takeIf { it != 0 } ?: activity.applicationInfo.theme
        val themed = ContextThemeWrapper(activity.createConfigurationContext(newConfig), style)
        val background = themed.obtainStyledAttributes(intArrayOf(android.R.attr.colorBackground))
        try {
            viewport.background = background.getDrawable(0)
        } finally {
            background.recycle()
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
        // BEGIN already required layout for every incoming generation. These
        // fragments never postponed entry. A covered page can remain GONE with
        // layout requested, so it cannot wait for another traversal to release.
        released = true
        stagedReconciliation = false
        container?.alpha = 1f
        setCoveredByPresentation(covered)
    }

    override fun onCreateAnimator(transit: Int, enter: Boolean, nextAnim: Int): Animator? {
        if (nextAnim != 0) return super.onCreateAnimator(transit, enter, nextAnim)

        // Fragment 1.9.1 owns hide/show and the foreground effect. Keep the real
        // predecessor stationary for that effect, including its predictive inverse.
        val foreground = when {
            !enter && transit == FragmentTransaction.TRANSIT_FRAGMENT_OPEN ->
                FragmentResources.animator.fragment_open_enter
            enter && transit == FragmentTransaction.TRANSIT_FRAGMENT_CLOSE ->
                FragmentResources.animator.fragment_close_exit
            else -> return super.onCreateAnimator(transit, enter, nextAnim)
        }
        return ValueAnimator.ofFloat(0f, 1f).apply {
            duration = AnimatorInflater.loadAnimator(requireContext(), foreground).totalDuration
        }
    }

    override fun onViewCreated(view: View, state: Bundle?) {
        observer = view.viewTreeObserver.also { it.addOnPreDrawListener(beforeDraw) }
    }

    override fun onResume() {
        super.onResume()
        onPresentationChanged?.invoke()
    }

    private fun contentViewport(viewport: View): Rect? {
        if (viewport.width <= 0 || viewport.height <= 0) return null
        val visible = Rect()
        val origin = Point()
        // Android supplies ancestor clipping in root-view coordinates. Intersect
        // the containing window separately, then retain the raw route-local origin.
        if (!viewport.getGlobalVisibleRect(visible, origin)) return null
        if (!visible.intersect(0, 0, viewport.rootView.width, viewport.rootView.height)) return null
        visible.offset(-origin.x, -origin.y)
        if (!visible.intersect(0, 0, viewport.width, viewport.height)) return null
        return visible
    }

    private fun publishMetrics(): Boolean {
        if (sessionClosed) return false
        val viewport = container ?: return false
        val visible = contentViewport(viewport) ?: return false
        val next = host.sampleEnvironment(viewport, visible)
        val offer = viewport.sheetMeasureOffer
        if (next == measured && visible == measuredViewport && offer == measuredOffer) return false
        measured = next
        measuredOffer = offer
        measuredViewport = visible
        viewport.presentationContentOrigin = if (offer == null) Point(visible.left, visible.top) else Point()
        generation++
        readyGeneration = 0
        if (transaction.phase == 0) transaction.measured(presentation.presentation, generation)
        host.eventDispatcher?.invoke(identity.navigator, "navigation",
            NativelyNavigationEvents.metrics(identity, presentation.presentation, generation, next,
                offer?.let { it.first / next.devicePixelRatio to it.second / next.devicePixelRatio }))
        return true
    }

    /** Reads handshake state without publishing metrics or attaching content. */
    fun acceptsContentReady(id: NativelyNavigationIdentity, metricsGeneration: Long): Boolean {
        if (sessionClosed) return false
        if (id != identity || transaction.phase != 0 || metricsGeneration != generation || measured == null || released) return false
        val viewport = container ?: return false
        val visible = contentViewport(viewport) ?: return false
        return visible == measuredViewport && viewport.sheetMeasureOffer == measuredOffer &&
            host.sampleEnvironment(viewport, visible) == measured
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
            measured != null && contentViewport(viewport)?.let {
                it == measuredViewport && host.sampleEnvironment(viewport, it) == measured
            } == true &&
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
        host.refreshPrimaryNavigationOwner()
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
        measuredViewport = null
        readyGeneration = 0
        released = false
        beginRequested = false
        super.onDestroyView()
        onPresentationChanged?.invoke()
    }
}

package com.natively.android

import com.google.android.material.button.MaterialButton
import android.animation.ValueAnimator
import android.app.UiModeManager
import android.content.BroadcastReceiver
import android.content.ComponentCallbacks
import android.content.Intent
import android.content.IntentFilter
import android.content.Context
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.database.ContentObserver
import android.os.PowerManager
import android.provider.Settings
import android.view.ContextThemeWrapper
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Path
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.Layout
import android.text.Editable
import android.text.InputType
import android.text.SpannableString
import android.text.Spanned
import android.text.TextWatcher
import android.text.method.KeyListener
import android.text.method.PasswordTransformationMethod
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.util.Base64
import android.util.Log
import android.util.TypedValue
import android.view.Choreographer
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.MenuItem
import androidx.appcompat.widget.Toolbar
import androidx.core.view.MenuItemCompat
import androidx.core.view.ViewCompat
import com.google.android.material.color.MaterialColors
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.view.ViewTreeObserver
import android.view.autofill.AutofillManager
import android.view.autofill.AutofillValue
import android.widget.Button
import android.widget.EditText
import android.view.WindowInsets
import android.widget.TextView
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.ArrayDeque
import java.util.IdentityHashMap
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import org.json.JSONArray
import kotlin.math.ceil

/**
 * Android Native Host managing the platform view registry, two-phase mutation
 * commits, Dart layout application, and native-to-Dart event dispatching.
 *
 * Invariants:
 * - Threading: All View mutations and event dispatches execute on the Android UI thread.
 * - Two-phase commit: Phase A pre-validates complete batch against shadow state.
 *   If any check fails, zero changes are made to live views.
 * - Dart-owned layout: Structural geometry comes strictly from Dart layout calculations,
 *   converted to device pixels via [NativelyDensity]. Android layout systems (LinearLayout,
 *   ConstraintLayout) never determine Natively structural geometry.
 * - Identity preservation: Retained controls preserve their underlying View instances
 *   across compatible property updates.
 * - Clean event teardown: Events must be unregistered before deleting an owning node.
 */
class NativelyAndroidHost(
    val contextProvider: () -> Context?,
    private val mainThreadChecker: () -> Boolean = {
        Looper.myLooper() != null && Looper.myLooper() == Looper.getMainLooper()
    }
) {
    var lastAutofillContextAction: String? = null
        private set
    val context: Context? get() = contextProvider()
    var navigationEpoch: Long = allocateEpoch()
        private set
    companion object {
        private var lastEpoch = 0L
        @Synchronized
        private fun allocateEpoch(): Long {
            if (lastEpoch == Long.MAX_VALUE) return 0L
            lastEpoch += 1
            return lastEpoch
        }
        @JvmStatic
        var shared: NativelyAndroidHost = NativelyAndroidHost({ null })
    }

    private sealed class PlatformNode {
        var nativeMenu: NativelyNativeMenu? = null
        val adaptivePaint = LinkedHashMap<String, NativelyValue>()
        class NativeView(var view: View) : PlatformNode()
        class NativeItem(val itemId: Int) : PlatformNode() {
            var item: MenuItem? = null
            var control: Button? = null
            var parentId: Long? = null
            /** The explicit Dart icon colour; null follows the bar's theme default. */
            var tint: Int? = null
        }
    }

    // One authoritative registry. Existing view clients receive a projection.
    private val platformNodes = LinkedHashMap<Long, PlatformNode>()
    val registry: MutableMap<Long, View> = object : AbstractMutableMap<Long, View>() {
        override fun get(key: Long): View? = (platformNodes[key] as? PlatformNode.NativeView)?.view

        override fun containsKey(key: Long): Boolean = platformNodes[key] is PlatformNode.NativeView

        override fun put(key: Long, value: View): View? {
            check(platformNodes[key] !is PlatformNode.NativeItem)
            val previous = get(key)
            platformNodes[key] = PlatformNode.NativeView(value)
            return previous
        }

        override fun remove(key: Long): View? {
            val previous = get(key) ?: return null
            platformNodes.remove(key)
            return previous
        }

        override val entries: MutableSet<MutableMap.MutableEntry<Long, View>>
            get() = object : AbstractMutableSet<MutableMap.MutableEntry<Long, View>>() {
                override val size: Int get() = platformNodes.values.count { it is PlatformNode.NativeView }
                override fun add(element: MutableMap.MutableEntry<Long, View>): Boolean =
                    throw UnsupportedOperationException("Use registry.put")

                override fun iterator(): MutableIterator<MutableMap.MutableEntry<Long, View>> {
                    val keys = platformNodes.filterValues { it is PlatformNode.NativeView }.keys.iterator()
                    var current: Long? = null
                    return object : MutableIterator<MutableMap.MutableEntry<Long, View>> {
                        override fun hasNext() = keys.hasNext()
                        override fun next(): MutableMap.MutableEntry<Long, View> {
                            val id = keys.next()
                            current = id
                            return object : MutableMap.MutableEntry<Long, View> {
                                override val key = id
                                override val value: View get() = this@NativelyAndroidHost.registry.getValue(id)
                                override fun setValue(newValue: View): View =
                                    this@NativelyAndroidHost.registry.put(id, newValue)!!
                            }
                        }
                        override fun remove() {
                            val id = current ?: throw IllegalStateException("No current entry")
                            this@NativelyAndroidHost.registry.remove(id)
                            current = null
                        }
                    }
                }
            }
    }

    fun nativeItem(id: Long): MenuItem? = (platformNodes[id] as? PlatformNode.NativeItem)?.item

    private data class SearchResultsReleaseProof(
        val owner: NativelyAppBarSearch,
        val release: NativelyAppBarSearch.ResultsRelease,
        val root: NativelyViewGroup,
        val old: View,
        val nodes: Map<Long, View>,
        val parents: Map<Long, Long>,
        val children: Map<Long, List<Long>>,
        val rootChildren: List<Long>
    )

    private data class PublicationHold(
        val open: NativelyCommand.PublicationOpen,
        val boundary: NativelyViewGroup,
        val oldView: View?,
        val previousAccessibility: Int?,
        val previousFocusable: Boolean?,
        val previousDescendantFocusability: Int?,
        val exits: Map<Long, PublicationExitHold> = emptyMap(),
        val resultsRelease: SearchResultsReleaseProof? = null
    )

    private data class PublicationExitHold(
        val view: View,
        val parent: NativelyViewGroup,
        val accessibility: Int,
        val focusable: Boolean,
        val descendantFocusability: Int?
    )

    private val publicationHolds = HashMap<Long, PublicationHold>()
    private val lastPublicationIds = HashMap<Long, Long>()
    private val publishedGenerations = HashMap<Long, Long>()

    private data class PublicationStageState(
        val command: NativelyCommand.PublicationStage,
        val appliedMutations: List<NativelyCommand>,
        val compartment: NativelyViewGroup?,
        val candidate: View?,
        val expectedFrame: NativelyDensity.DeviceRect?,
        var drawable: Boolean = false,
        var releaseReady: Boolean = false,
        var observer: ViewTreeObserver? = null,
        var listener: ViewTreeObserver.OnPreDrawListener? = null
    )

    private val publicationStages = HashMap<Long, PublicationStageState>()
    private val stagedPublicationRequests = HashMap<Triple<Long, Long, Long>, NativelyCommand.PublicationStage>()
    private val stagedNodeOwners = HashMap<Long, Long>()
    private val publishedRequests = HashMap<Pair<Long, Long>, NativelyCommand.PublicationPublish>()

    private data class PublicationTerminal(
        val open: NativelyCommand.PublicationOpen,
        val revision: Long,
        val phase: Int,
        val error: Int = 0,
        val abort: NativelyCommand.PublicationAbort? = null
    )

    private val publicationTerminals = HashMap<Pair<Long, Long>, PublicationTerminal>()
    private val publicationDependencies = HashMap<Pair<Long, Long>, Pair<Long, Long>>()
    private val pendingPublicationReleases = HashSet<Long>()

    private fun matchesPublicationIdentity(
        open: NativelyCommand.PublicationOpen,
        epoch: Long,
        boundary: Long,
        publication: Long,
        generation: Long,
        candidate: Long
    ): Boolean = open.sessionEpoch == epoch && open.boundaryNodeId == boundary &&
        open.publicationId == publication && open.expectedPublishedGeneration == generation &&
        open.candidateRootId == candidate

    private fun publicationEvent(
        open: NativelyCommand.PublicationOpen,
        tag: Int,
        revision: Long,
        phase: Int,
        error: Int = 0
    ): ByteArray = ByteBuffer.allocate(60).order(ByteOrder.LITTLE_ENDIAN).apply {
        putShort(1)
        put(tag.toByte())
        putInt(53)
        putLong(open.sessionEpoch)
        putLong(open.boundaryNodeId)
        putLong(open.publicationId)
        putLong(open.expectedPublishedGeneration)
        putLong(open.candidateRootId)
        putLong(revision)
        put(phase.toByte())
        putInt(error)
    }.array()

    private fun emitPublicationEvent(
        open: NativelyCommand.PublicationOpen,
        tag: Int,
        revision: Long,
        phase: Int,
        error: Int = 0
    ) {
        eventDispatcher?.invoke(open.boundaryNodeId, "publication",
            publicationEvent(open, tag, revision, phase, error))
    }

    internal fun isStagedPublicationNode(nodeId: Long): Boolean =
        stagedNodeOwners.containsKey(nodeId)

    private fun isInOldPublication(nodeId: Long, oldRootId: Long): Boolean {
        var current: Long? = nodeId
        while (current != null) {
            if (current == oldRootId) return true
            current = nodeParents[current]
        }
        return false
    }

    private fun isPublicationBlocked(nodeId: Long): Boolean =
        publicationHolds.values.any { hold ->
            (listOf(hold.open.oldRootId) + hold.open.additionalExitRootIds)
                .any { isInOldPublication(nodeId, it) }
        }

    private fun publicationChildOwner(open: NativelyCommand.PublicationOpen): NativelyViewGroup? {
        val boundary = if (open.scopeKind == 1) rootView else registry[open.boundaryNodeId]

        // Canonical scroll insertion owns children in this existing container.
        // Only the approved no-slot removal uses that mapping for publication.
        return if (boundary is NativelyScrollView && open.candidateRootId == 0L) {
            boundary.contentContainer
        } else boundary as? NativelyViewGroup
    }

    private fun searchResultsReleaseProof(open: NativelyCommand.PublicationOpen): SearchResultsReleaseProof? {
        if (open.scopeKind != 0 || open.candidateRootId != 0L || open.additionalExitRootIds.isNotEmpty()) return null
        val root = registry[open.boundaryNodeId] as? NativelyViewGroup ?: return null
        val old = registry[open.oldRootId] ?: return null
        if (old.javaClass != NativelyViewGroup::class.java || root.width <= 0 || root.height <= 0) return null
        val owners = registry.values.filterIsInstance<NativelyAppBarSearch>().filter { it.resultsRoot === root }
        val owner = owners.singleOrNull() ?: return null
        val release = owner.releaseFor(root, old) ?: return null
        val nodes = mutableMapOf<Long, View>()
        val parents = mutableMapOf<Long, Long>()
        val children = mutableMapOf<Long, List<Long>>()
        fun collect(id: Long): Boolean {
            val view = registry[id] ?: return false
            val parent = nodeParents[id] ?: return false
            if (id in nodes || id in stagedNodeOwners || id in pageNavigators || view is NativelyAppBarSearch) return false
            nodes[id] = view
            parents[id] = parent
            children[id] = (childrenMap[id] ?: emptyList()).toList()
            return children.getValue(id).all(::collect)
        }
        if (!collect(open.oldRootId)) return null
        return SearchResultsReleaseProof(owner, release, root, old, nodes, parents, children,
            (childrenMap[open.boundaryNodeId] ?: emptyList()).toList())
    }

    private fun validSearchResultsRelease(hold: PublicationHold): Boolean {
        val proof = hold.resultsRelease ?: return false
        return hold.open.candidateRootId == 0L && hold.open.additionalExitRootIds.isEmpty() &&
            registry[hold.open.boundaryNodeId] === proof.root && hold.boundary === proof.root &&
            hold.oldView === proof.old && proof.root.width > 0 && proof.root.height > 0 &&
            registry.values.any { it === proof.owner } &&
            proof.owner.ownsRelease(proof.release, proof.root, proof.old) &&
            (childrenMap[hold.open.boundaryNodeId] ?: emptyList()) == proof.rootChildren &&
            proof.old.parent === proof.root && nodeParents[hold.open.oldRootId] == hold.open.boundaryNodeId &&
            proof.nodes.all { (id, view) -> registry[id] === view &&
                nodeParents[id] == proof.parents[id] && (childrenMap[id] ?: emptyList()) == proof.children[id] }
    }

    private fun isSearchResultsReleaseReady(boundaryId: Long, state: PublicationStageState): Boolean {
        val hold = publicationHolds[boundaryId] ?: return false
        return state.command.candidateRootId == 0L && state.command.mutations.isEmpty() &&
            state.command.required.isEmpty() && state.candidate == null && state.compartment == null &&
            state.command.expectedPublishedGeneration == (publishedGenerations[boundaryId] ?: 0L) &&
            validSearchResultsRelease(hold)
    }

    private fun validatePublicationOpen(open: NativelyCommand.PublicationOpen): NativelyWireError {
        if (open.sessionEpoch != navigationEpoch || navigationEpoch == 0L) {
            return NativelyWireError.PUBLICATION_STALE_EPOCH
        }

        if (open.additionalExitRootIds.size > 65535 ||
            open.additionalExitRootIds.any { it <= 0L || it == open.oldRootId } ||
            open.additionalExitRootIds.zipWithNext().any { (a, b) -> a >= b } ||
            (open.additionalExitRootIds.isNotEmpty() &&
                (open.candidateRootId != 0L || open.scopeKind != 0))) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        publicationTerminals[open.boundaryNodeId to open.publicationId]?.let { terminal ->
            return if (terminal.open == open) NativelyWireError.OK
                else NativelyWireError.INVALID_PUBLICATION
        }

        val existing = publicationHolds[open.boundaryNodeId]
        if (existing != null) {
            if (existing.open == open) return NativelyWireError.OK
            val oldKey = existing.open.boundaryNodeId to existing.open.publicationId
            if (publicationTerminals[oldKey]?.phase !in listOf(5, 6, 7) ||
                open.oldRootId != existing.open.oldRootId ||
                open.scopeKind != existing.open.scopeKind ||
                !open.additionalExitRootIds.containsAll(existing.open.additionalExitRootIds)) {
                return NativelyWireError.INVALID_PUBLICATION
            }
            if (open.boundaryNodeId in pendingPublicationReleases) {
                return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
            }
        }
        if (open.publicationId <= (lastPublicationIds[open.boundaryNodeId] ?: 0L)) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        if (open.expectedPublishedGeneration != (publishedGenerations[open.boundaryNodeId] ?: 0L)) {
            return NativelyWireError.PUBLICATION_BASELINE_MISMATCH
        }

        val boundary = publicationChildOwner(open)
        if (boundary == null ||
            (open.scopeKind == 0 && open.boundaryNodeId == 0L) ||
            (open.scopeKind == 1 && open.boundaryNodeId != 0L)) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        val oldView = if (open.oldRootId == 0L) null else registry[open.oldRootId]
            ?: return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        if ((open.oldRootId == 0L && open.candidateRootId == 0L) ||
            (open.candidateRootId != 0L && registry.containsKey(open.candidateRootId)) ||
            (oldView != null && oldView.parent !== boundary) ||
            (oldView != null && open.scopeKind == 0 &&
                nodeParents[open.oldRootId] != open.boundaryNodeId) ||
            (open.scopeKind == 1 && mountedContentRoot !=
                (if (oldView == null) null else open.oldRootId))) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        val publishedOrder = if (open.scopeKind == 1) listOfNotNull(oldView?.let { open.oldRootId })
            else childrenMap[open.boundaryNodeId] ?: return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        if (oldView != null && boundary.indexOfChild(oldView) != publishedOrder.indexOf(open.oldRootId)) {
            return NativelyWireError.PUBLICATION_GEOMETRY_MISMATCH
        }
        if (oldView?.hasFocus() == true && existing == null) {
            // Idle ordinary button focus can end through Android's existing
            // local barrier. Editors, subtrees and active presses retain their
            // independent native terminal requirements.
            val idleButtonRemoval = open.scopeKind == 0 && open.candidateRootId == 0L &&
                oldView is Button && !oldView.isPressed
            if (!idleButtonRemoval) return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        }
        // A nested publication must not reacquire authority inside another
        // hold's retired branch. Staged candidate nesting keeps its prior path.
        if (publicationHolds.values.any { other ->
                other.open.boundaryNodeId != open.boundaryNodeId &&
                    (listOf(other.open.oldRootId) + other.open.additionalExitRootIds).any {
                        it != 0L && isInOldPublication(open.boundaryNodeId, it)
                    }
            }) return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        val routeRoots = pageNavigators.values.flatMap { it.ownedRoots }.toSet()
        val roots = open.additionalExitRootIds.toSet()
        val seen = mutableSetOf<Long>()
        fun ordinaryExit(id: Long): Boolean {
            val view = registry[id] ?: return false
            if (!seen.add(id) || id == open.oldRootId ||
                id in stagedNodeOwners || id in pageNavigators || id in routeRoots ||
                view is NativelyScrollView || view is NativelyAppBar ||
                view is NativelyAppBarEnvelope || view is NativelyAppBarSearch ||
                registeredEvents.contains(EventKey(id, "navigation")) ||
                registeredEvents.contains(EventKey(id, "publication")) ||
                publicationHolds.values.any { other ->
                    other.open.boundaryNodeId != open.boundaryNodeId &&
                        (isInOldPublication(id, other.open.boundaryNodeId) ||
                            isInOldPublication(other.open.boundaryNodeId, id))
                }) return false
            return (childrenMap[id] ?: emptyList()).all(::ordinaryExit)
        }
        for (root in roots) {
            val parent = nodeParents[root] ?: return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
            val scroll = registry[parent] as? NativelyScrollView
                ?: return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
            var ancestor: Long? = parent
            while (ancestor != null && ancestor != open.boundaryNodeId) {
                if (ancestor in stagedNodeOwners || ancestor in pageNavigators || ancestor in routeRoots ||
                    registry[ancestor] is NativelyAppBarSearch ||
                    registeredEvents.contains(EventKey(ancestor, "navigation")) ||
                    registeredEvents.contains(EventKey(ancestor, "publication"))) {
                    return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                }
                ancestor = nodeParents[ancestor]
            }
            if (parent == open.boundaryNodeId || registry[root]?.parent !== scroll.contentContainer ||
                !isInOldPublication(parent, open.boundaryNodeId) ||
                isInOldPublication(root, open.oldRootId) ||
                isInOldPublication(open.oldRootId, root) ||
                roots.any { it != root && isInOldPublication(root, it) } ||
                !ordinaryExit(root)) return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        for (id in seen) {
            val view = registry.getValue(id)
            if (view.isPressed || (view.hasFocus() && view !is Button)) {
                return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
            }
        }
        return NativelyWireError.OK
    }

    private fun holdPublicationExits(
        open: NativelyCommand.PublicationOpen,
        prior: Map<Long, PublicationExitHold> = emptyMap()
    ): Map<Long, PublicationExitHold> = open.additionalExitRootIds.associateWith { id ->
        prior[id] ?: registry.getValue(id).let { view ->
            val parent = view.parent as NativelyViewGroup
            PublicationExitHold(view, parent, view.importantForAccessibility,
                view.isFocusable, (view as? ViewGroup)?.descendantFocusability).also {
                parent.blockPublishedChildInput(view)
                view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
                view.isFocusable = false
                if (view is Button && view.hasFocus()) view.clearFocus()
                if (view is ViewGroup) view.descendantFocusability = ViewGroup.FOCUS_BLOCK_DESCENDANTS
            }
        }
    }

    private fun applyPublicationOpen(open: NativelyCommand.PublicationOpen) {
        if (publicationTerminals[open.boundaryNodeId to open.publicationId]?.open == open) return
        val previous = publicationHolds[open.boundaryNodeId]
        if (previous != null) {
            if (previous.open == open) return
            publicationHolds[open.boundaryNodeId] = previous.copy(open = open, exits = holdPublicationExits(open, previous.exits))
            lastPublicationIds[open.boundaryNodeId] = open.publicationId
            val ancestorBoundary = stagedNodeOwners[open.boundaryNodeId]
            val ancestor = ancestorBoundary?.let { publicationHolds[it]?.open }
            if (ancestor != null) {
                publicationDependencies[open.boundaryNodeId to open.publicationId] =
                    ancestor.boundaryNodeId to ancestor.publicationId
            }
            return
        }
        val boundary = requireNotNull(publicationChildOwner(open))
        val oldView = if (open.oldRootId == 0L) null else registry.getValue(open.oldRootId)
        val previousDescendantFocusability = (oldView as? ViewGroup)?.descendantFocusability

        publicationHolds[open.boundaryNodeId] = PublicationHold(
            open, boundary, oldView, oldView?.importantForAccessibility,
            oldView?.isFocusable, previousDescendantFocusability, holdPublicationExits(open),
            searchResultsReleaseProof(open)
        )
        lastPublicationIds[open.boundaryNodeId] = open.publicationId
        val ancestorBoundary = stagedNodeOwners[open.boundaryNodeId]
        if (ancestorBoundary != null) {
            val ancestor = publicationHolds[ancestorBoundary]?.open
            if (ancestor != null) {
                publicationDependencies[open.boundaryNodeId to open.publicationId] =
                    ancestor.boundaryNodeId to ancestor.publicationId
            }
        }
        if (oldView != null) {
            boundary.blockPublishedChildInput(oldView)
            oldView.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            oldView.isFocusable = false
            if (oldView is Button && oldView.hasFocus()) oldView.clearFocus()
        }
        if (oldView is ViewGroup) oldView.descendantFocusability = ViewGroup.FOCUS_BLOCK_DESCENDANTS
        refreshPrimaryNavigationOwner()
    }

    private fun applyPublicationStage(stage: NativelyCommand.PublicationStage): NativelyWireError {
        if (stage.sessionEpoch != navigationEpoch || navigationEpoch == 0L) {
            return NativelyWireError.PUBLICATION_STALE_EPOCH
        }
        stagedPublicationRequests[Triple(stage.boundaryNodeId, stage.publicationId,
            stage.stageRevision)]?.let { prior ->
            return if (prior.sessionEpoch == stage.sessionEpoch &&
                prior.expectedPublishedGeneration == stage.expectedPublishedGeneration &&
                prior.candidateRootId == stage.candidateRootId &&
                prior.required == stage.required &&
                prior.mutationBytes.contentEquals(stage.mutationBytes)) NativelyWireError.OK
                else NativelyWireError.INVALID_PUBLICATION
        }
        if (publicationTerminals.containsKey(stage.boundaryNodeId to stage.publicationId)) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        val hold = publicationHolds[stage.boundaryNodeId]
            ?: return NativelyWireError.INVALID_PUBLICATION
        val open = hold.open
        if (stage.publicationId != open.publicationId ||
            stage.candidateRootId != open.candidateRootId ||
            stage.expectedPublishedGeneration != open.expectedPublishedGeneration) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        if (stage.expectedPublishedGeneration != (publishedGenerations[stage.boundaryNodeId] ?: 0L)) {
            return NativelyWireError.PUBLICATION_BASELINE_MISMATCH
        }

        val prior = publicationStages[stage.boundaryNodeId]
        if (prior != null && stage.stageRevision == prior.command.stageRevision) {
            return if (stage.required == prior.command.required &&
                stage.mutationBytes.contentEquals(prior.command.mutationBytes))
                NativelyWireError.OK else NativelyWireError.INVALID_PUBLICATION
        }
        if (stage.stageRevision != (prior?.command?.stageRevision ?: 0L) + 1L) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        val activity = context as? androidx.fragment.app.FragmentActivity
            ?: return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        if (activity.isDestroyed || activity.supportFragmentManager.isStateSaved ||
            (!hold.boundary.isAttachedToWindow && !validSearchResultsRelease(hold)) ||
            publicationChildOwner(open) !== hold.boundary ||
            (hold.resultsRelease != null && !validSearchResultsRelease(hold))) {
            return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        }

        if (stage.candidateRootId == 0L) {
            if (stage.mutations.isNotEmpty() ||
                stage.required.isNotEmpty() || hold.open.oldRootId == 0L) {
                return NativelyWireError.INVALID_PUBLICATION
            }
            val state = PublicationStageState(stage, emptyList(), null, null, null)
            publicationStages[stage.boundaryNodeId] = state
            stagedPublicationRequests[Triple(stage.boundaryNodeId, stage.publicationId,
                stage.stageRevision)] = stage
            provePublicationDrawable(stage.boundaryNodeId, stage.stageRevision)
            return NativelyWireError.OK
        }

        val newIds = stage.mutations.filterIsInstance<NativelyCommand.CreateNode>().map { it.id }.toSet()
        if (prior == null && stage.candidateRootId !in newIds) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        if (prior != null && stage.candidateRootId in newIds) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        if (stage.mutations.any {
                it is NativelyCommand.InsertChild && it.childId == stage.candidateRootId
            } || nodeParents[stage.candidateRootId] != null) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        if (prior != null && (registry[stage.candidateRootId] !== prior.candidate ||
                prior.candidate?.parent !== prior.compartment ||
                prior.compartment?.parent !== hold.boundary)) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        fun staged(id: Long) = id in newIds || stagedNodeOwners[id] == stage.boundaryNodeId
        if (stage.mutations.any {
                it is NativelyCommand.Navigation && it.command.action == 2
            } && stage.mutations.size != 1) {
            // contentReady remeasures its route. A preceding staged mutation in
            // this batch could change that measurement after shadow admission.
            return NativelyWireError.PUBLICATION_STAGE_FAILED
        }
        for (mutation in stage.mutations) {
            val ids = when (mutation) {
                is NativelyCommand.CreateNode -> listOf(mutation.id)
                is NativelyCommand.DeleteNode -> listOf(mutation.id)
                is NativelyCommand.InsertChild -> listOf(mutation.parentId, mutation.childId)
                is NativelyCommand.MoveChild -> listOf(mutation.parentId, mutation.childId)
                is NativelyCommand.RemoveChild -> listOf(mutation.parentId, mutation.childId)
                is NativelyCommand.SetFrame -> listOf(mutation.id)
                is NativelyCommand.SetProperty -> listOf(mutation.id)
                is NativelyCommand.RegisterEvent -> listOf(mutation.id)
                is NativelyCommand.UnregisterEvent -> listOf(mutation.id)
                is NativelyCommand.Navigation -> {
                    if (mutation.command.action !in 1..2) return NativelyWireError.INVALID_PUBLICATION
                    listOf(mutation.command.identity.navigator)
                }
                is NativelyCommand.PublicationOpen, is NativelyCommand.PublicationStage,
                is NativelyCommand.PublicationPublish, is NativelyCommand.PublicationAbort,
                is NativelyCommand.PublicationQueryStatus,
                is NativelyCommand.MenuActive, is NativelyCommand.SearchActive, is NativelyCommand.ScrollTo, is NativelyCommand.EnsureVisible,
                is NativelyCommand.CorrectScrollOffset ->
                    return NativelyWireError.INVALID_PUBLICATION
            }
            if (ids.any { !staged(it) } ||
                mutation is NativelyCommand.DeleteNode && mutation.id == stage.candidateRootId ||
                mutation is NativelyCommand.SetProperty && mutation.name == "isFocused" &&
                    mutation.value == NativelyValue.BoolValue(true)) {
                return NativelyWireError.INVALID_PUBLICATION
            }
        }

        val frameMutation = stage.mutations.filterIsInstance<NativelyCommand.SetFrame>()
            .lastOrNull { it.id == stage.candidateRootId }
        if (frameMutation != null && (!frameMutation.x.isFinite() ||
                !frameMutation.y.isFinite() || !frameMutation.width.isFinite() ||
                !frameMutation.height.isFinite() || frameMutation.width < 0.0 ||
                frameMutation.height < 0.0)) {
            return NativelyWireError.INVALID_GEOMETRY
        }
        val expectedFrame = if (frameMutation != null) {
            NativelyDensity.toDeviceRect(frameMutation.x, frameMutation.y,
                frameMutation.width, frameMutation.height, density)
        } else prior?.expectedFrame ?: return NativelyWireError.PUBLICATION_GEOMETRY_MISMATCH
        if (expectedFrame.width <= 0 || expectedFrame.height <= 0 ||
            expectedFrame.x < 0 || expectedFrame.y < 0 ||
            expectedFrame.x + expectedFrame.width > hold.boundary.width ||
            expectedFrame.y + expectedFrame.height > hold.boundary.height) {
            return NativelyWireError.PUBLICATION_GEOMETRY_MISMATCH
        }
        if (prior == null && stage.mutations.none {
                it is NativelyCommand.CreateNode &&
                    it.id == stage.candidateRootId && it.type == "UIView"
            }) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }

        val result = applyDecodedMutations(stage.mutations, stage.boundaryNodeId)
        if (result != NativelyWireError.OK) return result
        newIds.forEach { stagedNodeOwners[it] = stage.boundaryNodeId }
        stage.mutations.filterIsInstance<NativelyCommand.DeleteNode>()
            .forEach { stagedNodeOwners.remove(it.id) }

        val candidate = registry.getValue(stage.candidateRootId)
        val compartment = prior?.compartment ?: NativelyViewGroup(activity).apply {
            visibility = View.INVISIBLE
            isClickable = false
            isFocusable = false
            descendantFocusability = ViewGroup.FOCUS_BLOCK_DESCENDANTS
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        }
        if (prior == null) {
            val oldIndex = hold.oldView?.let(hold.boundary::indexOfChild)
            hold.boundary.addView(compartment,
                if (oldIndex == null) hold.boundary.childCount else oldIndex + 1)
        }
        hold.boundary.setChildFrame(compartment, 0, 0, hold.boundary.width, hold.boundary.height)
        if (candidate.parent == null) compartment.addView(candidate)
        compartment.setChildFrame(candidate, expectedFrame.x, expectedFrame.y,
            expectedFrame.width, expectedFrame.height)

        prior?.listener?.let { listener -> prior.observer?.takeIf { it.isAlive }
            ?.removeOnPreDrawListener(listener) }
        val current = PublicationStageState(stage,
            (prior?.appliedMutations ?: emptyList()) + stage.mutations,
            compartment, candidate, expectedFrame)
        publicationStages[stage.boundaryNodeId] = current
        stagedPublicationRequests[Triple(stage.boundaryNodeId, stage.publicationId,
            stage.stageRevision)] = stage
        val listener = ViewTreeObserver.OnPreDrawListener {
            provePublicationDrawable(stage.boundaryNodeId, stage.stageRevision)
            true
        }
        val observer = candidate.viewTreeObserver
        observer.addOnPreDrawListener(listener)
        current.observer = observer
        current.listener = listener
        candidate.requestLayout()
        refreshPrimaryNavigationOwner()
        return NativelyWireError.OK
    }

    private fun provePublicationDrawable(boundaryId: Long, revision: Long) {
        val state = publicationStages[boundaryId] ?: return
        if (publicationTerminals.containsKey(boundaryId to state.command.publicationId)) return
        val hold = publicationHolds[boundaryId] ?: return
        if (state.command.candidateRootId != 0L &&
            (registry[state.command.candidateRootId] !== state.candidate ||
                state.candidate?.parent !== state.compartment ||
                state.compartment?.parent !== hold.boundary)) {
            terminatePublication(hold.open, phase = 7,
                error = NativelyWireError.PUBLICATION_STAGE_FAILED.code)
            return
        }
        if (state.command.stageRevision != revision || state.drawable || state.releaseReady) return
        if (hold.resultsRelease != null) {
            if (!isSearchResultsReleaseReady(boundaryId, state)) return
            state.releaseReady = true
        } else {
            if (!isPublicationDrawable(boundaryId, state)) return
            state.drawable = true
        }
        state.listener?.let { listener -> state.observer?.takeIf { it.isAlive }
            ?.removeOnPreDrawListener(listener) }
        state.listener = null
        val body = ByteBuffer.allocate(60).order(ByteOrder.LITTLE_ENDIAN)
        body.putShort(1) // event version
        body.put(1) // DRAWABLE tag
        body.putInt(53)
        body.putLong(state.command.sessionEpoch)
        body.putLong(boundaryId)
        body.putLong(state.command.publicationId)
        body.putLong(state.command.expectedPublishedGeneration)
        body.putLong(state.command.candidateRootId)
        body.putLong(revision)
        body.put(2) // DRAWABLE phase
        body.putInt(0)
        eventDispatcher?.invoke(boundaryId, "publication", body.array())
    }

    private fun isPublicationDrawable(boundaryId: Long, state: PublicationStageState): Boolean {
        val hold = publicationHolds[boundaryId] ?: return false
        val activity = context as? androidx.fragment.app.FragmentActivity ?: return false
        if (publicationChildOwner(hold.open) !== hold.boundary) return false
        if (state.command.candidateRootId == 0L) {
            val old = hold.oldView ?: return false
            return !activity.isDestroyed && !activity.supportFragmentManager.isStateSaved &&
                hold.boundary.isAttachedToWindow && old.parent === hold.boundary &&
                old.isAttachedToWindow && state.command.mutations.isEmpty() &&
                state.command.required.isEmpty() && state.compartment == null &&
                state.candidate == null
        }
        val candidate = state.candidate ?: return false
        val compartment = state.compartment ?: return false
        val frame = state.expectedFrame ?: return false
        if (activity.isDestroyed || activity.supportFragmentManager.isStateSaved ||
            candidate.parent !== compartment ||
            compartment.parent !== hold.boundary ||
            !candidate.isAttachedToWindow || !compartment.isAttachedToWindow ||
            compartment.visibility != View.INVISIBLE ||
            compartment.descendantFocusability != ViewGroup.FOCUS_BLOCK_DESCENDANTS ||
            compartment.importantForAccessibility != View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS ||
            candidate.hasFocus() || candidate.isLayoutRequested ||
            candidate.left != frame.x || candidate.top != frame.y ||
            candidate.width != frame.width || candidate.height != frame.height ||
            frame.width <= 0 || frame.height <= 0) return false
        val stagedNavigators = pageNavigators.keys.filter { stagedNodeOwners[it] == boundaryId }
        // A staged Navigator may exist before its route metrics and content
        // manifest arrive. Its container alone is not drawable route evidence.
        if (stagedNavigators.any { navigatorId ->
            state.command.required.none { it.navigatorNodeId == navigatorId }
        }) return false
        if (state.command.required.any { required ->
            stagedNodeOwners[required.navigatorNodeId] != boundaryId ||
                stagedNodeOwners[required.contentRootId] != boundaryId ||
                pageNavigators[required.navigatorNodeId]?.isStagedDrawable(required) != true
        }) return false
        return true
    }

    private fun applyPublicationPublish(publish: NativelyCommand.PublicationPublish): NativelyWireError {
        if (publish.sessionEpoch != navigationEpoch || navigationEpoch == 0L) {
            return NativelyWireError.PUBLICATION_STALE_EPOCH
        }
        val requestKey = publish.boundaryNodeId to publish.publicationId
        if (publicationTerminals[requestKey]?.phase in listOf(5, 6, 7)) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        publishedRequests[requestKey]?.let { completed ->
            return if (completed.sessionEpoch == publish.sessionEpoch &&
                completed.expectedPublishedGeneration == publish.expectedPublishedGeneration &&
                completed.candidateRootId == publish.candidateRootId &&
                completed.stageRevision == publish.stageRevision &&
                completed.mutationBytes.contentEquals(publish.mutationBytes)) {
                emitPublicationPublished(publish)
                NativelyWireError.OK
            } else NativelyWireError.INVALID_PUBLICATION
        }

        val hold = publicationHolds[publish.boundaryNodeId]
            ?: return NativelyWireError.INVALID_PUBLICATION
        publicationDependencies[requestKey]?.let { ancestorKey ->
            if (publishedRequests[ancestorKey] == null) {
                return NativelyWireError.PUBLICATION_NOT_DRAWABLE
            }
        }
        val stage = publicationStages[publish.boundaryNodeId]
            ?: return NativelyWireError.INVALID_PUBLICATION
        if (publish.publicationId != hold.open.publicationId ||
            publish.candidateRootId != hold.open.candidateRootId ||
            publish.expectedPublishedGeneration != hold.open.expectedPublishedGeneration ||
            publish.stageRevision != stage.command.stageRevision) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        if (publish.expectedPublishedGeneration !=
            (publishedGenerations[publish.boundaryNodeId] ?: 0L)) {
            return NativelyWireError.PUBLICATION_BASELINE_MISMATCH
        }
        val activity = context as? androidx.fragment.app.FragmentActivity
            ?: return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        if (activity.isDestroyed || activity.supportFragmentManager.isStateSaved) {
            return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        }
        val authorized = if (hold.resultsRelease != null) {
            stage.releaseReady && isSearchResultsReleaseReady(publish.boundaryNodeId, stage)
        } else stage.drawable && isPublicationDrawable(publish.boundaryNodeId, stage)
        if (!authorized) {
            return NativelyWireError.PUBLICATION_NOT_DRAWABLE
        }

        val boundary = hold.boundary
        if (publicationChildOwner(hold.open) !== boundary) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        val oldId = hold.open.oldRootId
        val oldIndex = hold.oldView?.let(boundary::indexOfChild) ?: -1
        val publishedOrder = childrenMap[publish.boundaryNodeId]
            ?: return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        if ((oldId != 0L && (oldIndex < 0 || publishedOrder.indexOf(oldId) != oldIndex ||
                registry[oldId] !== hold.oldView || pageNavigators.containsKey(oldId))) ||
            (publish.candidateRootId != 0L &&
                (registry[publish.candidateRootId] !== stage.candidate ||
                    nodeParents[publish.candidateRootId] != null))) {
            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }

        val exitRoots = hold.open.additionalExitRootIds.toSet()
        val heldIds = registry.keys.filterTo(mutableSetOf()) { id ->
            (exitRoots + oldId).any { isInOldPublication(id, it) }
        }
        for ((id, exit) in hold.exits) {
            if (registry[id] !== exit.view || exit.view.parent !== exit.parent) {
                return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
            }
        }
        if (heldIds.any { id -> registry[id]?.let { it.isPressed ||
                (it.hasFocus() && it !is Button) } == true }) {
            return NativelyWireError.PUBLICATION_PLATFORM_UNAVAILABLE
        }
        // Completed dismissal permits only the captured lifetime's removal.
        // The canonical validator below still proves complete edges/deletions.
        hold.resultsRelease?.let { proof ->
            if (heldIds != proof.nodes.keys || publish.mutations.any { mutation ->
                when (mutation) {
                    is NativelyCommand.UnregisterEvent -> mutation.id !in heldIds
                    is NativelyCommand.DeleteNode -> mutation.id !in heldIds
                    is NativelyCommand.RemoveChild -> mutation.childId !in heldIds ||
                        proof.parents[mutation.childId] != mutation.parentId
                    else -> true
                }
            }) return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
        }
        val removedExitRoots = mutableSetOf<Long>()
        val deletedHeldIds = mutableSetOf<Long>()

        val stagedIds = stagedNodeOwners.filterValues { it == publish.boundaryNodeId }.keys
        if ((publish.candidateRootId == 0L && stagedIds.isNotEmpty()) ||
            (publish.candidateRootId != 0L && publish.candidateRootId !in stagedIds)) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        val stageCreates = stage.appliedMutations.filterIsInstance<NativelyCommand.CreateNode>()
            .associateBy { it.id }
        val stageFrames = stage.appliedMutations.filterIsInstance<NativelyCommand.SetFrame>()
            .associateBy { it.id }
        val stageProperties = stage.appliedMutations.filterIsInstance<NativelyCommand.SetProperty>()
            .associateBy { it.id to it.name }
        val stageNavigation = stage.appliedMutations.filterIsInstance<NativelyCommand.Navigation>()
            .map { it.command }.toSet()
        val expectedEvents = registeredEvents.filter { it.nodeId in stagedIds }.toSet()
        val finalCreates = mutableSetOf<Long>()
        val finalEvents = mutableSetOf<EventKey>()
        val finalInternalEdges = mutableSetOf<Long>()
        var rootInsertCount = 0
        var oldRemoveCount = 0
        val normalized = ArrayList<NativelyCommand>()

        // ADR-0026: no-slot removal admits the original scroll-boundary suffix
        // and fresh ordinary entries under retained scroll descendants. The
        // complete shadow batch is validated before the published tree changes.
        val admitsEntries = publish.candidateRootId == 0L
        val entryIds = mutableSetOf<Long>()
        val entryEdges = mutableSetOf<Long>()
        val boundaryChildren = publishedOrder.toMutableList()

        fun retainedRemovalGeometry(id: Long): Boolean {
            if (publish.candidateRootId != 0L || id !in registry ||
                id in stagedNodeOwners || id in heldIds) return false
            var current: Long? = id
            while (current != null) {
                val node = current
                if (node in pageNavigators || publicationHolds.values.any { other ->
                        other.open.boundaryNodeId != publish.boundaryNodeId &&
                            (node == other.open.boundaryNodeId || node == other.open.oldRootId)
                    }) return false
                if (node == publish.boundaryNodeId) return true
                current = nodeParents[node]
            }
            return false
        }

        for (mutation in publish.mutations) {
            when (mutation) {
                is NativelyCommand.CreateNode -> {
                    if (mutation.id !in stagedIds) {
                        if (!admitsEntries || mutation.id in registry ||
                            mutation.type in setOf("AppBar", "AppBarIconButton", "AppBarEnvelope", "AppBarSearch") ||
                            !entryIds.add(mutation.id)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    } else if (stageCreates[mutation.id] != mutation ||
                        !finalCreates.add(mutation.id)) return NativelyWireError.INVALID_PUBLICATION
                }
                is NativelyCommand.SetFrame -> {
                    if (mutation.id in entryIds) {
                        normalized.add(mutation)
                    } else if (mutation.id in stagedIds) {
                        if (stageFrames[mutation.id] != mutation) return NativelyWireError.PUBLICATION_GEOMETRY_MISMATCH
                    } else {
                        if (!retainedRemovalGeometry(mutation.id)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    }
                }
                is NativelyCommand.SetProperty -> {
                    if (mutation.id in entryIds) {
                        normalized.add(mutation)
                    } else if (mutation.id in stagedIds) {
                        if (stageProperties[mutation.id to mutation.name] != mutation) {
                            return NativelyWireError.INVALID_PUBLICATION
                        }
                    } else {
                        val scrollGeometry = (mutation.id == publish.boundaryNodeId ||
                            registry[mutation.id] is NativelyScrollView) &&
                            mutation.name in setOf("contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax")
                        val subtreeGeometry = mutation.id == publish.boundaryNodeId &&
                            (registry[mutation.id] as? NativelyViewGroup)?.hostedPreferredWidth != null &&
                            mutation.name in setOf("hostedPreferredWidth", "hostedPreferredHeight")
                        if (!retainedRemovalGeometry(mutation.id) || (!scrollGeometry && !subtreeGeometry)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    }
                }
                is NativelyCommand.RegisterEvent -> {
                    if (mutation.id in entryIds) {
                        if (mutation.eventType == "navigation" || mutation.eventType == "publication") {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    } else if (mutation.id in stagedIds) {
                        val key = EventKey(mutation.id, mutation.eventType)
                        if (key !in expectedEvents || !finalEvents.add(key)) {
                            return NativelyWireError.INVALID_PUBLICATION
                        }
                    } else normalized.add(mutation)
                }
                is NativelyCommand.InsertChild -> {
                    if (mutation.childId in entryIds) {
                        if (!entryEdges.add(mutation.childId)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        if (mutation.parentId == publish.boundaryNodeId) {
                            // Contiguous trailing run after retained children.
                            if (registry[mutation.parentId] !is NativelyScrollView ||
                                mutation.index != boundaryChildren.size) {
                                return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                            }
                            boundaryChildren.add(mutation.childId)
                        } else if (mutation.parentId !in entryIds &&
                            (registry[mutation.parentId] !is NativelyScrollView ||
                                !retainedRemovalGeometry(mutation.parentId))) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    } else if (mutation.childId == publish.candidateRootId) {
                        if (mutation.parentId != publish.boundaryNodeId ||
                            (oldId != 0L && mutation.index != oldIndex) ||
                            ++rootInsertCount != 1) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        normalized.add(mutation)
                    } else if (mutation.childId in stagedIds) {
                        if (mutation.parentId !in stagedIds ||
                            nodeParents[mutation.childId] != mutation.parentId ||
                            childrenMap[mutation.parentId]?.indexOf(mutation.childId) != mutation.index ||
                            !finalInternalEdges.add(mutation.childId)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                    } else return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                }
                is NativelyCommand.Navigation -> {
                    if (mutation.command.identity.navigator !in stagedIds ||
                        mutation.command !in stageNavigation) return NativelyWireError.INVALID_PUBLICATION
                }
                is NativelyCommand.RemoveChild -> {
                    if (mutation.childId == oldId) {
                        if (mutation.parentId != publish.boundaryNodeId || ++oldRemoveCount != 1 ||
                            entryEdges.isNotEmpty()) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                        boundaryChildren.remove(oldId)
                    } else if (mutation.childId in exitRoots) {
                        if (nodeParents[mutation.childId] != mutation.parentId ||
                            !removedExitRoots.add(mutation.childId)) {
                            return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                        }
                    } else if (mutation.childId !in heldIds || mutation.parentId !in heldIds ||
                        nodeParents[mutation.childId] != mutation.parentId) {
                        return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                    }
                    normalized.add(mutation)
                }
                is NativelyCommand.UnregisterEvent -> {
                    if (mutation.id !in heldIds) {
                        return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                    }
                    normalized.add(mutation)
                }
                is NativelyCommand.DeleteNode -> {
                    if (mutation.id !in heldIds || !deletedHeldIds.add(mutation.id)) {
                        return NativelyWireError.PUBLICATION_SCOPE_MISMATCH
                    }
                    normalized.add(mutation)
                }
                else -> return NativelyWireError.INVALID_PUBLICATION
            }
        }
        val expectedInternalEdges = stagedIds.filterTo(mutableSetOf()) {
            nodeParents[it] in stagedIds
        }
        if (finalCreates != stagedIds || finalEvents != expectedEvents ||
            finalInternalEdges != expectedInternalEdges ||
            rootInsertCount != (if (publish.candidateRootId == 0L) 0 else 1) ||
            entryEdges != entryIds ||
            removedExitRoots != exitRoots || deletedHeldIds != heldIds ||
            oldRemoveCount != (if (oldId == 0L) 0 else 1) ||
            (oldId != 0L && publish.mutations.filterIsInstance<NativelyCommand.DeleteNode>()
                .none { it.id == oldId })) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        val validation = applyDecodedMutations(normalized,
            publishingBoundary = publish.boundaryNodeId, validateOnly = true)
        if (validation != NativelyWireError.OK) return validation

        // All semantic checks above run on the same UI thread as this commit.
        // No display traversal can see the old removed before the candidate is
        // inserted into its canonical slot and made actionable.
        val result = applyDecodedMutations(normalized, publishingBoundary = publish.boundaryNodeId)
        check(result == NativelyWireError.OK) { "Validated PUBLISH changed during the UI-thread handoff" }
        stage.listener?.let { listener -> stage.observer?.takeIf { it.isAlive }
            ?.removeOnPreDrawListener(listener) }
        stage.compartment?.let(boundary::removeView)
        stagedIds.forEach { stagedNodeOwners.remove(it) }
        publicationStages.remove(publish.boundaryNodeId)
        hold.resultsRelease?.release?.consumed = true
        publicationHolds.remove(publish.boundaryNodeId)
        hold.oldView?.let { boundary.clearPublishedChildInput(it) }
        hold.exits.values.forEach { it.parent.clearPublishedChildInput(it.view) }
        publishedGenerations[publish.boundaryNodeId] = publish.publicationId
        publishedRequests[requestKey] = publish
        publicationTerminals[requestKey] = PublicationTerminal(hold.open, publish.stageRevision, 4)
        publicationDependencies.remove(requestKey)
        stagedIds.forEach { (registry[it] as? NativelyTabShell)?.publicationDidComplete() }
        refreshPrimaryNavigationOwner()
        emitPublicationPublished(publish)
        return NativelyWireError.OK
    }

    private fun emitPublicationPublished(publish: NativelyCommand.PublicationPublish) {
        val open = publicationTerminals[publish.boundaryNodeId to publish.publicationId]?.open
            ?: return
        emitPublicationEvent(open, 2, publish.stageRevision, 4)
    }

    private fun releasePublicationStage(boundaryId: Long) {
        val stage = publicationStages.remove(boundaryId) ?: return
        stage.listener?.let { listener -> stage.observer?.takeIf { it.isAlive }
            ?.removeOnPreDrawListener(listener) }

        val ids = stagedNodeOwners.filterValues { it == boundaryId }.keys.toSet()
        ids.forEach { id -> pageNavigators[id]?.close() }
        val ordered = ids.sortedByDescending { id ->
            var depth = 0
            var parent = nodeParents[id]
            while (parent != null && parent in ids) {
                depth++
                parent = nodeParents[parent]
            }
            depth
        }
        ordered.forEach { id ->
            registeredEvents.filter { it.nodeId == id }.toList()
                .forEach { unregisterEvent(it.nodeId, it.eventType) }
            cleanupNodeResources(id)
            val view = registry[id]
            platformNodes.remove(id)
            configuredButtonProperties.remove(id)
            (view?.parent as? ViewGroup)?.removeView(view)
            nodeParents.remove(id)?.let { parent -> childrenMap[parent]?.remove(id) }
            childrenMap.remove(id)
            textStyles.remove(id)
            stagedNodeOwners.remove(id)
            deferredInitialNavigation.remove(id)
        }
        releaseNavigationArtwork(ids)
        stage.compartment?.let { compartment ->
            (compartment.parent as? ViewGroup)?.removeView(compartment)
        }
        pendingPublicationReleases.remove(boundaryId)
        refreshPrimaryNavigationOwner()
    }

    private fun requestPublicationStageRelease(boundaryId: Long) {
        if (publicationStages[boundaryId] == null) return
        val activity = context as? androidx.fragment.app.FragmentActivity
        if (activity == null || activity.isDestroyed || activity.supportFragmentManager.isStateSaved) {
            pendingPublicationReleases.add(boundaryId)
            return
        }
        releasePublicationStage(boundaryId)
    }

    private fun terminatePublication(
        open: NativelyCommand.PublicationOpen,
        phase: Int,
        error: Int = 0,
        abort: NativelyCommand.PublicationAbort? = null,
        emit: Boolean = true
    ) {
        val key = open.boundaryNodeId to open.publicationId
        val revision = publicationStages[open.boundaryNodeId]?.command?.stageRevision ?: 0L
        publicationTerminals[key] = PublicationTerminal(open, revision, phase, error, abort)
        publicationDependencies.filterValues { it == key }.keys.toList().forEach { dependent ->
            val child = publicationHolds[dependent.first]?.open
            if (child != null && child.publicationId == dependent.second) {
                terminatePublication(child, phase = 6,
                    abort = NativelyCommand.PublicationAbort(child.sessionEpoch, child.boundaryNodeId,
                        child.publicationId, child.expectedPublishedGeneration, child.candidateRootId, 1))
            }
        }
        requestPublicationStageRelease(open.boundaryNodeId)
        if (emit) emitPublicationEvent(open, if (phase == 7) 4 else 3, revision, phase, error)
    }

    private fun applyPublicationAbort(abort: NativelyCommand.PublicationAbort): NativelyWireError {
        if (abort.sessionEpoch != navigationEpoch || navigationEpoch == 0L) {
            return NativelyWireError.PUBLICATION_STALE_EPOCH
        }
        val key = abort.boundaryNodeId to abort.publicationId
        publicationTerminals[key]?.let { terminal ->
            if (!matchesPublicationIdentity(terminal.open, abort.sessionEpoch, abort.boundaryNodeId,
                    abort.publicationId, abort.expectedPublishedGeneration, abort.candidateRootId) ||
                terminal.abort != abort) return NativelyWireError.INVALID_PUBLICATION
            emitPublicationEvent(terminal.open, 3, terminal.revision, terminal.phase)
            return NativelyWireError.OK
        }
        val open = publicationHolds[abort.boundaryNodeId]?.open
            ?: return NativelyWireError.INVALID_PUBLICATION
        if (!matchesPublicationIdentity(open, abort.sessionEpoch, abort.boundaryNodeId,
                abort.publicationId, abort.expectedPublishedGeneration, abort.candidateRootId)) {
            return NativelyWireError.INVALID_PUBLICATION
        }
        terminatePublication(open, if (abort.reason == 1) 6 else 5, abort = abort)
        return NativelyWireError.OK
    }

    private fun applyPublicationQuery(query: NativelyCommand.PublicationQueryStatus): NativelyWireError {
        if (query.sessionEpoch != navigationEpoch || navigationEpoch == 0L) {
            return NativelyWireError.PUBLICATION_STALE_EPOCH
        }
        val key = query.boundaryNodeId to query.publicationId
        val active = publicationHolds[query.boundaryNodeId]?.open
            ?.takeIf { it.publicationId == query.publicationId }
        if (publicationTerminals[key] == null && active != null &&
            matchesPublicationIdentity(active, query.sessionEpoch, query.boundaryNodeId,
                query.publicationId, query.expectedPublishedGeneration, query.candidateRootId)) {
            val stage = publicationStages[query.boundaryNodeId]
            val hold = publicationHolds[query.boundaryNodeId]
            if (stage != null && hold != null && active.candidateRootId != 0L &&
                (registry[active.candidateRootId] !== stage.candidate ||
                    stage.candidate?.parent !== stage.compartment ||
                    stage.compartment?.parent !== hold.boundary)) {
                terminatePublication(active, phase = 7,
                    error = NativelyWireError.PUBLICATION_STAGE_FAILED.code, emit = false)
            }
        }
        val terminal = publicationTerminals[key]
        val open = terminal?.open ?: active
        if (open == null || !matchesPublicationIdentity(open, query.sessionEpoch,
                query.boundaryNodeId, query.publicationId,
                query.expectedPublishedGeneration, query.candidateRootId)) {
            val unknown = NativelyCommand.PublicationOpen(query.sessionEpoch,
                query.boundaryNodeId, query.publicationId,
                query.expectedPublishedGeneration, query.candidateRootId, 0L, 0)
            emitPublicationEvent(unknown, 5, 0, 8)
            return NativelyWireError.OK
        }
        if (terminal != null) {
            emitPublicationEvent(open, 5, terminal.revision, terminal.phase, 0)
            emitPublicationEvent(open, when (terminal.phase) { 4 -> 2; 7 -> 4; else -> 3 },
                terminal.revision, terminal.phase, terminal.error)
            return NativelyWireError.OK
        }
        val stage = publicationStages[query.boundaryNodeId]
        val phase = when {
            stage?.drawable == true -> 2
            stage != null -> 1
            else -> 0
        }
        emitPublicationEvent(open, 5, stage?.command?.stageRevision ?: 0L, phase)
        if (phase == 2) emitPublicationEvent(open, 1, stage!!.command.stageRevision, 2)
        return NativelyWireError.OK
    }

    internal val pageNavigators = mutableMapOf<Long, NativelyPageNavigation>()
    private val retiredNavigators = mutableMapOf<Long, Pair<NativelyNavigationCommand, List<Long>>>()
    private val deferredInitialNavigation = linkedMapOf<Long, NativelyNavigationCommand>()

    /** The initial route may materialize during a background hot restart.
     * Install its Fragment projection only after Android makes state writable.
     */
    fun resumeDeferredNavigation() {
        val activity = context as? androidx.fragment.app.FragmentActivity ?: return
        if (activity.supportFragmentManager.isStateSaved || activity.isDestroyed) return
        pendingPublicationReleases.toList().forEach(::releasePublicationStage)
        removeStaleNavigationOwners()
        val pending = deferredInitialNavigation.values.toList()
        deferredInitialNavigation.clear()
        pending.forEach { command ->
            val identity = command.identity
            if (identity.epoch != navigationEpoch || pageNavigators.containsKey(identity.navigator)) return@forEach
            val container = registry[identity.navigator] as? NativelyViewGroup
            if (container == null || !container.isAttachedToWindow) {
                eventDispatcher?.invoke(identity.navigator, "navigation",
                    NativelyNavigationEvents.fault(identity, NativelyWireError.NAVIGATION_UNAVAILABLE.code))
                return@forEach
            }
            if (container.id == View.NO_ID) container.id = View.generateViewId()
            NativelyPageNavigation(this, container.id, navigationEpoch, identity.navigator)
                .prepare(command)
        }
    }

    /** Android restores Fragment instances before a replacement Dart session.
     * Only adapters registered by this host can grant an owner authority.
     */
    fun removeStaleNavigationOwners() {
        val activity = context as? androidx.fragment.app.FragmentActivity ?: return
        val manager = activity.supportFragmentManager
        if (manager.isStateSaved || manager.isDestroyed) return
        val live = pageNavigators.values.map { it.ownerFragment }.toSet()
        val stale = manager.fragments.filterIsInstance<NativelyNavigatorOwnerFragment>()
            .filter { it !in live }
        if (stale.isEmpty()) return
        manager.beginTransaction().setReorderingAllowed(true).apply {
            if (manager.primaryNavigationFragment in stale) setPrimaryNavigationFragment(null)
            stale.forEach { remove(it) }
        }.commitNow()
    }

    internal fun rememberNavigatorRetirement(command: NativelyNavigationCommand, released: List<Long>) {
        retiredNavigators[command.identity.navigator] = command to released
    }

    private val appBarStatusIcons = mutableMapOf<Long, Boolean>()
    private var currentAppBarStatusIcons: Boolean? = null

    /** The Activity writes window contrast. True means dark icons, null means its current default. */
    var onAppBarStatusIconBrightnessChanged: ((Boolean?) -> Unit)? = null
        set(value) {
            if (field === value) return
            if (currentAppBarStatusIcons != null) field?.invoke(null)
            currentAppBarStatusIcons = null
            field = value
            refreshAppBarStatusIcons()
        }

    internal val appBarStatusIconVersion: Int
        get() = if (Build.VERSION.SDK_INT >= 30 && onAppBarStatusIconBrightnessChanged != null) 1 else 0

    private fun refreshAppBarStatusIcons() {
        val update = onAppBarStatusIconBrightnessChanged ?: return
        val next = if (appBarStatusIcons.isEmpty()) null else ordinaryAppBarStatusIcons()
        if (currentAppBarStatusIcons == next) return
        currentAppBarStatusIcons = next
        update(next)
    }

    private fun ordinaryAppBarStatusIcons(): Boolean? {
        val root = rootView ?: return null
        val owner = pageNavigators.values.singleOrNull {
            !isStagedPublicationNode(it.navigatorNodeId) && registry[it.navigatorNodeId]?.isShown == true
        } ?: return null
        val route = owner.ordinaryStatusBarRoot?.let { registry[it] } ?: return null
        val container = registry[owner.navigatorNodeId] ?: return null
        val rootBounds = Rect()
        val containerBounds = Rect()
        if (!route.isShown || container.rootView !== root.rootView ||
            !root.getGlobalVisibleRect(rootBounds) || !container.getGlobalVisibleRect(containerBounds) ||
            containerBounds != rootBounds) return null

        fun isInRoute(view: View): Boolean = view.isShown &&
            generateSequence(view) { it.parent as? View }.any { it === route }

        if (registry.values.any { it is NativelyTabShell && isInRoute(it) }) return null
        val eligible = appBarStatusIcons.entries.singleOrNull { (id, _) ->
            (registry[id] as? NativelyAppBar)?.toolbar?.let(::isInRoute) == true
        }
        return eligible?.value
    }

    /** Delegate system back only when committed presentation ownership yields
     * one unambiguous deepest FragmentManager Navigator. Sibling order/focus is not policy.
     */
    internal fun refreshPrimaryNavigationOwner() {
        refreshAppBarStatusIcons()
        val activity = context as? androidx.fragment.app.FragmentActivity ?: return
        val manager = activity.supportFragmentManager
        if (manager.isStateSaved || manager.isDestroyed) return
        val tabShells = registry.filterValues { it is NativelyTabShell }
            .filterKeys { !isStagedPublicationNode(it) }
        val paneOwners = tabShells.flatMap { (id, view) ->
            (view as NativelyTabShell).paneRoots.map { it to id }
        }.toMap()
        val routeOwners = if (paneOwners.isEmpty()) emptyMap() else pageNavigators.values
            .flatMap { navigator -> navigator.ownedRoots.map { it to navigator } }.toMap()

        fun parent(node: Long): Long? =
            nodeParents[node] ?: paneOwners[node] ?: routeOwners[node]?.navigatorNodeId

        val shellAncestors = tabShells.keys.flatMap { shell ->
            generateSequence(shell, ::parent).mapNotNull { routeOwners[it] }.toList()
        }.toSet()
        fun eligibleInShell(navigator: NativelyPageNavigation): Boolean {
            val ancestry = generateSequence(navigator.navigatorNodeId, ::parent).toList()
            if (ancestry.none { it in paneOwners }) return true
            return ancestry.all { node ->
                val shell = paneOwners[node]?.let { tabShells[it] as NativelyTabShell }
                val owner = routeOwners[node]
                (shell == null || shell.selectedPane == node) &&
                    (owner == null || owner.visiblePageRoot == node)
            }
        }
        fun backRoot(navigator: NativelyPageNavigation): Long? =
            if (navigator in shellAncestors) navigator.fragmentBackRoot
            else navigator.committedFragmentBackRoot

        val eligible = pageNavigators.values.filter { eligibleInShell(it) }.toSet()
        pageNavigators.values.forEach { it.updateBackGuardEligibility(it in eligible) }
        val candidates = pageNavigators.values.filter {
            it in eligible && backRoot(it) != null && !isPublicationBlocked(it.navigatorNodeId) &&
                !isStagedPublicationNode(it.navigatorNodeId)
        }
        val selected = candidates.singleOrNull() ?: candidates.singleOrNull { candidate ->
            candidates.filter { it !== candidate }.all { other ->
                val root = backRoot(other) ?: return@all false
                var node: Long? = candidate.navigatorNodeId
                while (node != null && node != root) node = parent(node)
                node == root
            }
        }
        val target = selected?.ownerFragment
        if (manager.primaryNavigationFragment === target) return
        manager.beginTransaction().setReorderingAllowed(true)
            .setPrimaryNavigationFragment(target).commitNow()
    }

    /** Platform allocations performed by the most recent committed batch. */
    var lastMutationBatchCreatedViewCount: Int = 0
        private set

    /** Transaction-local platform view rebinds performed by the most recent batch. */
    var lastMutationBatchReusedViewCount: Int = 0
        private set

    private data class RecyclableViewDefaults(
        val background: Drawable?,
        val foreground: Drawable?,
        val alpha: Float,
        val visibility: Int,
        val isEnabled: Boolean,
        val isClickable: Boolean,
        val isFocusable: Boolean,
        val isLongClickable: Boolean,
        val clipToOutline: Boolean,
        val outlineProvider: ViewOutlineProvider?,
        val textColors: ColorStateList?,
        val typeface: Typeface?,
        val textSizePx: Float?,
        val includeFontPadding: Boolean?,
        val gravity: Int?,
        val paddingLeft: Int,
        val paddingTop: Int,
        val paddingRight: Int,
        val paddingBottom: Int,
    )

    /**
     * Baseline host styling for recyclable platform objects. IdentityHashMap is
     * deliberate: two Android Views are never interchangeable because equals()
     * happens to return true.
     */
    private val recyclableViewDefaults = IdentityHashMap<View, RecyclableViewDefaults>()

    /**
     * Parent-child relationship tracking in the native host.
     */
    private var bodyMenu: NativelyAppBarMenu? = null
    private var bodyMenuOwner: Long? = null
    private val subtreeSlots = HashMap<Long, NativelySubtreeSlot>()

    private val configuredButtonProperties = HashMap<Long, Map<String, NativelyValue>>()

    val childrenMap = HashMap<Long, MutableList<Long>>()
    val nodeParents = HashMap<Long, Long>()

    /**
     * Registered event listeners and keys.
     */
    val registeredEvents = HashSet<EventKey>()

    data class TextViewStyle(
        var family: String? = null,
        var size: Double = 14.0,
        var weight: Int = 400,
        var style: Int = 0,
        var colorOverridden: Boolean = false
    )
    val textStyles = HashMap<Long, TextViewStyle>()

    data class BorderSideConfig(val width: Double = 0.0, val color: Long = 0L, val style: Int = 1, val colorValue: NativelyColor? = null)
    data class ShadowConfig(val color: Long = 0L, val dx: Double = 0.0, val dy: Double = 0.0, val blur: Double = 0.0, val spread: Double = 0.0, val style: Int = 0, val colorValue: NativelyColor? = null)

    class NodeDecorationState {
        var backgroundColor: Long? = null
        var backgroundColorValue: NativelyColor? = null
        var groupedSectionList = false
        var groupedCanvasUnderlay: Drawable? = null
        var editorVisualHeight: Double? = null
        var borderWidth: Double? = null
        var borderColor: Long? = null
        var borderColorValue: NativelyColor? = null
        var borderStyle: Int = 1
        var perSideBorders: Array<BorderSideConfig>? = null
        var borderRadius: Double = 0.0
        var borderRadiusCorners: FloatArray? = null
        var shape: Int = 0
        var isClipOval: Boolean = false
        var clipBehavior: Int = 0
        var gradientType: String? = null
        var gradientColors: String? = null
        var gradientColorValues: List<NativelyColor>? = null
        var gradientStops: String? = null
        var shadows = ArrayList<ShadowConfig>()
        var imageCenterSlice: android.graphics.RectF? = null
        var imageUri: String? = null
        // DecorationImage without a centre slice defaults to BoxFit.scaleDown.
        var imageFit: Int = 6
        var imageRepeat: Int = 3
        var imageOpacity: Double = 1.0
        var imageScale: Double = 1.0
        var imageAlignment: Pair<Double, Double> = 0.0 to 0.0
        var backgroundBlendMode: Int? = null
        var isForeground: Boolean = false
        var rawTransformString: String? = null
        var transformAlignment: Pair<Double, Double>? = null
        var transformOrigin: Pair<Double, Double>? = null
        var transformHitTests: Boolean = true

        var bitmap: Bitmap? = null
        var imageError: String? = null
        internal var imageLoad: NativelyImageLoad? = null
        var imageSourceToken: String? = null
        var imageReported = false
        var imageErrorCode = "decode"
        var decorationDrawable: NativelyBoxDecorationDrawable? = null
    }

    private val nativeImageProperties = HashMap<Long, MutableMap<String, NativelyValue>>()
    private var managedImageAssetInFlight = false
    private val managedImageAssetWorker by lazy {
        ThreadPoolExecutor(0, 1, 5, TimeUnit.SECONDS, ArrayBlockingQueue(1)) { task ->
            Thread(task, "NativelyImageAsset").apply { isDaemon = true }
        }
    }

    val decorationStates = HashMap<Long, NodeDecorationState>()

    fun getDecorationState(nodeId: Long): NodeDecorationState? = decorationStates[nodeId]

    fun getOrCreateDecorationState(nodeId: Long): NodeDecorationState {
        return decorationStates.getOrPut(nodeId) { NodeDecorationState() }
    }

    /**
     * Externally owned platform container root view, held weakly or directly.
     */
    var rootView: NativelyViewGroup? = null
        set(value) {
            disposeEnvironmentObservers()
            field = value
            val id = mountedContentRoot
            if (id != null && value != null) {
                val view = registry[id]
                if (view != null) {
                    (view.parent as? ViewGroup)?.removeView(view)
                    value.addView(view)
                }
            }
            refreshMeasurementEnvironment()
        }

    var currentWindowInsets: WindowInsets? = null
    var lastEnvironmentSnapshot: NativelyEnvironmentSnapshot? = null
    private var imeActuallyVisible = false

    fun onWindowInsetsChanged(insets: WindowInsets) {
        currentWindowInsets = insets
        imeActuallyVisible = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            insets.isVisible(WindowInsets.Type.ime())
        } else {
            @Suppress("DEPRECATION")
            val transientBottom = insets.systemWindowInsetBottom - insets.stableInsetBottom
            transientBottom > 0
        }
        updateEnvironment()
    }

    fun sampleEnvironment(): NativelyEnvironmentSnapshot {
        ensureEnvironmentObservers()
        return sampleEnvironment(rootView)
    }

    private var observedContext: Context? = null
    private var environmentHandler: Handler? = null
    private var motionObserver: ContentObserver? = null
    private var powerReceiver: BroadcastReceiver? = null
    private var contrastListener: UiModeManager.ContrastChangeListener? = null
    private var durationListener: ValueAnimator.DurationScaleChangeListener? = null
    private var paletteObserver: ComponentCallbacks? = null
    private var systemColorSchemes: String? = null
    private var lastPublishedSystemColorSchemes: String? = null

    internal fun currentSystemColorSchemes(): String? {
        ensureEnvironmentObservers()
        return systemColorSchemes
    }

    private fun ensureEnvironmentObservers() {
        if (rootView == null || observedContext != null) return
        val context = contextProvider() ?: return
        val handler = Handler(Looper.getMainLooper())
        observedContext = context
        environmentHandler = handler
        systemColorSchemes = NativelySystemColors.read(context)
        if (systemColorSchemes != null) {
            paletteObserver = object : ComponentCallbacks {
                override fun onConfigurationChanged(configuration: Configuration) {
                    handler.post {
                        if (observedContext === context) {
                            systemColorSchemes = NativelySystemColors.read(context)
                            updateEnvironment()
                        }
                    }
                }

                override fun onLowMemory() = Unit
            }.also { context.applicationContext.registerComponentCallbacks(it) }
        }
        motionObserver = object : ContentObserver(handler) {
            override fun onChange(selfChange: Boolean) {
                // Let the platform animator's settings observer settle first.
                handler.post { if (observedContext != null) updateEnvironment() }
            }
        }.also { observer ->
            context.contentResolver.registerContentObserver(
                Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE), false, observer)
        }
        powerReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                handler.post { if (observedContext != null) updateEnvironment() }
            }
        }.also { receiver ->
            val filter = IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
            if (Build.VERSION.SDK_INT >= 33) context.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
            else context.registerReceiver(receiver, filter)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            durationListener = ValueAnimator.DurationScaleChangeListener {
                handler.post { if (observedContext != null) updateEnvironment() }
            }.also { ValueAnimator.registerDurationScaleChangeListener(it) }
        }
        if (Build.VERSION.SDK_INT >= 34) {
            contrastListener = UiModeManager.ContrastChangeListener { if (observedContext != null) updateEnvironment() }
                .also { context.getSystemService(UiModeManager::class.java)
                    ?.addContrastChangeListener(context.mainExecutor, it) }
        }
    }

    private fun disposeEnvironmentObservers() {
        val context = observedContext ?: return
        observedContext = null
        environmentHandler?.removeCallbacksAndMessages(null)
        environmentHandler = null
        paletteObserver?.let { context.applicationContext.unregisterComponentCallbacks(it) }
        paletteObserver = null
        systemColorSchemes = null
        lastPublishedSystemColorSchemes = null
        motionObserver?.let { context.contentResolver.unregisterContentObserver(it) }
        powerReceiver?.let { context.unregisterReceiver(it) }
        if (Build.VERSION.SDK_INT >= 33) durationListener?.let { ValueAnimator.unregisterDurationScaleChangeListener(it) }
        if (Build.VERSION.SDK_INT >= 34) contrastListener?.let {
            context.getSystemService(UiModeManager::class.java)?.removeContrastChangeListener(it)
        }
        motionObserver = null
        powerReceiver = null
        contrastListener = null
        durationListener = null
        observedContext = null
    }

    // Presentation containers share the window-edge intersection mapping without
    // replacing the application root or updating its environment cache.
    internal fun sampleEnvironment(view: View?, contentViewport: android.graphics.Rect? = null): NativelyEnvironmentSnapshot {
        val d = density.toDouble().coerceAtLeast(1.0)
        val w = if (view != null && view.width > 0) (contentViewport?.width() ?: view.width).toDouble() / d else 0.0
        val h = if (view != null && view.height > 0) (contentViewport?.height() ?: view.height).toDouble() / d else 0.0

        var pLeft = 0.0
        var pTop = 0.0
        var pRight = 0.0
        var pBottom = 0.0

        var vpLeft = 0.0
        var vpTop = 0.0
        var vpRight = 0.0
        var vpBottom = 0.0

        var viLeft = 0.0
        var viTop = 0.0
        var viRight = 0.0
        var viBottom = 0.0

        var sgLeft = 0.0
        var sgTop = 0.0
        var sgRight = 0.0
        var sgBottom = 0.0

        // A dialog has its own window/inset dispatch. The application's cached
        // insets must not supersede that window's actual IME state.
        val insets = if (view?.rootView === rootView?.rootView) currentWindowInsets ?: view?.rootWindowInsets
            else view?.rootWindowInsets
        if (insets != null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val systemBars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                vpLeft = systemBars.left.toDouble() / d
                vpTop = systemBars.top.toDouble() / d
                vpRight = systemBars.right.toDouble() / d
                vpBottom = systemBars.bottom.toDouble() / d

                val ime = insets.getInsets(WindowInsets.Type.ime())
                viLeft = ime.left.toDouble() / d
                viTop = ime.top.toDouble() / d
                viRight = ime.right.toDouble() / d
                viBottom = ime.bottom.toDouble() / d

                val systemGestures = insets.getInsets(WindowInsets.Type.systemGestures())
                sgLeft = systemGestures.left.toDouble() / d
                sgTop = systemGestures.top.toDouble() / d
                sgRight = systemGestures.right.toDouble() / d
                sgBottom = systemGestures.bottom.toDouble() / d

                pLeft = Math.max(0.0, vpLeft - viLeft)
                pTop = Math.max(0.0, vpTop - viTop)
                pRight = Math.max(0.0, vpRight - viRight)
                pBottom = Math.max(0.0, vpBottom - viBottom)
            } else {
                @Suppress("DEPRECATION")
                val currentLeft = insets.systemWindowInsetLeft.toDouble() / d
                @Suppress("DEPRECATION")
                val currentTop = insets.systemWindowInsetTop.toDouble() / d
                @Suppress("DEPRECATION")
                val currentRight = insets.systemWindowInsetRight.toDouble() / d
                @Suppress("DEPRECATION")
                val currentBottom = insets.systemWindowInsetBottom.toDouble() / d

                @Suppress("DEPRECATION")
                val stableLeft = insets.stableInsetLeft.toDouble() / d
                @Suppress("DEPRECATION")
                val stableTop = insets.stableInsetTop.toDouble() / d
                @Suppress("DEPRECATION")
                val stableRight = insets.stableInsetRight.toDouble() / d
                @Suppress("DEPRECATION")
                val stableBottom = insets.stableInsetBottom.toDouble() / d

                var cutoutLeft = 0.0
                var cutoutTop = 0.0
                var cutoutRight = 0.0
                var cutoutBottom = 0.0
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val cutout = insets.displayCutout
                    if (cutout != null) {
                        cutoutLeft = cutout.safeInsetLeft.toDouble() / d
                        cutoutTop = cutout.safeInsetTop.toDouble() / d
                        cutoutRight = cutout.safeInsetRight.toDouble() / d
                        cutoutBottom = cutout.safeInsetBottom.toDouble() / d
                    }
                }

                vpLeft = Math.max(stableLeft, cutoutLeft)
                vpTop = Math.max(stableTop, cutoutTop)
                vpRight = Math.max(stableRight, cutoutRight)
                vpBottom = Math.max(stableBottom, cutoutBottom)

                // Legacy WindowInsets does not expose Type.ime(). A system
                // window inset that grows beyond the persistent stable/cutout
                // inset is treated as transient full-edge obstruction.
                viLeft = if (currentLeft > vpLeft) currentLeft else 0.0
                viTop = if (currentTop > vpTop) currentTop else 0.0
                viRight = if (currentRight > vpRight) currentRight else 0.0
                viBottom = if (currentBottom > vpBottom) currentBottom else 0.0

                pLeft = Math.max(0.0, vpLeft - viLeft)
                pTop = Math.max(0.0, vpTop - viTop)
                pRight = Math.max(0.0, vpRight - viRight)
                pBottom = Math.max(0.0, vpBottom - viBottom)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    @Suppress("DEPRECATION")
                    val systemGestures = insets.systemGestureInsets
                    sgLeft = systemGestures.left.toDouble() / d
                    sgTop = systemGestures.top.toDouble() / d
                    sgRight = systemGestures.right.toDouble() / d
                    sgBottom = systemGestures.bottom.toDouble() / d
                }
            }
        }

        // WindowInsets describe window-edge regions, not padding already consumed by
        // an enclosing native container. Intersect each region with this viewport.
        if (view != null && insets != null) {
            val window = view.rootView
            val origin = IntArray(2)
            val windowOrigin = IntArray(2)
            view.getLocationInWindow(origin)
            window.getLocationInWindow(windowOrigin)
            val left = (origin[0] - windowOrigin[0] + (contentViewport?.left ?: 0)).toDouble() / d
            val top = (origin[1] - windowOrigin[1] + (contentViewport?.top ?: 0)).toDouble() / d
            val right = left + w
            val bottom = top + h
            val windowWidth = window.width.toDouble() / d
            val windowHeight = window.height.toDouble() / d
            fun overlap(start: Double, end: Double, edgeStart: Double, edgeEnd: Double): Double =
                maxOf(0.0, minOf(end, edgeEnd) - maxOf(start, edgeStart))
            val intersectsX = overlap(left, right, 0.0, windowWidth) > 0.0
            val intersectsY = overlap(top, bottom, 0.0, windowHeight) > 0.0
            fun localLeft(size: Double) = if (intersectsY) overlap(left, right, 0.0, minOf(size, windowWidth)) else 0.0
            fun localTop(size: Double) = if (intersectsX) overlap(top, bottom, 0.0, minOf(size, windowHeight)) else 0.0
            fun localRight(size: Double) = if (intersectsY) overlap(left, right, maxOf(0.0, windowWidth - size), windowWidth) else 0.0
            fun localBottom(size: Double) = if (intersectsX) overlap(top, bottom, maxOf(0.0, windowHeight - size), windowHeight) else 0.0
            vpLeft = localLeft(vpLeft)
            vpTop = localTop(vpTop)
            vpRight = localRight(vpRight)
            vpBottom = localBottom(vpBottom)
            viLeft = localLeft(viLeft)
            viTop = localTop(viTop)
            viRight = localRight(viRight)
            viBottom = localBottom(viBottom)
            sgLeft = localLeft(sgLeft)
            sgTop = localTop(sgTop)
            sgRight = localRight(sgRight)
            sgBottom = localBottom(sgBottom)
            pLeft = maxOf(0.0, vpLeft - viLeft)
            pTop = maxOf(0.0, vpTop - viTop)
            pRight = maxOf(0.0, vpRight - viRight)
            pBottom = maxOf(0.0, vpBottom - viBottom)
        }

        val orientation = if (w > h) 1 else 0
        val textDir = if (view?.layoutDirection == View.LAYOUT_DIRECTION_RTL) 0 else 1
        val configuredTextScale = contextProvider()?.resources?.configuration?.fontScale?.toDouble() ?: 1.0
        val textScale = if (configuredTextScale.isFinite() && configuredTextScale > 0.0) configuredTextScale else 1.0

        val context = contextProvider()
        val night = context?.resources?.configuration?.uiMode?.and(Configuration.UI_MODE_NIGHT_MASK)
        val brightnessAvailable = night == Configuration.UI_MODE_NIGHT_NO || night == Configuration.UI_MODE_NIGHT_YES
        val brightness = if (night == Configuration.UI_MODE_NIGHT_NO) 1 else 0
        val contrastManager = if (Build.VERSION.SDK_INT >= 34) context?.getSystemService(UiModeManager::class.java) else null
        val contrast = if (Build.VERSION.SDK_INT >= 34) contrastManager?.contrast?.let { it > 0f } ?: false else false
        var motionAvailable = context != null
        val disabled = if (context == null) false else if (Build.VERSION.SDK_INT >= 26) {
            !ValueAnimator.areAnimatorsEnabled()
        } else try {
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        } catch (_: SecurityException) {
            motionAvailable = false
            false
        }

        return NativelyEnvironmentSnapshot(
            logicalWidth = w,
            logicalHeight = h,
            devicePixelRatio = d,
            paddingLeft = pLeft,
            paddingTop = pTop,
            paddingRight = pRight,
            paddingBottom = pBottom,
            viewPaddingLeft = vpLeft,
            viewPaddingTop = vpTop,
            viewPaddingRight = vpRight,
            viewPaddingBottom = vpBottom,
            viewInsetsLeft = viLeft,
            viewInsetsTop = viTop,
            viewInsetsRight = viRight,
            viewInsetsBottom = viBottom,
            systemGestureInsetsLeft = sgLeft,
            systemGestureInsetsTop = sgTop,
            systemGestureInsetsRight = sgRight,
            systemGestureInsetsBottom = sgBottom,
            textScaleFactor = textScale,
            orientation = orientation,
            textDirection = textDir,
            platformBrightness = brightness,
            highContrast = contrast,
            disableAnimations = disabled,
            appearanceAvailability = (if (brightnessAvailable) 1 else 0) or
                (if (contrastManager != null) 2 else 0) or (if (motionAvailable) 4 else 0)
        )
    }

    fun updateEnvironment(): Boolean {
        return updateEnvironment(forceMeasurementContext = false)
    }

    internal fun refreshMeasurementEnvironment(): Boolean {
        return updateEnvironment(forceMeasurementContext = true)
    }

    private fun updateEnvironment(forceMeasurementContext: Boolean): Boolean {
        val snapshot = sampleEnvironment()
        if (snapshot.logicalWidth <= 0.0 || snapshot.logicalHeight <= 0.0) {
            // Transient detach/unmeasured states are not valid Dart viewport
            // snapshots. Do not cache them, so the next measured state still
            // dispatches even if other fields are unchanged.
            return false
        }
        if (!imeActuallyVisible) {
            registry.values.forEach { view ->
                (view as? NativelyScrollView)?.clearKeyboardRangeWhenHidden()
            }
        }
        if (!forceMeasurementContext && lastEnvironmentSnapshot == snapshot &&
            lastPublishedSystemColorSchemes == systemColorSchemes) {
            return false
        }
        if (lastEnvironmentSnapshot?.platformBrightness != snapshot.platformBrightness ||
            lastEnvironmentSnapshot?.highContrast != snapshot.highContrast) {
            val appearanceReference by lazy {
                context?.let(NativelyListTile::create)
            }
            registry.forEach { (id, view) ->
                val textView = when (view) {
                    is NativelyParagraph -> view.textView
                    is Button -> null
                    is TextView -> view
                    else -> null
                }
                if (textView != null && textStyles[id]?.colorOverridden != true) {
                    textView.setTextColor(currentTextColors(textView))
                }
                if (view is NativelyEditText) {
                    // Explicit hint spans remain authoritative over this native
                    // state list; updating appearance never replaces the Editable.
                    view.setHintTextColor(currentTextColors(view, android.R.attr.textColorHint))
                    getOrCreateDecorationState(id)
                    applyDecoration(view, id)
                }
                if (view is NativelyAppBar) {
                    applyAppBarDefaults(id, view.toolbar)
                    view.refreshTheme(liveMaterialTheme(view.context))
                }
                if (view is NativelyGlassSurface) {
                    view.updateTone(glassSurfaceTone(view.context), snapshot.highContrast)
                }
                if (decorationStates[id]?.groupedSectionList == true) {
                    applyDecoration(view, id)
                }
                if (view is NativelyListTile) {
                    appearanceReference?.let(view::refreshAppearance)
                }
            }
            registry.values.filterIsInstance<NativelyAppBarEnvelope>().forEach {
                it.refreshTheme(liveMaterialTheme(it.context))
            }
            registry.values.filterIsInstance<NativelyAppBarSearch>().forEach {
                it.apply(it.properties, liveMaterialTheme(it.context))
            }
        }
        refreshAdaptiveColorPaint()
        lastEnvironmentSnapshot = snapshot
        lastPublishedSystemColorSchemes = systemColorSchemes
        val bytes = snapshot.encodeRoot()
        eventDispatcher?.invoke(0L, "__natively_environment__", bytes)
        return true
    }

    /** Re-resolve retained paint using native configuration, without a Dart commit. */
    internal fun refreshAdaptiveColorPaint() {
        for ((id, view) in registry.toMap()) {
            val retained = platformNodes[id]?.adaptivePaint.orEmpty()
            val adaptive = retained.filterValues(NativelyColor::hasAndroidSource)
            if (adaptive.isEmpty()) continue
            view.context.theme.rebase()
            if (view is NativelyAppBar) {
                view.applyTheme((retained["nativeTheme"] as? NativelyValue.StringValue)?.let {
                    NativelyThemePalette.decode(it.value, view.context)
                }, NativelyAppBarPaint.from(configuredButtonProperties[id].orEmpty(), view.context))
                applyAppBarDefaults(id, view.toolbar)
                continue
            }
            if (view is NativelyAppBarSearch) { view.refreshAdaptiveColorPaint(); continue }
            if (view is NativelyCircularProgress) { view.refreshAdaptiveColorPaint(); continue }
            if (view is MaterialButton && id in configuredButtonProperties) {
                val input = NativelyMeasurementHost.buttonConfiguration(view.context, configuredButtonProperties.getValue(id))
                val template = NativelyMeasurementHost.makeConfiguredButton(view.context, input)
                NativelyMeasurementHost.applyConfiguredButton(view, template,
                    foregroundChanged = true, backgroundChanged = true, overlayChanged = true,
                    resourceChanged = false, contentChanged = false, iconChanged = true, strokeChanged = true)
                continue
            }
            for ((name, value) in adaptive) {
                if (name == "nativeTheme") {
                    val theme = (value as? NativelyValue.StringValue)?.let { NativelyThemePalette.decode(it.value, view.context) }
                    when (view) {
                        is NativelyNavigationBar -> view.applyTheme(theme)
                        is NativelyTabShell -> view.applyTheme(theme)
                        is NativelyViewGroup -> {
                            view.stockAlertTheme = theme
                            pageNavigators.values.forEach { it.updateStockAlertAppearance(id) }
                        }
                    }
                } else applyProperty(view, id, name, value)
            }
            view.invalidate()
        }
    }

    /** Readiness follows the currently attached platform container. */
    val isHostReady: Boolean
        get() = rootView != null

    private var explicitDensity: Float? = null

    /**
     * Screen density for converting Dart logical units (dp) to device pixels.
     */
    var density: Float
        get() = explicitDensity ?: (contextProvider()?.resources?.displayMetrics?.density ?: 1.0f)
        set(value) {
            explicitDensity = value
        }

    /**
     * Currently mounted logical content root.
     */
    var mountedContentRoot: Long? = null
        private set

    /**
     * Event dispatcher callback into C++/Dart runtime:
     * (nodeId: Long, eventType: String, payload: ByteArray?) -> Unit
     */
    var eventDispatcher: ((Long, String, ByteArray?) -> Unit)? = null

    private var runtimeFrameScheduled = false
    private val runtimeFrameCallback = Choreographer.FrameCallback { frameTimeNanos ->
        runtimeFrameScheduled = false
        val dispatch = eventDispatcher ?: return@FrameCallback
        val timestamp = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        timestamp.putLong(frameTimeNanos / 1_000L)
        dispatch(0L, "__natively_runtime_frame__", timestamp.array())
    }

    private val decoder = NativelyWireDecoder()

    // -------------------------------------------------------------------------
    // Content Root Mounting
    // -------------------------------------------------------------------------

    fun mountContentRoot(nodeId: Long): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }
        val view = registry[nodeId] ?: return NativelyWireError.UNKNOWN_NODE_ID
        if (nodeParents[nodeId] != null) {
            return NativelyWireError.INVALID_PARENT
        }
        // Presentation ownership is not a logical node-parent edge. A staged
        // or detached exit root remains reserved until navigation releases it.
        if (pageNavigators.values.any { nodeId in it.ownedRoots }) {
            return NativelyWireError.INVALID_PARENT
        }

        val previous = mountedContentRoot
        if (previous != null && previous != nodeId) {
            val prevView = registry[previous]
            (prevView?.parent as? ViewGroup)?.removeView(prevView)
        }
        mountedContentRoot = nodeId

        val root = rootView
        if (root != null) {
            (view.parent as? ViewGroup)?.removeView(view)
            root.addView(view)
        }
        return NativelyWireError.OK
    }

    // -------------------------------------------------------------------------
    // Mutation Application (Two-Phase Commit)
    // -------------------------------------------------------------------------

    fun applyMutations(buffer: ByteBuffer): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }

        val commands: List<NativelyCommand>
        try {
            commands = decoder.decode(buffer)
        } catch (e: NativelyWireException) {
            return e.error
        } catch (e: Exception) {
            return NativelyWireError.TRUNCATED_BUFFER
        }

        val stages = commands.filterIsInstance<NativelyCommand.PublicationStage>()
        if (stages.isNotEmpty()) {
            if (commands.size != 1) return NativelyWireError.INVALID_PUBLICATION
            return applyPublicationStage(stages.single())
        }
        val publishes = commands.filterIsInstance<NativelyCommand.PublicationPublish>()
        if (publishes.isNotEmpty()) {
            if (commands.size != 1) return NativelyWireError.INVALID_PUBLICATION
            return applyPublicationPublish(publishes.single())
        }
        val aborts = commands.filterIsInstance<NativelyCommand.PublicationAbort>()
        if (aborts.isNotEmpty()) {
            if (commands.size != 1) return NativelyWireError.INVALID_PUBLICATION
            return applyPublicationAbort(aborts.single())
        }
        val queries = commands.filterIsInstance<NativelyCommand.PublicationQueryStatus>()
        if (queries.isNotEmpty()) {
            if (commands.size != 1) return NativelyWireError.INVALID_PUBLICATION
            return applyPublicationQuery(queries.single())
        }
        return applyDecodedMutations(commands)
    }

    private fun applyDecodedMutations(
        commands: List<NativelyCommand>,
        stagingBoundary: Long? = null,
        publishingBoundary: Long? = null,
        validateOnly: Boolean = false
    ): NativelyWireError {

        if (commands.filterIsInstance<NativelyCommand.Navigation>().any { navigation ->
                navigation.command.edits.any { edit ->
                    edit.incoming?.sheetOptions?.isRepresentableAtDensity(context?.resources?.displayMetrics?.density
                        ?: return NativelyWireError.HOST_NOT_READY) == false
                }
            }) return NativelyWireError.INVALID_NAVIGATION

        val admission = validatePublicationAdmission(commands, stagingBoundary, publishingBoundary)
        if (admission != NativelyWireError.OK) return admission

        // Shadow state for Phase A validation
        val shadowNodes = HashSet(platformNodes.keys)
        val shadowPassiveText = HashSet<Long>()
        val shadowTypes = HashMap<Long, String>()
        val shadowHostedGlyphs = HashSet<Long>()
        val shadowProgress = LinkedHashMap<Long, MutableMap<String, NativelyValue>>()
        val shadowTileSlots = HashMap<Long, NativelyListTile.ChildSlots>()
        val shadowTileChildRoles = HashMap<Long, Int>()
        val shadowPreferred = LinkedHashMap<Long, Array<Double?>>()
        val shadowSearch = LinkedHashMap<Long, MutableMap<String, NativelyValue>>()
        val shadowTabPanes = LinkedHashMap<Long, List<Long>>()

        // Snapshot the authoritative registry once. Iterating its View
        // projection materializes a filtered key snapshot on each traversal.
        for ((id, node) in platformNodes) {
            if (node is PlatformNode.NativeItem) {
                shadowTypes[id] = "AppBarIconButton"
                continue
            }
            val view = (node as PlatformNode.NativeView).view
            if (view is NativelySelectableTextView && !view.isTextSelectable) shadowPassiveText.add(id)
            if (view is NativelyLabel && view.hostedGlyph != null) shadowHostedGlyphs.add(id)
            if (view is NativelyViewGroup) {
                shadowPreferred[id] = arrayOf(view.hostedPreferredWidth, view.hostedPreferredHeight)
                view.listTileChildSlot?.let { shadowTileChildRoles[id] = it }
            }

            shadowTypes[id] = when (view) {
                is NativelySwitch -> "NativeSwitch"
                is NativelySlider -> "NativeSlider"
                is NativelyLinearProgress -> "NativeLinearProgress"
                is NativelySegmentedButton -> "NativeSegmentedButton"
                is NativelyRefreshViewport -> "NativeRefreshIndicator"
                is TextView -> when {
                    view is Button -> "UIButton"
                    view is NativelySelectableTextView -> "UITextView"
                    view is NativelyEditText -> "UITextField"
                    else -> "UILabel"
                }
                is NativelyParagraph -> "NativeParagraph"
                is NativelyListTile -> {
                    shadowTileSlots[id] = view.childSlots
                    "NativeListTile"
                }
                is NativelyImageView -> "UIImageView"
                is NativelyAppBar -> "AppBar"
                is NativelyCircularProgress -> {
                    shadowProgress[id] = HashMap(view.properties)
                    "NativeCircularProgress"
                }
                is NativelyAppBarSearch -> {
                    shadowSearch[id] = HashMap(view.properties)
                    "AppBarSearch"
                }
                is NativelyScrollView -> "UIScrollView"
                is NativelyAppBarEnvelope -> "AppBarEnvelope"
                is NativelyTabShell -> {
                    val panes = view.paneRoots
                    if (panes.isNotEmpty()) shadowTabPanes[id] = panes
                    "NavigationShell"
                }
                is NativelyNavigationBar -> "NavigationBar"
                is NativelyGlassSurface -> "GlassContainer"
                else -> "UIView"
            }
        }
        configuredButtonProperties.forEach { (id, properties) ->
            if (shadowTypes[id] !in setOf("AppBar", "AppBarIconButton") && properties.containsKey("buttonFamily")) {
                shadowTypes[id] = if ((properties["buttonFamily"] as? NativelyValue.IntValue)?.value == 2L) "IconButton" else "TextButton"
            }
        }
        val shadowButtonProperties = configuredButtonProperties.mapValues { HashMap(it.value) }.toMutableMap()
        val shadowSegments = HashMap<Long, NativelySegmentedButton.Configuration>()
        val refreshScrollNesting = HashMap<Long, Boolean>()
        val changedButtons = LinkedHashSet<Long>()
        val buttonCreations = HashMap<Long, Int>()
        val deletedButtonCreations = HashMap<Int, Map<String, NativelyValue>>()
        val deletedButtonTypes = HashMap<Int, String?>()
        val shadowParents = HashMap(nodeParents)
        val shadowChildren = HashMap<Long, MutableList<Long>>()
        for ((id, list) in childrenMap) {
            shadowChildren[id] = ArrayList(list)
        }
        val shadowDecoration = HashMap<Long, MutableMap<String, NativelyValue>>()
        val shadowDecorationFrames = HashMap<Long, Pair<Double, Double>>()
        fun decorationProperties(id: Long): MutableMap<String, NativelyValue> =
            shadowDecoration.getOrPut(id) {
                val state = decorationStates[id]
                hashMapOf<String, NativelyValue>(
                    "imageFit" to NativelyValue.IntValue((state?.imageFit ?: 6).toLong()),
                    "imageRepeat" to NativelyValue.IntValue((state?.imageRepeat ?: 3).toLong()),
                    "imageScale" to NativelyValue.DoubleValue(state?.imageScale ?: 1.0)
                ).apply {
                    state?.imageUri?.let { put("imageUri", NativelyValue.StringValue(it)) }
                    state?.imageCenterSlice?.let {
                        put("imageCenterSlice", NativelyValue.StringValue("${it.left},${it.top},${it.right},${it.bottom}"))
                    }
                }
            }
        val shadowImages = nativeImageProperties.mapValues { HashMap(it.value) }.toMutableMap()
        val shadowEvents = HashSet(registeredEvents)
        val shadowArtwork = navigationArtwork.toMutableMap()
        val shadowArtworkSources = navigationArtworkSources.toMutableSet()
        val tabDestinationCounts = mutableMapOf<Long, Int>()
        val navigationRoots = pageNavigators.values.flatMap { it.ownedRoots }.toMutableSet()
        val navigationContainers = mutableSetOf<Long>()
        val navigatorIds = (pageNavigators.keys + commands.filterIsInstance<NativelyCommand.Navigation>()
            .map { it.command.identity.navigator }).toSet()
        navigatorIds.forEach { navigator ->
            var node: Long? = navigator.takeIf { it in registry }
            while (node != null && navigationContainers.add(node)) node = nodeParents[node]
        }
        val navigationReady = mutableMapOf<Long, MutableSet<Long>>()
        val navigationTransitions = mutableSetOf<Long>()
        // Acknowledgements release one settled transaction each (ADR-0023,
        // 2026-11-17); several may share a batch with one transition command.
        val navigationAcknowledgements = mutableSetOf<Pair<Long, Long>>()

        // ---------------------------------------------------------------------
        // Phase A: Validate complete batch against shadow state
        // ---------------------------------------------------------------------
        for ((commandIndex, cmd) in commands.withIndex()) {
            when (cmd) {
                is NativelyCommand.PublicationOpen -> Unit
                is NativelyCommand.PublicationStage -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationPublish -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationAbort -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationQueryStatus -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.Navigation -> {
                    val command = cmd.command
                    val owner = pageNavigators[command.identity.navigator]
                    val navigator = command.identity.navigator
                    try {
                        if (command.action in listOf(1, 3, 6, 7) && !navigationTransitions.add(navigator))
                            return NativelyWireError.INVALID_NAVIGATION
                        if (command.action == 4 &&
                            !navigationAcknowledgements.add(navigator to command.identity.transaction))
                            return NativelyWireError.INVALID_NAVIGATION
                        if (command.action == 1) {
                            if (owner == null) {
                                val activity = context as? androidx.fragment.app.FragmentActivity
                                    ?: return NativelyWireError.NAVIGATION_UNAVAILABLE
                                val container = registry[navigator] as? NativelyViewGroup
                                    ?: return NativelyWireError.NAVIGATION_UNAVAILABLE
                                if (!container.isAttachedToWindow || activity.isDestroyed ||
                                    deferredInitialNavigation.containsKey(navigator) ||
                                    container.rootView !== activity.window.decorView.rootView)
                                    return NativelyWireError.NAVIGATION_UNAVAILABLE
                                if (command.identity.epoch != navigationEpoch || navigationEpoch == 0L ||
                                    command.identity.transaction % 2L != 1L ||
                                    shadowChildren[navigator]?.isNotEmpty() == true || container.childCount != 0)
                                    return NativelyWireError.INVALID_NAVIGATION
                                val desired = command.project(emptyList(), 0, { it in shadowNodes })
                                if (desired.dropLast(1).any { it.kind != 0 } ||
                                    desired.any {
                                        it.root in navigationContainers ||
                                            it.root in navigationRoots ||
                                            shadowParents[it.root] != null ||
                                            registry[it.root]?.parent != null
                                    })
                                    return NativelyWireError.INVALID_NAVIGATION
                                navigationRoots.addAll(desired.map { it.root })
                            } else owner.projectPreparation(command, { it in shadowNodes },
                                { it !in navigationRoots && shadowParents[it] == null && registry[it]?.parent == null })
                                ?.forEach { navigationRoots.add(it.root) }
                        } else {
                            if (owner == null) {
                                val prior = retiredNavigators[navigator]
                                if (prior == null || (command.action == 6 && prior.first != command) ||
                                    (command.action != 6 && command.action != 5) ||
                                    command.identity != prior.first.identity)
                                    return NativelyWireError.NAVIGATION_UNAVAILABLE
                                continue
                            }
                            if (!owner.acceptsControl(command, navigationReady[navigator] ?: emptySet()))
                                return NativelyWireError.INVALID_NAVIGATION
                            if (command.action == 2) {
                                val root = owner.rootForPresentation(command.presentation) ?: return NativelyWireError.INVALID_NAVIGATION
                                if (root !in shadowNodes || shadowParents[root] != null) return NativelyWireError.INVALID_PARENT
                                navigationReady.getOrPut(navigator) { mutableSetOf() }.add(command.presentation)
                            }
                            if (command.action == 4) navigationRoots.removeAll(owner.releasableRoots(command) ?: emptySet())
                        }
                    } catch (error: NativelyWireException) {
                        return error.error
                    } catch (error: IllegalArgumentException) {
                        return NativelyWireError.INVALID_NAVIGATION
                    } catch (error: IllegalStateException) {
                        return NativelyWireError.INVALID_NAVIGATION
                    }
                }
                is NativelyCommand.CreateNode -> {
                    val type = cmd.type
                    if (!isSupportedViewType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.DUPLICATE_NODE_ID
                    }
                    shadowNodes.add(cmd.id)
                    shadowPassiveText.remove(cmd.id)
                    if (type == "UIView") shadowPreferred[cmd.id] = arrayOf(null, null)
                    shadowTypes[cmd.id] = type
                    if (type == "AppBarSearch") shadowSearch[cmd.id] = HashMap()
                    if (type == "NativeSegmentedButton") shadowSegments[cmd.id] = NativelySegmentedButton.Configuration()
                    shadowChildren[cmd.id] = ArrayList()
                    if (type in setOf("UIButton", "TextButton", "IconButton", "AppBarIconButton", "AppBar")) {
                        shadowButtonProperties[cmd.id] = HashMap()
                        changedButtons.add(cmd.id)
                        buttonCreations[cmd.id] = commandIndex
                    }
                }

                is NativelyCommand.DeleteNode -> {
                    shadowArtwork.remove(cmd.id)
                    shadowArtworkSources.remove(cmd.id)
                    tabDestinationCounts.remove(cmd.id)
                    if (cmd.id in navigationRoots || cmd.id in navigationContainers) return NativelyWireError.INVALID_PARENT
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.id] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if ((shadowChildren[cmd.id] ?: emptyList()).isNotEmpty()) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowEvents.any { it.nodeId == cmd.id }) {
                        return NativelyWireError.ACTIVE_EVENT_REGISTRATIONS
                    }
                    val deletedType = shadowTypes[cmd.id]
                    shadowImages.remove(cmd.id)
                    shadowNodes.remove(cmd.id)
                    shadowPreferred.remove(cmd.id)
                    shadowTypes.remove(cmd.id)
                    shadowChildren.remove(cmd.id)
                    shadowTileSlots.remove(cmd.id)
                    shadowTileChildRoles.remove(cmd.id)
                    buttonCreations.remove(cmd.id)?.let { creation ->
                        shadowButtonProperties[cmd.id]?.let {
                            deletedButtonCreations[creation] = it
                            deletedButtonTypes[creation] = deletedType
                        }
                    }
                    shadowButtonProperties.remove(cmd.id)
                    shadowSearch.remove(cmd.id)
                    shadowSegments.remove(cmd.id)
                    shadowTabPanes.remove(cmd.id)
                    changedButtons.remove(cmd.id)
                }

                is NativelyCommand.InsertChild -> {
                    if (cmd.parentId in navigatorIds) return NativelyWireError.INVALID_PARENT
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || (!isContainerType(parentType) && parentType != "NativeListTile")) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    // An AppBar envelope holds exactly one AppBar and one body.
                    if (parentType == "AppBarEnvelope") {
                        val siblings = shadowChildren[cmd.parentId].orEmpty()
                        val isBar = shadowTypes[cmd.childId] == "AppBar"
                        if (siblings.size >= 2 ||
                            siblings.any { (shadowTypes[it] == "AppBar") == isBar }
                        ) {
                            return NativelyWireError.INVALID_PARENT
                        }
                    }
                    if (parentType == "NativeRefreshIndicator" &&
                        (shadowTypes[cmd.childId]?.let(::isScrollType) != true ||
                            !shadowChildren[cmd.parentId].isNullOrEmpty() || cmd.index != 0)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    // Validate against earlier operations in this batch as well
                    // as the committed hierarchy before touching Android Views.
                    var ancestor: Long? = cmd.parentId
                    while (ancestor != null) {
                        if (ancestor == cmd.childId) {
                            return NativelyWireError.INVALID_PARENT
                        }
                        ancestor = shadowParents[ancestor]
                    }
                    val list = shadowChildren[cmd.parentId] ?: ArrayList()
                    if (list.contains(cmd.childId) || cmd.index < 0 || cmd.index > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.index, cmd.childId)
                    shadowChildren[cmd.parentId] = list
                    shadowParents[cmd.childId] = cmd.parentId
                }

                is NativelyCommand.RemoveChild -> {
                    if (cmd.childId in navigationContainers) return NativelyWireError.INVALID_PARENT
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    if (!list.remove(cmd.childId)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    shadowParents.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || (!isContainerType(parentType) && parentType != "NativeListTile")) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    val oldIndex = list.indexOf(cmd.childId)
                    if (oldIndex == -1) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    list.removeAt(oldIndex)
                    if (cmd.newIndex < 0 || cmd.newIndex > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    shadowDecorationFrames[cmd.id] = cmd.width to cmd.height
                    if (decorationStates[cmd.id]?.imageCenterSlice != null) decorationProperties(cmd.id)
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowTypes[cmd.id] == "AppBarIconButton" || !cmd.x.isFinite() || !cmd.y.isFinite() || !cmd.width.isFinite() || !cmd.height.isFinite() ||
                        cmd.width < 0.0 || cmd.height < 0.0) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                }

                is NativelyCommand.SetProperty -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (cmd.name == "listTile") {
                        if (type != "NativeListTile" || cmd.value !is NativelyValue.StringValue) {
                            return NativelyWireError.INVALID_PROPERTY_TYPE
                        }
                        val context = contextProvider() ?: return NativelyWireError.HOST_NOT_READY
                        val row = NativelyListTile.Configuration.decode(context, cmd.value.value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        shadowTileSlots[cmd.id] = row.childSlots
                    } else if (cmd.name == "listTileChildSlot") {
                        val role = (cmd.value as? NativelyValue.IntValue)?.value
                        if (type != "UIView" || role == null || role !in 0L..1L) return NativelyWireError.INVALID_PROPERTY_TYPE
                        val value = role.toInt()
                        val previous = shadowTileChildRoles.put(cmd.id, value)
                        if (previous != null && previous != value) return NativelyWireError.INVALID_PROPERTY_TYPE
                    } else if (!validatePropertyType(type, cmd.name, cmd.value)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    if (cmd.name == "contentScrollView" && type != null && isScrollType(type)) {
                        refreshScrollNesting[cmd.id] = cmd.value == NativelyValue.BoolValue(true)
                    }
                    if (type == "NativeSegmentedButton" && (cmd.name == "segmentDescriptor" || cmd.name == "segmentSelection")) {
                        val prior = shadowSegments[cmd.id] ?: (registry[cmd.id] as? NativelySegmentedButton)?.configuration
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        shadowSegments[cmd.id] = prior.update(cmd.name, cmd.value)
                    }
                    if (cmd.name == "navigationArtwork") {
                        if (type == "UIView") {
                            shadowArtworkSources.add(cmd.id)
                        } else {
                            val associations = NativelyTabArtwork.decode(cmd.value) ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                            if (associations.isEmpty()) shadowArtwork.remove(cmd.id)
                            else shadowArtwork[cmd.id] = associations
                        }
                    }
                    if (cmd.name == "navigationBar") {
                        val context = contextProvider() ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        val configuration = NativelyNavigationBar.decode(context, (cmd.value as NativelyValue.StringValue).value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        tabDestinationCounts[cmd.id] = configuration.destinations.size
                    }
                    if (cmd.name == "navigationShell") {
                        val context = contextProvider() ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        val configuration = NativelyTabShell.decode(context, (cmd.value as NativelyValue.StringValue).value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        tabDestinationCounts[cmd.id] = configuration.destinations.size
                        val roots = configuration.destinations.map { it.root }
                        val own = shadowTabPanes[cmd.id]
                        if ((own != null && own != roots) ||
                            roots.any { shadowTypes[it] != "UIView" || shadowParents[it] != null }) {
                            return NativelyWireError.INVALID_PARENT
                        }
                        shadowTabPanes[cmd.id] = roots
                    }
                    if (cmd.name == "hidden") continue
                    if (cmd.name == "interactiveSelectionEnabled" && type == "UITextView") {
                        if (cmd.value == NativelyValue.BoolValue(false)) shadowPassiveText.add(cmd.id)
                        else shadowPassiveText.remove(cmd.id)
                    }
                    if (cmd.name == "hostedButtonGlyph") {
                        if (cmd.value is NativelyValue.NullValue) shadowHostedGlyphs.remove(cmd.id)
                        else shadowHostedGlyphs.add(cmd.id)
                    }
                    if (cmd.name in setOf("imageUri", "imageFit", "imageRepeat", "imageScale", "imageCenterSlice")) {
                        val properties = decorationProperties(cmd.id)
                        if (cmd.value is NativelyValue.NullValue) properties.remove(cmd.name)
                        else properties[cmd.name] = cmd.value
                    }
                    if (cmd.name in setOf("imageSource", "imageOwner")) {
                        val properties = shadowImages.getOrPut(cmd.id) { HashMap() }
                        if (cmd.value is NativelyValue.NullValue) properties.remove(cmd.name) else properties[cmd.name] = cmd.value
                    }
                    if (cmd.name in setOf("hostedPreferredWidth", "hostedPreferredHeight")) {
                        shadowPreferred[cmd.id]?.set(if (cmd.name.endsWith("Width")) 0 else 1,
                            (cmd.value as? NativelyValue.DoubleValue)?.value)
                    }
                    if (type == "NativeCircularProgress") {
                        val properties = shadowProgress.getOrPut(cmd.id) { HashMap() }
                        if (cmd.value is NativelyValue.NullValue) properties.remove(cmd.name) else properties[cmd.name] = cmd.value
                    }
                    shadowSearch[cmd.id]?.let { properties ->
                        if (cmd.value is NativelyValue.NullValue) properties.remove(cmd.name)
                        else properties[cmd.name] = cmd.value
                    }
                    shadowButtonProperties[cmd.id]?.let { properties ->
                        if (cmd.value is NativelyValue.NullValue) properties.remove(cmd.name)
                        else properties[cmd.name] = cmd.value
                        changedButtons.add(cmd.id)
                    }
                }

                is NativelyCommand.RegisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.add(key)
                }

                is NativelyCommand.UnregisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (!shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.remove(key)
                }

                is NativelyCommand.ScrollTo -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (type == null || !isScrollType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (!cmd.offset.isFinite() || cmd.offset < 0.0) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                    if (cmd.animated && cmd.curveId > 4) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }

                is NativelyCommand.CorrectScrollOffset -> {
                    if (!shadowNodes.contains(cmd.id)) return NativelyWireError.UNKNOWN_NODE_ID
                    val type = shadowTypes[cmd.id]
                    if (type == null || !isScrollType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (!cmd.delta.isFinite()) return NativelyWireError.INVALID_GEOMETRY
                }

                is NativelyCommand.MenuActive -> {
                    if (shadowTypes[cmd.id] !in setOf("AppBarIconButton", "IconButton", "TextButton", "UIButton") || cmd.owner <= 0) return NativelyWireError.INVALID_PROPERTY_TYPE
                }
                is NativelyCommand.SearchActive -> {
                    if (shadowTypes[cmd.id] != "AppBarSearch") return NativelyWireError.INVALID_PROPERTY_TYPE
                }
                is NativelyCommand.EnsureVisible -> {
                    if (!shadowNodes.contains(cmd.id)) return NativelyWireError.UNKNOWN_NODE_ID
                    val type = shadowTypes[cmd.id]
                    if (type == null || !isScrollType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    val geometry = doubleArrayOf(
                        cmd.descendantX, cmd.descendantY,
                        cmd.descendantWidth, cmd.descendantHeight,
                        cmd.paddingLeft, cmd.paddingTop, cmd.paddingRight, cmd.paddingBottom,
                        cmd.viewportInsetLeft, cmd.viewportInsetTop,
                        cmd.viewportInsetRight, cmd.viewportInsetBottom
                    )
                    if (geometry.any { !it.isFinite() } ||
                        cmd.descendantWidth < 0.0 || cmd.descendantHeight < 0.0 ||
                        geometry.copyOfRange(4, 12).any { it < 0.0 }) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                    if (cmd.animated && cmd.curveId > 4) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }
            }
        }

        val tabPaneOwners = mutableMapOf<Long, Long>()
        for ((shell, panes) in shadowTabPanes) {
            for (pane in panes) {
                if (shadowTypes[pane] != "UIView" || shadowParents[pane] != null ||
                    pane in navigationRoots || tabPaneOwners.put(pane, shell) != null) {
                    return NativelyWireError.INVALID_PARENT
                }
            }
        }
        for (shell in shadowTabPanes.keys) {
            val ancestry = mutableSetOf<Long>()
            var node: Long? = shell
            while (node != null) {
                if (!ancestry.add(node)) return NativelyWireError.INVALID_PARENT
                node = shadowParents[node] ?: tabPaneOwners[node]
            }
        }

        for (id in shadowNodes) {
            if (shadowTypes[id] == "AppBarIconButton" &&
                (shadowTypes[shadowParents[id]] != "AppBar" || !shadowChildren[id].isNullOrEmpty())) {
                return NativelyWireError.INVALID_PARENT
            }
            if (shadowTypes[id] == "AppBar" && shadowChildren[id].orEmpty().any {
                    shadowTypes[it] !in setOf("AppBarIconButton", "AppBarSearch") }) return NativelyWireError.INVALID_PARENT
        }

        if (shadowSegments.values.any { !it.hasValidSelection }) return NativelyWireError.INVALID_PROPERTY_TYPE
        for ((id, type) in shadowTypes) {
            if (type != "NativeRefreshIndicator") continue
            val child = shadowChildren[id]?.singleOrNull() ?: return NativelyWireError.INVALID_PARENT
            val nested = refreshScrollNesting[child] ?: (registry[child] as? NativelyScrollView)?.isNestedScrollingEnabled
            if (nested == true) return NativelyWireError.INVALID_PARENT
        }
        for ((id, properties) in shadowSearch) {
            val parent = shadowParents[id]
            val result = (properties["resultsRoot"] as? NativelyValue.IntValue)?.value
            val ownerProperties = shadowButtonProperties[parent].orEmpty()
            val retainedSearch = registry[id] as? NativelyAppBarSearch
            if (retainedSearch != null && retainedSearch.properties["searchEntry"] != properties["searchEntry"])
                return NativelyWireError.INVALID_PROPERTY_TYPE
            if (properties["searchEntry"] !in listOf(NativelyValue.StringValue("icon"), NativelyValue.StringValue("none")) &&
                properties["searchPlacement"] == NativelyValue.StringValue("appBar") &&
                (ownerProperties["appBarTitleSize"] as? NativelyValue.IntValue)?.value in listOf(1L, 2L) &&
                (ownerProperties["appBarTitle.text"] as? NativelyValue.StringValue)?.value.isNullOrEmpty() &&
                !(ownerProperties["appBarSubtitle.text"] as? NativelyValue.StringValue)?.value.isNullOrEmpty())
                return NativelyWireError.INVALID_PROPERTY_TYPE
            if (shadowTypes[parent] != "AppBar" || shadowButtonProperties[parent]?.get("searchNode") != NativelyValue.IntValue(id) ||
                result == null || shadowTypes[result] != "UIView" || shadowParents[result] != null ||
                !shadowChildren[id].isNullOrEmpty() ||
                !NativelyAppBarSearch.validEditing(properties)) return NativelyWireError.INVALID_PROPERTY_TYPE
        }
        for ((id, properties) in shadowButtonProperties) if (shadowTypes[id] == "AppBar") {
            val search = (properties["searchNode"] as? NativelyValue.IntValue)?.value
            if (search != null && shadowParents[search] != id) return NativelyWireError.INVALID_PARENT
            val paddingCount = NativelyAppBarActionPadding.fields.count { properties[it] is NativelyValue.DoubleValue }
            val hasSpacing = paddingCount != 0 || properties["appBarTitleSpacing"] is NativelyValue.DoubleValue
            val titleSize = (properties["appBarTitleSize"] as? NativelyValue.IntValue)?.value ?: 0L
            if ((paddingCount != 0 && paddingCount != 4) || (hasSpacing && titleSize != 0L))
                return NativelyWireError.INVALID_PROPERTY_TYPE
            if ("appBarScaffoldInsets" in properties && (titleSize != 0L || "searchNode" in properties))
                return NativelyWireError.INVALID_PROPERTY_TYPE
        }

        try {
            val context = contextProvider() ?: return NativelyWireError.HOST_NOT_READY
            for (id in shadowNodes) if (shadowTypes[id] == "NativeCircularProgress") {
                if (!shadowChildren[id].isNullOrEmpty() || shadowEvents.any { it.nodeId == id }) return NativelyWireError.INVALID_PROPERTY_TYPE
                NativelyCircularProgress.validate(context, shadowProgress[id].orEmpty())
            }
        } catch (_: Exception) { return NativelyWireError.INVALID_PROPERTY_TYPE }

        val leadingItems = HashMap<Long, Long>()

        for (id in shadowNodes) if (shadowTypes[id] == "AppBar") {
            val leading = (shadowButtonProperties[id]?.get("appBarLeadingId") as? NativelyValue.IntValue)?.value
            if (leading != null) {
                if (leading <= 0 || leading !in shadowChildren[id].orEmpty()) return NativelyWireError.INVALID_PROPERTY_TYPE
                leadingItems[id] = leading
            }
        }

        val imageResult = validateProspectiveImages(
            shadowNodes, shadowTypes, shadowParents, shadowEvents,
            shadowImages, shadowDecoration, shadowDecorationFrames
        )
        if (imageResult != NativelyWireError.OK) return imageResult

        // Validate all root ownership and passivity against the final graph before native effects.
        val associations = HashMap<Long, Pair<Long, Int>>()
        val claimedRoots = HashSet<Long>()
        val interactiveRoots = HashSet<Long>()
        fun passive(id: Long, root: Long): Boolean =
            (isPassiveNativeContent(shadowTypes[id]) || id in shadowPassiveText) &&
            shadowEvents.none { it.nodeId == id && !(id == root && it.eventType == "hostedBounds") && !(it.eventType == "imageState" && shadowImages[id]?.get("imageSource") != null) } &&
            shadowChildren[id].orEmpty().all { passive(it, root) }
        for ((id, type) in shadowTypes) {
            if (type != "NativeListTile") continue
            val children = shadowChildren[id].orEmpty()
            val slots = shadowTileSlots[id] ?: NativelyListTile.ChildSlots()
            if (slots.tagged) {
                val roles = children.map { shadowTileChildRoles[it] }
                val expected = listOfNotNull(0.takeIf { slots.leading }, 1.takeIf { slots.trailing })
                if (roles.size != expected.size || roles.toSet() != expected.toSet() ||
                    children.any { shadowTypes[it] != "UIView" }) return NativelyWireError.INVALID_PARENT
            } else if (slots.leading) {
                val slot = children.singleOrNull() ?: return NativelyWireError.INVALID_PARENT
                if (shadowTypes[slot] != "UIView" || !passive(slot, slot)) return NativelyWireError.INVALID_PARENT
            } else if (children.isNotEmpty()) {
                return NativelyWireError.INVALID_PARENT
            }
        }
        if (shadowTileChildRoles.keys.any { shadowTileSlots[shadowParents[it]]?.tagged != true }) {
            return NativelyWireError.INVALID_PARENT
        }
        for ((id, properties) in shadowButtonProperties) {
            val title = shadowTypes[id] == "AppBar"
            val root = (properties[if (title) "appBarTitleRoot" else "hostedSubtreeRoot"] as? NativelyValue.IntValue)?.value
            val mode = if (title) 0 else (properties["hostedSubtreeMode"] as? NativelyValue.IntValue)?.value?.toInt()
            if (!title && ((root == null) != (mode == null))) return NativelyWireError.INVALID_PROPERTY_TYPE
            if (root == null) continue
            if (shadowTypes[root] != "UIView" || shadowParents[root] != null || !claimedRoots.add(root) ||
                !shadowEvents.contains(EventKey(root, "hostedBounds")) || !passive(root, root) ||
                shadowSearch.values.any { it["resultsRoot"] == NativelyValue.IntValue(root) }) return NativelyWireError.INVALID_PROPERTY_TYPE
            val preferred = shadowPreferred[root] ?: return NativelyWireError.INVALID_PROPERTY_TYPE
            if ((preferred[0] == null) != (preferred[1] == null)) return NativelyWireError.INVALID_PROPERTY_TYPE
            if (title) {
                if (properties.containsKey("appBarTitle.text") || properties.keys.any { it.startsWith("appBarSubtitle.") } ||
                    (properties["appBarTitleSize"] as? NativelyValue.IntValue)?.value?.let { it != 0L } == true)
                    return NativelyWireError.INVALID_PROPERTY_TYPE
            } else {
                if (shadowTypes[id] !in setOf("AppBarIconButton", "IconButton") || mode !in 0..1 || shadowTypes[id] == "IconButton" && mode != 1) return NativelyWireError.INVALID_PROPERTY_TYPE
                if (mode == 0) {
                    val leading = leadingItems[shadowParents[id]] == id
                    val status = properties["hostedStatusText"] as? NativelyValue.StringValue
                    if (properties.keys.any { it !in setOf("hostedSubtreeRoot", "hostedSubtreeMode", "hostedStatusText") } ||
                        (leading && status != null) || (!leading && (status == null || status.value.isBlank())) ||
                        shadowEvents.any { it.nodeId == id }) return NativelyWireError.INVALID_PROPERTY_TYPE
                } else if (properties.containsKey("hostedStatusText") || (shadowTypes[id] != "IconButton" && properties["buttonHostedControl"] != NativelyValue.IntValue(1)) ||
                    (properties["semanticsLabel"] as? NativelyValue.StringValue)?.value.isNullOrBlank() ||
                    properties.containsKey("textColor") || properties.containsKey("buttonIconColor") ||
                    properties.keys.any { it.startsWith("buttonIOSForeground") } ||
                    shadowEvents.contains(EventKey(id, "onLongPress"))) return NativelyWireError.INVALID_PROPERTY_TYPE
            }
            associations[id] = root to mode!!
            if (mode == 1) interactiveRoots.add(root)
        }
        if (shadowEvents.any { it.eventType == "hostedBounds" && it.nodeId !in claimedRoots }) return NativelyWireError.INVALID_PROPERTY_TYPE
        for (id in shadowHostedGlyphs) {
            if (id !in shadowNodes) continue
            var root = id
            while (shadowParents[root] != null) root = shadowParents.getValue(root)
            if (root !in interactiveRoots) return NativelyWireError.INVALID_PROPERTY_TYPE
        }

        // Prepare complete, detached descriptors and ordering before live changes.
        val context = contextProvider() ?: return NativelyWireError.HOST_NOT_READY
        val preparedButtons = HashMap<Long, Button>()
        val preparedDeletedCreations = HashMap<Int, MaterialButton>()
        val preparedMenus = HashMap<Long, NativelyNativeMenu>()
        val preparedItems = HashMap<Long, Pair<NativelyMeasurementHost.ButtonConfiguration, Drawable?>>()
        val itemOrders = HashMap<Long, Map<Long, Int>>()
        val hostedSizes = HashMap<Long, Pair<Double, Double>>()
        for ((owner, entries) in shadowArtwork) {
            val count = tabDestinationCounts[owner] ?: when (val view = registry[owner]) {
                is NativelyNavigationBar -> view.destinationCount
                is NativelyTabShell -> view.destinationCount
                else -> return NativelyWireError.INVALID_PARENT
            }
            for ((index, source) in entries) {
                if (index >= count || source !in shadowArtworkSources || shadowTypes[source] != "UIView" ||
                    shadowParents[source] != null || source == mountedContentRoot || source in navigationRoots ||
                    source in tabPaneOwners || shadowSearch.values.any { it["resultsRoot"] == NativelyValue.IntValue(source) } ||
                    shadowEvents.any { it.nodeId == source } || !claimedRoots.add(source) || !passive(source, source)) {
                    return NativelyWireError.INVALID_PARENT
                }
            }
        }
        val preparation = prepareDetachedControls(
            context, shadowNodes, shadowTypes, shadowButtonProperties, shadowEvents,
            changedButtons, associations, shadowPreferred, deletedButtonCreations,
            deletedButtonTypes, leadingItems, shadowChildren, preparedButtons,
            preparedDeletedCreations, preparedMenus, preparedItems, itemOrders, hostedSizes
        )
        if (preparation != NativelyWireError.OK) return preparation
        if (validateOnly) return NativelyWireError.OK

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live Android Views (committed)
        // ---------------------------------------------------------------------
        val currentDensity = density
        val scrollBatchNeedsRemap = LinkedHashMap<Long, Boolean>()
        val editingStateNodes = LinkedHashSet<Long>()
        val recyclePool = HashMap<String, ArrayDeque<View>>()
        // The property table also holds legacy UIButton menu metadata.
        val liveConfiguredButtons = configuredButtonProperties.entries
            .mapNotNullTo(mutableSetOf()) { (id, properties) ->
                id.takeIf { "buttonFamily" in properties }
            }
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0

        val commandResult = applyCommittedCommands(
            commands, context, currentDensity, stagingBoundary,
            preparedButtons, preparedDeletedCreations, liveConfiguredButtons,
            changedButtons, shadowTypes, shadowSearch, shadowTileChildRoles, tabPaneOwners.keys,
            scrollBatchNeedsRemap, editingStateNodes, recyclePool
        )
        if (commandResult != NativelyWireError.OK) return commandResult

        applyPreparedItemControls(
            preparedItems, preparedButtons, hostedSizes, shadowButtonProperties, leadingItems
        )

        applyHostedSubtrees(
            context, associations, shadowTypes, shadowParents, shadowPreferred, shadowButtonProperties
        )

        for ((id, paint) in shadowButtonProperties + shadowProgress + shadowSearch) {
            platformNodes[id]?.adaptivePaint?.apply {
                clear()
                putAll(paint.filterValues(NativelyColor::hasAndroidSource))
            }
        }
        shadowProgress.forEach { (id, p) -> (registry[id] as? NativelyCircularProgress)?.configure(p) }

        applyPreparedAppBars(
            itemOrders, preparedMenus, shadowButtonProperties, changedButtons, associations,
            preparedItems, shadowEvents, leadingItems
        )

        associateSearchControls(shadowSearch, shadowParents, changedButtons, commands)

        val buttonResult = applyPreparedButtons(preparedButtons, shadowButtonProperties, hostedSizes, associations)
        if (buttonResult != NativelyWireError.OK) return buttonResult

        configuredButtonProperties.clear()
        configuredButtonProperties.putAll(shadowButtonProperties)
        refreshAppBarStatusIcons()
        for ((id, node) in platformNodes) {
            val oldOwner = node.nativeMenu?.owner
            node.nativeMenu = preparedMenus[id]
            if (bodyMenuOwner == id) bodyMenu?.updateTheme(node.nativeMenu?.theme)
            val bar = (node as? PlatformNode.NativeItem)?.parentId?.let { registry[it] as? NativelyAppBar }
            if (bodyMenuOwner == id && (node.nativeMenu?.canOpen != true || node.nativeMenu?.owner != oldOwner)) bodyMenu?.dismiss()
            if (bar?.applicationMenuOwner == id) bar.updateApplicationMenuTheme(node.nativeMenu?.theme)
            if (bar?.applicationMenuOwner == id && (node.nativeMenu?.canOpen != true || node.nativeMenu?.owner != oldOwner)) bar.dismissApplicationMenu()

        }
        registry.values.filterIsInstance<NativelyAppBar>().forEach { bar ->
            val owner = bar.applicationMenuOwner
            if (owner != null && platformNodes[owner] !is PlatformNode.NativeItem) bar.dismissApplicationMenu()
        }


        commands.filterIsInstance<NativelyCommand.MenuActive>().forEach { command ->
            val node = platformNodes[command.id]
            if (node?.nativeMenu?.owner == command.owner) {
                val bar = registry[(node as? PlatformNode.NativeItem)?.parentId] as? NativelyAppBar
                if (command.active) openNativeMenu(command.id)
                else { if (bar?.applicationMenuOwner == command.id) bar.dismissApplicationMenu(); if (bodyMenuOwner == command.id) bodyMenu?.dismiss() }
            }
        }

        // Selection and composing form one editing state. Apply the complete
        // state once per canonical batch rather than exposing transient mixed
        // ranges to EditText while individual properties are arriving.
        for (id in editingStateNodes) {
            val editor = registry[id] as? NativelyEditText ?: continue
            val wasProgrammatic = editor.isProgrammaticUpdate
            editor.isProgrammaticUpdate = true
            try {
                editor.applyEditingRanges()
            } finally {
                editor.isProgrammaticUpdate = wasProgrammatic
            }
        }

        // Reconcile logical -> physical scroll coordinates only after the
        // complete property batch has landed. This prevents transient command
        // ordering (for example axis before new content extent) from clamping
        // away the preserved logical position.
        for ((id, needsRemap) in scrollBatchNeedsRemap) {
            (registry[id] as? NativelyScrollView)?.endHostBatchUpdate(needsRemap)
        }

        // The pool exists only for this canonical mutation transaction. Any
        // detached object not rebound by a matching CREATE is intentionally
        // released rather than becoming a persistent cache.
        for (bucket in recyclePool.values) {
            for (view in bucket) {
                recyclableViewDefaults.remove(view)
            }
        }

        val previousArtworkOwners = navigationArtwork.keys
        navigationArtwork = shadowArtwork
        navigationArtworkSources = shadowArtworkSources
        if (navigationArtwork.isNotEmpty() || previousArtworkOwners.isNotEmpty()) {
            projectNavigationArtwork(artworkDirtyNodes(commands), previousArtworkOwners)
        }

        return NativelyWireError.OK
    }

    private fun validateProspectiveImages(
        shadowNodes: Set<Long>,
        shadowTypes: Map<Long, String>,
        shadowParents: Map<Long, Long>,
        shadowEvents: Set<EventKey>,
        shadowImages: Map<Long, Map<String, NativelyValue>>,
        shadowDecoration: Map<Long, Map<String, NativelyValue>>,
        shadowDecorationFrames: Map<Long, Pair<Double, Double>>,
    ): NativelyWireError {
        for ((id, properties) in shadowImages) if (id in shadowNodes) {
            properties["imageOwner"]?.let { value ->
                val binding = NativelyImageWire.owner(value) ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                var ancestor = shadowParents[id]
                while (ancestor != null && ancestor != binding.id) ancestor = shadowParents[ancestor]
                val sourceValue = shadowImages[binding.id]?.get("imageSource")
                val source = sourceValue?.let(NativelyImageWire::source)
                if (shadowTypes[id] != "UIImageView" || ancestor != binding.id || source?.token != binding.token ||
                    nativeImageProperties[binding.id]?.get("imageSource") != sourceValue || decorationStates[binding.id]?.bitmap == null)
                    return NativelyWireError.INVALID_PROPERTY_TYPE
            }
        }
        if (shadowEvents.any { it.eventType == "imageState" && shadowImages[it.nodeId]?.get("imageSource") == null })
            return NativelyWireError.INVALID_PROPERTY_TYPE

        for ((id, properties) in shadowDecoration) if (id in shadowNodes && properties.containsKey("imageCenterSlice")) {
            val slice = decorationCenterSlice(properties.getValue("imageCenterSlice"))
                ?: return NativelyWireError.INVALID_PROPERTY_TYPE
            val uri = (properties["imageUri"] as? NativelyValue.StringValue)?.value
                ?: return NativelyWireError.INVALID_PROPERTY_TYPE
            val scale = (properties["imageScale"] as? NativelyValue.DoubleValue)?.value ?: 1.0
            if (!uri.startsWith("asset://") || !managedDecorationAssetName(uri.removePrefix("asset://")) ||
                properties["imageFit"] != NativelyValue.IntValue(0) ||
                (properties["imageRepeat"] ?: NativelyValue.IntValue(3)) != NativelyValue.IntValue(3) ||
                !scale.isFinite() || scale <= 0) return NativelyWireError.INVALID_PROPERTY_TYPE

            val source = if (decorationStates[id]?.imageUri == uri) decorationStates[id]?.bitmap else null
            val bitmap = source ?: managedDecorationBitmap(uri.removePrefix("asset://"))
                ?: return NativelyWireError.INVALID_PROPERTY_TYPE
            val width = bitmap.width / scale
            val height = bitmap.height / scale
            if (slice.right >= width || slice.bottom >= height) return NativelyWireError.INVALID_PROPERTY_TYPE
            if (decorationSlicePixels(slice, scale, bitmap.width, bitmap.height) == null)
                return NativelyWireError.INVALID_PROPERTY_TYPE
            val frame = shadowDecorationFrames[id] ?: registry[id]?.let {
                NativelyDensity.toLogicalPixels(it.width, density) to
                    NativelyDensity.toLogicalPixels(it.height, density)
            } ?: (0.0 to 0.0)
            if (frame.first < width - slice.width() || frame.second < height - slice.height())
                return NativelyWireError.INVALID_GEOMETRY
        }
        return NativelyWireError.OK
    }

    // Detached construction validates native resources before any live commit.
    private fun prepareDetachedControls(
        context: Context,
        shadowNodes: Set<Long>,
        shadowTypes: Map<Long, String>,
        shadowButtonProperties: Map<Long, Map<String, NativelyValue>>,
        shadowEvents: Set<EventKey>,
        changedButtons: Set<Long>,
        associations: Map<Long, Pair<Long, Int>>,
        shadowPreferred: Map<Long, Array<Double?>>,
        deletedButtonCreations: Map<Int, Map<String, NativelyValue>>,
        deletedButtonTypes: Map<Int, String?>,
        leadingItems: Map<Long, Long>,
        shadowChildren: Map<Long, List<Long>>,
        preparedButtons: MutableMap<Long, Button>,
        preparedDeletedCreations: MutableMap<Int, MaterialButton>,
        preparedMenus: MutableMap<Long, NativelyNativeMenu>,
        preparedItems: MutableMap<Long, Pair<NativelyMeasurementHost.ButtonConfiguration, Drawable?>>,
        itemOrders: MutableMap<Long, Map<Long, Int>>,
        hostedSizes: MutableMap<Long, Pair<Double, Double>>,
    ): NativelyWireError {
        fun prepareItem(id: Long, properties: Map<String, NativelyValue>) {
            val buttonProperties = properties.filterKeys { it != "menuAnchor" }
            if (properties["hostedSubtreeMode"] == NativelyValue.IntValue(0)) return
            if (properties["buttonHostedControl"] == NativelyValue.IntValue(1)) {
                val input = NativelyMeasurementHost.hostedButtonConfiguration(context, buttonProperties)
                preparedItems[id] = input to null
                preparedButtons[id] = NativelyMeasurementHost.makeHostedButton(context, input).apply {
                    isEnabled = (properties.getValue("enabled") as NativelyValue.BoolValue).value
                }
                hostedSizes[id] = NativelyMeasurementHost.fitHostedButton(context, input, properties)
            } else {
                val input = NativelyMeasurementHost.barItemConfiguration(buttonProperties, context)
                preparedItems[id] = input to barItemImage(context, input)
            }
        }
        try {
            for ((id, properties) in shadowButtonProperties) {
                val encoded = properties["menuAnchor"] as? NativelyValue.StringValue
                val hasEvent = shadowEvents.contains(EventKey(id, "nativeMenuSelect"))
                require((encoded != null) == hasEvent)
                if (encoded != null) {
                    require(shadowTypes[id] in setOf("AppBarIconButton", "IconButton", "TextButton", "UIButton"))
                    require(shadowEvents.contains(EventKey(id, "nativeMenuLifecycle")))
                    val menu = NativelyNativeMenu.parse(context, encoded.value,
                        minimumVersion = if (shadowTypes[id] == "AppBarIconButton") 2 else 3)
                    require(menu.owner > 0 && properties["enabled"] == NativelyValue.BoolValue(menu.enabled))
                    preparedMenus[id] = menu.copy(theme = (properties["nativeTheme"] as? NativelyValue.StringValue)?.let {
                        requireNotNull(NativelyThemePalette.decode(it.value))
                    })
                }
            }
            for (id in changedButtons) {
                val properties = shadowButtonProperties[id] ?: continue
                if (shadowTypes[id] in setOf("AppBar", "UIButton")) continue
                if (shadowTypes[id] == "AppBarIconButton") {
                    prepareItem(id, properties)
                    continue
                }
                var input = NativelyMeasurementHost.buttonConfiguration(context, properties.filterKeys { it !in setOf("menuAnchor", "hostedSubtreeRoot", "hostedSubtreeMode") })
                associations[id]?.takeIf { it.second == 1 }?.let { (root, _) ->
                    val preferred = shadowPreferred.getValue(root)
                    input = input.copy(preferredContent = (preferred[0] ?: 0.0) to (preferred[1] ?: 0.0))
                }
                preparedButtons[id] = NativelyMeasurementHost.makeConfiguredButton(context, input).apply {
                    isEnabled = (properties.getValue("enabled") as NativelyValue.BoolValue).value
                }
            }
            for ((creation, properties) in deletedButtonCreations) {
                val buttonProperties = properties.filterKeys { it != "menuAnchor" }
                if (deletedButtonTypes[creation] in setOf("AppBar", "UIButton")) continue
                if (deletedButtonTypes[creation] == "AppBarIconButton") {
                    if (properties["hostedSubtreeMode"] == NativelyValue.IntValue(0)) continue
                    if (properties["buttonHostedControl"] == NativelyValue.IntValue(1)) {
                        val input = NativelyMeasurementHost.hostedButtonConfiguration(context, buttonProperties)
                        NativelyMeasurementHost.fitHostedButton(context, input, properties)
                    } else barItemImage(context, NativelyMeasurementHost.barItemConfiguration(buttonProperties, context))
                    continue
                }
                val input = NativelyMeasurementHost.buttonConfiguration(context, properties)
                preparedDeletedCreations[creation] = NativelyMeasurementHost.makeConfiguredButton(context, input).apply {
                    isEnabled = (properties.getValue("enabled") as NativelyValue.BoolValue).value
                }
            }
            for (id in shadowNodes) if (shadowTypes[id] == "AppBar") {
                val leading = leadingItems[id]
                if (leading != null && leading !in preparedItems) {
                    prepareItem(leading, shadowButtonProperties.getValue(leading))
                }
                val orders = planItemOrders(id, shadowChildren[id].orEmpty().filter { it != leading && shadowTypes[it] != "AppBarSearch" })
                itemOrders[id] = orders
                for ((itemId, order) in orders) {
                    val entry = platformNodes[itemId] as? PlatformNode.NativeItem
                    if (entry?.item == null || entry.parentId != id || entry.item?.order != order || itemId in associations) {
                        if (itemId !in preparedItems) {
                            prepareItem(itemId, shadowButtonProperties.getValue(itemId))
                        }
                    }
                }
            }
        } catch (error: org.json.JSONException) {
            return NativelyWireError.INVALID_PROPERTY_TYPE
        } catch (error: IllegalArgumentException) {
            return NativelyWireError.INVALID_PROPERTY_TYPE
        } catch (error: IllegalStateException) {
            return NativelyWireError.INVALID_PROPERTY_TYPE
        }

        return NativelyWireError.OK
    }

    // Called only after complete shadow validation and detached preparation.
    // Keep command order here, including navigation failures and loop-local skips.
    private fun applyCommittedCommands(
        commands: List<NativelyCommand>,
        context: Context,
        currentDensity: Float,
        stagingBoundary: Long?,
        preparedButtons: Map<Long, Button>,
        preparedDeletedCreations: Map<Int, MaterialButton>,
        liveConfiguredButtons: MutableSet<Long>,
        changedButtons: Set<Long>,
        shadowTypes: Map<Long, String>,
        shadowSearch: Map<Long, Map<String, NativelyValue>>,
        tileChildRoles: Map<Long, Int>,
        tabPaneRoots: Set<Long>,
        scrollBatchNeedsRemap: MutableMap<Long, Boolean>,
        editingStateNodes: MutableSet<Long>,
        recyclePool: MutableMap<String, ArrayDeque<View>>,
    ): NativelyWireError {
        for ((commandIndex, cmd) in commands.withIndex()) {
            when (cmd) {
                is NativelyCommand.PublicationOpen -> applyPublicationOpen(cmd)
                is NativelyCommand.PublicationStage -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationPublish -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationAbort -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.PublicationQueryStatus -> return NativelyWireError.INVALID_PUBLICATION
                is NativelyCommand.Navigation -> {
                    val command = cmd.command
                    val retired = retiredNavigators[command.identity.navigator]
                    if (retired != null && pageNavigators[command.identity.navigator] == null) {
                        eventDispatcher?.invoke(command.identity.navigator, "navigation",
                            NativelyNavigationEvents.navigatorReleased(retired.first.identity, retired.second))
                        continue
                    }
                    if (command.action == 1 && pageNavigators[command.identity.navigator] == null &&
                        (context as? androidx.fragment.app.FragmentActivity)
                            ?.supportFragmentManager?.isStateSaved == true) {
                        deferredInitialNavigation[command.identity.navigator] = command
                        continue
                    }
                    val owner = pageNavigators[command.identity.navigator] ?: run {
                        val container = registry.getValue(command.identity.navigator) as NativelyViewGroup
                        if (container.id == View.NO_ID) container.id = View.generateViewId()
                        NativelyPageNavigation(this, container.id, navigationEpoch, command.identity.navigator)
                    }
                    val accepted = when (command.action) {
                        1 -> { owner.prepare(command, stagedForPublication = stagingBoundary != null); true }
                        2 -> owner.contentReady(command)
                        3 -> owner.begin(command)
                        4 -> owner.acknowledge(command)
                        5 -> owner.query(command)
                        6 -> owner.retire(command)
                        7 -> owner.failPreparation(command)
                        else -> false
                    }
                    if (!accepted) return NativelyWireError.NAVIGATION_FAILED
                }
                is NativelyCommand.CreateNode -> {
                    if (cmd.type == "AppBarIconButton") {
                        platformNodes[cmd.id] = PlatformNode.NativeItem(View.generateViewId())
                        childrenMap[cmd.id] = ArrayList()
                        continue
                    }
                    val recycleKey = recyclingKeyForType(cmd.type)
                    val recycled = recycleKey?.let { recyclePool[it]?.pollLast() }
                    val view = if (cmd.type in setOf("TextButton", "IconButton")) {
                        lastMutationBatchCreatedViewCount++
                        liveConfiguredButtons.add(cmd.id)
                        preparedDeletedCreations[commandIndex] ?: preparedButtons.getValue(cmd.id)
                    } else if (recycled != null) {
                        resetRecyclableView(recycled)
                        lastMutationBatchReusedViewCount++
                        recycled
                    } else {
                        lastMutationBatchCreatedViewCount++
                        when (cmd.type) {
                            "NavigationShell" -> NativelyTabShell(context, this, cmd.id)
                            "NavigationBar" -> NativelyNavigationBar(context) { index ->
                                dispatch(cmd.id, "tabIntent", byteArrayOf(index))
                            }
                            "AppBarSearch" -> NativelyAppBarSearch(context).apply {
                                emit = { event, payload ->
                                    if (event == "searchResultsRequired" && payload.firstOrNull() == 1.toByte()) {
                                        platformNodes.values.filterIsInstance<PlatformNode.NativeItem>().filter { it.parentId != null }.forEach {
                                            (registry[it.parentId] as? NativelyAppBar)?.dismissApplicationMenu()
                                        }
                                    }
                                    dispatch(cmd.id, event, payload)
                                }
                                environment = { root -> sampleEnvironment(root).encodeRoot() }
                            }
                            "AppBar" -> makeAppBar(context, cmd.id)
                            "AppBarEnvelope" -> makeAppBarEnvelope(context, cmd.id)
                            else -> createPlatformView(context, cmd.type, currentDensity)
                        }
                    }

                    platformNodes[cmd.id] = PlatformNode.NativeView(view)
                    if (view is NativelyEditText) {
                        view.nodeId = cmd.id
                        view.host = this
                    }
                    childrenMap[cmd.id] = ArrayList()
                    if (view is NativelyScrollView) {
                        view.beginHostBatchUpdate()
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                }

                is NativelyCommand.DeleteNode -> {
                    val configured = liveConfiguredButtons.remove(cmd.id)
                    val ownsMenu = bodyMenuOwner == cmd.id ||
                        configuredButtonProperties[cmd.id]?.containsKey("menuAnchor") == true
                    cleanupNodeResources(cmd.id)
                    val view = registry[cmd.id]
                    platformNodes.remove(cmd.id)
                    configuredButtonProperties.remove(cmd.id)
                    (view?.parent as? ViewGroup)?.removeView(view)
                    if (view != null) {
                        val recycleKey = if (configured || ownsMenu) null else recyclingKeyForView(view)
                        if (recycleKey != null) {
                            resetRecyclableView(view)
                            recyclePool.getOrPut(recycleKey) { ArrayDeque() }.addLast(view)
                        } else {
                            recyclableViewDefaults.remove(view)
                        }
                    }
                    childrenMap.remove(cmd.id)
                    textStyles.remove(cmd.id)
                    if (mountedContentRoot == cmd.id) {
                        mountedContentRoot = null
                    }
                }

                is NativelyCommand.InsertChild -> {
                    if (platformNodes[cmd.childId] is PlatformNode.NativeItem || registry[cmd.childId] is NativelyAppBarSearch) {
                        nodeParents[cmd.childId] = cmd.parentId
                        childrenMap.getOrPut(cmd.parentId) { ArrayList() }.add(cmd.index, cmd.childId)
                        continue
                    }
                    val parent = registry[cmd.parentId] ?: continue
                    val child = registry[cmd.childId] ?: continue
                    (child.parent as? ViewGroup)?.removeView(child)
                    if (parent is NativelyAppBarSearch) {
                        parent.attachResults(child)
                    } else if (parent is NativelyScrollView) {
                        parent.insertContentChild(child, cmd.index)
                    } else if (parent is NativelyRefreshViewport && child is NativelyScrollView) {
                        parent.attachScroll(child)
                    } else if (parent is NativelyListTile) {
                        parent.childContainer(tileChildRoles[cmd.childId]).addView(child)
                    } else if (parent is ViewGroup) {
                        parent.addView(child, cmd.index)
                    }
                    nodeParents[cmd.childId] = cmd.parentId
                    val list = childrenMap.getOrPut(cmd.parentId) { ArrayList() }
                    list.add(cmd.index, cmd.childId)
                }

                is NativelyCommand.RemoveChild -> {
                    val parent = registry[cmd.parentId]
                    val child = registry[cmd.childId]
                    if (parent is NativelyScrollView && child != null) {
                        parent.removeContentChild(child)
                    } else if (parent is NativelyRefreshViewport && child is NativelyScrollView) {
                        parent.detachScroll(child)
                    } else if (parent is NativelyListTile && child != null) {
                        (child.parent as? ViewGroup)?.removeView(child)
                    } else if (parent is ViewGroup && child != null) {
                        parent.removeView(child)
                    }
                    nodeParents.remove(cmd.childId)
                    childrenMap[cmd.parentId]?.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    if (platformNodes[cmd.childId] is PlatformNode.NativeItem || registry[cmd.childId] is NativelyAppBarSearch) {
                        childrenMap[cmd.parentId]?.remove(cmd.childId)
                        childrenMap[cmd.parentId]?.add(cmd.newIndex, cmd.childId)
                        continue
                    }
                    val parent = registry[cmd.parentId] ?: continue
                    val child = registry[cmd.childId] ?: continue
                    if (parent is NativelyScrollView) {
                        parent.moveContentChild(child, cmd.newIndex)
                    } else if (parent is ViewGroup && parent !is NativelyListTile) {
                        parent.removeView(child)
                        parent.addView(child, cmd.newIndex)
                    }
                    val list = childrenMap[cmd.parentId] ?: continue
                    list.remove(cmd.childId)
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    val view = registry[cmd.id] ?: continue
                    val rect = NativelyDensity.toDeviceRect(cmd.x, cmd.y, cmd.width, cmd.height, currentDensity)
                    if (view is NativelyScrollView) {
                        if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                            view.beginHostBatchUpdate()
                        }
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                    val parent = view.parent as? NativelyViewGroup
                    val envelope = view.parent as? NativelyAppBarEnvelope
                    if (cmd.id in tabPaneRoots) {
                        (view.parent as? ViewGroup)?.requestLayout()
                    } else if (view.parent is NativelyRefreshViewport) {
                        // The AndroidX target fills the viewport measured by Dart.
                        view.layout(0, 0, rect.width, rect.height)
                        (view.parent as ViewGroup).requestLayout()
                    } else if (view.parent is NativelySubtreeSlot) {
                        (view.parent as ViewGroup).requestLayout()
                    } else if (shadowSearch.values.any {
                            (it["resultsRoot"] as? NativelyValue.IntValue)?.value == cmd.id
                        }) {
                        view.layoutParams = android.widget.FrameLayout.LayoutParams(-1, -1)
                        (view.parent as? ViewGroup)?.requestLayout()
                    } else if (envelope != null) {
                        // Dart owns the body's size; MDC positions it while collapsing.
                        envelope.setBodySize(view, rect.width, rect.height)
                    } else if (parent != null) {
                        parent.setChildFrame(view, rect.x, rect.y, rect.width, rect.height)
                    } else {
                        val lp = (view.layoutParams as? NativelyViewGroup.LayoutParams)
                            ?: NativelyViewGroup.LayoutParams()
                        lp.x = rect.x
                        lp.y = rect.y
                        lp.width = rect.width
                        lp.height = rect.height
                        view.layoutParams = lp
                        view.layout(rect.x, rect.y, rect.x + rect.width, rect.y + rect.height)
                    }
                    applyDecoration(view, cmd.id)
                    applyTransform(view, cmd.id)
                }

                is NativelyCommand.SetProperty -> {
                    if (cmd.name == "hidden") {
                        val view = registry[cmd.id] ?: continue
                        val hidden = cmd.value == NativelyValue.BoolValue(true)
                        if (hidden) {
                            // Losing view focus alone does not dismiss the editor's IME.
                            (view.findFocus() as? NativelyEditText)?.setNativeFocus(false)
                            view.visibility = View.INVISIBLE
                        } else {
                            revealRetainedView(view)
                        }
                        continue
                    }
                    if (cmd.name == "menuAnchor" || (shadowTypes[cmd.id] != "UIButton" && (cmd.id in liveConfiguredButtons || cmd.id in changedButtons)) || cmd.id in shadowSearch) continue
                    val view = registry[cmd.id] ?: continue
                    if (cmd.name == "navigationArtwork") continue
                    if (cmd.name == "stockDialogUpdate" && view is NativelyViewGroup) {
                        val update = NativelyAlertUpdate.decode((cmd.value as NativelyValue.StringValue).value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        pageNavigators.values.forEach { it.updateStockAlert(cmd.id, update) }
                        continue
                    }
                    if (cmd.name == "nativeTheme") {
                        platformNodes[cmd.id]?.adaptivePaint?.let {
                            if (NativelyColor.hasAndroidSource(cmd.value)) it[cmd.name] = cmd.value else it.remove(cmd.name)
                        }
                        val theme = (cmd.value as? NativelyValue.StringValue)?.let { NativelyThemePalette.decode(it.value, view.context) }
                        if (view is NativelyNavigationBar) { view.applyTheme(theme); continue }
                        if (view is NativelyTabShell) { view.applyTheme(theme); continue }
                        if (shadowTypes[cmd.id] == "UIView" && view is NativelyViewGroup) {
                            view.stockAlertTheme = theme
                            pageNavigators.values.forEach { it.updateStockAlertAppearance(cmd.id) }
                            continue
                        }
                    }
                    if (view is NativelyNavigationBar && cmd.name == "navigationBar") {
                        val configuration = NativelyNavigationBar.decode(context, (cmd.value as NativelyValue.StringValue).value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        view.configure(configuration)
                        continue
                    }
                    if (view is NativelyNavigationBar && cmd.name == "navigationBarBottomInset") {
                        val inset = (cmd.value as? NativelyValue.DoubleValue)?.value ?: 0.0
                        view.setBottomInset(kotlin.math.round(inset * density).toInt())
                        continue
                    }
                    if (view is NativelyTabShell && cmd.name == "navigationShell") {
                        val configuration = NativelyTabShell.decode(context, (cmd.value as NativelyValue.StringValue).value)
                            ?: return NativelyWireError.INVALID_PROPERTY_TYPE
                        view.configure(configuration)
                        refreshPrimaryNavigationOwner()
                        continue
                    }
                    if (view is NativelyScrollView &&
                        (cmd.name == "scrollDirection" ||
                            cmd.name == "reverse" ||
                            cmd.name == "textDirection" ||
                            cmd.name == "contentWidth" ||
                            cmd.name == "contentHeight" ||
                            cmd.name == "preparedScrollMin" ||
                            cmd.name == "preparedScrollMax")
                    ) {
                        if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                            view.beginHostBatchUpdate()
                        }
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                    applyProperty(view, cmd.id, cmd.name, cmd.value)
                    if (view is NativelyEditText &&
                        (cmd.name == "text" ||
                            cmd.name == "selectionBase" ||
                            cmd.name == "selectionExtent" ||
                            cmd.name == "composingStart" ||
                            cmd.name == "composingEnd")
                    ) {
                        editingStateNodes.add(cmd.id)
                    }
                }

                is NativelyCommand.RegisterEvent -> {
                    registerEvent(cmd.id, cmd.eventType)
                }

                is NativelyCommand.UnregisterEvent -> {
                    unregisterEvent(cmd.id, cmd.eventType)
                }

                is NativelyCommand.ScrollTo -> {
                    val scrollView = registry[cmd.id] as? NativelyScrollView ?: continue
                    if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                        scrollView.beginHostBatchUpdate()
                    }
                    scrollView.jumpTo(cmd.offset, cmd.animated, cmd.durationMicros, cmd.curveId)
                    // Explicit scroll is authoritative at this point in command
                    // order. Later geometry/mapping commands can request remap.
                    scrollBatchNeedsRemap[cmd.id] = false
                }

                is NativelyCommand.CorrectScrollOffset -> {
                    val scrollView = registry[cmd.id] as? NativelyScrollView ?: continue
                    if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                        scrollView.beginHostBatchUpdate()
                        scrollBatchNeedsRemap[cmd.id] = false
                    }
                    scrollView.correctOffset(cmd.delta)
                }

                is NativelyCommand.MenuActive -> Unit // One-shot intent applied after association.
                is NativelyCommand.SearchActive -> Unit // Applied after association and editor configuration.
                is NativelyCommand.EnsureVisible -> {
                    val scrollView = registry[cmd.id] as? NativelyScrollView ?: continue
                    scrollView.ensureVisible(
                        NativelyEnsureVisibleRequest(
                            cmd.descendantX, cmd.descendantY,
                            cmd.descendantWidth, cmd.descendantHeight,
                            cmd.paddingLeft, cmd.paddingTop,
                            cmd.paddingRight, cmd.paddingBottom,
                            cmd.viewportInsetLeft, cmd.viewportInsetTop,
                            cmd.viewportInsetRight, cmd.viewportInsetBottom,
                            cmd.animated, cmd.durationMicros, cmd.curveId
                        )
                    )
                }
            }
        }

        return NativelyWireError.OK
    }

    private fun revealRetainedView(view: View) {
        val parent = view.parent as? NativelyViewGroup
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ||
            view.visibility != View.INVISIBLE || !view.isInTouchMode || parent == null) {
            view.visibility = View.VISIBLE
            return
        }

        // Older Android can assign input focus while setVisibility announces
        // a newly visible descendant. A touch-driven reveal requests no focus.
        val focusability = parent.descendantFocusability
        parent.descendantFocusability = ViewGroup.FOCUS_BLOCK_DESCENDANTS
        try {
            view.visibility = View.VISIBLE
        } finally {
            parent.descendantFocusability = focusability
        }
    }

    // Rebind events only when the prepared representation requires a new control.
    private fun applyPreparedItemControls(
        preparedItems: Map<Long, Pair<NativelyMeasurementHost.ButtonConfiguration, Drawable?>>,
        preparedButtons: Map<Long, Button>,
        hostedSizes: Map<Long, Pair<Double, Double>>,
        shadowButtonProperties: Map<Long, Map<String, NativelyValue>>,
        leadingItems: Map<Long, Long>,
    ) {
        for ((id, input) in preparedItems) {
            val entry = platformNodes.getValue(id) as PlatformNode.NativeItem
            val template = preparedButtons[id]
            if (template != null) {
                if (entry.control == null || (entry.control is MaterialButton) != (template is MaterialButton)) {
                    rebindHostedEvents(id) {
                        (entry.control?.parent as? ViewGroup)?.removeView(entry.control)
                        entry.control = template
                    }
                }
                val size = hostedSizes.getValue(id)
                val properties = shadowButtonProperties.getValue(id)
                val leading = leadingItems.values.contains(id)
                // Natural leading width remains native-constrainable; explicit
                // fixed width retains its fitted request in the AppBar row.
                val width = if (leading && "buttonHostedFixedWidth" !in properties)
                    ViewGroup.LayoutParams.WRAP_CONTENT else ceil(size.first * density).toInt()
                val height = ceil(size.second * density).toInt()
                val control = entry.control!!
                val placement = control.layoutParams
                if (placement == null) {
                    control.layoutParams = Toolbar.LayoutParams(
                        width, height, Gravity.START or Gravity.CENTER_VERTICAL)
                } else if (placement.width != width || placement.height != height) {
                    // The current parent supplies its own LayoutParams type.
                    placement.width = width
                    placement.height = height
                    control.layoutParams = placement
                }
            } else if (entry.control != null) {
                rebindHostedEvents(id) {
                    (entry.control?.parent as? ViewGroup)?.removeView(entry.control)
                    entry.control = null
                }
            }
        }
    }

    // Attach prepared representations after subtree association, before search.
    private fun applyHostedSubtrees(
        context: Context,
        associations: Map<Long, Pair<Long, Int>>,
        shadowTypes: Map<Long, String>,
        shadowParents: Map<Long, Long>,
        shadowPreferred: Map<Long, Array<Double?>>,
        shadowButtonProperties: Map<Long, Map<String, NativelyValue>>,
    ) {
        subtreeSlots.keys.filter { it !in associations }.toList().forEach { id ->
            subtreeSlots.remove(id)?.let { slot ->
                slot.bounds = null
                if (shadowTypes[id] == "IconButton" && slot.button != null) {
                    val parent = slot.parent as? ViewGroup
                    val index = parent?.indexOfChild(slot) ?: 0
                    val params = slot.layoutParams
                    slot.removeView(slot.button)
                    parent?.removeView(slot)
                    slot.button.visibility = slot.visibility
                    (platformNodes[id] as? PlatformNode.NativeView)?.view = slot.button
                    if (parent != null) parent.addView(slot.button, index, params)
                } else (slot.parent as? ViewGroup)?.removeView(slot)
                slot.root?.let { slot.removeView(it) }
            }
        }
        registry.values.filterIsInstance<NativelyAppBar>().forEach { it.onSlotLayout = null }
        for ((owner, association) in associations) {
            val (rootId, mode) = association
            val entry = platformNodes[owner] as? PlatformNode.NativeItem
            val body = shadowTypes[owner] == "IconButton"
            val control = if (mode == 1) (entry?.control ?: eventView(owner) as? Button) else null
            var slot = subtreeSlots[owner]
            if (slot == null || slot.button !== control) {
                slot?.let { old -> (old.parent as? ViewGroup)?.removeView(old) }
                val parent = if (body) control?.parent as? ViewGroup else null
                val index = parent?.indexOfChild(control) ?: 0
                val params = control?.layoutParams
                val oldBounds = control?.let { android.graphics.Rect(it.left, it.top, it.right, it.bottom) }
                control?.let { (it.parent as? ViewGroup)?.removeView(it) }
                slot = NativelySubtreeSlot(context, control)
                subtreeSlots[owner] = slot
                if (body) {
                    slot.visibility = control?.visibility ?: View.VISIBLE
                    control?.visibility = View.VISIBLE
                    (platformNodes[owner] as PlatformNode.NativeView).view = slot
                    if (parent != null) parent.addView(slot, index, params)
                    if (oldBounds != null) slot.layout(oldBounds.left, oldBounds.top, oldBounds.right, oldBounds.bottom)
                }
            }
            val hostSlot = slot
            val barId = if (shadowTypes[owner] == "AppBar") owner else shadowParents[owner]
            val nativeBar = registry[barId] as? NativelyAppBar
            nativeBar?.onSlotLayout = {
                associations.keys.filter { ownerId ->
                    ownerId == barId || shadowParents[ownerId] == barId
                }.forEach { subtreeSlots[it]?.publishBounds() }
            }
            hostSlot.rowOffer = { if (body) hostSlot.width to hostSlot.height else (nativeBar?.slotOfferWidth ?: 0) to (nativeBar?.compactRowHeight ?: 0) }
            hostSlot.attach(registry.getValue(rootId))
            if (mode == 0 && entry != null) hostSlot.root!!.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            val preferred = shadowPreferred.getValue(rootId)
            val w = ceil((preferred[0] ?: 0.0) * density).toInt()
            val h = ceil((preferred[1] ?: 0.0) * density).toInt()
            if (hostSlot.preferredWidth != w || hostSlot.preferredHeight != h) {
                hostSlot.preferredWidth = w; hostSlot.preferredHeight = h
                hostSlot.requestLayout()
            }
            val properties = shadowButtonProperties[owner].orEmpty()
            hostSlot.constrain = { width, height ->
                fun bound(axis: String, natural: Int): Int {
                    fun px(key: String) = (properties[key] as? NativelyValue.DoubleValue)?.value?.let { ceil(it * density).toInt() }
                    val low = px("buttonHostedMin$axis") ?: 0
                    val high = px("buttonHostedMax$axis") ?: Int.MAX_VALUE
                    return (px("buttonHostedFixed$axis") ?: natural).coerceIn(low, high)
                }
                bound("Width", width) to bound("Height", height)
            }
            if (!body && hostSlot.layoutParams == null) {
                // Seed detached slots. AppCompat installs ActionMenuView params
                // for attached action views and owns those params thereafter.
                hostSlot.layoutParams = Toolbar.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                    Gravity.START or Gravity.CENTER_VERTICAL,
                )
            }
            hostSlot.bounds = { offerW, offerH, actualW, actualH, visible ->
                val metric = NativelyMeasurementHost.currentButtonContext(context)
                val payload = ByteBuffer.allocate(48).order(ByteOrder.LITTLE_ENDIAN)
                    .putInt(1).putInt(if (visible) 1 else 0).putLong(metric.serial)
                    .putDouble(offerW / density.toDouble()).putDouble(offerH / density.toDouble())
                    .putDouble(actualW / density.toDouble()).putDouble(actualH / density.toDouble()).array()
                if (!payload.contentEquals(hostSlot.lastPayload)) {
                    hostSlot.lastPayload = payload
                    dispatch(rootId, "hostedBounds", payload)
                    scheduleRuntimeFrame()
                }
            }
        }
    }

    private fun applyPreparedButtons(
        preparedButtons: Map<Long, Button>,
        shadowButtonProperties: Map<Long, Map<String, NativelyValue>>,
        hostedSizes: Map<Long, Pair<Double, Double>>,
        associations: Map<Long, Pair<Long, Int>>,
    ): NativelyWireError {
        for ((id, template) in preparedButtons) {
            val button = eventView(id) as? Button ?: return NativelyWireError.INVALID_PROPERTY_TYPE
            val properties = shadowButtonProperties[id].orEmpty()
            platformNodes[id]?.adaptivePaint?.apply {
                clear()
                putAll(properties.filterValues(NativelyColor::hasAndroidSource))
            }
            if (button !== template && button is MaterialButton && template is MaterialButton) {
                val previous = configuredButtonProperties[id].orEmpty()
                val resourceChanged = listOf(
                    "buttonMetricContext", "buttonResourceIdentity", "buttonDensity",
                    "buttonLocale", "buttonIconMetricsVersion", "buttonBrightness", "buttonMappingVersion", "buttonTypographyVersion", "buttonFamily", "buttonStyle"
                ).any { previous[it] != properties[it] }

                NativelyMeasurementHost.applyConfiguredButton(
                    button, template,
                    foregroundChanged = previous["nativeTheme"] != properties["nativeTheme"] ||
                        (properties["nativeTheme"] != null && previous["buttonBackground"] != properties["buttonBackground"]) || previous["textColor"] != properties["textColor"] ||
                        previous["buttonResolvedForeground"] != properties["buttonResolvedForeground"],
                    backgroundChanged = previous["nativeTheme"] != properties["nativeTheme"] || previous["buttonBackground"] != properties["buttonBackground"],
                    overlayChanged = previous["nativeTheme"] != properties["nativeTheme"] ||
                        (properties["nativeTheme"] != null && previous["buttonBackground"] != properties["buttonBackground"]) || previous["buttonOverlay"] != properties["buttonOverlay"],
                    resourceChanged = resourceChanged,
                    contentChanged = resourceChanged || listOf(
                        "buttonAttributedTitle", "title", "buttonFontSize", "buttonFontWeight",
                        "buttonFontStyle", "buttonFontFamily", "buttonTextScale"
                    ).any { previous[it] != properties[it] },
                    iconChanged = previous["nativeTheme"] != properties["nativeTheme"] ||
                        (properties["nativeTheme"] != null && previous["buttonBackground"] != properties["buttonBackground"]) || resourceChanged || associations.containsKey(id) || listOf("buttonIconTag", "buttonIconSelector", "buttonIconCodePoint", "buttonIconSize", "buttonIconGap", "buttonIconPlacement", "buttonIconSizeScale", "buttonIconMirror", "buttonIconColor", "textColor").any { previous[it] != properties[it] },
                    strokeChanged = previous["nativeTheme"] != properties["nativeTheme"] || listOf("buttonBorderWidth", "buttonBorderColor").any { previous[it] != properties[it] }
                )
            }
            if (button !== template && template !is MaterialButton) {
                button.text = template.text
                button.contentDescription = template.contentDescription
                button.layoutDirection = template.layoutDirection
                button.isEnabled = template.isEnabled
            }
            if (id in hostedSizes) {
                // Preserve individual fitting/constraints without assigning the
                // combined toolbar width. Native Toolbar supplies AT_MOST to
                // a WRAP_CONTENT leading child.
                button.maxWidth = ceil(hostedSizes.getValue(id).first * density).toInt()
                val minimum = (properties["buttonHostedMinWidth"] as? NativelyValue.DoubleValue)?.value ?: 0.0
                button.minWidth = maxOf(template.minWidth, ceil(minimum * density).toInt())
            }
            val allowed = (properties["buttonCanRequestFocus"] as? NativelyValue.BoolValue)?.value ?: true
            button.isFocusable = allowed && button.isEnabled
            if (!allowed) button.clearFocus()
            val serial = (properties["buttonFocusRequest"] as? NativelyValue.IntValue)?.value ?: 0L
            if (serial > 0L && configuredButtonProperties[id]?.get("buttonFocusRequest") != properties["buttonFocusRequest"]) {
                val acquire = (properties["buttonFocusTarget"] as NativelyValue.BoolValue).value
                if (acquire && allowed && button.isEnabled) {
                    button.isFocusableInTouchMode = true
                    button.requestFocus()
                } else button.clearFocus()
            }
        }
        return NativelyWireError.OK
    }

    private fun applyPreparedAppBars(
        itemOrders: Map<Long, Map<Long, Int>>,
        preparedMenus: Map<Long, NativelyNativeMenu>,
        shadowButtonProperties: Map<Long, Map<String, NativelyValue>>,
        changedButtons: Set<Long>,
        associations: Map<Long, Pair<Long, Int>>,
        preparedItems: Map<Long, Pair<NativelyMeasurementHost.ButtonConfiguration, Drawable?>>,
        shadowEvents: Set<EventKey>,
        leadingItems: Map<Long, Long>,
    ) {
        appBarStatusIcons.clear()
        for ((barId, orders) in itemOrders) {
            val nativeBar = registry.getValue(barId) as NativelyAppBar
            val bar = nativeBar.toolbar
            val properties = shadowButtonProperties[barId].orEmpty()
            if (appBarStatusIconVersion == 1 && "searchNode" !in properties) {
                val status = properties["appBarStatusBarDarkIcons"] as? NativelyValue.BoolValue
                if (status != null) appBarStatusIcons[barId] = status.value
            }
            val paint = NativelyAppBarPaint.from(properties)
            val foregroundChanged = paint?.foreground != nativeBar.paint?.foreground
            for ((id, order) in orders) {
                val entry = platformNodes.getValue(id) as PlatformNode.NativeItem
                val previous = entry.item
                val menu = preparedMenus[id]
                val replace = previous == null || entry.parentId != barId || previous.order != order || previous.hasSubMenu()
                if (replace) {
                    previous?.setOnMenuItemClickListener(null)
                    entry.parentId?.let { (registry[it] as? NativelyAppBar)?.toolbar?.menu?.removeItem(entry.itemId) }
                    entry.item = bar.menu.add(0, entry.itemId, order, "").apply {
                        // ActionMenuPresenter owns capacity and native overflow. ALWAYS
                        // can overlap a custom leading control on narrow bars.
                        setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM)
                    }
                    entry.parentId = barId
                }
                val passive = shadowButtonProperties[id]?.get("hostedSubtreeMode") == NativelyValue.IntValue(0)
                if (passive) {
                    val item = entry.item!!
                    val representation = subtreeSlots.getValue(id)
                    if (item.actionView !== representation) {
                        (representation.parent as? ViewGroup)?.removeView(representation)
                        item.actionView = representation
                    }

                    val label = (shadowButtonProperties.getValue(id).getValue("hostedStatusText") as NativelyValue.StringValue).value
                    applyHostedAppBarItemLabel(item, label)
                    if (item.isEnabled) item.isEnabled = false
                    item.isCheckable = false
                    item.setOnMenuItemClickListener(null)
                    continue
                }

                if (replace || id in changedButtons || id in associations) {
                    val input = preparedItems.getValue(id)
                    val item = entry.item!!
                    val representation = subtreeSlots[id] ?: entry.control
                    if (representation != null) {
                        if (item.actionView !== representation) {
                            (representation.parent as? ViewGroup)?.removeView(representation)
                            item.actionView = representation
                        }
                        applyHostedAppBarItemLabel(item, input.first.semanticsLabel ?: input.first.title)
                        item.isCheckable = true
                        item.isChecked = input.first.selected
                    } else {
                        item.actionView = null
                        applyBarItem(item, input.first, input.second)
                    }
                }
                // Native overflow represents only primary activation. A visible
                // long-press-only control stays enabled, but its menu entry must
                // not promise an action it cannot perform. Refresh on callback-only
                // batches too, using the final validated event registrations.
                val item = entry.item!!
                val itemProperties = shadowButtonProperties.getValue(id)
                val enabled = (itemProperties.getValue("enabled") as NativelyValue.BoolValue).value &&
                    shadowEvents.contains(EventKey(id, "onPressed"))
                val prepared = preparedItems[id]?.first
                if (item.actionView == null && (prepared != null || foregroundChanged || enabled != item.isEnabled)) {
                    // A parent-only paint change leaves retained items out of detached
                    // preparation. Resolve the tint from their already validated inputs.
                    val input = prepared ?: NativelyMeasurementHost.barItemConfiguration(
                        itemProperties.filterKeys { it != "menuAnchor" })
                    entry.tint = tintAppBarItem(item, input, paint?.foreground?.takeIf { enabled },
                        appBarDefaults(bar.context).second)
                }
                if (item.isEnabled != enabled) item.isEnabled = enabled
            }
            nativeBar.toolbar.post { bindAppBarMenuTriggers(barId, nativeBar) }
            val leading = leadingItems[barId]
            if (leading != null) {
                val entry = platformNodes.getValue(leading) as PlatformNode.NativeItem
                entry.item?.let { bar.menu.removeItem(entry.itemId) }
                entry.item = null
                entry.parentId = barId
                val input = preparedItems[leading]?.first
                entry.tint = input?.iconColor ?: input?.foreground
            }
            applyAppBarNavigation(barId, nativeBar, leading, leading?.let { preparedItems[it] }, shadowButtonProperties, paint?.foreground)
            nativeBar.setComposedTitle(subtreeSlots[barId],
                (shadowButtonProperties[barId]?.get("appBarTitleAlignment") as? NativelyValue.IntValue)?.value?.toInt() ?: 0)
            subtreeSlots.values.forEach { it.publishBounds() }
            nativeBar.setCompactSpacing(
                (properties["appBarTitleSpacing"] as? NativelyValue.DoubleValue)?.value,
                NativelyAppBarActionPadding.from(properties), density.toDouble())
            if (barId in changedButtons) {
                nativeBar.setHorizontalPadding(
                    (properties["appBarStartPadding"] as? NativelyValue.DoubleValue)?.value,
                    (properties["appBarEndPadding"] as? NativelyValue.DoubleValue)?.value,
                    density.toDouble())
                val size = (properties["appBarTitleSize"] as? NativelyValue.IntValue)?.value?.toInt() ?: 0
                val direction = if ((properties["appBarDirection"] as? NativelyValue.IntValue)?.value == 0L)
                    View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                bar.layoutDirection = direction
                nativeBar.configure(
                    size,
                    appBarLabel(bar, properties, "appBarTitle.", spanForeground = size == 0) ?: "",
                    direction,
                    appBarLabel(bar, properties, "appBarSubtitle.", spanForeground = size == 0),
                    (properties["appBarTitleAlignment"] as? NativelyValue.IntValue)?.value?.toInt() ?: 0,
                    (properties["appBarExpandedTitleAlignment"] as? NativelyValue.IntValue)?.value?.toInt() ?: 0,
                    titleForeground = if (size == 0) null else appBarLabelColor(properties, "appBarTitle."),
                    subtitleForeground = if (size == 0) null else appBarLabelColor(properties, "appBarSubtitle."),
                )
                val elevation = (properties["appBarElevation"] as? NativelyValue.DoubleValue)?.value
                nativeBar.scaffoldInsets = (properties["appBarScaffoldInsets"] as? NativelyValue.StringValue)
                    ?.let { NativelyAppBar.decodeScaffoldInsets(it.value, density.toDouble()) }
                nativeBar.applyTheme((properties["nativeTheme"] as? NativelyValue.StringValue)?.let {
                    NativelyThemePalette.decode(it.value)
                }, paint, elevation?.let { (it * density).toFloat() })
            }
            val lift = (properties["appBarScrolledUnderElevation"] as? NativelyValue.DoubleValue)
                ?.value?.takeIf { "searchNode" !in properties }
            nativeBar.setScrolledUnderElevation(lift?.let { (it * density).toFloat() })
        }
    }

    // Associate results and configure the current editor before one-shot intents.
    private fun associateSearchControls(
        shadowSearch: Map<Long, Map<String, NativelyValue>>,
        shadowParents: Map<Long, Long>,
        changedButtons: Set<Long>,
        commands: List<NativelyCommand>,
    ) {
        val routeRoots = pageNavigators.values.flatMap { it.ownedRoots }.toSet()
        for ((id, properties) in shadowSearch) {
            val search = registry[id] as NativelyAppBarSearch
            val owner = registry[shadowParents[id]] as NativelyAppBar
            var rootId = shadowParents[id]!!
            var ownerVisible = true
            while (rootId !in routeRoots && nodeParents[rootId] != null) {
                if (registry[rootId]?.visibility == View.INVISIBLE) ownerVisible = false
                rootId = nodeParents.getValue(rootId)
            }
            val viewport = registry[rootId]?.parent as? NativelyViewGroup ?: rootView as? NativelyViewGroup
            if (viewport != null) search.attach(owner, viewport, ownerVisible = ownerVisible)
            val resultsId = (properties.getValue("resultsRoot") as NativelyValue.IntValue).value
            search.attachResults(registry.getValue(resultsId))
            if (search.properties != properties || shadowParents[id] in changedButtons) {
                search.apply(properties, owner.context, owner.palette)
            }
        }
        commands.filterIsInstance<NativelyCommand.SearchActive>().forEach {
            (registry[it.id] as? NativelyAppBarSearch)?.setActive(it.active)
        }
    }

    // Admission precedes shadow construction, preparation and all live effects.
    private fun validatePublicationAdmission(
        commands: List<NativelyCommand>,
        stagingBoundary: Long?,
        publishingBoundary: Long?,
    ): NativelyWireError {
        val opening = commands.filterIsInstance<NativelyCommand.PublicationOpen>()
        if (opening.size > 1) return NativelyWireError.INVALID_PUBLICATION
        opening.singleOrNull()?.let { open ->
            val error = validatePublicationOpen(open)
            if (error != NativelyWireError.OK) return error
        }
        val heldRoots = publicationHolds.values.flatMap { listOf(it.open.oldRootId) + it.open.additionalExitRootIds } +
            opening.flatMap { listOf(it.oldRootId) + it.additionalExitRootIds }
        val heldBoundaries = publicationHolds.keys + opening.map { it.boundaryNodeId }
        fun blocked(id: Long) = publicationHolds.values.any { hold ->
            hold.open.boundaryNodeId != publishingBoundary &&
                (listOf(hold.open.oldRootId) + hold.open.additionalExitRootIds).any { isInOldPublication(id, it) }
        } || opening.any { open ->
            (listOf(open.oldRootId) + open.additionalExitRootIds).any { isInOldPublication(id, it) }
        }
        for (command in commands) {
            val affected = when (command) {
                is NativelyCommand.PublicationOpen, is NativelyCommand.PublicationStage,
                is NativelyCommand.PublicationPublish, is NativelyCommand.PublicationAbort,
                is NativelyCommand.PublicationQueryStatus,
                is NativelyCommand.CreateNode -> emptyList()
                is NativelyCommand.Navigation -> listOf(command.command.identity.navigator)
                is NativelyCommand.DeleteNode -> listOf(command.id)
                is NativelyCommand.InsertChild -> listOf(command.parentId, command.childId)
                is NativelyCommand.MoveChild -> listOf(command.parentId, command.childId)
                is NativelyCommand.RemoveChild -> listOf(command.parentId, command.childId)
                is NativelyCommand.SetFrame -> listOf(command.id)
                is NativelyCommand.SetProperty -> listOf(command.id)
                is NativelyCommand.RegisterEvent -> listOf(command.id)
                is NativelyCommand.UnregisterEvent -> listOf(command.id)
                is NativelyCommand.ScrollTo -> listOf(command.id)
                is NativelyCommand.CorrectScrollOffset -> listOf(command.id)
                is NativelyCommand.EnsureVisible -> listOf(command.id)
                is NativelyCommand.MenuActive -> listOf(command.id)
                is NativelyCommand.SearchActive -> listOf(command.id)
            }
            if (affected.any(::blocked)) return NativelyWireError.INVALID_PUBLICATION
            if (stagingBoundary == null && publishingBoundary == null &&
                affected.any { stagedNodeOwners.containsKey(it) }) {
                return NativelyWireError.INVALID_PUBLICATION
            }
            if (command is NativelyCommand.CreateNode &&
                stagingBoundary == null &&
                (publicationHolds.values.any { it.open.candidateRootId == command.id } ||
                    opening.any { it.candidateRootId == command.id })) {
                return NativelyWireError.INVALID_PUBLICATION
            }
            if (command is NativelyCommand.SetFrame && command.id in heldBoundaries &&
                command.id != publishingBoundary) {
                return NativelyWireError.PUBLICATION_GEOMETRY_MISMATCH
            }
        }

        return NativelyWireError.OK
    }

    /**
     * Retain a maximum feasible subset of fixed native orders. An anchor's
     * order minus its desired index leaves room for every intervening item.
     * A longest nondecreasing subsequence selects compatible anchors; gaps use
     * public Menu.add orders. Category zero gives the full 16-bit order range.
     */
    private fun planItemOrders(barId: Long, desired: List<Long>): Map<Long, Int> {
        require(desired.size <= 65536)
        val candidates = desired.mapIndexedNotNull { index, id ->
            val entry = platformNodes[id] as? PlatformNode.NativeItem
            val item = entry?.item
            val adjusted = item?.order?.minus(index)
            if (entry?.parentId == barId && adjusted != null &&
                adjusted in 0..(65536 - desired.size)) Triple(index, id, adjusted) else null
        }
        val tails = ArrayList<Int>()
        val previous = IntArray(candidates.size) { -1 }
        for (index in candidates.indices) {
            val value = candidates[index].third
            var low = 0
            var high = tails.size
            while (low < high) {
                val middle = (low + high) / 2
                if (candidates[tails[middle]].third <= value) low = middle + 1 else high = middle
            }
            if (low > 0) previous[index] = tails[low - 1]
            if (low == tails.size) tails.add(index) else tails[low] = index
        }
        val anchors = ArrayList<Pair<Int, Int>>()
        var cursor = tails.lastOrNull() ?: -1
        while (cursor >= 0) {
            val candidate = candidates[cursor]
            anchors.add(candidate.first to (candidate.third + candidate.first))
            cursor = previous[cursor]
        }
        anchors.reverse()
        anchors.add(desired.size to 65536)
        val result = LinkedHashMap<Long, Int>()
        var leftIndex = -1
        var leftOrder = -1
        for ((rightIndex, rightOrder) in anchors) {
            val step = (rightOrder - leftOrder) / (rightIndex - leftIndex)
            check(step >= 1)
            for (index in (leftIndex + 1) until rightIndex) {
                result[desired[index]] = leftOrder + step * (index - leftIndex)
            }
            if (rightIndex < desired.size) result[desired[rightIndex]] = rightOrder
            leftIndex = rightIndex
            leftOrder = rightOrder
        }
        check(result.size == desired.size && result.values.all { it in 0..65535 })
        check(result.values.zipWithNext().all { (left, right) -> left < right })
        return result
    }

    private fun makeAppBarEnvelope(context: Context, id: Long): NativelyAppBarEnvelope {
        val themed = ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        return NativelyAppBarEnvelope(themed).apply {
            onBodyMismatch = { dartWidth, nativeWidth, dart, native ->
                emitHostDiagnostic(id, "Natively AppBar envelope mismatch [node=$id]: Dart sized the body " +
                    "${dart}px, but MDC allocates ${native}px (envelope minus collapsed bar); " +
                    "Dart width ${dartWidth}px, native width ${nativeWidth}px.")
            }
        }
    }

    /** Developer diagnostics; the message must not contain application text. */
    internal fun emitHostDiagnostic(nodeId: Long, message: String) {
        val dispatcher = eventDispatcher
        if (dispatcher != null) {
            dispatcher(nodeId, "__natively_diagnostic__", message.toByteArray(Charsets.UTF_8))
            return
        }
        Log.e("Natively", message)
    }

    private fun menuOwnerIsAvailable(id: Long, entry: PlatformNode): Boolean {
        if (platformNodes[id] !== entry || isPublicationBlocked(id) || isStagedPublicationNode(id)) return false
if (entry is PlatformNode.NativeView) {
            val view = eventView(id)
            return view is Button && view.isEnabled && view.isShown && view.isAttachedToWindow &&
                view.getGlobalVisibleRect(android.graphics.Rect())
        }
        entry as PlatformNode.NativeItem
        val barId = entry.parentId ?: return false
        val bar = registry[barId] as? NativelyAppBar ?: return false
        val searchId = (configuredButtonProperties[barId]?.get("searchNode") as? NativelyValue.IntValue)?.value
        val search = searchId?.let { registry[it] as? NativelyAppBarSearch }
        // The envelope mounts large-title chrome without attaching its AppBar
        // identity container. Admission follows the retained native Toolbar.
        return bar.toolbar.isAttachedToWindow && bar.toolbar.isShown && search?.searchView?.isShowing != true &&
            configuredButtonProperties[id]?.get("enabled") == NativelyValue.BoolValue(true)
    }

    private fun selectNativeMenu(id: Long, owner: java.lang.ref.WeakReference<PlatformNode>, association: Long, token: Long) {
        val entry = owner.get() ?: return
        if (!menuOwnerIsAvailable(id, entry) || entry.nativeMenu?.canOpen != true || entry.nativeMenu?.owner != association) return
        if (entry.nativeMenu?.selectable(token) != true) return
        val bytes = java.nio.ByteBuffer.allocate(8).order(java.nio.ByteOrder.LITTLE_ENDIAN).putLong(token).array()
        dispatch(id, "nativeMenuSelect", bytes)
    }

    private fun openNativeMenu(id: Long) {
        val entry = platformNodes[id] ?: return
        if (!menuOwnerIsAvailable(id, entry) || bodyMenuOwner != null || registry.values.filterIsInstance<NativelyAppBar>().any { it.applicationMenuOwner != null }) return
        val menu = entry.nativeMenu?.takeIf { it.canOpen } ?: return
if (entry is PlatformNode.NativeView) {
            val container = rootView ?: return
            val presenter = bodyMenu ?: NativelyAppBarMenu(container).also { bodyMenu = it }
            bodyMenuOwner = id
            val owner = java.lang.ref.WeakReference<PlatformNode>(entry)
            val dark = (configuredButtonProperties[id]?.get("buttonBrightness") as? NativelyValue.IntValue)?.value == 0L
            presenter.open(eventView(id) ?: return, menu, dark, { selectNativeMenu(id, owner, menu.owner, it) }) { open ->
                if (!open && bodyMenuOwner == id) bodyMenuOwner = null
                if (platformNodes[id] === entry && entry.nativeMenu?.owner == menu.owner) {
                    val bytes = ByteBuffer.allocate(9).order(ByteOrder.LITTLE_ENDIAN).putLong(menu.owner).put(if (open) 1.toByte() else 0.toByte()).array()
                    dispatch(id, "nativeMenuLifecycle", bytes)
                }
            }
            return
        }
        entry as PlatformNode.NativeItem
        val bar = registry[entry.parentId] as? NativelyAppBar ?: return
        val owner = java.lang.ref.WeakReference<PlatformNode>(entry)
        val dark = bar.applicationMenuDarkTheme
        val leading = (configuredButtonProperties[entry.parentId]?.get("appBarLeadingId") as? NativelyValue.IntValue)?.value
        val visible = subtreeSlots[id] ?: entry.control ?: if (leading == id) {
            toolbarNavigationButton(bar.toolbar) ?: return
        } else {
            bar.toolbar.findViewById<View>(entry.itemId)
        }
        val anchor = visible?.takeIf { it.isAttachedToWindow && it.isShown }
            ?: if (leading == id) return else bar.toolbar
        // As for body menus, the passive Compose host belongs to the existing
        // root. The visible control independently supplies window anchor bounds.
        bar.openApplicationMenu(rootView ?: return, id, anchor, menu, dark,
            { selectNativeMenu(id, owner, menu.owner, it) },
            { open ->
                if (platformNodes[id] === entry && entry.nativeMenu?.owner == menu.owner) {
                    val bytes = ByteBuffer.allocate(9).order(ByteOrder.LITTLE_ENDIAN).putLong(menu.owner).put(if (open) 1.toByte() else 0.toByte()).array()
                    dispatch(id, "nativeMenuLifecycle", bytes)
                }
            })
    }

    private fun bindAppBarMenuTriggers(barId: Long, bar: NativelyAppBar) {
        for ((id, node) in platformNodes) if (node is PlatformNode.NativeItem && node.parentId == barId && node.control == null) {
            val view = bar.toolbar.findViewById<View>(node.itemId) ?: continue
            // Use the retained native button's click, including keyboard/AX clicks.
            // Overflow invokes the same current ordinary button callback.
            view.setOnClickListener {
                bar.toolbar.menu.performIdentifierAction(node.itemId, 0)
            }
        }
    }

    private fun makeAppBar(context: Context, id: Long): NativelyAppBar {
        val bar = NativelyAppBar.create(context)
        bar.toolbar.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> bindAppBarMenuTriggers(id, bar) }
        bar.toolbar.apply {
            setTitleTextColor(appBarDefaults(bar.context).first)
            setOnMenuItemClickListener { item ->
                val owner = platformNodes.entries.firstOrNull { (_, node) ->
                    node is PlatformNode.NativeItem && node.parentId == id && node.item === item
                }
                if (owner != null && item.isEnabled) {
                    dispatch(owner.key, "onPressed")
                    true
                } else false
            }
        }
        return bar
    }

    /** Native chrome owns rich leading; Toolbar retains navigation/up ownership. */
    private fun applyAppBarNavigation(
        barId: Long, nativeBar: NativelyAppBar, leading: Long?,
        prepared: Pair<NativelyMeasurementHost.ButtonConfiguration, Drawable?>?,
        properties: Map<Long, Map<String, NativelyValue>>,
        foreground: Int?
    ) {
        val bar = nativeBar.toolbar
        val custom = leading?.let { subtreeSlots[it] ?: (platformNodes[it] as? PlatformNode.NativeItem)?.control }
        nativeBar.setLeadingControl(custom)
        if (custom != null) {
            bar.navigationIcon = null
            bar.navigationContentDescription = null
            bar.setNavigationOnClickListener(null)
            return
        }
        val implied = leading == null && (properties[barId]?.get("appBarImpliedUp") as? NativelyValue.BoolValue)?.value == true
        val input = prepared?.first
        val palette = (properties[barId]?.get("nativeTheme") as? NativelyValue.StringValue)?.let {
            NativelyThemePalette.decode(it.value)
        }
        val enabled = leading == null || (properties[leading]?.get("enabled") as? NativelyValue.BoolValue)?.value == true
        val image = if (implied) {
            val attributes = bar.context.obtainStyledAttributes(intArrayOf(androidx.appcompat.R.attr.homeAsUpIndicator))
            try { attributes.getDrawable(0) } finally { attributes.recycle() }
        } else prepared?.second
        bar.navigationIcon = image?.mutate()?.apply {
            androidx.core.graphics.drawable.DrawableCompat.setTint(this,
                input?.iconColor ?: input?.foreground ?: foreground?.takeIf { enabled } ?:
                    input?.nativeTheme?.accent ?: input?.nativeTheme?.roles?.get("primary") ?:
                    palette?.accent ?: palette?.roles?.get("primary") ?: appBarDefaults(bar.context).second)
        }
        bar.navigationContentDescription = if (implied) bar.context.getString(androidx.appcompat.R.string.abc_action_bar_up_description)
            else input?.semanticsLabel
        bar.setNavigationOnClickListener(if (leading != null || implied) View.OnClickListener {
            if (enabled) {
                dispatch(leading ?: barId, "onPressed")
            }
        } else null)
        // Use public ViewGroup/ImageButton APIs, not Toolbar private fields.
        // This is Toolbar's existing native child, never a replacement view.
        toolbarNavigationButton(bar)?.apply {
            isEnabled = enabled
            isSelected = input?.selected == true
        }
    }

    private fun toolbarNavigationButton(toolbar: Toolbar): android.widget.ImageButton? {
        val icon = toolbar.navigationIcon ?: return null
        for (index in 0 until toolbar.childCount) {
            val child = toolbar.getChildAt(index) as? android.widget.ImageButton ?: continue
            if (child.drawable === icon) return child
        }
        return null
    }

    private fun barItemImage(context: Context, input: NativelyMeasurementHost.ButtonConfiguration): Drawable? =
        if (input.iconMetricsVersion == 1) NativelyMeasurementHost.makeConfiguredButton(context, input).icon
        else if (input.iconTag == 1) NativelyTextStyleResolver.bundledGlyph(context,
            input.iconSelector, input.iconCodePoint, input.iconSize, input.iconMirror, density) else null

    /**
     * The Toolbar's default title and action-icon colours for the current
     * configuration. Resolved fresh, because the Activity handles uiMode itself
     * and a Toolbar's own theme is fixed when it is created.
     */
    private fun liveMaterialTheme(context: Context): Context = ContextThemeWrapper(
        context.createConfigurationContext(context.resources.configuration),
        com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
    )

    private fun appBarDefaults(context: Context): Pair<Int, Int> {
        val themed = liveMaterialTheme(context)
        return MaterialColors.getColor(themed, com.google.android.material.R.attr.colorOnSurface, Color.BLACK) to
            MaterialColors.getColor(themed, com.google.android.material.R.attr.colorOnSurfaceVariant, Color.BLACK)
    }

    private fun glassSurfaceTone(context: Context): Int = MaterialColors.getColor(
        liveMaterialTheme(context), com.google.android.material.R.attr.colorSurfaceContainer, "GlassContainer"
    )

    /** Re-resolves theme defaults after a brightness change; explicit colours win. */
    private fun applyAppBarDefaults(barId: Long, bar: Toolbar) {
        val (title, icon) = appBarDefaults(bar.context)
        val palette = (configuredButtonProperties[barId]?.get("nativeTheme") as? NativelyValue.StringValue)?.let {
            NativelyThemePalette.decode(it.value)
        }
        val painted = NativelyAppBarPaint.from(configuredButtonProperties[barId].orEmpty())?.foreground
        val accent = palette?.accent ?: palette?.roles?.get("primary") ?: icon
        bar.setTitleTextColor(painted ?: palette?.roles?.get("onSurface") ?: title)
        val leading = (configuredButtonProperties[barId]?.get("appBarLeadingId") as? NativelyValue.IntValue)?.value
        val explicitTint = (leading?.let { platformNodes[it] } as? PlatformNode.NativeItem)?.tint
        bar.navigationIcon?.let { androidx.core.graphics.drawable.DrawableCompat.setTint(it, explicitTint ?: painted ?: accent) }
        platformNodes.values.forEach { node ->
            if (node is PlatformNode.NativeItem && node.parentId == barId && node.tint == null) {
                node.item?.let { MenuItemCompat.setIconTintList(it, ColorStateList.valueOf(painted?.takeIf { _ -> it.isEnabled } ?: accent)) }
            }
        }
    }

    // AppCompat rebinds the action menu and clears custom views' pressed state
    // when these setters invalidate it, even if the submitted value is unchanged.
    private fun applyHostedAppBarItemLabel(item: MenuItem, label: String) {
        if (item.title != label) item.title = label
        if (MenuItemCompat.getContentDescription(item) != label) {
            MenuItemCompat.setContentDescription(item, label)
        }
    }

    private fun applyBarItem(item: MenuItem, input: NativelyMeasurementHost.ButtonConfiguration, image: Drawable?) {
        item.icon = image
        item.isCheckable = true
        item.isChecked = input.selected
        item.title = input.semanticsLabel.orEmpty()
        MenuItemCompat.setContentDescription(item, input.semanticsLabel)
        MenuItemCompat.setTooltipText(item, input.semanticsLabel)
    }

    private fun tintAppBarItem(
        item: MenuItem, input: NativelyMeasurementHost.ButtonConfiguration, foreground: Int?, defaultTint: Int
    ): Int? {
        val explicit = input.iconColor ?: input.foreground
        val ambient = input.nativeTheme?.accent ?: input.nativeTheme?.roles?.get("primary")
        MenuItemCompat.setIconTintList(item, ColorStateList.valueOf(explicit ?: foreground ?: ambient ?: defaultTint))
        return explicit ?: ambient
    }

    private fun appBarLabelColor(properties: Map<String, NativelyValue>, prefix: String, context: Context? = this.context): Int? =
        properties[prefix + "textColor"].paintArgb(context)

    private fun appBarLabel(
        bar: Toolbar, properties: Map<String, NativelyValue>, prefix: String, spanForeground: Boolean,
    ): CharSequence? {
        val text = (properties[prefix + "text"] as? NativelyValue.StringValue)?.value ?: return null
        val size = (properties[prefix + "fontSize"] as? NativelyValue.DoubleValue)?.value ?: 0.0
        val family = (properties[prefix + "fontFamily"] as? NativelyValue.StringValue)?.value
        val weight = (properties[prefix + "fontWeight"] as? NativelyValue.IntValue)?.value?.toInt() ?: 0
        val style = (properties[prefix + "fontStyle"] as? NativelyValue.IntValue)?.value?.toInt() ?: 255
        val label = NativelyAppBar.metricTitle(bar.context, text, size, family, weight, style)
        if (spanForeground) appBarLabelColor(properties, prefix)?.let { color ->
            label.setSpan(ForegroundColorSpan(color), 0, label.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        // An explicit title or subtitle direction applies only to its text,
        // isolated inside the bar's own layout direction.
        val direction = (properties[prefix + "textDirection"] as? NativelyValue.IntValue)?.value
        return if (direction != null)
            androidx.core.text.BidiFormatter.getInstance(bar.layoutDirection == View.LAYOUT_DIRECTION_RTL)
                .unicodeWrap(label, if (direction == 0L) androidx.core.text.TextDirectionHeuristicsCompat.RTL
                    else androidx.core.text.TextDirectionHeuristicsCompat.LTR)
        else label
    }

    // -------------------------------------------------------------------------
    // Property Validation & Application
    // -------------------------------------------------------------------------

    private fun validatePropertyType(viewType: String?, name: String, value: NativelyValue): Boolean {
        if (name == "stockDialogUpdate" && viewType == "UIView") {
            return value is NativelyValue.StringValue && NativelyAlertUpdate.decode(value.value) != null
        }
        if (name == "nativeTheme" && viewType in setOf("NavigationBar", "NavigationShell", "AppBar", "UIView")) return value is NativelyValue.NullValue ||
            value is NativelyValue.StringValue && NativelyThemePalette.decode(value.value) != null
        if (name == "navigationArtwork") {
            if (viewType == "UIView") return value == NativelyValue.BoolValue(true)
            return (viewType == "NavigationBar" || viewType == "NavigationShell") &&
                NativelyTabArtwork.decode(value) != null
        }
        if (viewType == "NavigationShell") return name == "navigationShell" && value is NativelyValue.StringValue
        if (name == "hidden") return viewType !in setOf("AppBarIconButton", "AppBarSearch") &&
            (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
        if (viewType == "GlassContainer") return name == "glassAppearance" &&
            (value is NativelyValue.NullValue || value is NativelyValue.StringValue && GlassAppearance.decode(value.value) != null)
        if (viewType == "NavigationBar") return when (name) {
            "navigationBar" -> value is NativelyValue.StringValue
            "navigationBarBottomInset" -> value is NativelyValue.NullValue ||
                (value is NativelyValue.DoubleValue && value.value.isFinite() &&
                    value.value >= 0 && ceil(value.value * density) <= 0x3fffffff)
            else -> false
        }
        NativelyImageWire.valid(viewType, name, value)?.let { return it }
        if (viewType == "NativeSwitch") return NativelySwitch.validProperty(name, value)
        if (viewType == "NativeSlider") return NativelySlider.validProperty(name, value)
        if (viewType == "NativeSegmentedButton") return NativelySegmentedButton.validProperty(name, value)
        if (viewType == "NativeRefreshIndicator") return name == "refreshing" && value is NativelyValue.BoolValue
        if (viewType == "NativeLinearProgress") return NativelyLinearProgress.validProperty(name, value)
        if (viewType == "NativeCircularProgress") return NativelyCircularProgress.validProperty(name, value)
        if (viewType == "AppBarSearch") return NativelyAppBarSearch.valid(name, value)
        if (viewType in setOf("TextButton", "IconButton", "UIButton") && name == "menuAnchor") return value is NativelyValue.NullValue || value is NativelyValue.StringValue && try {
            NativelyNativeMenu.parse(contextProvider() ?: return false, value.value, minimumVersion = 3); true
        } catch (_: Exception) { false }
        if (viewType == "IconButton" && name == "hostedSubtreeRoot") return value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value > 0
        if (viewType == "IconButton" && name == "hostedSubtreeMode") return value is NativelyValue.NullValue || value == NativelyValue.IntValue(1)
        if (viewType in setOf("TextButton", "IconButton")) return NativelyMeasurementHost.validButtonProperty(name, value)
        if (viewType == "AppBarIconButton") return when {
            name == "menuAnchor" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue && try {
                val context = contextProvider() ?: return false
                NativelyNativeMenu.parse(context, value.value); true
            } catch (_: Exception) { false }
            name == "hostedSubtreeRoot" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value > 0
            name == "hostedStatusText" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue && value.value.isNotBlank() && value.value.toByteArray(Charsets.UTF_8).size <= 65535
            name == "hostedSubtreeMode" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value in 0L..1L
            name == "buttonHostedGeneric" -> value is NativelyValue.NullValue || value == NativelyValue.BoolValue(true)
            name == "buttonHostedControl" -> value is NativelyValue.NullValue || value == NativelyValue.IntValue(1)
            name in NativelyMeasurementHost.hostedBoundsProperties -> value is NativelyValue.NullValue ||
                value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0.0
            else -> NativelyMeasurementHost.validButtonProperty(name, value)
        }
        if (viewType == "AppBarEnvelope") return name == "appBarTopInset" &&
            (value is NativelyValue.NullValue ||
                value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0.0)
        if (viewType == "AppBar") return when (name) {
            "appBarStatusBarDarkIcons" -> value is NativelyValue.NullValue || value is NativelyValue.BoolValue
            "appBarElevation", "appBarScrolledUnderElevation" -> value is NativelyValue.NullValue ||
                value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0.0 &&
                (value.value * density).toFloat().isFinite()
            "appBarPaint" -> value is NativelyValue.NullValue ||
                value is NativelyValue.StringValue && NativelyAppBarPaint.decode(value.value) != null
            "appBarScaffoldInsets" -> value is NativelyValue.NullValue ||
                value is NativelyValue.StringValue && NativelyAppBar.decodeScaffoldInsets(value.value, density.toDouble()) != null
            "appBarStartPadding", "appBarEndPadding", "appBarTitleSpacing",
            "appBarActionsPaddingStart", "appBarActionsPaddingTop", "appBarActionsPaddingEnd",
            "appBarActionsPaddingBottom" -> value is NativelyValue.NullValue ||
                value is NativelyValue.DoubleValue && NativelyAppBar.validPadding(value.value, density.toDouble())
            "appBarTitleSize" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value in 0L..2L
            "appBarDirection" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value in 0L..1L
            "searchNode", "appBarLeadingId", "appBarTitleRoot" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value > 0
            "appBarImpliedUp" -> value is NativelyValue.NullValue || value is NativelyValue.BoolValue
            "appBarTitleAlignment", "appBarExpandedTitleAlignment" -> value is NativelyValue.NullValue ||
                value is NativelyValue.IntValue && value.value in 1L..2L
            else -> if (name.startsWith("appBarSubtitle.")) when (name.removePrefix("appBarSubtitle.")) {
                "text", "fontFamily" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue
                "textColor" -> value is NativelyValue.NullValue || value.isPaintColor
                "fontSize" -> value is NativelyValue.NullValue || value is NativelyValue.DoubleValue &&
                    value.value.isFinite() && value.value > 0.0 && value.value <= 4096.0
                "fontWeight" -> value is NativelyValue.NullValue || value is NativelyValue.IntValue &&
                    value.value in 100L..900L && value.value % 100L == 0L
                "fontStyle", "textDirection" -> value is NativelyValue.NullValue ||
                    value is NativelyValue.IntValue && value.value in 0L..1L
                else -> false
            } else name.startsWith("appBarTitle.") &&
                validatePropertyType("UILabel", name.removePrefix("appBarTitle."), value)
        }
        if (name in setOf("hostedPreferredWidth", "hostedPreferredHeight")) return viewType == "UIView" &&
            (value is NativelyValue.NullValue || value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0.0 &&
                ceil(value.value * density) <= 0x3fffffff)
        return when (name) {
            "backgroundColor" -> value.isPaintColor || value is NativelyValue.NullValue
            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> value.value in 0.0..1.0
                is NativelyValue.NullValue -> true
                else -> false
            }
            "text" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue ||
                        (value is NativelyValue.AttributedTextValue && value.value.runs.all {
                            it.fontSize.isFinite() && (it.fontSize > 0 || (viewType == "UITextView" || viewType == "NativeParagraph") && it.fontSize == 0.0) && it.fontWeight in 100..900 && it.fontWeight % 100 == 0 && it.fontStyle in 0..1
                        }) ||
                        value is NativelyValue.NullValue)
            "title" -> (viewType == null || isButtonType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "textColor" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value.isPaintColor || value is NativelyValue.NullValue)
            "maxLines" -> (viewType == null || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView") &&
                    (value is NativelyValue.NullValue || value is NativelyValue.IntValue && value.value in 1L..Int.MAX_VALUE.toLong())
            "textSoftWrap" -> (viewType == null || viewType == "NativeParagraph" || viewType == "UITextView") &&
                    (value is NativelyValue.NullValue || value is NativelyValue.BoolValue)
            "sectionHeading" -> viewType == "NativeParagraph" &&
                    (value is NativelyValue.NullValue || value is NativelyValue.BoolValue)
            "textOverflow" -> (viewType == null || viewType == "NativeParagraph" || viewType == "UITextView") &&
                    (value is NativelyValue.NullValue || value is NativelyValue.IntValue && (value.value == 0L || viewType == "NativeParagraph" && value.value in 1L..3L))
            "fontSize" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.DoubleValue && value.value.isFinite() &&
                        (value.value > 0.0 || (viewType == "UITextView" || viewType == "NativeParagraph") && value.value == 0.0)) || value is NativelyValue.NullValue)
            "fontWeight" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value in 100..900) || value is NativelyValue.NullValue)
            "fontStyle" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "fontGlyph" -> viewType == "UILabel" && when (value) {
                is NativelyValue.StringValue -> runCatching { NativelyTextStyleResolver.glyphLabel(requireNotNull(context), value.value) }.isSuccess
                is NativelyValue.NullValue -> true
                else -> false
            }
            "hostedButtonGlyph" -> viewType == "UILabel" && when (value) {
                is NativelyValue.StringValue -> runCatching {
                    NativelyHostedGlyph.decode(requireNotNull(context), value.value)
                }.isSuccess
                is NativelyValue.NullValue -> true
                else -> false
            }
            "fontFamily" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "textAlign" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value in 0L..2L) || value is NativelyValue.NullValue)
            "interactiveSelectionEnabled" -> (viewType == null || isSelectableTextType(viewType)) &&
                    (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "semanticsLabel" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "borderWidth" -> (value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue
            "borderColor" -> value.isPaintColor || value is NativelyValue.NullValue
            "borderStyle" -> value is NativelyValue.IntValue || value is NativelyValue.NullValue
            "borders" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue &&
                (!value.value.trimStart().startsWith("[") || runCatching { decodeColorBorders(value.value) }.isSuccess)

            "borderRadius" -> (value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue
            "borderRadiusCorners" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "shape" -> (value is NativelyValue.IntValue && value.value in 0L..2L) || value is NativelyValue.NullValue
            "clipOval" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "clipBehavior" -> (value is NativelyValue.IntValue && value.value in 0L..1L) || value is NativelyValue.NullValue
            "transform" -> when (value) {
                is NativelyValue.StringValue -> isSupported2dTransform(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "transformAlignment", "transformOrigin" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "transformHitTests" -> (value is NativelyValue.BoolValue && value.value) || value is NativelyValue.NullValue
            "gradientType" -> when (value) {
                is NativelyValue.StringValue -> isSupportedGradientDescriptor(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "gradientColors" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue &&
                (!value.value.trimStart().startsWith("[") || runCatching { NativelyColor.decodeList(value.value) }.isSuccess)
            "gradientStops" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue

            "shadows" -> when (value) {
                is NativelyValue.StringValue -> if (value.value.trimStart().startsWith("[")) runCatching { decodeColorShadows(value.value) }.isSuccess else hasOnlyNormalBlurStyles(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "imageCenterSlice" -> value is NativelyValue.NullValue || decorationCenterSlice(value) != null
            "imageUri" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "imageFit" -> (value is NativelyValue.IntValue && value.value in 0L..6L) || value is NativelyValue.NullValue
            "imageRepeat" -> (value is NativelyValue.IntValue && value.value in 0L..3L) || value is NativelyValue.NullValue
            "imageOpacity" -> (value is NativelyValue.DoubleValue && value.value in 0.0..1.0) || value is NativelyValue.NullValue
            "imageScale" -> (value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue
            "imageAlignment" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "backgroundBlendMode" -> value is NativelyValue.NullValue
            "isForeground" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "scrollDirection" -> (value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue
            "keyboardDismissBehavior" -> (viewType == null || isScrollType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..2L) || value is NativelyValue.NullValue)
            "reverse" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "keepsEndVisible", "scrollPageSnapping", "groupedSectionList" -> (viewType == null || isScrollType(viewType)) &&
                (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "textDirection" ->
                (viewType == null || isScrollType(viewType) || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax" -> (value is NativelyValue.DoubleValue && !value.value.isNaN() && !value.value.isInfinite() && value.value >= 0.0) || value is NativelyValue.NullValue
            "scrollEnabled", "scrollbarVisible" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "contentScrollView" -> (viewType == null || isScrollType(viewType)) &&
                (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "placeholder" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "placeholderColor" -> (viewType == null || isEditableTextType(viewType)) &&
                (value.isPaintColor || value is NativelyValue.NullValue)
            "placeholderFontSize" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue)
            "placeholderFontWeight" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 100..900) || value is NativelyValue.NullValue)
            "placeholderFontStyle" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..1L) || value is NativelyValue.NullValue)
            "placeholderFontFamily" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "editorVisualHeight" -> (viewType == null || viewType == "UIView" || isEditableTextType(viewType)) &&
                ((value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0.0) ||
                    value is NativelyValue.NullValue)
            "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    ((value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue)
            "isFocused", "readOnly", "obscureText", "autocorrect", "enableSuggestions",
            "numberSigned", "numberDecimal", "selectAllOnFocus" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "enabled" -> (viewType == null || viewType == "UIButton" || isEditableTextType(viewType)) &&
                (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "keyboardType" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..12L) || value is NativelyValue.NullValue)
            "textInputAction" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && (value.value in 0L..7L || value.value == 12L)) || value is NativelyValue.NullValue)
            "textCapitalization" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..3L) || value is NativelyValue.NullValue)
            "selectionBase", "selectionExtent", "composingStart", "composingEnd" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value >= -1L) || value is NativelyValue.NullValue)
            "autofillEnabled" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "autofillHints", "autofillGroupId" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "finishAutofillContext" -> (viewType == null || isContainerType(viewType)) &&
                value is NativelyValue.StringValue &&
                (value.value == "commit" || value.value == "cancel")
            else -> false
        }
    }

    private fun decodeColorBorders(encoded: String): Array<BorderSideConfig> {
        val rows = NativelyColor.descriptorItems(encoded)
        require(rows.length() == 4)
        return Array(4) { index ->
            val row = rows.getJSONArray(index)
            require(row.length() == 3)
            val width = NativelyColor.finiteNumber(row[0])
            val style = NativelyColor.finiteNumber(row[2])
            require(width >= 0 && (style == 0.0 || style == 1.0))
            BorderSideConfig(width = width, style = style.toInt(), colorValue = NativelyColor.decodeRecord(row[1]))
        }
    }

    private fun decodeColorShadows(encoded: String): ArrayList<ShadowConfig> {
        val rows = NativelyColor.descriptorItems(encoded)
        return ArrayList((0 until rows.length()).map { index ->
            val row = rows.getJSONArray(index)
            require(row.length() == 6)
            val dx = NativelyColor.finiteNumber(row[1]); val dy = NativelyColor.finiteNumber(row[2])
            val blur = NativelyColor.finiteNumber(row[3]); val spread = NativelyColor.finiteNumber(row[4])
            require(blur >= 0 && NativelyColor.finiteNumber(row[5]) == 0.0)
            ShadowConfig(dx = dx, dy = dy, blur = blur, spread = spread,
                colorValue = NativelyColor.decodeRecord(row[0]))
        })
    }

    private fun applyProperty(view: View, nodeId: Long, name: String, value: NativelyValue) {
        platformNodes[nodeId]?.adaptivePaint?.let { paint ->
            if (NativelyColor.hasAndroidSource(value)) paint[name] = value else paint.remove(name)
        }
        if (value is NativelyValue.ExtendedColorValue) {
            val text = when (view) {
                is NativelyParagraph -> view.textView
                is TextView -> view
                else -> null
            }
            if (name == "textColor" && text != null) {
                text.setTextColor(value.value.stateList(view.context))
                textStyles.getOrPut(nodeId) { TextViewStyle() }.colorOverridden = true
                return
            }
            if (name == "backgroundColor" || name == "borderColor") {
                val state = getOrCreateDecorationState(nodeId)
                if (name == "backgroundColor") {
                    state.backgroundColorValue = value.value
                    state.backgroundColor = null
                } else {
                    state.borderColorValue = value.value
                    state.borderColor = null
                }
                applyDecoration(view, nodeId)
            } else {
                // These existing control setters accept sRGB integers. Conversion
                // does not replace the control or its native state selection.
                applyProperty(view, nodeId, name, NativelyValue.ColorValue(value.value.toArgb(view.context, view.drawableState).toLong() and 0xffffffffL))
            }
            return
        }

        if (view is NativelyRefreshViewport && name == "refreshing" && value is NativelyValue.BoolValue) {
            view.applyRefreshing(value.value)
            return
        }
        if (view is NativelySegmentedButton && view.applyProperty(name, value)) return
        if (view is NativelyLinearProgress && view.applyProperty(name, value)) return
        if (view is NativelySlider) {
            when (name) {
                "sliderPosition" -> { view.applyPosition((value as NativelyValue.DoubleValue).value.toFloat()); return }
                "enabled" -> { view.isEnabled = (value as NativelyValue.BoolValue).value; return }
                "semanticsLabel" -> {
                    view.contentDescription = (value as? NativelyValue.StringValue)?.value
                    return
                }
                "textDirection" -> {
                    view.applyDirection((value as? NativelyValue.StringValue)?.value)
                    return
                }
            }
        }
        if (view is NativelySwitch) {
            when (name) {
                "checked" -> { view.applyChecked((value as NativelyValue.BoolValue).value); return }
                "enabled" -> { view.isEnabled = (value as NativelyValue.BoolValue).value; return }
                "semanticsLabel" -> {
                    view.contentDescription = (value as? NativelyValue.StringValue)?.value
                    return
                }
            }
        }
        if (view is NativelyViewGroup && name == "listTileChildSlot") {
            view.listTileChildSlot = (value as NativelyValue.IntValue).value.toInt()
            return
        }
        if (view is NativelyListTile && name == "listTile" && value is NativelyValue.StringValue) {
            NativelyListTile.Configuration.decode(view.context, value.value)?.let(view::configure)
            return
        }
        if (view is NativelyParagraph) {
            if (name == "sectionHeading") {
                ViewCompat.setAccessibilityHeading(view, value == NativelyValue.BoolValue(true))
                return
            }

            val handled = when (name) {
                "maxLines" -> { view.lineLimit = (value as? NativelyValue.IntValue)?.value?.toInt() ?: Int.MAX_VALUE; true }
                "textSoftWrap" -> { view.softWrap = value != NativelyValue.BoolValue(false); true }
                "textOverflow" -> { view.overflow = (value as? NativelyValue.IntValue)?.value?.toInt() ?: 0; true }
                "semanticsLabel" -> { view.explicitAccessibilityLabel = (value as? NativelyValue.StringValue)?.value; true }
                "text", "textColor", "fontSize", "fontWeight", "fontStyle", "fontFamily", "textAlign", "textDirection" -> {
                    applyProperty(view.textView, nodeId, name, value)
                    true
                }
                else -> false
            }
            if (handled) { view.contentDidChange(); return }
        }
        if (applyNativeImage(view, nodeId, name, value)) return
        if (view is NativelyCircularProgress) return
        if (view is NativelyViewGroup && name in setOf("hostedPreferredWidth", "hostedPreferredHeight")) {
            if (name == "hostedPreferredWidth") view.hostedPreferredWidth = (value as? NativelyValue.DoubleValue)?.value
            else view.hostedPreferredHeight = (value as? NativelyValue.DoubleValue)?.value
            return
        }
        when (name) {
            "groupedSectionList" -> {
                val state = getOrCreateDecorationState(nodeId)
                state.groupedSectionList = value == NativelyValue.BoolValue(true)
                applyDecoration(view, nodeId)
            }
            "glassAppearance" -> if (view is NativelyGlassSurface) {
                view.applyAppearance((value as? NativelyValue.StringValue)?.value?.let { GlassAppearance.decode(it, view.context) })
            }
            "backgroundColor" -> when (value) {
                is NativelyValue.ColorValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundColorValue = null
                    state.backgroundColor = value.argb
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundColorValue = null
                    state.backgroundColor = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    view.alpha = value.value.toFloat()
                }
                is NativelyValue.NullValue -> {
                    view.alpha = 1.0f
                }
                else -> {}
            }

            "text" -> when (value) {
                is NativelyValue.StringValue -> {
                    if (view is NativelyEditText) {
                        view.isProgrammaticUpdate = true
                        try {
                            if (view.text?.toString() != value.value) {
                                // Keep the live Editable/InputConnection during formatter
                                // corrections; setText restarts the IME and drops queued input.
                                view.editableText.replace(0, view.length(), value.value)
                            }
                        } finally {
                            view.isProgrammaticUpdate = false
                        }
                    } else {
                        (view as? TextView)?.text = value.value
                    }
                }
                is NativelyValue.AttributedTextValue -> {
                    (view as? TextView)?.let { tv ->
                        tv.text = NativelyTextStyleResolver.buildSpannable(
                            value.value,
                            contextProvider(),
                            density
                        )
                    }
                }
                is NativelyValue.NullValue -> (view as? TextView)?.text = ""
                else -> {}
            }

            "title" -> when (value) {
                is NativelyValue.StringValue -> (view as? Button)?.text = value.value
                is NativelyValue.NullValue -> (view as? Button)?.text = ""
                else -> {}
            }

            "textColor" -> when (value) {
                is NativelyValue.ColorValue -> (view as? TextView)?.let {
                    textStyles.getOrPut(nodeId) { TextViewStyle() }.colorOverridden = true
                    it.setTextColor(NativelyTextStyleResolver.resolveColor(value.argb))
                }
                is NativelyValue.NullValue -> (view as? TextView)?.let {
                    textStyles.getOrPut(nodeId) { TextViewStyle() }.colorOverridden = false
                    it.setTextColor(currentTextColors(it))
                }
                else -> {}
            }

            "maxLines" -> (view as? TextView)?.maxLines = when (value) {
                is NativelyValue.IntValue -> value.value.toInt()
                else -> Int.MAX_VALUE
            }

            "textSoftWrap" -> (view as? TextView)?.setHorizontallyScrolling(
                value is NativelyValue.BoolValue && !value.value
            )

            "textOverflow" -> (view as? TextView)?.ellipsize = null

            "fontSize" -> when (value) {

                is NativelyValue.DoubleValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = 14.0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontWeight" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = 400
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontStyle" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = 0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontGlyph" -> {
                val label = view as? android.widget.TextView ?: return
                if (value is NativelyValue.StringValue) {
                    val glyph = NativelyTextStyleResolver.glyphLabel(requireNotNull(context), value.value)
                    label.typeface = glyph.first
                    label.text = glyph.second
                    label.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, (glyph.third * density).toFloat())
                    label.gravity = android.view.Gravity.CENTER
                } else label.text = null
            }
            "hostedButtonGlyph" -> (view as? NativelyLabel)?.let { label ->
                label.hostedGlyph = (value as? NativelyValue.StringValue)?.let {
                    NativelyHostedGlyph.decode(label.context, it.value)
                }
            }
            "fontFamily" -> when (value) {
                is NativelyValue.StringValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = null
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "textAlign" -> when (value) {
                is NativelyValue.IntValue -> {
                    val hGravity = when (value.value) {
                        0L -> Gravity.LEFT
                        1L -> Gravity.RIGHT
                        2L -> Gravity.CENTER_HORIZONTAL
                        else -> Gravity.START
                    }
                    (view as? TextView)?.let { tv ->
                        tv.gravity = (tv.gravity and Gravity.VERTICAL_GRAVITY_MASK) or hGravity
                    }
                }
                is NativelyValue.NullValue -> {
                    (view as? TextView)?.let { tv ->
                        tv.gravity = (tv.gravity and Gravity.VERTICAL_GRAVITY_MASK) or Gravity.START
                    }
                }
                else -> {}
            }

            "interactiveSelectionEnabled" -> when (value) {
                is NativelyValue.BoolValue -> {
                    (view as? NativelySelectableTextView)?.let { selectable ->
                        selectable.setTextIsSelectable(value.value)
                        // setTextIsSelectable(false) may restore TextView's prior
                        // clickable state. Keep an admitted onTap callback live
                        // without re-enabling long-press selection.
                        if (registeredEvents.any {
                                it.nodeId == nodeId &&
                                    it.eventType != "scroll" &&
                                    it.eventType != "scrollAnimationEnd"
                            }) {
                            selectable.isClickable = true
                        }
                    }
                }
                is NativelyValue.NullValue ->
                    (view as? NativelySelectableTextView)?.setTextIsSelectable(true)
                else -> {}
            }

            "placeholder" -> when (value) {
                is NativelyValue.StringValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.nativelyPlaceholder = value.value
                    editor.rebuildPlaceholder(density)
                }
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.nativelyPlaceholder = null
                    editor.rebuildPlaceholder(density)
                }
                else -> {}
            }
            "placeholderColor", "placeholderFontSize", "placeholderFontWeight",
            "placeholderFontStyle", "placeholderFontFamily" ->
                applyPlaceholderStyle(view as? NativelyEditText, name, value)
            "editorVisualHeight" -> {
                getOrCreateDecorationState(nodeId).editorVisualHeight =
                    (value as? NativelyValue.DoubleValue)?.value
                applyDecoration(view, nodeId)
            }
            "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom" ->
                applyEditableContentPadding(view as? NativelyEditText, name, value)
            "isFocused" -> when (value) {
                is NativelyValue.BoolValue ->
                    (view as? NativelyEditText)?.setNativeFocus(value.value)
                is NativelyValue.NullValue ->
                    (view as? NativelyEditText)?.setNativeFocus(false)
                else -> {}
            }
            "readOnly" -> when (value) {
                is NativelyValue.BoolValue -> (view as? NativelyEditText)?.setReadOnly(value.value)
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.setReadOnly(false)
                else -> {}
            }
            "enabled" -> when (value) {
                is NativelyValue.BoolValue -> view.isEnabled = value.value
                is NativelyValue.NullValue -> view.isEnabled = true
                else -> {}
            }
            "obscureText" -> when (value) {
                is NativelyValue.BoolValue -> (view as? NativelyEditText)?.setObscureText(value.value)
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.setObscureText(false)
                else -> {}
            }
            "keyboardType", "numberSigned", "numberDecimal", "textCapitalization",
            "autocorrect", "enableSuggestions" -> applyEditableInputType(view as? NativelyEditText, name, value)
            "textInputAction" -> when (value) {
                is NativelyValue.IntValue -> (view as? NativelyEditText)?.setTextInputAction(value.value.toInt())
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.setTextInputAction(if (editor.nativelySingleLine) 2 else 12)
                }
                else -> {}
            }
            "selectionBase", "selectionExtent", "composingStart", "composingEnd" -> {
                val editor = view as? NativelyEditText
                val offset = (value as? NativelyValue.IntValue)?.value?.toInt() ?: -1
                when (name) {
                    "selectionBase" -> editor?.desiredSelectionBase = offset
                    "selectionExtent" -> editor?.desiredSelectionExtent = offset
                    "composingStart" -> editor?.desiredComposingStart = offset
                    "composingEnd" -> editor?.desiredComposingEnd = offset
                }
                // Applied atomically once after the complete mutation batch.
            }
            "selectAllOnFocus" -> {
                val enabled = (value as? NativelyValue.BoolValue)?.value ?: false
                (view as? NativelyEditText)?.setSelectAllOnFocus(enabled)
            }
            "autofillEnabled" -> {
                val editor = view as? NativelyEditText
                val enabled = (value as? NativelyValue.BoolValue)?.value ?: false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    editor?.importantForAutofill = if (enabled) {
                        View.IMPORTANT_FOR_AUTOFILL_YES
                    } else {
                        View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                    }
                    if (!enabled) editor?.setAutofillHints(null)
                }
            }
            "autofillHints" -> {
                val editor = view as? NativelyEditText
                val canonical = when (value) {
                    is NativelyValue.StringValue -> parseAutofillHints(value.value)
                    else -> emptyList()
                }
                editor?.nativelyAutofillHints = canonical
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    editor?.setAutofillHints(
                        *canonical.map(::mapAndroidAutofillHint).toTypedArray()
                    )
                }
            }
            "autofillGroupId" -> {
                (view as? NativelyEditText)?.nativelyAutofillGroupId =
                    (value as? NativelyValue.StringValue)?.value
            }
            "finishAutofillContext" -> {
                lastAutofillContextAction = (value as? NativelyValue.StringValue)?.value
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val manager = view.context.getSystemService(AutofillManager::class.java)
                    when (lastAutofillContextAction) {
                        "commit" -> manager?.commit()
                        "cancel" -> manager?.cancel()
                    }
                }
            }
            "semanticsLabel" -> when (value) {
                is NativelyValue.StringValue -> {
                    view.contentDescription = value.value
                    if (view is TextView && view !is Button && view !is EditText &&
                        view !is NativelySelectableTextView) {
                        view.importantForAccessibility = if (value.value.isEmpty()) View.IMPORTANT_FOR_ACCESSIBILITY_NO
                            else View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
                    }
                }
                is NativelyValue.NullValue -> {
                    view.contentDescription = null
                    if (view is TextView && view !is Button && view !is EditText &&
                        view !is NativelySelectableTextView) {
                        view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
                    }
                }
                else -> {}
            }

            "borderWidth" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderWidth = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderWidth = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderColor" -> when (value) {
                is NativelyValue.ColorValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderColor = value.argb
                    state.borderColorValue = null
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderColor = null
                    state.borderColorValue = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderStyle" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderStyle = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderStyle = 1
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borders" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    if (value.value.trimStart().startsWith("[")) {
                        state.perSideBorders = decodeColorBorders(value.value)
                        applyDecoration(view, nodeId)
                        return
                    }
                    val sideStrings = value.value.split(";")
                    if (sideStrings.size == 4) {
                        fun parseSide(str: String): BorderSideConfig {
                            val parts = str.split(",")
                            if (parts.size == 3) {
                                val w = parts[0].toDoubleOrNull() ?: 0.0
                                val c = parts[1].toLongOrNull() ?: 0L
                                val st = parts[2].toIntOrNull() ?: 1
                                return BorderSideConfig(w, c, st)
                            }
                            return BorderSideConfig()
                        }
                        state.perSideBorders = arrayOf(
                            parseSide(sideStrings[0]),
                            parseSide(sideStrings[1]),
                            parseSide(sideStrings[2]),
                            parseSide(sideStrings[3])
                        )
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.perSideBorders = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderRadius" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadius = value.value
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadius = 0.0
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderRadiusCorners" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val corners = value.value.split(",").mapNotNull { it.toFloatOrNull() }
                    if (corners.size == 8) {
                        state.borderRadiusCorners = corners.toFloatArray()
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "shape" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shape = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shape = 0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "clipOval" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isClipOval = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isClipOval = false
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "clipBehavior" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.clipBehavior = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.clipBehavior = 0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientType" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientType = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientType = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientColors" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientColors = value.value
                    state.gradientColorValues = if (value.value.trimStart().startsWith("[")) NativelyColor.decodeList(value.value) else null
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientColors = null
                    state.gradientColorValues = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientStops" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientStops = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientStops = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "shadows" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    if (value.value.trimStart().startsWith("[")) {
                        state.shadows = decodeColorShadows(value.value)
                        applyDecoration(view, nodeId)
                        return
                    }
                    val parts = value.value.split(";")
                    val list = ArrayList<ShadowConfig>()
                    for (item in parts) {
                        val sub = item.split(",")
                        if (sub.size >= 5) {
                            val color = sub[0].toLongOrNull() ?: 0L
                            val dx = sub[1].toDoubleOrNull() ?: 0.0
                            val dy = sub[2].toDoubleOrNull() ?: 0.0
                            val blur = sub[3].toDoubleOrNull() ?: 0.0
                            val spread = if (sub.size >= 6) sub[4].toDoubleOrNull() ?: 0.0 else 0.0
                            val style = if (sub.size >= 6) sub[5].toIntOrNull() ?: 0 else 0
                            list.add(ShadowConfig(color, dx, dy, blur, spread, style))
                        }
                    }
                    state.shadows = list
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shadows.clear()
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageCenterSlice" -> {
                val state = getOrCreateDecorationState(nodeId)
                state.imageCenterSlice = decorationCenterSlice(value)
                applyDecoration(view, nodeId)
            }

            "imageUri" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageUri = value.value
                    loadImage(value.value, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageUri = null
                    state.bitmap = null
                    state.imageError = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageFit" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageFit = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageFit = 6
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageRepeat" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageRepeat = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageRepeat = 3
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageOpacity" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageOpacity = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageOpacity = 1.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageScale" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageScale = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageScale = 1.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageAlignment" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.imageAlignment = p[0] to p[1]
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageAlignment = 0.0 to 0.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "backgroundBlendMode" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundBlendMode = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundBlendMode = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "isForeground" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isForeground = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isForeground = false
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "transform" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.rawTransformString = value.value
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.rawTransformString = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformAlignment" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.transformAlignment = p[0] to p[1]
                    }
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformAlignment = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformOrigin" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.transformOrigin = p[0] to p[1]
                    }
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformOrigin = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformHitTests" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformHitTests = value.value
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformHitTests = true
                }
                else -> {}
            }

            "scrollDirection" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.IntValue -> view.scrollDirection = value.value.toInt()
                    is NativelyValue.NullValue -> view.scrollDirection = 0
                    else -> {}
                }
            }

            "keyboardDismissBehavior" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.IntValue -> view.keyboardDismissBehavior = value.value.toInt()
                    is NativelyValue.NullValue -> view.keyboardDismissBehavior = 0
                    else -> {}
                }
            }

            "reverse" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.isReverse = value.value
                    is NativelyValue.NullValue -> view.isReverse = false
                    else -> {}
                }
            }

            "scrollPageSnapping" -> if (view is NativelyScrollView) {
                view.pageSnapping = (value as? NativelyValue.BoolValue)?.value
            }

            "keepsEndVisible" -> if (view is NativelyScrollView) {
                view.keepsEndVisible = (value as? NativelyValue.BoolValue)?.value ?: false
            }

            "textDirection" -> when (view) {
                is NativelyScrollView -> when (value) {
                    is NativelyValue.IntValue -> view.logicalTextDirection = value.value.toInt()
                    is NativelyValue.NullValue -> view.logicalTextDirection = 1
                    else -> {}
                }
                is TextView -> {
                    when (value) {
                        is NativelyValue.IntValue -> {
                            val isRtl = value.value == 0L
                            // Flutter TextDirection is explicit paragraph direction.
                            // Set both Android textDirection (bidi heuristic) and
                            // layoutDirection so START/END gravity and paragraph
                            // direction resolve consistently on the native view.
                            view.textDirection = if (isRtl) {
                                View.TEXT_DIRECTION_RTL
                            } else {
                                View.TEXT_DIRECTION_LTR
                            }
                            view.layoutDirection = if (isRtl) {
                                View.LAYOUT_DIRECTION_RTL
                            } else {
                                View.LAYOUT_DIRECTION_LTR
                            }
                        }
                        is NativelyValue.NullValue -> {
                            view.textDirection = View.TEXT_DIRECTION_INHERIT
                            view.layoutDirection = View.LAYOUT_DIRECTION_INHERIT
                        }
                        else -> {}
                    }
                }
            }

            "contentWidth" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.contentWidth = value.value
                    is NativelyValue.NullValue -> view.contentWidth = 0.0
                    else -> {}
                }
            }

            "contentHeight" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.contentHeight = value.value
                    is NativelyValue.NullValue -> view.contentHeight = 0.0
                    else -> {}
                }
            }

            "preparedScrollMin" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.preparedScrollMin = value.value
                    is NativelyValue.NullValue -> view.preparedScrollMin = 0.0
                    else -> {}
                }
            }

            "appBarTopInset" -> if (view is NativelyAppBarEnvelope) {
                view.topInset = ((value as? NativelyValue.DoubleValue)?.value ?: 0.0)
                    .let { kotlin.math.round(it * density).toInt() }
            }

            // The owning AppBar or configured Material sheet selects its primary
            // native nested scrolling child. Other scroll views keep defaults.
            "contentScrollView" -> if (view is NativelyScrollView) {
                val nested = value == NativelyValue.BoolValue(true)
                if (view.isNestedScrollingEnabled != nested) {
                    view.isNestedScrollingEnabled = nested
                    view.requestLayout()
                }
            }

            "preparedScrollMax" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.preparedScrollMax = value.value
                    is NativelyValue.NullValue -> view.preparedScrollMax = Double.MAX_VALUE
                    else -> {}
                }
            }

            "scrollEnabled" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.isScrollEnabled = value.value
                    is NativelyValue.NullValue -> view.isScrollEnabled = true
                    else -> {}
                }
            }

            "scrollbarVisible" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.scrollbarVisible = value.value
                    is NativelyValue.NullValue -> view.scrollbarVisible = false
                    else -> {}
                }
            }
        }
    }

    fun applyDecoration(view: View, nodeId: Long) {
        val state = decorationStates[nodeId] ?: return
        if (state.imageSourceToken != null) { notifyNativeImage(state, nodeId); return }
        val currentDensity = density
        val drawable = state.decorationDrawable ?: NativelyBoxDecorationDrawable(currentDensity).also {
            state.decorationDrawable = it
        }
        drawable.colorContext = view.context
        drawable.updateDensity(currentDensity)

        val defaultCanvas = if (state.groupedSectionList &&
            (state.isForeground || state.backgroundColor == null && state.gradientType == null && state.bitmap == null)
        ) {
            MaterialColors.getColor(liveMaterialTheme(view.context),
                com.google.android.material.R.attr.colorSurfaceContainerLow, Color.TRANSPARENT)
        } else null
        drawable.backgroundColor = state.backgroundColor?.toInt() ?: defaultCanvas.takeUnless { state.isForeground }
        drawable.backgroundColorValue = state.backgroundColorValue
        drawable.visibleHeight = state.editorVisualHeight?.let { (it * currentDensity).toFloat() }
        drawable.shape = state.shape
        drawable.isClipOval = state.isClipOval
        drawable.borderRadius = NativelyDensity.toDevicePixels(state.borderRadius, currentDensity).toFloat()
        drawable.borderRadiusCorners = state.borderRadiusCorners?.map { NativelyDensity.toDevicePixels(it.toDouble(), currentDensity).toFloat() }?.toFloatArray()
        drawable.borderWidth = NativelyDensity.toDevicePixels(state.borderWidth ?: 0.0, currentDensity).toFloat()
        drawable.borderColor = state.borderColor?.toInt()
        drawable.borderColorValue = state.borderColorValue
        drawable.borderStyle = state.borderStyle
        drawable.perSideBorders = state.perSideBorders
        drawable.gradientType = state.gradientType
        drawable.gradientColorValues = state.gradientColorValues
        drawable.gradientColors = state.gradientColors?.split(",")?.mapNotNull { it.toLongOrNull()?.toInt() }?.toIntArray()
        drawable.gradientStops = state.gradientStops?.takeIf { it.isNotEmpty() }?.split(",")?.mapNotNull { it.toFloatOrNull() }?.toFloatArray()
        drawable.shadows = state.shadows
        drawable.bitmap = state.bitmap
        drawable.imageCenterSlice = state.imageCenterSlice
        drawable.imageFit = state.imageFit
        drawable.imageRepeat = state.imageRepeat
        drawable.imageOpacity = state.imageOpacity.toFloat()
        drawable.imageScale = state.imageScale.toFloat()
        drawable.imageAlignment = state.imageAlignment
        drawable.backgroundBlendMode = state.backgroundBlendMode

        if (state.isForeground) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                view.foreground = drawable
            }
            if (view.background === drawable) {
                view.background = null
            }
            if (view.background == null || view.background === state.groupedCanvasUnderlay) {
                state.groupedCanvasUnderlay = defaultCanvas?.let(::ColorDrawable)
                if (view.background != null || state.groupedCanvasUnderlay != null) {
                    view.background = state.groupedCanvasUnderlay
                }
            }
        } else {
            state.groupedCanvasUnderlay = null
            view.background = drawable
            if (view is NativelyEditText) {
                // When a border is omitted, retain the native stateful drawable;
                // an explicit fill is the existing decoration underneath it.
                if (state.borderWidth == null && state.perSideBorders == null) {
                    val reference = android.widget.EditText(currentTextContext(view))
                    val nativeBackground = reference.background
                    if (nativeBackground != null) {
                        val layers = if (state.backgroundColor != null) arrayOf(drawable, nativeBackground)
                            else arrayOf(nativeBackground)
                        val layered = android.graphics.drawable.LayerDrawable(layers).apply {
                            state.editorVisualHeight?.let { height ->
                                setLayerHeight(layers.lastIndex, NativelyDensity.toDevicePixels(height, currentDensity))
                                setLayerGravity(layers.lastIndex, Gravity.CENTER_VERTICAL or Gravity.FILL_HORIZONTAL)
                            }
                        }
                        view.background = layered
                        layered.state = view.drawableState
                    } else view.background = null
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                if (view.foreground === drawable) {
                    view.foreground = null
                }
            }
        }
        (view as? NativelyEditText)?.applyContentPadding(currentDensity)

        // Clipping
        if (state.clipBehavior != 0) {
            if (state.shape == 1) {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        val shortestSide = Math.min(v.width, v.height)
                        val left = (v.width - shortestSide) / 2
                        val top = (v.height - shortestSide) / 2
                        outline.setOval(left, top, left + shortestSide, top + shortestSide)
                    }
                }
                view.clipToOutline = true
            } else if (state.shape == 2 || state.isClipOval) {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setOval(0, 0, v.width, v.height)
                    }
                }
                view.clipToOutline = true
            } else if (state.borderRadiusCorners != null) {
                // Asymmetric corners: delegate clip path to parent ViewGroup
                (view.parent as? NativelyViewGroup)?.setChildClipPath(view, drawable.currentPath)
                if (view is NativelyViewGroup) {
                    view.customClipPath = drawable.currentPath
                    view.clipBehavior = state.clipBehavior
                }
            } else if (state.borderRadius > 0.0) {
                val rPx = NativelyDensity.toDevicePixels(state.borderRadius, currentDensity).toFloat()
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setRoundRect(0, 0, v.width, v.height, rPx)
                    }
                }
                view.clipToOutline = true
            } else {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setRect(0, 0, v.width, v.height)
                    }
                }
                view.clipToOutline = true
            }
            if (view is NativelyViewGroup) {
                view.clipBehavior = state.clipBehavior
            }
        } else {
            view.outlineProvider = ViewOutlineProvider.BACKGROUND
            view.clipToOutline = false
            (view.parent as? NativelyViewGroup)?.setChildClipPath(view, null)
            if (view is NativelyViewGroup) {
                view.clipBehavior = 0
                view.customClipPath = null
            }
        }
    }

    fun applyTransform(view: View, nodeId: Long) {
        val state = decorationStates[nodeId]
        val s = state?.rawTransformString
        if (s == null) {
            view.rotation = 0f
            view.scaleX = 1f
            view.scaleY = 1f
            view.translationX = 0f
            view.translationY = 0f
            return
        }

        val nums = s.split(",").mapNotNull { it.toDoubleOrNull() }
        if (nums.size != 16) return

        // Reject unsupported 3D / perspective transforms
        if (Math.abs(nums[2]) > 1e-5 || Math.abs(nums[6]) > 1e-5 ||
            Math.abs(nums[8]) > 1e-5 || Math.abs(nums[9]) > 1e-5 ||
            Math.abs(nums[10] - 1.0) > 1e-5 ||
            Math.abs(nums[3]) > 1e-5 || Math.abs(nums[7]) > 1e-5 ||
            Math.abs(nums[11]) > 1e-5 || Math.abs(nums[15] - 1.0) > 1e-5) {
            return
        }

        val a = nums[0]
        val b = nums[1]
        val c = nums[4]
        val d = nums[5]

        val det = a * d - b * c
        val rotRad: Double
        val sx: Float
        val sy: Float

        if (a < 0 && d >= 0 && det < 0) {
            sx = -Math.hypot(a, b).toFloat()
            sy = Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(-b, -a)
        } else if (d < 0 && a >= 0 && det < 0) {
            sx = Math.hypot(a, b).toFloat()
            sy = -Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(b, a)
        } else if (a < 0 && d < 0 && det > 0 && Math.abs(b) < 1e-6 && Math.abs(c) < 1e-6) {
            sx = a.toFloat()
            sy = d.toFloat()
            rotRad = 0.0
        } else {
            sx = Math.hypot(a, b).toFloat()
            sy = if (det < 0) -Math.hypot(c, d).toFloat() else Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(b, a)
        }
        val rotDeg = Math.toDegrees(rotRad).toFloat()

        val currentDensity = density
        val tx = NativelyDensity.toDevicePixels(nums[12], currentDensity).toFloat()
        val ty = NativelyDensity.toDevicePixels(nums[13], currentDensity).toFloat()

        val width = view.width.toFloat()
        val height = view.height.toFloat()
        val align = state.transformAlignment
        val orig = state.transformOrigin

        val pivotX = if (align != null) {
            ((align.first + 1.0) / 2.0 * width).toFloat() + (orig?.let { NativelyDensity.toDevicePixels(it.first, currentDensity).toFloat() } ?: 0f)
        } else if (orig != null) {
            NativelyDensity.toDevicePixels(orig.first, currentDensity).toFloat()
        } else {
            0f
        }

        val pivotY = if (align != null) {
            ((align.second + 1.0) / 2.0 * height).toFloat() + (orig?.let { NativelyDensity.toDevicePixels(it.second, currentDensity).toFloat() } ?: 0f)
        } else if (orig != null) {
            NativelyDensity.toDevicePixels(orig.second, currentDensity).toFloat()
        } else {
            0f
        }

        view.pivotX = pivotX
        view.pivotY = pivotY
        view.rotation = rotDeg
        view.scaleX = sx
        view.scaleY = sy
        view.translationX = tx
        view.translationY = ty
    }

    private fun imageLogLabel(uri: String): String {
        if (!uri.startsWith("http://") && !uri.startsWith("https://")) {
            return uri
        }
        return try {
            val url = URL(uri)
            buildString {
                append(url.protocol)
                append("://")
                append(url.host)
                if (url.port != -1) {
                    append(":")
                    append(url.port)
                }
                append(url.path)
            }
        } catch (_: Throwable) {
            uri.substringBefore("?").substringBefore("#")
        }
    }

    private fun emitImageDiagnostic(nodeId: Long, message: String) {
        val dispatcher = eventDispatcher
        if (dispatcher != null) {
            dispatcher(
                nodeId,
                "__natively_diagnostic__",
                message.toByteArray(Charsets.UTF_8)
            )
            return
        }

        // Fallback for host-only tests or startup paths without a Dart callback.
        Log.e("NativelyImage", message)
    }

    private fun reportImageError(
        state: NodeDecorationState,
        nodeId: Long,
        uri: String,
        reason: String
    ) {
        val message = "Natively Image Error [node=$nodeId] ${imageLogLabel(uri)}: $reason"
        state.imageError = message
        if (state.imageSourceToken != null) return
        emitImageDiagnostic(nodeId, message)
    }

    private fun managedDecorationBitmap(name: String): Bitmap? {
        if (!managedDecorationAssetName(name)) return null
        val context = contextProvider() ?: return null
        return try {
            context.assets.open("natively_assets/$name").use { decodeImageBytes(it.readBytes()) }
        } catch (_: java.io.IOException) { null }
    }

    private fun decodeImageBytes(bytes: ByteArray): Bitmap? {
        if (bytes.isEmpty()) return null

        // ImageDecoder returns the first still with encoded orientation applied.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try {
                val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
                return ImageDecoder.decodeBitmap(source) { decoder, _, _ ->
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                }
            } catch (_: java.io.IOException) { /* Try the older native decoder. */ }
        }

        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val orientation = try {
            java.io.ByteArrayInputStream(bytes).use {
                android.media.ExifInterface(it).getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION, 1)
            }
        } catch (_: java.io.IOException) { 1 }
        val matrix = android.graphics.Matrix()
        when (orientation) {
            2 -> matrix.setScale(-1f, 1f)
            3 -> matrix.setRotate(180f)
            4 -> matrix.setScale(1f, -1f)
            5 -> { matrix.setRotate(90f); matrix.postScale(-1f, 1f) }
            6 -> matrix.setRotate(90f)
            7 -> { matrix.setRotate(90f); matrix.postScale(1f, -1f) }
            8 -> matrix.setRotate(270f)
            else -> return bitmap
        }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    private fun applyNativeImage(view: View, nodeId: Long, name: String, value: NativelyValue): Boolean {
        if (name == "imageSource") {
            if (nativeImageProperties[nodeId]?.get(name) == value) return true
            val state = getOrCreateDecorationState(nodeId)
            if (value is NativelyValue.NullValue) nativeImageProperties.remove(nodeId)
            else nativeImageProperties[nodeId] = hashMapOf(name to value)
            state.imageLoad?.cancel()
            state.imageLoad = null
            state.bitmap = null
            state.imageError = null
            state.imageReported = false
            state.imageSourceToken = null
            registry.values.filterIsInstance<NativelyImageView>().forEach { pixels ->
                if (pixels.properties["imageOwner"]?.let(NativelyImageWire::owner)?.id == nodeId) {
                    pixels.bitmap = null
                    pixels.update()
                }
            }
            val source = NativelyImageWire.source(value)
            if (source == null) { state.imageUri = null; return true }
            state.imageSourceToken = source.token
            state.imageUri = source.uri
            state.imageScale = source.scale
            view.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            if (source.uri.startsWith("asset://")) {
                state.imageErrorCode = "asset"
                state.imageLoad = NativelyImageLoad().apply { managedAssetPending = true }
                startNextManagedImageAsset()
            } else {
                loadImage(source.uri, nodeId)
            }
            return true
        }
        if (view !is NativelyImageView) return false
        if (value is NativelyValue.NullValue) view.properties.remove(name) else view.properties[name] = value
        nativeImageProperties[nodeId] = view.properties
        if (name == "imageOwner") {
            val binding = view.properties[name]?.let(NativelyImageWire::owner)
            val state = binding?.let { decorationStates[it.id] }
            view.bitmap = if (state?.imageSourceToken == binding?.token) state?.bitmap else null
            view.sourceScale = state?.imageScale ?: 1.0
        }
        view.update()
        return true
    }

    private fun notifyNativeImage(state: NodeDecorationState, nodeId: Long) {
        val token = state.imageSourceToken ?: return
        if (state.imageReported) return
        val bitmap = state.bitmap
        val payload = if (bitmap != null) JSONArray(listOf(1, token, 1, bitmap.width, bitmap.height, null))
            else if (state.imageError != null) JSONArray(listOf(1, token, 2, null, null, state.imageErrorCode))
            else return
        state.imageReported = true
        eventDispatcher?.invoke(nodeId, "imageState", payload.toString().toByteArray(Charsets.UTF_8))
    }

    private fun startNextManagedImageAsset() {
        if (managedImageAssetInFlight) return

        // Pending work lives in mounted source state. The worker never queues
        // assets that have been replaced or unmounted while another decode ran.
        val nodeId = nativeImageProperties.keys.firstOrNull {
            decorationStates[it]?.imageLoad?.managedAssetPending == true
        } ?: return
        val view = registry.getValue(nodeId)
        val state = decorationStates.getValue(nodeId)
        val load = checkNotNull(state.imageLoad)
        val token = checkNotNull(state.imageSourceToken)
        val uri = checkNotNull(state.imageUri)
        val assetName = uri.removePrefix("asset://")
        val assets = contextProvider()?.assets
        val mainHandler = Handler(Looper.getMainLooper())

        managedImageAssetInFlight = true
        load.managedAssetPending = false
        managedImageAssetWorker.execute {
            var bitmap: Bitmap? = null
            var error: String? = null
            if (!load.cancelled) {
                val bytes = try {
                    assets?.open("natively_assets/$assetName")?.use { it.readBytes() }
                } catch (failure: Exception) {
                    error = failure.message ?: failure.javaClass.simpleName
                    null
                }
                if (bytes == null) {
                    error = "Asset \"$assetName\" was not found/read from the Android asset bundle. " +
                        "Declare it under natively.assets in pubspec.yaml and rerun natively run/build. " +
                        "(${error ?: "Android Context unavailable"})"
                } else if (!load.cancelled) {
                    bitmap = try { decodeImageBytes(bytes) } catch (_: Exception) { null }
                    if (bitmap == null) error = "Asset \"$assetName\" exists but could not be decoded as an image."
                }
            }

            mainHandler.post {
                try {
                    if (!load.cancelled && registry[nodeId] === view && decorationStates[nodeId] === state &&
                        state.imageLoad === load && state.imageSourceToken == token) {
                        state.bitmap = bitmap
                        error?.let { reportImageError(state, nodeId, uri, it) }
                        notifyNativeImage(state, nodeId)
                    }
                } finally {
                    managedImageAssetInFlight = false
                    startNextManagedImageAsset()
                }
            }
        }
    }

    private var navigationArtwork = emptyMap<Long, Map<Int, Long>>()
    private var navigationArtworkSources = emptySet<Long>()
    private val navigationArtworkImages = HashMap<Long, Bitmap>()

    private fun releaseNavigationArtwork(removed: Set<Long>) {
        if (removed.none { it in navigationArtworkSources || it in navigationArtwork }) return
        val previousOwners = navigationArtwork.keys
        navigationArtworkSources -= removed
        navigationArtwork = navigationArtwork.filterKeys { it !in removed }
            .mapValues { (_, entries) -> entries.filterValues { it !in removed } }
            .filterValues { it.isNotEmpty() }
        projectNavigationArtwork(emptySet(), previousOwners)
    }

    private fun artworkDirtyNodes(commands: List<NativelyCommand>): Set<Long> = commands.mapNotNullTo(HashSet()) {
        when (it) {
            is NativelyCommand.SetProperty -> it.id
            is NativelyCommand.SetFrame -> it.id
            is NativelyCommand.InsertChild -> it.parentId
            is NativelyCommand.MoveChild -> it.parentId
            is NativelyCommand.RemoveChild -> it.parentId
            else -> null
        }
    }

    private fun projectNavigationArtwork(changed: Set<Long>, previousOwners: Set<Long> = emptySet()) {
        if (navigationArtwork.isEmpty() && previousOwners.isEmpty()) return
        val sources = navigationArtwork.values.flatMapTo(HashSet()) { it.values }
        navigationArtworkImages.keys.retainAll(sources)

        val dirty = HashSet<Long>()
        for (node in changed) {
            var ancestor: Long? = node
            while (ancestor != null) {
                if (ancestor in sources) {
                    dirty.add(ancestor)
                    break
                }
                ancestor = nodeParents[ancestor]
            }
        }
        for (source in sources) {
            if (source !in dirty && source in navigationArtworkImages) continue
            val root = registry[source]?.takeIf { it.parent == null } ?: continue
            NativelyTabArtwork.capture(root)?.let { navigationArtworkImages[source] = it }
        }
        for (owner in previousOwners + navigationArtwork.keys) {
            val images = navigationArtwork[owner].orEmpty().mapValues { navigationArtworkImages[it.value] }
            when (val bar = registry[owner]) {
                is NativelyNavigationBar -> bar.projectArtwork(images)
                is NativelyTabShell -> bar.projectArtwork(images)
            }
        }
    }

    private fun loadImage(uri: String, nodeId: Long) {
        val view = registry[nodeId] ?: return
        val state = getOrCreateDecorationState(nodeId)

        state.imageLoad?.cancel()
        val load = NativelyImageLoad()
        state.imageLoad = load
        state.imageErrorCode = "decode"

        // A new provider must not leave the previous provider's bitmap visible.
        state.bitmap = null
        state.imageError = null

        when {
            uri.startsWith("memory:") -> {
                val base64 = uri.removePrefix("memory:")
                try {
                    val bytes = Base64.decode(base64, Base64.DEFAULT)
                    val bitmap = decodeImageBytes(bytes)
                    if (bitmap == null) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "MemoryImage bytes are not a decodable image."
                        )
                    } else {
                        state.bitmap = bitmap
                    }
                } catch (error: Throwable) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "MemoryImage base64 payload is invalid (${error.message ?: error.javaClass.simpleName})."
                    )
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("file://") -> {
                val path = uri.removePrefix("file://")
                val file = java.io.File(path)
                if (!file.isFile) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "FileImage path does not exist or is not a file: \"$path\"."
                    )
                } else {
                    val bitmap = try {
                        decodeImageBytes(file.readBytes())
                    } catch (error: Throwable) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "Failed to read FileImage \"$path\" (${error.message ?: error.javaClass.simpleName})."
                        )
                        null
                    }
                    if (bitmap != null) {
                        state.bitmap = bitmap
                    } else if (state.imageError == null) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "FileImage \"$path\" could not be decoded."
                        )
                    }
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("asset://") -> {
                state.imageErrorCode = "asset"
                val assetName = uri.removePrefix("asset://")
                val context = contextProvider()
                if (context == null) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "Android Context is unavailable while resolving asset \"$assetName\"."
                    )
                } else {
                    val candidates = (if (state.imageSourceToken != null || state.imageCenterSlice != null) listOf("natively_assets/$assetName") else listOf(
                        "natively_assets/$assetName",
                        assetName,
                    )).distinct()
                    var bytes: ByteArray? = null
                    var lastError: Throwable? = null
                    for (candidate in candidates) {
                        try {
                            bytes = context.assets.open(candidate).use { it.readBytes() }
                            break
                        } catch (error: Throwable) {
                            lastError = error
                        }
                    }

                    val assetBytes = bytes
                    if (assetBytes == null) {
                        val errorDetail =
                            lastError?.message ?: lastError?.javaClass?.simpleName ?: "not found"
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "Asset \"$assetName\" was not found/read from the Android asset bundle. " +
                                "Declare it under natively.assets in pubspec.yaml and rerun " +
                                "natively run/build, or provide it as a native Android asset. " +
                                "($errorDetail)"
                        )
                    } else {
                        val bitmap = decodeImageBytes(assetBytes)
                        if (bitmap == null) {
                            reportImageError(
                                state,
                                nodeId,
                                uri,
                                "Asset \"$assetName\" exists but could not be decoded as an image."
                            )
                        } else {
                            state.bitmap = bitmap
                        }
                    }
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("http://") || uri.startsWith("https://") -> {
                // Clear any previous image immediately while the new request resolves.
                applyDecoration(view, nodeId)

                Thread {
                    var conn: HttpURLConnection? = null
                    try {
                        conn = URL(uri).openConnection() as HttpURLConnection
                        load.connection = conn
                        if (load.cancelled) { conn.disconnect(); return@Thread }
                        conn.doInput = true
                        conn.instanceFollowRedirects = true
                        conn.connectTimeout = 15_000
                        conn.readTimeout = 20_000
                        conn.setRequestProperty(
                            "Accept",
                            "image/png,image/jpeg,image/webp,image/gif,*/*;q=0.5"
                        )
                        conn.setRequestProperty("User-Agent", "Natively/0.1")
                        conn.connect()

                        val status = conn.responseCode
                        val contentType = conn.contentType ?: "unknown"
                        if (status !in 200..299) {
                            Handler(Looper.getMainLooper()).post {
                                if (registry[nodeId] === view && state.imageUri == uri && state.imageLoad === load) {
                                    state.imageErrorCode = "http"
                                    reportImageError(
                                        state,
                                        nodeId,
                                        uri,
                                        "NetworkImage request failed with HTTP $status " +
                                            "(Content-Type: $contentType)."
                                    )
                                    applyDecoration(view, nodeId)
                                }
                            }
                            return@Thread
                        }

                        val bytes = conn.inputStream.use { it.readBytes() }
                        val bitmap = decodeImageBytes(bytes)

                        Handler(Looper.getMainLooper()).post {
                            if (registry[nodeId] === view && state.imageUri == uri && state.imageLoad === load) {
                                if (bitmap == null) {
                                    reportImageError(
                                        state,
                                        nodeId,
                                        uri,
                                        "NetworkImage response could not be decoded " +
                                            "(HTTP $status, Content-Type: $contentType, ${bytes.size} bytes)."
                                    )
                                    applyDecoration(view, nodeId)
                                } else {
                                    state.bitmap = bitmap
                                    state.imageError = null
                                    applyDecoration(view, nodeId)
                                    if (state.imageSourceToken == null) projectNavigationArtwork(setOf(nodeId))
                                }
                            }
                        }
                    } catch (error: Throwable) {
                        Handler(Looper.getMainLooper()).post {
                            if (registry[nodeId] === view && state.imageUri == uri && state.imageLoad === load) {
                                state.imageErrorCode = "transport"
                                reportImageError(
                                    state,
                                    nodeId,
                                    uri,
                                    "NetworkImage request failed " +
                                        "(${error.message ?: error.javaClass.simpleName})."
                                )
                                applyDecoration(view, nodeId)
                            }
                        }
                    } finally {
                        conn?.disconnect()
                    }
                }.start()
            }

            else -> {
                reportImageError(
                    state,
                    nodeId,
                    uri,
                    "Unsupported image URI scheme."
                )
                applyDecoration(view, nodeId)
            }
        }
    }

    // -------------------------------------------------------------------------
    // Transaction-local Native View Recycling
    // -------------------------------------------------------------------------

    private fun recyclingKeyForType(type: String): String? = when {
        isScrollType(type) -> null
        type == "UIButton" || type == "Button" -> "UIButton"
        isSelectableTextType(type) -> "UITextView"
        isTextType(type) -> "UILabel"
        type == "UIView" -> "UIView"
        else -> null
    }

    private fun recyclingKeyForView(view: View): String? = when (view) {
        is NativelyScrollView -> null
        is NativelyEditText -> null
        is NativelyGlassSurface -> null
        is Button -> if (view.javaClass == Button::class.java) "UIButton" else null
        is NativelySelectableTextView -> "UITextView"
        is TextView -> "UILabel"
        is NativelyViewGroup -> "UIView"
        else -> null
    }

    private fun captureRecyclableDefaults(view: View) {
        if (recyclableViewDefaults.containsKey(view)) return
        val textView = view as? TextView
        recyclableViewDefaults[view] = RecyclableViewDefaults(
            background = view.background,
            foreground = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) view.foreground else null,
            alpha = view.alpha,
            visibility = view.visibility,
            isEnabled = view.isEnabled,
            isClickable = view.isClickable,
            isFocusable = view.isFocusable,
            isLongClickable = view.isLongClickable,
            clipToOutline = view.clipToOutline,
            outlineProvider = view.outlineProvider,
            textColors = textView?.textColors,
            typeface = textView?.typeface,
            textSizePx = textView?.textSize,
            includeFontPadding = textView?.includeFontPadding,
            gravity = textView?.gravity,
            paddingLeft = view.paddingLeft,
            paddingTop = view.paddingTop,
            paddingRight = view.paddingRight,
            paddingBottom = view.paddingBottom,
        )
    }

    private fun currentTextContext(view: TextView): Context {
        val context = view.context
        val theme = context.resources.newTheme().apply {
            setTo(context.theme)
            androidx.core.content.res.ResourcesCompat.ThemeCompat.rebase(this)
        }
        if (view is NativelyEditText) {
            // DayNight's selected parent is fixed when a theme is constructed.
            // Resolve that same resource anew after the host handles uiMode.
            val resource = when (context) {
                is android.app.Activity -> context.packageManager.getActivityInfo(context.componentName, 0).themeResource
                is androidx.appcompat.view.ContextThemeWrapper -> context.themeResId
                else -> context.applicationInfo.theme
            }
            if (resource != 0) {
                return ContextThemeWrapper(context, resource).apply {
                    applyOverrideConfiguration(context.resources.configuration)
                }
            }
        }
        return ContextThemeWrapper(context, theme)
    }

    /** Resolves the current native text colour defaults without flattening state lists. */
    private fun currentTextColors(view: TextView, colorAttribute: Int = android.R.attr.textColor): ColorStateList {
        val context = currentTextContext(view)
        val theme = context.theme
        val style = when (view) {
            is Button -> android.R.attr.buttonStyle
            is NativelyEditText -> android.R.attr.editTextStyle
            else -> android.R.attr.textViewStyle
        }
        val attributes = theme.obtainStyledAttributes(null,
            intArrayOf(android.R.attr.textAppearance, colorAttribute), style, 0)
        val appearance: Int
        val direct: ColorStateList?
        try {
            appearance = attributes.getResourceId(0, 0)
            direct = attributes.getColorStateList(1)
        } finally { attributes.recycle() }
        if (direct != null) return direct
        if (appearance != 0) {
            val colors = theme.obtainStyledAttributes(appearance, intArrayOf(colorAttribute))
            try { colors.getColorStateList(0)?.let { return it } }
            finally { colors.recycle() }
        }
        // Delegate the platform's fallback without substituting a fixed ARGB.
        val reference = if (view is NativelyEditText) android.widget.EditText(ContextThemeWrapper(context, theme))
            else TextView(ContextThemeWrapper(context, theme))
        return if (colorAttribute == android.R.attr.textColorHint) reference.hintTextColors else reference.textColors
    }

    /**
     * Scrubs all admitted mutable state before a physical View is rebound to a
     * different logical NativeNodeId. This preserves Dart lifecycle semantics:
     * logical Elements/State are still destroyed normally; only the detached
     * platform object is recycled.
     */
    private fun resetRecyclableView(view: View) {
        (view.parent as? ViewGroup)?.removeView(view)
        view.setOnClickListener(null)
        view.clearAnimation()
        if (view is NativelyLabel) view.hostedGlyph = null
        // Android View.setLayoutParams does not accept null. Recycled views may
        // still carry the previous logical child's Natively layout metadata, so
        // replace it with neutral host-owned params before rebinding. A later
        // SetFrame mutation will populate the real Dart-owned geometry.
        if (view.layoutParams != null) {
            view.layoutParams = NativelyViewGroup.LayoutParams()
        }

        val defaults = recyclableViewDefaults[view]
        view.background = defaults?.background
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            view.foreground = defaults?.foreground
        }
        view.alpha = defaults?.alpha ?: 1.0f
        view.visibility = defaults?.visibility ?: View.VISIBLE
        view.isEnabled = defaults?.isEnabled ?: true
        view.isClickable = defaults?.isClickable ?: false
        view.isFocusable = defaults?.isFocusable ?: false
        view.isLongClickable = defaults?.isLongClickable ?: false
        view.isSelected = false
        view.isActivated = false
        view.isPressed = false
        view.contentDescription = null

        view.rotation = 0.0f
        view.rotationX = 0.0f
        view.rotationY = 0.0f
        view.scaleX = 1.0f
        view.scaleY = 1.0f
        view.translationX = 0.0f
        view.translationY = 0.0f
        view.pivotX = 0.0f
        view.pivotY = 0.0f

        view.clipToOutline = defaults?.clipToOutline ?: false
        view.outlineProvider = defaults?.outlineProvider ?: ViewOutlineProvider.BACKGROUND

        if (view is NativelyViewGroup) {
            view.removeAllViews()
            view.listTileChildSlot = null
            view.stockAlertTheme = null
            view.clipBehavior = 0
            view.customClipPath = null
            view.childClipPaths.clear()
        }

        if (view is TextView) {
            if (view is NativelySelectableTextView) {
                view.setTextIsSelectable(true)
            }
            view.text = ""
            view.maxLines = Int.MAX_VALUE
            view.setTextColor(currentTextColors(view))
            view.typeface = defaults?.typeface
            defaults?.textSizePx?.let {
                view.setTextSize(TypedValue.COMPLEX_UNIT_PX, it)
            }
            defaults?.includeFontPadding?.let { view.includeFontPadding = it }
            defaults?.gravity?.let { view.gravity = it }
            view.textDirection = View.TEXT_DIRECTION_INHERIT
            view.setPadding(
                defaults?.paddingLeft ?: 0,
                defaults?.paddingTop ?: 0,
                defaults?.paddingRight ?: 0,
                defaults?.paddingBottom ?: 0,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && view !is Button) {
                view.breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                view.hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
            }
        }
    }

    private fun createPlatformView(context: Context, type: String, density: Float): View {
        val view: View = when {
            type == "NativeParagraph" -> NativelyParagraph(context)
            type == "NativeListTile" -> NativelyListTile.create(context)
            type == "NativeSwitch" -> NativelySwitch(context)
            type == "NativeSlider" -> NativelySlider(context)
            type == "NativeLinearProgress" -> NativelyLinearProgress(context)
            type == "NativeSegmentedButton" -> NativelySegmentedButton(context)
            type == "NativeRefreshIndicator" -> NativelyRefreshViewport(context)
            type == "UIImageView" -> NativelyImageView(context).also { it.density = density }
            type == "NativeCircularProgress" -> NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
            type == "GlassContainer" -> {
                val highContrast = if (Build.VERSION.SDK_INT >= 34) {
                    context.getSystemService(UiModeManager::class.java)?.contrast?.let { it > 0f } ?: false
                } else false
                NativelyGlassSurface(context, density, glassSurfaceTone(context), highContrast)
            }
            isEditableTextType(type) -> NativelyEditText(context).apply {
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                nativelySingleLine = type == "UITextField"
                isSingleLine = nativelySingleLine
                if (!nativelySingleLine) {
                    gravity = (gravity and Gravity.VERTICAL_GRAVITY_MASK.inv()) or Gravity.TOP
                }
                nativelyKeyboardType = if (nativelySingleLine) 0 else 1
                nativelyTextInputAction = if (nativelySingleLine) 2 else 12
                rebuildInputType()
                setTextInputAction(nativelyTextInputAction)
            }
            isSelectableTextType(type) -> NativelySelectableTextView(context).apply {
                setTextIsSelectable(true)
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                }
            }
            isTextType(type) -> NativelyLabel(context).apply {
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                }
            }
            isButtonType(type) -> Button(context).apply {
                setPadding(0, 0, 0, 0)
            }
            isScrollType(type) -> NativelyScrollView(context).apply {
                this.density = density
            }
            else -> NativelyViewGroup(context)
        }

        if (recyclingKeyForType(type) != null) {
            captureRecyclableDefaults(view)
        }
        return view
    }

    fun cleanupNodeResources(nodeId: Long) {
        (registry[nodeId] as? NativelyAppBarSearch)?.teardown()
        (registry[nodeId] as? NativelyTabShell)?.detachPanes()
        (registry[nodeId] as? NativelyAppBar)?.disposeApplicationMenu()
        (platformNodes[nodeId] as? PlatformNode.NativeItem)?.let { entry ->
            entry.item?.setOnMenuItemClickListener(null)
            entry.parentId?.let { (registry[it] as? NativelyAppBar)?.toolbar?.menu?.removeItem(entry.itemId) }
            entry.item = null
            entry.control?.let { control ->
                (control.parent as? ViewGroup)?.removeView(control)
                control.setOnClickListener(null)
                control.setOnLongClickListener(null)
                (control as? NativelyConfiguredButton)?.stateEvent = null
            }
            entry.control = null
            entry.parentId = null
        }
        (registry[nodeId] as? NativelyAppBar)?.toolbar?.setOnMenuItemClickListener(null)
        (registry[nodeId] as? NativelyAppBar)?.unmountCollapsing()
        val view = registry[nodeId]
        (view as? NativelyScrollView)?.cleanup()
        (view as? NativelyEditText)?.cleanup()
        (view as? NativelySwitch)?.onValueChanged = null
        (view as? NativelySlider)?.onPositionReport = null
        nativeImageProperties.remove(nodeId)
        val state = decorationStates.remove(nodeId)
        state?.imageLoad?.cancel()
        if (state != null) {
            state.bitmap = null
            state.decorationDrawable = null
        }
        if (view != null) {
            (view.parent as? NativelyViewGroup)?.setChildClipPath(view, null)
        }
    }



    private fun updateTextViewFont(view: View, style: TextViewStyle) {
        val textView = view as? TextView ?: return
        NativelyTextStyleResolver.applyMetricStyle(
            textView = textView,
            context = contextProvider(),
            fontFamily = style.family,
            fontSize = style.size,
            fontWeight = style.weight,
            fontStyle = style.style,
            density = density,
            allowZeroSize = view is NativelySelectableTextView
        )
    }

    private fun applyPlaceholderStyle(
        editor: NativelyEditText?,
        name: String,
        value: NativelyValue
    ) {
        editor ?: return
        when (name) {
            "placeholderColor" -> editor.nativelyPlaceholderColor =
                value.paintArgb(editor.context)?.toLong()?.and(0xffffffffL)
            "placeholderFontSize" -> editor.nativelyPlaceholderFontSize =
                (value as? NativelyValue.DoubleValue)?.value
            "placeholderFontWeight" -> editor.nativelyPlaceholderFontWeight =
                (value as? NativelyValue.IntValue)?.value?.toInt()
            "placeholderFontStyle" -> editor.nativelyPlaceholderFontStyle =
                (value as? NativelyValue.IntValue)?.value?.toInt()
            "placeholderFontFamily" -> editor.nativelyPlaceholderFontFamily =
                (value as? NativelyValue.StringValue)?.value
        }
        editor.rebuildPlaceholder(density)
    }

    private fun applyEditableContentPadding(
        editor: NativelyEditText?,
        name: String,
        value: NativelyValue
    ) {
        editor ?: return
        if (value is NativelyValue.NullValue) {
            editor.resetContentPadding(name)
            editor.applyContentPadding(density)
            return
        }
        val amount = (value as? NativelyValue.DoubleValue)?.value ?: return
        when (name) {
            "contentPaddingLeft" -> editor.nativelyContentPaddingLeft = amount
            "contentPaddingTop" -> editor.nativelyContentPaddingTop = amount
            "contentPaddingRight" -> editor.nativelyContentPaddingRight = amount
            "contentPaddingBottom" -> editor.nativelyContentPaddingBottom = amount
        }
        editor.applyContentPadding(density)
    }

    private fun applyEditableInputType(editor: NativelyEditText?, name: String, value: NativelyValue) {
        editor ?: return
        when (name) {
            "keyboardType" -> editor.nativelyKeyboardType =
                (value as? NativelyValue.IntValue)?.value?.toInt()
                    ?: if (editor.nativelySingleLine) 0 else 1
            "numberSigned" -> editor.numberSigned = (value as? NativelyValue.BoolValue)?.value ?: false
            "numberDecimal" -> editor.numberDecimal = (value as? NativelyValue.BoolValue)?.value ?: false
            "textCapitalization" -> editor.nativelyTextCapitalization =
                (value as? NativelyValue.IntValue)?.value?.toInt() ?: 3
            "autocorrect" -> editor.nativelyAutocorrect = (value as? NativelyValue.BoolValue)?.value ?: true
            "enableSuggestions" -> editor.nativelyEnableSuggestions =
                (value as? NativelyValue.BoolValue)?.value ?: true
        }
        editor.rebuildInputType()
    }

    private fun parseAutofillHints(serialized: String): List<String> {
        return runCatching {
            val array = JSONArray(serialized)
            (0 until array.length()).map { array.getString(it) }
        }.getOrDefault(emptyList())
    }

    private fun mapAndroidAutofillHint(hint: String): String = when (hint) {
        "name" -> View.AUTOFILL_HINT_NAME
        "username" -> View.AUTOFILL_HINT_USERNAME
        "email" -> View.AUTOFILL_HINT_EMAIL_ADDRESS
        "telephoneNumber" -> View.AUTOFILL_HINT_PHONE
        "password" -> View.AUTOFILL_HINT_PASSWORD
        "newPassword" -> "newPassword"
        "postalAddress" -> View.AUTOFILL_HINT_POSTAL_ADDRESS
        "postalCode" -> View.AUTOFILL_HINT_POSTAL_CODE
        "addressCity" -> "addressLocality"
        "addressState" -> "addressRegion"
        "countryName" -> "addressCountry"
        "givenName" -> "personGivenName"
        "familyName" -> "personFamilyName"
        "streetAddressLine1" -> "streetAddress"
        "streetAddressLine2" -> "extendedAddress"
        "oneTimeCode" -> "smsOTPCode"
        else -> throw IllegalArgumentException("Unsupported canonical autofill hint: $hint")
    }

    // -------------------------------------------------------------------------
    // Event Registration & Dispatch
    // -------------------------------------------------------------------------

    private fun eventView(nodeId: Long): View? = (registry[nodeId] as? NativelySubtreeSlot)?.button ?: registry[nodeId]
        ?: (platformNodes[nodeId] as? PlatformNode.NativeItem)?.control

    private inline fun rebindHostedEvents(nodeId: Long, change: () -> Unit) {
        val events = registeredEvents.filter { it.nodeId == nodeId }.map { it.eventType }
        events.forEach { unregisterEvent(nodeId, it) }
        change()
        events.forEach { registerEvent(nodeId, it) }
    }

    private fun registerEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        if (!registeredEvents.add(key)) return
        val view = eventView(nodeId) ?: return

        if (view is NativelyRefreshViewport && eventType == "refreshRequested") {
            view.onRequest = { dispatch(nodeId, eventType) }
        } else if (view is NativelySegmentedButton && eventType == "segmentChanged") {
            view.onSelection = { token ->
                dispatch(nodeId, eventType, ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(token).array())
            }
        } else if (view is NativelySlider && eventType == "sliderChanged") {
            view.onPositionReport = { payload -> dispatch(nodeId, eventType, payload) }
        } else if (view is NativelySwitch && eventType == "switchChanged") {
            view.onValueChanged = { value ->
                dispatch(nodeId, eventType, byteArrayOf(if (value) 1 else 0))
            }
        } else if (view is NativelyListTile) {
            if (eventType == "onTap") view.onTap = { dispatch(nodeId, eventType) }
            if (eventType == "onTrailingTap") view.onTrailingTap = { dispatch(nodeId, eventType) }
        } else if (eventType == "scroll") {
            if (view is NativelyScrollView) {
                view.onScroll = { logicalOffset ->
                    dispatchScroll(nodeId, logicalOffset)
                }
            }
        } else if (eventType == "scrollAnimationEnd") {
            if (view is NativelyScrollView) {
                view.onScrollAnimationEnd = { logicalOffset ->
                    dispatchScrollAnimationEnd(nodeId, logicalOffset)
                }
            }
        } else if (view is NativelyConfiguredButton && eventType in setOf("buttonPressed", "buttonHover", "buttonFocus")) {
            view.stateEvent = { name, value -> dispatch(nodeId, name, byteArrayOf(if (value) 1 else 0)) }
        } else if (eventType == "onLongPress" && view is NativelyConfiguredButton) {
            view.setOnLongClickListener {
                if (view.isEnabled) dispatch(nodeId, "onLongPress")
                true
            }
        } else if (eventType == "nativeMenuSelect" || eventType == "nativeMenuLifecycle") {
            // MenuAnchor observes/selects independently of ordinary activation.
        } else if (eventType == "onTap" || eventType == "onPressed") {
            view.setOnClickListener {
                // Dispatches logical onPressed and legacy onTap
                dispatch(nodeId, "onPressed")
                dispatch(nodeId, "onTap")
            }
        }
    }

    private fun unregisterEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        registeredEvents.remove(key)

        val view = eventView(nodeId)
        if (view is NativelyRefreshViewport && eventType == "refreshRequested") {
            view.onRequest = null
        } else if (view is NativelySegmentedButton && eventType == "segmentChanged") {
            view.onSelection = null
        } else if (view is NativelySlider && eventType == "sliderChanged") {
            view.onPositionReport = null
        } else if (view is NativelySwitch && eventType == "switchChanged") {
            view.onValueChanged = null
        } else if (view is NativelyListTile) {
            if (eventType == "onTap") view.onTap = null
            if (eventType == "onTrailingTap") view.onTrailingTap = null
        } else if (eventType == "scroll") {
            (eventView(nodeId) as? NativelyScrollView)?.onScroll = null
        } else if (eventType == "scrollAnimationEnd") {
            (eventView(nodeId) as? NativelyScrollView)?.onScrollAnimationEnd = null
        } else if (eventType == "onLongPress") {
            eventView(nodeId)?.setOnLongClickListener(null)
            eventView(nodeId)?.isLongClickable = false
        } else if (eventType in setOf("buttonPressed", "buttonHover", "buttonFocus")) {
            if (!registeredEvents.any { it.nodeId == nodeId && it.eventType in setOf("buttonPressed", "buttonHover", "buttonFocus") }) {
                (eventView(nodeId) as? NativelyConfiguredButton)?.stateEvent = null
            }
        } else if (eventType == "nativeMenuSelect" || eventType == "nativeMenuLifecycle") {
            // No native activation handler belongs to this event.
        } else if (eventType == "onTap" || eventType == "onPressed") {
            val hasRemainingClickEvents = registeredEvents.any {
                it.nodeId == nodeId && (it.eventType == "onTap" || it.eventType == "onPressed")
            }
            if (!hasRemainingClickEvents) {
                eventView(nodeId)?.setOnClickListener(null)
            }
        }
    }

    internal fun scheduleRuntimeFrame() {
        if (runtimeFrameScheduled) return
        runtimeFrameScheduled = true
        Choreographer.getInstance().postFrameCallback(runtimeFrameCallback)
    }

    private fun dispatchScroll(nodeId: Long, logicalOffset: Double) {
        val buffer = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putDouble(logicalOffset)
        dispatch(nodeId, "scroll", buffer.array())
        // Dart may have dirtied a lazy viewport while handling the synchronous
        // event. Service that pending work at the next platform frame boundary.
        scheduleRuntimeFrame()
    }

    private fun dispatchScrollAnimationEnd(nodeId: Long, logicalOffset: Double) {
        val buffer = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putDouble(logicalOffset)
        dispatch(nodeId, "scrollAnimationEnd", buffer.array())
    }

    fun dispatchTextEdit(nodeId: Long, editor: NativelyEditText) {
        val text = editor.text?.toString().orEmpty()
        val textBytes = text.toByteArray(Charsets.UTF_8)
        val editable = editor.text
        val composingStart = editable?.let { BaseInputConnection.getComposingSpanStart(it) } ?: -1
        val composingEnd = editable?.let { BaseInputConnection.getComposingSpanEnd(it) } ?: -1
        // Future canonical corrections may change only text. Retain native
        // ranges as the baseline for properties absent from that sparse batch.
        editor.desiredSelectionBase = editor.selectionStart
        editor.desiredSelectionExtent = editor.selectionEnd
        editor.desiredComposingStart = composingStart
        editor.desiredComposingEnd = composingEnd
        val buffer = ByteBuffer.allocate(4 + textBytes.size + 16).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(textBytes.size)
        buffer.put(textBytes)
        buffer.putInt(editor.selectionStart)
        buffer.putInt(editor.selectionEnd)
        buffer.putInt(composingStart)
        buffer.putInt(composingEnd)
        dispatch(nodeId, "edit", buffer.array())
    }

    fun dispatchTextSubmit(nodeId: Long, text: String) {
        val bytes = text.toByteArray(Charsets.UTF_8)
        val buffer = ByteBuffer.allocate(4 + bytes.size).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(bytes.size)
        buffer.put(bytes)
        dispatch(nodeId, "submit", buffer.array())
    }

    fun dispatchFocusChange(nodeId: Long, focused: Boolean) {
        dispatch(nodeId, "focusChange", byteArrayOf(if (focused) 1 else 0))
    }

    fun dispatch(nodeId: Long, eventType: String, payload: ByteArray? = null) {
        if (isPublicationBlocked(nodeId) || isStagedPublicationNode(nodeId)) return
        val key = EventKey(nodeId, eventType)
        if (registeredEvents.contains(key)) {
            eventDispatcher?.invoke(nodeId, eventType, payload)
        }
    }

    /**
     * Programmatically injects an event for test verification.
     */
    fun triggerEvent(nodeId: Long, eventType: String): Int {
        val key = EventKey(nodeId, eventType)
        if (!platformNodes.containsKey(nodeId) || !registeredEvents.contains(key) || eventDispatcher == null) {
            return -1
        }
        dispatch(nodeId, eventType)
        return 0
    }

    /**
     * Resets all host state (views, hierarchy, events, dispatcher).
     */
    fun reset() {
        appBarStatusIcons.clear()
        refreshAppBarStatusIcons()
        navigationArtwork = emptyMap()
        navigationArtworkSources = emptySet()
        navigationArtworkImages.clear()
        registry.values.filterIsInstance<NativelyAppBar>().forEach { it.disposeApplicationMenu() }
        subtreeSlots.values.forEach { it.bounds = null; it.rowOffer = { 0 to 0 } }
        subtreeSlots.clear()
        bodyMenu?.dispose()
        bodyMenu = null
        bodyMenuOwner = null
        disposeEnvironmentObservers()
        NativelyMeasurementHost.invalidateButtonContext()
        configuredButtonProperties.clear()
        navigationEpoch = 0L
        publicationStages.values.forEach { stage ->
            stage.listener?.let { listener -> stage.observer?.takeIf { it.isAlive }
                ?.removeOnPreDrawListener(listener) }
            stage.compartment?.let { compartment ->
                (compartment.parent as? ViewGroup)?.removeView(compartment)
            }
        }
        publicationStages.clear()
        stagedPublicationRequests.clear()
        stagedNodeOwners.clear()
        publicationHolds.values.forEach { hold ->
            hold.boundary.clearPublishedChildInput()
            hold.exits.values.forEach { exit ->
                exit.parent.clearPublishedChildInput(exit.view)
                exit.view.importantForAccessibility = exit.accessibility
                exit.view.isFocusable = exit.focusable
                (exit.view as? ViewGroup)?.let { group ->
                    exit.descendantFocusability?.let { group.descendantFocusability = it }
                }
            }
            hold.oldView?.let { old ->
                hold.previousAccessibility?.let { old.importantForAccessibility = it }
                hold.previousFocusable?.let { old.isFocusable = it }
                if (old is ViewGroup && hold.previousDescendantFocusability != null) {
                    old.descendantFocusability = hold.previousDescendantFocusability
                }
            }
        }
        publicationHolds.clear()
        lastPublicationIds.clear()
        publishedGenerations.clear()
        publishedRequests.clear()
        publicationTerminals.clear()
        publicationDependencies.clear()
        pendingPublicationReleases.clear()
        deferredInitialNavigation.clear()
        pageNavigators.values.toList().forEach { it.close() }
        retiredNavigators.clear()
        if (runtimeFrameScheduled && mainThreadChecker()) {
            Choreographer.getInstance().removeFrameCallback(runtimeFrameCallback)
        }
        runtimeFrameScheduled = false
        for (key in ArrayList(registeredEvents)) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for (id in ArrayList(platformNodes.keys)) {
            cleanupNodeResources(id)
        }
        for (view in registry.values) {
            (view.parent as? ViewGroup)?.removeView(view)
        }
        platformNodes.clear()
        childrenMap.clear()
        nodeParents.clear()
        textStyles.clear()
        decorationStates.values.forEach { it.imageLoad?.cancel() }
        nativeImageProperties.clear()
        decorationStates.clear()
        recyclableViewDefaults.clear()
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0
        mountedContentRoot = null
        eventDispatcher = null
        explicitDensity = null
        lastEnvironmentSnapshot = null
        currentWindowInsets = null
        imeActuallyVisible = false
        lastAutofillContextAction = null
        navigationEpoch = allocateEpoch()
    }
}

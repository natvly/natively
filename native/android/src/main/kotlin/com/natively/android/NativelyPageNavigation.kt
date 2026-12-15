package com.natively.android

import androidx.activity.BackEventCompat
import androidx.activity.OnBackPressedCallback
import androidx.fragment.app.FragmentActivity
import androidx.fragment.app.Fragment
import androidx.fragment.app.FragmentManager
import androidx.fragment.app.FragmentTransaction
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.transition.Slide
import android.view.Gravity
import android.view.View

/** Fragment-backed page and full-screen modal projection. Command admission remains the host's job. */
internal class NativelyPageNavigation(
    private val host: NativelyAndroidHost,
    private val containerId: Int,
    private val epoch: Long,
    private val navigator: Long,
) {
    private val activity = host.context as? FragmentActivity
        ?: error("Page navigation requires the host's FragmentActivity")
    private val owner = NativelyNavigatorOwnerFragment.create(epoch, navigator)
    private val manager get() = owner.childFragmentManager
    private val routeContainerId get() = owner.routeContainerId
    internal val ownerFragment: Fragment get() = owner
    internal val committedFragmentBackRoot: Long?
        get() = committed.lastOrNull()?.takeIf { it.kind != 2 && committed.size > 1 }?.root
    internal val visiblePageRoot: Long?
        get() = releasedIncomingPage?.root ?: committed.lastOrNull { it.kind != 2 }?.root
    internal val ordinaryStatusBarRoot: Long?
        get() = committed.lastOrNull()?.takeIf { it.kind == 0 }?.root
    internal val fragmentBackRoot: Long?
        get() = releasedIncomingPage?.root ?: committedFragmentBackRoot
    internal val isIdle: Boolean get() = !closed && active == null && releasing.isEmpty()
    internal val committedRouteCount: Int get() = committed.size
    internal val navigatorNodeId: Long get() = navigator
    private val fragments = linkedMapOf<Long, NativelyRouteFragment>()
    private val sheets = mutableMapOf<Long, NativelySheetFragment>()
    private val pickers = mutableMapOf<Long, NativelyPickerDialog>()
    private val backStackEntries = mutableSetOf<String>()
    private var committed = emptyList<NativelyNavigationPresentation>()
    private var revision = 0L
    private var active: NativelyNavigationTransaction? = null
    private val releasedIncomingPage: NativelyNavigationPresentation?
        get() {
            val transaction = active ?: return null
            val destination = transaction.desired.lastOrNull() ?: return null
            return destination.takeIf {
                transaction.phase == 1 && it.kind != 2 && committed.isNotEmpty() &&
                    it !in transaction.before &&
                    manager.backStackEntryCount == transaction.desired.size - 1 &&
                    fragments[it.presentation]?.hasReleasedEntrance == true
            }
        }
    /** Settled transactions awaiting Dart's acknowledgement and release proof.
     * Settlement ends a transaction's ownership of the slot (ADR-0023,
     * 2026-11-17): a system Back accepted meanwhile is reported at once. */
    private val releasing = linkedMapOf<NativelyNavigationIdentity, NativelyNavigationTransaction>()
    private var reconciliationIncoming = emptyList<NativelyNavigationPresentation>()
    private var reconciliationScheduled = false
    private var reconciliationApplying = false
    /** Reserved through acknowledgement even if an exiting native view has
     * already detached. The host must reject ordinary deletion/reparenting of
     * these roots; descendants still use its ordinary mutation rules.
     */
    val ownedRoots: Set<Long>
        get() {
            val transaction = active
            val presentations = (if (transaction == null) committed else transaction.before + transaction.desired) +
                releasing.values.flatMap { it.before + it.desired }
            return presentations.map { it.root }.toSet()
        }

    fun updateStockAlert(root: Long, update: NativelyAlertUpdate) {
        pickers.values.firstOrNull { it.presentationRoot == root }?.updateStockAlert(update)
    }

    fun updateStockAlertAppearance(root: Long) {
        pickers.values.firstOrNull { it.presentationRoot == root }?.refreshStockAlert()
    }

    fun releasableRoots(command: NativelyNavigationCommand): Set<Long>? {
        if (!acceptsControl(command) || command.action != 4) return null
        if (completedAcknowledgements.containsKey(command.identity)) return emptySet()
        val transaction = acknowledging(command) ?: return null
        val exits = transaction.acknowledge(command)?.toSet() ?: return null
        return (transaction.before + transaction.desired).filter { it.presentation in exits }
            .map { it.root }.toSet() - committed.map { it.root }.toSet()
    }

    /** The transaction an acknowledgement names: settled and awaiting release, or
     * the active one (a rolled-back preparation keeps the slot until release). */
    private fun acknowledging(command: NativelyNavigationCommand): NativelyNavigationTransaction? =
        releasing[command.identity] ?: active?.takeIf { it.identity == command.identity }

    /** Settlement ends this transaction's ownership of the slot (ADR-0023,
     * 2026-11-17). The stack is final; only release remains, so the next system
     * Back reaches FragmentManager and is reported as a new transaction. A Back
     * gesture the guard already absorbed finishes first, as before. */
    private fun releaseSlot(transaction: NativelyNavigationTransaction) {
        releasing[transaction.identity] = transaction
        if (active !== transaction) return
        active = null
        reconciliationIncoming = emptyList()
        reconciliationScheduled = false
        nativeCancellation = false
        guardAwaitingAcknowledgement = false
        if (!guardedInteraction) removeBackGuard()
        host.refreshPrimaryNavigationOwner()
    }

    fun rootForPresentation(presentation: Long): Long? =
        active?.desired?.firstOrNull { it.presentation == presentation }?.root

    internal fun isStagedDrawable(
        required: NativelyCommand.PublicationRequiredPresentation
    ): Boolean {
        if (closed || faulted || required.navigatorNodeId != navigator ||
            !host.isStagedPublicationNode(navigator)) return false
        val route = active?.desired?.singleOrNull { it.presentation == required.presentationId }
            ?: return false
        if (route.root != required.contentRootId) return false
        return fragments[required.presentationId]?.isStagedDrawable(
            required.contentRootId, required.metricsGeneration
        ) == true
    }

    private val completedAcknowledgements = mutableMapOf<NativelyNavigationIdentity, NativelyNavigationCommand>()
    private val completedTransactions = mutableMapOf<NativelyNavigationIdentity, NativelyNavigationTransaction>()
    private val acceptedPreparations = mutableMapOf<Long, NativelyNavigationCommand>()
    private var nextNativeTransaction = 2L
    private var nativeCancellation = false
    private var interactiveFocus: View? = null
    private var closed = false
    private var faulted = false
    private var failedPreparation: NativelyNavigationCommand? = null
    private var removingFailedPreparation = false
    private var retirement: NativelyNavigationCommand? = null
    private var retirementHidingSheet = false
    private var pendingNativeTeardown = false
    private val activityObserver = object : DefaultLifecycleObserver {
        override fun onResume(owner: LifecycleOwner) {
            if (closed) {
                finishNativeTeardown()
                return
            }
            restoreFailedPreparation()
            drainRetirement()
        }
        override fun onDestroy(owner: LifecycleOwner) {
            if (closed) finishNativeTeardown() else close()
        }
    }
    private var backGuard: OnBackPressedCallback? = null
    private var guardedInteraction = false
    private var guardAwaitingAcknowledgement = false
    private var eligibleForBackGuard = true

    internal fun updateBackGuardEligibility(eligible: Boolean) {
        eligibleForBackGuard = eligible
        if (!guardedInteraction) backGuard?.isEnabled = eligible
    }

    private fun installBackGuard() {
        check(backGuard == null)
        guardAwaitingAcknowledgement = true
        val callback = object : OnBackPressedCallback(eligibleForBackGuard) {
            override fun handleOnBackStarted(backEvent: BackEventCompat) {
                guardedInteraction = true
            }
            override fun handleOnBackPressed() = finishGuardedInteraction()
            override fun handleOnBackCancelled() = finishGuardedInteraction()
        }
        backGuard = callback
        activity.onBackPressedDispatcher.addCallback(callback)
    }

    private fun finishGuardedInteraction() {
        guardedInteraction = false
        if (!guardAwaitingAcknowledgement) removeBackGuard()
        else backGuard?.isEnabled = eligibleForBackGuard
    }

    private fun removeBackGuard() {
        val callback = backGuard ?: return
        // Removal can synchronously cancel. Clear ownership before calling out.
        backGuard = null
        guardAwaitingAcknowledgement = false
        guardedInteraction = false
        callback.isEnabled = false
        callback.remove()
    }

    /** Session teardown also runs while the Activity survives a host reset. */
    fun close() {
        if (closed) return
        val ownerAttached = owner.isAdded
        val destroying = !ownerAttached || manager.isDestroyed || activity.isFinishing || activity.isChangingConfigurations ||
            activity.lifecycle.currentState == Lifecycle.State.DESTROYED
        closed = true
        interactiveFocus = null
        removeBackGuard()
        if (ownerAttached) manager.removeOnBackStackChangedListener(backObserver)
        fragments.values.forEach { it.closeSession() }
        sheets.values.forEach { it.closeSession(dismissNative = false) }
        pickers.values.forEach { it.closeSession(dismissNative = false) }
        active = null
        failedPreparation = null
        reconciliationIncoming = emptyList()
        reconciliationScheduled = false
        reconciliationApplying = false
        committed = emptyList()
        acceptedPreparations.clear()
        completedAcknowledgements.clear()
        completedTransactions.clear()
        releasing.clear()
        retirement = null
        if (host.pageNavigators[navigator] === this) host.pageNavigators.remove(navigator)
        pendingNativeTeardown = true
        if (destroying || (!manager.isStateSaved && !activity.supportFragmentManager.isStateSaved)) {
            finishNativeTeardown()
        }
    }

    /** A dead session cannot transact against saved FragmentManager state. */
    private fun finishNativeTeardown() {
        if (!pendingNativeTeardown) return
        // Android may restore a saved owner as a different Fragment instance.
        // The prior session's detached owner has no child manager to transact.
        val ownerAttached = owner.isAdded
        val destroying = !ownerAttached || manager.isDestroyed || activity.isFinishing || activity.isChangingConfigurations ||
            activity.lifecycle.currentState == Lifecycle.State.DESTROYED
        if (!destroying && (manager.isStateSaved || activity.supportFragmentManager.isStateSaved)) return
        pendingNativeTeardown = false
        if (!destroying) {
            // Drain accepted additions before removing their native projection.
            // Closed sessions cannot publish metrics or settle during this work.
            manager.executePendingTransactions()
        }
        // A sheet's route belongs to its child FragmentManager. Dismiss the
        // wrapper after pending additions attach it, before removing pages.
        sheets.values.forEach { it.closeSession(dismissNative = !destroying) }
        pickers.values.forEach { it.closeSession(dismissNative = !destroying) }
        if (!destroying) {
            // FragmentManager may assign a new transaction ID when it restores
            // an interrupted predictive pop. Our entry name survives restoration.
            val entries = (0 until manager.backStackEntryCount).map { manager.getBackStackEntryAt(it) }
            val firstOwned = entries.indexOfFirst { it.name in backStackEntries }
            if (firstOwned >= 0) {
                check(entries.drop(firstOwned).all { it.name in backStackEntries }) {
                    "Navigation reset cannot remove another owner's back stack"
                }
                manager.popBackStackImmediate(entries[firstOwned].id, FragmentManager.POP_BACK_STACK_INCLUSIVE)
            }
            val remaining = fragments.values.filter { it.isAdded && it.parentFragment === owner }
            if (remaining.isNotEmpty()) {
                manager.beginTransaction().setReorderingAllowed(true).apply {
                    remaining.forEach { remove(it) }
                }.commitNow()
            }
        }
        fragments.clear()
        sheets.clear()
        pickers.clear()
        backStackEntries.clear()
        if (!destroying && owner.isAdded) {
            activity.supportFragmentManager.beginTransaction().setReorderingAllowed(true)
                .remove(owner).commitNow()
        }
        if (!destroying) host.refreshPrimaryNavigationOwner()
        activity.lifecycle.removeObserver(activityObserver)
    }

    private val backObserver = object : FragmentManager.OnBackStackChangedListener {
        override fun onBackStackChangeStarted(fragment: Fragment, pop: Boolean) {
            if (closed || faulted || removingFailedPreparation || !pop || fragment !in fragments.values) return
            active?.let {
                if (it.phase != 1) {
                    faulted = true
                    removeBackGuard()
                    host.emitHostDiagnostic(navigator, "Natively navigation: navigator $navigator transaction " +
                        "${it.identity.transaction} failed: a system back pop started before the transaction " +
                        "began (phase ${it.phase}).")
                    emit(NativelyNavigationEvents.fault(it.identity, NativelyWireError.NAVIGATION_FAILED.code))
                }
                return
            }
            if (committed.size < 2) return
            check(nextNativeTransaction > 0 && nextNativeTransaction <= Long.MAX_VALUE - 2)
            val identity = NativelyNavigationIdentity(epoch, navigator, nextNativeTransaction, revision)
            nextNativeTransaction += 2
            val transaction = NativelyNavigationTransaction(identity, committed, committed.dropLast(1))
            active = transaction
            val outgoing = committed.last()
            interactiveFocus = fragments[outgoing.presentation]?.view?.findFocus()
            emit(NativelyNavigationEvents.start(identity, outgoing.lifetime, outgoing.presentation))
            check(transaction.requestBegin(identity))
            emit(requireNotNull(transaction.begin(identity)))
        }

        override fun onBackStackChangeCancelled() {
            val transaction = active ?: return
            if (transaction.identity.transaction % 2L != 0L || transaction.phase != 1) return
            nativeCancellation = true
            if (backGuard == null) installBackGuard()
            // Cancellation notification precedes restoration. Observe once after
            // this callback unwinds, and again on native lifecycle completion.
            fragments[transaction.before.last().presentation]?.view?.post { observeSettlement() }
        }

        override fun onBackStackChangeCommitted(fragment: Fragment, pop: Boolean) {
            val transaction = active ?: return
            if (closed || faulted || !pop || fragment !in fragments.values ||
                transaction.identity.transaction % 2L != 0L || transaction.phase != 1) return
            // Input has committed; FragmentManager may still be settling visuals.
            // Consume only subsequent interactions, without touching that motion.
            if (backGuard == null) installBackGuard()
            // FragmentManager can briefly resume the revealed page here, then
            // restore a STARTED max lifecycle from the popped entry. A second
            // Back after an Activity-interrupted cancellation can finish
            // without a final stack callback. Observe the native projection
            // after this callback unwinds; settlement still requires the
            // committed stack and resumed presenter.
            activity.window.decorView.post {
                if (active === transaction) observeSettlement()
            }
        }

        override fun onBackStackChanged() {
            val transaction = active
            if (transaction != null && transaction.phase == 1 && !nativeCancellation) {
                // A multi-page reconciliation stages an added page before its
                // back-stack entry. Popping that entry hides the page but does
                // not remove the staged addition, regardless of who initiated
                // Back. Release that exiting page before settling the route.
                val exiting = transaction.before.lastOrNull()
                    ?.takeIf { it !in transaction.desired }
                    ?.let { fragments[it.presentation] }
                val revealed = transaction.desired.lastOrNull()
                    ?.let { fragments[it.presentation] }
                if (exiting?.isHidden == true && exiting.isAdded) {
                    activity.window.decorView.post {
                        if (active !== transaction || transaction.phase != 1 ||
                            !exiting.isAdded || !exiting.isHidden || manager.isStateSaved) return@post
                        manager.beginTransaction().setReorderingAllowed(true).apply {
                            remove(exiting)
                            if (revealed != null) setMaxLifecycle(revealed, Lifecycle.State.RESUMED)
                        }.commitNow()
                        observeSettlement()
                    }
                    return
                }
                if (exiting?.isAdded == false && revealed?.isAdded == true &&
                    !revealed.isResumed && manager.backStackEntryCount == transaction.desired.size - 1) {
                    activity.window.decorView.post {
                        if (active !== transaction || transaction.phase != 1 ||
                            !revealed.isAdded || manager.isStateSaved) return@post
                        manager.beginTransaction().setReorderingAllowed(true)
                            .setMaxLifecycle(revealed, Lifecycle.State.RESUMED).commitNow()
                        observeSettlement()
                    }
                    return
                }
            }
            observeSettlement()
        }
    }

    init {
        check(activity.lifecycle.currentState != Lifecycle.State.DESTROYED)
        check(containerId != android.view.View.NO_ID &&
            activity.findViewById<android.view.View>(containerId) is android.view.ViewGroup) {
            "Page navigation container must belong to the host activity"
        }
        check(!host.pageNavigators.containsKey(navigator))
        check(!activity.supportFragmentManager.isStateSaved)
        activity.supportFragmentManager.beginTransaction().setReorderingAllowed(true)
            .add(containerId, owner, "natively:owner:$epoch:$navigator")
            .commitNow()
        check(routeContainerId != android.view.View.NO_ID)
        host.pageNavigators[navigator] = this
        manager.addOnBackStackChangedListener(backObserver)
        activity.lifecycle.addObserver(activityObserver)
    }

    /** Pure admission against the host's batch shadow registry and ownership.
     * Null denotes an already accepted identical preparation, not new work.
     */
    fun projectPreparation(
        command: NativelyNavigationCommand,
        rootAvailable: (Long) -> Boolean,
        rootUnowned: (Long) -> Boolean,
    ): List<NativelyNavigationPresentation>? {
        check(!closed && !faulted)
        check(command.identity.epoch == epoch && command.identity.navigator == navigator)
        require(command.action == 1 && command.identity.transaction > 0 && command.identity.transaction % 2L == 1L)
        acceptedPreparations[command.identity.transaction]?.let {
            require(it == command) { "Navigation transaction identity cannot be reused" }
            return null
        }
        check(active == null && !manager.isStateSaved)
        val desired = command.project(committed, revision, rootAvailable)
        val prefix = committed.zip(desired).takeWhile { it.first == it.second }.size
        val incoming = desired.drop(prefix)
        val removed = committed.drop(prefix)
        val push = incoming.size == 1 && removed.isEmpty()
        val pop = incoming.isEmpty() && removed.isNotEmpty()
        val configurationOnly = command.edits.isEmpty() && committed.isNotEmpty() && desired == committed
        require((push || pop || incoming.isNotEmpty() || configurationOnly) && desired.dropLast(1).all { it.kind == 0 } &&
            desired.last().kind in 0..2 && (incoming.isEmpty() || committed.isEmpty() ||
            committed.last().kind == 0 || removed.lastOrNull()?.kind == 2) &&
            incoming.dropLast(1).all { it.kind == 0 })
        require(incoming.all { rootUnowned(it.root) }) { "Incoming route root already has an owner" }
        incoming.forEach { page ->
            val options = page.sheetOptions ?: return@forEach
            val context = requireNotNull(host.context)
            options.stockDialog?.extra?.validateResources(context)
            if (options.dialogBinding != null || options.stockDialog?.extra?.binding != null) {
                require(context.applicationContext is NativelyDialogProvider) {
                    "The Android Application must implement NativelyDialogProvider"
                }
            }
        }
        require(incoming.none { it.isStockOverlay } || push) {
            "A stock dialog must be pushed as a single overlay"
        }
        require(incoming.none { it.sheetOptions?.floatingDialogDismissible != null } || push) {
            "A floating dialog must be pushed as a single overlay"
        }
        return desired
    }

    /** Installs a validated page/full-screen modal push or retained-prefix removal. */
    fun prepare(command: NativelyNavigationCommand, stagedForPublication: Boolean = false) {
        val desired = projectPreparation(command, { host.registry.containsKey(it) },
            { host.registry[it]?.parent == null }) ?: return
        val prefix = committed.zip(desired).takeWhile { it.first == it.second }.size
        val incoming = desired.drop(prefix)
        val push = incoming.size == 1 && prefix == committed.size
        val transaction = NativelyNavigationTransaction(command.identity, committed, desired)
        if (push && incoming.single().isStockOverlay) {
            val route = incoming.single()
            active = transaction
            val picker = NativelyPickerDialog(host, manager, transaction, route,
                shown = ::observeSettlement,
                terminal = { dismissed -> onPickerDismissed(route.presentation, dismissed) })
            pickers[route.presentation] = picker
            picker.show("natively:$epoch:$navigator:${route.presentation}")
        } else if (incoming.isNotEmpty() && !push) {
            active = transaction
            reconciliationIncoming = incoming
            val operation = manager.beginTransaction().setReorderingAllowed(true)
            incoming.filter { it.kind != 2 }.forEach { route ->
                val fragment = NativelyRouteFragment().apply {
                    bind(this@NativelyPageNavigation.host, transaction, route,
                        stagedReconciliation = true)
                    onPresentationChanged = ::observeSettlement
                }
                fragments[route.presentation] = fragment
                operation.add(routeContainerId, fragment,
                    "natively:$epoch:$navigator:${route.presentation}")
                operation.setMaxLifecycle(fragment, Lifecycle.State.STARTED)
            }
            committed.lastOrNull()?.let { fragments.getValue(it.presentation).setCoveredByPresentation(true) }
            operation.commit()
            incoming.lastOrNull()?.takeIf { it.kind == 2 }?.let { route ->
                val fragment = NativelyRouteFragment().apply {
                    bind(this@NativelyPageNavigation.host, transaction, route,
                        stagedReconciliation = true)
                    onPresentationChanged = ::observeSettlement
                }
                fragments[route.presentation] = fragment
                val sheet = NativelySheetFragment().apply {
                    bind(fragment, stagedForReconciliation = true, options = route.sheetOptions)
                    interactionStarted = ::onSheetInteractionStarted
                    terminalHidden = ::observeSettlement
                }
                sheets[route.presentation] = sheet
                manager.beginTransaction().setReorderingAllowed(true)
                    .add(sheet, "natively:$epoch:$navigator:${route.presentation}").commit()
            }
        } else if (push) {
            val route = desired.last()
            check(host.registry.getValue(route.root).parent == null)
            val fragment = NativelyRouteFragment().apply {
                bind(this@NativelyPageNavigation.host, transaction, route,
                    stagedInitialPage = stagedForPublication && committed.isEmpty() && route.kind == 0)
                // The first page establishes this Navigator's presentation;
                // only a later push is a forward navigation transition.
                if (committed.isNotEmpty() && route.kind == 1) {
                    enterTransition = Slide(Gravity.BOTTOM)
                    returnTransition = Slide(Gravity.BOTTOM)
                }
                onPresentationChanged = ::observeSettlement
            }
            active = transaction
            fragments[route.presentation] = fragment
            if (route.kind == 2) {
                val sheet = NativelySheetFragment().apply {
                    bind(fragment, options = route.sheetOptions)
                    interactionStarted = ::onSheetInteractionStarted
                    terminalHidden = ::observeSettlement
                }
                sheets[route.presentation] = sheet
                manager.beginTransaction().setReorderingAllowed(true)
                    .add(sheet, "natively:$epoch:$navigator:${route.presentation}").commit()
            } else {
                val operation = manager.beginTransaction().setReorderingAllowed(true)
                if (committed.isNotEmpty() && route.kind == 0) {
                    operation.setTransition(FragmentTransaction.TRANSIT_FRAGMENT_OPEN)
                }
                committed.lastOrNull()?.let { previous ->
                    val retained = fragments.getValue(previous.presentation)
                    retained.setCoveredByPresentation(true)
                    if (route.kind == 0) operation.hide(retained)
                    operation.setMaxLifecycle(retained, Lifecycle.State.STARTED)
                }
                operation.add(routeContainerId, fragment, "natively:$epoch:$navigator:${route.presentation}")
                val entryName = "natively:$epoch:$navigator:${route.presentation}"
                if (committed.isNotEmpty()) operation.addToBackStack(entryName)
                operation.commit()
                if (committed.isNotEmpty()) backStackEntries.add(entryName)
            }
        } else {
            active = transaction
        }
        acceptedPreparations[command.identity.transaction] = command.copy(edits = command.edits.toList())
    }

    /** Read-only admission. The host supplies only readiness already validated
     * earlier in the same batch; root ownership is validated by its shadow tree.
     */
    fun acceptsControl(command: NativelyNavigationCommand, readyInBatch: Set<Long> = emptySet()): Boolean {
        if (closed || command.identity.epoch != epoch || command.identity.navigator != navigator) return false
        if (command.action == 5) return true
        if (command.action == 6) {
            retirement?.let { return it == command }
            return !faulted && active == null && releasing.isEmpty() && command.identity.transaction > 0 &&
                command.identity.transaction % 2L == 1L && command.identity.revision == revision &&
                command.identity.transaction !in acceptedPreparations
        }
        if (retirement != null) return false
        if (faulted) return false
        if (command.action == 4) {
            completedAcknowledgements[command.identity]?.let { return it == command }
            val exits = acknowledging(command)?.acknowledge(command) ?: return false
            return exits.all { fragments[it]?.view == null }
        }
        val transaction = active ?: return false
        if (command.identity != transaction.identity) return false
        failedPreparation?.let { return it == command }
        return when (command.action) {
            2 -> pickers[command.presentation]?.acceptsContentReady(command.identity, command.generation)
                ?: (fragments[command.presentation]?.acceptsContentReady(command.identity, command.generation) == true)
            3 -> transaction.acceptsBegin(command.identity) && transaction.desired
                .filter { next -> transaction.before.none { it.presentation == next.presentation } }
                .all {
                    val ready = it.presentation in readyInBatch
                    pickers[it.presentation]?.acceptsBegin(command.identity, ready)
                        ?: (fragments[it.presentation]?.acceptsBegin(command.identity, ready) == true)
                }
            7 -> transaction.phase == 0 && transaction.before.size == 1 &&
                transaction.desired.size == 2 && transaction.desired.first() == transaction.before.single() &&
                transaction.desired.all { it.kind == 0 } &&
                transaction.desired.last().presentation == command.presentation &&
                fragments[command.presentation]?.hasPreparationGeneration(command.generation) == true
            else -> false
        }
    }

    fun failPreparation(command: NativelyNavigationCommand): Boolean {
        if (command.action != 7 || !acceptsControl(command)) return false
        if (failedPreparation == null) {
            failedPreparation = command
            // A layout diagnostic can originate inside pre-draw. Let the native
            // presentation callback unwind before changing its FragmentManager.
            activity.window.decorView.post(::restoreFailedPreparation)
        }
        return true
    }

    private fun restoreFailedPreparation() {
        val command = failedPreparation ?: return
        val transaction = active ?: return
        if (closed || faulted || transaction.phase != 0 ||
            activity.supportFragmentManager.isStateSaved || manager.isStateSaved) return
        if (manager.backStackEntryCount == 0) {
            observePreparationRestoration(transaction, command)
            return
        }
        val entry = manager.getBackStackEntryAt(manager.backStackEntryCount - 1)
        val expected = "natively:$epoch:$navigator:${command.presentation}"
        if (manager.backStackEntryCount != 1 || entry.name != expected ||
            fragments[command.presentation]?.hasPreparationGeneration(command.generation) != true) {
            faultFailedPreparation(transaction, "prepared page changed before restoration")
            return
        }
        removingFailedPreparation = true
        val removed = try {
            manager.popBackStackImmediate(entry.id, FragmentManager.POP_BACK_STACK_INCLUSIVE)
        } catch (error: IllegalStateException) {
            faultFailedPreparation(transaction, error.message ?: "FragmentManager rejected restoration")
            false
        } finally {
            removingFailedPreparation = false
        }
        if (removed) {
            backStackEntries.remove(expected)
            observePreparationRestoration(transaction, command)
        } else if (!faulted) {
            faultFailedPreparation(transaction, "prepared page entry was not removed")
        }
    }

    private fun observePreparationRestoration(
        transaction: NativelyNavigationTransaction,
        command: NativelyNavigationCommand,
    ) {
        if (faulted || removingFailedPreparation || transaction.phase != 0 ||
            manager.backStackEntryCount != 0 || fragments[command.presentation]?.view != null) return
        val presenter = fragments.getValue(transaction.before.single().presentation)
        if (!presenter.isResumed || presenter.view?.isAttachedToWindow != true) return
        val actual = fragments.values.mapNotNull { it.observedPresentation }
        if (actual != transaction.before) {
            faultFailedPreparation(transaction, "the previously committed projection could not be proven")
            return
        }
        presenter.setCoveredByPresentation(false)
        emit(transaction.settle(2, actual, NativelyWireError.NAVIGATION_FAILED.code))
        host.refreshPrimaryNavigationOwner()
    }

    private fun faultFailedPreparation(transaction: NativelyNavigationTransaction, reason: String) {
        faulted = true
        host.emitHostDiagnostic(navigator, "Natively navigation: Android preparation rollback failed: $reason.")
        emit(NativelyNavigationEvents.fault(transaction.identity, NativelyWireError.NAVIGATION_FAILED.code))
    }

    fun contentReady(command: NativelyNavigationCommand): Boolean {
        if (closed || faulted) return false
        val transaction = active ?: return false
        if (command.action != 2 || command.identity != transaction.identity) return false
        return pickers[command.presentation]?.contentReady(command.identity, command.generation)
            ?: (fragments[command.presentation]?.contentReady(command.identity, command.generation) == true)
    }

    fun begin(command: NativelyNavigationCommand): Boolean {
        if (closed || faulted) return false
        val transaction = active ?: return false
        if (command.action != 3 || command.identity != transaction.identity) return false
        val incoming = transaction.desired.filter { next -> transaction.before.none { it.presentation == next.presentation } }
        val picker = incoming.singleOrNull()?.let { pickers[it.presentation] }
        if (picker != null) {
            if (!picker.acceptsBegin(command.identity) || !transaction.requestBegin(command.identity)) return false
            emit(picker.publish(command.identity))
            observeSettlement()
            return true
        }
        if (incoming.any { !fragments.getValue(it.presentation).canBegin(command.identity) }) return false
        if (!transaction.requestBegin(command.identity)) return false
        if (incoming.isNotEmpty()) {
            return incoming.all { fragments.getValue(it.presentation).begin(command.identity) }
        }
        val began = transaction.begin(command.identity) ?: return false
        emit(began)
        if (transaction.before == transaction.desired) {
            revision = transaction.identity.revision + 1
            val settled = transaction.settle(0, committed)
            releaseSlot(transaction)
            emit(settled)
            return true
        }
        val firstExit = transaction.before[transaction.desired.size]
        if (firstExit.kind == 2) {
            requestOverlayHidden(firstExit.presentation)
        } else {
            manager.popBackStack("natively:$epoch:$navigator:${firstExit.presentation}",
                FragmentManager.POP_BACK_STACK_INCLUSIVE)
        }
        return true
    }

    private fun requestOverlayHidden(presentation: Long) {
        val picker = pickers[presentation]
        if (picker != null) picker.requestHidden() else sheets.getValue(presentation).requestHidden()
    }

    private fun onPickerDismissed(presentation: Long, picker: NativelyPickerDialog) {
        if (closed || faulted || pickers[presentation] !== picker ||
            committed.lastOrNull()?.presentation != presentation) return
        if (retirement != null) {
            retirementHidingSheet = false
            activity.window.decorView.post { drainRetirement() }
            return
        }
        onSheetInteractionStarted()
        observeSettlement()
    }

    private fun onSheetInteractionStarted() {
        if (closed || faulted) return
        if (active != null || committed.size < 2 || committed.last().kind != 2) return
        check(nextNativeTransaction > 0 && nextNativeTransaction <= Long.MAX_VALUE - 2)
        val identity = NativelyNavigationIdentity(epoch, navigator, nextNativeTransaction, revision)
        nextNativeTransaction += 2
        val transaction = NativelyNavigationTransaction(identity, committed, committed.dropLast(1))
        active = transaction
        val outgoing = committed.last()
        emit(NativelyNavigationEvents.start(identity, outgoing.lifetime, outgoing.presentation))
        check(transaction.requestBegin(identity))
        emit(requireNotNull(transaction.begin(identity)))
    }

    private fun observeSettlement() {
        if (faulted) return
        val transaction = active ?: return
        failedPreparation?.let {
            observePreparationRestoration(transaction, it)
            return
        }
        if (transaction.phase != 1) return
        if (reconciliationIncoming.isNotEmpty()) {
            val outgoingSheet = transaction.before.lastOrNull()?.takeIf { it.kind == 2 &&
                transaction.desired.none { desired -> desired.presentation == it.presentation } }
            if (outgoingSheet != null) {
                val presentation = outgoingSheet.presentation
                val hidden = pickers[presentation]?.isTerminalHidden
                    ?: sheets[presentation]?.isTerminalHidden ?: return
                if (!hidden) {
                    requestOverlayHidden(presentation)
                    return
                }
            }
            if (!reconciliationScheduled && !reconciliationApplying) {
                reconciliationScheduled = true
                activity.window.decorView.post { applyReconciliation(transaction) }
            }
            return
        }
        if (reconciliationApplying) return
        val actual = fragments.values.mapNotNull { it.observedPresentation } +
            pickers.values.mapNotNull { it.observedPresentation }
        val expected = if (nativeCancellation) transaction.before else transaction.desired
        if (actual != expected) return
        if (transaction.identity.transaction % 2L == 0L &&
            transaction.before.last().kind != 2 &&
            manager.backStackEntryCount != expected.size - 1) return
        if (!actual.last().isStockOverlay) {
            val top = fragments[actual.last().presentation] ?: return
            if (actual.last().kind != 1) top.setCoveredByPresentation(false)
            if (!top.isResumed) return
        }
        // FragmentManager may report its new stack before the terminal Back
        // callback. That callback installs the acknowledgement guard; only then
        // may this native outcome be published to Dart.
        if (transaction.identity.transaction % 2L == 0L &&
            transaction.before.last().kind != 2 && backGuard == null) return
        if (nativeCancellation) interactiveFocus?.takeIf { it.isAttachedToWindow }?.requestFocus()
        interactiveFocus = null
        val selection = transaction.before.lastOrNull()
            ?.takeIf { transaction.identity.transaction % 2L == 0L && it !in actual }
            ?.let { outgoing ->
                pickers[outgoing.presentation]?.confirmedSelection?.let {
                    NativelyPickerResult(outgoing.presentation, it)
                }
            }
        val event = transaction.settle(if (nativeCancellation) 1 else 0, actual, pickerResult = selection)
        committed = actual.toList()
        revision = transaction.identity.revision + if (nativeCancellation) 0 else 1
        releaseSlot(transaction)
        emit(event)
    }

    private fun applyReconciliation(transaction: NativelyNavigationTransaction) {
        reconciliationScheduled = false
        if (closed || faulted || active !== transaction || transaction.phase != 1 ||
            reconciliationIncoming.isEmpty() || manager.isStateSaved) return
        reconciliationApplying = true
        try {
            val prefix = transaction.before.zip(transaction.desired)
                .takeWhile { it.first == it.second }.size
            val removed = transaction.before.drop(prefix)
            val firstBackStackExit = removed.firstOrNull { route ->
                route.kind != 2 && transaction.before.indexOf(route) > 0
            }
            if (firstBackStackExit != null) {
                check(manager.popBackStackImmediate(
                    "natively:$epoch:$navigator:${firstBackStackExit.presentation}",
                    FragmentManager.POP_BACK_STACK_INCLUSIVE))
            }

            // A staged route is already attached and measured. Hide/show records
            // reversible native page entries without recreating its content.
            manager.beginTransaction().setReorderingAllowed(true).apply {
                reconciliationIncoming.filter { it.kind != 2 }
                    .forEach { hide(fragments.getValue(it.presentation)) }
                removed.filter { it.kind != 2 }.forEach { route ->
                    fragments[route.presentation]?.takeIf { it.isAdded }?.let { remove(it) }
                }
            }.commitNow()

            var previous = transaction.desired.take(prefix).lastOrNull()
                ?.let { fragments.getValue(it.presentation) }
            reconciliationIncoming.forEachIndexed { index, route ->
                val fragment = fragments.getValue(route.presentation)
                val last = index == reconciliationIncoming.lastIndex
                fragment.publishReconciliation(covered = !last)
                if (route.kind == 2) {
                    val presenter = transaction.desired[transaction.desired.indexOf(route) - 1]
                    check(previous === fragments[presenter.presentation])
                    sheets.getValue(route.presentation).publishReconciliation()
                    return@forEachIndexed
                }
                val operation = manager.beginTransaction().setReorderingAllowed(true)
                previous?.let { predecessor ->
                    predecessor.setCoveredByPresentation(true)
                    if (route.kind == 0) operation.hide(predecessor)
                    operation.setMaxLifecycle(predecessor, Lifecycle.State.STARTED)
                }
                operation.show(fragment)
                operation.setMaxLifecycle(fragment,
                    if (last || reconciliationIncoming.getOrNull(index + 1)?.kind == 2)
                        Lifecycle.State.RESUMED else Lifecycle.State.STARTED)
                if (previous != null) {
                    val entryName = "natively:$epoch:$navigator:${route.presentation}"
                    operation.addToBackStack(entryName)
                    backStackEntries.add(entryName)
                    operation.commit()
                    manager.executePendingTransactions()
                } else {
                    operation.commitNow()
                }
                previous = fragment
            }
            reconciliationIncoming = emptyList()
        } catch (error: RuntimeException) {
            faulted = true
            host.emitHostDiagnostic(navigator, "Natively navigation: navigator $navigator transaction " +
                "${transaction.identity.transaction} failed while applying fragment changes: " +
                "${error.javaClass.simpleName}: ${error.message}")
            emit(NativelyNavigationEvents.fault(transaction.identity,
                NativelyWireError.NAVIGATION_FAILED.code))
            return
        } finally {
            reconciliationApplying = false
        }
        observeSettlement()
    }

    fun acknowledge(command: NativelyNavigationCommand): Boolean {
        if (closed || faulted) return false
        completedAcknowledgements[command.identity]?.let { return it == command }
        val transaction = acknowledging(command) ?: return false
        val exits = transaction.acknowledge(command) ?: return false
        // Exit destruction is a native fact, never forced by a Dart ack.
        if (exits.any { fragments[it]?.view != null }) return false
        exits.forEach {
            sheets.remove(it)?.closeSession()
            pickers.remove(it)?.closeSession()
            fragments.remove(it)?.onPresentationChanged = null
        }
        val event = transaction.released(command, exits) ?: return false
        completedAcknowledgements[command.identity] = command
        completedTransactions[command.identity] = transaction
        releasing.remove(command.identity)
        if (active === transaction) {
            // A rolled-back preparation held the slot until its release.
            active = null
            failedPreparation = null
            reconciliationIncoming = emptyList()
            reconciliationScheduled = false
            nativeCancellation = false
            guardAwaitingAcknowledgement = false
            if (!guardedInteraction) removeBackGuard()
            host.refreshPrimaryNavigationOwner()
        }
        emit(event)
        return true
    }

    fun query(command: NativelyNavigationCommand): Boolean {
        if (closed) return false
        if (command.action != 5 || command.identity.epoch != epoch || command.identity.navigator != navigator) return false
        if (faulted) {
            emit(NativelyNavigationEvents.fault(command.identity, NativelyWireError.NAVIGATION_FAILED.code))
            return true
        }
        val transaction = when {
            active?.identity == command.identity -> active
            command.identity in releasing -> releasing[command.identity]
            command.identity in completedAcknowledgements -> completedTransactions[command.identity]
            else -> null
        }
        val phase = when {
            retirement?.identity == command.identity -> 5
            transaction != null -> transaction.phase
            else -> 4
        }
        emit(NativelyNavigationEvents.status(command.identity, phase))
        transaction?.terminalEvidence?.let(::emit)
        transaction?.releaseEvidence?.let(::emit)
        return true
    }

    /** Scope-local retirement starts only after the route transaction slot is released. */
    fun retire(command: NativelyNavigationCommand): Boolean {
        if (!acceptsControl(command) || command.action != 6) return false
        if (retirement == null) retirement = command
        drainRetirement()
        return true
    }

    private fun drainRetirement() {
        val command = retirement ?: return
        if (closed || faulted || active != null || manager.isDestroyed ||
            manager.isStateSaved || activity.supportFragmentManager.isStateSaved) return
        val sheet = committed.lastOrNull()?.takeIf { it.kind == 2 }
            ?.let { sheets[it.presentation] }
        val picker = committed.lastOrNull()?.let { pickers[it.presentation] }
        if (picker != null && !picker.isTerminalHidden) {
            if (retirementHidingSheet) return
            retirementHidingSheet = true
            picker.requestHidden()
            return
        }
        if (sheet != null && sheet.isAdded && !sheet.isTerminalHidden) {
            if (retirementHidingSheet) return
            retirementHidingSheet = true
            // Material alone moves the sheet to HIDDEN. Its terminal callback
            // resumes this same scope release without making a route pop.
            sheet.interactionStarted = null
            sheet.terminalHidden = {
                retirementHidingSheet = false
                activity.window.decorView.post { drainRetirement() }
            }
            sheet.requestHidden()
            return
        }
        val released = committed.map { it.presentation }.sorted()
        close()
        host.rememberNavigatorRetirement(command, released)
        host.eventDispatcher?.invoke(navigator, "navigation",
            NativelyNavigationEvents.navigatorReleased(command.identity, released))
    }

    private fun emit(bytes: ByteArray) {
        if (closed) return
        host.eventDispatcher?.invoke(navigator, "navigation", bytes)
    }
}

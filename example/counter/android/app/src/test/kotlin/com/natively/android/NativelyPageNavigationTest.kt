package com.natively.android

import android.view.View
import android.widget.FrameLayout
import androidx.fragment.app.FragmentActivity
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.Shadows.shadowOf
import android.os.Looper
import java.time.Duration
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyPageNavigationTest {
    @Test fun firstPrepareActivatesOnlyAfterWholeBatchValidation() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = NativelyViewGroup(activity)
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.rootView = container
        host.registry[9] = container
        fun prepare(epoch: Long) = NativelyNavigationCommand(1,
            NativelyNavigationIdentity(epoch, 9, 1, 0),
            edits = listOf(NativelyNavigationEdit(1, 0,
                incoming = NativelyNavigationPresentation(1, 1, 10, 0, 0))))
        val valid = navigationBatch(prepare(host.navigationEpoch))
        fun withRoot(bytes: ByteBuffer): ByteBuffer = ByteBuffer.allocate(bytes.remaining() + 17)
            .order(ByteOrder.LITTLE_ENDIAN).apply {
                putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION)
                putInt(2).putInt(capacity() - 16)
                put(1).putLong(10).putShort(6).put("UIView".toByteArray())
                put(bytes.duplicate().apply { position(16) }); flip()
            }
        val first = withRoot(valid)
        val invalid = ByteBuffer.allocate(first.remaining() + 9).order(ByteOrder.LITTLE_ENDIAN).apply {
            put(first.duplicate()); put(0x02).putLong(999)
            putInt(8, 3); putInt(12, capacity() - 16); flip()
        }
        assertEquals(NativelyWireError.UNKNOWN_NODE_ID, host.applyMutations(invalid))
        assertTrue(host.pageNavigators.isEmpty())
        assertNull(host.registry[10])
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        assertEquals(View.NO_ID, container.id)
        assertEquals(NativelyWireError.INVALID_NAVIGATION,
            host.applyMutations(withRoot(navigationBatch(prepare(host.navigationEpoch + 1)))))
        assertTrue(host.pageNavigators.isEmpty())
        assertEquals(NativelyWireError.OK, host.applyMutations(first.duplicate()))
        val owner = host.pageNavigators[9]
        assertNotNull(owner)
        assertNotEquals(View.NO_ID, container.id)
        assertEquals(NativelyWireError.OK, host.applyMutations(valid.duplicate()))
        assertSame(owner, host.pageNavigators[9])
        host.reset()
        assertTrue(host.pageNavigators.isEmpty())
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        controller.pause().stop().destroy()
    }

    @Test fun sessionEpochAdvancesAcrossResetAndHostReplacement() {
        val host = NativelyAndroidHost({ null })
        val first = host.navigationEpoch
        assertTrue(first > 0)
        assertEquals(first, host.navigationEpoch)
        host.reset()
        assertTrue(host.navigationEpoch > first)
        val replacement = NativelyAndroidHost({ null })
        assertTrue(replacement.navigationEpoch > host.navigationEpoch)
        assertEquals(NativelyAndroidHost.shared.navigationEpoch, NativelyAndroidBridge.navigationEpoch())
    }

    @Test fun failedResetDoesNotPublishUsableEpoch() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        val previousEpoch = host.navigationEpoch
        val adapter = NativelyPageNavigation(host, container.id, previousEpoch, 9)
        val content = View(activity)
        host.registry[10] = content
        controller.pause().saveInstanceState(android.os.Bundle()).stop()
        assertTrue(activity.supportFragmentManager.isStateSaved)
        assertThrows(IllegalStateException::class.java) { host.reset() }
        assertEquals(0L, host.navigationEpoch)
        assertSame(content, host.registry[10])
        assertSame(adapter, host.pageNavigators[9])
        controller.restart().start().resume().visible()
        host.reset()
        assertTrue(host.navigationEpoch > previousEpoch)
        assertTrue(host.registry.isEmpty())
        assertTrue(host.pageNavigators.isEmpty())
        controller.pause().stop().destroy()
    }

    private fun navigationBatch(command: NativelyNavigationCommand): ByteBuffer {
        val body = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        with(command.identity) { body.putLong(epoch).putLong(navigator).putLong(transaction).putLong(revision) }
        when (command.action) {
            1 -> {
                body.putShort(command.edits.size.toShort())
                command.edits.forEach { edit ->
                    body.put(edit.kind.toByte()).putInt(edit.index.toInt())
                    if (edit.kind == 0) body.putLong(edit.lifetime).putLong(edit.oldPresentation)
                    else {
                        if (edit.kind == 2) body.putLong(edit.oldPresentation)
                        with(requireNotNull(edit.incoming)) {
                            body.putLong(lifetime).putLong(presentation).putLong(root).putLong(presenter).put(kind.toByte())
                        }
                    }
                }
            }
            2 -> body.putLong(command.presentation).putLong(command.generation)
            4 -> body.put(command.outcome.toByte()).putLong(command.actualRevision)
        }
        body.flip()
        return ByteBuffer.allocate(22 + body.remaining()).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION).putInt(1).putInt(6 + body.remaining())
            put(0x0c).put(command.action.toByte()).putInt(body.remaining()).put(body)
            flip()
        }
    }

    @Test fun presentationOwnerAndContainerMustBelongToHost() {
        val missing = NativelyAndroidHost({ null })
        assertThrows(IllegalStateException::class.java) { NativelyPageNavigation(missing, 1, 1, 9) }
        assertTrue(missing.pageNavigators.isEmpty())
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup()
        val activity = controller.get()
        val host = NativelyAndroidHost({ activity })
        assertThrows(IllegalStateException::class.java) {
            NativelyPageNavigation(host, View.generateViewId(), 1, 9)
        }
        assertTrue(host.pageNavigators.isEmpty())
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        assertFalse(activity.onBackPressedDispatcher.hasEnabledCallbacks())
        controller.pause().stop().destroy()
    }

    private fun navigationBatch(first: NativelyNavigationCommand, second: NativelyNavigationCommand): ByteBuffer {
        val a = navigationBatch(first).apply { position(16) }
        val b = navigationBatch(second).apply { position(16) }
        return ByteBuffer.allocate(16 + a.remaining() + b.remaining()).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION).putInt(2).putInt(capacity() - 16)
            put(a).put(b).flip()
        }
    }

    @Test
    fun preparationAdmissionUsesShadowRootsWithoutNativeEffects() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        val adapter = NativelyPageNavigation(host, container.id, 1, 9)
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val route = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val command = NativelyNavigationCommand(1, identity,
            edits = listOf(NativelyNavigationEdit(1, 0, incoming = route)))
        host.eventDispatcher = { _, _, _ -> fail("Admission must not emit native events") }
        repeat(2) {
            assertEquals(listOf(route), adapter.projectPreparation(command, { it == 10L }, { true }))
        }
        assertTrue(host.registry.isEmpty())
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        assertThrows(IllegalArgumentException::class.java) {
            adapter.projectPreparation(command, { true }, { false })
        }
        assertThrows(NativelyWireException::class.java) {
            adapter.projectPreparation(command, { false }, { true })
        }
        host.eventDispatcher = null
        host.rootView = NativelyViewGroup(activity)
        host.registry[10] = View(activity)
        val validBatch = navigationBatch(command)
        val invalidBatch = ByteBuffer.allocate(validBatch.remaining() + 9).order(ByteOrder.LITTLE_ENDIAN).apply {
            put(validBatch.duplicate())
            put(0x02).putLong(999)
            putInt(8, 2)
            putInt(12, capacity() - 16)
            flip()
        }
        assertEquals(NativelyWireError.UNKNOWN_NODE_ID, host.applyMutations(invalidBatch))
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        assertTrue(adapter.ownedRoots.isEmpty())
        assertEquals(NativelyWireError.OK, host.applyMutations(validBatch))
        activity.supportFragmentManager.executePendingTransactions()
        assertNotNull(activity.supportFragmentManager.findFragmentByTag("natively:1:9:1"))
        controller.pause().stop().destroy()
    }

    @Test
    fun pagesPushAndPopThroughNativeLifecycleAndAcknowledgement() = exercisePages(false)

    @Test
    fun systemBackUsesNativeTransactionAndSingleSettlement() = exercisePages(true)

    @Test
    fun predictiveCancellationPreservesContentAndRevision() = exercisePages(true, true)

    @Test
    fun predictiveCommitSettlesOnce() = exercisePages(true, predictiveCommit = true)

    @Test
    fun fullScreenModalUsesFragmentBackStackAndSettlesOnce() = exercisePages(true, detailKind = 1)

    @Test
    fun fullScreenModalPredictiveCancellationRetainsContent() = exercisePages(true, true, detailKind = 1)

    @Test
    fun materialSheetProgrammaticPopUsesNativeHiddenSettlement() = exercisePages(false, detailKind = 2)

    @Test
    fun materialSheetOutsideTapUsesTheSameHiddenSettlement() = exercisePages(true, detailKind = 2)

    @Test
    fun unacknowledgedCancellationConsumesOverlapWithoutChangingPresentation() = exercisePages(true, true, overlapBeforeAck = true)

    @Test
    fun committedBackGuardConsumesUntilAcknowledged() = exercisePages(true, guardTerminal = 0)

    @Test
    fun committedBackGuardRetainsStartedInteractionThroughCommit() = exercisePages(true, guardTerminal = 1)

    @Test
    fun committedBackGuardRetainsStartedInteractionThroughCancel() = exercisePages(true, guardTerminal = 2)

    @Test
    fun resetRemovesCommittedBackGuard() = exercisePages(true, guardTerminal = 3)

    @Test
    fun resetRemovesQueuedPresentationBeforeFreshSession() = exercisePages(false, resetStage = 1)

    @Test
    fun resetRemovesQueuedSheetBeforeFreshSession() = exercisePages(false, resetStage = 1, detailKind = 2)

    @Test
    fun resetRemovesCommittedBackStackBeforeFreshSession() = exercisePages(false, resetStage = 2)

    @Test
    fun resetRemovesCommittedSheetBeforeFreshSession() = exercisePages(false, resetStage = 2, detailKind = 2)

    @Test
    fun resetDuringPredictiveBackRemovesOldProjection() = exercisePages(false, resetStage = 3)

    @Test
    fun repeatedBackDuringAcceptedTransitionDoesNotRemoveAnotherPage() =
        exercisePages(true, overlapDuringTransition = true)

    @Test
    fun queuedPreparationAfterAcknowledgementDuringGuardedInteraction() =
        exercisePages(true, guardTerminal = 4)

    @Test fun suffixRemovalRetainsDestinationAndSettlesOnce() = exercisePages(false, suffixRemoval = true)

    private fun exercisePages(systemBack: Boolean, cancelFirst: Boolean = false, predictiveCommit: Boolean = false,
                              overlapBeforeAck: Boolean = false, guardTerminal: Int = -1,
                              overlapDuringTransition: Boolean = false, resetStage: Int = 0,
                              suffixRemoval: Boolean = false, detailKind: Int = 0) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.rootView = NativelyViewGroup(activity)
        host.registry[10] = View(activity)
        val applicationContent = View(activity)
        host.registry[90] = applicationContent
        assertEquals(NativelyWireError.OK, host.mountContentRoot(90))
        val adapter = NativelyPageNavigation(host, container.id, 1, 9)
        fun resetAndPrepareFreshSession() {
            host.reset()
            assertTrue(activity.supportFragmentManager.fragments.isEmpty())
            assertEquals(0, activity.supportFragmentManager.backStackEntryCount)
            assertEquals(0, container.childCount)
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertTrue(activity.supportFragmentManager.fragments.isEmpty())
            assertEquals(0, activity.supportFragmentManager.backStackEntryCount)
            assertEquals(0, container.childCount)
            assertTrue(host.registry.isEmpty())
            assertTrue(host.pageNavigators.isEmpty())
            assertFalse(activity.onBackPressedDispatcher.hasEnabledCallbacks())
            val fresh = NativelyPageNavigation(host, container.id, 2, 9)
            host.registry[10] = View(activity)
            fresh.prepare(NativelyNavigationCommand(1, NativelyNavigationIdentity(2, 9, 1, 0),
                edits = listOf(NativelyNavigationEdit(1, 0,
                    incoming = NativelyNavigationPresentation(1, 1, 10, 0, 0)))))
            activity.supportFragmentManager.executePendingTransactions()
            assertEquals(1, activity.supportFragmentManager.fragments.size)
            assertNotNull(activity.supportFragmentManager.findFragmentByTag("natively:2:9:1"))
            assertFalse(adapter.query(NativelyNavigationCommand(5, NativelyNavigationIdentity(1, 9, 1, 0))))
            host.reset()
            controller.pause().stop().destroy()
        }
        fun prepare(command: NativelyNavigationCommand) {
            check(host.applyMutations(navigationBatch(command)) == NativelyWireError.OK)
        }
        fun ready(command: NativelyNavigationCommand) = host.applyMutations(navigationBatch(command)) == NativelyWireError.OK
        fun begin(command: NativelyNavigationCommand) = host.applyMutations(navigationBatch(command)) == NativelyWireError.OK
        fun acknowledge(command: NativelyNavigationCommand) = host.applyMutations(navigationBatch(command)) == NativelyWireError.OK
        var identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val route = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val events = mutableListOf<Int>()
        fun assertRootMountRejected(root: Long) {
            val content = host.registry.getValue(root)
            val previousParent = content.parent
            val previousEvents = events.toList()
            assertEquals(NativelyWireError.INVALID_PARENT, host.mountContentRoot(root))
            assertEquals(90L, host.mountedContentRoot)
            assertSame(previousParent, content.parent)
            assertSame(host.rootView, applicationContent.parent)
            assertEquals(previousEvents, events)
        }
        var pendingGeneration: Long? = null
        var incomingPresentation = 1L
        var beginAccepted = false
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") {
                val bytes = ByteBuffer.wrap(requireNotNull(payload)).order(ByteOrder.LITTLE_ENDIAN)
                val tag = bytes.get(2).toInt()
                events.add(tag)
                if (tag == 2) pendingGeneration = bytes.getLong(47)
            } else if (type == "__natively_runtime_frame__") {
                pendingGeneration?.let { generation ->
                    val eventsBeforeValidation = events.size
                    assertTrue(adapter.acceptsControl(NativelyNavigationCommand(2, identity,
                        presentation = incomingPresentation, generation = generation)))
                    assertFalse(adapter.acceptsControl(NativelyNavigationCommand(2, identity,
                        presentation = incomingPresentation, generation = generation + 1)))
                    assertTrue(adapter.acceptsControl(NativelyNavigationCommand(3, identity), setOf(incomingPresentation)))
                    assertEquals(eventsBeforeValidation, events.size)
                    val readyCommand = NativelyNavigationCommand(2, identity,
                        presentation = incomingPresentation, generation = generation)
                    pendingGeneration = null
                    if (!beginAccepted) {
                        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                            readyCommand, NativelyNavigationCommand(3, identity))))
                        beginAccepted = true
                    } else assertTrue(ready(readyCommand))
                }
            }
        }
        prepare(NativelyNavigationCommand(1, identity,
            edits = listOf(NativelyNavigationEdit(1, 0, incoming = route))))
        assertEquals(setOf(10L), adapter.ownedRoots)
        assertRootMountRejected(10) // Reserved before FragmentManager attaches content.
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertTrue("Expected metrics, began and settled; observed $events", events.containsAll(listOf(2, 3, 4)))
        assertEquals(1, events.count { it == 4 })
        assertRootMountRejected(10)
        assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 1)))
        assertRootMountRejected(10)
        assertEquals(1, events.count { it == 5 })
        val homeContent = host.registry.getValue(10)
        val homeParent = homeContent.parent

        events.clear()
        identity = NativelyNavigationIdentity(1, 9, 3, 1)
        incomingPresentation = 2
        beginAccepted = false
        val editor = android.widget.EditText(activity).apply {
            layoutParams = NativelyViewGroup.LayoutParams(0, 0, 240, 60)
            isFocusableInTouchMode = true
            isFocusable = true
            setText("retained editor")
            setSelection(3, 8)
        }
        host.registry[20] = editor
        val detail = NativelyNavigationPresentation(2, 2, 20, if (detailKind == 0) 0 else 1, detailKind)
        prepare(NativelyNavigationCommand(1, identity,
            edits = listOf(NativelyNavigationEdit(1, 1, incoming = detail))))
        assertEquals(setOf(10L, 20L), adapter.ownedRoots)
        assertRootMountRejected(20)
        if (resetStage == 1) {
            resetAndPrepareFreshSession()
            return
        }
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals("Push events: $events", 1, events.count { it == 4 })
        if (detailKind == 2) {
            val wrapper = activity.supportFragmentManager.findFragmentByTag("natively:1:9:2")
            assertTrue(wrapper is NativelySheetFragment)
            val sheetView = requireNotNull(wrapper?.view as? android.view.ViewGroup).getChildAt(1)
            assertTrue(com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView).isHideable)
            assertSame(sheetView, (editor.parent as View).parent)
        }
        assertSame(homeParent, homeContent.parent)
        assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 2)))
        assertRootMountRejected(10) // Covered routes retain their native owner.
        assertRootMountRejected(20)

        if (suffixRemoval) {
            identity = NativelyNavigationIdentity(1, 9, 5, 2)
            incomingPresentation = 3
            beginAccepted = false
            host.registry[30] = View(activity)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(NativelyNavigationEdit(1, 2,
                incoming = NativelyNavigationPresentation(3, 3, 30, 0, 0)))))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
            val homeFragment = activity.supportFragmentManager.findFragmentByTag("natively:1:9:1")
            events.clear()
            identity = NativelyNavigationIdentity(1, 9, 7, 3)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(
                NativelyNavigationEdit(0, 2, lifetime = 3, oldPresentation = 3),
                NativelyNavigationEdit(0, 1, lifetime = 2, oldPresentation = 2))))
            assertEquals(2, activity.supportFragmentManager.backStackEntryCount)
            assertTrue(begin(NativelyNavigationCommand(3, identity)))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 4 })
            assertEquals(0, activity.supportFragmentManager.backStackEntryCount)
            assertSame(homeFragment, activity.supportFragmentManager.fragments.single())
            assertSame(homeParent, homeContent.parent)
            assertEquals(setOf(10L, 20L, 30L), adapter.ownedRoots)
            val ack = NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 4)
            assertTrue(acknowledge(ack))
            assertTrue(acknowledge(ack))
            assertEquals(1, events.count { it == 5 })
            assertEquals(setOf(10L), adapter.ownedRoots)
            assertNull(host.registry.getValue(20).parent)
            assertNull(host.registry.getValue(30).parent)
            host.reset()
            controller.pause().stop().destroy()
            return
        }

        if (resetStage == 2) {
            resetAndPrepareFreshSession()
            return
        }
        if (resetStage == 3) {
            events.clear()
            val dispatcher = activity.onBackPressedDispatcher
            dispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(50))
            dispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(100f, 100f, 0.4f, 0))
            assertTrue(events.contains(1))
            assertFalse(events.contains(4))
            resetAndPrepareFreshSession()
            return
        }

        if (overlapDuringTransition) {
            identity = NativelyNavigationIdentity(1, 9, 5, 2)
            incomingPresentation = 3
            beginAccepted = false
            host.registry[30] = View(activity)
            val third = NativelyNavigationPresentation(3, 3, 30, 0, 0)
            prepare(NativelyNavigationCommand(1, identity,
                edits = listOf(NativelyNavigationEdit(1, 2, incoming = third))))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
            assertEquals(2, activity.supportFragmentManager.backStackEntryCount)
            events.clear()
            val dispatcher = activity.onBackPressedDispatcher
            dispatcher.onBackPressed()
            // Let FragmentManager accept the first pop, without advancing its
            // native transition to settlement/guard installation.
            activity.supportFragmentManager.executePendingTransactions()
            assertEquals(1, activity.supportFragmentManager.backStackEntryCount)
            assertEquals(0, events.count { it == 4 })
            dispatcher.onBackPressed()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Second input during accepted transition must not remove another page", 1,
                activity.supportFragmentManager.backStackEntryCount)
            assertEquals(1, events.count { it == 4 })
            controller.pause().stop().destroy()
            return
        }

        if (cancelFirst) {
            assertTrue(editor.requestFocus())
            events.clear()
            val detailContent = host.registry.getValue(20)
            val detailParent = detailContent.parent
            val detailFragment = activity.supportFragmentManager.findFragmentByTag("natively:1:9:2")
            val dispatcher = activity.onBackPressedDispatcher
            dispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(50))
            dispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(100f, 100f, 0.4f, 0))
            dispatcher.dispatchOnBackCancelled()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Cancel events: $events", 1, events.count { it == 4 })
            assertSame(detailParent, detailContent.parent)
            assertSame(detailFragment, activity.supportFragmentManager.findFragmentByTag("natively:1:9:2"))
            assertEquals("retained editor", editor.text.toString())
            assertEquals(3, editor.selectionStart)
            assertEquals(8, editor.selectionEnd)
            assertTrue(editor.hasFocus())
            if (overlapBeforeAck) {
                events.clear()
                dispatcher.onBackPressed()
                shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
                assertTrue(events.isEmpty())
                assertEquals(1, activity.supportFragmentManager.backStackEntryCount)
                assertSame(detailParent, detailContent.parent)
                assertSame(detailFragment, activity.supportFragmentManager.findFragmentByTag("natively:1:9:2"))
                assertEquals("retained editor", editor.text.toString())
                assertEquals(3, editor.selectionStart)
                assertEquals(8, editor.selectionEnd)
                assertTrue(editor.hasFocus())
                assertEquals(setOf(10L, 20L), adapter.ownedRoots)
                assertTrue(host.registry.containsKey(20))
            }
            assertRootMountRejected(20) // Cancellation does not release retained content.
            assertEquals("retained editor", editor.text.toString())
            assertEquals(3, editor.selectionStart)
            assertEquals(8, editor.selectionEnd)
            assertTrue(editor.hasFocus())
            assertEquals(emptySet<Long>(), adapter.releasableRoots(NativelyNavigationCommand(4,
                NativelyNavigationIdentity(1, 9, 2, 2), outcome = 1, actualRevision = 2)))
            assertTrue(acknowledge(NativelyNavigationCommand(4,
                NativelyNavigationIdentity(1, 9, 2, 2), outcome = 1, actualRevision = 2)))
        }

        events.clear()
        identity = NativelyNavigationIdentity(1, 9, if (cancelFirst) 4 else if (systemBack) 2 else 5, 2)
        if (systemBack) {
            if (detailKind == 2) {
                val wrapper = activity.supportFragmentManager.findFragmentByTag("natively:1:9:2")
                    as NativelySheetFragment
                (requireNotNull(wrapper.view) as android.view.ViewGroup).getChildAt(0).performClick()
            } else if (predictiveCommit) {
                activity.onBackPressedDispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
                shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(50))
                activity.onBackPressedDispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(200f, 100f, 0.8f, 0))
                activity.onBackPressedDispatcher.onBackPressed()
            } else {
                activity.onBackPressedDispatcher.onBackPressed()
            }
        } else {
            prepare(NativelyNavigationCommand(1, identity,
                edits = listOf(NativelyNavigationEdit(0, 1, lifetime = 2, oldPresentation = 2))))
            assertTrue(begin(NativelyNavigationCommand(3, identity)))
        }
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals(if (systemBack) 1 else 0, events.count { it == 1 })
        assertEquals(1, events.count { it == 3 })
        assertEquals("Pop events: $events", 1, events.count { it == 4 })
        if (detailKind == 2) assertNull(activity.supportFragmentManager.findFragmentByTag("natively:1:9:2"))
        assertSame(homeParent, homeContent.parent)
        assertNull(host.registry.getValue(20).parent)
        assertEquals(setOf(10L, 20L), adapter.ownedRoots)
        if (guardTerminal >= 0) {
            val dispatcher = activity.onBackPressedDispatcher
            assertTrue(dispatcher.hasEnabledCallbacks())
            val before = events.toList()
            repeat(3) { dispatcher.onBackPressed() }
            assertEquals(before, events)
            assertEquals(0, activity.supportFragmentManager.backStackEntryCount)
            if (guardTerminal == 3) {
                dispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
                host.reset()
                assertFalse(dispatcher.hasEnabledCallbacks())
                assertTrue(host.pageNavigators.isEmpty())
                assertTrue(activity.supportFragmentManager.fragments.isEmpty())
                assertEquals(0, container.childCount)
                assertNull(homeContent.parent)
                controller.pause().stop().destroy()
                return
            }
            if (guardTerminal > 0) {
                dispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
            }
        }
        assertRootMountRejected(20) // Detached exit is still reserved until acknowledgement.
        val previousBounds = host.registry.getValue(10).layoutParams
        val forbiddenDeletion = ByteBuffer.allocate(66).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION).putInt(2).putInt(50)
            put(0x06).putLong(10).putDouble(123.0).putDouble(0.0).putDouble(100.0).putDouble(100.0)
            put(0x02).putLong(20)
            flip()
        }
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(forbiddenDeletion))
        assertSame(previousBounds, host.registry.getValue(10).layoutParams)
        assertTrue(host.registry.containsKey(20))
        val forbiddenReparent = ByteBuffer.allocate(37).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION).putInt(1).putInt(21)
            put(0x03).putLong(10).putLong(20).putInt(0)
            flip()
        }
        assertEquals(NativelyWireError.INVALID_PARENT, host.applyMutations(forbiddenReparent))
        assertNull(host.registry.getValue(20).parent)
        assertEquals(setOf(20L), adapter.releasableRoots(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        assertTrue(adapter.acceptsControl(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        assertFalse(adapter.acceptsControl(NativelyNavigationCommand(4, identity, outcome = 1, actualRevision = 2)))
        assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        if (guardTerminal >= 0) {
            val dispatcher = activity.onBackPressedDispatcher
            if (guardTerminal > 0) {
                assertTrue(dispatcher.hasEnabledCallbacks())
                if (guardTerminal == 4) {
                    identity = NativelyNavigationIdentity(1, 9, 7, 3)
                    incomingPresentation = 3
                    beginAccepted = false
                    host.registry[30] = View(activity)
                    val next = NativelyNavigationPresentation(3, 3, 30, 0, 0)
                    prepare(NativelyNavigationCommand(1, identity,
                        edits = listOf(NativelyNavigationEdit(1, 1, incoming = next))))
                    shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
                    assertEquals(1, activity.supportFragmentManager.backStackEntryCount)
                    dispatcher.onBackPressed()
                    shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
                    assertEquals(1, activity.supportFragmentManager.backStackEntryCount)
                    assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 4)))
                    dispatcher.onBackPressed()
                    shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
                    assertEquals(0, activity.supportFragmentManager.backStackEntryCount)
                    controller.pause().stop().destroy()
                    return
                }
                val before = events.toList()
                dispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(100f, 100f, 0.5f, 0))
                if (guardTerminal == 1) dispatcher.onBackPressed() else dispatcher.dispatchOnBackCancelled()
                assertEquals(before, events)
            }
            assertFalse(dispatcher.hasEnabledCallbacks())
        }
        assertEquals(setOf(10L), adapter.ownedRoots)
        assertRootMountRejected(10)
        // Once released, the still-registered root is eligible for ordinary mounting.
        assertEquals(NativelyWireError.OK, host.mountContentRoot(20))
        assertEquals(20L, host.mountedContentRoot)
        assertSame(host.rootView, host.registry.getValue(20).parent)
        assertNull(applicationContent.parent)
        assertSame(homeParent, homeContent.parent)
        val releasedDeletion = ByteBuffer.allocate(25).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC).putInt(NativelyWireDecoder.ABI_VERSION).putInt(1).putInt(9)
            put(0x02).putLong(20)
            flip()
        }
        assertEquals(NativelyWireError.OK, host.applyMutations(releasedDeletion))
        assertFalse(host.registry.containsKey(20))
        assertEquals(emptySet<Long>(), adapter.releasableRoots(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        assertEquals(1, events.count { it == 5 })
        assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        assertEquals(1, events.count { it == 5 })
        assertFalse(acknowledge(NativelyNavigationCommand(4, identity, outcome = 1, actualRevision = 2)))
        val eventCount = events.size
        prepare(NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 9, 1, 0),
            edits = listOf(NativelyNavigationEdit(1, 0, incoming = route))))
        assertEquals(eventCount, events.size)
        assertThrows(IllegalArgumentException::class.java) {
            adapter.prepare(NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 9, 1, 3),
                edits = listOf(NativelyNavigationEdit(1, 1, incoming = detail))))
        }
        assertFalse(begin(NativelyNavigationCommand(3, NativelyNavigationIdentity(1, 9, 1, 0))))
        val statuses = mutableListOf<Int>()
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation" && payload?.get(2)?.toInt() == 7) statuses.add(payload[39].toInt())
        }
        assertTrue(adapter.query(NativelyNavigationCommand(5, identity)))
        assertTrue(adapter.query(NativelyNavigationCommand(5, identity.copy(transaction = 100))))
        assertFalse(adapter.query(NativelyNavigationCommand(5, identity.copy(epoch = 2))))
        assertEquals(listOf(3, 4), statuses)
        controller.pause().stop().destroy()
        assertTrue(host.pageNavigators.isEmpty())
        assertFalse(adapter.query(NativelyNavigationCommand(5, identity)))
        assertFalse(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
        assertThrows(IllegalStateException::class.java) {
            adapter.prepare(NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 9, 1, 0),
                edits = listOf(NativelyNavigationEdit(1, 0, incoming = route))))
        }
    }

    @Test
    fun prepareInstallsRealFragmentAndRetainsSingleTransaction() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.registry[10] = View(activity)
        val adapter = NativelyPageNavigation(host, container.id, 1, 9)
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val route = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val command = NativelyNavigationCommand(1, identity,
            edits = listOf(NativelyNavigationEdit(1, 0, incoming = route)))
        adapter.prepare(command)
        activity.supportFragmentManager.executePendingTransactions()
        assertTrue(activity.supportFragmentManager.findFragmentByTag("natively:1:9:1") is NativelyRouteFragment)
        adapter.prepare(command)
        assertThrows(IllegalStateException::class.java) {
            adapter.prepare(command.copy(identity = identity.copy(transaction = 3)))
        }
        assertFalse(adapter.contentReady(NativelyNavigationCommand(2, identity, presentation = 1, generation = 1)))
        assertFalse(adapter.acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 1)))
        assertSame(host.registry[10], host.registry[route.root])
        controller.pause().stop().destroy()
    }
}

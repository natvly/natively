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
    @Test fun zeroEditPreparationSettlesWithoutReplacingPageAndReplaysEvidence() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = NativelyViewGroup(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.rootView = container
        host.registry[9] = container
        host.registry[10] = View(activity)
        val owner = NativelyPageNavigation(host, container.id, host.navigationEpoch, 9)
        val initial = NativelyNavigationIdentity(host.navigationEpoch, 9, 1, 0)
        val page = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val events = mutableListOf<ByteArray>()
        var generation: Long? = null
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") {
                val bytes = requireNotNull(payload)
                events.add(bytes.copyOf())
                if (bytes[2].toInt() == 2) generation =
                    ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).getLong(47)
            } else if (type == "__natively_runtime_frame__") {
                generation?.let { measured ->
                    generation = null
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(2, initial, presentation = 1, generation = measured),
                        NativelyNavigationCommand(3, initial))))
                }
            }
        }
        assertEquals(NativelyWireError.INVALID_NAVIGATION, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(1, initial, edits = emptyList()))))
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(1, initial,
                edits = listOf(NativelyNavigationEdit(1, 0, incoming = page))))))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertTrue(events.any { it[2].toInt() == 4 })
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(4, initial, outcome = 0, actualRevision = 1))))
        val original = routeManager(activity).findFragmentByTag("natively:${host.navigationEpoch}:9:1")
        assertNotNull(original)

        val zero = NativelyNavigationIdentity(host.navigationEpoch, 9, 3, 1)
        events.clear()
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(1, zero, edits = emptyList()))))
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(3, zero))))
        assertEquals(listOf(3, 4), events.map { it[2].toInt() })
        assertSame(original, routeManager(activity).findFragmentByTag("natively:${host.navigationEpoch}:9:1"))
        assertEquals(setOf(10L), owner.ownedRoots)

        val terminal = events[1]
        events.clear()
        assertTrue(owner.query(NativelyNavigationCommand(5, zero)))
        assertEquals(listOf(7, 4), events.map { it[2].toInt() })
        assertArrayEquals(terminal, events[1])

        events.clear()
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(4, zero, outcome = 0, actualRevision = 2))))
        assertEquals(listOf(5), events.map { it[2].toInt() })
        val release = events[0]
        events.clear()
        assertTrue(owner.query(NativelyNavigationCommand(5, zero)))
        assertEquals(listOf(7, 4, 5), events.map { it[2].toInt() })
        assertArrayEquals(terminal, events[1])
        assertArrayEquals(release, events[2])
        assertSame(original, routeManager(activity).findFragmentByTag("natively:${host.navigationEpoch}:9:1"))
        assertEquals(NativelyWireError.INVALID_NAVIGATION, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(1,
                NativelyNavigationIdentity(host.navigationEpoch, 9, 5, 1), edits = emptyList()))))

        host.reset()
        controller.pause().stop().destroy()
    }

    class RestoringActivity : FragmentActivity() {
        override fun onCreate(state: android.os.Bundle?) {
            super.onCreate(state)
            setContentView(FrameLayout(this).apply {
                addView(FrameLayout(context).apply { id = 1001 })
                addView(FrameLayout(context).apply { id = 1002 })
            })
        }
    }

    private fun routeManager(activity: FragmentActivity) =
        activity.supportFragmentManager.fragments.filterIsInstance<NativelyNavigatorOwnerFragment>()
            .single().childFragmentManager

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

    @Test fun restoredOwnersRemainInertUntilNewSessionRemovesThem() {
        val firstController = Robolectric.buildActivity(RestoringActivity::class.java).setup().visible()
        val firstActivity = firstController.get()
        val oldHost = NativelyAndroidHost({ firstActivity })
        val oldEpoch = oldHost.navigationEpoch
        val first = NativelyPageNavigation(oldHost, 1001, oldEpoch, 9)
        NativelyPageNavigation(oldHost, 1002, oldEpoch, 11)
        firstActivity.supportFragmentManager.beginTransaction()
            .setPrimaryNavigationFragment(first.ownerFragment).commitNow()

        val state = android.os.Bundle()
        firstController.pause().saveInstanceState(state).stop().destroy()
        val secondController = Robolectric.buildActivity(RestoringActivity::class.java)
            .create(state).start().resume().visible()
        val secondActivity = secondController.get()
        val restored = secondActivity.supportFragmentManager.fragments
            .filterIsInstance<NativelyNavigatorOwnerFragment>()
        assertEquals(2, restored.size)
        assertEquals(setOf(oldEpoch to 9L, oldEpoch to 11L),
            restored.mapNotNull { it.savedSessionIdentity }.toSet())
        assertTrue(restored.all { it.routeContainerId != View.NO_ID })

        val freshHost = NativelyAndroidHost({ secondActivity })
        assertTrue(freshHost.navigationEpoch > oldEpoch)
        assertTrue(freshHost.pageNavigators.isEmpty())
        freshHost.removeStaleNavigationOwners()
        assertTrue(secondActivity.supportFragmentManager.fragments.isEmpty())
        assertNull(secondActivity.supportFragmentManager.primaryNavigationFragment)
        NativelyPageNavigation(freshHost, 1001, freshHost.navigationEpoch, 9)
        NativelyPageNavigation(freshHost, 1002, freshHost.navigationEpoch, 11)
        assertEquals(2, secondActivity.supportFragmentManager.fragments.size)
        assertEquals(setOf(freshHost.navigationEpoch to 9L, freshHost.navigationEpoch to 11L),
            secondActivity.supportFragmentManager.fragments
                .filterIsInstance<NativelyNavigatorOwnerFragment>()
                .mapNotNull { it.savedSessionIdentity }.toSet())
        freshHost.reset()
        secondController.pause().stop().destroy()
    }

    @Test fun savedStateResetInvalidatesOldSessionAndPublishesFreshEpoch() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        val previousEpoch = host.navigationEpoch
        val adapter = NativelyPageNavigation(host, container.id, previousEpoch, 9)
        val content = View(activity)
        host.registry[10] = content
        val events = mutableListOf<ByteArray>()
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") events.add(requireNotNull(payload))
        }
        controller.pause().saveInstanceState(android.os.Bundle()).stop()
        assertTrue(activity.supportFragmentManager.isStateSaved)
        host.reset()
        assertTrue(host.navigationEpoch > previousEpoch)
        assertTrue(host.registry.isEmpty())
        assertTrue(host.pageNavigators.isEmpty())
        assertNull(host.eventDispatcher)
        assertEquals(0, events.size)
        assertTrue(activity.supportFragmentManager.fragments.contains(adapter.ownerFragment))
        controller.restart().start().resume().visible()
        assertFalse(activity.supportFragmentManager.fragments.contains(adapter.ownerFragment))
        assertEquals(0, events.size)
        val replacement = NativelyPageNavigation(host, container.id, host.navigationEpoch, 9)
        assertNotSame(adapter.ownerFragment, replacement.ownerFragment)
        assertEquals(host.navigationEpoch to 9L,
            (replacement.ownerFragment as NativelyNavigatorOwnerFragment).savedSessionIdentity)
        assertEquals(1, activity.supportFragmentManager.fragments.size)
        host.reset()
        controller.pause().stop().destroy()
    }

    @Test fun detachedOldOwnerDoesNotBlockSessionTeardown() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        val adapter = NativelyPageNavigation(host, container.id, host.navigationEpoch, 9)
        activity.supportFragmentManager.beginTransaction()
            .remove(adapter.ownerFragment).commitNow()
        val oldEpoch = host.navigationEpoch
        host.reset()
        assertTrue(host.navigationEpoch > oldEpoch)
        assertTrue(host.pageNavigators.isEmpty())
        assertTrue(activity.supportFragmentManager.fragments.isEmpty())
        controller.pause().stop().destroy()
    }

    private fun navigationBatch(command: NativelyNavigationCommand): ByteBuffer {
        val body = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        val configured = command.edits.any { it.incoming?.sheetOptions != null }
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
                            if (configured) {
                                val options = sheetOptions?.bytes ?: ByteArray(4)
                                body.putInt(options.size).put(options)
                            }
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
            put(0x0c).put(if (configured) 8 else command.action.toByte()).putInt(body.remaining()).put(body)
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
        assertTrue(routeManager(activity).fragments.isEmpty())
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
        assertTrue(routeManager(activity).fragments.isEmpty())
        assertTrue(adapter.ownedRoots.isEmpty())
        assertEquals(NativelyWireError.OK, host.applyMutations(validBatch))
        routeManager(activity).executePendingTransactions()
        assertNotNull(routeManager(activity).findFragmentByTag("natively:1:9:1"))
        controller.pause().stop().destroy()
    }

    @Test
    fun pagesPushAndPopThroughNativeLifecycleAndAcknowledgement() = exercisePages(false)

    @Test
    fun pageGoAdmissionAcceptsReplacementAndLongerDesiredHierarchy() =
        exercisePages(false, verifyGoAdmission = true)

    @Test fun sameDepthGoReplacesNativeRootAndSettlesOnce() = exercisePageGo(1)

    @Test fun longerGoBuildsNativeBackHierarchyAndSettlesOnce() = exercisePageGo(2)

    @Test fun incomingPagePresentsNativeSheetAndRestoresPresenterInput() =
        exerciseIncomingOverlay(2, false)

    @Test fun retainedPagePresentsNativeSheetAndRestoresPresenterInput() =
        exerciseIncomingOverlay(2, true)

    @Test fun incomingPagePresentsFullScreenModal() = exerciseIncomingOverlay(1, false)

    private fun exerciseIncomingOverlay(kind: Int, retainPresenter: Boolean) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.rootView = NativelyViewGroup(activity)
        var taps = 0
        host.registry[10] = View(activity)
        host.registry[20] = android.widget.Button(activity).apply {
            text = "Premium action"
            setOnClickListener { taps++ }
        }
        host.registry[30] = View(activity)
        val adapter = NativelyPageNavigation(host, container.id, 1, 9)
        var identity = NativelyNavigationIdentity(1, 9, 1, 0)
        var expected = setOf(1L)
        val pending = mutableMapOf<Long, Long>()
        val ready = mutableSetOf<Long>()
        val tags = mutableListOf<Int>()
        var began = false
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") {
                val bytes = ByteBuffer.wrap(requireNotNull(payload)).order(ByteOrder.LITTLE_ENDIAN)
                val tag = bytes.get(2).toInt()
                tags.add(tag)
                // Native transitions can publish clipped viewport metrics after
                // BEGIN. Those updates must not restart preparation readiness.
                if (tag == 2 && !began && bytes.getLong(23) == identity.transaction) {
                    pending[bytes.getLong(39)] = bytes.getLong(47)
                }
            } else if (type == "__natively_runtime_frame__") {
                val metrics = pending.toMap()
                pending.clear()
                metrics.forEach { (presentation, generation) ->
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(2, identity,
                            presentation = presentation, generation = generation))))
                    ready.add(presentation)
                }
                if (!began && ready.containsAll(expected)) {
                    began = true
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(3, identity))))
                }
            }
        }
        fun prepare(edits: List<NativelyNavigationEdit>) {
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                NativelyNavigationCommand(1, identity, edits = edits))))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Events: $tags", 1, tags.count { it == 4 })
            assertEquals("Events: $tags", 0, tags.count { it == 6 })
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                NativelyNavigationCommand(4, identity, outcome = 0,
                    actualRevision = identity.revision + 1))))
            pending.clear()
            ready.clear()
            tags.clear()
            began = false
        }
        val home = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val premium = NativelyNavigationPresentation(2, 2, 20, 0, 0)
        val overlay = NativelyNavigationPresentation(3, 3, 30, 2, kind)
        prepare(listOf(NativelyNavigationEdit(1, 0, incoming = home)))
        identity = NativelyNavigationIdentity(1, 9, 3, 1)
        if (retainPresenter) {
            expected = setOf(2L)
            prepare(listOf(NativelyNavigationEdit(1, 1, incoming = premium)))
            identity = NativelyNavigationIdentity(1, 9, 5, 2)
        } else {
            expected = setOf(2L, 3L)
        }
        expected = if (retainPresenter) setOf(3L) else setOf(2L, 3L)
        val incoming = if (retainPresenter) emptyList() else
            listOf(NativelyNavigationEdit(1, 1, incoming = premium))
        prepare(incoming + NativelyNavigationEdit(1, 2, incoming = overlay))

        val manager = routeManager(activity)
        val premiumFragment = manager.findFragmentByTag("natively:1:9:2") as NativelyRouteFragment
        val premiumView = requireNotNull(premiumFragment.view)
        assertSame(host.registry[20]?.parent, premiumView)
        assertTrue(premiumView.isAttachedToWindow)
        if (kind == 2) {
            val sheet = manager.findFragmentByTag("natively:1:9:3") as NativelySheetFragment
            assertTrue(sheet.isAdded)
            assertSame(premiumFragment, manager.findFragmentByTag("natively:1:9:2"))
            sheet.requestHidden()
        } else {
            assertTrue(manager.findFragmentByTag("natively:1:9:3") is NativelyRouteFragment)
            activity.onBackPressedDispatcher.onBackPressed()
        }
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals("Events: $tags", 1, tags.count { it == 4 })
        assertSame(premiumView, premiumFragment.view)
        assertFalse(premiumFragment.isHidden)
        (host.registry[20] as android.widget.Button).performClick()
        assertEquals(1, taps)
        adapter.close()
        controller.pause().stop().destroy()
    }

    private fun exercisePageGo(incomingCount: Int) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val container = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(container)
        val host = NativelyAndroidHost({ activity })
        host.rootView = NativelyViewGroup(activity)
        host.registry[10] = View(activity)
        host.registry[20] = View(activity)
        host.registry[30] = View(activity)
        val adapter = NativelyPageNavigation(host, container.id, 1, 9)
        var identity = NativelyNavigationIdentity(1, 9, 1, 0)
        var expected = setOf(1L)
        val pending = mutableMapOf<Long, Long>()
        val ready = mutableSetOf<Long>()
        val tags = mutableListOf<Int>()
        var began = false
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") {
                val bytes = ByteBuffer.wrap(requireNotNull(payload)).order(ByteOrder.LITTLE_ENDIAN)
                val tag = bytes.get(2).toInt()
                tags.add(tag)
                // Native transitions can publish clipped viewport metrics after
                // BEGIN. Those updates must not restart preparation readiness.
                if (tag == 2 && !began && bytes.getLong(23) == identity.transaction) {
                    pending[bytes.getLong(39)] = bytes.getLong(47)
                }
            } else if (type == "__natively_runtime_frame__") {
                val next = pending.toMap()
                pending.clear()
                next.forEach { (presentation, generation) ->
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(2, identity,
                            presentation = presentation, generation = generation))))
                    ready.add(presentation)
                }
                if (!began && ready.containsAll(expected)) {
                    began = true
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(3, identity))))
                }
            }
        }
        fun prepare(command: NativelyNavigationCommand) {
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(command)))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Events: $tags", 1, tags.count { it == 4 })
            assertEquals("Events: $tags", 0, tags.count { it == 6 })
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                NativelyNavigationCommand(4, identity, outcome = 0,
                    actualRevision = identity.revision + 1))))
        }
        val home = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        prepare(NativelyNavigationCommand(1, identity,
            edits = listOf(NativelyNavigationEdit(1, 0, incoming = home))))

        identity = NativelyNavigationIdentity(1, 9, 3, 1)
        expected = if (incomingCount == 1) setOf(2L) else setOf(2L, 3L)
        pending.clear()
        ready.clear()
        tags.clear()
        began = false
        val store = NativelyNavigationPresentation(2, 2, 20, 0, 0)
        val product = NativelyNavigationPresentation(3, 3, 30, 0, 0)
        val edits = mutableListOf(
            NativelyNavigationEdit(0, 0, lifetime = 1, oldPresentation = 1),
            NativelyNavigationEdit(1, 0, incoming = store),
        )
        if (incomingCount == 2) edits.add(NativelyNavigationEdit(1, 1, incoming = product))
        prepare(NativelyNavigationCommand(1, identity, edits = edits))

        val manager = routeManager(activity)
        assertNull(manager.findFragmentByTag("natively:1:9:1")?.view)
        assertNotNull((manager.findFragmentByTag("natively:1:9:2") as NativelyRouteFragment).view)
        assertEquals(incomingCount - 1, manager.backStackEntryCount)
        val predecessor = manager.findFragmentByTag("natively:1:9:2") as NativelyRouteFragment
        assertTrue("A published page must not block window drawing", predecessor.hasReleasedEntrance)
        if (incomingCount == 2) {
            assertNotNull((manager.findFragmentByTag("natively:1:9:3") as NativelyRouteFragment).view)
            activity.onBackPressedDispatcher.onBackPressed()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("back events=$tags", 0, manager.backStackEntryCount)
            assertEquals("Events: $tags", 2, tags.count { it == 4 })
        }
        adapter.close()
        controller.pause().stop().destroy()
    }

    @Test
    fun systemBackUsesNativeTransactionAndSingleSettlement() = exercisePages(true)

    @Test
    fun predictiveCancellationPreservesContentAndRevision() = exercisePages(true, true)

    @Test
    fun predictiveCommitSettlesOnce() = exercisePages(true, predictiveCommit = true)

    @Test
    fun fullScreenModalUsesFragmentBackStackAndSettlesOnce() = exercisePages(true, detailKind = 1)

    @Test
    fun firstPageHasNoPushTransitionButLaterPageDoes() =
        exercisePages(false, verifyInitialAndForwardPresentation = true)

    @Test
    fun modalRetainsAttachedPresenterUntilDismissal() =
        exercisePages(false, detailKind = 1, verifyModalPresenter = true)

    @Test
    fun modalOverDetailRevealsTheSameDetailThenReturnsToRoot() =
        exercisePages(false, modalAfterDetail = true)

    @Test
    fun fullScreenModalPredictiveCancellationRetainsContent() = exercisePages(true, true, detailKind = 1)

    @Test fun scopedPageRetirementReleasesOwnerAfterStack() = exercisePages(false, retireAfterPush = true)

    @Test fun scopedModalRetirementReleasesOwnerAfterStack() =
        exercisePages(false, detailKind = 1, retireAfterPush = true)

    @Test fun scopedSheetRetirementWaitsForMaterialHiddenState() =
        exercisePages(false, detailKind = 2, retireAfterPush = true)

    @Test fun scopedRetirementWaitsUntilFragmentManagerStateIsWritable() =
        exercisePages(false, retireAfterPush = true, retireWhileStateSaved = true)

    @Test fun hostDestructionSupersedesPendingScopedRetirement() =
        exercisePages(false, retireAfterPush = true, retireWhileStateSaved = true,
            destroyWhileRetiring = true)

    @Test fun retiringOneNativeOwnerLeavesSiblingAbleToCommitAPage() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        val root = FrameLayout(activity)
        val firstContainer = FrameLayout(activity).apply { id = View.generateViewId() }
        val siblingContainer = FrameLayout(activity).apply { id = View.generateViewId() }
        root.addView(firstContainer, FrameLayout.LayoutParams(-1, -1))
        root.addView(siblingContainer, FrameLayout.LayoutParams(-1, -1))
        activity.setContentView(root)
        val host = NativelyAndroidHost({ activity })
        host.rootView = NativelyViewGroup(activity)
        val first = NativelyPageNavigation(host, firstContainer.id, 1, 9)
        val sibling = NativelyPageNavigation(host, siblingContainer.id, 1, 11)
        val events = mutableListOf<Pair<Long, Int>>()
        var generation: Long? = null
        val pageID = NativelyNavigationIdentity(1, 11, 1, 0)
        host.eventDispatcher = { node, type, payload ->
            if (type == "navigation") {
                val bytes = ByteBuffer.wrap(requireNotNull(payload)).order(ByteOrder.LITTLE_ENDIAN)
                val tag = bytes.get(2).toInt()
                events.add(node to tag)
                if (node == 11L && tag == 2) generation = bytes.getLong(47)
            } else if (type == "__natively_runtime_frame__") {
                generation?.let { measured ->
                    generation = null
                    assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                        NativelyNavigationCommand(2, pageID, presentation = 1, generation = measured),
                        NativelyNavigationCommand(3, pageID))))
                }
            }
        }
        val siblingEditor = android.widget.EditText(activity).apply {
            isFocusableInTouchMode = true
            layoutParams = NativelyViewGroup.LayoutParams(0, 0, 240, 60)
            setText("retained sibling editor")
        }
        host.registry[110] = siblingEditor
        val page = NativelyNavigationPresentation(1, 1, 110, 0, 0)
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(1, pageID,
                edits = listOf(NativelyNavigationEdit(1, 0, incoming = page))))))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals(1, events.count { it == (11L to 4) })
        assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
            NativelyNavigationCommand(4, pageID, outcome = 0, actualRevision = 1))))
        assertEquals(setOf(110L), sibling.ownedRoots)
        assertNotNull(sibling.ownerFragment.childFragmentManager.findFragmentByTag("natively:1:11:1"))
        root.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1920, View.MeasureSpec.EXACTLY))
        root.layout(0, 0, 1080, 1920)
        assertTrue(siblingEditor.isAttachedToWindow)
        siblingEditor.requestFocusFromTouch()
        assertTrue(siblingEditor.hasFocus())
        val siblingParent = siblingEditor.parent

        val retirement = NativelyNavigationCommand(6, NativelyNavigationIdentity(1, 9, 1, 0))
        assertTrue(first.retire(retirement))
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
        assertEquals(1, events.count { it == (9L to 8) })
        assertNull(host.pageNavigators[9])
        assertSame(sibling, host.pageNavigators[11])
        assertTrue(sibling.ownerFragment.isAdded)
        assertSame(siblingParent, siblingEditor.parent)
        assertTrue("Sibling editor focus must survive other owner retirement", siblingEditor.hasFocus())
        assertEquals("Sibling work must not replay A's proof", 1, events.count { it == (9L to 8) })
        host.reset()
        controller.pause().stop().destroy()
    }

    @Test
    fun materialSheetProgrammaticPopUsesNativeHiddenSettlement() = exercisePages(false, detailKind = 2)

    @Test
    fun materialSheetOutsideTapUsesTheSameHiddenSettlement() = exercisePages(true, detailKind = 2)

    @Test
    fun settledCancellationLeavesBackToThePlatformBeforeAcknowledgement() = exercisePages(true, true, overlapBeforeAck = true)

    @Test
    fun settledBackLeavesBackToThePlatformBeforeAcknowledgement() = exercisePages(true, guardTerminal = 0)

    @Test
    fun backGestureStartedBeforeSettlementIsAbsorbedThroughCommit() = exercisePages(true, guardTerminal = 1)

    @Test
    fun backGestureStartedBeforeSettlementIsAbsorbedThroughCancel() = exercisePages(true, guardTerminal = 2)

    @Test
    fun resetRemovesGuardOfGestureStartedBeforeSettlement() = exercisePages(true, guardTerminal = 3)

    @Test
    fun resetRemovesQueuedPresentationBeforeFreshSession() = exercisePages(false, resetStage = 1)

    @Test
    fun resetRemovesQueuedSheetBeforeFreshSession() = exercisePages(false, resetStage = 1, detailKind = 2)

    @Test
    fun resetRemovesCommittedBackStackBeforeFreshSession() = exercisePages(false, resetStage = 2)

    @Test
    fun resetRemovesCommittedSheetBeforeFreshSession() = exercisePages(false, resetStage = 2, detailKind = 2)

    @Test
    fun resetRemovesQueuedFloatingDialogBeforeFreshSession() =
        exercisePages(false, resetStage = 1, detailKind = 2, floatingDialog = true)

    @Test
    fun resetRemovesCommittedFloatingDialogBeforeFreshSession() =
        exercisePages(false, resetStage = 2, detailKind = 2, floatingDialog = true)

    @Test
    fun resetDuringPredictiveBackRemovesOldProjection() = exercisePages(false, resetStage = 3)

    @Test
    fun repeatedBackDuringAcceptedTransitionDoesNotRemoveAnotherPage() =
        exercisePages(true, overlapDuringTransition = true)

    @Test
    fun systemBackBeforePushAcknowledgementIsReported() =
        exercisePages(true, backBeforePushAck = true)

    @Test fun suffixRemovalRetainsDestinationAndSettlesOnce() = exercisePages(false, suffixRemoval = true)

    private fun exercisePages(systemBack: Boolean, cancelFirst: Boolean = false, predictiveCommit: Boolean = false,
                              overlapBeforeAck: Boolean = false, guardTerminal: Int = -1,
                              overlapDuringTransition: Boolean = false, resetStage: Int = 0,
                              suffixRemoval: Boolean = false, detailKind: Int = 0,
                              floatingDialog: Boolean = false,
                              retireAfterPush: Boolean = false,
                              retireWhileStateSaved: Boolean = false,
                              destroyWhileRetiring: Boolean = false,
                              verifyInitialAndForwardPresentation: Boolean = false,
                              verifyModalPresenter: Boolean = false,
                              modalAfterDetail: Boolean = false,
                              verifyGoAdmission: Boolean = false,
                              backBeforePushAck: Boolean = false) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup().visible()
        val activity = controller.get()
        if (detailKind == 2) activity.setTheme(
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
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
            routeManager(activity).executePendingTransactions()
            assertEquals(1, activity.supportFragmentManager.fragments.size)
            val freshInitial = routeManager(activity).findFragmentByTag("natively:2:9:1")
            assertNotNull(freshInitial)
            if (verifyInitialAndForwardPresentation) assertNull(freshInitial?.enterTransition)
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
        val begunTransactions = mutableSetOf<Long>()

        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") {
                val bytes = ByteBuffer.wrap(requireNotNull(payload)).order(ByteOrder.LITTLE_ENDIAN)
                val tag = bytes.get(2).toInt()
                events.add(tag)
                val transaction = bytes.getLong(23)
                if (tag == 3) begunTransactions.add(transaction)
                // Native transitions can publish clipped viewport metrics after
                // BEGIN. Those updates must not restart preparation readiness.
                if (tag == 2 && transaction == identity.transaction &&
                    transaction !in begunTransactions) {
                    pendingGeneration = bytes.getLong(47)
                }
            } else if (type == "__natively_runtime_frame__") {
                pendingGeneration?.let { generation ->
                    val eventsBeforeValidation = events.size
                    assertTrue(adapter.acceptsControl(NativelyNavigationCommand(2, identity,
                        presentation = incomingPresentation, generation = generation)))
                    assertFalse(adapter.acceptsControl(NativelyNavigationCommand(2, identity,
                        presentation = incomingPresentation, generation = generation + 1)))
                    if (!beginAccepted) {
                        assertTrue(adapter.acceptsControl(NativelyNavigationCommand(3, identity), setOf(incomingPresentation)))
                    }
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
        if (verifyGoAdmission) {
            val store = NativelyNavigationPresentation(3, 3, 30, 0, 0)
            val product = NativelyNavigationPresentation(4, 4, 40, 0, 0)
            val replace = NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 9, 5, 1),
                edits = listOf(
                    NativelyNavigationEdit(0, 0, lifetime = 1, oldPresentation = 1),
                    NativelyNavigationEdit(1, 0, incoming = store),
                ))
            val longer = NativelyNavigationCommand(1, NativelyNavigationIdentity(1, 9, 7, 1),
                edits = replace.edits + NativelyNavigationEdit(1, 1, incoming = product))
            assertEquals(listOf(store), adapter.projectPreparation(replace, { it in setOf(30L, 40L) }, { true }))
            assertEquals(listOf(store, product),
                adapter.projectPreparation(longer, { it in setOf(30L, 40L) }, { true }))
        }
        val homeContent = host.registry.getValue(10)
        val homeParent = homeContent.parent
        val presenter = routeManager(activity).findFragmentByTag("natively:1:9:1")
            as NativelyRouteFragment
        val presenterView = requireNotNull(presenter.view)
        if (verifyInitialAndForwardPresentation) {
            assertNull(presenter.enterTransition)
            assertNull(presenter.returnTransition)
        }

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
        val dialogOptions = if (floatingDialog) {
            NativelySheetOptions.decode(byteArrayOf(0, 0, 0, 0xa0.toByte(), 1), 2)
        } else null
        val detail = NativelyNavigationPresentation(2, 2, 20, if (detailKind == 0) 0 else 1, detailKind, dialogOptions)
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
        if (verifyInitialAndForwardPresentation) {
            val pushed = routeManager(activity).findFragmentByTag("natively:1:9:2")
                as NativelyRouteFragment
            assertNull(pushed.enterTransition)
            assertNull(pushed.returnTransition)
        }
        if (verifyModalPresenter) {
            val modal = routeManager(activity).findFragmentByTag("natively:1:9:2")
                as NativelyRouteFragment
            assertSame(presenter, routeManager(activity).findFragmentByTag("natively:1:9:1"))
            assertSame(presenterView, presenter.view)
            assertNotNull(presenterView.parent)
            assertEquals(View.VISIBLE, presenterView.visibility)
            assertFalse(presenter.isHidden)
            assertSame(homeParent, homeContent.parent)
            assertTrue(modal.isResumed)
            assertTrue(requireNotNull(modal.view).isClickable)
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
                presenterView.importantForAccessibility)
        }
        if (floatingDialog) {
            val wrapper = routeManager(activity).findFragmentByTag("natively:1:9:2") as NativelySheetFragment
            assertTrue(wrapper.requireDialog() is androidx.appcompat.app.AlertDialog)
            assertSame(wrapper.route.requireView(), editor.parent)
        } else if (detailKind == 2) {
            val wrapper = routeManager(activity).findFragmentByTag("natively:1:9:2")
            assertTrue(wrapper is NativelySheetFragment)
            val sheetView = (wrapper as NativelySheetFragment).requireDialog()
                .findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)!!
            assertTrue(com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView).isHideable)
            assertSame(wrapper.requireView(), (editor.parent as View).parent)
            assertTrue("Material must own the sheet surface",
                sheetView.background is com.google.android.material.shape.MaterialShapeDrawable)
            assertNull("The route must not paint over the Material surface", (editor.parent as View).background)
            assertFalse(com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView).skipCollapsed)
        }
        assertSame(homeParent, homeContent.parent)
        if (backBeforePushAck) {
            // ADR-0023 (2026-11-17): the push has settled; Dart has not yet
            // acknowledged it. A system Back now is reported and pops at once.
            val push = identity
            events.clear()
            activity.onBackPressedDispatcher.onBackPressed()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Back events: $events", 1, events.count { it == 1 })
            assertEquals("Back events: $events", 1, events.count { it == 4 })
            assertEquals(0, routeManager(activity).backStackEntryCount)
            // Dart can send both acknowledgements in one batch.
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(
                NativelyNavigationCommand(4, push, outcome = 0, actualRevision = 2),
                NativelyNavigationCommand(4, NativelyNavigationIdentity(1, 9, 2, 2),
                    outcome = 0, actualRevision = 3))))
            assertEquals(2, events.count { it == 5 })
            assertEquals(setOf(10L), adapter.ownedRoots)
            controller.pause().stop().destroy()
            return
        }
        assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 2)))
        assertRootMountRejected(10) // Covered routes retain their native owner.
        assertRootMountRejected(20)

        if (modalAfterDetail) {
            val detailFragment = routeManager(activity).findFragmentByTag("natively:1:9:2")
                as NativelyRouteFragment
            val detailView = requireNotNull(detailFragment.view)
            val detailParent = editor.parent
            events.clear()
            identity = NativelyNavigationIdentity(1, 9, 5, 2)
            incomingPresentation = 3
            beginAccepted = false
            host.registry[30] = View(activity)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(
                NativelyNavigationEdit(1, 2, incoming =
                    NativelyNavigationPresentation(3, 3, 30, 2, 1)))))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 4 })
            assertSame(detailFragment, routeManager(activity).findFragmentByTag("natively:1:9:2"))
            assertSame(detailView, detailFragment.view)
            assertSame(detailParent, editor.parent)
            assertFalse(detailFragment.isHidden)
            assertEquals(View.VISIBLE, detailView.visibility)
            val modal = routeManager(activity).findFragmentByTag("natively:1:9:3")
                as NativelyRouteFragment
            assertTrue(modal.isResumed)
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))

            events.clear()
            identity = NativelyNavigationIdentity(1, 9, 7, 3)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(
                NativelyNavigationEdit(0, 2, lifetime = 3, oldPresentation = 3))))
            assertTrue(begin(NativelyNavigationCommand(3, identity)))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 4 })
            assertSame(detailFragment, routeManager(activity).findFragmentByTag("natively:1:9:2"))
            assertSame(detailView, detailFragment.view)
            assertSame(detailParent, editor.parent)
            assertTrue(detailFragment.isResumed)
            assertNull(routeManager(activity).findFragmentByTag("natively:1:9:3"))
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 4)))

            events.clear()
            identity = NativelyNavigationIdentity(1, 9, 9, 4)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(
                NativelyNavigationEdit(0, 1, lifetime = 2, oldPresentation = 2))))
            assertTrue(begin(NativelyNavigationCommand(3, identity)))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 4 })
            assertSame(presenter, routeManager(activity).findFragmentByTag("natively:1:9:1"))
            assertSame(presenterView, presenter.view)
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 5)))
            host.reset()
            controller.pause().stop().destroy()
            return
        }

        if (retireAfterPush) {
            events.clear()
            val retirement = NativelyNavigationCommand(6, NativelyNavigationIdentity(1, 9, 5, 2))
            if (retireWhileStateSaved) {
                controller.pause().saveInstanceState(android.os.Bundle()).stop()
                assertTrue(activity.supportFragmentManager.isStateSaved)
                assertTrue(routeManager(activity).isStateSaved)
            }
            assertTrue(adapter.retire(retirement))
            if (retireWhileStateSaved) {
                assertEquals(0, events.count { it == 8 })
                assertSame(adapter, host.pageNavigators[9])
                if (destroyWhileRetiring) {
                    controller.destroy()
                    assertTrue(host.pageNavigators.isEmpty())
                    assertEquals(0, events.count { it == 8 })
                    assertFalse(adapter.retire(retirement))
                    return
                }
                controller.restart().start().resume().visible()
            }
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 8 })
            assertTrue(host.pageNavigators.isEmpty())
            assertTrue(activity.supportFragmentManager.fragments.isEmpty())
            assertNull(homeContent.parent)
            assertNull(editor.parent)
            val beforeReplay = events.size
            assertEquals(NativelyWireError.OK, host.applyMutations(navigationBatch(retirement)))
            assertEquals(beforeReplay + 1, events.size)
            assertEquals(8, events.last())
            assertFalse(adapter.retire(retirement.copy(identity = retirement.identity.copy(transaction = 7))))
            controller.pause().stop().destroy()
            return
        }

        if (suffixRemoval) {
            identity = NativelyNavigationIdentity(1, 9, 5, 2)
            incomingPresentation = 3
            beginAccepted = false
            host.registry[30] = View(activity)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(NativelyNavigationEdit(1, 2,
                incoming = NativelyNavigationPresentation(3, 3, 30, 0, 0)))))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertTrue(acknowledge(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 3)))
            val homeFragment = routeManager(activity).findFragmentByTag("natively:1:9:1")
            events.clear()
            identity = NativelyNavigationIdentity(1, 9, 7, 3)
            prepare(NativelyNavigationCommand(1, identity, edits = listOf(
                NativelyNavigationEdit(0, 2, lifetime = 3, oldPresentation = 3),
                NativelyNavigationEdit(0, 1, lifetime = 2, oldPresentation = 2))))
            assertEquals(2, routeManager(activity).backStackEntryCount)
            assertTrue(begin(NativelyNavigationCommand(3, identity)))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals(1, events.count { it == 4 })
            assertEquals(0, routeManager(activity).backStackEntryCount)
            assertSame(homeFragment, routeManager(activity).fragments.single())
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
            assertEquals(2, routeManager(activity).backStackEntryCount)
            events.clear()
            val dispatcher = activity.onBackPressedDispatcher
            dispatcher.onBackPressed()
            // Let FragmentManager accept the first pop, without advancing its
            // native transition to settlement/guard installation.
            routeManager(activity).executePendingTransactions()
            assertEquals(1, routeManager(activity).backStackEntryCount)
            assertEquals(0, events.count { it == 4 })
            dispatcher.onBackPressed()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Second input during accepted transition must not remove another page", 1,
                routeManager(activity).backStackEntryCount)
            assertEquals(1, events.count { it == 4 })
            controller.pause().stop().destroy()
            return
        }

        if (cancelFirst) {
            assertTrue(editor.requestFocus())
            assertTrue("Focus lost before gesture: ${activity.currentFocus}", editor.hasFocus())
            events.clear()
            val detailContent = host.registry.getValue(20)
            val detailParent = detailContent.parent
            val detailFragment = routeManager(activity).findFragmentByTag("natively:1:9:2")
            val dispatcher = activity.onBackPressedDispatcher
            dispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(50))
            dispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(100f, 100f, 0.4f, 0))
            dispatcher.dispatchOnBackCancelled()
            shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
            assertEquals("Cancel events: $events", 1, events.count { it == 4 })
            assertSame(detailParent, detailContent.parent)
            assertSame(detailFragment, routeManager(activity).findFragmentByTag("natively:1:9:2"))
            assertEquals("retained editor", editor.text.toString())
            assertEquals(3, editor.selectionStart)
            assertEquals(8, editor.selectionEnd)
            assertTrue(editor.hasFocus())
            if (overlapBeforeAck) {
                // ADR-0023 (2026-11-17): a settled cancellation leaves Back to the
                // platform before acknowledgement. A Back now is reported and pops.
                events.clear()
                dispatcher.onBackPressed()
                shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(2))
                assertEquals("Back events: $events", 1, events.count { it == 1 })
                assertEquals("Back events: $events", 1, events.count { it == 4 })
                assertEquals(0, routeManager(activity).backStackEntryCount)
                assertTrue(acknowledge(NativelyNavigationCommand(4,
                    NativelyNavigationIdentity(1, 9, 2, 2), outcome = 1, actualRevision = 2)))
                assertTrue(acknowledge(NativelyNavigationCommand(4,
                    NativelyNavigationIdentity(1, 9, 4, 2), outcome = 0, actualRevision = 3)))
                assertEquals(2, events.count { it == 5 })
                assertEquals(setOf(10L), adapter.ownedRoots)
                controller.pause().stop().destroy()
                return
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
                val wrapper = routeManager(activity).findFragmentByTag("natively:1:9:2")
                    as NativelySheetFragment
                wrapper.requireDialog().findViewById<View>(com.google.android.material.R.id.touch_outside)!!.performClick()
            } else if (predictiveCommit) {
                activity.onBackPressedDispatcher.dispatchOnBackStarted(androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
                shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(50))
                activity.onBackPressedDispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(200f, 100f, 0.8f, 0))
                activity.onBackPressedDispatcher.onBackPressed()
            } else {
                activity.onBackPressedDispatcher.onBackPressed()
                if (guardTerminal > 0) {
                    // Commit installs the guard; a gesture starting before
                    // settlement lands on it and must be absorbed to its end.
                    routeManager(activity).executePendingTransactions()
                    activity.onBackPressedDispatcher.dispatchOnBackStarted(
                        androidx.activity.BackEventCompat(0f, 100f, 0f, 0))
                }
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
        if (detailKind == 2) assertNull(routeManager(activity).findFragmentByTag("natively:1:9:2"))
        assertSame(homeParent, homeContent.parent)
        if (verifyModalPresenter) {
            assertSame(presenter, routeManager(activity).findFragmentByTag("natively:1:9:1"))
            assertSame(presenterView, presenter.view)
            assertEquals(View.VISIBLE, presenterView.visibility)
            assertFalse(presenter.isHidden)
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_AUTO,
                presenterView.importantForAccessibility)
            assertNull(routeManager(activity).findFragmentByTag("natively:1:9:2"))
        }
        assertNull(host.registry.getValue(20).parent)
        assertEquals(setOf(10L, 20L), adapter.ownedRoots)
        if (guardTerminal >= 0) {
            val dispatcher = activity.onBackPressedDispatcher
            // ADR-0023 (2026-11-17): settlement hands Back to the platform before
            // acknowledgement. Only a gesture that started on the guard before
            // settlement is still absorbed, until it ends.
            assertEquals(guardTerminal > 0, dispatcher.hasEnabledCallbacks())
            assertEquals(0, routeManager(activity).backStackEntryCount)
            if (guardTerminal == 3) {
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
                val before = events.toList()
                dispatcher.dispatchOnBackProgressed(androidx.activity.BackEventCompat(100f, 100f, 0.5f, 0))
                if (guardTerminal == 1) dispatcher.onBackPressed() else dispatcher.dispatchOnBackCancelled()
                assertEquals(before, events)
                assertFalse(dispatcher.hasEnabledCallbacks())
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
        if (guardTerminal >= 0) assertFalse(activity.onBackPressedDispatcher.hasEnabledCallbacks())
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
        routeManager(activity).executePendingTransactions()
        assertTrue(routeManager(activity).findFragmentByTag("natively:1:9:1") is NativelyRouteFragment)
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

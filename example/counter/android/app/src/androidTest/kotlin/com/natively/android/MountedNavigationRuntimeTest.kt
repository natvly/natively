package com.natively.android

import android.content.Intent
import android.net.Uri
import android.view.Choreographer
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.CopyOnWriteArrayList

/** Actual runApp -> mutation ABI -> FragmentManager path; no native fixture adapter. */
class MountedNavigationRuntimeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    private fun publicationStageWithoutMutations(
        epoch: Long,
        boundaryId: Long,
        publicationId: Long,
        generation: Long,
        candidateId: Long,
        revision: Long,
        required: NativelyCommand.PublicationRequiredPresentation,
    ): ByteBuffer = ByteBuffer.allocate(112).order(ByteOrder.LITTLE_ENDIAN).apply {
        putInt(NativelyWireDecoder.MAGIC)
        putInt(NativelyWireDecoder.ABI_VERSION)
        putInt(1)
        putInt(96)
        put(0x0d)
        put(2)
        putInt(90)
        putLong(epoch)
        putLong(boundaryId)
        putLong(publicationId)
        putLong(generation)
        putLong(candidateId)
        putLong(revision)
        putShort(1)
        putLong(required.navigatorNodeId)
        putLong(required.presentationId)
        putLong(required.contentRootId)
        putLong(required.metricsGeneration)
        putInt(0)
        putInt(0)
        flip()
    }

    private fun publicationPublishWithoutMutations(
        epoch: Long,
        boundaryId: Long,
        publicationId: Long,
        generation: Long,
        candidateId: Long,
        revision: Long,
    ): ByteBuffer = ByteBuffer.allocate(78).order(ByteOrder.LITTLE_ENDIAN).apply {
        putInt(NativelyWireDecoder.MAGIC)
        putInt(NativelyWireDecoder.ABI_VERSION)
        putInt(1)
        putInt(62)
        put(0x0d)
        put(3)
        putInt(56)
        putLong(epoch)
        putLong(boundaryId)
        putLong(publicationId)
        putLong(generation)
        putLong(candidateId)
        putLong(revision)
        putInt(0)
        putInt(0)
        flip()
    }

    private fun publicationQueryStatus(event: ByteArray): ByteBuffer =
        ByteBuffer.allocate(62).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(1)
            putInt(46)
            put(0x0d)
            put(5)
            putInt(40)
            put(event, 7, 40)
            flip()
        }

    private fun scopeFragments(activity: MainActivity): List<androidx.fragment.app.Fragment> =
        activity.supportFragmentManager.fragments
            .filterIsInstance<NativelyNavigatorOwnerFragment>()
            .flatMap { it.childFragmentManager.fragments }

    private fun awaitCondition(message: String, condition: () -> Boolean) {
        val ready = CountDownLatch(1)
        instrumentation.runOnMainSync {
            Choreographer.getInstance().postFrameCallback(object : Choreographer.FrameCallback {
                private var remaining = 1200
                override fun doFrame(time: Long) {
                    if (condition()) ready.countDown()
                    else if (--remaining > 0) Choreographer.getInstance().postFrameCallback(this)
                }
            })
        }
        val completed = ready.await(25, TimeUnit.SECONDS)
        if (!completed) instrumentation.runOnMainSync {
            android.util.Log.e("MountedNavigationTest", NativelyAndroidHost.shared.registry.entries.joinToString {
                "${it.key}:${it.value.javaClass.simpleName} ${it.value.width}x${it.value.height} " +
                    "text=${(it.value as? android.widget.TextView)?.text} parent=${it.value.parent}"
            })
        }
        assertTrue(message, completed)
    }

    @Test fun retiringFocusedEditorReleasesExactNativeOwnership() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRetiringEditorCleanup") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun editor(owner: String) = host.registry.values.filterIsInstance<NativelyEditText>()
            .firstOrNull { it.text.toString().startsWith("$owner retained") }
        val releases = mutableListOf<Long>()
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        try {
            awaitCondition("A and B root routes committed") {
                host.pageNavigators.size == 2 && button("Push A detail")?.isShown == true &&
                    button("Push B detail")?.isShown == true &&
                    host.pageNavigators.values.all {
                        it.isIdle && it.committedRouteCount == 1
                    }
            }
            instrumentation.runOnMainSync { assertTrue(button("Push A detail")!!.performClick()) }
            awaitCondition("A detail editor committed") { editor("A")?.isShown == true }

            val aEditor = editor("A")!!
            val aNodeId = aEditor.nodeId!!
            val aOwner = host.pageNavigators.values.single { navigation ->
                navigation.ownerFragment.view?.let { root ->
                    generateSequence(aEditor as View?) { it.parent as? View }.any { it === root }
                } == true
            }
            val bOwner = host.pageNavigators.values.single { it !== aOwner }
            awaitCondition("A detail transition committed before editor input") {
                aOwner.isIdle && aOwner.committedRouteCount == 2 &&
                    aEditor.isShown && aEditor.isAttachedToWindow
            }
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8)
                        releases.add(node)
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
            }
            val location = IntArray(2)
            instrumentation.runOnMainSync { aEditor.getLocationOnScreen(location) }
            android.util.Log.i("MountedNavigationTest",
                "READY editor-focus x=${location[0] + aEditor.width / 2} " +
                    "y=${location[1] + aEditor.height / 2}")
            awaitCondition("A editor receives framework-owned focus") {
                editor("A")?.hasFocus() == true
            }
            assertSame("Focus must retain the mounted native editor", aEditor, editor("A"))
            instrumentation.runOnMainSync { assertTrue(button("Remove A")!!.performClick()) }

            awaitCondition("A terminal release removes the editor and clears focus") {
                releases.count { it == aOwner.navigatorNodeId } == 1 &&
                    host.registry[aNodeId] == null && aEditor.nodeId == null &&
                    aEditor.host == null && !aEditor.isAttachedToWindow &&
                    !aEditor.hasFocus() &&
                    host.registeredEvents.none { it.nodeId == aNodeId } &&
                    button("Recreate A")?.isShown == true &&
                    button("Push B detail")?.isShown == true
            }
            assertEquals(listOf(aOwner.navigatorNodeId), releases)
            assertEquals(-1, host.triggerEvent(aNodeId, "onChanged"))
            assertSame(bOwner, host.pageNavigators.values.single())
            instrumentation.runOnMainSync { assertTrue(button("Push B detail")!!.performClick()) }
            awaitCondition("B editor mounts after A terminal release") {
                editor("B")?.isShown == true && button("Pop B detail")?.isShown == true &&
                    host.pageNavigators.values.single().isIdle &&
                    host.pageNavigators.values.single().committedRouteCount == 2
            }
            assertTrue(editor("B")!!.isAttachedToWindow)
            instrumentation.runOnMainSync { assertTrue(button("Pop B detail")!!.performClick()) }
            awaitCondition("B route remains usable after A editor cleanup") {
                button("Push B detail")?.isShown == true &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString().contains("B result: done") }
            }
        } finally {
            instrumentation.runOnMainSync {
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun recreatedNavigatorStagesDrawableWithoutPublishing() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedPublicationStage") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun label(title: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .firstOrNull { it !is Button && it.text.toString() == title }
        val drawable = AtomicReference<ByteArray?>()
        val publicationEvents = CopyOnWriteArrayList<ByteArray>()
        val metrics = CopyOnWriteArrayList<ByteArray>()
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        try {
            awaitCondition("A and B initial routes committed") {
                button("Remove A")?.isShown == true &&
                    button("Push A detail")?.isShown == true &&
                    button("Push B detail")?.isShown == true &&
                    host.pageNavigators.size == 2 &&
                    host.pageNavigators.values.all { it.isIdle && it.committedRouteCount == 1 }
            }
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "publication" && bytes?.getOrNull(2)?.toInt() == 1) {
                        val copy = bytes.copyOf()
                        drawable.set(copy)
                        publicationEvents.add(copy)
                    }
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 2)
                        metrics.add(bytes.copyOf())
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                assertTrue(button("Remove A")!!.performClick())
            }
            awaitCondition("old A projection is visible after logical removal") {
                button("Recreate A")?.isShown == true &&
                    label("A retired")?.isShown == true &&
                    host.pageNavigators.size == 1 &&
                    button("Push B detail")?.isShown == true
            }
            val oldProjection = label("A retired")!!
            val b = host.pageNavigators.values.single()

            instrumentation.runOnMainSync { assertTrue(button("Recreate A")!!.performClick()) }
            awaitCondition("native candidate records current-stage DRAWABLE") {
                drawable.get() != null
            }
            val event = ByteBuffer.wrap(drawable.get()!!).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(60, event.limit())
            assertEquals(1, event.get(2).toInt())
            assertEquals(2, event.get(55).toInt())
            val epoch = event.getLong(7)
            val boundaryId = event.getLong(15)
            val publicationId = event.getLong(23)
            val expectedGeneration = event.getLong(31)
            val candidateId = event.getLong(39)
            val revision = event.getLong(47)
            assertEquals(host.navigationEpoch, epoch)
            assertTrue(boundaryId > 0)
            assertTrue(publicationId > 0)
            assertEquals(0L, expectedGeneration)
            assertTrue(revision > 0)
            val boundary = host.registry[boundaryId] as ViewGroup
            val oldRoot = generateSequence(oldProjection as View?) { it.parent as? View }
                .first { it.parent === boundary }
            val oldFrame = listOf(oldRoot.left, oldRoot.top, oldRoot.width, oldRoot.height)
            assertSame(boundary, host.registry[boundaryId])

            val candidate = host.registry[candidateId] as ViewGroup
            val compartment = candidate.parent as ViewGroup
            assertSame(boundary, compartment.parent)
            assertEquals(View.INVISIBLE, compartment.visibility)
            assertEquals(ViewGroup.FOCUS_BLOCK_DESCENDANTS, compartment.descendantFocusability)
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
                compartment.importantForAccessibility)
            assertFalse(candidate.hasFocus())
            assertFalse(candidate.isShown)
            assertTrue(candidate.isAttachedToWindow)
            assertTrue(candidate.left >= 0)
            assertTrue(candidate.top >= 0)
            assertTrue(candidate.width > 0)
            assertTrue(candidate.height > 0)
            assertTrue(candidate.right <= boundary.width)
            assertTrue(candidate.bottom <= boundary.height)
            assertEquals(oldFrame, listOf(oldRoot.left, oldRoot.top, oldRoot.width, oldRoot.height))
            assertSame(oldProjection, label("A retired"))
            assertTrue(oldProjection.isShown)
            val stagedButton = host.registry.entries.firstOrNull {
                (it.value as? Button)?.text?.toString() == "Push A detail"
            }
            assertNotNull(stagedButton)
            assertFalse(stagedButton!!.value.isShown)
            assertFalse(stagedButton.value.requestFocus())
            assertEquals(-1, host.triggerEvent(stagedButton.key, "onTap"))
            assertEquals(1, host.pageNavigators.values.count { it === b })
            val staged = host.pageNavigators.values.single { it !== b }
            assertEquals(candidateId, staged.navigatorNodeId)
            assertTrue(staged.ownerFragment.isAdded)
            assertTrue(staged.ownerFragment.requireView().isAttachedToWindow)
            assertEquals(1f, staged.ownerFragment.requireView().alpha)
            assertEquals(0, staged.committedRouteCount)
            assertEquals(1, staged.ownedRoots.size)
            val contentId = staged.ownedRoots.single()
            assertTrue(host.registry[contentId]?.isAttachedToWindow == true)
            val routeMetrics = metrics.firstOrNull { packet ->
                val data = ByteBuffer.wrap(packet).order(ByteOrder.LITTLE_ENDIAN)
                data.getLong(15) == candidateId && data.getLong(47) > 0
            }
            assertNotNull(routeMetrics)
            val metricsData = ByteBuffer.wrap(routeMetrics!!).order(ByteOrder.LITTLE_ENDIAN)
            val required = NativelyCommand.PublicationRequiredPresentation(
                candidateId, metricsData.getLong(39), contentId, metricsData.getLong(47))
            assertTrue(staged.isStagedDrawable(required))
            assertNotSame(staged.ownerFragment,
                activity.supportFragmentManager.primaryNavigationFragment)

            instrumentation.runOnMainSync {
                assertEquals(NativelyWireError.OK, host.applyMutations(
                    publicationStageWithoutMutations(epoch, boundaryId, publicationId,
                        expectedGeneration, candidateId, revision + 1,
                        required.copy(metricsGeneration = required.metricsGeneration + 1))))
            }

            instrumentation.runOnMainSync { assertTrue(button("Push B detail")!!.performClick()) }
            awaitCondition("B pushes while candidate remains unpublished") {
                button("Pop B detail")?.isShown == true && b.committedRouteCount == 2
            }
            assertEquals(listOf(revision), publicationEvents.map {
                ByteBuffer.wrap(it).order(ByteOrder.LITTLE_ENDIAN).getLong(47)
            })
            instrumentation.runOnMainSync {
                assertEquals(NativelyWireError.OK, host.applyMutations(
                    publicationStageWithoutMutations(epoch, boundaryId, publicationId,
                        expectedGeneration, candidateId, revision + 2, required)))
            }
            awaitCondition("current readiness can prove revised DRAWABLE") {
                publicationEvents.any {
                    ByteBuffer.wrap(it).order(ByteOrder.LITTLE_ENDIAN).getLong(47) == revision + 2
                }
            }
            assertSame(candidate, host.registry[candidateId])
            assertTrue(oldProjection.isShown)
            assertFalse(candidate.isShown)
            assertSame(b.ownerFragment, activity.supportFragmentManager.primaryNavigationFragment)
            val bEditor = host.registry.values.filterIsInstance<android.widget.EditText>()
                .firstOrNull { it.isShown }
            assertNotNull(bEditor)
            instrumentation.runOnMainSync { assertTrue(bEditor!!.requestFocus()) }
            assertTrue(bEditor!!.hasFocus())
            assertFalse(candidate.hasFocus())
        } finally {
            instrumentation.runOnMainSync {
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun recreatedNavigatorPublishesStagedObjectsWithoutEmptyTraversal() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedPublicationPublish") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun label(title: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .firstOrNull { it !is Button && it.text.toString() == title }

        val drawable = AtomicReference<ByteArray?>()
        val published = AtomicReference<ByteArray?>()
        val preDrawStates = CopyOnWriteArrayList<Pair<Boolean, Boolean>>()
        val negativePublish = AtomicReference<NativelyWireError?>()
        val droppedPublished = AtomicReference<ByteArray?>()
        var dropNextPublished = false
        var candidateView: View? = null
        var candidateButton: Button? = null
        var candidateContentRootId = 0L
        var candidateContentView: View? = null
        var candidateOwner: androidx.fragment.app.Fragment? = null
        var candidateRoute: androidx.fragment.app.Fragment? = null
        var candidateNodeId = 0L
        var oldProjection: View? = null
        var bOwner: androidx.fragment.app.Fragment? = null
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        var drawObserver: android.view.ViewTreeObserver.OnPreDrawListener? = null
        try {
            awaitCondition("A and B initial routes committed") {
                button("Remove A")?.isShown == true &&
                    button("Push A detail")?.isShown == true &&
                    button("Push B detail")?.isShown == true &&
                    host.pageNavigators.size == 2
            }
            instrumentation.runOnMainSync { assertTrue(button("Remove A")!!.performClick()) }
            awaitCondition("old A projection remains visible") {
                button("Recreate A")?.isShown == true && label("A retired")?.isShown == true
            }
            instrumentation.runOnMainSync {
                oldProjection = label("A retired")!!
                bOwner = host.pageNavigators.values.single().ownerFragment
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = observer@{ node, name, bytes ->
                    if (name == "publication" && bytes != null) {
                        when (bytes.getOrNull(2)?.toInt()) {
                            1 -> {
                                drawable.set(bytes.copyOf())
                                val identity = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
                                candidateNodeId = identity.getLong(39)
                                candidateView = host.registry[candidateNodeId]
                                candidateButton = button("Push A detail")
                                val staged = host.pageNavigators[candidateNodeId]
                                candidateOwner = staged?.ownerFragment
                                val routes = staged?.ownerFragment?.childFragmentManager
                                    ?.fragments?.filterIsInstance<NativelyRouteFragment>().orEmpty()
                                assertEquals("candidate staged route count: ${routes.map { it.observedPresentation }}",
                                    1, routes.size)
                                candidateRoute = routes.single()
                                candidateContentRootId = candidateRoute!!.observedPresentation!!.root
                                candidateContentView = host.registry[candidateContentRootId]

                                val candidate = candidateView!!
                                candidate.offsetLeftAndRight(1)
                                negativePublish.set(host.applyMutations(
                                    publicationPublishWithoutMutations(
                                        identity.getLong(7), identity.getLong(15),
                                        identity.getLong(23), identity.getLong(31),
                                        candidateNodeId, identity.getLong(47))))
                                assertTrue(oldProjection!!.isShown)
                                candidate.offsetLeftAndRight(-1)
                            }
                            2 -> {
                                published.set(bytes.copyOf())
                                if (dropNextPublished) {
                                    dropNextPublished = false
                                    droppedPublished.set(bytes.copyOf())
                                    return@observer
                                }
                            }
                        }
                    }
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                drawObserver = android.view.ViewTreeObserver.OnPreDrawListener {
                    preDrawStates.add(Pair(oldProjection?.isShown == true,
                        candidateButton?.isShown == true))
                    true
                }
                activity.window.decorView.viewTreeObserver.addOnPreDrawListener(drawObserver)
                assertTrue(button("Recreate A")!!.performClick())
            }

            awaitCondition("exact native PUBLISHED evidence and committed new A") {
                published.get() != null && button("Push A detail")?.isShown == true &&
                    host.pageNavigators[candidateNodeId]?.committedRouteCount == 1
            }
            val drawableBytes = drawable.get()!!
            val publishedBytes = published.get()!!
            assertEquals(NativelyWireError.PUBLICATION_NOT_DRAWABLE, negativePublish.get())
            assertArrayEquals(drawableBytes.copyOfRange(7, 55),
                publishedBytes.copyOfRange(7, 55))
            assertEquals(2, publishedBytes[2].toInt())
            assertEquals(4, publishedBytes[55].toInt())
            assertNotNull(candidateView)
            assertSame(candidateView, host.registry[candidateNodeId])
            assertSame(candidateButton, button("Push A detail"))
            assertTrue(candidateContentRootId > 0L)
            assertSame(candidateContentView, host.registry[candidateContentRootId])
            val owner = host.pageNavigators[candidateNodeId]!!.ownerFragment
            assertSame(candidateOwner, owner)
            assertSame(candidateRoute,
                owner.childFragmentManager.fragments.filterIsInstance<NativelyRouteFragment>()
                    .single())
            assertTrue(candidateView?.isShown == true)
            assertEquals(1f, owner.requireView().alpha)
            assertTrue(candidateButton?.isShown == true)
            assertNotEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
                candidateView?.importantForAccessibility)
            assertFalse(oldProjection!!.isAttachedToWindow)
            assertTrue(host.pageNavigators.values.any { it.ownerFragment === bOwner })
            assertTrue(bOwner?.isAdded == true)
            assertTrue(preDrawStates.isNotEmpty())
            assertTrue("An eligible draw traversed an empty A slot: $preDrawStates",
                preDrawStates.all { it.first || it.second })

            instrumentation.runOnMainSync { assertTrue(button("Push A detail")!!.performClick()) }
            awaitCondition("published A accepts a route push") {
                button("Pop A detail")?.isShown == true &&
                    host.pageNavigators[candidateNodeId]?.committedRouteCount == 2
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop A detail")!!.performClick()) }
            awaitCondition("published A route pop settles") {
                button("Push A detail")?.isShown == true &&
                    host.pageNavigators[candidateNodeId]?.committedRouteCount == 1
            }
            instrumentation.runOnMainSync { assertTrue(button("Push B detail")!!.performClick()) }
            awaitCondition("B still pushes after A publication") {
                button("Pop B detail")?.isShown == true &&
                    host.pageNavigators.values.any {
                        it.ownerFragment === bOwner && it.committedRouteCount == 2
                    }
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop B detail")!!.performClick()) }
            awaitCondition("B result settles after A publication") {
                button("Push B detail")?.isShown == true &&
                    host.pageNavigators.values.any {
                        it.ownerFragment === bOwner && it.committedRouteCount == 1
                    }
            }

            val firstCandidateId = candidateNodeId
            instrumentation.runOnMainSync { assertTrue(button("Remove A")!!.performClick()) }
            awaitCondition("A can retire a second time") {
                button("Recreate A")?.isShown == true && label("A retired")?.isShown == true
            }
            instrumentation.runOnMainSync {
                oldProjection = label("A retired")!!
                published.set(null)
                drawable.set(null)
                negativePublish.set(null)
                dropNextPublished = true
                assertTrue(button("Recreate A")!!.performClick())
            }
            awaitCondition("second PUBLISHED was dropped before Dart delivery") {
                droppedPublished.get() != null
            }
            instrumentation.runOnMainSync {
                val missing = droppedPublished.get()!!
                val replayed = CopyOnWriteArrayList<ByteArray>()
                val forwarding = host.eventDispatcher
                host.eventDispatcher = { node, name, bytes ->
                    if (name == "publication" && bytes != null) replayed.add(bytes.copyOf())
                    forwarding?.invoke(node, name, bytes)
                }
                assertEquals(NativelyWireError.OK,
                    host.applyMutations(publicationQueryStatus(missing)))
                assertEquals(listOf(5, 2), replayed.map { it[2].toInt() })
                assertArrayEquals(missing, replayed.last())
                host.eventDispatcher = forwarding
            }
            awaitCondition("second A lifetime publishes") {
                published.get() != null && candidateNodeId != firstCandidateId &&
                    button("Push A detail")?.isShown == true &&
                    host.pageNavigators[candidateNodeId]?.committedRouteCount == 1
            }
            assertEquals(NativelyWireError.PUBLICATION_NOT_DRAWABLE, negativePublish.get())
            assertTrue(host.pageNavigators.values.any { it.ownerFragment === bOwner })
        } finally {
            instrumentation.runOnMainSync {
                drawObserver?.let { activity.window.decorView.viewTreeObserver.removeOnPreDrawListener(it) }
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun activityRestorationRebuildsOnlyCurrentNavigatorOwners() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRetirementRecreation") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun owners(): List<NativelyNavigatorOwnerFragment> =
            NativelyAndroidHost.shared.context.let { context ->
                (context as MainActivity).supportFragmentManager.fragments
                    .filterIsInstance<NativelyNavigatorOwnerFragment>()
            }
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        try {
            awaitCondition("A and B mounted before recreation") {
                NativelyAndroidHost.shared.pageNavigators.size == 2 && owners().size == 2 &&
                    button("Push B detail")?.isShown == true
            }
            val oldEpoch = NativelyAndroidHost.shared.navigationEpoch
            instrumentation.runOnMainSync { activity.recreate() }
            awaitCondition("only fresh A and B owners after restoration") {
                val host = NativelyAndroidHost.shared
                val current = host.context as? MainActivity
                current?.lifecycle?.currentState?.isAtLeast(
                    androidx.lifecycle.Lifecycle.State.RESUMED) == true &&
                    !current.supportFragmentManager.isStateSaved &&
                    host.navigationEpoch > oldEpoch && host.pageNavigators.size == 2 &&
                    owners().size == 2 && owners().all {
                        it.savedSessionIdentity?.first == host.navigationEpoch &&
                            it in host.pageNavigators.values.map { adapter -> adapter.ownerFragment }
                    } && host.pageNavigators.values.all {
                        it.isIdle && it.committedRouteCount == 1
                    } &&
                    button("Push B detail")?.isShown == true
            }
            instrumentation.runOnMainSync { assertTrue(button("Push B detail")!!.performClick()) }
            awaitCondition("B detail committed after restoration") {
                button("Pop B detail")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.any {
                        it.isIdle && it.committedRouteCount == 2
                    }
            }
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("Back returns B to root once") {
                button("Push B detail")?.isShown == true &&
                    NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString().contains("B result: null") }
            }
        } finally {
            instrumentation.runOnMainSync {
                (NativelyAndroidHost.shared.context as? MainActivity)?.finish()
            }
        }
    }

    @Test fun overlayRoutePushPop() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedOverlay") == "true")
        val sheet = InstrumentationRegistry.getArguments().getString("sheet") == "true"
        val nativeOutside = sheet && InstrumentationRegistry.getArguments().getString("nativeOutside") == "true"
        val nativeBack = InstrumentationRegistry.getArguments().getString("nativeBack") == "true"
        val nativeAccessibility = sheet &&
            InstrumentationRegistry.getArguments().getString("nativeAccessibility") == "true"
        val nativeDrag = sheet &&
            InstrumentationRegistry.getArguments().getString("nativeDrag") == "true"
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        try {
            awaitCondition("first route is committed") {
                button("Push details")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.let {
                        it.ownedRoots.size == 1 && it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("overlay route is presented") {
                button("Pop details")?.isShown == true &&
                    scopeFragments(activity).any {
                        if (sheet) it is NativelySheetFragment else it is NativelyRouteFragment && it.tag?.endsWith(":2") == true
                    } && NativelyAndroidHost.shared.pageNavigators.values.single().let {
                        it.ownedRoots.size == 2 && it.isIdle && it.committedRouteCount == 2
                    }
            }
            if (nativeDrag) {
                var x = 0f
                var startY = 0f
                var endY = 0f
                instrumentation.runOnMainSync {
                    val wrapper = scopeFragments(activity)
                        .filterIsInstance<NativelySheetFragment>().single()
                    val root = wrapper.requireView() as android.view.ViewGroup
                    val sheetView = root.getChildAt(1)
                    val origin = IntArray(2)
                    root.getLocationOnScreen(origin)
                    x = origin[0] + root.width / 2f
                    startY = origin[1] + sheetView.top + 32f
                    endY = origin[1] + root.height - 12f
                }
                val down = android.os.SystemClock.uptimeMillis()
                fun touch(action: Int, y: Float) {
                    val event = android.view.MotionEvent.obtain(
                        down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
                touch(android.view.MotionEvent.ACTION_DOWN, startY)
                for (step in 1..18) {
                    touch(android.view.MotionEvent.ACTION_MOVE,
                        startY + (endY - startY) * step / 18f)
                    android.os.SystemClock.sleep(12)
                }
                touch(android.view.MotionEvent.ACTION_UP, endY)
            } else if (nativeAccessibility) instrumentation.runOnMainSync {
                val wrapper = scopeFragments(activity)
                    .filterIsInstance<NativelySheetFragment>().single()
                val sheetView = (wrapper.requireView() as android.view.ViewGroup).getChildAt(1)
                assertTrue(sheetView.performAccessibilityAction(
                    android.view.accessibility.AccessibilityNodeInfo.ACTION_DISMISS, null))
            } else if (nativeOutside) {
                var x = 0f
                var y = 0f
                instrumentation.runOnMainSync {
                    val wrapper = scopeFragments(activity).filterIsInstance<NativelySheetFragment>().single()
                    val root = wrapper.requireView() as android.view.ViewGroup
                    val sheetView = root.getChildAt(1)
                    assertTrue("Native scrim must have a visible tap region", sheetView.top > 20)
                    val origin = IntArray(2)
                    root.getLocationOnScreen(origin)
                    x = origin[0] + root.width / 2f
                    y = origin[1] + sheetView.top / 2f
                }
                val down = android.os.SystemClock.uptimeMillis()
                for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                    val event = android.view.MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
            } else if (nativeBack) {
                instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            } else instrumentation.runOnMainSync {
                assertTrue(button("Pop details")!!.performClick())
            }
            awaitCondition("overlay route is released exactly once") {
                button(if (nativeOutside || nativeAccessibility || nativeDrag || nativeBack) "Push details" else "Push again (done)") === home && home.isShown &&
                    button("Pop details") == null &&
                    scopeFragments(activity).none { it is NativelySheetFragment } &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun publicRouterPresentationUsesNativeOverlays() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("publicRouterPresentation") == "true")

        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }

        try {
            awaitCondition("public Router home committed") {
                button("Present modal")?.isShown == true &&
                    button("Present sheet")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }

            for ((title, sheet) in listOf("Present modal" to false, "Present sheet" to true)) {
                instrumentation.runOnMainSync { assertTrue(button(title)!!.performClick()) }
                awaitCondition("public Router native overlay committed: $title") {
                    button("Dismiss with result")?.isShown == true &&
                        scopeFragments(activity).any {
                            if (sheet) it is NativelySheetFragment
                            else it is NativelyRouteFragment && it.tag?.endsWith(":2") == true
                        } &&
                        host.pageNavigators.values.single().let {
                            it.committedRouteCount == 2 && it.isIdle
                        }
                }

                instrumentation.runOnMainSync {
                    assertTrue(button("Dismiss with result")!!.performClick())
                }
                awaitCondition("public Router overlay result settled: $title") {
                    button(title)?.isShown == true &&
                        scopeFragments(activity).none { it is NativelySheetFragment } &&
                        host.registry.values.filterIsInstance<android.widget.TextView>().any {
                            it.text.toString() == "Overlay result: done"
                        } &&
                        host.pageNavigators.values.single().let {
                            it.committedRouteCount == 1 && it.isIdle
                        }
                }
            }

            instrumentation.runOnMainSync {
                assertTrue(button("Present sheet")!!.performClick())
            }
            awaitCondition("public Router sheet ready for native Back") {
                button("Dismiss with result")?.isShown == true &&
                    scopeFragments(activity).any { it is NativelySheetFragment }
            }
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("native sheet dismissal settles public route once") {
                button("Present sheet")?.isShown == true &&
                    scopeFragments(activity).none { it is NativelySheetFragment } &&
                    host.registry.values.filterIsInstance<android.widget.TextView>().any {
                        it.text.toString() == "Overlay result: none"
                    } &&
                    host.pageNavigators.values.single().let {
                        it.committedRouteCount == 1 && it.isIdle
                    }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun publicRouterPolicyUsesNativePagesAndRefresh() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("publicRouterPolicy") == "true")

        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun visibleLabel(title: String) = host.registry.values
            .filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == title && it.isShown }
        fun onePage() = host.pageNavigators.values.singleOrNull()?.let {
            it.committedRouteCount == 1 && it.isIdle
        } == true
        fun twoPages() = host.pageNavigators.values.singleOrNull()?.let {
            it.committedRouteCount == 2 && it.isIdle
        } == true

        try {
            awaitCondition("policy Home committed") {
                button("Open protected account")?.isShown == true && onePage()
            }
            val home = button("Open protected account")!!

            instrumentation.runOnMainSync {
                assertTrue(button("Open async premium")!!.performClick())
            }
            instrumentation.waitForIdleSync()
            assertTrue(onePage())
            assertFalse(visibleLabel("Policy premium"))

            instrumentation.runOnMainSync {
                assertTrue(button("Approve async premium")!!.performClick())
            }
            try {
                awaitCondition("async guard admits Premium and native Buy sheet") {
                    visibleLabel("You Need to Pay for Premium") &&
                        host.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == 3 && it.isIdle
                        } == true
                }
            } catch (failure: AssertionError) {
                val labels = host.registry.values.filterIsInstance<android.widget.TextView>()
                    .map { "${it.text}:${it.isShown}" }
                val navigator = host.pageNavigators.values.singleOrNull()
                throw AssertionError(
                    "Buy did not appear: labels=$labels routes=${navigator?.committedRouteCount} " +
                        "idle=${navigator?.isIdle} fragments=" +
                        "${navigator?.ownerFragment?.childFragmentManager?.fragments}", failure)
            }
            assertTrue(host.pageNavigators.values.single().ownerFragment.childFragmentManager
                .fragments.any { it is NativelySheetFragment && it.isAdded })
            instrumentation.runOnMainSync {
                assertTrue(button("Dismiss buy")!!.performClick())
            }
            try {
                awaitCondition("Buy dismissal restores interactive Premium") {
                    visibleLabel("Policy premium") &&
                        button("Open buy from premium")?.isShown == true && twoPages()
                }
            } catch (failure: AssertionError) {
                val navigator = host.pageNavigators.values.singleOrNull()
                val labels = host.registry.values.filterIsInstance<android.widget.TextView>()
                    .map { "${it.text}:${it.isShown}" }
                throw AssertionError(
                    "Buy dismissal state: labels=$labels routes=${navigator?.committedRouteCount} " +
                        "idle=${navigator?.isIdle} fragments=" +
                        "${navigator?.ownerFragment?.childFragmentManager?.fragments}", failure)
            }
            instrumentation.runOnMainSync {
                assertTrue(button("Open buy from premium")!!.performClick())
            }
            awaitCondition("retained Premium presents native Buy sheet") {
                visibleLabel("You Need to Pay for Premium") &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 3 && it.isIdle
                    } == true
            }
            assertTrue(host.pageNavigators.values.single().ownerFragment.childFragmentManager
                .fragments.any { it is NativelySheetFragment && it.isAdded })
            instrumentation.runOnMainSync {
                assertTrue(button("Dismiss buy")!!.performClick())
            }
            awaitCondition("second Buy dismissal restores Premium input") {
                visibleLabel("Policy premium") && button("Pop premium")?.isShown == true &&
                    twoPages()
            }
            instrumentation.runOnMainSync {
                assertTrue(button("Pop premium")!!.performClick())
            }
            try {
                awaitCondition("Premium returns to retained Home") {
                    home.isShown && button("Open protected account") === home && onePage()
                }
            } catch (failure: AssertionError) {
                val navigator = host.pageNavigators.values.singleOrNull()
                val labels = host.registry.values.filterIsInstance<android.widget.TextView>()
                    .map { "${it.text}:${it.isShown}" }
                throw AssertionError(
                    "Premium pop state: labels=$labels routes=${navigator?.committedRouteCount} " +
                        "idle=${navigator?.isIdle} fragments=" +
                        "${navigator?.ownerFragment?.childFragmentManager?.fragments}", failure)
            }

            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("guard redirects to native Login") {
                visibleLabel("Policy login") && twoPages()
            }
            assertFalse(visibleLabel("Policy account"))
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("native Back dismisses redirected Login") {
                home.isShown && button("Open protected account") === home &&
                    visibleLabel("Account result: none") && onePage()
            }

            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("second redirect Login committed") {
                visibleLabel("Policy login") && twoPages()
            }
            instrumentation.runOnMainSync {
                assertTrue(button("Sign in")!!.performClick())
            }
            awaitCondition("continuation replaces Login with Account") {
                visibleLabel("Policy account") && !visibleLabel("Policy login") &&
                    button("Open protected account") === home && twoPages()
            }

            instrumentation.runOnMainSync {
                assertTrue(button("Complete account")!!.performClick())
            }
            awaitCondition("original typed caller receives Account result") {
                home.isShown && visibleLabel("Account result: approved") && onePage()
            }

            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("direct Account navigation remains available") {
                visibleLabel("Policy account") && twoPages()
            }
            instrumentation.runOnMainSync {
                assertTrue(button("Sign out")!!.performClick())
            }
            awaitCondition("reactive refresh redirects Account to Login") {
                visibleLabel("Policy login") && !visibleLabel("Policy account") &&
                    host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun recreatedRouterActivityDoesNotReplaySavedLink() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("routerRecreationIngress") == "true")
        val link = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerWarmLink")) {
            "Router recreation test requires a verified HTTPS routerWarmLink"
        }
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(link))
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val first = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        val firstHost = NativelyAndroidHost.shared
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title && it.isShown }

        try {
            awaitCondition("initial cold link commits Product 100") {
                button("Pop with result") != null &&
                    firstHost.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 2 && it.isIdle
                    } == true
            }

            instrumentation.runOnMainSync { first.recreate() }
            var resumedActivity: MainActivity? = null
            awaitCondition("recreated Activity resumes") {
                resumedActivity = androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
                    .getInstance()
                    .getActivitiesInStage(androidx.test.runner.lifecycle.Stage.RESUMED)
                    .filterIsInstance<MainActivity>()
                    .singleOrNull { it !== first }
                resumedActivity != null
            }
            val recreated = requireNotNull(resumedActivity)
            try {
                assertNotSame(first, recreated)
                assertEquals(Intent.ACTION_VIEW, recreated.intent.action)
                awaitCondition("recreated Activity starts at Home without replaying saved link") {
                    NativelyAndroidHost.shared !== firstHost &&
                        button("Go to product 100") != null &&
                        button("Pop with result") == null &&
                        NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == 1 && it.isIdle
                        } == true
                }

                instrumentation.targetContext.startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(link))
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                awaitCondition("new delivery after recreation commits Product 100") {
                    button("Pop with result") != null &&
                        NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == 2 && it.isIdle
                        } == true
                }
            } finally {
                instrumentation.runOnMainSync { recreated.finish() }
            }
        } finally {
            instrumentation.removeMonitor(monitor)
        }
    }

    @Test fun warmQueryOnlyLinkRetainsNativeStorePresenter() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRouterQuery") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerQueryInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerQueryWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun text(value: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .firstOrNull { it.text.toString() == value }

        try {
            awaitCondition("cold Store query committed") {
                text("Tag: one")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            val navigator = host.pageNavigators.values.single()
            val presenter = navigator.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            val presenterView = presenter.requireView()
            val retainedButton = host.registry.values.filterIsInstance<Button>()
                .single { it.text.toString() == "Go home" }
            val completedField = navigator.javaClass.getDeclaredField("completedTransactions")
                .apply { isAccessible = true }
            fun completedCount() = (completedField.get(navigator) as Map<*, *>).size
            val completedBeforeWarm = completedCount()

            repeat(2) {
                instrumentation.targetContext.startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                        .setClass(instrumentation.targetContext, MainActivity::class.java)
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }

            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("warm query committed on retained Store presenter") {
                text("Tag: two")?.isShown == true && navigator.isIdle &&
                    host.pageNavigators.values.singleOrNull() === navigator
            }
            instrumentation.runOnMainSync {
                assertEquals(1, navigator.committedRouteCount)
                assertEquals("identical warm locations prepare no native transaction",
                    completedBeforeWarm + 1, completedCount())
                assertSame(presenter, navigator.ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelyRouteFragment>().single())
                assertSame(presenterView, presenter.requireView())
                assertSame(retainedButton, host.registry.values.filterIsInstance<Button>()
                    .single { it.text.toString() == "Go home" })
                assertNull(text("Tag: one"))
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun profileIngressContentReadyFrameBounds() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedProfileIngressTiming") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("profileTimingInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("profileTimingWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        val coldStart = android.os.SystemClock.elapsedRealtimeNanos()
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun visibleLabel(value: String) = host.registry.values
            .filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == value && it.isShown }
        fun nextFrame() {
            val drawn = CountDownLatch(1)
            instrumentation.runOnMainSync {
                Choreographer.getInstance().postFrameCallback { drawn.countDown() }
            }
            assertTrue("No frame after URI content mounted", drawn.await(5, TimeUnit.SECONDS))
        }

        try {
            awaitCondition("Profile cold URI content mounted") {
                visibleLabel("Store 42") && visibleLabel("Tag: one")
            }
            nextFrame()
            val coldUpperMs = (android.os.SystemClock.elapsedRealtimeNanos() - coldStart) / 1_000_000

            val warmStart = android.os.SystemClock.elapsedRealtimeNanos()
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("Profile warm URI content mounted") {
                visibleLabel("Tag: two") && !visibleLabel("Tag: one")
            }
            nextFrame()
            val warmUpperMs = (android.os.SystemClock.elapsedRealtimeNanos() - warmStart) / 1_000_000
            android.util.Log.i("NativelyIngressTiming",
                "cold_content_frame_upper_ms=$coldUpperMs warm_content_frame_upper_ms=$warmUpperMs")
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun warmQueryLinkRetainsFocusedEditorAndImeBackPriority() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRouterEditor") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerEditorInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerEditorWarm"))
        val away = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerEditorAway"))
        val returned = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerEditorReturn"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun label(value: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .firstOrNull { it.text.toString() == value }
        fun editor() = host.registry.values.filterIsInstance<NativelyEditText>().singleOrNull()
        fun focusButton() = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == "Focus link editor" }

        try {
            awaitCondition("cold editor route committed") {
                label("Editor tag: one")?.isShown == true && editor()?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            val navigator = host.pageNavigators.values.single()
            val retainedEditor = editor()!!
            val retainedPresenter = navigator.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            instrumentation.runOnMainSync {
                assertTrue(focusButton()!!.performClick())
            }
            awaitCondition("editor focused with visible IME") {
                retainedEditor.hasFocus() &&
                    activity.window.decorView.rootWindowInsets
                        .isVisible(android.view.WindowInsets.Type.ime())
            }
            instrumentation.runOnMainSync {
                retainedEditor.setSelection(6)
                assertTrue(retainedEditor.onCreateInputConnection(
                    android.view.inputmethod.EditorInfo())!!.setComposingRegion(0, 4))
            }
            awaitCondition("native composition established") {
                android.view.inputmethod.BaseInputConnection.getComposingSpanStart(
                    retainedEditor.text) == 0 &&
                    android.view.inputmethod.BaseInputConnection.getComposingSpanEnd(
                        retainedEditor.text) == 4
            }

            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("warm editor query committed") {
                label("Editor tag: two")?.isShown == true && navigator.isIdle
            }
            instrumentation.runOnMainSync {
                assertSame(retainedEditor, editor())
                assertSame(retainedPresenter,
                    navigator.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelyRouteFragment>().single())
                assertEquals("Link editor", retainedEditor.text.toString())
                assertTrue(retainedEditor.hasFocus())
                assertEquals(6, retainedEditor.selectionStart)
                assertEquals(6, retainedEditor.selectionEnd)
                assertEquals(0, android.view.inputmethod.BaseInputConnection
                    .getComposingSpanStart(retainedEditor.text))
                assertEquals(4, android.view.inputmethod.BaseInputConnection
                    .getComposingSpanEnd(retainedEditor.text))
                assertEquals(1, navigator.committedRouteCount)
            }

            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("IME dismissed before editor route") {
                !activity.window.decorView.rootWindowInsets
                    .isVisible(android.view.WindowInsets.Type.ime())
            }
            assertEquals("IME Back must retain the editor route", 1,
                navigator.committedRouteCount)
            assertSame(retainedEditor, editor())

            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(away))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("link away releases the native editor") {
                label("Store 42")?.isShown == true && editor() == null &&
                    navigator.isIdle
            }
            assertFalse(retainedEditor.hasFocus())

            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(returned))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("link back mounts a fresh editor") {
                label("Editor tag: three")?.isShown == true &&
                    editor()?.isShown == true && navigator.isIdle
            }
            val freshEditor = editor()!!
            assertNotSame(retainedEditor, freshEditor)
            assertEquals("Link editor", freshEditor.text.toString())
            assertFalse(freshEditor.hasFocus())
            assertEquals(-1, android.view.inputmethod.BaseInputConnection
                .getComposingSpanStart(freshEditor.text))
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun externalPackageDriverReceivesColdAndWarmIngress() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedExternalDriver") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("externalDriverInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("externalDriverWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun visibleLabel(title: String) = host.registry.values
            .filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == title && it.isShown }
        try {
            awaitCondition("external driver cold location committed") {
                visibleLabel("External driver Store 42") &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            val navigator = host.pageNavigators.values.single()
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("external driver warm location committed") {
                visibleLabel("External driver Store 99") &&
                    !visibleLabel("External driver Store 42") &&
                    host.pageNavigators.values.singleOrNull() === navigator &&
                    navigator.committedRouteCount == 1 && navigator.isIdle
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun nativeColdAsyncPolicyErrorPreparesNoRoute() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedColdPolicyError") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("coldPolicyErrorLink"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        try {
            awaitCondition("policy-error runtime started") { host.rootView != null }
            // The fixture's guard crosses an asynchronous boundary. The
            // separate Zone marker in logcat proves its failure was reported.
            android.os.SystemClock.sleep(2000)
            assertTrue("No Navigator should prepare a fallback route", host.pageNavigators.isEmpty())
            assertTrue(host.registry.values.filterIsInstance<android.widget.TextView>()
                .none { it.isShown && it.text.toString().startsWith("C05 unexpected") })
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun invalidWarmNativeUriRetainsCommittedStore() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedInvalidWarmUri") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackInitial"))
        val invalid = requireNotNull(
            InstrumentationRegistry.getArguments().getString("invalidWarmLink"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun storeVisible() = host.registry.values.filterIsInstance<android.widget.TextView>()
            .any { it.isShown && it.text.toString() == "Store 42" }
        try {
            awaitCondition("cold Store 42 committed") {
                storeVisible() && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            val navigation = host.pageNavigators.values.single()
            val store = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(invalid))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            android.os.SystemClock.sleep(1000)
            assertTrue(storeVisible())
            assertTrue(navigation.isIdle)
            assertEquals(1, navigation.committedRouteCount)
            assertTrue(host.pageNavigators.values.single() === navigation)
            assertTrue(navigation.ownerFragment.childFragmentManager.fragments.single() === store)
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun committedPagePushThenWarmUriRevalidates() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedWarmAfterPush") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun visibleLabel(value: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .any { it.isShown && it.text.toString() == value }
        try {
            awaitCondition("cold Store 42 committed") {
                visibleLabel("Store 42") && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            val navigation = host.pageNavigators.values.single()
            instrumentation.runOnMainSync {
                assertTrue(host.registry.values.filterIsInstance<Button>()
                    .single { it.text.toString() == "Push product 100" }.performClick())
            }
            awaitCondition("accepted Product push settled") {
                visibleLabel("Product 100") && navigation.committedRouteCount == 2 && navigation.isIdle
            }
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("warm Store 99 revalidated after accepted push") {
                visibleLabel("Store 99") && navigation.committedRouteCount == 1 &&
                    navigation.isIdle && host.pageNavigators.values.single() === navigation
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun imperativeRootReportsWarmIngressOnceAndRemainsUsable() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedImperativeIngress") == "true")
        val link = requireNotNull(
            InstrumentationRegistry.getArguments().getString("imperativeWarmLink"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun label(title: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == title && it.isShown }
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title && it.isShown }
        try {
            awaitCondition("imperative Home ready") {
                label("Ingress errors 0") && button("Tap Home") != null &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            val navigator = host.pageNavigators.values.single()
            val root = scopeFragments(activity).single()
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(link))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            awaitCondition("unsupported warm URI reported once without navigation") {
                label("Ingress errors 1") &&
                    host.pageNavigators.values.singleOrNull() === navigator &&
                    navigator.committedRouteCount == 1 && navigator.isIdle &&
                    scopeFragments(activity).singleOrNull() === root
            }
            instrumentation.runOnMainSync { assertTrue(button("Tap Home")!!.performClick()) }
            awaitCondition("imperative Home remains responsive") {
                label("Home taps 1") && label("Ingress errors 1")
            }
            instrumentation.runOnMainSync { assertTrue(button("Push details")!!.performClick()) }
            awaitCondition("imperative navigation remains usable") {
                label("Imperative details") && navigator.committedRouteCount == 2 && navigator.isIdle
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun warmIngressDuringPredictivePageBackCancellation() =
        warmIngressDuringPredictivePageBack(cancel = true)

    @Test fun warmIngressDuringPredictivePageBackCommit() =
        warmIngressDuringPredictivePageBack(cancel = false)

    @Test fun warmIngressDuringPredictiveSheetBackCancellation() =
        warmIngressDuringPredictiveSheetBack(cancel = true)

    @Test fun warmIngressDuringPredictiveSheetBackCommit() =
        warmIngressDuringPredictiveSheetBack(cancel = false)

    private fun warmIngressDuringPredictiveSheetBack(cancel: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRouterSheetOverlap") == "true")
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title && it.isShown }
        fun label(title: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == title && it.isShown }
        fun frame() {
            val ready = CountDownLatch(1)
            instrumentation.runOnMainSync {
                Choreographer.getInstance().postFrameCallback { ready.countDown() }
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS))
        }

        try {
            awaitCondition("Router Home committed") {
                button("Present sheet") != null && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            instrumentation.runOnMainSync {
                assertTrue(button("Present sheet")!!.performClick())
            }
            awaitCondition("native sheet committed") {
                label("Native sheet") && host.pageNavigators.values.singleOrNull()?.let {
                    it.committedRouteCount == 2 && it.isIdle
                } == true
            }
            val navigation = host.pageNavigators.values.single()
            val sheet = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            val view = sheet.requireView().rootView
            val width = view.width.toFloat()
            val y = view.height / 2f
            val down = android.os.SystemClock.uptimeMillis()
            fun motion(action: Int, x: Float) {
                val event = android.view.MotionEvent.obtain(
                    down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }

            var gestureOpen = false
            try {
                motion(android.view.MotionEvent.ACTION_DOWN, 1f)
                gestureOpen = true
                for (step in 1..12) {
                    motion(android.view.MotionEvent.ACTION_MOVE, width * .045f * step)
                    frame()
                }
                awaitCondition("Material owns active sheet Back") { !navigation.isIdle }
                instrumentation.runOnMainSync {
                    MainActivity::class.java.getDeclaredMethod("onNewIntent", Intent::class.java)
                        .apply { isAccessible = true }
                        .invoke(activity, Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                            .addCategory(Intent.CATEGORY_BROWSABLE))
                }
                assertEquals(2, navigation.committedRouteCount)
                assertFalse(label("Store 99"))
                if (cancel) for (step in 11 downTo 0) {
                    motion(android.view.MotionEvent.ACTION_MOVE, maxOf(1f, width * .045f * step))
                    frame()
                }
                motion(android.view.MotionEvent.ACTION_UP, if (cancel) 1f else width * .54f)
                gestureOpen = false
            } finally {
                if (gestureOpen) motion(android.view.MotionEvent.ACTION_CANCEL, 1f)
            }

            awaitCondition("warm URI settles after native sheet terminal") {
                navigation.isIdle && navigation.committedRouteCount == 1 &&
                    label("Store 99") && !sheet.isAdded
            }
            assertSame(navigation, host.pageNavigators.values.single())
            assertNotNull(button("Go home"))
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun predictiveBackActivityLaunchDiagnostic() {
        val mode = InstrumentationRegistry.getArguments().getString("backDiagnosticMode")
        org.junit.Assume.assumeTrue(mode in setOf("A", "B", "D"))
        val initial = requireNotNull(InstrumentationRegistry.getArguments().getString("routerBackInitial"))
        val warm = requireNotNull(InstrumentationRegistry.getArguments().getString("routerBackWarm"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun visibleLabel(value: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == value && it.isShown }
        fun field(target: Any, name: String): Any? {
            var type: Class<*>? = target.javaClass
            while (type != null) {
                val declaring = type
                val result = runCatching { declaring.getDeclaredField(name) }
                if (result.isSuccess) return result.getOrThrow().run {
                    isAccessible = true
                    get(target)
                }
                type = type.superclass
            }
            error("Missing diagnostic field $name")
        }

        try {
            awaitCondition("cold Store 42 committed") {
                visibleLabel("Store 42") && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            instrumentation.runOnMainSync {
                assertTrue(host.registry.values.filterIsInstance<Button>()
                    .single { it.text.toString() == "Push product 100" }.performClick())
            }
            awaitCondition("Product 100 committed") {
                visibleLabel("Product 100") && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }

            val navigation = host.pageNavigators.values.single()
            val manager = navigation.ownerFragment.childFragmentManager
            val product = manager.fragments.filterIsInstance<NativelyRouteFragment>()
                .single { it.tag?.endsWith(":2") == true }
            var starts = 0
            var cancellations = 0
            var commits = 0
            fun snapshot(stage: String) {
                val active = field(navigation, "active")
                android.util.Log.i("BackDiagnostic", "$mode $stage activity=${System.identityHashCode(activity)} " +
                    "lifecycle=${activity.lifecycle.currentState} owner=${System.identityHashCode(navigation.ownerFragment)} " +
                    "primary=${manager.primaryNavigationFragment} starts=$starts cancels=$cancellations commits=$commits " +
                    "revision=${field(navigation, "revision")} active=${active?.let { field(it, "identity") }} " +
                    "phase=${active?.let { field(it, "phase") }} cancel=${field(navigation, "nativeCancellation")} " +
                    "guard=${field(navigation, "backGuard") != null} stack=${manager.backStackEntryCount} " +
                    "transitioning=${field(manager, "mTransitioningOp") != null} " +
                    "product=${product.lifecycle.currentState}/${product.isVisible}/${product.isHidden} " +
                    "fragments=${manager.fragments.joinToString { "${it.tag}:${it.lifecycle.currentState}/${it.isVisible}/${it.isHidden}/${it.isAdded}" }} " +
                    "store99=${visibleLabel("Store 99")}")
            }
            val observer = object : androidx.fragment.app.FragmentManager.OnBackStackChangedListener {
                override fun onBackStackChanged() { snapshot("changed") }
                override fun onBackStackChangeStarted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === product && pop) starts++
                    snapshot("started pop=$pop fragment=${fragment.tag}")
                }
                override fun onBackStackChangeCancelled() { cancellations++; snapshot("cancelled") }
                override fun onBackStackChangeCommitted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === product && pop) commits++
                    snapshot("committed pop=$pop fragment=${fragment.tag}")
                }
            }
            instrumentation.runOnMainSync { manager.addOnBackStackChangedListener(observer) }
            try {
                val view = product.requireView().rootView
                val width = view.width.toFloat()
                val y = view.height / 2f
                fun frame() {
                    val ready = CountDownLatch(1)
                    instrumentation.runOnMainSync {
                        Choreographer.getInstance().postFrameCallback { ready.countDown() }
                    }
                    assertTrue(ready.await(5, TimeUnit.SECONDS))
                }
                fun motion(down: Long, action: Int, x: Float) {
                    val event = android.view.MotionEvent.obtain(
                        down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
                fun beginGesture(): Long {
                    val down = android.os.SystemClock.uptimeMillis()
                    motion(down, android.view.MotionEvent.ACTION_DOWN, 1f)
                    for (step in 1..12) {
                        motion(down, android.view.MotionEvent.ACTION_MOVE, width * .045f * step)
                        frame()
                    }
                    return down
                }

                val firstDown = beginGesture()
                awaitCondition("first native Back began") { starts == 1 }
                snapshot("before Activity launch")
                val interruption = if (mode == "A") {
                    Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                        .setClass(instrumentation.targetContext, MainActivity::class.java)
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                } else {
                    Intent(instrumentation.targetContext, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                instrumentation.targetContext.startActivity(interruption)
                snapshot("after Activity launch")

                awaitCondition("Activity launch cancels first Back") { cancellations == 1 }
                snapshot("first cancellation observed, no synthetic release")

                if (mode == "B" || mode == "D") {
                    awaitCondition("first native Back transaction released") { navigation.isIdle }
                    assertTrue("Product must remain after cancellation", visibleLabel("Product 100"))
                    // The Activity cancelled system Back, but UiAutomation still
                    // owns the injected pointer stream. End that stream before
                    // creating the next, independent touch lifecycle.
                    motion(firstDown, android.view.MotionEvent.ACTION_CANCEL, 1f)
                    val secondDown = beginGesture()
                    awaitCondition("independent second Back began") { starts == 2 }
                    snapshot("independent second gesture began")
                    if (mode == "B") instrumentation.runOnMainSync {
                        MainActivity::class.java.getDeclaredMethod("onNewIntent", Intent::class.java)
                            .apply { isAccessible = true }
                            .invoke(activity, Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                                .addCategory(Intent.CATEGORY_BROWSABLE))
                    }
                    motion(secondDown, android.view.MotionEvent.ACTION_UP, width * .54f)
                    snapshot("independent second gesture released")
                }

                try {
                    if (mode == "D") awaitCondition("ordinary second Back settled") {
                        navigation.isIdle && navigation.committedRouteCount == 1 && visibleLabel("Store 42")
                    } else awaitCondition("warm Store 99 settled") {
                        navigation.isIdle && navigation.committedRouteCount == 1 && visibleLabel("Store 99")
                    }
                } finally {
                    instrumentation.runOnMainSync { snapshot("terminal observation") }
                }
                snapshot("final")
                if (mode == "A") motion(firstDown, android.view.MotionEvent.ACTION_CANCEL, 1f)
            } finally {
                instrumentation.runOnMainSync { manager.removeOnBackStackChangedListener(observer) }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    private fun warmIngressDuringPredictivePageBack(cancel: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRouterBackOverlap") == "true")
        val initial = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackInitial"))
        val warm = requireNotNull(
            InstrumentationRegistry.getArguments().getString("routerBackWarm"))
        // Launching an Activity can cancel a system Back gesture. For the
        // commit case, deliver the native callback without changing focus.
        val callbackDelivery = !cancel
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse(initial))
                .setClass(instrumentation.targetContext, MainActivity::class.java)
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun label(value: String) = host.registry.values.filterIsInstance<android.widget.TextView>()
            .firstOrNull { it.text.toString() == value && it.isShown }
        try {
            awaitCondition("cold Store committed") {
                label("Store 42") != null &&
                    host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            instrumentation.runOnMainSync {
                assertTrue(host.registry.values.filterIsInstance<Button>()
                    .single { it.text.toString() == "Push product 100" }.performClick())
            }
            awaitCondition("Product push committed") {
                label("Product 100") != null &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 2 && it.isIdle
                    } == true
            }
            val navigation = host.pageNavigators.values.single()
            val product = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single { it.tag?.endsWith(":2") == true }
            var starts = 0
            var cancellations = 0
            var commits = 0
            val childManager = navigation.ownerFragment.childFragmentManager
            val observer = object : androidx.fragment.app.FragmentManager.OnBackStackChangedListener {
                override fun onBackStackChanged() {}
                override fun onBackStackChangeStarted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === product && pop) starts++
                }
                override fun onBackStackChangeCancelled() { cancellations++ }
                override fun onBackStackChangeCommitted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === product && pop) commits++
                }
            }
            instrumentation.runOnMainSync { childManager.addOnBackStackChangedListener(observer) }
            try {
                val view = product.requireView().rootView
                val width = view.width.toFloat()
                val y = view.height / 2f
                val down = android.os.SystemClock.uptimeMillis()
                fun motion(action: Int, x: Float) {
                    val event = android.view.MotionEvent.obtain(
                        down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
                fun frame() {
                    val ready = CountDownLatch(1)
                    instrumentation.runOnMainSync {
                        Choreographer.getInstance().postFrameCallback { ready.countDown() }
                    }
                    assertTrue(ready.await(5, TimeUnit.SECONDS))
                }

                motion(android.view.MotionEvent.ACTION_DOWN, 1f)
                for (step in 1..12) {
                    motion(android.view.MotionEvent.ACTION_MOVE, width * .045f * step)
                    frame()
                }
                awaitCondition("native predictive Back began") { starts > 0 }
                if (callbackDelivery) instrumentation.runOnMainSync {
                    MainActivity::class.java.getDeclaredMethod("onNewIntent", Intent::class.java)
                        .apply { isAccessible = true }
                        .invoke(activity, Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                            .addCategory(Intent.CATEGORY_BROWSABLE))
                } else instrumentation.targetContext.startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(warm))
                        .setClass(instrumentation.targetContext, MainActivity::class.java)
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                assertEquals(2, navigation.committedRouteCount)
                assertEquals("warm ingress must wait for native Back terminal", 0,
                    cancellations + commits)

                if (cancel) for (step in 11 downTo 0) {
                    motion(android.view.MotionEvent.ACTION_MOVE, maxOf(1f, width * .045f * step))
                    frame()
                }
                motion(android.view.MotionEvent.ACTION_UP, if (cancel) 1f else width * .54f)
                awaitCondition("warm URI resolves after native Back terminal") {
                    cancellations == (if (cancel) 1 else 0) && commits >= 1 &&
                        navigation.isIdle &&
                        navigation.committedRouteCount == 1 &&
                        label("Store 99") != null && label("Product 100") == null
                }
                assertSame(navigation, host.pageNavigators.values.single())
            } finally {
                instrumentation.runOnMainSync { childManager.removeOnBackStackChangedListener(observer) }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun guardedLinkCommitsNativePremiumPageAndSheet() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedGuardedLinkSheet") == "true")
        val link = requireNotNull(
            InstrumentationRegistry.getArguments().getString("guardedSheetLink"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun visibleLabel(title: String) = host.registry.values
            .filterIsInstance<android.widget.TextView>()
            .any { it.text.toString() == title && it.isShown }

        try {
            awaitCondition("policy Home is ready") {
                button("Approve async premium")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.committedRouteCount == 1
            }
            instrumentation.targetContext.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(link))
                    .setClass(instrumentation.targetContext, MainActivity::class.java)
                    .addCategory(Intent.CATEGORY_BROWSABLE)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            instrumentation.waitForIdleSync()
            assertFalse(visibleLabel("You Need to Pay for Premium"))
            assertEquals(1, host.pageNavigators.values.single().committedRouteCount)
            instrumentation.runOnMainSync {
                assertTrue(button("Approve async premium")!!.performClick())
            }
            awaitCondition("guarded link commits native Premium and Buy sheet") {
                visibleLabel("You Need to Pay for Premium") &&
                    button("Dismiss buy")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 2 && it.isIdle &&
                            it.ownerFragment.childFragmentManager.fragments.any { fragment ->
                                fragment is NativelySheetFragment && fragment.isAdded
                            }
                    } == true
            }
            val navigation = host.pageNavigators.values.single()
            val premium = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            instrumentation.runOnMainSync {
                assertTrue(button("Dismiss buy")!!.performClick())
            }
            awaitCondition("native sheet dismissal retains linked Premium") {
                navigation.committedRouteCount == 1 && navigation.isIdle &&
                    visibleLabel("Policy premium") &&
                    button("Open buy from premium")?.isShown == true
            }
            assertSame(premium, navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single())
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun publicRouterRevealedStoreReceivesRealTouch() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("publicRouterStoreTouch") == "true")
        val scenario = InstrumentationRegistry.getArguments()
            .getString("routerStoreScenario") ?: "A"
        val action = InstrumentationRegistry.getArguments()
            .getString("routerStoreAction") ?: "push"
        require(action in setOf("push", "go", "replace", "back"))
        require(action != "back" || scenario == "B")

        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        val link = InstrumentationRegistry.getArguments().getString("routerWarmLink")
        val launch = if (scenario == "K") {
            requireNotNull(link) { "Cold Router test requires a verified HTTPS routerWarmLink" }
            Intent(Intent.ACTION_VIEW, Uri.parse(link))
                .addCategory(Intent.CATEGORY_BROWSABLE)
        } else {
            Intent(instrumentation.targetContext, MainActivity::class.java)
        }
        instrumentation.targetContext.startActivity(
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        val originalDispatcher = host.eventDispatcher
        val pressedEvents = mutableMapOf<Long, Int>()
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun snapshot(label: String) {
            instrumentation.runOnMainSync {
                val navigator = host.pageNavigators.values.single()
                val owner = navigator.ownerFragment
                val manager = owner.childFragmentManager
                android.util.Log.i("StoreTouch", "$label committed=${navigator.committedRouteCount} " +
                    "idle=${navigator.isIdle} backStack=${(0 until manager.backStackEntryCount).map { manager.getBackStackEntryAt(it).name }} " +
                    "primary=${manager.primaryNavigationFragment?.tag}")
                manager.fragments.forEach { fragment ->
                    val view = fragment.view
                    android.util.Log.i("StoreTouch", "$label fragment=${fragment.tag} " +
                        "state=${fragment.lifecycle.currentState} added=${fragment.isAdded} " +
                        "hidden=${fragment.isHidden} resumed=${fragment.isResumed} " +
                        "view=${view?.javaClass?.simpleName} shown=${view?.isShown} " +
                        "parent=${view?.parent} focusability=${(view as? ViewGroup)?.descendantFocusability}")
                }
                host.registry.entries.filter { it.value is Button }.forEach { (id, view) ->
                    val control = view as Button
                    android.util.Log.i("StoreTouch", "$label button=$id ${control.text} " +
                        "shown=${control.isShown} enabled=${control.isEnabled} " +
                        "clickable=${control.isClickable} listener=${control.hasOnClickListeners()} " +
                        "parent=${control.parent}")
                }
            }
        }
        fun touch(control: Button) {
            var x = 0f
            var y = 0f
            instrumentation.runOnMainSync {
                val origin = IntArray(2)
                control.getLocationOnScreen(origin)
                x = origin[0] + control.width / 2f
                y = origin[1] + control.height / 2f
            }
            val down = android.os.SystemClock.uptimeMillis()
            for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                val event = android.view.MotionEvent.obtain(
                    down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
        }
        fun touchOnce(title: String) {
            val control = requireNotNull(button(title)) { "Missing $title button" }
            val nodeId = host.registry.entries.single { it.value === control }.key
            val before = pressedEvents[nodeId] ?: 0
            touch(control)
            instrumentation.runOnMainSync {
                assertEquals("$title must dispatch exactly one native press",
                    before + 1, pressedEvents[nodeId])
            }
        }

        try {
            awaitCondition("Router initial route ready") {
                button(if (scenario == "K") "Pop with result" else "Go to product 100")
                    ?.isShown == true && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            snapshot(if (scenario == "K") "cold-product" else "home")
            if (scenario == "W") {
                val originalNavigator = host.pageNavigators.values.single()
                val warmLink = requireNotNull(link) {
                    "Warm Router test requires a verified HTTPS routerWarmLink"
                }
                instrumentation.runOnMainSync { activity.moveTaskToBack(true) }
                awaitCondition("Router Activity moved to background") { !activity.hasWindowFocus() }
                instrumentation.targetContext.startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(warmLink))
                        .addCategory(Intent.CATEGORY_BROWSABLE)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                awaitCondition("warm link reused the running Activity") {
                    activity.hasWindowFocus() && host.pageNavigators.values.singleOrNull() === originalNavigator
                }
                snapshot("warm-return")
            } else if (scenario == "B" || scenario == "C") {
                instrumentation.runOnMainSync {
                    assertTrue(button(if (scenario == "B") "Push store 42" else "Go to store 42")!!.performClick())
                }
                awaitCondition("Store 42 committed before Product") {
                    button("Push product 100")?.isShown == true &&
                        host.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == (if (scenario == "B") 2 else 1) && it.isIdle
                        } == true
                }
                snapshot("store-before-product")
                instrumentation.runOnMainSync {
                    assertTrue(button("Push product 100")!!.performClick())
                }
            } else if (scenario != "W" && scenario != "K") {
                instrumentation.runOnMainSync {
                    assertTrue(button("Go to product 100")!!.performClick())
                }
            }
            awaitCondition("Product 100 committed") {
                button("Pop with result")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == (if (scenario == "B") 3 else 2) && it.isIdle
                    } == true
            }
            snapshot("product")
            val retainedStore = button("Go home")!!
            val retainedStoreId = host.registry.entries.single { it.value === retainedStore }.key
            if (scenario == "D" || scenario == "W" || scenario == "K") {
                instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            } else {
                instrumentation.runOnMainSync {
                    assertTrue(button("Pop with result")!!.performClick())
                }
            }
            awaitCondition("Store 42 committed and revealed") {
                button("Go home") === retainedStore && retainedStore.isShown &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == (if (scenario == "B") 2 else 1) && it.isIdle
                    } == true
            }
            snapshot("store-after-back")
            instrumentation.runOnMainSync {
                assertEquals(retainedStoreId, host.registry.entries.single { it.value === retainedStore }.key)
                assertTrue(retainedStore.hasOnClickListeners())
                assertTrue(retainedStore.isEnabled && retainedStore.isClickable)
                assertTrue(host.eventDispatcher != null)
                assertTrue("revealed Store Fragment must be RESUMED",
                    scopeFragments(activity).filterIsInstance<NativelyRouteFragment>()
                        .single { it.view?.let { view ->
                            var parent = retainedStore.parent
                            while (parent != null && parent !== view) parent = parent.parent
                            parent === view
                        } == true }.isResumed)
                assertEquals(ViewGroup.FOCUS_BEFORE_DESCENDANTS,
                    scopeFragments(activity).filterIsInstance<NativelyRouteFragment>()
                        .single { it.isResumed }.requireView()
                        .let { (it as ViewGroup).descendantFocusability })
                val navigator = host.pageNavigators.values.single()
                val manager = navigator.ownerFragment.childFragmentManager
                assertEquals(if (scenario == "B") 1 else 0, manager.backStackEntryCount)
                assertEquals(if (scenario == "B") 2 else 1,
                    manager.fragments.count { it is NativelyRouteFragment && it.isAdded })
                assertFalse(manager.fragments.any { fragment ->
                    fragment is NativelyRouteFragment && fragment.isAdded && fragment.isHidden
                })
                checkNotNull(originalDispatcher)
                host.eventDispatcher = { nodeId, eventType, payload ->
                    if (eventType == "onPressed") {
                        pressedEvents[nodeId] = (pressedEvents[nodeId] ?: 0) + 1
                    }
                    originalDispatcher.invoke(nodeId, eventType, payload)
                }
            }
            if (action == "back") {
                instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                awaitCondition("ordinary Store Back restores usable Home") {
                    button("Go to store 42")?.isShown == true &&
                        host.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == 1 && it.isIdle
                        } == true
                }
                touchOnce("Go to store 42")
                awaitCondition("Home remains interactive after page Back") {
                    button("Push product 100")?.isShown == true &&
                        host.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == 1 && it.isIdle
                        } == true
                }
                return
            } else if (action == "push") {
                touchOnce("Push product 100")
                awaitCondition("Store push commits Product 100") {
                    button("Pop with result")?.isShown == true &&
                        host.pageNavigators.values.singleOrNull()?.let {
                            it.committedRouteCount == (if (scenario == "B") 3 else 2) && it.isIdle
                        } == true
                }
                instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                awaitCondition("same Store usable after second Back") {
                    button("Go home") === retainedStore && retainedStore.isShown &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == (if (scenario == "B") 2 else 1) && it.isIdle
                    } == true
                }
                instrumentation.runOnMainSync {
                    assertTrue("Store must still have its native click listener",
                        retainedStore.hasOnClickListeners())
                }
            } else if (action == "replace") {
                touchOnce("Replace with store 99")
                awaitCondition("Store 99 replacement commits") {
                    host.registry.values.filterIsInstance<android.widget.TextView>().any {
                        it.text.toString() == "Store 99" && it.isShown
                    } && host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == (if (scenario == "B") 2 else 1) && it.isIdle
                    } == true
                }
                instrumentation.runOnMainSync {
                    val navigator = host.pageNavigators.values.single()
                    val manager = navigator.ownerFragment.childFragmentManager
                    assertFalse("outgoing Store 42 must be released", retainedStore.isAttachedToWindow)
                    assertEquals(if (scenario == "B") 2 else 1,
                        manager.fragments.count { it is NativelyRouteFragment && it.isAdded })
                }
            }
            touchOnce("Go home")
            awaitCondition("Go home commits a usable Home hierarchy") {
                button("Go to product 100")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            touchOnce("Go to store 42")
            awaitCondition("Home button navigates to Store 42") {
                button("Push product 100")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
        } finally {
            instrumentation.runOnMainSync { host.eventDispatcher = originalDispatcher }
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun sheetPresenterRemainsAttachedBehindDialog() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedSheetPresenter") == "true")

        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }

        try {
            awaitCondition("sheet example home committed") {
                button("Push details")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.committedRouteCount == 1
            }

            val navigator = host.pageNavigators.values.single()
            val presenter = navigator.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            val presenterView = presenter.requireView()
            val presenterParent = presenterView.parent
            val home = button("Push details")!!

            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("Material sheet committed") {
                navigator.committedRouteCount == 2 && navigator.isIdle &&
                    navigator.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().singleOrNull()?.isAdded == true
            }
            android.os.SystemClock.sleep(1000)

            val screen = instrumentation.uiAutomation.takeScreenshot()
            val backdropPixel = screen.getPixel(screen.width / 2, 300)
            screen.recycle()
            assertTrue("Sheet backdrop must show its dimmed white presenter, not black",
                android.graphics.Color.red(backdropPixel) in 85..120 &&
                    android.graphics.Color.green(backdropPixel) in 85..120 &&
                    android.graphics.Color.blue(backdropPixel) in 85..120)

            instrumentation.runOnMainSync {
                val wrapper = navigator.ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelySheetFragment>().single()
                assertSame(presenterView, presenter.requireView())
                assertSame(presenterParent, presenterView.parent)
                assertTrue(presenterView.isAttachedToWindow)
                assertEquals(View.VISIBLE, presenterView.visibility)
                assertEquals(1f, presenterView.alpha)
                assertTrue(presenterView.isShown)
                assertTrue(home.isShown)
            }

            val wrapper = navigator.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            instrumentation.runOnMainSync {
                (wrapper.requireView() as ViewGroup).getChildAt(0).alpha = 0f
            }
            android.os.SystemClock.sleep(1000)
            val noScrim = instrumentation.uiAutomation.takeScreenshot()
            assertEquals("The actual presenter must show through a transparent scrim",
                android.graphics.Color.WHITE, noScrim.getPixel(noScrim.width / 2, 300))
            noScrim.recycle()

            instrumentation.runOnMainSync {
                (wrapper.requireView() as ViewGroup).getChildAt(0).alpha = 1f
                assertTrue(button("Pop details")!!.performClick())
            }
            awaitCondition("same presenter revealed after sheet dismissal") {
                navigator.committedRouteCount == 1 && navigator.isIdle &&
                    presenter.isAdded && presenter.view === presenterView &&
                    presenterView.isShown && home.isShown &&
                    navigator.ownerFragment.childFragmentManager.fragments
                        .none { it is NativelySheetFragment }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun pageForwardKeepsPresenterDrawable() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedPageFrames") == "true")

        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)

        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }

        var observer: android.view.ViewTreeObserver.OnPreDrawListener? = null
        try {
            awaitCondition("public example home committed") {
                button("Push details")?.isShown == true &&
                    host.pageNavigators.values.singleOrNull()?.committedRouteCount == 1
            }

            val navigator = host.pageNavigators.values.single()
            val presenter = navigator.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelyRouteFragment>().single()
            val presenterView = presenter.requireView()
            val home = button("Push details")!!
            val frames = CopyOnWriteArrayList<Boolean>()
            val oldPageVisible = CopyOnWriteArrayList<Boolean>()

            instrumentation.runOnMainSync {
                observer = android.view.ViewTreeObserver.OnPreDrawListener {
                    val routes = navigator.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelyRouteFragment>()
                    val incoming = routes.firstOrNull { it !== presenter }
                    val incomingView = incoming?.view
                    val incomingRect = android.graphics.Rect()
                    val oldRect = android.graphics.Rect()
                    val incomingOnScreen = incomingView?.getGlobalVisibleRect(incomingRect) == true
                    val oldOnScreen = presenterView.getGlobalVisibleRect(oldRect)
                    if (incomingView != null) {
                        oldPageVisible.add(oldOnScreen && presenterView.isShown &&
                            presenterView.alpha == 1f && home.isShown)
                    }
                    frames.add(oldOnScreen || incomingOnScreen)
                    true
                }
                activity.window.decorView.viewTreeObserver.addOnPreDrawListener(observer)
                assertTrue(button("Push details")!!.performClick())
            }

            awaitCondition("public detail committed") {
                navigator.committedRouteCount == 2 && navigator.isIdle
            }
            instrumentation.runOnMainSync {
                observer?.let { activity.window.decorView.viewTreeObserver.removeOnPreDrawListener(it) }
            }
            assertTrue("No forward traversal frames captured", frames.isNotEmpty())
            assertTrue("Incoming page was never observed", oldPageVisible.isNotEmpty())
            assertTrue("Neither native page was visible during forward traversal",
                frames.all { it })
            assertTrue("Presenter became unavailable during forward traversal",
                oldPageVisible.all { it })
            val decor = activity.window.decorView
            val dragY = decor.height * 0.7f
            val down = android.os.SystemClock.uptimeMillis()
            for ((action, x) in listOf(
                android.view.MotionEvent.ACTION_DOWN to decor.width * 0.65f,
                android.view.MotionEvent.ACTION_MOVE to decor.width * 0.45f,
                android.view.MotionEvent.ACTION_UP to decor.width * 0.35f
            )) {
                val event = android.view.MotionEvent.obtain(
                    down, android.os.SystemClock.uptimeMillis(), action, x, dragY, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
            instrumentation.waitForIdleSync()
            assertEquals("middle-content drag must not navigate", 2,
                navigator.committedRouteCount)
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("keyboard dismissed before page Back") {
                !decor.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime())
            }
            assertEquals("IME must consume Back before the page", 2,
                navigator.committedRouteCount)
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("same presenter restored after page pop") {
                navigator.committedRouteCount == 1 && navigator.isIdle &&
                    presenter.view === presenterView && presenterView.isShown && home.isShown
            }
        } finally {
            instrumentation.runOnMainSync {
                observer?.let { activity.window.decorView.viewTreeObserver.removeOnPreDrawListener(it) }
                activity.finish()
            }
        }
    }

    @Test fun sheetPredictiveCancellationAndCommitThroughRuntime() = predictiveGestureThroughRuntime(true)

    @Test fun pagePredictiveCancellationAndCommitThroughRuntime() = predictiveGestureThroughRuntime(false)

    @Test fun scopedRetirementAfterPredictivePageCancellation() =
        predictiveChildRetirementThroughRuntime(cancel = true)

    @Test fun scopedRetirementAfterPredictivePageCommit() =
        predictiveChildRetirementThroughRuntime(cancel = false)

    @Test fun scopedRetirementWaitsForMaterialSheetDrag() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedSheetRetirementDrag") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        var sheetCallback: com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback? = null
        var behavior: com.google.android.material.bottomsheet.BottomSheetBehavior<android.widget.FrameLayout>? = null
        val releases = mutableListOf<Long>()
        var sawDragging = false
        var sawHidden = false
        try {
            awaitCondition("sheet fixture home committed") {
                button("Open sheet")?.isShown == true && host.pageNavigators.size == 1 &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Home committed" }
            }
            val applicationRoot = host.rootView
            val navigation = host.pageNavigators.values.single()
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) releases.add(node)
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                assertTrue(button("Open sheet")!!.performClick())
            }
            awaitCondition("Material sheet committed") {
                button("Sheet content")?.isShown == true &&
                    navigation.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().singleOrNull()?.isAdded == true &&
                    navigation.ownedRoots.size == 2
            }
            val wrapper = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            val root = wrapper.requireView() as android.view.ViewGroup
            val sheetView = root.getChildAt(1) as android.widget.FrameLayout
            behavior = com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView)
            val callback = object : com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback() {
                override fun onSlide(bottomSheet: android.view.View, slideOffset: Float) {}
                override fun onStateChanged(bottomSheet: android.view.View, newState: Int) {
                    if (newState == com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_DRAGGING)
                        sawDragging = true
                    if (newState == com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_HIDDEN)
                        sawHidden = true
                }
            }
            sheetCallback = callback
            instrumentation.runOnMainSync { behavior!!.addBottomSheetCallback(callback) }
            val origin = IntArray(2)
            instrumentation.runOnMainSync { root.getLocationOnScreen(origin) }
            val x = origin[0] + root.width / 2
            val startY = origin[1] + sheetView.top + 32
            val endY = origin[1] + root.height - 12
            android.util.Log.i("MountedNavigationTest",
                "READY sheet-retirement-drag x=$x startY=$startY endY=$endY")
            awaitCondition("Material enters dragging from real touch input") { sawDragging }
            instrumentation.runOnMainSync {
                assertTrue("An unrelated app state change removes the Navigator during drag",
                    button("Remove sheet scope")!!.performClick())
            }
            awaitCondition("sheet Navigator is logically absent during the drag") {
                button("Recreate sheet scope")?.isShown == true
            }
            assertTrue("Retirement must not release while Material owns the drag", releases.isEmpty())
            assertTrue("Native sheet remains until Material terminal state", wrapper.isAdded)
            awaitCondition("Material reaches HIDDEN then retires the scope") {
                sawHidden && releases.count { it == navigation.navigatorNodeId } == 1 &&
                    !navigation.ownerFragment.isAdded && host.pageNavigators.isEmpty() &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Sheet result: null" }
            }
            assertEquals(listOf(navigation.navigatorNodeId), releases)
            assertSame(applicationRoot, host.rootView)
            instrumentation.runOnMainSync { assertTrue(button("Recreate sheet scope")!!.performClick()) }
            awaitCondition("new sheet Navigator mounts under the same app root") {
                host.pageNavigators.size == 1 && button("Open sheet")?.isShown == true
            }
            assertSame(applicationRoot, host.rootView)
        } finally {
            instrumentation.runOnMainSync {
                val activeBehavior = behavior
                val activeCallback = sheetCallback
                if (activeBehavior != null && activeCallback != null)
                    activeBehavior.removeBottomSheetCallback(activeCallback)
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun scopedRetirementWaitsForMaterialOutsideTap() =
        sheetDismissalRetirementThroughRuntime(accessibility = false)

    @Test fun scopedRetirementWaitsForMaterialAccessibilityDismissal() =
        sheetDismissalRetirementThroughRuntime(accessibility = true)

    @Test fun scopedRetirementWaitsForMaterialPredictiveCommit() =
        materialPredictiveRetirementThroughRuntime(cancel = false)

    @Test fun scopedRetirementWaitsForMaterialPredictiveCancellation() =
        materialPredictiveRetirementThroughRuntime(cancel = true)

    private fun materialPredictiveRetirementThroughRuntime(cancel: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString(
                if (cancel) "mountedSheetRetirementPredictiveCancel" else "mountedSheetRetirementPredictive") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        var sheetCallback: com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback? = null
        var behavior: com.google.android.material.bottomsheet.BottomSheetBehavior<android.widget.FrameLayout>? = null
        val releases = mutableListOf<Long>()
        var starts = 0
        var cancellations = 0
        var sawHidden = false
        var attachedAtStart = false
        var releasedAtStart = false
        var attachedAtCancellation = false
        var releasedAtCancellation = false
        try {
            awaitCondition("sheet fixture home committed") {
                button("Open sheet")?.isShown == true && host.pageNavigators.size == 1 &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Home committed" }
            }
            val applicationRoot = host.rootView
            val navigation = host.pageNavigators.values.single()
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) releases.add(node)
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                assertTrue(button("Open sheet")!!.performClick())
            }
            awaitCondition("Material sheet committed") {
                button("Sheet content")?.isShown == true &&
                    navigation.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().singleOrNull()?.isAdded == true &&
                    navigation.ownedRoots.size == 2
            }
            val wrapper = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            val root = wrapper.requireView() as android.view.ViewGroup
            val sheetView = root.getChildAt(1) as android.widget.FrameLayout
            behavior = com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView)
            val callback = object : com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback() {
                override fun onSlide(bottomSheet: android.view.View, slideOffset: Float) {}
                override fun onStateChanged(bottomSheet: android.view.View, newState: Int) {
                    if (newState == com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_HIDDEN)
                        sawHidden = true
                }
            }
            sheetCallback = callback
            instrumentation.runOnMainSync {
                behavior!!.addBottomSheetCallback(callback)
                val forwardStart = wrapper.interactionStarted
                wrapper.interactionStarted = {
                    forwardStart?.invoke()
                    if (++starts == 1) {
                        attachedAtStart = wrapper.isAdded
                        releasedAtStart = releases.isNotEmpty()
                        assertTrue(button("Remove sheet scope")!!.performClick())
                    }
                }
                val forwardCancel = wrapper.interactionCancelled
                wrapper.interactionCancelled = {
                    if (++cancellations == 1) {
                        attachedAtCancellation = wrapper.isAdded &&
                            navigation.ownedRoots.size == 2 &&
                            navigation.ownerFragment.childFragmentManager.fragments.any { it === wrapper }
                        releasedAtCancellation = releases.isNotEmpty()
                    }
                    forwardCancel?.invoke()
                }
            }
            android.util.Log.i("MountedNavigationTest",
                "READY sheet-retirement-predictive-${if (cancel) "cancel" else "commit"} y=1400")
            awaitCondition("native predictive back starts and removes logical scope") {
                starts > 0 && button("Recreate sheet scope")?.isShown == true
            }
            assertTrue("Material sheet remains attached at predictive start", attachedAtStart)
            assertFalse("Retirement cannot release at predictive start", releasedAtStart)
            awaitCondition("Material predictive commit reaches HIDDEN then releases") {
                (!cancel || cancellations > 0) && sawHidden &&
                    releases.count { it == navigation.navigatorNodeId } == 1 &&
                    !navigation.ownerFragment.isAdded && host.pageNavigators.isEmpty() &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Sheet result: null" }
            }
            assertTrue(starts >= 1)
            if (cancel) {
                assertEquals("Material must report one cancellation", 1, cancellations)
                assertTrue("The same sheet must remain attached at cancellation", attachedAtCancellation)
                assertFalse("Cancellation cannot release before native terminal cleanup", releasedAtCancellation)
            }
            assertEquals(listOf(navigation.navigatorNodeId), releases)
            assertSame(applicationRoot, host.rootView)
        } finally {
            instrumentation.runOnMainSync {
                val activeBehavior = behavior
                val activeCallback = sheetCallback
                if (activeBehavior != null && activeCallback != null)
                    activeBehavior.removeBottomSheetCallback(activeCallback)
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    private fun sheetDismissalRetirementThroughRuntime(accessibility: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedSheetRetirementDismissal") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        var behavior: com.google.android.material.bottomsheet.BottomSheetBehavior<android.widget.FrameLayout>? = null
        var sheetCallback: com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback? = null
        val releases = mutableListOf<Long>()
        var sawSettling = false
        var sawHidden = false
        var removedBeforeHidden = false
        var releasedAtRemoval = false
        try {
            awaitCondition("sheet fixture home committed") {
                button("Open sheet")?.isShown == true && host.pageNavigators.size == 1 &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Home committed" }
            }
            val applicationRoot = host.rootView
            val navigation = host.pageNavigators.values.single()
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) releases.add(node)
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                assertTrue(button("Open sheet")!!.performClick())
            }
            awaitCondition("Material sheet committed") {
                button("Sheet content")?.isShown == true &&
                    navigation.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().singleOrNull()?.isAdded == true &&
                    navigation.ownedRoots.size == 2
            }
            val wrapper = navigation.ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            val root = wrapper.requireView() as android.view.ViewGroup
            val sheetView = root.getChildAt(1) as android.widget.FrameLayout
            behavior = com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheetView)
            val callback = object : com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback() {
                override fun onSlide(bottomSheet: android.view.View, slideOffset: Float) {}
                override fun onStateChanged(bottomSheet: android.view.View, newState: Int) {
                    if (newState == com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_SETTLING &&
                        !sawSettling) {
                        sawSettling = true
                        removedBeforeHidden = !sawHidden && wrapper.isAdded
                        releasedAtRemoval = releases.isNotEmpty()
                        assertTrue(button("Remove sheet scope")!!.performClick())
                    }
                    if (newState == com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_HIDDEN)
                        sawHidden = true
                }
            }
            sheetCallback = callback
            instrumentation.runOnMainSync { behavior!!.addBottomSheetCallback(callback) }
            if (accessibility) instrumentation.runOnMainSync {
                assertTrue(sheetView.performAccessibilityAction(
                    android.view.accessibility.AccessibilityNodeInfo.ACTION_DISMISS, null))
            } else {
                val origin = IntArray(2)
                instrumentation.runOnMainSync {
                    root.getLocationOnScreen(origin)
                    assertTrue("Native scrim has an outside-tap region", sheetView.top > 20)
                }
                val x = origin[0] + root.width / 2f
                val y = origin[1] + sheetView.top / 2f
                val down = android.os.SystemClock.uptimeMillis()
                for (action in listOf(android.view.MotionEvent.ACTION_DOWN,
                    android.view.MotionEvent.ACTION_UP)) {
                    val event = android.view.MotionEvent.obtain(
                        down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
            }
            awaitCondition("Material dismissal overlaps logical retirement") {
                sawSettling && button("Recreate sheet scope")?.isShown == true
            }
            assertTrue("Sheet remains natively owned when retirement begins", removedBeforeHidden)
            assertFalse("Retirement cannot release before Material is hidden", releasedAtRemoval)
            awaitCondition("Material hidden precedes one scoped release") {
                sawHidden && releases.count { it == navigation.navigatorNodeId } == 1 &&
                    !navigation.ownerFragment.isAdded && host.pageNavigators.isEmpty() &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Sheet result: null" }
            }
            assertEquals(listOf(navigation.navigatorNodeId), releases)
            assertSame(applicationRoot, host.rootView)
        } finally {
            instrumentation.runOnMainSync {
                val activeBehavior = behavior
                val activeCallback = sheetCallback
                if (activeBehavior != null && activeCallback != null)
                    activeBehavior.removeBottomSheetCallback(activeCallback)
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun nestedParentRetirementReleasesChildBeforeParentThroughRuntime() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedNestedRetirement") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        val host = NativelyAndroidHost.shared
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        val released = mutableListOf<Long>()
        try {
            awaitCondition("both nested navigators committed") {
                button("Push child detail")?.isShown == true && host.pageNavigators.size == 2
            }
            Thread.sleep(1000)
            val applicationRoot = host.rootView
            assertNotNull(applicationRoot)
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) released.add(node)
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
            }
            val childButton = button("Push child detail")!!
            val ancestors = generateSequence(childButton as android.view.View?) {
                it.parent as? android.view.View
            }.toList()
            val child = host.pageNavigators.values.flatMap { navigation ->
                navigation.ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelyRouteFragment>()
                    .map { navigation to it }
            }.filter { (_, fragment) -> ancestors.any { it === fragment.view } }
                .minBy { (_, fragment) -> ancestors.indexOfFirst { it === fragment.view } }.first
            val parent = host.pageNavigators.values.single { it !== child }
            instrumentation.runOnMainSync { assertTrue(childButton.performClick()) }
            awaitCondition("child detail committed") {
                button("Pop child detail")?.isShown == true &&
                    child.committedFragmentBackRoot != null
            }
            instrumentation.runOnMainSync { assertTrue(button("Push parent detail")!!.performClick()) }
            awaitCondition("parent detail committed") {
                button("Pop parent detail")?.isShown == true &&
                    parent.committedFragmentBackRoot != null
            }
            instrumentation.runOnMainSync { assertTrue(button("Remove parent")!!.performClick()) }
            awaitCondition("descendant results settled") {
                host.registry.values.filterIsInstance<android.widget.TextView>()
                    .any { it.text.toString() == "Settlement order: child:null, parent:null" }
            }
            awaitCondition("descendant native owners released") {
                released.size == 2 && host.pageNavigators.isEmpty()
            }
            assertEquals(listOf(child.navigatorNodeId, parent.navigatorNodeId), released)
            assertSame(applicationRoot, host.rootView)
            instrumentation.runOnMainSync { assertTrue(button("Recreate parent")!!.performClick()) }
            awaitCondition("new parent and child mount") {
                host.pageNavigators.size == 2 && button("Push child detail")?.isShown == true
            }
            assertSame(applicationRoot, host.rootView)
            assertFalse(host.pageNavigators.containsKey(child.navigatorNodeId))
            assertFalse(host.pageNavigators.containsKey(parent.navigatorNodeId))
            instrumentation.runOnMainSync { assertTrue(button("Push child detail")!!.performClick()) }
            awaitCondition("recreated child detail committed") {
                button("Pop child detail")?.isShown == true
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop child detail")!!.performClick()) }
            awaitCondition("recreated child returned home") {
                button("Push child detail")?.isShown == true
            }
            instrumentation.runOnMainSync { assertTrue(button("Push parent detail")!!.performClick()) }
            awaitCondition("recreated parent detail committed") {
                button("Pop parent detail")?.isShown == true
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop parent detail")!!.performClick()) }
            awaitCondition("recreated parent returned home") {
                button("Push parent detail")?.isShown == true
            }
        } finally {
            instrumentation.runOnMainSync {
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun scopedRetirementAfterProgrammaticPagePush() =
        programmaticPageRetirementThroughRuntime(pop = false)

    @Test fun scopedRetirementSurvivesGeometryChangeDuringPagePush() =
        programmaticPageRetirementThroughRuntime(pop = false, geometryDuringLease = true)

    @Test fun scopedRetirementDuringFullScreenModalPush() =
        fullScreenModalRetirementThroughRuntime(pop = false)

    @Test fun scopedRetirementDuringFullScreenModalPop() =
        fullScreenModalRetirementThroughRuntime(pop = true)

    private fun fullScreenModalRetirementThroughRuntime(pop: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedModalRetirement") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        val releases = mutableListOf<Long>()
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        var transitionStarts = 0
        var transitionEnds = 0
        var removalRequested = false
        var releasedBeforeTransitionEnd = false
        var logicallyRemovedBeforeTransitionEnd = false
        val trackedTransitions = mutableListOf<androidx.transition.Transition>()
        var lifecycleObserver: androidx.fragment.app.FragmentManager.FragmentLifecycleCallbacks? = null
        var observedManager: androidx.fragment.app.FragmentManager? = null
        val listener = object : androidx.transition.Transition.TransitionListener {
            override fun onTransitionStart(transition: androidx.transition.Transition) {
                transitionStarts++
                if (!removalRequested) {
                    removalRequested = true
                    assertTrue(button("Remove modal scope")!!.performClick())
                }
            }
            override fun onTransitionEnd(transition: androidx.transition.Transition) {
                logicallyRemovedBeforeTransitionEnd =
                    button("Recreate modal scope")?.isShown == true
                transitionEnds++
            }
            override fun onTransitionCancel(transition: androidx.transition.Transition) {}
            override fun onTransitionPause(transition: androidx.transition.Transition) {}
            override fun onTransitionResume(transition: androidx.transition.Transition) {}
        }
        try {
            awaitCondition("modal fixture home committed") {
                button("Open modal")?.isShown == true && host.pageNavigators.size == 1 &&
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Home committed" }
            }
            val applicationRoot = host.rootView
            val navigation = host.pageNavigators.values.single()
            val manager = navigation.ownerFragment.childFragmentManager
            observedManager = manager
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) {
                        if (transitionEnds == 0) releasedBeforeTransitionEnd = true
                        releases.add(node)
                    }
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
                if (!pop) {
                    val callback = object : androidx.fragment.app.FragmentManager.FragmentLifecycleCallbacks() {
                        override fun onFragmentCreated(
                            fm: androidx.fragment.app.FragmentManager,
                            fragment: androidx.fragment.app.Fragment,
                            savedInstanceState: android.os.Bundle?,
                        ) {
                            if (fragment !is NativelyRouteFragment || fragment.tag?.endsWith(":2") != true) return
                            val transition = fragment.enterTransition as androidx.transition.Transition
                            trackedTransitions.add(transition)
                            transition.addListener(listener)
                        }
                    }
                    lifecycleObserver = callback
                    manager.registerFragmentLifecycleCallbacks(callback, false)
                }
                assertTrue(button("Open modal")!!.performClick())
            }
            if (pop) {
                awaitCondition("full-screen modal committed") {
                    button("Pop modal")?.isShown == true && navigation.ownedRoots.size == 2 &&
                        navigation.committedFragmentBackRoot != null &&
                        manager.fragments.filterIsInstance<NativelyRouteFragment>()
                            .any { it.tag?.endsWith(":2") == true }
                }
                instrumentation.runOnMainSync {
                    val modal = manager.fragments.filterIsInstance<NativelyRouteFragment>()
                        .single { it.tag?.endsWith(":2") == true }
                    for (transition in listOfNotNull(
                        modal.returnTransition as? androidx.transition.Transition,
                        modal.exitTransition as? androidx.transition.Transition,
                    ).distinct()) {
                        trackedTransitions.add(transition)
                        transition.addListener(listener)
                    }
                    assertTrue(button("Pop modal")!!.performClick())
                }
            }
            awaitCondition("FragmentManager modal transition starts") { transitionStarts > 0 }
            assertTrue("Removal triggered by native transition start", removalRequested)
            awaitCondition("modal Navigator disappears logically") {
                button("Recreate modal scope")?.isShown == true
            }
            awaitCondition("modal transition ends and owner releases once") {
                transitionEnds > 0 && releases == listOf(navigation.navigatorNodeId) &&
                    !navigation.ownerFragment.isAdded && host.pageNavigators.isEmpty()
            }
            assertFalse("Scope cannot release before the FragmentManager transition ends",
                releasedBeforeTransitionEnd)
            assertTrue("Logical removal must overlap the modal transition",
                logicallyRemovedBeforeTransitionEnd)
            assertSame(applicationRoot, host.rootView)
            awaitCondition("modal result settles once") {
                host.registry.values.filterIsInstance<android.widget.TextView>()
                    .any { it.text.toString() == "Modal result: ${if (pop) "done" else "null"}" }
            }
            assertEquals(listOf(navigation.navigatorNodeId), releases)
        } finally {
            instrumentation.runOnMainSync {
                trackedTransitions.forEach { it.removeListener(listener) }
                lifecycleObserver?.let { callback ->
                    observedManager?.unregisterFragmentLifecycleCallbacks(callback)
                }
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    @Test fun scopedRetirementAfterProgrammaticPagePop() =
        programmaticPageRetirementThroughRuntime(pop = true)

    @Test fun scopedRetirementRecreatesNavigatorBeforeOldRelease() =
        programmaticPageRetirementThroughRuntime(pop = false, recreateBeforeRelease = true)

    @Test fun scopedRetirementDeliversOldRouteMetricsAfterReplacementMounts() =
        programmaticPageRetirementThroughRuntime(
            pop = true,
            recreateBeforeRelease = true,
            metricsAfterReplacement = true,
        )

    private fun programmaticPageRetirementThroughRuntime(
        pop: Boolean,
        recreateBeforeRelease: Boolean = false,
        geometryDuringLease: Boolean = false,
        metricsAfterReplacement: Boolean = false,
    ) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRetirementProgrammatic") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        var priorDispatcher: ((Long, String, ByteArray?) -> Unit)? = null
        var observer: ((Long, String, ByteArray?) -> Unit)? = null
        val releases = mutableListOf<Long>()
        val oldMetricsAfterReplacement = mutableListOf<ByteArray>()
        var replacementIdForObservation: Long? = null
        var oldMetricHadThreeOwners = false
        var transitionStarts = 0
        var transitionEnds = 0
        val transitionListener = object : androidx.transition.Transition.TransitionListener {
            override fun onTransitionStart(transition: androidx.transition.Transition) { transitionStarts++ }
            override fun onTransitionEnd(transition: androidx.transition.Transition) { transitionEnds++ }
            override fun onTransitionCancel(transition: androidx.transition.Transition) {}
            override fun onTransitionPause(transition: androidx.transition.Transition) {}
            override fun onTransitionResume(transition: androidx.transition.Transition) {}
        }
        var trackedTransition: androidx.transition.Transition? = null
        var fragmentObserver: androidx.fragment.app.FragmentManager.FragmentLifecycleCallbacks? = null
        var observedManager: androidx.fragment.app.FragmentManager? = null
        try {
            awaitCondition("both sibling roots committed") {
                button("Push A then retire")?.isShown == true &&
                    button("Push B detail")?.isShown == true && host.pageNavigators.size == 2
            }
            Thread.sleep(1000)
            val aButton = button("Push A then retire")!!
            val ancestors = generateSequence(aButton as android.view.View?) {
                it.parent as? android.view.View
            }.toList()
            val a = host.pageNavigators.values.flatMap { navigation ->
                navigation.ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelyRouteFragment>()
                    .map { navigation to it }
            }.filter { (_, fragment) -> ancestors.any { it === fragment.view } }
                .minBy { (_, fragment) -> ancestors.indexOfFirst { it === fragment.view } }.first
            val b = host.pageNavigators.values.single { it !== a }
            val manager = a.ownerFragment.childFragmentManager
            observedManager = manager
            instrumentation.runOnMainSync {
                priorDispatcher = host.eventDispatcher
                val forwarding = priorDispatcher
                observer = { node, name, bytes ->
                    if (name == "navigation" && bytes?.getOrNull(2)?.toInt() == 8) releases.add(node)
                    if (name == "navigation" && node == a.navigatorNodeId &&
                        bytes?.getOrNull(2)?.toInt() == 2 && replacementIdForObservation != null &&
                        releases.isEmpty()) {
                        oldMetricsAfterReplacement.add(bytes.copyOf())
                        oldMetricHadThreeOwners = host.pageNavigators[a.navigatorNodeId] === a &&
                            host.pageNavigators[replacementIdForObservation] != null &&
                            host.pageNavigators[b.navigatorNodeId] === b
                    }
                    forwarding?.invoke(node, name, bytes)
                }
                host.eventDispatcher = observer
            }
            if (pop) {
                instrumentation.runOnMainSync { assertTrue(button("Push A detail")!!.performClick()) }
                awaitCondition("A detail committed before pop") {
                    button("Pop A then retire")?.isShown == true && a.committedFragmentBackRoot != null
                }
                val detailButton = button("Pop A then retire")!!
                val detailAncestors = generateSequence(detailButton as android.view.View?) {
                    it.parent as? android.view.View
                }.toList()
                instrumentation.runOnMainSync {
                    val detail = manager.fragments.filterIsInstance<NativelyRouteFragment>()
                        .single { fragment -> detailAncestors.any { it === fragment.view } }
                    val transition = detail.returnTransition as androidx.transition.Transition
                    trackedTransition = transition
                    transition.addListener(transitionListener)
                }
            } else instrumentation.runOnMainSync {
                val callback = object : androidx.fragment.app.FragmentManager.FragmentLifecycleCallbacks() {
                    override fun onFragmentCreated(
                        fm: androidx.fragment.app.FragmentManager,
                        fragment: androidx.fragment.app.Fragment,
                        savedInstanceState: android.os.Bundle?,
                    ) {
                        if (fragment !is NativelyRouteFragment) return
                        val transition = fragment.enterTransition as androidx.transition.Transition
                        trackedTransition = transition
                        transition.addListener(transitionListener)
                    }
                }
                fragmentObserver = callback
                manager.registerFragmentLifecycleCallbacks(callback, false)
            }
            instrumentation.runOnMainSync {
                assertTrue(button(if (pop) "Pop A then retire" else "Push A then retire")!!.performClick())
            }
            awaitCondition("A logical subtree removed") { button("Recreate A")?.isShown == true }
            assertTrue("FragmentManager transition must have started before logical removal", transitionStarts > 0)
            assertEquals("Retirement must overlap the live FragmentManager transition", 0, transitionEnds)
            if (geometryDuringLease) {
                assertTrue("Native owner must still hold the leased branch", releases.isEmpty())
                val root = host.rootView!!
                val originalWidth = root.width
                val originalHeight = root.height
                val originalLogicalHeight = host.sampleEnvironment().logicalHeight
                instrumentation.runOnMainSync {
                    // A real root-size change sends a new environment packet to Dart,
                    // forcing broad layout/materialization while A is detached.
                    root.layout(0, 0, originalWidth, originalHeight - 80)
                }
                assertEquals(originalHeight - 80, root.height)
                assertTrue("Root metrics must change during the active lease",
                    host.sampleEnvironment().logicalHeight < originalLogicalHeight)
                assertSame("The sibling owner is not replaced by A's lease", b,
                    host.pageNavigators[b.navigatorNodeId])
            }
            if (recreateBeforeRelease) {
                assertTrue("Old Navigator must still await native release", releases.isEmpty())
                instrumentation.runOnMainSync { assertTrue(button("Recreate A")!!.performClick()) }
                awaitCondition("replacement Navigator mounts before old release") {
                    host.pageNavigators.values.any {
                        it !== a && it !== b && it.ownerFragment.isAdded
                    }
                }
                assertTrue("Replacement Navigator needs a new native identity",
                    host.pageNavigators.keys.any { it != a.navigatorNodeId && it != b.navigatorNodeId })
                replacementIdForObservation = host.pageNavigators.keys.single {
                    it != a.navigatorNodeId && it != b.navigatorNodeId
                }
            }
            if (metricsAfterReplacement) {
                assertTrue("Old native owner must still be leased", releases.isEmpty())
                instrumentation.runOnMainSync {
                    val oldRoute = manager.fragments.filterIsInstance<NativelyRouteFragment>()
                        .last { it.view != null }
                    val oldView = oldRoute.requireView()
                    oldView.layout(oldView.left, oldView.top, oldView.right, oldView.bottom - 16)
                    oldView.invalidate()
                }
                awaitCondition("old route publishes native metrics after A2 mounts") {
                    oldMetricsAfterReplacement.isNotEmpty()
                }
                assertTrue("Metrics callback must see old A, new A2 and B concurrently",
                    oldMetricHadThreeOwners)
                val oldMetrics = ByteBuffer.wrap(oldMetricsAfterReplacement.first())
                    .order(ByteOrder.LITTLE_ENDIAN)
                assertEquals("Metrics must retain old A's Navigator identity",
                    a.navigatorNodeId, oldMetrics.getLong(15))
                assertTrue("Old metrics must retain a native transaction identity",
                    oldMetrics.getLong(23) > 0)
                assertTrue("Old metrics must name its presentation",
                    oldMetrics.getLong(39) > 0)
                assertTrue("Old view geometry must advance its metrics generation",
                    oldMetrics.getLong(47) > 1)
            }
            awaitCondition("A native owner released once") {
                releases.count { it == a.navigatorNodeId } == 1 &&
                    !a.ownerFragment.isAdded &&
                    (if (recreateBeforeRelease) host.pageNavigators.size == 2
                     else host.pageNavigators.values.singleOrNull() === b)
            }
            assertEquals(listOf(a.navigatorNodeId), releases)
            assertTrue(b.ownerFragment.isAdded)
            if (recreateBeforeRelease) {
                val replacement = host.pageNavigators.values.single { it !== b }
                assertTrue(replacement.ownerFragment.isAdded)
                awaitCondition("replacement A root becomes navigable") {
                    button("Push A detail")?.isShown == true
                }
                Thread.sleep(1000)
                instrumentation.runOnMainSync { assertTrue(button("Push A detail")!!.performClick()) }
                awaitCondition("replacement A detail commits") {
                    button("Pop A detail")?.isShown == true &&
                        replacement.committedFragmentBackRoot != null
                }
                instrumentation.runOnMainSync { assertTrue(button("Pop A detail")!!.performClick()) }
                awaitCondition("replacement A result settles") {
                    host.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString().contains("A result: done") }
                }
                assertEquals(listOf(a.navigatorNodeId), releases)
            }
            awaitCondition("A result settles after page ${if (pop) "pop" else "push"}") {
                host.registry.values.filterIsInstance<android.widget.TextView>()
                    .any { it.text.toString().contains("A result: ${if (pop || recreateBeforeRelease) "done" else "null"}") }
            }
            instrumentation.runOnMainSync { assertTrue(button("Push B detail")!!.performClick()) }
            awaitCondition("B can push after A retirement") {
                button("Pop B detail")?.isShown == true && b.committedFragmentBackRoot != null
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop B detail")!!.performClick()) }
            awaitCondition("B result settles after A retirement") {
                host.registry.values.filterIsInstance<android.widget.TextView>()
                    .any { it.text.toString().contains("B result: done") }
            }
            assertEquals(listOf(a.navigatorNodeId), releases)
        } finally {
            instrumentation.runOnMainSync {
                trackedTransition?.removeListener(transitionListener)
                fragmentObserver?.let { callback ->
                    observedManager?.unregisterFragmentLifecycleCallbacks(callback)
                }
                if (host.eventDispatcher === observer) host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    private fun predictiveChildRetirementThroughRuntime(cancel: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedRetirementPredictive") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        awaitCondition("mounted activity owns input focus") { activity.hasWindowFocus() }
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        try {
            awaitCondition("nested child route committed") {
                button("Push child detail")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.size == 2 &&
                    NativelyAndroidHost.shared.pageNavigators.values.all {
                        it.ownerFragment.childFragmentManager.fragments
                            .filterIsInstance<NativelyRouteFragment>().size == 1
                    }
            }
            Thread.sleep(1000)
            instrumentation.runOnMainSync { assertTrue(button("Push child detail")!!.performClick()) }
            awaitCondition("child detail committed") { button("Pop child detail")?.isShown == true }
            val detail = button("Pop child detail")!!
            val ancestors = generateSequence(detail as android.view.View?) {
                it.parent as? android.view.View
            }.toList()
            val (navigation, nativeDetail) = NativelyAndroidHost.shared.pageNavigators.values
                .flatMap { navigation ->
                    navigation.ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelyRouteFragment>()
                        .map { navigation to it }
                }
                .filter { (_, fragment) -> ancestors.any { it === fragment.view } }
                .minBy { (_, fragment) -> ancestors.indexOfFirst { it === fragment.view } }
            val owner = navigation.ownerFragment
            val manager = owner.childFragmentManager
            awaitCondition("child FragmentManager owns system back") {
                navigation.committedFragmentBackRoot != null &&
                    activity.supportFragmentManager.primaryNavigationFragment === owner &&
                    manager.backStackEntryCount == 1
            }
            var starts = 0
            var progresses = 0
            var cancellations = 0
            var commits = 0
            var commitsAtCancellation = -1
            var backStackEntriesAtCancellation = -1
            var detailAttachedAtCancellation = false
            val observer = object : androidx.fragment.app.FragmentManager.OnBackStackChangedListener {
                override fun onBackStackChanged() {}
                override fun onBackStackChangeStarted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (pop && fragment === nativeDetail) starts++
                }
                override fun onBackStackChangeProgressed(backEvent: androidx.activity.BackEventCompat) {
                    progresses++
                }
                override fun onBackStackChangeCancelled() {
                    cancellations++
                    commitsAtCancellation = commits
                    backStackEntriesAtCancellation = manager.backStackEntryCount
                    detailAttachedAtCancellation = nativeDetail.isAdded
                }
                override fun onBackStackChangeCommitted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (pop && fragment === nativeDetail) commits++
                }
            }
            instrumentation.runOnMainSync { manager.addOnBackStackChangedListener(observer) }
            val view = nativeDetail.requireView().rootView
            val origin = IntArray(2)
            instrumentation.runOnMainSync { view.getLocationOnScreen(origin) }
            val y = (origin[1] + view.height / 2f).toInt()
            android.util.Log.i("MountedNavigationTest",
                "READY predictive-${if (cancel) "cancel" else "commit"} y=$y width=${view.width} focus=${activity.hasWindowFocus()}")
            awaitCondition("FragmentManager owns predictive start and progress") {
                starts > 0 && progresses > 0
            }
            instrumentation.runOnMainSync { assertTrue(button("Remove child")!!.performClick()) }
            awaitCondition("child logically removed while native interaction remains") {
                button("Recreate child")?.isShown == true && owner.isAdded
            }
            awaitCondition("FragmentManager reaches predictive terminal callback") {
                if (cancel) cancellations > 0 else commits > 0
            }
            awaitCondition("child release and exactly one null result after terminal back") {
                !owner.isAdded && button("Push parent detail")?.isShown == true &&
                    NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.TextView>()
                        .any { it.text.toString() == "Settlement order: child:null" }
            }
            assertEquals(if (cancel) 1 else 0, cancellations)
            if (cancel) {
                assertEquals(0, commitsAtCancellation)
                assertTrue(backStackEntriesAtCancellation > 0)
                assertTrue(detailAttachedAtCancellation)
                // Retirement's own back-stack removal is a subsequent native commit.
                assertEquals(1, commits)
            } else {
                assertEquals(1, commits)
            }
            instrumentation.runOnMainSync { manager.removeOnBackStackChangedListener(observer) }
            instrumentation.runOnMainSync { assertTrue(button("Push parent detail")!!.performClick()) }
            awaitCondition("parent detail committed after child retirement") {
                button("Pop parent detail")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.any {
                        it.navigatorNodeId != navigation.navigatorNodeId &&
                            it.committedFragmentBackRoot != null &&
                            it.ownerFragment.childFragmentManager.backStackEntryCount == 1
                    }
            }
            instrumentation.runOnMainSync { assertTrue(button("Pop parent detail")!!.performClick()) }
            awaitCondition("parent result settles after child retirement") {
                NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.TextView>()
                    .any { it.text.toString() == "Settlement order: child:null, parent:done" }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    private fun predictiveGestureThroughRuntime(sheetPresentation: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString(
                if (sheetPresentation) "mountedSheetPredictive" else "mountedPagePredictive") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        fun frame() {
            val ready = CountDownLatch(1)
            instrumentation.runOnMainSync {
                Choreographer.getInstance().postFrameCallback { ready.countDown() }
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS))
        }
        fun gesture(width: Float, y: Float, cancel: Boolean) {
            val down = android.os.SystemClock.uptimeMillis()
            fun motion(action: Int, x: Float) {
                val event = android.view.MotionEvent.obtain(
                    down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
            motion(android.view.MotionEvent.ACTION_DOWN, 1f)
            for (i in 1..12) { motion(android.view.MotionEvent.ACTION_MOVE, width * .045f * i); frame() }
            if (cancel) for (i in 11 downTo 0) {
                motion(android.view.MotionEvent.ACTION_MOVE, maxOf(1f, width * .045f * i)); frame()
            }
            motion(android.view.MotionEvent.ACTION_UP, if (cancel) 1f else width * .54f)
        }
        try {
            awaitCondition("first route committed") {
                button("Push details")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 1 && it.isIdle
                    } == true
            }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("native detail committed") {
                button("Pop details")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.let {
                        it.committedRouteCount == 2 && it.isIdle
                    } == true &&
                    scopeFragments(activity).any {
                        if (sheetPresentation) it is NativelySheetFragment
                        else it is NativelyRouteFragment && it.tag?.endsWith(":2") == true
                    }
            }
            val nativeOwner = if (sheetPresentation)
                scopeFragments(activity).filterIsInstance<NativelySheetFragment>().single()
            else scopeFragments(activity).filterIsInstance<NativelyRouteFragment>()
                .single { it.tag?.endsWith(":2") == true }
            assertTrue(nativeOwner.parentFragment is NativelyNavigatorOwnerFragment)
            var starts = 0
            var progresses = 0
            var cancellations = 0
            var commits = 0
            val childManager = (nativeOwner.parentFragment as NativelyNavigatorOwnerFragment).childFragmentManager
            val observer = object : androidx.fragment.app.FragmentManager.OnBackStackChangedListener {
                override fun onBackStackChanged() {}
                override fun onBackStackChangeStarted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === nativeOwner && pop) starts++
                }
                override fun onBackStackChangeProgressed(backEvent: androidx.activity.BackEventCompat) {
                    progresses++
                }
                override fun onBackStackChangeCancelled() { cancellations++ }
                override fun onBackStackChangeCommitted(fragment: androidx.fragment.app.Fragment, pop: Boolean) {
                    if (fragment === nativeOwner && pop) commits++
                }
            }
            instrumentation.runOnMainSync { childManager.addOnBackStackChangedListener(observer) }
            val detail = button("Pop details")!!
            val root = detail.parent
            val view = nativeOwner.requireView().rootView
            gesture(view.width.toFloat(), view.height / 2f, cancel = true)
            awaitCondition("predictive cancellation retains the same native owner and Dart route") {
                scopeFragments(activity).any { it === nativeOwner } &&
                    button("Pop details") === detail && detail.parent === root && detail.isShown &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 2
            }
            if (sheetPresentation) {
                // Material owns sheet predictive motion through the dialog-window callback.
                assertEquals(0, starts)
                assertEquals(0, progresses)
                assertEquals(0, cancellations)
            } else {
                assertTrue("child FragmentManager owns predictive start", starts > 0)
                assertTrue("child FragmentManager owns predictive progress", progresses > 0)
                assertTrue("child FragmentManager sees predictive cancellation", cancellations > 0)
            }
            gesture(view.width.toFloat(), view.height / 2f, cancel = false)
            awaitCondition("predictive commit releases exactly one route") {
                button("Push details") === home && home.isShown &&
                    button("Pop details") == null &&
                    scopeFragments(activity).none { it === nativeOwner } &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
            if (sheetPresentation) assertEquals(0, commits)
            else assertTrue("child FragmentManager owns committed pop", commits > 0)
            instrumentation.runOnMainSync { childManager.removeOnBackStackChangedListener(observer) }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun firstRoutePushPop() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedNavigation") == "true")
        val suffixRemoval = InstrumentationRegistry.getArguments().getString("suffixRemoval") == "true"
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 30000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        fun routeManager() = NativelyAndroidHost.shared.pageNavigators.values.single().ownerFragment.childFragmentManager
        try {
            if (InstrumentationRegistry.getArguments().getString("editorNavigation") == "true") {
                awaitCondition("editor route committed and resumed") {
                    button("Focus editor")?.isShown == true &&
                        activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true &&
                        NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>()
                            .singleOrNull()?.importantForAutofill == android.view.View.IMPORTANT_FOR_AUTOFILL_YES
                }
                lateinit var editor: android.widget.EditText
                instrumentation.runOnMainSync {
                    editor = NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>().single()
                    assertTrue(button("Focus editor")!!.performClick())
                }
                awaitCondition("editor focused") { editor.hasFocus() }
                instrumentation.runOnMainSync { assertTrue(button("Cover editor")!!.performClick()) }
                awaitCondition("covered editor loses focus and autofill eligibility") {
                    button("Reveal editor")?.isShown == true && !editor.hasFocus() &&
                        editor.importantForAutofill == android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                }
                instrumentation.runOnMainSync { assertTrue(button("Reveal editor")!!.performClick()) }
                awaitCondition("editor revealed with retained native identity") {
                    button("Cover editor")?.isShown == true && button("Reveal editor") == null &&
                        editor.isShown && !editor.hasFocus() &&
                        editor.importantForAutofill != android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                }
                instrumentation.runOnMainSync {
                    assertSame(editor, NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>().single())
                    assertEquals("Retained editor", editor.text.toString())
                }
                return
            }
            awaitCondition("first Dart route presented") {
                button("Push details")?.let { it.isShown && it.isEnabled } == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.ownedRoots?.size == 1 &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.isIdle == true &&
                    activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true
            }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("Dart push presented second route") {
                button(if (suffixRemoval) "Push third" else "Pop details")?.let { it.isShown && it.isEnabled } == true &&
                    routeManager().backStackEntryCount == 1 &&
                    routeManager().fragments.lastOrNull()?.isResumed == true
            }
            if (suffixRemoval) {
                instrumentation.runOnMainSync { assertTrue(button("Push third")!!.performClick()) }
                awaitCondition("third route presented") {
                    button("Return home")?.isShown == true &&
                        routeManager().backStackEntryCount == 2 &&
                        routeManager().fragments.lastOrNull()?.isResumed == true
                }
                instrumentation.runOnMainSync { assertTrue(button("Return home")!!.performClick()) }
                awaitCondition("suffix removed through application runtime") {
                    button("Push details") === home && home.isShown &&
                        button("Push third") == null && button("Return home") == null &&
                        routeManager().backStackEntryCount == 0 &&
                        NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
                }
                return
            }
            instrumentation.runOnMainSync {
                assertTrue(NativelyAndroidHost.shared.registry.values.any { it === home })
                assertTrue(button("Pop details")!!.performClick())
            }
            awaitCondition("Dart pop result and native release") {
                button("Push again (done)") === home && home.isShown &&
                    button("Pop details") == null &&
                    routeManager().backStackEntryCount == 0 &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("second public push presented") {
                button("Pop details")?.isShown == true &&
                    routeManager().backStackEntryCount == 1 &&
                    routeManager().fragments.lastOrNull()?.isResumed == true
            }
            // Platform back enters the production FragmentManager callback path.
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("native back returns null and releases detail") {
                button("Push details") === home && home.isShown &&
                    button("Pop details") == null &&
                    routeManager().backStackEntryCount == 0 &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }
}

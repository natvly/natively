package com.natively.android

import android.view.LayoutInflater
import android.view.View
import android.widget.FrameLayout
import androidx.fragment.app.FragmentActivity
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Robolectric
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyRouteFragmentTest {
    @Test
    fun nativeViewportTracksRegistryContainerWithoutChangingContentFrames() {
        val context = RuntimeEnvironment.getApplication()
        val host = NativelyAndroidHost({ context })
        val parent = NativelyViewGroup(context)
        fun layout(width: Int, height: Int) {
            repeat(2) {
                parent.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
                parent.layout(0, 0, width, height)
            }
        }
        layout(400, 800)
        val route = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val fragment = NativelyRouteFragment()
        fragment.bind(host, NativelyNavigationTransaction(identity, emptyList(), listOf(route)), route)
        val viewport = fragment.onCreateView(LayoutInflater.from(context), parent, null) as NativelyViewGroup
        parent.addView(viewport)
        val content = View(context).apply { layoutParams = NativelyViewGroup.LayoutParams(7, 11, 120, 60) }
        viewport.addView(content)
        layout(400, 800)
        assertEquals(400, viewport.width)
        assertEquals(800, viewport.height)
        layout(800, 400)
        assertEquals(800, viewport.width)
        assertEquals(400, viewport.height)
        assertEquals(7, content.left)
        assertEquals(11, content.top)
        assertEquals(120, content.width)
        assertEquals(60, content.height)
        fragment.closeSession()
        fragment.onDestroyView()
    }

    @Test
    fun allIncomingFragmentsMustAttachCurrentContentBeforeTransactionBegins() {
        val context = RuntimeEnvironment.getApplication()
        val host = NativelyAndroidHost({ context })
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val routes = listOf(
            NativelyNavigationPresentation(1, 1, 10, 0, 0),
            NativelyNavigationPresentation(2, 2, 20, 0, 0))
        val transaction = NativelyNavigationTransaction(identity, emptyList(), routes)
        val fragments = routes.map { route ->
            host.registry[route.root] = View(context)
            NativelyRouteFragment().also { fragment ->
                fragment.bind(host, transaction, route)
                val view = fragment.onCreateView(LayoutInflater.from(context), null, null)
                fragment.onViewCreated(view, null)
                view.layout(0, 0, 400, 800)
                view.viewTreeObserver.dispatchOnPreDraw()
            }
        }
        assertTrue(fragments[0].contentReady(identity, 1))
        assertNull(transaction.begin(identity))
        assertTrue(fragments[0].begin(identity))
        assertTrue(fragments[1].contentReady(identity, 1))
        assertTrue(transaction.requestBegin(identity))
        assertTrue(fragments[1].begin(identity))
        routes.forEach { route ->
            val view = host.registry[route.root]!!.parent as View
            view.measure(View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY))
            view.layout(0, 0, 400, 800)
            view.viewTreeObserver.dispatchOnPreDraw()
        }
        assertEquals(1, transaction.phase)
        fragments.forEach { it.onDestroyView() }
    }

    @Test
    fun fragmentManagerRemovalRetainsRegistryContentUntilRelease() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup()
        val activity = controller.get()
        val parent = FrameLayout(activity).apply { id = View.generateViewId() }
        activity.setContentView(parent)
        val host = NativelyAndroidHost({ activity })
        host.density = 1f
        val content = View(activity)
        host.registry[10] = content
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val fragment = NativelyRouteFragment()
        val presentation = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val transaction = NativelyNavigationTransaction(identity, emptyList(), listOf(presentation))
        fragment.bind(host, transaction, presentation)
        var metricsCount = 0
        host.eventDispatcher = { _, type, _ -> if (type == "navigation") metricsCount++ }
        activity.supportFragmentManager.beginTransaction()
            .setReorderingAllowed(true).add(parent.id, fragment).commitNow()
        val viewport = fragment.requireView()
        viewport.layout(0, 0, 400, 800)
        viewport.viewTreeObserver.dispatchOnPreDraw()
        assertEquals(1, metricsCount)
        assertTrue(fragment.contentReady(identity, 1))
        assertTrue(transaction.requestBegin(identity))
        assertTrue(fragment.begin(identity))
        assertSame(viewport, content.parent)

        activity.supportFragmentManager.beginTransaction().remove(fragment).commitNow()
        assertNull(fragment.view)
        assertNull(content.parent)
        assertSame(content, host.registry[10])
        controller.pause().stop().destroy()
    }

    @Test
    fun measuredContentMustMatchLatestGenerationBeforeEntry() {
        val context = RuntimeEnvironment.getApplication()
        val host = NativelyAndroidHost({ context })
        host.density = 1f
        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val presentation = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val content = View(context)
        host.registry[10] = content
        val events = mutableListOf<ByteArray>()
        host.eventDispatcher = dispatcher@ { target, type, payload ->
            if (type == "__natively_runtime_frame__") {
                assertEquals(0L, target)
                assertNull(payload)
                return@dispatcher
            }
            assertEquals(9L, target)
            assertEquals("navigation", type)
            events.add(requireNotNull(payload))
        }
        val fragment = NativelyRouteFragment()
        val transaction = NativelyNavigationTransaction(identity, emptyList(), listOf(presentation))
        fragment.bind(host, transaction, presentation)
        val container = fragment.onCreateView(LayoutInflater.from(context), null, null)
        fragment.onViewCreated(container, null)
        assertFalse(fragment.begin(identity))
        assertFalse(fragment.contentReady(identity, 1))
        container.layout(0, 0, 400, 800)
        assertTrue(container.viewTreeObserver.dispatchOnPreDraw()) // Drawing cancelled.
        assertEquals(1, events.size)
        val bytes = ByteBuffer.wrap(events.single()).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(2, bytes.get(2).toInt()) // Metrics event.
        assertEquals(1L, bytes.getLong(47)) // Metrics generation.
        assertEquals(400.0, bytes.getDouble(63), 0.0)
        assertEquals(800.0, bytes.getDouble(71), 0.0)
        repeat(2) { assertTrue(fragment.acceptsContentReady(identity, 1)) }
        assertFalse(fragment.acceptsContentReady(identity.copy(transaction = 3), 1))
        assertNull(content.parent)
        assertEquals(1, events.size)
        assertTrue(fragment.contentReady(identity, 1))
        assertSame(container, content.parent)
        assertTrue(transaction.requestBegin(identity))

        container.layout(0, 0, 800, 400)
        assertFalse(fragment.acceptsContentReady(identity, 1))
        assertEquals(1, events.size)
        assertFalse(fragment.begin(identity))
        assertEquals(2, events.size)
        assertFalse(fragment.contentReady(identity, 1))
        assertFalse(fragment.contentReady(identity.copy(transaction = 3), 2))
        assertTrue(fragment.contentReady(identity, 2))
        content.requestLayout()
        assertEquals(0, transaction.phase)
        assertTrue(fragment.begin(identity))
        assertTrue(container.viewTreeObserver.dispatchOnPreDraw())
        container.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY))
        container.layout(0, 0, 800, 400)
        assertFalse(container.viewTreeObserver.dispatchOnPreDraw())
        assertFalse(fragment.begin(identity))

        transaction.settle(0, listOf(presentation))
        assertNotNull(transaction.released(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 1), emptyList()))
        events.clear()
        container.measure(View.MeasureSpec.makeMeasureSpec(600, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(500, View.MeasureSpec.EXACTLY))
        container.layout(0, 0, 600, 500)
        assertFalse(container.viewTreeObserver.dispatchOnPreDraw())
        val later = ByteBuffer.wrap(events.single()).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(2, later.get(2).toInt())
        assertEquals(1L, later.getLong(7)) // Original epoch.
        assertEquals(9L, later.getLong(15)) // Original Navigator.
        assertEquals(1L, later.getLong(23)) // Original preparation transaction.
        assertEquals(0L, later.getLong(31)) // Original base revision.
        assertEquals(1L, later.getLong(39)) // Same presentation.
        assertEquals(3L, later.getLong(47))
        assertEquals(600.0, later.getDouble(63), 0.0)
        assertEquals(500.0, later.getDouble(71), 0.0)
        assertSame(container, content.parent)
        assertFalse(fragment.contentReady(identity, 3))
        assertFalse(fragment.begin(identity))

        fragment.onDestroyView()
        assertNull(content.parent)
        assertSame(content, host.registry[10])
    }
}

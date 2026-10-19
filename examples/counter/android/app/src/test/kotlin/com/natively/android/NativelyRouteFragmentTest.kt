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
    fun routeBackgroundUsesThemeBehindExplicitContent() {
        for (theme in listOf(android.R.style.Theme_Material_Light, android.R.style.Theme_Material)) {
            val context = android.view.ContextThemeWrapper(RuntimeEnvironment.getApplication(), theme)
            val host = NativelyAndroidHost({ context })
            val route = NativelyNavigationPresentation(1, 1, 10, 0, 0)
            val identity = NativelyNavigationIdentity(1, 9, 1, 0)
            val fragment = NativelyRouteFragment()
            fragment.bind(host, NativelyNavigationTransaction(identity, emptyList(), listOf(route)), route)
            val viewport = fragment.onCreateView(LayoutInflater.from(context), null, null) as NativelyViewGroup
            val attributes = context.obtainStyledAttributes(intArrayOf(android.R.attr.colorBackground))
            val expected = attributes.getColor(0, 0)
            attributes.recycle()
            assertEquals(255, android.graphics.Color.alpha(expected))
            assertEquals(expected, (viewport.background as android.graphics.drawable.ColorDrawable).color)

            val content = View(context)
            viewport.addView(content)
            viewport.layout(0, 0, 100, 100)
            content.layout(0, 0, 100, 100)
            val bitmap = android.graphics.Bitmap.createBitmap(100, 100, android.graphics.Bitmap.Config.ARGB_8888)
            val canvas = android.graphics.Canvas(bitmap)
            content.setBackgroundColor(android.graphics.Color.RED)
            viewport.draw(canvas)
            assertEquals(android.graphics.Color.RED, bitmap.getPixel(50, 50))
            content.background = null
            viewport.draw(canvas)
            assertEquals(expected, bitmap.getPixel(50, 50))
            fragment.closeSession()
            fragment.onDestroyView()
        }
    }

    @Test
    @Config(qualifiers = "w400dp-h800dp-mdpi")
    fun clippedViewportPublishesVisibleBoundsOriginAndSettledImeChanges() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java).setup()
        val context = controller.get()
        val host = NativelyAndroidHost({ context }).apply { density = 1f }
        val window = NativelyViewGroup(context).apply {
            clipChildren = true
            clipToPadding = true
            layout(0, 0, 400, 800)
        }
        context.setContentView(window)
        context.window.decorView.layout(0, 0, 400, 800)
        host.rootView = window
        fun insets(ime: Int) = android.view.WindowInsets.Builder()
            .setInsets(android.view.WindowInsets.Type.systemBars(), android.graphics.Insets.of(0, 24, 0, 20))
            .setInsets(android.view.WindowInsets.Type.ime(), android.graphics.Insets.of(0, 0, 0, ime))
            .setVisible(android.view.WindowInsets.Type.ime(), ime > 0).build()
        host.currentWindowInsets = insets(0)

        val identity = NativelyNavigationIdentity(1, 9, 1, 0)
        val presentation = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val transaction = NativelyNavigationTransaction(identity, emptyList(), listOf(presentation))
        val fragment = NativelyRouteFragment().apply { bind(host, transaction, presentation) }
        val viewport = fragment.onCreateView(LayoutInflater.from(context), window, null) as NativelyViewGroup
        window.addView(viewport)
        // Give every attached ancestor the independently specified test window.
        // Robolectric's default Activity otherwise clips at its default display.
        val ancestors = mutableListOf<View>()
        var ancestor: View? = window
        while (ancestor != null) {
            ancestors.add(ancestor)
            ancestor = ancestor.parent as? View
        }
        ancestors.asReversed().forEach { it.layout(0, 0, 400, 800) }
        viewport.layout(0, 200, 400, 1000)
        assertEquals(20.0, host.sampleEnvironment().viewPaddingBottom, 0.0)
        fragment.onViewCreated(viewport, null)
        val metrics = mutableListOf<ByteBuffer>()
        var frames = 0
        host.eventDispatcher = { _, type, payload ->
            if (type == "navigation") metrics.add(ByteBuffer.wrap(payload!!).order(ByteOrder.LITTLE_ENDIAN))
            if (type == "__natively_runtime_frame__") frames++
        }

        viewport.viewTreeObserver.dispatchOnPreDraw()
        // Raw 800-high route starts at 200; window clips its bottom at 800.
        assertEquals(600.0, metrics.last().getDouble(71), 0.0)
        assertEquals(20.0, metrics.last().getDouble(143), 0.0) // viewPadding.bottom
        val content = View(context).apply { layoutParams = NativelyViewGroup.LayoutParams(0, 0, 400, 600) }
        host.registry[10] = content
        viewport.layout(0, 900, 400, 1700)
        assertFalse(fragment.acceptsContentReady(identity, 1))
        assertFalse(fragment.contentReady(identity, 1))
        assertFalse(fragment.begin(identity))
        assertNull(content.parent)
        viewport.layout(0, 200, 400, 1000)
        assertTrue(fragment.contentReady(identity, 1))
        assertTrue(transaction.requestBegin(identity))
        assertTrue(fragment.begin(identity))
        fun draw() {
            viewport.measure(View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY))
            viewport.layout(0, 200, 400, 1000)
            viewport.viewTreeObserver.dispatchOnPreDraw()
        }
        draw()
        transaction.settle(0, listOf(presentation))
        assertNotNull(transaction.released(NativelyNavigationCommand(4, identity, outcome = 0, actualRevision = 1), emptyList()))

        val beforeIme = frames
        host.currentWindowInsets = insets(300)
        draw()
        assertEquals(600.0, metrics.last().getDouble(71), 0.0)
        assertEquals(300.0, metrics.last().getDouble(175), 0.0) // viewInsets.bottom
        assertEquals("Settled metrics service existing pending-work hook", beforeIme + 1, frames)
        host.currentWindowInsets = insets(0)
        draw()
        assertEquals(0.0, metrics.last().getDouble(175), 0.0)
        assertEquals(beforeIme + 2, frames)
        val unchanged = metrics.size
        draw()
        assertEquals(unchanged, metrics.size)
        assertEquals(beforeIme + 2, frames)

        // Same raw route; ancestor clips both its top and its bottom.
        window.setPadding(0, 250, 0, 100)
        draw()
        assertEquals(450.0, metrics.last().getDouble(71), 0.0)
        draw()
        assertEquals(50, content.top)
        assertEquals(0, content.left)
        // Canonical frame remains relative to the measured content origin.
        viewport.setChildFrame(content, 7, 11, 120, 60)
        assertEquals(61, content.top)
        assertEquals(11, (content.layoutParams as NativelyViewGroup.LayoutParams).y)
        assertEquals(800, viewport.height)
        assertFalse(fragment.contentReady(identity, 4))
        assertFalse(fragment.begin(identity))

        // Equal visible dimensions with a different origin still publish.
        val beforeOrigin = metrics.size
        window.setPadding(0, 300, 0, 50)
        draw()
        assertEquals(beforeOrigin + 1, metrics.size)
        assertEquals(450.0, metrics.last().getDouble(71), 0.0)
        draw()
        assertEquals(111, content.top)
        assertEquals(11, (content.layoutParams as NativelyViewGroup.LayoutParams).y)

        // Fully clipped geometry supplies no usable measured viewport.
        val beforeClipped = metrics.size
        viewport.layout(0, 900, 400, 1700)
        viewport.viewTreeObserver.dispatchOnPreDraw()
        assertEquals(beforeClipped, metrics.size)

        window.setPadding(0, 0, 0, 0)
        viewport.layout(0, 0, 400, 800)
        viewport.viewTreeObserver.dispatchOnPreDraw()
        assertEquals(800.0, metrics.last().getDouble(71), 0.0)
        viewport.measure(View.MeasureSpec.makeMeasureSpec(400, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY))
        viewport.layout(0, 0, 400, 800)
        assertEquals(11, content.top)
        val beforeClose = metrics.size
        fragment.closeSession()
        viewport.layout(0, 0, 400, 700)
        viewport.viewTreeObserver.dispatchOnPreDraw()
        assertEquals(beforeClose, metrics.size)
        fragment.onDestroyView()
        assertNull(content.parent)
        assertSame(content, host.registry[10])
        controller.pause().stop().destroy()
    }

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
    @Config(qualifiers = "w400dp-h800dp-mdpi")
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
        // Attached clipping is part of route eligibility; measure the fixture's
        // ancestor hierarchy as well as the route itself.
        val ancestors = mutableListOf<View>()
        var ancestor: View? = parent
        while (ancestor != null) {
            ancestors.add(ancestor)
            ancestor = ancestor.parent as? View
        }
        ancestors.asReversed().forEach { it.layout(0, 0, 400, 800) }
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

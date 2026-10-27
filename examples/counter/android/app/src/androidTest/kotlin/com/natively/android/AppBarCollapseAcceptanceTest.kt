package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.util.Log
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

/**
 * ADR-0042 stage 2: the real Dart fixture (app_bar_title_acceptance.dart),
 * real JNI mutations and injected touch. Geometry is read from MDC's own views.
 */
class AppBarCollapseAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val host get() = NativelyAndroidHost.shared

    private fun <T> main(block: () -> T): T {
        var result: T? = null
        instrumentation.runOnMainSync { result = block() }
        @Suppress("UNCHECKED_CAST") return result as T
    }

    private fun await(message: String, condition: () -> Boolean) {
        val end = SystemClock.uptimeMillis() + 15000
        while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
        assertTrue(message, main(condition))
    }

    private fun envelope() = host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().last { it.isShown }

    private fun body(envelope: NativelyAppBarEnvelope): View =
        (0 until envelope.childCount).map { envelope.getChildAt(it) }.single { it !== envelope.appBarLayout }

    private fun scroll(view: View): NativelyScrollView? = when (view) {
        is NativelyScrollView -> view
        is ViewGroup -> (0 until view.childCount).firstNotNullOfOrNull { scroll(view.getChildAt(it)) }
        else -> null
    }

    private fun button(text: String) =
        host.registry.values.filterIsInstance<Button>().last { it.isShown && it.text.toString() == text }

    private fun touch(action: Int, down: Long, x: Float, y: Float) {
        val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
        event.source = InputDevice.SOURCE_TOUCHSCREEN
        try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
    }

    /** Dp-based vertical gesture at the envelope's horizontal centre. */
    private fun swipe(fromDp: Float, toDp: Float, durationMs: Long, steps: Int, holdMs: Long = 0) {
        val (x, top, density) = main {
            val e = envelope(); val xy = IntArray(2); e.getLocationOnScreen(xy)
            Triple(xy[0] + e.width / 2f, xy[1].toFloat(), e.resources.displayMetrics.density)
        }
        val from = top + fromDp * density
        val to = top + toDp * density
        val down = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, down, x, from)
        for (i in 1..steps) {
            val due = down + durationMs * i / steps
            while (SystemClock.uptimeMillis() < due) SystemClock.sleep(1)
            touch(MotionEvent.ACTION_MOVE, down, x, from + (to - from) * i / steps)
        }
        if (holdMs > 0) {
            SystemClock.sleep(holdMs)
            touch(MotionEvent.ACTION_MOVE, down, x, to)
        }
        touch(MotionEvent.ACTION_UP, down, x, to)
    }

    private fun tap(getView: () -> View) {
        await("Navigation settled before touch") { host.pageNavigators.values.all { it.isIdle } }
        val point = main {
            val v = getView(); val xy = IntArray(2); v.getLocationOnScreen(xy)
            (xy[0] + v.width / 2f) to (xy[1] + v.height / 2f)
        }
        val down = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, down, point.first, point.second)
        touch(MotionEvent.ACTION_UP, down, point.first, point.second)
    }

    private data class State(val offsetDp: Float, val rangeDp: Float, val scrollDp: Float, val agree: Boolean)

    private fun state(label: String): State = main {
        val e = envelope(); val d = e.resources.displayMetrics.density
        val bar = e.appBarLayout
        val list = scroll(body(e))!!
        val agree = e.requestedBodyHeight >= 0 && e.requestedBodyWidth >= 0 &&
            abs(e.nativeBodyHeight - e.requestedBodyHeight) <= 1 &&
            abs(body(e).height - e.requestedBodyHeight) <= 1 &&
            abs(e.width - e.requestedBodyWidth) <= 1 &&
            abs(body(e).width - e.requestedBodyWidth) <= 1
        State(bar.top / d, bar.totalScrollRange / d, list.scrollY / d, agree).also {
            Log.i("CollapseAcceptance", "$label offset=${it.offsetDp} range=${it.rangeDp} scroll=${it.scrollDp} " +
                "bodyHeightPx=${body(e).height} dartHeightPx=${e.requestedBodyHeight} " +
                "bodyWidthPx=${body(e).width} dartWidthPx=${e.requestedBodyWidth} " +
                "mdcAllocationPx=${e.nativeBodyHeight} agree=$agree")
        }
    }

    private fun settle() {
        instrumentation.waitForIdleSync()
        SystemClock.sleep(600)
    }

    /** Observe settlement rather than assuming that a nominal gesture duration fixes its velocity. */
    private fun settleMotion(label: String): State {
        instrumentation.waitForIdleSync()
        val deadline = SystemClock.uptimeMillis() + 8000
        var previous = state("$label-start")
        var stable = 0
        while (SystemClock.uptimeMillis() < deadline) {
            SystemClock.sleep(100)
            val current = state(label)
            stable = if (current.scrollDp == previous.scrollDp &&
                current.offsetDp == previous.offsetDp) stable + 1 else 0
            if (stable >= 5) return current
            previous = current
        }
        throw AssertionError("$label did not settle within the observation window")
    }

    private fun launch() {
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        await("Collapsing envelope attached") {
            host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().any { it.isShown && it.appBarLayout.childCount == 1 }
        }
        settle()
    }

    @Test fun collapsesWithTheListLikeNativeAndroid() {
        launch()
        val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single { it.isCollapsingMounted } }
        val toolbar = bar.toolbar
        assertTrue("Only the envelope's primary scroll view nests", main { scroll(body(envelope()))!!.isNestedScrollingEnabled })

        val initial = state("initial")
        assertEquals(0f, initial.offsetDp, 0.5f)
        assertTrue("MDC agrees with Dart's body height", initial.agree)

        // MDC measures the medium title above its resource minimum; use the live range.
        swipe(500f, 470f, 500, 25, holdMs = 300); settle()
        val partial = state("drag-up-30")
        // Android's rule: a drag moves content by its travel past the touch slop.
        val slopDp = main { android.view.ViewConfiguration.get(toolbar.context).scaledTouchSlop / toolbar.resources.displayMetrics.density }
        assertEquals("The bar consumes upward scroll first", -(30f - slopDp), partial.offsetDp, 3f)
        assertEquals(0f, partial.scrollDp, 0.5f)

        swipe(500f, 300f, 900, 45, holdMs = 300); settle()
        val collapsed = state("drag-up-260")
        assertEquals(-collapsed.rangeDp, collapsed.offsetDp, 0.5f)
        assertTrue("The list scrolls after the bar collapses", collapsed.scrollDp > 100f)

        swipe(300f, 400f, 700, 35, holdMs = 300); settle()
        val returning = state("drag-down-100")
        assertEquals("The list returns before the bar expands", -collapsed.rangeDp, returning.offsetDp, 0.5f)
        assertTrue(returning.scrollDp < collapsed.scrollDp)

        swipe(200f, 600f, 1200, 60, holdMs = 300); settle()
        val expanded = state("drag-down-400")
        assertEquals(0f, expanded.offsetDp, 0.5f)
        assertEquals(0f, expanded.scrollDp, 0.5f)

        swipe(600f, 250f, 80, 6)
        val flungUp = settleMotion("fling-up")
        assertEquals(-flungUp.rangeDp, flungUp.offsetDp, 0.5f)
        assertTrue(flungUp.scrollDp > 0f)

        swipe(250f, 650f, 80, 6)
        val flungDown = settleMotion("fling-down")
        // The independent MDC reference also permits a finite fling to stop short.
        // EXIT_UNTIL_COLLAPSED returns the child first, then gives the bar any remainder.
        assertTrue("Downward input returns the list", flungDown.scrollDp < flungUp.scrollDp - 100f)
        assertTrue("The settled child stays within its original range", flungDown.scrollDp >= 0f)
        assertTrue("The bar stays within its native collapse range",
            flungDown.offsetDp >= -flungDown.rangeDp - 0.5f && flungDown.offsetDp <= 0.5f)
        if (flungDown.scrollDp > 0.5f) {
            assertEquals("The child returns before the bar expands",
                -flungDown.rangeDp, flungDown.offsetDp, 0.5f)
        }

        repeat(4) { swipe(600f, 300f, 60, 5); SystemClock.sleep(120) }
        SystemClock.sleep(3000); settle()
        val flicked = state("rapid-flicks")
        assertEquals(-flicked.rangeDp, flicked.offsetDp, 0.5f)
        assertTrue(flicked.scrollDp > 300f)
        assertTrue(flicked.agree)

        // Back to the top so the fixture's controls are reachable.
        repeat(6) { swipe(150f, 700f, 80, 6); SystemClock.sleep(400) }
        SystemClock.sleep(2500); settle()
        assertEquals(0f, state("reset").scrollDp, 0.5f)

        val mediumRange = state("medium").rangeDp
        tap { button("Toggle title size") }; settle()
        val large = state("large")
        assertSame("Toolbar identity survives medium/large", toolbar, bar.toolbar)
        assertTrue(main { bar.isCollapsingMounted })
        assertTrue("Large collapses further than medium", large.rangeDp > mediumRange)
        assertTrue(large.agree)

        tap { button("Toggle title direction") }; settle()
        assertEquals(View.LAYOUT_DIRECTION_RTL, main { toolbar.layoutDirection })
        tap { button("Toggle title direction") }; settle()
        assertEquals(View.LAYOUT_DIRECTION_LTR, main { toolbar.layoutDirection })

        // Push the standard page and return through the implied up arrow.
        tap { button("Open standard") }
        await("Standard page") {
            host.registry.values.filterIsInstance<NativelyAppBar>().any { it.isShown && it.toolbar.title.toString() == "Standard title" }
        }
        val up = main {
            val standard = host.registry.values.filterIsInstance<NativelyAppBar>().single { it.isShown }.toolbar
            (0 until standard.childCount).map { standard.getChildAt(it) }
                .filterIsInstance<android.widget.ImageButton>().single { it.drawable === standard.navigationIcon }
        }
        tap { up }
        await("Returned to the collapsing page with the same bar") {
            host.pageNavigators.values.all { it.isIdle } && bar.isCollapsingMounted && envelope().isShown
        }
        assertSame(toolbar, bar.toolbar)
        assertTrue(state("returned").agree)
    }

    private fun shell(command: String) {
        instrumentation.uiAutomation.executeShellCommand(command).close()
    }

    private fun surface(dark: Boolean) = com.google.android.material.color.MaterialColors.getColor(
        android.view.ContextThemeWrapper(instrumentation.targetContext,
            if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
            else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar),
        com.google.android.material.R.attr.colorSurface, 0)

    /** Call on the main thread. */
    private fun barColour() =
        (envelope().appBarLayout.background as com.google.android.material.shape.MaterialShapeDrawable)
            .fillColor!!.defaultColor

    @Test fun barCoversTheStatusBarAndFollowsLiveDarkMode() {
        shell("cmd uimode night no")
        launch()
        try {
            val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single { it.isCollapsingMounted } }
            val toolbar = bar.toolbar
            fun toolbarScreenTop() = main { val xy = IntArray(2); toolbar.getLocationOnScreen(xy); xy[1] }
            val (screenTop, statusBar) = main {
                val e = envelope(); val xy = IntArray(2); e.getLocationOnScreen(xy)
                xy[1] to androidx.core.view.ViewCompat.getRootWindowInsets(e)!!
                    .getInsets(androidx.core.view.WindowInsetsCompat.Type.statusBars()).top
            }
            val expandedTop = toolbarScreenTop()
            Log.i("CollapseAcceptance", "screenTop=$screenTop toolbarTop=$expandedTop statusBar=$statusBar")
            assertTrue("The device reports a status bar", statusBar > 0)
            assertEquals("The bar's surface starts at the top of the screen", 0, screenTop)
            assertEquals("The bar's content clears the status bar", statusBar, expandedTop)
            assertTrue(state("light").agree)
            assertEquals(surface(false), main { barColour() })

            swipe(500f, 300f, 900, 45, holdMs = 300); settle()
            assertEquals(-state("light-collapsed").rangeDp, state("light-collapsed").offsetDp, 0.5f)
            assertEquals("The status-bar space never scrolls away", statusBar, toolbarScreenTop())
            repeat(3) { swipe(150f, 700f, 80, 6); SystemClock.sleep(400) }
            SystemClock.sleep(2000); settle()
            assertEquals(0f, state("light-expanded").offsetDp, 0.5f)
            shell("cmd uimode night yes")
            await("The bar follows dark mode") { barColour() == surface(true) }
            settle()
            assertSame("Toolbar identity survives the theme change", toolbar, bar.toolbar)
            assertTrue(main { bar.isCollapsingMounted })
            assertTrue(state("dark").agree)

            swipe(500f, 300f, 900, 45, holdMs = 300); settle()
            val collapsed = state("dark-collapsed")
            assertEquals("The rebuilt bar still collapses", -collapsed.rangeDp, collapsed.offsetDp, 0.5f)

            // A theme change while collapsed keeps the bar and list where they are.
            shell("cmd uimode night no")
            await("The bar follows light mode") { barColour() == surface(false) }
            settle()
            val relit = state("light-after-collapsed")
            assertEquals("The bar stays collapsed", -relit.rangeDp, relit.offsetDp, 0.5f)
            assertEquals(collapsed.scrollDp, relit.scrollDp, 0.5f)
            assertTrue(relit.agree)
        } finally {
            shell("cmd uimode night no")
        }
    }

    @Test fun listStretchesAtItsEdgesLikeAndroid() {
        launch()
        val list = main { scroll(body(envelope()))!! }
        // Pull down at the top with the bar expanded: the bar has nothing to give.
        val (x, top, density) = main {
            val e = envelope(); val xy = IntArray(2); e.getLocationOnScreen(xy)
            Triple(xy[0] + e.width / 2f, xy[1].toFloat(), e.resources.displayMetrics.density)
        }
        val down = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, down, x, top + 300 * density)
        for (i in 1..20) { SystemClock.sleep(16); touch(MotionEvent.ACTION_MOVE, down, x, top + (300 + i * 8) * density) }
        val pulled = main { list.edgePull.first }
        Log.i("CollapseAcceptance", "top-pull=$pulled offset=${state("pulling").offsetDp}")
        assertTrue("Pulling past the top stretches the list", pulled > 0f)
        assertEquals(0f, state("pulling").offsetDp, 0.5f)
        assertEquals(0f, state("pulling").scrollDp, 0.5f)
        touch(MotionEvent.ACTION_UP, down, x, top + 460 * density)
        await("The stretch relaxes after release") { list.edgePull.first == 0f }

        // A drag that never leaves the touch slop does not move the list.
        val slopDown = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, slopDown, x, top + 400 * density)
        touch(MotionEvent.ACTION_MOVE, slopDown, x, top + 400 * density - main { android.view.ViewConfiguration.get(list.context).scaledTouchSlop } + 1f)
        assertEquals(0f, state("within-slop").scrollDp, 0.01f)
        touch(MotionEvent.ACTION_UP, slopDown, x, top + 400 * density)

        // Half-pixel moves: each alone is under a pixel, but the travel adds up.
        // The bar collapses first, so measure the total of bar and list.
        val before = state("before-slow")
        val slow = SystemClock.uptimeMillis()
        val slowStart = top + 500 * density
        touch(MotionEvent.ACTION_DOWN, slow, x, slowStart)
        val slop = main { android.view.ViewConfiguration.get(list.context).scaledTouchSlop }
        touch(MotionEvent.ACTION_MOVE, slow, x, slowStart - slop - 1f)
        for (i in 1..200) { SystemClock.sleep(8); touch(MotionEvent.ACTION_MOVE, slow, x, slowStart - slop - 1f - i * 0.5f) }
        SystemClock.sleep(300)
        touch(MotionEvent.ACTION_UP, slow, x, slowStart - slop - 1f - 100f)
        settle()
        val after = state("after-slow")
        val travelled = (after.scrollDp - after.offsetDp) - (before.scrollDp - before.offsetDp)
        Log.i("CollapseAcceptance", "slow-drag travelled=${travelled * density}px expected=101px")
        assertEquals("Sub-pixel moves keep pace with the finger", 101f / density, travelled, 2f / density)
    }

    @Test fun bodyAgreesWithMdcAcrossRotation() {
        launch()
        try {
            for (rotation in listOf(1, 0)) {
                assertTrue(instrumentation.uiAutomation.setRotation(rotation))
                SystemClock.sleep(1500); settle()
                await("Envelope after rotation $rotation") { host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().any { it.isShown } }
                settle()
                assertTrue("MDC agrees with Dart after rotation $rotation", state("rotation-$rotation").agree)
            }
        } finally {
            instrumentation.uiAutomation.setRotation(0)
            instrumentation.uiAutomation.setRotation(android.app.UiAutomation.ROTATION_UNFREEZE)
        }
    }
}

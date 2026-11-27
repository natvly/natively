package com.natively.android

import android.content.Intent
import android.content.pm.ActivityInfo
import android.graphics.Color
import android.graphics.Path
import android.graphics.Region
import android.os.Build
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.bottomsheet.BottomSheetDragHandleView
import com.google.android.material.shape.MaterialShapeDrawable
import com.natively.counter.MainActivity
import java.io.FileInputStream
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Run with lib/native_sheet_stops_main.dart and -e sheetStops true. */
class SheetStopsRuntimeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val host get() = NativelyAndroidHost.shared

    @Test fun scaffoldPaintStaysInsideBothNativeCornersDuringDrag() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetStops") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 12000) as MainActivity
        instrumentation.removeMonitor(monitor)

        try {
            await("presenter") { idle(1) }
            open("Scaffold corners")
            awaitPanel("full red Scaffold") { visibleHeight(it) == parentHeight(it) }
            val density = activity.resources.displayMetrics.density
            val (x, y, travel) = main {
                val panel = panel()
                val status = ViewCompat.getRootWindowInsets(panel)
                    ?.getInsets(WindowInsetsCompat.Type.statusBars())?.top ?: 0
                Triple(panel.width * 0.31f, panel.height * 0.16f,
                    maxOf((50 * density).roundToInt(), (status * 0.94f).roundToInt()))
            }
            val downTime = SystemClock.uptimeMillis()
            fun touch(action: Int, point: Float) {
                val event = MotionEvent.obtain(downTime, SystemClock.uptimeMillis(), action, x, point, 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                try {
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                } finally {
                    event.recycle()
                }
            }

            touch(MotionEvent.ACTION_DOWN, y)
            try {
                for (step in 1..28) {
                    touch(MotionEvent.ACTION_MOVE, y + travel * (step / 28f))
                    Thread.sleep(12)
                }
                await("held native drag") { dialog().behavior.state == BottomSheetBehavior.STATE_DRAGGING }
                val (origin, width, region) = main {
                    val panel = panel()
                    val shape = panel.background as MaterialShapeDrawable
                    val path = Path()
                    @Suppress("DEPRECATION")
                    shape.getPathForSize(panel.width, panel.height, path)
                    val region = Region().apply { setPath(path, Region(0, 0, panel.width, panel.height)) }
                    val origin = IntArray(2).also { panel.getLocationOnScreen(it) }
                    Triple(origin, panel.width, region)
                }
                val screenshot = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
                try {
                    assertTrue("the drag reveals the presenter", origin[1] > 0)
                    assertEquals(Color.RED, screenshot.getPixel(origin[0] + width / 2,
                        origin[1] + (30 * density).roundToInt()))
                    for (edge in listOf(0, width - 1)) {
                        var tested = 0
                        var redOutside = 0
                        val inward = if (edge == 0) 1 else -1
                        for (dy in 1..(32 * density).roundToInt()) {
                            for (dx in 1..(32 * density).roundToInt()) {
                                val px = edge + inward * dx
                                // Allow for the integer Region and drawable rasterization at the edge.
                                if (region.contains(px + inward * 4, dy + 4)) continue
                                tested++
                                if (screenshot.getPixel(origin[0] + px, origin[1] + dy) == Color.RED) {
                                    redOutside++
                                }
                            }
                        }
                        assertTrue("a rounded corner was sampled", tested > 0)
                        assertEquals("red content outside the shape at panel x=$edge", 0, redOutside)
                    }
                } finally {
                    screenshot.recycle()
                }
            } finally {
                touch(MotionEvent.ACTION_UP, y + travel)
            }
            await("native settlement after release") {
                idle(1) || (dialog().behavior.state != BottomSheetBehavior.STATE_DRAGGING &&
                    dialog().behavior.state != BottomSheetBehavior.STATE_SETTLING)
            }
            if (!main { idle(1) }) close()
        } finally {
            main { activity.finish() }
        }
    }

    @Test fun scaffoldFitsOnceAndProjectsItsSolidSurface() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetStops") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 12000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val density = activity.resources.displayMetrics.density
        fun fill(): Int? = (panel().background as? com.google.android.material.shape.MaterialShapeDrawable)
            ?.fillColor?.defaultColor
        fun usesDarkNavigationGlyphs() = dialog().window!!.let { window ->
            androidx.core.view.WindowCompat.getInsetsController(window, window.decorView).isAppearanceLightNavigationBars
        }

        try {
            await("presenter") { idle(1) }
            open("Fit Scaffold")
            val fitted = awaitPanel("standard 64 dp bar and 120 dp body with Material's bottom padding") {
                visibleHeight(it) == (64 * density).roundToInt() + (120 * density).roundToInt() + it.paddingBottom
            }
            await("opaque dark surface and light navigation glyphs") {
                fill() == 0xff173653.toInt() && (Build.VERSION.SDK_INT < 26 || !usesDarkNavigationGlyphs())
            }
            press("Change sheet surface")
            await("opaque light surface and dark navigation glyphs") {
                fill() == 0xffebdbc4.toInt() && (Build.VERSION.SDK_INT < 29 || usesDarkNavigationGlyphs())
            }
            awaitPanel("paint refresh retains fitted height") { visibleHeight(it) == fitted }
            press("Change sheet surface")
            await("cleared surface restores Material fill") {
                fill() != null && fill() != 0xffebdbc4.toInt() && fill() != 0xff173653.toInt()
            }
            close()

            open("Scroll Scaffold")
            awaitPanel("body larger than offer reaches full") { visibleHeight(it) == parentHeight(it) }
            val scroll = main { descendants(panel()).filterIsInstance<NativelyScrollView>().single() }
            val initial = main { scroll.currentLogicalOffset() }
            scrollBody()
            await("tall content remains reachable") { scroll.currentLogicalOffset() > initial }
            awaitPanel("scroll does not change the sheet position") { visibleHeight(it) == parentHeight(it) }
            close()
        } finally {
            main { activity.finish() }
        }
    }

    @Test fun routedAndImperativeContentAndExplicitStops() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetStops") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 12000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val density = activity.resources.displayMetrics.density
        val originalOrientation = activity.requestedOrientation

        try {
            await("presenter") { idle(1) && textVisible("Android stops: true, iOS content: false") }
            open("Fit picker")
            val short = awaitPanel("short picker") {
                val bottom = ViewCompat.getRootWindowInsets(it)
                    ?.getInsets(WindowInsetsCompat.Type.navigationBars())?.bottom ?: -1
                bottom >= 0 && visibleHeight(it) == (180 * density).roundToInt() + bottom
            }
            press("Resize picker")
            awaitPanel("grown picker") { visibleHeight(it) == short + (110 * density).roundToInt() }
            press("Resize picker")
            awaitPanel("shrunk picker") { visibleHeight(it) == short }
            press("Choose 42")
            await("typed picker result") { idle(1) && textVisible("Result: 42") }

            open("Content then full")
            val content = awaitPanel("content opening") { visibleHeight(it) < parentHeight(it) / 2 }
            drag(-1.0)
            val full = awaitPanel("full after content drag") { visibleHeight(it) == parentHeight(it) }
            press("Resize picker")
            awaitPanel("content growth at full preserves selection") { visibleHeight(it) == full }
            drag(0.60)
            awaitPanel("grown content after drag down") {
                visibleHeight(it) == content + (110 * density).roundToInt()
            }
            press("Resize picker")
            awaitPanel("content shrinks at its own stop") { visibleHeight(it) == content }
            press("Choose 42")
            await("imperative picker popped") { idle(1) }

            open("Coincident stops")
            awaitPanel("expanding content coincides with full") { visibleHeight(it) == full }
            close()

            open("Mixed stops")
            fun lower(panel: View): Int = (120 * density).roundToInt() + panel.paddingBottom
            fun middle(panel: View): Int =
                ((parentHeight(panel) - panel.paddingBottom) * 0.5).roundToInt() + panel.paddingBottom
            awaitPanel("half opening") { absDistance(visibleHeight(it), middle(it)) <= 1 }

            drag(-0.70)
            awaitPanel("full from half") { visibleHeight(it) == parentHeight(it) }
            drag(if (Build.VERSION.SDK_INT < 29) 0.49 else 0.45)
            awaitPanel("half from full") { absDistance(visibleHeight(it), middle(it)) <= 1 }
            drag(0.31)
            awaitPanel("120 dp from half") { absDistance(visibleHeight(it), lower(it)) <= 1 }
            drag(-0.22)
            awaitPanel("half from 120 dp") { absDistance(visibleHeight(it), middle(it)) <= 1 }

            val field = main { host.registry.values.filterIsInstance<NativelyEditText>()
                .firstOrNull { it.hint.toString() == "Mixed stop editor" } }
            assertNotNull(field)
            tap(field!!)
            await("keyboard visible") { ViewCompat.getRootWindowInsets(panel())?.isVisible(WindowInsetsCompat.Type.ime()) == true }
            shell("input text platform")
            await("typed editor text") { field.text.toString().contains("platform") }
            shell("input keyevent BACK")
            await("keyboard hidden") { ViewCompat.getRootWindowInsets(panel())?.isVisible(WindowInsetsCompat.Type.ime()) == false }
            awaitPanel("restored half after IME") { absDistance(visibleHeight(it), middle(it)) <= 1 }
            main { activity.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE }
            await("landscape bounds") { panel().rootView.width > panel().rootView.height }
            awaitPanel("recomputed native half in compact landscape") { absDistance(visibleHeight(it), middle(it)) <= 1 }
            main { activity.requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT }
            await("portrait bounds") { panel().rootView.height > panel().rootView.width }
            close()

            open("Mixed stops")
            val scroll = main { descendants(panel()).filterIsInstance<NativelyScrollView>().single() }
            assertTrue(main { scroll.isNestedScrollingEnabled })
            val originalOffset = main { scroll.currentLogicalOffset() }
            scrollBody()
            await("list scrolls within the half stop") { scroll.currentLogicalOffset() > originalOffset }
            awaitPanel("long body stayed at half") { absDistance(visibleHeight(it), middle(it)) <= 1 }
            close()
            await("scroll owner retired") { !scroll.isAttachedToWindow }

            open("Native scroll expands")
            val stockScroll = main {
                descendants(panel()).filterIsInstance<NativelyScrollView>().single()
            }
            assertTrue(main { stockScroll !== scroll && stockScroll.isNestedScrollingEnabled })
            awaitPanel("native scroll begins at half") { absDistance(visibleHeight(it), middle(it)) <= 1 }
            scrollBody()
            awaitPanel("native boundary scroll can expand") { visibleHeight(it) == parentHeight(it) }
            close()

            open("Full editor")
            awaitPanel("full editor opened") { !dialog().behavior.isHideable && visibleHeight(it) == parentHeight(it) }
            await("autofocused editor") { host.registry.values.filterIsInstance<NativelyEditText>().any { it.isFocused } }
            await("full editor keyboard") {
                ViewCompat.getRootWindowInsets(panel())?.isVisible(WindowInsetsCompat.Type.ime()) == true
            }
            // Programmatic route result remains possible when native dismissal is disabled.
            val save = main {
                descendants(dialog().window!!.decorView).firstOrNull {
                    it.isShown && (it.contentDescription?.toString() == "Save" ||
                        (it as? android.widget.TextView)?.text?.toString() == "Save")
                }
            }
            assertNotNull("Save toolbar action", save)
            tap(save!!)
            await("typed editor result") { idle(1) && textVisible("Result: 27") }
        } finally {
            main {
                activity.requestedOrientation = originalOrientation
                activity.finish()
            }
        }
    }

    private fun <T> main(block: () -> T): T {
        var result: Result<T>? = null
        instrumentation.runOnMainSync { result = runCatching(block) }
        return result!!.getOrThrow()
    }

    private fun await(description: String, predicate: () -> Boolean) {
        val deadline = SystemClock.uptimeMillis() + 11000
        while (SystemClock.uptimeMillis() < deadline) {
            if (main(predicate)) return
            Thread.sleep(45)
        }
        throw AssertionError("Timed out waiting for $description")
    }

    private fun idle(count: Int): Boolean =
        host.pageNavigators.values.singleOrNull()?.let { it.isIdle && it.committedRouteCount == count } == true

    private fun open(label: String) {
        press(label)
        await(label) { idle(2) }
        // Route settlement can precede the window's native entrance animation.
        await("$label window focus") { panel().hasWindowFocus() }
        Thread.sleep(420)
    }

    private fun close() {
        shell("input keyevent BACK")
        await("dismissed sheet") { idle(1) }
    }

    private fun press(label: String) {
        main {
            val button = host.registry.values.filterIsInstance<Button>().firstOrNull { it.text.toString() == label }
            assertTrue("No native button for $label", button?.performClick() == true)
        }
    }

    private fun textVisible(label: String): Boolean {
        return host.registry.values.asSequence().flatMap(::descendants)
            .filterIsInstance<android.widget.TextView>().any { it.text.toString() == label }
    }

    private fun descendants(view: View): Sequence<View> = sequence {
        yield(view)
        if (view is ViewGroup) {
            for (index in 0 until view.childCount) yieldAll(descendants(view.getChildAt(index)))
        }
    }

    private fun tap(view: View) {
        val coordinates = main {
            val frame = IntArray(2)
            view.getLocationOnScreen(frame)
            (frame[0] + view.width / 2) to (frame[1] + view.height / 2)
        }
        shell("input tap ${coordinates.first} ${coordinates.second}")
    }

    private fun dialog(): BottomSheetDialog =
        host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
            .filterIsInstance<NativelySheetFragment>().single().requireDialog() as BottomSheetDialog

    private fun panel(): View = requireNotNull(
        dialog().findViewById(com.google.android.material.R.id.design_bottom_sheet),
    )

    private fun parentHeight(panel: View): Int = (panel.parent as View).height

    private fun visibleHeight(panel: View): Int = parentHeight(panel) - panel.top

    private fun scrollBody() {
        val (x, start, end) = main {
            val panel = panel()
            val frame = IntArray(2)
            panel.getLocationOnScreen(frame)
            val height = visibleHeight(panel)
            Triple(
                frame[0] + panel.width * 15 / 32,
                frame[1] + height * 79 / 100,
                frame[1] + height * 39 / 100,
            )
        }
        shell("input swipe $x $start $x $end 450")
    }

    private fun absDistance(first: Int, second: Int): Int = kotlin.math.abs(first - second)

    private fun awaitPanel(description: String, check: (View) -> Boolean): Int {
        await(description) {
            val behavior = dialog().behavior
            behavior.state in BottomSheetBehavior.STATE_EXPANDED..BottomSheetBehavior.STATE_HALF_EXPANDED &&
                behavior.state != BottomSheetBehavior.STATE_HIDDEN && check(panel())
        }
        val height = main { visibleHeight(panel()) }
        android.util.Log.i("PlatformSheetRuntime", "$description height=$height")
        return height
    }

    private fun drag(fraction: Double) {
        val (x, start, end) = main {
            val panel = panel()
            val frame = IntArray(2)
            panel.getLocationOnScreen(frame)
            val status = ViewCompat.getRootWindowInsets(panel)
                ?.getInsets(WindowInsetsCompat.Type.statusBars())?.top ?: 0
            val density = panel.resources.displayMetrics.density
            val handle = descendants(panel).filterIsInstance<BottomSheetDragHandleView>().firstOrNull()
            val legacyTouchTarget = if (Build.VERSION.SDK_INT < 29 && handle == null) {
                descendants(panel).filterIsInstance<Button>().firstOrNull { it.text.toString() == "Resize picker" }
            } else null
            val target = handle ?: legacyTouchTarget
            val point = IntArray(2)
            target?.getLocationOnScreen(point)
            val x = if (target == null) frame[0] + panel.width / 4 else point[0] + target.width / 2
            val y = if (target == null) {
                maxOf(frame[1] + (25 * density).roundToInt(), status + (55 * density).roundToInt())
            } else if (Build.VERSION.SDK_INT < 29 && handle != null && panel.top == 0) {
                point[1] + target.height * 5 / 6
            } else point[1] + target.height / 2
            val max = parentHeight(panel)
            android.util.Log.i(
                "PlatformSheetRuntime",
                "before drag state=${dialog().behavior.state} screenY=${frame[1]} top=${panel.top} panel=${panel.height}",
            )
            val end = (y + fraction * max).roundToInt().coerceIn(
                (100 * density).roundToInt(),
                max - (35 * density).roundToInt(),
            )
            Triple(x, y, end)
        }
        shell("input swipe $x $start $x $end 550")
        Thread.sleep(600)
        main {
            val state = if (idle(1)) "dismissed" else "state=${dialog().behavior.state} top=${panel().top}"
            android.util.Log.i("PlatformSheetRuntime", "drag $start->$end $state")
        }
    }

    private fun shell(command: String) = instrumentation.uiAutomation.executeShellCommand(command).use {
        FileInputStream(it.fileDescriptor).bufferedReader().readText()
    }
}

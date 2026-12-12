package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import org.json.JSONArray
import org.json.JSONObject

/** Dedicated composition fixture; real MotionEvents, retained controls and native geometry. */
class AppBarCompositionAcceptanceTest {
    @Test fun logoStatusAndCountUseExistingHosting() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            instrumentation.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        fun body(name: String) = host.registry.values.filterIsInstance<Button>()
            .lastOrNull { it.isShown && it.text.toString() == name }
        fun slots() = host.registry.values.mapNotNull { it.parent as? NativelySubtreeSlot }.distinct()
        fun action(name: String) = slots().firstOrNull { it.button?.contentDescription?.toString() == name }?.button
        fun count(value: Int, generation: Int) = await("current callback exactly once: $value") {
            host.registry.values.filterIsInstance<TextView>().any { it.text.toString() == "Composition activations $value · generation $generation" }
        }
        fun inputRect(view: View): Rect {
            val rect = Rect()
            view.getGlobalVisibleRect(rect)
            val insets = androidx.core.view.ViewCompat.getRootWindowInsets(activity.window.decorView)
                ?.getInsets(androidx.core.view.WindowInsetsCompat.Type.systemBars())
            val metrics = instrumentation.targetContext.resources.displayMetrics
            if (!rect.intersect(0, insets?.top ?: 0, metrics.widthPixels, metrics.heightPixels - (insets?.bottom ?: 0))) rect.setEmpty()
            if (view === body((view as? TextView)?.text.toString())) {
                // Native chrome overlays scrolling content. A visible model rect
                // beneath it is not an application input target.
                val toolbar = host.registry.values.filterIsInstance<NativelyAppBar>().single().toolbar
                val xy = IntArray(2)
                toolbar.getLocationOnScreen(xy)
                if (!rect.intersect(0, xy[1] + toolbar.height, metrics.widthPixels, metrics.heightPixels)) rect.setEmpty()
            }
            return rect
        }
        fun tap(read: () -> View) {
            main {
                val view = read()
                view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true)
            }
            instrumentation.waitForIdleSync()
            SystemClock.sleep(150)
            repeat(8) {
                val visible = main {
                    val view = read()
                    val xy = IntArray(2)
                    view.getLocationOnScreen(xy)
                    val rect = inputRect(view)
                    rect.contains(xy[0] + view.width / 2, xy[1] + view.height / 2)
                }
                if (!visible) {
                    val metrics = instrumentation.targetContext.resources.displayMetrics
                    val above = main {
                        val xy = IntArray(2)
                        read().getLocationOnScreen(xy)
                        xy[1] < metrics.heightPixels * 0.2f
                    }
                    val down = SystemClock.uptimeMillis()
                    for (step in 0..12) {
                        val kind = if (step == 0) MotionEvent.ACTION_DOWN else if (step == 12) MotionEvent.ACTION_UP else MotionEvent.ACTION_MOVE
                        val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), kind,
                            metrics.widthPixels * 0.5f, metrics.heightPixels * (if (above) 0.3f + step * 0.04f else 0.8f - step * 0.04f), 0)
                        event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                        if (kind == MotionEvent.ACTION_UP) SystemClock.sleep(200)
                        try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
                        SystemClock.sleep(15)
                    }
                    instrumentation.waitForIdleSync()
                    SystemClock.sleep(200)
                }
            }
            // A native fling can outlive the main queue's idle notification.
            // Sample the real target until it stops before resolving tap coordinates.
            var lastPosition: Pair<Int, Int>? = null
            var stablePositions = 0
            val settleDeadline = SystemClock.uptimeMillis() + 5000
            while (stablePositions < 3 && SystemClock.uptimeMillis() < settleDeadline) {
                val position = main {
                    val xy = IntArray(2)
                    read().getLocationOnScreen(xy)
                    xy[0] to xy[1]
                }
                stablePositions = if (position == lastPosition) stablePositions + 1 else 0
                lastPosition = position
                SystemClock.sleep(50)
            }
            assertTrue("input target must settle", stablePositions >= 3)
            val point = main {
                val view = read()
                val xy = IntArray(2)
                view.getLocationOnScreen(xy)
                val visible = inputRect(view)
                assertTrue("native input target visible: ${view.contentDescription ?: (view as? TextView)?.text}",
                    visible.contains(xy[0] + view.width / 2, xy[1] + view.height / 2))
                (xy[0] + view.width / 2f) to (xy[1] + view.height / 2f)
            }
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
            instrumentation.waitForIdleSync()
            SystemClock.sleep(300)
        }
        val trace = JSONArray()
        val folder = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "composition").apply { mkdirs() }
        fun capture(name: String) {
            SystemClock.sleep(300)
            android.util.Log.i("COMPOSITION_CAPTURE", name)
            val image = instrumentation.uiAutomation.takeScreenshot()
            if (image != null) {
                java.io.File(folder, "$name.png").outputStream().use { image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                image.recycle()
            }
            main {
                val geometry = JSONArray()
                for (slot in slots()) {
                    val root = slot.root!!
                    fun contained(parent: android.view.ViewGroup) {
                        for (index in 0 until parent.childCount) {
                            val child = parent.getChildAt(index)
                            assertTrue("left ${child.left}", child.left >= -1)
                            assertTrue("top ${child.top}", child.top >= -1)
                            assertTrue("right ${child.right}/${parent.width}", child.right <= parent.width + 1)
                            assertTrue("bottom ${child.bottom}/${parent.height}", child.bottom <= parent.height + 1)
                            if (child is android.view.ViewGroup) contained(child)
                        }
                    }
                    if (slot.isShown && root is android.view.ViewGroup) contained(root)
                    assertTrue(root.width <= slot.preferredWidth && root.height <= slot.preferredHeight)
                    assertFalse(root.isClickable)
                    slot.button?.let {
                        assertSame(slot, it.parent)
                        assertEquals(it.z, root.z, 0.001f)
                        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS, root.importantForAccessibility)
                    }
                    geometry.put(JSONObject().put("name", slot.button?.contentDescription ?: "passive")
                        .put("preferred", JSONArray(listOf(slot.preferredWidth, slot.preferredHeight)))
                        .put("allocation", JSONArray(listOf(root.width, root.height)))
                        .put("slot", JSONArray(listOf(slot.width, slot.height)))
                        .put("root", System.identityHashCode(root)).put("control", System.identityHashCode(slot.button)))
                }
                trace.put(JSONObject().put("phase", name).put("geometry", geometry))
                java.io.File(folder, "geometry.json").writeText(trace.toString(2))
            }
        }
        val paintedViolations = linkedSetOf<String>()
        val transientFrames = JSONArray()
        val paintObserver = android.view.ViewTreeObserver.OnPreDrawListener {
            fun inspect(parent: android.view.ViewGroup) {
                for (index in 0 until parent.childCount) {
                    val child = parent.getChildAt(index)
                    if (child.left < -1 || child.top < -1 || child.right > parent.width + 1 || child.bottom > parent.height + 1) {
                        paintedViolations.add("${child.left},${child.top},${child.right},${child.bottom} / ${parent.width},${parent.height}")
                    }
                    if (child is android.view.ViewGroup) inspect(child)
                }
            }
            val before = paintedViolations.size
            for (slot in slots()) {
                if (slot.isShown && slot.button?.contentDescription?.toString()?.startsWith("Open inbox") == true) {
                    (slot.root as? android.view.ViewGroup)?.let { inspect(it) }
                }
            }
            if (paintedViolations.size != before) {
                transientFrames.put(JSONObject().put("uptimeMs", SystemClock.uptimeMillis())
                    .put("descendantBounds", JSONArray(paintedViolations.toList())))
            }
            true
        }
        main { activity.window.decorView.viewTreeObserver.addOnPreDrawListener(paintObserver) }
        await("fixture loaded") { body("Next count") != null && action("Open inbox, 9 unread") != null }
        await("reservations allocated") { slots().size == 3 && slots().all { (it.root as? android.view.ViewGroup)?.childCount ?: 0 > 0 } }
        var retained = main { slots().single { it.button?.contentDescription == "Open inbox, 9 unread" } }
        var root = retained.root
        var control = retained.button!!
        val widths = mutableListOf<Int>()
        fun step(name: String) {
            capture(name)
            assertSame(root, retained.root)
            assertSame(control, retained.button)
            widths.add(main { retained.preferredWidth })
        }
        fun press(label: String) = tap { body(label)!! }
        step("logo-9")
        tap { control }; count(1, 0)
        press("Next count"); step("logo-10")
        press("Next count"); step("logo-100")
        press("Next count"); step("badge-removed")
        press("Next count"); step("badge-restored")
        assertTrue("9 < 10 < 100 preferred width: $widths", widths[0] < widths[1] && widths[1] < widths[2])
        assertTrue("removal shrinks: $widths", widths[3] < widths[0])
        assertEquals(widths[0], widths[4])
        press("Next leading"); capture("decorative-status")
        press("Toggle status"); capture("status-removed")
        press("Toggle status"); press("Next leading")
        tap { action("Open Alex profile, available")!! }; count(2, 0)
        press("Replace callback"); tap { control }; count(12, 1)
        press("Toggle enabled")
        assertFalse(main { control.isEnabled })
        tap { control }; count(12, 1)
        capture("disabled")
        press("Toggle enabled"); press("Toggle selected")
        assertTrue(main { (control as com.google.android.material.button.MaterialButton).isChecked })
        press("Toggle styling"); capture("styled")
        press("Toggle styling"); capture("cleared")
        press("Next title"); press("Next count"); press("Next count"); capture("title-status-100")
        press("Next count"); capture("title-count-removed")
        press("Next count"); capture("title-count-restored")
        press("Next count"); press("Next count")
        press("Toggle status"); capture("title-no-status")
        press("Toggle status")
        press("Toggle larger text"); capture("larger-text")
        press("Toggle larger text")
        press("Toggle RTL"); capture("rtl")
        press("Toggle RTL")
        val modeManager = instrumentation.targetContext.getSystemService(android.app.UiModeManager::class.java)
        val originalMode = main { modeManager.nightMode }
        fun night(mode: Int) {
            if (android.os.Build.VERSION.SDK_INT < 29) main { modeManager.setNightMode(mode) }
            else instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${when (mode) { 2 -> "yes"; 1 -> "no"; else -> "auto" }}").close()
            SystemClock.sleep(900)
            if (mode == android.app.UiModeManager.MODE_NIGHT_YES || mode == android.app.UiModeManager.MODE_NIGHT_NO) {
                val expected = if (mode == android.app.UiModeManager.MODE_NIGHT_YES) android.content.res.Configuration.UI_MODE_NIGHT_YES else android.content.res.Configuration.UI_MODE_NIGHT_NO
                await("native night configuration $mode") {
                    host.registry.values.first().context.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK == expected
                }
            }
        }
        try {
            night(android.app.UiModeManager.MODE_NIGHT_NO); capture("native-light")
            night(android.app.UiModeManager.MODE_NIGHT_YES); capture("native-dark")
        } finally { night(originalMode) }
        try {
            instrumentation.uiAutomation.executeShellCommand("wm size 900x2000").close()
            SystemClock.sleep(1000); capture("narrow")
        } finally {
            instrumentation.uiAutomation.executeShellCommand("wm size reset").close()
            SystemClock.sleep(1000)
        }
        press("Open search")
        await("search results") { body("Close search") != null }
        capture("search")
        press("Close search")
        await("search restored") { control.isShown }
        tap { control }; count(22, 1); capture("restored")
        assertSame(control, main { action("Open inbox, 100 unread") })
        press("Next title"); press("Toggle large ordinary bar"); capture("ordinary-expanded")
        // Scaffold changes its Android chrome topology when titleSize switches.
        // Scroll collapse within that topology must retain the newly mounted action.
        val expandedControl = main { action("Open inbox, 100 unread") }
        val expandedRoot = main { slots().single { it.button === expandedControl }.root }
        // A real drag collapses the native app bar through the body scroll path.
        val down = SystemClock.uptimeMillis()
        for (index in 0..12) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(),
                if (index == 0) MotionEvent.ACTION_DOWN else if (index == 12) MotionEvent.ACTION_UP else MotionEvent.ACTION_MOVE,
                180f, 1600f - index * 85f, 0)
            try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            SystemClock.sleep(20)
        }
        capture("ordinary-collapsed")
        assertSame(expandedControl, main { action("Open inbox, 100 unread") })
        assertSame(expandedRoot, main { slots().single { it.button === expandedControl }.root })
        press("Toggle large ordinary bar"); press("Next title")
        retained = main { slots().single { it.button?.contentDescription == "Open inbox, 100 unread" } }
        root = retained.root
        control = retained.button!!
        press("Toggle overflow")
        fun all(view: View): List<View> = listOf(view) + if (view is android.view.ViewGroup)
            (0 until view.childCount).flatMap { all(view.getChildAt(it)) } else emptyList()
        val toolbar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single().toolbar }
        tap { all(toolbar).single { it.contentDescription == "More options" } }
        capture("overflow")
        val row = instrumentation.uiAutomation.rootInActiveWindow.findAccessibilityNodeInfosByText("Inbox 7, 100 unread").last()
        val rect = Rect(); row.getBoundsInScreen(rect)
        val now = SystemClock.uptimeMillis()
        for (kind in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(now, SystemClock.uptimeMillis(), kind, rect.exactCenterX(), rect.exactCenterY(), 0)
            try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
        }
        count(32, 1)
        press("Toggle overflow")
        tap { control }; count(42, 1)
        assertSame(control, main { action("Open inbox, 100 unread") })
        assertSame(root, retained.root)
        main { activity.window.decorView.viewTreeObserver.removeOnPreDrawListener(paintObserver) }
        capture("final-restored")
        java.io.File(folder, "transient-frames.json").writeText(transientFrames.toString(2))
        println("COMPOSITION_APPLICATION_PASS widths=$widths callbacks=42 identity=true transientCases=${paintedViolations.size} settledContainment=true")
    }
}

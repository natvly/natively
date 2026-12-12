package com.natively.android

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.text.Layout
import android.text.Spanned
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.graphics.Typeface
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsetsController
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

/** Runs the real Activity, Dart entrypoint, JNI bridge, and Android Views. */
class CounterAcceptanceTest {
    // The Dart fixtures request the Material red 500 swatch.
    private val materialRed = 0xfff44336.toInt()

    private val NativelyAndroidHost.textViews: List<TextView>
        get() = registry.values.mapNotNull { view ->
            when (view) {
                is NativelyParagraph -> view.textView
                is TextView -> view
                else -> null
            }
        }

    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** Runs lib/app_bar_leading_acceptance.dart through real touch input. */
    @Test
    fun appBarLeadingPublicFlow() {
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            instrumentation.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        fun button(name: String) = host.registry.values.filterIsInstance<Button>()
            .lastOrNull { it.isShown && it.text.toString() == name }
        fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().map { it.toolbar }.last { it.isShown }
        fun navigation() = (0 until bar().childCount).map { bar().getChildAt(it) }
            .filterIsInstance<android.widget.ImageButton>().single { it.drawable === bar().navigationIcon }
        fun tap(view: () -> View) {
            await("Navigation settled before touch") { host.pageNavigators.values.all { it.isIdle } }
            val point = main {
                val target = view()
                val xy = IntArray(2)
                target.getLocationOnScreen(xy)
                (xy[0] + target.width / 2f) to (xy[1] + target.height / 2f)
            }
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        await("Home loaded") { button("Open leading detail") != null }
        assertNull(main { bar().navigationIcon })
        tap { button("Open leading detail")!! }
        await("Implied up present") { button("Toggle custom leading") != null && bar().navigationIcon != null }
        tap { navigation() }
        await("Up returned home") { button("Open leading detail") != null && bar().title.toString() == "Leading home" }
        assertNull(main { bar().navigationIcon })
        tap { button("Open leading detail")!! }
        await("Detail loaded") { button("Toggle custom leading") != null }
        tap { button("Toggle custom leading")!! }
        await("Custom leading present") { bar().navigationContentDescription == "Custom leading" }
        tap { navigation() }
        await("Custom callback ran without pop") { host.textViews.any { it.isShown && it.text.toString() == "Custom taps: 1" } }
        assertEquals(1, main { bar().menu.size() })
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        await("System back remains functional") { button("Open leading detail") != null && bar().title.toString() == "Leading home" }
        tap { button("Open leading detail")!! }
        await("Detail ready for predictive back") { bar().title.toString() == "Leading detail" && host.pageNavigators.values.all { it.isIdle } }
        // Device-level injection lets Android's system gesture owner receive DOWN.
        // The runner injects the edge swipe after this log signal, as in the
        // mounted-navigation predictive-back acceptance flows.
        android.util.Log.i("NativelyLeading", "READY predictive-leading y=1200")
        if (InstrumentationRegistry.getArguments().getString("externalBackGesture") != "true") {
            val screen = main { bar().rootView.width to bar().rootView.height }
            val start = SystemClock.uptimeMillis()
            for (step in 0..20) {
                val action = when (step) { 0 -> MotionEvent.ACTION_DOWN; 20 -> MotionEvent.ACTION_UP; else -> MotionEvent.ACTION_MOVE }
                val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), action,
                    1f + screen.first * 0.6f * step / 20, screen.second * 0.5f, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true)) }
                finally { event.recycle() }
                if (step < 20) SystemClock.sleep(16)
            }
        }
        await("Predictive edge back remains functional") { button("Open leading detail") != null && bar().title.toString() == "Leading home" }
        println("NATIVELY_LEADING_ANDROID up=pop custom=callback trailing=1 systemBack=pop predictiveEdge=pop")
    }

    /**
     * Runs with `lib/icon_button_app_bar_demo.dart`. Night mode (light to dark
     * and dark to light), a large font scale and rotation are live configuration
     * changes the Activity handles itself. The Toolbar, its MenuItems and the
     * profiles keep native identity, foreground and background stay readable,
     * and an explicit tint is preserved. The device's own settings are restored.
     */
    @Test
    fun iconButtonAppBarEnvironment() {
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val directory = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "appbar-environment")
        assertTrue(directory.mkdirs() || directory.isDirectory)
        val names = listOf("Standard icon", "Filled icon", "Tonal icon", "Outlined icon")

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            assertTrue(message, condition())
        }
        fun shell(command: String): String =
            automation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { String(it.readBytes()).trim() }
            }
        fun toolbar() = host.registry.values.filterIsInstance<NativelyAppBar>().map { it.toolbar }
            .lastOrNull { it.isShown }
        fun heading() = host.textViews
            .firstOrNull { it.isShown && it !is Button && it.text.toString() == "IconButton and AppBar" }
        fun profiles() = names.mapNotNull { name ->
            host.registry.values.filterIsInstance<Button>().firstOrNull { it.isShown && it.contentDescription?.toString() == name }
        }
        fun menu(bar: androidx.appcompat.widget.Toolbar) = (0 until bar.menu.size()).map { bar.menu.getItem(it) }

        // WCAG 2 relative luminance and contrast; expected thresholds are
        // independent of the colours the implementation resolves.
        fun luminance(color: Int): Double {
            fun channel(value: Int) = (value / 255.0).let { if (it <= 0.03928) it / 12.92 else Math.pow((it + 0.055) / 1.055, 2.4) }
            return 0.2126 * channel(Color.red(color)) + 0.7152 * channel(Color.green(color)) + 0.0722 * channel(Color.blue(color))
        }
        fun contrast(a: Int, b: Int): Double {
            val (high, low) = listOf(luminance(a), luminance(b)).sortedDescending()
            return (high + 0.05) / (low + 0.05)
        }

        // Original device settings, restored in finally whatever they were.
        val originalNight = shell("cmd uimode night").substringAfter("Night mode:").trim()
        val originalFontScale = shell("settings get system font_scale")
        val originalAutoRotate = shell("settings get system accelerometer_rotation")
        val originalRotation = shell("settings get system user_rotation")
        println("APPBAR_ENVIRONMENT original night=$originalNight fontScale=$originalFontScale " +
            "autoRotate=$originalAutoRotate rotation=$originalRotation")

        await("Public demo content") { main { heading() != null && profiles().size == 4 && toolbar() != null } }
        val bar = main { toolbar()!! }
        val items = main { menu(bar) }
        val buttons = main { profiles() }
        val label = main { heading()!! }
        assertEquals(3, items.size)

        fun retained(phase: String) {
            main {
                assertSame("$phase: Toolbar retained", bar, toolbar())
                assertTrue("$phase: Toolbar laid out", bar.isShown && bar.height > 0)
                assertEquals("$phase: title retained", "Native actions", bar.title.toString())
                assertEquals("$phase: MenuItems retained", items, menu(bar))
                assertEquals("$phase: profiles retained", buttons, profiles())
                assertSame("$phase: body label retained", label, heading())
            }
        }
        fun capture(phase: String): android.graphics.Bitmap {
            val bitmap = requireNotNull(automation.takeScreenshot())
            java.io.File(directory, "android-$phase.png").outputStream().use {
                assertTrue(bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it))
            }
            return bitmap
        }

        // The route viewport is the nearest ancestor painting a solid background.
        fun background(): Int = main {
            var view: View? = label
            while (view != null && view.background !is android.graphics.drawable.ColorDrawable) {
                view = view.parent as? View
            }
            (requireNotNull(view).background as android.graphics.drawable.ColorDrawable).color
        }
        fun appearance(phase: String, dark: Boolean, explicitTint: Int) {
            SystemClock.sleep(500)
            retained(phase)
            val back = background()
            main {
                val title = (0 until bar.childCount).map { bar.getChildAt(it) }.filterIsInstance<TextView>()
                    .single { it.text.toString() == "Native actions" }
                val defaultIcon = items.single { it.title.toString() == "Check action" }.iconTintList!!.defaultColor
                val save = items.single { it.title.toString() == "Save action" }.iconTintList!!.defaultColor
                assertEquals("$phase: background is ${if (dark) "dark" else "light"}", dark, luminance(back) < 0.2)
                assertTrue("$phase: body text readable", contrast(label.currentTextColor, back) >= 4.5)
                assertTrue("$phase: Toolbar title readable", contrast(title.currentTextColor, back) >= 4.5)
                assertTrue("$phase: default action icon visible", contrast(defaultIcon, back) >= 3.0)
                assertEquals("$phase: explicit tint preserved", explicitTint, save)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val light = activity.window.insetsController!!.systemBarsAppearance and
                        WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS != 0
                    assertEquals("$phase: status-bar icons contrast with the background", !dark, light)
                }
                println("APPBAR_ENVIRONMENT $phase background=${Integer.toHexString(back)} " +
                    "text=${Integer.toHexString(label.currentTextColor)} title=${Integer.toHexString(title.currentTextColor)} " +
                    "icon=${Integer.toHexString(defaultIcon)} save=${Integer.toHexString(save)} " +
                    "contrast=${"%.1f".format(contrast(label.currentTextColor, back))}")
            }
            // The painted screen, not only the configured colour: a margin pixel
            // beside the heading must show the resolved route background.
            val bitmap = capture(phase)
            try {
                val point = main {
                    val at = IntArray(2).also { label.getLocationOnScreen(it) }
                    Pair(host.rootView!!.width - 4, at[1] + label.height / 2)
                }
                val pixel = bitmap.getPixel(point.first, point.second)
                assertTrue("$phase: painted margin ${Integer.toHexString(pixel)} matches ${Integer.toHexString(back)}",
                    kotlin.math.abs(luminance(pixel) - luminance(back)) < 0.05)
            } finally {
                bitmap.recycle()
            }
        }

        try {
            // An explicit application colour must survive both transitions.
            main { host.registry.values.filterIsInstance<Button>().single { it.isShown && it.text.toString() == "Change tint" }.performClick() }
            fun saveTint() = main { items.single { it.title.toString() == "Save action" }.iconTintList?.defaultColor }
            // The demo's explicit Colors.red: a red-dominant tint.
            await("Explicit tint applied") { saveTint()?.let { Color.red(it) > 200 && Color.green(it) < 100 } == true }
            val explicitTint = saveTint()!!

            shell("cmd uimode night no")
            await("Day configuration") { main { !bar.resources.configuration.isNightModeActive } }
            appearance("light", dark = false, explicitTint = explicitTint)

            shell("cmd uimode night yes")
            await("Night configuration reaches the Toolbar") { main { bar.resources.configuration.isNightModeActive } }
            appearance("light-to-dark", dark = true, explicitTint = explicitTint)

            shell("cmd uimode night no")
            await("Day configuration again") { main { !bar.resources.configuration.isNightModeActive } }
            appearance("dark-to-light", dark = false, explicitTint = explicitTint)

            val baseSize = main { label.textSize }
            shell("settings put system font_scale ${originalFontScale.toFloatOrNull()?.times(1.5f) ?: 1.5f}")
            await("Font scale rescales body text") { main { (heading()?.textSize ?: 0f) > baseSize * 1.3f } }
            SystemClock.sleep(500)
            retained("large-text")
            capture("large-text").recycle()

            val before = main { host.rootView!!.let { it.width to it.height } }
            assertTrue(automation.setRotation(android.app.UiAutomation.ROTATION_FREEZE_90))
            await("Rotated root") { main { host.rootView!!.let { it.width to it.height } == before.second to before.first } }
            SystemClock.sleep(1000)
            retained("rotated")
            capture("rotated").recycle()
        } finally {
            shell("settings put system font_scale $originalFontScale")
            shell("settings put system user_rotation $originalRotation")
            shell("settings put system accelerometer_rotation $originalAutoRotate")
            shell("cmd uimode night $originalNight")
            println("APPBAR_ENVIRONMENT restored night=${shell("cmd uimode night")} " +
                "fontScale=${shell("settings get system font_scale")} " +
                "autoRotate=${shell("settings get system accelerometer_rotation")} " +
                "rotation=${shell("settings get system user_rotation")}")
        }
        val resumed = main {
            androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry.getInstance()
                .getActivitiesInStage(androidx.test.runner.lifecycle.Stage.RESUMED).toList()
        }
        assertEquals("The Activity handled every change without recreation", listOf(activity), resumed)
    }


    @Test
    fun iconButtonAppBarPublicDemo() {
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        assertTrue(
            "Visual feedback acceptance requires Android animations enabled (animator_duration_scale=1)",
            android.animation.ValueAnimator.areAnimatorsEnabled()
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val directory = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "stage3-icon-appbar")
        assertTrue(directory.mkdirs() || directory.isDirectory)
        val samples = org.json.JSONArray()

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            assertTrue(message, condition())
        }

        fun toolbar() = host.registry.values.filterIsInstance<NativelyAppBar>().map { it.toolbar }
            .last { it.isShown }
        fun item(name: String) = toolbar().menu.let { menu ->
            (0 until menu.size()).map { menu.getItem(it) }.single { it.title.toString() == name }
        }
        fun button(name: String) = host.registry.values.filterIsInstance<Button>()
            .lastOrNull { it.isShown && (it.contentDescription?.toString() == name || it.text.toString() == name) }
        fun find(view: View, name: String): View? {
            if (view.contentDescription?.toString() == name) return view
            if (view is android.view.ViewGroup) for (i in 0 until view.childCount) {
                find(view.getChildAt(i), name)?.let { return it }
            }
            return null
        }
        fun target(name: String) = button(name) ?: find(toolbar(), name)
        fun bounds(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }
        fun input(down: Long, action: Int, x: Float, y: Float, sync: Boolean = true) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(event, sync)) } finally { event.recycle() }
        }
        fun drag(area: android.graphics.Rect, forward: Boolean) {
            val x = area.left + area.width() * 0.94f
            val start = area.top + area.height() * if (forward) 0.8f else 0.25f
            val end = area.top + area.height() * if (forward) 0.25f else 0.8f
            val down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, x, start)
            repeat(12) { step ->
                SystemClock.sleep(16)
                input(down, MotionEvent.ACTION_MOVE, x, start + (end - start) * (step + 1) / 12)
            }
            input(down, MotionEvent.ACTION_UP, x, end)
            SystemClock.sleep(350)
        }
        // The visible route's vertical scroll, used to bring lazy entries into existence.
        fun scroller() = host.registry.values.filterIsInstance<android.view.ViewGroup>()
            .lastOrNull { it.isShown && (it.canScrollVertically(1) || it.canScrollVertically(-1)) }
        fun reach(name: String): Pair<Float, Float> {
            val appeared = SystemClock.uptimeMillis() + 2_000
            while (main { target(name) } == null && SystemClock.uptimeMillis() < appeared) SystemClock.sleep(50)
            repeat(8) {
                // A lazy viewport materialises entries only as they approach it, so a
                // later target can be absent until the content scrolls forward.
                if (main { target(name) } == null) {
                    val area = main { scroller()?.let { bounds(it) } }
                        ?: throw AssertionError("Visible native target exists: $name")
                    drag(area, forward = true)
                    return@repeat
                }
                // A DOWN during a native fling stops the fling instead of clicking,
                // so a genuine tap is measured only once the target is at rest.
                var last: android.graphics.Rect? = null
                await("Target at rest: $name") {
                    val now = main { target(name)?.let { bounds(it) } }
                    (now == last).also { last = now }
                }
                val measured = main {
                    val view = target(name) ?: return@main null
                    val rect = bounds(view)
                    val visible = android.graphics.Rect()
                    val root = bounds(host.rootView!!)
                    val bar = bounds(toolbar())
                    val uncovered = view.getGlobalVisibleRect(visible) && visible.contains(rect) && root.contains(rect) &&
                        (name.endsWith("action") || !android.graphics.Rect.intersects(rect, bar))
                    Triple(rect, uncovered, root)
                } ?: return@repeat
                if (measured.second) return Pair(measured.first.exactCenterX(), measured.first.exactCenterY())
                drag(measured.third, forward = measured.first.centerY() >= measured.third.centerY())
            }
            throw AssertionError("No uncovered measured target: $name")
        }
        fun saveCapture(name: String, bitmap: android.graphics.Bitmap) {
            java.io.File(directory, "$name.png").outputStream().use {
                assertTrue(bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it))
            }
        }

        fun capture(name: String): android.graphics.Bitmap {
            val bitmap = requireNotNull(automation.takeScreenshot())
            saveCapture(name, bitmap)
            return bitmap
        }
        fun tap(name: String) {
            val point = reach(name)
            val down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, point.first, point.second, false)
            SystemClock.sleep(65)
            input(down, MotionEvent.ACTION_UP, point.first, point.second, false)
            SystemClock.sleep(300)
        }
        fun counter(taps: Int, long: Int = 0, version: Int = 1) = await("Current Dart callback $taps/$long/$version") {
            main { host.textViews.any {
                it.isShown && it !is Button && it.text.toString() == "Taps: $taps / long: $long / callback: $version"
            } }
        }

        await("Actual public initial content") { main { button("Standard icon") != null } }
        val bar = main { toolbar() }
        val initialItems = main { listOf(item("Save action"), item("Check action"), item("Back action")) }
        val originalIDs = initialItems.map { it.itemId }
        val profiles = main { listOf("Standard icon", "Filled icon", "Tonal icon", "Outlined icon").map {
            button(it) as com.google.android.material.button.MaterialButton
        } }
        val backgrounds = profiles.map { it.background }
        capture("initial").recycle()

        tap("Save action"); counter(1)
        tap("Rebuild parent")
        tap("Replace callback")
        main { initialItems.forEach { assertSame(it, bar.menu.findItem(it.itemId)) } }
        tap("Save action"); counter(2, version = 2)
        tap("Reorder actions")
        await("Native ordered menu committed") { main {
            (0 until bar.menu.size()).map { bar.menu.getItem(it).title.toString() } ==
                listOf("Check action", "Back action", "Save action")
        } }
        main {
            assertSame(initialItems[1], item("Check action"))
            assertSame(initialItems[2], item("Back action"))
            assertNotSame(initialItems[0], item("Save action"))
            assertEquals(originalIDs[0], item("Save action").itemId)
        }
        val moved = main { item("Save action") }
        capture("reordered").recycle()
        tap("Save action"); counter(3, version = 2)
        tap("Toggle selection")
        await("Selected native item") { main { moved.isChecked && profiles[0].isChecked } }
        tap("Toggle enabled")
        await("Disabled native item/control") { main { !moved.isEnabled && !profiles[0].isEnabled } }
        main {
            assertSame(moved, item("Save action"))
            assertEquals("Save action", moved.contentDescription.toString())
            assertEquals("Standard icon", profiles[0].contentDescription.toString())
            assertFalse(profiles[0].createAccessibilityNodeInfo().isEnabled)
        }
        tap("Toggle enabled")
        tap("Change tint")
        await("Foreground applied to retained icon") { main { profiles[0].iconTint?.defaultColor == materialRed } }
        main { assertSame(moved, item("Save action")) }
        tap("Change tint")
        tap("Toggle selection")

        for ((index, name) in listOf("Standard icon", "Filled icon", "Tonal icon", "Outlined icon").withIndex()) {
            val point = reach(name)
            SystemClock.sleep(350)
            val rest = capture("profile-$index-rest")
            val rect = main { bounds(profiles[index]) }
            assertTrue("Measured profile bounds fit screenshot", android.graphics.Rect(
                0, 0, rest.width, rest.height
            ).contains(rect))

            val frames = mutableListOf<android.graphics.Bitmap>()
            val timings = org.json.JSONArray()
            val down = SystemClock.uptimeMillis()
            var downReturned = down
            try {
                // Observe contact and release without synchronous input waits or PNG encoding.
                // Material feedback can remain visible during its release transition.
                try {
                    input(down, MotionEvent.ACTION_DOWN, point.first, point.second, false)
                    downReturned = SystemClock.uptimeMillis()
                    for (offset in listOf(16L, 64L, 128L, if (index == 0) 800L else 200L)) {
                        SystemClock.sleep(maxOf(0L, down + offset - SystemClock.uptimeMillis()))
                        val requested = SystemClock.uptimeMillis()
                        frames.add(requireNotNull(automation.takeScreenshot()))
                        timings.put(org.json.JSONObject()
                            .put("requestedAfterDownMs", requested - down)
                            .put("returnedAfterDownMs", SystemClock.uptimeMillis() - down))
                    }
                    main { assertTrue("Native pressed profile $index", profiles[index].isPressed) }
                } finally {
                    input(down, MotionEvent.ACTION_UP, point.first, point.second, false)
                }
                val released = SystemClock.uptimeMillis()
                for (offset in listOf(16L, 64L, 128L, 240L)) {
                    SystemClock.sleep(maxOf(0L, released + offset - SystemClock.uptimeMillis()))
                    val requested = SystemClock.uptimeMillis()
                    frames.add(requireNotNull(automation.takeScreenshot()))
                    timings.put(org.json.JSONObject()
                        .put("requestedAfterReleaseMs", requested - released)
                        .put("returnedAfterReleaseMs", SystemClock.uptimeMillis() - released))
                }

                var maximumDifferences = 0
                frames.forEachIndexed { frameIndex, frame ->
                    assertEquals(rest.width, frame.width)
                    assertEquals(rest.height, frame.height)
                    var differences = 0
                    for (y in rect.top until rect.bottom) for (x in rect.left until rect.right) {
                        if (rest.getPixel(x, y) != frame.getPixel(x, y)) differences++
                    }
                    maximumDifferences = maxOf(maximumDifferences, differences)
                    timings.getJSONObject(frameIndex).put("changedPixels", differences)
                    saveCapture("profile-$index-press-$frameIndex", frame)
                }
                val sample = org.json.JSONObject().put("profile", index)
                    .put("downInjectionMs", downReturned - down)
                    .put("changedPixels", maximumDifferences)
                    .put("bounds", rect.toShortString()).put("frames", timings)
                samples.put(sample)
                // Keep timing and captures even when the visual gate fails.
                java.io.File(directory, "trace.json").writeText(samples.toString(2))
                println("STAGE3_FEEDBACK_SAMPLE $sample")
                assertTrue("Visible native feedback for profile $index; captures=$timings", maximumDifferences > 0)
            } finally {
                rest.recycle()
                frames.forEach { it.recycle() }
            }

            SystemClock.sleep(350)
            main {
                assertSame(profiles[index], button(name))
                assertSame(backgrounds[index], profiles[index].background)
            }
        }
        // The standard profile has a long callback; the other three activate on release.
        counter(6, long = 1, version = 2)
        tap("Focus standard")
        await("Native focus") { main { profiles[0].hasFocus() } }
        tap("Change direction")
        await("RTL propagated") { main { profiles.all { it.layoutDirection == View.LAYOUT_DIRECTION_RTL } } }
        tap("Change direction")
        tap("Update during hold")
        val contact = reach("Standard icon")
        val down = SystemClock.uptimeMillis()
        input(down, MotionEvent.ACTION_DOWN, contact.first, contact.second)
        try {
            await("Style update preserves native press") { main {
                profiles[0].isPressed && profiles[0].iconTint?.defaultColor == materialRed
            } }
            capture("contact-update").recycle()
        } finally { input(down, MotionEvent.ACTION_UP, contact.first, contact.second) }
        counter(6, long = 2, version = 2)

        val cancelled = reach("Standard icon")
        val cancelDown = SystemClock.uptimeMillis()
        input(cancelDown, MotionEvent.ACTION_DOWN, cancelled.first, cancelled.second)
        repeat(12) { step ->
            input(cancelDown, MotionEvent.ACTION_MOVE, cancelled.first, cancelled.second - 150 * (step + 1) / 12)
            SystemClock.sleep(16)
        }
        input(cancelDown, MotionEvent.ACTION_UP, cancelled.first, cancelled.second - 150)
        counter(6, long = 2, version = 2)
        tap("Remove action")
        await("Removed action cleaned up") { main { bar.menu.size() == 2 } }
        main { assertNull(bar.menu.findItem(originalIDs[2])) }
        tap("Open sheet")
        await("Actual native sheet AppBar") { main { toolbar() !== bar && toolbar().title.toString() == "Icon sheet" } }
        capture("sheet").recycle()
        main { assertTrue(bounds(toolbar()).height() > 0) }
        tap("Dismiss sheet")
        await("Root AppBar restored") { main { toolbar() === bar } }
        main {
            assertSame(moved, item("Save action"))
            profiles.forEachIndexed { index, profile -> assertSame(profile, host.registry.values.first { it === profiles[index] }) }
        }
        java.io.File(directory, "trace.json").writeText(samples.toString(2))
        capture("complete").recycle()
        println("STAGE3_ICON_APPBAR_PUBLIC_COMPLETE retainedProfiles=4 reorderedReplacement=1")
    }

    @Test
    fun nativeTitleIconPublicDemo() {
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val directory = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "h4-native-title")
        assertTrue(directory.mkdirs() || directory.isDirectory)
        val samples = org.json.JSONArray()

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            val completed = condition()
            if (!completed) {
                println("H4_FAILED_CONFIGURATION $message " + main {
                    host.registry.values.filterIsInstance<TextView>().joinToString(" | ") {
                        "${it.text}: direction=${it.layoutDirection}, shown=${it.isShown}, pressed=${it.isPressed}"
                    }
                })
                val frame = requireNotNull(automation.takeScreenshot())
                try {
                    java.io.File(directory, "failure.png").outputStream().use {
                        assertTrue(frame.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it))
                    }
                } finally { frame.recycle() }
            }
            assertTrue(message, completed)
        }

        fun button(name: String) = host.registry.values.filterIsInstance<Button>().singleOrNull {
            it.contentDescription?.toString() == name || it.text.toString() == name
        }

        fun counter(saves: Int, long: Int = 0) = await("Current Dart callbacks: $saves/$long") {
            main { host.registry.values.filterIsInstance<TextView>().any {
                it !is Button && it.text.toString() == "Native content saves: $saves / long: $long"
            } }
        }

        fun bounds(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }

        fun input(down: Long, action: Int, x: Float, y: Float, sync: Boolean = true) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(event, sync)) } finally { event.recycle() }
        }

        fun reach(name: String): Pair<Float, Float> {
            await("Public control exists: $name") { main { button(name) != null } }
            repeat(8) {
                val measured = main {
                    val view = button(name)!!
                    val rect = bounds(view)
                    val visible = android.graphics.Rect()
                    val root = bounds(host.rootView!!)
                    Triple(rect, view.getGlobalVisibleRect(visible) && visible.contains(rect) && root.contains(rect), root)
                }
                if (measured.second) return Pair(measured.first.exactCenterX(), measured.first.exactCenterY())
                val root = measured.third
                val earlier = measured.first.centerY() < root.centerY()
                val x = root.left + root.width() * 0.92f
                val start = root.top + root.height() * if (earlier) 0.2f else 0.8f
                val end = root.top + root.height() * if (earlier) 0.8f else 0.2f
                val down = SystemClock.uptimeMillis()
                input(down, MotionEvent.ACTION_DOWN, x, start)
                repeat(12) { step ->
                    SystemClock.sleep(16)
                    input(down, MotionEvent.ACTION_MOVE, x, start + (end - start) * (step + 1) / 12)
                }
                input(down, MotionEvent.ACTION_UP, x, end)
                SystemClock.sleep(400)
            }
            throw AssertionError("No uncovered measured native target: $name")
        }

        fun capture(name: String) {
            val bitmap = requireNotNull(automation.takeScreenshot())
            java.io.File(directory, "$name.png").outputStream().use {
                assertTrue(bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it))
            }
            bitmap.recycle()
        }

        fun tap(name: String, hold: Long = 80, captureName: String? = null) {
            val point = reach(name)
            val down = SystemClock.uptimeMillis()
            val quick = hold < android.view.ViewConfiguration.getLongPressTimeout()
            var elapsed = 0L
            input(down, MotionEvent.ACTION_DOWN, point.first, point.second, sync = !quick)
            try {
                SystemClock.sleep(hold)
                // Screenshot and synchronous input round trips can exceed the long-press timeout.
                // Quick events use the same Android input path without waiting for dispatch.
                if (captureName != null && !quick) capture("$captureName-held")
                elapsed = SystemClock.uptimeMillis() - down
            } finally {
                input(down, MotionEvent.ACTION_UP, point.first, point.second, sync = !quick)
            }
            if (quick) {
                assertTrue("Quick input must remain shorter than the native long-press timeout",
                    elapsed < android.view.ViewConfiguration.getLongPressTimeout())
            }
            SystemClock.sleep(350)
            if (captureName != null) capture("$captureName-released")
        }

        counter(0)
        val target = main { button("Native content action") as com.google.android.material.button.MaterialButton }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val parent = main { target.parent }
        val background = main { target.background }

        fun sample(name: String, icon: Boolean = true, rich: Boolean = true, rtl: Boolean = false,
                   enabled: Boolean = true, red: Boolean = false) {
            val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            await("Committed public configuration: $name") {
                main {
                    target.layoutDirection == direction && target.isEnabled == enabled &&
                        (target.icon != null) == icon &&
                        (!rich || target.text is Spanned) &&
                        (!red || !enabled || target.currentTextColor == materialRed)
                }
            }

            main {
                assertSame("Retained control", target, host.registry[id])
                assertSame("Retained parent", parent, target.parent)
                assertSame("Managed native background", background, target.background)
                assertEquals(enabled, target.isEnabled)
                assertEquals("Native content action", target.contentDescription.toString())
                assertEquals(direction, target.layoutDirection)
                assertEquals(icon, target.icon != null)
                if (icon) {
                    assertEquals((24 * host.density).toInt(), target.iconSize)
                    // Pinned Flutter: 18-point style gives an independently derived 48/7 gap.
                    assertEquals(ceil((48.0 / 7.0) * host.density).toInt(), target.iconPadding)
                    assertEquals(com.google.android.material.button.MaterialButton.ICON_GRAVITY_TEXT_START, target.iconGravity)
                }
                if (rich) assertTrue(target.text is Spanned)
                if (red && enabled) assertEquals(materialRed, target.currentTextColor)
                val info = target.createAccessibilityNodeInfo()
                assertEquals("android.widget.Button", info.className.toString())
                assertEquals(0, info.childCount)
                assertEquals(enabled, info.isEnabled)
                assertEquals(1, host.registry.values.filterIsInstance<Button>().count {
                    it.contentDescription?.toString() == "Native content action"
                })
                samples.put(org.json.JSONObject().put("phase", name).put("id", id).put("retained", true)
                    .put("title", target.text.toString()).put("icon", icon).put("rich", rich).put("rtl", rtl)
                    .put("enabled", enabled).put("bounds", bounds(target).toShortString()))
            }
        }

        sample("initial")
        capture("initial")
        tap("Native content action", captureName = "quick")
        counter(1)
        tap("Native content action")
        counter(2)
        tap("Native content action", 800, "rich-icon")
        counter(2, 1)
        sample("rich-icon-held")
        tap("Content direction")
        sample("rtl", rtl = true)
        tap("Native content action", captureName = "rtl")
        counter(3, 1)
        tap("Content direction")
        tap("Content foreground")
        sample("red", red = true)
        tap("Native content action", captureName = "red")
        counter(4, 1)
        tap("Content foreground")
        tap("Content enabled")
        sample("disabled", enabled = false)
        tap("Native content action")
        counter(4, 1)
        tap("Content enabled")
        sample("reenabled")
        tap("Content icon")
        sample("icon-cleared", icon = false)
        tap("Content rich title")
        sample("plain-title", icon = false, rich = false)
        tap("Content rich title")
        tap("Content icon")
        sample("content-restored")
        tap("Content outline")
        await("Committed native outline") { main { target.strokeWidth == (2 * host.density).toInt() } }
        main { assertEquals((2 * host.density).toInt(), target.strokeWidth) }
        tap("Content outline")
        await("Cleared native outline") { main { target.strokeWidth == 0 } }
        main { assertEquals(0, target.strokeWidth) }
        tap("Content focus")
        await("Real native focus") { main { target.hasFocus() } }
        tap("Content update during contact")
        tap("Native content action", 800, "update-contact")
        counter(4, 2)
        sample("update-contact", red = true)

        val point = reach("Native content action")
        val endY = main { bounds(host.rootView!!).let { it.top + it.height() * 0.15f } }
        val down = SystemClock.uptimeMillis()
        input(down, MotionEvent.ACTION_DOWN, point.first, point.second)
        repeat(16) { step ->
            SystemClock.sleep(16)
            input(down, MotionEvent.ACTION_MOVE, point.first, point.second + (endY - point.second) * (step + 1) / 16)
        }
        input(down, MotionEvent.ACTION_UP, point.first, endY)
        SystemClock.sleep(400)
        counter(4, 2)
        main { assertFalse(target.isPressed) }
        sample("scroll-cancelled", red = true)
        tap("Remove content action")
        await("Removed native resources") { main { host.registry[id] == null } }
        tap("Restore content action")
        tap("Native content action")
        counter(5, 2)
        java.io.File(directory, "trace.json").writeText(samples.toString(2))
        android.util.Log.i("H4_NATIVE_TITLE", "PUBLIC_COMPLETE checkpoints=${samples.length()} id=$id")
    }

    @Test
    fun ordinaryTextScalePublicDemo() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        instrumentation.startActivitySync(intent)
        val host = NativelyAndroidHost.shared

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) {
                SystemClock.sleep(50)
            }
            assertTrue(message, condition())
        }

        fun label(prefix: String) = host.registry.values.filterIsInstance<TextView>().firstOrNull {
            it !is Button && it.text.toString().startsWith(prefix)
        }

        fun bounds(view: View): android.graphics.Rect {
            val position = IntArray(2)
            view.getLocationOnScreen(position)
            return android.graphics.Rect(
                position[0], position[1], position[0] + view.width, position[1] + view.height
            )
        }

        fun input(down: Long, action: Int, x: Float, y: Float) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }

        fun reveal(view: View): android.graphics.Rect {
            for (attempt in 0..7) {
                val (viewport, target) = main {
                    var ancestor = view.parent
                    while (ancestor !is NativelyScrollView && ancestor != null) {
                        ancestor = ancestor.parent
                    }
                    val scroll = ancestor as? NativelyScrollView
                        ?: throw AssertionError("Missing native scroll viewport")
                    val visible = android.graphics.Rect()
                    assertTrue("Scroll viewport is displayed", scroll.getGlobalVisibleRect(visible))
                    visible to bounds(view)
                }
                if (viewport.contains(target)) {
                    main {
                        val visible = android.graphics.Rect()
                        assertTrue(view.getGlobalVisibleRect(visible))
                        assertTrue("Whole measured target uncovered", visible.contains(target))
                        assertTrue("Current input window", view.hasWindowFocus())
                    }
                    return target
                }
                if (attempt == 7) break

                val x = viewport.left + viewport.width() * 0.08f
                val earlier = target.centerY() < viewport.centerY()
                val from = viewport.top + viewport.height() * if (earlier) 0.2f else 0.8f
                val to = viewport.top + viewport.height() * if (earlier) 0.8f else 0.2f
                val down = SystemClock.uptimeMillis()
                input(down, MotionEvent.ACTION_DOWN, x, from)
                for (step in 1..12) {
                    SystemClock.sleep(35)
                    input(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 12)
                }
                input(down, MotionEvent.ACTION_UP, x, to)
                SystemClock.sleep(350)
            }
            throw AssertionError("Text scale target is not uncovered after seven native touch scrolls")
        }

        await("Public Dart ordinary Text mounted") {
            main { label("Styled native TextButton") != null }
        }
        val rows = main {
            listOf(label("Styled native TextButton")!!, label("Styled phase:")!!, label("Input hover:")!!)
        }
        val identities = main {
            rows.map { row -> host.registry.entries.single { it.value === row }.key }
        }
        val parents = main { rows.map { it.parent } }
        val action = main {
            host.registry.values.filterIsInstance<Button>().single {
                it.contentDescription?.toString() == "Styled action"
            }
        }
        val actionId = main { host.registry.entries.single { it.value === action }.key }

        for ((step, scale) in listOf(1.0, 1.5, 1.0).withIndex()) {
            await("Scale $scale reaches all public Text rows") {
                main { rows.all { kotlin.math.abs(it.textSize - 14 * scale * host.density) < 0.1 } }
            }
            reveal(rows.first())
            main {
                for ((index, row) in rows.withIndex()) {
                    assertSame(row, host.registry[identities[index]])
                    assertSame(parents[index], row.parent)

                    // Stock TextView at the measured width, independent of the host measurement factory.
                    val reference = TextView(row.context).apply {
                        text = row.text
                        typeface = Typeface.DEFAULT
                        setTextSize(
                            android.util.TypedValue.COMPLEX_UNIT_PX,
                            (14 * scale * host.density).toFloat()
                        )
                        includeFontPadding = false
                        setPadding(0, 0, 0, 0)
                    }
                    reference.measure(
                        View.MeasureSpec.makeMeasureSpec(row.width, View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                    )
                    assertTrue("Native content fits allocated Text", row.height >= reference.measuredHeight)
                    assertEquals(
                        reference.measuredHeight.toDouble(), row.height.toDouble(), ceil(host.density.toDouble())
                    )
                    if (index > 0) {
                        assertEquals(rows[index - 1].bottom.toDouble(), row.top.toDouble(), 1.0)
                    }
                    println(
                        "ORDINARY_TEXT_SCALE step=$step text=${row.text} font=${row.textSize / host.density} " +
                            "allocated=${row.height / host.density} nativeFit=${reference.measuredHeight / host.density} " +
                            "y=${row.top / host.density}"
                    )
                }
                assertSame(action, host.registry[actionId])
            }

            if (step < 2) {
                val change = main {
                    host.registry.values.filterIsInstance<Button>().single { it.text.toString() == "Change scale" }
                }
                val target = reveal(change)
                val down = SystemClock.uptimeMillis()
                input(down, MotionEvent.ACTION_DOWN, target.exactCenterX(), target.exactCenterY())
                SystemClock.sleep(80)
                input(down, MotionEvent.ACTION_UP, target.exactCenterX(), target.exactCenterY())
            }
        }
    }

    /** ADR-0037: one real Dart tree, JNI, configured control and native input. */
    @Test
    fun textButtonPublicDemo() {
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val samples = org.json.JSONArray()

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, condition())
        }
        fun button(label: String) = host.registry.values.filterIsInstance<Button>().singleOrNull {
            it.text.toString() == label || it.contentDescription?.toString() == label }
        fun text(value: String) = host.registry.values.filterIsInstance<TextView>()
            .firstOrNull { it !is Button && it.text.toString() == value }
        fun bounds(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }
        fun touch(x: Float, y: Float) {
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { assertTrue(automation.injectInputEvent(event, true)) } finally { event.recycle() }
                SystemClock.sleep(80)
            }
            SystemClock.sleep(250)
        }
        fun tap(label: String) {
            await("Actual public control: $label") { main { button(label) != null } }
            val point = main {
                val view = button(label)!!
                val r = bounds(view)
                val visible = android.graphics.Rect()
                assertTrue("Native target visible", view.getGlobalVisibleRect(visible))
                assertTrue("Whole measured target uncovered", visible.contains(r))
                val root = bounds(host.rootView!!)
                assertTrue(root.contains(r))
                assertEquals("No keyboard covers this fixture", 0.0, host.sampleEnvironment().viewInsetsBottom, 0.01)
                assertTrue("Current foreground input window", view.hasWindowFocus())
                // There are no overlapping bars or overlays in this demo.
                Pair(r.exactCenterX(), r.exactCenterY())
            }
            touch(point.first, point.second)
        }
        fun phase(value: String) = await("Dart phase: $value") {
            main { text("TextButton phase: $value") != null }
        }
        phase("ready")
        val target = main { button("Projected action") as com.google.android.material.button.MaterialButton }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val sibling = main { text("Old: 0 / New: 0")!! }
        val siblingId = main { host.registry.entries.single { it.value === sibling }.key }
        val parent = main { target.parent }
        val background = main { target.background }

        fun sample(name: String, enabled: Boolean, title: String, font: Double, dark: Boolean = false,
                   red: Boolean = false) = main {
            assertSame(target, host.registry[id])
            assertSame(parent, target.parent)
            assertSame(background, target.background)
            assertSame(sibling, host.registry[siblingId])
            assertEquals(enabled, target.isEnabled)
            assertEquals(enabled, target.hasOnClickListeners())
            assertEquals(title, target.text.toString())
            assertEquals(font * host.density, target.textSize.toDouble(), 0.05)
            assertEquals("Projected action", target.contentDescription.toString())
            val info = target.createAccessibilityNodeInfo()
            assertEquals(enabled, info.isEnabled)
            assertEquals("android.widget.Button", info.className.toString())
            assertEquals(0, info.childCount)
            assertEquals(1, host.registry.values.filterIsInstance<Button>().count {
                it.contentDescription?.toString() == "Projected action" })
            assertFalse(host.registry.values.filterIsInstance<TextView>().any {
                it !is Button && it.text.toString() == title })

            // Independently configured public native resource, no host factory.
            val config = android.content.res.Configuration(target.resources.configuration)
            config.uiMode = (config.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (dark) android.content.res.Configuration.UI_MODE_NIGHT_YES else android.content.res.Configuration.UI_MODE_NIGHT_NO
            val local = android.view.ContextThemeWrapper(target.context.createConfigurationContext(config),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val reference = com.google.android.material.button.MaterialButton(local, null,
                androidx.appcompat.R.attr.borderlessButtonStyle)
            reference.text = title
            reference.isAllCaps = false
            reference.setSingleLine(true)
            reference.ellipsize = android.text.TextUtils.TruncateAt.END
            reference.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, (font * host.density).toFloat())
            reference.typeface = Typeface.create(Typeface.DEFAULT, 400, false)
            reference.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            assertEquals(reference.measuredWidth.toDouble(), target.width.toDouble(), 1.0)
            assertEquals(minOf((90 * host.density).toInt(), reference.measuredHeight).toDouble(), target.height.toDouble(), 1.0)
            assertEquals(if (red && enabled) materialRed else reference.textColors.getColorForState(
                if (enabled) intArrayOf(android.R.attr.state_enabled) else intArrayOf(-android.R.attr.state_enabled),
                reference.textColors.defaultColor), target.currentTextColor)
            assertEquals(reference.paddingLeft, target.paddingLeft)
            assertEquals(reference.paddingRight, target.paddingRight)
            assertEquals(reference.minimumHeight, target.minimumHeight)
            samples.put(org.json.JSONObject().put("phase", name).put("id", id).put("retained", true)
                .put("title", title).put("enabled", enabled).put("fontPx", target.textSize)
                .put("foreground", target.currentTextColor).put("bounds", bounds(target).toShortString())
                .put("calls", sibling.text.toString()).put("accessibleChildren", info.childCount))
            android.util.Log.i("TEXT_BUTTON_ACCEPTANCE", samples.getJSONObject(samples.length() - 1).toString())
        }
        sample("ready", true, "Save", 14.0)
        tap("Projected action"); phase("old-tap")
        assertNotNull(main { text("Old: 1 / New: 0") })
        tap("Disable"); phase("disabled")
        sample("disabled", false, "Save", 14.0)
        tap("Projected action"); phase("disabled")
        assertNotNull(main { text("Old: 1 / New: 0") })
        tap("Enable latest"); phase("reenabled")
        sample("reenabled", true, "Save", 14.0)
        tap("Projected action"); phase("new-tap-1")
        assertNotNull(main { text("Old: 1 / New: 1") })
        tap("Change title"); phase("renamed"); sample("renamed", true, "Saved", 14.0)
        tap("Change font"); phase("font"); sample("font", true, "Saved", 26.0)
        tap("Red foreground"); phase("red"); sample("red", true, "Saved", 26.0, red = true)
        tap("Clear foreground"); phase("clear"); sample("clear", true, "Saved", 26.0)
        tap("Scale text"); phase("scaled"); sample("scaled", true, "Saved", 39.0)
        tap("Dark appearance"); phase("dark"); sample("dark", true, "Saved", 39.0, dark = true)
        val coveredPoint = main { bounds(target) }
        tap("Open page")
        await("Native page covering root") { main { text("TextButton covered page")?.isShown == true } }
        touch(coveredPoint.exactCenterX(), coveredPoint.exactCenterY())
        assertNotNull(main { text("Old: 1 / New: 1") })
        samples.put(org.json.JSONObject().put("phase", "covered").put("calls", "1/1"))
        tap("Return")
        await("Native page returned") { main { text("TextButton covered page") == null } }
        tap("Restore check"); phase("restored"); sample("restored", true, "Saved", 39.0, dark = true)
        tap("Projected action"); phase("new-tap-2")
        assertNotNull(main { text("Old: 1 / New: 2") })
        tap("Remove"); phase("removed")
        main {
            assertNull(host.registry[id])
            assertNull(target.parent)
            assertFalse(target.hasOnClickListeners())
            assertEquals(-1, host.triggerEvent(id, "onPressed"))
            assertSame(sibling, host.registry[siblingId])
        }
        samples.put(org.json.JSONObject().put("phase", "removed").put("registryAbsent", true)
            .put("listenerAbsent", true).put("parentAbsent", true))
        val directory = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "text-button")
        assertTrue(directory.exists() || directory.mkdirs())
        java.io.File(directory, "observations.json").writeText(samples.toString(2))
        java.io.File(directory, "removed.png").outputStream().use {
            automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
        }
        tap("Finish"); phase("complete")
    }

    /** Approved H1-H3: shared unsized styled demo and genuine platform input. */
    @Test
    fun styledTextButtonPublicDemo() {
        runStyledTextButtonPublicDemo(appearanceOnly = false)
    }

    @Test
    fun styledTextButtonAppearancePublicDemo() {
        runStyledTextButtonPublicDemo(appearanceOnly = true)
    }

    private fun runStyledTextButtonPublicDemo(appearanceOnly: Boolean) {
        instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, condition())
        }

        fun button(label: String) = host.registry.values.filterIsInstance<Button>().singleOrNull {
            it.text.toString() == label || it.contentDescription?.toString() == label
        }

        fun status() = host.registry.values.filterIsInstance<TextView>().firstOrNull {
            it !is Button && it.text.toString().startsWith("Styled phase:")
        }?.text.toString()

        fun phase(value: String, taps: Int, longs: Int) = await("$value $taps/$longs") {
            main { status() == "Styled phase: $value / tap: $taps / long: $longs" }
        }

        fun rect(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }

        fun visible(view: View): android.graphics.Rect {
            val result = android.graphics.Rect()
            if (!view.getGlobalVisibleRect(result)) return result
            val origin = IntArray(2)
            view.rootView.getLocationOnScreen(origin)
            result.offset(origin[0], origin[1])
            return result
        }

        fun event(down: Long, action: Int, x: Float, y: Float) {
            val input = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            input.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(automation.injectInputEvent(input, true))
            } finally {
                input.recycle()
            }
        }

        fun point(label: String): Pair<Float, Float> {
            await("Mounted control $label") { main { button(label) != null } }
            for (attempt in 0..6) {
                val geometry = main {
                    val target = button(label)!!
                    var ancestor = target.parent
                    while (ancestor != null && ancestor !is android.widget.ScrollView) {
                        ancestor = ancestor.parent
                    }
                    val viewport = if (ancestor is View) visible(ancestor) else visible(host.rootView!!)
                    assertFalse("Current visible native viewport", viewport.isEmpty)
                    val targetRect = rect(target)
                    Triple(viewport, targetRect, visible(target))
                }
                val (viewport, target, shown) = geometry
                if (shown.contains(target) && viewport.contains(target)) {
                    assertEquals(0.0, main { host.sampleEnvironment().viewInsetsBottom }, 0.01)
                    return target.exactCenterX() to target.exactCenterY()
                }
                if (attempt == 6) break
                val x = viewport.left + viewport.width() * 0.08f
                val earlier = target.centerY() < viewport.centerY()
                val from = viewport.top + viewport.height() * if (earlier) 0.2f else 0.8f
                val to = viewport.top + viewport.height() * if (earlier) 0.8f else 0.2f
                val down = SystemClock.uptimeMillis()
                event(down, MotionEvent.ACTION_DOWN, x, from)
                for (step in 1..12) {
                    SystemClock.sleep(35)
                    event(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 12)
                }
                event(down, MotionEvent.ACTION_UP, x, to)
                SystemClock.sleep(350)
            }
            throw AssertionError("No fully uncovered $label after six measured touch scrolls")
        }

        fun activate(
            label: String,
            hold: Long = 80,
            cancel: Boolean = false,
            held: (() -> Unit)? = null
        ) {
            val (x, y) = point(label)
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, x, y)
            SystemClock.sleep(hold)
            held?.invoke()
            event(down, if (cancel) MotionEvent.ACTION_CANCEL else MotionEvent.ACTION_UP, x, y)
            SystemClock.sleep(350)
        }

        phase("ready", 0, 0)
        val target = main { button("Styled action") as com.google.android.material.button.MaterialButton }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val parent = main { target.parent }
        val background = main { target.background }

        fun sample(name: String, font: Double, foreground: Int, enabled: Boolean = true) = main {
            assertSame(target, host.registry[id])
            assertSame(parent, target.parent)
            assertSame(background, target.background)
            assertEquals(enabled, target.isEnabled)
            assertEquals(foreground, target.currentTextColor)
            assertEquals(font * host.density, target.textSize.toDouble(), 0.05)
            assertEquals(ceil(20 * host.density).toInt(), target.paddingLeft)
            assertEquals(ceil(12 * host.density).toInt(), target.paddingBottom)
            assertEquals(0, target.insetTop)
            assertEquals(0, target.insetBottom)

            val info = target.createAccessibilityNodeInfo()
            assertEquals("android.widget.Button", info.className.toString())
            assertEquals(enabled, info.isEnabled)
            assertEquals(0, info.childCount)
            assertEquals("Styled action", info.contentDescription.toString())
            val local = android.view.ContextThemeWrapper(
                target.context,
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
            )
            val reference = com.google.android.material.button.MaterialButton(
                local, null, androidx.appcompat.R.attr.borderlessButtonStyle
            )
            reference.text = "Save"
            reference.isAllCaps = false
            reference.setSingleLine(true)
            reference.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, (font * host.density).toFloat())
            reference.typeface = Typeface.create(Typeface.DEFAULT, 400, false)
            reference.insetTop = 0
            reference.insetBottom = 0
            reference.setPadding(
                ceil(20 * host.density).toInt(), ceil(12 * host.density).toInt(),
                ceil(20 * host.density).toInt(), ceil(12 * host.density).toInt()
            )
            reference.measure(
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
            )
            assertEquals(reference.measuredWidth, target.width)
            assertEquals(reference.measuredHeight, target.height)
            assertFalse(host.registry.values.filterIsInstance<TextView>().any { it !is Button && it.text.toString() == "Save" })
            android.util.Log.i("STYLED_BUTTON_NATIVE", "$name id=$id font=$font size=${target.width}x${target.height} " +
                "pressed=${target.isPressed} foreground=${target.currentTextColor} status=${status()}")
        }
        val blue = 0xff007aff.toInt()
        val gray = 0xff8e8e93.toInt()
        sample("ready", 18.0, blue)
        if (appearanceOnly) {
            java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "appearance-ready.png")
                .outputStream().use {
                    automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                }
        }
        main {
            for (name in listOf("Row", "Column", "Center", "Finite", "Scroll")) {
                val natural = button("Natural $name")!!
                assertTrue(natural.width > 0 && natural.height > 0)
                assertEquals(target.height, natural.height)
                // Row/Column/Center/scroll natural width; finite parent's cross-axis can constrain width.
                if (name != "Finite") assertEquals(target.width, natural.width)
                assertEquals("Save", natural.text.toString())
            }
            assertEquals((54 * host.density).toInt(), button("Sized action")!!.height)
        }
        activate("Styled action")
        phase("tap", 1, 0)
        activate("Styled action", 900)
        phase("long", 1, 1)
        activate("Styled action", 100, cancel = true)
        phase("long", 1, 1)

        activate("Press only")
        phase("press-only", 1, 1)
        activate("Styled action", 900)
        phase("tap", 2, 1)
        activate("Long only")
        phase("long-only", 2, 1)
        activate("Styled action")
        phase("long-only", 2, 1)
        activate("Styled action", 900)
        phase("long", 2, 2)

        activate("Disable styled")
        phase("disabled", 2, 2)
        sample("disabled", 18.0, gray, false)
        activate("Styled action")
        phase("disabled", 2, 2)
        activate("Both callbacks")
        phase("both", 2, 2)

        activate("Change style")
        phase("style", 2, 2)
        sample("style", 22.0, blue)
        activate("Child colour")
        phase("child", 2, 2)
        sample("child", 22.0, materialRed)
        activate("Child colour")
        phase("child-cleared", 2, 2)
        sample("cleared", 22.0, blue)
        activate("Change scale")
        phase("scale", 2, 2)
        sample("scale", 33.0, blue)

        activate("Update while held")
        phase("armed", 2, 2)
        activate("Styled action", 250, held = {
            phase("held-update", 2, 2)
            main { assertTrue("Native contact survives style commit", target.isPressed) }
            sample("held-update", 27.0, blue)
        })
        phase("tap", 3, 2)
        activate("Disable during hold")
        phase("disable-armed", 3, 2)
        activate("Styled action", 250, held = {
            phase("contact-disabled", 3, 2)
            main {
                assertFalse(target.isPressed)
                assertFalse(target.isEnabled)
            }
        })
        phase("contact-disabled", 3, 2)
        activate("Both callbacks")
        phase("both", 3, 2)

        activate("Request button focus")
        await("Real button native focus") { main { target.hasFocus() } }
        await("Dart receives the actual native focus event") {
            main { host.registry.values.filterIsInstance<TextView>().any {
                it !is Button && it.text.toString().endsWith("focus: true")
            } }
        }
        assertEquals(0.0, main { host.sampleEnvironment().viewInsetsBottom }, 0.01)

        // InputDispatcher owns pointer and key delivery. Controller writes and
        // direct View callbacks cannot establish these interaction contracts.
        val (hoverX, hoverY) = point("Styled action")

        fun mouse(action: Int, x: Float, y: Float) {
            val input = MotionEvent.obtain(
                SystemClock.uptimeMillis(), SystemClock.uptimeMillis(), action, x, y, 0
            )
            input.source = android.view.InputDevice.SOURCE_MOUSE
            try {
                assertTrue(automation.injectInputEvent(input, true))
            } finally {
                input.recycle()
            }
        }

        mouse(MotionEvent.ACTION_HOVER_MOVE, hoverX, hoverY)
        await("Genuine mouse hover reaches the native control and Dart callback") {
            main { target.isHovered && host.registry.values.filterIsInstance<TextView>().any {
                it !is Button && it.text.toString().startsWith("Input hover: true")
            } }
        }
        val outside = main { rect(target.rootView) }
        mouse(MotionEvent.ACTION_HOVER_MOVE, outside.left + 1f, hoverY)
        await("Genuine pointer exit clears native and Dart hover") {
            main { !target.isHovered && host.registry.values.filterIsInstance<TextView>().any {
                it !is Button && it.text.toString().startsWith("Input hover: false")
            } }
        }
        val keyTime = SystemClock.uptimeMillis()
        for (action in listOf(android.view.KeyEvent.ACTION_DOWN, android.view.KeyEvent.ACTION_UP)) {
            val key = android.view.KeyEvent(
                keyTime, SystemClock.uptimeMillis(), action,
                android.view.KeyEvent.KEYCODE_ENTER, 0, 0, -1, 0, 0,
                android.view.InputDevice.SOURCE_KEYBOARD
            )
            assertTrue(automation.injectInputEvent(key, true))
        }
        phase("tap", 4, 2)

        activate("Cover styled")
        await("Actual native page") { main { button("Return")?.isShown == true } }
        activate("Return")
        await("Native page dismissed") { main { button("Return") == null } }
        sample("restored", 27.0, blue)
        if (appearanceOnly) {
            java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "appearance-restored.png")
                .outputStream().use {
                    automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                }
            android.util.Log.i("STYLED_BUTTON_NATIVE", "appearance input complete; removal not run")
            return
        }
        val scroll = main { (parent as View).parent as NativelyScrollView }
        val finish = main { button("Finish styled")!! }
        val finishId = main { host.registry.entries.single { it.value === finish }.key }
        val oldHeight = main { target.height }
        val oldFinishY = main { finish.y }
        val oldContentHeight = main { scroll.contentHeight }
        activate("Remove styled")
        phase("removed", 4, 2)
        await("Removed control has left the native registry and hierarchy") {
            main { host.registry[id] == null && target.parent == null }
        }
        main {
            assertNull(host.registry[id])
            assertNull(target.parent)
            assertFalse(target.hasOnClickListeners())
            assertFalse(target.isLongClickable)
            assertSame(parent, scroll.contentContainer)
            assertSame(finish, host.registry[finishId])
            assertSame(parent, finish.parent)
            assertEquals(oldFinishY - oldHeight, finish.y, 1f)
            assertEquals(oldContentHeight - oldHeight / host.density, scroll.contentHeight, 1.0)
        }
        activate("Finish styled")
        phase("complete", 4, 2)
    }

    /** Original Save/counter reproduction through real Dart, input and retained Views. */
    @Test
    fun textButtonCallbackUpdatesPublicDemo() {
        instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val directory = java.io.File(
            instrumentation.targetContext.getExternalFilesDir(null), "text-button-callback-updates"
        )
        assertTrue(directory.exists() || directory.mkdirs())
        val samples = org.json.JSONArray()

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < end) SystemClock.sleep(30)
            assertTrue(message, condition())
        }

        fun button(label: String) = host.registry.values.filterIsInstance<Button>()
            .singleOrNull { it.text.toString() == label }

        fun text(value: String) = host.registry.values.filterIsInstance<TextView>()
            .firstOrNull { it !is Button && it.text.toString() == value }

        fun bounds(view: View): android.graphics.Rect {
            val position = IntArray(2)
            view.getLocationOnScreen(position)
            return android.graphics.Rect(
                position[0], position[1], position[0] + view.width, position[1] + view.height
            )
        }

        fun input(down: Long, action: Int, x: Float, y: Float) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(automation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }

        fun reveal(view: View): android.graphics.Rect {
            for (attempt in 0..7) {
                val (viewport, target) = main {
                    var ancestor = view.parent
                    while (ancestor !is NativelyScrollView && ancestor != null) {
                        ancestor = ancestor.parent
                    }
                    val scroll = ancestor as? NativelyScrollView
                        ?: throw AssertionError("Missing native scroll viewport")
                    val visible = android.graphics.Rect()
                    assertTrue("Scroll viewport is displayed", scroll.getGlobalVisibleRect(visible))
                    visible to bounds(view)
                }
                if (viewport.contains(target)) {
                    main {
                        val visible = android.graphics.Rect()
                        assertTrue(view.getGlobalVisibleRect(visible))
                        assertTrue("Whole measured target uncovered", visible.contains(target))
                        assertTrue("Current input window", view.hasWindowFocus())
                    }
                    return target
                }
                if (attempt == 7) break

                val x = viewport.left + viewport.width() * 0.08f
                val earlier = target.centerY() < viewport.centerY()
                val from = viewport.top + viewport.height() * if (earlier) 0.2f else 0.8f
                val to = viewport.top + viewport.height() * if (earlier) 0.8f else 0.2f
                val down = SystemClock.uptimeMillis()
                input(down, MotionEvent.ACTION_DOWN, x, from)
                for (step in 1..12) {
                    SystemClock.sleep(35)
                    input(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 12)
                }
                input(down, MotionEvent.ACTION_UP, x, to)
                SystemClock.sleep(350)
            }
            throw AssertionError("Button target is not uncovered after seven native touch scrolls")
        }

        fun tap(label: String) {
            val rectangle = reveal(main { button(label) ?: throw AssertionError("Missing $label") })
            val down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle.exactCenterX(), rectangle.exactCenterY())
            SystemClock.sleep(80)
            input(down, MotionEvent.ACTION_UP, rectangle.exactCenterX(), rectangle.exactCenterY())
            SystemClock.sleep(180)
        }

        fun saves(count: Int) = await("Actual Dart sibling counter $count") {
            main { text("Saved $count times") != null }
        }

        fun screenshot(name: String) {
            java.io.File(directory, "$name.png").outputStream().use {
                automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
            }
        }

        await("Public TextButton demo ready") { main { text("TextButton examples") != null } }
        val target = main { button("Save") as com.google.android.material.button.MaterialButton }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val parent = main { target.parent }
        val background = main { target.background }
        val animator = main { target.stateListAnimator }
        var titleWrites = 0
        var frames = 0
        var invalidFrames = 0
        var pressedFrames = 0
        var heldUpdate = false
        val watcher = object : android.text.TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { titleWrites++ }
            override fun afterTextChanged(s: android.text.Editable?) {}
        }
        val observer = object : android.view.Choreographer.FrameCallback {
            override fun doFrame(time: Long) {
                frames++
                if (host.registry[id] !== target || target.parent !== parent ||
                    !target.isAttachedToWindow || target.visibility != View.VISIBLE || target.alpha != 1f
                ) invalidFrames++
                if (target.isPressed) pressedFrames++
                if (target.isPressed && text("Parent rebuilds: 2") != null) heldUpdate = true
                android.view.Choreographer.getInstance().postFrameCallback(this)
            }
        }
        main {
            target.addTextChangedListener(watcher)
            android.view.Choreographer.getInstance().postFrameCallback(observer)
        }

        fun sample(name: String, label: String = "Save", enabled: Boolean = true) = main {
            assertSame(target, host.registry[id])
            assertSame(parent, target.parent)
            assertSame(background, target.background)
            assertSame(animator, target.stateListAnimator)
            assertEquals(label, target.text.toString())
            assertEquals("Actual rendered title", label, target.layout.text.toString())
            assertEquals(enabled, target.isEnabled)
            samples.put(org.json.JSONObject()
                .put("phase", name).put("label", label).put("id", id)
                .put("object", System.identityHashCode(target)).put("titleWrites", titleWrites)
                .put("pressed", target.isPressed).put("enabled", target.isEnabled)
                .put("foreground", target.currentTextColor)
                .put("ripple", target.rippleColor?.getColorForState(target.drawableState, 0))
                .put("bounds", bounds(target).toShortString()))
        }

        try {
            sample("ready")
            screenshot("ready")
            for (count in 1..4) {
                tap("Save")
                saves(count)
                sample("sibling-$count")
            }
            var rectangle = reveal(target)
            var down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle.exactCenterX(), rectangle.exactCenterY())
            SystemClock.sleep(500)
            assertTrue(main { target.isPressed })
            sample("held-sibling")
            screenshot("held-sibling")
            input(down, MotionEvent.ACTION_UP, rectangle.exactCenterX(), rectangle.exactCenterY())
            saves(5)
            assertEquals("Sibling callbacks assign no unchanged native title", 0, main { titleWrites })

            tap("Rebuild unchanged")
            await("Identical parent rebuild") { main { text("Parent rebuilds: 1") != null } }
            assertEquals(0, main { titleWrites })
            for (iteration in 0 until 4) {
                val label = if (iteration % 2 == 0) "Saved" else "Save"
                tap("Change Save label")
                await("Rendered label $label") { main { target.text.toString() == label } }
                sample("label-$iteration", label)
            }
            assertEquals(4, main { titleWrites })

            tap("Change Save foreground")
            tap("Save")
            saves(6)
            sample("foreground")
            tap("Change Save foreground")
            tap("Update while held")
            rectangle = reveal(target)
            down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle.exactCenterX(), rectangle.exactCenterY())
            await("Real contact survives Dart style update") { main { heldUpdate } }
            assertTrue(main { target.isPressed })
            sample("held-style")
            // UiAutomation can capture the last composed frame. Keep real contact
            // active while the already-verified style reaches the next display frame.
            SystemClock.sleep(250)
            screenshot("held-style")
            input(down, MotionEvent.ACTION_UP, rectangle.exactCenterX(), rectangle.exactCenterY())
            saves(7)

            tap("Disable Save")
            sample("disabled", enabled = false)
            tap("Save")
            saves(7)
            tap("Enable Save")
            tap("Save")
            saves(8)
            sample("reenabled")

            rectangle = reveal(target)
            down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle.exactCenterX(), rectangle.exactCenterY())
            SystemClock.sleep(200)
            input(down, MotionEvent.ACTION_CANCEL, rectangle.exactCenterX(), rectangle.exactCenterY())
            SystemClock.sleep(250)
            saves(8)
            assertFalse(main { target.isPressed })
            sample("cancelled")
            screenshot("released")
            assertEquals("Only four legitimate title updates", 4, main { titleWrites })

            // Independent Material control: the same explicit native colour
            // setters during genuine contact, without Natively configuration.
            val reference = main {
                com.google.android.material.button.MaterialButton(
                    target.context, null, androidx.appcompat.R.attr.borderlessButtonStyle
                ).apply {
                    text = "Native reference"
                    isAllCaps = false
                    setSingleLine(true)
                    setOnClickListener { }
                    (parent as android.view.ViewGroup).addView(this,
                        NativelyViewGroup.LayoutParams(
                            target.right + target.paddingStart, target.top,
                            target.width * 2, target.height
                        ))
                }
            }
            try {
                val referenceBounds = reveal(reference)
                down = SystemClock.uptimeMillis()
                input(down, MotionEvent.ACTION_DOWN,
                    referenceBounds.exactCenterX(), referenceBounds.exactCenterY())
                SystemClock.sleep(2000)
                screenshot("held-reference-before-style")
                main {
                    assertTrue(reference.isPressed)
                    reference.setTextColor(android.content.res.ColorStateList.valueOf(materialRed))
                    reference.rippleColor = android.content.res.ColorStateList.valueOf(0x1aff0000)
                }
                SystemClock.sleep(250)
                screenshot("held-reference-style")
                main {
                    assertTrue(reference.isPressed)
                    samples.put(org.json.JSONObject().put("phase", "native-reference-style")
                        .put("foreground", reference.currentTextColor)
                        .put("ripple", reference.rippleColor?.getColorForState(reference.drawableState, 0)))
                }
                input(down, MotionEvent.ACTION_UP,
                    referenceBounds.exactCenterX(), referenceBounds.exactCenterY())
            } finally {
                main { (parent as android.view.ViewGroup).removeView(reference) }
            }
        } finally {
            main {
                target.removeTextChangedListener(watcher)
                android.view.Choreographer.getInstance().removeFrameCallback(observer)
            }
        }
        assertEquals("No recreation, detach or visibility reset", 0, invalidFrames)
        assertTrue("Native contact observed", pressedFrames > 10)
        assertTrue("Style update observed during native contact", heldUpdate)
        java.io.File(directory, "observations.json").writeText(org.json.JSONObject()
            .put("samples", samples).put("frames", frames).put("invalidFrames", invalidFrames)
            .put("pressedFrames", pressedFrames).put("heldUpdate", heldUpdate).toString(2))
        android.util.Log.i("TEXT_BUTTON_CALLBACK_RESULT", "frames=$frames writes=$titleWrites heldUpdate=$heldUpdate")
    }

    /** Compatible updates through setState, genuine input and retained Android objects. */
    @Test
    fun buttonCompatibleUpdatesPublicDemo() {
        instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val samples = org.json.JSONArray()
        val directory = java.io.File(
            instrumentation.targetContext.getExternalFilesDir(null), "button-compatible-updates"
        )
        assertTrue(directory.exists() || directory.mkdirs())

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < end) SystemClock.sleep(30)
            assertTrue(message, condition())
        }

        fun button(label: String) = host.registry.values.filterIsInstance<Button>()
            .singleOrNull { it.text.toString() == label }

        fun text(value: String) = host.registry.values.filterIsInstance<TextView>()
            .firstOrNull { it !is Button && it.text.toString() == value }

        fun bounds(view: View): android.graphics.Rect {
            val position = IntArray(2)
            view.getLocationOnScreen(position)
            return android.graphics.Rect(
                position[0], position[1], position[0] + view.width, position[1] + view.height
            )
        }

        fun point(label: String): android.graphics.Rect = main {
            val target = button(label) ?: throw AssertionError("Missing public Button: $label")
            val rectangle = bounds(target)
            val visible = android.graphics.Rect()
            assertTrue(target.getGlobalVisibleRect(visible))
            assertTrue("Full measured control uncovered", visible.contains(rectangle))
            assertTrue("Public Button window is foreground and uncovered", target.hasWindowFocus())
            assertEquals(0.0, host.sampleEnvironment().viewInsetsBottom, 0.0)
            rectangle
        }

        fun input(down: Long, action: Int, rectangle: android.graphics.Rect) {
            val event = MotionEvent.obtain(
                down, SystemClock.uptimeMillis(), action,
                rectangle.exactCenterX(), rectangle.exactCenterY(), 0
            )
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(automation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }

        fun tap(label: String) {
            val rectangle = point(label)
            val down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle)
            SystemClock.sleep(80)
            input(down, MotionEvent.ACTION_UP, rectangle)
            SystemClock.sleep(150)
        }

        fun phase(name: String) = await("Dart phase: $name") {
            main { text("Button phase: $name") != null }
        }

        phase("ready")
        await("Public demo owns the foreground window") {
            main { button("Save")?.hasWindowFocus() == true }
        }
        val target = main { button("Save")!! }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val originalParent = main { target.parent }
        val originalBounds = main { bounds(target) }
        var frames = 0
        var invalidFrames = 0
        var heldUpdateObserved = false
        var pressedFrames = 0
        val observer = object : android.view.Choreographer.FrameCallback {
            override fun doFrame(time: Long) {
                frames++
                if (host.registry[id] !== target || target.parent !== originalParent ||
                    bounds(target) != originalBounds || !target.isAttachedToWindow ||
                    !target.isShown || target.alpha != 1f
                ) invalidFrames++
                if (target.isPressed) pressedFrames++
                if (text("Button phase: held-update") != null && target.isPressed &&
                    target.text.toString() == "Saved"
                ) heldUpdateObserved = true
                android.view.Choreographer.getInstance().postFrameCallback(this)
            }
        }
        main { android.view.Choreographer.getInstance().postFrameCallback(observer) }

        fun sample(name: String, label: String, enabled: Boolean = true) = main {
            assertSame(target, host.registry[id])
            assertSame(originalParent, target.parent)
            assertEquals(originalBounds, bounds(target))
            assertEquals(label, target.text.toString())
            assertEquals("Actual rendered Android label", label, target.layout.text.toString())
            assertEquals(enabled, target.isEnabled)
            assertEquals(enabled, target.hasOnClickListeners())
            samples.put(org.json.JSONObject()
                .put("phase", name).put("label", label).put("id", id)
                .put("object", System.identityHashCode(target)).put("retained", true)
                .put("bounds", bounds(target).toShortString()).put("pressed", target.isPressed)
                .put("focused", target.isFocused).put("enabled", enabled))
            android.util.Log.i("BUTTON_UPDATE_ACCEPTANCE", samples.getJSONObject(samples.length() - 1).toString())
        }

        fun screenshot(name: String) {
            java.io.File(directory, "$name.png").outputStream().use {
                automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
            }
        }

        try {
            sample("ready", "Save")
            screenshot("ready")
            tap("Save")
            phase("old-tap")
            assertNotNull(main { text("Old: 1 / New: 0") })
            for (iteration in 0 until 8) {
                val label = if (iteration % 2 == 0) "Saved" else "Save"
                tap("Change label")
                await("Repeated label: $label") { main { target.text.toString() == label } }
                sample("label-$iteration", label)
            }
            tap("Replace callback")
            phase("callback-updated")
            sample("callback-updated", "Save")
            tap("Save")
            phase("new-tap-1")
            assertNotNull(main { text("Old: 1 / New: 1") })
            tap("Disable")
            phase("disabled")
            sample("disabled", "Save", false)
            tap("Save")
            assertNotNull(main { text("Old: 1 / New: 1") })
            tap("Enable latest")
            phase("reenabled")
            sample("reenabled", "Save")
            tap("Restore check")
            phase("restored")
            sample("unchanged-parent", "Save")
            tap("Save")
            phase("new-tap-2")
            assertNotNull(main { text("Old: 1 / New: 2") })

            tap("Update during hold")
            val rectangle = point("Save")
            val down = SystemClock.uptimeMillis()
            input(down, MotionEvent.ACTION_DOWN, rectangle)
            phase("held-update")
            sample("held-update", "Saved")
            assertTrue(main { heldUpdateObserved })
            screenshot("held-update")
            input(down, MotionEvent.ACTION_UP, rectangle)
            phase("new-tap-3")
            assertNotNull(main { text("Old: 1 / New: 3") })

            val cancelDown = SystemClock.uptimeMillis()
            input(cancelDown, MotionEvent.ACTION_DOWN, point("Saved"))
            SystemClock.sleep(250)
            input(cancelDown, MotionEvent.ACTION_CANCEL, point("Saved"))
            SystemClock.sleep(300)
            assertNotNull(main { text("Old: 1 / New: 3") })
            sample("cancelled", "Saved")
            assertFalse(main { target.isPressed })
            screenshot("released")
            tap("Finish")
            phase("complete")
        } finally {
            main { android.view.Choreographer.getInstance().removeFrameCallback(observer) }
        }
        assertTrue("Display frames observed", frames > 100)
        assertEquals("No native recreation, detachment or visibility reset", 0, invalidFrames)
        assertTrue("Native pressed feedback observed", pressedFrames > 10)
        java.io.File(directory, "observations.json").writeText(org.json.JSONObject()
            .put("samples", samples).put("frames", frames).put("invalidFrames", invalidFrames)
            .put("pressedFrames", pressedFrames).put("heldUpdateObserved", heldUpdateObserved).toString(2))
    }

    /** Shared Dart Button demo, actual Android input, registry and accessibility. */
    @Test
    fun buttonLabelDisabledPublicDemo() {
        instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val samples = org.json.JSONArray()

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, condition())
        }
        fun button(label: String) = host.registry.values.filterIsInstance<Button>()
            .singleOrNull { it.text.toString() == label }
        fun text(value: String) = host.registry.values.filterIsInstance<TextView>()
            .firstOrNull { it !is Button && it.text.toString() == value }
        fun bounds(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }
        fun touch(x: Float, y: Float) {
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { assertTrue(automation.injectInputEvent(event, true)) } finally { event.recycle() }
                SystemClock.sleep(80)
            }
            SystemClock.sleep(300)
        }
        fun tap(label: String) {
            await("Public button: $label") { main { button(label) != null } }
            val point = main {
                val view = button(label)!!
                val r = bounds(view)
                val visible = android.graphics.Rect()
                assertTrue("Measured visible rectangle", view.getGlobalVisibleRect(visible))
                assertTrue("Full finite button is uncovered", visible.contains(r))
                val root = bounds(host.rootView!!)
                val keyboardTop = root.bottom - (host.sampleEnvironment().viewInsetsBottom * view.resources.displayMetrics.density).toInt()
                assertTrue("Measured hit point in current unobscured root",
                    root.contains(r.centerX(), r.centerY()) && r.centerY() < keyboardTop)
                assertTrue("Foreground window", view.hasWindowFocus())
                // This demo has no overlapping slots/overlays; the target's
                // measured full rectangle is within its native ancestor chain.
                Pair(r.exactCenterX(), r.exactCenterY())
            }
            touch(point.first, point.second)
        }
        fun phase(value: String) = await("Dart phase: $value") {
            main { text("Button phase: $value") != null }
        }
        phase("ready")
        val target = main { button("Save")!! }
        val id = main { host.registry.entries.single { it.value === target }.key }
        val sibling = main { text("Old: 0 / New: 0")!! }
        val siblingId = main { host.registry.entries.single { it.value === sibling }.key }
        val originalBounds = main { bounds(target) }
        val originalParent = main { target.parent }

        fun sample(name: String, enabled: Boolean, label: String) = main {
            assertSame(target, host.registry[id])
            assertSame(originalParent, target.parent)
            assertSame(sibling, host.registry[siblingId])
            assertEquals(originalBounds, bounds(target))
            assertEquals(enabled, target.isEnabled)
            assertEquals(enabled, target.hasOnClickListeners())
            assertEquals(label, target.text.toString())
            val info = target.createAccessibilityNodeInfo()
            assertEquals(enabled, info.isEnabled)
            assertEquals(label, info.text.toString())
            assertTrue("Native label fits available width", target.paint.measureText(label) <= target.width - target.compoundPaddingLeft - target.compoundPaddingRight)
            assertNotNull(target.layout)
            assertTrue("Native text fits finite height", target.layout.height <= target.height - target.compoundPaddingTop - target.compoundPaddingBottom)
            samples.put(org.json.JSONObject().put("phase", name).put("id", id)
                .put("enabled", enabled).put("label", label).put("bounds", bounds(target).toShortString())
                .put("fontScale", target.resources.configuration.fontScale)
                .put("textSizePx", target.textSize).put("textHeight", target.layout.height)
                .put("nativeFocused", target.isFocused).put("accessibilityEnabled", info.isEnabled)
                .put("accessibilityLabel", info.text.toString()).put("retained", true))
            android.util.Log.i("BUTTON_ACCEPTANCE", samples.getJSONObject(samples.length() - 1).toString())
        }
        sample("ready", true, "Save")
        tap("Save"); phase("old-tap")
        assertNotNull(main { text("Old: 1 / New: 0") })
        tap("Disable"); phase("disabled")
        sample("disabled", false, "Save")
        tap("Save")
        assertNotNull(main { text("Old: 1 / New: 0") })
        phase("disabled")
        tap("Enable latest"); phase("reenabled")
        sample("reenabled", true, "Save")
        tap("Save"); phase("new-tap-1")
        assertNotNull(main { text("Old: 1 / New: 1") })
        tap("Change label"); phase("renamed")
        sample("renamed", true, "Saved")
        tap("Open page")
        await("Actual native page covers root") { main { text("Button covered page")?.isShown == true } }
        // Native input at the formerly uncovered measured target now hits the
        // covering presentation. Dart's activity rejection is tested separately.
        touch(originalBounds.exactCenterX(), originalBounds.exactCenterY())
        assertNotNull(main { text("Old: 1 / New: 1") })
        samples.put(org.json.JSONObject().put("phase", "covered").put("calls", "1/1"))
        tap("Return")
        await("Native page dismissed") { main { text("Button covered page") == null } }
        tap("Restore check"); phase("restored")
        sample("restored", true, "Saved")
        tap("Saved"); phase("new-tap-2")
        assertNotNull(main { text("Old: 1 / New: 2") })
        tap("Remove"); phase("removed")
        main {
            assertNull(host.registry[id])
            assertNull(target.parent)
            assertFalse(target.hasOnClickListeners())
            assertEquals(-1, host.triggerEvent(id, "onPressed"))
            assertSame(sibling, host.registry[siblingId])
        }
        samples.put(org.json.JSONObject().put("phase", "removed").put("registryAbsent", true)
            .put("listenerAbsent", true).put("parentAbsent", true))
        val directory = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "button-label-disabled")
        assertTrue(directory.exists() || directory.mkdirs())
        java.io.File(directory, "observations.json").writeText(samples.toString(2))
        java.io.File(directory, "removed.png").outputStream().use {
            automation.takeScreenshot().compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
        }
        tap("Finish"); phase("complete")
    }

    /** Eight bottom-bar/keyboard/resize states through the shared public demo. */
    @Test
    fun scaffoldBottomSpacingPublicDemo() {
        instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            assertTrue(message, condition())
        }

        fun rect(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }

        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }

        lateinit var scroll: NativelyScrollView
        lateinit var editor: android.widget.EditText

        fun event(down: Long, action: Int, x: Float, y: Float) {
            val e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            e.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(e, true)) } finally { e.recycle() }
        }

        fun viewport(): android.graphics.Rect = main {
            val r = rect(scroll)
            val root = rect(host.rootView!!)
            val keyboardTop = root.bottom - (host.sampleEnvironment().viewInsetsBottom * scroll.density).toInt()
            r.bottom = minOf(r.bottom, keyboardTop)
            r
        }

        fun tap(title: String) {
            await("Public control exists: $title") { main { button(title) != null } }
            var point: android.graphics.Rect? = null
            for (attempt in 0..8) {
                val bounds = main { rect(button(title)!!) }
                val visible = viewport()
                val candidate = android.graphics.Rect(bounds)
                if (candidate.intersect(visible) && candidate.height() >= 8) {
                    point = candidate
                    break
                }
                if (attempt == 8) break
                val upper = visible.top + visible.height() * .2f
                val lower = visible.top + visible.height() * .8f
                val from = if (bounds.centerY() < visible.top) upper else lower
                val to = if (bounds.centerY() < visible.top) lower else upper
                val down = SystemClock.uptimeMillis()
                event(down, MotionEvent.ACTION_DOWN, visible.exactCenterX(), from)
                for (step in 1..20) {
                    SystemClock.sleep(25)
                    event(
                        down, MotionEvent.ACTION_MOVE,
                        visible.exactCenterX(), from + (to - from) * step / 20
                    )
                }
                event(down, MotionEvent.ACTION_UP, visible.exactCenterX(), to)
                SystemClock.sleep(600)
            }
            val p = requireNotNull(point) { "Uncovered point unreachable: $title" }
            assertTrue("Point inside measured viewport", viewport().contains(p.centerX(), p.centerY()))
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, p.exactCenterX(), p.exactCenterY())
            SystemClock.sleep(80)
            event(down, MotionEvent.ACTION_UP, p.exactCenterX(), p.exactCenterY())
            SystemClock.sleep(300)
        }

        await("Actual Dart demo and editor") { main {
            host.registry.values.filterIsInstance<android.widget.EditText>().any { it.hint?.toString() == "Visible editor" }
        } }
        editor = main { host.registry.values.filterIsInstance<android.widget.EditText>().first { it.hint?.toString() == "Visible editor" } }
        scroll = main { host.registry.values.filterIsInstance<NativelyScrollView>().single() }
        tap("Top: off")
        tap("Bottom: off")
        await("Bottom slot") { main { host.registry.values.filterIsInstance<TextView>().any { it.text == "Generic bottom slot" } } }
        val retained = main { host.registry.filterValues { it === editor || it === scroll ||
            it === button("Action: 0") || it === scroll.parent } }
        val samples = org.json.JSONArray()

        fun sample(name: String, safe: Boolean, keyboard: Boolean, resize: Boolean = true) {
            await("Keyboard state: $name") { main { (host.sampleEnvironment().viewInsetsBottom > 0) == keyboard } }
            SystemClock.sleep(700)
            main {
                val root = rect(host.rootView!!)
                val bar = host.registry.values.filterIsInstance<TextView>().first { it.text == "Generic bottom slot" }
                val action = button("Action: 0")!!
                val env = host.sampleEnvironment()
                val density = scroll.density
                val independent = TextView(bar.context).apply {
                    text = bar.text
                    typeface = bar.typeface
                    setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, bar.textSize)
                    includeFontPadding = false
                }
                independent.measure(
                    View.MeasureSpec.makeMeasureSpec(bar.width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                )
                assertEquals("Independent Android text measurement", independent.measuredHeight, bar.height)
                val padding = if (!resize && keyboard) env.viewPaddingBottom else env.paddingBottom
                val d = bar.height + if (safe) padding * density else 0.0
                val obstruction = if (resize) env.viewInsetsBottom * density else 0.0
                val end = root.bottom - maxOf(obstruction, d)
                assertEquals("Only explicit safe padding contributes D", root.bottom - d, rect(bar).top.toDouble(), 2.0)
                assertEquals("Body avoids max(K,D) once", end, rect(scroll).bottom.toDouble(), 2.0)
                assertEquals("Action follows body", end - 16.0 * density, rect(action).bottom.toDouble(), 2.0)
                if (keyboard) {
                    assertTrue("Full software keyboard", env.viewInsetsBottom > root.height() / density / 4)
                    assertTrue("Keyboard covers anchored bar", rect(bar).top >= root.bottom - env.viewInsetsBottom * density)
                }
                assertTrue("Retained editor/scroll/action/parent", retained.all { host.registry[it.key] === it.value })
                fun r(v: View) = org.json.JSONArray(listOf(rect(v).left / density, rect(v).top / density,
                    v.width / density, v.height / density))
                val json = org.json.JSONObject().apply {
                    put("phase", name)
                    put("safeBar", safe)
                    put("resize", resize)
                    put("textHeight", bar.height / density)
                    put("independentTextHeight", independent.measuredHeight / density)
                    put("D", d / density)
                    put("root", r(host.rootView!!))
                    put("body", r(scroll))
                    put("bottom", r(bar))
                    put("action", r(action))
                    put("Pbottom", env.paddingBottom)
                    put("Vbottom", env.viewPaddingBottom)
                    put("Ibottom", env.viewInsetsBottom)
                    put("P", org.json.JSONArray(listOf(env.paddingLeft, env.paddingTop, env.paddingRight, env.paddingBottom)))
                    put("V", org.json.JSONArray(listOf(env.viewPaddingLeft, env.viewPaddingTop, env.viewPaddingRight, env.viewPaddingBottom)))
                    put("I", org.json.JSONArray(listOf(env.viewInsetsLeft, env.viewInsetsTop, env.viewInsetsRight, env.viewInsetsBottom)))
                    put("retained", true)
                }
                samples.put(json)
                android.util.Log.i("SPACING_NATIVE", json.toString())
            }
            val file = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "spacing-$name.png")
            automation.takeScreenshot()!!.let { screenshot ->
                file.outputStream().use { screenshot.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                screenshot.recycle()
            }
        }

        sample("bare-resize-hidden", false, false)
        tap("Bar safe: off")
        sample("safe-resize-hidden", true, false)
        tap("Focus visible")
        sample("safe-resize-keyboard", true, true)
        tap("Bar safe: on")
        sample("bare-resize-keyboard", false, true)
        tap("Resize: on")
        sample("bare-noresize-keyboard", false, true, false)
        tap("Bar safe: off")
        sample("safe-noresize-keyboard", true, true, false)
        tap("Hide keyboard")
        sample("safe-noresize-hidden", true, false, false)
        tap("Bar safe: on")
        sample("bare-noresize-hidden", false, false, false)
        java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "bottom-spacing.json").writeText(samples.toString(2))
    }

    /** One real-input flow; expectations use native window/route geometry. */
    @Test
    fun scaffoldBodyExtensionPublicDemo() {
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext,
            MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            assertTrue(message, condition())
        }
        fun within(view: View, parent: View): Boolean {
            var current: View? = view
            while (current != null) {
                if (current === parent) return true
                current = current.parent as? View
            }
            return false
        }
        fun rect(view: View): android.graphics.Rect {
            val at = IntArray(2); view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }
        fun node(title: String): android.view.accessibility.AccessibilityNodeInfo? {
            fun find(n: android.view.accessibility.AccessibilityNodeInfo): android.view.accessibility.AccessibilityNodeInfo? {
                if (n.text?.toString() == title && n.isVisibleToUser) return n
                for (i in n.childCount - 1 downTo 0) n.getChild(i)?.let { find(it)?.let { found -> return found } }
                return null
            }
            return automation.rootInActiveWindow?.let { find(it) }
        }
        fun event(down: Long, action: Int, x: Float, y: Float) {
            val input = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            input.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(input, true)) } finally { input.recycle() }
        }
        fun touch(x: Float, y: Float) {
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, x, y); SystemClock.sleep(80)
            event(down, MotionEvent.ACTION_UP, x, y); SystemClock.sleep(300)
        }
        fun tap(title: String) {
            await("Visible control: $title") { node(title) != null }
            val r = android.graphics.Rect(); node(title)!!.getBoundsInScreen(r)
            touch(r.exactCenterX(), r.exactCenterY())
        }
        fun shell(command: String) {
            automation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes() }
            }
        }
        await("Actual public Dart entrypoint") { node("Natively Scaffold demo") != null }
        fun editorIn(title: String): android.widget.EditText = main {
            val heading = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == title }
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(heading).requireView()
            host.registry.values.filterIsInstance<android.widget.EditText>()
                .first { it.hint?.toString() == "Visible editor" && within(it, route) }
        }
        fun inspect(editor: android.widget.EditText, name: String, extended: Boolean, safeBody: Boolean, tall: Boolean = false, resize: Boolean = true, safeBar: Boolean = false, bottomExtended: Boolean = true) = main {
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(editor).requireView()
            val scroll = host.registry.values.filterIsInstance<NativelyScrollView>().first { within(editor, it) }
            val top = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == "Generic top slot" && within(it, route) }
            val bottom = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == "Generic bottom slot" && within(it, route) }
            val visible = android.graphics.Rect(); assertTrue(route.getGlobalVisibleRect(visible))
            val at = IntArray(2); route.rootView.getLocationOnScreen(at); visible.offset(at[0], at[1])
            val window = activity.windowManager.currentWindowMetrics.bounds
            assertTrue(visible.intersect(window))
            val insets = route.rootWindowInsets!!
            val ime = insets.getInsets(android.view.WindowInsets.Type.ime()).bottom
            val obstruction = if (ime == 0) 0 else maxOf(0, visible.bottom - maxOf(visible.top, window.bottom - ime))
            val systemTop = insets.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.displayCutout()).top
            val safeTop = maxOf(0, minOf(visible.bottom, window.top + systemTop) - maxOf(visible.top, window.top))
            val density = editor.resources.displayMetrics.density
            val expectedTop = visible.top + if (extended && !safeBody) 0 else safeTop + ((if (tall) 80 else 56) * density).toInt()
            assertEquals("$name body top", expectedTop.toDouble(), rect(scroll).top.toDouble(), 2.0)
            val persistentBottom = insets.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.displayCutout()).bottom
            val localSafeBottom = maxOf(0, visible.bottom - maxOf(visible.top, window.bottom - persistentBottom))
            val padding = if (!resize && obstruction > 0) localSafeBottom else maxOf(0, localSafeBottom - obstruction)
            val d = bottom.height + if (safeBar) padding else 0
            val contentBottom = visible.bottom - maxOf(if (resize) obstruction else 0, d)
            assertEquals("$name bottom bar anchors to local bottom", (visible.bottom - d).toDouble(), rect(bottom).top.toDouble(), 2.0)
            val expectedBodyBottom = if (bottomExtended && !safeBody && (if (resize) obstruction else 0) <= d) visible.bottom else contentBottom
            assertEquals("$name body extension / explicit avoidance", expectedBodyBottom.toDouble(), rect(scroll).bottom.toDouble(), 2.0)
            val action = host.registry.values.filterIsInstance<Button>().first { it.text.toString().startsWith("Action:") && within(it, route) }
            assertEquals("$name action endpoint", contentBottom - 16.0 * density, rect(action).bottom.toDouble(), 2.0)
            if (obstruction > d) assertTrue("$name actual full IME covers anchored bar", rect(bottom).top >= window.bottom - ime)
            val independent = TextView(bottom.context).apply {
                text = bottom.text; typeface = bottom.typeface
                setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, bottom.textSize); includeFontPadding = false
            }
            independent.measure(View.MeasureSpec.makeMeasureSpec(bottom.width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            assertEquals("$name independent native Text height", independent.measuredHeight, bottom.height)
            assertEquals("$name current top height", ((if (tall) 80 else 56) * density).toDouble(), top.height.toDouble(), 2.0)
            android.util.Log.i("EXTEND_NATIVE", org.json.JSONObject().apply {
                put("checkpoint", name); put("route", visible.toShortString()); put("body", rect(scroll).toShortString())
                put("top", rect(top).toShortString()); put("bottom", rect(bottom).toShortString()); put("ime", ime)
                put("bottomExtended", bottomExtended); put("safeBody", safeBody); put("topExtended", extended); put("obstruction", obstruction); put("D", d); put("resize", resize); put("safeBar", safeBar)
                put("action", rect(action).toShortString()); put("retained", true)
                put("focus", editor.hasFocus()); put("text", editor.text)
                put("selection", "${editor.selectionStart}/${editor.selectionEnd}")
            }.toString())
        }
        val editor = editorIn("Natively Scaffold demo")
        val scroll = main { host.registry.values.filterIsInstance<NativelyScrollView>().first { within(editor, it) } }
        val originals = main { host.registry.entries.filter { it.value === editor || it.value === scroll || it.value === scroll.parent || (it.value as? Button)?.text.toString() == "Action: 0" }.map { it.key to it.value }.toMutableList() }
        fun retained() = main { for ((id, view) in originals) assertSame(view, host.registry[id]) }
        fun screenshot(name: String) {
            val file = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "bottom-extension-$name.png")
            automation.takeScreenshot()!!.let { shot ->
                file.outputStream().use { shot.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                shot.recycle()
            }
        }

        // Accessibility visibility does not establish that an overlay leaves a hit point.
        fun controlGeometry(title: String, sourceEditor: android.widget.EditText = editor) = main {
            val scroll = host.registry.values.filterIsInstance<NativelyScrollView>().first { within(sourceEditor, it) }
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(sourceEditor).requireView()
            val button = host.registry.values.filterIsInstance<Button>()
                .first { it.text.toString() == title && within(it, scroll) }
            val top = host.registry.values.filterIsInstance<TextView>()
                .first { it.text.toString() == "Generic top slot" && within(it, route) }
            val barButton = host.registry.values.filterIsInstance<Button>()
                .first { it.text.toString().startsWith("Bar taps: ") && within(it, route) }
            val bottom = host.registry.values.filterIsInstance<TextView>()
                .first { it.text.toString() == "Generic bottom slot" && within(it, route) }

            val origin = IntArray(2); scroll.rootView.getLocationOnScreen(origin)
            val viewport = android.graphics.Rect()
            assertTrue("Current native scroll viewport", scroll.getGlobalVisibleRect(viewport))
            viewport.offset(origin[0], origin[1])
            val window = activity.windowManager.currentWindowMetrics.bounds
            assertTrue(viewport.intersect(window))
            val appBar = rect(top).apply { union(rect(barButton)) }
            val bottomBar = rect(bottom)
            val ime = route.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom
            viewport.top = maxOf(viewport.top, appBar.bottom)
            viewport.bottom = minOf(viewport.bottom, bottomBar.top, window.bottom - ime)
            assertFalse("Unobstructed native scroll viewport", viewport.isEmpty)

            val target = rect(button)
            val visible = android.graphics.Rect()
            var point: android.graphics.Point? = null
            if (button.isShown && button.isEnabled && button.isClickable && button.getGlobalVisibleRect(visible)) {
                visible.offset(origin[0], origin[1])
                if (visible.intersect(target) && visible.intersect(viewport)) {
                    point = android.graphics.Point(visible.centerX(), visible.centerY())
                    assertTrue("$title native bounds contain hit point", target.contains(point.x, point.y))
                    assertTrue("$title scroll viewport contains hit point", viewport.contains(point.x, point.y))
                    assertFalse("$title outside appBar", appBar.contains(point.x, point.y))
                    assertFalse("$title outside bottom slot", bottomBar.contains(point.x, point.y))
                    assertTrue("$title outside IME", point.y < window.bottom - ime)
                }
            }
            Triple(viewport, target, point)
        }
        fun uncoveredControlPoint(title: String, sourceEditor: android.widget.EditText = editor): android.graphics.Point {
            for (attempt in 0..6) {
                val (viewport, target, point) = controlGeometry(title, sourceEditor)
                android.util.Log.i("EXTEND_INPUT", org.json.JSONObject().apply {
                    put("control", title); put("attempt", attempt); put("viewport", viewport.toShortString())
                    put("target", target.toShortString()); put("point", point?.toString())
                    put("scrollY", main { scroll.scrollY })
                }.toString())
                if (point != null) return point
                if (attempt == 6) break

                val x = viewport.left + viewport.width() * 0.1f
                val earlier = target.centerY() < viewport.centerY()
                val from = viewport.top + viewport.height() * (if (earlier) 0.2f else 0.8f)
                val to = viewport.top + viewport.height() * (if (earlier) 0.8f else 0.2f)
                val down = SystemClock.uptimeMillis()
                event(down, MotionEvent.ACTION_DOWN, x, from)
                for (step in 1..12) {
                    SystemClock.sleep(40)
                    event(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 12)
                }
                SystemClock.sleep(100)
                event(down, MotionEvent.ACTION_UP, x, to)
                SystemClock.sleep(300)
            }
            fail("$title has no uncovered native hit point after six touch scrolls")
            throw AssertionError("Unreachable")
        }

        fun tapControl(title: String, sourceEditor: android.widget.EditText = editor) {
            val point = uncoveredControlPoint(title, sourceEditor)
            touch(point.x.toFloat(), point.y.toFloat())
        }
        fun tapOverlay(title: String) {
            val point = main {
                val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(editor).requireView()
                val button = host.registry.values.filterIsInstance<Button>().first { it.text.toString() == title && within(it, route) }
                val visible = android.graphics.Rect()
                assertTrue("$title native visible bounds", button.getGlobalVisibleRect(visible))
                val origin = IntArray(2); button.rootView.getLocationOnScreen(origin)
                visible.offset(origin[0], origin[1])
                assertTrue(visible.intersect(rect(button)))
                val window = activity.windowManager.currentWindowMetrics.bounds
                assertTrue(visible.intersect(window))
                val ime = button.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom
                visible.bottom = minOf(visible.bottom, window.bottom - ime)
                if (title.startsWith("Action:")) {
                    val top = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == "Generic top slot" && within(it, route) }
                    val barButton = host.registry.values.filterIsInstance<Button>().first { it.text.toString().startsWith("Bar taps:") && within(it, route) }
                    val bottom = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == "Generic bottom slot" && within(it, route) }
                    visible.top = maxOf(visible.top, rect(top).bottom, rect(barButton).bottom)
                    visible.bottom = minOf(visible.bottom, rect(bottom).top)
                }
                assertFalse("$title uncovered native hit region", visible.isEmpty)
                android.graphics.Point(visible.centerX(), visible.centerY())
            }
            touch(point.x.toFloat(), point.y.toFloat())
        }

        tap("Top: off"); tap("Bottom: off")
        inspect(editor, "root-default", false, false, bottomExtended = false)
        main {
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(editor).requireView()
            originals.addAll(host.registry.entries.filter { within(it.value, route) &&
                ((it.value as? TextView)?.text.toString() == "Generic bottom slot" ||
                 (it.value as? TextView)?.text.toString() == "Generic top slot" ||
                 (it.value as? Button)?.text.toString() == "Bar taps: 0") }.map { it.key to it.value })
        }
        val bottomPoint = uncoveredControlPoint("Bottom extend: off")
        touch(bottomPoint.x.toFloat(), bottomPoint.y.toFloat())
        inspect(editor, "root-bottom-extended", false, false); retained(); screenshot("root-bottom-extended")
        tapControl("Extend: off"); inspect(editor, "root-extended", true, false); retained()
        tapOverlay("Action: 0")
        await("Real floating action touch") { node("Action: 1") != null }
        tapOverlay("Bar taps: 0")
        await("Top overlay receives real tap") { node("Bar taps: 1") != null }
        tapControl("SafeArea: off"); inspect(editor, "root-safe", true, true)
        tapControl("Focus visible")
        await("Full real IME") { main { editor.hasFocus() && editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 400 } }
        shell("input text extended")
        await("Text and selection") { main { editor.text.toString() == "extended" && editor.selectionStart == 8 && editor.selectionEnd == 8 } }
        inspect(editor, "root-keyboard", true, true); retained(); screenshot("root-keyboard")
        val safePoint = uncoveredControlPoint("Bar safe: off")
        touch(safePoint.x.toFloat(), safePoint.y.toFloat())
        inspect(editor, "root-safe-bar-keyboard", true, true, safeBar = true); retained()
        val resizePoint = uncoveredControlPoint("Resize: on")
        touch(resizePoint.x.toFloat(), resizePoint.y.toFloat())
        inspect(editor, "root-resize-false-keyboard", true, true, resize = false, safeBar = true); retained()
        val resizeOnPoint = uncoveredControlPoint("Resize: off")
        touch(resizeOnPoint.x.toFloat(), resizeOnPoint.y.toFloat())
        val barePoint = uncoveredControlPoint("Bar safe: on")
        touch(barePoint.x.toFloat(), barePoint.y.toFloat())
        tapControl("Height: 56"); inspect(editor, "root-tall-keyboard", true, true, true); retained()
        main { assertTrue(editor.hasFocus()); assertEquals("extended", editor.text.toString()); assertEquals(8, editor.selectionStart) }
        val finalPoint = uncoveredControlPoint("Focus final")
        touch(finalPoint.x.toFloat(), finalPoint.y.toFloat())
        val finalEditor = main { host.registry.values.filterIsInstance<android.widget.EditText>().first {
            it.hint?.toString() == "Final editor" && within(it, scroll) } }
        await("Final field revealed above full software IME") { main {
            val keyboardTop = activity.windowManager.currentWindowMetrics.bounds.bottom -
                finalEditor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom
            finalEditor.hasFocus() && rect(finalEditor).bottom <= keyboardTop && rect(finalEditor).top >= rect(scroll).top
        } }
        shell("input text final")
        await("Final editor genuine input") { main { finalEditor.text.toString() == "final" } }
        val visiblePoint = uncoveredControlPoint("Focus visible")
        touch(visiblePoint.x.toFloat(), visiblePoint.y.toFloat())
        await("Original editor focus restored") { main { editor.hasFocus() } }
        retained()
        // A genuine drag is native-owned; no direct scrollTo or Dart callback.
        val bounds = main { rect(scroll) }; val x = bounds.left + bounds.width() * 0.1f
        val down = SystemClock.uptimeMillis(); val from = bounds.top + bounds.height() * 0.8f; val to = bounds.top + bounds.height() * 0.2f
        event(down, MotionEvent.ACTION_DOWN, x, from)
        for (step in 1..12) { SystemClock.sleep(40); event(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 12) }
        event(down, MotionEvent.ACTION_UP, x, to)
        await("Real drag changes native offset") { main { scroll.scrollY > 0 } }
        retained()
        shell("input keyevent BACK")
        await("Keyboard hidden") { main { editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0 } }
        val extendPoint = uncoveredControlPoint("Extend: on")
        inspect(editor, "root-hidden", true, true, true)
        tapControl("SafeArea: on"); inspect(editor, "root-hidden-raw", true, false, true); screenshot("root-hidden-raw")
        tapControl("SafeArea: off")
        touch(extendPoint.x.toFloat(), extendPoint.y.toFloat())
        inspect(editor, "root-restored", false, true, true); retained()
        val barButton = main { host.registry.values.filterIsInstance<Button>().first { it.text.toString() == "Bar taps: 1" && !within(it, scroll) } }
        val barCount = main { barButton.text.toString() }
        val sheetPoint = uncoveredControlPoint("Open sheet")
        touch(sheetPoint.x.toFloat(), sheetPoint.y.toFloat())
        await("Smaller sheet public content") { node("Scaffold sheet demo") != null }
        main { assertEquals("Opening sheet must not tap the appBar", barCount, barButton.text.toString()) }
        val sheetEditor = editorIn("Scaffold sheet demo")
        val sheetOriginals = main {
            val sheetScroll = host.registry.values.filterIsInstance<NativelyScrollView>().first { within(sheetEditor, it) }
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(sheetEditor).requireView()
            // ADR-0023 permits a collapsed sheet's raw off-window tail.
            val sheetViewport = android.graphics.Rect()
            assertTrue("Sheet has a visible measured viewport", route.getGlobalVisibleRect(sheetViewport))
            val windowOrigin = IntArray(2)
            route.rootView.getLocationOnScreen(windowOrigin)
            sheetViewport.offset(windowOrigin[0], windowOrigin[1])
            assertTrue("Sheet viewport intersects its window", sheetViewport.intersect(rect(route.rootView)))
            assertTrue("Sheet measured viewport smaller than root", sheetViewport.height() < rect(host.rootView!!).height())
            android.util.Log.i("EXTEND_VIEWPORT", org.json.JSONObject().apply {
                put("rawRoute", rect(route).toShortString()); put("visibleRoute", sheetViewport.toShortString())
                put("root", rect(host.rootView!!).toShortString())
            }.toString())

            host.registry.entries.filter { it.value === sheetEditor || it.value === sheetScroll || it.value === sheetScroll.parent ||
                (it.value is Button && (it.value as Button).text.toString().startsWith("Action:") && within(it.value, route)) }.map { it.key to it.value }.toMutableList()
        }
        tap("Top: off"); tap("Bottom: off")
        val sheetBottomPoint = uncoveredControlPoint("Bottom extend: off", sheetEditor)
        touch(sheetBottomPoint.x.toFloat(), sheetBottomPoint.y.toFloat())
        inspect(sheetEditor, "sheet-bottom-extended", false, false); screenshot("sheet-bottom-extended")
        val sheetTopPoint = uncoveredControlPoint("Extend: off", sheetEditor)
        touch(sheetTopPoint.x.toFloat(), sheetTopPoint.y.toFloat())
        val sheetSafePoint = uncoveredControlPoint("SafeArea: off", sheetEditor)
        touch(sheetSafePoint.x.toFloat(), sheetSafePoint.y.toFloat())
        inspect(sheetEditor, "sheet-extended", true, true)
        main {
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(sheetEditor).requireView()
            sheetOriginals.addAll(host.registry.entries.filter { within(it.value, route) &&
                ((it.value as? TextView)?.text.toString() == "Generic bottom slot" ||
                 (it.value as? TextView)?.text.toString() == "Generic top slot") }.map { it.key to it.value })
        }
        tapControl("Focus visible", sheetEditor)
        await("Sheet full IME") { main { sheetEditor.hasFocus() && sheetEditor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 400 } }
        shell("input text sheet")
        await("Sheet native edit") { main { sheetEditor.text.toString() == "sheet" } }
        inspect(sheetEditor, "sheet-keyboard", true, true); screenshot("sheet-keyboard")
        shell("input keyevent BACK")
        await("Sheet hide propagation") { main { sheetEditor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0 } }
        inspect(sheetEditor, "sheet-hidden", true, true)
        tapControl("SafeArea: on", sheetEditor); inspect(sheetEditor, "sheet-hidden-raw", true, false); screenshot("sheet-hidden-raw")
        tapControl("SafeArea: off", sheetEditor)
        main { for ((id, view) in sheetOriginals) assertSame("Sheet retained native identity", view, host.registry[id]) }
        tapControl("Extend: on", sheetEditor); inspect(sheetEditor, "sheet-restored", false, true)
        tapControl("Dismiss sheet", sheetEditor)
        await("Parent restored") { node("Natively Scaffold demo") != null }
        retained()
        main { assertEquals("extended", editor.text.toString()); assertEquals(8, editor.selectionStart) }
    }

    /** One real-input flow; expectations use native window/route geometry. */
    @Test
    fun scaffoldFloatingActionPublicDemo() {
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext,
            MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            assertTrue(message, condition())
        }
        fun within(view: View, parent: View): Boolean {
            var current: View? = view
            while (current != null) {
                if (current === parent) return true
                current = current.parent as? View
            }
            return false
        }
        fun rect(view: View): android.graphics.Rect {
            val at = IntArray(2); view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }
        fun node(title: String): android.view.accessibility.AccessibilityNodeInfo? {
            fun find(n: android.view.accessibility.AccessibilityNodeInfo): android.view.accessibility.AccessibilityNodeInfo? {
                if (n.text?.toString() == title && n.isVisibleToUser) return n
                for (i in n.childCount - 1 downTo 0) n.getChild(i)?.let { find(it)?.let { found -> return found } }
                return null
            }
            return automation.rootInActiveWindow?.let { find(it) }
        }
        fun event(down: Long, action: Int, x: Float, y: Float) {
            val input = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            input.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(input, true)) } finally { input.recycle() }
        }
        fun touch(x: Float, y: Float) {
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, x, y); SystemClock.sleep(80)
            event(down, MotionEvent.ACTION_UP, x, y); SystemClock.sleep(300)
        }
        fun tap(title: String) {
            await("Visible control: $title") { node(title) != null }
            val r = android.graphics.Rect(); node(title)!!.getBoundsInScreen(r)
            touch(r.exactCenterX(), r.exactCenterY())
        }
        fun shell(command: String) {
            automation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes() }
            }
        }
        await("Actual public Dart entrypoint") { node("Natively Scaffold demo") != null }
        fun editorIn(title: String): android.widget.EditText = main {
            val heading = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == title }
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(heading).requireView()
            host.registry.values.filterIsInstance<android.widget.EditText>()
                .first { it.hint?.toString() == "Visible editor" && within(it, route) }
        }
        fun inspect(editor: android.widget.EditText, name: String, bars: Boolean, tall: Boolean = false, resize: Boolean = true): Button = main {
            val route = androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(editor).requireView()
            val action = host.registry.values.filterIsInstance<Button>()
                .first { it.text.toString().startsWith("Action:") && within(it, route) }
            val visible = android.graphics.Rect(); assertTrue(route.getGlobalVisibleRect(visible))
            val at = IntArray(2); route.rootView.getLocationOnScreen(at); visible.offset(at[0], at[1])
            val window = activity.windowManager.currentWindowMetrics.bounds
            assertTrue(visible.intersect(window))
            val insets = route.rootWindowInsets!!
            val safe = insets.getInsets(android.view.WindowInsets.Type.systemBars() or android.view.WindowInsets.Type.displayCutout())
            val ime = insets.getInsets(android.view.WindowInsets.Type.ime()).bottom
            val obstruction = if (ime == 0) 0 else maxOf(0, visible.bottom - maxOf(visible.top, window.bottom - ime))
            val bottomSafe = maxOf(0, minOf(visible.bottom, window.bottom) - maxOf(visible.top, window.bottom - safe.bottom))
            val residual = maxOf(0, bottomSafe - obstruction)
            val density = action.resources.displayMetrics.density
            val bottomHeight = if (bars) host.registry.values.filterIsInstance<TextView>()
                .first { it.text.toString() == "Generic bottom slot" && within(it, route) }.height else 0
            val expectedBottom = visible.bottom - maxOf(if (resize) obstruction else 0, bottomHeight) -
                (if (bars) 0 else residual) - 16 * density
            val actual = rect(action)
            assertEquals("$name bottom", expectedBottom.toDouble(), actual.bottom.toDouble(), 2.0)
            assertEquals("$name trailing", (visible.right - 16 * density).toDouble(), actual.right.toDouble(), 2.0)
            assertEquals(112 * density.toDouble(), actual.width().toDouble(), 2.0)
            assertEquals(48 * density.toDouble(), actual.height().toDouble(), 2.0)
            val scroll = host.registry.values.filterIsInstance<NativelyScrollView>().first { within(editor, it) }
            if (bars) {
                val top = host.registry.values.filterIsInstance<TextView>().first { it.text.toString() == "Generic top slot" && within(it, route) }
                assertEquals((if (tall) 80 else 56) * density.toDouble(), top.height.toDouble(), 2.0)
            }
            android.util.Log.i("FLOAT_NATIVE", org.json.JSONObject().apply {
                put("checkpoint", name); put("route", visible.toShortString()); put("action", actual.toShortString())
                put("body", rect(scroll).toShortString()); put("ime", ime); put("obstruction", obstruction)
                put("safeBottom", bottomSafe); put("text", editor.text); put("focus", editor.hasFocus())
                put("selection", "${editor.selectionStart}/${editor.selectionEnd}")
            }.toString())
            action
        }
        val editor = editorIn("Natively Scaffold demo")
        val scroll = main { host.registry.values.filterIsInstance<NativelyScrollView>().first { within(editor, it) } }
        val editorId = main { host.registry.entries.first { it.value === editor }.key }
        val scrollId = main { host.registry.entries.first { it.value === scroll }.key }
        val action = inspect(editor, "root-body-only", false)
        val actionId = main { host.registry.entries.first { it.value === action }.key }
        fun retained(actionPresent: Boolean = true) = main {
            assertSame(editor, host.registry[editorId]); assertSame(scroll, host.registry[scrollId])
            if (actionPresent) assertSame(action, host.registry[actionId])
        }
        fun drag(end: Boolean) {
            val bounds = main { rect(scroll) }
            val x = bounds.left + bounds.width() * 0.2f
            val from = bounds.top + bounds.height() * (if (end) 0.8f else 0.2f)
            val to = bounds.top + bounds.height() * (if (end) 0.2f else 0.8f)
            val down = SystemClock.uptimeMillis(); event(down, MotionEvent.ACTION_DOWN, x, from)
            for (step in 1..20) { SystemClock.sleep(35); event(down, MotionEvent.ACTION_MOVE, x, from + (to - from) * step / 20) }
            SystemClock.sleep(150); event(down, MotionEvent.ACTION_UP, x, to); SystemClock.sleep(700)
        }
        repeat(3) { drag(true) }
        await("Body end reachable by genuine scrolling") { node("Body taps: 0") != null }
        val body = main { host.registry.values.filterIsInstance<Button>().first { it.text.toString() == "Body taps: 0" } }
        main { assertTrue("Actual overlap", rect(body).contains(rect(action).centerX(), rect(action).centerY())) }
        tap("Action: 0")
        await("Own callback only") { node("Action: 1") != null && node("Body taps: 0") != null }
        val bodyRect = main { rect(body) }; touch(bodyRect.left + 24f, bodyRect.exactCenterY())
        await("Body callback outside float") { node("Body taps: 1") != null }
        repeat(3) { drag(false) }
        tap("Top: off"); tap("Bottom: off"); inspect(editor, "root-bars", true)
        tap("Height: 56"); inspect(editor, "root-tall", true, true); retained()
        tap("Focus visible")
        await("Full software IME") { main { editor.hasFocus() && editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 400 } }
        shell("input text floating")
        await("Native editor text and selection") { main { editor.text.toString() == "floating" && editor.selectionStart == 8 && editor.selectionEnd == 8 } }
        val shot = requireNotNull(automation.takeScreenshot())
        java.io.File(activity.getExternalFilesDir(null), "phase15c-keyboard.png").outputStream().use { shot.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }; shot.recycle()
        inspect(editor, "root-keyboard", true, true); retained()
        tap("Change theme"); retained()
        main { assertTrue(editor.hasFocus()); assertEquals("floating", editor.text.toString()); assertEquals(8, editor.selectionStart) }
        shell("input keyevent BACK")
        await("Keyboard hidden") { main { editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0 } }
        inspect(editor, "root-hidden", true, true); retained()
        tap("Floating: on")
        await("Action removal reaches native host") { main { !host.registry.containsKey(actionId) } }
        retained(false)
        main { assertFalse(host.registry.containsKey(actionId)); assertEquals("floating", editor.text.toString()); assertEquals(8, editor.selectionStart) }
        tap("Floating: off")
        tap("Resize: on"); tap("Hide keyboard"); tap("Focus visible")
        await("Non-resizing IME") { main { editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 400 } }
        inspect(editor, "root-no-resize", true, true, false)
        shell("input keyevent BACK")
        await("Hidden before sheet") { main { editor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0 } }
        tap("Open sheet")
        await("Native sheet Dart content") { node("Scaffold sheet demo") != null }
        val sheetEditor = editorIn("Scaffold sheet demo")
        val sheetAction = inspect(sheetEditor, "sheet-body-only", false)
        tap("Top: off"); tap("Bottom: off"); inspect(sheetEditor, "sheet-bars", true)
        tap("Focus visible")
        await("Sheet IME") { main { sheetEditor.hasFocus() && sheetEditor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 400 } }
        shell("input text sheet")
        await("Sheet editing") { main { sheetEditor.text.toString() == "sheet" && sheetEditor.selectionStart == 5 } }
        assertSame(sheetAction, inspect(sheetEditor, "sheet-keyboard", true))
        shell("input keyevent BACK")
        await("Sheet keyboard hide") { main { sheetEditor.rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0 } }
        assertSame(sheetAction, inspect(sheetEditor, "sheet-hidden", true))
        tap("Dismiss sheet")
        await("Return to parent") { node("Natively Scaffold demo") != null }
        retained(false)
        main { assertEquals("floating", editor.text.toString()); assertEquals(8, editor.selectionStart) }
    }

    /** Genuine input drives the installed public Dart demo; inspection is test-only. */
    @Test
    fun scaffoldPublicDemoMountedInspection() {
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext,
            MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        val automation = instrumentation.uiAutomation
        val dragging = NativelyScrollView::class.java.getDeclaredField("isBeingDragged")
            .apply { isAccessible = true }
        val fling = NativelyScrollView::class.java.getDeclaredField("scroller")
            .apply { isAccessible = true }
        lateinit var editor: android.widget.EditText
        lateinit var scroll: NativelyScrollView
        var editorId = 0L
        var scrollId = 0L
        var sawDrag = false

        fun <T> main(read: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST")
            return result as T
        }

        fun await(message: String, failures: MutableList<String>? = null, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(50)
            val satisfied = condition()
            if (!satisfied && failures != null) failures.add(message)
            else assertTrue(message, satisfied)
        }

        fun shell(command: String) {
            automation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes() }
            }
        }

        fun rect(view: View): android.graphics.Rect {
            val at = IntArray(2)
            view.getLocationOnScreen(at)
            return android.graphics.Rect(at[0], at[1], at[0] + view.width, at[1] + view.height)
        }

        fun visibleRect(view: View): android.graphics.Rect {
            val visible = android.graphics.Rect()
            assertTrue("Native view has a visible region", view.getGlobalVisibleRect(visible))
            val rootAt = IntArray(2)
            view.rootView.getLocationOnScreen(rootAt)
            visible.offset(rootAt[0], rootAt[1])
            assertTrue("Visible region intersects its window",
                visible.intersect(activity.windowManager.currentWindowMetrics.bounds))
            return visible
        }

        fun captureKeyboard(name: String) {
            val screenshot = requireNotNull(automation.takeScreenshot())
            val file = java.io.File(activity.getExternalFilesDir(null), "$name.png")
            file.outputStream().use { screenshot.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            screenshot.recycle()
            android.util.Log.i("SCAFFOLD_NATIVE", "Keyboard screenshot: ${file.absolutePath}")
        }

        fun node(title: String): android.view.accessibility.AccessibilityNodeInfo? {
            fun find(current: android.view.accessibility.AccessibilityNodeInfo):
                android.view.accessibility.AccessibilityNodeInfo? {
                if (current.text?.toString() == title && current.isVisibleToUser) return current
                for (i in current.childCount - 1 downTo 0) {
                    val child = current.getChild(i) ?: continue
                    val found = find(child)
                    if (found != null) return found
                }
                return null
            }
            return automation.rootInActiveWindow?.let { find(it) }
        }

        fun event(down: Long, action: Int, x: Float, y: Float) {
            val input = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            input.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            try { assertTrue(automation.injectInputEvent(input, true)) } finally { input.recycle() }
        }

        fun tap(title: String) {
            await("Visible public control: $title") { node(title) != null }
            val bounds = android.graphics.Rect()
            node(title)!!.getBoundsInScreen(bounds)
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, bounds.exactCenterX(), bounds.exactCenterY())
            SystemClock.sleep(80)
            event(down, MotionEvent.ACTION_UP, bounds.exactCenterX(), bounds.exactCenterY())
            SystemClock.sleep(200)
        }

        fun settled() {
            await("Native drag and deceleration settle") {
                main { !dragging.getBoolean(scroll) &&
                    (fling.get(scroll) as android.widget.OverScroller).isFinished && scroll.activeAnimator == null }
            }
            SystemClock.sleep(200)
        }

        fun drag(towardEnd: Boolean) {
            val bounds = main { rect(scroll) }
            val keyboardTop = main { rect(host.rootView!!).bottom -
                (host.sampleEnvironment().viewInsetsBottom * scroll.density).toInt() }
            val visibleBottom = minOf(bounds.bottom, keyboardTop)
            val top = bounds.top + (visibleBottom - bounds.top) * 0.2f
            val bottom = bounds.top + (visibleBottom - bounds.top) * 0.8f
            val from = if (towardEnd) bottom else top
            val to = if (towardEnd) top else bottom
            val down = SystemClock.uptimeMillis()
            event(down, MotionEvent.ACTION_DOWN, bounds.exactCenterX(), from)
            for (step in 1..20) {
                SystemClock.sleep(35)
                event(down, MotionEvent.ACTION_MOVE, bounds.exactCenterX(), from + (to - from) * step / 20)
                sawDrag = sawDrag || main { dragging.getBoolean(scroll) }
            }
            SystemClock.sleep(200)
            event(down, MotionEvent.ACTION_UP, bounds.exactCenterX(), to)
            settled()
        }

        fun sample(name: String): Boolean = main {
            val root = rect(host.rootView!!)
            val field = rect(editor)
            val keyboardTop = root.bottom - (host.sampleEnvironment().viewInsetsBottom * scroll.density).toInt()
            val json = org.json.JSONObject().apply {
                put("checkpoint", name)
                put("offset", scroll.currentLogicalOffset())
                put("baseContent", scroll.contentHeight)
                put("extra", scroll.keyboardExtraEndRange)
                put("preparedMax", scroll.preparedScrollMax)
                put("viewport", rect(scroll).toShortString())
                put("field", field.toShortString())
                put("keyboardTop", keyboardTop)
                put("rootInset", host.sampleEnvironment().viewInsetsBottom)
                put("focus", editor.hasFocus())
                put("text", editor.text.toString())
                put("selectionStart", editor.selectionStart)
                put("selectionEnd", editor.selectionEnd)
                put("editorRetained", host.registry[editorId] === editor)
                put("scrollRetained", host.registry[scrollId] === scroll)
            }
            android.util.Log.i("SCAFFOLD_NATIVE", json.toString())
            assertSame(editor, host.registry[editorId])
            assertSame(scroll, host.registry[scrollId])
            field.bottom <= keyboardTop + 2 && field.top >= rect(scroll).top
        }

        fun within(view: View, ancestor: View): Boolean {
            var current: View? = view
            while (current != null) {
                if (current === ancestor) return true
                current = current.parent as? View
            }
            return false
        }

        fun route(): View = androidx.fragment.app.FragmentManager
            .findFragment<androidx.fragment.app.Fragment>(editor).requireView()

        fun label(title: String): TextView = host.registry.values.filterIsInstance<TextView>()
            .first { it.text.toString() == title && within(it, route()) }

        fun geometry(name: String, resize: Boolean, topHeight: Int,
                     failures: MutableList<String>? = null): android.graphics.Rect = main {
            val raw = rect(route())
            val area = visibleRect(route())
            val local = android.graphics.Rect(area).apply { offset(-raw.left, -raw.top) }
            val window = activity.windowManager.currentWindowMetrics.bounds
            val insets = route().rootWindowInsets!!
            val bars = insets.getInsets(android.view.WindowInsets.Type.systemBars() or
                android.view.WindowInsets.Type.displayCutout())
            val ime = insets.getInsets(android.view.WindowInsets.Type.ime()).bottom
            val keyboardTop = window.bottom - ime
            val overlap = if (ime > 0) maxOf(0,
                minOf(area.bottom, window.bottom) - maxOf(area.top, keyboardTop)) else 0
            val safeTop = maxOf(0,
                minOf(area.bottom, window.top + bars.top) - maxOf(area.top, window.top))
            val expectedBottom = area.bottom
            val viewport = rect(scroll)
            val top = rect(label("Generic top slot"))
            val bottom = rect(label("Generic bottom slot"))
            android.util.Log.i("SCAFFOLD_NATIVE", org.json.JSONObject().apply {
                put("checkpoint", name)
                put("route", area.toShortString())
                put("rawRoute", raw.toShortString())
                put("contentRoot", rect((route() as android.view.ViewGroup).getChildAt(0)).toShortString())
                put("window", window.toShortString())
                put("ime", ime)
                put("localOverlap", overlap)
                put("sampledOverlap", host.sampleEnvironment(route(), local).viewInsetsBottom)
                put("viewport", viewport.toShortString())
                put("top", top.toShortString())
                put("bottom", bottom.toShortString())
                put("offset", scroll.currentLogicalOffset())
                put("extra", scroll.keyboardExtraEndRange)
            }.toString())
            assertEquals("$name local obstruction", overlap / scroll.density.toDouble(),
                host.sampleEnvironment(route(), local).viewInsetsBottom, 1.0)
            assertEquals("$name content root fits effective viewport", area,
                rect((route() as android.view.ViewGroup).getChildAt(0)))
            assertEquals("$name top content", area.top + safeTop, top.top)
            assertEquals("$name top height", (topHeight * scroll.density).toInt(), top.height())
            assertEquals("$name body top", top.bottom, viewport.top)
            if (failures != null && expectedBottom != bottom.bottom) {
                failures.add("$name bottom content expected:$expectedBottom actual:${bottom.bottom}")
            } else assertEquals("$name bottom content", expectedBottom, bottom.bottom)
            val bottomView = label("Generic bottom slot")
            val intrinsic = TextView(bottomView.context).apply {
                text = bottomView.text; typeface = bottomView.typeface
                setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, bottomView.textSize)
                includeFontPadding = false
            }
            intrinsic.measure(View.MeasureSpec.makeMeasureSpec(bottom.width(), View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            assertEquals("$name bottom text height", intrinsic.measuredHeight, bottom.height())
            assertEquals("$name body bottom", area.bottom - maxOf(if (resize) overlap else 0, bottom.height()), viewport.bottom)
            area
        }

        try {
            await("Actual public Scaffold target mounted") {
                main { host.registry.values.filterIsInstance<TextView>()
                    .any { it.text.toString() == "Natively Scaffold demo" } }
            }
            tap("Increment")
            tap("Without Scaffold")
            await("Standalone public screen retains count") { node("Count: 1 / light") != null }
            tap("Body-only Scaffold")
            await("Optional Scaffold retains count") { node("Count: 1 / light") != null }
            main {
                editor = host.registry.values.filterIsInstance<android.widget.EditText>()
                    .first { it.hint.toString() == "Final editor" }
                var parent = editor.parent
                while (parent != null && parent !is NativelyScrollView) parent = parent.parent
                scroll = parent as NativelyScrollView
                editorId = host.registry.entries.first { it.value === editor }.key
                scrollId = host.registry.entries.first { it.value === scroll }.key
            }
            tap("Top: off")
            tap("Bottom: off")
            geometry("slots-56", true, 56)
            tap("Height: 56")
            geometry("slots-80", true, 80)
            tap("SafeArea: off")
            tap("Resize: on")
            tap("Focus final") // Exactly once: subsequent movement is real native input.
            SystemClock.sleep(500)
            // Gboard can initially expose its floating hardware-keyboard toolbar.
            // Select its observed public action to show the actual docked IME.
            if (node("Show on-screen keyboard") != null) tap("Show on-screen keyboard")
            await("Actual IME visible") { main { host.sampleEnvironment().viewInsetsBottom > 0 } }
            settled()
            captureKeyboard("scaffold-root-keyboard")
            shell("input text manual")
            assertTrue("Initial final editor reveal", sample("initial"))
            geometry("resize-false", false, 80)
            repeat(2) { drag(false) }
            sample("away")
            val away = main { scroll.currentLogicalOffset() }
            SystemClock.sleep(750)
            assertEquals("User remains away without automatic refocus", away,
                main { scroll.currentLogicalOffset() }, 1.0)
            repeat(4) { drag(true) }
            val returned = sample("returned")
            main {
                assertEquals("manual", editor.text.toString())
                assertTrue(editor.hasFocus())
                assertEquals(6, editor.selectionStart)
                assertEquals(6, editor.selectionEnd)
            }
            shell("input keyevent 66")
            await("IME hidden and temporary range removed") {
                main { host.sampleEnvironment().viewInsetsBottom == 0.0 && scroll.keyboardExtraEndRange == 0.0 }
            }
            sample("hidden")
            assertTrue("Genuine native drag observed", sawDrag)
            assertTrue("Final editor reachable after release/deceleration", returned)
            repeat(2) { drag(false) }
            geometry("keyboard-hidden", false, 80)
            tap("Resize: off")
            tap("Focus visible")
            await("Resize=true IME visible") { main { host.sampleEnvironment().viewInsetsBottom > 0 } }
            settled()
            SystemClock.sleep(400)
            geometry("resize-true-visible", true, 80)
            val visible = main { label("Natively Scaffold demo"); host.registry.values
                .filterIsInstance<android.widget.EditText>()
                .first { it.hint.toString() == "Visible editor" && within(it, route()) } }
            val visibleId = main { host.registry.entries.first { it.value === visible }.key }
            val visibleOffset = main { scroll.currentLogicalOffset() }
            shell("input text retained")
            tap("Change theme")
            await("Dark theme inherited by retained parent") { node("Count: 1 / dark") != null }
            main {
                assertSame(visible, host.registry[visibleId])
                assertSame(editor, host.registry[editorId])
                assertSame(scroll, host.registry[scrollId])
                assertEquals("retained", visible.text.toString())
                assertTrue(visible.hasFocus())
                assertEquals(8, visible.selectionStart)
                assertEquals(8, visible.selectionEnd)
                assertEquals("Already-visible editor does not move", visibleOffset,
                    scroll.currentLogicalOffset(), 1.0)
            }
            geometry("theme-retained", true, 80)
            tap("Focus final")
            settled()
            assertTrue("Resize=true final editor visible", sample("resize-true-final"))
            main { assertEquals("No duplicate range with resized viewport", 0.0, scroll.keyboardExtraEndRange, 0.001) }
            shell("input keyevent 66")
            await("Resized keyboard hidden") { main { host.sampleEnvironment().viewInsetsBottom == 0.0 } }
            repeat(3) { drag(false) }
            val parentEditor = editor
            val parentScroll = scroll
            val parentEditorId = editorId
            val parentScrollId = scrollId
            val parentArea = main { rect(route()) }
            tap("Open sheet")
            await("Actual public sheet mounted") { node("Scaffold sheet demo") != null }
            SystemClock.sleep(600)
            main {
                editor = host.registry.values.filterIsInstance<android.widget.EditText>()
                    .first { it.hint.toString() == "Final editor" && it !== parentEditor && it.isShown }
                var parent = editor.parent
                while (parent != null && parent !is NativelyScrollView) parent = parent.parent
                scroll = parent as NativelyScrollView
                editorId = host.registry.entries.first { it.value === editor }.key
                scrollId = host.registry.entries.first { it.value === scroll }.key
                android.util.Log.i("SCAFFOLD_NATIVE", "Sheet measured=${rect(route())} parent=$parentArea fragment=${androidx.fragment.app.FragmentManager.findFragment<androidx.fragment.app.Fragment>(editor)::class.java.simpleName}")
            }
            tap("Top: off")
            tap("Bottom: off")
            geometry("sheet-hidden", true, 56)

            val sheetFailures = mutableListOf<String>()
            val sheetVisible = main { host.registry.values.filterIsInstance<android.widget.EditText>()
                .first { it.hint.toString() == "Visible editor" && within(it, route()) } }
            val sheetVisibleId = main { host.registry.entries.first { it.value === sheetVisible }.key }
            val sheetTop = main { label("Generic top slot") }
            val sheetBottom = main { label("Generic bottom slot") }

            tap("Focus visible")
            await("Sheet IME visible") { main {
                route().rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom > 0
            } }
            SystemClock.sleep(500)
            settled()
            captureKeyboard("scaffold-sheet-keyboard")
            val sheetKeyboardArea = geometry("sheet-keyboard", true, 56)
            main {
                assertTrue("Sheet bottom slot fits the measured window",
                    rect(label("Generic bottom slot")).bottom <= activity.windowManager.currentWindowMetrics.bounds.bottom)
                val window = activity.windowManager.currentWindowMetrics.bounds
                val keyboardTop = window.bottom - route().rootWindowInsets!!
                    .getInsets(android.view.WindowInsets.Type.ime()).bottom
                val visibleArea = visibleRect(route())
                assertTrue("Visible sheet keyboard region is smaller than parent",
                    minOf(visibleArea.bottom, keyboardTop) - visibleArea.top < parentArea.height())

                // A translated Material container may extend below its window.
                // Check content against its effective viewport and independently
                // require keyboard placement. Defer this verdict so hide/return evidence
                // is collected even when placement fails.
                if (rect(sheetBottom).bottom > minOf(visibleArea.bottom, keyboardTop)) {
                    sheetFailures.add("Sheet bottom slot is obscured: ${rect(sheetBottom)}; keyboardTop=$keyboardTop")
                }
                val field = rect(sheetVisible)
                val visibleField = visibleRect(sheetVisible)
                assertEquals("Focused sheet editor is not clipped", field, visibleField)
                assertTrue("Focused sheet editor above keyboard", field.bottom <= keyboardTop)
                assertSame(sheetVisible, host.registry[sheetVisibleId])
                assertSame(editor, host.registry[editorId])
                assertSame(scroll, host.registry[scrollId])
                assertSame(sheetTop, label("Generic top slot"))
                assertSame(sheetBottom, label("Generic bottom slot"))
                val sheet = route().parent as android.widget.FrameLayout
                android.util.Log.i("SCAFFOLD_NATIVE", org.json.JSONObject().apply {
                    put("checkpoint", "sheet-visible-region")
                    put("rawRoute", rect(route()).toShortString())
                    put("contentViewport", sheetKeyboardArea.toShortString())
                    put("visibleRoute", visibleArea.toShortString())
                    put("dialogRoot", rect(route().rootView).toShortString())
                    put("keyboardTop", keyboardTop)
                    put("field", field.toShortString())
                    put("visibleField", visibleField.toShortString())
                    put("materialState", com.google.android.material.bottomsheet.BottomSheetBehavior.from(sheet).state)
                    put("bottomAboveKeyboard", rect(sheetBottom).bottom <= keyboardTop)
                    put("editorRetained", host.registry[sheetVisibleId] === sheetVisible)
                    put("scrollRetained", host.registry[scrollId] === scroll)
                }.toString())
            }
            shell("input text sheet")
            main {
                assertEquals("sheet", sheetVisible.text.toString())
                assertTrue(sheetVisible.hasFocus())
                assertEquals(5, sheetVisible.selectionStart)
                assertEquals(5, sheetVisible.selectionEnd)
                assertSame(parentEditor, host.registry[parentEditorId])
                assertSame(parentScroll, host.registry[parentScrollId])
                android.util.Log.i("SCAFFOLD_NATIVE", "Sheet editing retained: text=sheet selection=5/5 focus=true")
            }
            // Native Back dismisses the IME without submitting the editor.
            // Enter/Done legitimately completes editing and unfocuses it.
            shell("input keyevent 4")
            await("Sheet IME hidden") { main {
                route().rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.ime()).bottom == 0
            } }
            // Observe the existing layout-completion contract, not just an
            // early IME-hidden bit or a fixed animation delay. A failure remains
            // in the final verdict while dismissal/parent checks still run.
            await("Sheet keyboard-hidden layout completes", sheetFailures) { main {
                val area = visibleRect(route())
                val window = activity.windowManager.currentWindowMetrics.bounds
                val bars = route().rootWindowInsets!!.getInsets(android.view.WindowInsets.Type.systemBars() or
                    android.view.WindowInsets.Type.displayCutout())
                val safeBottom = maxOf(0,
                    minOf(area.bottom, window.bottom) - maxOf(area.top, window.bottom - bars.bottom))
                rect(sheetBottom).bottom == area.bottom - safeBottom
            } }
            geometry("sheet-hidden-again", true, 56, sheetFailures)
            main {
                assertEquals("Sheet temporary range cleared", 0.0, scroll.keyboardExtraEndRange, 0.001)
                assertSame(sheetVisible, host.registry[sheetVisibleId])
                assertSame(editor, host.registry[editorId])
                assertSame(scroll, host.registry[scrollId])
                assertSame(sheetTop, label("Generic top slot"))
                assertSame(sheetBottom, label("Generic bottom slot"))
                assertEquals("sheet", sheetVisible.text.toString())
                assertTrue("Sheet retains focus after keyboard hide", sheetVisible.hasFocus())
                assertEquals(5, sheetVisible.selectionStart)
                assertEquals(5, sheetVisible.selectionEnd)
                android.util.Log.i("SCAFFOLD_NATIVE", "Sheet hide: exact views retained, text/selection retained, extra=0")
            }
            tap("Dismiss sheet")
            await("Retained dark parent returns") { node("Natively Scaffold demo") != null &&
                node("Count: 1 / dark") != null }
            main {
                assertSame(parentEditor, host.registry[parentEditorId])
                assertSame(parentScroll, host.registry[parentScrollId])
                assertSame(visible, host.registry[visibleId])
                assertEquals("manual", parentEditor.text.toString())
                assertEquals("retained", visible.text.toString())
                assertEquals(8, visible.selectionStart)
                assertEquals(8, visible.selectionEnd)
            }
            tap("Increment")
            await("Returned parent remains interactive") { node("Count: 2 / dark") != null }
            android.util.Log.i("SCAFFOLD_NATIVE", "Parent returned: exact views/text/selection retained; increment=2/dark")
            assertTrue(sheetFailures.joinToString("\n"), sheetFailures.isEmpty())
        } finally {
            shell("input keyevent 66")
            main { activity.finish() }
        }
    }

    @Test
    fun themeFoundationMountedControlsAndSystemCallbacks() {
        fun shell(command: String): String {
            return instrumentation.uiAutomation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes().toString(Charsets.UTF_8).trim() }
            }
        }

        fun restoreSetting(namespace: String, key: String, value: String) {
            shell(if (value == "null") "settings delete $namespace $key" else "settings put $namespace $key $value")
        }

        val context = instrumentation.targetContext
        val oldNight = shell("cmd uimode night").substringAfter("Night mode: ").trim()
        val oldMotion = shell("settings get global animator_duration_scale")
        // Hidden Settings keys are restricted to system/shell callers on API 31+.
        val oldContrast = shell("settings get secure contrast_level")
        var activity: Activity? = null
        var createdHost: NativelyAndroidHost? = null
        lateinit var host: NativelyAndroidHost
        lateinit var label: TextView
        lateinit var container: View
        val events = java.util.concurrent.ConcurrentLinkedQueue<NativelyEnvironmentSnapshot>()
        val sharedEvents = java.util.concurrent.ConcurrentLinkedQueue<NativelyEnvironmentSnapshot>()
        var original: ((Long, String, ByteArray?) -> Unit)? = null
        var sharedDispatcherReplaced = false

        fun assertRetainedControls() {
            assertSame(label, host.registry[15001L])
            assertEquals("retained-state", label.tag)
            assertTrue(label.isSelected)
            assertSame(container, host.registry[15000L])
            assertTrue(container.isActivated)
        }

        fun backgroundPixel(view: View): Int {
            val bitmap = android.graphics.Bitmap.createBitmap(1, 1, android.graphics.Bitmap.Config.ARGB_8888)
            val drawable = view.background
            if (drawable != null) {
                val bounds = android.graphics.Rect(drawable.bounds)
                try {
                    drawable.setBounds(0, 0, 1, 1)
                    drawable.draw(android.graphics.Canvas(bitmap))
                } finally {
                    drawable.bounds = bounds
                }
            }
            return bitmap.getPixel(0, 0)
        }

        fun awaitCondition(message: String, condition: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 15_000
            while (!condition() && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(25)
            assertTrue(message, condition())
        }
        try {
            shell("cmd uimode night no")
            shell("settings put global animator_duration_scale 1")
            shell("settings put secure contrast_level 0")
            val mountedActivity = instrumentation.startActivitySync(Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            activity = mountedActivity

            awaitCondition("Application root is measured") {
                var ready = false
                instrumentation.runOnMainSync { ready = NativelyAndroidHost.shared.rootView?.isLaidOut == true }
                ready
            }
            instrumentation.runOnMainSync {
                val shared = NativelyAndroidHost.shared
                val initial = shared.sampleEnvironment()
                assertEquals(1, initial.platformBrightness)
                assertEquals(7, initial.appearanceAvailability)
                assertFalse(initial.highContrast)
                assertFalse(initial.disableAnimations)
                original = shared.eventDispatcher
                shared.eventDispatcher = { id, name, bytes ->
                    if (name == "__natively_environment__") sharedEvents.add(shared.sampleEnvironment())
                    original?.invoke(id, name, bytes)
                }
                sharedDispatcherReplaced = true
                host = NativelyAndroidHost(contextProvider = { mountedActivity }, mainThreadChecker = { true })
                createdHost = host
                host.density = mountedActivity.resources.displayMetrics.density
                val root = NativelyViewGroup(mountedActivity)
                mountedActivity.addContentView(root, android.view.ViewGroup.LayoutParams(400, 240))
                root.layout(0, 0, 400, 240)
                host.rootView = root
                host.eventDispatcher = { _, name, bytes ->
                    if (name == "__natively_environment__") {
                        assertEquals(192, bytes?.size)
                        events.add(host.sampleEnvironment())
                    }
                }
                val commands = listOf(
                    NativelyCommand.CreateNode(15000L, "UIView"),
                    NativelyCommand.CreateNode(15001L, "UILabel"),
                    NativelyCommand.InsertChild(15000L, 15001L, 0),
                    NativelyCommand.SetFrame(15000L, 0.0, 0.0, 200.0, 100.0),
                    NativelyCommand.SetFrame(15001L, 10.0, 10.0, 180.0, 60.0),
                    NativelyCommand.SetProperty(15001L, "text", NativelyValue.StringValue("Theme foundation")),
                    NativelyCommand.SetProperty(15001L, "fontSize", NativelyValue.DoubleValue(16.0)),
                    NativelyCommand.SetProperty(15001L, "textColor", NativelyValue.ColorValue(0xFF123456L)),
                    NativelyCommand.SetProperty(15000L, "backgroundColor", NativelyValue.ColorValue(0xFFABCDEFL)),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
                assertEquals(NativelyWireError.OK, host.mountContentRoot(15000L))
                label = host.registry[15001L] as TextView
                container = host.registry[15000L]!!
                label.tag = "retained-state"
                label.isSelected = true
                container.isActivated = true
                val before = android.graphics.Rect(label.left, label.top, label.right, label.bottom)
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                    NativelyCommand.SetProperty(15001L, "textColor", NativelyValue.ColorValue(0xFF654321L)),
                    NativelyCommand.SetProperty(15000L, "backgroundColor", NativelyValue.NullValue),
                ))))
                assertRetainedControls()
                assertEquals(before, android.graphics.Rect(label.left, label.top, label.right, label.bottom))
                assertEquals(backgroundPixel(View(mountedActivity)), backgroundPixel(container))
            }
            for (night in listOf("yes", "no")) {
                val expectedBrightness = if (night == "yes") 0 else 1
                sharedEvents.clear()
                shell("cmd uimode night $night")
                awaitCondition("Live Activity configuration reaches existing environment callback: $night") {
                    sharedEvents.any { it.platformBrightness == expectedBrightness }
                }
                instrumentation.runOnMainSync {
                    assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                        NativelyCommand.SetProperty(15001L, "textColor", NativelyValue.NullValue),
                    ))))
                    val freshContext = android.view.ContextThemeWrapper(
                        mountedActivity.createConfigurationContext(mountedActivity.resources.configuration),
                        com.natively.counter.R.style.NormalTheme)
                    val expected = TextView(freshContext).textColors
                    assertEquals(expected.defaultColor, label.textColors.defaultColor)
                    for (states in listOf(intArrayOf(android.R.attr.state_enabled), intArrayOf(-android.R.attr.state_enabled))) {
                        assertEquals(expected.getColorForState(states, expected.defaultColor),
                            label.textColors.getColorForState(states, label.textColors.defaultColor))
                    }
                    assertRetainedControls()
                }
            }
            shell("settings put global animator_duration_scale 0")
            awaitCondition("Native animator callback disables motion") { events.any { it.disableAnimations } }
            shell("settings put secure contrast_level 1")
            awaitCondition("API 34+ contrast listener reports preference") { events.any { it.highContrast } }
            instrumentation.runOnMainSync {
                val density = host.density
                for (scale in listOf(1.0, 1.25)) {
                    assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(listOf(
                        NativelyCommand.SetProperty(15001L, "fontSize", NativelyValue.DoubleValue(24.0 * scale)),
                        NativelyCommand.SetProperty(15001L, "fontFamily", NativelyValue.StringValue("serif")),
                    ))))
                    val oracle = TextView(mountedActivity).apply {
                        text = label.text
                        setPadding(0, 0, 0, 0)
                        includeFontPadding = false
                        setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, (24 * scale * density).toFloat())
                        typeface = Typeface.create(Typeface.create("serif", Typeface.NORMAL), 400, false)
                        breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                        hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    }
                    assertEquals(oracle.textSize, label.textSize, 0.01f)
                    assertEquals(oracle.typeface, label.typeface)
                    assertEquals(oracle.paint.measureText(label.text.toString()),
                        label.paint.measureText(label.text.toString()), 0.01f)
                    val widthSpec = View.MeasureSpec.makeMeasureSpec(ceil(120 * density).toInt(), View.MeasureSpec.EXACTLY)
                    val heightSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                    oracle.measure(widthSpec, heightSpec)
                    label.measure(widthSpec, heightSpec)
                    assertEquals(oracle.measuredHeight, label.measuredHeight)
                    val text = label.text.toString().toByteArray()
                    val family = "serif".toByteArray()
                    val request = ByteBuffer.allocate(16 + 43 + text.size + family.size).order(ByteOrder.LITTLE_ENDIAN)
                    request.putInt(0x4D54414E).putInt(1).putInt(1).putInt(43 + text.size + family.size)
                    request.putShort(text.size.toShort()).put(text).putDouble(24.0).putShort(400.toShort()).put(0.toByte())
                    request.putShort(family.size.toShort()).put(family).putDouble(120.0).putDouble(-1.0).putInt(-1).putDouble(scale).flip()
                    val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, mountedActivity, density))
                    assertEquals(ceil(oracle.measuredHeight / density.toDouble()), response.getDouble(24), 1.0)
                    assertRetainedControls()
                }
                host.reset()
                assertTrue(host.registry.isEmpty())
                host.sampleEnvironment()
                host.eventDispatcher = { _, name, _ -> if (name == "__natively_environment__") events.add(host.sampleEnvironment()) }
                host.updateEnvironment()
                assertTrue(events.last().highContrast)
                host.rootView = null
            }
        } finally {
            try {
                instrumentation.runOnMainSync {
                    if (sharedDispatcherReplaced) NativelyAndroidHost.shared.eventDispatcher = original
                    createdHost?.let { it.reset(); it.rootView = null }
                    activity?.finish()
                }
            } finally {
                restoreSetting("global", "animator_duration_scale", oldMotion)
                restoreSetting("secure", "contrast_level", oldContrast)
                shell("cmd uimode night $oldNight")
            }
        }
    }

    @Test
    fun measurementMatchesTextViewWrapping() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val density = context.resources.displayMetrics.density
            for (text in listOf("Words wrap across several lines of native text", "Wide WWW and narrow iii — café 🚀")) {
                for (width in listOf(55.0, 120.0)) {
                    val label = TextView(context).apply {
                        this.text = text
                        setPadding(0, 0, 0, 0)
                        includeFontPadding = false
                        setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 14f * density)
                        typeface = Typeface.create(Typeface.DEFAULT, 400, false)
                        breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                        hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    }
                    label.measure(View.MeasureSpec.makeMeasureSpec(ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    val content = text.toByteArray(Charsets.UTF_8)
                    val request = ByteBuffer.allocate(16 + 43 + content.size).order(ByteOrder.LITTLE_ENDIAN)
                    request.putInt(0x4D54414E).putInt(1).putInt(1).putInt(43 + content.size)
                    request.putShort(content.size.toShort()).put(content)
                    request.putDouble(14.0).putShort(400.toShort()).put(0.toByte()).putShort(0.toShort())
                    request.putDouble(width).putDouble(-1.0).putInt(-1).putDouble(1.0).flip()
                    val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, context, density))
                    assertEquals(0, response.getInt(40))
                    assertEquals("$text at width=$width", ceil(label.measuredHeight / density.toDouble()), response.getDouble(24), 1.0)
                    assertTrue(label.layout.lineCount > 1)
                }
            }
        }
    }

    @Test
    fun nativeTextFieldStylingRetainsRealEditText() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val density = context.resources.displayMetrics.density
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(context)
            try {
                val createCommands = listOf(
                    NativelyCommand.CreateNode(5200L, "UIView"),
                    NativelyCommand.CreateNode(5201L, "UITextField"),
                    NativelyCommand.InsertChild(5200L, 5201L, 0),
                    NativelyCommand.SetFrame(5200L, 0.0, 0.0, 320.0, 240.0),
                    NativelyCommand.SetFrame(5201L, 20.0, 30.0, 240.0, 60.0),
                    NativelyCommand.SetProperty(5201L, "text", NativelyValue.StringValue("editing")),
                    NativelyCommand.SetProperty(5201L, "selectionBase", NativelyValue.IntValue(2L)),
                    NativelyCommand.SetProperty(5201L, "selectionExtent", NativelyValue.IntValue(5L)),
                    NativelyCommand.SetProperty(5201L, "composingStart", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5201L, "composingEnd", NativelyValue.IntValue(6L)),
                    NativelyCommand.SetProperty(5201L, "placeholder", NativelyValue.StringValue("Styled hint")),
                    NativelyCommand.SetProperty(5201L, "placeholderColor", NativelyValue.ColorValue(0xFF506070L)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontSize", NativelyValue.DoubleValue(12.0)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontWeight", NativelyValue.IntValue(600L)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontStyle", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingLeft", NativelyValue.DoubleValue(11.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingTop", NativelyValue.DoubleValue(7.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingRight", NativelyValue.DoubleValue(13.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingBottom", NativelyValue.DoubleValue(9.0)),
                    NativelyCommand.SetProperty(5201L, "backgroundColor", NativelyValue.ColorValue(0xFFF0F1F2L)),
                    NativelyCommand.SetProperty(5201L, "borderWidth", NativelyValue.DoubleValue(2.0)),
                    NativelyCommand.SetProperty(5201L, "borderColor", NativelyValue.ColorValue(0xFF112233L)),
                    NativelyCommand.SetProperty(5201L, "borderRadius", NativelyValue.DoubleValue(8.0)),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(createCommands)))
                assertEquals(NativelyWireError.OK, host.mountContentRoot(5200L))

                val editor = host.registry[5201L] as NativelyEditText
                assertEquals("editing", editor.text.toString())
                assertEquals(2, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(1, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(6, BaseInputConnection.getComposingSpanEnd(editor.text))
                assertEquals(NativelyDensity.toDevicePixels(11.0, density), editor.paddingLeft)
                assertEquals(NativelyDensity.toDevicePixels(7.0, density), editor.paddingTop)
                assertEquals(NativelyDensity.toDevicePixels(13.0, density), editor.paddingRight)
                assertEquals(NativelyDensity.toDevicePixels(9.0, density), editor.paddingBottom)

                val hint = editor.hint as Spanned
                assertEquals("Styled hint", hint.toString())
                val colors = hint.getSpans(0, hint.length, ForegroundColorSpan::class.java)
                assertEquals(1, colors.size)
                assertEquals(Color.rgb(0x50, 0x60, 0x70), colors.single().foregroundColor)
                val sizes = hint.getSpans(0, hint.length, AbsoluteSizeSpan::class.java)
                assertEquals(1, sizes.size)
                assertEquals((12 * density).toInt(), sizes.single().size)

                val initialDecoration = requireNotNull(host.getDecorationState(5201L))
                assertEquals(0xFFF0F1F2L, initialDecoration.backgroundColor)
                assertEquals(2.0, initialDecoration.borderWidth)
                assertEquals(0xFF112233L, initialDecoration.borderColor)
                assertEquals(8.0, initialDecoration.borderRadius, 0.001)

                val updateCommands = listOf(
                    NativelyCommand.SetProperty(5201L, "borderColor", NativelyValue.ColorValue(0xFF445566L)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingLeft", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingTop", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingRight", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingBottom", NativelyValue.DoubleValue(0.0)),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(updateCommands)))
                assertSame(editor, host.registry[5201L])
                assertEquals("editing", editor.text.toString())
                assertEquals(2, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(1, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(6, BaseInputConnection.getComposingSpanEnd(editor.text))
                assertEquals(0, editor.paddingLeft)
                assertEquals(0, editor.paddingTop)
                assertEquals(0, editor.paddingRight)
                assertEquals(0, editor.paddingBottom)
                assertEquals(0xFF445566L, host.getDecorationState(5201L)?.borderColor)
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }

    @Test
    fun genericNativeHierarchyRetainsEditorStateDuringSiblingChanges() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(context)
            val events = mutableListOf<Pair<Long, String>>()
            host.eventDispatcher = { nodeId, eventType, _ ->
                events.add(nodeId to eventType)
            }
            try {
                val initial = listOf(
                    NativelyCommand.CreateNode(5400L, "UIView"),
                    NativelyCommand.CreateNode(5401L, "UILabel"),
                    NativelyCommand.CreateNode(5402L, "UILabel"),
                    NativelyCommand.CreateNode(5403L, "UITextField"),
                    NativelyCommand.CreateNode(5404L, "UIButton"),
                    NativelyCommand.CreateNode(5405L, "UILabel"),
                    NativelyCommand.SetFrame(5400L, 0.0, 0.0, 300.0, 48.0),
                    NativelyCommand.SetFrame(5401L, 0.0, 0.0, 48.0, 48.0),
                    NativelyCommand.SetFrame(5402L, 52.0, 0.0, 20.0, 48.0),
                    NativelyCommand.SetFrame(5403L, 72.0, 0.0, 154.0, 48.0),
                    NativelyCommand.SetFrame(5404L, 226.0, 0.0, 26.0, 48.0),
                    NativelyCommand.SetFrame(5405L, 252.0, 0.0, 48.0, 48.0),
                    NativelyCommand.SetProperty(5403L, "text", NativelyValue.StringValue("editing")),
                    NativelyCommand.SetProperty(5403L, "selectionBase", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5403L, "selectionExtent", NativelyValue.IntValue(5L)),
                    NativelyCommand.SetProperty(5403L, "composingStart", NativelyValue.IntValue(0L)),
                    NativelyCommand.SetProperty(5403L, "composingEnd", NativelyValue.IntValue(7L)),
                    NativelyCommand.RegisterEvent(5400L, "onTap"),
                    NativelyCommand.RegisterEvent(5404L, "onPressed"),
                    NativelyCommand.InsertChild(5400L, 5401L, 0),
                    NativelyCommand.InsertChild(5400L, 5402L, 1),
                    NativelyCommand.InsertChild(5400L, 5403L, 2),
                    NativelyCommand.InsertChild(5400L, 5404L, 3),
                    NativelyCommand.InsertChild(5400L, 5405L, 4),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
                assertEquals(NativelyWireError.OK, host.mountContentRoot(5400L))

                val container = host.registry[5400L] as NativelyViewGroup
                val editor = host.registry[5403L] as NativelyEditText
                val suffixButton = host.registry[5404L] as Button
                assertEquals(5, container.childCount)
                assertSame(editor, container.getChildAt(2))
                assertSame(suffixButton, container.getChildAt(3))
                assertEquals("editing", editor.text.toString())
                assertEquals(1, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))

                assertTrue(suffixButton.performClick())
                assertTrue(events.contains(5404L to "onPressed"))

                val replacePrefix = listOf(
                    NativelyCommand.RemoveChild(5400L, 5402L),
                    NativelyCommand.DeleteNode(5402L),
                    NativelyCommand.CreateNode(5406L, "UILabel"),
                    NativelyCommand.SetFrame(5406L, 52.0, 0.0, 20.0, 48.0),
                    NativelyCommand.InsertChild(5400L, 5406L, 1),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(replacePrefix)))
                assertSame(editor, host.registry[5403L])
                assertSame(suffixButton, host.registry[5404L])
                assertNull(host.registry[5402L])
                assertSame(host.registry[5406L], container.getChildAt(1))
                assertEquals("editing", editor.text.toString())
                assertEquals(1, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))

                val removePrefix = listOf(
                    NativelyCommand.RemoveChild(5400L, 5406L),
                    NativelyCommand.DeleteNode(5406L),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(removePrefix)))
                assertEquals(4, container.childCount)
                assertSame(editor, container.getChildAt(1))
                assertSame(suffixButton, container.getChildAt(2))
                assertSame(editor, host.registry[5403L])
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }

    @Test
    fun nextPreviousImeActionsTransferRealEditorFocusAndSelection() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity = instrumentation.startActivitySync(intent)
        try {
            instrumentation.runOnMainSync {
                val context = instrumentation.targetContext
                val host = NativelyAndroidHost(
                    contextProvider = { context },
                    mainThreadChecker = { true },
                )
                host.rootView = NativelyViewGroup(activity)
                // Focus is intentionally deferred until attachment by the host.
                activity.addContentView(host.rootView, android.view.ViewGroup.LayoutParams(960, 720))
                val events = mutableListOf<Pair<Long, String>>()
                host.eventDispatcher = { nodeId, eventType, _ ->
                    events.add(nodeId to eventType)
                }
                try {
                    val commands = listOf(
                        NativelyCommand.CreateNode(5300L, "UIView"),
                        NativelyCommand.CreateNode(5301L, "UITextField"),
                        NativelyCommand.CreateNode(5302L, "UITextField"),
                        NativelyCommand.InsertChild(5300L, 5301L, 0),
                        NativelyCommand.InsertChild(5300L, 5302L, 1),
                        NativelyCommand.SetFrame(5300L, 0.0, 0.0, 320.0, 240.0),
                        NativelyCommand.SetFrame(5301L, 20.0, 20.0, 240.0, 48.0),
                        NativelyCommand.SetFrame(5302L, 20.0, 88.0, 240.0, 48.0),
                        NativelyCommand.SetProperty(5301L, "text", NativelyValue.StringValue("first")),
                        NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                        NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        NativelyCommand.SetProperty(5301L, "textInputAction", NativelyValue.IntValue(6L)),
                        NativelyCommand.SetProperty(5302L, "text", NativelyValue.StringValue("second")),
                        NativelyCommand.SetProperty(5302L, "selectionBase", NativelyValue.IntValue(1L)),
                        NativelyCommand.SetProperty(5302L, "selectionExtent", NativelyValue.IntValue(4L)),
                        NativelyCommand.SetProperty(5302L, "textInputAction", NativelyValue.IntValue(7L)),
                        NativelyCommand.RegisterEvent(5301L, "submit"),
                        NativelyCommand.RegisterEvent(5302L, "submit"),
                    )
                    assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
                    assertEquals(NativelyWireError.OK, host.mountContentRoot(5300L))

                    val first = host.registry[5301L] as NativelyEditText
                    val second = host.registry[5302L] as NativelyEditText
                    assertEquals(EditorInfo.IME_ACTION_NEXT, first.imeOptions)
                    assertEquals(EditorInfo.IME_ACTION_PREVIOUS, second.imeOptions)

                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        ))),
                    )
                    assertTrue(first.hasFocus())
                    assertEquals(2, first.selectionStart)
                    events.clear()
                    first.onEditorAction(EditorInfo.IME_ACTION_NEXT)
                    assertTrue(events.contains(5301L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5302L, "selectionBase", NativelyValue.IntValue(1L)),
                            NativelyCommand.SetProperty(5302L, "selectionExtent", NativelyValue.IntValue(4L)),
                        ))),
                    )
                    assertSame(first, host.registry[5301L])
                    assertSame(second, host.registry[5302L])
                    assertFalse(first.hasFocus())
                    assertTrue(second.hasFocus())
                    assertEquals(2, first.selectionStart)
                    assertEquals(1, second.selectionStart)
                    assertEquals(4, second.selectionEnd)

                    events.clear()
                    second.onEditorAction(EditorInfo.IME_ACTION_PREVIOUS)
                    assertTrue(events.contains(5302L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        ))),
                    )
                    assertTrue(first.hasFocus())
                    assertFalse(second.hasFocus())
                    assertEquals(2, first.selectionStart)
                    assertEquals(1, second.selectionStart)
                    assertEquals(4, second.selectionEnd)

                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5302L, "textInputAction", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(true)),
                        ))),
                    )
                    assertEquals(EditorInfo.IME_ACTION_DONE, second.imeOptions)
                    assertTrue(second.hasFocus())
                    events.clear()
                    second.onEditorAction(EditorInfo.IME_ACTION_DONE)
                    assertTrue(events.contains(5302L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(false)),
                        ))),
                    )
                    assertFalse(first.hasFocus())
                    assertFalse(second.hasFocus())
                    assertSame(first, host.registry[5301L])
                    assertSame(second, host.registry[5302L])
                } finally {
                    host.reset()
                    host.rootView = null
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test
    fun activityRootCoversTheFullWindowEdgeToEdge() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            val deadline = SystemClock.uptimeMillis() + 30_000
            var rootReady = false
            do {
                instrumentation.runOnMainSync {
                    rootReady = NativelyAndroidHost.shared.rootView?.let { root ->
                        root.isLaidOut && root.width > 0 && root.height > 0
                    } == true
                }
                if (!rootReady) SystemClock.sleep(25)
            } while (!rootReady && SystemClock.uptimeMillis() < deadline)
            assertTrue("Timed out waiting for the Natively root to lay out", rootReady)

            instrumentation.runOnMainSync {
                val root = requireNotNull(NativelyAndroidHost.shared.rootView)
                val decor = activity.window.decorView
                val location = IntArray(2)
                root.getLocationOnScreen(location)

                // The native root must occupy the whole drawable window, including
                // the status/navigation-bar regions. SafeArea is responsible for
                // opting individual subtrees out using the reported insets.
                assertEquals(0, location[0])
                assertEquals(0, location[1])
                assertEquals(decor.width, root.width)
                assertEquals(decor.height, root.height)

                @Suppress("DEPRECATION")
                assertEquals(Color.TRANSPARENT, activity.window.statusBarColor)
                @Suppress("DEPRECATION")
                assertEquals(Color.TRANSPARENT, activity.window.navigationBarColor)

                // Do not assert the platform's contrast-enforcement flags here.
                // On current Android releases those deprecated values are not a
                // stable observable for edge-to-edge. The contract we actually
                // care about is already asserted above: the Natively root covers
                // the full decor bounds and both system bars are transparent.
                // Bar icons contrast with the theme background: dark icons on a
                // light background, light icons in night mode.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val light = activity.resources.configuration.uiMode and
                        android.content.res.Configuration.UI_MODE_NIGHT_MASK !=
                        android.content.res.Configuration.UI_MODE_NIGHT_YES
                    val appearance = activity.window.insetsController?.systemBarsAppearance ?: 0
                    assertEquals(light,
                        appearance and WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS != 0)
                    assertEquals(light,
                        appearance and WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS != 0)
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    @Test
    fun nativeButtonUpdatesDartStateAndRetainsViews() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            awaitLabel("Count: 0")
            lateinit var root: View
            lateinit var paragraph: NativelyParagraph
            lateinit var label: TextView
            lateinit var button: Button
            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared
                root = host.registry.getValue(0)
                paragraph = host.registry.getValue(1) as NativelyParagraph
                label = paragraph.textView
                button = host.registry.getValue(2) as Button
                assertEquals(3, host.registry.size)
                assertSame(host.rootView, root.parent)
                assertEquals("Increment", button.text.toString())
                // Independent geometry checks for the current canonical
                // Center -> Padding -> Column fixture.
                //
                // Text keeps its intrinsic native size. The SizedBox fixes the
                // button at 200x50 logical pixels. Column contributes 10 logical
                // pixels of spacing, Padding contributes 16 left/right and 55
                // top, and Center positions the resulting virtual subtree inside
                // the Dart-owned native root frame.
                val density = activity.resources.displayMetrics.density.toDouble()
                val topPaddingPx = 55.0 * density
                val spacingPx = 10.0 * density

                assertTrue(root.width > 0)
                assertTrue(root.height > 0)
                assertTrue(paragraph.width > 0)
                assertTrue(paragraph.height > 0)

                assertEquals(200.0 * density, button.width.toDouble(), 0.5)
                assertEquals(50.0 * density, button.height.toDouble(), 0.5)

                // Both Column children are cross-axis centred, and the whole
                // padded subtree is centred by the outer Center.
                assertEquals(
                    root.width / 2.0,
                    paragraph.left + paragraph.width / 2.0,
                    1.0
                )
                assertEquals(
                    root.width / 2.0,
                    button.left + button.width / 2.0,
                    1.0
                )

                // Column spacing is exact regardless of the platform's
                // intrinsic Text width/height.
                assertEquals(
                    spacingPx,
                    (button.top - paragraph.bottom).toDouble(),
                    1.0
                )

                // Vertical Center placement can be derived from the actual
                // native root size plus the intrinsic label height.
                val paddedSubtreeHeightPx =
                    topPaddingPx + paragraph.height + spacingPx + button.height
                val expectedLabelTop =
                    (root.height - paddedSubtreeHeightPx) / 2.0 + topPaddingPx
                assertEquals(expectedLabelTop, paragraph.top.toDouble(), 1.0)

                // Phase 6 keeps system font scaling out until Phase 9;
                // measurement and rendering must therefore both use density.
                assertEquals(14.0 * density, label.textSize.toDouble(), 0.5)
                assertFalse(label.isSingleLine)
            }

            for (count in 1..2) {
                instrumentation.runOnMainSync {
                    assertTrue(button.performClick())
                    // State may change synchronously; native commits must be deferred.
                    assertEquals("Count: ${count - 1}", label.text.toString())
                }
                awaitLabel("Count: $count")
                instrumentation.runOnMainSync {
                    val host = NativelyAndroidHost.shared
                    assertSame(root, host.registry[0])
                    assertSame(paragraph, host.registry[1])
                    assertSame(label, paragraph.textView)
                    assertSame(button, host.registry[2])
                    assertEquals(3, host.registry.size)
                    assertEquals("Increment", button.text.toString())
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    @Test
    fun testFlexNativeLayoutAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val platformRoot = NativelyViewGroup(context)
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true }
            )
            host.rootView = platformRoot
            host.density = 1.0f

            val initialBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 28.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 86.toByte(), 105.toByte(), 101.toByte(), 119.toByte(), 1.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 66.toByte(), 117.toByte(), 116.toByte(), 116.toByte(), 111.toByte(), 110.toByte(), 6.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 121.toByte(), 64.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 84.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 111.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 118.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 70.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 72.toByte(), 101.toByte(), 97.toByte(), 100.toByte(), 105.toByte(), 110.toByte(), 103.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 8.toByte(), 0.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 102.toByte(), 105.toByte(), 120.toByte(), 58.toByte(), 32.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 17.toByte(), 0.toByte(), 68.toByte(), 121.toByte(), 110.toByte(), 97.toByte(), 109.toByte(), 105.toByte(), 99.toByte(), 32.toByte(), 100.toByte(), 101.toByte(), 116.toByte(), 97.toByte(), 105.toByte(), 108.toByte(), 115.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 116.toByte(), 105.toByte(), 116.toByte(), 108.toByte(), 101.toByte(), 4.toByte(), 6.toByte(), 0.toByte(), 65.toByte(), 99.toByte(), 116.toByte(), 105.toByte(), 111.toByte(), 110.toByte(), 8.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 111.toByte(), 110.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 115.toByte(), 115.toByte(), 101.toByte(), 100.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte()
            )

            ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val initialBuf = ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
            val initialRes = host.applyMutations(initialBuf)
            assertEquals(NativelyWireError.OK, initialRes)
            assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

            // Virtualization: exactly 5 native nodes exist
            assertEquals(5, host.registry.size)
            val root = host.registry[0] as NativelyViewGroup
            val heading = host.registry[1] as TextView
            val prefix = host.registry[2] as TextView
            val details = host.registry[3] as TextView
            val button = host.registry[4] as Button

            val headingLp = heading.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, headingLp.x)
            assertEquals(0, headingLp.y)
            assertEquals(80, headingLp.width)
            assertEquals(20, headingLp.height)
            assertEquals("Heading: 0", heading.text.toString())

            val prefixLp = prefix.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, prefixLp.x)
            assertEquals(20, prefixLp.y)
            assertEquals(50, prefixLp.width)
            assertEquals(18, prefixLp.height)
            assertEquals("Prefix: ", prefix.text.toString())

            val detailsLp = details.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, detailsLp.x)
            assertEquals(20, detailsLp.y)
            assertEquals(250, detailsLp.width)
            assertEquals(18, detailsLp.height)
            assertEquals("Dynamic details 0", details.text.toString())

            val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, buttonLp.x)
            assertEquals(356, buttonLp.y)
            assertEquals(100, buttonLp.width)
            assertEquals(44, buttonLp.height)
            assertEquals("Action", button.text.toString())

            // Verify button click dispatches event
            var eventFired = false
            host.eventDispatcher = { nodeId, eventType, _ ->
                if (nodeId == 4L && eventType == "onPressed") {
                    eventFired = true
                }
            }
            assertTrue(button.performClick())
            assertTrue(eventFired)

            // Apply geometry-changing state update batch
            val updateBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-70).toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 111.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 72.toByte(), 101.toByte(), 97.toByte(), 100.toByte(), 105.toByte(), 110.toByte(), 103.toByte(), 58.toByte(), 32.toByte(), 49.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 17.toByte(), 0.toByte(), 68.toByte(), 121.toByte(), 110.toByte(), 97.toByte(), 109.toByte(), 105.toByte(), 99.toByte(), 32.toByte(), 100.toByte(), 101.toByte(), 116.toByte(), 97.toByte(), 105.toByte(), 108.toByte(), 115.toByte(), 32.toByte(), 49.toByte()
            )
            ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val updateBuf = ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
            val updateRes = host.applyMutations(updateBuf)
            assertEquals(NativelyWireError.OK, updateRes)

            // Verify view retention (0 recreations)
            assertSame(root, host.registry[0])
            assertSame(heading, host.registry[1])
            assertSame(prefix, host.registry[2])
            assertSame(details, host.registry[3])
            assertSame(button, host.registry[4])
            assertEquals(5, host.registry.size)

            // Verify updated geometry reached Android Views
            val headingLpAfter = heading.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, headingLpAfter.x)
            assertEquals(0, headingLpAfter.y)
            assertEquals(100, headingLpAfter.width)
            assertEquals(30, headingLpAfter.height)
            assertEquals("Heading: 1", heading.text.toString())

            val prefixLpAfter = prefix.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, prefixLpAfter.x)
            assertEquals(30, prefixLpAfter.y)
            assertEquals(50, prefixLpAfter.width)
            assertEquals(18, prefixLpAfter.height)

            val detailsLpAfter = details.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, detailsLpAfter.x)
            assertEquals(30, detailsLpAfter.y)
            assertEquals(250, detailsLpAfter.width)
            assertEquals(18, detailsLpAfter.height)
            assertEquals("Dynamic details 1", details.text.toString())

            host.reset()
        }
    }

    @Test
    fun testStackNativeLayoutAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val platformRoot = NativelyViewGroup(context)
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true }
            )
            host.rootView = platformRoot
            host.density = 1.0f

            // Binary wire batch produced by Dart Stack layout kernel and BinaryMutationBatchEncoder
            val initialBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 21.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 71.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 86.toByte(), 105.toByte(), 101.toByte(), 119.toByte(), 1.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 66.toByte(), 117.toByte(), 116.toByte(), 116.toByte(), 111.toByte(), 110.toByte(), 6.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 105.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 84.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 32.toByte(), 103.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-128).toByte(), 109.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 70.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 116.toByte(), 105.toByte(), 116.toByte(), 108.toByte(), 101.toByte(), 4.toByte(), 6.toByte(), 0.toByte(), 84.toByte(), 97.toByte(), 112.toByte(), 32.toByte(), 77.toByte(), 101.toByte(), 8.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 111.toByte(), 110.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 115.toByte(), 115.toByte(), 101.toByte(), 100.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte()
            )

            ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val initialBuf = ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
            val initialRes = host.applyMutations(initialBuf)
            assertEquals(NativelyWireError.OK, initialRes)
            assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

            // Virtualization: exactly 4 native nodes exist (Stack and Positioned produce 0 native views)
            assertEquals(4, host.registry.size)
            val root = host.registry[0] as NativelyViewGroup
            val background = host.registry[1] as TextView
            val overlay = host.registry[2] as TextView
            val button = host.registry[3] as Button

            // Overlapping child order in ViewGroup: [background, overlay, button]
            assertEquals(3, root.childCount)
            assertSame(background, root.getChildAt(0))
            assertSame(overlay, root.getChildAt(1))
            assertSame(button, root.getChildAt(2))

            // Verify exact Dart-computed Stack frames:
            val bgLp = background.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, bgLp.x)
            assertEquals(100, bgLp.y)
            assertEquals(200, bgLp.width)
            assertEquals(100, bgLp.height)
            assertEquals("Background Layer: 0", background.text.toString())

            val overlayLp = overlay.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(20, overlayLp.x)
            assertEquals(50, overlayLp.y)
            assertEquals(80, overlayLp.width)
            assertEquals(20, overlayLp.height)
            assertEquals("Overlay: 0", overlay.text.toString())

            val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(185, buttonLp.x)
            assertEquals(236, buttonLp.y)
            assertEquals(100, buttonLp.width)
            assertEquals(44, buttonLp.height)
            assertEquals("Tap Me", button.text.toString())

            // Verify button click event
            var eventFired = false
            host.eventDispatcher = { nodeId, eventType, _ ->
                if (nodeId == 3L && eventType == "onPressed") {
                    eventFired = true
                }
            }
            assertTrue(button.performClick())
            assertTrue(eventFired)

            // Apply update batch: text updates on Background and Overlay
            val updateBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 65.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 49.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 49.toByte()
            )
            ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val updateBuf = ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
            val updateRes = host.applyMutations(updateBuf)
            assertEquals(NativelyWireError.OK, updateRes)

            // Verify view retention (0 recreations)
            assertSame(root, host.registry[0])
            assertSame(background, host.registry[1])
            assertSame(overlay, host.registry[2])
            assertSame(button, host.registry[3])
            assertEquals(4, host.registry.size)

            // Verify updated text while frames remain untouched
            assertEquals("Background Layer: 1", background.text.toString())
            assertEquals("Overlay: 1", overlay.text.toString())

            val buttonLpAfter = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(185, buttonLpAfter.x)
            assertEquals(236, buttonLpAfter.y)
            assertEquals(100, buttonLpAfter.width)
            assertEquals(44, buttonLpAfter.height)

            val bgLpAfter = background.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, bgLpAfter.x)
            assertEquals(100, bgLpAfter.y)
            assertEquals(200, bgLpAfter.width)
            assertEquals(100, bgLpAfter.height)

            host.reset()
        }
    }

    @Test
    fun nativelyViewGroupDoesNotImplicitlyClipTransparentWrappers() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val group = NativelyViewGroup(context)

            assertFalse(
                "Clip.none wrappers must allow translated/overflowing native children",
                group.clipChildren
            )
            assertFalse(group.clipToPadding)

            group.clipBehavior = 1
            assertFalse(
                "Geometry clipping is owned by NativelyViewGroup.dispatchDraw rather than rectangular clipChildren",
                group.clipChildren
            )

            group.clipBehavior = 0
            assertFalse(group.clipChildren)
            assertFalse(group.clipToPadding)
        }
    }

    @Test
    fun boxDecorationAndTransformInstrumentationAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost({ context })
            host.rootView = NativelyViewGroup(context)
            host.density = 2.0f

            val matrixString = "0.0,1.0,0.0,0.0,-1.0,0.0,0.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,0.0,1.0"
            val commands = listOf(
                NativelyCommand.CreateNode(1001L, "UIView"),
                NativelyCommand.SetFrame(1001L, 10.0, 20.0, 100.0, 100.0),
                NativelyCommand.SetProperty(1001L, "backgroundColor", NativelyValue.ColorValue(0xFFFF0000L)),
                NativelyCommand.SetProperty(1001L, "gradientType", NativelyValue.StringValue("linear,-1.0,0.0,1.0,0.0,0")),
                NativelyCommand.SetProperty(1001L, "gradientColors", NativelyValue.StringValue("4294901760,4278190335")),
                NativelyCommand.SetProperty(1001L, "gradientStops", NativelyValue.StringValue("0.0,1.0")),
                NativelyCommand.SetProperty(1001L, "borderRadiusCorners", NativelyValue.StringValue("10.0,10.0,20.0,20.0,30.0,30.0,40.0,40.0")),
                NativelyCommand.SetProperty(1001L, "borders", NativelyValue.StringValue("2.0,4278190080,1;4.0,4278190080,1;2.0,4278190080,1;4.0,4278190080,1")),
                NativelyCommand.SetProperty(1001L, "shadows", NativelyValue.StringValue("2147483648,0.0,4.0,8.0,2.0,0;2147483648,0.0,8.0,16.0,4.0,0")),
                NativelyCommand.SetProperty(1001L, "isForeground", NativelyValue.BoolValue(true)),
                NativelyCommand.SetProperty(1001L, "transform", NativelyValue.StringValue(matrixString)),
                NativelyCommand.SetProperty(1001L, "transformAlignment", NativelyValue.StringValue("0.0,0.0")),
                NativelyCommand.SetProperty(1001L, "clipBehavior", NativelyValue.IntValue(1))
            )
            val batch = buildBatch(commands)
            val res = host.applyMutations(batch)
            assertEquals(NativelyWireError.OK, res)

            val view = host.registry[1001L]
            assertNotNull(view)
            assertTrue("View foreground must be NativelyBoxDecorationDrawable", view?.foreground is NativelyBoxDecorationDrawable)
            assertEquals(90.0f, view?.rotation ?: 0f, 0.1f)
            assertEquals(1.0f, view?.scaleX ?: 0f, 0.01f)
            assertEquals(1.0f, view?.scaleY ?: 0f, 0.01f)
            assertEquals(100.0f, view?.pivotX ?: 0f, 0.1f)
            assertEquals(100.0f, view?.pivotY ?: 0f, 0.1f)

            // Verify clean drawing without crash
            val bitmap = android.graphics.Bitmap.createBitmap(200, 200, android.graphics.Bitmap.Config.ARGB_8888)
            val canvas = android.graphics.Canvas(bitmap)
            view?.draw(canvas)

            host.reset()
        }
    }

    @Test
    fun boxDecorationShapePixelsAndIndependentChildLayout() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost({ context })
            val root = NativelyViewGroup(context)
            host.rootView = root
            host.density = 1f
            val box = 4100L
            val child = 4101L

            fun apply(vararg commands: NativelyCommand) {
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands.toList())))
            }

            fun capture(vararg samples: Triple<Int, Int, Int>) {
                val spec = View.MeasureSpec.makeMeasureSpec(120, View.MeasureSpec.EXACTLY)
                root.measure(spec, spec)
                root.layout(0, 0, 120, 120)
                val bitmap = Bitmap.createBitmap(120, 120, Bitmap.Config.ARGB_8888)
                try {
                    root.draw(Canvas(bitmap))
                    for ((x, y, alpha) in samples) {
                        assertEquals("Alpha at ($x, $y)", alpha, Color.alpha(bitmap.getPixel(x, y)))
                    }
                } finally {
                    bitmap.recycle()
                }
            }

            try {
                apply(
                    NativelyCommand.CreateNode(box, "UIView"),
                    NativelyCommand.SetProperty(box, "backgroundColor", NativelyValue.ColorValue(0x3341F523)),
                    NativelyCommand.SetProperty(box, "shape", NativelyValue.IntValue(1)),
                    NativelyCommand.SetFrame(box, 0.0, 0.0, 60.0, 60.0),
                    NativelyCommand.CreateNode(child, "UIView"),
                    NativelyCommand.SetProperty(child, "backgroundColor", NativelyValue.ColorValue(0xFFFF0000)),
                    NativelyCommand.SetFrame(child, 2.0, 2.0, 6.0, 6.0),
                    NativelyCommand.InsertChild(box, child, 0),
                )
                assertEquals(NativelyWireError.OK, host.mountContentRoot(box))
                val boxView = checkNotNull(host.registry[box])
                val childView = checkNotNull(host.registry[child])
                capture(Triple(30, 30, 51), Triple(30, 2, 51), Triple(10, 5, 0), Triple(4, 4, 255))
                assertEquals(60, boxView.width)
                assertEquals(60, boxView.height)

                apply(NativelyCommand.SetFrame(box, 0.0, 0.0, 100.0, 60.0))
                capture(
                    Triple(10, 30, 0), Triple(90, 30, 0),
                    Triple(22, 30, 51), Triple(77, 30, 51), Triple(50, 2, 51),
                    Triple(4, 4, 255),
                )
                assertSame(boxView, host.registry[box])
                assertSame(childView, host.registry[child])
                assertEquals(listOf(2, 2, 8, 8), listOf(childView.left, childView.top, childView.right, childView.bottom))
                assertFalse(boxView.clipToOutline)

                apply(
                    NativelyCommand.SetProperty(box, "shape", NativelyValue.NullValue),
                    NativelyCommand.SetProperty(box, "borderRadius", NativelyValue.DoubleValue(100.0)),
                    NativelyCommand.SetFrame(box, 0.0, 0.0, 60.0, 60.0),
                )
                capture(Triple(4, 4, 255), Triple(10, 5, 0), Triple(30, 2, 51))

                apply(
                    NativelyCommand.SetProperty(
                        box, "borderRadiusCorners", NativelyValue.StringValue("100,100,20,20,20,20,20,20"),
                    ),
                )
                capture(Triple(12, 12, 0), Triple(20, 13, 51), Triple(54, 5, 51))
            } finally {
                host.reset()
            }
        }
    }

    @Test
    fun containerPaddingTextNativeFrameAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost({ context })
            host.rootView = NativelyViewGroup(context)
            host.density = 1.0f

            // These are the independently asserted Dart layout coordinates for:
            // Container(padding: EdgeInsets.only(left: 16, top: 55, right: 16),
            //           child: Text('Hello World')).
            val commands = listOf(
                NativelyCommand.CreateNode(3000L, "UIView"),
                NativelyCommand.CreateNode(3001L, "UILabel"),
                NativelyCommand.InsertChild(3000L, 3001L, 0),
                NativelyCommand.SetFrame(3000L, 0.0, 0.0, 400.0, 800.0),
                NativelyCommand.SetFrame(3001L, 16.0, 55.0, 100.0, 20.0),
                NativelyCommand.SetProperty(3001L, "text", NativelyValue.StringValue("Hello World")),
            )
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
            assertEquals(NativelyWireError.OK, host.mountContentRoot(3000L))

            val label = host.registry[3001L] as TextView
            assertEquals("Hello World", label.text.toString())
            assertEquals(16, label.left)
            assertEquals(55, label.top)
            assertEquals(100, label.width)
            assertEquals(20, label.height)
            host.reset()
        }
    }

    @Test
    fun testPhase10EnvironmentSnapshotAcceptance() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)

        try {
            val deadline = SystemClock.uptimeMillis() + 30_000
            var rootReady = false
            do {
                instrumentation.runOnMainSync {
                    rootReady = NativelyAndroidHost.shared.rootView?.let { root ->
                        root.isLaidOut && root.width > 0 && root.height > 0
                    } == true
                }
                if (!rootReady) SystemClock.sleep(25)
            } while (!rootReady && SystemClock.uptimeMillis() < deadline)

            assertTrue(
                "Timed out waiting for the Natively root before sampling the environment",
                rootReady,
            )

            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared

                val snapshot = host.sampleEnvironment()
                assertTrue(snapshot.logicalWidth > 0)
                assertTrue(snapshot.logicalHeight > 0)
                assertTrue(snapshot.devicePixelRatio > 0)

                val buf = ByteBuffer.allocateDirect(192).order(ByteOrder.LITTLE_ENDIAN)
                val res = NativelyAndroidBridge.getEnvironment(buf)
                assertEquals(0, res)
                assertEquals(0x4554414E, buf.getInt(0))
                assertEquals(3, buf.getInt(4))
                assertTrue(buf.getDouble(8) > 0.0)
                assertTrue(buf.getDouble(16) > 0.0)

                // Test native View identity retention across frame updates
                // (for example, viewport resize/orientation changes).
                val createCmds = listOf(
                    NativelyCommand.CreateNode(4000L, "UIView"),
                    NativelyCommand.CreateNode(4001L, "UIView"),
                    NativelyCommand.InsertChild(4000L, 4001L, 0),
                    NativelyCommand.SetFrame(4000L, 0.0, 0.0, 393.0, 852.0),
                    NativelyCommand.SetFrame(4001L, 10.0, 20.0, 100.0, 100.0),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.applyMutations(buildBatch(createCmds)),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.mountContentRoot(4000L),
                )

                val childView = host.registry[4001L]
                assertNotNull(childView)

                val resizeCmds = listOf(
                    NativelyCommand.SetFrame(4000L, 0.0, 0.0, 852.0, 393.0),
                    NativelyCommand.SetFrame(4001L, 20.0, 10.0, 100.0, 100.0),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.applyMutations(buildBatch(resizeCmds)),
                )

                val updatedChildView = host.registry[4001L]
                assertSame(
                    "Native View identity must be retained across frame updates",
                    childView,
                    updatedChildView,
                )
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    private fun buildBatch(commands: List<NativelyCommand>): ByteBuffer {
        val payload = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.CreateNode -> {
                    payload.put(0x01)
                    payload.putLong(cmd.id)
                    val bytes = cmd.type.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.DeleteNode -> {
                    payload.put(0x02)
                    payload.putLong(cmd.id)
                }
                is NativelyCommand.InsertChild -> {
                    payload.put(0x03)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.index)
                }
                is NativelyCommand.SetFrame -> {
                    payload.put(0x06)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.x)
                    payload.putDouble(cmd.y)
                    payload.putDouble(cmd.width)
                    payload.putDouble(cmd.height)
                }
                is NativelyCommand.SetProperty -> {
                    payload.put(0x07)
                    payload.putLong(cmd.id)
                    val nBytes = cmd.name.toByteArray(Charsets.UTF_8)
                    payload.putShort(nBytes.size.toShort())
                    payload.put(nBytes)
                    when (val v = cmd.value) {
                        is NativelyValue.NullValue -> payload.put(0x00)
                        is NativelyValue.BoolValue -> {
                            payload.put(0x01)
                            payload.put(if (v.value) 1.toByte() else 0.toByte())
                        }
                        is NativelyValue.IntValue -> {
                            payload.put(0x02)
                            payload.putLong(v.value)
                        }
                        is NativelyValue.DoubleValue -> {
                            payload.put(0x03)
                            payload.putDouble(v.value)
                        }
                        is NativelyValue.StringValue -> {
                            payload.put(0x04)
                            val sBytes = v.value.toByteArray(Charsets.UTF_8)
                            payload.putShort(sBytes.size.toShort())
                            payload.put(sBytes)
                        }
                        is NativelyValue.RectValue -> {
                            payload.put(0x05)
                            payload.putDouble(v.x)
                            payload.putDouble(v.y)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.SizeValue -> {
                            payload.put(0x06)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.ExtendedColorValue ->
                            error("The legacy fixture encoder only accepts packed ARGB colors")
                        is NativelyValue.ColorValue -> {
                            payload.put(0x07)
                            payload.putInt(v.argb.toInt())
                        }
                        is NativelyValue.AttributedTextValue -> {
                            payload.put(0x08)
                            val tBytes = v.value.text.toByteArray(Charsets.UTF_8)
                            payload.putShort(tBytes.size.toShort())
                            payload.put(tBytes)
                            payload.putShort(v.value.runs.size.toShort())
                            for (r in v.value.runs) {
                                payload.putInt(r.start.toInt())
                                payload.putInt(r.end.toInt())
                                payload.putDouble(r.fontSize)
                                payload.putShort(r.fontWeight.toShort())
                                payload.put(r.fontStyle.toByte())
                                if (r.color != null) {
                                    payload.put(1.toByte())
                                    payload.putInt(r.color.toInt())
                                } else {
                                    payload.put(0.toByte())
                                }
                                val famBytes = r.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
                                payload.putShort(famBytes.size.toShort())
                                payload.put(famBytes)
                            }
                        }
                    }
                }
                is NativelyCommand.MoveChild -> {
                    payload.put(0x04)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.newIndex)
                }
                is NativelyCommand.RemoveChild -> {
                    payload.put(0x05)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                }
                is NativelyCommand.RegisterEvent -> {
                    payload.put(0x08)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.UnregisterEvent -> {
                    payload.put(0x09)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.ScrollTo -> {
                    payload.put(0x0A)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.offset)
                    payload.put(if (cmd.animated) 1.toByte() else 0.toByte())
                    if (cmd.animated) {
                        payload.putInt(cmd.durationMicros.toInt())
                        payload.put(cmd.curveId.toByte())
                    }
                }
                else -> {}
            }
        }
        val payloadBytes = ByteArray(payload.position())
        payload.flip()
        payload.get(payloadBytes)

        val header = ByteBuffer.allocate(16 + payloadBytes.size).order(ByteOrder.LITTLE_ENDIAN)
        header.putInt(0x5654414E) // 'NATV'
        header.putInt(NativelyWireDecoder.ABI_VERSION) // Current mutation ABI
        header.putInt(commands.size)
        header.putInt(payloadBytes.size)
        header.put(payloadBytes)
        header.flip()
        return header
    }

    private fun awaitLabel(expected: String) {
        val deadline = SystemClock.uptimeMillis() + 30_000
        var actual: String? = null
        do {
            instrumentation.runOnMainSync {
                actual = (NativelyAndroidHost.shared.registry[1] as? NativelyParagraph)?.textView?.text?.toString()
            }
            if (actual == expected) return
            SystemClock.sleep(50)
        } while (SystemClock.uptimeMillis() < deadline)
        fail("Timed out waiting for Dart/native round trip: expected '$expected', got '$actual'")
    }

    @Test
    fun testScrollingAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            // Use a local host so Activity teardown cannot detach the root between
            // this test's setup and its first mutation batch.
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(instrumentation.targetContext)
            try {
                var lastScrollOffset: Double? = null
                host.eventDispatcher = { nodeId, eventType, payload ->
                    if (nodeId == 8000L && eventType == "scroll" && payload != null) {
                        val buf = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
                        lastScrollOffset = buf.getDouble(0)
                    }
                }

                // 1. Create native hierarchy: UIScrollView (8000) -> UIView (8001) -> Button (8002)
                val batch = listOf(
                NativelyCommand.CreateNode(8000L, "UIScrollView"),
                NativelyCommand.SetFrame(8000L, 0.0, 0.0, 390.0, 844.0),
                NativelyCommand.SetProperty(8000L, "scrollDirection", NativelyValue.IntValue(0L)),
                NativelyCommand.SetProperty(8000L, "contentWidth", NativelyValue.DoubleValue(390.0)),
                NativelyCommand.SetProperty(8000L, "contentHeight", NativelyValue.DoubleValue(2200.0)),
                NativelyCommand.RegisterEvent(8000L, "scroll"),
                NativelyCommand.CreateNode(8001L, "UIView"),
                NativelyCommand.SetFrame(8001L, 0.0, 0.0, 390.0, 2200.0),
                NativelyCommand.InsertChild(8000L, 8001L, 0),
                NativelyCommand.CreateNode(8002L, "UIButton"),
                NativelyCommand.SetFrame(8002L, 20.0, 1000.0, 350.0, 50.0),
                NativelyCommand.SetProperty(8002L, "title", NativelyValue.StringValue("Increment")),
                NativelyCommand.RegisterEvent(8002L, "onPressed"),
                NativelyCommand.InsertChild(8001L, 8002L, 0)
            )
                val err = host.applyMutations(buildBatch(batch))
                assertEquals(NativelyWireError.OK, err)

                val scrollView = host.registry[8000L] as? NativelyScrollView
                assertNotNull(scrollView)
                val density = host.density
                val viewportW = (390.0 * density).toInt()
                val viewportH = (844.0 * density).toInt()

                scrollView!!.measure(
                View.MeasureSpec.makeMeasureSpec(viewportW, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(viewportH, View.MeasureSpec.EXACTLY)
            )
                scrollView.layout(0, 0, viewportW, viewportH)

                val button = host.registry[8002L] as? Button
                assertNotNull(button)
                assertSame(button, (host.registry[8001L] as? NativelyViewGroup)?.getChildAt(0))

            // 2. Test programmatic jump
                val jumpBatch = listOf(
                NativelyCommand.ScrollTo(8000L, 300.0, false)
            )
                val jumpErr = host.applyMutations(buildBatch(jumpBatch))
                assertEquals(NativelyWireError.OK, jumpErr)

                // Native pixel offsets round to the nearest pixel, including
                // fractional densities such as the Pixel 2 profile's 2.625.
                val expectedPx = Math.round(300.0 * density).toInt()
                assertEquals(expectedPx, scrollView.scrollY)

            // 3. Real MotionEvent physical drag gesture (native scrolling without Dart driving frames)
                val downTime = SystemClock.uptimeMillis()
                var eventTime = downTime
                val dragDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 200f, 600f, 0)
                scrollView.dispatchTouchEvent(dragDown)
                dragDown.recycle()

                eventTime += 20
            // Drag upward by 150px (exceeds touch slop)
                val dragMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 200f, 450f, 0)
                scrollView.dispatchTouchEvent(dragMove)
                dragMove.recycle()

                assertTrue("Native physical drag must increase scrollY", scrollView.scrollY > expectedPx)

                eventTime += 20
                val dragUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 200f, 450f, 0)
                scrollView.dispatchTouchEvent(dragUp)
                dragUp.recycle()

            // 4. Touch arbitration: button tap vs drag
                var buttonPressed = false
                host.eventDispatcher = { nodeId, eventType, _ ->
                    if (nodeId == 8002L && (eventType == "onPressed" || eventType == "onTap")) {
                        buttonPressed = true
                    }
                }
                button!!.setOnClickListener {
                    host.eventDispatcher?.invoke(8002L, "onPressed", null)
                }

            // Tap on button -> button click fires
                button.performClick()
                assertTrue("Button should dispatch onPressed when tapped after scrolling", buttonPressed)

            // Drag starting on button -> scroll view intercepts, button click does NOT fire
                buttonPressed = false
                val startY = scrollView.scrollY
                val btnDragDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 100f, 300f, 0)
                scrollView.dispatchTouchEvent(btnDragDown)
                btnDragDown.recycle()

                eventTime += 20
                val btnDragMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 100f, 100f, 0)
                scrollView.dispatchTouchEvent(btnDragMove)
                btnDragMove.recycle()

                assertTrue("Scroll view must intercept gesture and scroll", scrollView.scrollY > startY)
                assertFalse("Drag gesture starting on button must NOT trigger button click (touch arbitration)", buttonPressed)

                eventTime += 20
                val btnDragUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 100f, 100f, 0)
                scrollView.dispatchTouchEvent(btnDragUp)
                btnDragUp.recycle()

            // 5. Retained identity: no view recreation
                assertSame(scrollView, host.registry[8000L])
                assertSame(button, host.registry[8002L])
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }
}

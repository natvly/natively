package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.LayoutInflater
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.R
import com.google.android.material.progressindicator.CircularProgressIndicator
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Separate options application; expectations come from independently inflated MDC. */
class CircularProgressOptionsAcceptanceTest {
    @Test fun optionsInputNativeReferencesAndRetainedLifecycle() {
        val i = InstrumentationRegistry.getInstrumentation()
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var result: T? = null
            i.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun controls() = host.registry.values.filterIsInstance<NativelyCircularProgress>()
        fun progress() = controls().single { it.contentDescription == "Uploading documents" }
        fun await(label: String, read: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 20000
            while (!main(read) && SystemClock.uptimeMillis() < end) SystemClock.sleep(80)
            assertTrue(label, main(read))
        }
        fun tap(view: View) {
            await("options application owns input window") { activity.hasWindowFocus() }
            android.util.Log.i("PROGRESS_OPTIONS", "INPUT ${(view as? TextView)?.text ?: view.contentDescription}")

            main { view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true) }
            SystemClock.sleep(200)
            fun visibleRect() = main {
                val rect = Rect().also { view.getGlobalVisibleRect(it) }
                val window = Rect().also { activity.window.decorView.getWindowVisibleDisplayFrame(it) }
                if (!rect.intersect(window)) rect.setEmpty()
                rect
            }
            var rect = visibleRect()
            // Scroll using real input when the native scroll parent cannot expose
            // a newly relaid-out child through requestRectangleOnScreen alone.
            var attempts = 0
            while ((rect.isEmpty || rect.height() < view.height / 2) && attempts++ < 6) {
                val location = main { IntArray(2).also { view.getLocationOnScreen(it) } }
                val metrics = activity.resources.displayMetrics
                val down = location[1] < metrics.heightPixels / 2
                val x = metrics.widthPixels * .8f
                val from = metrics.heightPixels * (if (down) .35f else .75f)
                val to = metrics.heightPixels * (if (down) .75f else .35f)
                val begin = SystemClock.uptimeMillis()
                for (step in 0..12) {
                    val action = when(step) { 0 -> MotionEvent.ACTION_DOWN; 12 -> MotionEvent.ACTION_UP; else -> MotionEvent.ACTION_MOVE }
                    val event = MotionEvent.obtain(begin, SystemClock.uptimeMillis(), action, x, from + (to-from)*step/12f,0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    try { i.sendPointerSync(event) } finally { event.recycle() }
                    SystemClock.sleep(20)
                }
                i.waitForIdleSync(); SystemClock.sleep(200)
                rect = visibleRect()
            }
            assertFalse("Input target must be visible: ${(view as? TextView)?.text}", rect.isEmpty)

            android.util.Log.i("PROGRESS_OPTIONS", "POINT $rect")
            val time = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(time, SystemClock.uptimeMillis(), action, rect.exactCenterX(), rect.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { i.sendPointerSync(event) } finally { event.recycle() }
            }
            i.waitForIdleSync(); SystemClock.sleep(250)
        }
        fun click(label: String) = tap(main { host.registry.values.filterIsInstance<Button>().last { it.isShown && it.text.toString() == label } })
        val folder = java.io.File(i.targetContext.getExternalFilesDir(null), "progress-options").apply { mkdirs() }
        fun capture(name: String) {
            i.uiAutomation.takeScreenshot().let { bitmap ->
                java.io.File(folder, "$name.png").outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                bitmap.recycle()
            }
        }
        try {
            await("options app") { controls().any { it.contentDescription == "Uploading documents" } }
            val retained = main { progress() }
            capture("application-default")
            val before = main { retained.properties }
            repeat(3) { click("iOS medium / large / clear") }
            main { assertEquals(before, retained.properties); assertSame(retained, progress()) }
            for (variant in listOf("flat", "wavy", "default")) {
                click("Android flat / wavy / clear")
                for ((step, value) in listOf(null, .25, .75, 1.0, 0.0, null).withIndex()) {
                    if (step > 0) click("Next value")
                    main {
                        assertSame(retained, progress())
                        assertEquals(variant == "wavy", retained.waveAmplitude > 0)
                        assertEquals(value == null, retained.isIndeterminate)
                        if (value != null) assertEquals((value * 10000).toInt(), retained.progress)
                    }
                }
            }
            repeat(2) { click("Android flat / wavy / clear") }
            for ((index, dark) in listOf(false, true, false).withIndex()) {
                if (index > 0) click("Light / dark")
                click("Style / clear")
                main { assertEquals(0xffbb2200.toInt(), retained.indicatorColor.single()) }
                click("Style / clear")
                main {
                    val defaults = CircularProgressIndicator(NativelyCircularProgress.themed(activity, if (dark) 0 else 1))
                    assertArrayEquals(defaults.indicatorColor, retained.indicatorColor)
                    assertEquals(defaults.trackThickness, retained.trackThickness)
                    assertTrue(retained.waveAmplitude > 0)
                }
                capture("application-wavy-theme-$index")
            }
            click("LTR / RTL"); click("Text scale"); capture("application-wavy-rtl-scale")
            click("Text scale"); click("LTR / RTL")
            main {
                val testTheme = R.style.Theme_Material3Expressive_DayNight_NoActionBar
                assertTrue(testTheme != 0)
                val light = android.content.res.Configuration(activity.resources.configuration).apply {
                    uiMode = (uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or android.content.res.Configuration.UI_MODE_NIGHT_NO
                }
                val testContext = ContextThemeWrapper(activity.createConfigurationContext(light), testTheme)
                val layout = activity.resources.getIdentifier("progress_options_reference", "layout", i.targetContext.packageName)
                assertTrue(layout != 0)
                val candidate = NativelyCircularProgress(retained.context)
                for (variant in listOf("flat", "wavy")) for (indeterminate in listOf(false, true)) {
                    val reference = if (variant == "wavy") LayoutInflater.from(testContext).inflate(layout, null) as CircularProgressIndicator
                        else CircularProgressIndicator(testContext)
                    candidate.configure(retained.properties.toMutableMap().apply {
                        put("progressAndroidVariant", NativelyValue.StringValue(variant))
                        if (indeterminate) remove("progressValue") else put("progressValue", NativelyValue.DoubleValue(.25))
                    })
                    reference.isIndeterminate = indeterminate
                    reference.max = 10000
                    if (!indeterminate) reference.setProgressCompat(2500, false)
                    assertEquals(reference.indicatorSize, candidate.indicatorSize)
                    assertEquals("$variant/$indeterminate inset", reference.indicatorInset, candidate.indicatorInset)
                    assertEquals(reference.waveAmplitude, candidate.waveAmplitude)
                    assertEquals(reference.wavelengthDeterminate, candidate.wavelengthDeterminate)
                    assertEquals(reference.wavelengthIndeterminate, candidate.wavelengthIndeterminate)
                    for (mode in listOf(View.MeasureSpec.EXACTLY, View.MeasureSpec.AT_MOST, View.MeasureSpec.UNSPECIFIED)) for (size in listOf(0, 1, 12, 48, 200)) {
                        val spec = View.MeasureSpec.makeMeasureSpec(size, mode)
                        candidate.measure(spec, spec); reference.measure(spec, spec)
                        assertEquals("$variant/$indeterminate/$mode/$size", reference.measuredWidth, candidate.measuredWidth)
                        assertEquals(reference.measuredHeight, candidate.measuredHeight)
                    }
                    assertFalse(candidate.indeterminateDrawable!!.isRunning)
                    for (scale in listOf(1f, 2f)) for (rtl in listOf(false, true)) {
                        val config = android.content.res.Configuration(activity.resources.configuration).apply { fontScale = scale }
                        val barContext = ContextThemeWrapper(activity.createConfigurationContext(config), R.style.Theme_Material3Expressive_DayNight_NoActionBar)
                        val intrinsic = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                        reference.measure(intrinsic, intrinsic)
                        val slot = NativelySubtreeSlot(barContext).apply {
                            preferredWidth = reference.measuredWidth
                            preferredHeight = reference.measuredHeight
                            attach(candidate)
                        }
                        fun toolbar(content: View) = com.google.android.material.appbar.MaterialToolbar(barContext).apply {
                            layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                            title = "Documents"
                            menu.add("Uploading").apply {
                                isEnabled = false
                                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                                actionView = content
                            }
                        }
                        val nativeBar = toolbar(reference)
                        val hostedBar = toolbar(slot)
                        for (width in listOf(0, 1, 100, 260, 440)) {
                            val spec = View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY)
                            for (bar in listOf(nativeBar, hostedBar)) {
                                bar.measure(spec, intrinsic)
                                bar.layout(0, 0, bar.measuredWidth, bar.measuredHeight)
                            }
                            assertEquals(nativeBar.measuredHeight, hostedBar.measuredHeight)
                            assertEquals("$variant/$indeterminate/RTL=$rtl/scale=$scale/width=$width", reference.width, candidate.width)
                            assertEquals(reference.height, candidate.height)
                            assertFalse(candidate.isClickable)
                        }
                        (reference.parent as ViewGroup).removeView(reference)
                        slot.removeView(candidate)
                    }
                    val pair = android.widget.LinearLayout(activity).apply {
                        orientation = android.widget.LinearLayout.HORIZONTAL
                        setBackgroundColor(android.graphics.Color.WHITE)
                        for ((label, control) in listOf("Natively $variant" to candidate, "MDC XML $variant" to reference)) {
                            addView(android.widget.LinearLayout(activity).apply {
                                orientation = android.widget.LinearLayout.VERTICAL
                                setPadding(24, 16, 24, 16)
                                addView(TextView(activity).apply { text = label; setTextColor(android.graphics.Color.BLACK) })
                                addView(control)
                            })
                        }
                    }
                    val parent = activity.window.decorView as ViewGroup
                    parent.addView(pair)
                    pair.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    pair.layout(0, 0, pair.measuredWidth, pair.measuredHeight)
                    val bitmap = android.graphics.Bitmap.createBitmap(pair.width, pair.height, android.graphics.Bitmap.Config.ARGB_8888)
                    pair.draw(android.graphics.Canvas(bitmap))
                    java.io.File(folder, "reference-$variant-$indeterminate.png").outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                    bitmap.recycle()
                    parent.removeView(pair)
                    (candidate.parent as ViewGroup).removeView(candidate)
                    assertFalse(candidate.indeterminateDrawable!!.isRunning)
                }
            }
            capture("application-wavy-transition-a"); SystemClock.sleep(180); capture("application-wavy-transition-b")
            click("Remove / insert")
            main { assertFalse(retained.isAttachedToWindow); assertFalse(retained.indeterminateDrawable!!.isRunning) }
            click("Remove / insert")
            await("reinsertion") { controls().any { it.contentDescription == "Uploading documents" && it !== retained } }
            click("Overflow")
            val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single().toolbar }
            fun descendants(root: View): List<View> = listOf(root) + if (root is ViewGroup)
                (0 until root.childCount).flatMap { descendants(root.getChildAt(it)) } else emptyList()
            tap(main { descendants(bar).single { it.contentDescription == "More options" } })
            SystemClock.sleep(500)
            val status = i.uiAutomation.rootInActiveWindow.findAccessibilityNodeInfosByText("Uploading, Step 15").first()
            assertFalse(status.isEnabled)
            status.performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK)
            i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_ENTER)
            main { assertTrue(host.registry.values.filterIsInstance<TextView>().any { it.text.toString().contains("activations 0") }) }
            capture("application-passive-overflow")
            i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            android.util.Log.i("PROGRESS_OPTIONS", "PASS native profiles, fitting, input, identity, theme, removal and passive overflow")
        } finally { activity.finish() }
    }
}

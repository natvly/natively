package com.natively.android

import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.InputDevice
import android.view.MotionEvent
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.button.MaterialButton
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.io.File

/** Displayed shape motion compared with untouched public MDC construction. */
class ExpressiveButtonShapeAcceptanceTest {
    @Test fun supportedUpdatesRetainNativeShapeMotionAndIdentity() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        val directory = File(instrumentation.targetContext.filesDir, "expressive-native-shapes").apply { mkdirs() }
        val inputs = listOf(
            NativelyMeasurementHost.ButtonConfiguration("", family = 1),
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 1),
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 2),
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 3),
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 4)
        )
        val references = mutableListOf<MaterialButton>()
        val controls = main {
            val local = Configuration(activity.resources.configuration).apply {
                uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or Configuration.UI_MODE_NIGHT_NO
            }
            val context = ContextThemeWrapper(activity.createConfigurationContext(local),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val density = context.resources.displayMetrics.density
            val root = FrameLayout(activity).apply { setBackgroundColor(android.graphics.Color.WHITE) }
            val attributes = listOf(androidx.appcompat.R.attr.borderlessButtonStyle,
                com.google.android.material.R.attr.materialIconButtonStyle,
                com.google.android.material.R.attr.materialIconButtonFilledStyle,
                com.google.android.material.R.attr.materialIconButtonFilledTonalStyle,
                com.google.android.material.R.attr.materialIconButtonOutlinedStyle)
            val buttons = inputs.map { NativelyMeasurementHost.makeConfiguredButton(context, it) }
            for (index in inputs.indices) {
                val reference = MaterialButton(context, null, attributes[index])
                references.add(reference)
                for ((column, button) in listOf(reference, buttons[index]).withIndex()) {
                    button.text = ""
                    // Diagnostic tint exposes the native outline, including transparent variants.
                    button.backgroundTintList = ColorStateList.valueOf(0xff6750a4.toInt())
                    root.addView(button, FrameLayout.LayoutParams((160 * density).toInt(), (64 * density).toInt()).apply {
                        leftMargin = ((24 + column * 190) * density).toInt()
                        topMargin = ((64 + index * 100) * density).toInt()
                    })
                }
            }
            activity.setContentView(root)
            buttons
        }
        SystemClock.sleep(600)
        fun capture(button: MaterialButton): Bitmap {
            val bounds = main {
                val xy = IntArray(2); button.getLocationOnScreen(xy)
                Rect(xy[0], xy[1], xy[0] + button.width, xy[1] + button.height)
            }
            val screen = checkNotNull(instrumentation.uiAutomation.takeScreenshot())
            val result = Bitmap.createBitmap(screen, bounds.left, bounds.top, bounds.width(), bounds.height())
            screen.recycle()
            return result
        }
        fun difference(first: Bitmap, second: Bitmap): Int {
            fun ink(pixel: Int) = android.graphics.Color.red(pixel) < 220 && android.graphics.Color.blue(pixel) < 220
            var pixels = 0
            for (y in 0 until first.height) for (x in 0 until first.width) {
                if (ink(first.getPixel(x, y)) != ink(second.getPixel(x, y))) pixels++
            }
            return pixels
        }
        fun pointer(button: MaterialButton, action: Int, down: Long) {
            val point = main {
                val xy = IntArray(2); button.getLocationOnScreen(xy)
                (xy[0] + button.width / 2f) to (xy[1] + button.height / 2f)
            }
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
        }
        fun motion(button: MaterialButton, label: String): Int {
            SystemClock.sleep(350)
            val rest = capture(button)
            val down = SystemClock.uptimeMillis()
            pointer(button, MotionEvent.ACTION_DOWN, down)
            var maximum = 0
            var peak: Bitmap? = null
            for (sample in 0..7) {
                SystemClock.sleep(35)
                val frame = capture(button)
                val changed = difference(rest, frame)
                if (changed > maximum) {
                    maximum = changed; peak?.recycle(); peak = frame
                } else frame.recycle()
            }
            pointer(button, MotionEvent.ACTION_UP, down)
            if (label.endsWith("default") || label.endsWith("light")) {
                File(directory, "$label-rest.png").outputStream().use { rest.compress(Bitmap.CompressFormat.PNG, 100, it) }
                peak?.let { image -> File(directory, "$label-pressed.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) } }
            }
            rest.recycle(); peak?.recycle()
            android.util.Log.i("ExpressiveNativeShapes", "$label changedPixels=$maximum")
            return maximum
        }
        for ((index, button) in controls.withIndex()) {
            val background = main { button.background }
            var callbacks = 0
            main { button.isFocusableInTouchMode = true; button.requestFocus(); button.setOnClickListener { callbacks++ } }
            val expectedMotion = motion(references[index], "reference-$index-default")
            assertTrue("Independent MDC profile $index must animate under this fixture", expectedMotion > 100)
            for ((phase, input) in listOf(
                "default" to inputs[index],
                "override" to inputs[index].copy(background = 0xff008844.toInt(), borderWidth = 2.0, borderColor = 0xff444444.toInt()),
                "clear" to inputs[index],
                "override-again" to inputs[index].copy(background = 0xff008844.toInt(), borderWidth = 2.0),
                "dark" to inputs[index].copy(brightness = 0),
                "light" to inputs[index]
            )) {
                main {
                    val template = NativelyMeasurementHost.makeConfiguredButton(button.context, input)
                    NativelyMeasurementHost.applyConfiguredButton(button, template)
                    button.backgroundTintList = ColorStateList.valueOf(input.background ?: 0xff6750a4.toInt())
                    assertSame(button, controls[index]); assertSame(background, button.background)
                    assertTrue("Focus survives supported updates", button.hasFocus())
                    button.setOnClickListener { callbacks += 10 }
                }
                val actual = motion(button, "configured-$index-$phase")
                assertTrue("Profile $index $phase lost native motion: expected=$expectedMotion actual=$actual", actual > expectedMotion / 2)
                main { button.isEnabled = false }
                assertEquals("Disabled shape remains stable", 0, motion(button, "disabled-$index-$phase"))
                main { button.isEnabled = true; button.requestFocus() }
            }
            assertEquals("Only current callback, once for each enabled real tap", 60, main { callbacks })
        }
        android.util.Log.i("ExpressiveNativeShapes", "PASS profiles=5 phases=6 same-native-instance=true callbacks=60/profile disabled-stable=true")
    }
}

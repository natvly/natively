package com.natively.android

import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.button.MaterialButton
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.io.File

/** Disposable public-API comparison; the animation oracle is untouched MDC. */
class ExpressiveShapeProbe {
    @Test fun publicShapeRoundTrip() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        val directory = File(instrumentation.targetContext.filesDir, "expressive-shape-probe").apply { mkdirs() }
        val buttons = main {
            val context = ContextThemeWrapper(activity, com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val density = context.resources.displayMetrics.density
            val root = FrameLayout(activity).apply { setBackgroundColor(android.graphics.Color.WHITE) }
            val native = MaterialButton(context, null, com.google.android.material.R.attr.materialButtonStyle)
            val nativeIcon = MaterialButton(context, null, com.google.android.material.R.attr.materialIconButtonFilledStyle)
            val configured = NativelyMeasurementHost.makeConfiguredButton(context,
                NativelyMeasurementHost.ButtonConfiguration(title = "", family = 1))
            val configuredIcon = NativelyMeasurementHost.makeConfiguredButton(context,
                NativelyMeasurementHost.ButtonConfiguration(title = "", family = 2, profile = 2))
            for ((index, button) in listOf(native, nativeIcon, configured, configuredIcon).withIndex()) {
                button.text = ""
                // Opaque diagnostic tint exposes the actual shape of transparent text buttons.
                button.backgroundTintList = ColorStateList.valueOf(0xFF6750A4.toInt())
                root.addView(button, FrameLayout.LayoutParams((160 * density).toInt(), (64 * density).toInt()).apply {
                    leftMargin = (32 * density).toInt()
                    topMargin = ((80 + index * 100) * density).toInt()
                })
            }
            activity.setContentView(root)
            listOf(native, nativeIcon, configured, configuredIcon)
        }
        SystemClock.sleep(600)
        fun bitmap(button: MaterialButton, name: String): Bitmap {
            val bounds = main {
                val position = IntArray(2)
                button.getLocationOnScreen(position)
                Rect(position[0], position[1], position[0] + button.width, position[1] + button.height)
            }
            val screen = checkNotNull(instrumentation.uiAutomation.takeScreenshot())
            val image = Bitmap.createBitmap(screen, bounds.left, bounds.top, bounds.width(), bounds.height())
            screen.recycle()
            File(directory, "$name.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
            return image
        }
        fun alphaDifference(first: Bitmap, second: Bitmap): Int {
            fun ink(pixel: Int): Boolean = android.graphics.Color.red(pixel) < 220 &&
                android.graphics.Color.blue(pixel) < 220
            var count = 0
            for (y in 0 until first.height) for (x in 0 until first.width) {
                if (ink(first.getPixel(x, y)) != ink(second.getPixel(x, y))) count++
            }
            return count
        }
        fun press(button: MaterialButton, label: String): Int {
            main { button.isPressed = false }
            SystemClock.sleep(500)
            val rest = bitmap(button, "$label-rest")
            main { button.isPressed = true }
            var maximum = 0
            for (sample in 0..9) {
                SystemClock.sleep(40)
                maximum = maxOf(maximum, alphaDifference(rest, bitmap(button, "$label-press-$sample")))
            }
            main { button.isPressed = false }
            SystemClock.sleep(500)
            android.util.Log.i("ExpressiveShapeProbe", "$label alphaMaskChangedPixels=$maximum size=${rest.width}x${rest.height}")
            return maximum
        }
        for ((index, button) in buttons.withIndex()) {
            val label = listOf("independent-mdc", "independent-icon", "natively-text", "natively-icon")[index]
            android.util.Log.i("ExpressiveShapeProbe", main { "$label attached=${button.isAttachedToWindow} visible=${button.isShown} enabled=${button.isEnabled} bounds=${button.background.bounds} background=${button.background.javaClass.name} tint=${button.backgroundTintList} alpha=${button.alpha}" })
            val original = main { button.shapeAppearanceModel }
            val defaultMotion = press(button, "$label-default")
            if (index == 0) assertTrue("Untouched filled native default must actually animate", defaultMotion > 100)
            var callbacks = 0
            main { button.setOnClickListener { callbacks++ }; button.isFocusableInTouchMode = true; button.requestFocus() }
            for (cycle in 1..2) {
                main { button.shapeAppearanceModel = original.toBuilder().setAllCornerSizes(0f).build() }
                assertEquals("Explicit square shape remains square", 0, press(button, "$label-custom-$cycle"))
                main {
                    // Compare retaining the public default and constructing a fresh public template.
                    button.shapeAppearanceModel = if (cycle == 1) original else MaterialButton(button.context,
                        null, if (index == 0) com.google.android.material.R.attr.materialButtonStyle
                        else if (index == 1 || index == 3) com.google.android.material.R.attr.materialIconButtonFilledStyle
                        else androidx.appcompat.R.attr.borderlessButtonStyle).shapeAppearanceModel
                }
                press(button, "$label-cleared-$cycle")
                main {
                    assertSame(button, buttons[index])
                    android.util.Log.i("ExpressiveShapeProbe", "$label cycle=$cycle focusRetained=${button.hasFocus()}")
                    button.setOnClickListener { callbacks += 10 }; button.performClick()
                    button.isEnabled = false; assertFalse(button.isEnabled)
                    button.isEnabled = true; button.requestFocus()
                }
            }
            assertEquals(20, callbacks)
        }
        android.util.Log.i("ExpressiveShapeProbe", "same-mounted-control=true current-callbacks=20 per control; disabled=true; public-restore=static")
        // Evidence copying window, not production coordination.
        SystemClock.sleep(15000)
    }
}

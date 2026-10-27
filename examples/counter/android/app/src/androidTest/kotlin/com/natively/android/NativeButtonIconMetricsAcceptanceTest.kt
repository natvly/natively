package com.natively.android

import android.content.Intent
import android.graphics.Typeface
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.button.MaterialButton
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Requires lib/native_button_icon_metrics_acceptance.dart in the Runner. */
class NativeButtonIconMetricsAcceptanceTest {
    @Test fun nativeDefaultsOverrideClearAndThemesOnRetainedControls() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun descendants(view: View): List<View> = listOf(view) +
            if (view is ViewGroup) (0 until view.childCount).flatMap { descendants(view.getChildAt(it)) }
            else emptyList()
        fun views() = NativelyAndroidHost.shared.registry.values.flatMap { descendants(it) }.distinct()
        fun buttons() = views().filterIsInstance<MaterialButton>().filter { it.isShown }
        fun button(label: String) = buttons().single { it.text.toString() == label }
        fun await(message: String, check: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 12000
            while (!main(check) && SystemClock.uptimeMillis() < end) SystemClock.sleep(40)
            assertTrue(message, main(check))
        }
        fun status(mode: Int, calls: Int) = views().filterIsInstance<TextView>().any {
            it.text.toString() == "IconMetrics mode $mode calls $calls"
        }
        fun touch(label: String, pressed: (() -> Unit)? = null) {
            val point = main {
                val view = button(label)
                val rect = android.graphics.Rect()
                assertTrue("$label attached", view.getGlobalVisibleRect(rect))
                assertTrue("$label full hit region", rect.width() >= view.width - 1)
                rect.exactCenterX() to rect.exactCenterY()
            }
            val down = SystemClock.uptimeMillis()
            fun send(action: Int) {
                MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0).also {
                    it.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    try { instrumentation.sendPointerSync(it) } finally { it.recycle() }
                }
            }
            send(MotionEvent.ACTION_DOWN)
            try { SystemClock.sleep(120); pressed?.invoke() } finally { send(MotionEvent.ACTION_UP) }
        }
        fun night(dark: Boolean) {
            android.os.ParcelFileDescriptor.AutoCloseInputStream(instrumentation.uiAutomation
                .executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}")).use { it.readBytes() }
        }
        val original = instrumentation.targetContext.resources.configuration.uiMode and
            android.content.res.Configuration.UI_MODE_NIGHT_MASK
        try {
            night(false)
            instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            await("Real Dart/JNI fixture mounted") { buttons().any { it.text.toString() == "Continue" } }
            val labels = listOf("Lead", "Save", "Continue")
            val retained = main { labels.associateWith { button(it) } }
            val backgrounds = main { retained.mapValues { it.value.background } }
            var calls = 0
            for ((themeIndex, dark) in listOf(false, true, false).withIndex()) {
                night(dark)
                val reference = main {
                    MaterialButton(ContextThemeWrapper(instrumentation.targetContext,
                        if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                        else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar),
                        null, androidx.appcompat.R.attr.borderlessButtonStyle)
                }
                for (mode in 0..3) {
                    await("Typography and theme committed $dark/$mode") {
                        status(mode, calls) && labels.all {
                            val b = button(it)
                            b.typeface.weight == when (mode) { 1 -> 400; 2 -> 700; else -> (reference.typeface ?: Typeface.DEFAULT).weight } &&
                                kotlin.math.abs(b.textSize - if (mode == 3) 19 * b.resources.displayMetrics.density else reference.textSize) < 0.01f &&
                                b.currentTextColor == reference.currentTextColor &&
                                b.iconSize == when (mode) { 1 -> kotlin.math.ceil(30.0 * b.resources.displayMetrics.density).toInt(); 2 -> kotlin.math.ceil(36.0 * b.resources.displayMetrics.density).toInt(); else -> reference.iconSize } &&
                                b.iconPadding == reference.iconPadding
                        }
                    }
                    main {
                        for (label in labels) {
                            val b = button(label)
                            assertSame("Retained $label", retained[label], b)
                            assertSame("Native shape retained $label", backgrounds[label], b.background)
                            assertEquals((reference.typeface ?: Typeface.DEFAULT).isItalic, b.typeface.isItalic)
                            assertEquals("Native gap $label", reference.iconPadding, b.iconPadding)
                            android.util.Log.i("NativelyIconMetrics", "theme=$dark mode=$mode label=$label weight=${b.typeface.weight} textSize=${b.textSize} iconSize=${b.iconSize} gap=${b.iconPadding} retained=true")
                        }
                    }
                    for (label in labels) {
                        touch(label) { main { assertTrue("Native pressed $label", button(label).isPressed) } }
                        calls += if (mode == 2) 10 else 1
                        await("Current callback once $label") { status(mode, calls) }
                    }
                    touch("Toggle icon metrics enabled")
                    await("Disabled state") { labels.all { !button(it).isEnabled } }
                    touch("Continue")
                    main { assertTrue("Disabled callback absent", status(mode, calls)) }
                    touch("Toggle icon metrics enabled")
                    await("Enabled again") { labels.all { button(it).isEnabled } }
                    if (mode == 0 || mode == 2) {
                        instrumentation.waitForIdleSync()
                        SystemClock.sleep(400)
                        val image = instrumentation.uiAutomation.takeScreenshot()
                        java.io.File(instrumentation.targetContext.getExternalFilesDir(null),
                            "icon-metrics-$themeIndex-$mode.png").outputStream().use {
                            image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                        }
                        image.recycle()
                    }
                    touch("Next icon metrics")
                }
                await("Clear to current native default") {
                    status(0, calls) && labels.all { button(it).typeface.weight == (reference.typeface ?: Typeface.DEFAULT).weight }
                }
            }
            android.util.Log.i("NativelyIconMetrics", "PASS themes=3 cycles=3 controls=3 callbacks=$calls")
        } finally {
            night(original == android.content.res.Configuration.UI_MODE_NIGHT_YES)
        }
    }
}

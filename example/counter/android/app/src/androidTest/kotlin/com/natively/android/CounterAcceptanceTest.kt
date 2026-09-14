package com.natively.android

import android.app.Activity
import android.content.Intent
import android.os.SystemClock
import android.text.Layout
import android.graphics.Typeface
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.spike.spike_app.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

/** Runs the real Activity, Dart entrypoint, JNI bridge, and Android Views. */
class CounterAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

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
                    request.putDouble(width).putDouble(-1.0).putInt(0).putDouble(1.0).flip()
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
    fun nativeButtonUpdatesDartStateAndRetainsViews() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            awaitLabel("Count: 0")
            lateinit var root: View
            lateinit var label: TextView
            lateinit var button: Button
            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared
                root = host.registry.getValue(0)
                label = host.registry.getValue(1) as TextView
                button = host.registry.getValue(2) as Button
                assertEquals(3, host.registry.size)
                assertSame(host.rootView, root.parent)
                assertEquals("Increment", button.text.toString())
                // Independent expected geometry from the canonical Dart fixture.
                val density = activity.resources.displayMetrics.density.toDouble()
                assertEquals(200.0 * density, label.width.toDouble(), 0.5)
                assertEquals(50.0 * density, label.height.toDouble(), 0.5)
                assertEquals(70.0 * density, button.top.toDouble(), 0.5)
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
                    assertSame(label, host.registry[1])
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

    private fun awaitLabel(expected: String) {
        val deadline = SystemClock.uptimeMillis() + 30_000
        var actual: String? = null
        do {
            instrumentation.runOnMainSync {
                actual = (NativelyAndroidHost.shared.registry[1] as? TextView)?.text?.toString()
            }
            if (actual == expected) return
            SystemClock.sleep(50)
        } while (SystemClock.uptimeMillis() < deadline)
        fail("Timed out waiting for Dart/native round trip: expected '$expected', got '$actual'")
    }
}

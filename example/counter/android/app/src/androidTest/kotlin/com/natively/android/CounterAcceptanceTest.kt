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
                assertTrue(label.width > 0)
                assertTrue(label.height > 0)

                assertEquals(200.0 * density, button.width.toDouble(), 0.5)
                assertEquals(50.0 * density, button.height.toDouble(), 0.5)

                // Both Column children are cross-axis centred, and the whole
                // padded subtree is centred by the outer Center.
                assertEquals(
                    root.width / 2.0,
                    label.left + label.width / 2.0,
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
                    (button.top - label.bottom).toDouble(),
                    1.0
                )

                // Vertical Center placement can be derived from the actual
                // native root size plus the intrinsic label height.
                val paddedSubtreeHeightPx =
                    topPaddingPx + label.height + spacingPx + button.height
                val expectedLabelTop =
                    (root.height - paddedSubtreeHeightPx) / 2.0 + topPaddingPx
                assertEquals(expectedLabelTop, label.top.toDouble(), 1.0)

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

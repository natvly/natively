package com.natively.android

import android.text.Layout
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.TextView
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], manifest = Config.NONE, application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class TrailingParagraphTest {
    private fun request(text: String, width: Double, scale: Double, direction: Int, alignment: Int): ByteBuffer {
        val content = text.toByteArray(Charsets.UTF_8)
        val embedded = 45 + content.size
        val record = 20 + embedded
        return ByteBuffer.allocate(16 + record).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(0x4D54414E).putInt(24).putInt(1).putInt(record)
            putInt(record).putShort(5).putShort(0).putInt(embedded)
            putShort(content.size.toShort()).put(content)
            putDouble(16.0).putShort(0).put(0).putShort(0)
            putDouble(width).putDouble(-1.0).putInt(-1).putDouble(scale).putShort(0)
            putInt(alignment).putInt(direction)
            flip()
        }
    }

    @Test fun wireMatchesIndependentAllocatedTextViewAtAllDirectionsAndScales() {
        val context = RuntimeEnvironment.getApplication()
        val density = 2f
        var count = 0
        for (text in listOf("Yes", "Longer first line\nYes", "مرحبا بكم", "Hello مرحبا 123", "Garden 🌱", "Yes\n", "")) {
            for (width in listOf(120.0, 241.25)) for (scale in listOf(1.0, 1.6)) {
                for (direction in 0..1) for (alignment in -1..2) {
                    val request = request(text, width, scale, direction, alignment)
                    val response = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(100L, NativelyMeasurementHost.measureBatch(request, response, context, density))

                    // Native TextView independently provides the expected layout.
                    val display = TextView(context).apply {
                        setPadding(0, 0, 0, 0)
                        includeFontPadding = false
                        setTextSize(TypedValue.COMPLEX_UNIT_PX, (16 * scale * density).toFloat())
                        textDirection = if (direction == 0) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
                        layoutDirection = if (direction == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                        gravity = Gravity.TOP or when (alignment) {
                            0 -> Gravity.LEFT
                            1 -> Gravity.RIGHT
                            2 -> Gravity.CENTER_HORIZONTAL
                            else -> Gravity.START
                        }
                        breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                        hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                        this.text = text
                    }
                    val widthPx = Math.round(width * density).toInt()
                    display.measure(View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    display.layout(0, 0, widthPx, display.measuredHeight)
                    val layout = display.layout
                    val last = layout.lineCount - 1
                    assertEquals(display.measuredHeight / density.toDouble(), response.getDouble(36), 0.01)
                    assertEquals(layout.getLineBaseline(0) / density.toDouble(), response.getDouble(44), 0.01)
                    assertEquals(layout.getLineLeft(last) / density.toDouble(), response.getDouble(52), 0.01)
                    assertEquals(layout.getLineRight(last) / density.toDouble(), response.getDouble(60), 0.01)
                    assertEquals(layout.getLineTop(last) / density.toDouble(), response.getDouble(68), 0.01)
                    assertEquals(layout.getLineBottom(last) / density.toDouble(), response.getDouble(76), 0.01)
                    assertEquals(layout.getLineBaseline(last) / density.toDouble(), response.getDouble(84), 0.01)
                    assertEquals(layout.getParagraphDirection(last), response.getInt(92))
                    count++
                }
            }
        }
        assertEquals(224, count)
    }

    @Test fun malformedWrapperAndCanonicalFieldsFailClearly() {
        val context = RuntimeEnvironment.getApplication()
        val valid = request("Yes", 120.0, 1.0, 1, 0)
        fun status(): Long = NativelyMeasurementHost.measureBatch(valid.apply { position(0) },
            ByteBuffer.allocate(256), context, 2f)
        valid.putShort(22, 1)
        assertEquals(-12L, status())
        valid.putShort(22, 0)
        valid.putInt(valid.limit() - 4, 9)
        assertEquals(-12L, status())
    }
}

package com.natively.android

import android.text.Layout
import android.util.TypedValue
import android.view.View
import android.widget.TextView
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class TextFittingTest {
    @Test fun measuredTextFitsAnIndependentNativeTextView() {
        val context = android.view.ContextThemeWrapper(RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val fixtures = listOf(
            "Have you seen the new garden beds? 🌱",
            "Yes! Let’s make a planting plan.\nHerbs on one side, flowers on the other.",
            "Perfect 😊\nمرحبا بالحديقة — welcome to the garden!"
        )

        for (density in listOf(1f, 2f, 3f)) {
            for (text in fixtures) {
                val bytes = text.toByteArray()
                val request = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                request.position(16)
                request.putShort(bytes.size.toShort()).put(bytes)
                request.putDouble(16.0).putShort(400).put(0).putShort(0)
                request.putDouble(338.0).putDouble(-1.0).putInt(-1).putDouble(1.0)
                val length = request.position()
                request.putInt(0, NativelyMeasurementHost.REQUEST_MAGIC)
                request.putInt(4, 1).putInt(8, 1).putInt(12, length - 16)
                request.flip()
                val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, context, density))
                val width = response.getDouble(16)
                val height = response.getDouble(24)

                val native = TextView(context).apply {
                    setPadding(0, 0, 0, 0)
                    includeFontPadding = false
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    setTextSize(TypedValue.COMPLEX_UNIT_PX, 16 * density)
                    typeface = android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.NORMAL)
                    this.text = text
                }
                val widthPx = (width * density).roundToInt()
                native.measure(View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                native.layout(0, 0, widthPx, native.measuredHeight)
                println("TEXT_FIT density=$density width=$width height=$height nativeHeight=${native.measuredHeight / density} lines=${native.lineCount} spacing=${native.letterSpacing} text=$text")
                assertTrue("Native text must fit measured allocation: density=$density text=$text",
                    native.measuredHeight <= (height * density).roundToInt())
            }
        }
    }
}

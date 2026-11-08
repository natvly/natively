package com.natively.android

import android.text.Layout
import android.view.View
import android.widget.TextView
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class FrameTextFittingTest {
    @Test fun committedFramesMeasureNativeTextBeforeLayingItOut() {
        val context = RuntimeEnvironment.getApplication()
        val host = NativelyViewGroup(context)
        val text = "A retained native text view must wrap using its current allocation."
        val actual = TextView(context).apply {
            setPadding(0, 0, 0, 0)
            includeFontPadding = false
            breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
            this.text = text
        }
        val independent = TextView(context).apply {
            setPadding(0, 0, 0, 0)
            includeFontPadding = false
            breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
            this.text = text
        }
        host.addView(actual)

        for (width in listOf(120, 280, 160, 320)) {
            val widthSpec = View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY)
            val heightSpec = View.MeasureSpec.makeMeasureSpec(160, View.MeasureSpec.EXACTLY)
            independent.measure(widthSpec, heightSpec)
            independent.layout(0, 0, width, 160)

            host.setChildFrame(actual, 12, 18, width, 160)

            assertEquals(width, actual.measuredWidth)
            assertEquals(160, actual.measuredHeight)
            assertEquals(independent.layout.width, actual.layout.width)
            assertEquals(independent.lineCount, actual.lineCount)
            for (line in 0 until independent.lineCount) {
                assertEquals(independent.layout.getLineEnd(line), actual.layout.getLineEnd(line))
            }
            assertEquals(12, actual.left)
            assertEquals(18, actual.top)
        }
    }
}

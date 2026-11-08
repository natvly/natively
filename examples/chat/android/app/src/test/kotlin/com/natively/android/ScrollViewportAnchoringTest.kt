package com.natively.android

import android.view.View
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class ScrollViewportAnchoringTest {
    private fun resize(scroll: NativelyScrollView, height: Int) {
        scroll.measure(
            View.MeasureSpec.makeMeasureSpec(880, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        scroll.layout(0, 0, 880, height)
    }

    @Test
    fun historyRetainsPhysicalPositionAndPublishesLogicalPosition() {
        for (direction in listOf(0, 1)) {
            val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
                density = 2f
                isReverse = true
                logicalTextDirection = direction
                contentWidth = 440.0
                contentHeight = 1062.0
            }
            resize(scroll, 1738)
            scroll.jumpTo(136.0, false)
            assertEquals(114, scroll.scrollY)

            var observed = -1.0
            scroll.onScroll = { observed = it }
            scroll.beginHostBatchUpdate()
            resize(scroll, 1112)
            scroll.endHostBatchUpdate(true)

            assertEquals(114, scroll.scrollY)
            assertEquals(449.0, scroll.currentLogical, 0.001)
            assertEquals(449.0, observed, 0.001)

            scroll.beginHostBatchUpdate()
            resize(scroll, 1738)
            scroll.endHostBatchUpdate(true)
            assertEquals(114, scroll.scrollY)
            assertEquals(136.0, scroll.currentLogical, 0.001)
        }
    }

    @Test
    fun newestFollowsEndAndHistoryClampsAtPhysicalEnd() {
        val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
            density = 2f
            isReverse = true
            contentWidth = 440.0
            contentHeight = 1062.0
        }
        resize(scroll, 1738)
        scroll.jumpTo(0.0, false)

        scroll.beginHostBatchUpdate()
        resize(scroll, 1112)
        scroll.endHostBatchUpdate(true)
        assertEquals(1012, scroll.scrollY)
        assertEquals(0.0, scroll.currentLogical, 0.001)

        scroll.jumpTo(100.0, false)
        scroll.beginHostBatchUpdate()
        resize(scroll, 1738)
        scroll.endHostBatchUpdate(true)
        assertEquals(386, scroll.scrollY)
        assertEquals(0.0, scroll.currentLogical, 0.001)
    }

    @Test
    fun standaloneResizesRetainReaderAcrossReversalAndDensityRounding() {
        val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
            density = 2.5f
            isReverse = true
            contentWidth = 352.0
            contentHeight = 1062.0
        }
        resize(scroll, 2173)
        scroll.jumpTo(136.0, false)
        val physical = scroll.scrollY

        for (height in listOf(1390, 1750, 1525, 2000, 2173, 1390)) {
            resize(scroll, height)
            assertEquals(physical, scroll.scrollY)
            assertEquals((2655 - height - physical) / 2.5, scroll.currentLogical, 0.001)
        }
    }

    @Test
    fun commandsCorrectionsAndContentChangesKeepTheirPrecedence() {
        for (change in 0..4) {
            val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
                density = 2f
                isReverse = true
                contentWidth = 440.0
                contentHeight = 1062.0
            }
            resize(scroll, 1738)
            scroll.jumpTo(136.0, false)
            scroll.beginHostBatchUpdate()
            resize(scroll, 1112)

            when (change) {
                0 -> scroll.jumpTo(20.0, false)
                1 -> scroll.correctOffset(10.0)
                2 -> scroll.contentHeight = 1162.0
                3 -> scroll.isReverse = false
                4 -> scroll.logicalTextDirection = 0
            }
            scroll.endHostBatchUpdate(true)

            val logical = when (change) {
                0 -> 20.0
                1 -> 146.0
                else -> 136.0
            }
            val maximum = if (change == 2) 1212 else 1012
            assertEquals(logical, scroll.currentLogical, 0.001)
            assertEquals(if (change == 3) (logical * 2).toInt() else maximum - (logical * 2).toInt(), scroll.scrollY)
        }
    }

    @Test
    fun activeNativeFlingKeepsPhysicalPositionInsteadOfSnapshot() {
        val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
            density = 2f
            isReverse = true
            contentWidth = 440.0
            contentHeight = 1062.0
        }
        resize(scroll, 1738)
        scroll.jumpTo(136.0, false)

        // Exercise the existing native fling owner without running its clock.
        val field = NativelyScrollView::class.java.getDeclaredField("scroller")
        field.isAccessible = true
        val fling = field.get(scroll) as android.widget.OverScroller
        fling.fling(0, 114, 0, 500, 0, 0, 0, 1012)
        scroll.beginHostBatchUpdate()
        resize(scroll, 1112)
        scroll.scrollTo(0, 220)
        scroll.currentLogical = 999.0
        scroll.endHostBatchUpdate(true)

        assertEquals(220, scroll.scrollY)
        assertEquals(396.0, scroll.currentLogical, 0.001)
        assertEquals(false, fling.isFinished)
    }
}

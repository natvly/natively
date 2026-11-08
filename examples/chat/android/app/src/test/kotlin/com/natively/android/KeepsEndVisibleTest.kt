package com.natively.android

import android.view.View
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * ADR-0049 keepsEndVisible on Android. Expected offsets are reasoned from
 * geometry at density 2: end px = content * 2 - viewport px.
 */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class KeepsEndVisibleTest {
    private fun resize(scroll: NativelyScrollView, height: Int) {
        scroll.measure(
            View.MeasureSpec.makeMeasureSpec(880, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        scroll.layout(0, 0, 880, height)
    }

    private fun atEnd(keeps: Boolean = true): NativelyScrollView {
        val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
            density = 2f
            keepsEndVisible = keeps
            contentWidth = 440.0
            contentHeight = 1062.0
        }
        resize(scroll, 1738)
        scroll.jumpTo(193.0, false)
        assertEquals(386, scroll.scrollY)
        return scroll
    }

    @Test
    fun followsViewportResizeAtEnd() {
        val scroll = atEnd()
        var observed = -1.0
        scroll.onScroll = { observed = it }

        resize(scroll, 1112)
        assertEquals(1012, scroll.scrollY)
        assertEquals(506.0, scroll.currentLogical, 0.001)
        assertEquals(506.0, observed, 0.001)

        resize(scroll, 1738)
        assertEquals(386, scroll.scrollY)
    }

    @Test
    fun followsAppendedAndRemovedContentInBatch() {
        val scroll = atEnd()

        scroll.beginHostBatchUpdate()
        scroll.contentHeight = 1162.0
        scroll.endHostBatchUpdate(true)
        assertEquals(586, scroll.scrollY)

        scroll.beginHostBatchUpdate()
        scroll.contentHeight = 1000.0
        scroll.endHostBatchUpdate(true)
        assertEquals(262, scroll.scrollY)
    }

    @Test
    fun leavesReaderAwayFromEnd() {
        val scroll = atEnd()
        scroll.jumpTo(100.0, false)

        resize(scroll, 1112)
        assertEquals(200, scroll.scrollY)

        scroll.beginHostBatchUpdate()
        scroll.contentHeight = 1162.0
        scroll.endHostBatchUpdate(true)
        assertEquals(200, scroll.scrollY)
    }

    @Test
    fun offKeepsForwardOffset() {
        val scroll = atEnd(keeps = false)

        resize(scroll, 1112)
        assertEquals(386, scroll.scrollY)
    }

    /**
     * Regression from the Pixel 9 Pro Fold chat (density 2.4375): the native end
     * comes from whole pixels (405 px = 166.15) while Dart's prepared edge is
     * unrounded (165.85). A sub-pixel gap must still reach the end.
     */
    @Test
    fun subPixelPreparedGapStillReachesEnd() {
        val scroll = NativelyScrollView(RuntimeEnvironment.getApplication()).apply {
            density = 2.4375f
            keepsEndVisible = true
            contentWidth = 440.0
            contentHeight = 548.7179487179487
        }
        resize(scroll, 1577)
        assertEquals(0, scroll.scrollY)

        scroll.preparedScrollMax = 165.8461538461538
        resize(scroll, 933)
        assertEquals(405, scroll.scrollY)
    }

    /** While its own prepared move is pending, the rule keeps following. */
    @Test
    fun keepsFollowingWhileOwnPreparedMoveIsPending() {
        val scroll = atEnd()
        scroll.preparedScrollMax = 250.0

        resize(scroll, 1112)
        assertEquals(500, scroll.scrollY)

        resize(scroll, 1000)
        assertEquals(500, scroll.scrollY)

        scroll.preparedScrollMax = Double.MAX_VALUE
        resize(scroll, 1040)
        assertEquals(scroll.maxScrollY, scroll.scrollY)
        assertEquals(1084, scroll.scrollY)
    }

    @Test
    fun explicitCommandWinsInSameBatch() {
        val scroll = atEnd()

        scroll.beginHostBatchUpdate()
        scroll.contentHeight = 1162.0
        scroll.jumpTo(50.0, false)
        scroll.endHostBatchUpdate(true)
        assertEquals(100, scroll.scrollY)
    }
}

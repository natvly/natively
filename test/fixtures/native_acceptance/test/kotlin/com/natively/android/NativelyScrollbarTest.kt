package com.natively.android

import android.content.Context
import android.view.View
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyScrollbarTest {
    private lateinit var context: Context

    private fun scrollMetric(view: NativelyScrollView, methodName: String): Int {
        val method = NativelyScrollView::class.java.getDeclaredMethod(methodName)
        method.isAccessible = true
        return method.invoke(view) as Int
    }

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
    }

    @Test
    fun nativeScrollbarsAreHiddenByDefaultAndFollowActiveAxisWhenEnabled() {
        val scrollView = NativelyScrollView(context)

        assertFalse(scrollView.scrollbarVisible)
        assertFalse(scrollView.isVerticalScrollBarEnabled)
        assertFalse(scrollView.isHorizontalScrollBarEnabled)
        // NativelyScrollView is created with Android's scrollViewStyle so the
        // platform scrollbar cache/drawable exists even though the public
        // Scrollbar wrapper keeps it disabled until opted in.
        assertTrue(scrollView.verticalScrollbarWidth > 0)

        scrollView.scrollbarVisible = true
        assertTrue(scrollView.isVerticalScrollBarEnabled)
        assertFalse(scrollView.isHorizontalScrollBarEnabled)

        scrollView.scrollDirection = 1
        assertFalse(scrollView.isVerticalScrollBarEnabled)
        assertTrue(scrollView.isHorizontalScrollBarEnabled)

        scrollView.scrollbarVisible = false
        assertFalse(scrollView.isVerticalScrollBarEnabled)
        assertFalse(scrollView.isHorizontalScrollBarEnabled)
    }

    @Test
    fun nativeScrollbarMetricsReflectDartOwnedContentExtent() {
        val scrollView = NativelyScrollView(context).apply {
            density = 2.0f
            contentWidth = 390.0
            contentHeight = 2000.0
            measure(
                View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(1600, View.MeasureSpec.EXACTLY),
            )
            layout(0, 0, 780, 1600)
        }

        assertTrue(scrollMetric(scrollView, "computeVerticalScrollRange") > scrollMetric(scrollView, "computeVerticalScrollExtent"))
        scrollView.scrollTo(0, 400)
        assertTrue(scrollMetric(scrollView, "computeVerticalScrollOffset") > 0)

        scrollView.scrollDirection = 1
        scrollView.contentWidth = 1200.0
        scrollView.measure(
            View.MeasureSpec.makeMeasureSpec(780, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(1600, View.MeasureSpec.EXACTLY),
        )
        scrollView.layout(0, 0, 780, 1600)
        assertTrue(scrollMetric(scrollView, "computeHorizontalScrollRange") > scrollMetric(scrollView, "computeHorizontalScrollExtent"))
        scrollView.scrollTo(400, 0)
        assertTrue(scrollMetric(scrollView, "computeHorizontalScrollOffset") > 0)
    }

    @Test
    fun lastPreparedPixelFollowsTheEndThroughViewportResize() {
        val scrollView = NativelyScrollView(context).apply {
            keepsEndVisible = true
            density = 1.0f
            contentWidth = 100.0
            contentHeight = 200.75
            preparedScrollMax = 100.75
            layoutViewport(100)
        }
        scrollView.scrollTo(0, 101)
        assertEquals(101, scrollView.scrollY)

        scrollView.beginHostBatchUpdate()
        scrollView.preparedScrollMax = 120.75
        scrollView.layoutViewport(80)
        scrollView.endHostBatchUpdate(applyOffset = true)

        assertEquals(121, scrollView.scrollY)
    }

    @Test
    fun unpreparedTerminalPixelWaitsUntilTheRangeCoversIt() {
        val physicalDensity = 2.4375
        val scrollView = NativelyScrollView(context).apply {
            density = physicalDensity.toFloat()
            scrollDirection = 1
            logicalTextDirection = 1
            contentWidth = 200.75 / physicalDensity
            contentHeight = 100.0 / physicalDensity
            preparedScrollMax = 100.4 / physicalDensity
            layoutViewport(height = 100)
        }
        scrollView.scrollTo(101, 0)
        assertEquals(100, scrollView.scrollX)

        scrollView.beginHostBatchUpdate()
        scrollView.preparedScrollMax = 100.75 / physicalDensity
        scrollView.endHostBatchUpdate(applyOffset = true)

        assertEquals(101, scrollView.scrollX)
    }

    private fun NativelyScrollView.layoutViewport(height: Int) {
        measure(
            View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        layout(0, 0, 100, height)
    }
}

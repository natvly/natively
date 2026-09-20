package com.natively.android

import android.content.Context
import android.view.View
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
}

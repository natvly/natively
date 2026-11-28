package com.natively.android

import android.content.Context
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import androidx.core.view.NestedScrollingParent3
import androidx.core.view.ViewCompat
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLooper
import java.util.concurrent.TimeUnit

/**
 * ADR-0042 stage 2: the scroll view's side of Android's nested-scrolling
 * contract. The fake parent stands in for MDC's AppBarLayout: it consumes the
 * first [collapseRange] px of upward scroll before the list, and expands from
 * whatever downward scroll the list leaves unconsumed.
 */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyNestedScrollTest {
    private lateinit var context: Context

    private class FakeCollapsingParent(context: Context, var collapseRange: Int) :
        FrameLayout(context), NestedScrollingParent3 {
        var collapsed = 0
        val started = mutableListOf<Int>()
        val stopped = mutableListOf<Int>()
        val unconsumed = mutableListOf<Pair<Int, Int>>()
        val preFlings = mutableListOf<Float>()
        val flings = mutableListOf<Float>()
        var takesWholeFling = false

        override fun onNestedPreFling(target: View, velocityX: Float, velocityY: Float): Boolean {
            preFlings += velocityY
            return takesWholeFling
        }

        override fun onNestedFling(target: View, velocityX: Float, velocityY: Float, consumed: Boolean): Boolean {
            flings += velocityY
            return false
        }

        override fun onStartNestedScroll(child: View, target: View, axes: Int, type: Int): Boolean {
            val vertical = axes and ViewCompat.SCROLL_AXIS_VERTICAL != 0
            if (vertical) started += type
            return vertical
        }

        override fun onNestedScrollAccepted(child: View, target: View, axes: Int, type: Int) {}

        override fun onStopNestedScroll(target: View, type: Int) {
            stopped += type
        }

        override fun onNestedPreScroll(target: View, dx: Int, dy: Int, consumed: IntArray, type: Int) {
            if (dy > 0) {
                val take = minOf(dy, collapseRange - collapsed)
                collapsed += take
                consumed[1] = take
            }
        }

        override fun onNestedScroll(
            target: View, dxConsumed: Int, dyConsumed: Int,
            dxUnconsumed: Int, dyUnconsumed: Int, type: Int, consumed: IntArray
        ) {
            if (dyUnconsumed != 0) unconsumed += dyUnconsumed to type
            if (dyUnconsumed < 0) {
                val give = maxOf(dyUnconsumed, -collapsed)
                collapsed += give
                consumed[1] = give
            }
        }

        override fun onNestedScroll(
            target: View, dxConsumed: Int, dyConsumed: Int,
            dxUnconsumed: Int, dyUnconsumed: Int, type: Int
        ) = onNestedScroll(target, dxConsumed, dyConsumed, dxUnconsumed, dyUnconsumed, type, IntArray(2))
    }

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
    }

    private fun scrollInParent(
        nested: Boolean,
        direction: Int = 0
    ): Pair<FakeCollapsingParent, NativelyScrollView> {
        val parent = FakeCollapsingParent(context, collapseRange = 30)
        val scroll = NativelyScrollView(context).apply {
            density = 1.0f
            scrollDirection = direction
            contentWidth = if (direction == 0) 100.0 else 1000.0
            contentHeight = if (direction == 0) 1000.0 else 200.0
            isNestedScrollingEnabled = nested
        }
        parent.addView(scroll, FrameLayout.LayoutParams(100, 200))
        parent.measure(
            View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY)
        )
        parent.layout(0, 0, 100, 200)
        return parent to scroll
    }

    /** Down, one move of [deltaY] (positive = finger up), then [end]. */
    /** Each gesture starts after the previous one, as real input does. */
    private fun nextGesture() = ShadowLooper.idleMainLooper(1, TimeUnit.SECONDS)

    private val slop get() = android.view.ViewConfiguration.get(context).scaledTouchSlop

    private fun drag(scroll: NativelyScrollView, deltaY: Float, end: Int = MotionEvent.ACTION_UP) {
        nextGesture()
        val t = SystemClock.uptimeMillis()
        val events = listOf(
            MotionEvent.obtain(t, t, MotionEvent.ACTION_DOWN, 50f, 150f, 0),
            MotionEvent.obtain(t, t + 400, MotionEvent.ACTION_MOVE, 50f, 150f - deltaY, 0),
            // A late, motionless release: no fling.
            MotionEvent.obtain(t, t + 900, end, 50f, 150f - deltaY, 0)
        )
        try {
            events.forEach { scroll.dispatchTouchEvent(it) }
        } finally {
            events.forEach { it.recycle() }
        }
    }

    /** A fast release: [distance] px in 25 ms (positive = finger up). */
    private fun fling(scroll: NativelyScrollView, distance: Float) {
        nextGesture()
        val t = SystemClock.uptimeMillis()
        val events = listOf(
            MotionEvent.obtain(t, t, MotionEvent.ACTION_DOWN, 50f, 150f, 0),
            MotionEvent.obtain(t, t + 10, MotionEvent.ACTION_MOVE, 50f, 150f - distance * 0.4f, 0),
            MotionEvent.obtain(t, t + 20, MotionEvent.ACTION_MOVE, 50f, 150f - distance * 0.8f, 0),
            MotionEvent.obtain(t, t + 25, MotionEvent.ACTION_UP, 50f, 150f - distance, 0)
        )
        try {
            events.forEach { scroll.dispatchTouchEvent(it) }
        } finally {
            events.forEach { it.recycle() }
        }
    }

    /** Runs the scroller's animation frames until it settles or [frames] elapse. */
    private fun animate(scroll: NativelyScrollView, frames: Int = 400) {
        repeat(frames) {
            ShadowLooper.idleMainLooper(16, TimeUnit.MILLISECONDS)
            scroll.computeScroll()
        }
    }

    private fun pagerInVerticalScroll(): Pair<NativelyScrollView, NativelyScrollView> {
        val outer = NativelyScrollView(context).apply {
            density = 1f
            contentWidth = 300.0
            contentHeight = 900.0
        }
        val pager = NativelyScrollView(context).apply {
            density = 1f
            scrollDirection = 1
            pageSnapping = true
            contentWidth = 900.0
            contentHeight = 260.0
            layoutParams = NativelyViewGroup.LayoutParams(width = 300, height = 260)
        }
        outer.insertContentChild(pager, 0)
        outer.measure(
            View.MeasureSpec.makeMeasureSpec(300, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(320, View.MeasureSpec.EXACTLY),
        )
        outer.layout(0, 0, 300, 320)
        return outer to pager
    }

    private fun sendTouch(
        target: View, downTime: Long, elapsed: Long, action: Int, x: Float, y: Float,
    ) {
        val delay = downTime + elapsed - SystemClock.uptimeMillis()
        if (delay > 0) ShadowLooper.idleMainLooper(delay, TimeUnit.MILLISECONDS)
        val event = MotionEvent.obtain(downTime, downTime + elapsed, action, x, y, 0)
        try {
            assertTrue(target.dispatchTouchEvent(event))
        } finally {
            event.recycle()
        }
    }

    @Test
    fun pagerKeepsAcceptedDragThroughVerticalDriftAndIntentionalReversal() {
        for (direction in listOf(1, -1)) {
            nextGesture()
            val (outer, pager) = pagerInVerticalScroll()
            val start = if (direction == 1) 0 else 300
            pager.scrollTo(start, 0)
            val down = SystemClock.uptimeMillis()
            fun send(elapsed: Long, action: Int, x: Float, y: Float) {
                sendTouch(outer, down, elapsed, action, if (direction == 1) x else 300f - x, y)
            }
            fun checkTravel(distance: Int) {
                assertEquals(start + direction * (distance - slop), pager.scrollX)
                assertEquals(0, outer.scrollY)
            }

            send(0, MotionEvent.ACTION_DOWN, 260f, 210f)
            send(50, MotionEvent.ACTION_MOVE, 210f, 210f)
            checkTravel(50)
            send(100, MotionEvent.ACTION_MOVE, 190f, 170f)
            checkTravel(70)
            animate(pager, frames = 36)
            checkTravel(70)

            send(700, MotionEvent.ACTION_MOVE, 60f, 160f)
            checkTravel(200)
            send(750, MotionEvent.ACTION_MOVE, 128f, 175f)
            checkTravel(132)
            send(800, MotionEvent.ACTION_MOVE, 50f, 175f)
            checkTravel(210)
            animate(pager, frames = 36)
            checkTravel(210)
            send(1400, MotionEvent.ACTION_MOVE, 50f, 175f)
            send(1500, MotionEvent.ACTION_MOVE, 50f, 175f)
            checkTravel(210)
            send(1650, MotionEvent.ACTION_UP, 50f, 175f)
            animate(pager)
            assertEquals(start + direction * 300, pager.scrollX)
        }
    }

    @Test
    fun verticalFirstDiagonalStillDragsTheOuterScroll() {
        val (outer, pager) = pagerInVerticalScroll()
        val down = SystemClock.uptimeMillis()
        sendTouch(outer, down, 0, MotionEvent.ACTION_DOWN, 210f, 210f)
        sendTouch(outer, down, 50, MotionEvent.ACTION_MOVE, 205f, 170f)
        sendTouch(outer, down, 100, MotionEvent.ACTION_MOVE, 145f, 110f)
        sendTouch(outer, down, 650, MotionEvent.ACTION_UP, 145f, 110f)

        assertEquals(60, outer.scrollY)
        assertEquals(0, pager.scrollX)
    }

    @Test
    fun nestedScrollingIsOffByDefault() {
        assertEquals(false, NativelyScrollView(context).isNestedScrollingEnabled)
    }

    @Test
    fun flingIsOfferedFirstThenSharedAsNonTouchScroll() {
        val (parent, scroll) = scrollInParent(nested = true)
        fling(scroll, 100f)
        assertEquals(1, parent.preFlings.size)
        assertEquals(1, parent.flings.size)
        assertTrue("Fling velocity scrolls content down", parent.preFlings.single() > 0f)
        assertTrue(ViewCompat.TYPE_NON_TOUCH in parent.started)
        animate(scroll)
        assertEquals(30, parent.collapsed)
        assertTrue("List consumes the rest of the fling", scroll.scrollY > 100 - 30)
        assertTrue(ViewCompat.TYPE_NON_TOUCH in parent.stopped)
    }

    // ADR-0018: a host correction during a fling shifts the content without
    // changing the fling's remaining travel. Expected travel is a control fling.
    @Test
    fun aCorrectionMidFlingKeepsTheFlingTravel() {
        for (nested in listOf(false, true)) {
            fun flung(correct: Boolean): Int {
                val (_, scroll) = scrollInParent(nested = nested)
                scroll.contentHeight = 100000.0
                scroll.scrollTo(0, 50000)
                fling(scroll, 100f)
                val start = scroll.scrollY
                animate(scroll, frames = 3)
                if (correct) {
                    scroll.beginHostBatchUpdate()
                    scroll.correctOffset(112.0)
                    scroll.endHostBatchUpdate(applyOffset = false)
                }
                animate(scroll)
                return scroll.scrollY - start - if (correct) 112 else 0
            }
            val control = flung(correct = false)
            assertTrue("The control fling travels", control > 100)
            assertEquals("nested=$nested", control, flung(correct = true))
        }
    }

    // ADR-0018: a correction during an active drag shifts the content once;
    // the rest of the drag keeps following the finger from the new position.
    @Test
    fun aCorrectionMidDragKeepsFollowingTheFinger() {
        for (nested in listOf(false, true)) {
            val (_, scroll) = scrollInParent(nested = nested)
            scroll.contentHeight = 100000.0
            scroll.scrollTo(0, 50000)
            nextGesture()
            val t = SystemClock.uptimeMillis()
            fun send(action: Int, y: Float, dt: Long) {
                val event = MotionEvent.obtain(t, t + dt, action, 50f, y, 0)
                try { scroll.dispatchTouchEvent(event) } finally { event.recycle() }
            }
            send(MotionEvent.ACTION_DOWN, 180f, 0)
            send(MotionEvent.ACTION_MOVE, 180f - slop - 40f, 400)
            // A nesting parent collapses its 30 px first.
            val collapsed = if (nested) 30 else 0
            assertEquals("nested=$nested", 50000 + 40 - collapsed, scroll.scrollY)
            scroll.beginHostBatchUpdate()
            scroll.correctOffset(112.0)
            scroll.endHostBatchUpdate(applyOffset = false)
            send(MotionEvent.ACTION_MOVE, 180f - slop - 70f, 800)
            assertEquals("nested=$nested", 50000 + 40 - collapsed + 112 + 30, scroll.scrollY)
            send(MotionEvent.ACTION_UP, 180f - slop - 70f, 1600)
        }
    }

    @Test
    fun parentCanTakeTheWholeFling() {
        val (parent, scroll) = scrollInParent(nested = true)
        parent.takesWholeFling = true
        fling(scroll, 100f)
        assertTrue(parent.flings.isEmpty())
        assertTrue(ViewCompat.TYPE_NON_TOUCH !in parent.started)
        val afterDrag = scroll.scrollY
        animate(scroll)
        assertEquals(afterDrag, scroll.scrollY)
    }

    @Test
    fun downwardFlingExpandsTheParentWithItsRemainder() {
        val (parent, scroll) = scrollInParent(nested = true)
        drag(scroll, 100f)
        assertEquals(30, parent.collapsed)
        fling(scroll, -100f)
        animate(scroll)
        assertEquals(0, scroll.scrollY)
        assertEquals(0, parent.collapsed)
        assertTrue(parent.unconsumed.any { it.first < 0 && it.second == ViewCompat.TYPE_NON_TOUCH })
    }

    @Test
    fun touchInterruptsAFlingAndStartsATouchPhase() {
        val (parent, scroll) = scrollInParent(nested = true)
        fling(scroll, 100f)
        animate(scroll, frames = 2)
        parent.started.clear()
        parent.stopped.clear()
        val t = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(t, t, MotionEvent.ACTION_DOWN, 50f, 150f, 0)
        try {
            scroll.dispatchTouchEvent(down)
        } finally {
            down.recycle()
        }
        assertTrue(ViewCompat.TYPE_NON_TOUCH in parent.stopped)
        assertEquals(setOf(ViewCompat.TYPE_TOUCH), parent.started.toSet())
        val held = scroll.scrollY
        animate(scroll, frames = 20)
        assertEquals("The interrupted fling no longer moves content", held, scroll.scrollY)
    }

    @Test
    fun disabledByDefaultAndScrollsWithoutAParent() {
        val (parent, scroll) = scrollInParent(nested = false)
        drag(scroll, 100f)
        // Android's rule: content moves by the travel past the touch slop.
        assertEquals(100 - slop, scroll.scrollY)
        assertTrue(parent.started.isEmpty())
        assertEquals(0, parent.collapsed)
    }

    @Test
    fun contentStaysStillWithinTheTouchSlop() {
        val (_, scroll) = scrollInParent(nested = false)
        drag(scroll, slop.toFloat())
        assertEquals("No movement within the slop", 0, scroll.scrollY)
    }

    @Test
    fun parentConsumesUpwardScrollBeforeTheList() {
        val (parent, scroll) = scrollInParent(nested = true)
        drag(scroll, 100f)
        assertEquals(30, parent.collapsed)
        assertEquals(70 - slop, scroll.scrollY)
        // View.dispatchTouchEvent defensively stops on ACTION_DOWN, so the parent
        // may see the touch phase restart; the contract is that it ends stopped.
        assertEquals(setOf(ViewCompat.TYPE_TOUCH), parent.started.toSet())
        assertEquals(ViewCompat.TYPE_TOUCH, parent.stopped.last())
    }

    @Test
    fun listReturnsFirstThenParentExpandsFromTheRemainder() {
        val (parent, scroll) = scrollInParent(nested = true)
        drag(scroll, 100f)
        drag(scroll, -100f)
        assertEquals(0, scroll.scrollY)
        assertEquals(listOf(-30 to ViewCompat.TYPE_TOUCH), parent.unconsumed)
        assertEquals(0, parent.collapsed)
    }

    @Test
    fun cancelEndsTheTouchPhase() {
        val (parent, scroll) = scrollInParent(nested = true)
        drag(scroll, 10f, end = MotionEvent.ACTION_CANCEL)
        assertEquals(ViewCompat.TYPE_TOUCH, parent.stopped.last())
        assertEquals(parent.started.count { it == ViewCompat.TYPE_TOUCH },
            parent.stopped.count { it == ViewCompat.TYPE_TOUCH })
    }

    @Test
    fun disablingStopsTheNestedPhase() {
        val (parent, scroll) = scrollInParent(nested = true)
        val t = SystemClock.uptimeMillis()
        val down = MotionEvent.obtain(t, t, MotionEvent.ACTION_DOWN, 50f, 150f, 0)
        try {
            scroll.dispatchTouchEvent(down)
            parent.stopped.clear()
            scroll.isNestedScrollingEnabled = false
            assertEquals(listOf(ViewCompat.TYPE_TOUCH), parent.stopped)
        } finally {
            down.recycle()
        }
    }

    @Test
    fun horizontalScrollViewsDoNotDispatchVerticalNesting() {
        val (parent, scroll) = scrollInParent(nested = true, direction = 1)
        drag(scroll, 100f)
        assertTrue(parent.started.isEmpty())
    }
}

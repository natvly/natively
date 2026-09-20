package com.natively.android

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.VelocityTracker
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.view.animation.Interpolator
import android.view.animation.LinearInterpolator
import android.view.animation.PathInterpolator
import android.widget.OverScroller
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Android native scrolling host for Natively.
 *
 * Architectural Invariants:
 * - Dart owns structural child geometry and scrollable content extent.
 * - Platform owns touch gestures, active scrolling, momentum, and viewport clipping.
 * - Active physical scrolling inside the current lazy safe window causes zero Dart
 *   rebuilds/layout passes and zero native mutations. Crossing a lazy cache
 *   boundary may schedule one coalesced structural range update.
 * - Content children are hosted inside an inner [NativelyViewGroup] content container.
 */
class NativelyScrollView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = android.R.attr.scrollViewStyle
) : ViewGroup(context, attrs, defStyleAttr) {

    val contentContainer: NativelyViewGroup = NativelyViewGroup(context)

    /**
     * Density used at the native host boundary when converting Dart logical
     * coordinates to Android device pixels. The host sets this from its
     * authoritative density value when the scroll view is created.
     */
    var density: Float = context.resources.displayMetrics.density
        set(value) {
            require(value > 0f) { "Density must be positive: $value" }
            if (field != value) {
                field = value
                requestLayout()
            }
        }

    var currentLogical: Double = 0.0

    var scrollDirection: Int = 0 // 0 = vertical, 1 = horizontal
        set(value) {
            if (field != value) {
                field = value
                updateScrollBarVisibility()
                requestLayout()
            }
        }

    var scrollbarVisible: Boolean = false
        set(value) {
            if (field != value) {
                field = value
                updateScrollBarVisibility()
            }
        }

    private fun updateScrollBarVisibility() {
        isVerticalScrollBarEnabled = scrollbarVisible && scrollDirection == 0
        isHorizontalScrollBarEnabled = scrollbarVisible && scrollDirection == 1
    }

    var isReverse: Boolean = false
        set(value) {
            if (field != value) {
                field = value
                requestLayout()
            }
        }

    var logicalTextDirection: Int = 1 // 1 = ltr, 0 = rtl
        set(value) {
            if (field != value) {
                field = value
                requestLayout()
            }
        }

    var contentWidth: Double = 0.0
        set(value) {
            if (field != value) {
                field = value
                requestLayout()
            }
        }

    var contentHeight: Double = 0.0
        set(value) {
            if (field != value) {
                field = value
                requestLayout()
            }
        }

    /** Logical scroll offsets fully backed by currently committed Dart children. */
    var preparedScrollMin: Double = 0.0
    var preparedScrollMax: Double = Double.MAX_VALUE
    private var pendingPreparedLogicalOffset: Double? = null

    var isScrollEnabled: Boolean = true

    var onScroll: ((Double) -> Unit)? = null
    var onScrollAnimationEnd: ((Double) -> Unit)? = null
    var activeAnimator: ValueAnimator? = null

    fun cancelActiveAnimation(interruptedByUser: Boolean = false) {
        val anim = activeAnimator ?: return
        val interruptedOffset = currentLogicalOffset()
        currentLogical = interruptedOffset
        activeAnimator = null
        anim.cancel()
        if (interruptedByUser) {
            dispatchScrollAnimationEnd(interruptedOffset)
        }
    }

    private fun getInterpolatorForCurve(curveId: Int): Interpolator {
        return when (curveId) {
            0 -> LinearInterpolator()
            1 -> PathInterpolator(0.25f, 0.1f, 0.25f, 1.0f) // ease
            2 -> PathInterpolator(0.42f, 0.0f, 1.0f, 1.0f) // easeIn
            3 -> PathInterpolator(0.0f, 0.0f, 0.58f, 1.0f) // easeOut
            4 -> PathInterpolator(0.42f, 0.0f, 0.58f, 1.0f) // easeInOut
            else -> LinearInterpolator()
        }
    }

    private val scroller = OverScroller(context)
    private val viewConfig = ViewConfiguration.get(context)
    private val touchSlop = viewConfig.scaledTouchSlop
    private val minFlingVelocity = viewConfig.scaledMinimumFlingVelocity
    private val maxFlingVelocity = viewConfig.scaledMaximumFlingVelocity
    private var velocityTracker: VelocityTracker? = null

    private var isBeingDragged = false
    private var lastTouchX = 0f
    private var lastTouchY = 0f
    private var activePointerId = MotionEvent.INVALID_POINTER_ID
    private var lastReportedOffset: Double = -1.0
    private var hostBatchDepth = 0
    private var pendingScrollOffset: Double? = null
    private var scrollDispatchScheduled = false
    private var lastScrollDispatchNanos = 0L

    private fun dispatchScrollCoalesced(offset: Double) {
        if (onScroll == null) {
            pendingScrollOffset = null
            return
        }
        val now = System.nanoTime()
        val minimumIntervalNanos = 8_333_333L // 120 Hz upper bound
        if (!scrollDispatchScheduled &&
            (lastScrollDispatchNanos == 0L || now - lastScrollDispatchNanos >= minimumIntervalNanos)
        ) {
            lastScrollDispatchNanos = now
            onScroll?.invoke(offset)
            return
        }

        pendingScrollOffset = offset
        if (scrollDispatchScheduled) return
        scrollDispatchScheduled = true
        postOnAnimation {
            scrollDispatchScheduled = false
            val latest = pendingScrollOffset ?: return@postOnAnimation
            pendingScrollOffset = null
            lastScrollDispatchNanos = System.nanoTime()
            onScroll?.invoke(latest)
        }
    }

    private fun flushPendingScrollDispatch() {
        val latest = pendingScrollOffset ?: return
        pendingScrollOffset = null
        lastScrollDispatchNanos = System.nanoTime()
        onScroll?.invoke(latest)
    }

    private fun dispatchScrollAnimationEnd(offset: Double) {
        flushPendingScrollDispatch()
        onScrollAnimationEnd?.invoke(offset)
    }

    fun beginHostBatchUpdate() {
        hostBatchDepth++
    }

    fun endHostBatchUpdate(applyOffset: Boolean) {
        if (hostBatchDepth > 0) {
            hostBatchDepth--
        }
        if (hostBatchDepth == 0) {
            if (applyOffset) {
                applyCurrentLogicalOffset()
            }
            applyPendingPreparedOffsetIfPossible()
        }
    }

    init {
        clipChildren = true
        clipToPadding = true
        isVerticalScrollBarEnabled = false
        isHorizontalScrollBarEnabled = false
        addView(contentContainer)
    }

    val maxScrollX: Int
        get() {
            val currentDensity = density.toDouble()
            val effectiveWidth = if (currentDensity > 0.0 && contentWidth > 0.0) {
                (contentWidth * currentDensity).roundToInt()
            } else {
                contentContainer.measuredWidth
            }
            return max(0, effectiveWidth - width)
        }

    val maxScrollY: Int
        get() {
            val currentDensity = density.toDouble()
            val effectiveHeight = if (currentDensity > 0.0 && contentHeight > 0.0) {
                (contentHeight * currentDensity).roundToInt()
            } else {
                contentContainer.measuredHeight
            }
            return max(0, effectiveHeight - height)
        }

    // Android's View scrollbar renderer reads these metrics. The default
    // ViewGroup implementation reports only its own viewport size, which would
    // make an enabled scrollbar look non-scrollable even though Natively's
    // contentContainer is larger. Keep the metrics tied to the real native
    // physical offset while Dart continues to own the content extent.
    override fun computeVerticalScrollRange(): Int =
        if (scrollDirection == 0) height + maxScrollY else height

    override fun computeVerticalScrollExtent(): Int = height

    override fun computeVerticalScrollOffset(): Int =
        if (scrollDirection == 0) scrollY.coerceIn(0, maxScrollY) else 0

    override fun computeHorizontalScrollRange(): Int =
        if (scrollDirection == 1) width + maxScrollX else width

    override fun computeHorizontalScrollExtent(): Int = width

    override fun computeHorizontalScrollOffset(): Int =
        if (scrollDirection == 1) scrollX.coerceIn(0, maxScrollX) else 0

    fun insertContentChild(child: View, index: Int) {
        contentContainer.addView(child, index)
    }

    fun moveContentChild(child: View, newIndex: Int) {
        contentContainer.removeView(child)
        contentContainer.addView(child, newIndex)
    }

    fun removeContentChild(child: View) {
        contentContainer.removeView(child)
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val currentDensity = density.toDouble()
        val viewportW = getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val viewportH = getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)

        val contentW = if (contentWidth > 0.0) {
            max(viewportW, (contentWidth * currentDensity).roundToInt())
        } else {
            viewportW
        }

        val contentH = if (contentHeight > 0.0) {
            max(viewportH, (contentHeight * currentDensity).roundToInt())
        } else {
            viewportH
        }

        contentContainer.measure(
            MeasureSpec.makeMeasureSpec(contentW, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(contentH, MeasureSpec.EXACTLY)
        )

        setMeasuredDimension(viewportW, viewportH)
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        val viewportW = r - l
        val viewportH = b - t
        val currentDensity = density.toDouble()

        val targetW = max(viewportW, if (contentWidth > 0.0) (contentWidth * currentDensity).roundToInt() else viewportW)
        val targetH = max(viewportH, if (contentHeight > 0.0) (contentHeight * currentDensity).roundToInt() else viewportH)

        contentContainer.layout(0, 0, targetW, targetH)
        if (hostBatchDepth == 0) {
            applyCurrentLogicalOffset()
        }
    }

    override fun dispatchDraw(canvas: Canvas) {
        // NativelyViewGroup intentionally disables Android's implicit
        // clipChildren behaviour for transparent structural wrappers. A scroll
        // viewport is different: its content must always be clipped to the
        // viewport bounds, matching UIScrollView/Flutter viewport semantics.
        // Clip explicitly here rather than relying on inherited ViewGroup
        // flags so overflowing cached lazy children can never paint over
        // siblings above or below the scroll surface.
        val saveCount = canvas.save()
        try {
            canvas.clipRect(
                scrollX,
                scrollY,
                scrollX + width,
                scrollY + height
            )
            super.dispatchDraw(canvas)
        } finally {
            canvas.restoreToCount(saveCount)
        }
    }

    private fun preparedBounds(): Pair<Double, Double> {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return 0.0 to 0.0
        val maxLogical = if (scrollDirection == 0) {
            (maxScrollY / currentDensity).coerceAtLeast(0.0)
        } else {
            (maxScrollX / currentDensity).coerceAtLeast(0.0)
        }
        val minPrepared = preparedScrollMin.coerceIn(0.0, maxLogical)
        val maxPrepared = preparedScrollMax.coerceIn(minPrepared, maxLogical)
        return minPrepared to maxPrepared
    }

    private fun physicalOffsetForLogical(logicalOffset: Double): Pair<Int, Int> {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return 0 to 0
        return if (scrollDirection == 0) {
            val maxLogical = (maxScrollY / currentDensity).coerceAtLeast(0.0)
            val clampedLogical = logicalOffset.coerceIn(0.0, maxLogical)
            val physicalOffset = (clampedLogical * currentDensity).roundToInt()
            0 to (if (isReverse) maxScrollY - physicalOffset else physicalOffset)
        } else {
            val maxLogical = (maxScrollX / currentDensity).coerceAtLeast(0.0)
            val clampedLogical = logicalOffset.coerceIn(0.0, maxLogical)
            val physicalOffset = (clampedLogical * currentDensity).roundToInt()
            val isRtl = logicalTextDirection == 0
            val targetX = when {
                !isRtl && !isReverse -> physicalOffset
                !isRtl && isReverse -> maxScrollX - physicalOffset
                isRtl && !isReverse -> maxScrollX - physicalOffset
                else -> physicalOffset
            }
            targetX to 0
        }
    }

    private fun logicalOffsetForPhysical(x: Int, y: Int): Double {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return 0.0
        return if (scrollDirection == 0) {
            val cur = y.coerceIn(0, maxScrollY).toDouble()
            val off = if (isReverse) maxScrollY.toDouble() - cur else cur
            (off / currentDensity).coerceAtLeast(0.0)
        } else {
            val cur = x.coerceIn(0, maxScrollX).toDouble()
            val isRtl = logicalTextDirection == 0
            val off = when {
                !isRtl && !isReverse -> cur
                !isRtl && isReverse -> maxScrollX.toDouble() - cur
                isRtl && !isReverse -> maxScrollX.toDouble() - cur
                else -> cur
            }
            (off / currentDensity).coerceAtLeast(0.0)
        }
    }

    fun applyCurrentLogicalOffset() {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return
        val maxLogical = if (scrollDirection == 0) {
            (maxScrollY / currentDensity).coerceAtLeast(0.0)
        } else {
            (maxScrollX / currentDensity).coerceAtLeast(0.0)
        }
        currentLogical = currentLogical.coerceIn(0.0, maxLogical)
        val (targetX, targetY) = physicalOffsetForLogical(currentLogical)
        if (targetX != scrollX || targetY != scrollY) {
            super.scrollTo(targetX, targetY)
        }
    }

    fun currentLogicalOffset(): Double = logicalOffsetForPhysical(scrollX, scrollY)

    private fun applyPendingPreparedOffsetIfPossible() {
        val pending = pendingPreparedLogicalOffset ?: return
        val (minPrepared, maxPrepared) = preparedBounds()
        if (pending < minPrepared || pending > maxPrepared) return

        pendingPreparedLogicalOffset = null
        currentLogical = pending
        val (targetX, targetY) = physicalOffsetForLogical(pending)
        if (targetX != scrollX || targetY != scrollY) {
            // Dart already received the requested destination when the gate was
            // hit. Releasing it after the destination batch commits must not
            // emit a duplicate scroll event.
            super.scrollTo(targetX, targetY)
        }
        lastReportedOffset = pending
    }

    private fun notifyScrollOffsetChanged(logicalOverride: Double? = null) {
        val offset = logicalOverride ?: currentLogicalOffset()
        if (logicalOverride == null) {
            currentLogical = offset
        }
        if (abs(offset - lastReportedOffset) > 0.001) {
            lastReportedOffset = offset
            dispatchScrollCoalesced(offset)
        }
    }

    override fun scrollTo(x: Int, y: Int) {
        val requestedX = x.coerceIn(0, maxScrollX)
        val requestedY = y.coerceIn(0, maxScrollY)
        val requestedLogical = logicalOffsetForPhysical(requestedX, requestedY)
        val (minPrepared, maxPrepared) = preparedBounds()

        if (hostBatchDepth == 0 &&
            (requestedLogical < minPrepared || requestedLogical > maxPrepared)
        ) {
            // The native viewport outran the range committed by Dart. Keep the
            // visible content on a fully-backed boundary while reporting the
            // real requested offset. The next platform-frame flush prepares the
            // destination and endHostBatchUpdate releases it atomically.
            pendingPreparedLogicalOffset = requestedLogical
            val safeLogical = requestedLogical.coerceIn(minPrepared, maxPrepared)
            currentLogical = safeLogical
            val (safeX, safeY) = physicalOffsetForLogical(safeLogical)
            if (safeX != scrollX || safeY != scrollY) {
                super.scrollTo(safeX, safeY)
            }
            notifyScrollOffsetChanged(requestedLogical)
            return
        }

        pendingPreparedLogicalOffset = null
        if (requestedX != scrollX || requestedY != scrollY) {
            super.scrollTo(requestedX, requestedY)
            notifyScrollOffsetChanged()
        }
    }

    fun jumpTo(
        logicalOffset: Double,
        animated: Boolean,
        durationMicros: Long = 0L,
        curveId: Int = 0
    ) {
        cancelActiveAnimation(interruptedByUser = false)
        if (!scroller.isFinished) {
            scroller.abortAnimation()
        }
        currentLogical = logicalOffset
        val (targetX, targetY) = physicalOffsetForLogical(logicalOffset)

        val durationMillis = if (durationMicros > 0L) {
            maxOf(1L, durationMicros / 1000L)
        } else {
            0L
        }

        if (animated && durationMillis > 0L) {
            val startX = scrollX
            val startY = scrollY
            if (startX == targetX && startY == targetY) {
                dispatchScrollAnimationEnd(currentLogicalOffset())
                return
            }
            val animator = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = durationMillis
                interpolator = getInterpolatorForCurve(curveId)
                addUpdateListener { anim ->
                    val fraction = anim.animatedValue as Float
                    val curX = (startX + fraction * (targetX - startX)).roundToInt()
                    val curY = (startY + fraction * (targetY - startY)).roundToInt()
                    scrollTo(curX, curY)
                }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        if (activeAnimator === animation) {
                            activeAnimator = null
                            scrollTo(targetX, targetY)
                            dispatchScrollAnimationEnd(currentLogicalOffset())
                        }
                    }
                })
            }
            activeAnimator = animator
            animator.start()
        } else {
            scrollTo(targetX, targetY)
            if (animated) {
                dispatchScrollAnimationEnd(currentLogicalOffset())
            }
        }
    }

    override fun onInterceptTouchEvent(ev: MotionEvent): Boolean {
        if (!isScrollEnabled) return false

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                activePointerId = ev.getPointerId(0)
                lastTouchX = ev.x
                lastTouchY = ev.y
                cancelActiveAnimation(interruptedByUser = true)
                if (!scroller.isFinished) {
                    scroller.abortAnimation()
                    isBeingDragged = true
                } else {
                    isBeingDragged = false
                }
            }

            MotionEvent.ACTION_POINTER_DOWN -> {
                val index = ev.actionIndex
                activePointerId = ev.getPointerId(index)
                lastTouchX = ev.getX(index)
                lastTouchY = ev.getY(index)
            }

            MotionEvent.ACTION_MOVE -> {
                val pointerIndex = ev.findPointerIndex(activePointerId)
                if (pointerIndex == -1) return false
                val x = ev.getX(pointerIndex)
                val y = ev.getY(pointerIndex)

                if (scrollDirection == 0) {
                    val dy = abs(y - lastTouchY)
                    if (dy > touchSlop) {
                        isBeingDragged = true
                        lastTouchY = y
                        parent?.requestDisallowInterceptTouchEvent(true)
                    }
                } else {
                    val dx = abs(x - lastTouchX)
                    if (dx > touchSlop) {
                        isBeingDragged = true
                        lastTouchX = x
                        parent?.requestDisallowInterceptTouchEvent(true)
                    }
                }
            }

            MotionEvent.ACTION_POINTER_UP -> {
                val actionIndex = ev.actionIndex
                val pointerId = ev.getPointerId(actionIndex)
                if (pointerId == activePointerId) {
                    val newIndex = if (actionIndex == 0) 1 else 0
                    activePointerId = ev.getPointerId(newIndex)
                    lastTouchX = ev.getX(newIndex)
                    lastTouchY = ev.getY(newIndex)
                }
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
            }
        }

        return isBeingDragged
    }

    override fun onTouchEvent(ev: MotionEvent): Boolean {
        if (!isScrollEnabled) return false

        if (velocityTracker == null) {
            velocityTracker = VelocityTracker.obtain()
        }
        velocityTracker?.addMovement(ev)

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                activePointerId = ev.getPointerId(0)
                lastTouchX = ev.x
                lastTouchY = ev.y
                cancelActiveAnimation(interruptedByUser = true)
                if (!scroller.isFinished) {
                    scroller.abortAnimation()
                }
            }

            MotionEvent.ACTION_POINTER_DOWN -> {
                val index = ev.actionIndex
                activePointerId = ev.getPointerId(index)
                lastTouchX = ev.getX(index)
                lastTouchY = ev.getY(index)
            }

            MotionEvent.ACTION_MOVE -> {
                val pointerIndex = ev.findPointerIndex(activePointerId)
                if (pointerIndex == -1) return false
                val x = ev.getX(pointerIndex)
                val y = ev.getY(pointerIndex)

                if (scrollDirection == 0) {
                    val dy = (lastTouchY - y).toInt()
                    lastTouchY = y
                    scrollBy(0, dy)
                } else {
                    val dx = (lastTouchX - x).toInt()
                    lastTouchX = x
                    scrollBy(dx, 0)
                }
            }

            MotionEvent.ACTION_POINTER_UP -> {
                val actionIndex = ev.actionIndex
                val pointerId = ev.getPointerId(actionIndex)
                if (pointerId == activePointerId) {
                    val newIndex = if (actionIndex == 0) 1 else 0
                    activePointerId = ev.getPointerId(newIndex)
                    lastTouchX = ev.getX(newIndex)
                    lastTouchY = ev.getY(newIndex)
                }
            }

            MotionEvent.ACTION_UP -> {
                velocityTracker?.computeCurrentVelocity(1000, maxFlingVelocity.toFloat())
                if (scrollDirection == 0) {
                    val vy = velocityTracker?.getYVelocity(activePointerId)?.toInt() ?: 0
                    if (abs(vy) > minFlingVelocity) {
                        scroller.fling(scrollX, scrollY, 0, -vy, 0, 0, 0, maxScrollY)
                        postInvalidateOnAnimation()
                    }
                } else {
                    val vx = velocityTracker?.getXVelocity(activePointerId)?.toInt() ?: 0
                    if (abs(vx) > minFlingVelocity) {
                        scroller.fling(scrollX, scrollY, -vx, 0, 0, maxScrollX, 0, 0)
                        postInvalidateOnAnimation()
                    }
                }
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
                velocityTracker?.recycle()
                velocityTracker = null
            }

            MotionEvent.ACTION_CANCEL -> {
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
                velocityTracker?.recycle()
                velocityTracker = null
            }
        }

        return true
    }

    override fun computeScroll() {
        if (scroller.computeScrollOffset()) {
            val oldX = scrollX
            val oldY = scrollY
            val x = scroller.currX
            val y = scroller.currY
            if (oldX != x || oldY != y) {
                scrollTo(x, y)
            }
            postInvalidateOnAnimation()
        }
    }

    fun cleanup() {
        cancelActiveAnimation(interruptedByUser = false)
        if (!scroller.isFinished) {
            scroller.abortAnimation()
        }
        velocityTracker?.recycle()
        velocityTracker = null
        pendingPreparedLogicalOffset = null
        onScroll = null
        onScrollAnimationEnd = null
    }
}

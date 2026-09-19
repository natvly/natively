package com.natively.android

import android.content.Context
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.VelocityTracker
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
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
 * - Active physical scrolling causes zero Dart rebuilds, zero Dart layout passes,
 *   zero native child SET_FRAME mutations, and zero native view recreations.
 * - Content children are hosted inside an inner [NativelyViewGroup] content container.
 */
class NativelyScrollView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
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
                requestLayout()
            }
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

    var isScrollEnabled: Boolean = true

    var onScroll: ((Double) -> Unit)? = null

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

    fun beginHostBatchUpdate() {
        hostBatchDepth++
    }

    fun endHostBatchUpdate(applyOffset: Boolean) {
        if (hostBatchDepth > 0) {
            hostBatchDepth--
        }
        if (hostBatchDepth == 0 && applyOffset) {
            applyCurrentLogicalOffset()
        }
    }

    init {
        clipChildren = true
        clipToPadding = true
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

    fun applyCurrentLogicalOffset() {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return

        val maxLogical = if (scrollDirection == 0) {
            (maxScrollY / currentDensity).coerceAtLeast(0.0)
        } else {
            (maxScrollX / currentDensity).coerceAtLeast(0.0)
        }
        currentLogical = currentLogical.coerceIn(0.0, maxLogical)
        val physicalOffset = (currentLogical * currentDensity).roundToInt()

        val targetX: Int
        val targetY: Int
        if (scrollDirection == 0) {
            // Reset the inactive axis when switching from horizontal to vertical.
            targetX = 0
            targetY = if (isReverse) maxScrollY - physicalOffset else physicalOffset
        } else {
            val isRtl = logicalTextDirection == 0
            val targetPhysical = when {
                !isRtl && !isReverse -> physicalOffset
                !isRtl && isReverse -> maxScrollX - physicalOffset
                isRtl && !isReverse -> maxScrollX - physicalOffset
                else -> physicalOffset
            }
            targetX = targetPhysical
            // Reset the inactive axis when switching from vertical to horizontal.
            targetY = 0
        }
        val clampedX = targetX.coerceIn(0, maxScrollX)
        val clampedY = targetY.coerceIn(0, maxScrollY)
        if (clampedX != scrollX || clampedY != scrollY) {
            super.scrollTo(clampedX, clampedY)
            notifyScrollOffsetChanged()
        }
    }

    fun currentLogicalOffset(): Double {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return 0.0

        return if (scrollDirection == 0) {
            // Vertical
            val maxOff = maxScrollY.toDouble()
            val cur = scrollY.toDouble()
            val off = if (isReverse) (maxOff - cur) else cur
            (off / currentDensity).coerceAtLeast(0.0)
        } else {
            // Horizontal
            val maxOff = maxScrollX.toDouble()
            val cur = scrollX.toDouble()
            val isRtl = logicalTextDirection == 0
            val off = when {
                !isRtl && !isReverse -> cur
                !isRtl && isReverse -> maxOff - cur
                isRtl && !isReverse -> maxOff - cur
                else -> cur
            }
            (off / currentDensity).coerceAtLeast(0.0)
        }
    }

    private fun notifyScrollOffsetChanged() {
        val offset = currentLogicalOffset()
        currentLogical = offset
        if (abs(offset - lastReportedOffset) > 0.001) {
            lastReportedOffset = offset
            onScroll?.invoke(offset)
        }
    }

    override fun scrollTo(x: Int, y: Int) {
        val clampedX = x.coerceIn(0, maxScrollX)
        val clampedY = y.coerceIn(0, maxScrollY)
        if (clampedX != scrollX || clampedY != scrollY) {
            super.scrollTo(clampedX, clampedY)
            notifyScrollOffsetChanged()
        }
    }

    fun jumpTo(logicalOffset: Double, animated: Boolean) {
        if (!scroller.isFinished) {
            scroller.abortAnimation()
        }
        currentLogical = logicalOffset
        val currentDensity = density.toDouble()
        val targetX: Int
        val targetY: Int

        if (scrollDirection == 0) {
            // Vertical
            val maxLogical = (maxScrollY / currentDensity).coerceAtLeast(0.0)
            val clampedLogical = logicalOffset.coerceIn(0.0, maxLogical)
            val physicalOffset = (clampedLogical * density).roundToInt()
            targetX = 0
            targetY = if (isReverse) maxScrollY - physicalOffset else physicalOffset
        } else {
            // Horizontal
            val maxLogical = (maxScrollX / currentDensity).coerceAtLeast(0.0)
            val clampedLogical = logicalOffset.coerceIn(0.0, maxLogical)
            val physicalOffset = (clampedLogical * density).roundToInt()
            val isRtl = logicalTextDirection == 0
            val targetPhysical = when {
                !isRtl && !isReverse -> physicalOffset
                !isRtl && isReverse -> maxScrollX - physicalOffset
                isRtl && !isReverse -> maxScrollX - physicalOffset
                else -> physicalOffset
            }
            targetX = targetPhysical
            targetY = 0
        }

        if (animated) {
            val dx = targetX - scrollX
            val dy = targetY - scrollY
            scroller.startScroll(scrollX, scrollY, dx, dy, 300)
            postInvalidateOnAnimation()
        } else {
            scrollTo(targetX, targetY)
        }
    }

    override fun onInterceptTouchEvent(ev: MotionEvent): Boolean {
        if (!isScrollEnabled) return false

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                activePointerId = ev.getPointerId(0)
                lastTouchX = ev.x
                lastTouchY = ev.y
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
        if (!scroller.isFinished) {
            scroller.abortAnimation()
        }
        velocityTracker?.recycle()
        velocityTracker = null
        onScroll = null
    }
}

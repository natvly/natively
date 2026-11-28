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
import android.view.accessibility.AccessibilityNodeInfo
import android.os.Bundle
import android.view.animation.Interpolator
import android.view.animation.LinearInterpolator
import android.view.animation.PathInterpolator
import android.widget.EdgeEffect
import android.widget.OverScroller
import androidx.core.view.NestedScrollingChild3
import androidx.core.view.NestedScrollingChildHelper
import androidx.core.view.ViewCompat
import androidx.core.widget.EdgeEffectCompat
import android.view.inputmethod.InputMethodManager
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

data class NativelyEnsureVisibleRequest(
    val descendantX: Double,
    val descendantY: Double,
    val descendantWidth: Double,
    val descendantHeight: Double,
    val paddingLeft: Double,
    val paddingTop: Double,
    val paddingRight: Double,
    val paddingBottom: Double,
    val viewportInsetLeft: Double,
    val viewportInsetTop: Double,
    val viewportInsetRight: Double,
    val viewportInsetBottom: Double,
    val animated: Boolean,
    val durationMicros: Long,
    val curveId: Int
) {
    val hasKeyboardOcclusion: Boolean
        get() = viewportInsetLeft > 0.0 || viewportInsetTop > 0.0 ||
            viewportInsetRight > 0.0 || viewportInsetBottom > 0.0
}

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
) : ViewGroup(context, attrs, defStyleAttr), NestedScrollingChild3 {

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

    /** ADR-0049: an at-end position follows the end through viewport and content changes. */
    var keepsEndVisible: Boolean = false

    // The prepared destination this rule set, so it can be re-evaluated rather
    // than mistaken for explicit intent on the next resize.
    private var endFollowPending: Double? = null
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

    var pageSnapping: Boolean? = null

    var isScrollEnabled: Boolean = true


    /** 0 = manual, 1 = dismiss the IME once touch slop establishes a drag. */
    var keyboardDismissBehavior: Int = 0
    var imeDismissHandler: (() -> Unit)? = null
    var imeDismissRequestCount: Int = 0
        private set

    var keyboardExtraEndRange: Double = 0.0
        private set
    private var pendingKeyboardRangeCleanup = false
    private var suppressEnsureVisibleScrollDispatch = false
    private var activeAnimatorIsEnsureVisible = false

    var onScroll: ((Double) -> Unit)? = null
    var onScrollAnimationEnd: ((Double) -> Unit)? = null
    var activeAnimator: ValueAnimator? = null

    fun cancelActiveAnimation(interruptedByUser: Boolean = false) {
        val anim = activeAnimator ?: return
        val interruptedOffset = currentLogicalOffset()
        val wasEnsureVisible = activeAnimatorIsEnsureVisible
        currentLogical = interruptedOffset
        activeAnimator = null
        anim.cancel()
        activeAnimatorIsEnsureVisible = false
        suppressEnsureVisibleScrollDispatch = false
        if (interruptedByUser && !wasEnsureVisible) {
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
    // ADR-0042 stage 2: Android's nested-scrolling contract with a collapsing
    // app bar parent. Disabled by default; the host enables it only inside the
    // collapsing envelope. Created on first use because View's constructor may
    // already call setNestedScrollingEnabled, before property initializers run.
    private lateinit var nestedScrollStorage: NestedScrollingChildHelper
    private val nestedScroll: NestedScrollingChildHelper
        get() {
            if (!::nestedScrollStorage.isInitialized) {
                nestedScrollStorage = NestedScrollingChildHelper(this)
            }
            return nestedScrollStorage
        }
    private val nestedConsumed = IntArray(2)
    // Raw screen coordinates: the body moves while the parent bar collapses.
    private var lastNestedRawY = 0f
    private var lastNestedFlingY = 0
    private var nestedFling = false
    private val viewConfig = ViewConfiguration.get(context)
    private val touchSlop = viewConfig.scaledTouchSlop
    private val minFlingVelocity = viewConfig.scaledMinimumFlingVelocity
    private val maxFlingVelocity = viewConfig.scaledMaximumFlingVelocity
    private var velocityTracker: VelocityTracker? = null

    // ADR-0017: Android owns edge overscroll. EdgeEffect stretches the content on
    // Android 12+ and glows on earlier versions. Start is top/left; end is
    // bottom/right.
    private val edgeStart = EdgeEffect(context)
    private val edgeEnd = EdgeEffect(context)

    /** How far each edge is pulled, as a fraction of the viewport. */
    internal val edgePull: Pair<Float, Float>
        get() = EdgeEffectCompat.getDistance(edgeStart) to EdgeEffectCompat.getDistance(edgeEnd)

    private var isBeingDragged = false
    private var isTouchTracking = false
    private var lastTouchX = 0f
    private var lastTouchY = 0f
    private var activePointerId = MotionEvent.INVALID_POINTER_ID
    private var gestureStartX = 0f
    private var gestureStartY = 0f
    private var imeDismissedForGesture = false
    private var lastReportedOffset: Double = -1.0
    private var hostBatchDepth = 0

    private data class GeometrySnapshot(
        val width: Int,
        val height: Int,
        val contentWidth: Double,
        val contentHeight: Double,
        val density: Float,
        val axis: Int,
        val reverse: Boolean,
        val direction: Int,
        val keyboardRange: Double,
        val physicalY: Int,
        val logical: Double,
    )

    private var batchGeometry: GeometrySnapshot? = null
    private var viewportGeometry: GeometrySnapshot? = null

    private fun captureGeometry(viewportWidth: Int = width, viewportHeight: Int = height): GeometrySnapshot {
        val oldMaxY = max(0, ((contentHeight + keyboardExtraEndRange) * density).roundToInt() - viewportHeight)
        val oldPhysicalY = scrollY.coerceIn(0, oldMaxY)
        val logical = if (scrollDirection == 0) {
            (if (isReverse) oldMaxY - oldPhysicalY else oldPhysicalY) / density.toDouble()
        } else {
            currentLogicalOffset()
        }

        return GeometrySnapshot(
            viewportWidth, viewportHeight, contentWidth, contentHeight, density,
            scrollDirection, isReverse, logicalTextDirection, keyboardExtraEndRange,
            scrollY, logical,
        )
    }

    private fun isViewportOnlyResize(previous: GeometrySnapshot): Boolean =
        previous.axis == 0 && scrollDirection == 0 && previous.reverse && isReverse &&
            previous.direction == logicalTextDirection && previous.width == width &&
            previous.height > 0 && previous.height != height &&
            previous.contentWidth == contentWidth && previous.contentHeight == contentHeight &&
            previous.density == density && previous.keyboardRange == keyboardExtraEndRange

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
        if (hostBatchDepth == 0) {
            batchInitialLogicalOffset = currentLogicalOffset()
            batchGeometry = captureGeometry()
            viewportGeometry = null
        }
        hostBatchDepth++
    }

    // ADR-0018: a batch's relative correction, as a logical target captured
    // against the geometry the user saw before the batch.
    private var batchInitialLogicalOffset: Double? = null
    private var pendingCorrectionTarget: Double? = null

    // Added to the OverScroller's position so a running fling continues from a
    // corrected offset with its curve unchanged (ADR-0018 momentum probe).
    private var flingShiftX = 0
    private var flingShiftY = 0

    /** Shifts the current logical offset by [delta] once this batch's geometry is applied. */
    fun correctOffset(delta: Double) {
        batchGeometry = null
        viewportGeometry = null
        pendingCorrectionTarget = (pendingCorrectionTarget ?: batchInitialLogicalOffset ?: currentLogicalOffset()) + delta
        // The held destination shares the newly measured rows' coordinates.
        pendingPreparedLogicalOffset = pendingPreparedLogicalOffset?.plus(delta)
    }

    private fun applyCorrection(target: Double) {
        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return
        val maxLogical = (if (scrollDirection == 0) maxScrollY else maxScrollX) / currentDensity
        currentLogical = target.coerceIn(0.0, maxLogical.coerceAtLeast(0.0))
        val (targetX, targetY) = physicalOffsetForLogical(currentLogical)
        if (targetX == scrollX && targetY == scrollY) return
        flingShiftX += targetX - scrollX
        flingShiftY += targetY - scrollY
        // Not a user scroll: Dart already holds the corrected offset.
        super.scrollTo(targetX, targetY)
    }

    fun endHostBatchUpdate(applyOffset: Boolean) {
        if (hostBatchDepth == 1) {
            pendingCorrectionTarget?.let {
                pendingCorrectionTarget = null
                applyCorrection(it)
            }
        }
        if (hostBatchDepth > 0) {
            hostBatchDepth--
        }
        if (hostBatchDepth == 0) {
            batchInitialLogicalOffset = null
            if (applyOffset) {
                applyCurrentLogicalOffset()
            }
            batchGeometry = null
            viewportGeometry = null
            applyPendingPreparedOffsetIfPossible()
        }
    }

    init {
        clipChildren = true
        clipToPadding = true
        isVerticalScrollBarEnabled = false
        isHorizontalScrollBarEnabled = false
        // ViewGroups skip draw() by default; the edge effects are drawn there.
        setWillNotDraw(false)
        addView(contentContainer)
    }

    val maxScrollX: Int
        get() {
            val currentDensity = density.toDouble()
            val extra = if (scrollDirection == 1) keyboardExtraEndRange else 0.0
            val effectiveWidth = if (currentDensity > 0.0 && contentWidth > 0.0) {
                ((contentWidth + extra) * currentDensity).roundToInt()
            } else {
                contentContainer.measuredWidth
            }
            return max(0, effectiveWidth - width)
        }

    val maxScrollY: Int
        get() {
            val currentDensity = density.toDouble()
            val extra = if (scrollDirection == 0) keyboardExtraEndRange else 0.0
            val effectiveHeight = if (currentDensity > 0.0 && contentHeight > 0.0) {
                ((contentHeight + extra) * currentDensity).roundToInt()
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

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        if (hostBatchDepth == 0 && viewportGeometry == null) {
            viewportGeometry = captureGeometry(oldw, oldh)
        }
        super.onSizeChanged(w, h, oldw, oldh)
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
        val baseExtent = if (scrollDirection == 0) {
            if (contentHeight > 0.0) (contentHeight * currentDensity).roundToInt()
            else contentContainer.measuredHeight
        } else {
            if (contentWidth > 0.0) (contentWidth * currentDensity).roundToInt()
            else contentContainer.measuredWidth
        }
        val viewportExtent = if (scrollDirection == 0) height else width
        val normalMaximumPx = max(0, baseExtent - viewportExtent)
        val normalMaximum = normalMaximumPx / currentDensity
        val extensionRange = max(0.0, maxLogical - normalMaximum)
        val reversed = if (scrollDirection == 0) isReverse
            else if (logicalTextDirection == 0) !isReverse else isReverse

        // Keyboard range exposes already-materialised trailing content. Admit
        // only its backed physical end; reverse coordinates shift with extent.
        val preparedLower = if (reversed && preparedScrollMin > 0.0) {
            preparedScrollMin + extensionRange
        } else preparedScrollMin
        val preparedUpper = if (reversed) {
            preparedScrollMax + extensionRange
        } else if ((preparedScrollMax * currentDensity).roundToInt() >= normalMaximumPx) {
            // The fractional prepared bound already backs the final physical pixel.
            maxLogical
        } else preparedScrollMax
        val minPrepared = preparedLower.coerceIn(0.0, maxLogical)
        val maxPrepared = preparedUpper.coerceIn(minPrepared, maxLogical)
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
        val previous = batchGeometry ?: viewportGeometry
        viewportGeometry = null
        val viewportOnly = previous?.let(::isViewportOnlyResize) == true

        if (previous != null && followEndIfNeeded(previous)) return

        // A layout batch observes a live native drag/fling; it does not replay
        // a logical position captured against the old viewport.
        if (isTouchTracking || isBeingDragged || !scroller.isFinished) {
            currentLogical = currentLogicalOffset()
            if (viewportOnly) notifyScrollOffsetChanged()
            return
        }

        val currentDensity = density.toDouble()
        if (currentDensity <= 0.0) return
        if (pageSnapping != null && previous != null &&
            pendingPreparedLogicalOffset == null && activeAnimator == null) {
            val oldExtent = if (previous.axis == 0) previous.height else previous.width
            val extent = if (scrollDirection == 0) height else width
            if (oldExtent > 0 && extent > 0 &&
                (oldExtent != extent || previous.density != density)) {
                val page = previous.logical * previous.density / oldExtent
                val (x, y) = physicalOffsetForLogical(page * extent / currentDensity)
                super.scrollTo(x, y)
                notifyScrollOffsetChanged()
                return
            }
        }

        if (viewportOnly && pendingPreparedLogicalOffset == null && activeAnimator == null) {
            if (previous.logical > 0.0) {
                super.scrollTo(scrollX, previous.physicalY.coerceIn(0, maxScrollY))
                notifyScrollOffsetChanged()
                return
            }
            currentLogical = 0.0
        }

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

    /**
     * ADR-0049. A position that was at the end of the previous geometry moves to
     * the new end in this same layout call. Touch, drag, fling and a running
     * animation keep the live position; explicit commands and corrections already
     * discard the snapshot this compares against. Returns true when handled.
     */
    private fun followEndIfNeeded(previous: GeometrySnapshot): Boolean {
        if (!keepsEndVisible || isTouchTracking || isBeingDragged || !scroller.isFinished) return false
        // A pending prepared destination is explicit intent unless this rule set it.
        val pending = pendingPreparedLogicalOffset
        if (activeAnimator != null || (pending != null && pending != endFollowPending)) return false
        if (previous.axis != scrollDirection || previous.reverse != isReverse ||
            previous.direction != logicalTextDirection
        ) return false

        val previousDensity = previous.density.toDouble()
        val currentDensity = density.toDouble()
        if (previousDensity <= 0.0 || currentDensity <= 0.0) return false

        val previousMaxPx = if (scrollDirection == 0) {
            max(0, ((previous.contentHeight + previous.keyboardRange) * previousDensity).roundToInt() - previous.height)
        } else {
            max(0, (previous.contentWidth * previousDensity).roundToInt() - previous.width)
        }
        val previousMax = previousMaxPx / previousDensity
        val stillFollowing = pending != null && pending == endFollowPending
        if (!stillFollowing && previous.logical < previousMax - 0.5 / previousDensity) return false

        val end = (if (scrollDirection == 0) maxScrollY else maxScrollX) / currentDensity
        val (_, maxPrepared) = preparedBounds()
        // Dart prepares in unrounded logical units; the end here comes from whole
        // physical pixels. A gap within one physical pixel is the same edge.
        val reachable = if (end - maxPrepared <= 1.0 / currentDensity) end else min(end, maxPrepared)
        if (reachable < end) {
            // ADR-0018: Dart prepares the trailing rows; the existing gate
            // completes the move after they are committed.
            pendingPreparedLogicalOffset = end
            endFollowPending = end
        } else if (pending != null) {
            pendingPreparedLogicalOffset = null
            endFollowPending = null
        }

        currentLogical = reachable
        val (targetX, targetY) = physicalOffsetForLogical(reachable)
        if (targetX != scrollX || targetY != scrollY) {
            super.scrollTo(targetX, targetY)
        }
        notifyScrollOffsetChanged(end)
        return true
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
        if (suppressEnsureVisibleScrollDispatch) {
            lastReportedOffset = offset
            return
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

        if (suppressEnsureVisibleScrollDispatch) {
            pendingPreparedLogicalOffset = null
            if (requestedX != scrollX || requestedY != scrollY) {
                super.scrollTo(requestedX, requestedY)
            }
            currentLogical = requestedLogical
            lastReportedOffset = requestedLogical
            return
        }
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

    fun ensureVisible(request: NativelyEnsureVisibleRequest) {
        // A user-owned drag/fling cancels reveal intent. Keyboard avoidance is
        // one-shot and must not pull a focused editor back after the user has
        // deliberately scrolled it out of the viewport.
        if (isTouchTracking || isBeingDragged || !scroller.isFinished) {
            return
        }

        if (!request.hasKeyboardOcclusion) {
            clearKeyboardRangeWhenHidden()
        }

        val d = density.toDouble()
        if (d <= 0.0) return
        val current = if (scrollDirection == 0) scrollY.toDouble() else scrollX.toDouble()
        val viewportExtent = if (scrollDirection == 0) height.toDouble() else width.toDouble()
        val insetStart = (if (scrollDirection == 0) request.viewportInsetTop else request.viewportInsetLeft) * d
        val insetEnd = (if (scrollDirection == 0) request.viewportInsetBottom else request.viewportInsetRight) * d
        val targetStart = (if (scrollDirection == 0) {
            request.descendantY - request.paddingTop
        } else {
            request.descendantX - request.paddingLeft
        }) * d
        val targetEnd = (if (scrollDirection == 0) {
            request.descendantY + request.descendantHeight + request.paddingBottom
        } else {
            request.descendantX + request.descendantWidth + request.paddingRight
        }) * d

        var desired = current
        if (targetStart < current + insetStart) {
            desired = targetStart - insetStart
        } else if (targetEnd > current + viewportExtent - insetEnd) {
            desired = targetEnd - (viewportExtent - insetEnd)
        } else {
            // Already fully visible: absolutely no range or movement side effect.
            return
        }

        val normalContentExtent = if (scrollDirection == 0) contentHeight else contentWidth
        val normalMax = max(0.0, normalContentExtent * d - viewportExtent)
        if (request.hasKeyboardOcclusion && desired > normalMax) {
            keyboardExtraEndRange = max(keyboardExtraEndRange, (desired - normalMax) / d)
        }
        val effectiveMax = if (scrollDirection == 0) maxScrollY.toDouble() else maxScrollX.toDouble()
        desired = desired.coerceIn(0.0, effectiveMax)
        if (abs(desired - current) <= 0.5) return

        cancelActiveAnimation(interruptedByUser = false)
        if (!scroller.isFinished) scroller.abortAnimation()
        val targetX = if (scrollDirection == 1) desired.roundToInt() else scrollX
        val targetY = if (scrollDirection == 0) desired.roundToInt() else scrollY
        suppressEnsureVisibleScrollDispatch = true
        val durationMillis = if (request.durationMicros > 0L) {
            maxOf(1L, request.durationMicros / 1000L)
        } else {
            0L
        }
        if (request.animated && durationMillis > 0L) {
            activeAnimatorIsEnsureVisible = true
            val startX = scrollX
            val startY = scrollY
            val animator = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = durationMillis
                interpolator = getInterpolatorForCurve(request.curveId)
                addUpdateListener { animation ->
                    val fraction = animation.animatedValue as Float
                    scrollTo(
                        (startX + fraction * (targetX - startX)).roundToInt(),
                        (startY + fraction * (targetY - startY)).roundToInt()
                    )
                }
                addListener(object : AnimatorListenerAdapter() {
                    override fun onAnimationEnd(animation: Animator) {
                        if (activeAnimator === animation) {
                            activeAnimator = null
                            scrollTo(targetX, targetY)
                            activeAnimatorIsEnsureVisible = false
                            suppressEnsureVisibleScrollDispatch = false
                            currentLogical = currentLogicalOffset()
                        }
                    }
                })
            }
            activeAnimator = animator
            animator.start()
        } else {
            scrollTo(targetX, targetY)
            suppressEnsureVisibleScrollDispatch = false
            currentLogical = currentLogicalOffset()
        }
    }

    fun clearKeyboardRangeWhenHidden() {
        if (isBeingDragged || !scroller.isFinished) {
            pendingKeyboardRangeCleanup = true
            return
        }
        pendingKeyboardRangeCleanup = false
        if (keyboardExtraEndRange == 0.0) return
        keyboardExtraEndRange = 0.0
        val targetX = scrollX.coerceIn(0, maxScrollX)
        val targetY = scrollY.coerceIn(0, maxScrollY)
        super.scrollTo(targetX, targetY)
        currentLogical = currentLogicalOffset()
        invalidate()
    }

    private fun finishDeferredKeyboardWork() {
        if (pendingKeyboardRangeCleanup) {
            clearKeyboardRangeWhenHidden()
            return
        }
    }

    private fun dismissImeForDragIfNeeded() {
        if (keyboardDismissBehavior !in 1..2 || imeDismissedForGesture) return
        imeDismissedForGesture = true
        imeDismissRequestCount++
        val handler = imeDismissHandler
        if (handler != null) {
            handler()
        } else {
            val manager = context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            manager?.hideSoftInputFromWindow(windowToken, 0)
        }
    }

    fun jumpTo(
        logicalOffset: Double,
        animated: Boolean,
        durationMicros: Long = 0L,
        curveId: Int = 0
    ) {
        batchGeometry = null
        viewportGeometry = null
        cancelActiveAnimation(interruptedByUser = false)
        activeAnimatorIsEnsureVisible = false
        suppressEnsureVisibleScrollDispatch = false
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

    override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
        val handled = super.dispatchTouchEvent(ev)
        // A descendant may disallow interception for its complete gesture.
        // In that case onInterceptTouchEvent never receives the terminal event.
        if (ev.actionMasked == MotionEvent.ACTION_UP || ev.actionMasked == MotionEvent.ACTION_CANCEL) {
            // The touch phase always ends here, including when a descendant owned
            // the gesture; a fling continues as its own non-touch phase.
            nestedScroll.stopNestedScroll(ViewCompat.TYPE_TOUCH)
            isTouchTracking = false
            if (!isBeingDragged && scroller.isFinished) finishDeferredKeyboardWork()
        }
        return handled
    }

    override fun onInterceptTouchEvent(ev: MotionEvent): Boolean {
        if (!isScrollEnabled) return false

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                isTouchTracking = true
                activePointerId = ev.getPointerId(0)
                lastTouchX = ev.x
                lastTouchY = ev.y
                gestureStartX = ev.x
                gestureStartY = ev.y
                imeDismissedForGesture = false
                cancelActiveAnimation(interruptedByUser = true)
                beginNestedTouch(ev)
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
                    val dy = abs(y - gestureStartY)
                    if (startsScrollDrag(dy, abs(x - gestureStartX))) {
                        isBeingDragged = true
                        dismissImeForDragIfNeeded()
                        lastTouchY = y
                        lastNestedRawY = ev.rawY
                        parent?.requestDisallowInterceptTouchEvent(true)
                    }
                } else {
                    val dx = abs(x - gestureStartX)
                    if (startsScrollDrag(dx, abs(y - gestureStartY))) {
                        isBeingDragged = true
                        dismissImeForDragIfNeeded()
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
                isTouchTracking = false
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
                if (scroller.isFinished) finishDeferredKeyboardWork()
            }
        }

        return isBeingDragged
    }

    override fun onTouchEvent(ev: MotionEvent): Boolean {
        if (!isScrollEnabled) return false

        if (velocityTracker == null) {
            velocityTracker = VelocityTracker.obtain()
        }
        // A new gesture measures only its own movement.
        if (ev.actionMasked == MotionEvent.ACTION_DOWN) velocityTracker?.clear()
        velocityTracker?.addMovement(ev)

        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                isTouchTracking = true
                activePointerId = ev.getPointerId(0)
                lastTouchX = ev.x
                lastTouchY = ev.y
                gestureStartX = ev.x
                gestureStartY = ev.y
                imeDismissedForGesture = false
                cancelActiveAnimation(interruptedByUser = true)
                beginNestedTouch(ev)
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

                if (!isBeingDragged) {
                    val travel = if (scrollDirection == 0) y - gestureStartY else x - gestureStartX
                    val across = if (scrollDirection == 0) x - gestureStartX else y - gestureStartY
                    if (startsScrollDrag(abs(travel), abs(across))) {
                        isBeingDragged = true
                        // A pager handling DOWN directly does not get an
                        // interception callback on MOVE to protect its drag.
                        if (pageSnapping != null) {
                            parent?.requestDisallowInterceptTouchEvent(true)
                        }
                        // As Android's scrolling views do, content moves only by
                        // the distance travelled past the touch slop.
                        val slop = if (travel > 0) touchSlop else -touchSlop
                        if (scrollDirection == 0) {
                            lastNestedRawY = ev.rawY - (y - gestureStartY) + slop
                            lastTouchY = gestureStartY + slop
                        } else {
                            lastTouchX = gestureStartX + slop
                        }
                    }
                }

                if (isBeingDragged) {
                    dismissImeForDragIfNeeded()
                    // Whole pixels are applied; the remainder carries to the next
                    // move so slow drags keep pace with the finger.
                    if (nestsVertically) {
                        val dy = (lastNestedRawY - ev.rawY).toInt()
                        lastNestedRawY -= dy
                        lastTouchY = y
                        val edgeX = x / width.coerceAtLeast(1)
                        pullEdge(scrollNested(releaseEdge(dy, edgeX), ViewCompat.TYPE_TOUCH), edgeX)
                    } else if (scrollDirection == 0) {
                        val dy = (lastTouchY - y).toInt()
                        lastTouchY -= dy
                        val edgeX = x / width.coerceAtLeast(1)
                        pullEdge(scrollWithinContent(releaseEdge(dy, edgeX)), edgeX)
                    } else {
                        val dx = (lastTouchX - x).toInt()
                        lastTouchX -= dx
                        val edgeY = y / height.coerceAtLeast(1)
                        pullEdge(scrollWithinContent(releaseEdge(dx, 1f - edgeY)), 1f - edgeY)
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

            MotionEvent.ACTION_UP -> {
                isTouchTracking = false
                velocityTracker?.computeCurrentVelocity(1000, maxFlingVelocity.toFloat())
                var flingStarted = false
                if (pageSnapping == true) {
                    if (isBeingDragged) {
                        val velocity = if (scrollDirection == 0) {
                            velocityTracker?.getYVelocity(activePointerId)
                        } else {
                            velocityTracker?.getXVelocity(activePointerId)
                        }
                        flingStarted = settlePage(-(velocity?.toInt() ?: 0))
                    }
                } else if (scrollDirection == 0) {
                    val vy = velocityTracker?.getYVelocity(activePointerId)?.toInt() ?: 0
                    if (nestsVertically) {
                        // Fling callbacks go to the touch-phase parent, so they are
                        // dispatched before that phase ends. A parent may take the
                        // whole fling; otherwise it shares it as non-touch scroll.
                        val offered = abs(vy) > minFlingVelocity && !dispatchNestedPreFling(0f, -vy.toFloat())
                        if (offered) dispatchNestedFling(0f, -vy.toFloat(), true)
                        stopNestedScroll(ViewCompat.TYPE_TOUCH)
                        if (offered) {
                            // Unbounded: the parent may consume part of the fling.
                            startNestedScroll(ViewCompat.SCROLL_AXIS_VERTICAL, ViewCompat.TYPE_NON_TOUCH)
                            nestedFling = true
                            lastNestedFlingY = scrollY
                            flingShiftX = 0; flingShiftY = 0
                            scroller.fling(scrollX, scrollY, 0, -vy, 0, 0, Int.MIN_VALUE / 2, Int.MAX_VALUE / 2)
                            postInvalidateOnAnimation()
                            flingStarted = true
                        }
                    } else if (abs(vy) > minFlingVelocity) {
                        flingShiftX = 0; flingShiftY = 0
                        scroller.fling(scrollX, scrollY, 0, -vy, 0, 0, 0, maxScrollY)
                        postInvalidateOnAnimation()
                        flingStarted = true
                    }
                } else {
                    val vx = velocityTracker?.getXVelocity(activePointerId)?.toInt() ?: 0
                    if (abs(vx) > minFlingVelocity) {
                        flingShiftX = 0; flingShiftY = 0
                        scroller.fling(scrollX, scrollY, -vx, 0, 0, maxScrollX, 0, 0)
                        postInvalidateOnAnimation()
                        flingStarted = true
                    }
                }
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
                velocityTracker?.recycle()
                velocityTracker = null
                releaseEdges()
                if (!flingStarted) finishDeferredKeyboardWork()
            }

            MotionEvent.ACTION_CANCEL -> {
                if (pageSnapping == true && isBeingDragged) settlePage(0)
                if (nestsVertically) nestedScroll.stopNestedScroll(ViewCompat.TYPE_TOUCH)
                releaseEdges()
                isTouchTracking = false
                isBeingDragged = false
                activePointerId = MotionEvent.INVALID_POINTER_ID
                velocityTracker?.recycle()
                velocityTracker = null
                finishDeferredKeyboardWork()
            }
        }

        return true
    }

    private fun startsScrollDrag(along: Float, across: Float): Boolean =
        along > touchSlop && (pageSnapping == null || along > across)

    private val pageExtent: Int
        get() = if (scrollDirection == 0) height else width

    private fun settlePage(physicalVelocity: Int): Boolean {
        val extent = pageExtent
        if (extent <= 0) return false
        val physicalOffset = if (scrollDirection == 0) scrollY else scrollX
        val end = if (scrollDirection == 0) maxScrollY else maxScrollX
        val page = physicalOffset.toDouble() / extent
        // Use the existing Android fling threshold to select the adjacent
        // boundary in the release direction. A slow release rounds to center.
        val bias = when {
            physicalVelocity > minFlingVelocity -> 0.5
            physicalVelocity < -minFlingVelocity -> -0.5
            else -> 0.0
        }
        val target = ((page + bias).roundToInt().toLong() * extent)
            .coerceIn(0L, end.toLong()).toInt()
        return startPageSettlement(target - physicalOffset)
    }

    private fun startPageSettlement(delta: Int): Boolean {
        if (delta == 0) return false
        flingShiftX = 0
        flingShiftY = 0
        val vertical = scrollDirection == 0
        scroller.startScroll(scrollX, scrollY, if (vertical) 0 else delta, if (vertical) delta else 0)
        postInvalidateOnAnimation()
        return true
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        if (pageSnapping == null || !isScrollEnabled || pageExtent <= 0) return

        val end = if (scrollDirection == 0) maxScrollY else maxScrollX
        if (end <= 0) return
        info.className = if (scrollDirection == 0) "android.widget.ScrollView" else "android.widget.HorizontalScrollView"
        info.isScrollable = true
        val position = currentLogicalOffset() * density
        if (position < end - 0.5) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_FORWARD)
        if (position > 0.5) info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_BACKWARD)
    }

    override fun performAccessibilityAction(action: Int, arguments: Bundle?): Boolean {
        if (pageSnapping != null && isScrollEnabled && pageExtent > 0) {
            val direction = when (action) {
                AccessibilityNodeInfo.ACTION_SCROLL_FORWARD -> 1
                AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD -> -1
                else -> 0
            }
            if (direction != 0) {
                val page = (currentLogicalOffset() * density / pageExtent).roundToInt() + direction
                val (x, y) = physicalOffsetForLogical(page.toDouble() * pageExtent / density)
                val delta = if (scrollDirection == 0) y - scrollY else x - scrollX
                if (delta != 0) {
                    cancelActiveAnimation(interruptedByUser = true)
                    return startPageSettlement(delta)
                }
                return false
            }
        }
        return super.performAccessibilityAction(action, arguments)
    }

    private val nestsVertically: Boolean
        get() = isNestedScrollingEnabled && scrollDirection == 0

    override fun setNestedScrollingEnabled(enabled: Boolean) {
        if (!enabled) stopNestedScrolling()
        nestedScroll.isNestedScrollingEnabled = enabled
    }

    override fun isNestedScrollingEnabled(): Boolean = nestedScroll.isNestedScrollingEnabled

    override fun startNestedScroll(axes: Int): Boolean =
        nestedScroll.startNestedScroll(axes, ViewCompat.TYPE_TOUCH)

    override fun startNestedScroll(axes: Int, type: Int): Boolean =
        nestedScroll.startNestedScroll(axes, type)

    override fun stopNestedScroll() = nestedScroll.stopNestedScroll(ViewCompat.TYPE_TOUCH)

    override fun stopNestedScroll(type: Int) = nestedScroll.stopNestedScroll(type)

    override fun hasNestedScrollingParent(): Boolean =
        nestedScroll.hasNestedScrollingParent(ViewCompat.TYPE_TOUCH)

    override fun hasNestedScrollingParent(type: Int): Boolean = nestedScroll.hasNestedScrollingParent(type)

    override fun dispatchNestedScroll(
        dxConsumed: Int, dyConsumed: Int, dxUnconsumed: Int, dyUnconsumed: Int,
        offsetInWindow: IntArray?, type: Int, consumed: IntArray
    ) = nestedScroll.dispatchNestedScroll(
        dxConsumed, dyConsumed, dxUnconsumed, dyUnconsumed, offsetInWindow, type, consumed
    )

    override fun dispatchNestedScroll(
        dxConsumed: Int, dyConsumed: Int, dxUnconsumed: Int, dyUnconsumed: Int,
        offsetInWindow: IntArray?, type: Int
    ): Boolean = nestedScroll.dispatchNestedScroll(
        dxConsumed, dyConsumed, dxUnconsumed, dyUnconsumed, offsetInWindow, type
    )

    override fun dispatchNestedScroll(
        dxConsumed: Int, dyConsumed: Int, dxUnconsumed: Int, dyUnconsumed: Int,
        offsetInWindow: IntArray?
    ): Boolean = nestedScroll.dispatchNestedScroll(
        dxConsumed, dyConsumed, dxUnconsumed, dyUnconsumed, offsetInWindow, ViewCompat.TYPE_TOUCH
    )

    override fun dispatchNestedPreScroll(
        dx: Int, dy: Int, consumed: IntArray?, offsetInWindow: IntArray?, type: Int
    ): Boolean = nestedScroll.dispatchNestedPreScroll(dx, dy, consumed, offsetInWindow, type)

    override fun dispatchNestedPreScroll(
        dx: Int, dy: Int, consumed: IntArray?, offsetInWindow: IntArray?
    ): Boolean = nestedScroll.dispatchNestedPreScroll(dx, dy, consumed, offsetInWindow, ViewCompat.TYPE_TOUCH)

    override fun dispatchNestedFling(velocityX: Float, velocityY: Float, consumed: Boolean): Boolean =
        nestedScroll.dispatchNestedFling(velocityX, velocityY, consumed)

    override fun dispatchNestedPreFling(velocityX: Float, velocityY: Float): Boolean =
        nestedScroll.dispatchNestedPreFling(velocityX, velocityY)

    override fun onDetachedFromWindow() {
        stopNestedScrolling()
        super.onDetachedFromWindow()
    }

    private fun beginNestedTouch(ev: MotionEvent) {
        if (!nestsVertically) return
        lastNestedRawY = ev.rawY
        if (nestedFling) {
            nestedScroll.stopNestedScroll(ViewCompat.TYPE_NON_TOUCH)
            nestedFling = false
        }
        startNestedScroll(ViewCompat.SCROLL_AXIS_VERTICAL, ViewCompat.TYPE_TOUCH)
    }

    /** Offers [dy] to the parent first, scrolls the remainder, then reports what is left. */
    private fun scrollNested(requested: Int, type: Int): Int {
        var dy = requested
        nestedConsumed.fill(0)
        if (dispatchNestedPreScroll(0, dy, nestedConsumed, null, type)) {
            dy -= nestedConsumed[1]
        }
        // Measured against the content ends: a prepared-window hold in scrollTo
        // is not unconsumed scroll and must not reach the parent bar.
        val used = dy - scrollWithinContent(dy)
        nestedConsumed.fill(0)
        dispatchNestedScroll(0, used, 0, dy - used, null, type, nestedConsumed)
        return dy - used - nestedConsumed[1]
    }

    private fun stopNestedScrolling() {
        nestedScroll.stopNestedScroll(ViewCompat.TYPE_TOUCH)
        if (nestedFling) {
            nestedScroll.stopNestedScroll(ViewCompat.TYPE_NON_TOUCH)
            nestedFling = false
        }
    }

    /** Scrolls by [delta] on the active axis; returns the part beyond the content ends. */
    private fun scrollWithinContent(delta: Int): Int {
        val vertical = scrollDirection == 0
        val current = if (vertical) scrollY else scrollX
        val end = if (vertical) maxScrollY else maxScrollX
        val target = (current + delta).coerceIn(0, end)
        if (vertical) scrollBy(0, target - current) else scrollBy(target - current, 0)
        return current + delta - target
    }

    private val canOverscroll: Boolean
        get() = overScrollMode == OVER_SCROLL_ALWAYS ||
            overScrollMode == OVER_SCROLL_IF_CONTENT_SCROLLS &&
            (if (scrollDirection == 0) maxScrollY else maxScrollX) > 0

    private val edgeExtent: Float
        get() = (if (scrollDirection == 0) height else width).toFloat()

    /** Movement away from a stretched edge first relaxes it; returns the delta left. */
    private fun releaseEdge(delta: Int, displacement: Float): Int {
        val extent = edgeExtent
        if (extent <= 0f || delta == 0) return delta
        val edge = when {
            delta > 0 && EdgeEffectCompat.getDistance(edgeStart) != 0f -> edgeStart
            delta < 0 && EdgeEffectCompat.getDistance(edgeEnd) != 0f -> edgeEnd
            else -> return delta
        }
        val pull = if (edge === edgeStart) -delta / extent else delta / extent
        val released = EdgeEffectCompat.onPullDistance(edge, pull, displacement) * extent
        postInvalidateOnAnimation()
        return delta - (if (edge === edgeStart) -released else released).roundToInt()
    }

    /** Scroll beyond the content ends pulls the edge. */
    private fun pullEdge(beyond: Int, displacement: Float) {
        val extent = edgeExtent
        if (beyond == 0 || extent <= 0f || !canOverscroll) return
        if (beyond < 0) {
            EdgeEffectCompat.onPullDistance(edgeStart, -beyond / extent, displacement)
        } else {
            EdgeEffectCompat.onPullDistance(edgeEnd, beyond / extent, 1f - displacement)
        }
        postInvalidateOnAnimation()
    }

    private fun releaseEdges() {
        edgeStart.onRelease()
        edgeEnd.onRelease()
        postInvalidateOnAnimation()
    }

    private fun absorbAtEdge(atStart: Boolean, velocity: Float) {
        if (!canOverscroll) return
        (if (atStart) edgeStart else edgeEnd).onAbsorb(abs(velocity).toInt())
        postInvalidateOnAnimation()
    }

    override fun draw(canvas: Canvas) {
        super.draw(canvas)
        val vertical = scrollDirection == 0
        var animating = false
        if (!edgeStart.isFinished) {
            val save = canvas.save()
            if (vertical) {
                canvas.translate(scrollX.toFloat(), scrollY.toFloat())
                edgeStart.setSize(width, height)
            } else {
                canvas.translate(scrollX.toFloat(), (scrollY + height).toFloat())
                canvas.rotate(270f)
                edgeStart.setSize(height, width)
            }
            animating = edgeStart.draw(canvas)
            canvas.restoreToCount(save)
        }
        if (!edgeEnd.isFinished) {
            val save = canvas.save()
            canvas.translate((scrollX + width).toFloat(), (scrollY + if (vertical) height else 0).toFloat())
            if (vertical) {
                canvas.rotate(180f)
                edgeEnd.setSize(width, height)
            } else {
                canvas.rotate(90f)
                edgeEnd.setSize(height, width)
            }
            animating = edgeEnd.draw(canvas) || animating
            canvas.restoreToCount(save)
        }
        if (animating) postInvalidateOnAnimation()
    }

    override fun computeScroll() {
        if (nestedFling) {
            if (scroller.computeScrollOffset()) {
                val y = scroller.currY
                val dy = y - lastNestedFlingY
                lastNestedFlingY = y
                // Both owners exhausted: the fling has nowhere left to go.
                if (dy != 0) {
                    val left = scrollNested(dy, ViewCompat.TYPE_NON_TOUCH)
                    if (left != 0) {
                        absorbAtEdge(left < 0, scroller.currVelocity)
                        scroller.abortAnimation()
                    }
                }
                postInvalidateOnAnimation()
            } else {
                nestedScroll.stopNestedScroll(ViewCompat.TYPE_NON_TOUCH)
                nestedFling = false
                if (!isBeingDragged) finishDeferredKeyboardWork()
            }
            return
        }
        if (scroller.computeScrollOffset()) {
            val oldX = scrollX
            val oldY = scrollY
            val x = scroller.currX + flingShiftX
            val y = scroller.currY + flingShiftY
            if (oldX != x || oldY != y) {
                scrollTo(x, y)
            }
            // OverScroller stops at the content ends; the edge takes what remains.
            val end = if (scrollDirection == 0) maxScrollY else maxScrollX
            val position = if (scrollDirection == 0) y else x
            val previous = if (scrollDirection == 0) oldY else oldX
            if (position != previous && (position <= 0 || position >= end)) {
                absorbAtEdge(position <= 0, scroller.currVelocity)
                scroller.abortAnimation()
            }
            postInvalidateOnAnimation()
        } else if (!isBeingDragged) {
            finishDeferredKeyboardWork()
        }
    }

    fun cleanup() {
        stopNestedScrolling()
        edgeStart.finish()
        edgeEnd.finish()
        cancelActiveAnimation(interruptedByUser = false)
        if (!scroller.isFinished) {
            scroller.abortAnimation()
        }
        velocityTracker?.recycle()
        velocityTracker = null
        pendingPreparedLogicalOffset = null
        isTouchTracking = false
        onScroll = null
        onScrollAnimationEnd = null
    }
}

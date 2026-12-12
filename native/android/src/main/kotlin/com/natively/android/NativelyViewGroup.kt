package com.natively.android

import android.content.Context
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup

/**
 * Android ViewGroup host for Natively content.
 *
 * Core architectural invariant:
 * Natively structural layout is entirely owned by Dart.
 * Native Android layout systems (LinearLayout, ConstraintLayout, RelativeLayout)
 * must NEVER determine Natively structural geometry.
 *
 * [NativelyViewGroup] positions each child view strictly at the exact device-pixel
 * coordinates computed by Dart's layout engine.
 */
open class NativelyViewGroup @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : ViewGroup(context, attrs, defStyleAttr) {

    internal var hostedPreferredWidth: Double? = null
    internal var listTileChildSlot: Int? = null
    internal var hostedPreferredHeight: Double? = null
    internal var stockAlertTheme: NativelyThemePalette? = null

    // Only sheet presentation wrappers return Dart content extent to Material.
    // The offer is captured before measuring children and never from their size.
    internal var measuresSheetContent = false
    internal var fillsSheetViewport = false
    internal var measuresFloatingDialogContent = false
    internal var sheetMeasureOffer: Pair<Int, Int>? = null
        private set

    private val publicationBlockedChildren = mutableSetOf<View>()
    private var consumingBlockedTouch = false
    private var inputBlocked = false
    private var consumingOwnTouch = false

    // Presentation measurement supplies only the content coordinate origin.
    // Canonical child frames and sizes remain Dart-owned.
    internal var presentationContentOrigin = android.graphics.Point()
        set(value) {
            if (field == value) return
            field = value
            requestLayout()
        }

    /** Rejects new touch streams in one held old branch without disturbing a
     * stream already dispatched to a platform owner before publication OPEN. */
    fun blockPublishedChildInput(child: View) {
        require(child.parent === this)
        publicationBlockedChildren.add(child)
    }

    fun clearPublishedChildInput(child: View? = null) {
        if (child == null) publicationBlockedChildren.clear()
        else publicationBlockedChildren.remove(child)
        consumingBlockedTouch = false
    }

    /** A covered route remains drawable but must not admit a new touch stream.
     * An already dispatched stream keeps its native owner through its terminal event. */
    fun setInputBlocked(blocked: Boolean) {
        inputBlocked = blocked
    }

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) {
            consumingOwnTouch = inputBlocked
            consumingBlockedTouch = publicationBlockedChildren.any { child ->
                child.parent === this &&
                    event.x >= child.left && event.x < child.right &&
                    event.y >= child.top && event.y < child.bottom
            }
        }
        if (consumingOwnTouch || consumingBlockedTouch) {
            if (event.actionMasked == MotionEvent.ACTION_UP ||
                event.actionMasked == MotionEvent.ACTION_CANCEL) {
                consumingOwnTouch = false
                consumingBlockedTouch = false
            }
            return true
        }
        return super.dispatchTouchEvent(event)
    }

    init {
        // Flutter-style proxy/layout wrappers do not clip overflowing children
        // unless an explicit clipping primitive asks them to. Android
        // ViewGroup defaults clipChildren to true, which made Transform and
        // other transparent Natively wrappers silently crop translated content
        // even when Clip.none was requested.
        //
        // Keep platform clipping disabled here. Explicit Natively clipping is
        // applied in dispatchDraw() from clipBehavior/customClipPath below.
        clipChildren = false
        clipToPadding = false

        if (android.os.Build.VERSION.SDK_INT >= 30) {
            setWindowInsetsAnimationCallback(object : android.view.WindowInsetsAnimation.Callback(
                DISPATCH_MODE_CONTINUE_ON_SUBTREE
            ) {
                override fun onProgress(
                    insets: android.view.WindowInsets,
                    runningAnimations: MutableList<android.view.WindowInsetsAnimation>
                ): android.view.WindowInsets {
                    if (this@NativelyViewGroup === NativelyAndroidHost.shared.rootView) {
                        NativelyAndroidHost.shared.onWindowInsetsChanged(insets)
                    }
                    return insets
                }
            })
        }
    }

    /**
     * Exact layout parameters carrying Dart-calculated device pixel bounds.
     */
    class LayoutParams(
        var x: Int = 0,
        var y: Int = 0,
        width: Int = 0,
        height: Int = 0
    ) : ViewGroup.LayoutParams(width, height) {
        // Only native Fragment viewports opt in. Registry node frames remain
        // authoritative for every Dart-materialized child.
        internal var fillsPresentationBounds = false
    }

    override fun generateDefaultLayoutParams(): ViewGroup.LayoutParams {
        return LayoutParams(0, 0, ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
    }

    override fun checkLayoutParams(p: ViewGroup.LayoutParams?): Boolean {
        return p is LayoutParams
    }

    override fun generateLayoutParams(p: ViewGroup.LayoutParams?): ViewGroup.LayoutParams {
        return if (p is LayoutParams) {
            LayoutParams(p.x, p.y, p.width, p.height).also { it.fillsPresentationBounds = p.fillsPresentationBounds }
        } else {
            LayoutParams(0, 0, p?.width ?: 0, p?.height ?: 0)
        }
    }

    /**
     * Measures children with exact constraints determined by Dart layout.
     */
    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        if (measuresSheetContent) {
            val heightMode = MeasureSpec.getMode(heightMeasureSpec)
            check(MeasureSpec.getMode(widthMeasureSpec) != MeasureSpec.UNSPECIFIED &&
                heightMode != MeasureSpec.UNSPECIFIED)
            val measuredHeight = MeasureSpec.getSize(heightMeasureSpec)
            // A floating Window first offers AT_MOST and then places its child
            // at the chosen exact size. The placement pass does not change the
            // available height for the next ordinary Dart layout.
            val availableHeight = if (measuresFloatingDialogContent && heightMode == MeasureSpec.EXACTLY) {
                sheetMeasureOffer?.second ?: measuredHeight
            } else measuredHeight
            sheetMeasureOffer = MeasureSpec.getSize(widthMeasureSpec) to availableHeight
        }
        for (i in 0 until childCount) {
            val child = getChildAt(i)
            if (child.visibility == GONE) continue

            val lp = child.layoutParams as? LayoutParams
            if (lp?.fillsPresentationBounds == true) {
                child.measure(widthMeasureSpec, heightMeasureSpec)
            } else if (lp != null && lp.width >= 0 && lp.height >= 0) {
                child.measure(
                    MeasureSpec.makeMeasureSpec(lp.width, MeasureSpec.EXACTLY),
                    MeasureSpec.makeMeasureSpec(lp.height, MeasureSpec.EXACTLY)
                )
            } else {
                child.measure(widthMeasureSpec, heightMeasureSpec)
            }
        }

        val width = getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val height = if (measuresSheetContent && !fillsSheetViewport && childCount > 0) {
            resolveSize(getChildAt(0).measuredHeight, heightMeasureSpec)
        } else getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)
        setMeasuredDimension(width, height)
    }

    /**
     * Direct positioning: Places each child at its Dart-specified offset.
     */
    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        for (i in 0 until childCount) {
            val child = getChildAt(i)
            if (child.visibility == GONE) continue

            val lp = child.layoutParams as? LayoutParams
            if (lp?.fillsPresentationBounds == true) {
                child.layout(0, 0, r - l, b - t)
            } else if (lp != null) {
                val x = lp.x + presentationContentOrigin.x
                val y = lp.y + presentationContentOrigin.y
                child.layout(x, y, x + lp.width, y + lp.height)
            }
        }
        // A native container can move the viewport without resizing it.
        if (changed && this === NativelyAndroidHost.shared.rootView) {
            NativelyAndroidHost.shared.updateEnvironment()
        }
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        if (this === NativelyAndroidHost.shared.rootView) {
            NativelyAndroidHost.shared.updateEnvironment()
        }
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        if (this === NativelyAndroidHost.shared.rootView) {
            NativelyAndroidHost.shared.refreshMeasurementEnvironment()
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (this === NativelyAndroidHost.shared.rootView) {
            NativelyAndroidHost.shared.refreshMeasurementEnvironment()
        }
    }

    override fun onWindowFocusChanged(hasWindowFocus: Boolean) {
        super.onWindowFocusChanged(hasWindowFocus)
        if (hasWindowFocus && this === NativelyAndroidHost.shared.rootView) {
            NativelyAndroidHost.shared.refreshMeasurementEnvironment()
        }
    }

    override fun onApplyWindowInsets(insets: android.view.WindowInsets): android.view.WindowInsets {
        if (this === NativelyAndroidHost.shared.rootView) {
            // The sampler intersects window-coordinate regions with this viewport;
            // an ancestor may already have consumed the dispatched inset object.
            NativelyAndroidHost.shared.onWindowInsetsChanged(rootWindowInsets ?: insets)
        }
        return super.onApplyWindowInsets(insets)
    }

    /**
     * Phase 9 clipping ABI (0: none, 1: geometry clip).
     * Dart normalises hardEdge and antiAlias to the same geometry clip; exact
     * clip-quality fidelity and antiAliasWithSaveLayer are deferred.
     */
    var clipBehavior: Int = 0
        set(value) {
            field = value

            // Never delegate this to ViewGroup.clipChildren. That flag clips to
            // the rectangular ViewGroup bounds and also changes the semantics
            // of otherwise transparent wrappers. Natively owns clipping
            // explicitly in dispatchDraw(), where the requested decoration/
            // rounded/oval path is available.
            clipChildren = false
            clipToPadding = false
            invalidate()
        }

    /**
     * Custom clip path for this view group itself (e.g. from Stack or ClipPath).
     */
    var customClipPath: android.graphics.Path? = null
        set(value) {
            field = value
            invalidate()
        }

    val childClipPaths = HashMap<View, android.graphics.Path>()

    fun setChildClipPath(child: View, path: android.graphics.Path?) {
        if (path != null) {
            childClipPaths[child] = path
        } else {
            childClipPaths.remove(child)
        }
        invalidate()
    }

    override fun removeView(view: View?) {
        if (view != null) {
            childClipPaths.remove(view)
        }
        super.removeView(view)
    }

    override fun removeViewAt(index: Int) {
        val child = getChildAt(index)
        if (child != null) {
            childClipPaths.remove(child)
        }
        super.removeViewAt(index)
    }

    override fun dispatchDraw(canvas: android.graphics.Canvas) {
        if (clipBehavior != 0) {
            val saveCount = canvas.save()
            val path = customClipPath
            if (path != null) {
                canvas.clipPath(path)
            } else {
                canvas.clipRect(0, 0, width, height)
            }
            super.dispatchDraw(canvas)
            canvas.restoreToCount(saveCount)
        } else {
            super.dispatchDraw(canvas)
        }
    }

    override fun drawChild(canvas: android.graphics.Canvas, child: View, drawingTime: Long): Boolean {
        val path = childClipPaths[child]
        if (path != null) {
            val saveCount = canvas.save()
            canvas.translate(child.left.toFloat(), child.top.toFloat())
            canvas.clipPath(path)
            canvas.translate(-child.left.toFloat(), -child.top.toFloat())
            val res = super.drawChild(canvas, child, drawingTime)
            canvas.restoreToCount(saveCount)
            return res
        }
        return super.drawChild(canvas, child, drawingTime)
    }

    /**
     * Updates a child view's frame directly from Dart layout results.
     */
    fun setChildFrame(child: View, x: Int, y: Int, width: Int, height: Int) {
        val lp = (child.layoutParams as? LayoutParams) ?: LayoutParams()
        lp.x = x
        lp.y = y
        lp.width = width
        lp.height = height
        child.layoutParams = lp
        val localX = x + presentationContentOrigin.x
        val localY = y + presentationContentOrigin.y

        // Measure at the committed allocation before layout. Otherwise TextView
        // can record its previous wrapping in a display list; a later measure at
        // unchanged bounds need not invalidate that recorded content.
        child.measure(
            MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY)
        )
        child.layout(localX, localY, localX + width, localY + height)
    }
}

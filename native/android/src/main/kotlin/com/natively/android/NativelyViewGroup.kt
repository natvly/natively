package com.natively.android

import android.content.Context
import android.util.AttributeSet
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

    /**
     * Exact layout parameters carrying Dart-calculated device pixel bounds.
     */
    class LayoutParams(
        var x: Int = 0,
        var y: Int = 0,
        width: Int = 0,
        height: Int = 0
    ) : ViewGroup.LayoutParams(width, height)

    override fun generateDefaultLayoutParams(): ViewGroup.LayoutParams {
        return LayoutParams(0, 0, ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
    }

    override fun checkLayoutParams(p: ViewGroup.LayoutParams?): Boolean {
        return p is LayoutParams
    }

    override fun generateLayoutParams(p: ViewGroup.LayoutParams?): ViewGroup.LayoutParams {
        return if (p is LayoutParams) {
            LayoutParams(p.x, p.y, p.width, p.height)
        } else {
            LayoutParams(0, 0, p?.width ?: 0, p?.height ?: 0)
        }
    }

    /**
     * Measures children with exact constraints determined by Dart layout.
     */
    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        for (i in 0 until childCount) {
            val child = getChildAt(i)
            if (child.visibility == GONE) continue

            val lp = child.layoutParams as? LayoutParams
            if (lp != null && lp.width >= 0 && lp.height >= 0) {
                child.measure(
                    MeasureSpec.makeMeasureSpec(lp.width, MeasureSpec.EXACTLY),
                    MeasureSpec.makeMeasureSpec(lp.height, MeasureSpec.EXACTLY)
                )
            } else {
                child.measure(widthMeasureSpec, heightMeasureSpec)
            }
        }

        val width = getDefaultSize(suggestedMinimumWidth, widthMeasureSpec)
        val height = getDefaultSize(suggestedMinimumHeight, heightMeasureSpec)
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
            if (lp != null) {
                child.layout(lp.x, lp.y, lp.x + lp.width, lp.y + lp.height)
            }
        }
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
        child.layout(x, y, x + width, y + height)
    }
}

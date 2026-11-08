package com.natively.android

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Shader
import android.text.Layout
import android.text.Spanned
import android.text.TextUtils
import android.text.style.AbsoluteSizeSpan
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.TextView
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/** A passive native leaf, not a structural layout container. The root alone
 * owns the constrained allocation and accessibility. TextView owns glyphs. */
internal class NativelyParagraph(context: Context) : ViewGroup(context) {
    val textView = NativelySelectableTextView(context).apply { prepare(this) }

    var softWrap = true
    var overflow = 0
    var lineLimit = Int.MAX_VALUE
    var explicitAccessibilityLabel: String? = null

    private val maskPaint = Paint().apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    internal var metrics = Metrics()
        private set

    init {
        isClickable = false
        isFocusable = false
        clipChildren = true
        clipToPadding = false
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
        addView(textView)
    }

    fun contentDidChange() {
        contentDescription = explicitAccessibilityLabel ?: textView.text
        requestLayout()
        invalidate()
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        info.className = TextView::class.java.name
        info.text = contentDescription
        info.isClickable = false
        info.isFocusable = false
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(resolveSize(0, widthMeasureSpec), resolveSize(0, heightMeasureSpec))
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        metrics = configure(textView, width, softWrap, overflow, lineLimit)
        val x = if (textView.layoutDirection == LAYOUT_DIRECTION_RTL) width - metrics.paintWidth else 0
        textView.layout(x, 0, x + metrics.paintWidth, metrics.height)
        clipChildren = overflow != 3
    }

    override fun dispatchDraw(canvas: Canvas) {
        val allocation = canvas.save()
        if (overflow != 3) canvas.clipRect(0, 0, width, height)
        drawParagraph(canvas)
        canvas.restoreToCount(allocation)
    }

    private fun drawParagraph(canvas: Canvas) {
        if (overflow != 1 || width == 0 || height == 0) {
            super.dispatchDraw(canvas)
            return
        }
        val horizontal = metrics.paintWidth > width
        val vertical = metrics.unlimitedHeight > height || metrics.hiddenLines
        if (!horizontal && !vertical) {
            super.dispatchDraw(canvas)
            return
        }

        val extent = min(if (horizontal) width.toFloat() else height.toFloat(),
            if (horizontal) textView.paint.measureText("\u2026") else
                (textView.paint.fontMetrics.descent - textView.paint.fontMetrics.ascent) / 2)
        if (extent <= 0) {
            super.dispatchDraw(canvas)
            return
        }
        val layer = canvas.saveLayer(0f, 0f, width.toFloat(), height.toFloat(), null)
        super.dispatchDraw(canvas)
        val rtl = horizontal && textView.layoutDirection == LAYOUT_DIRECTION_RTL
        maskPaint.shader = if (horizontal) LinearGradient(
            if (rtl) extent else width - extent, 0f,
            if (rtl) 0f else width.toFloat(), 0f,
            Color.BLACK, Color.TRANSPARENT, Shader.TileMode.CLAMP
        ) else LinearGradient(0f, height - extent, 0f, height.toFloat(),
            Color.BLACK, Color.TRANSPARENT, Shader.TileMode.CLAMP)
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), maskPaint)
        canvas.restoreToCount(layer)
        maskPaint.shader = null
    }

    data class Metrics(
        val width: Int = 0,
        val height: Int = 0,
        val baseline: Int = 0,
        val paintWidth: Int = 0,
        val naturalWidth: Float = 0f,
        val unlimitedHeight: Int = 0,
        val hiddenLines: Boolean = false
    )

    companion object {
        fun prepare(view: TextView) {
            view.setTextIsSelectable(false)
            view.isClickable = false
            view.isFocusable = false
            view.isLongClickable = false
            view.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            view.setPadding(0, 0, 0, 0)
            view.includeFontPadding = false
            view.breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
            view.hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
            view.gravity = android.view.Gravity.TOP or android.view.Gravity.START
        }

        /** Measurement and mounted rendering share native TextView configuration.
         * A null width requests native intrinsic width, not a device fallback. */
        fun configure(view: TextView, width: Int?, wrap: Boolean, overflow: Int, limit: Int): Metrics {
            view.ellipsize = null
            view.maxLines = Int.MAX_VALUE
            view.setHorizontallyScrolling(true)
            val unspecified = MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED)
            view.measure(unspecified, unspecified)
            view.layout(0, 0, view.measuredWidth, view.measuredHeight)
            val unwrapped = requireNotNull(view.layout)
            val natural = (0 until unwrapped.lineCount).maxOfOrNull {
                unwrapped.getLineRight(it) - unwrapped.getLineLeft(it)
            } ?: 0f
            val allocation = width ?: ceil(natural.toDouble()).toInt()
            var cap = limit
            if (overflow == 2 && cap == Int.MAX_VALUE) {
                val first = (0 until unwrapped.lineCount).firstOrNull {
                    unwrapped.getLineRight(it) - unwrapped.getLineLeft(it) > allocation
                }
                if (first != null) cap = first + 1
            }

            val paintWidth = if (wrap || overflow == 2) allocation else max(allocation, ceil(natural.toDouble()).toInt())
            view.setHorizontallyScrolling(false)
            view.measure(MeasureSpec.makeMeasureSpec(paintWidth, MeasureSpec.EXACTLY), unspecified)
            view.layout(0, 0, paintWidth, view.measuredHeight)
            val unlimitedHeight = view.measuredHeight
            val unlimitedLines = view.layout?.lineCount ?: 0
            view.maxLines = cap
            view.ellipsize = if (overflow == 2) TextUtils.TruncateAt.END else null
            view.measure(MeasureSpec.makeMeasureSpec(paintWidth, MeasureSpec.EXACTLY), unspecified)
            view.layout(0, 0, paintWidth, view.measuredHeight)
            val final = requireNotNull(view.layout)
            val lines = min(final.lineCount, cap)
            val used = (0 until lines).maxOfOrNull { final.getLineRight(it) - final.getLineLeft(it) } ?: 0f

            // TextView rounds an all-zero font paragraph to a one-pixel line.
            // The resolved zero-scale contract has no glyphs or line metrics;
            // nonzero attributed runs must still use native paragraph metrics.
            val spans = (view.text as? Spanned)?.getSpans(0, view.text.length, AbsoluteSizeSpan::class.java)
            if (view.textSize == 0f && spans.orEmpty().all { it.size == 0 }) {
                return Metrics(paintWidth = paintWidth)
            }

            return Metrics(min(allocation, ceil(used.toDouble()).toInt()), view.measuredHeight,
                if (lines == 0) 0 else final.getLineBaseline(0), paintWidth, natural,
                unlimitedHeight, unlimitedLines > cap)
        }
    }
}

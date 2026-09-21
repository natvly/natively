package com.natively.android

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.TextPaint
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.text.style.MetricAffectingSpan
import android.util.TypedValue
import android.widget.TextView

/**
 * Metric-affecting span to apply Typeface across all Android API levels.
 */
class CustomTypefaceSpan(val typeface: Typeface) : MetricAffectingSpan() {
    override fun updateDrawState(ds: TextPaint) {
        ds.typeface = typeface
    }
    override fun updateMeasureState(paint: TextPaint) {
        paint.typeface = typeface
    }
}

/**
 * Shared text-style resolution for native Android measurement and TextView rendering.
 *
 * Invariant: ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
 */
object NativelyTextStyleResolver {
    fun resolveTypeface(
        context: Context?,
        fontFamily: String?,
        fontWeight: Int,
        fontStyle: Int
    ): Typeface {
        val baseTypeface = if (!fontFamily.isNullOrEmpty()) {
            Typeface.create(fontFamily, Typeface.NORMAL)
        } else {
            Typeface.DEFAULT
        }

        val isItalic = (fontStyle == 1)
        val targetWeight = if (fontWeight in 100..900) fontWeight else 400

        return if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
            Typeface.create(baseTypeface, targetWeight, isItalic)
        } else {
            val isBold = targetWeight >= 700
            val styleFlags = when {
                isBold && isItalic -> Typeface.BOLD_ITALIC
                isBold -> Typeface.BOLD
                isItalic -> Typeface.ITALIC
                else -> Typeface.NORMAL
            }
            Typeface.create(baseTypeface, styleFlags)
        }
    }


    /**
     * Resolves Natively logical font size to physical pixels. Natively keeps
     * text scaling explicit in Natively's environment identity. Measurement
     * and rendering both use ordinary display density here; the Phase 10
     * textScaleFactor is applied deliberately rather than implicitly through SP.
     */
    fun resolveTextSizePx(
        fontSize: Double,
        density: Float,
        textScaleFactor: Double = 1.0
    ): Float {
        val effectiveSize = (if (fontSize > 0.0) fontSize else 14.0) *
            (if (textScaleFactor > 0.0) textScaleFactor else 1.0)
        return (effectiveSize * density).toFloat()
    }

    /** Applies the exact effective metric style used by measurement. */
    fun applyMetricStyle(
        textView: TextView,
        context: Context?,
        fontFamily: String?,
        fontSize: Double,
        fontWeight: Int,
        fontStyle: Int,
        density: Float
    ) {
        textView.typeface = resolveTypeface(
            context,
            fontFamily,
            fontWeight,
            fontStyle
        )
        textView.setTextSize(
            TypedValue.COMPLEX_UNIT_PX,
            resolveTextSizePx(fontSize, density)
        )
    }

    fun resolveColor(argb: Long): Int {
        return argb.toInt()
    }

    fun buildSpannable(
        attrText: NativelyAttributedText,
        context: Context?,
        density: Float
    ): SpannableStringBuilder {
        val ssb = SpannableStringBuilder(attrText.text)
        val textLen = attrText.text.length
        for (run in attrText.runs) {
            val start = run.start.toInt()
            val end = run.end.toInt()
            if (start < 0 || end > textLen || start >= end) continue

            val sizePx = Math.round(run.fontSize * density).toInt()
            if (sizePx > 0) {
                ssb.setSpan(
                    AbsoluteSizeSpan(sizePx),
                    start,
                    end,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }

            val typeface = resolveTypeface(
                context,
                run.fontFamily,
                run.fontWeight,
                run.fontStyle
            )
            ssb.setSpan(
                CustomTypefaceSpan(typeface),
                start,
                end,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
            )

            if (run.color != null) {
                ssb.setSpan(
                    ForegroundColorSpan(resolveColor(run.color)),
                    start,
                    end,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }
        }
        return ssb
    }
}

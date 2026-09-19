package com.natively.android

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.util.TypedValue
import android.widget.TextView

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
}

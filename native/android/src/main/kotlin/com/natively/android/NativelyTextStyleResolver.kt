package com.natively.android

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface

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

    fun resolveColor(argb: Long): Int {
        return argb.toInt()
    }
}

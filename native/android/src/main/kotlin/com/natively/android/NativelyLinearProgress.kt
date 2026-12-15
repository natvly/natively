package com.natively.android

import android.content.Context
import android.view.ContextThemeWrapper
import android.view.View
import android.view.accessibility.AccessibilityNodeInfo
import androidx.core.view.ViewCompat
import com.google.android.material.R
import com.google.android.material.progressindicator.LinearProgressIndicator
import java.text.NumberFormat
import kotlin.math.roundToInt

/** Retains one stock MDC indicator while its active drawable changes mode. */
internal class NativelyLinearProgress(context: Context) : LinearProgressIndicator(
    ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar)
) {
    private var requestedValue: Double? = null

    init {
        max = 10_000
        isIndeterminate = true
    }

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        info.rangeInfo = requestedValue?.let {
            AccessibilityNodeInfo.RangeInfo.obtain(
                AccessibilityNodeInfo.RangeInfo.RANGE_TYPE_FLOAT, 0f, 1f, it.toFloat()
            )
        }
    }

    fun applyProperty(name: String, value: NativelyValue): Boolean {
        when (name) {
            "linearProgressValue" -> setRequestedValue((value as? NativelyValue.DoubleValue)?.value)
            "semanticsLabel" -> {
                val label = (value as? NativelyValue.StringValue)?.value
                contentDescription = label
                importantForAccessibility = if (label == "") {
                    View.IMPORTANT_FOR_ACCESSIBILITY_NO
                } else {
                    View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
                }
            }
            "textDirection" -> {
                layoutDirection = when ((value as? NativelyValue.StringValue)?.value) {
                    "ltr" -> View.LAYOUT_DIRECTION_LTR
                    "rtl" -> View.LAYOUT_DIRECTION_RTL
                    else -> View.LAYOUT_DIRECTION_INHERIT
                }
            }
            else -> return false
        }
        return true
    }

    private fun setRequestedValue(value: Double?) {
        if (requestedValue == value) return
        requestedValue = value
        isIndeterminate = value == null
        if (value != null) setProgressCompat((value * max).roundToInt(), false)
        val locale = context.resources.configuration.locales[0]
        ViewCompat.setStateDescription(
            this,
            value?.let { NumberFormat.getPercentInstance(locale).format(it) }
        )
    }

    companion object {
        fun validProperty(name: String, value: NativelyValue): Boolean = when (name) {
            "linearProgressValue" -> value is NativelyValue.NullValue ||
                value is NativelyValue.DoubleValue && value.value in 0.0..1.0
            "semanticsLabel" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue
            "textDirection" -> value is NativelyValue.NullValue ||
                value is NativelyValue.StringValue && (value.value == "ltr" || value.value == "rtl")
            else -> false
        }
    }
}

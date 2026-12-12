package com.natively.android

import android.content.Context
import android.view.ContextThemeWrapper
import com.google.android.material.R
import com.google.android.material.materialswitch.MaterialSwitch

/** A stock MDC switch. Only the checked listener distinguishes host writes. */
internal class NativelySwitch(context: Context) : MaterialSwitch(
    ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar)
) {
    private var applyingChecked = false

    var onValueChanged: ((Boolean) -> Unit)? = null

    init {
        setOnCheckedChangeListener { _, value ->
            if (!applyingChecked && isEnabled) onValueChanged?.invoke(value)
        }
    }

    fun applyChecked(value: Boolean) {
        if (isChecked == value) return
        applyingChecked = true
        try {
            isChecked = value
        } finally {
            applyingChecked = false
        }
    }

    companion object {
        fun validProperty(name: String, value: NativelyValue): Boolean = when (name) {
            "checked", "enabled" -> value is NativelyValue.BoolValue
            "semanticsLabel" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue
            else -> false
        }
    }
}

package com.natively.android

import android.content.Context
import android.view.ContextThemeWrapper
import android.view.MotionEvent
import android.view.View
import com.google.android.material.R
import com.google.android.material.slider.Slider
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Reports values from stock MDC tracking and direct native adjustment. */
internal class NativelySlider(context: Context) : Slider(
    ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar)
) {
    private var touchTracking = false
    private var dispatchingTouch = false
    private var dispatchingCancel = false

    var onPositionReport: ((ByteArray) -> Unit)? = null

    init {
        addOnSliderTouchListener(object : OnSliderTouchListener {
            override fun onStartTrackingTouch(slider: Slider) {
                touchTracking = true
            }

            override fun onStopTrackingTouch(slider: Slider) {
                // Report the endpoint after the stock touch handler returns.
            }
        })
        addOnChangeListener { _, position, fromUser ->
            if (fromUser && isEnabled && !dispatchingCancel) {
                if (dispatchingTouch) touchTracking = true
                report(if (touchTracking) 0 else 2, position)
            }
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        val action = event.actionMasked
        dispatchingTouch = true
        dispatchingCancel = action == MotionEvent.ACTION_CANCEL
        try {
            return super.onTouchEvent(event)
        } finally {
            dispatchingTouch = false
            dispatchingCancel = false
            if (touchTracking &&
                (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL)
            ) {
                touchTracking = false
                report(1, value)
            }
        }
    }

    fun applyPosition(position: Float) {
        if (!touchTracking && value != position) value = position
    }

    fun applyDirection(direction: String?) {
        layoutDirection = when (direction) {
            "ltr" -> View.LAYOUT_DIRECTION_LTR
            "rtl" -> View.LAYOUT_DIRECTION_RTL
            else -> View.LAYOUT_DIRECTION_INHERIT
        }
    }

    private fun report(phase: Int, position: Float) {
        val callback = onPositionReport ?: return
        val payload = ByteBuffer.allocate(5).order(ByteOrder.LITTLE_ENDIAN)
        payload.put(phase.toByte()).putFloat(position)
        callback(payload.array())
    }

    companion object {
        fun validProperty(name: String, value: NativelyValue): Boolean = when (name) {
            "sliderPosition" -> value is NativelyValue.DoubleValue &&
                value.value in 0.0..1.0 && value.value.toFloat().toDouble() == value.value
            "enabled" -> value is NativelyValue.BoolValue
            "semanticsLabel" -> value is NativelyValue.NullValue || value is NativelyValue.StringValue
            "textDirection" -> value is NativelyValue.NullValue ||
                value is NativelyValue.StringValue && (value.value == "ltr" || value.value == "rtl")
            else -> false
        }
    }
}

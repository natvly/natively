package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.view.ContextThemeWrapper
import android.view.View
import android.view.accessibility.AccessibilityNodeInfo
import com.google.android.material.R
import com.google.android.material.progressindicator.CircularProgressIndicator
import kotlin.math.roundToInt

/** MDC owns drawing and its attachment/visibility animation lifecycle. */
internal class NativelyCircularProgress(context: Context) : CircularProgressIndicator(context) {
    var properties: Map<String, NativelyValue> = emptyMap()

    override fun onInitializeAccessibilityNodeInfo(info: AccessibilityNodeInfo) {
        super.onInitializeAccessibilityNodeInfo(info)
        val value = (properties["progressValue"] as? NativelyValue.DoubleValue)?.value
        if (value != null) {
            info.rangeInfo = AccessibilityNodeInfo.RangeInfo.obtain(
                AccessibilityNodeInfo.RangeInfo.RANGE_TYPE_FLOAT, 0f, 1f, value.toFloat())
        }
    }

    fun configure(next: Map<String, NativelyValue>) {
        if (properties == next) return
        val brightness = (next.getValue("progressBrightness") as NativelyValue.IntValue).value.toInt()
        val variant = (next["progressAndroidVariant"] as? NativelyValue.StringValue)?.value
        val defaults = makeDefaults(context, brightness, variant)
        val density = context.resources.displayMetrics.density
        fun color(name: String) = next[name].paintArgb(context)
        fun pixels(name: String) = (next[name] as? NativelyValue.DoubleValue)?.value?.let { (it * density).roundToInt() }

        val colors = color("progressColor")?.let { intArrayOf(it) } ?: defaults.indicatorColor
        if (!indicatorColor.contentEquals(colors)) setIndicatorColor(*colors)
        val track = color("progressTrackColor") ?: defaults.trackColor
        if (trackColor != track) trackColor = track
        val thickness = pixels("progressStrokeWidth") ?: defaults.trackThickness

        // Shrink thickness before diameter, grow diameter before thickness. MDC
        // otherwise clamps an intermediate pair and can retain the wrong size.
        if (thickness < trackThickness) trackThickness = thickness
        if (indicatorSize != defaults.indicatorSize) indicatorSize = defaults.indicatorSize
        if (trackThickness != thickness) trackThickness = thickness
        if (indicatorInset != defaults.indicatorInset) indicatorInset = defaults.indicatorInset
        if (waveAmplitude != defaults.waveAmplitude) waveAmplitude = defaults.waveAmplitude
        if (wavelengthDeterminate != defaults.wavelengthDeterminate) setWavelengthDeterminate(defaults.wavelengthDeterminate)
        if (wavelengthIndeterminate != defaults.wavelengthIndeterminate) setWavelengthIndeterminate(defaults.wavelengthIndeterminate)
        val gap = pixels("progressTrackGap") ?: defaults.indicatorTrackGapSize
        if (indicatorTrackGapSize != gap) indicatorTrackGapSize = gap
        layoutDirection = if (next["progressDirection"] == NativelyValue.IntValue(0)) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR

        val value = (next["progressValue"] as? NativelyValue.DoubleValue)?.value
        val indeterminate = value == null
        if (isIndeterminate != indeterminate) isIndeterminate = indeterminate
        max = 10000
        if (value != null) setProgressCompat((value * 10000).roundToInt(), false)

        val label = (next["semanticsLabel"] as? NativelyValue.StringValue)?.value
        val status = (next["semanticsValue"] as? NativelyValue.StringValue)?.value
            ?: value?.let { "${(it * 100).roundToInt()}%" }
        contentDescription = label
        androidx.core.view.ViewCompat.setStateDescription(this, status)
        importantForAccessibility = if (label == "") View.IMPORTANT_FOR_ACCESSIBILITY_NO else View.IMPORTANT_FOR_ACCESSIBILITY_AUTO
        properties = next.toMap()
    }

    /** Preserve the native progress/animation lifecycle during palette changes. */
    fun refreshAdaptiveColorPaint() {
        properties["progressColor"].paintArgb(context)?.let {
            if (!indicatorColor.contentEquals(intArrayOf(it))) setIndicatorColor(it)
        }
        properties["progressTrackColor"].paintArgb(context)?.let {
            if (trackColor != it) trackColor = it
        }
    }

    companion object {
        fun themed(context: Context, brightness: Int): Context {
            val config = Configuration(context.resources.configuration)
            config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (brightness == 0) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            return ContextThemeWrapper(context.createConfigurationContext(config),
                R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        }

        fun makeDefaults(context: Context, brightness: Int, variant: String? = null): CircularProgressIndicator {
            val nativeContext = themed(context, brightness)
            return CircularProgressIndicator(nativeContext).apply {
                when (variant) {
                    "wavy" -> {
                        // Resolve MDC's Wavy resource; the Expressive theme alone
                        // does not select waves. Both drawables share these metrics.
                        // Android requires attribute IDs in ascending order.
                        val ids = intArrayOf(R.attr.indicatorSize, R.attr.indicatorInset,
                            R.attr.waveAmplitude, R.attr.wavelength).sortedArray()
                        val attributes = nativeContext.obtainStyledAttributes(
                            R.style.Widget_Material3Expressive_CircularProgressIndicator_Wavy, ids)
                        try {
                            fun dimension(id: Int, fallback: Int) = attributes.getDimensionPixelSize(ids.indexOf(id), fallback)
                            indicatorSize = dimension(R.attr.indicatorSize, indicatorSize)
                            indicatorInset = dimension(R.attr.indicatorInset, indicatorInset)
                            waveAmplitude = dimension(R.attr.waveAmplitude, waveAmplitude)
                            setWavelength(dimension(R.attr.wavelength, wavelengthDeterminate))
                        } finally { attributes.recycle() }
                    }
                    "flat" -> { waveAmplitude = 0; setWavelength(0) }
                }
            }
        }

        fun validProperty(name: String, value: NativelyValue): Boolean {
            if (value is NativelyValue.NullValue) return name in optional
            return when (name) {
                "progressMappingVersion" -> value in listOf(NativelyValue.IntValue(1), NativelyValue.IntValue(2))
                "progressAndroidVariant" -> value is NativelyValue.StringValue && value.value in listOf("flat", "wavy")
                "progressMetricContextSerial" -> value is NativelyValue.IntValue && value.value > 0
                "progressBrightness", "progressDirection" -> value is NativelyValue.IntValue && value.value in 0..1
                "progressValue" -> value is NativelyValue.DoubleValue && value.value.isFinite() && value.value in 0.0..1.0
                "progressColor", "progressTrackColor" -> value.isPaintColor
                "progressStrokeWidth" -> value is NativelyValue.DoubleValue && value.value.isFinite() && value.value > 0
                "progressTrackGap" -> value is NativelyValue.DoubleValue && value.value.isFinite() && value.value >= 0
                "semanticsLabel", "semanticsValue" -> value is NativelyValue.StringValue
                else -> false
            }
        }

        private val optional = setOf("progressAndroidVariant", "progressValue", "progressColor", "progressTrackColor", "progressStrokeWidth", "progressTrackGap", "semanticsLabel", "semanticsValue")

        fun validate(context: Context, properties: Map<String, NativelyValue>) {
            require(properties.all { validProperty(it.key, it.value) })
            val variant = (properties["progressAndroidVariant"] as? NativelyValue.StringValue)?.value
            require(properties["progressMappingVersion"] == NativelyValue.IntValue(if (variant == null) 1 else 2))
            val current = NativelyMeasurementHost.currentButtonContext(context)
            require(properties["progressMetricContextSerial"] == NativelyValue.IntValue(current.serial))
            val brightness = (properties["progressBrightness"] as? NativelyValue.IntValue)?.value?.toInt()
            require(brightness in 0..1 && properties["progressDirection"] in listOf(NativelyValue.IntValue(0), NativelyValue.IntValue(1)))

            val defaults = makeDefaults(context, brightness!!, variant)
            val density = current.density
            val thickness = (properties["progressStrokeWidth"] as? NativelyValue.DoubleValue)?.value
            val gap = (properties["progressTrackGap"] as? NativelyValue.DoubleValue)?.value
            require(thickness == null || thickness * density <= defaults.indicatorSize / 2.0 && thickness * density >= 0.5)
            require(gap == null || gap * density <= 0x3fffffff)
        }
    }
}

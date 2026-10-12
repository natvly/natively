package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.content.res.ColorStateList
import android.os.Looper
import android.text.TextUtils
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.View
import com.google.android.material.button.MaterialButton
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.BufferUnderflowException
import java.nio.charset.CodingErrorAction
import java.nio.charset.CharacterCodingException
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/** Observes MaterialButton's own pressed/focus/hover states without a touch interceptor. */
internal class NativelyConfiguredButton(context: Context) :
    MaterialButton(context, null, androidx.appcompat.R.attr.borderlessButtonStyle) {
    var stateEvent: ((String, Boolean) -> Unit)? = null
    private var reportedPressed = false
    private var reportedHovered = false
    private var reportedFocused = false

    override fun drawableStateChanged() {
        super.drawableStateChanged()
        if (reportedPressed != isPressed) {
            reportedPressed = isPressed
            stateEvent?.invoke("buttonPressed", isPressed)
        }
        if (reportedHovered != isHovered) {
            reportedHovered = isHovered
            stateEvent?.invoke("buttonHover", isHovered)
        }
        if (reportedFocused != hasFocus()) {
            reportedFocused = hasFocus()
            stateEvent?.invoke("buttonFocus", hasFocus())
        }
    }

    override fun setEnabled(enabled: Boolean) {
        super.setEnabled(enabled)
        if (!enabled) {
            isPressed = false
            clearFocus()
        }
    }
}

/**
 * Android Native Text Measurement Host.
 *
 * Implements deterministic leaf intrinsic text measurement on the Android platform
 * using Android's native TextPaint and StaticLayout.
 *
 * Invariants:
 * - ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
 * - Logical points in, logical points out (converted via density).
 * - Compact binary Little-Endian wire protocol matching FFI ABI.
 */
object NativelyMeasurementHost {
    const val REQUEST_MAGIC = 0x4D54414E // 'NATM'
    const val RESPONSE_MAGIC = 0x5254414E // 'NATR'
    const val LEGACY_ABI_VERSION = 1
    const val ABI_VERSION = 2
    const val HEADER_LENGTH = 16
    const val RESULT_RECORD_LENGTH = 28

    /** Resolved plain-title inputs shared by detached fitting and live admission. */
    internal data class ButtonConfiguration(
        val title: String,
        val fontSize: Double = 14.0,
        val textScale: Double = 1.0,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null,
        val direction: Int = 1,
        val alignment: Int = 0,
        val brightness: Int = 1,
        val foreground: Int? = null,
        val semanticsLabel: String? = null,
        val padding: List<Double>? = null,
        val resolvedForeground: Boolean = false,
        val background: Int? = null,
        val overlay: Int? = null,
        val verticalAlignment: Int = 0
    )

    internal fun makeConfiguredButton(
        context: Context,
        input: ButtonConfiguration,
        density: Float = context.resources.displayMetrics.density
    ): MaterialButton {
        require(input.fontSize.isFinite() && input.fontSize > 0.0)
        require(input.textScale.isFinite() && input.textScale > 0.0)
        require(density.isFinite() && density > 0.0f)
        val effectivePixels = input.fontSize * input.textScale * density
        require(effectivePixels.isFinite() && effectivePixels > 0.0 &&
            effectivePixels <= Float.MAX_VALUE.toDouble())
        require(input.fontWeight in 100..900 && input.fontWeight % 100 == 0)
        require(input.fontStyle in 0..1 && input.direction in 0..1 &&
            input.alignment in 0..3 && input.brightness in 0..1)
        require(!input.title.contains('\n') && !input.title.contains('\r'))

        val local = Configuration(context.resources.configuration)
        local.uiMode = (local.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (input.brightness == 0) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        val themed = ContextThemeWrapper(
            context.createConfigurationContext(local),
            com.google.android.material.R.style.Theme_Material3_DayNight_NoActionBar
        )
        val style = TypedValue()
        check(themed.theme.resolveAttribute(androidx.appcompat.R.attr.borderlessButtonStyle, style, true))
        check(style.resourceId == com.google.android.material.R.style.Widget_Material3_Button_TextButton)

        return NativelyConfiguredButton(themed).apply {
            text = input.title
            isAllCaps = false
            setSingleLine(true)
            ellipsize = TextUtils.TruncateAt.END
            typeface = NativelyTextStyleResolver.resolveTypeface(
                themed, input.fontFamily, input.fontWeight, input.fontStyle
            )
            setTextSize(TypedValue.COMPLEX_UNIT_PX, effectivePixels.toFloat())
            layoutDirection = if (input.direction == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            textDirection = if (input.direction == 0) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
            textAlignment = View.TEXT_ALIGNMENT_GRAVITY
            gravity = (when (input.verticalAlignment) {
                -1 -> Gravity.TOP
                1 -> Gravity.BOTTOM
                else -> Gravity.CENTER_VERTICAL
            }) or when (input.alignment) {
                1 -> Gravity.LEFT
                2 -> Gravity.RIGHT
                else -> Gravity.CENTER_HORIZONTAL
            }
            contentDescription = input.semanticsLabel ?: input.title
            input.padding?.let { values ->
                require(values.size == 4 && values.all { it.isFinite() && it >= 0 })
                val pixels = values.map {
                    val value = ceil(it * density)
                    require(value.isFinite() && value <= 0x3fffffff)
                    value.toInt()
                }
                // Explicit content padding replaces resource padding and managed vertical insets.
                insetTop = 0
                insetBottom = 0
                setPadding(pixels[0], pixels[1], pixels[2], pixels[3])
            }
            if (input.foreground != null) {
                // The native resource still supplies its disabled foreground;
                // enabled press/focus feedback remains in the managed ripple.
                val disabled = textColors.getColorForState(
                    intArrayOf(-android.R.attr.state_enabled), textColors.defaultColor
                )
                if (input.resolvedForeground) setTextColor(ColorStateList.valueOf(input.foreground))
                else setTextColor(ColorStateList(
                    arrayOf(intArrayOf(-android.R.attr.state_enabled), intArrayOf()),
                    intArrayOf(disabled, input.foreground)
                ))
            }
            input.background?.let { backgroundTintList = ColorStateList.valueOf(it) }
            input.overlay?.let { rippleColor = ColorStateList.valueOf(it) }
        }
    }

    /** Apply a complete fresh resource descriptor without replacing the managed background. */
    internal fun applyConfiguredButton(button: MaterialButton, template: MaterialButton) {
        button.isEnabled = template.isEnabled
        button.isAllCaps = false
        button.setSingleLine(true)
        button.ellipsize = template.ellipsize
        button.text = template.text
        button.typeface = template.typeface
        button.setTextSize(TypedValue.COMPLEX_UNIT_PX, template.textSize)
        button.layoutDirection = template.layoutDirection
        button.textDirection = template.textDirection
        button.textAlignment = template.textAlignment
        button.gravity = template.gravity
        button.contentDescription = template.contentDescription
        button.setTextColor(template.textColors)

        button.backgroundTintList = template.backgroundTintList
        button.backgroundTintMode = template.backgroundTintMode
        button.rippleColor = template.rippleColor
        button.strokeColor = template.strokeColor
        button.strokeWidth = template.strokeWidth
        button.shapeAppearanceModel = template.shapeAppearanceModel
        if (button.insetTop != template.insetTop) button.insetTop = template.insetTop
        if (button.insetBottom != template.insetBottom) button.insetBottom = template.insetBottom
        button.setPaddingRelative(template.paddingStart, template.paddingTop,
            template.paddingEnd, template.paddingBottom)
        button.minWidth = template.minWidth
        button.minimumWidth = template.minimumWidth
        button.minHeight = template.minHeight
        button.minimumHeight = template.minimumHeight
        button.elevation = template.elevation
        // The retained animator owns an active native press. Replacing it for
        // every style update would restart or cancel that interaction.
    }

    internal fun buttonConfiguration(
        context: Context,
        properties: Map<String, NativelyValue>
    ): ButtonConfiguration {
        fun integer(name: String) = (properties[name] as? NativelyValue.IntValue)?.value
            ?: error("Missing integer $name")
        fun number(name: String): Double {
            val value = (properties[name] as? NativelyValue.DoubleValue)?.value
                ?: error("Missing number $name")
            require(value.isFinite() && value > 0.0)
            return value
        }
        fun string(name: String): String {
            val value = (properties[name] as? NativelyValue.StringValue)?.value
                ?: error("Missing string $name")
            require(value.toByteArray(Charsets.UTF_8).size <= 65535)
            return value
        }
        val current = currentButtonContext(context)
        require(integer("buttonFamily") == 1L && integer("buttonStyle") == 1L &&
            integer("buttonMappingVersion") in 1L..2L && integer("buttonMetricContext") == current.serial &&
            number("buttonDensity") == current.density &&
            string("buttonResourceIdentity") == current.resource && string("buttonLocale") == current.locale &&
            integer("buttonLinePolicy") == 0L && properties["enabled"] is NativelyValue.BoolValue)
        val title = string("title")
        require(title.none { it.code in listOf(10, 13, 133, 8232, 8233) })
        val weight = integer("buttonFontWeight")
        val style = integer("buttonFontStyle")
        val direction = integer("textDirection")
        val alignment = integer("buttonAlignment")
        val brightness = integer("buttonBrightness")
        require(weight in 100L..900L && weight % 100L == 0L && style in 0L..1L &&
            direction in 0L..1L && alignment in 0L..3L && brightness in 0L..1L)
        val size = number("buttonFontSize")
        val scale = number("buttonTextScale")
        require((size * scale).isFinite())
        val padding = if (properties.containsKey("buttonPaddingMode")) {
            val mode = integer("buttonPaddingMode")
            require(integer("buttonMappingVersion") == 2L && mode in 0L..1L)
            val values = listOf("buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom").map {
                val value = (properties[it] as? NativelyValue.DoubleValue)?.value ?: error("Missing $it")
                require(value.isFinite() && value >= 0.0 && (mode == 1L || value == 0.0))
                value
            }
            if (mode == 1L) values else null
        } else {
            require(integer("buttonMappingVersion") == 1L)
            null
        }
        val vertical = (properties["buttonVerticalAlignment"] as? NativelyValue.DoubleValue)?.value ?: 0.0
        require(vertical in listOf(-1.0, 0.0, 1.0))
        if (properties.containsKey("buttonFocusRequest")) {
            require(integer("buttonFocusRequest") >= 0L && properties["buttonFocusTarget"] is NativelyValue.BoolValue)
        }
        return ButtonConfiguration(title, size, scale, weight.toInt(), style.toInt(),
            if (properties.containsKey("buttonFontFamily")) string("buttonFontFamily") else null,
            direction.toInt(), alignment.toInt(), brightness.toInt(),
            (properties["textColor"] as? NativelyValue.ColorValue)?.argb?.toInt(),
            if (properties.containsKey("semanticsLabel")) string("semanticsLabel") else null, padding,
            (properties["buttonResolvedForeground"] as? NativelyValue.BoolValue)?.value ?: false,
            (properties["buttonBackground"] as? NativelyValue.ColorValue)?.argb?.toInt(),
            (properties["buttonOverlay"] as? NativelyValue.ColorValue)?.argb?.toInt(), vertical.toInt())
    }

    internal fun validButtonProperty(name: String, value: NativelyValue): Boolean {
        val strings = setOf("title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale")
        val integers = setOf("buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext",
            "buttonFontWeight", "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness", "buttonPaddingMode", "buttonFocusRequest")
        val numbers = setOf("buttonDensity", "buttonFontSize", "buttonTextScale", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom", "buttonVerticalAlignment")
        val colors = setOf("textColor", "buttonBackground", "buttonOverlay")
        val booleans = setOf("enabled", "buttonResolvedForeground", "buttonFocusTarget", "buttonCanRequestFocus")
        if (name !in strings && name !in integers && name !in numbers && name !in colors && name !in booleans) return false
        if (value is NativelyValue.NullValue) return true
        return when (name) {
            in strings -> value is NativelyValue.StringValue
            in integers -> value is NativelyValue.IntValue
            in numbers -> value is NativelyValue.DoubleValue
            in colors -> value is NativelyValue.ColorValue
            in booleans -> value is NativelyValue.BoolValue
            else -> false
        }
    }

    internal fun fitButton(
        context: Context,
        input: ButtonConfiguration,
        density: Float = context.resources.displayMetrics.density,
        minWidth: Double = 0.0,
        maxWidth: Double = -1.0,
        minHeight: Double = 0.0,
        maxHeight: Double = -1.0
    ): Pair<Double, Double> {
        check(Looper.myLooper() == Looper.getMainLooper())
        fun pixels(value: Double): Int {
            val converted = ceil(value * density)
            require(converted.isFinite() && converted >= 0.0 && converted <= 0x3fffffff)
            return converted.toInt()
        }
        fun spec(minimum: Double, maximum: Double): Int {
            require(minimum.isFinite() && minimum >= 0.0)
            require(maximum == -1.0 || (maximum.isFinite() && maximum >= minimum))
            pixels(minimum)
            return when {
                maximum == -1.0 -> View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                minimum == maximum -> View.MeasureSpec.makeMeasureSpec(pixels(maximum), View.MeasureSpec.EXACTLY)
                else -> View.MeasureSpec.makeMeasureSpec(pixels(maximum), View.MeasureSpec.AT_MOST)
            }
        }
        val width = spec(minWidth, maxWidth)
        val height = spec(minHeight, maxHeight)
        val button = makeConfiguredButton(context, input, density)
        button.minWidth = max(button.minWidth, pixels(minWidth))
        button.minimumWidth = max(button.minimumWidth, pixels(minWidth))
        button.minHeight = max(button.minHeight, pixels(minHeight))
        button.minimumHeight = max(button.minimumHeight, pixels(minHeight))
        button.measure(width, height)
        val result = button.measuredWidth / density.toDouble() to button.measuredHeight / density.toDouble()
        check(result.first.isFinite() && result.first >= 0.0 &&
            result.second.isFinite() && result.second >= 0.0)
        return result
    }

    internal data class ButtonMeasurementContext(
        val serial: Long,
        val density: Double,
        val locale: String,
        val resource: String
    )

    private data class ButtonResourceInputs(
        val density: Double,
        val locale: String,
        val fontScale: Float,
        val fontWeightAdjustment: Int,
        val resource: String
    )

    private var buttonResourceInputs: ButtonResourceInputs? = null
    private var buttonContextSerial = 0L

    internal fun invalidateButtonContext() {
        buttonResourceInputs = null
    }

    internal fun currentButtonContext(context: Context): ButtonMeasurementContext {
        check(Looper.myLooper() == Looper.getMainLooper())
        val config = context.resources.configuration
        val density = context.resources.displayMetrics.density.toDouble()
        val locale = config.locales[0]?.toLanguageTag().orEmpty()
        val resource = "Android/${Build.VERSION.SDK_INT}/MDC1.13.0/TextButton/map1"
        check(density.isFinite() && density > 0 && locale.isNotEmpty())
        check(locale.toByteArray(Charsets.UTF_8).size <= 65535)
        val inputs = ButtonResourceInputs(density, locale, config.fontScale,
            if (Build.VERSION.SDK_INT >= 31) config.fontWeightAdjustment else 0, resource)
        if (inputs != buttonResourceInputs) {
            check(buttonContextSerial < Long.MAX_VALUE)
            buttonContextSerial += 1
            buttonResourceInputs = inputs
        }
        return ButtonMeasurementContext(buttonContextSerial, density, locale, resource)
    }

    private data class ButtonFitRecord(
        val serial: Long, val density: Double, val locale: String, val resource: String,
        val input: ButtonConfiguration,
        val minWidth: Double, val maxWidth: Double,
        val minHeight: Double, val maxHeight: Double,
        val status: Int
    )

    private class ButtonWireFailure(val code: Long) : Exception()

    private fun readButtonString(bytes: ByteBuffer): String {
        val length = bytes.short.toInt() and 0xffff
        if (length > bytes.remaining()) throw ButtonWireFailure(-5)
        val field = bytes.slice().apply { limit(length) }
        val value = Charsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT).decode(field).toString()
        bytes.position(bytes.position() + length)
        return value
    }

    private fun putButtonString(bytes: ByteBuffer, value: String) {
        val encoded = value.toByteArray(Charsets.UTF_8)
        bytes.putShort(encoded.size.toShort()).put(encoded)
    }

    private fun measureButtons(
        request: ByteBuffer, response: ByteBuffer, count: Int, version: Int, context: Context?
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (count > request.remaining() / 8) return -5
        try {
            // Establish every bounded record before fitting or writing a response.
            val records = ArrayList<ByteBuffer>(count)
            repeat(count) {
                val start = request.position()
                if (request.remaining() < 4) throw ButtonWireFailure(-5)
                val length = request.int
                if (length < 8 || length > request.limit() - start) throw ButtonWireFailure(-5)
                val record = request.duplicate().order(ByteOrder.LITTLE_ENDIAN)
                record.position(start + 4).limit(start + length)
                records.add(record.slice().order(ByteOrder.LITTLE_ENDIAN))
                request.position(start + length)
            }
            if (request.hasRemaining()) return -15

            var kind: Int? = null
            var contextStatus = 0
            val fits = ArrayList<ButtonFitRecord>(count)
            for (record in records) {
                val currentKind = record.short.toInt() and 0xffff
                val flags = record.short.toInt() and 0xffff
                if (kind != null && kind != currentKind) return -103
                kind = currentKind
                when (currentKind) {
                    0 -> {
                        if (count != 1) return -103
                        val family = record.short.toInt() and 0xffff
                        val style = record.short.toInt() and 0xffff
                        contextStatus = if (flags != 0) -103 else if (family == 1 && style == 1) 0 else -102
                    }
                    1 -> {
                        val family = record.short.toInt() and 0xffff
                        val style = record.short.toInt() and 0xffff
                        val mapping = record.int
                        val serial = record.long
                        val resource = readButtonString(record)
                        val locale = readButtonString(record)
                        val density = record.double
                        val title = readButtonString(record)
                        val fontFamily = readButtonString(record)
                        val size = record.double
                        val weight = record.short.toInt() and 0xffff
                        val fontStyle = record.get().toInt() and 0xff
                        val direction = record.get().toInt() and 0xff
                        val alignment = record.get().toInt() and 0xff
                        val linePolicy = record.get().toInt() and 0xff
                        val reserved = record.short.toInt() and 0xffff
                        val scale = record.double
                        val minWidth = record.double
                        val maxWidth = record.double
                        val minHeight = record.double
                        val maxHeight = record.double
                        val brightness = record.get().toInt() and 0xff
                        val tail = listOf(record.get(), record.get(), record.get())
                        fun bounds(min: Double, max: Double) = min.isFinite() && min >= 0 &&
                            (max == -1.0 || (max.isFinite() && max >= min))
                        fun representable(value: Double) = value == -1.0 ||
                            (ceil(value * density).isFinite() && ceil(value * density) <= 0x3fffffff)
                        val fontPixels = size * scale * density
                        var padding: List<Double>? = null
                        var validPadding = true
                        if (version == 4) {
                            val mode = record.get().toInt() and 0xff
                            val paddingReserved = listOf(record.get(), record.get(), record.get())
                            val values = List(4) { record.double }
                            validPadding = mode in 0..1 && paddingReserved.all { it == 0.toByte() } &&
                                values.all { it.isFinite() && it >= 0 && (mode == 1 || it == 0.0) && representable(it) }
                            if (mode == 1 && validPadding) padding = values
                        }
                        val valid = validPadding && flags == 0 && reserved == 0 && tail.all { it == 0.toByte() } &&
                            serial > 0 && resource.isNotEmpty() && locale.isNotEmpty() &&
                            density.isFinite() && density > 0 && size.isFinite() && size > 0 &&
                            scale.isFinite() && scale > 0 && (size * scale).isFinite() &&
                            weight in 100..900 && weight % 100 == 0 && fontStyle in 0..1 &&
                            direction in 0..1 && alignment in 0..3 && linePolicy == 0 && brightness in 0..1 &&
                            !title.contains('\n') && !title.contains('\r') &&
                            bounds(minWidth, maxWidth) && bounds(minHeight, maxHeight) &&
                            listOf(minWidth, maxWidth, minHeight, maxHeight).all { representable(it) } &&
                            fontPixels.isFinite() && fontPixels > 0 && fontPixels <= Float.MAX_VALUE.toDouble()
                        val status = if (family != 1 || style != 1 || mapping != (if (version == 4) 2 else 1)) -102 else if (valid) 0 else -103
                        fits.add(ButtonFitRecord(serial, density, locale, resource,
                            ButtonConfiguration(title, size, scale, weight, fontStyle,
                                fontFamily.ifEmpty { null }, direction, alignment, brightness, padding = padding),
                            minWidth, maxWidth, minHeight, maxHeight, status))
                    }
                    else -> {
                        record.position(record.limit())
                        contextStatus = -101
                    }
                }
                if (record.hasRemaining()) return -15
            }

            val capacity = response.remaining()
            if (kind != 0 && 16L + 52L * count > capacity) return -107
            val current = if (count > 0 && contextStatus == 0) {
                if (context == null) return -19
                currentButtonContext(context)
            } else null
            val outputCapacity = if (kind == 0 && contextStatus == 0) {
                56 + current!!.locale.toByteArray(Charsets.UTF_8).size +
                    current.resource.toByteArray(Charsets.UTF_8).size
            } else if (kind == 1) 16 + 52 * count else 16 + 12 * count
            if (outputCapacity > capacity) return -107
            val output = ByteBuffer.allocate(outputCapacity).order(ByteOrder.LITTLE_ENDIAN)
            output.position(16)
            fun error(kind: Int, status: Int) {
                output.putInt(12).putShort(kind.toShort()).putShort(0).putInt(status)
            }
            when (kind) {
                0 -> if (contextStatus != 0) error(0, contextStatus) else {
                    output.putInt(outputCapacity - 16).putShort(0).putShort(0).putInt(0)
                    output.putInt(2).putInt(if (version == 4) 2 else 1).putLong(current!!.serial).putDouble(current.density)
                    putButtonString(output, current.locale)
                    putButtonString(output, current.resource)
                }
                1 -> for (fit in fits) {
                    var status = fit.status
                    if (status == 0 && (fit.serial != current!!.serial || fit.density != current.density ||
                            fit.locale != current.locale || fit.resource != current.resource)) status = -104
                    var size: Pair<Double, Double>? = null
                    if (status == 0) {
                        try {
                            size = fitButton(context!!, fit.input, current!!.density.toFloat(),
                                fit.minWidth, fit.maxWidth, fit.minHeight, fit.maxHeight)
                            if (!size.first.isFinite() || size.first < 0 || !size.second.isFinite() || size.second < 0) {
                                status = -106
                            }
                        } catch (_: IllegalArgumentException) { status = -105 }
                        catch (_: IllegalStateException) { status = -105 }
                    }
                    if (status != 0) error(1, status) else {
                        output.putInt(52).putShort(1).putShort(0).putInt(0)
                        output.putDouble(size!!.first).putDouble(size.second)
                        output.putLong(0).putDouble(0.0).putLong(current!!.serial)
                    }
                }
                null -> Unit
                else -> repeat(count) { error(kind, contextStatus) }
            }
            val length = output.position()
            output.putInt(0, RESPONSE_MAGIC).putInt(4, version).putInt(8, count).putInt(12, length - 16)
            output.flip()
            response.put(output)
            return length.toLong()
        } catch (_: BufferUnderflowException) { return -5 }
        catch (_: CharacterCodingException) { return -16 }
        catch (failure: ButtonWireFailure) { return failure.code }
        catch (_: IllegalStateException) { return -19 }
    }

    private data class MeasurementSpan(
        val start: Int,
        val end: Int,
        val fontSize: Double,
        val fontWeight: Int,
        val fontStyle: Int,
        val fontFamily: String?
    )

    /**
     * Measures a batch of text requests from a binary NATM buffer and writes results
     * into a NATR response buffer.
     *
     * @param requestBuffer Input Little-Endian ByteBuffer.
     * @param responseBuffer Output Little-Endian ByteBuffer.
     * @return Total response bytes written on success (>= 0), or negative error code on failure.
     */
    fun measureBatch(
        requestBuffer: ByteBuffer,
        responseBuffer: ByteBuffer,
        context: Context? = NativelyAndroidHost.shared.contextProvider(),
        densityOverride: Float? = null
    ): Long {
        if (requestBuffer.remaining() < HEADER_LENGTH) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        requestBuffer.order(ByteOrder.LITTLE_ENDIAN)
        responseBuffer.order(ByteOrder.LITTLE_ENDIAN)

        val magic = requestBuffer.int
        if (magic != REQUEST_MAGIC) {
            return -3L // NATIVELY_ERROR_INVALID_MAGIC
        }

        val version = requestBuffer.int
        if (version != LEGACY_ABI_VERSION && version != ABI_VERSION && version != 3 && version != 4) {
            return -4L // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }

        val count = requestBuffer.int
        val payloadLen = requestBuffer.int

        if (count < 0 || payloadLen < 0 || requestBuffer.remaining() < payloadLen) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        if (version == 3 || version == 4) {
            if (requestBuffer.remaining() != payloadLen) return -15
            return measureButtons(requestBuffer, responseBuffer, count, version, context)
        }

        val requiredResponseCapacity = HEADER_LENGTH + count * RESULT_RECORD_LENGTH
        if (responseBuffer.remaining() < requiredResponseCapacity) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        val density = densityOverride ?: NativelyAndroidHost.shared.density

        // Reserve header space in response
        responseBuffer.position(HEADER_LENGTH)

        for (i in 0 until count) {
            if (requestBuffer.remaining() < 2) return -5L // Truncated
            val contentLen = requestBuffer.short.toInt() and 0xFFFF
            if (requestBuffer.remaining() < contentLen) return -5L
            val contentBytes = ByteArray(contentLen)
            requestBuffer.get(contentBytes)
            val content = String(contentBytes, Charsets.UTF_8)

            if (requestBuffer.remaining() < 13) return -5L
            val fontSize = requestBuffer.double
            val fontWeight = requestBuffer.short.toInt() and 0xFFFF
            val fontStyle = requestBuffer.get().toInt() and 0xFF
            val familyLen = requestBuffer.short.toInt() and 0xFFFF

            if (requestBuffer.remaining() < familyLen) return -5L
            val familyBytes = ByteArray(familyLen)
            requestBuffer.get(familyBytes)
            val family = if (familyLen > 0) String(familyBytes, Charsets.UTF_8) else null

            if (requestBuffer.remaining() < 28) return -5L
            val maxWidth = requestBuffer.double
            val maxHeight = requestBuffer.double
            val maxLines = requestBuffer.int
            val textScaleFactor = requestBuffer.double
            if (maxLines != -1 && maxLines <= 0) return -12L

            var spans: List<MeasurementSpan> = emptyList()
            if (version >= 2) {
                if (requestBuffer.remaining() < 2) return -5L
                val spanCount = requestBuffer.short.toInt() and 0xFFFF
                if (spanCount > 0) {
                    val spanList = ArrayList<MeasurementSpan>(spanCount)
                    val utf16Count = content.length
                    for (s in 0 until spanCount) {
                        if (requestBuffer.remaining() < 4 + 4 + 8 + 2 + 1 + 2) return -5L
                        val start = requestBuffer.int.toLong() and 0xFFFFFFFFL
                        val end = requestBuffer.int.toLong() and 0xFFFFFFFFL
                        if (start > end || end > utf16Count) return -12L
                        val spanFontSize = requestBuffer.double
                        val spanFontWeight = requestBuffer.short.toInt() and 0xFFFF
                        val spanFontStyle = requestBuffer.get().toInt() and 0xFF
                        if (!spanFontSize.isFinite() || spanFontSize <= 0.0) return -12L
                        if (spanFontWeight != 0 && spanFontWeight !in 100..900) return -12L
                        if (spanFontStyle !in 0..1) return -12L
                        val spanFamilyLen = requestBuffer.short.toInt() and 0xFFFF
                        if (requestBuffer.remaining() < spanFamilyLen) return -5L
                        val spanFamilyBytes = ByteArray(spanFamilyLen)
                        requestBuffer.get(spanFamilyBytes)
                        val spanFamily = if (spanFamilyLen > 0) String(spanFamilyBytes, Charsets.UTF_8) else null

                        spanList.add(
                            MeasurementSpan(
                                start = start.toInt(),
                                end = end.toInt(),
                                fontSize = spanFontSize,
                                fontWeight = spanFontWeight,
                                fontStyle = spanFontStyle,
                                fontFamily = spanFamily
                            )
                        )
                    }
                    spans = spanList
                }
            }

            val fontSizePx = NativelyTextStyleResolver.resolveTextSizePx(
                fontSize = fontSize,
                density = density,
                textScaleFactor = textScaleFactor
            )

            val typeface = NativelyTextStyleResolver.resolveTypeface(
                context,
                family,
                fontWeight,
                fontStyle
            )

            val paint = TextPaint(TextPaint.ANTI_ALIAS_FLAG).apply {
                this.textSize = fontSizePx
                this.typeface = typeface
            }

            val charSequence: CharSequence = if (spans.isNotEmpty()) {
                val ssb = android.text.SpannableStringBuilder(content)
                for (span in spans) {
                    val start = span.start
                    val end = span.end
                    if (start < 0 || end > content.length || start >= end) continue

                    val spanEffectiveSize = if (span.fontSize > 0.0) span.fontSize else fontSize
                    val spanSizePx = Math.round(spanEffectiveSize * density).toInt()
                    if (spanSizePx > 0) {
                        ssb.setSpan(
                            android.text.style.AbsoluteSizeSpan(spanSizePx),
                            start,
                            end,
                            android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                        )
                    }

                    val spanTypeface = NativelyTextStyleResolver.resolveTypeface(
                        context,
                        span.fontFamily ?: family,
                        span.fontWeight,
                        span.fontStyle
                    )
                    ssb.setSpan(
                        CustomTypefaceSpan(spanTypeface),
                        start,
                        end,
                        android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                    )
                }
                ssb
            } else {
                content
            }

            val measuredWidthLogical: Double
            val measuredHeightLogical: Double
            val baselineLogical: Double

            if (content.isEmpty()) {
                val fm = paint.fontMetrics
                measuredWidthLogical = 0.0
                measuredHeightLogical = ceil((fm.descent - fm.ascent) / density).toDouble()
                baselineLogical = ceil(-fm.ascent / density).toDouble()
            } else {
                val layout: StaticLayout
                if (maxWidth >= 0.0) {
                    val widthConstraintPx = max(1, ceil(maxWidth * density).toInt())
                    layout = createStaticLayout(charSequence, paint, widthConstraintPx, maxLines)
                    var maxLineWidth = 0.0f
                    val visibleLineCount = if (maxLines > 0) {
                        min(layout.lineCount, maxLines)
                    } else {
                        layout.lineCount
                    }
                    for (line in 0 until visibleLineCount) {
                        maxLineWidth = max(maxLineWidth, layout.getLineWidth(line))
                    }
                    val measuredPx = ceil(maxLineWidth).toDouble()
                    measuredWidthLogical = min(ceil(measuredPx / density), maxWidth)
                } else {
                    val desiredWidthPx = max(1, ceil(Layout.getDesiredWidth(charSequence, paint)).toInt())
                    layout = createStaticLayout(charSequence, paint, desiredWidthPx, maxLines)
                    var maxLineWidth = 0.0f
                    val visibleLineCount = if (maxLines > 0) {
                        min(layout.lineCount, maxLines)
                    } else {
                        layout.lineCount
                    }
                    for (line in 0 until visibleLineCount) {
                        maxLineWidth = max(maxLineWidth, layout.getLineWidth(line))
                    }
                    val measuredPx = ceil(maxLineWidth).toDouble()
                    measuredWidthLogical = ceil(measuredPx / density)
                }

                val visibleLineCount = if (maxLines > 0) {
                    min(layout.lineCount, maxLines)
                } else {
                    layout.lineCount
                }
                val visibleHeightPx = layout.getLineBottom(visibleLineCount - 1)
                measuredHeightLogical = ceil(visibleHeightPx / density.toDouble())
                baselineLogical = (layout.getLineBaseline(0) / density).toDouble()
            }

            // Write 28-byte result record
            responseBuffer.putDouble(measuredWidthLogical)
            responseBuffer.putDouble(measuredHeightLogical)
            responseBuffer.putDouble(baselineLogical)
            responseBuffer.putInt(0) // status = 0 (OK)
        }

        // Write 16-byte response header at start
        responseBuffer.putInt(0, RESPONSE_MAGIC)
        responseBuffer.putInt(4, version)
        responseBuffer.putInt(8, count)
        responseBuffer.putInt(12, count * RESULT_RECORD_LENGTH)

        return requiredResponseCapacity.toLong()
    }

    @Suppress("DEPRECATION")
    private fun createStaticLayout(
        text: CharSequence,
        paint: TextPaint,
        widthPx: Int,
        maxLines: Int
    ): StaticLayout {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val builder = StaticLayout.Builder.obtain(text, 0, text.length, paint, widthPx)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .setIncludePad(false)
                .setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE)
                .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NONE)
            if (maxLines > 0) {
                builder.setMaxLines(maxLines)
            }
            builder.build()
        } else {
            StaticLayout(
                text,
                paint,
                widthPx,
                Layout.Alignment.ALIGN_NORMAL,
                1.0f,
                0.0f,
                false
            )
        }
    }
}

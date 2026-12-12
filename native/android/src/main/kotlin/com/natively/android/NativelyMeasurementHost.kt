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
import kotlin.math.roundToInt

/** Observes MaterialButton's own pressed/focus/hover states without a touch interceptor. */
internal class NativelyConfiguredButton(
    context: Context, styleAttribute: Int = androidx.appcompat.R.attr.borderlessButtonStyle
) : MaterialButton(context, null, styleAttribute) {
    var stateEvent: ((String, Boolean) -> Unit)? = null
    var semanticButtonRole = true
    val usesElevatedLabelStyle = styleAttribute == com.google.android.material.R.attr.materialButtonElevatedStyle
    var defaultIconSize = iconSize
        private set

    fun copyDefaultIconSize(template: NativelyConfiguredButton) {
        defaultIconSize = template.defaultIconSize
    }

    override fun getAccessibilityClassName(): CharSequence =
        if (semanticButtonRole) super.getAccessibilityClassName() else android.view.View::class.java.name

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
        val verticalAlignment: Int = 0,
        val attributedTitle: NativelyAttributedText? = null,
        val iconTag: Int = 0,
        val iconSelector: String = "",
        val iconCodePoint: Int = 0,
        val iconSize: Double = 0.0,
        val iconGap: Double = 0.0,
        val iconPlacement: Int = 0,
        val iconMirror: Boolean = false,
        val iconColor: Int? = null,
        val borderWidth: Double? = null,
        val borderColor: Int? = null,
        val shape: Int = 0,
        val cornerRadius: Double = 0.0,
        val clips: Boolean = false,
        val semanticRole: Boolean = true,
        val enableFeedback: Boolean = true,
        val family: Int = 1,
        val profile: Int = 1,
        val selected: Boolean = false,
        val selectable: Boolean = false,
        val typographyVersion: Int = 0,
        val iconMetricsVersion: Int = 0,
        val iconSizeScale: Double = 1.0,
        val preferredContent: Pair<Double, Double>? = null,
        val visualInsetX: Double = 0.0,
        val visualInsetY: Double = 0.0,
        val hasVisualSizing: Boolean = false,
        val nativeTheme: NativelyThemePalette? = null
    )

    internal fun makeConfiguredButton(
        context: Context,
        input: ButtonConfiguration,
        density: Float = context.resources.displayMetrics.density
    ): NativelyConfiguredButton {
        require(input.shape == 0 && input.cornerRadius == 0.0) {
            "Android button shape overrides are not supported; native Expressive styles own shape motion"
        }
        val optionalTypography = input.typographyVersion == 1
        require(input.typographyVersion in 0..1)
        require(input.fontSize.isFinite() && (input.fontSize > 0.0 || optionalTypography && input.fontSize == 0.0))
        require(!optionalTypography || input.fontSize <= 4096)
        require(input.textScale.isFinite() && input.textScale > 0.0)
        require(density.isFinite() && density > 0.0f)
        val effectivePixels = input.fontSize * input.textScale * density
        require(effectivePixels.isFinite() && (effectivePixels > 0.0 || optionalTypography && effectivePixels == 0.0) &&
            effectivePixels <= Float.MAX_VALUE.toDouble())
        require(input.fontWeight in 100..900 && input.fontWeight % 100 == 0 || optionalTypography && input.fontWeight == 0)
        require((input.fontStyle in 0..1 || optionalTypography && input.fontStyle == 255) && input.direction in 0..1 &&
            input.alignment in 0..3 && input.brightness in 0..1)
        require(!input.title.contains('\n') && !input.title.contains('\r'))

        val local = Configuration(context.resources.configuration)
        // Resolve native dimensions unscaled, then apply the admitted request scale once.
        if (optionalTypography) local.fontScale = 1f
        local.uiMode = (local.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (input.brightness == 0) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        val themed = ContextThemeWrapper(
            context.createConfigurationContext(local),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
        )
        val attribute = when (input.family) {
            1 -> when (input.profile) {
                1 -> androidx.appcompat.R.attr.borderlessButtonStyle
                2 -> com.google.android.material.R.attr.materialButtonStyle
                3 -> com.google.android.material.R.attr.materialButtonTonalStyle
                4 -> com.google.android.material.R.attr.materialButtonOutlinedStyle
                5 -> com.google.android.material.R.attr.materialButtonElevatedStyle
                else -> error("Unsupported label button profile")
            }
            2 -> when (input.profile) {
                1 -> com.google.android.material.R.attr.materialIconButtonStyle
                2 -> com.google.android.material.R.attr.materialIconButtonFilledStyle
                3 -> com.google.android.material.R.attr.materialIconButtonFilledTonalStyle
                4 -> com.google.android.material.R.attr.materialIconButtonOutlinedStyle
                else -> error("Unsupported icon button profile")
            }
            else -> error("Unsupported button family")
        }
        val style = TypedValue()
        check(themed.theme.resolveAttribute(attribute, style, true))
        if (input.family == 1 && input.profile == 1) {
            check(style.resourceId == com.google.android.material.R.style.Widget_Material3Expressive_Button_TextButton)
        }

        return NativelyConfiguredButton(themed, attribute).apply {
            input.nativeTheme?.applyToButton(this, input.family, input.profile, input.background)
            if (input.family == 2) {
                isToggleCheckedStateOnClick = false
                isCheckable = input.selectable
                isChecked = input.selected
            }
            val nativeTypeface = if (optionalTypography) typeface else null
            typeface = NativelyTextStyleResolver.resolveTypeface(
                themed, input.fontFamily, input.fontWeight, input.fontStyle, nativeTypeface
            )
            val resolvedPixels = if (optionalTypography && input.fontSize == 0.0)
                textSize * input.textScale else effectivePixels
            require(resolvedPixels.isFinite() && resolvedPixels > 0 && resolvedPixels <= Float.MAX_VALUE)
            setTextSize(TypedValue.COMPLEX_UNIT_PX, resolvedPixels.toFloat())
            text = input.attributedTitle?.let {
                NativelyTextStyleResolver.buildSpannable(
                    it, themed, density,
                    nativeDefaults = if (optionalTypography) typeface else null,
                    inheritOmittedSize = optionalTypography,
                )
            } ?: input.title
            if (input.preferredContent != null) {
                val (w, h) = input.preferredContent
                icon = object : android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT) {
                    override fun getIntrinsicWidth() = ceil(w * density).toInt()
                    override fun getIntrinsicHeight() = ceil(h * density).toInt()
                }
                iconSize = 0
                iconPadding = 0
                iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
            } else if (input.iconTag != 0) {
                require(input.iconMetricsVersion in 0..1)
                require(input.iconMetricsVersion == 0 || optionalTypography)
                fun metric(value: Double) = value.isFinite() && (value in 0.0..4096.0 || input.iconMetricsVersion == 1 && value == -1.0)
                require(metric(input.iconSize) && metric(input.iconGap))
                require(input.iconSizeScale.isFinite() && input.iconSizeScale > 0 &&
                    (input.iconSize == -1.0 || input.iconSizeScale == 1.0))
                // Read the selected component's resource configuration before assigning
                // an image. A fresh template also restores current defaults on clear.
                val resolvedSize = if (input.iconSize == -1.0) defaultIconSize / density.toDouble() * input.iconSizeScale else input.iconSize
                val resolvedGap = if (input.iconGap == -1.0) iconPadding / density.toDouble() else input.iconGap
                require(resolvedSize.isFinite() && resolvedSize in 0.0..4096.0 && resolvedGap in 0.0..4096.0)
                require(ceil(resolvedSize * density) <= 0x3fffffff && ceil(resolvedGap * density) <= 0x3fffffff)
                require(input.iconSize != -1.0 || resolvedSize > 0) { "Native icon size requires an intrinsic drawable size" }
                icon = if (input.iconTag == 1) NativelyTextStyleResolver.bundledGlyph(context,
                    input.iconSelector, input.iconCodePoint, resolvedSize, input.iconMirror, density)
                else object : android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT) {
                    override fun getIntrinsicWidth() = 0
                    override fun getIntrinsicHeight() = 0
                }
                iconSize = ceil(resolvedSize * density).toInt()
                iconPadding = ceil(resolvedGap * density).toInt()
                iconGravity = if (input.iconPlacement == 1) MaterialButton.ICON_GRAVITY_TEXT_END else MaterialButton.ICON_GRAVITY_TEXT_START
            }
            isAllCaps = false
            setSingleLine(true)
            ellipsize = TextUtils.TruncateAt.END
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
            val x = ceil(input.visualInsetX * density).toInt()
            val y = ceil(input.visualInsetY * density).toInt()
            if (input.hasVisualSizing) {
                val left = paddingLeft + x
                val top = paddingTop + y
                val right = paddingRight + x
                val bottom = paddingBottom + y
                // Explicit visible geometry replaces resource background insets.
                // Resource defaults remain intact when geometry is absent.
                insetLeft = x
                insetRight = x
                insetTop = y
                insetBottom = y
                setPadding(left, top, right, bottom)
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
            if (input.iconTag != 0) {
                val color = input.iconColor ?: input.foreground
                if (color != null) {
                    val disabled = iconTint?.getColorForState(intArrayOf(-android.R.attr.state_enabled), color) ?: color
                    iconTint = if (input.resolvedForeground) ColorStateList.valueOf(color) else ColorStateList(
                        arrayOf(intArrayOf(-android.R.attr.state_enabled), intArrayOf()), intArrayOf(disabled, color))
                }
            }
            input.borderWidth?.let { strokeWidth = ceil(it * density).toInt() }
            input.borderColor?.let { strokeColor = ColorStateList.valueOf(it) }
            clipToOutline = input.clips
            semanticButtonRole = input.semanticRole
            isSoundEffectsEnabled = input.enableFeedback
            isHapticFeedbackEnabled = input.enableFeedback
            input.background?.let { backgroundTintList = ColorStateList.valueOf(it) }
            input.overlay?.let { rippleColor = ColorStateList.valueOf(it) }
        }
    }

    /** Resolve fresh defaults without replaying unchanged values over native interaction. */
    internal fun applyConfiguredButton(
        button: MaterialButton,
        template: MaterialButton,
        foregroundChanged: Boolean = true,
        backgroundChanged: Boolean = true,
        overlayChanged: Boolean = true,
        resourceChanged: Boolean = true,
        contentChanged: Boolean = resourceChanged,
        iconChanged: Boolean = resourceChanged,
        strokeChanged: Boolean = resourceChanged
    ) {
        if (button.isEnabled != template.isEnabled) button.isEnabled = template.isEnabled
        if (button.isCheckable != template.isCheckable) button.isCheckable = template.isCheckable
        if (button.isChecked != template.isChecked) button.isChecked = template.isChecked
        if (contentChanged || !TextUtils.equals(button.text, template.text)) button.text = template.text
        if (button is NativelyConfiguredButton && template is NativelyConfiguredButton) {
            button.copyDefaultIconSize(template)
        }
        if (iconChanged) {
            button.icon = template.icon
            button.iconTint = template.iconTint
        }
        if (button.iconSize != template.iconSize) button.iconSize = template.iconSize
        if (button.iconPadding != template.iconPadding) button.iconPadding = template.iconPadding
        if (button.iconGravity != template.iconGravity) button.iconGravity = template.iconGravity
        if (button.clipToOutline != template.clipToOutline) button.clipToOutline = template.clipToOutline
        if (button.isSoundEffectsEnabled != template.isSoundEffectsEnabled) button.isSoundEffectsEnabled = template.isSoundEffectsEnabled
        if (button.isHapticFeedbackEnabled != template.isHapticFeedbackEnabled) button.isHapticFeedbackEnabled = template.isHapticFeedbackEnabled
        (button as? NativelyConfiguredButton)?.semanticButtonRole = (template as? NativelyConfiguredButton)?.semanticButtonRole ?: true
        if (button.typeface != template.typeface) button.typeface = template.typeface
        if (button.textSize != template.textSize) {
            button.setTextSize(TypedValue.COMPLEX_UNIT_PX, template.textSize)
        }
        if (button.layoutDirection != template.layoutDirection) {
            button.layoutDirection = template.layoutDirection
        }
        if (button.textDirection != template.textDirection) button.textDirection = template.textDirection
        if (button.textAlignment != template.textAlignment) button.textAlignment = template.textAlignment
        if (button.gravity != template.gravity) button.gravity = template.gravity
        if (!TextUtils.equals(button.contentDescription, template.contentDescription)) {
            button.contentDescription = template.contentDescription
        }
        if (foregroundChanged || resourceChanged) button.setTextColor(template.textColors)
        if (backgroundChanged || resourceChanged) button.backgroundTintList = template.backgroundTintList
        if (overlayChanged || resourceChanged) button.rippleColor = template.rippleColor

        // A default Expressive shape is stateful. Copying its static model would
        // remove native shape motion even during an unrelated resource update.
        if (resourceChanged || strokeChanged) {
            button.backgroundTintMode = template.backgroundTintMode
            button.strokeColor = template.strokeColor
            if (button.strokeWidth != template.strokeWidth) button.strokeWidth = template.strokeWidth
        }
        if (button.insetTop != template.insetTop) button.insetTop = template.insetTop
        if (button.insetBottom != template.insetBottom) button.insetBottom = template.insetBottom
        if (button.insetLeft != template.insetLeft) button.insetLeft = template.insetLeft
        if (button.insetRight != template.insetRight) button.insetRight = template.insetRight
        if (button.paddingStart != template.paddingStart || button.paddingTop != template.paddingTop ||
            button.paddingEnd != template.paddingEnd || button.paddingBottom != template.paddingBottom
        ) {
            button.setPaddingRelative(
                template.paddingStart, template.paddingTop,
                template.paddingEnd, template.paddingBottom
            )
        }
        if (button.minWidth != template.minWidth) button.minWidth = template.minWidth
        if (button.minimumWidth != template.minimumWidth) button.minimumWidth = template.minimumWidth
        if (button.minHeight != template.minHeight) button.minHeight = template.minHeight
        if (button.minimumHeight != template.minimumHeight) {
            button.minimumHeight = template.minimumHeight
        }
        // A detached elevated template does not carry the live animator's elevation.
        val ownsElevation = (template as? NativelyConfiguredButton)?.usesElevatedLabelStyle == true &&
            button.stateListAnimator != null
        if (!ownsElevation && button.elevation != template.elevation) {
            button.elevation = template.elevation
        }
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
        val family = integer("buttonFamily").toInt()
        val profile = integer("buttonStyle").toInt()
        require((family == 1 && (profile == 1 || profile in 2..5 && integer("buttonMappingVersion") == 3L)) ||
            (family == 2 && profile in 1..4 && integer("buttonMappingVersion") == 3L))
        require(integer("buttonMappingVersion") in 1L..3L && integer("buttonMetricContext") == current.serial &&
            number("buttonDensity") == current.density &&
            string("buttonResourceIdentity") == current.resource && string("buttonLocale") == current.locale &&
            integer("buttonLinePolicy") == 0L && properties["enabled"] is NativelyValue.BoolValue)
        val title = string("title")
        require(family != 2 || title.isEmpty())
        require(title.none { it.code in listOf(10, 13, 133, 8232, 8233) })
        val typography = (properties["buttonTypographyVersion"] as? NativelyValue.IntValue)?.value ?: 0L
        require(!properties.containsKey("buttonTypographyVersion") || typography == 1L)
        val optionalTypography = typography == 1L
        require(!optionalTypography || integer("buttonMappingVersion") == 3L)
        val iconMetrics = (properties["buttonIconMetricsVersion"] as? NativelyValue.IntValue)?.value ?: 0L
        require(!properties.containsKey("buttonIconMetricsVersion") || iconMetrics == 1L)
        require(iconMetrics == 0L || optionalTypography)
        require(iconMetrics == 1L || !properties.containsKey("buttonIconSizeScale"))
        val iconScale = if (iconMetrics == 1L) number("buttonIconSizeScale") else 1.0
        require(iconScale.isFinite() && iconScale > 0)
        val weight = integer("buttonFontWeight")
        val style = integer("buttonFontStyle")
        val direction = integer("textDirection")
        val alignment = integer("buttonAlignment")
        val brightness = integer("buttonBrightness")
        require((weight in 100L..900L && weight % 100L == 0L || optionalTypography && weight == 0L) &&
            (style in 0L..1L || optionalTypography && style == 255L) &&
            direction in 0L..1L && alignment in 0L..3L && brightness in 0L..1L)
        val size = (properties["buttonFontSize"] as? NativelyValue.DoubleValue)?.value ?: error("Missing buttonFontSize")
        require(size.isFinite() && (size > 0 || optionalTypography && size == 0.0) &&
            (!optionalTypography || size <= 4096))
        val scale = number("buttonTextScale")
        require((size * scale).isFinite())
        val padding = if (properties.containsKey("buttonPaddingMode")) {
            val mode = integer("buttonPaddingMode")
            require(integer("buttonMappingVersion") >= 2L && mode in 0L..1L)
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
        val attributed = (properties["buttonAttributedTitle"] as? NativelyValue.AttributedTextValue)?.value
        if (attributed != null) {
            require(integer("buttonMappingVersion") == 3L && attributed.text == title)
            require(attributed.runs.all { run ->
                run.fontSize.isFinite() && (run.fontSize > 0 || optionalTypography && run.fontSize == 0.0) &&
                    (!optionalTypography || run.fontSize <= 4096) &&
                    (run.fontWeight in 100..900 && run.fontWeight % 100 == 0 || optionalTypography && run.fontWeight == 0) &&
                    (run.fontStyle in 0..1 || optionalTypography && run.fontStyle == 255)
            })
        }
        val tag = if (properties.containsKey("buttonIconTag")) integer("buttonIconTag").toInt() else 0
        var selector = ""
        var scalar = 0
        var iconSize = 0.0
        var gap = 0.0
        var placement = 0
        var mirror = false
        if (tag != 0) {
            require(integer("buttonMappingVersion") == 3L && tag in 1..2)
            selector = string("buttonIconSelector")
            val rawScalar = integer("buttonIconCodePoint")
            require(rawScalar in 0L..0x10ffffL && rawScalar !in 0xd800L..0xdfffL)
            scalar = rawScalar.toInt()
            iconSize = (properties["buttonIconSize"] as? NativelyValue.DoubleValue)?.value ?: error("Missing icon size")
            require(iconSize.isFinite() && (iconSize >= 0 || iconMetrics == 1L && iconSize == -1.0))
            gap = (properties["buttonIconGap"] as? NativelyValue.DoubleValue)?.value ?: error("Missing icon gap")
            placement = integer("buttonIconPlacement").toInt()
            mirror = (properties["buttonIconMirror"] as? NativelyValue.BoolValue)?.value ?: error("Missing mirror")
            require(iconSize <= 4096 && gap.isFinite() && (gap >= 0 || iconMetrics == 1L && gap == -1.0) && gap <= 4096 && placement in 0..1)
            val weight = integer("buttonIconFontWeight")
            if (tag == 1) {
                val face = org.json.JSONArray(selector)
                require(face.length() == 4 && face.getLong(2) == weight)
            } else require(selector.isEmpty() && scalar == 0 && weight == 0L && !mirror)
        }
        require(iconSize == -1.0 || iconScale == 1.0)
        fun color(name: String) = properties[name].paintArgb(context)
        fun nonnegative(name: String): Double? = (properties[name] as? NativelyValue.DoubleValue)?.value?.also {
            require(it.isFinite() && it >= 0 && it * current.density <= 0x3fffffff)
        }
        require(!properties.containsKey("buttonShape") && !properties.containsKey("buttonCornerRadius")) {
            "Android button shape overrides are not supported; use native variants or buttonBorderWidth/Color"
        }
        return ButtonConfiguration(title, size, scale, weight.toInt(), style.toInt(),
            if (properties.containsKey("buttonFontFamily")) string("buttonFontFamily") else null,
            direction.toInt(), alignment.toInt(), brightness.toInt(),
            properties["textColor"].paintArgb(context),
            if (properties.containsKey("semanticsLabel")) string("semanticsLabel") else null, padding,
            (properties["buttonResolvedForeground"] as? NativelyValue.BoolValue)?.value ?: false,
            properties["buttonBackground"].paintArgb(context),
            properties["buttonOverlay"].paintArgb(context), vertical.toInt(), attributed,
            tag, selector, scalar, iconSize, gap, placement, mirror, color("buttonIconColor"),
            nonnegative("buttonBorderWidth"), color("buttonBorderColor"), 0, 0.0,
            (properties["buttonClip"] as? NativelyValue.BoolValue)?.value ?: false,
            (properties["buttonSemanticRole"] as? NativelyValue.BoolValue)?.value ?: true,
            (properties["buttonEnableFeedback"] as? NativelyValue.BoolValue)?.value ?: true,
            family, profile, (properties["buttonSelected"] as? NativelyValue.BoolValue)?.value ?: false,
            (properties["buttonSelectable"] as? NativelyValue.BoolValue)?.value ?: false, typography.toInt(), iconMetrics.toInt(), iconScale,
            visualInsetX = nonnegative("buttonVisualInsetX") ?: 0.0,
            visualInsetY = nonnegative("buttonVisualInsetY") ?: 0.0,
            hasVisualSizing = properties.containsKey("buttonVisualInsetX") ||
                properties.containsKey("buttonVisualInsetY"),
            nativeTheme = (properties["nativeTheme"] as? NativelyValue.StringValue)?.let {
                requireNotNull(NativelyThemePalette.decode(it.value, context))
            })
    }

    internal val hostedBoundsProperties = setOf(
        "buttonHostedMinWidth", "buttonHostedMinHeight", "buttonHostedMaxWidth", "buttonHostedMaxHeight",
        "buttonHostedFixedWidth", "buttonHostedFixedHeight"
    )

    internal fun hostedButtonConfiguration(context: Context, properties: Map<String, NativelyValue>): ButtonConfiguration {
        require((properties["buttonHostedControl"] as? NativelyValue.IntValue)?.value == 1L)
        for (key in hostedBoundsProperties) properties[key]?.let {
            require(it is NativelyValue.DoubleValue && it.value.isFinite() && it.value >= 0.0)
        }
        for (axis in listOf("Width", "Height")) {
            val minimum = (properties["buttonHostedMin$axis"] as? NativelyValue.DoubleValue)?.value ?: 0.0
            val maximum = (properties["buttonHostedMax$axis"] as? NativelyValue.DoubleValue)?.value ?: Double.POSITIVE_INFINITY
            require(minimum <= maximum)
        }
        val input = buttonConfiguration(context, properties.filterKeys {
            it != "buttonHostedControl" && it != "buttonHostedGeneric" && it != "hostedSubtreeRoot" && it != "hostedSubtreeMode" && it !in hostedBoundsProperties
        })
        return if (properties.containsKey("buttonHostedGeneric")) {
            require(properties["buttonHostedGeneric"] == NativelyValue.BoolValue(true) && input.family == 1)
            input.copy(family = 0)
        } else input
    }

    internal fun makeHostedButton(context: Context, input: ButtonConfiguration): android.widget.Button =
        if (input.family == 0) android.widget.Button(context).apply {
            setPadding(0, 0, 0, 0)
            text = input.title
            contentDescription = input.title
            layoutDirection = if (input.direction == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        } else makeConfiguredButton(context, input)

    /** Individual native fitting only. Toolbar remains responsible for aggregate placement. */
    internal fun fitHostedButton(context: Context, input: ButtonConfiguration, properties: Map<String, NativelyValue>): Pair<Double, Double> {
        fun value(name: String) = (properties[name] as? NativelyValue.DoubleValue)?.value
        fun fixed(axis: String) = value("buttonHostedFixed$axis")?.coerceIn(
            value("buttonHostedMin$axis") ?: 0.0,
            value("buttonHostedMax$axis") ?: Double.POSITIVE_INFINITY)
        fun minimum(axis: String) = fixed(axis) ?: value("buttonHostedMin$axis") ?: 0.0
        fun maximum(axis: String) = fixed(axis) ?: value("buttonHostedMax$axis") ?: -1.0
        if (input.family == 0) {
            val button = makeHostedButton(context, input)
            button.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            val density = context.resources.displayMetrics.density.toDouble()
            fun constrain(axis: String, natural: Double) = max(minimum(axis), min(natural,
                maximum(axis).takeIf { it >= 0 } ?: Double.POSITIVE_INFINITY))
            return constrain("Width", button.measuredWidth / density) to constrain("Height", button.measuredHeight / density)
        }
        return fitButton(context, input, minWidth = minimum("Width"), maxWidth = maximum("Width"),
            minHeight = minimum("Height"), maxHeight = maximum("Height"))
    }

    internal val barItemProperties = setOf(
        "buttonIconTag", "buttonIconSelector", "buttonIconCodePoint", "buttonIconFontWeight",
        "buttonIconSize", "buttonIconMirror", "buttonIconColor", "textColor", "enabled",
        "buttonSelected", "semanticsLabel", "textDirection",
        "buttonIconMetricsVersion", "buttonIconSizeScale", "buttonIconGap", "buttonBrightness", "nativeTheme"
    )

    internal fun barItemConfiguration(properties: Map<String, NativelyValue>, context: Context? = NativelyAndroidHost.shared.context): ButtonConfiguration {
        require(properties.keys.all { it in barItemProperties })
        fun integer(name: String) = (properties[name] as? NativelyValue.IntValue)?.value
            ?: error("Missing $name")
        fun boolean(name: String) = (properties[name] as? NativelyValue.BoolValue)?.value
            ?: error("Missing $name")
        val optional = properties.containsKey("buttonIconMetricsVersion")
        require(!optional || integer("buttonIconMetricsVersion") == 1L)
        val iconScale = if (optional) (properties["buttonIconSizeScale"] as? NativelyValue.DoubleValue)?.value ?: error("Missing icon scale") else 1.0
        require(optional || !properties.containsKey("buttonIconSizeScale"))
        val gap = (properties["buttonIconGap"] as? NativelyValue.DoubleValue)?.value
            ?: if (optional) error("Missing icon gap") else 0.0
        require(gap.isFinite() && (gap in 0.0..4096.0 || optional && gap == -1.0))
        val tag = integer("buttonIconTag").toInt()
        val selector = (properties["buttonIconSelector"] as? NativelyValue.StringValue)?.value
            ?: error("Missing icon selector")
        val scalar = integer("buttonIconCodePoint")
        val weight = integer("buttonIconFontWeight")
        val size = (properties["buttonIconSize"] as? NativelyValue.DoubleValue)?.value
            ?: error("Missing icon size")
        val mirror = boolean("buttonIconMirror")
        val direction = integer("textDirection").toInt()
        require(tag in 1..2 && direction in 0..1 && size.isFinite() && (size in 0.0..4096.0 || optional && size == -1.0))
        require(iconScale.isFinite() && iconScale > 0 && (size == -1.0 || iconScale == 1.0))
        require(scalar in 0L..0x10ffffL && scalar !in 0xd800L..0xdfffL)
        if (tag == 1) {
            val face = org.json.JSONArray(selector)
            require(face.length() == 4 && face.getLong(2) == weight)
        } else require(selector.isEmpty() && scalar == 0L && weight == 0L && !mirror)
        boolean("enabled")
        return ButtonConfiguration("", direction = direction,
            nativeTheme = (properties["nativeTheme"] as? NativelyValue.StringValue)?.let {
                NativelyThemePalette.decode(it.value, context) ?: error("Invalid native theme")
            },
            foreground = properties["textColor"].paintArgb(context),
            semanticsLabel = (properties["semanticsLabel"] as? NativelyValue.StringValue)?.value,
            iconTag = tag, iconSelector = selector, iconCodePoint = scalar.toInt(),
            iconSize = size, iconMirror = mirror,
            iconColor = properties["buttonIconColor"].paintArgb(context),
            selected = (properties["buttonSelected"] as? NativelyValue.BoolValue)?.value ?: false,
            family = if (optional) 2 else 1, typographyVersion = if (optional) 1 else 0,
            fontSize = if (optional) 0.0 else 14.0, fontWeight = if (optional) 0 else 400,
            fontStyle = if (optional) 255 else 0, iconMetricsVersion = if (optional) 1 else 0,
            iconSizeScale = iconScale, iconGap = gap,
            brightness = if (optional) integer("buttonBrightness").toInt().also { require(it in 0..1) } else 1)
    }

    internal fun validButtonProperty(name: String, value: NativelyValue): Boolean {
        if (name == "nativeTheme") return value is NativelyValue.NullValue ||
            value is NativelyValue.StringValue && NativelyThemePalette.decode(value.value) != null
        val strings = setOf("title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale", "buttonIconSelector")
        val integers = setOf("buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext",
            "buttonIconMetricsVersion", "buttonTypographyVersion", "buttonFontWeight", "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness", "buttonPaddingMode", "buttonFocusRequest", "buttonIconTag", "buttonIconCodePoint", "buttonIconFontWeight", "buttonIconPlacement", "buttonShape")
        val numbers = setOf("buttonIconSizeScale", "buttonDensity", "buttonFontSize", "buttonTextScale", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom", "buttonVisualInsetX", "buttonVisualInsetY", "buttonVerticalAlignment", "buttonIconSize", "buttonIconGap", "buttonBorderWidth", "buttonCornerRadius")
        val colors = setOf("textColor", "buttonBackground", "buttonOverlay", "buttonIconColor", "buttonBorderColor")
        val booleans = setOf("enabled", "buttonResolvedForeground", "buttonFocusTarget", "buttonCanRequestFocus", "buttonIconMirror", "buttonClip", "buttonSemanticRole", "buttonEnableFeedback", "buttonSelected", "buttonSelectable")
        if (name != "buttonAttributedTitle" && name !in strings && name !in integers && name !in numbers && name !in colors && name !in booleans) return false
        if (value is NativelyValue.NullValue) return true
        return when (name) {
            "buttonAttributedTitle" -> value is NativelyValue.AttributedTextValue
            in strings -> value is NativelyValue.StringValue
            in integers -> value is NativelyValue.IntValue
            in numbers -> value is NativelyValue.DoubleValue
            in colors -> value.isPaintColor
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
        val resource = "Android/${Build.VERSION.SDK_INT}/MDC1.14.0Expressive/TextButton/map3/fonts/${NativelyTextStyleResolver.bundledFontIdentity(context)}"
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

    // v5 title/image inputs use the existing bounded record parser.
    private fun readButtonContent(record: ByteBuffer, base: ButtonConfiguration): Pair<ButtonConfiguration, Boolean> {
        val mode = record.get().toInt() and 0xff
        val icon = record.get().toInt() and 0xff
        val placement = record.get().toInt() and 0xff
        val mirror = record.get().toInt() and 0xff
        val count = record.short.toInt() and 0xffff
        val reserved = record.short.toInt() and 0xffff
        val codePoint = record.int
        val size = record.double
        val gap = record.double
        val selectorLength = record.int
        val faceWeight = record.short.toInt() and 0xffff
        val reserved2 = record.short.toInt() and 0xffff
        val runsLength = record.int
        if (selectorLength !in 0..65535 || runsLength < 0 || selectorLength > record.remaining() ||
            runsLength > record.remaining() - selectorLength) throw ButtonWireFailure(-5)
        val selectorBytes = ByteArray(selectorLength).also { record.get(it) }
        val selector = Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(selectorBytes)).toString()
        val endPosition = record.position() + runsLength
        var valid = mode in 0..1 && icon in 0..2 && placement in 0..1 && mirror in 0..1 && reserved == 0 && reserved2 == 0
        val runs = mutableListOf<NativelyTextRun>()
        var previous = 0L
        repeat(count) {
            val start = record.int.toLong() and 0xffffffffL
            val end = record.int.toLong() and 0xffffffffL
            val fontSize = record.double
            val weight = record.short.toInt() and 0xffff
            val style = record.get().toInt() and 0xff
            val family = readButtonString(record)
            val splitSurrogate = end > 0 && end < base.title.length && Character.isHighSurrogate(base.title[end.toInt() - 1])
            valid = valid && start == previous && start < end && end <= base.title.length && !splitSurrogate &&
                fontSize.isFinite() && (fontSize > 0 || base.typographyVersion == 1 && fontSize == 0.0) &&
                (base.typographyVersion != 1 || fontSize <= 4096) &&
                (weight in 100..900 && weight % 100 == 0 || base.typographyVersion == 1 && weight == 0) &&
                (style in 0..1 || base.typographyVersion == 1 && style == 255)
            runs += NativelyTextRun(start, end, fontSize, weight, style, null, family.ifEmpty { null })
            previous = end
        }
        if (record.position() != endPosition) throw ButtonWireFailure(-15)
        val iconScale = if (base.iconMetricsVersion == 1) record.double else 1.0
        valid = valid && iconScale.isFinite() && iconScale > 0 && (size == -1.0 || iconScale == 1.0)
        valid = valid && (if (mode == 0) count == 0 else previous == base.title.length.toLong())
        if (icon == 0) valid = valid && selector.isEmpty() && faceWeight == 0 && codePoint == 0 &&
            size == 0.0 && gap == 0.0 && placement == 0 && mirror == 0
        else {
            valid = valid && size.isFinite() && (size >= 0 || base.iconMetricsVersion == 1 && size == -1.0) && size <= 4096 && gap.isFinite() && (gap >= 0 || base.iconMetricsVersion == 1 && gap == -1.0) && gap <= 4096
            if (icon == 2) valid = valid && selector.isEmpty() && faceWeight == 0 && codePoint == 0 && mirror == 0
            else {
                val face = runCatching { org.json.JSONArray(selector) }.getOrNull()
                valid = valid && codePoint in 0..0x10ffff && codePoint !in 0xd800..0xdfff && face?.length() == 4 &&
                    (face.isNull(0) || face.opt(0) is String) && face.opt(1) is String && face.optString(1).isNotEmpty() &&
                    face.optInt(2) == faceWeight && faceWeight in 100..900 && faceWeight % 100 == 0 &&
                    face.optString(3) in listOf("normal", "italic")
            }
        }
        return base.copy(attributedTitle = if (mode == 1) NativelyAttributedText(base.title, runs) else null,
            iconTag = icon, iconSelector = selector, iconCodePoint = codePoint, iconSize = size,
            iconGap = gap, iconPlacement = placement, iconMirror = mirror == 1, iconSizeScale = iconScale) to valid
    }

    private fun readButtonFit(record: ByteBuffer, flags: Int, version: Int): ButtonFitRecord {
        val glyphFit = version == 26
        val optional = version == 13 || version == 14 || glyphFit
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
        if (version >= 4) {
            val mode = record.get().toInt() and 0xff
            val paddingReserved = listOf(record.get(), record.get(), record.get())
            val values = List(4) { record.double }
            validPadding = mode in 0..1 && paddingReserved.all { it == 0.toByte() } &&
                values.all { it.isFinite() && it >= 0 && (mode == 1 || it == 0.0) && representable(it) }
            if (mode == 1 && validPadding) padding = values
        }
        var input = ButtonConfiguration(title, size, scale, weight, fontStyle,
            fontFamily.ifEmpty { null }, direction, alignment, brightness, padding = padding,
            typographyVersion = if (optional) 1 else 0, iconMetricsVersion = if (version == 14 || glyphFit) 1 else 0)
        val canonicalSubtree = version != 23 || record.remaining() >= 56 &&
            (0 until 40).all { record.get(record.position() + it) == 0.toByte() }
        val content = if (version == 5 || optional || version == 23) readButtonContent(record, input) else input to true
        input = content.first.copy(family = family, profile = style)
        val preferred = if (version == 23) record.double to record.double else null
        if (preferred != null) input = input.copy(preferredContent = preferred)
        val canonicalGlyph = if (glyphFit) {
            val owner = record.long
            val appearance = record.int
            owner == 0L && appearance == 0 && family == 2 && input.iconTag == 1 &&
                input.iconSize == -1.0 && input.iconGap == 0.0 && input.iconPlacement == 0 &&
                !input.iconMirror && input.attributedTitle == null && size == 0.0 && weight == 0 &&
                fontFamily.isEmpty() && fontStyle == 255 && scale == 1.0 &&
                minWidth == 0.0 && maxWidth == -1.0 && minHeight == 0.0 && maxHeight == -1.0
        } else true
        val valid = canonicalSubtree && canonicalGlyph && (preferred == null || family == 2 && title.isEmpty() &&
            listOf(preferred.first, preferred.second).all { it.isFinite() && it >= 0 && representable(it) }) && content.second && validPadding && flags == 0 && reserved == 0 && tail.all { it == 0.toByte() } &&
            serial > 0 && resource.isNotEmpty() && locale.isNotEmpty() &&
            density.isFinite() && density > 0 && size.isFinite() && (size > 0 || optional && size == 0.0) && (!optional || size <= 4096) &&
            scale.isFinite() && scale > 0 && (size * scale).isFinite() &&
            (weight in 100..900 && weight % 100 == 0 || optional && weight == 0) && (fontStyle in 0..1 || optional && fontStyle == 255) &&
            direction in 0..1 && alignment in 0..3 && linePolicy == 0 && brightness in 0..1 &&
            !title.contains('\n') && !title.contains('\r') &&
            bounds(minWidth, maxWidth) && bounds(minHeight, maxHeight) &&
            listOf(minWidth, maxWidth, minHeight, maxHeight).all { representable(it) } &&
            fontPixels.isFinite() && (fontPixels > 0 || optional && fontPixels == 0.0) && fontPixels <= Float.MAX_VALUE.toDouble()
        val labelProfile = family == 1 && (style == 1 || style in 2..5 && version >= 5)
        val iconProfile = family == 2 && style in 1..4 && (version == 5 || optional || version == 23) && title.isEmpty()
        val expectedMapping = if (optional || version == 23) 3 else version - 2
        val status = if (!(labelProfile || iconProfile) || mapping != expectedMapping) -102 else if (valid) 0 else -103
        return ButtonFitRecord(serial, density, locale, resource,
            input,
            minWidth, maxWidth, minHeight, maxHeight, status)
    }

    private fun recordMeasurementDiagnostic(
        output: ByteBuffer?, status: Int, index: Int, kind: Int, reason: String
    ) {
        if (output == null || output.getInt(12) != 0) return
        val text = reason.toByteArray(Charsets.UTF_8)
        if (text.isEmpty() || text.size > minOf(output.limit(), 256) - 16) return

        output.position(0)
        output.putInt(status).putInt(index).putShort(kind.toShort()).putShort(0)
        output.putInt(text.size).put(text)
    }

    private fun measureButtons(
        request: ByteBuffer, response: ByteBuffer, count: Int, version: Int, context: Context?,
        diagnostic: ByteBuffer?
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
                if (length < 8 || version >= 13 && length > 1024 * 1024 || length > request.limit() - start) throw ButtonWireFailure(-5)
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
                        if (count != 1 || version >= 13) return -103
                        val family = record.short.toInt() and 0xffff
                        val style = record.short.toInt() and 0xffff
                        contextStatus = if (flags != 0) -103 else if ((family == 1 && style == 1) || (family == 2 && style in 1..4 && version == 5)) 0 else -102
                    }
                    1 -> {
                        fits.add(readButtonFit(record, flags, version))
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
                    output.putInt(2).putInt(version - 2).putLong(current!!.serial).putDouble(current.density)
                    putButtonString(output, current.locale)
                    putButtonString(output, current.resource)
                }
                1 -> for ((index, fit) in fits.withIndex()) {
                    var status = fit.status
                    if (status == 0 && (fit.serial != current!!.serial || fit.density != current.density ||
                            fit.locale != current.locale || fit.resource != current.resource)) {
                        status = -104
                        recordMeasurementDiagnostic(diagnostic, status, index, 1,
                            "Android button fitting uses a different measurement context than this request.")
                    }
                    var size: Pair<Double, Double>? = null
                    if (status == 0) {
                        try {
                            val density = current!!.density.toFloat()
                            size = if (version == 26) {
                                val native = makeConfiguredButton(context!!, fit.input, density)
                                val square = native.defaultIconSize / density.toDouble() * fit.input.iconSizeScale
                                square to square
                            } else fitButton(context!!, fit.input, density,
                                fit.minWidth, fit.maxWidth, fit.minHeight, fit.maxHeight)
                            if (!size.first.isFinite() || size.first < 0 || !size.second.isFinite() || size.second < 0) {
                                status = -106
                                recordMeasurementDiagnostic(diagnostic, status, index, 1,
                                    "Android returned invalid dimensions for the configured button.")
                            }
                        } catch (_: IllegalArgumentException) {
                            status = -105
                            recordMeasurementDiagnostic(diagnostic, status, index, 1,
                                "Android rejected the arguments while configuring or fitting the button.")
                        } catch (_: IllegalStateException) {
                            status = -105
                            recordMeasurementDiagnostic(diagnostic, status, index, 1,
                                "Android control state prevented configured-button fitting.")
                        }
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

    private data class SubtreeFit(val role: Int, val mode: Int, val index: Int, val width: Double, val height: Double)

    private data class AppBarFit(
        val serial: Long, val density: Double, val resource: String, val locale: String,
        val width: Double, val presentation: Int, val direction: Int, val brightness: Int,
        val scale: Double, val title: String, val family: String, val fontSize: Double,
        val weight: Int, val fontStyle: Int, val leadingMode: Int,
        val leading: ButtonFitRecord?, val actions: List<Pair<Int, ButtonFitRecord?>>,
        val compactAlignment: Int = 0, val expandedAlignment: Int = 0,
        val subtitle: String? = null, val subtitleDirection: Int = 0,
        val subtitleFamily: String = "", val subtitleSize: Double = 0.0,
        val subtitleWeight: Int = 0, val subtitleStyle: Int = 255,
        val search: Map<String, NativelyValue>? = null, val searchPlacement: Int = 0, val searchEntry: Int = 0,
        val subtrees: List<SubtreeFit> = emptyList(), val startPadding: Double? = null, val endPadding: Double? = null,
        val titleSpacing: Double? = null, val actionsPadding: NativelyAppBarActionPadding? = null,
    )

    private fun boundedRecord(parent: ByteBuffer): ByteBuffer {
        val length = parent.int
        if (length < 8 || length > 1024 * 1024 || length - 4 > parent.remaining()) throw ButtonWireFailure(-5)
        val record = parent.slice().order(ByteOrder.LITTLE_ENDIAN).apply { limit(length - 4) }
        parent.position(parent.position() + length - 4)
        return record
    }

    private fun readAppBar(record: ByteBuffer, version: Int): AppBarFit {
        if (record.short.toInt() != 3 || record.short.toInt() != 0) throw ButtonWireFailure(-103)
        val serial = record.long
        val density = record.double
        val resourceLength = record.short.toInt() and 65535
        val localeLength = record.short.toInt() and 65535
        fun field(length: Int): String {
            if (length > record.remaining()) throw ButtonWireFailure(-5)
            val bytes = record.slice().apply { limit(length) }
            val value = Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT).decode(bytes).toString()
            record.position(record.position() + length)
            return value
        }
        val resource = field(resourceLength)
        val locale = field(localeLength)
        val width = record.double
        fun byte() = record.get().toInt() and 255
        val presentation = byte(); val direction = byte(); val brightness = byte(); val leadingMode = byte()
        val scale = record.double
        val titleLength = record.short.toInt() and 65535
        val familyLength = record.short.toInt() and 65535
        val title = field(titleLength); val family = field(familyLength)
        val fontSize = record.double; val weight = record.short.toInt() and 65535
        val fontStyle = byte(); val reserved = byte()
        if (serial <= 0 || !density.isFinite() || density <= 0 || resource.isEmpty() || locale.isEmpty() ||
            !width.isFinite() || width <= 0 || ceil(width * density) > 0x3fffffff ||
            presentation !in 0..3 || direction !in 0..1 || brightness !in 0..1 || leadingMode !in 0..4 ||
            !scale.isFinite() || scale <= 0 || !fontSize.isFinite() || fontSize < 0 || fontSize > 4096 ||
            scale * density * (if (fontSize == 0.0) 4096.0 else fontSize) > 0x3fffffff ||
            (weight != 0 && (weight !in 100..900 || weight % 100 != 0)) || fontStyle !in listOf(0, 1, 255) || reserved != 0)
            throw ButtonWireFailure(-103)
        fun nested(): ButtonFitRecord {
            val child = boundedRecord(record)
            if (child.short.toInt() != 1) throw ButtonWireFailure(-103)
            val flags = child.short.toInt() and 65535
            val fit = readButtonFit(child, flags, if (version >= 15) 14 else if (version >= 13) version else 5)
            if (child.hasRemaining()) throw ButtonWireFailure(-15)
            if (fit.status != 0) throw ButtonWireFailure(fit.status.toLong())
            if (fit.serial != serial || fit.density != density || fit.resource != resource || fit.locale != locale)
                throw ButtonWireFailure(-104)
            return fit
        }
        val leadingLength = record.int
        val leading = if (leadingMode >= 2) {
            val start = record.position()
            val fit = nested()
            if (record.position() - start != leadingLength) throw ButtonWireFailure(-5)
            fit
        } else { if (leadingLength != 0) throw ButtonWireFailure(-103); null }
        val count = record.int
        if (count !in 0..4096 || count > record.remaining() / 8) throw ButtonWireFailure(-5)
        val actions = List(count) {
            val representation = byte()
            if (representation !in 0..(if (version == 21 || version >= 28) 3 else 2) || List(3) { byte() }.any { it != 0 }) throw ButtonWireFailure(-103)
            representation to if (representation == 3) { if (record.int != 0) throw ButtonWireFailure(-103); null } else nested()
        }
        var compactAlignment = 0; var expandedAlignment = 0; var subtitle: String? = null
        var subtitleDirection = 0; var subtitleFamily = ""; var subtitleSize = 0.0
        var subtitleWeight = 0; var subtitleStyle = 255
        if (version >= 15) {
            val extensionLength = record.int
            if (extensionLength < 20 || extensionLength > record.remaining() || (version == 15 && extensionLength != record.remaining())) throw ButtonWireFailure(-5)
            compactAlignment = byte(); expandedAlignment = byte()
            val present = byte(); subtitleDirection = byte()
            val textLength = record.short.toInt() and 65535
            val familyLength = record.short.toInt() and 65535
            val text = field(textLength); subtitleFamily = field(familyLength)
            subtitleSize = record.double; subtitleWeight = record.short.toInt() and 65535
            subtitleStyle = byte(); val reserved = byte()
            if (extensionLength != 20 + textLength + familyLength || compactAlignment !in 0..2 ||
                expandedAlignment !in 0..2 || present !in 0..1 || subtitleDirection !in 0..2 ||
                !subtitleSize.isFinite() || subtitleSize < 0 || subtitleSize > 4096 ||
                scale * density * (if (subtitleSize == 0.0) 4096.0 else subtitleSize) > 0x3fffffff ||
                (subtitleWeight != 0 && (subtitleWeight !in 100..900 || subtitleWeight % 100 != 0)) ||
                subtitleStyle !in listOf(0, 1, 255) || reserved != 0 ||
                (present == 0 && (text.isNotEmpty() || subtitleFamily.isNotEmpty() || subtitleDirection != 0 ||
                    subtitleSize != 0.0 || subtitleWeight != 0 || subtitleStyle != 255))) throw ButtonWireFailure(-103)
            if (present == 1) subtitle = text
        }
        var search: Map<String, NativelyValue>? = null
        if (version >= 16) {
            val length = record.int
            if (length < 0 || length > record.remaining()) throw ButtonWireFailure(-5)
            val end = record.position() + length
            if (length > 0) {
                if (record.short.toInt() != 1) throw ButtonWireFailure(-103)
                val values = mutableMapOf<String, NativelyValue>()
                values["hintText"] = NativelyValue.StringValue(field(record.int.also { if (it < 0 || it > 65535) throw ButtonWireFailure(-5) }))
                val mask = byte()
                if (mask and 31 != mask) throw ButtonWireFailure(-103)
                if (mask and 1 != 0) values["queryColor"] = NativelyValue.ColorValue(record.int.toLong() and 0xffffffffL)
                if (mask and 2 != 0) values["queryFontFamily"] = NativelyValue.StringValue(field(record.int.also { if (it < 0 || it > 65535) throw ButtonWireFailure(-5) }))
                if (mask and 4 != 0) values["queryFontSize"] = NativelyValue.DoubleValue(record.double)
                if (mask and 8 != 0) values["queryFontWeight"] = NativelyValue.IntValue((record.short.toInt() and 65535).toLong())
                if (mask and 16 != 0) values["queryFontStyle"] = NativelyValue.IntValue(byte().toLong())
                if (record.position() != end || values.any { !NativelyAppBarSearch.valid(it.key, it.value) }) throw ButtonWireFailure(-103)
                search = values
            }
        }
        val searchPlacement = if (version >= 17) byte() else 0
        val searchEntry = if (version >= 18) byte() else 0
        if (searchEntry !in 0..3 || searchPlacement !in 0..1 || (search == null && (searchPlacement != 0 || searchEntry != 0)) ||
            (searchEntry in listOf(0, 2) && searchPlacement == 1 && presentation in 1..2 && title.isEmpty() && !subtitle.isNullOrEmpty()))
            throw ButtonWireFailure(-103)
        val subtrees = if (version >= 19) {
            val length = record.int
            if (length < 4 || length > record.remaining()) throw ButtonWireFailure(-5)
            if (record.short.toInt() != (if (version == 21 || version >= 28) 2 else 1)) throw ButtonWireFailure(-103)
            val count = record.short.toInt() and 65535
            val paddingBytes = when (version) { 28 -> 16; 29 -> 56; else -> 0 }
            if (count > 4098 || length != 4 + count * 20 ||
                length != record.remaining() + 4 - paddingBytes) throw ButtonWireFailure(-5)
            var previous = -1
            List(count) {
                val role = byte(); val mode = byte(); val index = record.short.toInt() and 65535
                val w = record.double; val h = record.double
                val order = role * 4096 + index
                if (role !in 0..2 || mode !in 0..1 || index > 4095 || (role != 2 && index != 0) ||
                    (role == 1 && (mode != 0 || presentation != 0 || title.isNotEmpty() || subtitle != null)) ||
                    (role == 2 && (index >= actions.size || (mode == 0) != (actions[index].first == 3))) ||
                    (role == 0 && ((mode == 0 && leadingMode != 0) || (mode == 1 && leading == null))) ||
                    order <= previous || !w.isFinite() || !h.isFinite() || w < 0 || h < 0 ||
                    ceil(w * density) > 0x3fffffff || ceil(h * density) > 0x3fffffff) throw ButtonWireFailure(-103)
                previous = order
                SubtreeFit(role, mode, index, w, h)
            }
        } else emptyList()
        fun padding(): Double? {
            val value = record.double
            if (value == -1.0) return null
            if (!NativelyAppBar.validPadding(value, density)) throw ButtonWireFailure(-103)
            return value
        }
        val startPadding = if (version >= 28) padding() else null
        val endPadding = if (version >= 28) padding() else null
        val titleSpacing = if (version == 29) padding() else null
        val actionInsets = if (version == 29) List(4) { padding() }.filterNotNull() else emptyList()
        if (actionInsets.isNotEmpty() && actionInsets.size != 4 ||
            presentation != 0 && (titleSpacing != null || actionInsets.isNotEmpty())) throw ButtonWireFailure(-103)
        val actionsPadding = if (actionInsets.isEmpty()) null else NativelyAppBarActionPadding(
            actionInsets[0], actionInsets[1], actionInsets[2], actionInsets[3])
        if (record.hasRemaining()) throw ButtonWireFailure(-15)
        actions.forEachIndexed { index, action ->
            if (action.first == 3 && subtrees.count { it.role == 2 && it.index == index && it.mode == 0 } != 1) throw ButtonWireFailure(-103)
        }
        return AppBarFit(serial, density, resource, locale, width, presentation, direction, brightness,
            scale, title, family, fontSize, weight, fontStyle, leadingMode, leading, actions,
            compactAlignment, expandedAlignment, subtitle, subtitleDirection, subtitleFamily,
            subtitleSize, subtitleWeight, subtitleStyle, search, searchPlacement, searchEntry, subtrees,
            startPadding, endPadding, titleSpacing, actionsPadding)
    }

    private fun fitAppBar(context: Context, input: AppBarFit): Pair<Double, Double> {
        val override = Configuration(context.resources.configuration).apply {
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (input.brightness == 0) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            fontScale = input.scale.toFloat()
        }
        val bar = NativelyAppBar.create(context.createConfigurationContext(override))
        val density = input.density
        fun control(fit: ButtonFitRecord, representation: Int): android.widget.Button {
            val configuration = if (representation == 2) fit.input.copy(family = 0) else fit.input
            val button = makeHostedButton(bar.context, configuration)
            val properties = mapOf(
                "buttonHostedMinWidth" to NativelyValue.DoubleValue(fit.minWidth),
                "buttonHostedMinHeight" to NativelyValue.DoubleValue(fit.minHeight)
            ) + listOf("Width" to fit.maxWidth, "Height" to fit.maxHeight).filter { it.second >= 0 }
                .associate { "buttonHostedMax" + it.first to NativelyValue.DoubleValue(it.second) }
            val size = fitHostedButton(bar.context, configuration, properties)
            // Match mounted hosted controls: Toolbar may constrain a natural
            // leading child, but never beyond its individually fitted width.
            button.maxWidth = ceil(size.first * density).toInt()
            button.minWidth = max(button.minWidth, ceil(fit.minWidth * density).toInt())
            button.layoutParams = androidx.appcompat.widget.Toolbar.LayoutParams(
                ceil(size.first * density).toInt(), ceil(size.second * density).toInt(),
                android.view.Gravity.START or android.view.Gravity.CENTER_VERTICAL)
            return button
        }
        fun icon(fit: ButtonFitRecord) = if (fit.input.iconMetricsVersion == 1)
            makeConfiguredButton(bar.context, fit.input, density.toFloat()).icon
            else if (fit.input.iconTag == 1) NativelyTextStyleResolver.bundledGlyph(bar.context, fit.input.iconSelector,
                fit.input.iconCodePoint, fit.input.iconSize, fit.input.iconMirror, density.toFloat()) else null
        if (input.leadingMode == 1) {
            val value = TypedValue()
            if (bar.context.theme.resolveAttribute(androidx.appcompat.R.attr.homeAsUpIndicator, value, true))
                bar.toolbar.setNavigationIcon(value.resourceId)
        } else if (input.leading != null) {
            if (input.leadingMode == 2) bar.toolbar.navigationIcon = icon(input.leading)
            else bar.setLeadingControl(control(input.leading, input.leadingMode - 2).apply {
                if (input.leading.minWidth != input.leading.maxWidth) layoutParams.width = android.view.ViewGroup.LayoutParams.WRAP_CONTENT
            })
        }
        input.actions.forEachIndexed { index, (representation, fit) ->
            val item = bar.toolbar.menu.add(0, index + 1, index, fit?.input?.title ?: "Status")
            item.setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
            if (representation == 3) item.isEnabled = false
            else if (representation == 0) item.icon = icon(fit!!)
            else item.actionView = control(fit!!, representation)
        }
        input.subtrees.forEach { content ->
            val fit = if (content.role == 0) input.leading else if (content.role == 2) input.actions[content.index].second else null
            val existing = if (content.role == 0) fit?.let { control(it, input.leadingMode - 2) }
                else if (content.role == 2) input.actions[content.index].let { entry -> entry.second?.let { control(it, entry.first) } } else null
            val slot = NativelySubtreeSlot(bar.context, existing).apply {
                preferredWidth = ceil(content.width * density).toInt()
                preferredHeight = ceil(content.height * density).toInt()
                rowOffer = { bar.slotOfferWidth to bar.compactRowHeight }
                if (fit != null) constrain = { width, height ->
                    fun bound(natural: Int, low: Double, high: Double): Int = natural.coerceIn(
                        ceil(low * density).toInt(), if (high < 0) Int.MAX_VALUE else ceil(high * density).toInt())
                    bound(width, fit.minWidth, fit.maxWidth) to bound(height, fit.minHeight, fit.maxHeight)
                }
                layoutParams = androidx.appcompat.widget.Toolbar.LayoutParams(-2, -2,
                    android.view.Gravity.START or android.view.Gravity.CENTER_VERTICAL)
            }
            when (content.role) {
                0 -> bar.setLeadingControl(slot)
                1 -> bar.setComposedTitle(slot, input.compactAlignment)
                2 -> bar.toolbar.menu.findItem(content.index + 1).actionView = slot
            }
        }
        val title = NativelyAppBar.metricTitle(bar.context, input.title, input.fontSize,
            input.family.ifEmpty { null }, input.weight, input.fontStyle)
        val subtitle = input.subtitle?.let {
            val label = NativelyAppBar.metricTitle(bar.context, it, input.subtitleSize,
                input.subtitleFamily.ifEmpty { null }, input.subtitleWeight, input.subtitleStyle)
            if (input.subtitleDirection == 0) label else androidx.core.text.BidiFormatter.getInstance(input.direction == 0)
                .unicodeWrap(label, if (input.subtitleDirection == 2) androidx.core.text.TextDirectionHeuristicsCompat.RTL
                    else androidx.core.text.TextDirectionHeuristicsCompat.LTR)
        }
        bar.configure(if (input.presentation == 3) 0 else input.presentation, title,
            if (input.direction == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR,
            subtitle, input.compactAlignment, input.expandedAlignment)
        input.search?.let { properties ->
            val entry = com.google.android.material.search.SearchBar(android.view.ContextThemeWrapper(bar.context,
                com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch)).apply {
                hint = (properties["hintText"] as? NativelyValue.StringValue)?.value
            }
            if (input.searchEntry in listOf(0, 2)) bar.setSearchBar(entry, input.searchPlacement == 1)
            else if (input.searchEntry == 1) bar.toolbar.menu.add(0, Int.MAX_VALUE, 0,
                entry.navigationContentDescription?.takeIf { it.isNotBlank() } ?: bar.context.getString(
                    androidx.appcompat.R.string.abc_searchview_description_search)).apply {
                icon = androidx.appcompat.content.res.AppCompatResources.getDrawable(
                    entry.context, com.google.android.material.R.drawable.ic_search_black_24)
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
            }
        }
        bar.setHorizontalPadding(input.startPadding, input.endPadding, density)
        bar.setCompactSpacing(input.titleSpacing, input.actionsPadding, density)
        val width = ceil(input.width * density).toInt()
        bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        val heightSpec = if (input.presentation == 3)
            View.MeasureSpec.makeMeasureSpec(bar.collapsedHeight, View.MeasureSpec.EXACTLY)
        else View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY), heightSpec)
        check(bar.parent == null && bar.toolbar.windowToken == null)
        return width / density to bar.measuredHeight / density
    }

    private fun measureAppBars(request: ByteBuffer, response: ByteBuffer, count: Int,
        context: Context?, version: Int, diagnostic: ByteBuffer?): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (response.remaining() < 16 + 52 * count) return -107
        try {
            val inputs = List(count) { readAppBar(boundedRecord(request), version) }
            if (request.hasRemaining()) return -15
            val current = currentButtonContext(context)
            val stale = inputs.indexOfFirst { it.serial != current.serial || it.density != current.density ||
                it.locale != current.locale || it.resource != current.resource }
            if (stale >= 0) {
                recordMeasurementDiagnostic(diagnostic, -104, stale, 3,
                    "Android AppBar fitting uses a different measurement context than this request.")
                return -104
            }
            val sizes = inputs.map { fitAppBar(context, it) }
            if (sizes.any { !it.first.isFinite() || !it.second.isFinite() || it.second <= 0 }) return -106
            val output = ByteBuffer.allocate(16 + 52 * count).order(ByteOrder.LITTLE_ENDIAN)
            output.putInt(RESPONSE_MAGIC).putInt(version).putInt(count).putInt(52 * count)
            sizes.forEach { (width, height) ->
                output.putInt(52).putShort(3).putShort(0).putInt(0)
                output.putDouble(width).putDouble(height).putLong(0).putDouble(0.0).putLong(current.serial)
            }
            output.flip(); response.put(output)
            return (16 + 52 * count).toLong()
        } catch (failure: ButtonWireFailure) { return failure.code }
        catch (_: BufferUnderflowException) { return -5 }
        catch (_: CharacterCodingException) { return -16 }
        catch (_: IllegalArgumentException) { return -105 }
        catch (_: IllegalStateException) { return -105 }
    }

    private fun measureListTiles(
        request: ByteBuffer, response: ByteBuffer, count: Int, context: Context?,
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (count < 1 || response.remaining() < 16 + 32 * count) return -2
        val current = runCatching { currentButtonContext(context) }.getOrNull() ?: return -19
        val density = current.density.toFloat()
        val tile = NativelyListTile.create(context)
        val fits = ArrayList<Pair<Double, Double>>(count)

        for (id in 1..count) {
            val start = request.position()
            if (request.remaining() < 33) return -5
            val size = request.int
            if (size !in 33..32800 || size > request.limit() - start || request.int != id) return -5
            if (request.long != current.serial) return -15
            val width = request.double
            val maxHeight = request.double
            if (width !in 0.0..65535.0 || maxHeight != -1.0 && maxHeight !in 0.0..65535.0) return -15

            val utf8 = request.slice().apply { limit(size - 32) }
            val descriptor = try {
                Charsets.UTF_8.newDecoder().decode(utf8).toString()
            } catch (_: CharacterCodingException) {
                return -16
            }
            request.position(start + size)
            val configuration = NativelyListTile.Configuration.decode(context, descriptor) ?: return -15
            tile.configure(configuration)
            val fit = tile.fit(width, maxHeight, density)
            if (!fit.isFinite() || fit < 0) return -106
            fits.add(width to fit)
        }
        if (request.hasRemaining()) return -2

        response.putInt(RESPONSE_MAGIC).putInt(30).putInt(count).putInt(32 * count)
        for ((index, fit) in fits.withIndex()) {
            response.putInt(index + 1).putInt(0).putLong(current.serial)
                .putDouble(fit.first).putDouble(fit.second)
        }
        return (16 + 32 * count).toLong()
    }

    private fun measureSegmentedButtons(
        request: ByteBuffer, response: ByteBuffer, count: Int, context: Context?,
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (count < 1) return -2
        val responseLength = 16 + 28 * count
        if (response.remaining() < responseLength) return -107
        val current = runCatching { currentButtonContext(context) }.getOrNull() ?: return -19

        val labels = ArrayList<List<String>>(count)
        repeat(count) {
            if (request.remaining() < 16) return -2
            val length = request.int
            if (length !in 17..32784 || request.remaining() < length - 4 || request.int != 10) return -103
            if (request.long != current.serial) return -104
            val utf8 = ByteArray(length - 16)
            request.get(utf8)
            val encoded = runCatching {
                Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(utf8)).toString()
            }.getOrNull() ?: return -103
            labels.add(NativelySegmentedButton.decodeTitles(encoded) ?: return -103)
        }
        if (request.hasRemaining()) return -2

        val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        val sizes = ArrayList<Pair<Double, Double>>(count)
        for (titles in labels) {
            val control = NativelySegmentedButton(context)
            control.loadMeasurementTitles(titles)
            control.measure(unspecified, unspecified)
            val width = control.measuredWidth / current.density
            val height = control.measuredHeight / current.density
            if (!width.isFinite() || !height.isFinite() || width <= 0 || height <= 0) return -106
            sizes.add(width to height)
        }

        response.putInt(RESPONSE_MAGIC).putInt(34).putInt(count).putInt(28 * count)
        for ((width, height) in sizes) {
            response.putDouble(width).putDouble(height).putDouble(-1.0).putInt(0)
        }
        return responseLength.toLong()
    }

    private fun measureLinearProgress(
        request: ByteBuffer, response: ByteBuffer, count: Int, context: Context?,
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (count < 1 || request.remaining() != 32 * count) return -2
        val length = 16 + 28 * count
        if (response.remaining() < length) return -107
        val current = runCatching { currentButtonContext(context) }.getOrNull() ?: return -19
        val control = NativelyLinearProgress(context)
        val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        val sizes = ArrayList<Pair<Double, Double>>(count)
        repeat(count) {
            if (request.int != 32 || request.int != 9) return -103
            if (request.long != current.serial) return -104
            val width = request.double
            val mode = request.long
            val pixels = width * current.density
            if (mode !in 0L..1L || !pixels.isFinite() || pixels <= 0 || pixels > 0x3fffffff) return -103
            val exactWidth = pixels.roundToInt()
            if (exactWidth == 0) return -106
            control.isIndeterminate = mode == 1L
            control.measure(View.MeasureSpec.makeMeasureSpec(exactWidth, View.MeasureSpec.EXACTLY), unspecified)
            val height = control.measuredHeight / current.density
            if (control.measuredWidth != exactWidth || !height.isFinite() || height <= 0) return -106
            sizes.add(width to height)
        }
        response.putInt(RESPONSE_MAGIC).putInt(33).putInt(count).putInt(28 * count)
        for ((width, height) in sizes) {
            response.putDouble(width).putDouble(height).putDouble(-1.0).putInt(0)
        }
        return length.toLong()
    }

    private fun measureSliders(
        request: ByteBuffer, response: ByteBuffer, count: Int, context: Context?,
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (count < 1 || request.remaining() != 24 * count) return -2
        val length = 16 + 28 * count
        if (response.remaining() < length) return -107
        val current = runCatching { currentButtonContext(context) }.getOrNull() ?: return -19
        val control = NativelySlider(context)
        val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        val sizes = ArrayList<Pair<Double, Double>>(count)
        repeat(count) {
            if (request.int != 24 || request.int != 8) return -103
            if (request.long != current.serial) return -104
            val width = request.double
            val pixels = width * current.density
            if (!pixels.isFinite() || pixels <= 0 || pixels > 0x3fffffff) return -103
            val exactWidth = pixels.roundToInt()
            if (exactWidth <= 2 * control.trackSidePadding) return -106
            control.measure(View.MeasureSpec.makeMeasureSpec(exactWidth, View.MeasureSpec.EXACTLY), unspecified)
            val height = control.measuredHeight / current.density
            if (!height.isFinite() || height <= 0) return -106
            sizes.add(width to height)
        }
        response.putInt(RESPONSE_MAGIC).putInt(32).putInt(count).putInt(28 * count)
        for ((width, height) in sizes) {
            response.putDouble(width).putDouble(height).putDouble(-1.0).putInt(0)
        }
        return length.toLong()
    }

    private fun measureSwitches(
        request: ByteBuffer, response: ByteBuffer, count: Int, context: Context?,
    ): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (count < 1 || request.remaining() != 16 * count) return -2
        val length = 16 + 28 * count
        if (response.remaining() < length) return -107
        val current = runCatching { currentButtonContext(context) }.getOrNull() ?: return -19

        repeat(count) {
            if (request.int != 16 || request.int != 7) return -103
            if (request.long != current.serial) return -104
        }
        val control = NativelySwitch(context)
        val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        control.measure(unspecified, unspecified)
        val width = control.measuredWidth / current.density
        val height = control.measuredHeight / current.density
        if (!width.isFinite() || width <= 0 || !height.isFinite() || height <= 0) return -106

        response.putInt(RESPONSE_MAGIC).putInt(31).putInt(count).putInt(28 * count)
        repeat(count) { response.putDouble(width).putDouble(height).putDouble(-1.0).putInt(0) }
        return length.toLong()
    }

    private fun measureProgress(request: ByteBuffer, response: ByteBuffer, count: Int,
        context: Context?, version: Int, diagnostic: ByteBuffer?): Long {
        if (Looper.myLooper() != Looper.getMainLooper()) return -14
        if (context == null) return -19
        if (response.remaining() < 16 + 52 * count) return -107
        try {
            val current = currentButtonContext(context)
            val sizes = ArrayList<Pair<Double, Double>>()
            repeat(count) { index ->
                val r = boundedRecord(request)
                if (r.short.toInt() != 4 || r.short.toInt() != 0 || r.int != (if (version == 22) 2 else 1)) return -103
                val serial = r.long
                val resource = readButtonString(r)
                val locale = readButtonString(r)
                val density = r.double
                val brightness = r.get().toInt()
                val direction = r.get().toInt()
                val mode = r.get().toInt()
                val reserved = r.get().toInt()
                val mask = r.int
                val stroke = r.double
                val gap = r.double
                val minW = r.double; val maxW = r.double
                val minH = r.double; val maxH = r.double
                val variant = if (version == 22) r.get().toInt() else 0
                if (version == 22 && (variant !in 1..2 || r.get().toInt() != 0 || r.short.toInt() != 0)) return -103
                if (r.hasRemaining()) return -15
                if (resource.isEmpty() || locale.isEmpty() || !density.isFinite() || density <= 0 ||
                    brightness !in 0..1 || direction !in 0..1 || mode !in 0..1 || reserved != 0 || mask !in 0..3 ||
                    (mask and 1 == 0 && stroke.toRawBits() != 0L) || (mask and 1 != 0 && (!stroke.isFinite() || stroke <= 0)) ||
                    (mask and 2 == 0 && gap.toRawBits() != 0L) || (mask and 2 != 0 && (!gap.isFinite() || gap < 0))) return -103
                if (serial != current.serial || resource != current.resource || locale != current.locale || density != current.density) {
                    recordMeasurementDiagnostic(diagnostic, -104, index, 4,
                        "Android progress fitting uses a different measurement context than this request.")
                    return -104
                }
                val properties = mutableMapOf<String, NativelyValue>(
                    "progressMappingVersion" to NativelyValue.IntValue(if (version == 22) 2 else 1),
                    "progressMetricContextSerial" to NativelyValue.IntValue(serial),
                    "progressBrightness" to NativelyValue.IntValue(brightness.toLong()),
                    "progressDirection" to NativelyValue.IntValue(direction.toLong()))
                if (variant != 0) properties["progressAndroidVariant"] = NativelyValue.StringValue(if (variant == 1) "flat" else "wavy")
                if (mode == 1) properties["progressValue"] = NativelyValue.DoubleValue(0.0)
                if (mask and 1 != 0) properties["progressStrokeWidth"] = NativelyValue.DoubleValue(stroke)
                if (mask and 2 != 0) properties["progressTrackGap"] = NativelyValue.DoubleValue(gap)
                NativelyCircularProgress.validate(context, properties)
                val control = NativelyCircularProgress(NativelyCircularProgress.themed(context, brightness))
                control.configure(properties)
                fun spec(minimum: Double, maximum: Double): Int {
                    require(minimum.isFinite() && minimum >= 0 && (maximum == -1.0 || maximum.isFinite() && maximum >= minimum))
                    require(minimum * density <= 0x3fffffff && (maximum == -1.0 || maximum * density <= 0x3fffffff))
                    return when {
                        maximum == -1.0 -> View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                        minimum == maximum -> View.MeasureSpec.makeMeasureSpec(ceil(maximum * density).toInt(), View.MeasureSpec.EXACTLY)
                        else -> View.MeasureSpec.makeMeasureSpec(ceil(maximum * density).toInt(), View.MeasureSpec.AT_MOST)
                    }
                }
                control.measure(spec(minW, maxW), spec(minH, maxH))
                fun constrained(pixels: Int, minimum: Double, maximum: Double) =
                    max(minimum, pixels / density).let { if (maximum == -1.0) it else min(maximum, it) }
                sizes.add(constrained(control.measuredWidth, minW, maxW) to constrained(control.measuredHeight, minH, maxH))
            }
            if (request.hasRemaining()) return -15
            val output = ByteBuffer.allocate(16 + 52 * count).order(ByteOrder.LITTLE_ENDIAN)
            output.putInt(RESPONSE_MAGIC).putInt(version).putInt(count).putInt(52 * count)
            sizes.forEach { (w, h) ->
                output.putInt(52).putShort(4).putShort(0).putInt(0)
                output.putDouble(w).putDouble(h).putLong(0).putDouble(0.0).putLong(current.serial)
            }
            output.flip(); response.put(output)
            return (16 + 52 * count).toLong()
        } catch (failure: ButtonWireFailure) { return failure.code }
        catch (_: BufferUnderflowException) { return -5 }
        catch (_: CharacterCodingException) { return -16 }
        catch (_: IllegalArgumentException) { return -105 }
        catch (_: IllegalStateException) { return -105 }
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
        densityOverride: Float? = null,
        diagnosticBuffer: ByteBuffer? = null
    ): Long {
        val diagnostic = diagnosticBuffer?.takeIf { it.remaining() > 16 && !it.isReadOnly }
            ?.slice()?.order(ByteOrder.LITTLE_ENDIAN)
        diagnostic?.putInt(12, 0)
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
        if (version != LEGACY_ABI_VERSION && version != ABI_VERSION && version != 3 && version != 4 && version != 5 &&
            version !in 12..34) {
            return -4L // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }

        val count = requestBuffer.int
        val payloadLen = requestBuffer.int

        if (count < 0 || count > 4096 || payloadLen < 0 || payloadLen > 16 * 1024 * 1024 - (if (version >= 12) 16 else 0) || requestBuffer.remaining() < payloadLen) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        if (version == 31) {
            if (requestBuffer.remaining() != payloadLen) return -2
            return measureSwitches(requestBuffer, responseBuffer, count, context)
        }
        if (version == 32) {
            if (requestBuffer.remaining() != payloadLen) return -2
            return measureSliders(requestBuffer, responseBuffer, count, context)
        }
        if (version == 33) {
            if (requestBuffer.remaining() != payloadLen) return -2
            return measureLinearProgress(requestBuffer, responseBuffer, count, context)
        }
        if (version == 34) {
            if (requestBuffer.remaining() != payloadLen) return -2
            return measureSegmentedButtons(requestBuffer, responseBuffer, count, context)
        }
        if (version == 30) {
            if (requestBuffer.remaining() != payloadLen) return -2
            return measureListTiles(requestBuffer, responseBuffer, count, context)
        }

        if (version == 27) {
            if (Looper.myLooper() != Looper.getMainLooper()) return -14
            if (context == null) return -19
            if (count != 1 || payloadLen <= 16 || requestBuffer.remaining() != payloadLen ||
                responseBuffer.remaining() < 24) return -2
            val density = densityOverride ?: NativelyAndroidHost.shared.density
            val width = requestBuffer.double * density
            val heightLimit = requestBuffer.double
            val height = heightLimit * density
            if (!density.isFinite() || density <= 0 || !width.isFinite() ||
                width < 1 || width > NativelyNavigationBar.MAX_MEASURE_SIZE ||
                (heightLimit != -1.0 && (!height.isFinite() || height < 0 ||
                    height > NativelyNavigationBar.MAX_MEASURE_SIZE))) return -15
            val encoded = try {
                Charsets.UTF_8.newDecoder().decode(requestBuffer).toString()
            } catch (_: CharacterCodingException) { return -16 }
            val configuration = NativelyNavigationBar.decode(context, encoded) ?: return -15
            val measured = NativelyNavigationBar.measureHeight(
                context,
                configuration,
                width.roundToInt(),
                if (heightLimit == -1.0) null else height.roundToInt(),
            )
            responseBuffer.putInt(RESPONSE_MAGIC).putInt(version).putInt(1).putInt(8)
            responseBuffer.putDouble(measured.toDouble() / density)
            return 24
        }

        if (version == 20 || version == 22) {
            if (count == 0 || requestBuffer.remaining() != payloadLen) return -15
            return measureProgress(requestBuffer, responseBuffer, count, context, version, diagnostic)
        }
        if (version >= 13 && version != 24 && version != 25) {
            if (count == 0 || requestBuffer.remaining() != payloadLen || payloadLen < 8) return -15
            return when (requestBuffer.getShort(requestBuffer.position() + 4).toInt()) {
                1 -> if (version >= 15 && version != 23 && version != 26) -103 else measureButtons(requestBuffer, responseBuffer, count, version, context, diagnostic)
                3 -> if (version == 26) -103 else measureAppBars(requestBuffer, responseBuffer, count, context, version, diagnostic)
                else -> -103
            }
        }
        if (version == 12) {
            if (count == 0 || requestBuffer.remaining() != payloadLen) return -15
            return measureAppBars(requestBuffer, responseBuffer, count, context, version, diagnostic)
        }
        if (version == 3 || version == 4 || version == 5) {
            if (requestBuffer.remaining() != payloadLen) return -15
            return measureButtons(requestBuffer, responseBuffer, count, version, context, diagnostic)
        }

        val isParagraph = version == 24
        val isTextOptions = version == 25
        val isTypedText = isParagraph || isTextOptions
        if (isTypedText && (count == 0 || requestBuffer.remaining() != payloadLen)) return -2
        val resultLength = if (isParagraph) 84 else if (isTextOptions) 40 else RESULT_RECORD_LENGTH
        val requiredResponseCapacity = HEADER_LENGTH + count * resultLength
        if (responseBuffer.remaining() < requiredResponseCapacity) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        val density = densityOverride ?: NativelyAndroidHost.shared.density

        // Reserve header space in response
        responseBuffer.position(HEADER_LENGTH)

        for (i in 0 until count) {
            var paragraphEnd = 0
            var embeddedEnd = 0
            if (isTypedText) {
                val suffixLength = if (isTextOptions) 28 else 20
                if (requestBuffer.remaining() < suffixLength) return -5
                val start = requestBuffer.position()
                val length = requestBuffer.int
                val kind = requestBuffer.short.toInt()
                val flags = requestBuffer.short.toInt()
                val embedded = requestBuffer.int
                if (length < suffixLength || length > requestBuffer.limit() - start ||
                    kind != (if (isTextOptions) 6 else 5) || flags != 0 || embedded != length - suffixLength) return -12
                paragraphEnd = start + length
                embeddedEnd = requestBuffer.position() + embedded
            }
            if (requestBuffer.remaining() < 2)
 return -5L // Truncated
            val contentLen = requestBuffer.short.toInt() and 0xFFFF
            if (requestBuffer.remaining() < contentLen) return -5L
            val contentBytes = ByteArray(contentLen)
            requestBuffer.get(contentBytes)
            val content = if (isTypedText) {
                try { Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(contentBytes)).toString()
                } catch (_: CharacterCodingException) { return -16 }
            } else String(contentBytes, Charsets.UTF_8)

            if (requestBuffer.remaining() < 13) return -5L
            val fontSize = requestBuffer.double
            val fontWeight = requestBuffer.short.toInt() and 0xFFFF
            val fontStyle = requestBuffer.get().toInt() and 0xFF
            val familyLen = requestBuffer.short.toInt() and 0xFFFF

            if (requestBuffer.remaining() < familyLen) return -5L
            val familyBytes = ByteArray(familyLen)
            requestBuffer.get(familyBytes)
            val family = if (isTypedText) {
                try { Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(familyBytes)).toString().ifEmpty { null }
                } catch (_: CharacterCodingException) { return -16 }
            } else if (familyLen > 0) String(familyBytes, Charsets.UTF_8) else null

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
                        if (!spanFontSize.isFinite() || (if (isTextOptions) spanFontSize < 0.0 else spanFontSize <= 0.0)) return -12L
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

            var paragraphAlignment = -1
            var paragraphDirection = 1
            var paragraphSoftWrap = true
            var paragraphOverflow = 0
            if (isTypedText) {
                if (requestBuffer.position() != embeddedEnd || requestBuffer.remaining() < (if (isTextOptions) 16 else 8)) return -12
                paragraphAlignment = requestBuffer.int
                paragraphDirection = requestBuffer.int
                if (isTextOptions) {
                    val wrap = requestBuffer.int
                    val overflow = requestBuffer.int
                    if (wrap !in 0..1 || overflow !in 0..3) return -12
                    paragraphSoftWrap = wrap == 1
                    paragraphOverflow = overflow
                }
                if (requestBuffer.position() != paragraphEnd || paragraphAlignment !in -1..2 ||
                    paragraphDirection !in 0..1 || !maxWidth.isFinite() ||
                    (if (isTextOptions) maxWidth < 0 && maxWidth != -1.0 else maxWidth < 0) ||
                    maxWidth * density > 0x3fffffff || maxHeight != -1.0 || (!isTextOptions && maxLines != -1) ||
                    !fontSize.isFinite() || (if (isTextOptions) fontSize < 0 else fontSize <= 0) ||
                    !textScaleFactor.isFinite() || textScaleFactor <= 0 ||
                    (fontWeight != 0 && fontWeight !in 100..900) || fontStyle !in 0..1 ||
                    (!isTextOptions && spans.isNotEmpty())) return -12
            }

            val fontSizePx = NativelyTextStyleResolver.resolveTextSizePx(
                fontSize = fontSize,
                density = density,
                textScaleFactor = textScaleFactor,
                allowZeroSize = isTextOptions
            )

            val typeface = NativelyTextStyleResolver.resolveTypeface(
                context,
                family,
                fontWeight,
                fontStyle
            )

            if (isParagraph) {
                // Same TextView owner/configuration and pixel allocation as display.
                val view = NativelySelectableTextView(context ?: return -12).apply {
                    setTextIsSelectable(false)
                    setPadding(0, 0, 0, 0)
                    includeFontPadding = false
                    setTextSize(TypedValue.COMPLEX_UNIT_PX, fontSizePx)
                    this.typeface = typeface
                    textDirection = if (paragraphDirection == 0) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
                    layoutDirection = if (paragraphDirection == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                    gravity = Gravity.TOP or when (paragraphAlignment) {
                        0 -> Gravity.LEFT
                        1 -> Gravity.RIGHT
                        2 -> Gravity.CENTER_HORIZONTAL
                        else -> Gravity.START
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                        hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    }
                    text = content
                }
                val widthPx = NativelyDensity.toDevicePixels(maxWidth, density)
                view.measure(View.MeasureSpec.makeMeasureSpec(widthPx, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                view.layout(0, 0, widthPx, view.measuredHeight)
                val layout = view.layout ?: return -12
                val last = layout.lineCount - 1
                if (last < 0) return -12
                var naturalWidth = 0f
                for (line in 0..last) naturalWidth = max(naturalWidth, layout.getLineRight(line) - layout.getLineLeft(line))

                responseBuffer.putInt(84).putShort(5).putShort(0).putInt(0)
                responseBuffer.putDouble(min(maxWidth, ceil(naturalWidth / density).toDouble()))
                responseBuffer.putDouble(view.measuredHeight / density.toDouble())
                responseBuffer.putDouble(layout.getLineBaseline(0) / density.toDouble())
                responseBuffer.putDouble(layout.getLineLeft(last) / density.toDouble())
                responseBuffer.putDouble(layout.getLineRight(last) / density.toDouble())
                responseBuffer.putDouble(layout.getLineTop(last) / density.toDouble())
                responseBuffer.putDouble(layout.getLineBottom(last) / density.toDouble())
                responseBuffer.putDouble(layout.getLineBaseline(last) / density.toDouble())
                responseBuffer.putInt(layout.getParagraphDirection(last)).putInt(0)
                continue
            }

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

                    val spanEffectiveSize = if (span.fontSize > 0.0 || isTextOptions) span.fontSize else fontSize
                    val spanSizePx = Math.round(spanEffectiveSize * density).toInt()
                    if (spanSizePx > 0 || isTextOptions) {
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

            if (isTextOptions) {
                // Ordinary Text uses the same passive TextView and native Layout as paint.
                val view = NativelySelectableTextView(context ?: return -12).apply {
                    setTextIsSelectable(false)
                    setPadding(0, 0, 0, 0)
                    includeFontPadding = false
                    setTextSize(TypedValue.COMPLEX_UNIT_PX, fontSizePx)
                    this.typeface = typeface
                    textDirection = if (paragraphDirection == 0) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
                    layoutDirection = if (paragraphDirection == 0) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                    gravity = Gravity.TOP or when (paragraphAlignment) {
                        0 -> Gravity.LEFT
                        1 -> Gravity.RIGHT
                        2 -> Gravity.CENTER_HORIZONTAL
                        else -> Gravity.START
                    }
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    setHorizontallyScrolling(!paragraphSoftWrap)
                    this.maxLines = if (maxLines > 0) maxLines else Int.MAX_VALUE
                    text = charSequence
                }
                val metrics = NativelyParagraph.configure(view,
                    if (maxWidth < 0) null else NativelyDensity.toDevicePixels(maxWidth, density),
                    paragraphSoftWrap, paragraphOverflow, if (maxLines > 0) maxLines else Int.MAX_VALUE)
                val measuredWidth = metrics.width / density.toDouble()
                responseBuffer.putInt(40).putShort(6).putShort(0).putInt(0)
                responseBuffer.putDouble(measuredWidth)
                responseBuffer.putDouble(metrics.height / density.toDouble())
                responseBuffer.putDouble(metrics.baseline / density.toDouble())
                responseBuffer.putInt(0)
                continue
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

        if (isTypedText && requestBuffer.hasRemaining()) return -2

        // Write 16-byte response header at start
        responseBuffer.putInt(0, RESPONSE_MAGIC)
        responseBuffer.putInt(4, version)
        responseBuffer.putInt(8, count)
        responseBuffer.putInt(12, count * resultLength)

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
            // TextView includes fallback font metrics on API 28 and later.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                builder.setUseLineSpacingFromFallbacks(true)
            }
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

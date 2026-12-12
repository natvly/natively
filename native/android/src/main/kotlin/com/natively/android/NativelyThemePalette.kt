package com.natively.android

import android.content.res.ColorStateList
import android.graphics.Color
import androidx.compose.ui.graphics.Color as ComposeColor
import androidx.core.graphics.ColorUtils
import com.google.android.material.button.MaterialButton
import com.google.android.material.color.MaterialColors
import org.json.JSONArray

/** Immutable validated paint input; Material continues to resolve native state. */
internal data class NativelyThemePalette(
    val brightness: Int,
    val accent: Int?,
    val roles: Map<String, Int>?,
    val surface: Int? = null,
) {
    /** The role table follows the pinned Expressive resources, not Flutter painting. */
    fun applyToButton(button: MaterialButton, family: Int, profile: Int, enabledFill: Int? = null) {
        fun role(name: String, attr: Int): Int = roles?.get(name) ?: MaterialColors.getColor(button, attr)
        val nativeSurface = MaterialColors.getColor(button, com.google.android.material.R.attr.colorSurface)
        val surface = ColorUtils.compositeColors(this.surface ?: role("surface", com.google.android.material.R.attr.colorSurface), nativeSurface)
        val onSurface = role("onSurface", com.google.android.material.R.attr.colorOnSurface)
        val primary = accent ?: role("primary", androidx.appcompat.R.attr.colorPrimary)
        val onPrimary = roles?.get("onPrimary") ?: if (accent != null) onAccent(enabledFill ?: primary, surface)
            else role("onPrimary", com.google.android.material.R.attr.colorOnPrimary)
        val legacy = if (roles == null && accent != null) MaterialColors.getColorRoles(accent, brightness == 1) else null
        val secondary = roles?.get("secondary") ?: legacy?.accent ?: role("secondary", com.google.android.material.R.attr.colorSecondary)
        val onSecondary = roles?.get("onSecondary") ?: legacy?.onAccent ?: role("onSecondary", com.google.android.material.R.attr.colorOnSecondary)
        val tonal = roles?.get("secondaryContainer") ?: legacy?.accentContainer ?: role("secondaryContainer", com.google.android.material.R.attr.colorSecondaryContainer)
        val onTonal = roles?.get("onSecondaryContainer") ?: legacy?.onAccentContainer ?: role("onSecondaryContainer", com.google.android.material.R.attr.colorOnSecondaryContainer)
        val variant = role("onSurfaceVariant", com.google.android.material.R.attr.colorOnSurfaceVariant)
        val surfaceContainer = role("surfaceContainer", com.google.android.material.R.attr.colorSurfaceContainer)
        val inverse = role("inverseSurface", com.google.android.material.R.attr.colorSurfaceInverse)
        val onInverse = role("onInverseSurface", com.google.android.material.R.attr.colorOnSurfaceInverse)
        val foreground = when {
            profile == 2 -> onPrimary
            profile == 3 -> onTonal
            family == 1 && profile != 4 -> primary
            family == 1 -> variant
            else -> accent ?: variant
        }
        val selectedForeground = when {
            family != 2 || profile == 1 -> primary
            profile == 2 -> onPrimary
            profile == 3 -> onSecondary
            else -> onInverse
        }
        val uncheckedForeground = if (family == 2 && profile == 2) variant else foreground
        val fill = when {
            profile == 1 || profile == 4 -> Color.TRANSPARENT
            profile == 2 -> primary
            family == 1 && profile == 5 -> role("surfaceContainerLow", com.google.android.material.R.attr.colorSurfaceContainerLow)
            else -> tonal
        }
        val selectedFill = when {
            family != 2 || profile == 1 -> Color.TRANSPARENT
            profile == 2 -> primary
            profile == 3 -> secondary
            else -> inverse
        }
        val uncheckedFill = if (family == 2 && profile == 2) surfaceContainer else fill
        val disabled = intArrayOf(-android.R.attr.state_enabled)
        val checked = intArrayOf(android.R.attr.state_checkable, android.R.attr.state_checked)
        val checkable = intArrayOf(android.R.attr.state_checkable)
        fun alpha(color: Int, source: Int) = ColorUtils.setAlphaComponent(color,
            (Color.alpha(color) * Color.alpha(source) / 255.0).toInt())
        val nativeDisabled = button.textColors.getColorForState(disabled, button.currentTextColor)
        val text = ColorStateList(arrayOf(disabled, checked, checkable, intArrayOf()),
            intArrayOf(alpha(onSurface, nativeDisabled), selectedForeground, uncheckedForeground, foreground))
        button.setTextColor(text)
        button.iconTint = text
        val nativeFill = button.backgroundTintList
        if (family == 2 && profile in 2..4) {
            val disabledFill = alpha(onSurface, nativeFill?.getColorForState(if (profile == 4) intArrayOf(-android.R.attr.state_enabled, android.R.attr.state_checked) else disabled, 0) ?: 0)
            button.backgroundTintList = if (profile == 4) ColorStateList(
                arrayOf(intArrayOf(-android.R.attr.state_enabled, android.R.attr.state_checked), checked, checkable, intArrayOf()),
                intArrayOf(disabledFill, selectedFill, uncheckedFill, fill))
            else ColorStateList(arrayOf(disabled, checked, checkable, intArrayOf()),
                intArrayOf(disabledFill, selectedFill, uncheckedFill, fill))
        }
        if (family == 1 && profile in 2..5 && profile != 4) {
            val disabledFill = alpha(onSurface, nativeFill?.getColorForState(disabled, 0) ?: 0)
            button.backgroundTintList = ColorStateList(arrayOf(disabled, intArrayOf()), intArrayOf(disabledFill, fill))
        }
        if (profile == 4) {
            button.strokeColor = ColorStateList(arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf()),
                intArrayOf(Color.TRANSPARENT, role("outlineVariant", com.google.android.material.R.attr.colorOutlineVariant)))
        }
        val nativeRipple = button.rippleColor
        if (nativeRipple != null) {
            val states = mutableListOf<IntArray>()
            val colors = mutableListOf<Int>()
            for ((selection, color) in listOf(checked to selectedForeground, checkable to uncheckedForeground, intArrayOf() to foreground)) {
                for (interaction in listOf(android.R.attr.state_pressed, android.R.attr.state_focused, android.R.attr.state_hovered)) {
                    val state = selection + interaction
                    states.add(state)
                    colors.add(alpha(color, nativeRipple.getColorForState(state, nativeRipple.defaultColor)))
                }
            }
            states.add(intArrayOf())
            colors.add(alpha(foreground, nativeRipple.defaultColor))
            button.rippleColor = ColorStateList(states.toTypedArray(), colors.toIntArray())
        }
    }

    fun composeColors(base: androidx.compose.material3.ColorScheme): androidx.compose.material3.ColorScheme {
        return base.copy(
            primary = (accent ?: roles?.get("primary"))?.let { ComposeColor(it) } ?: base.primary,
            onPrimary = (roles?.get("onPrimary"))?.let { ComposeColor(it) } ?: base.onPrimary,
            primaryContainer = (roles?.get("primaryContainer"))?.let { ComposeColor(it) } ?: base.primaryContainer,
            onPrimaryContainer = (roles?.get("onPrimaryContainer"))?.let { ComposeColor(it) } ?: base.onPrimaryContainer,
            primaryFixed = (roles?.get("primaryFixed"))?.let { ComposeColor(it) } ?: base.primaryFixed,
            primaryFixedDim = (roles?.get("primaryFixedDim"))?.let { ComposeColor(it) } ?: base.primaryFixedDim,
            onPrimaryFixed = (roles?.get("onPrimaryFixed"))?.let { ComposeColor(it) } ?: base.onPrimaryFixed,
            onPrimaryFixedVariant = (roles?.get("onPrimaryFixedVariant"))?.let { ComposeColor(it) } ?: base.onPrimaryFixedVariant,
            secondary = (roles?.get("secondary"))?.let { ComposeColor(it) } ?: base.secondary,
            onSecondary = (roles?.get("onSecondary"))?.let { ComposeColor(it) } ?: base.onSecondary,
            secondaryContainer = (roles?.get("secondaryContainer"))?.let { ComposeColor(it) } ?: base.secondaryContainer,
            onSecondaryContainer = (roles?.get("onSecondaryContainer"))?.let { ComposeColor(it) } ?: base.onSecondaryContainer,
            secondaryFixed = (roles?.get("secondaryFixed"))?.let { ComposeColor(it) } ?: base.secondaryFixed,
            secondaryFixedDim = (roles?.get("secondaryFixedDim"))?.let { ComposeColor(it) } ?: base.secondaryFixedDim,
            onSecondaryFixed = (roles?.get("onSecondaryFixed"))?.let { ComposeColor(it) } ?: base.onSecondaryFixed,
            onSecondaryFixedVariant = (roles?.get("onSecondaryFixedVariant"))?.let { ComposeColor(it) } ?: base.onSecondaryFixedVariant,
            tertiary = (roles?.get("tertiary"))?.let { ComposeColor(it) } ?: base.tertiary,
            onTertiary = (roles?.get("onTertiary"))?.let { ComposeColor(it) } ?: base.onTertiary,
            tertiaryContainer = (roles?.get("tertiaryContainer"))?.let { ComposeColor(it) } ?: base.tertiaryContainer,
            onTertiaryContainer = (roles?.get("onTertiaryContainer"))?.let { ComposeColor(it) } ?: base.onTertiaryContainer,
            tertiaryFixed = (roles?.get("tertiaryFixed"))?.let { ComposeColor(it) } ?: base.tertiaryFixed,
            tertiaryFixedDim = (roles?.get("tertiaryFixedDim"))?.let { ComposeColor(it) } ?: base.tertiaryFixedDim,
            onTertiaryFixed = (roles?.get("onTertiaryFixed"))?.let { ComposeColor(it) } ?: base.onTertiaryFixed,
            onTertiaryFixedVariant = (roles?.get("onTertiaryFixedVariant"))?.let { ComposeColor(it) } ?: base.onTertiaryFixedVariant,
            error = (roles?.get("error"))?.let { ComposeColor(it) } ?: base.error,
            onError = (roles?.get("onError"))?.let { ComposeColor(it) } ?: base.onError,
            errorContainer = (roles?.get("errorContainer"))?.let { ComposeColor(it) } ?: base.errorContainer,
            onErrorContainer = (roles?.get("onErrorContainer"))?.let { ComposeColor(it) } ?: base.onErrorContainer,
            surface = (roles?.get("surface"))?.let { ComposeColor(it) } ?: base.surface,
            onSurface = (roles?.get("onSurface"))?.let { ComposeColor(it) } ?: base.onSurface,
            surfaceDim = (roles?.get("surfaceDim"))?.let { ComposeColor(it) } ?: base.surfaceDim,
            surfaceBright = (roles?.get("surfaceBright"))?.let { ComposeColor(it) } ?: base.surfaceBright,
            surfaceContainerLowest = (roles?.get("surfaceContainerLowest"))?.let { ComposeColor(it) } ?: base.surfaceContainerLowest,
            surfaceContainerLow = (roles?.get("surfaceContainerLow"))?.let { ComposeColor(it) } ?: base.surfaceContainerLow,
            surfaceContainer = (roles?.get("surfaceContainer"))?.let { ComposeColor(it) } ?: base.surfaceContainer,
            surfaceContainerHigh = (roles?.get("surfaceContainerHigh"))?.let { ComposeColor(it) } ?: base.surfaceContainerHigh,
            surfaceContainerHighest = (roles?.get("surfaceContainerHighest"))?.let { ComposeColor(it) } ?: base.surfaceContainerHighest,
            onSurfaceVariant = (roles?.get("onSurfaceVariant"))?.let { ComposeColor(it) } ?: base.onSurfaceVariant,
            outline = (roles?.get("outline"))?.let { ComposeColor(it) } ?: base.outline,
            outlineVariant = (roles?.get("outlineVariant"))?.let { ComposeColor(it) } ?: base.outlineVariant,
            scrim = (roles?.get("scrim"))?.let { ComposeColor(it) } ?: base.scrim,
            inverseSurface = (roles?.get("inverseSurface"))?.let { ComposeColor(it) } ?: base.inverseSurface,
            inverseOnSurface = (roles?.get("onInverseSurface"))?.let { ComposeColor(it) } ?: base.inverseOnSurface,
            inversePrimary = (roles?.get("inversePrimary"))?.let { ComposeColor(it) } ?: base.inversePrimary,
            surfaceTint = (roles?.get("surfaceTint"))?.let { ComposeColor(it) } ?: base.surfaceTint,
        )
    }

    companion object {
        /** Natively legacy fallback, not a Material automatic foreground policy. */
        internal fun onAccent(fill: Int, surface: Int): Int {
            require(Color.alpha(surface) == 255) { "Legacy accent contrast needs an opaque resolved surface" }
            val effective = ColorUtils.compositeColors(fill, surface)
            return if (ColorUtils.calculateContrast(Color.WHITE, effective) >= ColorUtils.calculateContrast(Color.BLACK, effective)) Color.WHITE else Color.BLACK
        }
        private fun navigationBarContext(
            bar: com.google.android.material.bottomnavigation.BottomNavigationView,
            theme: NativelyThemePalette?,
        ): android.content.Context {
            // Resolve Material defaults against the current appearance even when the
            // retained Activity still has its original DayNight theme.
            val configuration = android.content.res.Configuration(bar.context.resources.configuration)
            if (theme != null) {
                configuration.uiMode = (configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or
                    if (theme.brightness == 0) android.content.res.Configuration.UI_MODE_NIGHT_YES else android.content.res.Configuration.UI_MODE_NIGHT_NO
            }
            return android.view.ContextThemeWrapper(bar.context.createConfigurationContext(configuration),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        }

        fun applyNavigationBadgeColors(
            bar: com.google.android.material.bottomnavigation.BottomNavigationView,
            theme: NativelyThemePalette?,
            appearance: NavigationBadgeAppearance?,
            context: android.content.Context = navigationBarContext(bar, theme),
        ) {
            val defaults by lazy { com.google.android.material.badge.BadgeDrawable.create(context) }
            for (index in 0 until bar.menu.size()) {
                val badge = bar.getBadge(bar.menu.getItem(index).itemId) ?: continue
                badge.backgroundColor = appearance?.backgroundColor
                    ?: theme?.roles?.get("error")
                    ?: defaults.backgroundColor
                badge.badgeTextColor = appearance?.foregroundColor
                    ?: theme?.roles?.get("onError")
                    ?: defaults.badgeTextColor
            }
        }

        fun applyNavigationBar(
            bar: com.google.android.material.bottomnavigation.BottomNavigationView,
            theme: NativelyThemePalette?,
            appearance: NavigationBarAppearance,
        ) {
            val context = navigationBarContext(bar, theme)
            val defaults = com.google.android.material.bottomnavigation.BottomNavigationView(context)
            applyNavigationBadgeColors(bar, theme, appearance.badgeAppearance, context)

            val background = bar.background as? com.google.android.material.shape.MaterialShapeDrawable
            val nativeBackground = defaults.background as? com.google.android.material.shape.MaterialShapeDrawable
            if (background != null && nativeBackground != null) {
                // Material's default surface lives in fillColor, not necessarily
                // backgroundTintList. Refresh its native elevation overlay too.
                background.fillColor = nativeBackground.fillColor
                background.initializeElevationOverlay(context)
            }
            val enabled = android.R.attr.state_enabled
            val checked = android.R.attr.state_checked
            val selectedState = android.R.attr.state_selected
            val tintStates = arrayOf(intArrayOf(-enabled), intArrayOf(checked), intArrayOf())
            val tintSamples = arrayOf(intArrayOf(), intArrayOf(enabled, checked), intArrayOf(enabled))
            fun mergeColors(
                requested: List<Int?>?,
                base: ColorStateList?,
                specs: Array<IntArray>,
                samples: Array<IntArray>,
            ): ColorStateList? {
                if (requested == null) return base
                val colors = IntArray(specs.size) { index ->
                    requested[index] ?: base?.getColorForState(samples[index], base.defaultColor) ?: Color.TRANSPARENT
                }
                return ColorStateList(specs, colors)
            }
            val interactions = listOf(android.R.attr.state_pressed, android.R.attr.state_focused, android.R.attr.state_hovered)
            val rippleStates = listOf(true, false).flatMap { selected ->
                val selection = if (selected) intArrayOf(selectedState) else intArrayOf()
                interactions.map { selection + it } + listOf(selection)
            }.toTypedArray()
            val rippleSamples = Array(rippleStates.size) { index -> rippleStates[index] + enabled }
            bar.itemRippleColor = mergeColors(appearance.ripple, defaults.itemRippleColor, rippleStates, rippleSamples)

            val corners = appearance.indicatorCorners
            val indicatorShape = when {
                corners == null -> defaults.itemActiveIndicatorShapeAppearance
                corners.isEmpty() -> com.google.android.material.shape.ShapeAppearanceModel.builder()
                    .setAllCornerSizes(com.google.android.material.shape.RelativeCornerSize(0.5f)).build()
                else -> com.google.android.material.shape.ShapeAppearanceModel.builder()
                    .setTopLeftCornerSize(corners[0]).setTopRightCornerSize(corners[1])
                    .setBottomRightCornerSize(corners[2]).setBottomLeftCornerSize(corners[3]).build()
            }
            val currentShape = bar.itemActiveIndicatorShapeAppearance
            val sameCorners = currentShape != null && indicatorShape != null &&
                currentShape.topLeftCornerSize == indicatorShape.topLeftCornerSize &&
                currentShape.topRightCornerSize == indicatorShape.topRightCornerSize &&
                currentShape.bottomRightCornerSize == indicatorShape.bottomRightCornerSize &&
                currentShape.bottomLeftCornerSize == indicatorShape.bottomLeftCornerSize
            if (!sameCorners && currentShape !== indicatorShape) {
                bar.itemActiveIndicatorShapeAppearance = indicatorShape
            }
            val indicatorWidth = appearance.indicatorWidth ?: defaults.itemActiveIndicatorWidth
            val indicatorHeight = appearance.indicatorHeight ?: defaults.itemActiveIndicatorHeight
            val indicatorMargin = appearance.indicatorHorizontalMargin ?: defaults.itemActiveIndicatorMarginHorizontal
            if (bar.itemActiveIndicatorWidth != indicatorWidth) bar.itemActiveIndicatorWidth = indicatorWidth
            if (bar.itemActiveIndicatorHeight != indicatorHeight) bar.itemActiveIndicatorHeight = indicatorHeight
            if (bar.itemActiveIndicatorMarginHorizontal != indicatorMargin) {
                bar.itemActiveIndicatorMarginHorizontal = indicatorMargin
            }

            val expandedWidth = appearance.expandedIndicatorWidth ?: defaults.itemActiveIndicatorExpandedWidth
            val expandedHeight = appearance.expandedIndicatorHeight ?: defaults.itemActiveIndicatorExpandedHeight
            val expandedMargin = appearance.expandedIndicatorHorizontalMargin
                ?: defaults.itemActiveIndicatorExpandedMarginHorizontal
            if (bar.itemActiveIndicatorExpandedWidth != expandedWidth) {
                bar.itemActiveIndicatorExpandedWidth = expandedWidth
            }
            if (bar.itemActiveIndicatorExpandedHeight != expandedHeight) {
                bar.itemActiveIndicatorExpandedHeight = expandedHeight
            }
            if (bar.itemActiveIndicatorExpandedMarginHorizontal != expandedMargin) {
                bar.itemActiveIndicatorExpandedMarginHorizontal = expandedMargin
            }

            val indicatorEnabled = appearance.activeIndicatorEnabled ?: defaults.isItemActiveIndicatorEnabled
            if (bar.isItemActiveIndicatorEnabled != indicatorEnabled) {
                bar.isItemActiveIndicatorEnabled = indicatorEnabled
            }
            val labelScaling = appearance.labelFontScalingEnabled ?: defaults.scaleLabelTextWithFont
            if (bar.scaleLabelTextWithFont != labelScaling) bar.setLabelFontScalingEnabled(labelScaling)
            val indicatorLabelPadding = appearance.activeIndicatorLabelPadding ?: defaults.activeIndicatorLabelPadding
            val updatesIndicatorLabelPadding = bar.activeIndicatorLabelPadding != indicatorLabelPadding
            if (updatesIndicatorLabelPadding) bar.activeIndicatorLabelPadding = indicatorLabelPadding

            val iconLabelSpacing = appearance.iconLabelHorizontalSpacing ?: defaults.iconLabelHorizontalSpacing
            if (bar.iconLabelHorizontalSpacing != iconLabelSpacing) {
                bar.iconLabelHorizontalSpacing = iconLabelSpacing
            }
            val iconSize = appearance.iconSize ?: defaults.itemIconSize
            // MDC's vertical spacing setter also writes the expanded label margin.
            // Reapplying the resolved icon size recomputes that margin from horizontal spacing.
            if (bar.itemIconSize != iconSize || updatesIndicatorLabelPadding) bar.itemIconSize = iconSize

            val paddingTop = appearance.itemPaddingTop ?: defaults.itemPaddingTop
            val paddingBottom = appearance.itemPaddingBottom ?: defaults.itemPaddingBottom
            if (bar.itemPaddingTop != paddingTop) bar.itemPaddingTop = paddingTop
            if (bar.itemPaddingBottom != paddingBottom) bar.itemPaddingBottom = paddingBottom
            val maxLines = appearance.labelMaxLines ?: defaults.getLabelMaxLines(0)
            if (bar.getLabelMaxLines(0) != maxLines) bar.setLabelMaxLines(maxLines)

            val active = appearance.activeLabel ?: defaults.itemTextAppearanceActive
            val inactive = appearance.inactiveLabel ?: defaults.itemTextAppearanceInactive
            val horizontalActive = appearance.activeLabel ?: defaults.horizontalItemTextAppearanceActive
            val horizontalInactive = appearance.inactiveLabel ?: defaults.horizontalItemTextAppearanceInactive
            if (bar.itemTextAppearanceActive != active) bar.itemTextAppearanceActive = active
            if (bar.itemTextAppearanceInactive != inactive) bar.itemTextAppearanceInactive = inactive
            if (bar.horizontalItemTextAppearanceActive != horizontalActive) {
                bar.horizontalItemTextAppearanceActive = horizontalActive
            }
            if (bar.horizontalItemTextAppearanceInactive != horizontalInactive) {
                bar.horizontalItemTextAppearanceInactive = horizontalInactive
            }
            if (android.os.Build.VERSION.SDK_INT >= 28) {
                bar.outlineAmbientShadowColor = appearance.shadowColor ?: defaults.outlineAmbientShadowColor
                bar.outlineSpotShadowColor = appearance.shadowColor ?: defaults.outlineSpotShadowColor
            }

            if (theme == null) {
                bar.itemIconTintList = mergeColors(appearance.iconTint, defaults.itemIconTintList, tintStates, tintSamples)
                bar.itemTextColor = mergeColors(appearance.labelTint, defaults.itemTextColor, tintStates, tintSamples)
                bar.itemActiveIndicatorColor = defaults.itemActiveIndicatorColor
                bar.backgroundTintList = defaults.backgroundTintList
                return
            }
            fun role(name: String, attr: Int): Int = theme.roles?.get(name) ?: MaterialColors.getColor(defaults, attr)
            val legacy = if (theme.roles == null && theme.accent != null) MaterialColors.getColorRoles(theme.accent, theme.brightness == 1) else null
            val surface = role("surfaceContainer", com.google.android.material.R.attr.colorSurfaceContainer)
            val onSurface = role("onSurface", com.google.android.material.R.attr.colorOnSurface)
            val ordinary = role("onSurfaceVariant", com.google.android.material.R.attr.colorOnSurfaceVariant)
            val indicator = legacy?.accentContainer ?: role("secondaryContainer", com.google.android.material.R.attr.colorSecondaryContainer)
            val selected = legacy?.onAccentContainer ?: role("onSecondaryContainer", com.google.android.material.R.attr.colorOnSecondaryContainer)
            val disabled = defaults.itemIconTintList?.getColorForState(tintStates[0], onSurface) ?: onSurface
            val disabledColor = ColorUtils.setAlphaComponent(onSurface, Color.alpha(disabled))
            bar.itemIconTintList = mergeColors(appearance.iconTint,
                ColorStateList(tintStates, intArrayOf(disabledColor, selected, ordinary)), tintStates, tintSamples)
            bar.itemTextColor = mergeColors(appearance.labelTint,
                ColorStateList(tintStates, intArrayOf(disabledColor, onSurface, ordinary)), tintStates, tintSamples)
            bar.itemActiveIndicatorColor = ColorStateList.valueOf(indicator)
            bar.backgroundTintList = ColorStateList.valueOf(surface)
        }

        private val roleNames = setOf(
            "primary", "onPrimary", "primaryContainer", "onPrimaryContainer",
            "primaryFixed", "primaryFixedDim", "onPrimaryFixed", "onPrimaryFixedVariant",
            "secondary", "onSecondary", "secondaryContainer", "onSecondaryContainer",
            "secondaryFixed", "secondaryFixedDim", "onSecondaryFixed", "onSecondaryFixedVariant",
            "tertiary", "onTertiary", "tertiaryContainer", "onTertiaryContainer",
            "tertiaryFixed", "tertiaryFixedDim", "onTertiaryFixed", "onTertiaryFixedVariant",
            "error", "onError", "errorContainer", "onErrorContainer",
            "surface", "onSurface", "surfaceDim", "surfaceBright",
            "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer", "surfaceContainerHigh",
            "surfaceContainerHighest", "onSurfaceVariant", "outline", "outlineVariant",
            "shadow", "scrim", "inverseSurface", "onInverseSurface",
            "inversePrimary", "surfaceTint",
        )

        fun decode(encoded: String, context: android.content.Context? = NativelyAndroidHost.shared.context): NativelyThemePalette? = try {
            fun integer(value: Any): Long {
                require(value is Number)
                val number = value.toDouble()
                require(number.isFinite() && number >= 0 && number <= 4294967295.0 && number % 1.0 == 0.0)
                return number.toLong()
            }
            val values = JSONArray(encoded)
            require(values.length() in 4..5)
            val version = integer(values.get(0)).also { require(it in 1..2) }
            fun color(value: Any) = if (version == 1L) integer(value).toInt() else NativelyColor.decodeRecord(value).toArgb(context)
            val brightness = integer(values.get(1)).also { require(it <= 1) }.toInt()
            val accent = if (values.isNull(2)) null else color(values.get(2))
            val roles = if (values.isNull(3)) null else {
                val raw = values.getJSONObject(3)
                require(raw.keys().asSequence().toSet() == roleNames)
                roleNames.associateWith { color(raw.get(it)) }
            }
            NativelyThemePalette(brightness, accent, roles, if (values.length() == 5) color(values.get(4)) else null)
        } catch (_: IllegalArgumentException) {
            null
        } catch (_: IllegalStateException) {
            null
        } catch (_: org.json.JSONException) {
            null
        }
    }
}

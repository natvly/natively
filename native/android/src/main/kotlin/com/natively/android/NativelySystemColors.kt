package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.view.ContextThemeWrapper
import com.google.android.material.R
import com.google.android.material.color.DynamicColors
import com.google.android.material.color.MaterialColors
import org.json.JSONObject

/** Reads the system palette through MDC without changing the Activity theme. */
internal object NativelySystemColors {
    private val attributes = mapOf(
        "primary" to androidx.appcompat.R.attr.colorPrimary,
        "onPrimary" to R.attr.colorOnPrimary,
        "primaryContainer" to R.attr.colorPrimaryContainer,
        "onPrimaryContainer" to R.attr.colorOnPrimaryContainer,
        "primaryFixed" to R.attr.colorPrimaryFixed,
        "primaryFixedDim" to R.attr.colorPrimaryFixedDim,
        "onPrimaryFixed" to R.attr.colorOnPrimaryFixed,
        "onPrimaryFixedVariant" to R.attr.colorOnPrimaryFixedVariant,
        "secondary" to R.attr.colorSecondary,
        "onSecondary" to R.attr.colorOnSecondary,
        "secondaryContainer" to R.attr.colorSecondaryContainer,
        "onSecondaryContainer" to R.attr.colorOnSecondaryContainer,
        "secondaryFixed" to R.attr.colorSecondaryFixed,
        "secondaryFixedDim" to R.attr.colorSecondaryFixedDim,
        "onSecondaryFixed" to R.attr.colorOnSecondaryFixed,
        "onSecondaryFixedVariant" to R.attr.colorOnSecondaryFixedVariant,
        "tertiary" to R.attr.colorTertiary,
        "onTertiary" to R.attr.colorOnTertiary,
        "tertiaryContainer" to R.attr.colorTertiaryContainer,
        "onTertiaryContainer" to R.attr.colorOnTertiaryContainer,
        "tertiaryFixed" to R.attr.colorTertiaryFixed,
        "tertiaryFixedDim" to R.attr.colorTertiaryFixedDim,
        "onTertiaryFixed" to R.attr.colorOnTertiaryFixed,
        "onTertiaryFixedVariant" to R.attr.colorOnTertiaryFixedVariant,
        "error" to androidx.appcompat.R.attr.colorError,
        "onError" to R.attr.colorOnError,
        "errorContainer" to R.attr.colorErrorContainer,
        "onErrorContainer" to R.attr.colorOnErrorContainer,
        "surface" to R.attr.colorSurface,
        "onSurface" to R.attr.colorOnSurface,
        "surfaceDim" to R.attr.colorSurfaceDim,
        "surfaceBright" to R.attr.colorSurfaceBright,
        "surfaceContainerLowest" to R.attr.colorSurfaceContainerLowest,
        "surfaceContainerLow" to R.attr.colorSurfaceContainerLow,
        "surfaceContainer" to R.attr.colorSurfaceContainer,
        "surfaceContainerHigh" to R.attr.colorSurfaceContainerHigh,
        "surfaceContainerHighest" to R.attr.colorSurfaceContainerHighest,
        "onSurfaceVariant" to R.attr.colorOnSurfaceVariant,
        "outline" to R.attr.colorOutline,
        "outlineVariant" to R.attr.colorOutlineVariant,
        "inverseSurface" to R.attr.colorSurfaceInverse,
        "onInverseSurface" to R.attr.colorOnSurfaceInverse,
        "inversePrimary" to R.attr.colorPrimaryInverse,
    )

    fun read(context: Context?): String? {
        if (context == null || !DynamicColors.isDynamicColorAvailable()) return null

        return JSONObject()
            .put("version", 1)
            .put("light", palette(context, dark = false))
            .put("dark", palette(context, dark = true))
            .toString()
    }

    private fun palette(context: Context, dark: Boolean): JSONObject {
        val configuration = Configuration(context.resources.configuration)
        val night = if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        configuration.uiMode = (configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or night

        val baseStyle = if (dark) R.style.Theme_Material3Expressive_Dark_NoActionBar
            else R.style.Theme_Material3Expressive_Light_NoActionBar
        val base = ContextThemeWrapper(context.createConfigurationContext(configuration), baseStyle)
        val themed = DynamicColors.wrapContextIfAvailable(base)
        val roles = JSONObject()
        attributes.forEach { (name, attr) ->
            val color = MaterialColors.getColor(themed, attr, "Android system color $name")
            roles.put(name, color.toLong() and 0xffffffffL)
        }

        roles.put("shadow", Color.BLACK.toLong() and 0xffffffffL)
        roles.put("scrim", Color.BLACK.toLong() and 0xffffffffL)
        roles.put("surfaceTint", roles.getLong("primary"))
        return roles
    }
}

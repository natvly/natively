package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.view.ContextThemeWrapper
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [24, 34])
class AndroidNativeColorTest {
    private fun context(dark: Boolean): Context {
        val app = RuntimeEnvironment.getApplication() as Context
        val config = Configuration(app.resources.configuration)
        config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        return ContextThemeWrapper(app.createConfigurationContext(config),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
    }

    @Test fun nativeThemeAndLocalOverlayMatchDirectAndroidAttributes() {
        val declaration = NativelyColor.decode("[1,8,\"primary\",4279246896]")
        for (dark in listOf(false, true)) {
            val context = context(dark)
            val expected = context.obtainStyledAttributes(intArrayOf(androidx.appcompat.R.attr.colorPrimary))
            try { assertEquals(expected.getColor(0, 0), declaration.toArgb(context)) }
            finally { expected.recycle() }
            val overlay = ContextThemeWrapper(context,
                com.google.android.material.R.style.ThemeOverlay_Material3_Dark)
            val attributes = overlay.obtainStyledAttributes(intArrayOf(androidx.appcompat.R.attr.colorPrimary))
            try { assertEquals(attributes.getColor(0, 0), declaration.toArgb(overlay)) }
            finally { attributes.recycle() }
        }
    }

    @Test fun nativeStateSelectionAndTransformUseTheSameNativeStates() {
        val context = context(false)
        val values = context.obtainStyledAttributes(intArrayOf(android.R.attr.textColorPrimary))
        val native = requireNotNull(values.getColorStateList(0)); values.recycle()
        val source = NativelyColor.decode("[1,8,\"textPrimary\",4279246896]")
        val requested = source.stateList(context)
        assertEquals(native.defaultColor, requested.defaultColor)
        assertEquals(native.defaultColor, source.resolved(context).toArgb())
        for (states in listOf(intArrayOf(), intArrayOf(-android.R.attr.state_enabled), intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed))) {
            assertEquals(native.getColorForState(states, native.defaultColor), requested.getColorForState(states, 0))
            assertEquals(native.withAlpha(90).getColorForState(states, 0), requested.withAlpha(90).getColorForState(states, 0))
        }
        val alpha = NativelyColor.decode("[1,2,[1,8,\"textPrimary\",4279246896],0.5,null,null,null,null]")
        val disabled = intArrayOf(-android.R.attr.state_enabled)
        val expected = (native.getColorForState(disabled, native.defaultColor) and 0x00ffffff) or 0x80000000.toInt()
        assertEquals(expected, alpha.stateList(context).getColorForState(disabled, 0))
    }

    @Test fun systemResourcesUsePublicNativeValuesOrAuthoredFallback() {
        for (dark in listOf(false, true)) {
            val context = context(dark)
            val suffix = if (dark) "dark" else "light"
            for ((role, resource) in listOf("surface" to "system_surface_$suffix", "onSurface" to "system_on_surface_$suffix", "primary" to "system_primary_$suffix")) {
                val color = NativelyColor.decode("[1,6,\"$role\",\"system\",4279246896]")
                val id = context.resources.getIdentifier(resource, "color", "android")
                val expected = if (android.os.Build.VERSION.SDK_INT >= 34 && id != 0)
                    context.resources.getColor(id, context.theme) else 0xff102030.toInt()
                assertEquals(expected, color.toArgb(context))
            }
        }
    }

    @Test fun paletteAndForcedAppearanceUseExactResourceVariants() {
        val context = context(true)
        val palette = NativelyColor.decode("[1,7,\"accent1\",\"shade500\",4279246896]")
        val id = context.resources.getIdentifier("system_accent1_500", "color", "android")
        val expected = if (android.os.Build.VERSION.SDK_INT >= 31 && id != 0)
            context.resources.getColor(id, context.theme) else 0xff102030.toInt()
        assertEquals(expected, palette.toArgb(context))
        val forced = NativelyColor.decode("[1,6,\"surface\",\"light\",4279246896]")
        assertEquals(forced.toArgb(context(false)), forced.toArgb(context(true)))
    }

    @Test fun originalDeclarationRemainsAdaptiveAndSnapshotsStayFixed() {
        val source = NativelyColor.decode("[1,8,\"surface\",4279246896]")
        val light = source.resolved(context(false))
        val dark = source.resolved(context(true))
        assertNotEquals(light.toArgb(), dark.toArgb())
        assertEquals(light, source.resolved(context(false)))
        assertNotNull(source.expression)
        assertNull(light.expression)
    }

    @Test fun missingAttributeUsesAuthoredFallbackAndInvalidCatalogRejects() {
        val app = RuntimeEnvironment.getApplication() as Context
        assertEquals(0xff102030.toInt(), NativelyColor.decode("[1,8,\"containerChecked\",4279246896]").toArgb(app))
        for (json in listOf("[1,6,\"unknown\",\"system\",0]", "[1,7,\"accent1\",\"shade150\",0]", "[1,8,\"unknown\",0]")) {
            try { NativelyColor.decode(json); fail("Accepted $json") } catch (_: IllegalArgumentException) { }
        }
    }
}

package com.natively.android

import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.button.MaterialButton
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class IconMetricsOwnershipProbe {
    private val attributes = listOf(
        Triple(1, 1, androidx.appcompat.R.attr.borderlessButtonStyle),
        Triple(2, 1, com.google.android.material.R.attr.materialIconButtonStyle),
        Triple(2, 2, com.google.android.material.R.attr.materialIconButtonFilledStyle),
        Triple(2, 3, com.google.android.material.R.attr.materialIconButtonFilledTonalStyle),
        Triple(2, 4, com.google.android.material.R.attr.materialIconButtonOutlinedStyle))

    private fun reference(attribute: Int, dark: Boolean, scale: Float): MaterialButton {
        val app = RuntimeEnvironment.getApplication()
        val config = Configuration(app.resources.configuration).apply {
            fontScale = scale
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        }
        return MaterialButton(ContextThemeWrapper(app.createConfigurationContext(config),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar), null, attribute)
    }

    private fun image() = object : ColorDrawable(Color.BLACK) {
        override fun getIntrinsicWidth() = 24
        override fun getIntrinsicHeight() = 24
    }

    @Test fun currentFactoryDisplacesIndependentNativeMetrics() {
        var mismatches = 0
        for ((family, profile, attribute) in attributes) for (dark in listOf(false, true))
            for (scale in listOf(1f, 1.5f, 2f)) {
                val native = reference(attribute, dark, scale).apply {
                    text = if (family == 1) "Save" else ""
                    icon = image()
                    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
                    isAllCaps = false
                    setSingleLine(true)
                }
                // Reproduce the CURRENT Dart output, not expected native dimensions.
                val forcedGap = if (family == 2) 0.0 else 8.0 - 4.0 * (scale - 1.0).coerceIn(0.0, 1.0)
                val request = NativelyMeasurementHost.ButtonConfiguration(native.text.toString(),
                    family = family, profile = profile, brightness = if (dark) 0 else 1,
                    typographyVersion = 1, fontSize = 0.0, fontWeight = 0, fontStyle = 255,
                    textScale = scale.toDouble(), iconTag = 2, iconSize = 24.0, iconGap = forcedGap)
                val actual = NativelyMeasurementHost.makeConfiguredButton(native.context, request).apply { icon = image() }
                val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                native.measure(unspecified, unspecified); actual.measure(unspecified, unspecified)
                val mismatch = native.iconSize != actual.iconSize || native.iconPadding != actual.iconPadding
                if (mismatch) mismatches++
                println("ICON_METRICS family=$family profile=$profile dark=$dark scale=$scale native=${native.iconSize}/${native.iconPadding} forced=${actual.iconSize}/${actual.iconPadding} fit=${native.measuredWidth}x${native.measuredHeight}/${actual.measuredWidth}x${actual.measuredHeight} mismatch=$mismatch")
            }
        assertTrue("The current default-forcing path must reproduce the reported mismatch", mismatches > 0)
        println("ICON_METRICS mismatchingConfigurations=$mismatches/30")
    }

    @Test fun publicNativeSettersCanRestoreCurrentComponentMetricsWithoutReplacement() {
        for ((_, _, attribute) in attributes) {
            val control = reference(attribute, false, 1f).apply { icon = image() }
            val background = control.background
            var calls = 0
            control.setOnClickListener { calls++ }
            for (dark in listOf(false, true, false)) {
                val current = reference(attribute, dark, 1f)
                control.iconSize = 37; control.iconPadding = 11
                control.iconSize = current.iconSize; control.iconPadding = current.iconPadding
                assertEquals(current.iconSize, control.iconSize)
                assertEquals(current.iconPadding, control.iconPadding)
                assertSame(background, control.background)
                control.isPressed = true; control.isPressed = false
                control.isEnabled = false; control.isEnabled = true
                control.performClick()
            }
            assertEquals(3, calls)
        }
        println("ICON_METRICS publicMetricRestoration=15 cycles callbacks=15 identityRetained=true")
    }
}

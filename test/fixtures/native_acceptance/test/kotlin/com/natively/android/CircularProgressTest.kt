package com.natively.android

import android.content.res.Configuration
import android.view.ContextThemeWrapper
import android.view.View
import android.view.accessibility.AccessibilityNodeInfo
import com.google.android.material.progressindicator.CircularProgressIndicator
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class CircularProgressTest {
    private val context get() = RuntimeEnvironment.getApplication()

    private fun properties(dark: Boolean = false, value: Double? = null) = mutableMapOf<String, NativelyValue>(
        "progressMappingVersion" to NativelyValue.IntValue(1),
        "progressMetricContextSerial" to NativelyValue.IntValue(NativelyMeasurementHost.currentButtonContext(context).serial),
        "progressBrightness" to NativelyValue.IntValue(if (dark) 0 else 1),
        "progressDirection" to NativelyValue.IntValue(1)
    ).apply { if (value != null) put("progressValue", NativelyValue.DoubleValue(value)) }

    // Independent construction: no production factory or size helper in expectations.
    private fun reference(dark: Boolean): CircularProgressIndicator {
        val config = Configuration(context.resources.configuration).apply {
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        }
        return CircularProgressIndicator(ContextThemeWrapper(context.createConfigurationContext(config),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar))
    }

    @Test fun nativeProfilesRetainedUpdatesAndExplicitStyling() {
        val actual = NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
        val identity = System.identityHashCode(actual)
        for (dark in listOf(false, true, false)) for (variant in listOf("flat", "wavy", "flat", "wavy")) {
            val next = properties(dark).apply {
                put("progressMappingVersion", NativelyValue.IntValue(2))
                put("progressAndroidVariant", NativelyValue.StringValue(variant))
                put("progressColor", NativelyValue.ColorValue(0xffcc2200))
                put("progressStrokeWidth", NativelyValue.DoubleValue(3.0))
                put("progressTrackGap", NativelyValue.DoubleValue(2.0))
                put("semanticsLabel", NativelyValue.StringValue("Uploading"))
            }
            NativelyCircularProgress.validate(context, next)
            for (value in listOf(null, .25, .75, 1.0, 0.0, null)) {
                val mode = next.toMutableMap()
                if (value != null) mode["progressValue"] = NativelyValue.DoubleValue(value)
                actual.configure(mode)
                assertEquals(value == null, actual.isIndeterminate)
                if (value != null) assertEquals((value * 10000).toInt(), actual.progress)
                assertEquals(variant == "wavy", actual.waveAmplitude > 0)
                assertEquals("Uploading", actual.contentDescription)
                assertEquals(0xffcc2200.toInt(), actual.indicatorColor.single())
                assertEquals(identity, System.identityHashCode(actual))
                assertFalse(actual.indeterminateDrawable!!.isRunning)
            }
            actual.configure(properties(dark))
            val expected = reference(dark)
            assertEquals(expected.indicatorSize, actual.indicatorSize)
            assertEquals(expected.indicatorInset, actual.indicatorInset)
            assertEquals(expected.waveAmplitude, actual.waveAmplitude)
            assertEquals(expected.wavelengthDeterminate, actual.wavelengthDeterminate)
            assertEquals(expected.wavelengthIndeterminate, actual.wavelengthIndeterminate)
            assertArrayEquals(expected.indicatorColor, actual.indicatorColor)
        }
        val valid = properties().apply {
            put("progressMappingVersion", NativelyValue.IntValue(2))
            put("progressAndroidVariant", NativelyValue.StringValue("wavy"))
        }
        for (bad in listOf(
            valid + ("progressMappingVersion" to NativelyValue.IntValue(1)),
            valid + ("progressAndroidVariant" to NativelyValue.StringValue("unknown")),
            valid + ("progressIOSStyle" to NativelyValue.StringValue("large")))) {
            assertThrows(IllegalArgumentException::class.java) { NativelyCircularProgress.validate(context, bad) }
        }
    }
    @Test fun nativeDefaultsClearAndTrackCurrentThemeOnRetainedControl() {
        val actual = NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
        for (dark in listOf(false, true, false)) {
            val styled = properties(dark).apply {
                put("progressColor", NativelyValue.ColorValue(0xffcc2200))
                put("progressTrackColor", NativelyValue.ColorValue(0xff00cc22))
                put("progressStrokeWidth", NativelyValue.DoubleValue(3.0))
                put("progressTrackGap", NativelyValue.DoubleValue(2.0))
            }
            actual.configure(styled)
            assertEquals(0xffcc2200.toInt(), actual.indicatorColor.single())
            actual.configure(properties(dark))
            val expected = reference(dark)
            assertArrayEquals(expected.indicatorColor, actual.indicatorColor)
            assertEquals(expected.trackColor, actual.trackColor)
            assertEquals(expected.trackThickness, actual.trackThickness)
            assertEquals(expected.indicatorTrackGapSize, actual.indicatorTrackGapSize)
            assertNull(actual.parent)
            assertFalse(actual.indeterminateDrawable!!.isRunning)
        }
    }

    @Test fun fittingAgreesWithPlainMdcForTightLooseSmallAndZeroOffers() {
        val actual = NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
        actual.configure(properties())
        for (mode in listOf(View.MeasureSpec.EXACTLY, View.MeasureSpec.AT_MOST, View.MeasureSpec.UNSPECIFIED)) {
            for (size in listOf(0, 1, 12, 48, 200)) {
                for (rtl in listOf(false, true)) {
                    val expected = reference(false).apply { isIndeterminate = true }
                    val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                    actual.layoutDirection = direction; expected.layoutDirection = direction
                    val spec = View.MeasureSpec.makeMeasureSpec(size, mode)
                    actual.measure(spec, spec); expected.measure(spec, spec)
                    assertEquals("mode=$mode size=$size rtl=$rtl width", expected.measuredWidth, actual.measuredWidth)
                    assertEquals(expected.measuredHeight, actual.measuredHeight)
                }
            }
        }
    }

    @Test fun rapidModesRetainIdentityAndExposeUnquantizedAccessibility() {
        val actual = NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
        repeat(10) {
            actual.configure(properties(value = .123456))
            assertFalse(actual.isIndeterminate)
            assertEquals(1235, actual.progress)
            val info = AccessibilityNodeInfo.obtain()
            actual.onInitializeAccessibilityNodeInfo(info)
            assertEquals(.123456f, info.rangeInfo.current, .000001f)
            actual.configure(properties())
            assertTrue(actual.isIndeterminate)
            assertFalse(actual.indeterminateDrawable!!.isRunning)
        }
    }

    @Test fun valueColorAndSemanticStringsAreNotMetricInputs() {
        val actual = NativelyCircularProgress(NativelyCircularProgress.themed(context, 1))
        for (value in listOf(0.0, .123456, 1.0)) {
            for (color in listOf(0xffbb2200, 0xff0088dd)) {
                actual.configure(properties(value = value).apply {
                    put("progressColor", NativelyValue.ColorValue(color))
                    put("progressTrackColor", NativelyValue.ColorValue(0xffdddddd))
                    put("semanticsLabel", NativelyValue.StringValue("Uploading documents"))
                    put("semanticsValue", NativelyValue.StringValue("Three files"))
                })
                val expected = reference(false).apply { isIndeterminate = false }
                val spec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                actual.measure(spec, spec); expected.measure(spec, spec)
                assertEquals(expected.measuredWidth, actual.measuredWidth)
                assertEquals(expected.measuredHeight, actual.measuredHeight)
            }
        }
    }

    @Test fun passiveToolbarAllocationAgainstIndependentMdcControls() {
        for (scale in listOf(1f, 2f)) for (rtl in listOf(false, true)) {
            val configuration = Configuration(context.resources.configuration).apply { fontScale = scale }
            val themed = ContextThemeWrapper(context.createConfigurationContext(configuration),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val reference = CircularProgressIndicator(themed)
            val actual = NativelyCircularProgress(themed).apply { configure(properties()) }
            val intrinsic = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
            reference.measure(intrinsic, intrinsic)
            val slot = NativelySubtreeSlot(themed).apply {
                preferredWidth = reference.measuredWidth
                preferredHeight = reference.measuredHeight
                attach(actual)
            }
            fun toolbar(content: View) = com.google.android.material.appbar.MaterialToolbar(themed).apply {
                layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                minimumHeight = resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)
                title = "Documents"
                menu.add("Uploading").apply {
                    isEnabled = false
                    setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                    actionView = content
                }
            }
            val nativeBar = toolbar(reference)
            val hostedBar = toolbar(slot)
            for (width in listOf(0, 1, 100, 260, 440)) {
                val widthSpec = View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY)
                for (bar in listOf(nativeBar, hostedBar)) {
                    bar.measure(widthSpec, intrinsic)
                    bar.layout(0, 0, bar.measuredWidth, bar.measuredHeight)
                }
                assertEquals(nativeBar.measuredHeight, hostedBar.measuredHeight)
                assertEquals(reference.width, actual.width)
                assertEquals(reference.height, actual.height)
                assertNull(slot.button)
                assertFalse(actual.isClickable)
                assertFalse(actual.isAttachedToWindow)
                assertFalse(actual.indeterminateDrawable!!.isRunning)
            }
        }
    }
}

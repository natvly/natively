package com.natively.android

import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.view.ContextThemeWrapper
import android.view.View
import java.nio.ByteBuffer
import java.nio.ByteOrder
import com.google.android.material.button.MaterialButton
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativeButtonIconMetricsTest {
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

    @Test fun nativeDefaultsAndFittingMatchIndependentComponents() {
        var matches = 0
        for ((family, profile, attribute) in attributes) for (dark in listOf(false, true))
            for (scale in listOf(1f, 1.5f, 2f)) {
                val native = reference(attribute, dark, 1f).apply {
                    setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, textSize * scale)
                    text = if (family == 1) "Save" else ""
                    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
                    icon = image()
                    isAllCaps = false
                    setSingleLine(true)
                    gravity = android.view.Gravity.CENTER
                    textAlignment = View.TEXT_ALIGNMENT_GRAVITY
                    layoutDirection = View.LAYOUT_DIRECTION_LTR
                    textDirection = View.TEXT_DIRECTION_LTR
                }
                val request = NativelyMeasurementHost.ButtonConfiguration(native.text.toString(),
                    family = family, profile = profile, brightness = if (dark) 0 else 1,
                    typographyVersion = 1, fontSize = 0.0, fontWeight = 0, fontStyle = 255,
                    textScale = scale.toDouble(), iconTag = 2, iconSize = -1.0, iconGap = -1.0, iconMetricsVersion = 1)
                val actual = NativelyMeasurementHost.makeConfiguredButton(native.context, request).apply { icon = image() }
                val unspecified = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
                native.measure(unspecified, unspecified); actual.measure(unspecified, unspecified)
                assertEquals(native.iconSize, actual.iconSize)
                assertEquals(native.iconPadding, actual.iconPadding)
                assertEquals("family=$family profile=$profile dark=$dark scale=$scale", native.measuredWidth, actual.measuredWidth)
                assertEquals(native.measuredHeight, actual.measuredHeight)
                val scaled = NativelyMeasurementHost.makeConfiguredButton(native.context, request.copy(iconSizeScale = scale.toDouble()))
                assertEquals(kotlin.math.ceil(native.iconSize * scale.toDouble()).toInt(), scaled.iconSize)
                assertEquals(native.iconPadding, scaled.iconPadding)
                matches++
            }
        assertEquals(30, matches)
    }

    @Test fun overrideClearAndThemeCyclesKeepTheActualControlAndCallbacks() {
        val app = RuntimeEnvironment.getApplication()
        for ((family, profile, attribute) in attributes) {
            val base = NativelyMeasurementHost.ButtonConfiguration(if (family == 1) "Save" else "",
                family = family, profile = profile, typographyVersion = 1,
                fontSize = 0.0, fontWeight = 0, fontStyle = 255,
                iconTag = 2, iconSize = -1.0, iconGap = -1.0, iconMetricsVersion = 1)
            val actual = NativelyMeasurementHost.makeConfiguredButton(app, base)
            val background = actual.background
            var calls = 0
            actual.setOnClickListener { calls++ }
            for (dark in listOf(false, true, false)) for (size in listOf(-1.0, 30.0, -1.0, 36.0, -1.0)) {
                val native = reference(attribute, dark, 1f)
                val template = NativelyMeasurementHost.makeConfiguredButton(app,
                    base.copy(brightness = if (dark) 0 else 1, iconSize = size))
                NativelyMeasurementHost.applyConfiguredButton(actual, template)
                assertEquals(if (size == -1.0) native.iconSize else kotlin.math.ceil(size * actual.resources.displayMetrics.density).toInt(), actual.iconSize)
                assertEquals(native.iconPadding, actual.iconPadding)
                assertSame(background, actual.background)
                actual.isPressed = true; assertEquals(native.iconPadding, actual.iconPadding)
                actual.isPressed = false; actual.isEnabled = false
                assertEquals(native.iconPadding, actual.iconPadding)
                actual.isEnabled = true; actual.performClick()
            }
            assertEquals(15, calls)
        }
    }

    // Independent published-field writer; never invokes the production encoder.
    private fun wire(version: Int = 14, size: Double = -1.0, gap: Double = -1.0,
                     multiplier: Double = 1.0, serialDelta: Long = 0): ByteBuffer {
        val c = NativelyMeasurementHost.currentButtonContext(RuntimeEnvironment.getApplication())
        val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        fun string(v: String) { val bytes = v.toByteArray(); b.putShort(bytes.size.toShort()).put(bytes) }
        b.putInt(0x4d54414e).putInt(version).putInt(1).putInt(0)
        b.putInt(0).putShort(1).putShort(0).putShort(1).putShort(1).putInt(3).putLong(c.serial + serialDelta)
        string(c.resource); string(c.locale); b.putDouble(c.density); string("Save"); string("")
        b.putDouble(0.0).putShort(0).put(255.toByte()).put(1).put(0).put(0).putShort(0)
        b.putDouble(1.0).putDouble(0.0).putDouble(-1.0).putDouble(0.0).putDouble(-1.0)
        b.put(1).put(0).put(0).put(0).putInt(0); repeat(4) { b.putDouble(0.0) }
        b.put(0).put(2).put(0).put(0).putShort(0).putShort(0).putInt(0)
        b.putDouble(size).putDouble(gap).putInt(0).putShort(0).putShort(0).putInt(0)
        if (version == 14) b.putDouble(multiplier)
        b.putInt(16, b.position() - 16).putInt(12, b.position() - 16)
        b.flip(); return b
    }

    @Test fun version14WireUsesNativeMetricsAndRejectsMalformedOrStaleBatchesAtomically() {
        val app = RuntimeEnvironment.getApplication()
        val c = NativelyMeasurementHost.currentButtonContext(app)
        for (size in listOf(-1.0, 30.0)) {
            val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(wire(size = size), response, app))
            val native = reference(androidx.appcompat.R.attr.borderlessButtonStyle, false, 1f).apply {
                text = "Save"; iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
                icon = image(); isAllCaps = false; setSingleLine(true)
                gravity = android.view.Gravity.CENTER
                textAlignment = View.TEXT_ALIGNMENT_GRAVITY
                layoutDirection = View.LAYOUT_DIRECTION_LTR
                textDirection = View.TEXT_DIRECTION_LTR
                if (size >= 0) iconSize = kotlin.math.ceil(size * c.density).toInt()
                measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            }
            assertEquals(14, response.getInt(4))
            assertEquals(0, response.getInt(24))
            assertEquals(native.measuredWidth / c.density, response.getDouble(28), 0.001)
            assertEquals(native.measuredHeight / c.density, response.getDouble(36), 0.001)
        }
        val badInputs = listOf(wire(version = 13), wire(size = -2.0), wire(gap = Double.NaN),
            wire(size = 30.0, multiplier = 2.0), wire(multiplier = Double.POSITIVE_INFINITY),
            wire(multiplier = 10000.0), wire(serialDelta = 1),
            wire().apply { limit(limit() - 1) })
        for (bad in badInputs) {
            val out = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            val result = NativelyMeasurementHost.measureBatch(bad, out, app)
            assertTrue("Invalid input must fail", result < 0 || out.getInt(24) < 0)
        }
        // Per-record errors retain the existing wire shape; the service must reject
        // the complete result batch without caching its successful prefix.
        val a = wire(); val b = wire(serialDelta = 1).apply { position(16) }
        val batch = ByteBuffer.allocate(a.remaining() + b.remaining()).order(ByteOrder.LITTLE_ENDIAN)
        batch.put(a).put(b).putInt(8, 2).putInt(12, batch.position() - 16).flip()
        val out = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        val result = NativelyMeasurementHost.measureBatch(batch, out, app)
        assertTrue(result < 0 || out.getInt(76) == -104)
        if (result < 0) assertEquals("Failure publishes no bytes", 0, out.position())
    }

    @Test fun version14AppBarNestedRecordsHaveExactFramingAndContext() {
        val app = RuntimeEnvironment.getApplication()
        fun request(lengthDelta: Int = 0, stale: Boolean = false): ByteBuffer {
            val c = NativelyMeasurementHost.currentButtonContext(app)
            val child = wire(serialDelta = if (stale) 1 else 0).apply { position(16) }
            val bytes = ByteArray(child.remaining()).also { child.get(it) }
            val b = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
            b.putInt(0x4d54414e).putInt(14).putInt(1).putInt(0)
            b.putInt(0).putShort(3).putShort(0).putLong(c.serial).putDouble(c.density)
            val resource = c.resource.toByteArray(); val locale = c.locale.toByteArray()
            b.putShort(resource.size.toShort()).putShort(locale.size.toShort()).put(resource).put(locale)
            b.putDouble(360.0).put(0).put(1).put(1).put(3).putDouble(1.0)
            b.putShort(4).putShort(0).put("Docs".toByteArray())
            b.putDouble(0.0).putShort(0).put(255.toByte()).put(0)
            b.putInt(bytes.size + lengthDelta).put(bytes).putInt(1)
            b.put(1).put(0).put(0).put(0).put(bytes)
            b.putInt(12, b.position() - 16).putInt(16, b.position() - 16).flip()
            return b
        }
        val out = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(68L, NativelyMeasurementHost.measureBatch(request(), out, app))
        assertEquals(3, out.getShort(20).toInt())
        for (bad in listOf(request(lengthDelta = 1), request(stale = true))) {
            val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(bad, response, app) < 0)
            assertEquals(0, response.position())
        }
    }
}

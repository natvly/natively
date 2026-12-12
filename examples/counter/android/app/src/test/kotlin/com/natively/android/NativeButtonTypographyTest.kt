package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Typeface
import android.text.Spanned
import android.text.TextPaint
import android.text.style.MetricAffectingSpan
import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.button.MaterialButton
import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativeButtonTypographyTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()
    private val attributes = listOf(
        Triple(1, 1, androidx.appcompat.R.attr.borderlessButtonStyle),
        Triple(2, 1, com.google.android.material.R.attr.materialIconButtonStyle),
        Triple(2, 2, com.google.android.material.R.attr.materialIconButtonFilledStyle),
        Triple(2, 3, com.google.android.material.R.attr.materialIconButtonFilledTonalStyle),
        Triple(2, 4, com.google.android.material.R.attr.materialIconButtonOutlinedStyle))

    private fun input(family: Int = 1, profile: Int = 1) = NativelyMeasurementHost.ButtonConfiguration(
        if (family == 1) "Continue" else "", family = family, profile = profile,
        typographyVersion = 1, fontSize = 0.0, fontWeight = 0, fontStyle = 255)

    // Independent public MDC construction. No Natively font/factory helpers.
    private fun reference(dark: Boolean, attribute: Int, scale: Float = 1f): MaterialButton {
        val configuration = Configuration(context.resources.configuration).apply {
            fontScale = scale
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        }
        val themed = ContextThemeWrapper(context.createConfigurationContext(configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        return MaterialButton(themed, null, attribute)
    }

    @Test fun defaultsExplicitWeightsClearingAndThemeCyclesPreserveTheMountedControl() {
        for ((family, profile, attribute) in attributes) {
            val actual = NativelyMeasurementHost.makeConfiguredButton(context, input(family, profile))
            val background = actual.background
            val animator = actual.stateListAnimator
            var calls = 0
            actual.setOnClickListener { calls++ }
            for (dark in listOf(false, true, false)) for (weight in listOf(0, 400, 700, 0, 400, 0)) {
                val native = reference(dark, attribute)
                val request = input(family, profile).copy(brightness = if (dark) 0 else 1, fontWeight = weight)
                val template = NativelyMeasurementHost.makeConfiguredButton(context, request)
                NativelyMeasurementHost.applyConfiguredButton(actual, template)
                assertEquals(if (weight == 0) (native.typeface ?: Typeface.DEFAULT).weight else weight, actual.typeface.weight)
                assertEquals((native.typeface ?: Typeface.DEFAULT).isItalic, actual.typeface.isItalic)
                assertEquals(native.textSize, actual.textSize, 0.001f)
                assertSame(background, actual.background)
                assertSame(animator, actual.stateListAnimator)
                actual.isPressed = true
                assertEquals(template.typeface, actual.typeface)
                actual.isPressed = false
                actual.isEnabled = false
                assertEquals(template.typeface, actual.typeface)
                actual.isEnabled = true
                actual.performClick()
            }
            assertEquals(18, calls)
        }
    }

    @Test fun partialOverridesAndScalingAreFieldwiseAndAppliedOnce() {
        // A scaled activity must not scale the already explicit request a second time.
        val scaled = context.createConfigurationContext(Configuration(context.resources.configuration).apply { fontScale = 2f })
        val native = reference(false, androidx.appcompat.R.attr.borderlessButtonStyle)
        for (scale in listOf(1.0, 1.5, 2.0)) {
            val base = input().copy(textScale = scale)
            val actual = NativelyMeasurementHost.makeConfiguredButton(scaled, base)
            assertEquals(native.textSize * scale.toFloat(), actual.textSize, 0.001f)
            assertEquals((native.typeface ?: Typeface.DEFAULT).weight, actual.typeface.weight)
            assertEquals((native.typeface ?: Typeface.DEFAULT).isItalic, actual.typeface.isItalic)
            val italic = NativelyMeasurementHost.makeConfiguredButton(scaled, base.copy(fontStyle = 1))
            assertTrue(italic.typeface.isItalic)
            assertEquals((native.typeface ?: Typeface.DEFAULT).weight, italic.typeface.weight)
            val sized = NativelyMeasurementHost.makeConfiguredButton(scaled, base.copy(fontSize = 19.0))
            assertEquals(19f * scale.toFloat() * scaled.resources.displayMetrics.density, sized.textSize, 0.001f)
            assertEquals((native.typeface ?: Typeface.DEFAULT).weight, sized.typeface.weight)
            val family = NativelyMeasurementHost.makeConfiguredButton(scaled, base.copy(fontFamily = "serif"))
            assertEquals(Typeface.create(Typeface.create("serif", 0), (native.typeface ?: Typeface.DEFAULT).weight, (native.typeface ?: Typeface.DEFAULT).isItalic), family.typeface)
        }
        val rich = NativelyAttributedText("Continue", listOf(
            NativelyTextRun(0, 3, 0.0, 0, 255, null, null),
            NativelyTextRun(3, 8, 19.0, 0, 255, null, null),
        ))
        for (weight in listOf(0, 400, 700, 0)) {
            val actual = NativelyMeasurementHost.makeConfiguredButton(
                scaled, input().copy(fontWeight = weight, textScale = 1.5, attributedTitle = rich),
            )
            val text = actual.text as Spanned
            val density = scaled.resources.displayMetrics.density
            for ((start, end, size) in listOf(
                Triple(0, 3, native.textSize * 1.5f),
                Triple(3, 8, Math.round(19f * density).toFloat()),
            )) {
                val paint = TextPaint(actual.paint)
                text.getSpans(start, end, MetricAffectingSpan::class.java)
                    .forEach { it.updateMeasureState(paint) }
                assertEquals(actual.typeface.weight, paint.typeface.weight)
                assertEquals(actual.typeface.isItalic, paint.typeface.isItalic)
                assertEquals(size, paint.textSize, 0.001f)
            }
        }
    }

    private val phoneSelector = """["natively_widgets","MaterialIcons",400,"normal"]"""
    private val phoneScalar = 0xe4a2

    // Independent kind-1 writer from the published field table.
    private fun wire(weight: Int = 0, version: Int = 13, profile: Int = 1,
        dark: Boolean = false, glyphScale: Double = 1.0, owner: Long = 0): ByteBuffer {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        val glyph = version == 26
        fun string(v: String) { val bytes = v.toByteArray(); b.putShort(bytes.size.toShort()).put(bytes) }
        b.putInt(0x4d54414e).putInt(version).putInt(1).putInt(0)
        b.putInt(0).putShort(1).putShort(0).putShort(if (glyph) 2 else 1).putShort(profile.toShort()).putInt(3).putLong(c.serial)
        string(c.resource); string(c.locale); b.putDouble(c.density); string(if (glyph) "" else "Continue"); string("")
        b.putDouble(0.0).putShort(weight.toShort()).put(255.toByte()).put(1).put(0).put(0).putShort(0)
        b.putDouble(1.0).putDouble(0.0).putDouble(-1.0).putDouble(0.0).putDouble(-1.0)
        b.put(if (dark) 0 else 1).put(0).put(0).put(0).putInt(0); repeat(4) { b.putDouble(0.0) }
        val selector = if (glyph) phoneSelector.toByteArray() else byteArrayOf()
        b.put(0).put(if (glyph) 1 else 0).put(0).put(0).putShort(0).putShort(0)
            .putInt(if (glyph) phoneScalar else 0).putDouble(if (glyph) -1.0 else 0.0).putDouble(0.0)
            .putInt(selector.size).putShort(if (glyph) 400 else 0).putShort(0).putInt(0).put(selector)
        if (glyph) b.putDouble(glyphScale).putLong(owner).putInt(0)
        b.putInt(16, b.position() - 16).putInt(12, b.position() - 16)
        b.flip(); return b
    }

    @Test fun composedGlyphFittingAndMountedTintFollowTheNativeIconButton() {
        fun paintedColor(label: NativelyLabel): Int {
            val image = Bitmap.createBitmap(64, 64, Bitmap.Config.ARGB_8888)
            label.layout(0, 0, 64, 64)
            label.draw(Canvas(image))
            val pixels = IntArray(64 * 64)
            image.getPixels(pixels, 0, 64, 0, 0, 64, 64)
            val pixel = pixels.maxBy(Color::alpha)
            assertTrue(Color.alpha(pixel) > 0)
            return pixel
        }

        val density = context.resources.displayMetrics.density
        val label = NativelyLabel(context)
        for ((family, profile, attribute) in attributes.drop(1)) {
            val live = NativelyMeasurementHost.makeConfiguredButton(context, input(family, profile))
            for (dark in listOf(false, true, false)) {
                val stock = reference(dark, attribute)
                val template = NativelyMeasurementHost.makeConfiguredButton(context,
                    input(family, profile).copy(brightness = if (dark) 0 else 1, preferredContent = 32.0 to 28.0))
                NativelyMeasurementHost.applyConfiguredButton(live, template)
                for (scale in listOf(1.0, 1.5)) {
                    val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(68L, NativelyMeasurementHost.measureBatch(
                        wire(version = 26, profile = profile, dark = dark, glyphScale = scale), response, context))
                    assertEquals(26, response.getInt(4))
                    assertEquals(0, response.getInt(24))
                    val expected = stock.iconSize / density.toDouble() * scale
                    assertEquals(expected, response.getDouble(28), 0.001)
                    assertEquals(expected, response.getDouble(36), 0.001)

                    val descriptor = JSONArray(listOf(org.json.JSONObject.NULL, phoneSelector, phoneScalar, 400,
                        org.json.JSONObject.NULL, scale, true)).toString()
                    label.hostedGlyph = NativelyHostedGlyph.decode(context, descriptor)
                    for (enabled in listOf(true, false, true)) {
                        stock.isEnabled = enabled
                        live.isEnabled = enabled
                        stock.isSelected = !stock.isSelected
                        live.isSelected = stock.isSelected
                        label.updateHostedGlyph(live)
                        assertEquals(kotlin.math.ceil(stock.iconSize * scale).toInt(), label.foreground.intrinsicWidth)
                        val tint = stock.iconTint!!
                        val expectedTint = tint.getColorForState(stock.drawableState, tint.defaultColor)
                        val painted = paintedColor(label)
                        for (component in listOf(Color::red, Color::green, Color::blue, Color::alpha)) {
                            assertEquals(component(expectedTint).toDouble(), component(painted).toDouble(), 5.0)
                        }
                    }
                }
            }
        }
        label.hostedGlyph = null
        assertNull(label.foreground)

        val rejected = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        val status = NativelyMeasurementHost.measureBatch(wire(version = 26, owner = 9), rejected, context)
        assertTrue(status < 0 || rejected.getInt(24) < 0)
    }

    @Test fun wireMeasurementMatchesIndependentNativeRenderingAndRejectsLegacySentinels() {
        for (weight in listOf(0, 400, 700)) {
            val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(wire(weight), response, context))
            val reference = reference(false, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
                text = "Continue"; isAllCaps = false; setSingleLine(true)
                if (weight != 0) typeface = Typeface.create(typeface, weight, typeface.isItalic)
                measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED), View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            }
            val c = NativelyMeasurementHost.currentButtonContext(context)
            assertEquals(13, response.getInt(4))
            assertEquals(0, response.getInt(24))
            assertEquals(reference.measuredWidth / c.density, response.getDouble(28), 0.001)
            assertEquals(reference.measuredHeight / c.density, response.getDouble(36), 0.001)
        }
        for (bad in listOf(wire(450), wire(version = 5))) {
            val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            val status = NativelyMeasurementHost.measureBatch(bad, response, context)
            assertTrue(status < 0 || response.getInt(24) < 0)
        }
    }

    @Test fun appBarNestedNativeTypographyUsesExactBoundsAndCurrentContext() {
        fun request(serialDelta: Long = 0, nestedLengthDelta: Int = 0): ByteBuffer {
            val c = NativelyMeasurementHost.currentButtonContext(context)
            val child = wire().apply { position(16) }
            val bytes = ByteArray(child.remaining()).also { child.get(it) }
            val resource = c.resource.toByteArray(); val locale = c.locale.toByteArray()
            val b = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
            b.putInt(0x4d54414e).putInt(13).putInt(1).putInt(0)
            b.putInt(0).putShort(3).putShort(0).putLong(c.serial + serialDelta).putDouble(c.density)
            b.putShort(resource.size.toShort()).putShort(locale.size.toShort()).put(resource).put(locale)
            b.putDouble(360.0).put(0).put(1).put(1).put(3).putDouble(1.0)
            b.putShort(4).putShort(0).put("Docs".toByteArray())
            b.putDouble(0.0).putShort(0).put(255.toByte()).put(0)
            b.putInt(bytes.size + nestedLengthDelta).put(bytes).putInt(1)
            b.put(1).put(0).put(0).put(0).put(bytes)
            b.putInt(12, b.position() - 16).putInt(16, b.position() - 16)
            b.flip(); return b
        }
        val response = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(68L, NativelyMeasurementHost.measureBatch(request(), response, context))
        val native = com.google.android.material.appbar.MaterialToolbar(
            reference(false, androidx.appcompat.R.attr.borderlessButtonStyle).context).apply {
            title = "Docs"
            fun control() = reference(false, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
                text = "Continue"; isAllCaps = false; setSingleLine(true)
            }
            addView(control())
            menu.add("Continue").apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
                actionView = control()
            }
            measure(View.MeasureSpec.makeMeasureSpec(kotlin.math.ceil(360 * context.resources.displayMetrics.density).toInt(),
                View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        }
        assertEquals(3, response.getShort(20).toInt())
        assertEquals(native.measuredHeight / NativelyMeasurementHost.currentButtonContext(context).density,
            response.getDouble(36), 0.001)
        for (bad in listOf(request(serialDelta = 1), request(nestedLengthDelta = 1))) {
            val out = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            val status = NativelyMeasurementHost.measureBatch(bad, out, context)
            assertTrue("Malformed/stale nested record rejected", status < 0 || out.getInt(24) < 0)
        }
    }

}

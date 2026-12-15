package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.graphics.Typeface
import android.text.TextUtils
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.View
import com.google.android.material.button.MaterialButton
import android.graphics.Color
import android.widget.TextView
import kotlin.math.ceil
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyMeasurementHostTest {

    private lateinit var context: Context
    private lateinit var host: NativelyAndroidHost

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        host = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { true }
        )
        host.rootView = NativelyViewGroup(context)
        host.density = 2.0f
    }

    // Independent public-native configuration, without the host factory/resolver.
    private fun referenceTextButton(context: Context, size: Double, dark: Boolean): MaterialButton {
        val config = Configuration(context.resources.configuration)
        config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        val local = ContextThemeWrapper(context.createConfigurationContext(config),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val selected = TypedValue()
        assertTrue(local.theme.resolveAttribute(androidx.appcompat.R.attr.borderlessButtonStyle, selected, true))
        assertEquals(com.google.android.material.R.style.Widget_Material3Expressive_Button_TextButton, selected.resourceId)
        return MaterialButton(local, null, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
            text = "Continue"
            isAllCaps = false
            setSingleLine(true)
            ellipsize = TextUtils.TruncateAt.END
            setTextSize(TypedValue.COMPLEX_UNIT_PX, size.toFloat() * context.resources.displayMetrics.density)
            typeface = Typeface.create(Typeface.DEFAULT, 400, false)
            layoutDirection = View.LAYOUT_DIRECTION_LTR
            textDirection = View.TEXT_DIRECTION_LTR
            textAlignment = View.TEXT_ALIGNMENT_GRAVITY
            gravity = Gravity.CENTER
            contentDescription = "Continue"
        }
    }

    @Test
    fun expressiveDefaultsUseTheRequestedPaletteInsteadOfTheActivityPalette() {
        for (dark in listOf(false, true)) {
            val theme = if (dark)
                com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
            else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar
            val referenceContext = ContextThemeWrapper(context, theme)
            for ((family, profile, attribute) in listOf(
                Triple(1, 1, androidx.appcompat.R.attr.borderlessButtonStyle),
                Triple(2, 1, com.google.android.material.R.attr.materialIconButtonStyle),
                Triple(2, 2, com.google.android.material.R.attr.materialIconButtonFilledStyle),
                Triple(2, 3, com.google.android.material.R.attr.materialIconButtonFilledTonalStyle),
                Triple(2, 4, com.google.android.material.R.attr.materialIconButtonOutlinedStyle)
            )) {
                val reference = MaterialButton(referenceContext, null, attribute)
                val actual = NativelyMeasurementHost.makeConfiguredButton(context,
                    NativelyMeasurementHost.ButtonConfiguration(
                        title = "Save", brightness = if (dark) 0 else 1,
                        family = family, profile = profile))
                for (state in listOf(
                    intArrayOf(android.R.attr.state_enabled),
                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed),
                    intArrayOf(-android.R.attr.state_enabled)
                )) {
                    assertEquals("text dark=$dark family=$family profile=$profile",
                        reference.textColors.getColorForState(state, reference.textColors.defaultColor),
                        actual.textColors.getColorForState(state, actual.textColors.defaultColor))
                    assertEquals("icon dark=$dark family=$family profile=$profile",
                        reference.iconTint?.getColorForState(state, 0),
                        actual.iconTint?.getColorForState(state, 0))
                }
            }
        }
    }

    @Test
    fun retainedExpressivePalettesAndExplicitColorsClearToNativeStateLists() {
        for ((family, profile, attribute) in listOf(
            Triple(1, 1, androidx.appcompat.R.attr.borderlessButtonStyle),
            Triple(2, 1, com.google.android.material.R.attr.materialIconButtonStyle),
            Triple(2, 2, com.google.android.material.R.attr.materialIconButtonFilledStyle),
            Triple(2, 3, com.google.android.material.R.attr.materialIconButtonFilledTonalStyle),
            Triple(2, 4, com.google.android.material.R.attr.materialIconButtonOutlinedStyle)
        )) {
            val initial = NativelyMeasurementHost.ButtonConfiguration(
                title = "Save", brightness = 1, family = family, profile = profile, iconTag = 3)
            val button = NativelyMeasurementHost.makeConfiguredButton(context, initial)
            val background = button.background
            val animator = button.stateListAnimator
            var activations = 0
            button.setOnClickListener { activations++ }

            for (dark in listOf(false, true, false)) {
                val referenceContext = ContextThemeWrapper(context, if (dark)
                    com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                    else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
                val reference = MaterialButton(referenceContext, null, attribute)
                for (explicit in listOf(false, true, false)) {
                    val input = initial.copy(brightness = if (dark) 0 else 1,
                        foreground = if (explicit) Color.RED else null,
                        iconColor = if (explicit) Color.GREEN else null,
                        background = if (explicit) Color.BLUE else null)
                    NativelyMeasurementHost.applyConfiguredButton(button,
                        NativelyMeasurementHost.makeConfiguredButton(context, input))
                    assertSame(background, button.background)
                    assertSame(animator, button.stateListAnimator)
                    for (enabled in listOf(true, false)) {
                        button.isEnabled = enabled
                        for (pressed in listOf(false, true)) {
                            button.isPressed = pressed
                            val state = if (!enabled) intArrayOf(-android.R.attr.state_enabled)
                                else if (pressed) intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed)
                                else intArrayOf(android.R.attr.state_enabled)
                            assertEquals(if (explicit && enabled) Color.RED else
                                reference.textColors.getColorForState(state, 0), button.currentTextColor)
                            assertEquals(if (explicit && enabled) Color.GREEN else
                                reference.iconTint?.getColorForState(state, 0),
                                button.iconTint?.getColorForState(state, 0))
                        }
                    }
                    assertEquals(if (explicit) Color.BLUE else reference.backgroundTintList!!.defaultColor,
                        button.backgroundTintList!!.defaultColor)
                    button.isEnabled = true
                    button.isPressed = false
                    button.performClick()
                }
            }
            assertEquals(9, activations)
        }
    }

    @Test
    fun testRetainedButtonOnlyAssignsChangedInputsDuringContact() {
        val initial = NativelyMeasurementHost.ButtonConfiguration(title = "Save")
        val button = NativelyMeasurementHost.makeConfiguredButton(context, initial)
        val background = button.background
        val animator = button.stateListAnimator
        val shape = button.shapeAppearanceModel
        var textWrites = 0
        button.addTextChangedListener(object : android.text.TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { textWrites++ }
            override fun afterTextChanged(s: android.text.Editable?) {}
        })
        button.isPressed = true

        val red = initial.copy(foreground = Color.RED, resolvedForeground = true)
        NativelyMeasurementHost.applyConfiguredButton(
            button,
            NativelyMeasurementHost.makeConfiguredButton(context, red),
            foregroundChanged = true, backgroundChanged = false,
            overlayChanged = false, resourceChanged = false
        )
        assertEquals("Foreground updates must not assign the same native text", 0, textWrites)
        assertEquals(Color.RED, button.currentTextColor)
        assertTrue(button.isPressed)
        assertSame(background, button.background)
        assertSame(animator, button.stateListAnimator)
        assertSame(shape, button.shapeAppearanceModel)

        val foreground = button.textColors
        val ripple = button.rippleColor
        NativelyMeasurementHost.applyConfiguredButton(
            button,
            NativelyMeasurementHost.makeConfiguredButton(context, red),
            foregroundChanged = false, backgroundChanged = false,
            overlayChanged = false, resourceChanged = false
        )
        assertEquals(0, textWrites)
        assertSame(foreground, button.textColors)
        assertSame(ripple, button.rippleColor)

        val renamed = red.copy(title = "Saved")
        NativelyMeasurementHost.applyConfiguredButton(
            button,
            NativelyMeasurementHost.makeConfiguredButton(context, renamed),
            foregroundChanged = false, backgroundChanged = false,
            overlayChanged = false, resourceChanged = false
        )
        assertEquals(1, textWrites)
        assertEquals("Saved", button.text.toString())
        assertTrue(button.isPressed)
        assertSame(background, button.background)
        assertSame(animator, button.stateListAnimator)
    }

    // The supported static setter discards MDC's XML stateful shape. Counting
    // calls tests our boundary without reading restricted stateful-shape APIs.
    private class ShapeWriteRecordingButton(context: Context) : MaterialButton(context) {
        var staticShapeWrites = 0

        override fun setShapeAppearanceModel(model: com.google.android.material.shape.ShapeAppearanceModel) {
            staticShapeWrites++
            super.setShapeAppearanceModel(model)
        }
    }

    @Test
    fun expressiveDefaultShapeIsNotFlattenedByResourceOrStrokeUpdates() {
        val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue")
        val template = NativelyMeasurementHost.makeConfiguredButton(context, input)
        val button = ShapeWriteRecordingButton(template.context)
        button.staticShapeWrites = 0
        val background = button.background

        NativelyMeasurementHost.applyConfiguredButton(button, template, resourceChanged = true)
        NativelyMeasurementHost.applyConfiguredButton(
            button, template, resourceChanged = false, strokeChanged = true
        )
        assertEquals("Default native shape motion must not become a static model", 0, button.staticShapeWrites)
        assertSame(background, button.background)

        // Explicit arbitrary shapes fail rather than flattening the native model.
        for (custom in listOf(input.copy(shape = 1, cornerRadius = 8.0), input.copy(shape = 2))) {
            try {
                NativelyMeasurementHost.makeConfiguredButton(context, custom)
                org.junit.Assert.fail("Arbitrary Android shapes must be rejected")
            } catch (expected: IllegalArgumentException) {
                assertTrue(expected.message.orEmpty().contains("shape overrides are not supported"))
            }
        }
        assertEquals(0, button.staticShapeWrites)

    }

    @Test
    fun testConfiguredButtonIndependentFittingAndDensity() {
        for (dpi in listOf(160, 320)) {
            val config = Configuration(context.resources.configuration)
            config.densityDpi = dpi
            val local = context.createConfigurationContext(config)
            val density = local.resources.displayMetrics.density
            assertEquals(dpi / 160.0f, density, 0.001f)
            for (size in listOf(14.0, 28.0)) {
                val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue", fontSize = size)
                val reference = referenceTextButton(local, size, false)
                reference.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                val natural = NativelyMeasurementHost.fitButton(local, input)
                assertEquals(reference.measuredWidth / density.toDouble(), natural.first, 0.001)
                assertEquals(reference.measuredHeight / density.toDouble(), natural.second, 0.001)
                assertTrue(reference.measuredWidth > reference.paint.measureText("Continue"))
                assertTrue(reference.paddingLeft > 0 || reference.paddingRight > 0)
                assertTrue(reference.minHeight > 0 || reference.minimumHeight > 0)
                for ((width, height) in listOf(180.0 to 60.0, 20.0 to 12.0, 24.0 to 16.0)) {
                    val tight = width != 24.0
                    val actual = NativelyMeasurementHost.fitButton(local, input,
                        minWidth = if (tight) width else 0.0, maxWidth = width,
                        minHeight = if (tight) height else 0.0, maxHeight = height)
                    val mode = if (tight) View.MeasureSpec.EXACTLY else View.MeasureSpec.AT_MOST
                    reference.measure(View.MeasureSpec.makeMeasureSpec((width * density).toInt(), mode),
                        View.MeasureSpec.makeMeasureSpec((height * density).toInt(), mode))
                    assertEquals(reference.measuredWidth / density.toDouble(), actual.first, 0.001)
                    assertEquals(reference.measuredHeight / density.toDouble(), actual.second, 0.001)
                    assertTrue(actual.first <= width && actual.second <= height)
                    reference.layout(0, 0, reference.measuredWidth, reference.measuredHeight)
                    assertEquals(reference.measuredWidth, reference.width)
                    assertEquals(reference.measuredHeight, reference.height)
                    println("ANDROID_BUTTON_FIT dpi=$dpi font=$size tight=$tight raw=$actual frame=${reference.width}x${reference.height} padding=${reference.paddingLeft},${reference.paddingTop},${reference.paddingRight},${reference.paddingBottom}")
                }
                assertEquals(null, reference.parent)
                assertEquals("Continue", reference.contentDescription)
                assertTrue(!reference.hasOnClickListeners())
            }
        }
        assertEquals(0, host.registry.size)
    }

    @Test
    fun testConfiguredButtonMetricStateAndAppearanceInvariance() {
        val expected = NativelyMeasurementHost.fitButton(context,
            NativelyMeasurementHost.ButtonConfiguration(title = "Continue", fontSize = 28.0))
        for (dark in listOf(false, true)) {
            val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue", textScale = 2.0,
                brightness = if (dark) 0 else 1, foreground = Color.RED)
            val button = NativelyMeasurementHost.makeConfiguredButton(context, input)
            val reference = referenceTextButton(context, 28.0, dark)
            assertEquals(reference.textSize, button.textSize, 0.001f)
            assertEquals(reference.paddingLeft, button.paddingLeft)
            assertEquals(reference.paddingRight, button.paddingRight)
            assertEquals(reference.minHeight, button.minHeight)
            for (enabled in listOf(true, false)) {
                for (pressed in listOf(true, false)) {
                    button.isEnabled = enabled
                    button.isPressed = pressed
                    button.isFocusableInTouchMode = true
                    button.requestFocus()
                    button.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                        View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    assertEquals(expected.first, button.measuredWidth / context.resources.displayMetrics.density.toDouble(), 0.001)
                    assertEquals(expected.second, button.measuredHeight / context.resources.displayMetrics.density.toDouble(), 0.001)
                    val foreground = if (enabled) Color.RED else reference.textColors.getColorForState(
                        intArrayOf(-android.R.attr.state_enabled), reference.textColors.defaultColor)
                    assertEquals(foreground, button.currentTextColor)
                }
            }
            assertEquals(null, button.parent)
            assertTrue(!button.hasOnClickListeners())
        }
        assertEquals(0, host.registry.size)
    }

    @Test
    fun testAttachedConfiguredButtonFocusPreservesMetrics() {
        val activity = org.robolectric.Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val root = android.widget.FrameLayout(activity)
        activity.setContentView(root)
        val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue", fontSize = 28.0)
        val button = NativelyMeasurementHost.makeConfiguredButton(activity, input)
        root.addView(button, android.widget.FrameLayout.LayoutParams(360, 120))
        val density = activity.resources.displayMetrics.density.toDouble()
        val expected = NativelyMeasurementHost.fitButton(activity, input)
        val insets = listOf(button.paddingLeft, button.paddingTop, button.paddingRight, button.paddingBottom)
        val font = button.textSize

        button.isFocusableInTouchMode = true
        assertTrue("Attached enabled control accepts native focus", button.requestFocus())
        assertTrue(button.isFocused)
        button.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        assertEquals(expected.first, button.measuredWidth / density, 0.001)
        assertEquals(expected.second, button.measuredHeight / density, 0.001)
        assertEquals(font, button.textSize, 0.001f)
        assertEquals(insets, listOf(button.paddingLeft, button.paddingTop, button.paddingRight, button.paddingBottom))
        button.clearFocus()
        assertTrue(!button.isFocused)
        activity.finish()
    }

    @Test
    fun testConfiguredButtonRejectsInvalidBoundsAndPixelOverflow() {
        val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue")
        for (maximum in listOf(Double.NaN, Double.POSITIVE_INFINITY, -2.0, Double.MAX_VALUE)) {
            org.junit.Assert.assertThrows(IllegalArgumentException::class.java) {
                NativelyMeasurementHost.fitButton(context, input, maxWidth = maximum)
            }
        }
        assertEquals(0, host.registry.size)
    }

    @Test
    fun testRetainedButtonResourceAndForegroundParity() {
        val button = NativelyMeasurementHost.makeConfiguredButton(context,
            NativelyMeasurementHost.ButtonConfiguration(title = "Continue", foreground = Color.RED))
        val retainedRoot = NativelyViewGroup(context)
        retainedRoot.addView(button)
        val identity = button
        val managed = button.background
        for (dark in listOf(true, false)) {
            for (color in listOf(Color.RED, null)) {
                val input = NativelyMeasurementHost.ButtonConfiguration(title = "Continue", fontSize = 28.0,
                    brightness = if (dark) 0 else 1, foreground = color)
                val prepared = NativelyMeasurementHost.makeConfiguredButton(context, input)
                val reference = referenceTextButton(context, 28.0, dark)
                if (color != null) {
                    val disabled = reference.textColors.getColorForState(
                        intArrayOf(-android.R.attr.state_enabled), reference.textColors.defaultColor)
                    reference.setTextColor(android.content.res.ColorStateList(
                        arrayOf(intArrayOf(-android.R.attr.state_enabled), intArrayOf()), intArrayOf(disabled, color)))
                }
                button.isPressed = true
                NativelyMeasurementHost.applyConfiguredButton(button, prepared)
                assertSame(identity, button)
                // No setBackground call; native MaterialButton continues to own it.
                assertSame(managed, button.background)
                assertTrue(button.isPressed)
                // ColorStateList does not define value equality. Compare its
                // state-resolved colours against the independent resource.
                for (states in listOf(intArrayOf(), intArrayOf(-android.R.attr.state_enabled),
                    intArrayOf(android.R.attr.state_enabled),
                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed),
                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_focused),
                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_checked))) {
                    for ((expected, actual) in listOf(
                        reference.backgroundTintList to button.backgroundTintList,
                        reference.rippleColor to button.rippleColor,
                        reference.strokeColor to button.strokeColor)) {
                        assertEquals(expected?.defaultColor, actual?.defaultColor)
                        assertEquals(expected?.getColorForState(states, expected.defaultColor),
                            actual?.getColorForState(states, actual.defaultColor))
                    }
                }
                assertEquals(reference.strokeWidth, button.strokeWidth)
                assertEquals(reference.insetTop, button.insetTop)
                assertEquals(reference.insetBottom, button.insetBottom)
                assertEquals(reference.paddingLeft, button.paddingLeft)
                assertEquals(reference.paddingTop, button.paddingTop)
                assertEquals(reference.paddingRight, button.paddingRight)
                assertEquals(reference.paddingBottom, button.paddingBottom)
                assertEquals(reference.minWidth, button.minWidth)
                assertEquals(reference.minimumWidth, button.minimumWidth)
                assertEquals(reference.minHeight, button.minHeight)
                assertEquals(reference.minimumHeight, button.minimumHeight)
                assertEquals(reference.textSize, button.textSize, 0.001f)
                for (enabled in listOf(false, true)) {
                    button.isEnabled = enabled
                    reference.isEnabled = enabled
                    assertEquals(reference.currentTextColor, button.currentTextColor)
                    for (control in listOf(button, reference)) {
                        control.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    }
                    assertEquals(reference.measuredWidth, button.measuredWidth)
                    assertEquals(reference.measuredHeight, button.measuredHeight)
                }
                assertEquals(null, prepared.parent)
                assertTrue(!prepared.hasOnClickListeners())
            }
        }
    }

    @Test
    fun testTaggedButtonWireContextAndClosedFailures() {
        fun contextQuery(version: Int = 3): ByteBuffer = ByteBuffer.allocate(28).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(0x4d54414e).putInt(version).putInt(1).putInt(12)
            putInt(12).putShort(0).putShort(0).putShort(1).putShort(1)
            flip()
        }
        fun exchange(request: ByteBuffer, capacity: Int = 131126): Pair<Long, ByteBuffer> {
            val output = ByteBuffer.allocate(capacity).order(ByteOrder.LITTLE_ENDIAN)
            val written = NativelyMeasurementHost.measureBatch(request, output, context)
            if (written >= 0) {
                assertEquals(written.toInt(), output.position())
                output.flip()
            } else assertEquals(0, output.position())
            return written to output
        }
        val (contextLength, result) = exchange(contextQuery())
        assertEquals(0x5254414e, result.getInt(0))
        assertEquals(3, result.getInt(4))
        assertEquals(1, result.getInt(8))
        assertEquals(contextLength.toInt() - 16, result.getInt(12))
        assertEquals(contextLength.toInt() - 16, result.getInt(16))
        assertEquals(0, result.getInt(24))
        assertEquals(2, result.getInt(28))
        assertEquals(1, result.getInt(32))
        val serial = result.getLong(36)
        val density = result.getDouble(44)
        assertTrue(serial > 0)
        assertEquals(context.resources.displayMetrics.density.toDouble(), density, 0.0)
        result.position(52)
        fun string(bytes: ByteBuffer): String {
            val length = bytes.short.toInt() and 0xffff
            return String(ByteArray(length).also { bytes.get(it) }, Charsets.UTF_8)
        }
        val locale = string(result)
        val resource = string(result)
        assertEquals(context.resources.configuration.locales[0].toLanguageTag(), locale)
        assertTrue(resource.contains("MDC1.14.0Expressive/TextButton/map3/fonts/"))
        assertEquals(contextLength.toInt(), result.position())

        // Handwritten request fields follow the approved table, independently of native decoding.
        fun fitRequest(stamp: Long = serial, fontSize: Double = 14.0, count: Int = 1, version: Int = 3): ByteBuffer {
            val payload = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
            repeat(count) {
                val start = payload.position()
                payload.putInt(0).putShort(1).putShort(0).putShort(1).putShort(1).putInt(if (version == 4) 2 else 1).putLong(stamp)
                for (value in listOf(resource, locale)) {
                    val encoded = value.toByteArray(Charsets.UTF_8)
                    payload.putShort(encoded.size.toShort()).put(encoded)
                }
                payload.putDouble(density)
                val title = "Continue".toByteArray(Charsets.UTF_8)
                payload.putShort(title.size.toShort()).put(title).putShort(0)
                payload.putDouble(fontSize).putShort(400).put(0).put(1).put(0).put(0).putShort(0)
                payload.putDouble(1.0).putDouble(20.0).putDouble(20.0).putDouble(12.0).putDouble(12.0)
                payload.put(1).put(0).put(0).put(0)
                if (version == 4) {
                    payload.put(1).put(0).put(0).put(0)
                    for (padding in listOf(7.0, 3.0, 13.0, 5.0)) payload.putDouble(padding)
                }
                payload.putInt(start, payload.position() - start)
            }
            return ByteBuffer.allocate(16 + payload.position()).order(ByteOrder.LITTLE_ENDIAN).apply {
                putInt(0x4d54414e).putInt(version).putInt(count).putInt(payload.position())
                payload.flip()
                put(payload)
                flip()
            }
        }
        val (written, fit) = exchange(fitRequest(), 68)
        assertEquals(68L, written)
        assertEquals(52, fit.getInt(16))
        assertEquals(0, fit.getInt(24))
        assertEquals(20.0, fit.getDouble(28), 0.001)
        assertEquals(12.0, fit.getDouble(36), 0.001)
        assertEquals(0L, fit.getLong(44))
        assertEquals(0.0, fit.getDouble(52), 0.0)
        assertEquals(serial, fit.getLong(60))
        val independent = referenceTextButton(context, 14.0, false)
        independent.measure(View.MeasureSpec.makeMeasureSpec((20 * density).toInt(), View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec((12 * density).toInt(), View.MeasureSpec.EXACTLY))
        assertEquals(independent.measuredWidth / density, fit.getDouble(28), 0.001)
        assertEquals(independent.measuredHeight / density, fit.getDouble(36), 0.001)
        assertEquals(serial, exchange(contextQuery()).second.getLong(36))
        assertEquals(-103, exchange(fitRequest(stamp = 0)).second.getInt(24))
        assertEquals(-103, exchange(fitRequest(fontSize = Double.NaN)).second.getInt(24))
        assertEquals(-107L, exchange(fitRequest(), 67).first)
        assertEquals(-107L, exchange(fitRequest(count = 2), 100).first)
        val truncated = fitRequest().apply { limit(limit() - 1) }
        assertEquals(-2L, exchange(truncated).first)
        val invalidUtf8 = fitRequest().apply { put(42, 0xff.toByte()) }
        assertEquals(-16L, exchange(invalidUtf8).first)
        val styledContext = exchange(contextQuery(4)).second
        assertEquals(4, styledContext.getInt(4))
        assertEquals(2, styledContext.getInt(32))
        assertEquals(serial, styledContext.getLong(36))
        val styled = exchange(fitRequest(version = 4), 68)
        assertEquals(68L, styled.first)
        assertEquals(4, styled.second.getInt(4))
        assertEquals(0, styled.second.getInt(24))
        assertEquals(-107L, exchange(fitRequest(version = 4), 67).first)
        val malformedMode = fitRequest(version = 4).apply { put(limit() - 36, 2.toByte()) }
        assertEquals(-103, exchange(malformedMode).second.getInt(24))
        val nonfinite = fitRequest(version = 4).apply { putDouble(limit() - 32, Double.NaN) }
        assertEquals(-103, exchange(nonfinite).second.getInt(24))
        val reserved = fitRequest(version = 4).apply { put(limit() - 35, 1.toByte()) }
        assertEquals(-103, exchange(reserved).second.getInt(24))
        val defaultWithPadding = fitRequest(version = 4).apply { put(limit() - 36, 0.toByte()) }
        assertEquals(-103, exchange(defaultWithPadding).second.getInt(24))
        val shortStyled = fitRequest(version = 4).apply { limit(limit() - 1) }
        assertEquals(-2L, exchange(shortStyled).first)
        // Independent v5 extension: rich title + transparent native icon.
        val extensionHex = "0102010001000000000000000000000000003840000000000000204000000000000000001500000000000000080000000000000000003240bc02000000"
        val extension = extensionHex.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        val base = fitRequest(version = 4)
        val content = ByteBuffer.allocate(base.remaining() + extension.size).order(ByteOrder.LITTLE_ENDIAN).apply {
            put(base).put(extension)
            putInt(4, 5); putInt(12, position() - 16); putInt(16, position() - 16); putInt(28, 3)
            flip()
        }
        val nativeContent = exchange(content, 68)
        assertEquals(68L, nativeContent.first)
        assertEquals(5, nativeContent.second.getInt(4))
        assertEquals(0, nativeContent.second.getInt(24))
        assertEquals(20.0, nativeContent.second.getDouble(28), 0.001)
        assertEquals(12.0, nativeContent.second.getDouble(36), 0.001)
        assertEquals(-107L, exchange(content.duplicate().order(ByteOrder.LITTLE_ENDIAN).apply { position(0) }, 67).first)
        val badContent = content.duplicate().order(ByteOrder.LITTLE_ENDIAN).apply {
            position(0)
            put(limit() - extension.size + 6, 1.toByte())
        }
        assertEquals(-103, exchange(badContent, 68).second.getInt(24))
        NativelyMeasurementHost.invalidateButtonContext()
        val nextSerial = exchange(contextQuery()).second.getLong(36)
        assertTrue(nextSerial > serial)
        assertEquals(-104, exchange(fitRequest()).second.getInt(24))

        val previousHost = NativelyAndroidHost.shared
        NativelyAndroidHost.shared = host
        try {
            val legacy = ByteBuffer.allocateDirect(120)
            val response = ByteBuffer.allocateDirect(120)
            val diagnostic = ByteBuffer.allocateDirect(256).order(ByteOrder.LITTLE_ENDIAN)
            val legacyLength = NativelyAndroidBridge.measureText(fitRequest(count = 2), legacy)
            val length = NativelyAndroidBridge.measureTextWithDiagnostics(
                fitRequest(count = 2), response, diagnostic)
            assertEquals(40L, legacyLength)
            assertEquals(legacyLength, length)
            fun bytes(buffer: ByteBuffer) = ByteArray(buffer.position()).also {
                buffer.duplicate().apply { flip() }.get(it)
            }
            assertArrayEquals(bytes(legacy), bytes(response))
            assertEquals(-104, diagnostic.getInt(0))
            assertEquals(0, diagnostic.getInt(4))
            assertEquals(1, diagnostic.getShort(8).toInt())
            assertEquals(0, diagnostic.getShort(10).toInt())
            val reason = ByteArray(diagnostic.getInt(12))
            diagnostic.position(16)
            diagnostic.get(reason)
            assertEquals("Android button fitting uses a different measurement context than this request.",
                String(reason, Charsets.UTF_8))

            response.clear()
            val shortDiagnostic = ByteBuffer.allocateDirect(17).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(length, NativelyAndroidBridge.measureTextWithDiagnostics(
                fitRequest(count = 2), response, shortDiagnostic))
            assertArrayEquals(bytes(legacy), bytes(response))
            assertEquals(0, shortDiagnostic.getInt(12))

            response.clear()
            diagnostic.clear()
            assertEquals(68L, NativelyAndroidBridge.measureTextWithDiagnostics(
                fitRequest(stamp = nextSerial), response, diagnostic))
            assertEquals(0, diagnostic.getInt(12))
        } finally {
            NativelyAndroidHost.shared = previousHost
        }

        val empty = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(0x4d54414e).putInt(3).putInt(0).putInt(0); flip()
        }
        assertEquals(16L, exchange(empty, 16).first)
        assertEquals(0, host.registry.size)
        assertEquals(0, host.rootView!!.childCount)
    }

    @Test
    fun styledV4PaddingReplacesManagedInsetsAndRetainsFeedback() {
        val context = RuntimeEnvironment.getApplication()
        val input = NativelyMeasurementHost.ButtonConfiguration("Continue", padding = listOf(7.0, 3.0, 13.0, 5.0))
        val button = NativelyMeasurementHost.makeConfiguredButton(context, input)
        val root = NativelyViewGroup(context)
        root.addView(button)
        val reference = referenceTextButton(context, 14.0, false)
        val density = context.resources.displayMetrics.density.toDouble()
        reference.insetTop = 0
        reference.insetBottom = 0
        reference.setPadding(ceil(7*density).toInt(), ceil(3*density).toInt(), ceil(13*density).toInt(), ceil(5*density).toInt())
        for (view in listOf(button, reference)) {
            view.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        }
        assertEquals(reference.measuredWidth, button.measuredWidth)
        assertEquals(reference.measuredHeight, button.measuredHeight)
        assertEquals(reference.paddingLeft, button.paddingLeft)
        assertEquals(reference.paddingBottom, button.paddingBottom)
        assertEquals(0, button.insetTop)
        assertEquals(0, button.insetBottom)
        val measured = NativelyMeasurementHost.fitButton(context, input)
        assertEquals(reference.measuredWidth / density, measured.first, 0.001)
        assertEquals(reference.measuredHeight / density, measured.second, 0.001)
        val background = button.background
        val animator = button.stateListAnimator
        button.isPressed = true
        NativelyMeasurementHost.applyConfiguredButton(button,
            NativelyMeasurementHost.makeConfiguredButton(context, input.copy(title = "Changed", foreground = android.graphics.Color.RED)))
        assertTrue(button.isPressed)
        assertSame(background, button.background)
        assertSame(animator, button.stateListAnimator)
        button.isEnabled = false
        assertFalse(button.isPressed)
    }

    data class TestMeasurementRequest(
        val text: String,
        val maxWidth: Double = -1.0,
        val maxHeight: Double = -1.0,
        val fontSize: Double = 14.0,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null,
        val maxLines: Int = -1,
        val textScaleFactor: Double = 1.0
    )

    data class TestMeasurementSpan(
        val start: Int,
        val end: Int,
        val fontSize: Double,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null
    )

    data class TestMeasurementRequestV2(
        val text: String,
        val maxWidth: Double = -1.0,
        val maxHeight: Double = -1.0,
        val fontSize: Double = 14.0,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null,
        val maxLines: Int = -1,
        val textScaleFactor: Double = 1.0,
        val spans: List<TestMeasurementSpan> = emptyList()
    )

    data class TestMeasurementResult(
        val width: Double,
        val height: Double,
        val baseline: Double,
        val status: Int
    )

    private fun encodeRequests(requests: List<TestMeasurementRequest>): ByteBuffer {
        val payload = ByteBuffer.allocate(65536).order(ByteOrder.LITTLE_ENDIAN)

        for (req in requests) {
            val textBytes = req.text.toByteArray(Charsets.UTF_8)
            payload.putShort(textBytes.size.toShort())
            payload.put(textBytes)

            payload.putDouble(req.fontSize)
            payload.putShort(req.fontWeight.toShort())
            payload.put(req.fontStyle.toByte())

            val familyBytes = req.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
            payload.putShort(familyBytes.size.toShort())
            payload.put(familyBytes)

            payload.putDouble(req.maxWidth)
            payload.putDouble(req.maxHeight)
            payload.putInt(req.maxLines)
            payload.putDouble(req.textScaleFactor)
        }

        val totalLen = 16 + payload.position()
        val fullBuf = ByteBuffer.allocate(totalLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x4D54414E) // 'NATM'
        fullBuf.putInt(1) // version
        fullBuf.putInt(requests.size)
        fullBuf.putInt(payload.position())

        payload.flip()
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    private fun encodeRequestsV2(requests: List<TestMeasurementRequestV2>): ByteBuffer {
        val payload = ByteBuffer.allocate(65536).order(ByteOrder.LITTLE_ENDIAN)

        for (req in requests) {
            val textBytes = req.text.toByteArray(Charsets.UTF_8)
            payload.putShort(textBytes.size.toShort())
            payload.put(textBytes)

            payload.putDouble(req.fontSize)
            payload.putShort(req.fontWeight.toShort())
            payload.put(req.fontStyle.toByte())

            val familyBytes = req.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
            payload.putShort(familyBytes.size.toShort())
            payload.put(familyBytes)

            payload.putDouble(req.maxWidth)
            payload.putDouble(req.maxHeight)
            payload.putInt(req.maxLines)
            payload.putDouble(req.textScaleFactor)

            payload.putShort(req.spans.size.toShort())
            for (span in req.spans) {
                payload.putInt(span.start)
                payload.putInt(span.end)
                payload.putDouble(span.fontSize)
                payload.putShort(span.fontWeight.toShort())
                payload.put(span.fontStyle.toByte())
                val spanFamilyBytes = span.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
                payload.putShort(spanFamilyBytes.size.toShort())
                payload.put(spanFamilyBytes)
            }
        }

        val totalLen = 16 + payload.position()
        val fullBuf = ByteBuffer.allocate(totalLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x4D54414E) // 'NATM'
        fullBuf.putInt(2) // version 2
        fullBuf.putInt(requests.size)
        fullBuf.putInt(payload.position())

        payload.flip()
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    private fun decodeResults(buf: ByteBuffer): List<TestMeasurementResult> {
        buf.order(ByteOrder.LITTLE_ENDIAN)
        val magic = buf.int
        val version = buf.int
        val count = buf.int
        val payloadLen = buf.int

        assertEquals(0x5254414E, magic) // 'NATR'
        assertTrue(version == 1 || version == 2)
        assertEquals(count * 28, payloadLen)

        val results = mutableListOf<TestMeasurementResult>()
        for (i in 0 until count) {
            val width = buf.double
            val height = buf.double
            val baseline = buf.double
            val status = buf.int
            results.add(TestMeasurementResult(width, height, baseline, status))
        }
        return results
    }

    @Test
    fun testMeasurementBasicAsciiAndProportional() {
        val requests = listOf(
            TestMeasurementRequest(text = "iiii", fontSize = 16.0),
            TestMeasurementRequest(text = "WWWW", fontSize = 16.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        println("DEBUG: results[0]=${results[0]}, results[1]=${results[1]}")
        assertEquals(2, results.size)
        assertEquals(0, results[0].status)
        assertEquals(0, results[1].status)

        // "WWWW" must be strictly wider than "iiii" on proportional font
        assertTrue(results[1].width > results[0].width)
        assertTrue(results[0].width > 0.0)
        assertTrue(results[0].height > 0.0)
    }

    @Test
    fun testMeasurementUnicodeAndEmoji() {
        val requests = listOf(
            TestMeasurementRequest(text = "Hello 🌍🚀", fontSize = 18.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 1 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 1 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(1, results.size)
        assertTrue(results[0].width > 20.0)
        assertTrue(results[0].height > 10.0)
    }

    @Test
    fun testMeasurementFontSizeScaling() {
        val requests = listOf(
            TestMeasurementRequest(text = "Scaling Text", fontSize = 12.0),
            TestMeasurementRequest(text = "Scaling Text", fontSize = 24.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        assertTrue(results[1].width > results[0].width)
        assertTrue(results[1].height > results[0].height)
    }

    @Test
    fun testMeasurementConstrainedWidth() {
        val longText = "The quick brown fox jumps over the lazy dog and runs across the field into the distant mountains."
        val requests = listOf(
            TestMeasurementRequest(text = longText, maxWidth = -1.0, fontSize = 16.0),
            TestMeasurementRequest(text = longText, maxWidth = 80.0, fontSize = 16.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        // Multi-line wrapped text must be taller and narrower than unconstrained single line
        assertTrue(results[1].width <= 80.0)
        assertTrue(results[1].height > results[0].height)
    }

    @Test
    fun testMeasurementFixedMaxLinesCapsNativeLayoutHeight() {
        val requests = listOf(
            TestMeasurementRequest(
                text = "One\nTwo\nThree",
                maxWidth = 200.0,
                fontSize = 20.0,
                maxLines = 3
            ),
            TestMeasurementRequest(
                text = "One\nTwo\nThree\nFour\nFive",
                maxWidth = 200.0,
                fontSize = 20.0,
                maxLines = 3
            ),
            TestMeasurementRequest(
                text = "One\nTwo\nThree\nFour\nFive",
                maxWidth = 200.0,
                fontSize = 20.0
            )
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + requests.size * 28)
            .order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + requests.size * 28L, bytesWritten)
        respBuf.flip()
        val results = decodeResults(respBuf)

        assertEquals(results[0].height, results[1].height, 0.01)
        assertTrue(results[1].height < results[2].height)
    }

    @Test
    fun testMeasurementDensityScalingInvariance() {
        val text = "Consistent Logical Size Across Densities"
        val densities = listOf(1.0f, 1.5f, 2.0f, 3.0f, 4.0f)
        val logicalWidths = mutableListOf<Double>()
        val logicalHeights = mutableListOf<Double>()

        for (d in densities) {
            val reqBuf = encodeRequests(listOf(TestMeasurementRequest(text = text, fontSize = 16.0)))
            val respBuf = ByteBuffer.allocate(16 + 28).order(ByteOrder.LITTLE_ENDIAN)
            val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, d)
            assertEquals(16 + 28L, bytesWritten)
            respBuf.flip()
            val result = decodeResults(respBuf).first()
            logicalWidths.add(result.width)
            logicalHeights.add(result.height)
        }

        // Verify logical coordinates are stable within rounding tolerance across densities (1x to 4x)
        val baseWidth = logicalWidths[0]
        val baseHeight = logicalHeights[0]
        for (i in 1 until densities.size) {
            val diffW = Math.abs(logicalWidths[i] - baseWidth)
            val diffH = Math.abs(logicalHeights[i] - baseHeight)
            assertTrue("Width at density ${densities[i]} ($diffW) should be close to base ($baseWidth)", diffW <= 8.0)
            assertTrue("Height at density ${densities[i]} ($diffH) should be close to base ($baseHeight)", diffH <= 5.0)
        }
    }

    @Test
    fun testMultilineMeasurementMatchesEditTextLineViewport() {
        val density = 2.0f
        for (count in listOf(1, 2, 5)) {
            val text = List(count) { "line" }.joinToString("\n")
            val request = encodeRequests(listOf(TestMeasurementRequest(
                text = text, maxWidth = 300.0, fontSize = 16.0, maxLines = 5
            )))
            val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, context, density))
            response.flip()
            val measured = decodeResults(response).single()
            val editor = android.widget.EditText(context).apply {
                setSingleLine(false)
                includeFontPadding = false
                setPadding(0, 0, 0, 0)
                setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 16 * density)
                gravity = android.view.Gravity.TOP or android.view.Gravity.START
                setText(text)
            }
            editor.measure(
                android.view.View.MeasureSpec.makeMeasureSpec(600, android.view.View.MeasureSpec.EXACTLY),
                android.view.View.MeasureSpec.makeMeasureSpec(1000, android.view.View.MeasureSpec.EXACTLY)
            )
            editor.layout(0, 0, 600, 1000)
            val nativeHeight = editor.layout.getLineBottom(count - 1) / density.toDouble()
            assertEquals("Native editor line viewport for $count lines", nativeHeight, measured.height, 1.0)
            println("MULTILINE_GEOMETRY lines=$count measured=${measured.height} native=$nativeHeight defaultOutlineSurplus=${kotlin.math.max(0.0, 56.0 - measured.height - 32.0)}")
        }
    }

    @Test
    fun testMalformedBuffers() {
        val respBuf = ByteBuffer.allocate(100).order(ByteOrder.LITTLE_ENDIAN)

        // Truncated buffer
        val truncBuf = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(-2L, NativelyMeasurementHost.measureBatch(truncBuf, respBuf, context))

        // Bad magic
        val badMagic = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        badMagic.putInt(0x12345678)
        badMagic.putInt(1)
        badMagic.putInt(0)
        badMagic.putInt(0)
        badMagic.flip()
        assertEquals(-3L, NativelyMeasurementHost.measureBatch(badMagic, respBuf, context))

        // Unsupported version
        val badVersion = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        badVersion.putInt(0x4D54414E)
        badVersion.putInt(99)
        badVersion.putInt(0)
        badVersion.putInt(0)
        badVersion.flip()
        assertEquals(-4L, NativelyMeasurementHost.measureBatch(badVersion, respBuf, context))
    }

    @Test
    fun testTextViewTextColorAndFontPropertyMutations() {
        // Step 1: Create TextView with text, color, and font
        val payload1 = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        // CREATE_NODE(1, "TextView")
        payload1.put(0x01)
        payload1.putLong(1)
        val typeBytes = "TextView".toByteArray(Charsets.UTF_8)
        payload1.putShort(typeBytes.size.toShort())
        payload1.put(typeBytes)

        // SET_PROPERTY(1, "text", "Hello Natively")
        payload1.put(0x07)
        payload1.putLong(1)
        val textProp = "text".toByteArray(Charsets.UTF_8)
        payload1.putShort(textProp.size.toShort())
        payload1.put(textProp)
        payload1.put(0x04) // STRING
        val strVal = "Hello Natively".toByteArray(Charsets.UTF_8)
        payload1.putShort(strVal.size.toShort())
        payload1.put(strVal)

        // SET_PROPERTY(1, "textColor", 0xFFFF0000)
        payload1.put(0x07)
        payload1.putLong(1)
        val colProp = "textColor".toByteArray(Charsets.UTF_8)
        payload1.putShort(colProp.size.toShort())
        payload1.put(colProp)
        payload1.put(0x07) // COLOR
        payload1.putInt(0xFFFF0000.toInt())

        // SET_PROPERTY(1, "fontSize", 20.0)
        payload1.put(0x07)
        payload1.putLong(1)
        val sizeProp = "fontSize".toByteArray(Charsets.UTF_8)
        payload1.putShort(sizeProp.size.toShort())
        payload1.put(sizeProp)
        payload1.put(0x03) // DOUBLE
        payload1.putDouble(20.0)

        // SET_PROPERTY(1, "fontWeight", 700)
        payload1.put(0x07)
        payload1.putLong(1)
        val weightProp = "fontWeight".toByteArray(Charsets.UTF_8)
        payload1.putShort(weightProp.size.toShort())
        payload1.put(weightProp)
        payload1.put(0x02) // INT64
        payload1.putLong(700L)

        val batch1 = ByteBuffer.allocate(16 + payload1.position()).order(ByteOrder.LITTLE_ENDIAN)
        batch1.put(0x4E.toByte())
        batch1.put(0x41.toByte())
        batch1.put(0x54.toByte())
        batch1.put(0x56.toByte())
        batch1.putInt(NativelyWireDecoder.ABI_VERSION)
        batch1.putInt(5) // 5 commands
        batch1.putInt(payload1.position())
        payload1.flip()
        batch1.put(payload1)
        batch1.flip()

        val res1 = host.applyMutations(batch1)
        assertEquals(NativelyWireError.OK, res1)

        val initialTextView = host.registry[1] as? TextView
        assertNotNull(initialTextView)
        assertEquals("Hello Natively", initialTextView?.text?.toString())
        assertEquals(0xFFFF0000.toInt(), initialTextView?.currentTextColor)
        assertEquals(20.0 * host.density, initialTextView?.textSize?.toDouble() ?: -1.0, 0.5)

        // Step 2: Update ONLY textColor to green (render-only property)
        val payload2 = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN)
        payload2.put(0x07)
        payload2.putLong(1)
        payload2.putShort(colProp.size.toShort())
        payload2.put(colProp)
        payload2.put(0x07) // COLOR
        payload2.putInt(0xFF00FF00.toInt())

        val batch2 = ByteBuffer.allocate(16 + payload2.position()).order(ByteOrder.LITTLE_ENDIAN)
        batch2.put(0x4E.toByte())
        batch2.put(0x41.toByte())
        batch2.put(0x54.toByte())
        batch2.put(0x56.toByte())
        batch2.putInt(NativelyWireDecoder.ABI_VERSION)
        batch2.putInt(1) // 1 command
        batch2.putInt(payload2.position())
        payload2.flip()
        batch2.put(payload2)
        batch2.flip()

        val res2 = host.applyMutations(batch2)
        assertEquals(NativelyWireError.OK, res2)

        val updatedTextView = host.registry[1] as? TextView
        assertNotNull(updatedTextView)
        // Crucial invariant: View identity preserved!
        assertSame("TextView instance MUST be preserved across color change", initialTextView, updatedTextView)
        assertEquals(0xFF00FF00.toInt(), updatedTextView?.currentTextColor)
    }

    @Test
    fun testNativeTextMeasurementWithMixedStylesVersion2() {
        // Measure mixed-style text: "Small BIG"
        // Base style: 12.0
        // Span 0: 0..5 ("Small"), fontSize 12.0
        // Span 1: 6..9 ("BIG"), fontSize 32.0, bold (700)
        val mixedRequest = TestMeasurementRequestV2(
            text = "Small BIG",
            fontSize = 12.0,
            spans = listOf(
                TestMeasurementSpan(start = 0, end = 5, fontSize = 12.0, fontWeight = 400),
                TestMeasurementSpan(start = 6, end = 9, fontSize = 32.0, fontWeight = 700)
            )
        )

        val uniformRequest = TestMeasurementRequestV2(
            text = "Small BIG",
            fontSize = 12.0,
            spans = emptyList()
        )

        val reqBuf = encodeRequestsV2(listOf(uniformRequest, mixedRequest))
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        assertEquals(0, results[0].status)
        assertEquals(0, results[1].status)

        val uniformResult = results[0]
        val mixedResult = results[1]

        // Mixed style with 32px bold font MUST be strictly wider and taller than uniform 12px text
        assertTrue(
            "Mixed style width (${mixedResult.width}) must be greater than uniform 12px width (${uniformResult.width})",
            mixedResult.width > uniformResult.width
        )
        assertTrue(
            "Mixed style height (${mixedResult.height}) must be greater than uniform 12px height (${uniformResult.height})",
            mixedResult.height > uniformResult.height
        )
    }

    @Test
    fun testNativeTextMeasurementVersion2RejectsOutOfBoundsSpan() {
        val badRequest = TestMeasurementRequestV2(
            text = "Short",
            fontSize = 14.0,
            spans = listOf(
                // Span end (10) exceeds text length (5)
                TestMeasurementSpan(start = 0, end = 10, fontSize = 20.0)
            )
        )

        val reqBuf = encodeRequestsV2(listOf(badRequest))
        val respBuf = ByteBuffer.allocate(16 + 1 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        // Semantic span violations use INVALID_PROPERTY_TYPE.
        assertEquals(-12L, bytesWritten)
    }

    @Test
    fun testNativeTextMeasurementVersion2RejectsInvalidSpanStyleFields() {
        val invalidSpans = listOf(
            TestMeasurementSpan(start = 0, end = 5, fontSize = Double.NaN),
            TestMeasurementSpan(start = 0, end = 5, fontSize = 14.0, fontWeight = 950),
            TestMeasurementSpan(start = 0, end = 5, fontSize = 14.0, fontStyle = 2)
        )

        for (span in invalidSpans) {
            val request = TestMeasurementRequestV2(
                text = "Short",
                spans = listOf(span)
            )
            val reqBuf = encodeRequestsV2(listOf(request))
            val respBuf = ByteBuffer.allocate(16 + 28).order(ByteOrder.LITTLE_ENDIAN)

            val result = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
            assertEquals(-12L, result)
        }
    }

}

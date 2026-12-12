package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.view.ContextThemeWrapper
import android.view.View
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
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
class StaticAppBarMeasurementTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()

    @Test fun retainedOverflowResolvesCurrentNativeMenuDefaults() {
        fun theme(dark: Boolean): Context {
            RuntimeEnvironment.setQualifiers(if (dark) "night" else "notnight")
            return ContextThemeWrapper(context,
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        }

        fun label(toolbar: Toolbar): android.widget.TextView {
            val row = android.view.LayoutInflater.from(toolbar.context).inflate(
                androidx.appcompat.R.layout.abc_popup_menu_item_layout, null)
            return row.findViewById(androidx.appcompat.R.id.title)
        }

        fun assertNativeMenu(bar: NativelyAppBar, current: Context, detail: String) {
            // Independent MDC construction and its actual AppCompat menu-row style.
            val reference = label(MaterialToolbar(current))
            val actual = label(bar.toolbar)
            for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                intArrayOf(-android.R.attr.state_enabled),
                intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed))) {
                assertEquals("$detail popup text state=${state.toList()}",
                    reference.textColors.getColorForState(state, 0),
                    actual.textColors.getColorForState(state, 0))
            }
        }

        for (size in 0..2) {
            for (dark in listOf(false)) {
                val current = theme(dark)
                val cold = NativelyAppBar.create(current)
                cold.configure(size, "Chats", View.LAYOUT_DIRECTION_LTR, "Current conversations")
                assertNativeMenu(cold, current, "cold size=$size dark=$dark")
            }

            val bar = NativelyAppBar.create(theme(false))
            bar.configure(size, "Chats", View.LAYOUT_DIRECTION_LTR, "Current conversations")
            val save = bar.toolbar.menu.add("Save")
            val disabled = bar.toolbar.menu.add("Disabled").setEnabled(false)
            val toolbar = bar.toolbar
            val leading = com.google.android.material.button.MaterialButton(theme(false)).apply {
                text = "Lead"
                layoutParams = android.view.ViewGroup.LayoutParams(-2, -2)
            }
            bar.setLeadingControl(leading)

            for (dark in listOf(false, true, false)) {
                val current = theme(dark)
                // Deliver the configuration to this retained View context as ActivityThread
                // does on-device; Robolectric's global qualifier helper updates only its root.
                @Suppress("DEPRECATION")
                bar.toolbar.resources.updateConfiguration(current.resources.configuration,
                    current.resources.displayMetrics)
                bar.refreshTheme(current)
                assertNativeMenu(bar, current, "retained size=$size dark=$dark")
                assertSame(toolbar, bar.toolbar)
                assertSame(save, toolbar.menu.getItem(0))
                assertSame(disabled, toolbar.menu.getItem(1))
                assertFalse(disabled.isEnabled)
                assertSame(leading, (toolbar.parent as android.view.ViewGroup).getChildAt(0))
            }
        }
    }

    @Test
    @Config(qualifiers = "night")
    fun coldDarkOverflowUsesTheNativeExpressiveMenuStyle() {
        val current = ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val native = MaterialToolbar(current)
        val bar = NativelyAppBar.create(current)
        fun colors(toolbar: Toolbar): android.content.res.ColorStateList {
            val row = android.view.LayoutInflater.from(toolbar.context).inflate(
                androidx.appcompat.R.layout.abc_popup_menu_item_layout, null)
            return row.findViewById<android.widget.TextView>(androidx.appcompat.R.id.title).textColors
        }
        assertEquals(colors(native), colors(bar.toolbar))
    }

    @Test fun collapsingAnimationUsesTheCurrentNativeThemeWithoutReplacingToolbarControls() {
        for (size in listOf(1, 2)) {
            val bar = NativelyAppBar.create(context)
            val toolbar = bar.toolbar
            val action = android.widget.Button(toolbar.context).apply { text = "Save" }
            toolbar.addView(action)
            val title = NativelyAppBar.metricTitle(context, "Expressive title", 22.0, null, 700, 255)
            bar.configure(size, title, View.LAYOUT_DIRECTION_LTR)

            for (dark in listOf(false, true, false)) {
                val theme = ContextThemeWrapper(context, if (dark)
                    com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
                    com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
                val reference = CollapsingToolbarLayout(theme, null, if (size == 1)
                    com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                    com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
                bar.refreshTheme(theme)
                val actual = bar.getChildAt(0) as CollapsingToolbarLayout

                assertEquals("size=$size dark=$dark native animation policy",
                    reference.titleCollapseMode, actual.titleCollapseMode)
                assertSame(toolbar, bar.toolbar)
                assertSame(action, toolbar.getChildAt(0))
                assertEquals(title, actual.title)
                assertEquals(CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN,
                    ((toolbar.parent as View).layoutParams as CollapsingToolbarLayout.LayoutParams).collapseMode)
            }
        }
    }

    @Test fun appBarPaintValidatesAndClearsEachNativeSurface() {
        val paint = requireNotNull(NativelyAppBarPaint.decode("[1,4279308561,4294967040,4278255360]"))
        assertEquals(0xff111111.toInt(), paint.background)
        assertEquals(0xffffff00.toInt(), paint.foreground)
        assertEquals(0xff00ff00.toInt(), paint.shadow)
        for (malformed in listOf("{}", "[1]", "[1,null,null,null]", "[2,0,null,null]",
            "[true,0,null,null]", "[1,true,null,null]", "[1,-1,null,null]",
            "[1,1.3,null,null]", "[1,4294967296,null,null]", "[1,0,null,null,0]")) {
            assertNull(malformed, NativelyAppBarPaint.decode(malformed))
        }

        val bar = NativelyAppBar.create(context)
        bar.configure(2, "Documents", View.LAYOUT_DIRECTION_LTR, "Recent")
        val retained = bar.getChildAt(0) as CollapsingToolbarLayout
        val nativeScrim = retained.contentScrim
        val nativeShadow = bar.toolbar.outlineAmbientShadowColor
        bar.applyTheme(null, paint)
        assertEquals(paint.background, bar.toolbar.backgroundTintList?.defaultColor)
        assertEquals(paint.background!! and 0xffffff,
            (retained.contentScrim as android.graphics.drawable.ColorDrawable).color and 0xffffff)
        assertEquals(paint.shadow, bar.toolbar.outlineAmbientShadowColor)

        bar.applyTheme(null, paint.copy(background = null, shadow = null))
        assertSame(retained, bar.getChildAt(0))
        assertSame(nativeScrim, retained.contentScrim)
        assertEquals(nativeShadow, bar.toolbar.outlineAmbientShadowColor)

        val subtitle = (0 until bar.toolbar.childCount).map { bar.toolbar.getChildAt(it) }
            .filterIsInstance<android.widget.TextView>().single { it.text.toString() == "Recent" }
        assertEquals(paint.foreground, subtitle.currentTextColor)
        bar.applyTheme(null, null)
        assertNotEquals(paint.foreground, subtitle.currentTextColor)
    }

    @Test fun retainedStaticBarAppliesPaintAndElevationAndRestoresNativeDefaults() {
        val bar = NativelyAppBar.create(context)
        val toolbar = bar.toolbar
        val reference = MaterialToolbar(toolbar.context)
        val stockFill = (reference.background as com.google.android.material.shape.MaterialShapeDrawable).fillColor
        val paint = NativelyAppBarPaint(0x80bde3f7.toInt(), null, 0xffff0000.toInt())
        bar.configure(0, "Library", View.LAYOUT_DIRECTION_LTR)
        assertEquals(reference.elevation, toolbar.elevation, 0f)

        bar.applyTheme(null, paint, elevationOverride = 23.5f)
        assertEquals(23.5f, bar.elevation, 0f)
        assertEquals(0f, toolbar.elevation, 0f)
        assertSame(android.view.ViewOutlineProvider.BOUNDS, bar.outlineProvider)
        assertEquals(paint.shadow, bar.outlineSpotShadowColor)
        val retained = toolbar.background as com.google.android.material.shape.MaterialShapeDrawable
        assertEquals(paint.background, retained.fillColor?.defaultColor)
        assertNull(toolbar.backgroundTintList)
        bar.refreshTheme(toolbar.context)
        assertEquals(23.5f, bar.elevation, 0f)

        bar.applyTheme(null, paint, elevationOverride = 0f)
        assertEquals(0f, bar.elevation, 0f)
        assertSame(android.view.ViewOutlineProvider.BOUNDS, bar.outlineProvider)

        bar.applyTheme(null, paint, elevationOverride = 23.5f)
        bar.applyTheme(null, appearance = null, elevationOverride = null)
        assertSame(toolbar, bar.toolbar)
        assertSame(android.view.ViewOutlineProvider.BACKGROUND, bar.outlineProvider)
        assertEquals(0f, bar.elevation, 0f)
        assertEquals(reference.elevation, toolbar.elevation, 0f)
        assertEquals(reference.outlineSpotShadowColor, bar.outlineSpotShadowColor)
        assertEquals(stockFill, retained.fillColor)

        bar.configure(2, "Library", View.LAYOUT_DIRECTION_LTR)
        bar.applyTheme(null, elevationOverride = 23.5f)
        assertEquals(0f, bar.elevation, 0f)
        assertEquals(reference.elevation, toolbar.elevation, 0f)
    }

    @Test fun retainedSubtitleUsesCurrentNativeThemeAndPreservesExplicitSpans() {
        for (size in 0..2) {
            val bar = NativelyAppBar.create(context)
            val toolbar = bar.toolbar
            val action = android.widget.Button(toolbar.context).apply { text = "Save" }
            toolbar.addView(action)
            bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, "Subtitle")
            val subtitleView = (0 until toolbar.childCount).map { toolbar.getChildAt(it) }
                .filterIsInstance<android.widget.TextView>().single { it.text.toString() == "Subtitle" }

            for (dark in listOf(false, true, false)) {
                val theme = ContextThemeWrapper(context, if (dark)
                    com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
                    com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
                // A fresh, independently configured MDC control is the native default oracle.
                val reference = MaterialToolbar(theme).apply { subtitle = "Subtitle" }
                val nativeSubtitle = (0 until reference.childCount).map { reference.getChildAt(it) }
                    .filterIsInstance<android.widget.TextView>().single()
                bar.refreshTheme(theme)
                for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                    intArrayOf(-android.R.attr.state_enabled),
                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed))) {
                    assertEquals("size=$size dark=$dark subtitle default",
                        nativeSubtitle.textColors.getColorForState(state, 0),
                        subtitleView.textColors.getColorForState(state, 0))
                }
                assertEquals(nativeSubtitle.textSize, subtitleView.textSize, 0.001f)
                assertEquals(nativeSubtitle.typeface, subtitleView.typeface)
                assertSame(toolbar, bar.toolbar)
                assertTrue((0 until toolbar.childCount).any { toolbar.getChildAt(it) === subtitleView })
                assertSame(action, toolbar.getChildAt(0))

                val styled = android.text.SpannableString("Subtitle").apply {
                    setSpan(android.text.style.ForegroundColorSpan(0xffc00080.toInt()), 0, length, 33)
                    setSpan(android.text.style.AbsoluteSizeSpan(22, true), 0, length, 33)
                }
                bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, styled)
                bar.refreshTheme(theme)
                val paint = android.text.TextPaint().apply { color = subtitleView.currentTextColor }
                (subtitleView.text as android.text.Spanned).getSpans(0, styled.length,
                    android.text.style.CharacterStyle::class.java).forEach { it.updateDrawState(paint) }
                assertEquals(0xffc00080.toInt(), paint.color)
                bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, "Subtitle")
                assertFalse(subtitleView.text is android.text.Spanned &&
                    (subtitleView.text as android.text.Spanned).getSpans(0, 8,
                        android.text.style.ForegroundColorSpan::class.java).isNotEmpty())
                assertEquals(nativeSubtitle.currentTextColor, subtitleView.currentTextColor)
                bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR)
                bar.refreshTheme(theme)
                bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, "Subtitle")
                assertEquals("restored after absence", nativeSubtitle.currentTextColor, subtitleView.currentTextColor)
            }
        }
    }

    @Test fun expandedSubtitleReplacesAndClearsStylingWithoutChangingTextOrIdentity() {
        for (size in listOf(1, 2)) {
            val bar = NativelyAppBar.create(context)
            bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, "Subtitle")
            val container = bar.getChildAt(0) as CollapsingToolbarLayout
            val toolbar = bar.toolbar

            // A fresh MDC layout receives the requested content once; it cannot
            // retain spans from an earlier request with the same characters.
            val requests = listOf(
                android.text.SpannableString("Subtitle").apply {
                    setSpan(android.text.style.ForegroundColorSpan(0xffc00080.toInt()), 0, length, 33)
                },
                android.text.SpannableString("Subtitle").apply {
                    setSpan(android.text.style.AbsoluteSizeSpan(18, true), 0, length, 33)
                },
                "Subtitle"
            )
            repeat(2) {
                for (request in requests) {
                    val reference = CollapsingToolbarLayout(bar.context, null, if (size == 1)
                        com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                        com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle).apply {
                        subtitle = request
                    }
                    bar.configure(size, "Documents", View.LAYOUT_DIRECTION_LTR, request)
                    assertEquals("size=$size current subtitle and spans", reference.subtitle, container.subtitle)
                    assertSame(container, bar.getChildAt(0))
                    assertSame(toolbar, bar.toolbar)
                }
            }
        }
    }

    @Test fun partialTitleTypographyRetainsTheCurrentNativeTypeface() {
        val nativeFaces = listOf(
            android.graphics.Typeface.create("monospace", android.graphics.Typeface.BOLD_ITALIC),
            android.graphics.Typeface.create("serif", android.graphics.Typeface.NORMAL)
        )
        for (native in nativeFaces) {
            val weightOnly = NativelyAppBar.metricTitle(context, "Title", 0.0, null, 500, 255)
            val paint = android.text.TextPaint().apply { typeface = native }
            weightOnly.getSpans(0, weightOnly.length, android.text.style.MetricAffectingSpan::class.java)
                .forEach { it.updateMeasureState(paint) }
            assertEquals(android.graphics.Typeface.create(native, 500, native.isItalic), paint.typeface)

            val familyOnly = NativelyAppBar.metricTitle(context, "Title", 0.0, "sans-serif", 0, 255)
            paint.typeface = native
            familyOnly.getSpans(0, familyOnly.length, android.text.style.MetricAffectingSpan::class.java)
                .forEach { it.updateDrawState(paint) }
            assertEquals(android.graphics.Typeface.create(
                android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.NORMAL),
                native.weight, native.isItalic), paint.typeface)
        }
    }

    // Independent wire writer follows FFI_ABI's v12 table, not the production codec.
    private fun request(width: Double, size: Int, scale: Double, rtl: Boolean,
                        serialDelta: Long = 0, mixed: Boolean = false, styled: Boolean = false, subtitle: String? = null,
                        compact: Int = 0, expanded: Int = 0, search: ByteArray? = null, placement: Int? = null, entry: Int? = null,
                        titleText: String = "A long expressive title"): ByteBuffer {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val resource = c.resource.toByteArray(); val locale = c.locale.toByteArray()
        val title = titleText.toByteArray()
        val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        val v15 = subtitle != null || compact != 0 || expanded != 0 || search != null
        b.putInt(0x4d54414e).putInt(if (entry != null) 18 else if (placement != null) 17 else if (search != null) 16 else if (v15) 15 else 12).putInt(1).putInt(0)
        b.putInt(0).putShort(3).putShort(0).putLong(c.serial + serialDelta).putDouble(c.density)
        b.putShort(resource.size.toShort()).putShort(locale.size.toShort()).put(resource).put(locale)
        b.putDouble(width).put(size.toByte()).put(if (rtl) 0 else 1).put(1).put(if (mixed) 3 else 0)
        b.putDouble(scale).putShort(title.size.toShort()).putShort(0).put(title)
        b.putDouble(if (styled) 30.0 else 0.0).putShort(if (styled) 700 else 0)
            .put(if (styled) 1 else 255.toByte()).put(0)
        val nested = if (mixed) nestedButton(rtl, scale, v15) else byteArrayOf()
        b.putInt(nested.size).put(nested).putInt(if (mixed) 1 else 0)
        if (mixed) b.put(1).put(0).put(0).put(0).put(nested)
        if (v15) {
            val text = (subtitle ?: "").toByteArray()
            b.putInt(20 + text.size).put(compact.toByte()).put(expanded.toByte())
                .put(if (subtitle == null) 0 else 1).put(0)
                .putShort(text.size.toShort()).putShort(0).put(text)
                .putDouble(0.0).putShort(0).put(255.toByte()).put(0)
        }
        if (search != null) b.putInt(search.size).put(search)
        if (placement != null || entry != null) b.put((placement ?: 0).toByte())
        if (entry != null) b.put(entry.toByte())
        val length = b.position()
        b.putInt(12, length - 16).putInt(16, length - 16)
        b.flip(); return b
    }


    @Test fun v28PaddingFollowsSearchAndSubtreeRecords() {
        val search = "01000400000046696e6400".chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        fun input(start: Double, end: Double, trailing: Boolean = false): ByteBuffer {
            val prior = request(320.0, 3, 1.0, false, mixed = true,
                search = search, placement = 0, entry = 1)
            return ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN).apply {
                put(prior)
                putInt(4).putShort(2).putShort(0) // v21 empty subtree section
                putDouble(start).putDouble(end)
                if (trailing) put(0)
                putInt(4, 28).putInt(12, position() - 16).putInt(16, position() - 16)
                flip()
            }
        }
        fun measure(record: ByteBuffer): Long {
            val result = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            return NativelyMeasurementHost.measureBatch(record, result, context)
        }
        assertEquals(68L, measure(input(12.0, -1.0)))
        assertEquals(68L, measure(input(-1.0, 0.0)))
        assertEquals(-103L, measure(input(Double.NaN, 0.0)))
        assertEquals(-5L, measure(input(12.0, 18.0, trailing = true)))
    }

    @Test fun v29CompactSpacingChangesNativeFitAndRejectsIncompleteInsets() {
        val search = "01000400000046696e6400".chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        fun input(size: Int, title: Double, top: Double, end: Double, bottom: Double): ByteBuffer {
            val prior = request(320.0, size, 1.0, false, mixed = true,
                search = search, placement = 0, entry = 1)
            return ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN).apply {
                put(prior)
                putInt(4).putShort(2).putShort(0)
                putDouble(-1.0).putDouble(-1.0)
                putDouble(title).putDouble(8.0).putDouble(top).putDouble(end).putDouble(bottom)
                putInt(4, 29).putInt(12, position() - 16).putInt(16, position() - 16)
                flip()
            }
        }
        val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(68L, NativelyMeasurementHost.measureBatch(input(0, 0.0, 0.0, 0.0, 0.0), output, context))
        val baseline = output.getDouble(36)
        output.clear()
        assertEquals(68L, NativelyMeasurementHost.measureBatch(input(0, 26.0, 30.0, 15.0, 20.0), output, context))
        assertTrue(output.getDouble(36) > baseline)
        output.clear()
        assertEquals(-103L, NativelyMeasurementHost.measureBatch(input(0, 26.0, -1.0, 15.0, 7.0), output, context))
        assertEquals(-103L, NativelyMeasurementHost.measureBatch(input(2, 26.0, 3.0, 15.0, 7.0), output, context))
    }

    @Test fun v18EntryHasExactOuterFramingAndPreservesNestedButtons() {
        val record = "01000400000046696e6400".chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        for (entry in 0..3) for (placement in 0..1) for (mixed in listOf(false, true)) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(request(600.0, 0, 1.0, false,
                mixed = mixed, search = record, placement = placement, entry = entry), output, context))
            assertEquals(18, output.getInt(4))
            assertTrue(output.getDouble(36) > 0)
        }
        for (invalid in listOf(
            request(600.0, 0, 1.0, false, search = record, entry = 4),
            request(600.0, 0, 1.0, false, search = byteArrayOf(), entry = 1),
            request(600.0, 0, 1.0, false, search = record, entry = 1).apply { limit(limit() - 1) },
            request(600.0, 0, 1.0, false, search = record, entry = 1).apply { val end = limit(); limit(end + 1); put(end, 0) }
        )) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(invalid, output, context) < 0)
            assertEquals(0, output.position())
        }
    }

    @Test fun v17PlacementIsOneOuterByteAndMalformedInputHasNoPartialResults() {
        val record = "01000400000046696e6400".chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        for (size in 0..3) for (mixed in listOf(false, true)) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(
                request(600.0, size, 1.0, false, mixed = mixed, search = record, placement = 1), output, context))
            assertEquals(17, output.getInt(4))
            assertTrue(output.getDouble(36) > 0)
        }
        for (invalid in listOf(
            request(600.0, 0, 1.0, false, search = record, placement = 2),
            request(600.0, 0, 1.0, false, search = byteArrayOf(), placement = 1),
            request(600.0, 0, 1.0, false, search = record, placement = 1).apply { limit(limit() - 1) }
        )) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(invalid, output, context) < 0)
            assertEquals(0, output.position())
        }
    }

    @Test fun v16SearchUsesExactRevisionFramingWithAndWithoutHostedButtons() {
        // Independent byte fixture: revision 1, hint Find, every optional editor
        // field (ARGB ff112233, serif, 18 sp, weight 700, italic).
        val record = "01000400000046696e641f332211ff0500000073657269660000000000003240bc0201"
            .chunked(2).map { it.toInt(16).toByte() }.toByteArray()
        for (mixed in listOf(false, true)) for (search in listOf(byteArrayOf(), record)) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(
                request(600.0, 1, 1.0, false, mixed = mixed, search = search), output, context))
            assertEquals(16, output.getInt(4))
            assertTrue(output.getDouble(36) > 0)
        }
        val invalid = listOf(
            record.copyOf().apply { this[0] = 2 }, // unknown revision
            record.copyOf().apply { this[10] = 32 }, // unknown presence bit
            record.copyOf(record.size - 1), // absent final style byte
            record + byteArrayOf(0), // trailing data
            record.copyOf().apply { this[2] = 0x7f; this[3] = 0x7f }, // hint exceeds record
            record.copyOf().apply { this[lastIndex] = 2 } // invalid italic enum
        )
        for (search in invalid) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue("malformed search must reject the whole batch", NativelyMeasurementHost.measureBatch(
                request(600.0, 1, 1.0, false, search = search), output, context) < 0)
            assertEquals("no partial result", 0, output.position())
        }
    }

    private fun nestedButton(rtl: Boolean, scale: Double, v14: Boolean = false): ByteArray {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val b = ByteBuffer.allocate(2048).order(ByteOrder.LITTLE_ENDIAN)
        fun string(v: String) { val bytes = v.toByteArray(); b.putShort(bytes.size.toShort()).put(bytes) }
        b.putInt(0).putShort(1).putShort(0).putShort(1).putShort(1).putInt(3).putLong(c.serial)
        string(c.resource); string(c.locale); b.putDouble(c.density)
        string("Save"); string("")
        b.putDouble(14.0).putShort(400).put(0).put(if (rtl) 0 else 1).put(0).put(0).putShort(0)
        // Fixed 120x50 clamped to max90x60/min70x40 by the Dart resolver.
        b.putDouble(scale).putDouble(90.0).putDouble(90.0).putDouble(50.0).putDouble(50.0)
        b.put(1).put(0).put(0).put(0)
        b.putInt(0); repeat(4) { b.putDouble(0.0) }
        b.putInt(0).putShort(0).putShort(0).putInt(0).putDouble(0.0).putDouble(0.0)
            .putInt(0).putShort(0).putShort(0).putInt(0)
        if (v14) {
            // v14 extends the established button record with one icon scale.
            b.putDouble(1.0)
        }
        b.putInt(0, b.position())
        return b.array().copyOf(b.position())
    }

    // Plain MDC composition: no Natively factory, title resolver or measurement helper.
    private fun reference(width: Double, size: Int, scale: Double, rtl: Boolean, mixed: Boolean = false, styled: Boolean = false, subtitle: String? = null, compact: Int = 0, expanded: Int = 0,
                          titleText: String = "A long expressive title", titleRtl: Boolean? = null): Double {
        val configuration = Configuration(context.resources.configuration).apply {
            fontScale = scale.toFloat()
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or Configuration.UI_MODE_NIGHT_NO
        }
        val themed = ContextThemeWrapper(context.createConfigurationContext(configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val attributes = org.robolectric.Robolectric.buildAttributeSet()
            .addAttribute(com.google.android.material.R.attr.toolbarId, "@android:id/widget_frame")
            .build()
        val bar = CollapsingToolbarLayout(themed, attributes, if (size == 1)
            com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
            com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
        val toolbar = MaterialToolbar(themed).apply { id = android.R.id.widget_frame }
        val row = android.widget.LinearLayout(themed).apply {
            orientation = android.widget.LinearLayout.HORIZONTAL
            gravity = android.view.Gravity.CENTER_VERTICAL
            addView(toolbar, android.widget.LinearLayout.LayoutParams(0, -2, 1f))
        }
        val rowHeight = themed.resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)
        if (size == 1 || size == 2) {
            row.minimumHeight = rowHeight
            bar.addView(row, CollapsingToolbarLayout.LayoutParams(-1, -2).apply {
                collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
            })
        }
        if (mixed) {
            fun button() = com.google.android.material.button.MaterialButton(themed, null,
                androidx.appcompat.R.attr.borderlessButtonStyle).apply {
                text = "Save"; textSize = 14f * scale.toFloat()
                layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                val d = resources.displayMetrics.density
                layoutParams = Toolbar.LayoutParams(kotlin.math.ceil(90*d).toInt(), kotlin.math.ceil(50*d).toInt())
            }
            val leading = button()
            row.addView(leading, 0, android.widget.LinearLayout.LayoutParams(
                leading.layoutParams.width, leading.layoutParams.height))
            toolbar.menu.add("Save").apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
                actionView = button()
            }
        }
        // An explicit title direction isolates the text inside the bar's
        // direction, exactly as the mounted host wraps it (applyAppBarTitle).
        val text = if (titleRtl == null) titleText else androidx.core.text.BidiFormatter.getInstance(rtl)
            .unicodeWrap(titleText, if (titleRtl) androidx.core.text.TextDirectionHeuristicsCompat.RTL
                else androidx.core.text.TextDirectionHeuristicsCompat.LTR)
        val title = android.text.SpannableString(text)
        if (styled) {
            title.setSpan(android.text.style.AbsoluteSizeSpan(
                kotlin.math.ceil(30 * themed.resources.displayMetrics.density).toInt()),
                0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            title.setSpan(android.text.style.StyleSpan(android.graphics.Typeface.BOLD_ITALIC),
                0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        if (size == 1 || size == 2) bar.title = title
        toolbar.title = title
        toolbar.subtitle = subtitle
        if (size == 1 || size == 2) bar.subtitle = subtitle
        if (compact != 0) {
            toolbar.isTitleCentered = compact == 2
            toolbar.isSubtitleCentered = compact == 2
            bar.collapsedTitleGravity = android.view.Gravity.CENTER_VERTICAL or
                if (compact == 2) android.view.Gravity.CENTER_HORIZONTAL else android.view.Gravity.START
        }
        if (expanded != 0) bar.expandedTitleGravity =
            (bar.expandedTitleGravity and android.view.Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK.inv()) or
                if (expanded == 2) android.view.Gravity.CENTER_HORIZONTAL else android.view.Gravity.START
        bar.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        toolbar.layoutDirection = bar.layoutDirection
        row.layoutDirection = bar.layoutDirection
        val density = themed.resources.displayMetrics.density
        val measured: View = if (size == 0 || size == 3) row else bar
        measured.measure(View.MeasureSpec.makeMeasureSpec(kotlin.math.ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        assertNull(measured.parent)
        return measured.measuredHeight / density.toDouble()
    }

    @Test fun collapsingEnvelopeLetsMdcMeasureItsNaturalExpandedHeight() {
        for (size in listOf(1, 2)) for (width in listOf(260.0, 600.0)) for (scale in listOf(1.0, 2.0)) {
            val configuration = Configuration(context.resources.configuration).apply { fontScale = scale.toFloat() }
            val scaled = ContextThemeWrapper(context.createConfigurationContext(configuration),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val bar = NativelyAppBar.create(scaled)
            bar.configure(size, "A long expressive title", View.LAYOUT_DIRECTION_LTR)
            val host = com.google.android.material.appbar.AppBarLayout(scaled)
            bar.mountCollapsing(host)
            val density = scaled.resources.displayMetrics.density
            host.measure(View.MeasureSpec.makeMeasureSpec(kotlin.math.ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            val natural = reference(width, size, scale, false) * density
            assertEquals("size=$size width=$width scale=$scale: native content fitting, not its minimum token",
                natural, host.measuredHeight.toDouble(), 0.001)
        }
    }

    @Test fun staticHeightsMatchIndependentNativeComponentsWithoutSystemInsets() {
        for (width in listOf(260.0, 600.0)) for (size in 0..3)
            for (scale in listOf(1.0, 2.0)) for (rtl in listOf(false, true)) {
                val input = request(width, size, scale, rtl)
                val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                assertEquals("$width/$size/$scale/$rtl", 68L,
                    NativelyMeasurementHost.measureBatch(input, output, context))
                assertEquals(12, output.getInt(4))
                assertEquals(reference(width, size, scale, rtl), output.getDouble(36), 0.001)
                assertTrue(output.getDouble(36) > 0)
                println("INTRINSIC width=$width size=$size scale=$scale rtl=$rtl height=${output.getDouble(36)}")
            }
    }

    @Test fun mixedConstrainedControlsMatchIndependentMdc() {
        for (width in listOf(260.0, 600.0)) for (size in 0..3)
            for (scale in listOf(1.0, 2.0)) for (rtl in listOf(false, true)) {
                val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                assertEquals(68L, NativelyMeasurementHost.measureBatch(
                    request(width, size, scale, rtl, mixed = true), output, context))
                assertEquals(reference(width, size, scale, rtl, mixed = true), output.getDouble(36), 0.001)
            }
    }

    @Test fun explicitTypographyMatchesIndependentNativeTitleSpans() {
        for (width in listOf(260.0, 600.0)) for (size in 0..3) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(
                request(width, size, 1.0, true, styled = true), output, context))
            assertEquals(reference(width, size, 1.0, true, styled = true), output.getDouble(36), 0.001)
        }
    }

    @Test fun malformedSecondRecordAndNestedBoundsAreAtomic() {
        val first = request(260.0, 1, 1.0, false)
        val stale = request(260.0, 2, 1.0, false, serialDelta = 1)
        val b = ByteBuffer.allocate(first.limit() + stale.limit() - 16).order(ByteOrder.LITTLE_ENDIAN)
        b.put(first).put(stale.apply { position(16) })
        b.putInt(8, 2).putInt(12, b.position() - 16); b.flip()
        val output = ByteBuffer.allocate(2048).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(-104L, NativelyMeasurementHost.measureBatch(b, output, context))
        assertEquals(0, output.position())
        val mixed = request(260.0, 2, 1.0, false, mixed = true)
        val nestedOffset = (24 until mixed.limit() - 12).first {
            mixed.getShort(it + 4).toInt() == 1 && mixed.getShort(it + 6).toInt() == 0 &&
                mixed.getShort(it + 8).toInt() == 1 && mixed.getShort(it + 10).toInt() == 1
        }
        mixed.putInt(nestedOffset, 1048577)
        assertTrue(NativelyMeasurementHost.measureBatch(mixed, output, context) < 0)
        assertEquals(0, output.position())
    }

    @Test fun subtitleAndAlignmentClearToNativeDefaultsOnRetainedToolbar() {
        val bar = NativelyAppBar.create(context)
        val toolbar = bar.toolbar as MaterialToolbar
        val native = MaterialToolbar(bar.context)
        for (size in listOf(0, 1, 2)) {
            bar.configure(size, "Title", View.LAYOUT_DIRECTION_RTL, "Subtitle", 2, 1)
            assertSame(toolbar, bar.toolbar)
            assertEquals("Subtitle", toolbar.subtitle.toString())
            assertTrue(toolbar.isTitleCentered)
            assertTrue(toolbar.isSubtitleCentered)
            if (size != 0) {
                val container = bar.getChildAt(0) as CollapsingToolbarLayout
                assertEquals("Subtitle", container.subtitle.toString())
                assertEquals(android.view.Gravity.START,
                    container.expandedTitleGravity and android.view.Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK)
            }
            bar.configure(size, "Changed", View.LAYOUT_DIRECTION_LTR)
            assertSame(toolbar, bar.toolbar)
            assertNull(toolbar.subtitle)
            assertEquals(native.isTitleCentered, toolbar.isTitleCentered)
            assertEquals(native.isSubtitleCentered, toolbar.isSubtitleCentered)
            if (size != 0) {
                val container = bar.getChildAt(0) as CollapsingToolbarLayout
                val reference = CollapsingToolbarLayout(bar.context, null, if (size == 1)
                    com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                    com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
                assertNull(container.subtitle)
                assertEquals(reference.collapsedTitleGravity, container.collapsedTitleGravity)
                assertEquals(reference.expandedTitleGravity, container.expandedTitleGravity)
            }
        }
    }

    @Test fun subtitleFittingMatchesIndependentNativeComponents() {
        for (size in 0..3) for (width in listOf(260.0, 600.0))
            for (scale in listOf(1.0, 2.0)) for (rtl in listOf(false, true)) {
                val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                assertEquals(68L, NativelyMeasurementHost.measureBatch(
                    request(width, size, scale, rtl, mixed = true, subtitle = "Subtitle", compact = 2, expanded = 1),
                    output, context))
                assertEquals(reference(width, size, scale, rtl, mixed = true, subtitle = "Subtitle", compact = 2, expanded = 1),
                    output.getDouble(36), 0.001)
            }
    }

    /**
     * The measurement record carries no title direction: static measurement
     * lays out the plain title, while the mounted bar isolates an explicit
     * title direction with BidiFormatter. Measured through the production
     * path, the plain title fits to the same height as independent MDC bars
     * holding the wrapped title, including mixed-script text, explicit
     * typography, subtitles, hosted controls and every bar size.
     */
    @Test fun explicitTitleDirectionNeedsNoMeasurementField() {
        // Bounded by Robolectric heap; the wider width/scale/script matrix is
        // AppBarTitleDirectionMeasurementTest's independent MDC comparison.
        val titles = listOf("A long title with 12,345 items and المزيد من النص العربي هنا")
        var cases = 0
        for (size in 0..3) for (width in listOf(180.0)) for (scale in listOf(1.0, 2.0))
            for (rtl in listOf(false, true)) for (text in titles)
                for ((mixed, styled, subtitle) in listOf(Triple(false, false, null), Triple(true, true, "3 unread chats"))) {
                    val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(68L, NativelyMeasurementHost.measureBatch(request(width, size, scale, rtl,
                        mixed = mixed, styled = styled, subtitle = subtitle, titleText = text), output, context))
                    val measured = output.getDouble(36)
                    for (titleRtl in listOf(true, false)) {
                        cases++
                        assertEquals("size=$size width=$width scale=$scale rtl=$rtl mixed=$mixed styled=$styled " +
                            "subtitle=$subtitle titleRtl=$titleRtl text=${text.take(10)}",
                            reference(width, size, scale, rtl, mixed, styled, subtitle, titleText = text, titleRtl = titleRtl),
                            measured, 0.001)
                    }
                }
        println("TITLEDIR production-measurement cases=$cases")
    }

    @Test fun v15FramingAndNestedVersionAreExplicitAndAtomic() {
        for (mixed in listOf(false, true)) {
            val input = request(320.0, 1, 1.0, false, mixed = mixed, subtitle = "Subtitle", compact = 2)
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals("mixed=$mixed", 68L, NativelyMeasurementHost.measureBatch(input, output, context))
            assertEquals(15, output.getInt(4))
            assertTrue(output.getDouble(36) > 0)
        }
        for (change in listOf<(ByteBuffer) -> Unit>(
            { it.putInt(it.limit() - 32, 99) }, // extension length
            { it.put(it.limit() - 28, 3) }, // alignment
            { it.put(it.limit() - 26, 0) }, // absent with nonempty text
            { it.put(it.limit() - 25, 3) }, // direction
            { it.put(it.limit() - 1, 1) } // reserved
        )) {
            // Eight-byte subtitle means 32 extension bytes including its length.
            val input = request(320.0, 1, 1.0, false, subtitle = "Subtitle")
            change(input)
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(input, output, context) < 0)
            assertEquals(0, output.position())
        }
    }

    @Test fun v19SubtreeExtensionUsesExactFramingAndRejectsInvalidGeometryAtomically() {
        fun composed(): ByteBuffer {
            val prefix = request(260.0, 0, 1.0, false, search = byteArrayOf(), placement = 0,
                entry = 0, titleText = "")
            val bytes = ByteArray(prefix.remaining()).also { prefix.get(it) }
            val input = ByteBuffer.allocate(bytes.size + 48).order(ByteOrder.LITTLE_ENDIAN)
            input.put(bytes).putInt(44).putShort(1).putShort(2)
                .put(0).put(0).putShort(0).putDouble(32.0).putDouble(32.0)
                .put(1).put(0).putShort(0).putDouble(200.0).putDouble(40.0)
            input.putInt(4, 19).putInt(12, input.position() - 16).putInt(16, input.position() - 16)
            input.flip()
            return input
        }
        val valid = composed()
        val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(68L, NativelyMeasurementHost.measureBatch(valid, output, context))
        assertEquals(19, output.getInt(4))
        assertEquals(260.0, output.getDouble(28), 0.001)
        assertTrue(output.getDouble(36) > 0)
        for (mutate in listOf<(ByteBuffer) -> Unit>(
            { it.putInt(it.limit() - 48, 45) },
            { it.putShort(it.limit() - 44, 2) },
            { it.put(it.limit() - 40, 3) },
            { it.put(it.limit() - 39, 1) }, // Button leading requires a button record.
            { it.putDouble(it.limit() - 36, Double.NaN) },
            { it.putDouble(it.limit() - 28, -1.0) },
            { it.put(it.limit() - 20, 0) } // Duplicate role/index.
        )) {
            val input = composed().also(mutate)
            val rejected = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(input, rejected, context) < 0)
            assertEquals(0, rejected.position())
        }
    }

    @Test fun malformedAndStaleRequestsNeverPublishPartialResults() {
        val variants = listOf(
            request(260.0, 1, 1.0, false, serialDelta = 1),
            request(260.0, 1, 1.0, false).apply { putInt(16, 1048577) },
            request(260.0, 1, 1.0, false).apply { putInt(12, remaining() - 17) },
            request(260.0, 1, 1.0, false).apply { putInt(4, 15) }
        )
        for (input in variants) {
            val output = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue(NativelyMeasurementHost.measureBatch(input, output, context) < 0)
            assertEquals(0, output.position())
        }
    }
}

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
                    (toolbar.layoutParams as CollapsingToolbarLayout.LayoutParams).collapseMode)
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
                        serialDelta: Long = 0, mixed: Boolean = false, styled: Boolean = false): ByteBuffer {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val resource = c.resource.toByteArray(); val locale = c.locale.toByteArray()
        val title = "A long expressive title".toByteArray()
        val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        b.putInt(0x4d54414e).putInt(12).putInt(1).putInt(0)
        b.putInt(0).putShort(3).putShort(0).putLong(c.serial + serialDelta).putDouble(c.density)
        b.putShort(resource.size.toShort()).putShort(locale.size.toShort()).put(resource).put(locale)
        b.putDouble(width).put(size.toByte()).put(if (rtl) 0 else 1).put(1).put(if (mixed) 3 else 0)
        b.putDouble(scale).putShort(title.size.toShort()).putShort(0).put(title)
        b.putDouble(if (styled) 30.0 else 0.0).putShort(if (styled) 700 else 0)
            .put(if (styled) 1 else 255.toByte()).put(0)
        val nested = if (mixed) nestedButton(rtl, scale) else byteArrayOf()
        b.putInt(nested.size).put(nested).putInt(if (mixed) 1 else 0)
        if (mixed) b.put(1).put(0).put(0).put(0).put(nested)
        val length = b.position()
        b.putInt(12, length - 16).putInt(16, length - 16)
        b.flip(); return b
    }

    private fun nestedButton(rtl: Boolean, scale: Double): ByteArray {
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
        b.putInt(0, b.position())
        return b.array().copyOf(b.position())
    }

    // Plain MDC composition: no Natively factory, title resolver or measurement helper.
    private fun reference(width: Double, size: Int, scale: Double, rtl: Boolean, mixed: Boolean = false, styled: Boolean = false): Double {
        val configuration = Configuration(context.resources.configuration).apply {
            fontScale = scale.toFloat()
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or Configuration.UI_MODE_NIGHT_NO
        }
        val themed = ContextThemeWrapper(context.createConfigurationContext(configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val bar = CollapsingToolbarLayout(themed, null, if (size == 1)
            com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
            com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
        val toolbar = MaterialToolbar(themed)
        val rowHeight = themed.resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)
        if (size == 1 || size == 2) bar.addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1, rowHeight).apply {
            collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
        })
        if (mixed) {
            fun button() = com.google.android.material.button.MaterialButton(themed, null,
                androidx.appcompat.R.attr.borderlessButtonStyle).apply {
                text = "Save"; textSize = 14f * scale.toFloat()
                layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                val d = resources.displayMetrics.density
                layoutParams = Toolbar.LayoutParams(kotlin.math.ceil(90*d).toInt(), kotlin.math.ceil(50*d).toInt())
            }
            toolbar.addView(button())
            toolbar.menu.add("Save").apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
                actionView = button()
            }
        }
        val title = android.text.SpannableString("A long expressive title")
        if (styled) {
            title.setSpan(android.text.style.AbsoluteSizeSpan(
                kotlin.math.ceil(30 * themed.resources.displayMetrics.density).toInt()),
                0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            title.setSpan(android.text.style.StyleSpan(android.graphics.Typeface.BOLD_ITALIC),
                0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        if (size == 1 || size == 2) bar.title = title
        toolbar.title = title
        bar.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        toolbar.layoutDirection = bar.layoutDirection
        val density = themed.resources.displayMetrics.density
        val measured: View = if (size == 0 || size == 3) toolbar else bar
        measured.measure(View.MeasureSpec.makeMeasureSpec(kotlin.math.ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
            if (size == 3) View.MeasureSpec.makeMeasureSpec(rowHeight, View.MeasureSpec.EXACTLY)
            else View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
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

package com.natively.android

import android.content.res.Configuration
import android.view.ContextThemeWrapper
import android.view.View
import androidx.core.text.BidiFormatter
import androidx.core.text.TextDirectionHeuristicsCompat
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * Independent MDC evidence for title-direction measurement: a mounted title with
 * an explicit direction is BidiFormatter-wrapped inside the bar direction, while
 * static measurement lays out the plain title. This lays out real MaterialToolbar
 * and CollapsingToolbarLayout bars (native text metrics) both ways and compares
 * the fitted height, which is the static measurement result.
 */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarTitleDirectionMeasurementTest {
    private val titles = listOf(
        "Chats 123 — مرحبا، كيف الحال؟ (42)",
        "שלום, world! 2026-11-01: אחת, two",
        "A long expressive title with 12,345 items and المزيد من النص العربي هنا",
    )

    private fun height(size: Int, rtl: Boolean, title: CharSequence, width: Double, scale: Double): Int {
        val context = RuntimeEnvironment.getApplication()
        val configuration = Configuration(context.resources.configuration).apply { fontScale = scale.toFloat() }
        val themed = ContextThemeWrapper(context.createConfigurationContext(configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val toolbar = MaterialToolbar(themed)
        val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        val measured: View = if (size == 0) toolbar else {
            val bar = CollapsingToolbarLayout(themed, null, if (size == 1)
                com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
            val row = themed.resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)
            bar.addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1, row).apply {
                collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
            })
            bar.title = title
            bar.layoutDirection = direction
            bar
        }
        toolbar.title = title
        toolbar.layoutDirection = direction
        val density = themed.resources.displayMetrics.density
        measured.measure(View.MeasureSpec.makeMeasureSpec(kotlin.math.ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        return measured.measuredHeight
    }

    @Test
    fun explicitTitleDirectionWrapDoesNotChangeFittedHeight() {
        val differences = mutableListOf<String>()
        var cases = 0
        for (size in 0..2) for (rtl in listOf(true, false)) for (text in titles)
            for (width in listOf(120.0, 200.0, 360.0)) for (scale in listOf(1.0, 2.0)) {
                // The explicit title direction opposes the bar direction.
                val wrapped = BidiFormatter.getInstance(rtl).unicodeWrap(text,
                    if (rtl) TextDirectionHeuristicsCompat.LTR else TextDirectionHeuristicsCompat.RTL)
                val plain = height(size, rtl, text, width, scale)
                val mounted = height(size, rtl, wrapped, width, scale)
                cases++
                if (plain != mounted) differences += "size=$size rtl=$rtl width=$width scale=$scale " +
                    "plain=$plain wrapped=$mounted text=${text.take(12)}"
            }
        println("TITLEDIR cases=$cases differences=${differences.size}")
        differences.forEach { println("TITLEDIR $it") }
        assertEquals(differences.joinToString("\n"), 0, differences.size)
    }
}

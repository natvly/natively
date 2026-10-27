package com.natively.android

import android.content.Intent
import android.view.ContextThemeWrapper
import android.view.View
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Disposable measurement comparison using only public MDC APIs. */
class ExpressiveAppBarProbe {
    @Test fun compareNativeExpandedMeasurement() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        instrumentation.runOnMainSync {
            val context = ContextThemeWrapper(activity, com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val density = context.resources.displayMetrics.density
            val root = FrameLayout(activity)
            activity.setContentView(root)
            for ((size, attribute, dimension) in listOf(
                Triple(1, com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle,
                    com.google.android.material.R.dimen.m3_comp_app_bar_medium_flexible_container_height),
                Triple(2, com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle,
                    com.google.android.material.R.dimen.m3_comp_app_bar_large_flexible_container_height))) {
                val height = context.resources.getDimensionPixelSize(dimension)
                val reference = CollapsingToolbarLayout(context, null, attribute).apply {
                    title = "Documents"
                    titleCollapseMode = CollapsingToolbarLayout.TITLE_COLLAPSE_MODE_SCALE
                    addView(MaterialToolbar(context).apply { title = "Documents" },
                        CollapsingToolbarLayout.LayoutParams(-1, (64 * density).toInt()))
                }
                val configured = NativelyAppBar(context, MaterialToolbar(context)).apply {
                    configure(size, "Documents", View.LAYOUT_DIRECTION_LTR)
                }
                for ((name, view) in listOf("independent" to reference, "natively-static" to configured)) {
                    root.addView(view)
                    view.measure(View.MeasureSpec.makeMeasureSpec((600 * density).toInt(), View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
                    view.layout(0, 0, view.measuredWidth, view.measuredHeight)
                    val content = if (view is CollapsingToolbarLayout) view else view.getChildAt(0) as CollapsingToolbarLayout
                    android.util.Log.i("ExpressiveAppBarProbe", "$name size=$size resourceDp=${height/density} measuredDp=${view.measuredHeight/density} childDp=${content.measuredHeight/density} marginsDp=${content.expandedTitleMarginTop/density}/${content.expandedTitleMarginBottom/density} fontPx=${content.expandedTitleTextSize}")
                    assertTrue(view.measuredHeight > 0)
                    root.removeView(view)
                }
            }
        }
    }
}

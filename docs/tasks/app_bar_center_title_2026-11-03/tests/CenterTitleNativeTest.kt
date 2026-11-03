package com.natively.android

import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.MaterialToolbar
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class CenterTitleNativeTest {
    private fun title(context: android.content.Context) = object : View(context) {
        override fun onMeasure(w: Int, h: Int) {
            setMeasuredDimension(resolveSize(100, w), resolveSize(20, h))
        }
    }

    private fun layout(view: View, width: Int) {
        view.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        view.layout(0, 0, view.measuredWidth, view.measuredHeight)
    }

    @Test fun composedPlacementAndClearingMatchIndependentToolbarWithoutMovingDescendants() {
        for (rtl in listOf(false, true)) for (width in listOf(260, 360, 840))
            for (leading in 0..2) for (action in listOf(false, true)) {
                val bar = NativelyAppBar.create(RuntimeEnvironment.getApplication())
                val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                val reference = MaterialToolbar(bar.context).apply { layoutDirection = direction }
                val row = LinearLayout(bar.context).apply {
                    orientation = LinearLayout.HORIZONTAL; layoutDirection = direction
                    addView(reference, LinearLayout.LayoutParams(0, -2, 1f))
                }
                val actualTitle = title(bar.context)
                val expectedTitle = title(bar.context)
                if (leading == 1) {
                    val icon = android.graphics.drawable.ColorDrawable(0xff000000.toInt())
                    bar.toolbar.navigationIcon = icon
                    reference.navigationIcon = android.graphics.drawable.ColorDrawable(0xff000000.toInt())
                }
                if (leading == 2) {
                    val sibling = View(bar.context).apply { layoutParams = ViewGroup.LayoutParams(120, 48) }
                    bar.setLeadingControl(sibling)
                    row.addView(View(bar.context), 0, LinearLayout.LayoutParams(120, 48))
                }
                if (action) for (toolbar in listOf(bar.toolbar, reference)) {
                    toolbar.menu.add("Action").apply {
                        actionView = View(bar.context).apply { layoutParams = ViewGroup.LayoutParams(80, 48) }
                        setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                    }
                }
                for (alignment in listOf(0, 2, 1, 0)) {
                    bar.configure(0, "", direction, compactAlignment = alignment)
                    bar.setComposedTitle(actualTitle, alignment)
                    expectedTitle.layoutParams = Toolbar.LayoutParams(-2, -2,
                        Gravity.CENTER_VERTICAL or if (alignment == 2) Gravity.CENTER_HORIZONTAL else Gravity.START)
                    if (expectedTitle.parent == null) reference.addView(expectedTitle)
                    layout(bar, width); layout(row, width)
                    assertEquals("$rtl/$width/$leading/$action/$alignment left", expectedTitle.left, actualTitle.left)
                    assertEquals(expectedTitle.right, actualTitle.right)
                    assertEquals(expectedTitle.width, actualTitle.width)
                    assertEquals(20, actualTitle.height)
                    assertSame(bar.toolbar, actualTitle.parent)
                    assertEquals(reference.width, bar.toolbar.width)
                }
            }
    }
}

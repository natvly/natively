package com.natively.android

import android.content.Context
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.CollapsingToolbarLayout

/** Native leaf composition; Dart owns the full fixed slot and body layout. */
internal class NativelyAppBar(context: Context, val toolbar: Toolbar) : FrameLayout(context) {
    private var titleSize = 0
    private var expanded: CollapsingToolbarLayout? = null

    init {
        addView(toolbar, LayoutParams(-1, -1))
    }

    fun configure(size: Int, title: CharSequence, direction: Int) {
        layoutDirection = direction
        toolbar.layoutDirection = direction
        if (size != titleSize) {
            (toolbar.parent as? ViewGroup)?.removeView(toolbar)
            removeAllViews()
            expanded = if (size == 0) {
                null
            } else {
                val style = if (size == 1) {
                    com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle
                } else {
                    com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle
                }
                CollapsingToolbarLayout(context, null, style)
            }
            val container = expanded
            if (container == null) {
                addView(toolbar, LayoutParams(-1, -1))
            } else {
                // MDC's top action row is 64 dp; the expanded slot is allocated
                // by Dart from m3_appbar_size_medium/large (112/152 dp).
                val actionHeight = resources.getDimensionPixelSize(
                    com.google.android.material.R.dimen.m3_appbar_size_compact
                )
                container.addView(toolbar, LayoutParams(-1, actionHeight))
                addView(container, LayoutParams(-1, -1))
            }
            titleSize = size
        }

        expanded?.let {
            it.layoutDirection = direction
            it.title = title
        }
        toolbar.title = title
    }
}

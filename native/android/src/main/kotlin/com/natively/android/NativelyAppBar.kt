package com.natively.android

import android.content.Context
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout

/**
 * Native leaf composition. Standalone, Dart owns the full fixed slot and body
 * layout (ADR-0042 stage 1). Mounted in a [NativelyAppBarEnvelope], the
 * medium/large layout moves into the envelope's AppBarLayout, which owns its
 * height and collapse (ADR-0042 stage 2, amendment C).
 */
internal class NativelyAppBar(context: Context, val toolbar: Toolbar) : FrameLayout(context) {
    private var titleSize = 0
    private var expanded: CollapsingToolbarLayout? = null

    /** The envelope's AppBarLayout currently hosting [expanded], if any. */
    private var collapsingHost: AppBarLayout? = null

    init {
        addView(toolbar, LayoutParams(-1, -1))
    }

    val isCollapsingMounted: Boolean
        get() = collapsingHost != null && expanded?.parent === collapsingHost

    /** MDC's expanded height for the current size, in pixels; 0 for standard. */
    val expandedHeight: Int
        get() = when (titleSize) {
            1 -> resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_medium)
            2 -> resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_large)
            else -> 0
        }

    fun configure(size: Int, title: CharSequence, direction: Int) {
        layoutDirection = direction
        toolbar.layoutDirection = direction
        if (size != titleSize) {
            val host = collapsingHost
            (toolbar.parent as? ViewGroup)?.removeView(toolbar)
            expanded?.let { (it.parent as? ViewGroup)?.removeView(it) }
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
            titleSize = size
            val container = expanded
            if (container == null) {
                // A standard bar has nothing to collapse; it fills its own slot.
                addView(toolbar, LayoutParams(-1, -1))
            } else {
                // MDC's top action row is 64 dp and stays pinned while collapsing.
                val actionHeight = resources.getDimensionPixelSize(
                    com.google.android.material.R.dimen.m3_appbar_size_compact
                )
                container.addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1, actionHeight).apply {
                    collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
                })
                if (host != null) {
                    host.addView(container, collapsingParams())
                } else {
                    addView(container, LayoutParams(-1, -1))
                }
            }
        }

        expanded?.let {
            it.layoutDirection = direction
            it.title = title
        }
        toolbar.title = title
    }

    /**
     * Moves the medium/large layout into [host]. The Toolbar, its menu items and
     * callbacks keep their identity. A standard bar has nothing to collapse.
     */
    fun mountCollapsing(host: AppBarLayout) {
        if (collapsingHost === host) return
        unmountCollapsing()
        // The host may insert the bar before configuring its size in the same
        // batch; configure() then places the new layout in the remembered host.
        collapsingHost = host
        val container = expanded ?: return
        removeView(container)
        host.addView(container, collapsingParams())
    }

    /** Returns the medium/large layout to this bar's own fixed slot. */
    fun unmountCollapsing() {
        val host = collapsingHost ?: return
        collapsingHost = null
        val container = expanded ?: return
        host.removeView(container)
        addView(container, LayoutParams(-1, -1))
    }

    private fun collapsingParams() = AppBarLayout.LayoutParams(-1, expandedHeight).apply {
        scrollFlags = AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL or
            AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED
    }
}

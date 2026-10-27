package com.natively.android

import android.content.Context
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout

/**
 * Native leaf composition. Standalone, native intrinsic fitting informs the
 * constrained Dart slot and body layout (ADR-0042). In a [NativelyAppBarEnvelope], the
 * medium/large layout moves into the envelope's AppBarLayout, which owns its
 * height and collapse (ADR-0042 stage 2, amendment C).
 */
internal class NativelyAppBar(context: Context, val toolbar: Toolbar) : FrameLayout(context) {
    companion object {
        fun create(context: Context): NativelyAppBar {
            val themed = android.view.ContextThemeWrapper(context,
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            return NativelyAppBar(themed, com.google.android.material.appbar.MaterialToolbar(themed))
        }

        fun metricTitle(context: Context, text: String, size: Double, family: String?, weight: Int, style: Int): android.text.SpannableString {
            val title = android.text.SpannableString(text)
            if (family != null || weight != 0 || style != 255) {
                // Resolve omitted fields against MDC's current paint in both measurement and drawing.
                title.setSpan(CustomTypefaceSpan(context, family, weight, style),
                    0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            if (size > 0) title.setSpan(android.text.style.AbsoluteSizeSpan(
                kotlin.math.ceil(size * context.resources.displayMetrics.density).toInt()),
                0, title.length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            return title
        }
    }

    private var titleSize = 0
    private var expanded: CollapsingToolbarLayout? = null

    /** The envelope's AppBarLayout currently hosting [expanded], if any. */
    private var collapsingHost: AppBarLayout? = null

    private var lastTitle: CharSequence = ""
    private var lastDirection = LAYOUT_DIRECTION_LTR
    private var lastSubtitle: CharSequence? = null
    private var lastCompactAlignment = 0
    private var lastExpandedAlignment = 0
    private val defaultTitleCentered = (toolbar as com.google.android.material.appbar.MaterialToolbar).isTitleCentered
    private val defaultSubtitleCentered = (toolbar as com.google.android.material.appbar.MaterialToolbar).isSubtitleCentered
    private var defaultCollapsedGravity = 0
    private var defaultExpandedGravity = 0

    /** Called after a new medium/large layout joins the collapsing host. */
    var onCollapsingLayoutAdded: (() -> Unit)? = null

    /** The theme the medium/large layout is created under; see [refreshTheme]. */
    private var themeContext: Context = context

    init {
        addView(toolbar, LayoutParams(-1, -1))
    }

    val isCollapsingMounted: Boolean
        get() = collapsingHost != null && expanded?.parent === collapsingHost

    /** MDC's expanded height for the current size, in pixels; 0 for standard. */
    val expandedHeight: Int
        get() = when (titleSize) {
            1 -> resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_comp_app_bar_medium_flexible_container_height)
            2 -> resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_comp_app_bar_large_flexible_container_height)
            else -> 0
        }

    /** The same native pinned-row constraint is used in detached fitting. */
    val collapsedHeight: Int
        get() = resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)

    fun configure(size: Int, title: CharSequence, direction: Int,
        subtitle: CharSequence? = null, compactAlignment: Int = 0, expandedAlignment: Int = 0) {
        lastTitle = title
        lastDirection = direction
        lastSubtitle = subtitle
        lastCompactAlignment = compactAlignment
        lastExpandedAlignment = expandedAlignment
        layoutDirection = direction
        toolbar.layoutDirection = direction
        if (size != titleSize) {
            val host = collapsingHost
            (toolbar.parent as? ViewGroup)?.removeView(toolbar)
            if (expanded != null) removeTitleAnchors()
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
                CollapsingToolbarLayout(themeContext, null, style)
            }
            titleSize = size
            val container = expanded
            if (container != null) {
                defaultCollapsedGravity = container.collapsedTitleGravity
                defaultExpandedGravity = container.expandedTitleGravity
            }
            if (container == null) {
                // A standard bar has nothing to collapse; it fills its own slot.
                addView(toolbar, LayoutParams(-1, -1))
            } else {
                // Native component design owns the pinned action-row constraint.
                container.addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1, collapsedHeight).apply {
                    collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
                })
                if (host != null) {
                    host.addView(container, collapsingParams())
                    onCollapsingLayoutAdded?.invoke()
                } else {
                    addView(container, LayoutParams(-1, -1))
                }
            }
        }

        expanded?.let {
            it.layoutDirection = direction
            it.title = title
            // MDC compares only characters when caching subtitle layouts. Clear
            // through its public setter when spans change on unchanged content.
            if (android.text.TextUtils.equals(it.subtitle, subtitle) && it.subtitle != subtitle) {
                it.subtitle = null
            }
            it.subtitle = subtitle
            fun gravity(request: Int, native: Int): Int = if (request == 0) native else
                (native and android.view.Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK.inv()) or
                    if (request == 1) android.view.Gravity.START else android.view.Gravity.CENTER_HORIZONTAL
            it.collapsedTitleGravity = gravity(compactAlignment, defaultCollapsedGravity)
            it.expandedTitleGravity = gravity(expandedAlignment, defaultExpandedGravity)
        }
        (toolbar as com.google.android.material.appbar.MaterialToolbar).apply {
            isTitleCentered = if (compactAlignment == 0) defaultTitleCentered else compactAlignment == 2
            isSubtitleCentered = if (compactAlignment == 0) defaultSubtitleCentered else compactAlignment == 2
        }
        toolbar.title = title
        toolbar.subtitle = subtitle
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

    /**
     * MDC resolves the expanded layout's title colours and scrims once, at
     * creation. A live light/dark change rebuilds it so MDC resolves them
     * again under [theme]; the Toolbar, its items and callbacks keep their
     * identity.
     */
    fun refreshTheme(theme: Context) {
        themeContext = theme

        // Toolbar caches subtitle appearance when its TextView is first created.
        // Refresh that retained view through the native style, not a resolved
        // Natively palette. Explicit foreground/typography spans remain on the text.
        val attributes = theme.obtainStyledAttributes(null, intArrayOf(
            androidx.appcompat.R.attr.subtitleTextAppearance,
            androidx.appcompat.R.attr.subtitleTextColor),
            androidx.appcompat.R.attr.toolbarStyle, androidx.appcompat.R.style.Widget_AppCompat_Toolbar)
        try {
            val appearance = attributes.getResourceId(0, 0)
            if (appearance != 0) toolbar.setSubtitleTextAppearance(theme, appearance)
            val appearanceAttributes = theme.obtainStyledAttributes(appearance,
                intArrayOf(android.R.attr.textColor))
            val colors = try {
                attributes.getColorStateList(1) ?: appearanceAttributes.getColorStateList(0)
                    ?: android.widget.TextView(theme).textColors
            } finally {
                appearanceAttributes.recycle()
            }
            toolbar.setSubtitleTextColor(colors)
        } finally {
            attributes.recycle()
        }

        if (titleSize == 0) return
        val size = titleSize
        titleSize = -1
        configure(size, lastTitle, lastDirection, lastSubtitle, lastCompactAlignment, lastExpandedAlignment)
    }

    /** Returns the medium/large layout to this bar's own fixed slot. */
    fun unmountCollapsing() {
        val host = collapsingHost ?: return
        collapsingHost = null
        val container = expanded ?: return
        host.removeView(container)
        addView(container, LayoutParams(-1, -1))
    }

    /**
     * A CollapsingToolbarLayout adds a plain View to its Toolbar to locate the
     * collapsed title. A rebuilt layout adds its own, so the previous one must go,
     * or it takes the space and the collapsed title gets zero width.
     */
    private fun removeTitleAnchors() {
        (toolbar.childCount - 1 downTo 0).map { toolbar.getChildAt(it) }
            .filter { it.javaClass == android.view.View::class.java }
            .forEach { toolbar.removeView(it) }
    }

    private fun collapsingParams() = AppBarLayout.LayoutParams(-1, expandedHeight).apply {
        scrollFlags = AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL or
            AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED
    }
}

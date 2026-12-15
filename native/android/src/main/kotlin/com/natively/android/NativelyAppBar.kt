package com.natively.android

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Rect
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.Drawable
import android.text.TextUtils
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.appcompat.widget.ActionMenuView
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.R as MaterialR
import kotlin.math.roundToInt

internal data class NativelyAppBarActionPadding(
    val start: Double,
    val top: Double,
    val end: Double,
    val bottom: Double,
) {
    fun pixels(density: Double) = Rect(
        (start * density).roundToInt(), (top * density).roundToInt(),
        (end * density).roundToInt(), (bottom * density).roundToInt(),
    )

    companion object {
        val fields = listOf("appBarActionsPaddingStart", "appBarActionsPaddingTop",
            "appBarActionsPaddingEnd", "appBarActionsPaddingBottom")

        fun from(properties: Map<String, NativelyValue>, context: Context? = NativelyAndroidHost.shared.context): NativelyAppBarActionPadding? {
            val lengths = fields.mapNotNull { (properties[it] as? NativelyValue.DoubleValue)?.value }
            if (lengths.isEmpty()) return null
            check(lengths.size == fields.size)
            return NativelyAppBarActionPadding(lengths[0], lengths[1], lengths[2], lengths[3])
        }
    }
}

internal data class NativelyAppBarPaint(
    val background: Int?,
    val foreground: Int?,
    val shadow: Int?,
) {
    companion object {
        fun from(properties: Map<String, NativelyValue>, context: Context? = NativelyAndroidHost.shared.context): NativelyAppBarPaint? =
            (properties["appBarPaint"] as? NativelyValue.StringValue)?.let { decode(it.value, context) }

        fun decode(encoded: String, context: Context? = NativelyAndroidHost.shared.context): NativelyAppBarPaint? {
            val array = try {
                org.json.JSONArray(encoded)
            } catch (_: org.json.JSONException) {
                return null
            }
            if (array.length() != 4 || (array.opt(0) as? Number)?.toDouble() != 1.0) return null
            val colors = (1..3).map { index ->
                if (array.isNull(index)) return@map null
                runCatching { NativelyColor.decodeRecord(array.get(index)).toArgb(context) }.getOrNull() ?: return null
            }
            if (colors.all { it == null }) return null
            return NativelyAppBarPaint(colors[0], colors[1], colors[2])
        }
    }
}

/**
 * Native leaf composition. Standalone, native intrinsic fitting informs the
 * constrained Dart slot and body layout (ADR-0042). In a [NativelyAppBarEnvelope], the
 * medium/large layout moves into the envelope's AppBarLayout, which owns its
 * height and collapse (ADR-0042 stage 2, amendment C).
 */
internal class NativelyAppBar(context: Context, val toolbar: Toolbar) : FrameLayout(context) {
    private var applicationMenu: NativelyAppBarMenu? = null
    var applicationMenuOwner: Long? = null
        private set

    var palette: NativelyThemePalette? = null
        private set

    var paint: NativelyAppBarPaint? = null
        private set

    private var toolbarElevationOverride: Float? = null
    var scaffoldInsets: ScaffoldInsets? = null

    data class ScaffoldInsets(val top: Double, val left: Double, val right: Double)

    fun applyTheme(
        value: NativelyThemePalette?,
        appearance: NativelyAppBarPaint? = paint,
        elevationOverride: Float? = toolbarElevationOverride,
    ) {
        val updatesShadow = appearance?.shadow != null || paint?.shadow != null
        palette = value
        paint = appearance
        val native = com.google.android.material.appbar.MaterialToolbar(assemblyContext())
        toolbarElevationOverride = elevationOverride
        val staticToolbar = titleSize == 0 && collapsingHost == null && leadingControl == null && entry == null
        val requested = elevationOverride?.takeIf { staticToolbar }

        // The Toolbar background is inset inside the AppBar. An elevated
        // child casts its shadow into that slot. Cast from the existing
        // outer AppBar so the platform can draw below the actual bar edge.
        val outline = if (requested == null) ViewOutlineProvider.BACKGROUND else ViewOutlineProvider.BOUNDS
        if (outlineProvider !== outline) outlineProvider = outline
        elevation = requested ?: 0f
        toolbar.elevation = if (requested == null) native.elevation else 0f
        val surface = appearance?.background ?: value?.roles?.get("surface")
        applySurface(native, surface, staticToolbar)
        val onSurface = lastTitleForeground ?: appearance?.foreground ?: value?.roles?.get("onSurface") ?: com.google.android.material.color.MaterialColors.getColor(
            native, com.google.android.material.R.attr.colorOnSurface)
        toolbar.setTitleTextColor(onSurface)
        val variant = lastSubtitleForeground ?: appearance?.foreground ?: value?.roles?.get("onSurfaceVariant")
        applySubtitleTheme(native.context, variant)
        expanded?.apply {
            // Let MDC combine the resolved foreground with its scroll-driven
            // opacity. A ForegroundColorSpan replaces that opacity at draw time.
            setExpandedTitleColor(onSurface)
            setCollapsedTitleTextColor(onSurface)
            if (lastSubtitle != null) applyCollapsingSubtitleForeground(this)
            val collapsedSurface = appearance?.background ?: value?.roles?.get("surfaceContainer")
            if (collapsedSurface != null) {
                setContentScrimColor(collapsedSurface)
            } else if (contentScrim !== defaultContentScrim) {
                contentScrim = defaultContentScrim
            }
        }
        if (updatesShadow) {
            applyOutlineShadow(toolbar, native)
            applyOutlineShadow(this, native)
        }
        val hosts = listOfNotNull(collapsingHost, integratedHost)
        val nativeHost = if (updatesShadow && hosts.isNotEmpty()) AppBarLayout(assemblyContext()) else null
        for (host in hosts) {
            applyHostSurface(host)
            nativeHost?.let { applyOutlineShadow(host, it) }
        }
    }

    private fun applySurface(native: Toolbar, surface: Int?, staticToolbar: Boolean) {
        val insets = scaffoldInsets
        if (insets != null) {
            // The full surface sits behind the safe row, including its native end margin.
            background = surface?.let(::ColorDrawable) ?: AppBarLayout(native.context).background
            applyScaffoldPadding(insets)
            toolbar.background = null
            toolbar.backgroundTintList = null
            return
        }
        if (background != null) {
            background = null
            setPadding(0, 0, 0, 0)
            toolbar.background = native.background
        }

        val retained = toolbar.background as? com.google.android.material.shape.MaterialShapeDrawable
        val reference = native.background as? com.google.android.material.shape.MaterialShapeDrawable
        // A transparent Toolbar cannot acquire opacity through tint. Paint
        // the native shape directly without applying the color's alpha twice.
        val fill = paint?.background?.takeIf { staticToolbar && retained != null && reference != null }
        toolbar.backgroundTintList = if (fill == null) {
            surface?.let(ColorStateList::valueOf) ?: native.backgroundTintList
        } else null
        if (retained != null && reference != null) {
            retained.fillColor = fill?.let(ColorStateList::valueOf) ?: reference.fillColor
            retained.initializeElevationOverlay(native.context)
        }
    }

    private fun applyScaffoldPadding(insets: ScaffoldInsets) {
        val density = resources.displayMetrics.density.toDouble()
        val left = (insets.left * density).roundToInt()
        val top = (insets.top * density).roundToInt()
        val right = (insets.right * density).roundToInt()
        if (paddingLeft != left || paddingTop != top || paddingRight != right) {
            setPadding(left, top, right, 0)
        }
    }

    private fun applyHostSurface(host: AppBarLayout) {
        if (scaffoldInsets != null && host === integratedHost) {
            // A composed leading control also uses this inner host. The
            // compact Scaffold surface is the sole background in this mode.
            host.background = null
            host.backgroundTintList = null
            return
        }
        if (host.background == null) host.background = AppBarLayout(assemblyContext()).background
        host.backgroundTintList = (paint?.background ?: palette?.roles?.get("surface"))
            ?.let(android.content.res.ColorStateList::valueOf)
    }

    fun setScrolledUnderElevation(elevation: Float?) {
        (collapsingHost?.parent as? NativelyAppBarEnvelope)?.setScrolledUnderElevation(elevation)
    }

    private fun applyOutlineShadow(view: View, defaults: View) {
        if (android.os.Build.VERSION.SDK_INT >= 28) {
            view.outlineAmbientShadowColor = paint?.shadow ?: defaults.outlineAmbientShadowColor
            view.outlineSpotShadowColor = paint?.shadow ?: defaults.outlineSpotShadowColor
        }
    }

    fun openApplicationMenu(container: ViewGroup, owner: Long, anchor: android.view.View, menu: NativelyNativeMenu,
        dark: Boolean, select: (Long) -> Unit, observe: (Boolean) -> Unit) {
        if (applicationMenuOwner != null) return
        applicationMenuOwner = owner
        (applicationMenu ?: NativelyAppBarMenu(container).also { applicationMenu = it }).open(anchor, menu, dark, select) { open ->
            if (!open && applicationMenuOwner == owner) applicationMenuOwner = null
            observe(open)
        }
    }

    fun updateApplicationMenuTheme(theme: NativelyThemePalette?) {
        applicationMenu?.updateTheme(theme)
    }

    fun dismissApplicationMenu() {
        applicationMenu?.dismiss()
    }

    fun disposeApplicationMenu() {
        applicationMenu?.dispose()
        applicationMenu = null
        applicationMenuOwner = null
    }

    override fun onDetachedFromWindow() {
        disposeApplicationMenu()
        super.onDetachedFromWindow()
    }

    companion object {
        fun create(context: Context): NativelyAppBar {
            val themed = android.view.ContextThemeWrapper(context,
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            return NativelyAppBar(themed, com.google.android.material.appbar.MaterialToolbar(themed))
        }

        fun validPadding(value: Double, density: Double): Boolean =
            value.isFinite() && value >= 0 && value * density <= 0x1fffffff

        fun decodeScaffoldInsets(encoded: String, density: Double): ScaffoldInsets? {
            val values = try {
                org.json.JSONArray(encoded)
            } catch (_: org.json.JSONException) {
                return null
            }
            if (values.length() != 3) return null
            val edges = (0..2).map { index ->
                val dp = (values.opt(index) as? Number)?.toDouble() ?: return null
                if (!validPadding(dp, density)) return null
                dp
            }
            return ScaffoldInsets(top = edges[0], left = edges[1], right = edges[2])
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

    // This is internal native chrome, not a structural Dart Row. Android owns
    // logical ordering and the Toolbar's remaining width (ADR-0041).
    private val chrome = object : LinearLayout(context) {
        override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
            slotOfferWidth = (MeasureSpec.getSize(widthMeasureSpec) - paddingStart - paddingEnd)
                .coerceAtLeast(0)
            // CTL's title anchor is MATCH_PARENT inside Toolbar. Measure native
            // row content intrinsically before applying the parent's height so
            // that anchor cannot turn a compact row into the expanded surface.
            super.onMeasure(widthMeasureSpec, MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
            val height = resolveSize(measuredHeight, heightMeasureSpec)
            super.onMeasure(widthMeasureSpec, MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY))
        }

        override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
            super.onLayout(changed, left, top, right, bottom)
            // This row moves into MDC's scrolling container. The outer
            // NativelyAppBar need not receive layout while it is there.
            onSlotLayout?.invoke()
        }
    }.apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = android.view.Gravity.CENTER_VERTICAL
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }
    private var leadingControl: android.view.View? = null

    /** Resource IDs belong to the merged host package, including generated apps. */
    private fun nativeResource(name: String, type: String): Int = resources.getIdentifier(
        name, type, resources.getResourcePackageName(com.google.android.material.R.attr.collapsingToolbarLayoutStyle)
    ).also { check(it != 0) { "Missing Natively AppBar $type/$name; include native Android resources" } }

    /** One association path for retained controls and detached intrinsic fitting. */
    fun setLeadingControl(control: android.view.View?) {
        if (leadingControl !== control) {
            // A composed-content update may already have moved the retained
            // button into its new slot. Only detach the representation we own.
            leadingControl?.takeIf { it.parent === chrome }?.let { chrome.removeView(it) }
            leadingControl = control
        }
        control?.let {
            val previous = it.layoutParams
            val placement = LinearLayout.LayoutParams(previous.width, previous.height).apply {
                gravity = android.view.Gravity.CENTER_VERTICAL
            }
            if (it.parent !== chrome) {
                (it.parent as? ViewGroup)?.removeView(it)
                chrome.addView(it, 0, placement)
            } else it.layoutParams = placement
        }
        placeIntegratedContent()
        requestLayout()
    }

    private var composedTitle: android.view.View? = null

    fun setComposedTitle(content: android.view.View?, alignment: Int = 0) {
        if (composedTitle !== content) {
            composedTitle?.let { (it.parent as? ViewGroup)?.removeView(it) }
            composedTitle = content
        }
        content?.let {
            val gravity = if (alignment == 2) android.view.Gravity.CENTER_HORIZONTAL else android.view.Gravity.START
            val placement = Toolbar.LayoutParams(-2, -2, gravity or android.view.Gravity.CENTER_VERTICAL)
            if (it.parent !== toolbar) {
                (it.parent as? ViewGroup)?.removeView(it)
                toolbar.addView(it, placement)
            } else it.layoutParams = placement
        }
    }

    private fun localContent(): android.view.View =
        integratedHost?.takeIf { it.parent === this } ?: expanded ?: chrome

    private var searchToolbar: com.google.android.material.appbar.MaterialToolbar? = null
    private var entry: com.google.android.material.search.SearchBar? = null
    private var integratedSearch = false
    private var integratedHost: AppBarLayout? = null
    private var nativeButtonGravity: Int? = null
    private var startPaddingOverride: Int? = null
    private var endPaddingOverride: Int? = null
    private var nativePaddingStart = toolbar.paddingStart
    private var nativePaddingEnd = toolbar.paddingEnd
    private var nativeTitleMarginStart = toolbar.titleMarginStart
    private var nativeTitleMarginEnd = toolbar.titleMarginEnd
    private var titleSpacing: Int? = null
    private var actionPadding: Rect? = null
    private var originalActionMargins: Pair<ActionMenuView, Rect>? = null

    fun setHorizontalPadding(start: Double?, end: Double?, density: Double) {
        startPaddingOverride = start?.let { (it * density).roundToInt() }
        endPaddingOverride = end?.let { (it * density).roundToInt() }
        applyHorizontalPadding()
    }

    fun setCompactSpacing(title: Double?, actions: NativelyAppBarActionPadding?, density: Double) {
        titleSpacing = title?.let { (it * density).roundToInt() }
        actionPadding = actions?.pixels(density)
        applyTitleSpacing()
        applyActionPadding()
    }

    private fun applyTitleSpacing() {
        val start = titleSpacing ?: nativeTitleMarginStart
        val end = titleSpacing ?: nativeTitleMarginEnd
        if (toolbar.titleMarginStart != start || toolbar.titleMarginEnd != end) {
            toolbar.setTitleMargin(start, toolbar.titleMarginTop, end, toolbar.titleMarginBottom)
        }
    }

    private fun applyActionPadding() {
        val requested = actionPadding
        val original = originalActionMargins
        if (requested == null && original == null) return
        val menu = (0 until toolbar.childCount)
            .map(toolbar::getChildAt).filterIsInstance<ActionMenuView>().firstOrNull()
        if (menu == null) {
            originalActionMargins = null
            return
        }
        val params = menu.layoutParams as Toolbar.LayoutParams
        val current = Rect(params.marginStart, params.topMargin, params.marginEnd, params.bottomMargin)
        val baseline = original?.takeIf { it.first === menu }?.second ?: current
        val margins = requested ?: baseline
        if (current != margins) {
            // Keep the native ActionMenuView, its gravity and its presenters.
            // The Toolbar already fits and lays its owned child out using margins.
            params.marginStart = margins.left
            params.topMargin = margins.top
            params.marginEnd = margins.right
            params.bottomMargin = margins.bottom
            menu.layoutParams = params
        }
        originalActionMargins = if (requested == null) null else menu to baseline
    }

    private fun applyHorizontalPadding() {
        // An override belongs outside the native leading sibling and toolbar.
        // Unspecified values stay where the active style puts them.
        chrome.setPaddingRelative(startPaddingOverride ?: 0, chrome.paddingTop,
            endPaddingOverride ?: 0, chrome.paddingBottom)
        toolbar.setPaddingRelative(if (startPaddingOverride == null) nativePaddingStart else 0,
            toolbar.paddingTop, if (endPaddingOverride == null) nativePaddingEnd else 0, toolbar.paddingBottom)
    }

    private fun refreshToolbarPadding(native: Toolbar) {
        nativePaddingStart = native.paddingStart
        nativePaddingEnd = native.paddingEnd
        toolbar.setPaddingRelative(nativePaddingStart, native.paddingTop, nativePaddingEnd, native.paddingBottom)
        applyHorizontalPadding()
    }

    internal var slotOfferWidth = 0
        private set

    internal var onSlotLayout: (() -> Unit)? = null

    internal val compactRowHeight: Int
        get() = resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)

    private fun assemblyContext(): Context = if (integratedSearch) {
        android.view.ContextThemeWrapper(themeContext,
            com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch)
    } else themeContext

    /** Resolve XML parent attributes as well as component attributes, without copying MDC tokens. */
    private fun searchLayout(search: com.google.android.material.search.SearchBar): Toolbar.LayoutParams {
        val style = android.util.TypedValue()
        require(search.context.theme.resolveAttribute(com.google.android.material.R.attr.materialSearchBarStyle, style, true))
        val attributes = search.context.obtainStyledAttributes(style.resourceId, intArrayOf(
            android.R.attr.layout_gravity, android.R.attr.layout_marginStart, android.R.attr.layout_marginEnd))
        return Toolbar.LayoutParams(-1, -2).also { placement ->
            try {
                if (attributes.hasValue(0)) placement.gravity = attributes.getInt(0, placement.gravity)
                if (attributes.hasValue(1)) placement.marginStart = attributes.getDimensionPixelSize(1, 0)
                if (attributes.hasValue(2)) placement.marginEnd = attributes.getDimensionPixelSize(2, 0)
            } finally { attributes.recycle() }
        }
    }

    /** Move the retained entry; native Toolbar/SearchBar own fitting and sibling motion. */
    fun setSearchBar(search: com.google.android.material.search.SearchBar?, integrated: Boolean = false) {
        val target = search != null && integrated
        if (entry === search && integratedSearch == target) return
        entry?.let { (it.parent as? ViewGroup)?.removeView(it) }
        searchToolbar?.let { (it.parent as? ViewGroup)?.removeView(it); it.removeAllViews() }
        searchToolbar = null
        entry = search
        val changed = integratedSearch != target
        integratedSearch = target
        if (changed) applyAssemblyStyle()
        if (search != null) {
            (search.parent as? ViewGroup)?.removeView(search)
            // MDC adds a MATCH_PARENT title anchor during the first expanded
            // measurement. Give the actual custom entry priority over that
            // later native placeholder when Toolbar allocates custom children.
            if (target) toolbar.addView(search, 0, searchLayout(search))
            else searchToolbar = com.google.android.material.appbar.MaterialToolbar(search.context).apply {
                addView(search, searchLayout(search))
            }
        }
        placeIntegratedContent()
        placeSearchRow()
        requestLayout()
    }

    /** Public retained setters reproduce the selected native style, including clearing. */
    private fun applyAssemblyStyle() {
        val context = assemblyContext()
        val native = com.google.android.material.appbar.MaterialToolbar(context)
        // The primary Toolbar has its own construction context. Updating that
        // theme does not change the search owner's construction-theme identity.
        refreshToolbarTheme(native)
        if (scaffoldInsets == null) toolbar.background = native.background
        toolbar.minimumHeight = native.minimumHeight
        refreshToolbarPadding(native)
        toolbar.setContentInsetsRelative(native.contentInsetStart, native.contentInsetEnd)
        toolbar.contentInsetStartWithNavigation = native.contentInsetStartWithNavigation
        toolbar.contentInsetEndWithActions = native.contentInsetEndWithActions
        nativeTitleMarginStart = native.titleMarginStart
        nativeTitleMarginEnd = native.titleMarginEnd
        toolbar.setTitleMargin(nativeTitleMarginStart, native.titleMarginTop, nativeTitleMarginEnd, native.titleMarginBottom)
        applyTitleSpacing()
        toolbar.popupTheme = native.popupTheme
        toolbar.touchscreenBlocksFocus = native.touchscreenBlocksFocus
        applyToolbarEndMargin(native.context)
        val attributes = native.context.obtainStyledAttributes(null, intArrayOf(
            androidx.appcompat.R.attr.buttonGravity,
            androidx.appcompat.R.attr.titleTextAppearance, androidx.appcompat.R.attr.subtitleTextAppearance),
            androidx.appcompat.R.attr.toolbarStyle, androidx.appcompat.R.style.Widget_AppCompat_Toolbar)
        try {
            nativeButtonGravity = attributes.getInt(0, android.view.Gravity.TOP)
            val title = attributes.getResourceId(1, 0)
            val subtitle = attributes.getResourceId(2, 0)
            if (title != 0) toolbar.setTitleTextAppearance(native.context, title)
            if (subtitle != 0) toolbar.setSubtitleTextAppearance(native.context, subtitle)
        } finally { attributes.recycle() }
        collapsingHost?.let(::styleSearchHost)
        integratedHost?.let(::styleSearchHost)
    }

    private fun applyToolbarEndMargin(context: Context) {
        // The parent reads layout attributes during XML inflation. This Toolbar
        // is assembled programmatically, so its row must apply the chosen style's margin.
        val attributes = context.obtainStyledAttributes(null, intArrayOf(android.R.attr.layout_marginEnd),
            androidx.appcompat.R.attr.toolbarStyle, androidx.appcompat.R.style.Widget_AppCompat_Toolbar)
        val marginEnd = try { attributes.getDimensionPixelSize(0, 0) } finally { attributes.recycle() }
        val placement = toolbar.layoutParams as LinearLayout.LayoutParams
        if (placement.marginEnd != marginEnd) {
            placement.marginEnd = marginEnd
            toolbar.layoutParams = placement
        }
    }

    private fun refreshToolbarTheme(native: Toolbar) {
        // Popup presenters retain this context. Reapply native style IDs in its
        // own Resources: copying a theme across different Resources can lose
        // application/AppCompat menu attributes.
        val retained = toolbar.context.theme
        retained.rebase()
        retained.applyStyle(
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar, true)
        if (integratedSearch) retained.applyStyle(
            com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch, true)
        (native.context as? androidx.appcompat.view.ContextThemeWrapper)?.let {
            retained.applyStyle(it.themeResId, true)
        }
    }

    private fun styleSearchHost(host: AppBarLayout) {
        val native = AppBarLayout(assemblyContext())
        host.background = native.background
        applyHostSurface(host)
        applyOutlineShadow(host, native)
        host.setPaddingRelative(native.paddingStart, native.paddingTop, native.paddingEnd, native.paddingBottom)
        host.minimumHeight = native.minimumHeight
        host.touchscreenBlocksFocus = native.touchscreenBlocksFocus
    }

    private fun placeIntegratedContent() {
        val content = expanded ?: chrome
        if (collapsingHost != null) return
        if (integratedSearch || (titleSize == 0 && leadingControl != null)) {
            val host = integratedHost ?: AppBarLayout(assemblyContext()).also { integratedHost = it }
            styleSearchHost(host)
            if (content.parent !== host) {
                (content.parent as? ViewGroup)?.removeView(content)
                host.addView(content, AppBarLayout.LayoutParams(-1, -2).apply { scrollFlags = 0 })
            }
            if (host.parent !== this) addView(host, LayoutParams(-1, -2))
        } else if (integratedHost?.parent === this) {
            (content.parent as? ViewGroup)?.removeView(content)
            removeView(integratedHost)
            addView(content, LayoutParams(-1, -1))
        }
    }

    private fun placeSearchRow() {
        val row = searchToolbar ?: return
        (row.parent as? ViewGroup)?.removeView(row)
        val host = collapsingHost
        if (host != null) host.addView(row, AppBarLayout.LayoutParams(-1, -2).apply { scrollFlags = 0 })
        else addView(row, LayoutParams(-1, -2))
    }

    private fun measureSearchRow(width: Int): Int {
        val row = searchToolbar ?: return 0
        row.measure(MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
        return row.measuredHeight
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        scaffoldInsets?.let(::applyScaffoldPadding)
        slotOfferWidth = MeasureSpec.getSize(widthMeasureSpec)
        applyActionPadding()
        // Toolbar's constructor-only buttonGravity is expressed through its
        // public child layout parameters on retained navigation/menu views.
        nativeButtonGravity?.let { gravity ->
            for (index in 0 until toolbar.childCount) {
                val child = toolbar.getChildAt(index)
                if (child is android.widget.ImageButton || child is androidx.appcompat.widget.ActionMenuView) {
                    (child.layoutParams as? Toolbar.LayoutParams)?.let {
                        it.gravity = (it.gravity and android.view.Gravity.VERTICAL_GRAVITY_MASK.inv()) or gravity
                    }
                }
            }
        }
        if (searchToolbar == null || collapsingHost != null) {
            super.onMeasure(widthMeasureSpec, heightMeasureSpec)
            return
        }
        val width = MeasureSpec.getSize(widthMeasureSpec)
        val rowHeight = measureSearchRow(width)
        val mode = MeasureSpec.getMode(heightMeasureSpec)
        val remaining = (MeasureSpec.getSize(heightMeasureSpec) - rowHeight).coerceAtLeast(0)
        val content = localContent()
        content.measure(widthMeasureSpec, MeasureSpec.makeMeasureSpec(remaining, mode))
        setMeasuredDimension(resolveSize(content.measuredWidth, widthMeasureSpec),
            resolveSize(content.measuredHeight + rowHeight, heightMeasureSpec))
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        if (searchToolbar == null || collapsingHost != null) {
            super.onLayout(changed, left, top, right, bottom)
            onSlotLayout?.invoke()
            return
        }
        val row = searchToolbar!!
        val split = (height - row.measuredHeight).coerceAtLeast(0)
        localContent().layout(0, 0, width, split)
        row.layout(0, split, width, height)
        onSlotLayout?.invoke()
    }

    private var titleSize = 0
    private var expanded: CollapsingToolbarLayout? = null
    private var defaultContentScrim: Drawable? = null

    /** The envelope's AppBarLayout currently hosting [expanded], if any. */
    private var collapsingHost: AppBarLayout? = null

    private var lastTitle: CharSequence = ""
    private var lastTitleForeground: Int? = null
    private var lastDirection = LAYOUT_DIRECTION_LTR
    private var lastSubtitle: CharSequence? = null
    private var lastSubtitleForeground: Int? = null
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
    val applicationMenuDarkTheme: Boolean
        get() = (themeContext.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK) == android.content.res.Configuration.UI_MODE_NIGHT_YES

    internal val actionIconTint: android.content.res.ColorStateList?
        get() {
            val attributes = themeContext.obtainStyledAttributes(
                intArrayOf(androidx.appcompat.R.attr.colorControlNormal))
            return try { attributes.getColorStateList(0) } finally { attributes.recycle() }
        }

    init {
        toolbar.id = nativeResource("natively_appbar_toolbar", "id")
        // In collapsing mode the Toolbar moves into the envelope while this
        // identity owner stays detached. Follow the actual native chrome.
        toolbar.addOnAttachStateChangeListener(object : android.view.View.OnAttachStateChangeListener {
            override fun onViewAttachedToWindow(view: android.view.View) = Unit
            override fun onViewDetachedFromWindow(view: android.view.View) { disposeApplicationMenu() }
        })
        chrome.addView(toolbar, LinearLayout.LayoutParams(0, -2, 1f))
        applyToolbarEndMargin(toolbar.context)
        addView(chrome, LayoutParams(-1, -1))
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
        get() {
            val availableWidth = width.takeIf { it > 0 } ?: chrome.measuredWidth
            chrome.measure(MeasureSpec.makeMeasureSpec(availableWidth, MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
            return chrome.measuredHeight + measureSearchRow(availableWidth)
        }

    fun configure(
        size: Int, title: CharSequence, direction: Int,
        subtitle: CharSequence? = null, compactAlignment: Int = 0, expandedAlignment: Int = 0,
        titleForeground: Int? = null, subtitleForeground: Int? = null,
    ) {
        lastTitle = title
        lastTitleForeground = titleForeground
        lastDirection = direction
        lastSubtitle = subtitle
        lastSubtitleForeground = subtitleForeground
        lastCompactAlignment = compactAlignment
        lastExpandedAlignment = expandedAlignment
        layoutDirection = direction
        toolbar.layoutDirection = direction
        chrome.layoutDirection = direction
        if (size != titleSize) {
            val host = collapsingHost
            (chrome.parent as? ViewGroup)?.removeView(chrome)
            if (expanded != null) removeTitleAnchors()
            expanded?.let { (it.parent as? ViewGroup)?.removeView(it) }
            removeAllViews()
            expanded = if (size == 0) {
                null
            } else {
                val resource = nativeResource(if (size == 1) "natively_appbar_medium" else "natively_appbar_large", "layout")
                android.view.LayoutInflater.from(assemblyContext()).inflate(resource, this, false) as CollapsingToolbarLayout
            }
            titleSize = size
            chrome.minimumHeight = if (size == 0) toolbar.minimumHeight else compactRowHeight
            val container = expanded
            defaultContentScrim = container?.contentScrim
            if (container != null) {
                defaultCollapsedGravity = container.collapsedTitleGravity
                defaultExpandedGravity = container.expandedTitleGravity
            }
            if (container == null) {
                // A standard bar has nothing to collapse; it fills its own slot.
                addView(chrome, LayoutParams(-1, -1))
            } else {
                // Native component design owns the pinned action-row constraint.
                container.addView(chrome, CollapsingToolbarLayout.LayoutParams(-1, -2).apply {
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

        placeIntegratedContent()
        if (searchToolbar?.parent == null) placeSearchRow()
        searchToolbar?.layoutDirection = direction
        expanded?.let {
            it.layoutDirection = direction
            // MDC compares only characters when caching title layouts. Clear
            // through its public setter when spans change on unchanged content.
            if (TextUtils.equals(it.title, title) && it.title != title) {
                it.title = null
            }
            it.title = title
            if (TextUtils.equals(it.subtitle, subtitle) && it.subtitle != subtitle) {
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
        styleSearchHost(host)
        integratedHost?.let { removeView(it) }
        val container = expanded ?: return
        (container.parent as? ViewGroup)?.removeView(container)
        host.addView(container, collapsingParams())
        placeSearchRow()
    }

    /**
     * MDC resolves the expanded layout's title colours and scrims once, at
     * creation. A live light/dark change rebuilds it so MDC resolves them
     * again under [theme]; the Toolbar, its items and callbacks keep their
     * identity.
     */
    fun refreshTheme(theme: Context) {
        themeContext = theme
        if (integratedSearch) applyAssemblyStyle()
        else {
            val native = com.google.android.material.appbar.MaterialToolbar(assemblyContext())
            refreshToolbarTheme(native)
            refreshToolbarPadding(native)
            applyToolbarEndMargin(native.context)
        }
        integratedHost?.let(::styleSearchHost)

        if (titleSize == 0) {
            applyTheme(palette)
            return
        }
        val size = titleSize
        titleSize = -1
        configure(
            size, lastTitle, lastDirection, lastSubtitle, lastCompactAlignment, lastExpandedAlignment,
            lastTitleForeground, lastSubtitleForeground,
        )
        applyTheme(palette)
    }

    private fun applyCollapsingSubtitleForeground(container: CollapsingToolbarLayout) {
        val foreground = lastSubtitleForeground
        if (foreground != null) {
            container.setExpandedSubtitleColor(foreground)
            container.setCollapsedSubtitleTextColor(foreground)
            return
        }

        // CTL has no subtitle color getters. Re-read the active component
        // style on clear, including its state lists and appearance fallbacks.
        val style = if (titleSize == 1) MaterialR.attr.collapsingToolbarLayoutMediumStyle
            else MaterialR.attr.collapsingToolbarLayoutLargeStyle
        val attributes = container.context.obtainStyledAttributes(null, intArrayOf(
            MaterialR.attr.expandedSubtitleTextColor, MaterialR.attr.collapsedSubtitleTextColor,
            MaterialR.attr.expandedSubtitleTextAppearance, MaterialR.attr.collapsedSubtitleTextAppearance,
        ), style, 0)
        try {
            val expandedColor = attributes.getColorStateList(0)
            val collapsedColor = attributes.getColorStateList(1)
            if (expandedColor != null) {
                container.setExpandedSubtitleTextColor(expandedColor)
            } else {
                container.setExpandedSubtitleTextAppearance(
                    attributes.getResourceId(2, androidx.appcompat.R.style.TextAppearance_AppCompat_Headline))
            }
            if (collapsedColor != null) {
                container.setCollapsedSubtitleTextColor(collapsedColor)
            } else {
                container.setCollapsedSubtitleTextAppearance(
                    attributes.getResourceId(3, androidx.appcompat.R.style.TextAppearance_AppCompat_Widget_ActionBar_Subtitle))
            }
        } finally {
            attributes.recycle()
        }
    }

    private fun applySubtitleTheme(theme: Context, foreground: Int?) {
        // Toolbar caches subtitle appearance when its TextView is first created.
        // Refresh that retained view from the active native style. Apply an
        // explicit palette role only when supplied. Text spans remain authoritative.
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
            toolbar.setSubtitleTextColor(
                foreground?.let(android.content.res.ColorStateList::valueOf) ?: colors)
        } finally {
            attributes.recycle()
        }
    }

    /** Returns the medium/large layout to this bar's own fixed slot. */
    fun unmountCollapsing() {
        val host = collapsingHost ?: return
        collapsingHost = null
        val container = expanded ?: return
        host.removeView(container)
        addView(container, LayoutParams(-1, -1))
        placeIntegratedContent()
        placeSearchRow()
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

/** A native slot, not a structural layout engine. All descendant frames are Dart-owned. */
internal class NativelySubtreeSlot(
    context: Context,
    val button: android.widget.Button? = null
) : FrameLayout(context) {
    var root: android.view.View? = null
        private set
    var preferredWidth = 0
    var preferredHeight = 0
    var rowOffer: () -> Pair<Int, Int> = { 0 to 0 }
    var bounds: ((Int, Int, Int, Int, Boolean) -> Unit)? = null
    var lastPayload: ByteArray? = null
    var constrain: (Int, Int) -> Pair<Int, Int> = { w, h -> w to h }
        set(value) {
            field = value
            requestLayout()
        }

    init {
        clipChildren = true
        clipToPadding = true
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        button?.let { addView(it) }
    }

    fun attach(content: android.view.View) {
        if (root === content && content.parent === this) return
        // A replacement root needs its own first offer, including when the
        // native view pool reuses the detached object for a new node ID.
        lastPayload = null
        root?.let { removeView(it) }
        (content.parent as? ViewGroup)?.removeView(content)
        root = content
        content.isClickable = false
        content.isFocusable = false
        if (button != null) content.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        addView(content)
    }

    private fun insets() = intArrayOf(button?.paddingLeft ?: 0, button?.paddingTop ?: 0,
        button?.paddingRight ?: 0, button?.paddingBottom ?: 0)

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val padding = insets()
        button?.measure(MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED),
            MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED))
        val natural = constrain(maxOf(button?.measuredWidth ?: 0, preferredWidth + padding[0] + padding[2]),
            maxOf(button?.measuredHeight ?: 0, preferredHeight + padding[1] + padding[3]))
        setMeasuredDimension(resolveSize(natural.first, widthMeasureSpec), resolveSize(natural.second, heightMeasureSpec))
        button?.measure(MeasureSpec.makeMeasureSpec(measuredWidth, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(measuredHeight, MeasureSpec.EXACTLY))
        val w = minOf(preferredWidth, maxOf(0, measuredWidth - padding[0] - padding[2]))
        val h = minOf(preferredHeight, maxOf(0, measuredHeight - padding[1] - padding[3]))
        root?.measure(MeasureSpec.makeMeasureSpec(w, MeasureSpec.EXACTLY), MeasureSpec.makeMeasureSpec(h, MeasureSpec.EXACTLY))
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        button?.layout(0, 0, width, height)
        root?.let {
            val padding = insets()
            val available = android.graphics.Rect(padding[0], padding[1], maxOf(padding[0], width - padding[2]),
                maxOf(padding[1], height - padding[3]))
            val placed = android.graphics.Rect()
            android.view.Gravity.apply(button?.gravity ?: (android.view.Gravity.START or android.view.Gravity.CENTER_VERTICAL),
                it.measuredWidth, it.measuredHeight, available, placed, layoutDirection)
            it.layout(placed.left, placed.top, placed.right, placed.bottom)
        }
        publishBounds()
    }

    fun publishBounds() {
        val (width, height) = rowOffer()
        val padding = insets()
        val offerWidth = maxOf(0, width - padding[0] - padding[2])
        val offerHeight = maxOf(0, height - padding[1] - padding[3])
        if (offerWidth == 0 || offerHeight == 0) return
        val w = minOf(root?.width ?: 0, offerWidth)
        val h = minOf(root?.height ?: 0, offerHeight)
        bounds?.invoke(offerWidth, offerHeight, w, h, isShown && isAttachedToWindow && w > 0 && h > 0)
    }

    override fun dispatchDraw(canvas: android.graphics.Canvas) {
        // MaterialButton raises its native surface during interaction. Keep the
        // passive content on that same plane, after the control in child order.
        // The button's own state animator and background remain authoritative.
        root?.z = button?.z ?: 0f
        if (button is NativelyConfiguredButton) {
            root?.let { updateHostedGlyphs(it, button) }
        }
        super.dispatchDraw(canvas)
    }

    private fun updateHostedGlyphs(view: android.view.View, owner: NativelyConfiguredButton) {
        if (view is NativelyLabel) view.updateHostedGlyph(owner)
        if (view is ViewGroup) {
            repeat(view.childCount) { updateHostedGlyphs(view.getChildAt(it), owner) }
        }
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        publishBounds()
    }
}

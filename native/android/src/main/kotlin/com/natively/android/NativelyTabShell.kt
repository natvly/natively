package com.natively.android

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.graphics.drawable.StateListDrawable
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.appcompat.widget.TooltipCompat
import androidx.core.view.MenuItemCompat
import androidx.core.view.ViewCompat
import com.google.android.material.bottomnavigation.BottomNavigationView
import com.google.android.material.navigation.NavigationBarView
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

internal class NativelyTabArtwork(private val bar: BottomNavigationView) {
    private var indices = emptySet<Int>()

    fun project(images: Map<Int, Bitmap?>, glyph: (Int) -> Drawable?) {
        val affected = indices + images.keys
        indices = images.keys
        for (index in affected) {
            val item = bar.menu.findItem(index + 1) ?: continue
            if (!images.containsKey(index)) {
                item.icon = glyph(index)
                continue
            }
            val image = images[index]
            val artwork = item.icon as? ArtworkDrawable
            if (artwork == null) {
                item.icon = ArtworkDrawable(image)
            } else if (artwork.image !== image) {
                artwork.image = image
                artwork.invalidateSelf()
            }
        }
    }

    private class ArtworkDrawable(var image: Bitmap?) : Drawable() {
        private val paint = Paint(Paint.FILTER_BITMAP_FLAG)

        override fun draw(canvas: Canvas) {
            image?.let { canvas.drawBitmap(it, null, bounds, paint) }
        }

        override fun setTintList(tint: ColorStateList?) {}
        override fun setColorFilter(colorFilter: ColorFilter?) {}
        override fun setAlpha(alpha: Int) {
            paint.alpha = alpha
            invalidateSelf()
        }

        override fun getOpacity() = PixelFormat.TRANSLUCENT
    }

    companion object {
        fun decode(value: NativelyValue): Map<Int, Long>? {
            if (value is NativelyValue.NullValue) return emptyMap()
            if (value !is NativelyValue.StringValue) return null
            return try {
                val descriptor = JSONArray(value.value)
                if (descriptor.length() != 2 || integer(descriptor.get(0)) != 1L) return null
                val pairs = descriptor.getJSONArray(1)
                if (pairs.length() !in 1..5) return null

                var previous = -1L
                val sources = HashSet<Long>()
                val result = LinkedHashMap<Int, Long>()
                for (offset in 0 until pairs.length()) {
                    val pair = pairs.getJSONArray(offset)
                    if (pair.length() != 2) return null
                    val index = integer(pair.get(0)) ?: return null
                    val source = integer(pair.get(1)) ?: return null
                    if (index <= previous || index >= 5 || source <= 0 || !sources.add(source)) return null
                    previous = index
                    result[index.toInt()] = source
                }
                result
            } catch (_: JSONException) {
                null
            }
        }

        private fun integer(value: Any): Long? = when (value) {
            is Int -> value.toLong()
            is Long -> value
            else -> null
        }

        fun capture(root: View): Bitmap? {
            if (root.width <= 0 || root.height <= 0) return null
            val scale = minOf(1.0, 1024.0 / maxOf(root.width, root.height))
            val width = maxOf(1, kotlin.math.round(root.width * scale).toInt())
            val height = maxOf(1, kotlin.math.round(root.height * scale).toInt())
            val raster = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(raster)
            canvas.scale(scale.toFloat(), scale.toFloat())
            root.draw(canvas)
            return raster
        }
    }
}

internal data class NavigationBadgeAppearance(
    val backgroundColor: Int?,
    val foregroundColor: Int?,
)

internal data class NavigationBarAppearance(
    val backgroundColor: Int? = null,
    val elevation: Double? = null,
    val indicatorColor: Int? = null,
    val indicatorCorners: List<Float>? = null,
    val ripple: List<Int?>? = null,
    val activeLabel: Int? = null,
    val inactiveLabel: Int? = null,
    val labelTint: List<Int?>? = null,
    val iconTint: List<Int?>? = null,
    val iconSize: Int? = null,
    val shadowColor: Int? = null,
    val indicatorWidth: Int? = null,
    val indicatorHeight: Int? = null,
    val indicatorHorizontalMargin: Int? = null,
    val itemPaddingTop: Int? = null,
    val itemPaddingBottom: Int? = null,
    val labelMaxLines: Int? = null,
    val expandedIndicatorWidth: Int? = null,
    val expandedIndicatorHeight: Int? = null,
    val expandedIndicatorHorizontalMargin: Int? = null,
    val activeIndicatorEnabled: Boolean? = null,
    val labelFontScalingEnabled: Boolean? = null,
    val activeIndicatorLabelPadding: Int? = null,
    val iconLabelHorizontalSpacing: Int? = null,
    val badgeAppearance: NavigationBadgeAppearance? = null,
) {
    fun applyTo(bar: BottomNavigationView, theme: NativelyThemePalette?, defaultElevation: Float) {
        NativelyThemePalette.applyNavigationBar(bar, theme, this)
        backgroundColor?.let { bar.backgroundTintList = ColorStateList.valueOf(it) }
        indicatorColor?.let { bar.itemActiveIndicatorColor = ColorStateList.valueOf(it) }
        bar.elevation = elevation?.let { (it * bar.resources.displayMetrics.density).toFloat() }
            ?: defaultElevation
    }
}

private data class NavigationBarOptions(
    val labels: Int? = null,
    val tooltips: List<String?>? = null,
    val enabled: List<Boolean>? = null,
    val appearance: NavigationBarAppearance = NavigationBarAppearance(),
    val rightToLeft: Boolean? = null,
    val badges: List<String?>? = null,
) {
    companion object {
        private const val MAX_ITEM_PIXELS = 0x00ffffff
        private val geometryFields = setOf("indicatorWidth", "indicatorHeight",
            "indicatorHorizontalMargin", "itemPaddingTop", "itemPaddingBottom", "labelMaxLines")
        private val expandedFields = setOf(
            "expandedIndicatorWidth", "expandedIndicatorHeight", "expandedIndicatorHorizontalMargin")
        private val labelControlFields = setOf(
            "activeIndicatorEnabled", "labelFontScalingEnabled",
            "activeIndicatorLabelPadding", "iconLabelHorizontalSpacing")

        fun decode(value: Any, count: Int, paired: Boolean, density: Float): NavigationBarOptions {
            val input = value as? JSONObject ?: throw JSONException("Invalid navigation bar options")
            val fields = setOf("version", "labels", "tooltips", "backgroundColor", "indicatorColor", "elevation", "badges")
            val version = input.opt("version") as? Int
            val allowed = fields + (if (paired) setOf("enabled", "rtl") else emptySet()) +
                (if ((version ?: 0) >= 2) setOf("androidAppearance") else emptySet()) +
                (if (version == 6) setOf("androidBadgeAppearance") else emptySet())
            if (version == null || version !in 1..6 || input.length() < 2 ||
                input.keys().asSequence().any { it !in allowed }) {
                throw JSONException("Invalid navigation bar options")
            }
            val labels = if (input.has("labels")) when (input.get("labels")) {
                "alwaysShow" -> NavigationBarView.LABEL_VISIBILITY_LABELED
                "alwaysHide" -> NavigationBarView.LABEL_VISIBILITY_UNLABELED
                "onlyShowSelected" -> NavigationBarView.LABEL_VISIBILITY_SELECTED
                else -> throw JSONException("Invalid navigation label mode")
            } else null
            fun strings(key: String): List<String?>? {
                if (!input.has(key)) return null
                val items = input.getJSONArray(key)
                if (items.length() != count) throw JSONException("Invalid navigation option count")
                return List(count) { index ->
                    when (val item = items.get(index)) {
                        JSONObject.NULL -> null
                        is String -> item
                        else -> throw JSONException("Invalid navigation option value")
                    }
                }
            }
            val enabled = if (input.has("enabled")) {
                val items = input.getJSONArray("enabled")
                if (items.length() != count) throw JSONException("Invalid enabled count")
                List(count) { items.get(it) as? Boolean ?: throw JSONException("Invalid tab enablement") }
            } else null
            fun color(raw: Any): Int {
                val value = when (raw) {
                    is Int -> raw.toLong()
                    is Long -> raw
                    else -> throw JSONException("Invalid navigation color")
                }
                if (value !in 0..0xffffffffL) throw JSONException("Invalid navigation color")
                return value.toInt()
            }
            val badgeAppearance = if (version == 6) {
                val paint = input.getJSONObject("androidBadgeAppearance")
                if (paint.length() == 0 || paint.keys().asSequence().any {
                        it != "backgroundColor" && it != "foregroundColor"
                    }) throw JSONException("Invalid Android navigation badge paint")
                NavigationBadgeAppearance(
                    if (paint.has("backgroundColor")) color(paint.get("backgroundColor")) else null,
                    if (paint.has("foregroundColor")) color(paint.get("foregroundColor")) else null,
                )
            } else null

            val elevation = if (input.has("elevation")) {
                val value = (input.get("elevation") as? Number)?.toDouble()
                    ?: throw JSONException("Invalid navigation elevation")
                if (!value.isFinite() || value < 0 || !(value * density).toFloat().isFinite()) {
                    throw JSONException("Invalid navigation elevation")
                }
                value
            } else null
            val rightToLeft = if (input.has("rtl")) {
                input.get("rtl") as? Boolean ?: throw JSONException("Invalid paired direction")
            } else null
            val appearance = NavigationBarAppearance(
                backgroundColor = if (input.has("backgroundColor")) color(input.get("backgroundColor")) else null,
                elevation = elevation,
                indicatorColor = if (input.has("indicatorColor")) color(input.get("indicatorColor")) else null,
                badgeAppearance = badgeAppearance,
            )
            val resolvedAppearance = if (version in 2..5 || input.has("androidAppearance")) {
                val style = input.getJSONObject("androidAppearance")
                val shape = style.opt("indicatorShape")
                val styleFields = setOf("indicatorShape", "ripple", "activeLabel", "inactiveLabel",
                    "labelTint", "iconTint", "iconSize", "shadowColor") +
                    (if (version >= 3) geometryFields else emptySet()) +
                    (if (version >= 4) expandedFields else emptySet()) +
                    (if (version >= 5) labelControlFields else emptySet())
                if (style.length() == 0 || style.keys().asSequence().any { it !in styleFields } ||
                    (version == 3 && geometryFields.none(style::has)) ||
                    (version == 4 && expandedFields.none(style::has)) ||
                    (version == 5 && labelControlFields.none(style::has))) {
                    throw JSONException("Invalid Android navigation appearance")
                }
                fun colors(key: String, length: Int): List<Int?>? {
                    if (!style.has(key)) return null
                    val values = style.getJSONArray(key)
                    if (values.length() != length) throw JSONException("Invalid Android navigation state count")
                    return List(length) { index ->
                        val raw = values.get(index)
                        if (raw === JSONObject.NULL) null else color(raw)
                    }.also {
                        if (it.all { tint -> tint == null }) throw JSONException("Empty Android navigation state colors")
                    }
                }
                fun label(key: String): Int? {
                    if (!style.has(key)) return null
                    return when (style.get(key)) {
                        "small" -> com.google.android.material.R.style.TextAppearance_Material3_LabelSmall
                        "medium" -> com.google.android.material.R.style.TextAppearance_Material3_LabelMedium
                        "large" -> com.google.android.material.R.style.TextAppearance_Material3_LabelLarge
                        else -> throw JSONException("Invalid Android navigation label role")
                    }
                }
                fun pixels(raw: Any): Double {
                    val value = (raw as? Number)?.toDouble()
                        ?: throw JSONException("Invalid Android navigation length")
                    val scaled = value * density
                    if (value < 0 || !scaled.toFloat().isFinite()) {
                        throw JSONException("Invalid Android navigation length")
                    }
                    return scaled
                }
                val corners = when {
                    shape == null -> null
                    shape == "stadium" -> emptyList()
                    shape is JSONArray && shape.length() == 4 ->
                        List(4) { pixels(shape.get(it)).toFloat() }
                    else -> throw JSONException("Invalid Android navigation indicator")
                }
                val iconSize = if (style.has("iconSize")) {
                    val size = kotlin.math.floor(pixels(style.get("iconSize")) + 0.5)
                    if (size < 1 || size > NativelyNavigationBar.MAX_MEASURE_SIZE) {
                        throw JSONException("Invalid Android navigation icon size")
                    }
                    size.toInt()
                } else null
                fun itemPixels(key: String): Int? {
                    if (!style.has(key)) return null
                    val size = kotlin.math.floor(pixels(style.get(key)) + 0.5)
                    if (size > MAX_ITEM_PIXELS) throw JSONException("Invalid Android navigation $key")
                    return size.toInt()
                }
                fun boolean(key: String): Boolean? {
                    if (!style.has(key)) return null
                    return style.get(key) as? Boolean
                        ?: throw JSONException("Invalid Android navigation ")
                }
                val expandedWidth = when (style.opt("expandedIndicatorWidth")) {
                    "matchAvailable" -> NavigationBarView.ACTIVE_INDICATOR_WIDTH_MATCH_PARENT
                    "wrapContent" -> NavigationBarView.ACTIVE_INDICATOR_WIDTH_WRAP_CONTENT
                    else -> itemPixels("expandedIndicatorWidth")
                }
                val labelMaxLines = if (style.has("labelMaxLines")) {
                    val value = style.get("labelMaxLines") as? Int
                    if (value == null || value < 1) throw JSONException("Invalid Android navigation label max lines")
                    value
                } else null
                appearance.copy(
                    indicatorCorners = corners,
                    ripple = colors("ripple", 8),
                    activeLabel = label("activeLabel"),
                    inactiveLabel = label("inactiveLabel"),
                    labelTint = colors("labelTint", 3),
                    iconTint = colors("iconTint", 3),
                    iconSize = iconSize,
                    shadowColor = if (style.has("shadowColor")) color(style.get("shadowColor")) else null,
                    indicatorWidth = itemPixels("indicatorWidth"),
                    indicatorHeight = itemPixels("indicatorHeight"),
                    indicatorHorizontalMargin = itemPixels("indicatorHorizontalMargin"),
                    itemPaddingTop = itemPixels("itemPaddingTop"),
                    itemPaddingBottom = itemPixels("itemPaddingBottom"),
                    labelMaxLines = labelMaxLines,
                    expandedIndicatorWidth = expandedWidth,
                    expandedIndicatorHeight = itemPixels("expandedIndicatorHeight"),
                    expandedIndicatorHorizontalMargin = itemPixels("expandedIndicatorHorizontalMargin"),
                    activeIndicatorEnabled = boolean("activeIndicatorEnabled"),
                    labelFontScalingEnabled = boolean("labelFontScalingEnabled"),
                    activeIndicatorLabelPadding = itemPixels("activeIndicatorLabelPadding"),
                    iconLabelHorizontalSpacing = itemPixels("iconLabelHorizontalSpacing"),
                )
            } else appearance
            return NavigationBarOptions(labels, strings("tooltips"), enabled,
                resolvedAppearance,
                rightToLeft, strings("badges"))
        }
    }
}

private fun applyNavigationBadge(
    bar: BottomNavigationView,
    itemId: Int,
    value: String?,
) {
    if (value == null) {
        bar.removeBadge(itemId)
        return
    }
    bar.getOrCreateBadge(itemId).apply {
        if (value.isEmpty()) clearText() else text = value
    }
}

private fun clearSuppressedNavigationTooltips(bar: BottomNavigationView, tooltips: List<String?>?) {
    tooltips?.forEachIndexed { index, tooltip ->
        if (tooltip == "") {
            bar.findViewById<View>(index + 1)?.let { TooltipCompat.setTooltipText(it, null) }
        }
    }
}

/** Independent drawable instances let the native checked state choose its image. */
private fun navigationDestinationIcon(context: Context, ordinary: String, selected: String?): Drawable {
    fun glyph(encoded: String): Drawable {
        val value = JSONArray(encoded)
        return NativelyTextStyleResolver.bundledGlyph(
            context, value.getString(0), value.getInt(1), value.getDouble(2),
            false, context.resources.displayMetrics.density,
        )
    }
    if (selected == null) return glyph(ordinary)
    return StateListDrawable().apply {
        addState(intArrayOf(android.R.attr.state_checked), glyph(selected))
        addState(intArrayOf(), glyph(ordinary))
    }
}

/** A native bar with application-owned selection and an independent Dart body. */
internal class NativelyNavigationBar(
    context: Context,
    private val onIntent: (Byte) -> Unit,
) : FrameLayout(context) {
    private val bar = BottomNavigationView(context)
    private val artwork = NativelyTabArtwork(bar)
    private val originalBottomPadding = bar.paddingBottom
    private val defaultLabelVisibility = bar.labelVisibilityMode
    private val defaultElevation = bar.elevation
    private var configuration: Configuration? = null
    private var theme: NativelyThemePalette? = null

    init {
        // The standalone slot supplies the locally effective safe area.
        ViewCompat.setOnApplyWindowInsetsListener(bar, null)
        addView(bar, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
        bar.setOnItemSelectedListener { item ->
            reportIntent(item.itemId)
            false
        }
        bar.setOnItemReselectedListener { item -> reportIntent(item.itemId) }
        applyTheme(null)
    }

    val destinationCount: Int get() = configuration?.destinations?.size ?: 0

    fun projectArtwork(images: Map<Int, Bitmap?>) {
        artwork.project(images) { index ->
            configuration?.destinations?.getOrNull(index)?.let {
                navigationDestinationIcon(context, it.glyph, it.selectedGlyph)
            }
        }
    }

    private fun reportIntent(itemId: Int) {
        val model = configuration ?: return
        val index = itemId - 1
        if (model.acceptsIntents && model.destinations.getOrNull(index)?.enabled == true) {
            onIntent(index.toByte())
        }
    }

    fun applyTheme(theme: NativelyThemePalette?) {
        this.theme = theme
        (configuration?.appearance ?: NavigationBarAppearance()).applyTo(bar, theme, defaultElevation)
    }

    fun setBottomInset(inset: Int) {
        bar.setPaddingRelative(bar.paddingStart, bar.paddingTop, bar.paddingEnd, originalBottomPadding + inset)
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        applyTheme(theme)
    }

    fun configure(model: Configuration) {
        val prior = configuration
        configuration = model
        bar.labelVisibilityMode = model.labels ?: defaultLabelVisibility
        bar.layoutDirection = if (model.rightToLeft) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        for (index in bar.menu.size() - 1 downTo model.destinations.size) {
            bar.removeBadge(index + 1)
            bar.menu.removeItem(index + 1)
        }
        model.destinations.forEachIndexed { index, destination ->
            val id = index + 1
            val item = bar.menu.findItem(id) ?: bar.menu.add(0, id, index, destination.title)
            val previous = prior?.destinations?.getOrNull(index)
            if (previous?.title != destination.title) item.title = destination.title
            if (previous?.glyph != destination.glyph || previous?.selectedGlyph != destination.selectedGlyph) {
                item.icon = navigationDestinationIcon(context, destination.glyph, destination.selectedGlyph)
            }
            val enabled = model.acceptsIntents && destination.enabled
            if (item.isEnabled != enabled) item.isEnabled = enabled
            val tooltip = model.tooltips?.get(index)
            if (prior?.tooltips?.getOrNull(index) != tooltip) MenuItemCompat.setTooltipText(item, tooltip)
            val badge = model.badges?.get(index)
            if (prior?.badges?.getOrNull(index) != badge) applyNavigationBadge(bar, id, badge)
        }
        if (prior?.appearance != model.appearance) {
            applyTheme(theme)
        } else if (prior.badges != model.badges) {
            NativelyThemePalette.applyNavigationBadgeColors(bar, theme, model.appearance.badgeAppearance)
        }
        bar.menu.findItem(model.selected + 1).isChecked = true
        clearSuppressedNavigationTooltips(bar, model.tooltips)
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        super.onLayout(changed, left, top, right, bottom)
        clearSuppressedNavigationTooltips(bar, configuration?.tooltips)
    }

    data class Destination(val title: String, val glyph: String, val enabled: Boolean, val selectedGlyph: String? = null)
    data class Configuration(
        val selected: Int,
        val acceptsIntents: Boolean,
        val rightToLeft: Boolean,
        val destinations: List<Destination>,
        val labels: Int? = null,
        val tooltips: List<String?>? = null,
        val appearance: NavigationBarAppearance = NavigationBarAppearance(),
        val badges: List<String?>? = null,
    )

    companion object {
        // MeasureSpec packs its mode into the two high bits.
        internal const val MAX_MEASURE_SIZE = 0x3fffffff

        fun measureHeight(
            context: Context,
            configuration: Configuration,
            width: Int,
            maxHeight: Int?,
        ): Int {
            val view = NativelyNavigationBar(context) {}
            view.configure(configuration)
            val parentWidth = MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY)
            // Material takes the size from a loose height spec. An
            // UNSPECIFIED spec of zero measures only its minimum height.
            val parentHeight = MeasureSpec.makeMeasureSpec(
                maxHeight ?: MAX_MEASURE_SIZE, MeasureSpec.AT_MOST,
            )
            val bar = view.bar
            bar.measure(parentWidth, parentHeight)
            bar.layout(0, 0, bar.measuredWidth, bar.measuredHeight)
            // An attached Material bar resolves its indicator from the item
            // width after layout. Apply the same themed height through the
            // public setter once the detached items have real widths.
            bar.itemActiveIndicatorHeight = bar.itemActiveIndicatorHeight
            bar.measure(parentWidth, parentHeight)
            return bar.measuredHeight
        }

        fun decode(context: Context, value: String): Configuration? = try {
            val input = JSONArray(value)
            if (input.length() !in 4..5) throw JSONException("Invalid navigation bar")
            val selected = input.get(0) as? Int ?: throw JSONException("Invalid selection index")
            val active = input.get(1) as? Boolean ?: throw JSONException("Invalid bar enablement")
            val rtl = input.get(2) as? Boolean ?: throw JSONException("Invalid layout direction")
            val items = input.getJSONArray(3)
            if (items.length() !in 2..5 || selected !in 0 until items.length()) {
                throw JSONException("Invalid navigation destination count or selection")
            }
            val destinations = (0 until items.length()).map { index ->
                val row = items.getJSONArray(index)
                val title = row.get(0) as? String ?: throw JSONException("Invalid destination title")
                val glyph = row.get(2) as? String ?: throw JSONException("Invalid destination glyph")
                val enabled = row.get(3) as? Boolean ?: throw JSONException("Invalid destination enablement")
                if ((row.length() != 4 && row.length() != 6) || title.isEmpty() || !row.isNull(1)) {
                    throw JSONException("Invalid Android navigation destination")
                }
                NativelyTextStyleResolver.glyphLabel(context, glyph)
                val selectedGlyph = if (row.length() == 6) {
                    require(row.isNull(4))
                    (row.get(5) as? String ?: error("Invalid selected destination glyph")).also {
                        NativelyTextStyleResolver.glyphLabel(context, it)
                    }
                } else null
                Destination(title, glyph, enabled, selectedGlyph)
            }
            val options = if (input.length() == 5)
                NavigationBarOptions.decode(input.get(4), items.length(), false, context.resources.displayMetrics.density)
                else NavigationBarOptions()
            Configuration(selected, active, rtl, destinations, options.labels, options.tooltips,
                options.appearance, options.badges)
        } catch (_: IllegalArgumentException) {
            null
        } catch (_: JSONException) {
            null
        } catch (_: IllegalStateException) {
            null
        }
    }
}

/** The registered body roots stay canonical. The platform bar supplies its occupied height. */
internal class NativelyTabShell(
    context: Context,
    private val host: NativelyAndroidHost,
    private val nodeId: Long,
) : FrameLayout(context) {
    private val body = FrameLayout(context)
    private val bar = BottomNavigationView(context)
    private val artwork = NativelyTabArtwork(bar)
    private val defaultLabelVisibility = bar.labelVisibilityMode
    private val defaultElevation = bar.elevation
    private var configuration: Configuration? = null
    private var theme: NativelyThemePalette? = null
    private var lastViewport: ByteArray? = null
    private var viewportScheduled = false

    internal val paneRoots: List<Long> get() = configuration?.destinations?.map { it.root } ?: emptyList()
    internal val selectedPane: Long? get() = configuration?.let { it.destinations[it.selected].root }

    init {
        addView(body)
        addView(bar)
        bar.setOnItemSelectedListener { item ->
            reportIntent(item.itemId)
            false
        }
        bar.setOnItemReselectedListener { item -> reportIntent(item.itemId) }
        applyTheme(null)
    }

    val destinationCount: Int get() = configuration?.destinations?.size ?: 0

    fun projectArtwork(images: Map<Int, Bitmap?>) {
        artwork.project(images) { index ->
            configuration?.destinations?.getOrNull(index)?.let {
                navigationDestinationIcon(context, it.glyph, it.selectedGlyph)
            }
        }
    }

    private fun reportIntent(itemId: Int) {
        val index = itemId - FIRST_ITEM
        val current = configuration ?: return
        if (current.destinations.getOrNull(index)?.enabled != true) return
        host.dispatch(nodeId, "tabIntent", byteArrayOf(index.toByte()))
    }

    fun applyTheme(theme: NativelyThemePalette?) {
        this.theme = theme
        (configuration?.appearance ?: NavigationBarAppearance()).applyTo(bar, theme, defaultElevation)
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        applyTheme(theme)
    }

    fun configure(next: Configuration) {
        val prior = configuration
        check(prior == null || paneRoots == next.destinations.map { it.root })
        val panes = next.destinations.map { host.registry.getValue(it.root) }
        check(panes.all { it.parent == null || it.parent === body })
        for (pane in panes) {
            if (pane.parent == null) {
                body.addView(pane, LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            }
        }
        bar.labelVisibilityMode = next.labels ?: defaultLabelVisibility
        bar.layoutDirection = when (next.rightToLeft) {
            true -> View.LAYOUT_DIRECTION_RTL
            false -> View.LAYOUT_DIRECTION_LTR
            null -> View.LAYOUT_DIRECTION_INHERIT
        }
        if (prior?.destinations != next.destinations || prior?.tooltips != next.tooltips ||
            prior?.badges != next.badges) {
            next.destinations.forEachIndexed { index, destination ->
                val id = FIRST_ITEM + index
                val item = bar.menu.findItem(id) ?: bar.menu.add(0, id, index, destination.title)
                val previous = prior?.destinations?.getOrNull(index)
                if (previous?.title != destination.title) item.title = destination.title
                if (previous?.glyph != destination.glyph || previous?.selectedGlyph != destination.selectedGlyph) {
                    item.icon = navigationDestinationIcon(context, destination.glyph, destination.selectedGlyph)
                }
                if (item.isEnabled != destination.enabled) item.isEnabled = destination.enabled
                val tooltip = next.tooltips?.get(index)
                if (prior?.tooltips?.getOrNull(index) != tooltip) MenuItemCompat.setTooltipText(item, tooltip)
                val badge = next.badges?.get(index)
                if (prior?.badges?.getOrNull(index) != badge) applyNavigationBadge(bar, id, badge)
            }
        }
        configuration = next
        if (prior?.appearance != next.appearance) {
            applyTheme(theme)
        } else if (prior.badges != next.badges) {
            NativelyThemePalette.applyNavigationBadgeColors(bar, theme, next.appearance.badgeAppearance)
        }
        panes.forEachIndexed { index, pane ->
            val active = index == next.selected
            pane.visibility = if (active) VISIBLE else INVISIBLE
            pane.importantForAccessibility = if (active) IMPORTANT_FOR_ACCESSIBILITY_AUTO
                else IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        }
        bar.menu.findItem(FIRST_ITEM + next.selected).isChecked = true
        clearSuppressedNavigationTooltips(bar, next.tooltips)
        if (prior?.selected != next.selected) lastViewport = null
        requestLayout()
        scheduleViewport()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val width = MeasureSpec.getSize(widthMeasureSpec)
        val height = MeasureSpec.getSize(heightMeasureSpec)
        val exactWidth = MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY)
        bar.measure(exactWidth, MeasureSpec.makeMeasureSpec(height, MeasureSpec.AT_MOST))
        val bodyHeight = (height - bar.measuredHeight).coerceAtLeast(0)
        body.measure(exactWidth, MeasureSpec.makeMeasureSpec(bodyHeight, MeasureSpec.EXACTLY))
        setMeasuredDimension(width, height)
    }

    override fun onLayout(changed: Boolean, left: Int, top: Int, right: Int, bottom: Int) {
        val width = right - left
        val height = bottom - top
        val bodyHeight = (height - bar.measuredHeight).coerceAtLeast(0)
        body.layout(0, 0, width, bodyHeight)
        bar.layout(0, bodyHeight, width, height)
        clearSuppressedNavigationTooltips(bar, configuration?.tooltips)
        scheduleViewport()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        scheduleViewport()
    }

    internal fun publicationDidComplete() = scheduleViewport()

    private fun scheduleViewport() {
        if (viewportScheduled) return
        viewportScheduled = true
        post {
            viewportScheduled = false
            if (host.isStagedPublicationNode(nodeId)) return@post
            val state = configuration ?: return@post
            val pane = host.registry[state.destinations[state.selected].root] ?: return@post
            if (!pane.isAttachedToWindow || !pane.isShown || pane.width <= 0 || pane.height <= 0) return@post
            val payload = byteArrayOf(state.selected.toByte()) + host.sampleEnvironment(pane).encodeRoot()
            if (lastViewport?.contentEquals(payload) == true) return@post
            lastViewport = payload
            host.dispatch(nodeId, "tabViewport", payload)
        }
    }

    fun detachPanes() {
        configuration = null
        body.removeAllViews()
    }

    data class Destination(
        val root: Long, val title: String, val glyph: String,
        val selectedGlyph: String? = null, val enabled: Boolean = true,
    )
    data class Configuration(
        val selected: Int, val destinations: List<Destination>,
        val labels: Int? = null, val tooltips: List<String?>? = null,
        val appearance: NavigationBarAppearance = NavigationBarAppearance(),
        val rightToLeft: Boolean? = null,
        val badges: List<String?>? = null,
    )

    companion object {
        private const val FIRST_ITEM = 1

        fun decode(context: Context, value: String): Configuration? = try {
            val array = JSONArray(value)
            if (array.length() !in 2..3) throw JSONException("Invalid navigation shell")
            val selected = array.getInt(0)
            val items = array.getJSONArray(1)
            if (items.length() !in 2..5 || selected !in 0 until items.length()) {
                throw JSONException("Invalid navigation destination count or selection")
            }
            val options = if (array.length() == 3)
                NavigationBarOptions.decode(array.get(2), items.length(), true, context.resources.displayMetrics.density)
                else NavigationBarOptions()
            val destinations = (0 until items.length()).map { index ->
                val row = items.getJSONArray(index)
                val root = row.getLong(0)
                val title = row.getString(1)
                val glyph = row.getString(3)
                if ((row.length() != 4 && row.length() != 6) || root <= 0 || title.isEmpty() || !row.isNull(2)) {
                    throw JSONException("Invalid Android navigation destination")
                }
                NativelyTextStyleResolver.glyphLabel(context, glyph)
                val selectedGlyph = if (row.length() == 6) {
                    require(row.isNull(4))
                    (row.get(5) as? String ?: error("Invalid selected destination glyph")).also {
                        NativelyTextStyleResolver.glyphLabel(context, it)
                    }
                } else null
                Destination(root, title, glyph, selectedGlyph, options.enabled?.get(index) ?: true)
            }
            if (destinations.map { it.root }.toSet().size != destinations.size) {
                throw JSONException("Duplicate navigation pane")
            }
            Configuration(selected, destinations, options.labels, options.tooltips,
                options.appearance, options.rightToLeft, options.badges)
        } catch (_: IllegalArgumentException) {
            null
        } catch (_: JSONException) {
            null
        } catch (_: IllegalStateException) {
            null
        }
    }
}

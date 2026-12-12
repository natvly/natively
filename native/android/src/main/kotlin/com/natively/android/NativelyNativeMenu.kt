package com.natively.android

import android.content.Context
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.graphics.Rect
import android.view.ViewGroup
import androidx.compose.ui.window.PopupProperties
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import android.view.View
import android.view.ViewTreeObserver
import android.widget.FrameLayout
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.painter.BitmapPainter
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.compose.ui.unit.*
import org.json.JSONObject

/** Immutable projection prepared before live mutations; callbacks stay with the existing host. */
internal data class NativelyNativeMenu(val enabled: Boolean, val rows: List<Row>, val owner: Long, val theme: NativelyThemePalette? = null) {
    data class Row(val token: Long, val label: String, val enabled: Boolean,
        val checked: Boolean?, val icon: Drawable?, val tint: Int?, val children: List<Row>? = null,
        val style: Style? = null, val destructive: Boolean = false, val tintValue: NativelyColor? = null)

    data class Typography(val fontSize: Double?, val fontWeight: Int?, val fontStyle: Int?, val fontFamily: String?)
    data class Style(val foregroundColor: NativelyColor?, val backgroundColor: NativelyColor?, val textStyle: Typography?,
        val padding: List<Double>?, val iconSize: Double?)

    fun selectable(token: Long): Boolean {
        fun contains(rows: List<Row>): Boolean = rows.any { it.enabled && (it.children?.let { child -> contains(child) } ?: (it.token == token)) }
        return enabled && contains(rows)
    }

    val canOpen get() = enabled && rows.isNotEmpty()

    companion object {
        private fun JSONObject.exact(vararg names: String) {
            require(keys().asSequence().toSet() == names.toSet())
        }
        private fun JSONObject.bool(name: String): Boolean = (get(name) as? Boolean) ?: error("Expected boolean")
        private fun JSONObject.integer(name: String): Long = when (val v = get(name)) {
            is Int -> v.toLong()
            is Long -> v
            else -> error("Expected integer")
        }
        private fun JSONObject.dimension(name: String): Double? {
            if (isNull(name)) return null
            val value = get(name) as? Number ?: error("Expected number")
            return value.toDouble().also { require(it.isFinite() && it >= 0) }
        }
        private fun JSONObject.color(name: String): NativelyColor? = if (isNull(name)) null else
            NativelyColor.decodeRecord(get(name))

        private fun parseStyle(json: JSONObject): Style {
            json.exact("foregroundColor", "backgroundColor", "textStyle", "padding", "iconSize")
            val text = if (json.isNull("textStyle")) null else json.getJSONObject("textStyle").let {
                it.exact("fontSize", "fontWeight", "fontStyle", "fontFamily")
                val weight = if (it.isNull("fontWeight")) null else it.integer("fontWeight").also { v -> require(v in 100L..900L && v % 100L == 0L) }.toInt()
                val style = if (it.isNull("fontStyle")) null else it.integer("fontStyle").also { v -> require(v in 0L..1L) }.toInt()
                val family = if (it.isNull("fontFamily")) null else it.get("fontFamily") as? String ?: error("Expected family")
                Typography(it.dimension("fontSize"), weight, style, family)
            }
            val padding = if (json.isNull("padding")) null else json.getJSONArray("padding").let { array ->
                require(array.length() == 4)
                (0..3).map { (array.get(it) as? Number ?: error("Expected inset")).toDouble().also { v -> require(v.isFinite() && v >= 0) } }
            }
            return Style(json.color("foregroundColor"), json.color("backgroundColor"), text, padding, json.dimension("iconSize"))
        }

        fun parse(context: Context, encoded: String, minimumVersion: Int = 2): NativelyNativeMenu {
            val json = JSONObject(encoded)
            val version = json.integer("version")
            require(version in minimumVersion.toLong()..5L)
            json.exact("version", "owner", "enabled", "iosPreferredElementSize", "items")
            val text = json.get("owner") as? String ?: error("Expected owner")
            require(text.matches(Regex("[0-7][0-9a-f]{15}")))
            val owner = text.toLong(16).also { require(it > 0) }
            require(json.isNull("iosPreferredElementSize") || json.integer("iosPreferredElementSize") in 1L..3L)
            val array = json.getJSONArray("items")
            val tokens = HashSet<Long>()
            fun rows(array: org.json.JSONArray): List<Row> = (0 until array.length()).map { index ->
                val row = array.getJSONObject(index)
                if (version == 5L) row.exact("token", "label", "enabled", "checked", "icon", "iconColor", "children", "style", "destructive")
                else if (version == 4L) row.exact("token", "label", "enabled", "checked", "icon", "iconColor", "children", "style")
                else if (version == 3L) row.exact("token", "label", "enabled", "checked", "icon", "iconColor", "children")
                else row.exact("token", "label", "enabled", "checked", "icon", "iconColor")
                val tokenText = row.get("token") as? String ?: error("Expected token")
                require(tokenText.matches(Regex("[0-7][0-9a-f]{15}")))
                val token = tokenText.toLong(16)
                require(token > 0 && tokens.add(token))
                val label = row.get("label") as? String ?: error("Expected label")
                require(label.isNotBlank())
                val checked = if (row.isNull("checked")) null else row.bool("checked")
                val tintValue = if (row.isNull("iconColor")) null else NativelyColor.decodeRecord(row.get("iconColor"))
                val tint = tintValue?.toArgb(context)
                val icon = if (row.isNull("icon")) null else {
                    val resource = row.getJSONObject("icon")
                    resource.exact("kind", "selector", "codePoint", "mirror")
                    require(resource.get("kind") == "glyph")
                    val code = resource.integer("codePoint")
                    require(code in 0L..0x10ffffL && code !in 0xd800L..0xdfffL)
                    NativelyTextStyleResolver.bundledGlyph(context, resource.get("selector") as String,
                        code.toInt(), 24.0, resource.bool("mirror"), context.resources.displayMetrics.density)
                }
                val enabled = row.bool("enabled")
                val children = if (version >= 3L && !row.isNull("children")) rows(row.getJSONArray("children")) else null
                require(children == null || checked == null && enabled == children.isNotEmpty())
                val style = if (version >= 4L && !row.isNull("style")) {
                    require(checked == null && children == null)
                    parseStyle(row.getJSONObject("style"))
                } else null
                val destructive = version == 5L && row.bool("destructive")
                require(!destructive || checked == null && children == null)
                Row(token, label, enabled, checked, icon, tint, children, style, destructive, tintValue)

            }
            return NativelyNativeMenu(json.bool("enabled"), rows(array), owner)
        }
    }
}

/** Native popup hosting under the existing root/lifecycle owner; never measures Natively content. */
internal class NativelyAppBarMenu(private val bar: ViewGroup) {
    private var expanded by mutableStateOf(false)
    private var bounds by mutableStateOf(IntRect.Zero)
    private var snapshot by mutableStateOf<NativelyNativeMenu?>(null)
    private var dark by mutableStateOf(false)
    private var anchor: View? = null
    private class Presentation(val select: (Long) -> Unit, val observe: (Boolean) -> Unit) { var entered = false }
    private var presentation by mutableStateOf<Presentation?>(null)
    private val host = ComposeView(bar.context)
    private var observer: ViewTreeObserver? = null
    private val track = ViewTreeObserver.OnPreDrawListener {
        val view = anchor
        if (expanded && (view == null || !view.isShown || !view.isAttachedToWindow || !view.getGlobalVisibleRect(Rect()))) dismiss()
        else if (expanded && view != null) updateBounds(view)
        true
    }

    init {
        host.isClickable = false
        host.isFocusable = false
        host.setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed)
        bar.addView(host, FrameLayout.LayoutParams(1, 1))
        host.setContent {
            val nativeColors = if (dark) darkColorScheme() else expressiveLightColorScheme()
            MaterialExpressiveTheme(colorScheme = snapshot?.theme?.composeColors(nativeColors) ?: nativeColors) {
                val native = MenuDefaults.rememberDropdownMenuPopupPositionProvider(MenuAnchorPosition.Below)
                val adapter = remember(native) {
                    object : DropdownMenuPopupPositionProvider {
                        override val transformOrigin: TransformOrigin get() = native.transformOrigin
                        override fun calculatePosition(anchorBounds: IntRect, windowSize: IntSize,
                            layoutDirection: LayoutDirection, popupContentSize: IntSize): IntOffset =
                            native.calculatePosition(bounds, windowSize, layoutDirection, popupContentSize)
                    }
                }
                Box {
                    val current = presentation
                    SideEffect {
                        // If closed before Popup entered composition, there is no
                        // popup disposal callback to release the native request.
                        if (!expanded && current != null && !current.entered && presentation === current) {
                            presentation = null
                            current.observe(false)
                        }
                    }
                    DropdownMenuPopup(expanded, ::dismiss, popupPositionProvider = adapter) {
                        if (current != null) DisposableEffect(current) {
                            current.entered = true
                            current.observe(true)
                            onDispose {
                                if (presentation === current) presentation = null
                                current.observe(false)
                            }
                        }
                        MenuRows(snapshot?.rows.orEmpty()) { token ->
                            val callback = current?.select
                            dismiss()
                            callback?.invoke(token)
                        }

                    }
                }
            }
        }
    }

    private fun NativelyColor.composeColor(context: Context): androidx.compose.ui.graphics.Color {
        if (expression != null) return resolved(context).composeColor(context)
        val nativeSpace = when (space) {
            2 -> androidx.compose.ui.graphics.colorspace.ColorSpaces.DisplayP3
            1 -> androidx.compose.ui.graphics.colorspace.ColorSpaces.ExtendedSrgb
            else -> androidx.compose.ui.graphics.colorspace.ColorSpaces.Srgb
        }
        return androidx.compose.ui.graphics.Color(red.toFloat(), green.toFloat(), blue.toFloat(), alpha.toFloat(), nativeSpace)
    }

    @Composable
    private fun MenuRows(rows: List<NativelyNativeMenu.Row>, select: (Long) -> Unit) {
        DropdownMenuGroup(MenuDefaults.groupShape(0, 1), modifier = Modifier.verticalScroll(rememberScrollState())) {
            rows.forEachIndexed { index, row -> key(row.token) {
                val leading: (@Composable () -> Unit)? = (row.icon as? BitmapDrawable)?.let { drawable ->
                    { Icon(BitmapPainter(drawable.bitmap.asImageBitmap()), null,
                        Modifier.size(row.style?.iconSize?.toFloat()?.dp ?: MenuDefaults.LeadingIconSize),
                        tint = row.tintValue?.let { it.composeColor(LocalContext.current) } ?: row.tint?.let { androidx.compose.ui.graphics.Color(it) }
                            ?: if (row.destructive && row.enabled) MaterialTheme.colorScheme.error else LocalContentColor.current) }
                }
                if (row.children != null) {
                    Box {
                        val interaction = remember { MutableInteractionSource() }
                        val hovered by interaction.collectIsHoveredAsState()
                        var childOpen by remember { mutableStateOf(false) }
                        DropdownMenuItem(onClick = { childOpen = !childOpen }, text = { Text(row.label) },
                            shape = MenuDefaults.itemShape(index, rows.size).shape,
                            leadingIcon = leading, enabled = row.enabled, interactionSource = interaction,
                            // Pinned natively_widgets Icons.chevron_right; the legacy
                            // Material web-font code point selects another glyph.
                            trailingContent = { NativeMenuGlyph(0xe15f, MenuDefaults.TrailingIconSize) })
                        DropdownMenuPopup(expanded = row.enabled && (childOpen || hovered),
                            onDismissRequest = { childOpen = false },
                            popupPositionProvider = MenuDefaults.rememberDropdownMenuPopupPositionProvider(MenuAnchorPosition.End),
                            properties = PopupProperties(focusable = true)) {
                            MenuRows(row.children, select)
                        }
                    }
                } else if (row.checked != null) {
                    CheckableDropdownMenuItem(checked = row.checked, onCheckedChange = { select(row.token) },
                        text = { Text(row.label) }, shapes = MenuDefaults.itemShape(index, rows.size),
                        leadingIcon = leading, enabled = row.enabled,
                        trailingContent = if (row.checked) { { NativeMenuGlyph(0xe156, MenuDefaults.TrailingIconSize) } } else null)
                } else {
                    val style = row.style
                    val typography = style?.textStyle
                    val context = LocalContext.current
                    val defaults = MenuDefaults.itemColors()
                    val colors = defaults.copy(
                        textColor = style?.foregroundColor?.let { it.composeColor(context) }
                            ?: if (row.destructive) MaterialTheme.colorScheme.error else defaults.textColor,
                        disabledTextColor = style?.foregroundColor?.let { it.composeColor(context) } ?: defaults.disabledTextColor,
                        containerColor = style?.backgroundColor?.let { it.composeColor(context) } ?: defaults.containerColor,
                        disabledContainerColor = style?.backgroundColor?.let { it.composeColor(context) } ?: defaults.disabledContainerColor)
                    val padding = style?.padding?.let {
                        PaddingValues.Absolute(it[0].toFloat().dp, it[1].toFloat().dp,
                            it[2].toFloat().dp, it[3].toFloat().dp)
                    } ?: MenuDefaults.DropdownMenuSelectableItemContentPadding
                    DropdownMenuItem(onClick = { select(row.token) }, text = {
                        val baseText = LocalTextStyle.current
                        val textStyle = baseText.copy(
                            fontSize = typography?.fontSize?.toFloat()?.sp ?: baseText.fontSize,
                            fontWeight = typography?.fontWeight?.let { FontWeight(it) } ?: baseText.fontWeight,
                            fontStyle = typography?.fontStyle?.let {
                                if (it == 1) FontStyle.Italic else FontStyle.Normal
                            } ?: baseText.fontStyle,
                            fontFamily = typography?.fontFamily?.let {
                                FontFamily(NativelyTextStyleResolver.resolveTypeface(context, it,
                                    typography.fontWeight ?: 0, typography.fontStyle ?: 0, null))
                            } ?: baseText.fontFamily)
                        Text(row.label, style = textStyle)
                    },
                        shape = MenuDefaults.itemShape(index, rows.size).shape, leadingIcon = leading, enabled = row.enabled,
                        colors = colors, contentPadding = padding)

                }
            } }
        }
    }

    @Composable
    private fun NativeMenuGlyph(code: Int, size: Dp) {
        val direction = androidx.compose.ui.platform.LocalLayoutDirection.current
        val drawable = remember(code, direction) {
            NativelyTextStyleResolver.bundledGlyph(bar.context,
                "[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]", code, 24.0,
                code == 0xe15f && direction == LayoutDirection.Rtl,
                bar.resources.displayMetrics.density) as BitmapDrawable
        }
        Icon(BitmapPainter(drawable.bitmap.asImageBitmap()), null, Modifier.size(size))
    }

    private fun updateBounds(view: View) {
        bounds = anchorBoundsInWindow(view) ?: run { dismiss(); return }
    }

    companion object {
        internal fun anchorBoundsInWindow(view: View): IntRect? {
            if (!view.isAttachedToWindow) return null
            val visible = Rect()
            if (!view.getGlobalVisibleRect(visible)) return null
            // The global visible rectangle is root-relative and includes ancestor
            // clipping. Local visible coordinates include the control's own
            // content scroll (notably TextView's); they are not its frame.
            val position = IntArray(2)
            view.rootView.getLocationInWindow(position)
            return IntRect(position[0] + visible.left, position[1] + visible.top,
                position[0] + visible.right, position[1] + visible.bottom)
        }
    }

    fun updateTheme(theme: NativelyThemePalette?) {
        snapshot = snapshot?.copy(theme = theme)
    }

    fun open(view: View, menu: NativelyNativeMenu, darkTheme: Boolean, onSelect: (Long) -> Unit, observe: (Boolean) -> Unit) {
        if (!menu.canOpen || !view.isShown || !view.isAttachedToWindow || !view.getGlobalVisibleRect(Rect())) return
        if (presentation != null) return
        // The AppBar's two-row search layout measures only its visible rows.
        // Place this passive native host as well so Compose can publish popup
        // coordinates. Its empty pixel never contributes Natively geometry.
        val pixel = View.MeasureSpec.makeMeasureSpec(1, View.MeasureSpec.EXACTLY)
        host.measure(pixel, pixel)
        host.layout(0, 0, 1, 1)
        host.layoutDirection = view.layoutDirection
        anchor = view
        snapshot = menu
        dark = darkTheme
        presentation = Presentation(onSelect, observe)
        updateBounds(view)
        observer = view.viewTreeObserver.also { it.addOnPreDrawListener(track) }
        expanded = true
    }

    fun dismiss() {
        expanded = false
        observer?.takeIf { it.isAlive }?.removeOnPreDrawListener(track)
        observer = null
        anchor = null
    }

    fun dispose() {
        dismiss()
        host.disposeComposition()
        bar.removeView(host)
        snapshot = null
    }
}

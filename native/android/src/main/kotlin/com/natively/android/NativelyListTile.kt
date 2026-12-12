package com.natively.android

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Typeface
import android.view.ContextThemeWrapper
import android.graphics.drawable.Drawable
import android.util.JsonReader
import android.util.JsonToken
import android.util.TypedValue
import android.view.LayoutInflater
import android.view.View
import android.view.ViewStub
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.view.ViewCompat
import com.google.android.material.R as MaterialR
import com.google.android.material.button.MaterialButton
import com.google.android.material.color.MaterialColors
import com.google.android.material.listitem.ListItemCardView
import com.google.android.material.listitem.ListItemLayout
import java.io.StringReader
import kotlin.math.roundToInt

internal class NativelyListTile(context: Context) : FrameLayout(context) {
    private fun resource(name: String, type: String): Int =
        resources.getIdentifier("natively_list_tile_$name", type, context.packageName).also { check(it != 0) }

    private val listItem = LayoutInflater.from(context).inflate(
        resources.getIdentifier("natively_list_tile", "layout", context.packageName), this, false,
    ) as ListItemLayout
    val card: ListItemCardView = listItem.findViewById(resource("card", "id"))
    private val title: TextView = listItem.findViewById(resource("title", "id"))
    private val subtitle: TextView = listItem.findViewById(resource("subtitle", "id"))
    private val leading: ImageView = listItem.findViewById(resource("leading", "id"))
    private val decoration: ImageView = listItem.findViewById(resource("decoration", "id"))
    private var standardBackground = standardCardBackground(context)
    private var segmentedBackground = card.cardBackgroundColor
    val leadingSlot = NativelyViewGroup(context)
    private val trailingSlot by lazy {
        NativelyViewGroup(context).apply { installSlot(this, decoration) }
    }
    private var sectionLabel: TextView? = null
    private val defaultTopPadding = card.contentPaddingTop
    private val defaultBottomPadding = card.contentPaddingBottom
    private val defaultMinimumHeight = card.minimumHeight
    private var titleDefaults = TextDefaults(title)
    private var subtitleDefaults = TextDefaults(subtitle)
    private var rowStyle: RowStyle? = null
    private var leadingTint: Int? = null
    private var trailingTint: Int? = null
    private var nativeLeadingTint = leading.imageTintList
    private var nativeTrailingTint = decoration.imageTintList
    private var mountedAccessory: MaterialButton? = null
    private var refreshedAccessoryColors: Pair<ColorStateList?, ColorStateList?>? = null

    val accessory: MaterialButton
        get() = mountedAccessory ?: (listItem.findViewById<ViewStub>(
            resource("accessory_stub", "id"),
        ).inflate() as MaterialButton).also { button ->
            mountedAccessory = button
            button.setOnClickListener { if (button.isEnabled) onTrailingTap?.invoke() }
            refreshedAccessoryColors?.let { (iconTint, rippleColor) ->
                button.iconTint = iconTint
                button.rippleColor = rippleColor
            }
        }

    var onTap: (() -> Unit)? = null
    var onTrailingTap: (() -> Unit)? = null
    private var hasAction = false
    private var ordinary = false
    var childSlots = ChildSlots()
        private set
    val hasLeadingSlot: Boolean get() = childSlots.leading

    fun childContainer(side: Int?): NativelyViewGroup =
        if (side == 1) trailingSlot else leadingSlot

    init {
        installSlot(leadingSlot, leading)
        addView(listItem)
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        listItem.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        card.isCheckable = false
        card.isSwipeEnabled = false
        card.setOnClickListener { if (card.isEnabled && hasAction) onTap?.invoke() }
        card.accessibilityDelegate = object : AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                info.className = if (hasAction) Button::class.java.name else TextView::class.java.name
            }
        }
    }

    private fun installSlot(slot: NativelyViewGroup, neighbor: View) {
        val stripe = neighbor.parent as LinearLayout
        slot.visibility = GONE
        slot.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        stripe.addView(slot, stripe.indexOfChild(neighbor),
            LinearLayout.LayoutParams(neighbor.layoutParams as LinearLayout.LayoutParams))
    }

    fun configure(input: Configuration) {
        layoutDirection = if (input.rtl) LAYOUT_DIRECTION_RTL else LAYOUT_DIRECTION_LTR
        val usedTrailingSlot = childSlots.trailing || input.trailingSize != null
        childSlots = input.childSlots
        configureSlot(leadingSlot, input.leadingSize)
        if (usedTrailingSlot) configureSlot(trailingSlot, input.trailingSize)
        if (input.position >= 5) {
            listItem.visibility = GONE
            configureLabel(input)
            return
        }
        sectionLabel?.visibility = GONE
        listItem.visibility = VISIBLE
        ordinary = input.position == 0
        card.setCardBackgroundColor(if (ordinary) standardBackground else segmentedBackground)
        listItem.updateAppearance(when (input.position) {
            2 -> ListItemLayout.POSITION_FIRST
            3 -> ListItemLayout.POSITION_MIDDLE
            4 -> ListItemLayout.POSITION_LAST
            else -> ListItemLayout.POSITION_SINGLE
        })
        val previousStyle = rowStyle
        rowStyle = input.style
        val verticalPadding = rowStyle?.padding?.let(::dp)
        if (previousStyle?.padding != null || verticalPadding != null) {
            card.setContentPadding(card.contentPaddingLeft, verticalPadding ?: defaultTopPadding,
                card.contentPaddingRight, verticalPadding ?: defaultBottomPadding)
        }
        if (previousStyle?.minimumHeight != null || rowStyle?.minimumHeight != null) {
            card.minimumHeight = maxOf(defaultMinimumHeight, rowStyle?.minimumHeight?.let(::dp) ?: 0)
        }
        val margin = if (input.position == 0) 0 else dp(16)
        val gap = if (input.position == 2 || input.position == 3) dp(2) else 0
        val params = listItem.layoutParams as LayoutParams
        params.setMargins(margin, 0, margin, gap)
        listItem.layoutParams = params
        hasAction = input.hasAction
        card.isEnabled = input.enabled
        card.isClickable = input.hasAction && input.enabled
        card.isFocusable = input.hasAction && input.enabled
        val name = listOfNotNull(input.titleLabel ?: input.title, input.subtitleLabel ?: input.subtitle)
            .joinToString(", ")
        card.contentDescription = name.ifEmpty { null }
        card.importantForAccessibility = if (name.isNotEmpty() || input.hasAction) {
            IMPORTANT_FOR_ACCESSIBILITY_YES
        } else {
            IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        applyText(title, input.title, input.enabled)
        applyText(subtitle, input.subtitle, input.enabled)
        if (rowStyle?.title != null || previousStyle?.title != null) {
            applyTextStyle(title, rowStyle?.title, titleDefaults)
        }
        if (rowStyle?.subtitle != null || previousStyle?.subtitle != null) {
            applyTextStyle(subtitle, rowStyle?.subtitle, subtitleDefaults)
        }
        leadingTint = input.leadingTint
        trailingTint = input.trailingTint
        applyIconTints()
        applyIcon(leading, input.leading, input.enabled)
        applyIcon(decoration, input.trailing.takeIf { input.trailingLabel == null }, input.enabled)

        val button = if (input.trailingLabel != null) accessory else mountedAccessory
        button?.apply {
            contentDescription = input.trailingLabel
            icon = input.trailing.takeIf { input.trailingLabel != null }
            visibility = if (input.trailingLabel == null) GONE else VISIBLE
            isEnabled = input.trailingEnabled
        }
    }

    private fun configureSlot(slot: View, size: Pair<Double, Double>?) {
        slot.visibility = if (size == null) GONE else VISIBLE
        if (size == null) return
        val params = slot.layoutParams as LinearLayout.LayoutParams
        params.width = dp(size.first)
        params.height = dp(size.second)
        slot.layoutParams = params
    }

    private fun configureLabel(input: Configuration) {
        val label = sectionLabel ?: TextView(context).also {
            it.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_YES
            it.gravity = android.view.Gravity.START
            addView(it, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
            sectionLabel = it
        }
        val footer = input.position == 7
        val style = if (footer) MaterialR.attr.textAppearanceBodySmall else MaterialR.attr.textAppearanceTitleSmall
        val value = android.util.TypedValue()
        if (context.theme.resolveAttribute(style, value, true)) label.setTextAppearance(value.resourceId)
        label.setTextColor(MaterialColors.getColor(label, MaterialR.attr.colorOnSurfaceVariant))
        label.setPaddingRelative(dp(32), dp(if (footer) 8 else 16), dp(32), dp(if (footer) 8 else 4))
        label.visibility = VISIBLE
        label.text = input.title
        label.contentDescription = input.titleLabel
        ViewCompat.setAccessibilityHeading(label, !footer)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).roundToInt()

    private fun dp(value: Double): Int = (value * resources.displayMetrics.density).roundToInt()

    private fun applyTextStyle(view: TextView, style: RowStyle.Text?, defaults: TextDefaults) {
        view.typeface = defaults.typeface
        view.setTextSize(TypedValue.COMPLEX_UNIT_PX, defaults.size)
        view.setTextColor(defaults.colors)
        if (style == null) return
        style.color?.let(view::setTextColor)
        style.size?.let { view.setTextSize(TypedValue.COMPLEX_UNIT_SP, it.toFloat()) }
        if (style.family != null || style.weight != null || style.italic != null) {
            view.typeface = NativelyTextStyleResolver.resolveTypeface(context, style.family, style.weight ?: 0,
                style.italic?.let { if (it) 1 else 0 } ?: -1, view.typeface)
        }
    }

    private data class TextDefaults(val typeface: Typeface?, val size: Float, val colors: ColorStateList) {
        constructor(view: TextView) : this(view.typeface, view.textSize, view.textColors)
    }

    private fun applyText(view: TextView, value: String?, enabled: Boolean) {
        view.text = value
        view.visibility = if (value == null) GONE else VISIBLE
        view.isEnabled = enabled
    }

    private fun applyIcon(view: ImageView, drawable: Drawable?, enabled: Boolean) {
        view.setImageDrawable(drawable)
        view.visibility = if (drawable == null) GONE else VISIBLE
        view.isEnabled = enabled
    }

    private fun applyIconTints() {
        leading.imageTintList = leadingTint?.let(ColorStateList::valueOf) ?: nativeLeadingTint
        decoration.imageTintList = trailingTint?.let(ColorStateList::valueOf) ?: nativeTrailingTint
    }

    fun refreshAppearance(reference: NativelyListTile) {
        segmentedBackground = reference.segmentedBackground
        standardBackground = reference.standardBackground
        card.setCardBackgroundColor(if (ordinary) standardBackground else segmentedBackground)
        card.rippleColor = reference.card.rippleColor
        titleDefaults = reference.titleDefaults
        subtitleDefaults = reference.subtitleDefaults
        applyTextStyle(title, rowStyle?.title, titleDefaults)
        applyTextStyle(subtitle, rowStyle?.subtitle, subtitleDefaults)
        nativeLeadingTint = reference.nativeLeadingTint
        nativeTrailingTint = reference.nativeTrailingTint
        applyIconTints()
        // Keep a refresh that happens before the first projected action mounts.
        val referenceAccessory = reference.accessory
        refreshedAccessoryColors = referenceAccessory.iconTint to referenceAccessory.rippleColor
        mountedAccessory?.let { button ->
            button.iconTint = referenceAccessory.iconTint
            button.rippleColor = referenceAccessory.rippleColor
        }
        sectionLabel?.setTextColor(MaterialColors.getColor(reference, MaterialR.attr.colorOnSurfaceVariant))
    }

    fun fit(width: Double, maxHeight: Double, density: Float): Double {
        val widthPx = (width * density).roundToInt()
        val height = if (maxHeight == -1.0) {
            MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED)
        } else {
            MeasureSpec.makeMeasureSpec((maxHeight * density).roundToInt(), MeasureSpec.AT_MOST)
        }
        measure(MeasureSpec.makeMeasureSpec(widthPx, MeasureSpec.EXACTLY), height)
        val fitted = measuredHeight.toDouble() / density
        return if (maxHeight == -1.0) fitted else minOf(maxHeight, fitted)
    }

    companion object {
        fun create(context: Context): NativelyListTile = NativelyListTile(ContextThemeWrapper(
            context.createConfigurationContext(context.resources.configuration),
            MaterialR.style.Theme_Material3Expressive_DayNight_NoActionBar,
        ))

        private fun standardCardBackground(context: Context): ColorStateList {
            // Read the selector used by a stock standard card without constructing one.
            val attributes = context.obtainStyledAttributes(
                null, intArrayOf(androidx.cardview.R.attr.cardBackgroundColor),
                MaterialR.attr.listItemCardViewStyle, MaterialR.style.Widget_Material3_ListItemCardView,
            )
            return try {
                attributes.getColorStateList(0)
            } finally {
                attributes.recycle()
            } ?: ListItemCardView(context).cardBackgroundColor
        }
    }

    internal data class RowStyle(
        val title: Text?,
        val subtitle: Text?,
        val padding: Double?,
        val minimumHeight: Double?,
    ) {
        data class Text(
            val color: Int?,
            val size: Double?,
            val weight: Int?,
            val italic: Boolean?,
            val family: String?,
        )
    }

    internal data class ChildSlots(
        val leading: Boolean = false,
        val trailing: Boolean = false,
        val tagged: Boolean = false,
    )

    private data class ProjectedIcon(val glyph: Drawable, val tint: Int?)

    internal data class Configuration(
        val rtl: Boolean,
        val position: Int,
        val title: String?,
        val subtitle: String?,
        val titleLabel: String?,
        val subtitleLabel: String?,
        val leading: Drawable?,
        val trailing: Drawable?,
        val trailingLabel: String?,
        val hasAction: Boolean,
        val enabled: Boolean,
        val trailingEnabled: Boolean,
        val leadingSize: Pair<Double, Double>? = null,
        val style: RowStyle? = null,
        val trailingSize: Pair<Double, Double>? = null,
        val taggedSlots: Boolean = false,
        val leadingTint: Int? = null,
        val trailingTint: Int? = null,
    ) {
        val childSlots: ChildSlots
            get() = ChildSlots(leadingSize != null, trailingSize != null, taggedSlots)

        companion object {
            fun decode(context: Context, descriptor: String): Configuration? = runCatching {
                require(descriptor.toByteArray(Charsets.UTF_8).size <= 32768)
                JsonReader(StringReader(descriptor)).use { reader ->
                    fun integer(): Int {
                        require(reader.peek() == JsonToken.NUMBER)
                        return reader.nextInt()
                    }
                    fun <T> nullable(read: () -> T): T? {
                        if (reader.peek() != JsonToken.NULL) return read()
                        reader.nextNull()
                        return null
                    }
                    fun string(): String {
                        require(reader.peek() == JsonToken.STRING)
                        return reader.nextString()
                    }
                    fun dimension(): Double {
                        require(reader.peek() == JsonToken.NUMBER)
                        return reader.nextDouble().also { require(it in 0.0..65535.0) }
                    }
                    fun slotDimensions(): Pair<Double, Double> {
                        reader.beginArray()
                        val size = dimension() to dimension()
                        reader.endArray()
                        return size
                    }
                    fun textStyle(): RowStyle.Text {
                        reader.beginArray()
                        val color = nullable {
                            NativelyColor.read(reader).toArgb(context)
                        }
                        val size = nullable(::dimension)
                        val weight = nullable(::integer)
                        val italic = nullable(reader::nextBoolean)
                        val family = nullable(::string)
                        reader.endArray()
                        require(size == null || size > 0)
                        require(weight == null || weight in 100..900 && weight % 100 == 0)
                        require(family == null || family.isNotBlank() && family.toByteArray(Charsets.UTF_8).size <= 512)
                        require(color != null || size != null || weight != null || italic != null || family != null)
                        return RowStyle.Text(color, size, weight, italic, family)
                    }
                    fun icon(): ProjectedIcon {
                        reader.beginArray()
                        require(integer() == 2)
                        val selector = string()
                        require(selector.isNotEmpty() && selector.length <= 512)
                        val codePoint = integer()
                        val mirror = reader.nextBoolean()
                        val tint = if (reader.hasNext()) {
                            NativelyColor.read(reader).toArgb(context)
                        } else null
                        reader.endArray()
                        val glyph = NativelyTextStyleResolver.bundledGlyph(context, selector, codePoint,
                            24.0, mirror, context.resources.displayMetrics.density)
                        return ProjectedIcon(glyph, tint)
                    }

                    reader.beginArray()
                    val version = integer()
                    val direction = integer()
                    val position = integer()
                    require(direction in 0..1 && when (version) {
                        1, 3, 4, 5 -> position in 0..4
                        2 -> position in 5..7
                        else -> false
                    })
                    val title = nullable(::string)
                    val subtitle = nullable(::string)
                    val titleLabel = nullable(::string)
                    val subtitleLabel = nullable(::string)
                    val leading = nullable(::icon)
                    val trailing = nullable(::icon)
                    val trailingLabel = nullable(::string)
                    val hasAction = reader.nextBoolean()
                    val enabled = reader.nextBoolean()
                    val trailingEnabled = reader.nextBoolean()
                    val leadingSize = when (version) {
                        3 -> dimension() to dimension()
                        4, 5 -> nullable(::slotDimensions)
                        else -> null
                    }
                    require(leadingSize == null || leading == null)
                    val trailingSize = if (version == 5) nullable(::slotDimensions) else null
                    if (version == 5) {
                        require(leadingSize != null || trailingSize != null)
                        require(trailingSize == null || trailing == null && trailingLabel == null && !trailingEnabled)
                    }
                    fun rowStyle(): RowStyle {
                        reader.beginArray()
                        val titleStyle = nullable(::textStyle)
                        val subtitleStyle = nullable(::textStyle)
                        val padding = nullable(::dimension)
                        val minimum = nullable(::dimension)
                        require(!reader.nextBoolean() && !reader.nextBoolean())
                        reader.nextNull()
                        reader.endArray()
                        require(titleStyle != null || subtitleStyle != null || padding != null || minimum != null)
                        require(title != null || titleStyle == null)
                        require(subtitle != null || subtitleStyle == null)
                        return RowStyle(titleStyle, subtitleStyle, padding, minimum)
                    }
                    val style = when (version) {
                        4 -> rowStyle()
                        5 -> nullable(::rowStyle)
                        else -> null
                    }
                    reader.endArray()
                    require(reader.peek() == JsonToken.END_DOCUMENT)
                    require((title != null || titleLabel == null) && (subtitle != null || subtitleLabel == null))
                    require(trailingLabel == null || trailingLabel.isNotBlank() && trailing != null && trailing.tint == null)
                    require(!trailingEnabled || trailingLabel != null)
                    if (version == 2) {
                        require(title != null && subtitle == null && leading == null && trailing == null && !hasAction && enabled)
                    }
                    Configuration(direction == 0, position, title, subtitle, titleLabel, subtitleLabel,
                        leading?.glyph, trailing?.glyph, trailingLabel, hasAction, enabled, trailingEnabled,
                        leadingSize, style, trailingSize, version == 5, leading?.tint, trailing?.tint)
                }
            }.getOrNull()
        }
    }
}

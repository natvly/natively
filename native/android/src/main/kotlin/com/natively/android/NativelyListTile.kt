package com.natively.android

import android.content.Context
import android.view.ContextThemeWrapper
import android.graphics.drawable.Drawable
import android.util.JsonReader
import android.util.JsonToken
import android.view.LayoutInflater
import android.view.View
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
    val accessory: MaterialButton = listItem.findViewById(resource("accessory", "id"))
    private val title: TextView = listItem.findViewById(resource("title", "id"))
    private val subtitle: TextView = listItem.findViewById(resource("subtitle", "id"))
    private val leading: ImageView = listItem.findViewById(resource("leading", "id"))
    private val decoration: ImageView = listItem.findViewById(resource("decoration", "id"))
    private var standardBackground = ListItemCardView(context).cardBackgroundColor
    private var segmentedBackground = card.cardBackgroundColor
    val leadingSlot = NativelyViewGroup(context)
    private var sectionLabel: TextView? = null

    var onTap: (() -> Unit)? = null
    var onTrailingTap: (() -> Unit)? = null
    private var hasAction = false
    private var ordinary = false
    var hasLeadingSlot = false
        private set

    init {
        val stripe = leading.parent as LinearLayout
        leadingSlot.visibility = GONE
        leadingSlot.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        stripe.addView(leadingSlot, stripe.indexOfChild(leading),
            LinearLayout.LayoutParams(leading.layoutParams as LinearLayout.LayoutParams))
        addView(listItem)
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        listItem.importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        card.isCheckable = false
        card.isSwipeEnabled = false
        card.setOnClickListener { if (card.isEnabled && hasAction) onTap?.invoke() }
        accessory.setOnClickListener { if (accessory.isEnabled) onTrailingTap?.invoke() }
        card.accessibilityDelegate = object : AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                info.className = if (hasAction) Button::class.java.name else TextView::class.java.name
            }
        }
    }

    fun configure(input: Configuration) {
        layoutDirection = if (input.rtl) LAYOUT_DIRECTION_RTL else LAYOUT_DIRECTION_LTR
        hasLeadingSlot = input.leadingSize != null
        val slotParams = leadingSlot.layoutParams as LinearLayout.LayoutParams
        input.leadingSize?.let { (width, height) ->
            val density = resources.displayMetrics.density
            slotParams.width = (width * density).roundToInt()
            slotParams.height = (height * density).roundToInt()
            leadingSlot.layoutParams = slotParams
        }
        leadingSlot.visibility = if (hasLeadingSlot) VISIBLE else GONE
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
        applyIcon(leading, input.leading, input.enabled)
        applyIcon(decoration, input.trailing.takeIf { input.trailingLabel == null }, input.enabled)

        accessory.contentDescription = input.trailingLabel
        accessory.icon = input.trailing.takeIf { input.trailingLabel != null }
        accessory.visibility = if (input.trailingLabel == null) GONE else VISIBLE
        accessory.isEnabled = input.trailingEnabled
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

    fun refreshAppearance(reference: NativelyListTile) {
        segmentedBackground = reference.segmentedBackground
        standardBackground = reference.standardBackground
        card.setCardBackgroundColor(if (ordinary) standardBackground else segmentedBackground)
        card.rippleColor = reference.card.rippleColor
        title.setTextColor(reference.title.textColors)
        subtitle.setTextColor(reference.subtitle.textColors)
        leading.imageTintList = reference.leading.imageTintList
        decoration.imageTintList = reference.decoration.imageTintList
        accessory.iconTint = reference.accessory.iconTint
        accessory.rippleColor = reference.accessory.rippleColor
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
    }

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
    ) {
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
                    fun icon(): Drawable {
                        reader.beginArray()
                        require(integer() == 2)
                        val selector = string()
                        require(selector.isNotEmpty() && selector.length <= 512)
                        val codePoint = integer()
                        val mirror = reader.nextBoolean()
                        reader.endArray()
                        return NativelyTextStyleResolver.bundledGlyph(context, selector, codePoint,
                            24.0, mirror, context.resources.displayMetrics.density)
                    }

                    reader.beginArray()
                    val version = integer()
                    val direction = integer()
                    val position = integer()
                    require(direction in 0..1 && (version == 1 && position in 0..4 ||
                        version == 2 && position in 5..7 || version == 3 && position == 0))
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
                    val leadingSize = if (version == 3) {
                        require(leading == null && reader.peek() == JsonToken.NUMBER)
                        val width = reader.nextDouble()
                        require(reader.peek() == JsonToken.NUMBER)
                        val height = reader.nextDouble()
                        require(width in 0.0..65535.0 && height in 0.0..65535.0)
                        width to height
                    } else null
                    reader.endArray()
                    require(reader.peek() == JsonToken.END_DOCUMENT)
                    require((title != null || titleLabel == null) && (subtitle != null || subtitleLabel == null))
                    require(trailingLabel == null || trailingLabel.isNotBlank() && trailing != null)
                    require(!trailingEnabled || trailingLabel != null)
                    if (version == 2) {
                        require(title != null && subtitle == null && leading == null && trailing == null && !hasAction && enabled)
                    }
                    Configuration(direction == 0, position, title, subtitle, titleLabel, subtitleLabel,
                        leading, trailing, trailingLabel, hasAction, enabled, trailingEnabled, leadingSize)
                }
            }.getOrNull()
        }
    }
}

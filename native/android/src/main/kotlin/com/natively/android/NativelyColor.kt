package com.natively.android

import android.graphics.Color
import android.graphics.ColorSpace
import org.json.JSONArray
import org.json.JSONTokener
import kotlin.math.abs
import kotlin.math.pow
import kotlin.math.roundToLong

/** Immutable numeric color or retained Android-native paint expression (ADR-0078). */
data class NativelyColor(
    val alpha: Double,
    val red: Double,
    val green: Double,
    val blue: Double,
    val space: Int,
    internal val expression: String? = null,
) {

    /** Native evaluation stays in the destination context, never Dart layout. */
    fun resolved(context: android.content.Context, states: IntArray? = null): NativelyColor =
        expression?.let { decodeRecord(JSONTokener(it).nextValue(), context, states) } ?: this

    /** Native controls ask their own ColorStateList for the active state. */
    fun stateList(context: android.content.Context, alphaOverride: Int? = null): android.content.res.ColorStateList {
        if (expression == null) return android.content.res.ColorStateList.valueOf(toArgb()).let { if (alphaOverride == null) it else it.withAlpha(alphaOverride) }
        val color = this
        fun adjusted(value: Int) = if (alphaOverride == null) value else (value and 0x00ffffff) or (alphaOverride shl 24)
        return object : android.content.res.ColorStateList(arrayOf(intArrayOf()), intArrayOf(0)) {
            override fun isStateful() = true
            override fun getDefaultColor() = adjusted(color.toArgb(context))
            override fun getColorForState(states: IntArray?, defaultColor: Int) =
                adjusted(color.toArgb(context, states))
            override fun isOpaque() = alphaOverride == 255
            override fun withAlpha(alpha: Int) = color.stateList(context, alpha)
        }
    }

    /** Native integer setters only accept sRGB. Conversion precedes packing. */
    fun toArgb(context: android.content.Context? = null, states: IntArray? = null): Int {
        if (expression != null) return resolved(requireNotNull(context) { "Native color needs its destination context" }, states).toArgb()
        val value = converted(0)
        fun byte(component: Double): Int = (component.coerceIn(0.0, 1.0) * 255).roundToLong().toInt()
        return (byte(value.alpha) shl 24) or (byte(value.red) shl 16) or
            (byte(value.green) shl 8) or byte(value.blue)
    }

    /** Public native long-color value for APIs with wide-gamut overloads. */
    @androidx.annotation.RequiresApi(26)
    fun toColorLong(context: android.content.Context? = null): Long {
        if (expression != null) return resolved(requireNotNull(context)).toColorLong()
        val colorSpace = ColorSpace.get(when (space) {
            2 -> ColorSpace.Named.DISPLAY_P3
            1 -> ColorSpace.Named.EXTENDED_SRGB
            else -> ColorSpace.Named.SRGB
        })
        if (!fitsNativeSpace()) return Color.pack(toArgb())
        return Color.pack(red.toFloat(), green.toFloat(), blue.toFloat(), alpha.toFloat(), colorSpace)
    }

    /** Color longs have finite float/component ranges even for extended RGB. */
    @androidx.annotation.RequiresApi(26)
    fun fitsNativeSpace(): Boolean {
        val nativeSpace = ColorSpace.get(when (space) {
            2 -> ColorSpace.Named.DISPLAY_P3
            1 -> ColorSpace.Named.EXTENDED_SRGB
            else -> ColorSpace.Named.SRGB
        })
        return listOf(red, green, blue).withIndex().all { (index, value) ->
            value.toFloat().isFinite() && value >= nativeSpace.getMinValue(index) &&
                value <= nativeSpace.getMaxValue(index)
        }
    }

    fun converted(target: Int): NativelyColor {
        if (space == target) return this
        var r = red; var g = green; var b = blue
        if ((space == 2) != (target == 2)) {
            fun decode(v: Double) = if (abs(v) <= .04045) v / 12.92
                else kotlin.math.sign(v) * ((abs(v) + .055) / 1.055).pow(2.4)
            fun encode(v: Double) = if (abs(v) <= .0031308) 12.92 * v
                else kotlin.math.sign(v) * (1.055 * abs(v).pow(1 / 2.4) - .055)
            val x = decode(r); val y = decode(g); val z = decode(b)
            if (space == 2) {
                r = encode(1.2249401762805598 * x - .2249401762805598 * y)
                g = encode(-.0420569547096882 * x + 1.0420569547096882 * y)
                b = encode(-.0196375545903344 * x - .0786360455506318 * y + 1.0982736001409662 * z)
            } else {
                r = encode(.8224619687143623 * x + .1775380312856377 * y)
                g = encode(.0331941988509616 * x + .9668058011490384 * y)
                b = encode(.0170826307211200 * x + .0723974406639634 * y + .9105199286149166 * z)
            }
        }
        return copy(red = if (target == 1) r else r.coerceIn(0.0, 1.0),
            green = if (target == 1) g else g.coerceIn(0.0, 1.0),
            blue = if (target == 1) b else b.coerceIn(0.0, 1.0), space = target)
    }

    companion object {
        fun fromArgb(value: Long) = NativelyColor(
            ((value ushr 24) and 255) / 255.0, ((value ushr 16) and 255) / 255.0,
            ((value ushr 8) and 255) / 255.0, (value and 255) / 255.0, 0)

        fun decode(encoded: String, context: android.content.Context? = null): NativelyColor {
            val parser = JSONTokener(encoded)
            val value = decodeRecord(parser.nextValue(), context)
            require(parser.nextClean() == '\u0000') { "Trailing color data" }
            return value
        }

        fun decodeRecord(raw: Any?, context: android.content.Context? = null, states: IntArray? = null): NativelyColor {
            val value = decodeRecordValue(raw, context, states)
            require(listOf(value.alpha, value.red, value.green, value.blue).all { it.isFinite() } && value.alpha in 0.0..1.0) { "Color arithmetic overflow" }
            return if (context == null && hasAndroidSource(raw)) value.copy(expression = raw.toString()) else value
        }

        fun read(reader: android.util.JsonReader): NativelyColor {
            fun value(): Any {
                return when (reader.peek()) {
                    android.util.JsonToken.BEGIN_ARRAY -> {
                        reader.beginArray()
                        val row = JSONArray()
                        while (reader.hasNext()) row.put(value())
                        reader.endArray(); row
                    }
                    android.util.JsonToken.STRING -> reader.nextString()
                    android.util.JsonToken.NUMBER -> {
                        val text = reader.nextString()
                        text.toLongOrNull() ?: text.toDouble().also { require(it.isFinite()) }
                    }
                    android.util.JsonToken.NULL -> { reader.nextNull(); org.json.JSONObject.NULL }
                    else -> error("Invalid color token")
                }
            }
            return decodeRecord(value())
        }

        fun descriptorItems(encoded: String): JSONArray {
            val parser = JSONTokener(encoded)
            val row = parser.nextValue()
            require(parser.nextClean() == '\u0000' && row is JSONArray && row.length() == 2)
            require(row[0] is Number && (row[0] as Number).toDouble() == 1.0)
            return row.getJSONArray(1)
        }

        fun decodeList(encoded: String): List<NativelyColor> {
            val items = descriptorItems(encoded)
            return (0 until items.length()).map { decodeRecord(items[it]) }
        }

        fun finiteNumber(value: Any?): Double {
            require(value is Number && value.toDouble().isFinite())
            return value.toDouble()
        }

        private fun decodeRecordValue(raw: Any?, context: android.content.Context?, states: IntArray?): NativelyColor {
            fun decodeRecord(value: Any?): NativelyColor = decodeRecordValue(value, context, states)

            fun number(value: Any?): Double {
                require(value is Number && value.toDouble().isFinite()) { "Nonfinite color component" }
                return value.toDouble()
            }
            fun integer(value: Any?): Long {
                if (value is Long) return value
                if (value is Int) return value.toLong()
                val n = number(value)
                require(n >= Long.MIN_VALUE.toDouble() && n < Long.MAX_VALUE.toDouble() && n % 1 == 0.0) { "Noninteger color value" }
                return n.toLong()
            }
            fun space(value: Any?): Int {
                val n = integer(value)
                require(n in 0..2) { "Unknown color space" }; return n.toInt()
            }
            fun alpha(value: Any?): Double {
                val n = number(value)
                require(n in 0.0..1.0) { "Invalid alpha" }; return n
            }
            fun common(x: Int, y: Int) = if (x == 1 || y == 1) 1 else if (x == 2 || y == 2) 2 else 0

            if (raw is Number) {
                val value = integer(raw)
                require(value in 0..0xffffffffL) { "Invalid ARGB" }
                return fromArgb(value)
            }
            require(raw is JSONArray && raw.length() >= 2 && integer(raw[0]) == 1L) { "Invalid color record" }
            when (integer(raw[1])) {
                0L -> {
                    require(raw.length() == 7)
                    return NativelyColor(alpha(raw[3]), number(raw[4]), number(raw[5]), number(raw[6]), space(raw[2]))
                }
                1L -> {
                    require(raw.length() == 4 && raw[2] is String && roleNames.contains(raw[2])) { "Unknown UIKit role" }
                    return decodeRecord(raw[3])
                }
                6L, 7L, 8L -> {
                    val kind = integer(raw[1]).toInt()
                    validateAndroidSource(raw, kind)
                    val fallback = decodeRecord(raw[raw.length() - 1])
                    if (context == null) return fallback
                    val native = resolveAndroidSource(raw, kind, context)
                    return native?.let { fromArgb((if (states == null) it.defaultColor else it.getColorForState(states, it.defaultColor)).toLong() and 0xffffffffL) } ?: fallback
                }
                2L -> {
                    require(raw.length() == 8)
                    val source = decodeRecord(raw[2])
                    return source.copy(alpha = if (raw.isNull(3)) source.alpha else alpha(raw[3]),
                        red = if (raw.isNull(4)) source.red else number(raw[4]),
                        green = if (raw.isNull(5)) source.green else number(raw[5]),
                        blue = if (raw.isNull(6)) source.blue else number(raw[6]))
                        .converted(if (raw.isNull(7)) source.space else space(raw[7]))
                }
                3L -> {
                    require(raw.length() == 5)
                    val source = decodeRecord(raw[3])
                    // Legacy methods pack original components without gamut conversion.
                    fun byte(v: Double) = (v.coerceIn(0.0, 1.0) * 255).roundToLong().toInt()
                    val packed = (byte(source.alpha) shl 24) or (byte(source.red) shl 16) or (byte(source.green) shl 8) or byte(source.blue)
                    val shift = when (raw[2]) { "alpha" -> 24; "red" -> 16; "green" -> 8; "blue" -> 0; else -> error("Unknown color operation") }
                    val replacement = integer(raw[4]).toInt() and 255
                    return fromArgb(((packed and (255 shl shift).inv()) or (replacement shl shift)).toLong() and 0xffffffffL)
                }
                4L -> {
                    require(raw.length() == 5 && !(raw.isNull(2) && raw.isNull(3)))
                    val t = number(raw[4])
                    if (raw.isNull(2)) {
                        val value = decodeRecord(raw[3]); return value.copy(alpha = (value.alpha * t).coerceIn(0.0, 1.0))
                    }
                    if (raw.isNull(3)) {
                        val value = decodeRecord(raw[2]); return value.copy(alpha = (value.alpha * (1 - t)).coerceIn(0.0, 1.0))
                    }
                    val l = decodeRecord(raw[2]); val r = decodeRecord(raw[3]); val space = common(l.space, r.space)
                    val x = l.converted(space); val y = r.converted(space)
                    fun mix(a: Double, b: Double) = a + (b - a) * t
                    fun rgb(a: Double, b: Double) = mix(a, b).let { if (space == 1) it else it.coerceIn(0.0, 1.0) }
                    return NativelyColor(mix(x.alpha, y.alpha).coerceIn(0.0, 1.0), rgb(x.red, y.red), rgb(x.green, y.green), rgb(x.blue, y.blue), space)
                }
                5L -> {
                    require(raw.length() == 4)
                    val f = decodeRecord(raw[2]); val b = decodeRecord(raw[3]); val space = common(f.space, b.space)
                    val x = f.converted(space); val y = b.converted(space)
                    if (x.alpha == 0.0) return y
                    val remaining = y.alpha * (1 - x.alpha); val alpha = x.alpha + remaining
                    return NativelyColor(alpha, (x.red * x.alpha + y.red * remaining) / alpha,
                        (x.green * x.alpha + y.green * remaining) / alpha, (x.blue * x.alpha + y.blue * remaining) / alpha, space)
                }
                else -> error("Unknown color operation")
            }
        }

        internal fun hasAndroidSource(raw: Any?): Boolean = when (raw) {
            is JSONArray -> (raw.length() >= 2 && raw.optInt(0, -1) == 1 && raw.optInt(1, -1) in 6..8) ||
                (0 until raw.length()).any { hasAndroidSource(raw.opt(it)) }
            is org.json.JSONObject -> raw.keys().asSequence().any { hasAndroidSource(raw.opt(it)) }
            else -> false
        }

        internal fun hasAndroidSource(value: NativelyValue): Boolean = when (value) {
            is NativelyValue.ExtendedColorValue -> value.value.expression != null
            is NativelyValue.AttributedTextValue -> value.value.runs.any { it.colorValue?.expression != null }
            is NativelyValue.StringValue -> runCatching { hasAndroidSource(JSONTokener(value.value).nextValue()) }.getOrDefault(false)
            else -> false
        }

        private fun validateAndroidSource(row: JSONArray, kind: Int) {
            require(row.length() == if (kind == 8) 4 else 5)
            require(row[2] is String)
            when (kind) {
                6 -> require(systemNames.containsKey(row[2]) && row[3] in listOf("system", "light", "dark"))
                7 -> require(row[2] in listOf("accent1", "accent2", "accent3", "neutral1", "neutral2", "error") &&
                    row[3] in listOf("shade0", "shade10", "shade50", "shade100", "shade200", "shade300", "shade400", "shade500", "shade600", "shade700", "shade800", "shade900", "shade1000"))
                8 -> require(themeNames.containsKey(row[2]))
            }
        }

        private fun resolveAndroidSource(row: JSONArray, kind: Int, context: android.content.Context): android.content.res.ColorStateList? {
            if (kind == 8) {
                val (owner, name) = themeNames.getValue(row.getString(2))
                val id = when (owner) {
                    "android" -> context.resources.getIdentifier(name, "attr", "android")
                    // Library resources are merged into the consuming application.
                    else -> context.resources.getIdentifier(name, "attr", context.packageName)
                }
                if (id == 0) return null
                val values = context.obtainStyledAttributes(intArrayOf(id))
                return try { if (values.hasValue(0)) values.getColorStateList(0) else null }
                    finally { values.recycle() }
            }

            val resources = if (kind == 6 && row[3] != "system") {
                val configuration = android.content.res.Configuration(context.resources.configuration)
                configuration.uiMode = (configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or
                    if (row[3] == "dark") android.content.res.Configuration.UI_MODE_NIGHT_YES else android.content.res.Configuration.UI_MODE_NIGHT_NO
                context.createConfigurationContext(configuration).resources
            } else context.resources
            val dark = resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK == android.content.res.Configuration.UI_MODE_NIGHT_YES
            val base = if (kind == 7) "system_${row.getString(2)}_${row.getString(3).removePrefix("shade")}" else systemNames.getValue(row.getString(2))
            val sdk = if (android.os.Build.VERSION.SDK_INT >= 36) android.os.Build.VERSION.SDK_INT_FULL
                else android.os.Build.VERSION.SDK_INT * 100000
            val name = if (kind == 7) base else {
                val specific = base + if (dark) "_dark" else "_light"
                if (systemAvailability[specific]?.let { it <= sdk } == true) specific else base
            }
            val since = systemAvailability[name] ?: return null
            if (sdk < since) return null
            val id = resources.getIdentifier(name, "color", "android")
            return if (id == 0) null else resources.getColorStateList(id, context.theme)
        }

        private val systemNames = mapOf(
            "primary" to "system_primary",
            "onPrimary" to "system_on_primary",
            "primaryContainer" to "system_primary_container",
            "onPrimaryContainer" to "system_on_primary_container",
            "primaryFixed" to "system_primary_fixed",
            "primaryFixedDim" to "system_primary_fixed_dim",
            "onPrimaryFixed" to "system_on_primary_fixed",
            "onPrimaryFixedVariant" to "system_on_primary_fixed_variant",
            "primaryDim" to "system_primary_dim",
            "secondary" to "system_secondary",
            "onSecondary" to "system_on_secondary",
            "secondaryContainer" to "system_secondary_container",
            "onSecondaryContainer" to "system_on_secondary_container",
            "secondaryFixed" to "system_secondary_fixed",
            "secondaryFixedDim" to "system_secondary_fixed_dim",
            "onSecondaryFixed" to "system_on_secondary_fixed",
            "onSecondaryFixedVariant" to "system_on_secondary_fixed_variant",
            "secondaryDim" to "system_secondary_dim",
            "tertiary" to "system_tertiary",
            "onTertiary" to "system_on_tertiary",
            "tertiaryContainer" to "system_tertiary_container",
            "onTertiaryContainer" to "system_on_tertiary_container",
            "tertiaryFixed" to "system_tertiary_fixed",
            "tertiaryFixedDim" to "system_tertiary_fixed_dim",
            "onTertiaryFixed" to "system_on_tertiary_fixed",
            "onTertiaryFixedVariant" to "system_on_tertiary_fixed_variant",
            "tertiaryDim" to "system_tertiary_dim",
            "error" to "system_error",
            "onError" to "system_on_error",
            "errorContainer" to "system_error_container",
            "onErrorContainer" to "system_on_error_container",
            "errorDim" to "system_error_dim",
            "surface" to "system_surface",
            "onSurface" to "system_on_surface",
            "surfaceVariant" to "system_surface_variant",
            "onSurfaceVariant" to "system_on_surface_variant",
            "surfaceDim" to "system_surface_dim",
            "surfaceBright" to "system_surface_bright",
            "surfaceContainerLowest" to "system_surface_container_lowest",
            "surfaceContainerLow" to "system_surface_container_low",
            "surfaceContainer" to "system_surface_container",
            "surfaceContainerHigh" to "system_surface_container_high",
            "surfaceContainerHighest" to "system_surface_container_highest",
            "surfaceTint" to "system_surface_tint",
            "surfaceDisabled" to "system_surface_disabled",
            "onSurfaceDisabled" to "system_on_surface_disabled",
            "inverseSurface" to "system_inverse_surface",
            "inverseOnSurface" to "system_inverse_on_surface",
            "inversePrimary" to "system_inverse_primary",
            "outline" to "system_outline",
            "outlineVariant" to "system_outline_variant",
            "outlineDisabled" to "system_outline_disabled",
            "shadow" to "system_shadow",
            "scrim" to "system_scrim",
            "controlNormal" to "system_control_normal",
            "controlActivated" to "system_control_activated",
            "controlHighlight" to "system_control_highlight",
            "paletteKeyPrimary" to "system_palette_key_color_primary",
            "paletteKeySecondary" to "system_palette_key_color_secondary",
            "paletteKeyTertiary" to "system_palette_key_color_tertiary",
            "paletteKeyNeutral" to "system_palette_key_color_neutral",
            "paletteKeyNeutralVariant" to "system_palette_key_color_neutral_variant",
            "paletteKeyError" to "system_palette_key_color_error",
            "background" to "system_background",
            "onBackground" to "system_on_background"
        )

        private val themeNames = mapOf(
            "primary" to ("appcompat" to "colorPrimary"),
            "onPrimary" to ("material" to "colorOnPrimary"),
            "primaryContainer" to ("material" to "colorPrimaryContainer"),
            "onPrimaryContainer" to ("material" to "colorOnPrimaryContainer"),
            "primaryFixed" to ("material" to "colorPrimaryFixed"),
            "primaryFixedDim" to ("material" to "colorPrimaryFixedDim"),
            "onPrimaryFixed" to ("material" to "colorOnPrimaryFixed"),
            "onPrimaryFixedVariant" to ("material" to "colorOnPrimaryFixedVariant"),
            "primaryInverse" to ("material" to "colorPrimaryInverse"),
            "primaryVariant" to ("appcompat" to "colorPrimaryVariant"),
            "secondary" to ("material" to "colorSecondary"),
            "onSecondary" to ("material" to "colorOnSecondary"),
            "secondaryContainer" to ("material" to "colorSecondaryContainer"),
            "onSecondaryContainer" to ("material" to "colorOnSecondaryContainer"),
            "secondaryFixed" to ("material" to "colorSecondaryFixed"),
            "secondaryFixedDim" to ("material" to "colorSecondaryFixedDim"),
            "onSecondaryFixed" to ("material" to "colorOnSecondaryFixed"),
            "onSecondaryFixedVariant" to ("material" to "colorOnSecondaryFixedVariant"),
            "secondaryVariant" to ("material" to "colorSecondaryVariant"),
            "tertiary" to ("material" to "colorTertiary"),
            "onTertiary" to ("material" to "colorOnTertiary"),
            "tertiaryContainer" to ("material" to "colorTertiaryContainer"),
            "onTertiaryContainer" to ("material" to "colorOnTertiaryContainer"),
            "tertiaryFixed" to ("material" to "colorTertiaryFixed"),
            "tertiaryFixedDim" to ("material" to "colorTertiaryFixedDim"),
            "onTertiaryFixed" to ("material" to "colorOnTertiaryFixed"),
            "onTertiaryFixedVariant" to ("material" to "colorOnTertiaryFixedVariant"),
            "error" to ("material" to "colorError"),
            "onError" to ("material" to "colorOnError"),
            "errorContainer" to ("material" to "colorErrorContainer"),
            "onErrorContainer" to ("material" to "colorOnErrorContainer"),
            "background" to ("android" to "colorBackground"),
            "onBackground" to ("material" to "colorOnBackground"),
            "surface" to ("material" to "colorSurface"),
            "onSurface" to ("material" to "colorOnSurface"),
            "surfaceVariant" to ("material" to "colorSurfaceVariant"),
            "onSurfaceVariant" to ("material" to "colorOnSurfaceVariant"),
            "surfaceInverse" to ("material" to "colorSurfaceInverse"),
            "onSurfaceInverse" to ("material" to "colorOnSurfaceInverse"),
            "surfaceBright" to ("material" to "colorSurfaceBright"),
            "surfaceDim" to ("material" to "colorSurfaceDim"),
            "surfaceContainerLowest" to ("material" to "colorSurfaceContainerLowest"),
            "surfaceContainerLow" to ("material" to "colorSurfaceContainerLow"),
            "surfaceContainer" to ("material" to "colorSurfaceContainer"),
            "surfaceContainerHigh" to ("material" to "colorSurfaceContainerHigh"),
            "surfaceContainerHighest" to ("material" to "colorSurfaceContainerHighest"),
            "outline" to ("material" to "colorOutline"),
            "outlineVariant" to ("material" to "colorOutlineVariant"),
            "primarySurface" to ("material" to "colorPrimarySurface"),
            "onPrimarySurface" to ("material" to "colorOnPrimarySurface"),
            "container" to ("material" to "colorContainer"),
            "containerChecked" to ("material" to "colorContainerChecked"),
            "containerUnchecked" to ("material" to "colorContainerUnchecked"),
            "onContainer" to ("material" to "colorOnContainer"),
            "onContainerChecked" to ("material" to "colorOnContainerChecked"),
            "onContainerUnchecked" to ("material" to "colorOnContainerUnchecked"),
            "accent" to ("appcompat" to "colorAccent"),
            "foreground" to ("android" to "colorForeground"),
            "foregroundInverse" to ("android" to "colorForegroundInverse"),
            "textPrimary" to ("android" to "textColorPrimary"),
            "textSecondary" to ("android" to "textColorSecondary"),
            "textTertiary" to ("android" to "textColorTertiary"),
            "textPrimaryInverse" to ("android" to "textColorPrimaryInverse"),
            "textSecondaryInverse" to ("android" to "textColorSecondaryInverse"),
            "textTertiaryInverse" to ("android" to "textColorTertiaryInverse"),
            "textHint" to ("android" to "textColorHint"),
            "textHintInverse" to ("android" to "textColorHintInverse"),
            "textLink" to ("android" to "textColorLink"),
            "textHighlight" to ("android" to "textColorHighlight"),
            "controlNormal" to ("appcompat" to "colorControlNormal"),
            "controlActivated" to ("appcompat" to "colorControlActivated"),
            "controlHighlight" to ("appcompat" to "colorControlHighlight"),
            "buttonNormal" to ("appcompat" to "colorButtonNormal"),
            "switchThumbNormal" to ("appcompat" to "colorSwitchThumbNormal")
        )

        // Public R.color reference includes minor-SDK additions (e.g. 37.2).
        private val systemAvailability = mapOf(
            "system_accent1_0" to 3100000,
            "system_accent1_10" to 3100000,
            "system_accent1_100" to 3100000,
            "system_accent1_1000" to 3100000,
            "system_accent1_200" to 3100000,
            "system_accent1_300" to 3100000,
            "system_accent1_400" to 3100000,
            "system_accent1_50" to 3100000,
            "system_accent1_500" to 3100000,
            "system_accent1_600" to 3100000,
            "system_accent1_700" to 3100000,
            "system_accent1_800" to 3100000,
            "system_accent1_900" to 3100000,
            "system_accent2_0" to 3100000,
            "system_accent2_10" to 3100000,
            "system_accent2_100" to 3100000,
            "system_accent2_1000" to 3100000,
            "system_accent2_200" to 3100000,
            "system_accent2_300" to 3100000,
            "system_accent2_400" to 3100000,
            "system_accent2_50" to 3100000,
            "system_accent2_500" to 3100000,
            "system_accent2_600" to 3100000,
            "system_accent2_700" to 3100000,
            "system_accent2_800" to 3100000,
            "system_accent2_900" to 3100000,
            "system_accent3_0" to 3100000,
            "system_accent3_10" to 3100000,
            "system_accent3_100" to 3100000,
            "system_accent3_1000" to 3100000,
            "system_accent3_200" to 3100000,
            "system_accent3_300" to 3100000,
            "system_accent3_400" to 3100000,
            "system_accent3_50" to 3100000,
            "system_accent3_500" to 3100000,
            "system_accent3_600" to 3100000,
            "system_accent3_700" to 3100000,
            "system_accent3_800" to 3100000,
            "system_accent3_900" to 3100000,
            "system_background_dark" to 3400000,
            "system_background_light" to 3400000,
            "system_control_activated_dark" to 3400000,
            "system_control_activated_light" to 3400000,
            "system_control_highlight_dark" to 3400000,
            "system_control_highlight_light" to 3400000,
            "system_control_normal_dark" to 3400000,
            "system_control_normal_light" to 3400000,
            "system_error_0" to 3500000,
            "system_error_10" to 3500000,
            "system_error_100" to 3500000,
            "system_error_1000" to 3500000,
            "system_error_200" to 3500000,
            "system_error_300" to 3500000,
            "system_error_400" to 3500000,
            "system_error_50" to 3500000,
            "system_error_500" to 3500000,
            "system_error_600" to 3500000,
            "system_error_700" to 3500000,
            "system_error_800" to 3500000,
            "system_error_900" to 3500000,
            "system_error_container_dark" to 3400000,
            "system_error_container_light" to 3400000,
            "system_error_dark" to 3400000,
            "system_error_dim_dark" to 3700002,
            "system_error_dim_light" to 3700002,
            "system_error_light" to 3400000,
            "system_inverse_on_surface_dark" to 3700000,
            "system_inverse_on_surface_light" to 3700000,
            "system_inverse_primary_dark" to 3700000,
            "system_inverse_primary_light" to 3700000,
            "system_inverse_surface_dark" to 3700000,
            "system_inverse_surface_light" to 3700000,
            "system_neutral1_0" to 3100000,
            "system_neutral1_10" to 3100000,
            "system_neutral1_100" to 3100000,
            "system_neutral1_1000" to 3100000,
            "system_neutral1_200" to 3100000,
            "system_neutral1_300" to 3100000,
            "system_neutral1_400" to 3100000,
            "system_neutral1_50" to 3100000,
            "system_neutral1_500" to 3100000,
            "system_neutral1_600" to 3100000,
            "system_neutral1_700" to 3100000,
            "system_neutral1_800" to 3100000,
            "system_neutral1_900" to 3100000,
            "system_neutral2_0" to 3100000,
            "system_neutral2_10" to 3100000,
            "system_neutral2_100" to 3100000,
            "system_neutral2_1000" to 3100000,
            "system_neutral2_200" to 3100000,
            "system_neutral2_300" to 3100000,
            "system_neutral2_400" to 3100000,
            "system_neutral2_50" to 3100000,
            "system_neutral2_500" to 3100000,
            "system_neutral2_600" to 3100000,
            "system_neutral2_700" to 3100000,
            "system_neutral2_800" to 3100000,
            "system_neutral2_900" to 3100000,
            "system_on_background_dark" to 3400000,
            "system_on_background_light" to 3400000,
            "system_on_error_container_dark" to 3400000,
            "system_on_error_container_light" to 3400000,
            "system_on_error_dark" to 3400000,
            "system_on_error_light" to 3400000,
            "system_on_primary_container_dark" to 3400000,
            "system_on_primary_container_light" to 3400000,
            "system_on_primary_dark" to 3400000,
            "system_on_primary_fixed" to 3400000,
            "system_on_primary_fixed_dark" to 3700002,
            "system_on_primary_fixed_light" to 3700002,
            "system_on_primary_fixed_variant" to 3400000,
            "system_on_primary_fixed_variant_dark" to 3700002,
            "system_on_primary_fixed_variant_light" to 3700002,
            "system_on_primary_light" to 3400000,
            "system_on_secondary_container_dark" to 3400000,
            "system_on_secondary_container_light" to 3400000,
            "system_on_secondary_dark" to 3400000,
            "system_on_secondary_fixed" to 3400000,
            "system_on_secondary_fixed_dark" to 3700002,
            "system_on_secondary_fixed_light" to 3700002,
            "system_on_secondary_fixed_variant" to 3400000,
            "system_on_secondary_fixed_variant_dark" to 3700002,
            "system_on_secondary_fixed_variant_light" to 3700002,
            "system_on_secondary_light" to 3400000,
            "system_on_surface_dark" to 3400000,
            "system_on_surface_disabled" to 3500000,
            "system_on_surface_light" to 3400000,
            "system_on_surface_variant_dark" to 3400000,
            "system_on_surface_variant_light" to 3400000,
            "system_on_tertiary_container_dark" to 3400000,
            "system_on_tertiary_container_light" to 3400000,
            "system_on_tertiary_dark" to 3400000,
            "system_on_tertiary_fixed" to 3400000,
            "system_on_tertiary_fixed_dark" to 3700002,
            "system_on_tertiary_fixed_light" to 3700002,
            "system_on_tertiary_fixed_variant" to 3400000,
            "system_on_tertiary_fixed_variant_dark" to 3700002,
            "system_on_tertiary_fixed_variant_light" to 3700002,
            "system_on_tertiary_light" to 3400000,
            "system_outline_dark" to 3400000,
            "system_outline_disabled" to 3500000,
            "system_outline_light" to 3400000,
            "system_outline_variant_dark" to 3400000,
            "system_outline_variant_light" to 3400000,
            "system_palette_key_color_error_dark" to 3700002,
            "system_palette_key_color_error_light" to 3700002,
            "system_palette_key_color_neutral_dark" to 3400000,
            "system_palette_key_color_neutral_light" to 3400000,
            "system_palette_key_color_neutral_variant_dark" to 3400000,
            "system_palette_key_color_neutral_variant_light" to 3400000,
            "system_palette_key_color_primary_dark" to 3400000,
            "system_palette_key_color_primary_light" to 3400000,
            "system_palette_key_color_secondary_dark" to 3400000,
            "system_palette_key_color_secondary_light" to 3400000,
            "system_palette_key_color_tertiary_dark" to 3400000,
            "system_palette_key_color_tertiary_light" to 3400000,
            "system_primary_container_dark" to 3400000,
            "system_primary_container_light" to 3400000,
            "system_primary_dark" to 3400000,
            "system_primary_dim_dark" to 3700002,
            "system_primary_dim_light" to 3700002,
            "system_primary_fixed" to 3400000,
            "system_primary_fixed_dark" to 3700002,
            "system_primary_fixed_dim" to 3400000,
            "system_primary_fixed_dim_dark" to 3700002,
            "system_primary_fixed_dim_light" to 3700002,
            "system_primary_fixed_light" to 3700002,
            "system_primary_light" to 3400000,
            "system_scrim_dark" to 3700000,
            "system_scrim_light" to 3700000,
            "system_secondary_container_dark" to 3400000,
            "system_secondary_container_light" to 3400000,
            "system_secondary_dark" to 3400000,
            "system_secondary_dim_dark" to 3700002,
            "system_secondary_dim_light" to 3700002,
            "system_secondary_fixed" to 3400000,
            "system_secondary_fixed_dark" to 3700002,
            "system_secondary_fixed_dim" to 3400000,
            "system_secondary_fixed_dim_dark" to 3700002,
            "system_secondary_fixed_dim_light" to 3700002,
            "system_secondary_fixed_light" to 3700002,
            "system_secondary_light" to 3400000,
            "system_shadow_dark" to 3700000,
            "system_shadow_light" to 3700000,
            "system_surface_bright_dark" to 3400000,
            "system_surface_bright_light" to 3400000,
            "system_surface_container_dark" to 3400000,
            "system_surface_container_high_dark" to 3400000,
            "system_surface_container_high_light" to 3400000,
            "system_surface_container_highest_dark" to 3400000,
            "system_surface_container_highest_light" to 3400000,
            "system_surface_container_light" to 3400000,
            "system_surface_container_low_dark" to 3400000,
            "system_surface_container_low_light" to 3400000,
            "system_surface_container_lowest_dark" to 3400000,
            "system_surface_container_lowest_light" to 3400000,
            "system_surface_dark" to 3400000,
            "system_surface_dim_dark" to 3400000,
            "system_surface_dim_light" to 3400000,
            "system_surface_disabled" to 3500000,
            "system_surface_light" to 3400000,
            "system_surface_tint_dark" to 3700000,
            "system_surface_tint_light" to 3700000,
            "system_surface_variant_dark" to 3400000,
            "system_surface_variant_light" to 3400000,
            "system_tertiary_container_dark" to 3400000,
            "system_tertiary_container_light" to 3400000,
            "system_tertiary_dark" to 3400000,
            "system_tertiary_dim_dark" to 3700002,
            "system_tertiary_dim_light" to 3700002,
            "system_tertiary_fixed" to 3400000,
            "system_tertiary_fixed_dark" to 3700002,
            "system_tertiary_fixed_dim" to 3400000,
            "system_tertiary_fixed_dim_dark" to 3700002,
            "system_tertiary_fixed_dim_light" to 3700002,
            "system_tertiary_fixed_light" to 3700002,
            "system_tertiary_light" to 3400000,
            "system_text_hint_inverse_dark" to 3400000,
            "system_text_hint_inverse_light" to 3400000,
            "system_text_primary_inverse_dark" to 3400000,
            "system_text_primary_inverse_disable_only_dark" to 3400000,
            "system_text_primary_inverse_disable_only_light" to 3400000,
            "system_text_primary_inverse_light" to 3400000,
            "system_text_secondary_and_tertiary_inverse_dark" to 3400000,
            "system_text_secondary_and_tertiary_inverse_disabled_dark" to 3400000,
            "system_text_secondary_and_tertiary_inverse_disabled_light" to 3400000,
            "system_text_secondary_and_tertiary_inverse_light" to 3400000
        )

        private val roleNames = setOf(
            "black", "darkGray", "lightGray", "white", "gray", "red",
            "green", "blue", "cyan", "yellow", "magenta", "orange",
            "purple", "brown", "clear", "systemRed", "systemGreen", "systemBlue",
            "systemOrange", "systemYellow", "systemPink", "systemPurple", "systemTeal", "systemIndigo",
            "systemBrown", "systemMint", "systemCyan", "systemGray", "systemGray2", "systemGray3",
            "systemGray4", "systemGray5", "systemGray6", "tintColor", "label", "secondaryLabel",
            "tertiaryLabel", "quaternaryLabel", "link", "placeholderText", "separator", "opaqueSeparator",
            "systemBackground", "secondarySystemBackground", "tertiarySystemBackground", "systemGroupedBackground", "secondarySystemGroupedBackground", "tertiarySystemGroupedBackground",
            "systemFill", "secondarySystemFill", "tertiarySystemFill", "quaternarySystemFill", "lightText", "darkText"
        )
    }
}

/** Native int-only controls retain their own state arrays and interaction. */
internal fun NativelyValue?.paintArgb(context: android.content.Context? = NativelyAndroidHost.shared.context): Int?
    = when (this) {
        is NativelyValue.ColorValue -> argb.toInt()
        is NativelyValue.ExtendedColorValue -> value.toArgb(context)
        else -> null
    }

internal val NativelyValue.isPaintColor: Boolean
    get() = this is NativelyValue.ColorValue || this is NativelyValue.ExtendedColorValue

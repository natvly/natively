package com.natively.android

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.CodingErrorAction

/** Validated, immutable creation payload. Native interaction never writes this value. */
class NativelySheetOptions private constructor(
    private val payload: ByteArray,
    private val android: List<Any?>,
    internal val stops: List<Stop>,
    internal val initialStopIndex: Int?,
    internal val timePicker: NativelyPickerTime? = null,
    internal val datePicker: NativelyDatePickerOptions? = null,
    internal val dialogBinding: String? = null,
    internal val floatingDialogDismissible: Boolean? = null,
    internal val stockDialog: NativelyStockDialogOptions? = null,
) {
    internal data class Stop(val kind: Int, val value: Double?)

    val bytes: ByteArray get() = payload.copyOf()

    fun bool(index: Int): Boolean? = android[index] as Boolean?
    fun number(index: Int): Double? = android[index] as Double?
    val initialState: Int? get() = android[0] as Int?
    val paneTitle: String? get() = android[13] as String?

    internal fun isRepresentableAtDensity(density: Float): Boolean {
        if (!density.isFinite() || density <= 0) return false
        return listOf(2, 4, 5, 6).all { index ->
            val value = number(index) ?: return@all true
            if (index == 2 && value == -1.0) return@all true
            val pixels = kotlin.math.round(value * density)
            pixels.isFinite() && pixels <= Int.MAX_VALUE &&
                (if (index >= 5) pixels >= 1 else pixels >= 0)
        }
    }

    override fun equals(other: Any?): Boolean = other is NativelySheetOptions && payload.contentEquals(other.payload)
    override fun hashCode(): Int = payload.contentHashCode()

    companion object {
        fun decode(bytes: ByteArray, kind: Int): NativelySheetOptions {
            fun valid(value: Boolean) {
                if (!value) throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION)
            }
            val data = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
            fun need(count: Int) = valid(count >= 0 && count <= data.remaining())
            fun u8(): Int { need(1); return data.get().toInt() and 255 }
            fun u16(): Int { need(2); return data.short.toInt() and 65535 }
            fun scalar(): Double { need(8); return data.double.also { valid(it.isFinite()) } }
            fun boolean(): Boolean { val v = u8(); valid(v <= 1); return v == 1 }
            fun string(): String {
                val count = u16(); need(count)
                val raw = ByteArray(count); data.get(raw)
                return try {
                    Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                        .decode(ByteBuffer.wrap(raw)).toString()
                } catch (_: Exception) { throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION) }
            }
            data class Detent(val id: String, val kind: Int, val value: Double?)
            val im = u16(); valid(im < (1 shl 10))
            val ios = arrayOfNulls<Any>(10)
            var detents: List<Detent>? = null
            for (bit in ios.indices) {
                if (im and (1 shl bit) == 0) continue
                ios[bit] = when (bit) {
                    0 -> {
                        val count = u8(); valid(count in 1..32)
                        List(count) {
                            val id = string(); val tag = u8(); valid(tag in 0..4)
                            val value = if (tag == 2 || tag == 3) scalar() else null
                            valid(if (tag == 0) id == "medium" else if (tag == 1) id == "large"
                                else if (tag == 4) id == "content"
                                else id.isNotEmpty() && id.length <= 128 && id != "medium" && id != "large")
                            if (value != null) valid(value > 0 && (tag != 3 || value <= 1))
                            Detent(id, tag, value)
                        }.also { detents = it }
                    }
                    1 -> string()
                    6, 7 -> scalar().also { valid(if (bit == 6) it > 0 else it >= 0) }
                    else -> boolean()
                }
            }
            detents?.let { stops ->
                valid(stops.map { it.id }.toSet().size == stops.size)
                val content = stops.indexOfFirst { it.kind == 4 }
                valid(content == -1 || content == 0 &&
                    (stops.size == 1 || stops.size == 2 && stops.last().kind == 1))
                val custom = stops.filter { it.value != null }.map { it.kind }.toSet()
                valid(custom.size <= 1 && !(custom.isNotEmpty() && stops.any { it.kind == 0 }))
                stops.zipWithNext().forEach { (previous, current) ->
                    valid(previous.kind != 1 && (current.kind == 1 ||
                        previous.value != null && current.value != null && previous.value < current.value))
                }
            }
            (ios[1] as String?)?.let { selected ->
                valid((detents ?: listOf(Detent("large", 1, null))).any { it.id == selected })
            }

            val am = u16()
            valid(kind == 2 || im == 0 && am == 0)
            if (am == 0x9000) {
                valid(im == 0)
                val flags = u8()
                valid(flags <= 15)
                val title = if (flags and 2 != 0) string() else null
                val message = if (flags and 4 != 0) string() else null
                val count = u16()
                valid(count <= 3)
                val actions = List(count) {
                    val label = string()
                    val style = u8()
                    val actionFlags = u8()
                    val slot = u8()
                    valid(label.isNotBlank() && style <= 2 && actionFlags <= 1 && slot in 1..3)
                    NativelyStockDialogOptions.Action(label, actionFlags == 1, slot)
                }
                val extra = if (flags and 8 != 0) {
                    val json = string()
                    try { NativelyAlertConfiguration.decode(json, actions.size, message != null) }
                    catch (_: Exception) { throw NativelyWireException(NativelyWireError.INVALID_NAVIGATION) }
                } else null
                valid(actions.map { it.slot }.toSet().size == count && !data.hasRemaining())
                return NativelySheetOptions(bytes.copyOf(), List(14) { null }, emptyList(),
                    null, stockDialog = NativelyStockDialogOptions(title, message, flags and 1 != 0, actions, extra))
            }
            if (am == 0xa000 || am == 0xa001) {
                valid(im == 0)
                val dismissible = boolean()
                val binding = if (am == 0xa001) string() else null
                valid(binding == null || (binding.isNotBlank() && binding.toByteArray().size <= 1024))
                valid(!data.hasRemaining())
                return NativelySheetOptions(bytes.copyOf(), List(14) { null }, emptyList(),
                    null, dialogBinding = binding, floatingDialogDismissible = dismissible)
            }
            if (am == 0xc000) {
                valid(im == 0)
                need(16)
                val first = data.int
                val last = data.int
                val initial = data.int.takeUnless { it == Int.MIN_VALUE }
                val open = data.int
                val options = NativelyDatePickerOptions(first, last, initial, open)
                valid(options.isValid && !data.hasRemaining())
                return NativelySheetOptions(bytes.copyOf(), List(14) { null }, emptyList(),
                    null, datePicker = options)
            }
            if (am and (1 shl 15) != 0) {
                valid(im == 0 && am == (1 shl 15))
                val hour = u8()
                val minute = u8()
                valid(hour in 0..23 && minute in 0..59 && !data.hasRemaining())
                return NativelySheetOptions(bytes.copyOf(), List(14) { null }, emptyList(),
                    null, NativelyPickerTime(hour, minute))
            }
            val android = arrayOfNulls<Any>(14)
            for (bit in android.indices) {
                if (am and (1 shl bit) == 0) continue
                android[bit] = when (bit) {
                    0 -> u8().also { valid(it in 0..2) }
                    in 2..6 -> scalar().also { value ->
                        valid(when (bit) {
                            2 -> value == -1.0 || value >= 0
                            3 -> value > 0 && value < 1 && value.toFloat() > 0 && value.toFloat() < 1
                            4 -> value >= 0
                            else -> value > 0
                        })
                    }
                    13 -> string().also { valid(it.isNotBlank() && it.length <= 256) }
                    else -> boolean()
                }
            }
            valid(android[0] != 2 || android[1] == false)
            valid(android[3] == null && android[4] == null || android[1] == false)
            valid(android[10] != false || android[11] != true && android[9] != true)
            var stops = emptyList<Stop>()
            var initialStopIndex: Int? = null
            if (am and (1 shl 14) != 0) {
                val count = u8()
                val initial = u8()
                valid(count in 1..3 && initial <= count)
                initialStopIndex = (initial - 1).takeIf { it >= 0 }
                stops = List(count) {
                    val tag = u8()
                    valid(tag in 0..3)
                    val value = if (tag >= 2) scalar() else null
                    if (value != null) valid(value > 0 && (tag != 3 || value < 1))
                    Stop(tag, value)
                }
                val full = stops.indexOfFirst { it.kind == 1 }
                valid(full == -1 || full == count - 1)
                val content = stops.indexOfFirst { it.kind == 0 }
                valid(content == -1 || content == 0 && (count == 1 || count == 2 && full == 1))
                for (tag in 2..3) {
                    valid(stops.filter { it.kind == tag }.zipWithNext()
                        .all { (previous, current) -> previous.value!! < current.value!! })
                }
                valid(listOf(0, 1, 2, 3, 4, 6, 9).all { android[it] == null })
            }
            valid(!data.hasRemaining())
            return NativelySheetOptions(bytes.copyOf(), android.toList(), stops, initialStopIndex)
        }
    }
}

internal data class NativelyStockDialogOptions(
    val title: String?,
    val message: String?,
    val dismissible: Boolean,
    val actions: List<Action>,
    val extra: NativelyAlertConfiguration? = null,
) {
    data class Action(val label: String, val enabled: Boolean, val slot: Int)
}

internal data class NativelyAlertConfiguration(
    val fields: List<Field>,
    val capture: Set<Int>,
    val items: List<String>,
    val mode: String,
    val checked: Set<Int>,
    val dismissal: String?,
    val icon: String?,
    val icons: Map<Int, String>,
    val overlay: String?,
    val background: String?,
    val insets: List<Double>?,
    val nativeColors: Boolean,
    val attribute: String?,
    val titleLayout: String?,
    val contentLayout: String?,
    val binding: String?,
    val resultCount: Int,
) {
    data class Field(
        val label: String, val hint: String, val value: String, val secure: Boolean,
        val keyboard: Int, val signed: Boolean, val decimal: Boolean,
        val capitalization: Int, val action: Int,
    )

    fun validateResources(context: android.content.Context) {
        fun verify(name: String?, type: String) {
            if (name == null) return
            require(name.matches(Regex("[a-zA-Z_][a-zA-Z0-9_.]*")) &&
                context.resources.getIdentifier(name, type, context.packageName) != 0) {
                "Missing Android alert resource: $type/$name"
            }
        }
        verify(overlay, "style")
        verify(attribute, "attr")
        verify(icon, "drawable")
        verify(background, "drawable")
        icons.values.forEach { verify(it, "drawable") }
        verify(titleLayout, "layout")
        verify(contentLayout, "layout")
    }

    companion object {
        fun decode(encoded: String, count: Int, hasMessage: Boolean): NativelyAlertConfiguration {
            val data = org.json.JSONObject(encoded)
            fun array(name: String) = data.optJSONArray(name) ?: org.json.JSONArray()
            fun indices(name: String, size: Int): Set<Int> {
                val list = array(name)
                val values = List(list.length()) { list.getInt(it) }
                require(values.all { it in 0 until size } && values.distinct().size == values.size)
                return values.toSet()
            }
            val fields = array("fields")
            val inputs = List(fields.length()) {
                val f = fields.getJSONObject(it)
                Field(f.getString("label"), f.getString("hint"), f.getString("value"), f.getBoolean("secure"),
                    f.getInt("keyboard"), f.getBoolean("signed"), f.getBoolean("decimal"),
                    f.getInt("capitalization"), f.getInt("action"))
            }
            require(inputs.all {
                it.label.isNotBlank() && it.keyboard in 0..12 && it.keyboard != 1 &&
                    it.capitalization in 0..3 && it.action in 0..11 &&
                    (!it.secure || (it.value.isEmpty() && it.keyboard in setOf(0, 2)))
            })
            val labels = array("items")
            val items = List(labels.length()) { labels.getString(it) }
            val mode = data.optString("mode", "items")
            val checked = indices("checked", items.size)
            val capture = indices("capture", count)
            require(mode in setOf("items", "singleChoice", "multiChoice"))
            require(items.isEmpty() || (!hasMessage && inputs.isEmpty() && items.none { it.isBlank() }))
            require(mode == "items" || items.isNotEmpty())
            require(mode != "singleChoice" || checked.size <= 1)
            require(mode != "items" || checked.isEmpty())
            require(capture.isEmpty() || inputs.isNotEmpty() || mode != "items")
            val icons = data.getJSONObject("icons")
            val iconMap = icons.keys().asSequence().associate { it.toInt() to icons.getString(it) }
            require(iconMap.keys.all { it in 0 until count })
            val insets = data.optJSONArray("insets")?.let { edges ->
                require(edges.length() == 4)
                List(4) { edges.getDouble(it).also { n -> require(n.isFinite() && n >= 0) } }
            }
            fun optional(key: String) = if (data.has(key)) data.getString(key) else null
            val dismissal = optional("dismissal")
            require(dismissal == null || dismissal in setOf("locked", "backOnly", "backOrOutside"))
            val binding = optional("binding")
            require(binding == null || (binding.isNotBlank() && binding.toByteArray().size <= 1024))
            val resultCount = data.optInt("resultCount", 0)
            require(resultCount == 0 || (binding != null && resultCount in 1..65532 &&
                items.isEmpty() && !hasMessage && mode == "items"))
            return NativelyAlertConfiguration(inputs, capture, items, mode, checked, dismissal,
                optional("icon"), iconMap, optional("overlay"), optional("background"), insets,
                data.optBoolean("nativeColors"), optional("attribute"), optional("titleLayout"), optional("contentLayout"), binding, resultCount)
        }
    }
}

internal data class NativelyAlertUpdate(
    val title: String?,
    val message: String?,
    val enabled: Map<Int, Boolean>,
) {
    companion object {
        fun decode(encoded: String): NativelyAlertUpdate? = try {
            val data = org.json.JSONObject(encoded)
            val states = data.getJSONObject("enabled")
            NativelyAlertUpdate(
                if (data.has("title")) data.getString("title") else null,
                if (data.has("message")) data.getString("message") else null,
                states.keys().asSequence().associate { key ->
                    key.toInt().also { require(it >= 0) } to states.getBoolean(key)
                },
            )
        } catch (_: Exception) { null }
    }
}

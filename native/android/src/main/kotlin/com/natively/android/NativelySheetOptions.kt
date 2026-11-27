package com.natively.android

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.CodingErrorAction

/** Validated, immutable creation payload. Native interaction never writes this value. */
class NativelySheetOptions private constructor(
    private val payload: ByteArray,
    private val android: List<Any?>,
    internal val sharedStops: List<SharedStop>,
    internal val sharedInitialIndex: Int?,
    internal val useSharedStops: Boolean,
) {
    internal data class SharedStop(val kind: Int, val value: Double?)

    val bytes: ByteArray get() = payload.copyOf()

    fun bool(index: Int): Boolean? = android[index] as Boolean?
    fun number(index: Int): Double? = android[index] as Double?
    val initialState: Int? get() = android[0] as Int?
    val paneTitle: String? get() = android[13] as String?

    internal fun isRepresentableAtDensity(density: Float): Boolean {
        if (!density.isFinite() || density <= 0) return false
        if (useSharedStops && sharedStops.size > 3) return false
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
                            val id = string(); val tag = u8(); valid(tag in 0..3)
                            val value = if (tag >= 2) scalar() else null
                            valid(if (tag == 0) id == "medium" else if (tag == 1) id == "large"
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
                val custom = stops.filter { it.kind >= 2 }.map { it.kind }.toSet()
                valid(custom.size <= 1 && !(custom.isNotEmpty() && stops.any { it.kind == 0 }))
                stops.zipWithNext().forEach { (previous, current) ->
                    valid(previous.kind != 1 && (current.kind == 1 ||
                        previous.value != null && current.value != null && previous.value < current.value))
                }
            }
            (ios[1] as String?)?.let { selected ->
                valid((detents ?: listOf(Detent("large", 1, null))).any { it.id == selected })
            }

            val am = u16(); valid(am < (1 shl 14))
            valid(kind == 2 || im == 0 && am == 0)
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
            var sharedStops = emptyList<SharedStop>()
            var sharedInitialIndex: Int? = null
            var useSharedStops = false
            if (data.hasRemaining()) {
                valid(kind == 2 && u8() == 1)
                useSharedStops = !boolean()
                val count = u8()
                val initial = u8()
                valid(count in 1..32 && initial <= count)
                sharedInitialIndex = (initial - 1).takeIf { it >= 0 }
                sharedStops = List(count) {
                    val tag = u8()
                    valid(tag in 0..3)
                    val value = if (tag >= 2) scalar() else null
                    if (value != null) valid(value > 0 && (tag != 3 || value < 1))
                    SharedStop(tag, value)
                }
                val full = sharedStops.indexOfFirst { it.kind == 1 }
                valid(full == -1 || full == count - 1)
                val content = sharedStops.indexOfFirst { it.kind == 0 }
                valid(content == -1 || content == 0 && (count == 1 || count == 2 && full == 1))
                for (tag in 2..3) {
                    valid(sharedStops.filter { it.kind == tag }.zipWithNext()
                        .all { (previous, current) -> previous.value!! < current.value!! })
                }
                valid(ios[1] == null || detents != null)
                valid(!useSharedStops || listOf(0, 1, 2, 3, 4, 6, 9).all { android[it] == null })
            }
            valid(!data.hasRemaining())
            return NativelySheetOptions(bytes.copyOf(), android.toList(), sharedStops, sharedInitialIndex, useSharedStops)
        }
    }
}

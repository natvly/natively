package com.natively.android

import android.content.Context
import android.graphics.drawable.GradientDrawable
import android.util.JsonReader
import android.util.JsonToken
import androidx.core.graphics.ColorUtils
import java.io.IOException
import java.io.StringReader
import kotlin.math.min

internal class NativelyGlassSurface(
    context: Context,
    private val density: Float,
    private var tone: Int,
    private var highContrast: Boolean,
) : NativelyViewGroup(context) {
    private val fill = GradientDrawable()
    private var appearance: GlassAppearance? = null

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        background = fill
        updateColor()
    }

    fun applyAppearance(appearance: GlassAppearance?) {
        this.appearance = appearance
        updateColor()
        updateCorners(width, height)
    }

    fun updateTone(tone: Int, highContrast: Boolean) {
        this.tone = tone
        this.highContrast = highContrast
        updateColor()
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        updateCorners(w, h)
    }

    private fun updateColor() {
        val base = ColorUtils.setAlphaComponent(tone, 255)
        val tint = appearance?.tint
        // Surface opacity is applied after tinting so a tint cannot remove
        // the distinction between regular and clear material.
        val color = if (highContrast || tint == null) base else ColorUtils.compositeColors(tint, base)
        val alpha = when {
            highContrast -> 255
            appearance?.clear == true -> 166 // 65% of the 8-bit alpha range
            else -> 230 // 90% of the 8-bit alpha range
        }
        fill.setColor(ColorUtils.setAlphaComponent(color, alpha))
    }

    private fun updateCorners(width: Int, height: Int) {
        val w = width.toDouble() / density
        val h = height.toDouble() / density
        val halfSide = min(w, h) / 2.0
        when (val shape = appearance?.shape) {
            is GlassAppearance.Shape.Rounded -> {
                val radii = shape.corners
                val scale = minOf(
                    fit(w, radii[0], radii[1]), fit(h, radii[1], radii[2]),
                    fit(w, radii[2], radii[3]), fit(h, radii[3], radii[0]),
                )
                fill.cornerRadii = FloatArray(8) { ((radii[it / 2] * scale) * density).toFloat() }
            }
            is GlassAppearance.Shape.Capsule -> {
                fill.cornerRadius = (min(halfSide, shape.maximum ?: halfSide) * density).toFloat()
            }
            null -> fill.cornerRadius = (min(halfSide, 16.0) * density).toFloat()
        }
    }

    private fun fit(extent: Double, first: Double, second: Double): Double {
        val sum = first + second
        if (sum <= extent) return 1.0
        val largest = maxOf(first, second)
        return (extent / largest) / (1 + min(first, second) / largest)
    }
}

internal data class GlassAppearance(val clear: Boolean, val tint: Int?, val shape: Shape?) {
    sealed interface Shape {
        data class Capsule(val maximum: Double?) : Shape
        data class Rounded(val corners: DoubleArray) : Shape
    }

    companion object {
        fun decode(encoded: String): GlassAppearance? = try {
            JsonReader(StringReader(encoded)).use { reader ->
                reader.beginArray()
                val style = reader.nonnegativeNumber()
                require(style == 0.0 || style == 1.0)
                // Interaction stays with the native child on this backing.
                reader.nextBoolean()
                val tint = reader.nullable { reader.nonnegativeNumber() }?.let { value ->
                    require(value <= 0xffffffffL && value == value.toLong().toDouble())
                    value.toLong().toInt()
                }

                val shape = reader.nullable {
                    reader.beginArray()
                    val result = when (reader.nonnegativeNumber()) {
                        1.0 -> Shape.Capsule(reader.nullable { reader.nonnegativeNumber() })
                        2.0 -> Shape.Rounded(DoubleArray(4) { reader.nonnegativeNumber() })
                        else -> error("Unknown glass shape")
                    }
                    reader.endArray()
                    result
                }
                reader.endArray()
                require(reader.peek() == JsonToken.END_DOCUMENT)
                GlassAppearance(style == 1.0, tint, shape)
            }
        } catch (_: IOException) {
            null
        } catch (_: IllegalStateException) {
            null
        } catch (_: IllegalArgumentException) {
            null
        }

        private fun JsonReader.nonnegativeNumber(): Double {
            require(peek() == JsonToken.NUMBER)
            return nextDouble().also { require(it.isFinite() && it >= 0) }
        }

        private inline fun <T> JsonReader.nullable(read: () -> T): T? {
            if (peek() != JsonToken.NULL) return read()
            nextNull()
            return null
        }
    }
}

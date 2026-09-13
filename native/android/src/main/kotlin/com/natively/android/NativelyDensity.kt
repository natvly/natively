package com.natively.android

import kotlin.math.roundToInt

/**
 * Explicit, deterministic density conversion between Natively's platform-neutral
 * logical coordinates (dp) and Android device pixels.
 *
 * Invariant:
 * Framework, layout, and geometry packages remain clean and density-agnostic.
 * Density conversion occurs exclusively at this native host boundary.
 */
object NativelyDensity {

    /**
     * Converts a logical dimension or offset (dp) to device pixels using standard
     * rounding (`Math.round`).
     */
    fun toDevicePixels(logical: Double, density: Float): Int {
        require(density > 0f) { "Density must be positive: $density" }
        require(logical.isFinite()) { "Logical coordinate must be finite: $logical" }
        return (logical * density).roundToInt()
    }

    /**
     * Converts device pixels to logical coordinates (dp).
     */
    fun toLogicalPixels(pixels: Int, density: Float): Double {
        require(density > 0f) { "Density must be positive: $density" }
        return pixels.toDouble() / density.toDouble()
    }

    /**
     * Represents a converted native device pixel rectangle.
     */
    data class DeviceRect(val x: Int, val y: Int, val width: Int, val height: Int)

    /**
     * Converts a logical frame (x, y, width, height) in dp to device pixel bounds.
     */
    fun toDeviceRect(x: Double, y: Double, width: Double, height: Double, density: Float): DeviceRect {
        require(width >= 0.0 && height >= 0.0) { "Dimensions must be non-negative: width=$width, height=$height" }
        return DeviceRect(
            x = toDevicePixels(x, density),
            y = toDevicePixels(y, density),
            width = toDevicePixels(width, density),
            height = toDevicePixels(height, density)
        )
    }
}

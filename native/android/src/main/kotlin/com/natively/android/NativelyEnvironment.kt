package com.natively.android

import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Event key identifying an event registration by node ID and event type name.
 */
data class EventKey(val nodeId: Long, val eventType: String)

/**
 * Snapshot of platform environment metrics matching the 176-byte NATE v2 binary wire protocol.
 */
data class NativelyEnvironmentSnapshot(
    val logicalWidth: Double = 0.0,
    val logicalHeight: Double = 0.0,
    val devicePixelRatio: Double = 1.0,
    val paddingLeft: Double = 0.0,
    val paddingTop: Double = 0.0,
    val paddingRight: Double = 0.0,
    val paddingBottom: Double = 0.0,
    val viewPaddingLeft: Double = 0.0,
    val viewPaddingTop: Double = 0.0,
    val viewPaddingRight: Double = 0.0,
    val viewPaddingBottom: Double = 0.0,
    val viewInsetsLeft: Double = 0.0,
    val viewInsetsTop: Double = 0.0,
    val viewInsetsRight: Double = 0.0,
    val viewInsetsBottom: Double = 0.0,
    val systemGestureInsetsLeft: Double = 0.0,
    val systemGestureInsetsTop: Double = 0.0,
    val systemGestureInsetsRight: Double = 0.0,
    val systemGestureInsetsBottom: Double = 0.0,
    val textScaleFactor: Double = 1.0,
    val orientation: Int = 0, // 0 = portrait, 1 = landscape
    val textDirection: Int = 1, // 0 = rtl, 1 = ltr
    val platformBrightness: Int = 0,
    val highContrast: Boolean = false,
    val disableAnimations: Boolean = false,
    val appearanceAvailability: Int = 0
) {
    /** Application root only; route metrics still use encode() below. */
    fun encodeRoot(): ByteArray = ByteBuffer.allocate(192).order(ByteOrder.LITTLE_ENDIAN).apply {
        put(encode())
        putInt(4, 3)
        putInt(platformBrightness)
        putInt((if (highContrast) 1 else 0) or (if (disableAnimations) 2 else 0))
        putInt(appearanceAvailability)
        putInt(0)
    }.array()

    fun encode(): ByteArray {
        val buffer = ByteBuffer.allocate(176).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(0x4554414E) // 'NATE'
        buffer.putInt(2) // environment wire version 2
        buffer.putDouble(logicalWidth)
        buffer.putDouble(logicalHeight)
        buffer.putDouble(devicePixelRatio)
        buffer.putDouble(paddingLeft)
        buffer.putDouble(paddingTop)
        buffer.putDouble(paddingRight)
        buffer.putDouble(paddingBottom)
        buffer.putDouble(viewPaddingLeft)
        buffer.putDouble(viewPaddingTop)
        buffer.putDouble(viewPaddingRight)
        buffer.putDouble(viewPaddingBottom)
        buffer.putDouble(viewInsetsLeft)
        buffer.putDouble(viewInsetsTop)
        buffer.putDouble(viewInsetsRight)
        buffer.putDouble(viewInsetsBottom)
        buffer.putInt(orientation)
        buffer.putInt(textDirection)
        buffer.putDouble(systemGestureInsetsLeft)
        buffer.putDouble(systemGestureInsetsTop)
        buffer.putDouble(systemGestureInsetsRight)
        buffer.putDouble(systemGestureInsetsBottom)
        buffer.putDouble(textScaleFactor)
        return buffer.array()
    }
}

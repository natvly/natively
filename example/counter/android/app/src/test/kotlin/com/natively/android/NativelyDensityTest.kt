package com.natively.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class NativelyDensityTest {

    @Test
    fun testStandardDensitiesCoordinateConversion() {
        val testDensities = floatArrayOf(1.0f, 1.5f, 2.0f, 2.625f, 2.75f, 3.0f, 3.5f, 4.0f)

        // Logical dimensions from canonical Phase 4 Counter fixture:
        // Text: (0, 0, 200, 50)
        // Button: (0, 70, 200, 50)
        // Root: (0, 0, 200, 120)
        for (density in testDensities) {
            val textRect = NativelyDensity.toDeviceRect(0.0, 0.0, 200.0, 50.0, density)
            assertEquals(0, textRect.x)
            assertEquals(0, textRect.y)
            assertEquals(Math.round(200.0 * density).toInt(), textRect.width)
            assertEquals(Math.round(50.0 * density).toInt(), textRect.height)

            val buttonRect = NativelyDensity.toDeviceRect(0.0, 70.0, 200.0, 50.0, density)
            assertEquals(0, buttonRect.x)
            assertEquals(Math.round(70.0 * density).toInt(), buttonRect.y)
            assertEquals(Math.round(200.0 * density).toInt(), buttonRect.width)
            assertEquals(Math.round(50.0 * density).toInt(), buttonRect.height)

            val rootRect = NativelyDensity.toDeviceRect(0.0, 0.0, 200.0, 120.0, density)
            assertEquals(0, rootRect.x)
            assertEquals(0, rootRect.y)
            assertEquals(Math.round(200.0 * density).toInt(), rootRect.width)
            assertEquals(Math.round(120.0 * density).toInt(), rootRect.height)
        }
    }

    @Test
    fun testExplicitRoundingSemantics() {
        // Density 1.0 (mdpi)
        assertEquals(0, NativelyDensity.toDevicePixels(0.0, 1.0f))
        assertEquals(0, NativelyDensity.toDevicePixels(0.4, 1.0f))
        assertEquals(1, NativelyDensity.toDevicePixels(0.5, 1.0f))
        assertEquals(1, NativelyDensity.toDevicePixels(0.6, 1.0f))

        // Density 1.5 (hdpi)
        assertEquals(300, NativelyDensity.toDevicePixels(200.0, 1.5f))
        assertEquals(75, NativelyDensity.toDevicePixels(50.0, 1.5f))
        assertEquals(105, NativelyDensity.toDevicePixels(70.0, 1.5f))
        assertEquals(180, NativelyDensity.toDevicePixels(120.0, 1.5f))

        // Density 2.0 (xhdpi)
        assertEquals(400, NativelyDensity.toDevicePixels(200.0, 2.0f))
        assertEquals(100, NativelyDensity.toDevicePixels(50.0, 2.0f))
        assertEquals(140, NativelyDensity.toDevicePixels(70.0, 2.0f))
        assertEquals(240, NativelyDensity.toDevicePixels(120.0, 2.0f))

        // Density 3.0 (xxhdpi)
        assertEquals(600, NativelyDensity.toDevicePixels(200.0, 3.0f))
        assertEquals(150, NativelyDensity.toDevicePixels(50.0, 3.0f))
        assertEquals(210, NativelyDensity.toDevicePixels(70.0, 3.0f))
        assertEquals(360, NativelyDensity.toDevicePixels(120.0, 3.0f))

        // Density 3.5 (xxxhdpi / Pixel 9 Pro)
        assertEquals(700, NativelyDensity.toDevicePixels(200.0, 3.5f))
        assertEquals(175, NativelyDensity.toDevicePixels(50.0, 3.5f))
        assertEquals(245, NativelyDensity.toDevicePixels(70.0, 3.5f))
        assertEquals(420, NativelyDensity.toDevicePixels(120.0, 3.5f))
    }

    @Test
    fun testRoundTripLogicalConversion() {
        val density = 2.0f
        val logicalX = 150.0
        val devicePixels = NativelyDensity.toDevicePixels(logicalX, density)
        assertEquals(300, devicePixels)
        val roundTrip = NativelyDensity.toLogicalPixels(devicePixels, density)
        assertEquals(logicalX, roundTrip, 0.0001)
    }

    @Test
    fun testRejectsInvalidInputs() {
        assertThrows(IllegalArgumentException::class.java) {
            NativelyDensity.toDevicePixels(Double.NaN, 2.0f)
        }
        assertThrows(IllegalArgumentException::class.java) {
            NativelyDensity.toDevicePixels(Double.POSITIVE_INFINITY, 2.0f)
        }
        assertThrows(IllegalArgumentException::class.java) {
            NativelyDensity.toDevicePixels(10.0, 0.0f)
        }
        assertThrows(IllegalArgumentException::class.java) {
            NativelyDensity.toDevicePixels(10.0, -1.5f)
        }
        assertThrows(IllegalArgumentException::class.java) {
            NativelyDensity.toDeviceRect(0.0, 0.0, -10.0, 20.0, 1.0f)
        }
    }
}

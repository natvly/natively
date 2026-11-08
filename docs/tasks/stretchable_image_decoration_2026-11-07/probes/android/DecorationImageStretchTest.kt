package com.natively.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.RectF
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], manifest = Config.NONE, application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class DecorationImageStretchTest {
    private fun source(scale: Float): Bitmap =
        Bitmap.createBitmap((26 * scale).toInt(), (26 * scale).toInt(), Bitmap.Config.ARGB_8888).apply {
            // Independent diagnostic geometry: ten-unit red/blue caps and green
            // center. Source density must not override the provider's scale.
            density = 320
            eraseColor(Color.GREEN)
            for (y in 0 until height) for (x in 0 until (10 * scale).toInt()) {
                setPixel(x, y, if (y < 13 * scale) Color.RED else Color.BLUE)
            }
        }

    @Test fun nativeStretchPreservesCapsAcrossDensityScaleAndRetainedUpdates() {
        val decoration = NativelyBoxDecorationDrawable()
        for (scale in listOf(1f, 1.5f, 2f, 3f)) {
            val source = source(scale)
            for (density in listOf(1f, 1.5f, 2f, 3f)) {
                for ((width, height) in listOf(96 to 40, 240 to 90, 20 to 20)) {
                    val actual = Bitmap.createBitmap((width * density).toInt(),
                        (height * density).toInt(), Bitmap.Config.ARGB_8888)
                    decoration.updateDensity(density)
                    decoration.bitmap = source
                    decoration.imageScale = scale.toFloat()
                    decoration.imageCenterSlice = RectF(10f, 10f, 16f, 16f)
                    decoration.setBounds(0, 0, actual.width, actual.height)
                    decoration.draw(Canvas(actual))

                    fun pixel(x: Int, y: Int) = actual.getPixel((x * density).toInt(), (y * density).toInt())
                    assertEquals("red cap scale=$scale density=$density", Color.RED, pixel(8, 3))
                    assertEquals("blue cap scale=$scale density=$density", Color.BLUE, pixel(8, height - 3))
                    assertEquals("cap must end at ten logical units", Color.GREEN, pixel(12, 3))
                    assertEquals(Color.GREEN, pixel(width - 3, height / 2))
                    assertEquals("shared source density", 320, source.density)
                }
            }
        }

        // Clearing must remove the cached patch while keeping the drawable.
        decoration.imageCenterSlice = null
        decoration.imageFit = 0
        decoration.imageScale = 1f
        decoration.bitmap = source(1f)
        decoration.updateDensity(1f)
        decoration.setBounds(0, 0, 96, 40)
        val cleared = Bitmap.createBitmap(96, 40, Bitmap.Config.ARGB_8888)
        decoration.draw(Canvas(cleared))
        assertEquals(Color.RED, cleared.getPixel(12, 3))
    }

    @Test fun sourceRectangleRejectsMalformedGeometryAndPathTraversal() {
        for (value in listOf("0,1,4,4", "1,1,1,4", "1,1,NaN,4", "1,1,4,4,5")) {
            assertNull(decorationCenterSlice(NativelyValue.StringValue(value)))
        }
        assertEquals(RectF(1.25f, 2.5f, 6.75f, 9f),
            decorationCenterSlice(NativelyValue.StringValue("1.25,2.5,6.75,9")))
        for (key in listOf("", "../a.png", "/a.png", "a//b.png", "a\\b.png")) {
            assertFalse(managedDecorationAssetName(key))
        }
        assertTrue(managedDecorationAssetName("assets/bubble.png"))
        assertArrayEquals(intArrayOf(2, 10, 4, 14),
            decorationSlicePixels(RectF(1.25f, 2.5f, 6.75f, 9f), 1.5, 26, 26))
        assertNull(decorationSlicePixels(RectF(1f, 1f, 1.1f, 5f), 1.0, 26, 26))
        assertNull(decorationSlicePixels(RectF(0.1f, 1f, 5f, 5f), 1.0, 26, 26))
    }
}

package com.natively.android

import android.content.res.Resources
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.BitmapDrawable
import android.util.DisplayMetrics
import android.view.Gravity
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], manifest = Config.NONE, application = android.app.Application::class)
class DecorationImageDensityTest {
    private fun source(): Bitmap = Bitmap.createBitmap(40, 24, Bitmap.Config.ARGB_8888).apply {
        density = 320 // A 2x asset: twenty by twelve logical units.
        for (y in 0 until height) {
            for (x in 0 until width) {
                setPixel(x, y, if (x < 20) Color.RED else Color.BLUE)
            }
        }
    }

    @Test fun noneAndRepetitionMatchNativeBitmapDrawableAtEveryDensity() {
        val context = RuntimeEnvironment.getApplication()
        val source = source()

        for (density in listOf(1f, 2f, 3f)) {
            val metrics = DisplayMetrics().apply {
                setTo(context.resources.displayMetrics)
                this.density = density
                densityDpi = (density * 160).toInt()
            }
            val resources = Resources(context.assets, metrics, context.resources.configuration)

            for (repeat in 0..3) {
                val width = (65 * density).toInt()
                val height = (43 * density).toInt()
                val actual = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val expected = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val decoration = NativelyBoxDecorationDrawable(density).apply {
                    bitmap = source
                    imageScale = 2f
                    imageFit = 5 // BoxFit.none
                    imageRepeat = repeat
                    imageAlignment = -1.0 to -1.0
                    setBounds(0, 0, width, height)
                }
                decoration.draw(Canvas(actual))

                val native = BitmapDrawable(resources, source).apply {
                    gravity = Gravity.TOP or Gravity.LEFT
                    setTargetDensity(metrics.densityDpi)
                    if (repeat == 0 || repeat == 1) tileModeX = Shader.TileMode.REPEAT
                    if (repeat == 0 || repeat == 2) tileModeY = Shader.TileMode.REPEAT
                    setBounds(0, 0, width, height)
                }
                // BitmapDrawable stretches a non-repeated axis when the other
                // axis repeats. Restrict that axis to its native intrinsic size.
                if (repeat == 1) native.setBounds(0, 0, width, native.intrinsicHeight)
                if (repeat == 2) native.setBounds(0, 0, native.intrinsicWidth, height)
                native.draw(Canvas(expected))

                for (y in listOf(3, 9, 15, 27, 39)) {
                    for (x in listOf(3, 7, 13, 17, 23, 33, 47, 63)) {
                        assertEquals("density=$density repeat=$repeat at ($x,$y)",
                            expected.getPixel((x * density).toInt(), (y * density).toInt()),
                            actual.getPixel((x * density).toInt(), (y * density).toInt()))
                    }
                }
            }
        }
    }

    @Test fun fitModesAndAlignmentRemainInPhysicalCanvasSpace() {
        val source = source()
        // Independently reasoned destinations for a 20x12 logical source in
        // a 60x48 logical box, centered. These do not use the fit helper.
        val destinations = listOf(
            RectF(0f, 0f, 60f, 48f),
            RectF(0f, 6f, 60f, 42f),
            RectF(-10f, 0f, 70f, 48f),
            RectF(0f, 6f, 60f, 42f),
            RectF(-10f, 0f, 70f, 48f),
            RectF(20f, 18f, 40f, 30f),
            RectF(20f, 18f, 40f, 30f)
        )

        for (density in listOf(1f, 2f, 3f)) {
            for ((fit, logical) in destinations.withIndex()) {
                val width = (60 * density).toInt()
                val height = (48 * density).toInt()
                val actual = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val expected = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                val decoration = NativelyBoxDecorationDrawable(density).apply {
                    bitmap = source
                    imageScale = 2f
                    imageFit = fit
                    setBounds(0, 0, width, height)
                }
                decoration.draw(Canvas(actual))

                val destination = RectF(logical.left * density, logical.top * density,
                    logical.right * density, logical.bottom * density)
                Canvas(expected).drawBitmap(source, null, destination, null)
                for (y in listOf(3, 10, 20, 26, 38, 45)) {
                    for (x in listOf(3, 15, 23, 35, 46, 57)) {
                        assertEquals("density=$density fit=$fit at ($x,$y)",
                            expected.getPixel((x * density).toInt(), (y * density).toInt()),
                            actual.getPixel((x * density).toInt(), (y * density).toInt()))
                    }
                }
            }
        }
    }
}

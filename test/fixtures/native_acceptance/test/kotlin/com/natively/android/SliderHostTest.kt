package com.natively.android

import android.app.Application
import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.R
import com.google.android.material.slider.Slider
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [34], manifest = Config.NONE)
class SliderHostTest {
    @Test fun v32FitsStockWidthAndRejectsInvalidBatchesAtomically() {
        val context = RuntimeEnvironment.getApplication()
        val current = NativelyMeasurementHost.currentButtonContext(context)
        val stock = Slider(ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar))
        val width = 240.0
        stock.measure(View.MeasureSpec.makeMeasureSpec((width * current.density).roundToInt(),
            View.MeasureSpec.EXACTLY), View.MeasureSpec.UNSPECIFIED)

        val success = bytes(44)
        assertEquals(44L, NativelyMeasurementHost.measureBatch(request(current.serial, width), success, context))
        assertEquals(32, success.getInt(4))
        assertEquals(width, success.getDouble(16), 0.0)
        assertEquals(stock.measuredHeight / current.density, success.getDouble(24), 0.0)
        assertEquals(-1.0, success.getDouble(32), 0.0)

        for (invalid in listOf(0.0, 1.0, Double.NaN, Double.POSITIVE_INFINITY)) {
            val untouched = ByteBuffer.wrap(ByteArray(72) { 0x5a }).order(ByteOrder.LITTLE_ENDIAN)
            val rejected = NativelyMeasurementHost.measureBatch(request(current.serial, width, invalid),
                untouched, context)
            assertTrue(rejected < 0)
            assertTrue(untouched.array().all { it == 0x5a.toByte() })
        }
    }

    private fun request(serial: Long, vararg widths: Double): ByteBuffer =
        bytes(16 + 24 * widths.size).apply {
            putInt(0x4d54414e).putInt(32).putInt(widths.size).putInt(24 * widths.size)
            for (width in widths) putInt(24).putShort(8).putShort(0).putLong(serial).putDouble(width)
            flip()
        }

    private fun bytes(size: Int) = ByteBuffer.allocate(size).order(ByteOrder.LITTLE_ENDIAN)
}

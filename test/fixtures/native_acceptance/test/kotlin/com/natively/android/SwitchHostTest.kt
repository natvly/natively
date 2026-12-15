package com.natively.android

import android.app.Application
import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.R
import com.google.android.material.materialswitch.MaterialSwitch
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [34], manifest = Config.NONE)
class SwitchHostTest {
    private val context get() = RuntimeEnvironment.getApplication()

    @Test fun v31FitsStockControlAndRejectsInvalidBatchesWithoutOutput() {
        val current = NativelyMeasurementHost.currentButtonContext(context)
        val stock = MaterialSwitch(ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar))
        val offer = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        stock.measure(offer, offer)

        val output = bytes(44)
        assertEquals(44L, NativelyMeasurementHost.measureBatch(measureRequest(current.serial), output, context))
        assertEquals(31, output.getInt(4))
        assertEquals(stock.measuredWidth / current.density, output.getDouble(16), 0.0)
        assertEquals(stock.measuredHeight / current.density, output.getDouble(24), 0.0)
        assertEquals(-1.0, output.getDouble(32), 0.0)
        assertEquals(0, output.getInt(40))

        for (offset in listOf(32, 36, 38, 40)) {
            val bad = measureRequest(current.serial, count = 2)
            bad.put(offset, (bad.get(offset).toInt() xor 1).toByte())
            val untouched = ByteBuffer.wrap(ByteArray(72) { 0x5a }).order(ByteOrder.LITTLE_ENDIAN)

            assertTrue(NativelyMeasurementHost.measureBatch(bad, untouched, context) < 0)
            assertTrue(untouched.array().all { it == 0x5a.toByte() })
        }
    }

    @Test fun controlledCheckedWritesUseTheRetainedControlWithoutEchoing() {
        val host = NativelyAndroidHost(contextProvider = { context }, mainThreadChecker = { true })
        host.rootView = NativelyViewGroup(context)
        val proposals = ArrayList<Int>()
        host.eventDispatcher = { id, event, payload ->
            if (id == 1L && event == "switchChanged") proposals.add(payload!!.single().toInt())
        }
        try {
            val create = bytes(64).put(1).putLong(1).string("NativeSwitch").used()
            val register = bytes(64).put(8).putLong(1).string("switchChanged").used()
            val label = property("semanticsLabel", bytes(16).put(4).string("Alerts").used())
            assertEquals(NativelyWireError.OK, host.applyMutations(batch(create, label, boolean("enabled", true), register)))
            val control = host.registry.getValue(1) as NativelySwitch

            assertEquals("Alerts", control.contentDescription)
            assertEquals(NativelyWireError.OK, host.applyMutations(batch(boolean("checked", true))))
            assertTrue(control.isChecked)
            assertSame(control, host.registry.getValue(1))
            assertTrue(proposals.isEmpty())

            control.performClick()
            assertEquals(listOf(0), proposals)
            assertFalse(control.isChecked)

            assertEquals(NativelyWireError.OK, host.applyMutations(batch(
                boolean("enabled", false), property("semanticsLabel", byteArrayOf(0))
            )))
            assertFalse(control.isEnabled)
            assertNull(control.contentDescription)
            assertFalse(control.performAccessibilityAction(16, null))
            assertEquals(listOf(0), proposals)
        } finally {
            host.reset()
        }
    }

    private fun measureRequest(serial: Long, count: Int = 1): ByteBuffer =
        bytes(16 + 16 * count).apply {
            putInt(0x4d54414e).putInt(31).putInt(count).putInt(16 * count)
            repeat(count) { putInt(16).putShort(7).putShort(0).putLong(serial) }
            flip()
        }

    private fun batch(vararg commands: ByteArray): ByteBuffer =
        bytes(16 + commands.sumOf { it.size }).apply {
            putInt(0x5654414e).putInt(9).putInt(commands.size).putInt(capacity() - 16)
            commands.forEach { put(it) }
            flip()
        }

    private fun boolean(name: String, value: Boolean): ByteArray =
        property(name, byteArrayOf(1, if (value) 1 else 0))

    private fun property(name: String, value: ByteArray): ByteArray =
        bytes(64).put(7).putLong(1).string(name).put(value).used()

    private fun ByteBuffer.string(value: String): ByteBuffer {
        val utf8 = value.toByteArray(Charsets.UTF_8)
        return putShort(utf8.size.toShort()).put(utf8)
    }

    private fun ByteBuffer.used() = array().copyOf(position())

    private fun bytes(size: Int) = ByteBuffer.allocate(size).order(ByteOrder.LITTLE_ENDIAN)
}

package com.natively.android

import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.progressindicator.CircularProgressIndicator
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class CircularProgressWireTest {
    private val context get() = RuntimeEnvironment.getApplication()

    // Independent ADR-0046 field-table writer; no production encoder or factory.
    private fun record(mode: Int = 0, variant: Int = 0, min: Double = 0.0, max: Double = -1.0): ByteArray {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        fun string(value: String) { val bytes = value.toByteArray(); b.putShort(bytes.size.toShort()).put(bytes) }
        b.putInt(0).putShort(4).putShort(0).putInt(if (variant == 0) 1 else 2).putLong(c.serial)
        string(c.resource); string(c.locale)
        b.putDouble(c.density).put(1).put(1).put(mode.toByte()).put(0).putInt(0)
        b.putDouble(0.0).putDouble(0.0)
        repeat(2) { b.putDouble(min).putDouble(max) }
        if (variant != 0) b.put(variant.toByte()).put(0).putShort(0)
        b.putInt(0, b.position())
        return b.array().copyOf(b.position())
    }

    private fun batch(vararg records: ByteArray, version: Int = 20): ByteBuffer {
        val b = ByteBuffer.allocate(16 + records.sumOf { it.size }).order(ByteOrder.LITTLE_ENDIAN)
        b.putInt(0x4d54414e).putInt(version).putInt(records.size).putInt(b.capacity() - 16)
        records.forEach { b.put(it) }; b.flip()
        return b
    }

    @Test fun independentV22SelectorsAndMalformedSuffixAreAtomic() {
        for (variant in 1..2) for (mode in 0..1) {
            val good = record(mode = mode, variant = variant)
            val output = ByteBuffer.allocate(68).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(batch(good, version = 22), output, context))
            assertEquals(22, output.getInt(4))
            assertTrue(output.getDouble(28) > 0)
            for (offset in listOf(8, good.size - 4, good.size - 3, good.size - 2, good.size - 1)) {
                val bad = good.clone().apply { this[offset] = 7 }
                val response = ByteBuffer.wrap(ByteArray(256) { 0x5a }).order(ByteOrder.LITTLE_ENDIAN)
                assertTrue(NativelyMeasurementHost.measureBatch(batch(good, bad, version = 22), response, context) < 0)
                assertTrue(response.array().all { it == 0x5a.toByte() })
            }
            assertTrue(NativelyMeasurementHost.measureBatch(batch(good), ByteBuffer.allocate(68), context) < 0)
        }
    }
    @Test fun independentWireFittingUsesNativeExtentAndParentBoundsInBothModes() {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val reference = CircularProgressIndicator(ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar))
        reference.measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED),
            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
        for (mode in 0..1) for ((min, max) in listOf(0.0 to -1.0, 0.0 to 0.0, 0.0 to 1.0,
            12.0 to 12.0, 80.0 to 200.0)) {
            val response = ByteBuffer.allocate(68).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(68L, NativelyMeasurementHost.measureBatch(batch(record(mode = mode, min = min, max = max)), response, context))
            val upper = if (max == -1.0) Double.POSITIVE_INFINITY else max
            assertEquals((reference.measuredWidth / c.density).coerceIn(min, upper), response.getDouble(28), .001)
            assertEquals((reference.measuredHeight / c.density).coerceIn(min, upper), response.getDouble(36), .001)
            assertEquals(0L, response.getLong(44)); assertEquals(0L, response.getLong(52))
            assertEquals(c.serial, response.getLong(60))
        }
    }

    @Test fun malformedLastRecordLeavesEntireResponseUntouched() {
        val good = record()
        val c = NativelyMeasurementHost.currentButtonContext(context)
        val environmentEnd = 20 + 2 + c.resource.toByteArray().size + 2 + c.locale.toByteArray().size
        for (offset in listOf(0, 4, 6, 8, 12, environmentEnd + 8, environmentEnd + 9,
            environmentEnd + 10, environmentEnd + 11, environmentEnd + 12)) {
            val bad = good.clone().apply { this[offset] = (this[offset].toInt() xor 0x40).toByte() }
            val response = ByteBuffer.wrap(ByteArray(256) { 0x5a }).order(ByteOrder.LITTLE_ENDIAN)
            assertTrue("offset=$offset", NativelyMeasurementHost.measureBatch(batch(good, bad), response, context) < 0)
            assertTrue("No partial output at $offset", response.array().all { it == 0x5a.toByte() })
        }
    }

    @Test fun independentV21PassiveRecordAndMalformedBijection() {
        val c = NativelyMeasurementHost.currentButtonContext(context)
        fun passive(direction: Int, scale: Double): ByteArray {
            val b = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
            val resource = c.resource.toByteArray()
            val locale = c.locale.toByteArray()
            b.putInt(0).putShort(3).putShort(0).putLong(c.serial).putDouble(c.density)
            b.putShort(resource.size.toShort()).putShort(locale.size.toShort()).put(resource).put(locale)
            b.putDouble(260.0).put(0).put(direction.toByte()).put(1).put(0).putDouble(scale)
            b.putShort(0).putShort(0).putDouble(0.0).putShort(0).put(255.toByte()).put(0)
            b.putInt(0).putInt(1) // no leading button, one action
            b.put(3).put(0).put(0).put(0).putInt(0) // passive, no nested button
            b.putInt(20).putLong(0).putDouble(0.0).putShort(0).put(255.toByte()).put(0)
            b.putInt(0).put(0).put(0) // no search
            b.putInt(24).putShort(2).putShort(1)
            b.put(2).put(0).putShort(0).putDouble(20.0).putDouble(20.0)
            b.putInt(0, b.position())
            return b.array().copyOf(b.position())
        }
        fun exchange(record: ByteArray, version: Int = 21): Pair<Long, ByteArray> {
            val request = ByteBuffer.allocate(16 + record.size).order(ByteOrder.LITTLE_ENDIAN)
            request.putInt(0x4d54414e).putInt(version).putInt(1).putInt(record.size).put(record).flip()
            val output = ByteBuffer.wrap(ByteArray(68) { 0x5a }).order(ByteOrder.LITTLE_ENDIAN)
            return NativelyMeasurementHost.measureBatch(request, output, context) to output.array()
        }
        for (direction in 0..1) for (scale in listOf(1.0, 2.0)) {
            val good = passive(direction, scale)
            val result = exchange(good)
            assertEquals(68L, result.first)
            val output = ByteBuffer.wrap(result.second).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(260.0, output.getDouble(28), .001)
            assertTrue(output.getDouble(36) > 0)
            // Independently corrupt format, mode, index and descriptor role.
            for (offset in listOf(good.size - 24, good.size - 20, good.size - 19, good.size - 18)) {
                val bad = good.clone().apply { this[offset] = 7 }
                val rejected = exchange(bad)
                assertTrue("offset=$offset", rejected.first < 0)
                assertTrue(rejected.second.all { it == 0x5a.toByte() })
            }
            assertTrue("v19 cannot interpret passive v21 records", exchange(good, 19).first < 0)
        }
    }
}

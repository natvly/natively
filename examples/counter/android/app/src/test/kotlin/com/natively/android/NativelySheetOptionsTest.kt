package com.natively.android

import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder

class NativelySheetOptionsTest {
    private val payload = byteArrayOf(4, 0, 1, 3, 0, 1, 0)

    @Test fun independentPayloadDecodesAndRejectsEveryTruncation() {
        val options = NativelySheetOptions.decode(payload, 2)
        options.bytes[0] = 0
        assertArrayEquals(payload, options.bytes)
        assertEquals(1, options.initialState)
        assertEquals(false, options.bool(1))
        assertNull(options.bool(7))
        for (length in payload.indices) {
            assertThrows(NativelyWireException::class.java) {
                NativelySheetOptions.decode(payload.copyOf(length), 2)
            }
        }
        assertThrows(NativelyWireException::class.java) { NativelySheetOptions.decode(payload, 0) }
        assertThrows(NativelyWireException::class.java) { NativelySheetOptions.decode(byteArrayOf(0, -128, 0, 0), 2) }
        assertThrows(NativelyWireException::class.java) { NativelySheetOptions.decode(byteArrayOf(4, 0, 2, 0, 0), 2) }
    }

    @Test fun conflictingNativeDismissalIsRejected() {
        // Android bits 10/11, false/true; no iOS options.
        assertThrows(NativelyWireException::class.java) {
            NativelySheetOptions.decode(byteArrayOf(0, 0, 0, 12, 0, 1), 2)
        }
        assertThrows(NativelyWireException::class.java) {
            NativelySheetOptions.decode(byteArrayOf(0, 0, 1, 0, 2), 2)
        }
    }

    @Test fun dimensionsAreValidatedAtActualDensityBeforeApplication() {
        fun width(value: Double): NativelySheetOptions {
            val bytes = ByteBuffer.allocate(12).order(ByteOrder.LITTLE_ENDIAN)
                .putShort(0).putShort((1 shl 5).toShort()).putDouble(value).array()
            return NativelySheetOptions.decode(bytes, 2)
        }
        assertTrue(width(360.0).isRepresentableAtDensity(2.4375f))
        assertFalse(width(Double.MAX_VALUE).isRepresentableAtDensity(2f))
        assertFalse(width(.01).isRepresentableAtDensity(1f))
        assertFalse(width(360.0).isRepresentableAtDensity(Float.NaN))
    }

    @Test fun settlementRetainsConfiguredIdentityWithVersionThree() {
        val options = NativelySheetOptions.decode(payload, 2)
        val page = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val sheet = NativelyNavigationPresentation(2, 2, 20, 1, 2, options)
        val event = NativelyNavigationEvents.settled(NativelyNavigationIdentity(1, 2, 3, 0), 0, 1, 0, listOf(page, sheet))
        assertEquals(3, event[0].toInt())
        assertEquals(139, event.size)
        assertArrayEquals(payload, event.takeLast(7).toByteArray())
    }

    @Test fun sharedOptionsKeepTheAuthoredStopsAndRejectMalformedExtensions() {
        val shared = byteArrayOf(
            0, 0, 0, 0,
            1, 0, 3, 2,
            2, 0, 0, 0, 0, 0, 0, 0x5e, 0x40,
            3, 0, 0, 0, 0, 0, 0, 0xe0.toByte(), 0x3f,
            1,
        )
        val options = NativelySheetOptions.decode(shared, 2)
        assertTrue(options.useSharedStops)
        assertEquals(1, options.sharedInitialIndex)
        assertEquals(listOf(2, 3, 1), options.sharedStops.map { it.kind })
        assertEquals(listOf(120.0, 0.5, null), options.sharedStops.map { it.value })
        assertArrayEquals(shared, options.bytes)

        assertFalse(NativelySheetOptions.decode(shared.copyOf().also { it[5] = 1 }, 2).useSharedStops)
        for (malformed in listOf(
            shared.copyOf().also { it[4] = 2 },
            shared.copyOf().also { it[7] = 4 },
            shared.copyOf(shared.size - 1),
            shared + byteArrayOf(0),
        )) {
            assertThrows(NativelyWireException::class.java) { NativelySheetOptions.decode(malformed, 2) }
        }
    }
}

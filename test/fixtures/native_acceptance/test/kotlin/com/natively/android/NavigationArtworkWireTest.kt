package com.natively.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28], manifest = Config.NONE)
class NavigationArtworkWireTest {
    @Test
    fun readsAuthoredIndicesAndHasAnExplicitClear() {
        assertEquals(emptyMap<Int, Long>(), NativelyTabArtwork.decode(NativelyValue.NullValue))
        assertEquals(
            linkedMapOf(0 to 12L, 3 to 17L),
            NativelyTabArtwork.decode(NativelyValue.StringValue("[1, [[0, 12], [3, 17]]]")),
        )
    }

    @Test
    fun rejectsMalformedOrAmbiguousAssociations() {
        val invalid = listOf(
            "[2, [[0, 12]]]",
            "[1, []]",
            "[1, [[0, 12, 3]]]",
            "[1, [[0, 12], [0, 17]]]",
            "[1, [[1, 12], [0, 17]]]",
            "[1, [[0, 12], [1, 12]]]",
            "[1, [[5, 12]]]",
            "[1, [[-1, 12]]]",
            "[1, [[0, 0]]]",
            "[1, [[false, 12]]]",
            "[1, [[0, \"12\"]]]",
            "[1, [[0, 9223372036854775808]]]",
        )
        for (wire in invalid) {
            assertNull(wire, NativelyTabArtwork.decode(NativelyValue.StringValue(wire)))
        }
    }
}

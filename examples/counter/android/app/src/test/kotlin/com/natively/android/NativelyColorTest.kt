package com.natively.android

import android.graphics.Color
import android.graphics.ColorSpace
import android.os.Build
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [24, 34])
class NativelyColorTest {
    @Test fun embeddedThemeRecordsUseFallbackAndConvertP3() {
        val palette = requireNotNull(NativelyThemePalette.decode("[2,1,[1,1,\"systemBlue\",4278190335],null,[1,0,2,0.7,1,0.2,0.1]]"))
        assertEquals(0xff0000ff.toInt(), palette.accent)
        if (Build.VERSION.SDK_INT >= 26) {
            val native = Color.valueOf(1f, .2f, .1f, .7f, ColorSpace.get(ColorSpace.Named.DISPLAY_P3)).toArgb()
            assertEquals(native, palette.surface)
        }
    }

    @Test fun extendedWireRecordAndMalformedLength() {
        val json = "[1,0,2,0.5,0.125,0.25,0.75]".toByteArray(Charsets.UTF_8)
        val payload = java.nio.ByteBuffer.allocate(17 + json.size).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        payload.put(7).putLong(1).putShort(1).put(99).put(9).putInt(json.size).put(json)
        val packet = java.nio.ByteBuffer.allocate(16 + payload.capacity()).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        packet.putInt(0x5654414e).putInt(9).putInt(1).putInt(payload.capacity()).put(payload.array()).flip()
        val decoded = NativelyWireDecoder().decode(packet).single() as NativelyCommand.SetProperty
        val color = (decoded.value as NativelyValue.ExtendedColorValue).value
        assertEquals(NativelyColor(.5, .125, .25, .75, 2), color)
        packet.put(29, 255.toByte()).rewind()
        var rejected = false
        try { NativelyWireDecoder().decode(packet) } catch (_: NativelyWireException) { rejected = true }
        assertTrue(rejected)
    }

    @Test fun integerReplacementRetainsLowBits() {
        assertEquals(0xffff0000.toInt(), NativelyColor.decode("[1,3,\"red\",4278190080,9223372036854775807]").toArgb())
    }

    @Test fun nativeRangeFallbackConvertsBeforePacking() {
        if (Build.VERSION.SDK_INT >= 26) {
            val extreme = NativelyColor(1.0, 10.0, -.5, .2, 1)
            assertEquals(ColorSpace.get(ColorSpace.Named.SRGB), Color.colorSpace(extreme.toColorLong()))
            assertEquals(extreme.toArgb(), Color.toArgb(extreme.toColorLong()))
            val overRangeSrgb = NativelyColor(1.0, 10.0, -.5, .2, 0)
            assertEquals(overRangeSrgb.toArgb(), Color.toArgb(overRangeSrgb.toColorLong()))
        }
    }

    @Test fun preciseComponentsAndNativeConversion() {
        val color = NativelyColor.decode("[1,0,2,0.7,1,0.2,0.1]")
        assertEquals(.7, color.alpha, 0.0)
        assertEquals(2, color.space)
        assertEquals(.2, color.green, 0.0)
        if (Build.VERSION.SDK_INT >= 26) {
            val p3 = ColorSpace.get(ColorSpace.Named.DISPLAY_P3)
            val srgb = ColorSpace.get(ColorSpace.Named.SRGB)
            val native = ColorSpace.connect(p3, srgb).transform(1f, .2f, .1f)
            val candidate = color.converted(0)
            assertEquals(native[0].toDouble(), candidate.red, .0001)
            assertEquals(native[1].toDouble(), candidate.green, .0001)
            assertEquals(native[2].toDouble(), candidate.blue, .0001)
            assertEquals(Color.valueOf(1f, .2f, .1f, .7f, p3).toArgb(), color.toArgb())
            assertEquals(p3, Color.colorSpace(color.toColorLong()))
        }
    }

    @Test fun systemRoleUsesOnlyAuthoredFallbackAndTransforms() {
        val color = NativelyColor.decode("[1,2,[1,1,\"label\",4279246896],0.5,null,null,null,null]")
        assertEquals(0x80102030.toInt(), color.toArgb())
        val replaced = NativelyColor.decode("[1,3,\"red\",[1,1,\"label\",4279246896],255]")
        assertEquals(0xffff2030.toInt(), replaced.toArgb())
    }

    @Test fun blendAndNullableInterpolation() {
        val blend = NativelyColor.decode("[1,5,[1,0,0,0.5,1,0,0],4278190335]")
        assertEquals(1.0, blend.alpha, 0.0)
        assertEquals(.5, blend.red, 0.0)
        assertEquals(.5, blend.blue, 0.0)
        assertEquals(0x40ff0000, NativelyColor.decode("[1,4,null,4294901760,0.25]").toArgb())
    }

    @Test fun malformedColorDataIsRejected() {
        for (json in listOf("true", "-1", "4294967296", "[1,0,3,1,0,0,0]", "[1,0,0,2,0,0,0]", "[1,1,\"invented\",0]", "[1,4,null,null,0.5]", "[1,3,\"red\",0,1.2]")) {
            var rejected = false
            try { NativelyColor.decode(json) } catch (_: Exception) { rejected = true }
            assertTrue("Accepted invalid color: $json", rejected)
        }
    }
}

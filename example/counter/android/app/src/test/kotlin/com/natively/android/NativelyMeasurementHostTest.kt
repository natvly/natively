package com.natively.android

import android.content.Context
import android.graphics.Color
import android.widget.TextView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelyMeasurementHostTest {

    private lateinit var context: Context
    private lateinit var host: NativelyAndroidHost

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        host = NativelyAndroidHost(
            contextProvider = { context },
            mainThreadChecker = { true }
        )
        host.rootView = NativelyViewGroup(context)
        host.density = 2.0f
    }

    data class TestMeasurementRequest(
        val text: String,
        val maxWidth: Double = -1.0,
        val maxHeight: Double = -1.0,
        val fontSize: Double = 14.0,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null,
        val maxLines: Int = -1,
        val textScaleFactor: Double = 1.0
    )

    data class TestMeasurementSpan(
        val start: Int,
        val end: Int,
        val fontSize: Double,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null
    )

    data class TestMeasurementRequestV2(
        val text: String,
        val maxWidth: Double = -1.0,
        val maxHeight: Double = -1.0,
        val fontSize: Double = 14.0,
        val fontWeight: Int = 400,
        val fontStyle: Int = 0,
        val fontFamily: String? = null,
        val maxLines: Int = -1,
        val textScaleFactor: Double = 1.0,
        val spans: List<TestMeasurementSpan> = emptyList()
    )

    data class TestMeasurementResult(
        val width: Double,
        val height: Double,
        val baseline: Double,
        val status: Int
    )

    private fun encodeRequests(requests: List<TestMeasurementRequest>): ByteBuffer {
        val payload = ByteBuffer.allocate(65536).order(ByteOrder.LITTLE_ENDIAN)

        for (req in requests) {
            val textBytes = req.text.toByteArray(Charsets.UTF_8)
            payload.putShort(textBytes.size.toShort())
            payload.put(textBytes)

            payload.putDouble(req.fontSize)
            payload.putShort(req.fontWeight.toShort())
            payload.put(req.fontStyle.toByte())

            val familyBytes = req.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
            payload.putShort(familyBytes.size.toShort())
            payload.put(familyBytes)

            payload.putDouble(req.maxWidth)
            payload.putDouble(req.maxHeight)
            payload.putInt(req.maxLines)
            payload.putDouble(req.textScaleFactor)
        }

        val totalLen = 16 + payload.position()
        val fullBuf = ByteBuffer.allocate(totalLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x4D54414E) // 'NATM'
        fullBuf.putInt(1) // version
        fullBuf.putInt(requests.size)
        fullBuf.putInt(payload.position())

        payload.flip()
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    private fun encodeRequestsV2(requests: List<TestMeasurementRequestV2>): ByteBuffer {
        val payload = ByteBuffer.allocate(65536).order(ByteOrder.LITTLE_ENDIAN)

        for (req in requests) {
            val textBytes = req.text.toByteArray(Charsets.UTF_8)
            payload.putShort(textBytes.size.toShort())
            payload.put(textBytes)

            payload.putDouble(req.fontSize)
            payload.putShort(req.fontWeight.toShort())
            payload.put(req.fontStyle.toByte())

            val familyBytes = req.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
            payload.putShort(familyBytes.size.toShort())
            payload.put(familyBytes)

            payload.putDouble(req.maxWidth)
            payload.putDouble(req.maxHeight)
            payload.putInt(req.maxLines)
            payload.putDouble(req.textScaleFactor)

            payload.putShort(req.spans.size.toShort())
            for (span in req.spans) {
                payload.putInt(span.start)
                payload.putInt(span.end)
                payload.putDouble(span.fontSize)
                payload.putShort(span.fontWeight.toShort())
                payload.put(span.fontStyle.toByte())
                val spanFamilyBytes = span.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
                payload.putShort(spanFamilyBytes.size.toShort())
                payload.put(spanFamilyBytes)
            }
        }

        val totalLen = 16 + payload.position()
        val fullBuf = ByteBuffer.allocate(totalLen).order(ByteOrder.LITTLE_ENDIAN)
        fullBuf.putInt(0x4D54414E) // 'NATM'
        fullBuf.putInt(2) // version 2
        fullBuf.putInt(requests.size)
        fullBuf.putInt(payload.position())

        payload.flip()
        fullBuf.put(payload)
        fullBuf.flip()
        return fullBuf
    }

    private fun decodeResults(buf: ByteBuffer): List<TestMeasurementResult> {
        buf.order(ByteOrder.LITTLE_ENDIAN)
        val magic = buf.int
        val version = buf.int
        val count = buf.int
        val payloadLen = buf.int

        assertEquals(0x5254414E, magic) // 'NATR'
        assertTrue(version == 1 || version == 2)
        assertEquals(count * 28, payloadLen)

        val results = mutableListOf<TestMeasurementResult>()
        for (i in 0 until count) {
            val width = buf.double
            val height = buf.double
            val baseline = buf.double
            val status = buf.int
            results.add(TestMeasurementResult(width, height, baseline, status))
        }
        return results
    }

    @Test
    fun testMeasurementBasicAsciiAndProportional() {
        val requests = listOf(
            TestMeasurementRequest(text = "iiii", fontSize = 16.0),
            TestMeasurementRequest(text = "WWWW", fontSize = 16.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        println("DEBUG: results[0]=${results[0]}, results[1]=${results[1]}")
        assertEquals(2, results.size)
        assertEquals(0, results[0].status)
        assertEquals(0, results[1].status)

        // "WWWW" must be strictly wider than "iiii" on proportional font
        assertTrue(results[1].width > results[0].width)
        assertTrue(results[0].width > 0.0)
        assertTrue(results[0].height > 0.0)
    }

    @Test
    fun testMeasurementUnicodeAndEmoji() {
        val requests = listOf(
            TestMeasurementRequest(text = "Hello 🌍🚀", fontSize = 18.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 1 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 1 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(1, results.size)
        assertTrue(results[0].width > 20.0)
        assertTrue(results[0].height > 10.0)
    }

    @Test
    fun testMeasurementFontSizeScaling() {
        val requests = listOf(
            TestMeasurementRequest(text = "Scaling Text", fontSize = 12.0),
            TestMeasurementRequest(text = "Scaling Text", fontSize = 24.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        assertTrue(results[1].width > results[0].width)
        assertTrue(results[1].height > results[0].height)
    }

    @Test
    fun testMeasurementConstrainedWidth() {
        val longText = "The quick brown fox jumps over the lazy dog and runs across the field into the distant mountains."
        val requests = listOf(
            TestMeasurementRequest(text = longText, maxWidth = -1.0, fontSize = 16.0),
            TestMeasurementRequest(text = longText, maxWidth = 80.0, fontSize = 16.0)
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        // Multi-line wrapped text must be taller and narrower than unconstrained single line
        assertTrue(results[1].width <= 80.0)
        assertTrue(results[1].height > results[0].height)
    }

    @Test
    fun testMeasurementFixedMaxLinesCapsNativeLayoutHeight() {
        val requests = listOf(
            TestMeasurementRequest(
                text = "One\nTwo\nThree",
                maxWidth = 200.0,
                fontSize = 20.0,
                maxLines = 3
            ),
            TestMeasurementRequest(
                text = "One\nTwo\nThree\nFour\nFive",
                maxWidth = 200.0,
                fontSize = 20.0,
                maxLines = 3
            ),
            TestMeasurementRequest(
                text = "One\nTwo\nThree\nFour\nFive",
                maxWidth = 200.0,
                fontSize = 20.0
            )
        )
        val reqBuf = encodeRequests(requests)
        val respBuf = ByteBuffer.allocate(16 + requests.size * 28)
            .order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + requests.size * 28L, bytesWritten)
        respBuf.flip()
        val results = decodeResults(respBuf)

        assertEquals(results[0].height, results[1].height, 0.01)
        assertTrue(results[1].height < results[2].height)
    }

    @Test
    fun testMeasurementDensityScalingInvariance() {
        val text = "Consistent Logical Size Across Densities"
        val densities = listOf(1.0f, 1.5f, 2.0f, 3.0f, 4.0f)
        val logicalWidths = mutableListOf<Double>()
        val logicalHeights = mutableListOf<Double>()

        for (d in densities) {
            val reqBuf = encodeRequests(listOf(TestMeasurementRequest(text = text, fontSize = 16.0)))
            val respBuf = ByteBuffer.allocate(16 + 28).order(ByteOrder.LITTLE_ENDIAN)
            val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, d)
            assertEquals(16 + 28L, bytesWritten)
            respBuf.flip()
            val result = decodeResults(respBuf).first()
            logicalWidths.add(result.width)
            logicalHeights.add(result.height)
        }

        // Verify logical coordinates are stable within rounding tolerance across densities (1x to 4x)
        val baseWidth = logicalWidths[0]
        val baseHeight = logicalHeights[0]
        for (i in 1 until densities.size) {
            val diffW = Math.abs(logicalWidths[i] - baseWidth)
            val diffH = Math.abs(logicalHeights[i] - baseHeight)
            assertTrue("Width at density ${densities[i]} ($diffW) should be close to base ($baseWidth)", diffW <= 8.0)
            assertTrue("Height at density ${densities[i]} ($diffH) should be close to base ($baseHeight)", diffH <= 5.0)
        }
    }

    @Test
    fun testMultilineMeasurementMatchesEditTextLineViewport() {
        val density = 2.0f
        for (count in listOf(1, 2, 5)) {
            val text = List(count) { "line" }.joinToString("\n")
            val request = encodeRequests(listOf(TestMeasurementRequest(
                text = text, maxWidth = 300.0, fontSize = 16.0, maxLines = 5
            )))
            val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, context, density))
            response.flip()
            val measured = decodeResults(response).single()
            val editor = android.widget.EditText(context).apply {
                setSingleLine(false)
                includeFontPadding = false
                setPadding(0, 0, 0, 0)
                setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 16 * density)
                gravity = android.view.Gravity.TOP or android.view.Gravity.START
                setText(text)
            }
            editor.measure(
                android.view.View.MeasureSpec.makeMeasureSpec(600, android.view.View.MeasureSpec.EXACTLY),
                android.view.View.MeasureSpec.makeMeasureSpec(1000, android.view.View.MeasureSpec.EXACTLY)
            )
            editor.layout(0, 0, 600, 1000)
            val nativeHeight = editor.layout.getLineBottom(count - 1) / density.toDouble()
            assertEquals("Native editor line viewport for $count lines", nativeHeight, measured.height, 1.0)
            println("MULTILINE_GEOMETRY lines=$count measured=${measured.height} native=$nativeHeight defaultOutlineSurplus=${kotlin.math.max(0.0, 56.0 - measured.height - 32.0)}")
        }
    }

    @Test
    fun testMalformedBuffers() {
        val respBuf = ByteBuffer.allocate(100).order(ByteOrder.LITTLE_ENDIAN)

        // Truncated buffer
        val truncBuf = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        assertEquals(-2L, NativelyMeasurementHost.measureBatch(truncBuf, respBuf, context))

        // Bad magic
        val badMagic = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        badMagic.putInt(0x12345678)
        badMagic.putInt(1)
        badMagic.putInt(0)
        badMagic.putInt(0)
        badMagic.flip()
        assertEquals(-3L, NativelyMeasurementHost.measureBatch(badMagic, respBuf, context))

        // Unsupported version
        val badVersion = ByteBuffer.allocate(16).order(ByteOrder.LITTLE_ENDIAN)
        badVersion.putInt(0x4D54414E)
        badVersion.putInt(99)
        badVersion.putInt(0)
        badVersion.putInt(0)
        badVersion.flip()
        assertEquals(-4L, NativelyMeasurementHost.measureBatch(badVersion, respBuf, context))
    }

    @Test
    fun testTextViewTextColorAndFontPropertyMutations() {
        // Step 1: Create TextView with text, color, and font
        val payload1 = ByteBuffer.allocate(1024).order(ByteOrder.LITTLE_ENDIAN)
        // CREATE_NODE(1, "TextView")
        payload1.put(0x01)
        payload1.putLong(1)
        val typeBytes = "TextView".toByteArray(Charsets.UTF_8)
        payload1.putShort(typeBytes.size.toShort())
        payload1.put(typeBytes)

        // SET_PROPERTY(1, "text", "Hello Natively")
        payload1.put(0x07)
        payload1.putLong(1)
        val textProp = "text".toByteArray(Charsets.UTF_8)
        payload1.putShort(textProp.size.toShort())
        payload1.put(textProp)
        payload1.put(0x04) // STRING
        val strVal = "Hello Natively".toByteArray(Charsets.UTF_8)
        payload1.putShort(strVal.size.toShort())
        payload1.put(strVal)

        // SET_PROPERTY(1, "textColor", 0xFFFF0000)
        payload1.put(0x07)
        payload1.putLong(1)
        val colProp = "textColor".toByteArray(Charsets.UTF_8)
        payload1.putShort(colProp.size.toShort())
        payload1.put(colProp)
        payload1.put(0x07) // COLOR
        payload1.putInt(0xFFFF0000.toInt())

        // SET_PROPERTY(1, "fontSize", 20.0)
        payload1.put(0x07)
        payload1.putLong(1)
        val sizeProp = "fontSize".toByteArray(Charsets.UTF_8)
        payload1.putShort(sizeProp.size.toShort())
        payload1.put(sizeProp)
        payload1.put(0x03) // DOUBLE
        payload1.putDouble(20.0)

        // SET_PROPERTY(1, "fontWeight", 700)
        payload1.put(0x07)
        payload1.putLong(1)
        val weightProp = "fontWeight".toByteArray(Charsets.UTF_8)
        payload1.putShort(weightProp.size.toShort())
        payload1.put(weightProp)
        payload1.put(0x02) // INT64
        payload1.putLong(700L)

        val batch1 = ByteBuffer.allocate(16 + payload1.position()).order(ByteOrder.LITTLE_ENDIAN)
        batch1.put(0x4E.toByte())
        batch1.put(0x41.toByte())
        batch1.put(0x54.toByte())
        batch1.put(0x56.toByte())
        batch1.putInt(NativelyWireDecoder.ABI_VERSION)
        batch1.putInt(5) // 5 commands
        batch1.putInt(payload1.position())
        payload1.flip()
        batch1.put(payload1)
        batch1.flip()

        val res1 = host.applyMutations(batch1)
        assertEquals(NativelyWireError.OK, res1)

        val initialTextView = host.registry[1] as? TextView
        assertNotNull(initialTextView)
        assertEquals("Hello Natively", initialTextView?.text?.toString())
        assertEquals(0xFFFF0000.toInt(), initialTextView?.currentTextColor)
        assertEquals(20.0 * host.density, initialTextView?.textSize?.toDouble() ?: -1.0, 0.5)

        // Step 2: Update ONLY textColor to green (render-only property)
        val payload2 = ByteBuffer.allocate(256).order(ByteOrder.LITTLE_ENDIAN)
        payload2.put(0x07)
        payload2.putLong(1)
        payload2.putShort(colProp.size.toShort())
        payload2.put(colProp)
        payload2.put(0x07) // COLOR
        payload2.putInt(0xFF00FF00.toInt())

        val batch2 = ByteBuffer.allocate(16 + payload2.position()).order(ByteOrder.LITTLE_ENDIAN)
        batch2.put(0x4E.toByte())
        batch2.put(0x41.toByte())
        batch2.put(0x54.toByte())
        batch2.put(0x56.toByte())
        batch2.putInt(NativelyWireDecoder.ABI_VERSION)
        batch2.putInt(1) // 1 command
        batch2.putInt(payload2.position())
        payload2.flip()
        batch2.put(payload2)
        batch2.flip()

        val res2 = host.applyMutations(batch2)
        assertEquals(NativelyWireError.OK, res2)

        val updatedTextView = host.registry[1] as? TextView
        assertNotNull(updatedTextView)
        // Crucial invariant: View identity preserved!
        assertSame("TextView instance MUST be preserved across color change", initialTextView, updatedTextView)
        assertEquals(0xFF00FF00.toInt(), updatedTextView?.currentTextColor)
    }

    @Test
    fun testNativeTextMeasurementWithMixedStylesVersion2() {
        // Measure mixed-style text: "Small BIG"
        // Base style: 12.0
        // Span 0: 0..5 ("Small"), fontSize 12.0
        // Span 1: 6..9 ("BIG"), fontSize 32.0, bold (700)
        val mixedRequest = TestMeasurementRequestV2(
            text = "Small BIG",
            fontSize = 12.0,
            spans = listOf(
                TestMeasurementSpan(start = 0, end = 5, fontSize = 12.0, fontWeight = 400),
                TestMeasurementSpan(start = 6, end = 9, fontSize = 32.0, fontWeight = 700)
            )
        )

        val uniformRequest = TestMeasurementRequestV2(
            text = "Small BIG",
            fontSize = 12.0,
            spans = emptyList()
        )

        val reqBuf = encodeRequestsV2(listOf(uniformRequest, mixedRequest))
        val respBuf = ByteBuffer.allocate(16 + 2 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        assertEquals(16 + 2 * 28L, bytesWritten)

        respBuf.flip()
        val results = decodeResults(respBuf)
        assertEquals(2, results.size)
        assertEquals(0, results[0].status)
        assertEquals(0, results[1].status)

        val uniformResult = results[0]
        val mixedResult = results[1]

        // Mixed style with 32px bold font MUST be strictly wider and taller than uniform 12px text
        assertTrue(
            "Mixed style width (${mixedResult.width}) must be greater than uniform 12px width (${uniformResult.width})",
            mixedResult.width > uniformResult.width
        )
        assertTrue(
            "Mixed style height (${mixedResult.height}) must be greater than uniform 12px height (${uniformResult.height})",
            mixedResult.height > uniformResult.height
        )
    }

    @Test
    fun testNativeTextMeasurementVersion2RejectsOutOfBoundsSpan() {
        val badRequest = TestMeasurementRequestV2(
            text = "Short",
            fontSize = 14.0,
            spans = listOf(
                // Span end (10) exceeds text length (5)
                TestMeasurementSpan(start = 0, end = 10, fontSize = 20.0)
            )
        )

        val reqBuf = encodeRequestsV2(listOf(badRequest))
        val respBuf = ByteBuffer.allocate(16 + 1 * 28).order(ByteOrder.LITTLE_ENDIAN)

        val bytesWritten = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
        // Semantic span violations use INVALID_PROPERTY_TYPE.
        assertEquals(-12L, bytesWritten)
    }

    @Test
    fun testNativeTextMeasurementVersion2RejectsInvalidSpanStyleFields() {
        val invalidSpans = listOf(
            TestMeasurementSpan(start = 0, end = 5, fontSize = Double.NaN),
            TestMeasurementSpan(start = 0, end = 5, fontSize = 14.0, fontWeight = 950),
            TestMeasurementSpan(start = 0, end = 5, fontSize = 14.0, fontStyle = 2)
        )

        for (span in invalidSpans) {
            val request = TestMeasurementRequestV2(
                text = "Short",
                spans = listOf(span)
            )
            val reqBuf = encodeRequestsV2(listOf(request))
            val respBuf = ByteBuffer.allocate(16 + 28).order(ByteOrder.LITTLE_ENDIAN)

            val result = NativelyMeasurementHost.measureBatch(reqBuf, respBuf, context, 2.0f)
            assertEquals(-12L, result)
        }
    }

}

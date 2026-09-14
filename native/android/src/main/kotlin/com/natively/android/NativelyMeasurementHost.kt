package com.natively.android

import android.content.Context
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/**
 * Android Native Text Measurement Host.
 *
 * Implements deterministic leaf intrinsic text measurement on the Android platform
 * using Android's native TextPaint and StaticLayout.
 *
 * Invariants:
 * - ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
 * - Logical points in, logical points out (converted via density).
 * - Compact binary Little-Endian wire protocol matching FFI ABI.
 */
object NativelyMeasurementHost {
    const val REQUEST_MAGIC = 0x4D54414E // 'NATM'
    const val RESPONSE_MAGIC = 0x5254414E // 'NATR'
    const val ABI_VERSION = 1
    const val HEADER_LENGTH = 16
    const val RESULT_RECORD_LENGTH = 28

    /**
     * Measures a batch of text requests from a binary NATM buffer and writes results
     * into a NATR response buffer.
     *
     * @param requestBuffer Input Little-Endian ByteBuffer.
     * @param responseBuffer Output Little-Endian ByteBuffer.
     * @return Total response bytes written on success (>= 0), or negative error code on failure.
     */
    fun measureBatch(
        requestBuffer: ByteBuffer,
        responseBuffer: ByteBuffer,
        context: Context? = NativelyAndroidHost.shared.contextProvider(),
        densityOverride: Float? = null
    ): Long {
        if (requestBuffer.remaining() < HEADER_LENGTH) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        requestBuffer.order(ByteOrder.LITTLE_ENDIAN)
        responseBuffer.order(ByteOrder.LITTLE_ENDIAN)

        val magic = requestBuffer.int
        if (magic != REQUEST_MAGIC) {
            return -3L // NATIVELY_ERROR_INVALID_MAGIC
        }

        val version = requestBuffer.int
        if (version != ABI_VERSION) {
            return -4L // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }

        val count = requestBuffer.int
        val payloadLen = requestBuffer.int

        if (count < 0 || payloadLen < 0 || requestBuffer.remaining() < payloadLen) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        val requiredResponseCapacity = HEADER_LENGTH + count * RESULT_RECORD_LENGTH
        if (responseBuffer.remaining() < requiredResponseCapacity) {
            return -2L // NATIVELY_ERROR_INVALID_LENGTH
        }

        val density = densityOverride ?: NativelyAndroidHost.shared.density

        // Reserve header space in response
        responseBuffer.position(HEADER_LENGTH)

        for (i in 0 until count) {
            if (requestBuffer.remaining() < 2) return -5L // Truncated
            val contentLen = requestBuffer.short.toInt() and 0xFFFF
            if (requestBuffer.remaining() < contentLen) return -5L
            val contentBytes = ByteArray(contentLen)
            requestBuffer.get(contentBytes)
            val content = String(contentBytes, Charsets.UTF_8)

            if (requestBuffer.remaining() < 13) return -5L
            val fontSize = requestBuffer.double
            val fontWeight = requestBuffer.short.toInt() and 0xFFFF
            val fontStyle = requestBuffer.get().toInt() and 0xFF
            val familyLen = requestBuffer.short.toInt() and 0xFFFF

            if (requestBuffer.remaining() < familyLen) return -5L
            val familyBytes = ByteArray(familyLen)
            requestBuffer.get(familyBytes)
            val family = if (familyLen > 0) String(familyBytes, Charsets.UTF_8) else null

            if (requestBuffer.remaining() < 28) return -5L
            val maxWidth = requestBuffer.double
            val maxHeight = requestBuffer.double
            val maxLines = requestBuffer.int
            val textScaleFactor = requestBuffer.double

            val fontSizePx = NativelyTextStyleResolver.resolveTextSizePx(
                fontSize = fontSize,
                density = density,
                textScaleFactor = textScaleFactor
            )

            val typeface = NativelyTextStyleResolver.resolveTypeface(
                context,
                family,
                fontWeight,
                fontStyle
            )

            val paint = TextPaint(TextPaint.ANTI_ALIAS_FLAG).apply {
                this.textSize = fontSizePx
                this.typeface = typeface
            }

            val measuredWidthLogical: Double
            val measuredHeightLogical: Double
            val baselineLogical: Double

            if (content.isEmpty()) {
                val fm = paint.fontMetrics
                measuredWidthLogical = 0.0
                measuredHeightLogical = ceil((fm.descent - fm.ascent) / density).toDouble()
                baselineLogical = ceil(-fm.ascent / density).toDouble()
            } else {
                val layout: StaticLayout
                if (maxWidth >= 0.0) {
                    val widthConstraintPx = max(1, ceil(maxWidth * density).toInt())
                    layout = createStaticLayout(content, paint, widthConstraintPx, maxLines)
                    var maxLineWidth = 0.0f
                    for (line in 0 until layout.lineCount) {
                        maxLineWidth = max(maxLineWidth, layout.getLineWidth(line))
                    }
                    val measuredPx = ceil(maxLineWidth).toDouble()
                    measuredWidthLogical = min(ceil(measuredPx / density), maxWidth)
                } else {
                    val desiredWidthPx = max(1, ceil(Layout.getDesiredWidth(content, paint)).toInt())
                    layout = createStaticLayout(content, paint, desiredWidthPx, maxLines)
                    var maxLineWidth = 0.0f
                    for (line in 0 until layout.lineCount) {
                        maxLineWidth = max(maxLineWidth, layout.getLineWidth(line))
                    }
                    val measuredPx = ceil(maxLineWidth).toDouble()
                    measuredWidthLogical = ceil(measuredPx / density)
                }

                measuredHeightLogical = ceil(layout.height / density.toDouble())
                baselineLogical = (layout.getLineBaseline(0) / density).toDouble()
            }

            // Write 28-byte result record
            responseBuffer.putDouble(measuredWidthLogical)
            responseBuffer.putDouble(measuredHeightLogical)
            responseBuffer.putDouble(baselineLogical)
            responseBuffer.putInt(0) // status = 0 (OK)
        }

        // Write 16-byte response header at start
        responseBuffer.putInt(0, RESPONSE_MAGIC)
        responseBuffer.putInt(4, ABI_VERSION)
        responseBuffer.putInt(8, count)
        responseBuffer.putInt(12, count * RESULT_RECORD_LENGTH)

        return requiredResponseCapacity.toLong()
    }

    @Suppress("DEPRECATION")
    private fun createStaticLayout(
        text: CharSequence,
        paint: TextPaint,
        widthPx: Int,
        maxLines: Int
    ): StaticLayout {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val builder = StaticLayout.Builder.obtain(text, 0, text.length, paint, widthPx)
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .setIncludePad(false)
                .setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE)
                .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NONE)
            if (maxLines > 0) {
                builder.setMaxLines(maxLines)
            }
            builder.build()
        } else {
            StaticLayout(
                text,
                paint,
                widthPx,
                Layout.Alignment.ALIGN_NORMAL,
                1.0f,
                0.0f,
                false
            )
        }
    }
}

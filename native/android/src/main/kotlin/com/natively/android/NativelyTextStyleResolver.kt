package com.natively.android

import android.content.Context
import android.graphics.Color
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.graphics.drawable.ColorDrawable
import org.json.JSONObject
import org.json.JSONArray
import java.security.MessageDigest
import java.nio.ByteBuffer
import java.nio.ByteOrder
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.TextPaint
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.text.style.MetricAffectingSpan
import android.util.TypedValue
import android.widget.TextView

/**
 * Metric-affecting span to apply Typeface across all Android API levels.
 */
class CustomTypefaceSpan private constructor(
    private val resolve: (Typeface?) -> Typeface
) : MetricAffectingSpan() {
    constructor(typeface: Typeface) : this({ typeface })

    internal constructor(context: Context, family: String?, weight: Int, style: Int) : this({ native ->
        NativelyTextStyleResolver.resolveTypeface(context, family, weight, style, native)
    })

    override fun updateDrawState(ds: TextPaint) {
        ds.typeface = resolve(ds.typeface)
    }

    override fun updateMeasureState(paint: TextPaint) {
        paint.typeface = resolve(paint.typeface)
    }
}

/**
 * Shared text-style resolution for native Android measurement and TextView rendering.
 *
 * Invariant: ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
 */
object NativelyTextStyleResolver {
    private data class BundledFace(val typeface: Typeface, val bytes: ByteArray)

    private var bundledFaces: Map<String, BundledFace>? = null
    private var bundledDigest = "none"
    private val glyphImages = object : android.util.LruCache<String, Bitmap>(16 * 1024 * 1024) {
        override fun sizeOf(key: String, value: Bitmap): Int = value.allocationByteCount
    }

    internal fun glyphLabel(context: Context, descriptor: String): Triple<Typeface, String, Double> {
        val values = JSONArray(descriptor)
        require(values.length() == 3)
        loadBundledFonts(context)
        val face = bundledFaces?.get(values.getString(0)) ?: error("Missing bundled face")
        val scalar = values.getLong(1)
        val size = values.getDouble(2)
        require(scalar in 0L..0x10ffffL && scalar !in 0xd800L..0xdfffL && size.isFinite() && size > 0 && size <= 4096)
        require(hasBundledGlyph(face.bytes, scalar.toInt()))
        return Triple(face.typeface, String(Character.toChars(scalar.toInt())), size)
    }

    private fun bundledBytes(context: Context, asset: String, maximum: Int): ByteArray =
        context.assets.open(asset).use {
            val result = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                require(result.size() <= maximum - count)
                result.write(buffer, 0, count)
            }
            result.toByteArray()
        }

    internal fun bundledFontIdentity(context: Context): String {
        loadBundledFonts(context)
        return bundledDigest
    }

    private fun loadBundledFonts(context: Context) {
        if (bundledFaces != null) return
        if ("font_manifest.json" !in context.assets.list("natively_assets").orEmpty()) {
            bundledFaces = emptyMap()
            return
        }
        val manifest = bundledBytes(context, "natively_assets/font_manifest.json", 1024 * 1024)
        require(manifest.size <= 1024 * 1024)
        val objectValue = JSONObject(String(manifest, Charsets.UTF_8))
        require(objectValue.getInt("version") == 1)
        val entries = objectValue.getJSONArray("fonts")
        require(entries.length() <= 256)
        val faces = LinkedHashMap<String, BundledFace>()
        val identities = mutableListOf<Pair<String, String>>()
        repeat(entries.length()) { index ->
            val entry = entries.getJSONObject(index)
            val family = entry.getString("family")
            val asset = entry.getString("asset")
            val weight = entry.getInt("weight")
            val style = entry.getString("style")
            val digest = entry.getString("sha256")
            require(family.isNotEmpty() && weight in 100..900 && weight % 100 == 0 &&
                style in listOf("normal", "italic") && digest.matches(Regex("[0-9a-f]{64}")))
            require(!asset.startsWith("/") && !asset.contains('\\') &&
                asset.split('/').all { it.isNotEmpty() && it != "." && it != ".." })
            val packageName = entry.get("package")
            require(packageName === JSONObject.NULL || packageName is String)
            val selector = JSONArray(listOf(packageName, family, weight, style)).toString()
            require(selector !in faces)
            val bytes = bundledBytes(context, "natively_assets/$asset", 32 * 1024 * 1024)
            require(bytes.size <= 32 * 1024 * 1024 && sha256(bytes) == digest)
            val face = Typeface.createFromAsset(context.assets, "natively_assets/$asset")
            faces[selector] = BundledFace(face, bytes)
            identities += JSONArray(listOf(packageName, family, weight, style, asset)).toString() to digest
        }
        bundledDigest = sha256(identities.sortedBy { it.first }.joinToString("") {
            it.first + "\t" + it.second + "\n"
        }.toByteArray(Charsets.UTF_8))
        bundledFaces = faces
    }

    private fun sha256(bytes: ByteArray) = MessageDigest.getInstance("SHA-256")
        .digest(bytes).joinToString("") { "%02x".format(it.toInt() and 0xff) }

    internal fun bundledGlyph(context: Context, selector: String, codePoint: Int,
        size: Double, mirrored: Boolean, density: Float): Drawable {
        loadBundledFonts(context)
        val face = bundledFaces?.get(selector) ?: error("Unknown bundled glyph face: $selector")
        require(codePoint in 0..0x10ffff && codePoint !in 0xd800..0xdfff &&
            size.isFinite() && size >= 0 && size * density <= 4096)
        // Paint.hasGlyph may consult fallback faces. Inspect only the selected
        // font's public SFNT cmap to reject absent glyphs before native drawing.
        require(hasBundledGlyph(face.bytes, codePoint)) { "Glyph is absent from its declared font" }
        if (size == 0.0) return object : ColorDrawable(Color.TRANSPARENT) {
            override fun getIntrinsicWidth() = 0
            override fun getIntrinsicHeight() = 0
        }

        val key = "$selector/$codePoint/$size/$mirrored/$density"
        glyphImages.get(key)?.let { return BitmapDrawable(context.resources, it) }
        val pixels = kotlin.math.ceil(size * density).toInt()
        val bitmap = Bitmap.createBitmap(pixels, pixels, Bitmap.Config.ARGB_8888)
        val paint = TextPaint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
            typeface = face.typeface
            textSize = (size * density).toFloat()
            color = Color.BLACK
        }
        val canvas = Canvas(bitmap)
        if (mirrored) { canvas.translate(pixels.toFloat(), 0f); canvas.scale(-1f, 1f) }
        val text = String(Character.toChars(codePoint))
        canvas.drawText(text, (pixels - paint.measureText(text)) / 2,
            (pixels - paint.fontMetrics.ascent - paint.fontMetrics.descent) / 2, paint)
        glyphImages.put(key, bitmap)
        return BitmapDrawable(context.resources, bitmap)
    }

    private fun hasBundledGlyph(bytes: ByteArray, codePoint: Int): Boolean {
        val data = ByteBuffer.wrap(bytes).order(ByteOrder.BIG_ENDIAN)
        fun u16(at: Int): Int { require(at >= 0 && at <= bytes.size - 2); return data.getShort(at).toInt() and 0xffff }
        fun u32(at: Int): Long { require(at >= 0 && at <= bytes.size - 4); return data.getInt(at).toLong() and 0xffffffffL }
        fun offset(at: Int): Int { val value = u32(at); require(value <= bytes.size); return value.toInt() }
        require(bytes.size >= 12)
        require(12L + u16(4) * 16L <= bytes.size)
        repeat(u16(4)) tableLoop@ { table ->
            val entry = 12 + table * 16
            if (u32(entry) != 0x636d6170L) return@tableLoop
            val cmap = offset(entry + 8)
            val limit = cmap.toLong() + u32(entry + 12)
            require(limit <= bytes.size)
            require(cmap + 4L + u16(cmap + 2) * 8L <= limit)
            repeat(u16(cmap + 2)) encodingLoop@ { encoding ->
                val at = cmap + 4 + encoding * 8
                val platform = u16(at)
                val encodingId = u16(at + 2)
                if (platform != 0 && !(platform == 3 && encodingId in listOf(1, 10))) return@encodingLoop
                val subtable = cmap + offset(at + 4)
                require(subtable >= cmap && subtable + 2L <= limit)
                when (u16(subtable)) {
                    12 -> {
                        val length = u32(subtable + 4)
                        require(length >= 16 && subtable + length <= limit)
                        val groups = u32(subtable + 12)
                        require(groups <= (length - 16) / 12)
                        for (group in 0 until groups.toInt()) {
                            val row = subtable + 16 + group * 12
                            if (codePoint.toLong() in u32(row)..u32(row + 4)) {
                                return u32(row + 8) + codePoint - u32(row) != 0L
                            }
                        }
                    }
                    4 -> if (codePoint <= 0xffff) {
                        val length = u16(subtable + 2)
                        require(length >= 16 && subtable + length <= limit)
                        val segments = u16(subtable + 6) / 2
                        require(segments > 0 && 16 + segments * 8 <= length)
                        val endBase = subtable + 14
                        val startBase = endBase + segments * 2 + 2
                        val deltaBase = startBase + segments * 2
                        val rangeBase = deltaBase + segments * 2
                        for (segment in 0 until segments) {
                            if (codePoint !in u16(startBase + segment * 2)..u16(endBase + segment * 2)) continue
                            val delta = u16(deltaBase + segment * 2)
                            val range = u16(rangeBase + segment * 2)
                            if (range == 0) return ((codePoint + delta) and 0xffff) != 0
                            val glyphOffset = rangeBase + segment * 2 + range +
                                2 * (codePoint - u16(startBase + segment * 2))
                            require(glyphOffset + 2 <= subtable + length)
                            val glyph = u16(glyphOffset)
                            return glyph != 0 && ((glyph + delta) and 0xffff) != 0
                        }
                    }
                }
            }
        }
        return false
    }

    fun resolveTypeface(
        context: Context?,
        fontFamily: String?,
        fontWeight: Int,
        fontStyle: Int,
        nativeDefaults: Typeface? = null
    ): Typeface {
        val baseTypeface = if (!fontFamily.isNullOrEmpty()) {
            Typeface.create(fontFamily, Typeface.NORMAL)
        } else {
            nativeDefaults ?: Typeface.DEFAULT
        }

        val isItalic = when (fontStyle) {
            0 -> false
            1 -> true
            else -> nativeDefaults?.isItalic ?: false
        }
        val targetWeight = if (fontWeight in 100..900) fontWeight else {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
                nativeDefaults?.weight ?: 400
            } else {
                if (nativeDefaults?.isBold == true) 700 else 400
            }
        }

        return if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.P) {
            Typeface.create(baseTypeface, targetWeight, isItalic)
        } else {
            val isBold = targetWeight >= 700
            val styleFlags = when {
                isBold && isItalic -> Typeface.BOLD_ITALIC
                isBold -> Typeface.BOLD
                isItalic -> Typeface.ITALIC
                else -> Typeface.NORMAL
            }
            Typeface.create(baseTypeface, styleFlags)
        }
    }


    /**
     * Resolves Natively logical font size to physical pixels. Natively keeps
     * text scaling explicit in Natively's environment identity. Measurement
     * and rendering both use ordinary display density here; the Phase 10
     * textScaleFactor is applied deliberately rather than implicitly through SP.
     */
    fun resolveTextSizePx(
        fontSize: Double,
        density: Float,
        textScaleFactor: Double = 1.0,
        allowZeroSize: Boolean = false
    ): Float {
        val effectiveSize = (if (fontSize > 0.0 || (allowZeroSize && fontSize == 0.0)) fontSize else 14.0) *
            (if (textScaleFactor > 0.0) textScaleFactor else 1.0)
        return (effectiveSize * density).toFloat()
    }

    /** Applies the exact effective metric style used by measurement. */
    fun applyMetricStyle(
        textView: TextView,
        context: Context?,
        fontFamily: String?,
        fontSize: Double,
        fontWeight: Int,
        fontStyle: Int,
        density: Float,
        allowZeroSize: Boolean = false
    ) {
        textView.typeface = resolveTypeface(
            context,
            fontFamily,
            fontWeight,
            fontStyle
        )
        textView.setTextSize(
            TypedValue.COMPLEX_UNIT_PX,
            resolveTextSizePx(fontSize, density, allowZeroSize = allowZeroSize)
        )
    }

    fun resolveColor(argb: Long): Int {
        return argb.toInt()
    }

    fun buildSpannable(
        attrText: NativelyAttributedText,
        context: Context?,
        density: Float,
        nativeDefaults: Typeface? = null,
        inheritOmittedSize: Boolean = false,
    ): SpannableStringBuilder {
        val ssb = SpannableStringBuilder(attrText.text)
        val textLen = attrText.text.length
        for (run in attrText.runs) {
            val start = run.start.toInt()
            val end = run.end.toInt()
            if (start < 0 || end > textLen || start >= end) continue

            val sizePx = Math.round(run.fontSize * density).toInt()
            // Optional button typography uses zero for an absent run size.
            // In that case the TextView paint already has the resolved size.
            if (sizePx >= 0 && (!inheritOmittedSize || run.fontSize != 0.0)) {
                ssb.setSpan(
                    AbsoluteSizeSpan(sizePx),
                    start,
                    end,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }

            val typeface = resolveTypeface(
                context,
                run.fontFamily,
                run.fontWeight,
                run.fontStyle,
                nativeDefaults
            )
            ssb.setSpan(
                CustomTypefaceSpan(typeface),
                start,
                end,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
            )

            if (run.color != null || run.colorValue != null) {
                ssb.setSpan(
                    ForegroundColorSpan(run.colorValue?.toArgb(context) ?: resolveColor(run.color!!)),
                    start,
                    end,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }
        }
        return ssb
    }
}

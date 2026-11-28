package com.natively.android

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.graphics.RectF
import android.view.View
import android.widget.ImageView
import android.util.JsonReader
import android.util.JsonToken
import org.json.JSONArray
import java.io.StringReader
import java.net.HttpURLConnection
import java.net.URI

internal object NativelyImageWire {
    fun id(value: Any?): Long? = (value as? String)?.takeIf {
        it.matches(Regex("[0-7][0-9a-f]{15}"))
    }?.toLongOrNull(16)?.takeIf { it > 0 }

    private fun fields(value: NativelyValue, count: Int): JSONArray? = try {
        val text = (value as NativelyValue.StringValue).value
        // JSONObject's parser accepts JavaScript syntax; the private contract is JSON.
        JsonReader(StringReader(text)).use { reader ->
            reader.isLenient = false
            reader.beginArray()
            while (reader.hasNext()) {
                when (reader.peek()) {
                    JsonToken.STRING -> reader.nextString()
                    JsonToken.NUMBER -> reader.nextDouble()
                    else -> throw IllegalArgumentException("Invalid image metadata value")
                }
            }
            reader.endArray()
            require(reader.peek() == JsonToken.END_DOCUMENT)
        }
        val fields = JSONArray(text)
        fields.takeIf { it.length() == count && it.get(0) is Number && it.getDouble(0) == 1.0 }
    } catch (_: Exception) { null }

    data class Source(val token: String, val uri: String, val scale: Double)
    data class Owner(val id: Long, val token: String)

    fun source(value: NativelyValue): Source? {
        return try {
            val fields = fields(value, 4) ?: return null
            if (id(fields.get(1)) == null || fields.get(2) !is String || fields.get(3) !is Number) return null
            val uri = fields.getString(2)
            val scale = fields.getDouble(3)
            if (!scale.isFinite() || scale <= 0) return null
            if (uri.startsWith("asset://")) {
                val key = uri.removePrefix("asset://")
                if (key.isEmpty() || key.startsWith("/") || ".." in key.split('/')) return null
            } else {
                val parsed = URI(uri)
                if (parsed.scheme !in setOf("http", "https") || parsed.host.isNullOrEmpty()) return null
            }
            Source(fields.getString(1), uri, scale)
        } catch (_: Exception) { null }
    }

    fun owner(value: NativelyValue): Owner? {
        val fields = fields(value, 3) ?: return null
        val owner = id(fields.get(1)) ?: return null
        if (id(fields.get(2)) == null) return null
        return Owner(owner, fields.getString(2))
    }

    fun valid(type: String?, name: String, value: NativelyValue): Boolean? {
        if (name == "imageSource") return type == "UIView" && (value is NativelyValue.NullValue || source(value) != null)
        if (name == "imageOwner") return type == "UIImageView" && (value is NativelyValue.NullValue || owner(value) != null)
        if (name in setOf("imageMirror", "imageExcludeSemantics", "imageSemanticLabel") && type != "UIImageView") return false
        if (type != "UIImageView") return null
        val allowed = setOf("imageFit", "imageAlignment", "imageMirror", "imageSemanticLabel", "imageExcludeSemantics")
        if (value is NativelyValue.NullValue) return name in allowed
        return when (name) {
            "imageFit" -> value is NativelyValue.IntValue && value.value in 0L..6L
            "imageAlignment" -> value is NativelyValue.StringValue && value.value.split(',').let {
                it.size == 2 && it.all { number -> number.toDoubleOrNull()?.isFinite() == true }
            }
            "imageMirror", "imageExcludeSemantics" -> value is NativelyValue.BoolValue
            "imageSemanticLabel" -> value is NativelyValue.StringValue
            else -> false
        }
    }
}

/** One acquisition identity, also closing resources when replacement races I/O. */
internal class NativelyImageLoad {
    @Volatile var cancelled = false
    @Volatile var connection: HttpURLConnection? = null

    // Set and consumed only on the host main thread.
    var managedAssetPending = false

    fun cancel() {
        cancelled = true
        connection?.disconnect()
    }
}

/** Native pixel presentation; canonical structural frames always come from Dart. */
internal class NativelyImageView(context: Context) : ImageView(context) {
    val properties = HashMap<String, NativelyValue>()
    var bitmap: Bitmap? = null
    var sourceScale = 1.0
    var density = 1f

    init {
        scaleType = ScaleType.MATRIX
        adjustViewBounds = false
        isClickable = false
        isFocusable = false
        setPadding(0, 0, 0, 0)
    }

    fun update() {
        setImageDrawable(bitmap?.let { decoded ->
            android.graphics.drawable.BitmapDrawable(resources, decoded).apply {
                // The matrix already accounts for host density and provider scale.
                setTargetDensity(decoded.density)
            }
        })
        importantForAccessibility = if (properties["imageExcludeSemantics"] == NativelyValue.BoolValue(true))
            View.IMPORTANT_FOR_ACCESSIBILITY_NO else View.IMPORTANT_FOR_ACCESSIBILITY_YES
        contentDescription = (properties["imageSemanticLabel"] as? NativelyValue.StringValue)?.value ?: ""
        updateMatrix()
        invalidate()
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        clipBounds = android.graphics.Rect(0, 0, w, h)
        updateMatrix()
    }

    private fun updateMatrix() {
        val bitmap = bitmap ?: return
        val fit = (properties["imageFit"] as? NativelyValue.IntValue)?.value?.toInt() ?: 1
        val alignment = (properties["imageAlignment"] as? NativelyValue.StringValue)?.value?.split(',')
        val destination = imageDestinationRect(RectF(0f, 0f, width.toFloat(), height.toFloat()),
            (bitmap.width / sourceScale * density).toFloat(), (bitmap.height / sourceScale * density).toFloat(),
            fit, alignment?.let { it[0].toDouble() to it[1].toDouble() } ?: (0.0 to 0.0))
        val mirror = properties["imageMirror"] == NativelyValue.BoolValue(true)
        val matrix = Matrix()
        val sx = destination.width() / bitmap.width
        val sy = destination.height() / bitmap.height
        if (mirror) {
            matrix.setScale(-sx, sy)
            matrix.postTranslate(width - destination.left, destination.top)
        } else {
            matrix.setScale(sx, sy)
            matrix.postTranslate(destination.left, destination.top)
        }
        imageMatrix = matrix
    }
}

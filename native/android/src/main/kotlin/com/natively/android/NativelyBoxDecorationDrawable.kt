package com.natively.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.LinearGradient
import android.graphics.NinePatch
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.drawable.Drawable

/**
 * Android Drawable implementing Natively's generic BoxDecoration rendering model.
 *
 * Supports:
 * - Uniform and asymmetric borders (per-side borders)
 * - Uniform and asymmetric corner radii (8 values)
 * - BoxShape: rectangle and circle (oval)
 * - Gradients: Linear, Radial, Sweep with colors, stops, tile modes, and transforms
 * - Multiple shadows with color, offset, blur, and spread
 * - Decoration images with fit, opacity, alignment, and clipping to shape
 * - Background blend modes
 */
class NativelyBoxDecorationDrawable(
    private var density: Float = 1.0f
) : Drawable() {

    internal var colorContext: android.content.Context? = null

    var visibleHeight: Float? = null
        set(value) {
            if (field == value) return
            field = value
            pathDirty = true
            invalidateSelf()
        }

    var backgroundColorValue: NativelyColor? = null
        set(value) { field = value; invalidateSelf() }

    var backgroundColor: Int? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    internal val opaqueSolidFill: Int?
        get() = backgroundColor?.takeIf {
            backgroundColorValue == null &&
            Color.alpha(it) == 255 && shape == 0 && !isClipOval &&
                borderRadius == 0f && borderRadiusCorners == null &&
                borderWidth == 0f && perSideBorders == null && shadows.isEmpty() &&
                visibleHeight == null && gradientType == null && bitmap == null &&
                backgroundBlendMode == null
        }

    var shape: Int = 0 // 0: rectangle, 1: circle, 2: oval
        set(value) {
            field = value
            pathDirty = true
            invalidateSelf()
        }

    var isClipOval: Boolean = false
        set(value) {
            field = value
            pathDirty = true
            invalidateSelf()
        }

    var borderRadius: Float = 0f
        set(value) {
            field = value
            pathDirty = true
            invalidateSelf()
        }

    var borderRadiusCorners: FloatArray? = null
        set(value) {
            field = value
            pathDirty = true
            invalidateSelf()
        }

    var borderWidth: Float = 0f
        set(value) {
            field = value
            invalidateSelf()
        }

    var borderColorValue: NativelyColor? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var borderColor: Int? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var borderStyle: Int = 1 // 0: none, 1: solid
        set(value) {
            field = value
            invalidateSelf()
        }

    var perSideBorders: Array<NativelyAndroidHost.BorderSideConfig>? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var gradientType: String? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var gradientColorValues: List<NativelyColor>? = null

    var gradientColors: IntArray? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var gradientStops: FloatArray? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    var shadows: List<NativelyAndroidHost.ShadowConfig> = emptyList()
        set(value) {
            field = value
            invalidateSelf()
        }

    var bitmap: Bitmap? = null
        set(value) {
            if (field !== value) nativeNinePatch = null
            field = value
            invalidateSelf()
        }

    var imageFit: Int = 0
        set(value) {
            field = value
            invalidateSelf()
        }

    var imageRepeat: Int = 3
        set(value) {
            field = value
            invalidateSelf()
        }

    var imageOpacity: Float = 1.0f
        set(value) {
            field = value
            invalidateSelf()
        }

    var imageScale: Float = 1.0f
        set(value) {
            if (field != value) nativeNinePatch = null
            field = value
            invalidateSelf()
        }

    var imageCenterSlice: RectF? = null
        set(value) {
            if (field != value) nativeNinePatch = null
            field = value?.let(::RectF)
            invalidateSelf()
        }

    private var nativeNinePatch: NinePatch? = null

    var imageAlignment: Pair<Double, Double> = 0.0 to 0.0
        set(value) {
            field = value
            invalidateSelf()
        }

    var backgroundBlendMode: Int? = null
        set(value) {
            field = value
            invalidateSelf()
        }

    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
    }
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val imagePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    private val path = Path()
    private var pathDirty = true
    private var lastBounds = Rect()

    fun updateDensity(newDensity: Float) {
        if (density != newDensity) {
            density = newDensity
            pathDirty = true
            invalidateSelf()
        }
    }

    val currentPath: Path
        get() {
            ensurePath()
            return path
        }

    override fun onBoundsChange(bounds: Rect) {
        super.onBoundsChange(bounds)
        if (bounds != lastBounds) {
            lastBounds.set(bounds)
            pathDirty = true
        }
    }

    private fun addDecorationPath(
        target: Path,
        rect: RectF,
        radiusInset: Float = 0f
    ) {
        if (shape == 1) {
            val shortestSide = Math.min(rect.width(), rect.height())
            val circleRect = RectF(
                rect.centerX() - shortestSide / 2f,
                rect.centerY() - shortestSide / 2f,
                rect.centerX() + shortestSide / 2f,
                rect.centerY() + shortestSide / 2f
            )
            target.addOval(circleRect, Path.Direction.CW)
        } else if (shape == 2 || isClipOval) {
            target.addOval(rect, Path.Direction.CW)
        } else if (borderRadiusCorners != null && borderRadiusCorners!!.size == 8) {
            val sourceRadii = borderRadiusCorners!!
            val radii = if (radiusInset > 0f) {
                FloatArray(sourceRadii.size) { index ->
                    Math.max(0f, sourceRadii[index] - radiusInset)
                }
            } else {
                sourceRadii
            }
            target.addRoundRect(rect, radii, Path.Direction.CW)
        } else if (borderRadius > 0f) {
            val radius = Math.max(0f, borderRadius - radiusInset)
            target.addRoundRect(rect, radius, radius, Path.Direction.CW)
        } else {
            target.addRect(rect, Path.Direction.CW)
        }
    }

    private fun decorationBounds(): RectF {
        val rect = RectF(bounds)
        visibleHeight?.let { height ->
            rect.inset(0f, ((rect.height() - height) / 2).coerceAtLeast(0f))
        }
        return rect
    }

    private fun ensurePath() {
        if (!pathDirty) return
        path.reset()
        val rect = decorationBounds()
        if (rect.isEmpty) return

        addDecorationPath(path, rect)
        pathDirty = false
    }

    override fun draw(canvas: Canvas) {
        val rect = decorationBounds()
        if (rect.isEmpty) return
        ensurePath()

        // 1. Draw multiple shadows
        if (shadows.isNotEmpty()) {
            for (shadow in shadows) {
                val dx = NativelyDensity.toDevicePixels(shadow.dx, density).toFloat()
                val dy = NativelyDensity.toDevicePixels(shadow.dy, density).toFloat()
                val blur = NativelyDensity.toDevicePixels(shadow.blur, density).toFloat()
                val spread = NativelyDensity.toDevicePixels(shadow.spread, density).toFloat()
                val shadowColor = shadow.color.toInt()

                val sRect = RectF(rect)
                if (spread != 0f) {
                    sRect.inset(-spread, -spread)
                }
                sRect.offset(dx, dy)

                val sPath = Path()
                if (shape == 1) {
                    val shortestSide = Math.min(sRect.width(), sRect.height())
                    val circleRect = RectF(
                        sRect.centerX() - shortestSide / 2f,
                        sRect.centerY() - shortestSide / 2f,
                        sRect.centerX() + shortestSide / 2f,
                        sRect.centerY() + shortestSide / 2f
                    )
                    sPath.addOval(circleRect, Path.Direction.CW)
                } else if (shape == 2 || isClipOval) {
                    sPath.addOval(sRect, Path.Direction.CW)
                } else if (borderRadiusCorners != null && borderRadiusCorners!!.size == 8) {
                    sPath.addRoundRect(sRect, borderRadiusCorners!!, Path.Direction.CW)
                } else if (borderRadius > 0f) {
                    sPath.addRoundRect(sRect, borderRadius, borderRadius, Path.Direction.CW)
                } else {
                    sPath.addRect(sRect, Path.Direction.CW)
                }

                shadowPaint.style = Paint.Style.FILL
                applyPaintColor(shadowPaint, shadow.colorValue, shadowColor)
                if (blur > 0f) {
                    val blurStyle = when (shadow.style) {
                        1 -> android.graphics.BlurMaskFilter.Blur.SOLID
                        2 -> android.graphics.BlurMaskFilter.Blur.OUTER
                        3 -> android.graphics.BlurMaskFilter.Blur.INNER
                        else -> android.graphics.BlurMaskFilter.Blur.NORMAL
                    }
                    shadowPaint.maskFilter = android.graphics.BlurMaskFilter(blur, blurStyle)
                } else {
                    shadowPaint.maskFilter = null
                }
                canvas.drawPath(sPath, shadowPaint)
            }
            shadowPaint.maskFilter = null
        }

        // 2. Background Fill or Gradient
        val blendXfermode = backgroundBlendMode?.let { mapBlendMode(it) }
        fillPaint.xfermode = blendXfermode

        if (gradientType != null && (gradientColors?.isNotEmpty() == true || gradientColorValues?.isNotEmpty() == true)) {
            fillPaint.shader = createShader(rect)
            canvas.drawPath(path, fillPaint)
        } else if (backgroundColor != null || backgroundColorValue != null) {
            fillPaint.shader = null
            val requested = backgroundColorValue
            if (requested != null && android.os.Build.VERSION.SDK_INT >= 29) {
                fillPaint.setColor(requested.toColorLong(colorContext))
            } else {
                fillPaint.color = requested?.toArgb(colorContext) ?: backgroundColor!!
            }

            canvas.drawPath(path, fillPaint)
        }

        // 3. Decoration Image
        val bmp = bitmap
        if (bmp != null && !bmp.isRecycled) {
            val saveCount = canvas.save()
            canvas.clipPath(path)

            imagePaint.alpha = (imageOpacity.coerceIn(0f, 1f) * 255).toInt()
            if (imageCenterSlice != null) {
                drawStretchedImage(canvas, rect, bmp)
            } else {
                val destRect = calculateImageDestRect(rect, bmp)
                val dw = destRect.width()
                val dh = destRect.height()

                when (imageRepeat) {
                    0 -> { // repeat (both X and Y)
                        if (dw > 0f && dh > 0f) {
                            var x = destRect.left
                            while (x > rect.left) x -= dw
                            while (x < rect.right) {
                                var y = destRect.top
                                while (y > rect.top) y -= dh
                                while (y < rect.bottom) {
                                    val tileRect = RectF(x, y, x + dw, y + dh)
                                    canvas.drawBitmap(bmp, null, tileRect, imagePaint)
                                    y += dh
                                }
                                x += dw
                            }
                        }
                    }
                    1 -> { // repeatX
                        if (dw > 0f && dh > 0f) {
                            var x = destRect.left
                            while (x > rect.left) x -= dw
                            while (x < rect.right) {
                                val tileRect = RectF(x, destRect.top, x + dw, destRect.bottom)
                                canvas.drawBitmap(bmp, null, tileRect, imagePaint)
                                x += dw
                            }
                        }
                    }
                    2 -> { // repeatY
                        if (dw > 0f && dh > 0f) {
                            var y = destRect.top
                            while (y > rect.top) y -= dh
                            while (y < rect.bottom) {
                                val tileRect = RectF(destRect.left, y, destRect.right, y + dh)
                                canvas.drawBitmap(bmp, null, tileRect, imagePaint)
                                y += dh
                            }
                        }
                    }
                    else -> { // noRepeat (3)
                        canvas.drawBitmap(bmp, null, destRect, imagePaint)
                    }
                }

            }
            canvas.restoreToCount(saveCount)
        }

        // 4. Borders (Uniform or Per-side)
        val perSide = perSideBorders
        if (perSide != null && perSide.size == 4) {
            val top = perSide[0]
            val right = perSide[1]
            val bottom = perSide[2]
            val left = perSide[3]

            strokePaint.style = Paint.Style.STROKE

            // Top
            if (top.width > 0 && top.style == 1) {
                val w = NativelyDensity.toDevicePixels(top.width, density).toFloat()
                strokePaint.strokeWidth = w
                applyPaintColor(strokePaint, top.colorValue, top.color.toInt())
                canvas.drawLine(rect.left, rect.top + w / 2f, rect.right, rect.top + w / 2f, strokePaint)
            }
            // Right
            if (right.width > 0 && right.style == 1) {
                val w = NativelyDensity.toDevicePixels(right.width, density).toFloat()
                strokePaint.strokeWidth = w
                applyPaintColor(strokePaint, right.colorValue, right.color.toInt())
                canvas.drawLine(rect.right - w / 2f, rect.top, rect.right - w / 2f, rect.bottom, strokePaint)
            }
            // Bottom
            if (bottom.width > 0 && bottom.style == 1) {
                val w = NativelyDensity.toDevicePixels(bottom.width, density).toFloat()
                strokePaint.strokeWidth = w
                applyPaintColor(strokePaint, bottom.colorValue, bottom.color.toInt())
                canvas.drawLine(rect.left, rect.bottom - w / 2f, rect.right, rect.bottom - w / 2f, strokePaint)
            }
            // Left
            if (left.width > 0 && left.style == 1) {
                val w = NativelyDensity.toDevicePixels(left.width, density).toFloat()
                strokePaint.strokeWidth = w
                applyPaintColor(strokePaint, left.colorValue, left.color.toInt())
                canvas.drawLine(rect.left + w / 2f, rect.top, rect.left + w / 2f, rect.bottom, strokePaint)
            }
        } else if (borderWidth > 0f && borderStyle == 1 && (borderColor != null || borderColorValue != null)) {
            // Match Flutter's default inside-aligned uniform BorderSide more
            // closely by painting the border as a filled ring rather than a
            // stroked path. A Canvas STROKE is rasterised around a centreline
            // and remains visibly rough after a View-level rotation. Flutter's
            // rounded uniform border path is effectively an outer shape with an
            // inner shape removed (drawDRRect), which produces cleaner edges.
            val borderPath = Path().apply {
                fillType = Path.FillType.EVEN_ODD
            }

            // Outer edge: exactly the decoration geometry.
            addDecorationPath(
                target = borderPath,
                rect = rect
            )

            // Inner edge: deflate by the full inside-aligned border width and
            // reduce each radius by that same amount.
            val innerRect = RectF(rect)
            innerRect.inset(borderWidth, borderWidth)
            if (!innerRect.isEmpty) {
                addDecorationPath(
                    target = borderPath,
                    rect = innerRect,
                    radiusInset = borderWidth
                )
            }

            strokePaint.style = Paint.Style.FILL
            applyPaintColor(strokePaint, borderColorValue, borderColor ?: 0)
            canvas.drawPath(borderPath, strokePaint)
        }
    }

    private fun applyPaintColor(paint: Paint, requested: NativelyColor?, fallback: Int) {
        if (requested != null && android.os.Build.VERSION.SDK_INT >= 29) paint.setColor(requested.toColorLong(colorContext))
        else paint.color = requested?.toArgb(colorContext) ?: fallback
    }

    private fun createShader(rect: RectF): Shader? {
        val gType = gradientType ?: return null
        val resolvedValues = gradientColorValues?.map { it.resolved(requireNotNull(colorContext)) }
        val colors = resolvedValues?.map { it.toArgb() }?.toIntArray() ?: gradientColors ?: return null
        val wide = if (android.os.Build.VERSION.SDK_INT >= 29) resolvedValues?.let { values ->
            val space = if (values.any { it.space == 1 }) 1 else if (values.any { it.space == 2 }) 2 else 0
            val converted = values.map { it.converted(space) }
            val accepted = if (converted.all { it.fitsNativeSpace() }) converted else values.map {
                NativelyColor.fromArgb(it.toArgb().toLong() and 0xffffffffL)
            }
            accepted.map { it.toColorLong() }.toLongArray()
        } else null

        val stops = gradientStops
        val parts = gType.split(",")
        val kind = parts.firstOrNull() ?: return null

        val tileMode = when (parts.getOrNull(parts.size - if (parts.size % 2 == 1 && parts.last().toDoubleOrNull() != null) 2 else 1)?.toIntOrNull()) {
            1 -> Shader.TileMode.REPEAT
            2 -> Shader.TileMode.MIRROR
            else -> Shader.TileMode.CLAMP
        }

        return when (kind) {
            "linear" -> {
                if (parts.size < 6) return null
                val bx = parts[1].toFloatOrNull() ?: -1f
                val by = parts[2].toFloatOrNull() ?: 0f
                val ex = parts[3].toFloatOrNull() ?: 1f
                val ey = parts[4].toFloatOrNull() ?: 0f

                val x0 = rect.left + (bx + 1f) / 2f * rect.width()
                val y0 = rect.top + (by + 1f) / 2f * rect.height()
                val x1 = rect.left + (ex + 1f) / 2f * rect.width()
                val y1 = rect.top + (ey + 1f) / 2f * rect.height()

                val shader = if (android.os.Build.VERSION.SDK_INT >= 29 && wide != null)
                    LinearGradient(x0, y0, x1, y1, wide, stops, tileMode)
                else LinearGradient(x0, y0, x1, y1, colors, stops, tileMode)
                if (parts.size >= 7) {
                    val rot = parts[6].toFloatOrNull()
                    if (rot != null && rot != 0f) {
                        val m = Matrix()
                        m.postRotate(Math.toDegrees(rot.toDouble()).toFloat(), rect.centerX(), rect.centerY())
                        shader.setLocalMatrix(m)
                    }
                }
                shader
            }

            "radial" -> {
                if (parts.size < 4) return null
                val cx = parts[1].toFloatOrNull() ?: 0f
                val cy = parts[2].toFloatOrNull() ?: 0f
                val rFrac = parts[3].toFloatOrNull() ?: 0.5f

                val centerX = rect.left + (cx + 1f) / 2f * rect.width()
                val centerY = rect.top + (cy + 1f) / 2f * rect.height()
                val radius = rFrac * Math.min(rect.width(), rect.height())

                val shader = if (android.os.Build.VERSION.SDK_INT >= 29 && wide != null)
                    RadialGradient(centerX, centerY, Math.max(1f, radius), wide, stops, tileMode)
                else RadialGradient(centerX, centerY, Math.max(1f, radius), colors, stops, tileMode)
                if (parts.size >= 9) {
                    val rot = parts[8].toFloatOrNull()
                    if (rot != null && rot != 0f) {
                        val m = Matrix()
                        m.postRotate(Math.toDegrees(rot.toDouble()).toFloat(), centerX, centerY)
                        shader.setLocalMatrix(m)
                    }
                }
                shader
            }

            "sweep" -> {
                if (parts.size < 3) return null
                val cx = parts[1].toFloatOrNull() ?: 0f
                val cy = parts[2].toFloatOrNull() ?: 0f
                val startAngle = if (parts.size >= 5) parts[3].toFloatOrNull() ?: 0f else 0f

                val centerX = rect.left + (cx + 1f) / 2f * rect.width()
                val centerY = rect.top + (cy + 1f) / 2f * rect.height()

                val shader = if (android.os.Build.VERSION.SDK_INT >= 29 && wide != null)
                    SweepGradient(centerX, centerY, wide, stops)
                else SweepGradient(centerX, centerY, colors, stops)
                val m = Matrix()
                var rotDeg = Math.toDegrees(startAngle.toDouble()).toFloat()
                if (parts.size >= 7) {
                    val rot = parts[6].toFloatOrNull()
                    if (rot != null) {
                        rotDeg += Math.toDegrees(rot.toDouble()).toFloat()
                    }
                }
                if (rotDeg != 0f) {
                    m.postRotate(rotDeg, centerX, centerY)
                    shader.setLocalMatrix(m)
                }
                shader
            }

            else -> null
        }
    }

    private fun drawStretchedImage(canvas: Canvas, destination: RectF, source: Bitmap) {
        val slice = imageCenterSlice ?: return
        val patch = nativeNinePatch ?: run {
            val divisions = requireNotNull(decorationSlicePixels(
                slice, imageScale.toDouble(), source.width, source.height)) {
                "centerSlice must retain positive interior source-pixel regions"
            }
            // Android's native nine-patch chunk: two x/y divisions, nine regions,
            // no padding. Structural layout and content insets stay with Dart.
            val chunk = ByteBuffer.allocate(84).order(ByteOrder.nativeOrder()).apply {
                put(1.toByte()); put(2.toByte()); put(2.toByte()); put(9.toByte())
                putInt(0); putInt(0)
                repeat(4) { putInt(0) }
                putInt(0)
                divisions.forEach { putInt(it) }
                repeat(9) { putInt(1) } // NO_COLOR: sample source pixels.
            }.array()
            NinePatch(source, chunk, null).also { nativeNinePatch = it }
        }

        val factor = density / imageScale
        val saveCount = canvas.save()
        val oldDensity = canvas.density
        try {
            canvas.translate(destination.left, destination.top)
            canvas.scale(factor, factor)
            // Provider scale, rather than the decoder's bitmap density, owns
            // logical source size. Never mutate a shared source bitmap.
            canvas.density = Bitmap.DENSITY_NONE
            patch.paint = imagePaint
            patch.draw(canvas, RectF(0f, 0f, destination.width() / factor,
                destination.height() / factor))
        } finally {
            canvas.density = oldDensity
            canvas.restoreToCount(saveCount)
        }
    }

    private fun calculateImageDestRect(bounds: RectF, bitmap: Bitmap): RectF =
        imageDestinationRect(
            bounds,
            bitmap.width / imageScale * density,
            bitmap.height / imageScale * density,
            imageFit,
            imageAlignment
        )

    private fun mapBlendMode(mode: Int): PorterDuffXfermode? {
        val pd = when (mode) {
            0 -> PorterDuff.Mode.CLEAR
            1 -> PorterDuff.Mode.SRC
            2 -> PorterDuff.Mode.DST
            3 -> PorterDuff.Mode.SRC_OVER
            4 -> PorterDuff.Mode.DST_OVER
            5 -> PorterDuff.Mode.SRC_IN
            6 -> PorterDuff.Mode.DST_IN
            7 -> PorterDuff.Mode.SRC_OUT
            8 -> PorterDuff.Mode.DST_OUT
            9 -> PorterDuff.Mode.SRC_ATOP
            10 -> PorterDuff.Mode.DST_ATOP
            11 -> PorterDuff.Mode.XOR
            12 -> PorterDuff.Mode.ADD
            14 -> PorterDuff.Mode.SCREEN
            15 -> PorterDuff.Mode.OVERLAY
            16 -> PorterDuff.Mode.DARKEN
            17 -> PorterDuff.Mode.LIGHTEN
            24 -> PorterDuff.Mode.MULTIPLY
            else -> null
        }
        return pd?.let { PorterDuffXfermode(it) }
    }

    override fun setAlpha(alpha: Int) {
        fillPaint.alpha = alpha
        strokePaint.alpha = alpha
        shadowPaint.alpha = alpha
        invalidateSelf()
    }

    override fun setColorFilter(colorFilter: ColorFilter?) {
        fillPaint.colorFilter = colorFilter
        strokePaint.colorFilter = colorFilter
        invalidateSelf()
    }

    @Deprecated("Deprecated in Java")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}

// Shared by decoration and the native ImageView presentation.
internal fun imageDestinationRect(bounds: RectF, bw: Float, bh: Float, fit: Int, alignment: Pair<Double, Double>): RectF {
    if (bw <= 0f || bh <= 0f) return bounds
        val scaleX = bounds.width() / bw
        val scaleY = bounds.height() / bh

        val targetW: Float
        val targetH: Float

        when (fit) {
            0 -> { // fill
                targetW = bounds.width()
                targetH = bounds.height()
            }
            1 -> { // contain
                val s = Math.min(scaleX, scaleY)
                targetW = bw * s
                targetH = bh * s
            }
            2 -> { // cover
                val s = Math.max(scaleX, scaleY)
                targetW = bw * s
                targetH = bh * s
            }
            3 -> { // fitWidth
                targetW = bounds.width()
                targetH = bh * scaleX
            }
            4 -> { // fitHeight
                targetW = bw * scaleY
                targetH = bounds.height()
            }
            5 -> { // none
                targetW = bw
                targetH = bh
            }
            6 -> { // scaleDown
                val s = Math.min(1f, Math.min(scaleX, scaleY))
                targetW = bw * s
                targetH = bh * s
            }
            else -> {
                targetW = bounds.width()
                targetH = bounds.height()
            }
        }

        val alignX = alignment.first.toFloat()
        val alignY = alignment.second.toFloat()

        val left = bounds.left + (bounds.width() - targetW) / 2f + alignX * (bounds.width() - targetW) / 2f
        val top = bounds.top + (bounds.height() - targetH) / 2f + alignY * (bounds.height() - targetH) / 2f

        return RectF(left, top, left + targetW, top + targetH)
}

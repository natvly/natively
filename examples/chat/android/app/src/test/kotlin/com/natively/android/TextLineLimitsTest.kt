package com.natively.android

import android.content.Context
import android.util.TypedValue
import android.view.View
import android.widget.TextView
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class TextLineLimitsTest {
    private val context: Context = RuntimeEnvironment.getApplication()

    @Test
    fun independentStaticLayoutEllipsisParagraphComparison() {
        var comparisons = 0
        for (content in listOf("Garden plans with friends\nSecond explicit line", "שלום مرحبا 👩🏽‍🌾 garden")) {
            for (rich in listOf(false, true)) {
                for (cap in listOf(1, 2, Int.MAX_VALUE)) {
                    for (rtl in listOf(false, true)) {
                        val source = android.text.SpannableString(content)
                        if (rich) {
                            source.setSpan(android.text.style.AbsoluteSizeSpan(24), 0, 2, 0)
                        }
                        val paint = android.text.TextPaint().apply { textSize = 16f }
                        val layout = android.text.StaticLayout.Builder.obtain(source, 0, source.length, paint, 100)
                            .setIncludePad(false)
                            .setBreakStrategy(android.text.Layout.BREAK_STRATEGY_SIMPLE)
                            .setHyphenationFrequency(android.text.Layout.HYPHENATION_FREQUENCY_NONE)
                            .setTextDirection(if (rtl) android.text.TextDirectionHeuristics.RTL else android.text.TextDirectionHeuristics.LTR)
                            .setMaxLines(cap)
                            .setEllipsize(android.text.TextUtils.TruncateAt.END)
                            .setEllipsizedWidth(100)
                            .build()

                        assertTrue(layout.lineCount <= cap)
                        assertEquals(content, source.toString())
                        println("STATIC_LAYOUT rich=$rich cap=$cap rtl=$rtl lines=${layout.lineCount} " +
                            "ellipsis=${(0 until layout.lineCount).map { layout.getEllipsisCount(it) }}")
                        comparisons++
                    }
                }
            }
        }
        assertEquals(24, comparisons)
    }

    @Test
    @org.robolectric.annotation.GraphicsMode(org.robolectric.annotation.GraphicsMode.Mode.NATIVE)
    fun independentNativePaintAllocationAndFade() {
        val content = "Garden plans with friends\nSecond explicit line"
        val allocation = android.widget.FrameLayout(context).apply {
            clipChildren = false
            clipToPadding = false
            contentDescription = content
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        }
        val child = TextView(context).apply {
            text = content
            setPadding(0, 0, 0, 0)
            includeFontPadding = false
            setTextSize(TypedValue.COMPLEX_UNIT_PX, 16f)
            setTextColor(android.graphics.Color.BLACK)
            isClickable = false
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        allocation.addView(child, android.widget.FrameLayout.LayoutParams(280, 60))
        val activity = org.robolectric.Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        activity.setContentView(allocation)
        allocation.layout(0, 0, 100, 18)
        child.measure(View.MeasureSpec.makeMeasureSpec(280, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(60, View.MeasureSpec.EXACTLY))
        child.layout(0, 0, 280, 60)

        val visible = android.graphics.Bitmap.createBitmap(320, 100, android.graphics.Bitmap.Config.ARGB_8888)
        allocation.draw(android.graphics.Canvas(visible))
        assertEquals(100, allocation.width)
        assertEquals(18, allocation.height)
        assertEquals(content, allocation.createAccessibilityNodeInfo().contentDescription)
        assertTrue((101 until 280).any { x -> (0 until 60).any { y -> android.graphics.Color.alpha(visible.getPixel(x, y)) > 0 } })

        val faded = android.graphics.Bitmap.createBitmap(320, 100, android.graphics.Bitmap.Config.ARGB_8888)
        val canvas = android.graphics.Canvas(faded)
        val layer = canvas.saveLayer(0f, 0f, 100f, 60f, null)
        child.draw(canvas)
        val tokenWidth = child.paint.measureText("…")
        val mask = android.graphics.Paint().apply {
            shader = android.graphics.LinearGradient(100f - tokenWidth, 0f, 100f, 0f,
                android.graphics.Color.BLACK, android.graphics.Color.TRANSPARENT, android.graphics.Shader.TileMode.CLAMP)
            xfermode = android.graphics.PorterDuffXfermode(android.graphics.PorterDuff.Mode.DST_IN)
        }
        canvas.drawRect(0f, 0f, 100f, 60f, mask)
        canvas.restoreToCount(layer)
        assertFalse(visible.sameAs(faded))
        assertTrue((101 until 280).all { x -> (0 until 60).all { y -> android.graphics.Color.alpha(faded.getPixel(x, y)) == 0 } })
        println("NATIVE_PAINT allocation=${allocation.width}x${allocation.height} child=${child.width}x${child.height} fadeExtent=$tokenWidth")
    }

    @Test
    fun paragraphOptionsMatchIndependentNativeDisplay() {
        var comparisons = 0
        for (content in listOf("Small BIG", "Garden שלום 👩🏽‍🌾\nOnline", "Garden\n")) {
            for (wrap in listOf(false, true)) {
                for (cap in listOf(-1, 1, 2)) {
                    for (rtl in listOf(false, true)) {
                        val runs = if (content == "Small BIG")
                            listOf(Triple(0, 6, 12.0), Triple(6, content.length, 36.0)) else emptyList()
                        val canonical = request(content, 12.0, cap, 60.0, runs)
                        canonical.position(16)
                        val body = ByteArray(canonical.remaining() + if (runs.isEmpty()) 2 else 0)
                        canonical.get(body, 0, canonical.remaining())
                        val length = 28 + body.size
                        val input = ByteBuffer.allocate(16 + length).order(ByteOrder.LITTLE_ENDIAN).apply {
                            putInt(0x4d54414e).putInt(25).putInt(1).putInt(length)
                            putInt(length).putShort(6).putShort(0).putInt(body.size).put(body)
                            putInt(-1).putInt(if (rtl) 0 else 1).putInt(if (wrap) 1 else 0).putInt(0)
                            flip()
                        }
                        val response = ByteBuffer.allocate(56).order(ByteOrder.LITTLE_ENDIAN)
                        assertEquals(56L, NativelyMeasurementHost.measureBatch(input, response, context, 2f))
                        response.flip()
                        response.position(28)
                        val width = response.double
                        val height = response.double
                        val baseline = response.double

                        val attributed = android.text.SpannableString(content).apply {
                            for ((start, end, size) in runs) {
                                setSpan(android.text.style.AbsoluteSizeSpan((size * 2).toInt()), start, end, 0)
                            }
                        }
                        val display = TextView(context).apply {
                            text = attributed
                            setTextIsSelectable(false)
                            setPadding(0, 0, 0, 0)
                            includeFontPadding = false
                            setTextSize(TypedValue.COMPLEX_UNIT_PX, 24f)
                            textDirection = if (rtl) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
                            layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                            maxLines = if (cap > 0) cap else Int.MAX_VALUE
                            setHorizontallyScrolling(!wrap)
                            breakStrategy = android.text.Layout.BREAK_STRATEGY_SIMPLE
                            hyphenationFrequency = android.text.Layout.HYPHENATION_FREQUENCY_NONE
                        }
                        display.measure(View.MeasureSpec.makeMeasureSpec(120, View.MeasureSpec.EXACTLY),
                            View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                        display.layout(0, 0, display.measuredWidth, display.measuredHeight)
                        assertEquals(display.measuredHeight / 2.0, height, 0.01)
                        assertEquals(display.layout.getLineBaseline(0) / 2.0, baseline, 0.01)
                        assertTrue(width in 0.0..60.0)
                        assertEquals(content, display.createAccessibilityNodeInfo().text.toString())
                        comparisons++
                    }
                }
            }
        }
        assertEquals(36, comparisons)
    }

    @Test
    fun retainedLineLimitsClearWithoutLosingTextOrAccessibility() {
        val host = NativelyAndroidHost(contextProvider = { context }, mainThreadChecker = { true })
        host.rootView = NativelyViewGroup(context)
        val content = "Robin Oak\nOnline — שלום مرحبا"
        assertEquals(NativelyWireError.OK, host.applyMutations(batch(listOf(
            NativelyCommand.CreateNode(1, "UILabel"),
            NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue(content)),
            NativelyCommand.SetProperty(1, "maxLines", NativelyValue.IntValue(1)),
        ))))
        val label = host.registry[1L] as TextView
        assertEquals(1, label.maxLines)
        assertEquals(content, label.createAccessibilityNodeInfo().text.toString())

        for (limit in listOf(NativelyValue.IntValue(2), NativelyValue.NullValue)) {
            assertEquals(NativelyWireError.OK, host.applyMutations(batch(listOf(
                NativelyCommand.SetProperty(1, "maxLines", limit),
            ))))
            assertSame(label, host.registry[1L])
            assertEquals(if (limit is NativelyValue.IntValue) 2 else Int.MAX_VALUE, label.maxLines)
            assertEquals(content, label.text.toString())
            assertEquals(content, label.createAccessibilityNodeInfo().text.toString())
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, host.applyMutations(batch(listOf(
            NativelyCommand.SetProperty(1, "maxLines", NativelyValue.IntValue(0)),
        ))))
        assertEquals(Int.MAX_VALUE, label.maxLines)
    }

    @Test
    fun independentTextViewOverflowProbe() {
        val sample = "Garden plans with friends\nSecond explicit line"
        for (wrap in listOf(false, true)) {
            for (ellipsis in listOf(false, true)) {
                for (limit in listOf(1, 2, Int.MAX_VALUE)) {
                    val label = TextView(context).apply {
                        text = sample
                        includeFontPadding = false
                        setPadding(0, 0, 0, 0)
                        setTextSize(TypedValue.COMPLEX_UNIT_PX, 16f)
                        setHorizontallyScrolling(!wrap)
                        maxLines = limit
                        ellipsize = if (ellipsis) android.text.TextUtils.TruncateAt.END else null
                        breakStrategy = android.text.Layout.BREAK_STRATEGY_SIMPLE
                    }
                    label.measure(
                        View.MeasureSpec.makeMeasureSpec(100, View.MeasureSpec.AT_MOST),
                        View.MeasureSpec.makeMeasureSpec(2000, View.MeasureSpec.AT_MOST),
                    )
                    label.layout(0, 0, label.measuredWidth, label.measuredHeight)

                    println(
                        "ANDROID_OVERFLOW wrap=$wrap ellipsis=$ellipsis limit=$limit " +
                            "size=${label.measuredWidth}x${label.measuredHeight} " +
                            "lines=${label.layout.lineCount} " +
                            "ellipses=${(0 until label.layout.lineCount).map { label.layout.getEllipsisCount(it) }}"
                    )
                    assertEquals(sample, label.text.toString())
                    assertEquals(sample, label.createAccessibilityNodeInfo().text.toString())
                    assertTrue(label.measuredWidth <= 100)
                }
            }
        }
    }

    @Test
    fun richLineLimitsAgreeWithIndependentNativeAttributedFitting() {
        val content = "Small BIG\nשלום garden"
        val runs = listOf(Triple(0, 6, 12.0), Triple(6, content.length, 36.0))

        for (limit in listOf(1, 2, -1)) {
            val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(
                44L,
                NativelyMeasurementHost.measureBatch(
                    request(content, 12.0, limit, width = 60.0, runs = runs),
                    response,
                    context,
                    2f,
                ),
            )
            response.flip()
            response.position(24)
            val measuredHeight = response.double

            val attributed = android.text.SpannableString(content).apply {
                setSpan(android.text.style.AbsoluteSizeSpan(24), 0, 6, 0)
                setSpan(android.text.style.AbsoluteSizeSpan(72), 6, length, 0)
            }
            val reference = TextView(context).apply {
                text = attributed
                includeFontPadding = false
                setPadding(0, 0, 0, 0)
                setTextSize(TypedValue.COMPLEX_UNIT_PX, 24f)
                maxLines = if (limit > 0) limit else Int.MAX_VALUE
                breakStrategy = android.text.Layout.BREAK_STRATEGY_SIMPLE
            }
            reference.measure(
                View.MeasureSpec.makeMeasureSpec(120, View.MeasureSpec.AT_MOST),
                View.MeasureSpec.makeMeasureSpec(4000, View.MeasureSpec.AT_MOST),
            )

            assertEquals("rich maxLines=$limit", reference.measuredHeight / 2.0, measuredHeight, 1.0)
            assertEquals(content, reference.createAccessibilityNodeInfo().text.toString())
        }
    }

    @Test
    fun limitedMeasurementAgreesWithIndependentNativeTextView() {
        for (text in listOf("Robin Oak\nOnline", "A long contact name that wraps across the narrow title", "שלום مرحبا 123 garden")) {
            for (size in listOf(16.0, 25.6)) {
                for (limit in listOf(1, 2, -1)) {
                    val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(44L, NativelyMeasurementHost.measureBatch(request(text, size, limit), response, context, 2f))
                    response.flip()
                    response.position(16)
                    val measuredWidth = response.double
                    val measuredHeight = response.double
                    val reference = TextView(context).apply {
                        this.text = text
                        includeFontPadding = false
                        setPadding(0, 0, 0, 0)
                        setTextSize(TypedValue.COMPLEX_UNIT_PX, (size * 2).toFloat())
                        maxLines = if (limit > 0) limit else Int.MAX_VALUE
                        breakStrategy = android.text.Layout.BREAK_STRATEGY_SIMPLE
                    }
                    reference.measure(
                        View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.AT_MOST),
                        View.MeasureSpec.makeMeasureSpec(2000, View.MeasureSpec.AT_MOST),
                    )

                    assertEquals("text=$text size=$size maxLines=$limit", reference.measuredHeight / 2.0, measuredHeight, 1.0)
                    assertTrue(measuredWidth <= 100)
                }
            }
        }
    }

    private fun request(
        text: String,
        size: Double,
        limit: Int,
        width: Double = 100.0,
        runs: List<Triple<Int, Int, Double>> = emptyList(),
    ): ByteBuffer {
        val bytes = text.toByteArray(Charsets.UTF_8)
        val rich = runs.isNotEmpty()
        val length = 2 + bytes.size + 8 + 2 + 1 + 2 + 8 + 8 + 4 + 8 +
            if (rich) 2 + runs.size * 21 else 0
        return ByteBuffer.allocate(16 + length).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(0x4d54414e)
            putInt(if (rich) 2 else 1)
            putInt(1)
            putInt(length)
            putShort(bytes.size.toShort())
            put(bytes)
            putDouble(size)
            putShort(400)
            put(0)
            putShort(0)
            putDouble(width)
            putDouble(-1.0)
            putInt(limit)
            putDouble(1.0)
            if (rich) {
                putShort(runs.size.toShort())
                for ((start, end, fontSize) in runs) {
                    putInt(start)
                    putInt(end)
                    putDouble(fontSize)
                    putShort(400)
                    put(0)
                    putShort(0)
                }
            }
            flip()
        }
    }

    // Literal existing ABI fixtures, restricted to these test declarations.
    private fun batch(commands: List<NativelyCommand>): ByteBuffer {
        val payload = ByteBuffer.allocate(4096).order(ByteOrder.LITTLE_ENDIAN)
        fun string(value: String) {
            val bytes = value.toByteArray(Charsets.UTF_8)
            payload.putShort(bytes.size.toShort())
            payload.put(bytes)
        }
        for (command in commands) {
            when (command) {
                is NativelyCommand.CreateNode -> {
                    payload.put(1)
                    payload.putLong(command.id)
                    string(command.type)
                }
                is NativelyCommand.SetProperty -> {
                    payload.put(7)
                    payload.putLong(command.id)
                    string(command.name)
                    when (val value = command.value) {
                        is NativelyValue.IntValue -> {
                            payload.put(2)
                            payload.putLong(value.value)
                        }
                        is NativelyValue.StringValue -> {
                            payload.put(4)
                            string(value.value)
                        }
                        is NativelyValue.NullValue -> payload.put(0)
                        else -> error("Unsupported test property")
                    }
                }
                else -> error("Unsupported test command")
            }
        }
        val length = payload.position()
        payload.flip()
        return ByteBuffer.allocate(16 + length).order(ByteOrder.LITTLE_ENDIAN).apply {
            putInt(NativelyWireDecoder.MAGIC)
            putInt(NativelyWireDecoder.ABI_VERSION)
            putInt(commands.size)
            putInt(length)
            put(payload)
            flip()
        }
    }
}

package com.natively.android

import android.app.Activity
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.text.Layout
import android.text.SpannableString
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import android.text.TextUtils
import android.text.style.AbsoluteSizeSpan
import android.util.TypedValue
import java.nio.ByteBuffer
import java.nio.ByteOrder
import android.view.View
import androidx.core.view.ViewCompat
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class NativeParagraphTest {
    private val context: Context = RuntimeEnvironment.getApplication()

    @Test
    fun explicitParagraphEllipsisMatchesPinnedLineCountFixtures() {
        val cases = listOf(
            Triple("One\nTwo", Int.MAX_VALUE, 2),
            Triple("One\nTwo", 1, 1),
            Triple("One\nTwo", 2, 2),
            Triple("One\nA second paragraph wider than allocation\nThree", Int.MAX_VALUE, 2),
            Triple("A first paragraph wider than allocation\nTwo", Int.MAX_VALUE, 1),
        )
        for ((content, cap, lines) in cases) {
            val root = paragraph(content)
            root.overflow = 2
            root.lineLimit = cap
            place(root, 90, 100)
            assertEquals("$content cap=$cap", lines, root.textView.layout.lineCount)
            assertEquals(content, root.createAccessibilityNodeInfo().text.toString())
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS,
                root.textView.importantForAccessibility)
            assertFalse(root.isClickable)
            assertFalse(root.textView.isFocusable)
        }
    }

    @Test
    fun richEllipsisMetricsAgreeWithIndependentStaticLayout() {
        var comparisons = 0
        for (rtl in listOf(false, true)) {
            for (cap in listOf(1, 2)) {
                val source = SpannableString("Garden שלום 👩🏽‍🌾\nSecond paragraph").apply {
                    setSpan(AbsoluteSizeSpan(24), 0, 6, 0)
                }
                val root = paragraph(source)
                root.overflow = 2
                root.lineLimit = cap
                root.textView.textDirection = if (rtl) View.TEXT_DIRECTION_RTL else View.TEXT_DIRECTION_LTR
                root.textView.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                place(root, 120, 100)

                val paint = TextPaint().apply { textSize = 16f }
                val expected = StaticLayout.Builder.obtain(source, 0, source.length, paint, 120)
                    .setIncludePad(false)
                    .setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE)
                    .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NONE)
                    .setTextDirection(if (rtl) TextDirectionHeuristics.RTL else TextDirectionHeuristics.LTR)
                    .setMaxLines(cap)
                    .setEllipsize(TextUtils.TruncateAt.END)
                    .setEllipsizedWidth(120)
                    .build()
                assertEquals(expected.height, root.metrics.height)
                assertEquals(expected.getLineBaseline(0), root.metrics.baseline)
                assertEquals(expected.lineCount, root.textView.layout.lineCount)
                comparisons++
            }
        }
        assertEquals(4, comparisons)
    }

    @Test
    fun modesRetainChildAndAllocationWhileChangingOnlyNativePaint() {
        val content = "Garden plans with friends\nSecond explicit line"
        val root = paragraph(content)
        val child = root.textView
        root.softWrap = false
        val images = mutableMapOf<Int, Bitmap>()
        for (mode in listOf(0, 1, 2, 3, 0)) {
            root.overflow = mode
            root.requestLayout()
            place(root, 100, 18)
            assertSame(child, root.textView)
            assertEquals(100, root.width)
            assertEquals(18, root.height)
            assertEquals(mode != 3, root.clipChildren)
            assertEquals(content, root.createAccessibilityNodeInfo().text.toString())
            if (mode != 2) assertTrue(root.textView.width > root.width)
            images[mode] = Bitmap.createBitmap(320, 100, Bitmap.Config.ARGB_8888).also {
                root.draw(Canvas(it))
            }
        }
        val visible = images.getValue(3)
        val clip = images.getValue(0)
        val fade = images.getValue(1)
        assertTrue((101 until 280).any { x -> (0 until 60).any { y -> Color.alpha(visible.getPixel(x, y)) > 0 } })
        assertTrue((101 until 280).all { x -> (0 until 60).all { y -> Color.alpha(clip.getPixel(x, y)) == 0 } })
        assertFalse(clip.sameAs(fade))

        root.softWrap = true
        root.lineLimit = 1
        root.overflow = 1
        root.contentDidChange()
        place(root, 100, 18)
        assertEquals(100, root.metrics.paintWidth)
        assertTrue(root.metrics.hiddenLines)
    }

    @Test
    @Config(sdk = [27, 34])
    fun sectionHeadingUpdatesTheExistingAccessibleParagraph() {
        val host = NativelyAndroidHost(contextProvider = { context }, mainThreadChecker = { true })
        val activity = Robolectric.buildActivity(Activity::class.java).setup().visible().get()
        val container = NativelyViewGroup(activity)
        host.rootView = container
        activity.setContentView(container)
        fun apply(vararg commands: NativelyCommand) = host.applyMutations(batch(commands.toList()))
        assertEquals(NativelyWireError.OK, apply(
            NativelyCommand.CreateNode(1, "NativeParagraph"),
            NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue("Section title")),
            NativelyCommand.SetProperty(1, "semanticsLabel", NativelyValue.StringValue("Section label")),
            NativelyCommand.CreateNode(2, "UILabel"),
        ))

        val paragraph = host.registry[1L] as NativelyParagraph
        container.addView(paragraph)
        val label = paragraph.textView
        for ((value, heading) in listOf(
            NativelyValue.BoolValue(true) to true,
            NativelyValue.BoolValue(false) to false,
            NativelyValue.BoolValue(true) to true,
            NativelyValue.NullValue to false,
        )) {
            assertEquals(NativelyWireError.OK, apply(NativelyCommand.SetProperty(1, "sectionHeading", value)))
            val semantics = AccessibilityNodeInfoCompat.wrap(paragraph.createAccessibilityNodeInfo())
            assertSame(paragraph, host.registry[1L])
            assertEquals("heading view property", heading, ViewCompat.isAccessibilityHeading(paragraph))
            assertEquals("heading accessibility node", heading, semantics.isHeading)
            assertEquals("Section label", semantics.text.toString())
            assertFalse(semantics.isClickable)
            assertSame(label, paragraph.textView)
            assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS, label.importantForAccessibility)
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(
            NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue("Rejected label")),
            NativelyCommand.SetProperty(1, "sectionHeading", NativelyValue.IntValue(1)),
        ))
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(
            NativelyCommand.SetProperty(2, "sectionHeading", NativelyValue.BoolValue(true)),
        ))
        assertEquals("Section title", label.text.toString())
    }

    @Test
    fun hostRetainsRootAndChildAcrossUpdatesAndClearing() {
        val host = NativelyAndroidHost(contextProvider = { context }, mainThreadChecker = { true })
        host.rootView = NativelyViewGroup(context)
        fun apply(vararg commands: NativelyCommand) = host.applyMutations(batch(commands.toList()))
        assertEquals(NativelyWireError.OK, apply(
            NativelyCommand.CreateNode(1, "NativeParagraph"),
            NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue("Full accessible paragraph")),
            NativelyCommand.SetProperty(1, "maxLines", NativelyValue.IntValue(1)),
        ))
        val root = host.registry[1L] as NativelyParagraph
        val child = root.textView
        for (mode in listOf(0, 1, 2, 3)) {
            assertEquals(NativelyWireError.OK, apply(
                NativelyCommand.SetProperty(1, "textOverflow", NativelyValue.IntValue(mode.toLong())),
                NativelyCommand.SetProperty(1, "semanticsLabel", NativelyValue.StringValue("Explicit accessible text")),
            ))
            assertSame(root, host.registry[1L])
            assertSame(child, root.textView)
            assertEquals(mode, root.overflow)
            assertEquals("Explicit accessible text", root.contentDescription)
        }
        assertEquals(NativelyWireError.INVALID_PROPERTY_TYPE, apply(
            NativelyCommand.SetProperty(1, "text", NativelyValue.StringValue("Must not publish")),
            NativelyCommand.SetProperty(1, "textOverflow", NativelyValue.IntValue(4)),
        ))
        assertEquals("Full accessible paragraph", child.text.toString())
        assertEquals(NativelyWireError.OK, apply(
            NativelyCommand.SetProperty(1, "maxLines", NativelyValue.NullValue),
            NativelyCommand.SetProperty(1, "textSoftWrap", NativelyValue.NullValue),
            NativelyCommand.SetProperty(1, "textOverflow", NativelyValue.NullValue),
            NativelyCommand.SetProperty(1, "semanticsLabel", NativelyValue.NullValue),
        ))
        assertEquals(Int.MAX_VALUE, root.lineLimit)
        assertTrue(root.softWrap)
        assertEquals(0, root.overflow)
        assertEquals("Full accessible paragraph", root.contentDescription.toString())

        assertEquals(NativelyWireError.OK, apply(
            NativelyCommand.SetProperty(1, "fontSize", NativelyValue.DoubleValue(0.0)),
        ))
        place(root, 100, 40)
        assertSame(child, root.textView)
        assertEquals(0f, child.textSize)
        assertEquals(0, root.metrics.width)
        assertEquals(0, root.metrics.height)
        assertEquals(0, root.metrics.baseline)

        child.text = SpannableString("Visible run").apply {
            setSpan(AbsoluteSizeSpan(24), 0, length, 0)
        }
        root.contentDidChange()
        place(root, 100, 40)
        assertTrue(root.metrics.width > 0)
        assertTrue(root.metrics.height > 0)
    }

    private fun paragraph(content: CharSequence) = NativelyParagraph(context).apply {
        textView.setTextSize(TypedValue.COMPLEX_UNIT_PX, 16f)
        textView.setTextColor(Color.BLACK)
        textView.text = content
        contentDidChange()
    }

    private fun place(root: NativelyParagraph, width: Int, height: Int) {
        root.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
        root.layout(0, 0, width, height)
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
                        is NativelyValue.BoolValue -> {
                            payload.put(1)
                            payload.put(if (value.value) 1 else 0)
                        }
                        is NativelyValue.IntValue -> {
                            payload.put(2)
                            payload.putLong(value.value)
                        }
                        is NativelyValue.DoubleValue -> {
                            payload.put(3)
                            payload.putDouble(value.value)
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

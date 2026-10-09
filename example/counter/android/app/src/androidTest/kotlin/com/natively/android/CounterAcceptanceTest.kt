package com.natively.android

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.text.Layout
import android.text.Spanned
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.graphics.Typeface
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsetsController
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

/** Runs the real Activity, Dart entrypoint, JNI bridge, and Android Views. */
class CounterAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    @Test
    fun measurementMatchesTextViewWrapping() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val density = context.resources.displayMetrics.density
            for (text in listOf("Words wrap across several lines of native text", "Wide WWW and narrow iii — café 🚀")) {
                for (width in listOf(55.0, 120.0)) {
                    val label = TextView(context).apply {
                        this.text = text
                        setPadding(0, 0, 0, 0)
                        includeFontPadding = false
                        setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 14f * density)
                        typeface = Typeface.create(Typeface.DEFAULT, 400, false)
                        breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                        hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                    }
                    label.measure(View.MeasureSpec.makeMeasureSpec(ceil(width * density).toInt(), View.MeasureSpec.EXACTLY),
                        View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                    val content = text.toByteArray(Charsets.UTF_8)
                    val request = ByteBuffer.allocate(16 + 43 + content.size).order(ByteOrder.LITTLE_ENDIAN)
                    request.putInt(0x4D54414E).putInt(1).putInt(1).putInt(43 + content.size)
                    request.putShort(content.size.toShort()).put(content)
                    request.putDouble(14.0).putShort(400.toShort()).put(0.toByte()).putShort(0.toShort())
                    request.putDouble(width).putDouble(-1.0).putInt(-1).putDouble(1.0).flip()
                    val response = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
                    assertEquals(44L, NativelyMeasurementHost.measureBatch(request, response, context, density))
                    assertEquals(0, response.getInt(40))
                    assertEquals("$text at width=$width", ceil(label.measuredHeight / density.toDouble()), response.getDouble(24), 1.0)
                    assertTrue(label.layout.lineCount > 1)
                }
            }
        }
    }

    @Test
    fun nativeTextFieldStylingRetainsRealEditText() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val density = context.resources.displayMetrics.density
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(context)
            try {
                val createCommands = listOf(
                    NativelyCommand.CreateNode(5200L, "UIView"),
                    NativelyCommand.CreateNode(5201L, "UITextField"),
                    NativelyCommand.InsertChild(5200L, 5201L, 0),
                    NativelyCommand.SetFrame(5200L, 0.0, 0.0, 320.0, 240.0),
                    NativelyCommand.SetFrame(5201L, 20.0, 30.0, 240.0, 60.0),
                    NativelyCommand.SetProperty(5201L, "text", NativelyValue.StringValue("editing")),
                    NativelyCommand.SetProperty(5201L, "selectionBase", NativelyValue.IntValue(2L)),
                    NativelyCommand.SetProperty(5201L, "selectionExtent", NativelyValue.IntValue(5L)),
                    NativelyCommand.SetProperty(5201L, "composingStart", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5201L, "composingEnd", NativelyValue.IntValue(6L)),
                    NativelyCommand.SetProperty(5201L, "placeholder", NativelyValue.StringValue("Styled hint")),
                    NativelyCommand.SetProperty(5201L, "placeholderColor", NativelyValue.ColorValue(0xFF506070L)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontSize", NativelyValue.DoubleValue(12.0)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontWeight", NativelyValue.IntValue(600L)),
                    NativelyCommand.SetProperty(5201L, "placeholderFontStyle", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingLeft", NativelyValue.DoubleValue(11.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingTop", NativelyValue.DoubleValue(7.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingRight", NativelyValue.DoubleValue(13.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingBottom", NativelyValue.DoubleValue(9.0)),
                    NativelyCommand.SetProperty(5201L, "backgroundColor", NativelyValue.ColorValue(0xFFF0F1F2L)),
                    NativelyCommand.SetProperty(5201L, "borderWidth", NativelyValue.DoubleValue(2.0)),
                    NativelyCommand.SetProperty(5201L, "borderColor", NativelyValue.ColorValue(0xFF112233L)),
                    NativelyCommand.SetProperty(5201L, "borderRadius", NativelyValue.DoubleValue(8.0)),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(createCommands)))
                assertEquals(NativelyWireError.OK, host.mountContentRoot(5200L))

                val editor = host.registry[5201L] as NativelyEditText
                assertEquals("editing", editor.text.toString())
                assertEquals(2, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(1, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(6, BaseInputConnection.getComposingSpanEnd(editor.text))
                assertEquals(NativelyDensity.toDevicePixels(11.0, density), editor.paddingLeft)
                assertEquals(NativelyDensity.toDevicePixels(7.0, density), editor.paddingTop)
                assertEquals(NativelyDensity.toDevicePixels(13.0, density), editor.paddingRight)
                assertEquals(NativelyDensity.toDevicePixels(9.0, density), editor.paddingBottom)

                val hint = editor.hint as Spanned
                assertEquals("Styled hint", hint.toString())
                val colors = hint.getSpans(0, hint.length, ForegroundColorSpan::class.java)
                assertEquals(1, colors.size)
                assertEquals(Color.rgb(0x50, 0x60, 0x70), colors.single().foregroundColor)
                val sizes = hint.getSpans(0, hint.length, AbsoluteSizeSpan::class.java)
                assertEquals(1, sizes.size)
                assertEquals((12 * density).toInt(), sizes.single().size)

                val initialDecoration = requireNotNull(host.getDecorationState(5201L))
                assertEquals(0xFFF0F1F2L, initialDecoration.backgroundColor)
                assertEquals(2.0, initialDecoration.borderWidth)
                assertEquals(0xFF112233L, initialDecoration.borderColor)
                assertEquals(8.0, initialDecoration.borderRadius, 0.001)

                val updateCommands = listOf(
                    NativelyCommand.SetProperty(5201L, "borderColor", NativelyValue.ColorValue(0xFF445566L)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingLeft", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingTop", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingRight", NativelyValue.DoubleValue(0.0)),
                    NativelyCommand.SetProperty(5201L, "contentPaddingBottom", NativelyValue.DoubleValue(0.0)),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(updateCommands)))
                assertSame(editor, host.registry[5201L])
                assertEquals("editing", editor.text.toString())
                assertEquals(2, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(1, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(6, BaseInputConnection.getComposingSpanEnd(editor.text))
                assertEquals(0, editor.paddingLeft)
                assertEquals(0, editor.paddingTop)
                assertEquals(0, editor.paddingRight)
                assertEquals(0, editor.paddingBottom)
                assertEquals(0xFF445566L, host.getDecorationState(5201L)?.borderColor)
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }

    @Test
    fun genericNativeHierarchyRetainsEditorStateDuringSiblingChanges() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(context)
            val events = mutableListOf<Pair<Long, String>>()
            host.eventDispatcher = { nodeId, eventType, _ ->
                events.add(nodeId to eventType)
            }
            try {
                val initial = listOf(
                    NativelyCommand.CreateNode(5400L, "UIView"),
                    NativelyCommand.CreateNode(5401L, "UILabel"),
                    NativelyCommand.CreateNode(5402L, "UILabel"),
                    NativelyCommand.CreateNode(5403L, "UITextField"),
                    NativelyCommand.CreateNode(5404L, "UIButton"),
                    NativelyCommand.CreateNode(5405L, "UILabel"),
                    NativelyCommand.SetFrame(5400L, 0.0, 0.0, 300.0, 48.0),
                    NativelyCommand.SetFrame(5401L, 0.0, 0.0, 48.0, 48.0),
                    NativelyCommand.SetFrame(5402L, 52.0, 0.0, 20.0, 48.0),
                    NativelyCommand.SetFrame(5403L, 72.0, 0.0, 154.0, 48.0),
                    NativelyCommand.SetFrame(5404L, 226.0, 0.0, 26.0, 48.0),
                    NativelyCommand.SetFrame(5405L, 252.0, 0.0, 48.0, 48.0),
                    NativelyCommand.SetProperty(5403L, "text", NativelyValue.StringValue("editing")),
                    NativelyCommand.SetProperty(5403L, "selectionBase", NativelyValue.IntValue(1L)),
                    NativelyCommand.SetProperty(5403L, "selectionExtent", NativelyValue.IntValue(5L)),
                    NativelyCommand.SetProperty(5403L, "composingStart", NativelyValue.IntValue(0L)),
                    NativelyCommand.SetProperty(5403L, "composingEnd", NativelyValue.IntValue(7L)),
                    NativelyCommand.RegisterEvent(5400L, "onTap"),
                    NativelyCommand.RegisterEvent(5404L, "onPressed"),
                    NativelyCommand.InsertChild(5400L, 5401L, 0),
                    NativelyCommand.InsertChild(5400L, 5402L, 1),
                    NativelyCommand.InsertChild(5400L, 5403L, 2),
                    NativelyCommand.InsertChild(5400L, 5404L, 3),
                    NativelyCommand.InsertChild(5400L, 5405L, 4),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(initial)))
                assertEquals(NativelyWireError.OK, host.mountContentRoot(5400L))

                val container = host.registry[5400L] as NativelyViewGroup
                val editor = host.registry[5403L] as NativelyEditText
                val suffixButton = host.registry[5404L] as Button
                assertEquals(5, container.childCount)
                assertSame(editor, container.getChildAt(2))
                assertSame(suffixButton, container.getChildAt(3))
                assertEquals("editing", editor.text.toString())
                assertEquals(1, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))

                assertTrue(suffixButton.performClick())
                assertTrue(events.contains(5404L to "onPressed"))

                val replacePrefix = listOf(
                    NativelyCommand.RemoveChild(5400L, 5402L),
                    NativelyCommand.DeleteNode(5402L),
                    NativelyCommand.CreateNode(5406L, "UILabel"),
                    NativelyCommand.SetFrame(5406L, 52.0, 0.0, 20.0, 48.0),
                    NativelyCommand.InsertChild(5400L, 5406L, 1),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(replacePrefix)))
                assertSame(editor, host.registry[5403L])
                assertSame(suffixButton, host.registry[5404L])
                assertNull(host.registry[5402L])
                assertSame(host.registry[5406L], container.getChildAt(1))
                assertEquals("editing", editor.text.toString())
                assertEquals(1, editor.selectionStart)
                assertEquals(5, editor.selectionEnd)
                assertEquals(0, BaseInputConnection.getComposingSpanStart(editor.text))
                assertEquals(7, BaseInputConnection.getComposingSpanEnd(editor.text))

                val removePrefix = listOf(
                    NativelyCommand.RemoveChild(5400L, 5406L),
                    NativelyCommand.DeleteNode(5406L),
                )
                assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(removePrefix)))
                assertEquals(4, container.childCount)
                assertSame(editor, container.getChildAt(1))
                assertSame(suffixButton, container.getChildAt(2))
                assertSame(editor, host.registry[5403L])
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }

    @Test
    fun nextPreviousImeActionsTransferRealEditorFocusAndSelection() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity = instrumentation.startActivitySync(intent)
        try {
            instrumentation.runOnMainSync {
                val context = instrumentation.targetContext
                val host = NativelyAndroidHost(
                    contextProvider = { context },
                    mainThreadChecker = { true },
                )
                host.rootView = NativelyViewGroup(activity)
                // Focus is intentionally deferred until attachment by the host.
                activity.addContentView(host.rootView, android.view.ViewGroup.LayoutParams(960, 720))
                val events = mutableListOf<Pair<Long, String>>()
                host.eventDispatcher = { nodeId, eventType, _ ->
                    events.add(nodeId to eventType)
                }
                try {
                    val commands = listOf(
                        NativelyCommand.CreateNode(5300L, "UIView"),
                        NativelyCommand.CreateNode(5301L, "UITextField"),
                        NativelyCommand.CreateNode(5302L, "UITextField"),
                        NativelyCommand.InsertChild(5300L, 5301L, 0),
                        NativelyCommand.InsertChild(5300L, 5302L, 1),
                        NativelyCommand.SetFrame(5300L, 0.0, 0.0, 320.0, 240.0),
                        NativelyCommand.SetFrame(5301L, 20.0, 20.0, 240.0, 48.0),
                        NativelyCommand.SetFrame(5302L, 20.0, 88.0, 240.0, 48.0),
                        NativelyCommand.SetProperty(5301L, "text", NativelyValue.StringValue("first")),
                        NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                        NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        NativelyCommand.SetProperty(5301L, "textInputAction", NativelyValue.IntValue(6L)),
                        NativelyCommand.SetProperty(5302L, "text", NativelyValue.StringValue("second")),
                        NativelyCommand.SetProperty(5302L, "selectionBase", NativelyValue.IntValue(1L)),
                        NativelyCommand.SetProperty(5302L, "selectionExtent", NativelyValue.IntValue(4L)),
                        NativelyCommand.SetProperty(5302L, "textInputAction", NativelyValue.IntValue(7L)),
                        NativelyCommand.RegisterEvent(5301L, "submit"),
                        NativelyCommand.RegisterEvent(5302L, "submit"),
                    )
                    assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
                    assertEquals(NativelyWireError.OK, host.mountContentRoot(5300L))

                    val first = host.registry[5301L] as NativelyEditText
                    val second = host.registry[5302L] as NativelyEditText
                    assertEquals(EditorInfo.IME_ACTION_NEXT, first.imeOptions)
                    assertEquals(EditorInfo.IME_ACTION_PREVIOUS, second.imeOptions)

                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        ))),
                    )
                    assertTrue(first.hasFocus())
                    assertEquals(2, first.selectionStart)
                    events.clear()
                    first.onEditorAction(EditorInfo.IME_ACTION_NEXT)
                    assertTrue(events.contains(5301L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5302L, "selectionBase", NativelyValue.IntValue(1L)),
                            NativelyCommand.SetProperty(5302L, "selectionExtent", NativelyValue.IntValue(4L)),
                        ))),
                    )
                    assertSame(first, host.registry[5301L])
                    assertSame(second, host.registry[5302L])
                    assertFalse(first.hasFocus())
                    assertTrue(second.hasFocus())
                    assertEquals(2, first.selectionStart)
                    assertEquals(1, second.selectionStart)
                    assertEquals(4, second.selectionEnd)

                    events.clear()
                    second.onEditorAction(EditorInfo.IME_ACTION_PREVIOUS)
                    assertTrue(events.contains(5302L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(true)),
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5301L, "selectionBase", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5301L, "selectionExtent", NativelyValue.IntValue(2L)),
                        ))),
                    )
                    assertTrue(first.hasFocus())
                    assertFalse(second.hasFocus())
                    assertEquals(2, first.selectionStart)
                    assertEquals(1, second.selectionStart)
                    assertEquals(4, second.selectionEnd)

                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5301L, "isFocused", NativelyValue.BoolValue(false)),
                            NativelyCommand.SetProperty(5302L, "textInputAction", NativelyValue.IntValue(2L)),
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(true)),
                        ))),
                    )
                    assertEquals(EditorInfo.IME_ACTION_DONE, second.imeOptions)
                    assertTrue(second.hasFocus())
                    events.clear()
                    second.onEditorAction(EditorInfo.IME_ACTION_DONE)
                    assertTrue(events.contains(5302L to "submit"))
                    assertEquals(
                        NativelyWireError.OK,
                        host.applyMutations(buildBatch(listOf(
                            NativelyCommand.SetProperty(5302L, "isFocused", NativelyValue.BoolValue(false)),
                        ))),
                    )
                    assertFalse(first.hasFocus())
                    assertFalse(second.hasFocus())
                    assertSame(first, host.registry[5301L])
                    assertSame(second, host.registry[5302L])
                } finally {
                    host.reset()
                    host.rootView = null
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test
    fun activityRootCoversTheFullWindowEdgeToEdge() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            val deadline = SystemClock.uptimeMillis() + 30_000
            var rootReady = false
            do {
                instrumentation.runOnMainSync {
                    rootReady = NativelyAndroidHost.shared.rootView?.let { root ->
                        root.isLaidOut && root.width > 0 && root.height > 0
                    } == true
                }
                if (!rootReady) SystemClock.sleep(25)
            } while (!rootReady && SystemClock.uptimeMillis() < deadline)
            assertTrue("Timed out waiting for the Natively root to lay out", rootReady)

            instrumentation.runOnMainSync {
                val root = requireNotNull(NativelyAndroidHost.shared.rootView)
                val decor = activity.window.decorView
                val location = IntArray(2)
                root.getLocationOnScreen(location)

                // The native root must occupy the whole drawable window, including
                // the status/navigation-bar regions. SafeArea is responsible for
                // opting individual subtrees out using the reported insets.
                assertEquals(0, location[0])
                assertEquals(0, location[1])
                assertEquals(decor.width, root.width)
                assertEquals(decor.height, root.height)

                @Suppress("DEPRECATION")
                assertEquals(Color.TRANSPARENT, activity.window.statusBarColor)
                @Suppress("DEPRECATION")
                assertEquals(Color.TRANSPARENT, activity.window.navigationBarColor)

                // Do not assert the platform's contrast-enforcement flags here.
                // On current Android releases those deprecated values are not a
                // stable observable for edge-to-edge. The contract we actually
                // care about is already asserted above: the Natively root covers
                // the full decor bounds and both system bars are transparent.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    val appearance = activity.window.insetsController?.systemBarsAppearance ?: 0
                    assertTrue(
                        appearance and WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS != 0
                    )
                    assertTrue(
                        appearance and WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS != 0
                    )
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    @Test
    fun nativeButtonUpdatesDartStateAndRetainsViews() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            awaitLabel("Count: 0")
            lateinit var root: View
            lateinit var label: TextView
            lateinit var button: Button
            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared
                root = host.registry.getValue(0)
                label = host.registry.getValue(1) as TextView
                button = host.registry.getValue(2) as Button
                assertEquals(3, host.registry.size)
                assertSame(host.rootView, root.parent)
                assertEquals("Increment", button.text.toString())
                // Independent geometry checks for the current canonical
                // Center -> Padding -> Column fixture.
                //
                // Text keeps its intrinsic native size. The SizedBox fixes the
                // button at 200x50 logical pixels. Column contributes 10 logical
                // pixels of spacing, Padding contributes 16 left/right and 55
                // top, and Center positions the resulting virtual subtree inside
                // the Dart-owned native root frame.
                val density = activity.resources.displayMetrics.density.toDouble()
                val topPaddingPx = 55.0 * density
                val spacingPx = 10.0 * density

                assertTrue(root.width > 0)
                assertTrue(root.height > 0)
                assertTrue(label.width > 0)
                assertTrue(label.height > 0)

                assertEquals(200.0 * density, button.width.toDouble(), 0.5)
                assertEquals(50.0 * density, button.height.toDouble(), 0.5)

                // Both Column children are cross-axis centred, and the whole
                // padded subtree is centred by the outer Center.
                assertEquals(
                    root.width / 2.0,
                    label.left + label.width / 2.0,
                    1.0
                )
                assertEquals(
                    root.width / 2.0,
                    button.left + button.width / 2.0,
                    1.0
                )

                // Column spacing is exact regardless of the platform's
                // intrinsic Text width/height.
                assertEquals(
                    spacingPx,
                    (button.top - label.bottom).toDouble(),
                    1.0
                )

                // Vertical Center placement can be derived from the actual
                // native root size plus the intrinsic label height.
                val paddedSubtreeHeightPx =
                    topPaddingPx + label.height + spacingPx + button.height
                val expectedLabelTop =
                    (root.height - paddedSubtreeHeightPx) / 2.0 + topPaddingPx
                assertEquals(expectedLabelTop, label.top.toDouble(), 1.0)

                // Phase 6 keeps system font scaling out until Phase 9;
                // measurement and rendering must therefore both use density.
                assertEquals(14.0 * density, label.textSize.toDouble(), 0.5)
                assertFalse(label.isSingleLine)
            }

            for (count in 1..2) {
                instrumentation.runOnMainSync {
                    assertTrue(button.performClick())
                    // State may change synchronously; native commits must be deferred.
                    assertEquals("Count: ${count - 1}", label.text.toString())
                }
                awaitLabel("Count: $count")
                instrumentation.runOnMainSync {
                    val host = NativelyAndroidHost.shared
                    assertSame(root, host.registry[0])
                    assertSame(label, host.registry[1])
                    assertSame(button, host.registry[2])
                    assertEquals(3, host.registry.size)
                    assertEquals("Increment", button.text.toString())
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    @Test
    fun testFlexNativeLayoutAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val platformRoot = NativelyViewGroup(context)
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true }
            )
            host.rootView = platformRoot
            host.density = 1.0f

            val initialBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 28.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 86.toByte(), 105.toByte(), 101.toByte(), 119.toByte(), 1.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 66.toByte(), 117.toByte(), 116.toByte(), 116.toByte(), 111.toByte(), 110.toByte(), 6.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 121.toByte(), 64.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 84.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 111.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 118.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 70.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 72.toByte(), 101.toByte(), 97.toByte(), 100.toByte(), 105.toByte(), 110.toByte(), 103.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 8.toByte(), 0.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 102.toByte(), 105.toByte(), 120.toByte(), 58.toByte(), 32.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 17.toByte(), 0.toByte(), 68.toByte(), 121.toByte(), 110.toByte(), 97.toByte(), 109.toByte(), 105.toByte(), 99.toByte(), 32.toByte(), 100.toByte(), 101.toByte(), 116.toByte(), 97.toByte(), 105.toByte(), 108.toByte(), 115.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 116.toByte(), 105.toByte(), 116.toByte(), 108.toByte(), 101.toByte(), 4.toByte(), 6.toByte(), 0.toByte(), 65.toByte(), 99.toByte(), 116.toByte(), 105.toByte(), 111.toByte(), 110.toByte(), 8.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 111.toByte(), 110.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 115.toByte(), 115.toByte(), 101.toByte(), 100.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte()
            )

            ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val initialBuf = ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
            val initialRes = host.applyMutations(initialBuf)
            assertEquals(NativelyWireError.OK, initialRes)
            assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

            // Virtualization: exactly 5 native nodes exist
            assertEquals(5, host.registry.size)
            val root = host.registry[0] as NativelyViewGroup
            val heading = host.registry[1] as TextView
            val prefix = host.registry[2] as TextView
            val details = host.registry[3] as TextView
            val button = host.registry[4] as Button

            val headingLp = heading.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, headingLp.x)
            assertEquals(0, headingLp.y)
            assertEquals(80, headingLp.width)
            assertEquals(20, headingLp.height)
            assertEquals("Heading: 0", heading.text.toString())

            val prefixLp = prefix.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, prefixLp.x)
            assertEquals(20, prefixLp.y)
            assertEquals(50, prefixLp.width)
            assertEquals(18, prefixLp.height)
            assertEquals("Prefix: ", prefix.text.toString())

            val detailsLp = details.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, detailsLp.x)
            assertEquals(20, detailsLp.y)
            assertEquals(250, detailsLp.width)
            assertEquals(18, detailsLp.height)
            assertEquals("Dynamic details 0", details.text.toString())

            val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, buttonLp.x)
            assertEquals(356, buttonLp.y)
            assertEquals(100, buttonLp.width)
            assertEquals(44, buttonLp.height)
            assertEquals("Action", button.text.toString())

            // Verify button click dispatches event
            var eventFired = false
            host.eventDispatcher = { nodeId, eventType, _ ->
                if (nodeId == 4L && eventType == "onPressed") {
                    eventFired = true
                }
            }
            assertTrue(button.performClick())
            assertTrue(eventFired)

            // Apply geometry-changing state update batch
            val updateBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-70).toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 62.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 64.toByte(), 111.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 50.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 72.toByte(), 101.toByte(), 97.toByte(), 100.toByte(), 105.toByte(), 110.toByte(), 103.toByte(), 58.toByte(), 32.toByte(), 49.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 17.toByte(), 0.toByte(), 68.toByte(), 121.toByte(), 110.toByte(), 97.toByte(), 109.toByte(), 105.toByte(), 99.toByte(), 32.toByte(), 100.toByte(), 101.toByte(), 116.toByte(), 97.toByte(), 105.toByte(), 108.toByte(), 115.toByte(), 32.toByte(), 49.toByte()
            )
            ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val updateBuf = ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
            val updateRes = host.applyMutations(updateBuf)
            assertEquals(NativelyWireError.OK, updateRes)

            // Verify view retention (0 recreations)
            assertSame(root, host.registry[0])
            assertSame(heading, host.registry[1])
            assertSame(prefix, host.registry[2])
            assertSame(details, host.registry[3])
            assertSame(button, host.registry[4])
            assertEquals(5, host.registry.size)

            // Verify updated geometry reached Android Views
            val headingLpAfter = heading.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, headingLpAfter.x)
            assertEquals(0, headingLpAfter.y)
            assertEquals(100, headingLpAfter.width)
            assertEquals(30, headingLpAfter.height)
            assertEquals("Heading: 1", heading.text.toString())

            val prefixLpAfter = prefix.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(0, prefixLpAfter.x)
            assertEquals(30, prefixLpAfter.y)
            assertEquals(50, prefixLpAfter.width)
            assertEquals(18, prefixLpAfter.height)

            val detailsLpAfter = details.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, detailsLpAfter.x)
            assertEquals(30, detailsLpAfter.y)
            assertEquals(250, detailsLpAfter.width)
            assertEquals(18, detailsLpAfter.height)
            assertEquals("Dynamic details 1", details.text.toString())

            host.reset()
        }
    }

    @Test
    fun testStackNativeLayoutAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val platformRoot = NativelyViewGroup(context)
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true }
            )
            host.rootView = platformRoot
            host.density = 1.0f

            // Binary wire batch produced by Dart Stack layout kernel and BinaryMutationBatchEncoder
            val initialBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 21.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 71.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 6.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 86.toByte(), 105.toByte(), 101.toByte(), 119.toByte(), 1.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 76.toByte(), 97.toByte(), 98.toByte(), 101.toByte(), 108.toByte(), 1.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 85.toByte(), 73.toByte(), 66.toByte(), 117.toByte(), 116.toByte(), 116.toByte(), 111.toByte(), 110.toByte(), 6.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-64).toByte(), 114.toByte(), 64.toByte(), 6.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 105.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 6.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 73.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 84.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 52.toByte(), 64.toByte(), 6.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 32.toByte(), 103.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), (-128).toByte(), 109.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 89.toByte(), 64.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 70.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 8.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 105.toByte(), 122.toByte(), 101.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 44.toByte(), 64.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 83.toByte(), 116.toByte(), 121.toByte(), 108.toByte(), 101.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 10.toByte(), 0.toByte(), 102.toByte(), 111.toByte(), 110.toByte(), 116.toByte(), 87.toByte(), 101.toByte(), 105.toByte(), 103.toByte(), 104.toByte(), 116.toByte(), 2.toByte(), (-112).toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 48.toByte(), 7.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 5.toByte(), 0.toByte(), 116.toByte(), 105.toByte(), 116.toByte(), 108.toByte(), 101.toByte(), 4.toByte(), 6.toByte(), 0.toByte(), 84.toByte(), 97.toByte(), 112.toByte(), 32.toByte(), 77.toByte(), 101.toByte(), 8.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 9.toByte(), 0.toByte(), 111.toByte(), 110.toByte(), 80.toByte(), 114.toByte(), 101.toByte(), 115.toByte(), 115.toByte(), 101.toByte(), 100.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 3.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte()
            )

            ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val initialBuf = ByteBuffer.wrap(initialBatch).order(ByteOrder.LITTLE_ENDIAN)
            val initialRes = host.applyMutations(initialBuf)
            assertEquals(NativelyWireError.OK, initialRes)
            assertEquals(NativelyWireError.OK, host.mountContentRoot(0))

            // Virtualization: exactly 4 native nodes exist (Stack and Positioned produce 0 native views)
            assertEquals(4, host.registry.size)
            val root = host.registry[0] as NativelyViewGroup
            val background = host.registry[1] as TextView
            val overlay = host.registry[2] as TextView
            val button = host.registry[3] as Button

            // Overlapping child order in ViewGroup: [background, overlay, button]
            assertEquals(3, root.childCount)
            assertSame(background, root.getChildAt(0))
            assertSame(overlay, root.getChildAt(1))
            assertSame(button, root.getChildAt(2))

            // Verify exact Dart-computed Stack frames:
            val bgLp = background.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, bgLp.x)
            assertEquals(100, bgLp.y)
            assertEquals(200, bgLp.width)
            assertEquals(100, bgLp.height)
            assertEquals("Background Layer: 0", background.text.toString())

            val overlayLp = overlay.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(20, overlayLp.x)
            assertEquals(50, overlayLp.y)
            assertEquals(80, overlayLp.width)
            assertEquals(20, overlayLp.height)
            assertEquals("Overlay: 0", overlay.text.toString())

            val buttonLp = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(185, buttonLp.x)
            assertEquals(236, buttonLp.y)
            assertEquals(100, buttonLp.width)
            assertEquals(44, buttonLp.height)
            assertEquals("Tap Me", button.text.toString())

            // Verify button click event
            var eventFired = false
            host.eventDispatcher = { nodeId, eventType, _ ->
                if (nodeId == 3L && eventType == "onPressed") {
                    eventFired = true
                }
            }
            assertTrue(button.performClick())
            assertTrue(eventFired)

            // Apply update batch: text updates on Background and Overlay
            val updateBatch = byteArrayOf(
                78.toByte(), 65.toByte(), 84.toByte(), 86.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 65.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 7.toByte(), 1.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 19.toByte(), 0.toByte(), 66.toByte(), 97.toByte(), 99.toByte(), 107.toByte(), 103.toByte(), 114.toByte(), 111.toByte(), 117.toByte(), 110.toByte(), 100.toByte(), 32.toByte(), 76.toByte(), 97.toByte(), 121.toByte(), 101.toByte(), 114.toByte(), 58.toByte(), 32.toByte(), 49.toByte(), 7.toByte(), 2.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 0.toByte(), 4.toByte(), 0.toByte(), 116.toByte(), 101.toByte(), 120.toByte(), 116.toByte(), 4.toByte(), 10.toByte(), 0.toByte(), 79.toByte(), 118.toByte(), 101.toByte(), 114.toByte(), 108.toByte(), 97.toByte(), 121.toByte(), 58.toByte(), 32.toByte(), 49.toByte()
            )
            ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(4, NativelyWireDecoder.ABI_VERSION)
            val updateBuf = ByteBuffer.wrap(updateBatch).order(ByteOrder.LITTLE_ENDIAN)
            val updateRes = host.applyMutations(updateBuf)
            assertEquals(NativelyWireError.OK, updateRes)

            // Verify view retention (0 recreations)
            assertSame(root, host.registry[0])
            assertSame(background, host.registry[1])
            assertSame(overlay, host.registry[2])
            assertSame(button, host.registry[3])
            assertEquals(4, host.registry.size)

            // Verify updated text while frames remain untouched
            assertEquals("Background Layer: 1", background.text.toString())
            assertEquals("Overlay: 1", overlay.text.toString())

            val buttonLpAfter = button.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(185, buttonLpAfter.x)
            assertEquals(236, buttonLpAfter.y)
            assertEquals(100, buttonLpAfter.width)
            assertEquals(44, buttonLpAfter.height)

            val bgLpAfter = background.layoutParams as NativelyViewGroup.LayoutParams
            assertEquals(50, bgLpAfter.x)
            assertEquals(100, bgLpAfter.y)
            assertEquals(200, bgLpAfter.width)
            assertEquals(100, bgLpAfter.height)

            host.reset()
        }
    }

    @Test
    fun nativelyViewGroupDoesNotImplicitlyClipTransparentWrappers() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val group = NativelyViewGroup(context)

            assertFalse(
                "Clip.none wrappers must allow translated/overflowing native children",
                group.clipChildren
            )
            assertFalse(group.clipToPadding)

            group.clipBehavior = 1
            assertFalse(
                "Geometry clipping is owned by NativelyViewGroup.dispatchDraw rather than rectangular clipChildren",
                group.clipChildren
            )

            group.clipBehavior = 0
            assertFalse(group.clipChildren)
            assertFalse(group.clipToPadding)
        }
    }

    @Test
    fun boxDecorationAndTransformInstrumentationAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost({ context })
            host.rootView = NativelyViewGroup(context)
            host.density = 2.0f

            val matrixString = "0.0,1.0,0.0,0.0,-1.0,0.0,0.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,0.0,1.0"
            val commands = listOf(
                NativelyCommand.CreateNode(1001L, "UIView"),
                NativelyCommand.SetFrame(1001L, 10.0, 20.0, 100.0, 100.0),
                NativelyCommand.SetProperty(1001L, "backgroundColor", NativelyValue.ColorValue(0xFFFF0000L)),
                NativelyCommand.SetProperty(1001L, "gradientType", NativelyValue.StringValue("linear,-1.0,0.0,1.0,0.0,0")),
                NativelyCommand.SetProperty(1001L, "gradientColors", NativelyValue.StringValue("4294901760,4278190335")),
                NativelyCommand.SetProperty(1001L, "gradientStops", NativelyValue.StringValue("0.0,1.0")),
                NativelyCommand.SetProperty(1001L, "borderRadiusCorners", NativelyValue.StringValue("10.0,10.0,20.0,20.0,30.0,30.0,40.0,40.0")),
                NativelyCommand.SetProperty(1001L, "borders", NativelyValue.StringValue("2.0,4278190080,1;4.0,4278190080,1;2.0,4278190080,1;4.0,4278190080,1")),
                NativelyCommand.SetProperty(1001L, "shadows", NativelyValue.StringValue("2147483648,0.0,4.0,8.0,2.0,0;2147483648,0.0,8.0,16.0,4.0,0")),
                NativelyCommand.SetProperty(1001L, "isForeground", NativelyValue.BoolValue(true)),
                NativelyCommand.SetProperty(1001L, "transform", NativelyValue.StringValue(matrixString)),
                NativelyCommand.SetProperty(1001L, "transformAlignment", NativelyValue.StringValue("0.0,0.0")),
                NativelyCommand.SetProperty(1001L, "clipBehavior", NativelyValue.IntValue(1))
            )
            val batch = buildBatch(commands)
            val res = host.applyMutations(batch)
            assertEquals(NativelyWireError.OK, res)

            val view = host.registry[1001L]
            assertNotNull(view)
            assertTrue("View foreground must be NativelyBoxDecorationDrawable", view?.foreground is NativelyBoxDecorationDrawable)
            assertEquals(90.0f, view?.rotation ?: 0f, 0.1f)
            assertEquals(1.0f, view?.scaleX ?: 0f, 0.01f)
            assertEquals(1.0f, view?.scaleY ?: 0f, 0.01f)
            assertEquals(100.0f, view?.pivotX ?: 0f, 0.1f)
            assertEquals(100.0f, view?.pivotY ?: 0f, 0.1f)

            // Verify clean drawing without crash
            val bitmap = android.graphics.Bitmap.createBitmap(200, 200, android.graphics.Bitmap.Config.ARGB_8888)
            val canvas = android.graphics.Canvas(bitmap)
            view?.draw(canvas)

            host.reset()
        }
    }

    @Test
    fun containerPaddingTextNativeFrameAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            val host = NativelyAndroidHost({ context })
            host.rootView = NativelyViewGroup(context)
            host.density = 1.0f

            // These are the independently asserted Dart layout coordinates for:
            // Container(padding: EdgeInsets.only(left: 16, top: 55, right: 16),
            //           child: Text('Hello World')).
            val commands = listOf(
                NativelyCommand.CreateNode(3000L, "UIView"),
                NativelyCommand.CreateNode(3001L, "UILabel"),
                NativelyCommand.InsertChild(3000L, 3001L, 0),
                NativelyCommand.SetFrame(3000L, 0.0, 0.0, 400.0, 800.0),
                NativelyCommand.SetFrame(3001L, 16.0, 55.0, 100.0, 20.0),
                NativelyCommand.SetProperty(3001L, "text", NativelyValue.StringValue("Hello World")),
            )
            assertEquals(NativelyWireError.OK, host.applyMutations(buildBatch(commands)))
            assertEquals(NativelyWireError.OK, host.mountContentRoot(3000L))

            val label = host.registry[3001L] as TextView
            assertEquals("Hello World", label.text.toString())
            assertEquals(16, label.left)
            assertEquals(55, label.top)
            assertEquals(100, label.width)
            assertEquals(20, label.height)
            host.reset()
        }
    }

    @Test
    fun testPhase10EnvironmentSnapshotAcceptance() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)

        try {
            val deadline = SystemClock.uptimeMillis() + 30_000
            var rootReady = false
            do {
                instrumentation.runOnMainSync {
                    rootReady = NativelyAndroidHost.shared.rootView?.let { root ->
                        root.isLaidOut && root.width > 0 && root.height > 0
                    } == true
                }
                if (!rootReady) SystemClock.sleep(25)
            } while (!rootReady && SystemClock.uptimeMillis() < deadline)

            assertTrue(
                "Timed out waiting for the Natively root before sampling the environment",
                rootReady,
            )

            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared

                val snapshot = host.sampleEnvironment()
                assertTrue(snapshot.logicalWidth > 0)
                assertTrue(snapshot.logicalHeight > 0)
                assertTrue(snapshot.devicePixelRatio > 0)

                val buf = ByteBuffer.allocateDirect(176).order(ByteOrder.LITTLE_ENDIAN)
                val res = NativelyAndroidBridge.getEnvironment(buf)
                assertEquals(0, res)
                assertEquals(0x4554414E, buf.getInt(0))
                assertEquals(2, buf.getInt(4))
                assertTrue(buf.getDouble(8) > 0.0)
                assertTrue(buf.getDouble(16) > 0.0)

                // Test native View identity retention across frame updates
                // (for example, viewport resize/orientation changes).
                val createCmds = listOf(
                    NativelyCommand.CreateNode(4000L, "UIView"),
                    NativelyCommand.CreateNode(4001L, "UIView"),
                    NativelyCommand.InsertChild(4000L, 4001L, 0),
                    NativelyCommand.SetFrame(4000L, 0.0, 0.0, 393.0, 852.0),
                    NativelyCommand.SetFrame(4001L, 10.0, 20.0, 100.0, 100.0),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.applyMutations(buildBatch(createCmds)),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.mountContentRoot(4000L),
                )

                val childView = host.registry[4001L]
                assertNotNull(childView)

                val resizeCmds = listOf(
                    NativelyCommand.SetFrame(4000L, 0.0, 0.0, 852.0, 393.0),
                    NativelyCommand.SetFrame(4001L, 20.0, 10.0, 100.0, 100.0),
                )
                assertEquals(
                    NativelyWireError.OK,
                    host.applyMutations(buildBatch(resizeCmds)),
                )

                val updatedChildView = host.registry[4001L]
                assertSame(
                    "Native View identity must be retained across frame updates",
                    childView,
                    updatedChildView,
                )
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    private fun buildBatch(commands: List<NativelyCommand>): ByteBuffer {
        val payload = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.CreateNode -> {
                    payload.put(0x01)
                    payload.putLong(cmd.id)
                    val bytes = cmd.type.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.DeleteNode -> {
                    payload.put(0x02)
                    payload.putLong(cmd.id)
                }
                is NativelyCommand.InsertChild -> {
                    payload.put(0x03)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.index)
                }
                is NativelyCommand.SetFrame -> {
                    payload.put(0x06)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.x)
                    payload.putDouble(cmd.y)
                    payload.putDouble(cmd.width)
                    payload.putDouble(cmd.height)
                }
                is NativelyCommand.SetProperty -> {
                    payload.put(0x07)
                    payload.putLong(cmd.id)
                    val nBytes = cmd.name.toByteArray(Charsets.UTF_8)
                    payload.putShort(nBytes.size.toShort())
                    payload.put(nBytes)
                    when (val v = cmd.value) {
                        is NativelyValue.NullValue -> payload.put(0x00)
                        is NativelyValue.BoolValue -> {
                            payload.put(0x01)
                            payload.put(if (v.value) 1.toByte() else 0.toByte())
                        }
                        is NativelyValue.IntValue -> {
                            payload.put(0x02)
                            payload.putLong(v.value)
                        }
                        is NativelyValue.DoubleValue -> {
                            payload.put(0x03)
                            payload.putDouble(v.value)
                        }
                        is NativelyValue.StringValue -> {
                            payload.put(0x04)
                            val sBytes = v.value.toByteArray(Charsets.UTF_8)
                            payload.putShort(sBytes.size.toShort())
                            payload.put(sBytes)
                        }
                        is NativelyValue.RectValue -> {
                            payload.put(0x05)
                            payload.putDouble(v.x)
                            payload.putDouble(v.y)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.SizeValue -> {
                            payload.put(0x06)
                            payload.putDouble(v.width)
                            payload.putDouble(v.height)
                        }
                        is NativelyValue.ColorValue -> {
                            payload.put(0x07)
                            payload.putInt(v.argb.toInt())
                        }
                        is NativelyValue.AttributedTextValue -> {
                            payload.put(0x08)
                            val tBytes = v.value.text.toByteArray(Charsets.UTF_8)
                            payload.putShort(tBytes.size.toShort())
                            payload.put(tBytes)
                            payload.putShort(v.value.runs.size.toShort())
                            for (r in v.value.runs) {
                                payload.putInt(r.start.toInt())
                                payload.putInt(r.end.toInt())
                                payload.putDouble(r.fontSize)
                                payload.putShort(r.fontWeight.toShort())
                                payload.put(r.fontStyle.toByte())
                                if (r.color != null) {
                                    payload.put(1.toByte())
                                    payload.putInt(r.color.toInt())
                                } else {
                                    payload.put(0.toByte())
                                }
                                val famBytes = r.fontFamily?.toByteArray(Charsets.UTF_8) ?: ByteArray(0)
                                payload.putShort(famBytes.size.toShort())
                                payload.put(famBytes)
                            }
                        }
                    }
                }
                is NativelyCommand.MoveChild -> {
                    payload.put(0x04)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                    payload.putInt(cmd.newIndex)
                }
                is NativelyCommand.RemoveChild -> {
                    payload.put(0x05)
                    payload.putLong(cmd.parentId)
                    payload.putLong(cmd.childId)
                }
                is NativelyCommand.RegisterEvent -> {
                    payload.put(0x08)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.UnregisterEvent -> {
                    payload.put(0x09)
                    payload.putLong(cmd.id)
                    val bytes = cmd.eventType.toByteArray(Charsets.UTF_8)
                    payload.putShort(bytes.size.toShort())
                    payload.put(bytes)
                }
                is NativelyCommand.ScrollTo -> {
                    payload.put(0x0A)
                    payload.putLong(cmd.id)
                    payload.putDouble(cmd.offset)
                    payload.put(if (cmd.animated) 1.toByte() else 0.toByte())
                    if (cmd.animated) {
                        payload.putInt(cmd.durationMicros.toInt())
                        payload.put(cmd.curveId.toByte())
                    }
                }
                else -> {}
            }
        }
        val payloadBytes = ByteArray(payload.position())
        payload.flip()
        payload.get(payloadBytes)

        val header = ByteBuffer.allocate(16 + payloadBytes.size).order(ByteOrder.LITTLE_ENDIAN)
        header.putInt(0x5654414E) // 'NATV'
        header.putInt(NativelyWireDecoder.ABI_VERSION) // Current mutation ABI
        header.putInt(commands.size)
        header.putInt(payloadBytes.size)
        header.put(payloadBytes)
        header.flip()
        return header
    }

    private fun awaitLabel(expected: String) {
        val deadline = SystemClock.uptimeMillis() + 30_000
        var actual: String? = null
        do {
            instrumentation.runOnMainSync {
                actual = (NativelyAndroidHost.shared.registry[1] as? TextView)?.text?.toString()
            }
            if (actual == expected) return
            SystemClock.sleep(50)
        } while (SystemClock.uptimeMillis() < deadline)
        fail("Timed out waiting for Dart/native round trip: expected '$expected', got '$actual'")
    }

    @Test
    fun testScrollingAcceptance() {
        instrumentation.runOnMainSync {
            val context = instrumentation.targetContext
            // Use a local host so Activity teardown cannot detach the root between
            // this test's setup and its first mutation batch.
            val host = NativelyAndroidHost(
                contextProvider = { context },
                mainThreadChecker = { true },
            )
            host.rootView = NativelyViewGroup(instrumentation.targetContext)
            try {
                var lastScrollOffset: Double? = null
                host.eventDispatcher = { nodeId, eventType, payload ->
                    if (nodeId == 8000L && eventType == "scroll" && payload != null) {
                        val buf = ByteBuffer.wrap(payload).order(ByteOrder.LITTLE_ENDIAN)
                        lastScrollOffset = buf.getDouble(0)
                    }
                }

                // 1. Create native hierarchy: UIScrollView (8000) -> UIView (8001) -> Button (8002)
                val batch = listOf(
                NativelyCommand.CreateNode(8000L, "UIScrollView"),
                NativelyCommand.SetFrame(8000L, 0.0, 0.0, 390.0, 844.0),
                NativelyCommand.SetProperty(8000L, "scrollDirection", NativelyValue.IntValue(0L)),
                NativelyCommand.SetProperty(8000L, "contentWidth", NativelyValue.DoubleValue(390.0)),
                NativelyCommand.SetProperty(8000L, "contentHeight", NativelyValue.DoubleValue(2200.0)),
                NativelyCommand.RegisterEvent(8000L, "scroll"),
                NativelyCommand.CreateNode(8001L, "UIView"),
                NativelyCommand.SetFrame(8001L, 0.0, 0.0, 390.0, 2200.0),
                NativelyCommand.InsertChild(8000L, 8001L, 0),
                NativelyCommand.CreateNode(8002L, "UIButton"),
                NativelyCommand.SetFrame(8002L, 20.0, 1000.0, 350.0, 50.0),
                NativelyCommand.SetProperty(8002L, "title", NativelyValue.StringValue("Increment")),
                NativelyCommand.RegisterEvent(8002L, "onPressed"),
                NativelyCommand.InsertChild(8001L, 8002L, 0)
            )
                val err = host.applyMutations(buildBatch(batch))
                assertEquals(NativelyWireError.OK, err)

                val scrollView = host.registry[8000L] as? NativelyScrollView
                assertNotNull(scrollView)
                val density = host.density
                val viewportW = (390.0 * density).toInt()
                val viewportH = (844.0 * density).toInt()

                scrollView!!.measure(
                View.MeasureSpec.makeMeasureSpec(viewportW, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(viewportH, View.MeasureSpec.EXACTLY)
            )
                scrollView.layout(0, 0, viewportW, viewportH)

                val button = host.registry[8002L] as? Button
                assertNotNull(button)
                assertSame(button, (host.registry[8001L] as? NativelyViewGroup)?.getChildAt(0))

            // 2. Test programmatic jump
                val jumpBatch = listOf(
                NativelyCommand.ScrollTo(8000L, 300.0, false)
            )
                val jumpErr = host.applyMutations(buildBatch(jumpBatch))
                assertEquals(NativelyWireError.OK, jumpErr)

                // Native pixel offsets round to the nearest pixel, including
                // fractional densities such as the Pixel 2 profile's 2.625.
                val expectedPx = Math.round(300.0 * density).toInt()
                assertEquals(expectedPx, scrollView.scrollY)

            // 3. Real MotionEvent physical drag gesture (native scrolling without Dart driving frames)
                val downTime = SystemClock.uptimeMillis()
                var eventTime = downTime
                val dragDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 200f, 600f, 0)
                scrollView.dispatchTouchEvent(dragDown)
                dragDown.recycle()

                eventTime += 20
            // Drag upward by 150px (exceeds touch slop)
                val dragMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 200f, 450f, 0)
                scrollView.dispatchTouchEvent(dragMove)
                dragMove.recycle()

                assertTrue("Native physical drag must increase scrollY", scrollView.scrollY > expectedPx)

                eventTime += 20
                val dragUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 200f, 450f, 0)
                scrollView.dispatchTouchEvent(dragUp)
                dragUp.recycle()

            // 4. Touch arbitration: button tap vs drag
                var buttonPressed = false
                host.eventDispatcher = { nodeId, eventType, _ ->
                    if (nodeId == 8002L && (eventType == "onPressed" || eventType == "onTap")) {
                        buttonPressed = true
                    }
                }
                button!!.setOnClickListener {
                    host.eventDispatcher?.invoke(8002L, "onPressed", null)
                }

            // Tap on button -> button click fires
                button.performClick()
                assertTrue("Button should dispatch onPressed when tapped after scrolling", buttonPressed)

            // Drag starting on button -> scroll view intercepts, button click does NOT fire
                buttonPressed = false
                val startY = scrollView.scrollY
                val btnDragDown = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_DOWN, 100f, 300f, 0)
                scrollView.dispatchTouchEvent(btnDragDown)
                btnDragDown.recycle()

                eventTime += 20
                val btnDragMove = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_MOVE, 100f, 100f, 0)
                scrollView.dispatchTouchEvent(btnDragMove)
                btnDragMove.recycle()

                assertTrue("Scroll view must intercept gesture and scroll", scrollView.scrollY > startY)
                assertFalse("Drag gesture starting on button must NOT trigger button click (touch arbitration)", buttonPressed)

                eventTime += 20
                val btnDragUp = MotionEvent.obtain(downTime, eventTime, MotionEvent.ACTION_UP, 100f, 100f, 0)
                scrollView.dispatchTouchEvent(btnDragUp)
                btnDragUp.recycle()

            // 5. Retained identity: no view recreation
                assertSame(scrollView, host.registry[8000L])
                assertSame(button, host.registry[8002L])
            } finally {
                host.reset()
                host.rootView = null
            }
        }
    }
}

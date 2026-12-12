package dev.natively.example.chat

import android.content.Intent
import android.accessibilityservice.AccessibilityServiceInfo
import android.graphics.Rect
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.inputmethod.BaseInputConnection
import android.widget.EditText
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.android.NativelyAndroidHost
import org.junit.Assert.*
import org.junit.Test
import java.io.File

/** Actual application/IME acceptance on the existing approved 320-dp target. */
class ChatInputAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val automation = instrumentation.uiAutomation
    private val evidence = mutableListOf<String>()

    @Test
    fun independentNativeGboardCompositionPrecondition() {
        automation.serviceInfo = automation.serviceInfo.apply {
            flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }

        val context = instrumentation.targetContext
        context.startActivity(context.packageManager.getLaunchIntentForPackage(context.packageName)!!.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        })
        activateLabel("Open garden chat")
        val chatEditor = awaitEditor()
        lateinit var probe: EditText
        lateinit var activity: android.app.Activity
        instrumentation.runOnMainSync {
            activity = NativelyAndroidHost.shared.context as android.app.Activity
            probe = EditText(activity).apply {
                inputType = chatEditor.inputType
                setTextSize(16f)
                gravity = android.view.Gravity.TOP
            }
            activity.setContentView(probe)
            probe.requestFocus()
            (activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager)
                .showSoftInput(probe, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
        }
        val nativeBounds = Rect()
        await("native probe window") {
            var visible = false
            instrumentation.runOnMainSync {
                visible = probe.getGlobalVisibleRect(nativeBounds) && !nativeBounds.isEmpty
            }
            visible
        }
        tap(nativeBounds.centerX().toFloat(), (nativeBounds.top + 90).toFloat())
        capture("android-native-ime-probe-before-keyboard-wait")
        await("native probe keyboard") { automation.windows.any { it.type == 2 } }
        capture("android-native-ime-probe-keyboard")
        for ((x, y, expected) in listOf(Triple(480, 2330, "g"), Triple(96, 2330, "ga"), Triple(336, 2188, "gar"))) {
            tap(x.toFloat(), y.toFloat())
            await("native word $expected") { text(probe).lowercase() == expected }
        }
        instrumentation.runOnMainSync {
            val start = BaseInputConnection.getComposingSpanStart(probe.text)
            val end = BaseInputConnection.getComposingSpanEnd(probe.text)
            File(context.getExternalFilesDir(null), "native-ime-precondition.txt")
                .writeText("text=${probe.text}; inputType=${probe.inputType}; composing=$start..$end")
            assertTrue("The same Gboard must produce a marked range in an independent native editor", start >= 0 && end > start)
            activity.finish()
        }
    }

    @Test
    fun gboardCompositionSurvivesThemeAndContinuedTyping() {
        automation.serviceInfo = automation.serviceInfo.apply {
            flags = flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }

        val context = instrumentation.targetContext
        context.startActivity(context.packageManager.getLaunchIntentForPackage(context.packageName)!!.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        })
        activateLabel("Open garden chat")

        val editor = awaitEditor()
        val editorIdentity = System.identityHashCode(editor)
        val editorBounds = Rect()
        await("laid-out editor") {
            var visible = false
            instrumentation.runOnMainSync {
                visible = editor.getGlobalVisibleRect(editorBounds) &&
                    !editorBounds.isEmpty && editorBounds.top > 1000
            }
            visible
        }
        tap(editorBounds.centerX().toFloat(), editorBounds.centerY().toFloat())
        capture("android-real-ime-opening")
        await("Gboard keyboard") {
            find(automation.rootInActiveWindow, "q") != null ||
                automation.windows.any { it.type == 2 }
        }

        // Centers measured from the captured Gboard layout on this approved
        // 960x2856 display. These are real keyboard taps, not injected text or
        // setComposingText calls. A different keyboard/size must use a new fixture.
        key(480, 2330, "g")
        key(96, 2330, "ga")
        key(336, 2188, "gar")
        assertComposition(editor, editorIdentity, "gar", marked = true)
        capture("android-real-ime-marked")

        automation.executeShellCommand("cmd uimode night no").use {
            java.io.FileInputStream(it.fileDescriptor).readBytes()
        }
        await("light appearance") {
            var light = false
            instrumentation.runOnMainSync {
                light = editor.resources.configuration.uiMode and 0x30 == 0x10
            }
            light
        }
        assertComposition(editor, editorIdentity, "gar", marked = true)
        capture("android-real-ime-marked-light")

        key(288, 2330, "gard")
        key(240, 2188, "garde")
        key(672, 2477, "garden")
        tap(528f, 2625f)
        await("committed word") { text(editor).lowercase() == "garden " }
        assertComposition(editor, editorIdentity, "garden ", marked = false)
        capture("android-real-ime-committed")

        File(context.getExternalFilesDir(null), "chat-input-acceptance.txt")
            .writeText(evidence.joinToString("\n"))
    }

    private fun text(editor: EditText): String {
        var value = ""
        instrumentation.runOnMainSync { value = editor.text.toString() }
        return value
    }

    private fun assertComposition(editor: EditText, identity: Int, expected: String, marked: Boolean) {
        instrumentation.runOnMainSync {
            assertSame(editor, NativelyAndroidHost.shared.registry.values.filterIsInstance<EditText>().single { it.isShown })
            assertEquals(identity, System.identityHashCode(editor))
            assertEquals(expected, editor.text.toString().lowercase())
            assertTrue(editor.hasFocus())

            val start = BaseInputConnection.getComposingSpanStart(editor.text)
            val end = BaseInputConnection.getComposingSpanEnd(editor.text)
            assertEquals(marked, start >= 0 && end > start)
            assertEquals(editor.text.length, editor.selectionStart)
            assertEquals(editor.selectionStart, editor.selectionEnd)
            evidence += "text=${editor.text}; composing=$start..$end; selection=${editor.selectionStart}; identity=$identity"
        }
    }

    private fun awaitEditor(): EditText {
        var result: EditText? = null
        await("native editor") {
            instrumentation.runOnMainSync {
                result = NativelyAndroidHost.shared.registry.values.filterIsInstance<EditText>().singleOrNull { it.isShown }
            }
            result != null
        }
        return result!!
    }

    private fun key(x: Int, y: Int, expected: String) {
        tap(x.toFloat(), y.toFloat())
        await("keyboard text $expected") { text(awaitEditor()).lowercase() == expected }
    }

    private fun activateLabel(label: String) {
        var node: AccessibilityNodeInfo? = null
        await(label) {
            node = find(automation.rootInActiveWindow, label)
            node != null
        }
        val bounds = Rect()
        node!!.getBoundsInScreen(bounds)
        tap(bounds.centerX().toFloat(), bounds.centerY().toFloat())
        await("Chat route foreground") {
            find(automation.rootInActiveWindow, "Robin Oak") != null
        }
    }

    private fun find(node: AccessibilityNodeInfo?, label: String): AccessibilityNodeInfo? {
        if (node == null) return null
        if (node.text?.toString() == label || node.contentDescription?.toString() == label) return node
        for (index in 0 until node.childCount) {
            find(node.getChild(index), label)?.let { return it }
        }
        return null
    }

    private fun tap(x: Float, y: Float) {
        val now = SystemClock.uptimeMillis()
        for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(now, now + if (action == MotionEvent.ACTION_UP) 40 else 0, action, x, y, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            assertTrue(automation.injectInputEvent(event, true))
            event.recycle()
        }
    }

    private fun capture(name: String) {
        val image = automation.takeScreenshot()
        File(instrumentation.targetContext.getExternalFilesDir(null), "$name.png").outputStream().use {
            image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
        }
        image.recycle()
    }

    private fun await(description: String, condition: () -> Boolean) {
        val deadline = SystemClock.uptimeMillis() + 10_000
        while (SystemClock.uptimeMillis() < deadline) {
            if (condition()) return
            SystemClock.sleep(100)
        }
        fail("Timed out waiting for $description")
    }
}

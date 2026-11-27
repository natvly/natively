package com.natively.android

import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.widget.Button
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class IndexedStackHostTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    private fun <T> main(read: () -> T): T {
        var result: Result<T>? = null
        instrumentation.runOnMainSync { result = runCatching(read) }
        return result!!.getOrThrow()
    }

    private fun await(message: String, predicate: () -> Boolean) {
        val deadline = SystemClock.uptimeMillis() + 12000
        while (!main(predicate) && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(30)
        assertTrue(message, main(predicate))
    }

    private fun tap(view: View) {
        val (x, y) = main {
            val end = IntArray(2)
            view.getLocationOnScreen(end)
            end[0] + view.width / 2f to end[1] + view.height / 2f
        }
        val start = SystemClock.uptimeMillis()
        for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
        }
    }

    @Test
    fun legacyTouchRevealRetainsScrollWithoutFocusingDraft() {
        assumeTrue(Build.VERSION.SDK_INT in 24 until Build.VERSION_CODES.P)
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun field(hint: String) = host.registry.values.filterIsInstance<NativelyEditText>()
            .firstOrNull { it.hint.toString() == hint }
        fun button(title: String) =
            main { host.registry.values.filterIsInstance<Button>()
                .single { it.text.toString() == title } }

        await("IndexedStack editors mounted") {
            field("A draft") != null && field("B draft") != null && field("Outside draft") != null
        }
        val (draft, alternate, outside) = main {
            Triple(field("A draft")!!, field("B draft")!!, field("Outside draft")!!)
        }
        val scroll = main {
            generateSequence(draft.parent) { it.parent }.filterIsInstance<NativelyScrollView>().first()
        }
        main {
            outside.isFocusable = false
            alternate.isFocusable = false
            draft.setText("retained draft")
        }

        tap(button("Scroll A"))
        await("History scrolled") { scroll.scrollY > 0 }
        val offset = main { scroll.scrollY }
        tap(button("Show B"))
        await("History hidden without input focus") {
            !draft.isShown && alternate.isShown && draft.rootView.findFocus() == null
        }
        tap(button("Show A"))
        await("History revealed in touch mode") { draft.isShown && draft.isInTouchMode }
        main {
            assertNull(draft.rootView.findFocus())
            assertEquals(offset, scroll.scrollY)
            assertEquals("retained draft", draft.text.toString())
        }

        tap(draft)
        await("The same draft still accepts explicit touch focus") { draft.hasFocus() }

        tap(button("Show B"))
        await("Draft hidden before keyboard selection") { !draft.isShown }
        val showHistory = button("Show A")
        val wasInTouchMode = main { showHistory.isInTouchMode }
        try {
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_DPAD_DOWN)
            await("Hardware keyboard focus mode") { !showHistory.isInTouchMode }
            assertTrue(main { showHistory.requestFocus() })
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_DPAD_CENTER)
            await("Keyboard activation reveals History") { draft.isShown }
            assertTrue(main { showHistory.hasFocus() })

            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_TAB)
            await("Tab advances native focus") {
                draft.rootView.findFocus()?.let { it !== showHistory } == true
            }
        } finally {
            if (wasInTouchMode) tap(showHistory)
        }
    }

    @Test
    fun retainedViewsAndKeyboard() {
        assumeTrue(Build.VERSION.SDK_INT >= 30)
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun button(title: String) = host.registry.values.filterIsInstance<Button>()
            .firstOrNull { it.text.toString() == title }
        fun field(hint: String) = host.registry.values.filterIsInstance<NativelyEditText>()
            .firstOrNull { it.hint.toString() == hint }
        fun press(title: String) {
            val target = main { button(title)!! }
            assertTrue(title, main { target.isShown })
            tap(target)
        }
        fun visibleIme(view: View) = view.rootWindowInsets?.isVisible(WindowInsets.Type.ime()) == true
        val accessibility = instrumentation.uiAutomation
        accessibility.serviceInfo = accessibility.serviceInfo.apply {
            flags = flags or android.accessibilityservice.AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }
        fun accessibilityLabels(): Set<String> {
            val labels = mutableSetOf<String>()
            fun read(node: android.view.accessibility.AccessibilityNodeInfo) {
                node.text?.let { labels.add(it.toString()) }
                node.contentDescription?.let { labels.add(it.toString()) }
                node.hintText?.let { labels.add(it.toString()) }
                for (i in 0 until node.childCount) node.getChild(i)?.let(::read)
            }
            accessibility.windows.mapNotNull { it.root }.forEach(::read)
            return labels
        }

        await("Dart content mounted") { field("A draft") != null && button("A taps: 0") != null }
        val alpha = main { field("A draft")!! }
        val beta = main { field("B draft")!! }
        val outside = main { field("Outside draft")!! }
        val alphaButton = main { button("A taps: 0")!! }
        val scroll = main {
            generateSequence(alpha.parent) { it.parent }.filterIsInstance<NativelyScrollView>().first()
        }
        val editorID = main { host.registry.entries.single { it.value === alpha }.key }
        val scrollID = main { host.registry.entries.single { it.value === scroll }.key }
        assertFalse(main { beta.isShown })

        press("A taps: 0")
        await("A State updated") { button("A taps: 1") === alphaButton }
        press("Request A focus")
        await("A software keyboard open") { alpha.hasFocus() && visibleIme(alpha) }
        instrumentation.sendStringSync("retained draft")
        await("Draft enters native field") { alpha.text.toString() == "retained draft" }
        main { alpha.setSelection(2, 7) }
        press("Scroll A")
        val expected = main { (95 * alpha.resources.displayMetrics.density).toInt() }
        await("Nonzero scroll with software keyboard") { kotlin.math.abs(scroll.scrollY - expected) <= 1 && visibleIme(alpha) }
        val offset = main { scroll.scrollY }

        press("Show B")
        await("A hidden, B visible and keyboard dismissed") {
            !alpha.isShown && beta.isShown && !alpha.hasFocus() && !visibleIme(beta)
        }
        var labels = accessibilityLabels()
        val deadline = SystemClock.uptimeMillis() + 6000
        while (labels.none { "B taps: 0" in it } && SystemClock.uptimeMillis() < deadline) {
            SystemClock.sleep(150)
            labels = accessibilityLabels()
        }
        assertTrue(labels.toString(), labels.any { "B taps: 0" in it })
        assertFalse(labels.toString(), labels.any { "A taps" in it || "A draft" in it || "retained draft" in it })
        press("Request A focus")
        SystemClock.sleep(350)
        assertFalse(main { alpha.hasFocus() || visibleIme(beta) })
        press("B taps: 0")
        await("Only the overlapping B target got the tap") { button("B taps: 1") != null }
        assertSame(alphaButton, main { button("A taps: 1") })

        press("Show A")
        await("A visible again") { alpha.isShown && !beta.isShown }
        main {
            assertSame(alpha, host.registry[editorID])
            assertSame(scroll, host.registry[scrollID])
            assertSame(alphaButton, button("A taps: 1"))
            assertEquals("retained draft", alpha.text.toString())
            assertEquals(2, alpha.selectionStart)
            assertEquals(7, alpha.selectionEnd)
            assertEquals(offset, scroll.scrollY)
            assertFalse(alpha.hasFocus())
            assertFalse(visibleIme(alpha))
        }
        android.util.Log.i("IndexedStackTest", "RETAINED editor=$editorID scroll=$scrollID offset=$offset selection=2..7")

        tap(outside)
        await("Outside editor keyboard open") { outside.hasFocus() && visibleIme(outside) }
        press("Hide all")
        await("Both branches hidden") { !alpha.isShown && !beta.isShown }
        press("Under taps: 0")
        await("Empty IndexedStack passes hits to a sibling behind it") { button("Under taps: 1") != null }
        SystemClock.sleep(350)
        assertTrue(main { outside.hasFocus() && visibleIme(outside) })
        val nullLabels = accessibilityLabels()
        assertTrue(nullLabels.toString(), nullLabels.any { "Outside draft" in it })
        assertFalse(nullLabels.toString(), nullLabels.any {
            "A taps" in it || "B taps" in it || "A draft" in it || "B draft" in it
        })
        android.util.Log.i("IndexedStackTest", "OUTSIDE stillFocused=true ime=true")
    }
}

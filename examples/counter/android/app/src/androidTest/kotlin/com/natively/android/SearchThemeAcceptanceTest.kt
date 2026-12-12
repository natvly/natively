package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.text.Selection
import android.view.ContextThemeWrapper
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.FrameLayout
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Mounted search-owner check; real Dart asynchronous publication is tested separately. */
class SearchThemeAcceptanceTest {
    @Test fun mountedThemeTransferRetainsResultsAndEditing() {
        val i = InstrumentationRegistry.getInstrumentation()
        val talkBack = InstrumentationRegistry.getArguments().getString("realIme")?.startsWith("talkback") == true
        val uiAutomation = if (talkBack) i.getUiAutomation(
            android.app.UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES) else i.uiAutomation
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        fun theme(dark: Boolean) = ContextThemeWrapper(activity, if (dark)
            com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        lateinit var viewport: NativelyViewGroup
        lateinit var search: NativelyAppBarSearch
        lateinit var bar: NativelyAppBar
        lateinit var result: TextView
        val events = mutableListOf<String>()
        i.runOnMainSync {
            viewport = NativelyViewGroup(theme(false))
            bar = NativelyAppBar.create(theme(false))
            bar.configure(0, "Documents", View.LAYOUT_DIRECTION_LTR)
            val width = activity.window.decorView.width
            bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            viewport.addView(bar, NativelyViewGroup.LayoutParams(0, 0, width, bar.measuredHeight))
            search = NativelyAppBarSearch(theme(false))
            search.apply(buildMap {
                put("hintText", NativelyValue.StringValue("Search documents"))
                InstrumentationRegistry.getArguments().getString("entry")?.let {
                    put("searchEntry", NativelyValue.StringValue(it))
                }
            })
            search.attach(bar, viewport)
            result = TextView(theme(false)).apply {
                text = "Annual report\nFinance · Updated today\n\nProduct roadmap\nPlanning · Updated yesterday"
                textSize = 20f; setPadding(40, 60, 40, 0)
            }
            search.attachResults(result)
            search.emit = { name, _ -> events.add(name) }
            (activity.window.decorView as ViewGroup).addView(viewport, ViewGroup.LayoutParams(-1, -1))
        }
        fun capture(name: String) {
            val bitmap = uiAutomation.takeScreenshot()
            java.io.File(i.targetContext.getExternalFilesDir(null), "search-theme-$name.png")
                .outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            bitmap.recycle()
        }
        try {
            SystemClock.sleep(500)
            // Real Gboard keys and candidates exercise native input independently of
            // the synthetic InputConnection cases below.
            val automation = uiAutomation
            automation.serviceInfo = automation.serviceInfo.apply {
                flags = flags or android.accessibilityservice.AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            }
            fun descendants(node: android.view.accessibility.AccessibilityNodeInfo?): List<android.view.accessibility.AccessibilityNodeInfo> {
                if (node == null) return emptyList()
                return listOf(node) + (0 until node.childCount).flatMap { descendants(node.getChild(it)) }
            }
            fun imeNodes() = automation.windows.filter {
                it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD
            }.flatMap { descendants(it.root) }
            fun tapIme(label: String) {
                val choices = imeNodes()
                val key = choices.firstOrNull { it.text?.toString() == label || it.contentDescription?.toString() == label }
                assertNotNull("IME target $label absent: ${choices.map { "${it.text}/${it.contentDescription}" }}", key)
                val bounds = android.graphics.Rect(); key!!.getBoundsInScreen(bounds)
                val screen = automation.takeScreenshot()
                val visible = bounds.left >= 0 && bounds.top >= 0 &&
                    bounds.right <= screen.width && bounds.bottom <= screen.height
                screen.recycle()
                assertTrue("IME target $label must be visible: $bounds", visible)
                val now = SystemClock.uptimeMillis()
                for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                    val event = android.view.MotionEvent.obtain(now, SystemClock.uptimeMillis(), action,
                        bounds.exactCenterX(), bounds.exactCenterY(), 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(automation.injectInputEvent(event, true)); event.recycle()
                    SystemClock.sleep(60)
                }
                SystemClock.sleep(150)
            }
            if (talkBack) {
                lateinit var enabledResult: android.widget.Button
                lateinit var disabledResult: android.widget.Button
                val clicks = mutableListOf<String>()
                i.runOnMainSync {
                    val results = android.widget.LinearLayout(theme(false)).apply {
                        orientation = android.widget.LinearLayout.VERTICAL
                        setPadding(40, 60, 40, 0)
                    }
                    enabledResult = android.widget.Button(theme(false)).apply {
                        text = "Annual report result"
                        setOnClickListener { clicks.add("annual") }
                    }
                    disabledResult = android.widget.Button(theme(false)).apply {
                        text = "Unavailable report result"; isEnabled = false
                    }
                    results.addView(enabledResult); results.addView(disabledResult)
                    search.attachResults(results)
                    search.searchView.show()
                    search.searchView.clearFocusAndHideKeyboard()
                }
                SystemClock.sleep(1500)
                fun focused(): String {
                    val node = automation.rootInActiveWindow?.findFocus(
                        android.view.accessibility.AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
                    return "${node?.text}/${node?.contentDescription}/${node?.isEnabled}"
                }
                val seen = mutableListOf<String>()
                val focusOnly = InstrumentationRegistry.getArguments().getString("realIme") == "talkbackfocus"
                if (focusOnly) {
                    for (target in listOf(enabledResult, disabledResult)) {
                        i.runOnMainSync {
                            assertTrue(target.performAccessibilityAction(
                                android.view.accessibility.AccessibilityNodeInfo.ACTION_ACCESSIBILITY_FOCUS, null))
                        }
                        SystemClock.sleep(600)
                        seen.add(focused())
                        capture("talkback-focus-${target.isEnabled}")
                    }
                } else repeat(8) {
                    seen.add(focused())
                    val command = automation.executeShellCommand("input swipe 400 1100 1400 1100 200")
                    android.os.ParcelFileDescriptor.AutoCloseInputStream(command).use { it.readBytes() }
                    SystemClock.sleep(700)
                }
                capture("talkback-traversal")
                android.util.Log.i("SEARCH_TALKBACK", "nodes=" + descendants(automation.rootInActiveWindow)
                    .map { "${it.text}/${it.contentDescription}/${it.isVisibleToUser}/${it.isEnabled}" })
                android.util.Log.i("SEARCH_TALKBACK", "traversal=$seen")
                assertTrue("${if (focusOnly) "Accessibility focus actions" else "Actual TalkBack swipes"} must reach an interactive result: $seen",
                    seen.any { it.startsWith("ANNUAL REPORT RESULT/") })
                assertTrue("Disabled result remains discoverable as disabled: $seen",
                    seen.any { it.startsWith("UNAVAILABLE REPORT RESULT/") && it.endsWith("/false") })
                capture("talkback-results")
                i.runOnMainSync {
                    (enabledResult.parent as ViewGroup).removeView(enabledResult)
                    enabledResult.isEnabled = false
                    enabledResult.setOnClickListener(null)
                    assertFalse(enabledResult.performClick())
                    assertTrue(clicks.isEmpty())
                    search.searchView.hide()
                }
                SystemClock.sleep(800)
                android.util.Log.i("SEARCH_TALKBACK", "closed focus=${focused()}")
                capture("talkback-closed")
                return
            }
            if (InstrumentationRegistry.getArguments().getString("realIme") == "back") {
                val ui = uiAutomation
                fun keyBack() {
                    i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                    SystemClock.sleep(700)
                }
                fun touch(action: Int, x: Float, y: Float, down: Long) {
                    val event = android.view.MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(ui.injectInputEvent(event, true))
                    event.recycle()
                }
                i.runOnMainSync { search.searchView.show() }
                SystemClock.sleep(1000)
                keyBack()
                i.runOnMainSync {
                    assertTrue("First system back dismisses the actual keyboard, not search", search.searchView.isShowing)
                    assertFalse(ViewCompat.getRootWindowInsets(search.searchView)?.isVisible(WindowInsetsCompat.Type.ime()) == true)
                }
                capture("system-back-keyboard-dismissed")
                val beforeCancel = events.count { it == "searchActivity" }
                val screen = ui.takeScreenshot()
                val y = screen.height * 0.55f
                screen.recycle()
                val down = SystemClock.uptimeMillis()
                touch(android.view.MotionEvent.ACTION_DOWN, 1f, y, down)
                for (x in listOf(40f, 90f, 160f, 240f)) {
                    SystemClock.sleep(60)
                    touch(android.view.MotionEvent.ACTION_MOVE, x, y, down)
                }
                capture("predictive-back-progress")
                // Returning to the edge before lifting exercises platform cancellation,
                // rather than directly invoking SearchView's back callbacks.
                for (x in listOf(160f, 90f, 20f, 1f)) {
                    SystemClock.sleep(60)
                    touch(android.view.MotionEvent.ACTION_MOVE, x, y, down)
                }
                touch(android.view.MotionEvent.ACTION_UP, 1f, y, down)
                SystemClock.sleep(650)
                i.runOnMainSync {
                    assertTrue("Cancelled edge back retains search", search.searchView.isShowing)
                    assertEquals(beforeCancel, events.count { it == "searchActivity" })
                }
                capture("predictive-back-cancelled")
                keyBack()
                i.runOnMainSync { assertFalse("Second system back dismisses search", search.searchView.isShowing) }
                capture("system-back-closed")
                for (duringClose in listOf(false, true)) {
                    i.runOnMainSync {
                        search.searchView.show()
                        if (duringClose) search.searchView.hide()
                        search.apply(search.properties, theme(duringClose))
                        val retired = search.searchView.editText
                        search.teardown()
                        val count = events.size
                        retired.setText("retired after teardown")
                        retired.onEditorAction(EditorInfo.IME_ACTION_SEARCH)
                        assertEquals(count, events.size)
                    }
                    SystemClock.sleep(700)
                }
                android.util.Log.i("SEARCH_REAL_BACK", "PASS keyboard system back; edge cancellation retained activity; system back closed; opening/closing reconstruction teardown retired events inert")
                return
            }
            i.runOnMainSync { search.searchView.show() }
            SystemClock.sleep(1200)
            assertTrue("Software IME must be visible", imeNodes().isNotEmpty())
            if (InstrumentationRegistry.getArguments().getString("realIme") == "japanese") {
                android.util.Log.i("SEARCH_REAL_IME", "Japanese keys=${imeNodes().mapNotNull { it.text ?: it.contentDescription }}")
                tapIme("か")
                capture("japanese-composing-light")
                i.runOnMainSync {
                    val editor = search.searchView.editText
                    val text = editor.text.toString()
                    assertEquals("か", text)
                    assertTrue("Actual Japanese keyboard must produce a composing span",
                        BaseInputConnection.getComposingSpanStart(editor.text) >= 0)
                    val selection = listOf(editor.selectionStart, editor.selectionEnd)
                    val edits = events.count { it == "edit" }
                    val activities = events.count { it == "searchActivity" }
                    search.apply(search.properties, theme(true))
                    assertEquals(text, search.searchView.editText.text.toString())
                    assertEquals(selection, listOf(search.searchView.editText.selectionStart,
                        search.searchView.editText.selectionEnd))
                    assertEquals(-1, BaseInputConnection.getComposingSpanStart(search.searchView.editText.text))
                    assertEquals(edits + 1, events.count { it == "edit" })
                    assertEquals(activities, events.count { it == "searchActivity" })
                }
                SystemClock.sleep(800)
                tapIme("か")
                android.util.Log.i("SEARCH_REAL_IME", "Japanese candidates=${imeNodes().mapNotNull { it.text ?: it.contentDescription }}")
                capture("japanese-restarted-dark")
                tapIme("化")
                i.runOnMainSync {
                    assertEquals("か化", search.searchView.editText.text.toString().trim())
                    assertEquals(-1, BaseInputConnection.getComposingSpanStart(search.searchView.editText.text))
                }
                capture("japanese-candidate-dark")
                android.util.Log.i("SEARCH_REAL_IME", "PASS actual Japanese composition restart retained か; new candidate 化 committed once")
                return
            }
            for (letter in listOf("h", "e", "l")) tapIme(letter)
            capture("real-ime-composing-light")
            i.runOnMainSync {
                val old = search.searchView
                val editor = old.editText
                assertEquals("hel", editor.text.toString())
                val wasComposing = BaseInputConnection.getComposingSpanStart(editor.text) >= 0
                val selection = listOf(editor.selectionStart, editor.selectionEnd)
                val before = events.count { it == "edit" }
                val activityCount = events.count { it == "searchActivity" }
                search.apply(search.properties, theme(true))
                assertNotSame(old, search.searchView)
                assertEquals("hel", search.searchView.editText.text.toString())
                assertEquals(selection, listOf(search.searchView.editText.selectionStart, search.searchView.editText.selectionEnd))
                assertEquals(-1, BaseInputConnection.getComposingSpanStart(search.searchView.editText.text))
                assertEquals(before + if (wasComposing) 1 else 0, events.count { it == "edit" })
                assertEquals(activityCount, events.count { it == "searchActivity" })
            }
            SystemClock.sleep(900)
            tapIme("l"); tapIme("o")
            capture("real-ime-restarted-dark")
            android.util.Log.i("SEARCH_REAL_IME", "candidates=${imeNodes().mapNotNull { it.text ?: it.contentDescription }}")
            tapIme("hello")
            i.runOnMainSync {
                assertEquals("hello", search.searchView.editText.text.toString().trim())
                assertEquals(-1, BaseInputConnection.getComposingSpanStart(search.searchView.editText.text))
                search.apply(search.properties, theme(false))
                assertEquals("hello", search.searchView.editText.text.toString().trim())
                search.searchView.editText.setText("")
            }
            SystemClock.sleep(700)
            capture("real-ime-committed-light")
            android.util.Log.i("SEARCH_REAL_IME", "PASS real keys hel; restarted input and candidate hello; selection/text retained; no synthetic activity pair")
            val toolbar = bar.toolbar
            for (state in listOf("closed", "editing", "keyboard-dismissed", "opening", "closing")) {
                i.runOnMainSync {
                    search.searchView.setVisible(false)
                    if (state != "closed") search.searchView.show()
                }
                if (state != "opening") SystemClock.sleep(650)
                i.runOnMainSync {
                    if (state != "closed") {
                        val editor = search.searchView.editText
                        editor.requestFocus()
                        val input = editor.onCreateInputConnection(EditorInfo())!!
                        input.setSelection(0, editor.length())
                        input.commitText("café report", 1)
                        input.setComposingRegion(5, editor.length())
                        Selection.setSelection(editor.text, 2, 5)
                        assertEquals(5, BaseInputConnection.getComposingSpanStart(editor.text))
                    }
                    if (state == "keyboard-dismissed") {
                        (activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as InputMethodManager)
                            .hideSoftInputFromWindow(search.searchView.windowToken, 0)
                    }
                    if (state == "closing") search.searchView.hide()
                }
                if (state == "keyboard-dismissed") SystemClock.sleep(500)
                for (dark in listOf(true, false)) {
                    i.runOnMainSync {
                        val old = search.searchView
                        val oldEditor = old.editText
                        val active = old.isShowing
                        val text = oldEditor.text.toString()
                        val selection = listOf(oldEditor.selectionStart, oldEditor.selectionEnd)
                        val beforeEdit = events.count { it == "edit" }
                        val composed = BaseInputConnection.getComposingSpanStart(oldEditor.text) >= 0
                        search.apply(search.properties, theme(dark))
                        assertNotSame(old, search.searchView)
                        assertEquals(active, search.searchView.isShowing)
                        assertEquals(text, search.searchView.editText.text.toString())
                        assertEquals(selection, listOf(search.searchView.editText.selectionStart,
                            search.searchView.editText.selectionEnd))
                        assertEquals(beforeEdit + if (composed) 1 else 0, events.count { it == "edit" })
                        assertEquals(-1, BaseInputConnection.getComposingSpanStart(search.searchView.editText.text))
                        assertSame(toolbar, bar.toolbar)
                        assertTrue(result.parent != null)
                        val count = events.size
                        oldEditor.setText("retired editor")
                        oldEditor.onEditorAction(EditorInfo.IME_ACTION_SEARCH)
                        assertEquals(count, events.size)
                        val reference = SearchView(ContextThemeWrapper(theme(dark),
                            activity.resources.getIdentifier("NativelyAppBarSearchTheme", "style", activity.packageName)))
                        assertEquals(reference.editText.textColors, search.searchView.editText.textColors)
                        android.util.Log.i("SEARCH_THEME_ACCEPTANCE", "state=$state dark=$dark text=$text selection=$selection active=$active edits=${events.count { it == "edit" }} activities=${events.count { it == "searchActivity" }}")
                    }
                    SystemClock.sleep(500)
                    if (state == "keyboard-dismissed") i.runOnMainSync {
                        assertFalse("Theme must not reopen dismissed keyboard", ViewCompat.getRootWindowInsets(search.searchView)
                            ?.isVisible(WindowInsetsCompat.Type.ime()) == true)
                    }
                    capture("$state-${if (dark) "dark" else "light"}")
                }
            }
        } finally {
            i.runOnMainSync {
                search.teardown()
                (viewport.parent as? ViewGroup)?.removeView(viewport)
            }
        }
    }
}

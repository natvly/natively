package com.natively.android

import android.content.Intent
import android.content.res.Configuration
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.appcompat.widget.Toolbar
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Equivalent public-MDC content and input; screenshots/video are visual evidence,
 * not a replacement for the actual TalkBack/full-Dart publication checks. */
class SearchMotionAcceptanceTest {
    @Test fun matchedNativeMotionAndEssentialInput() {
        val i = InstrumentationRegistry.getInstrumentation()
        val args = InstrumentationRegistry.getArguments()
        val reference = args.getString("reference") == "true"
        val dark = args.getString("dark") == "true"
        val scale = args.getString("scale")?.toFloat() ?: 1f
        val a = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val config = Configuration(a.resources.configuration).apply {
            fontScale = scale
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                (if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO)
        }
        val themed = ContextThemeWrapper(a.createConfigurationContext(config), if (dark)
            com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        val overlay = ContextThemeWrapper(themed, a.resources.getIdentifier(
            "NativelyAppBarSearchTheme", "style", a.packageName))
        lateinit var viewport: NativelyViewGroup
        lateinit var search: SearchView
        lateinit var entry: SearchBar
        lateinit var results: LinearLayout
        lateinit var annual: MaterialButton
        var owner: NativelyAppBarSearch? = null
        var clicked = 0
        var submitted = 0
        var submittedQuery = ""
        val label = "$reference-$dark-$scale"

        fun waitFor(label: String, condition: () -> Boolean) {
            val until = SystemClock.uptimeMillis() + 10000
            while (SystemClock.uptimeMillis() < until) {
                var ready = false
                i.runOnMainSync { ready = condition() }
                if (ready) return
                SystemClock.sleep(50)
            }
            throw AssertionError("Timeout $label")
        }
        fun capture(phase: String) {
            val b = i.uiAutomation.takeScreenshot()
            java.io.File(i.targetContext.getExternalFilesDir(null), "search-motion-$label-$phase.png")
                .outputStream().use { b.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            b.recycle()
            println("SEARCH_MOTION $label phase=$phase state=${search.currentTransitionState}")
        }
        fun touch(view: View) {
            val xy = IntArray(2)
            i.runOnMainSync { view.getLocationOnScreen(xy) }
            val now = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(now, SystemClock.uptimeMillis(), action,
                    xy[0] + view.width / 2f, xy[1] + view.height / 2f, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(i.uiAutomation.injectInputEvent(event, true)); event.recycle()
                SystemClock.sleep(60)
            }
        }
        i.runOnMainSync {
            viewport = NativelyViewGroup(themed).apply {
                setBackgroundColor(com.google.android.material.color.MaterialColors.getColor(this, com.google.android.material.R.attr.colorSurface))
            }
            val width = a.window.decorView.width
            // The route's structural placement uses the window's actual safe
            // inset; the modal SearchView continues to handle its own insets.
            val topInset = ViewCompat.getRootWindowInsets(a.window.decorView)
                ?.getInsets(WindowInsetsCompat.Type.systemBars())?.top
                ?: throw AssertionError("Missing window insets")
            results = LinearLayout(themed).apply { orientation = LinearLayout.VERTICAL }
            annual = MaterialButton(themed).apply {
                text = "Annual report result"
                setOnClickListener { clicked++ }
            }
            results.addView(annual)
            results.addView(MaterialButton(themed).apply { text = "Unavailable report result"; isEnabled = false })
            if (reference) {
                // XML's component-selected layout attributes, not Natively fitting.
                val rows = LinearLayout(themed).apply { orientation = LinearLayout.VERTICAL }
                rows.addView(MaterialToolbar(themed).apply { title = "Documents" }, LinearLayout.LayoutParams(-1, -2))
                val row = MaterialToolbar(overlay)
                entry = SearchBar(overlay).apply { hint = "Search documents" }
                val style = android.util.TypedValue()
                assertTrue(overlay.theme.resolveAttribute(com.google.android.material.R.attr.materialSearchBarStyle, style, true))
                val attributes = overlay.obtainStyledAttributes(style.resourceId, intArrayOf(
                    android.R.attr.layout_gravity, android.R.attr.layout_marginStart, android.R.attr.layout_marginEnd))
                val placement = Toolbar.LayoutParams(-1, -2)
                if (attributes.hasValue(0)) placement.gravity = attributes.getInt(0, placement.gravity)
                if (attributes.hasValue(1)) placement.marginStart = attributes.getDimensionPixelSize(1, 0)
                if (attributes.hasValue(2)) placement.marginEnd = attributes.getDimensionPixelSize(2, 0)
                attributes.recycle()
                row.addView(entry, placement); rows.addView(row, LinearLayout.LayoutParams(-1, -2))
                rows.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                viewport.addView(rows, NativelyViewGroup.LayoutParams(0, topInset, width, rows.measuredHeight))
                search = SearchView(overlay).apply {
                    hint = "Search documents"; setupWithSearchBar(entry)
                    addView(results, FrameLayout.LayoutParams(-1, -1))
                }
                search.editText.setOnEditorActionListener { _, action, _ ->
                    if (action == android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH) { submitted++; submittedQuery = search.editText.text.toString(); true } else false
                }
                // Application query synchronization is independent of MDC's
                // presentation; mirror the documented controller contract.
                search.editText.addTextChangedListener(object : android.text.TextWatcher {
                    override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                    override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                        entry.setText(s)
                    }
                    override fun afterTextChanged(s: android.text.Editable?) {}
                })
                viewport.addView(search, NativelyViewGroup.LayoutParams().apply { fillsPresentationBounds = true })
            } else {
                val bar = NativelyAppBar.create(themed)
                bar.configure(0, "Documents", View.LAYOUT_DIRECTION_LTR)
                owner = NativelyAppBarSearch(themed).also {
                    it.apply(mapOf("hintText" to NativelyValue.StringValue("Search documents")))
                    it.attach(bar, viewport); it.attachResults(results)
                    it.emit = { name, _ -> if (name == "submit") { submitted++; submittedQuery = search.editText.text.toString() } }
                }
                search = owner!!.searchView; entry = owner!!.searchBar
                bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                viewport.addView(bar, 0, NativelyViewGroup.LayoutParams(0, topInset, width, bar.measuredHeight))
            }
            (a.window.decorView as ViewGroup).addView(viewport, ViewGroup.LayoutParams(-1, -1))
        }
        try {
            i.uiAutomation.serviceInfo = i.uiAutomation.serviceInfo.apply {
                flags = flags or android.accessibilityservice.AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            }
            SystemClock.sleep(700); capture("idle")
            touch(entry)
            waitFor("shown") { search.currentTransitionState == SearchView.TransitionState.SHOWN }
            waitFor("software keyboard") { ViewCompat.getRootWindowInsets(search)?.isVisible(WindowInsetsCompat.Type.ime()) == true }
            i.uiAutomation.serviceInfo = i.uiAutomation.serviceInfo.apply {
                flags = flags or android.accessibilityservice.AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            }
            fun nodes(n: android.view.accessibility.AccessibilityNodeInfo?): List<android.view.accessibility.AccessibilityNodeInfo> =
                if (n == null) emptyList() else listOf(n) + (0 until n.childCount).flatMap { nodes(n.getChild(it)) }
            SystemClock.sleep(1000)
            capture("keyboard-before-input")
            for (letter in listOf("r", "e", "p", "o", "r", "t")) {
                val keys = i.uiAutomation.windows.filter {
                    it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD
                }.flatMap { nodes(it.root) }
                val key = keys.firstOrNull { it.text?.toString() == letter || it.contentDescription?.toString() == letter }
                assertNotNull("Actual IME key $letter: ${keys.map { it.text ?: it.contentDescription }}", key)
                val bounds = android.graphics.Rect(); key!!.getBoundsInScreen(bounds)
                val now = SystemClock.uptimeMillis()
                for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                    val event = MotionEvent.obtain(now, SystemClock.uptimeMillis(), action, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(i.uiAutomation.injectInputEvent(event, true)); event.recycle()
                    SystemClock.sleep(60)
                }
                SystemClock.sleep(150)
            }
            capture("after-key-input")
            println("SEARCH_INPUT actual=${search.editText.text}")
            waitFor("actual key editing") { search.editText.text.toString() == "report" }
            capture("editing")
            val imeKeys = i.uiAutomation.windows.filter {
                it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD
            }.flatMap { nodes(it.root) }
            val submitKey = imeKeys.firstOrNull {
                it.contentDescription?.toString()?.equals("Search", ignoreCase = true) == true ||
                    it.text?.toString()?.equals("Search", ignoreCase = true) == true
            }
            assertNotNull("Actual keyboard Search key: ${imeKeys.map { it.text ?: it.contentDescription }}", submitKey)
            val submitBounds = android.graphics.Rect()
            submitKey!!.getBoundsInScreen(submitBounds)
            val submitDown = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(submitDown, SystemClock.uptimeMillis(), action,
                    submitBounds.exactCenterX(), submitBounds.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(i.uiAutomation.injectInputEvent(event, true)); event.recycle()
                SystemClock.sleep(60)
            }
            waitFor("actual keyboard submission") { submitted == 1 }
            assertEquals("report", submittedQuery)
            assertEquals(1, submitted)
            i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            waitFor("keyboard dismissed") { ViewCompat.getRootWindowInsets(search)?.isVisible(WindowInsetsCompat.Type.ime()) != true }
            assertTrue(search.isShowing); SystemClock.sleep(700); capture("results")
            touch(annual); assertEquals(1, clicked)
            i.runOnMainSync {
                results.removeAllViews()
                results.addView(android.widget.TextView(themed).apply { text = "No documents found" })
            }
            SystemClock.sleep(200); capture("empty")
            i.runOnMainSync {
                results.removeAllViews(); results.addView(annual)
                assertSame(results, annual.parent)
            }
            i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            waitFor("native back closes search") { search.currentTransitionState == SearchView.TransitionState.HIDDEN }
            i.runOnMainSync { assertEquals("Closed query stays synchronized", "report", entry.text.toString()) }
            capture("closed")
            touch(entry)
            waitFor("reopened") { search.currentTransitionState == SearchView.TransitionState.SHOWN }
            i.runOnMainSync { search.hide() }
            SystemClock.sleep(90)
            i.runOnMainSync { search.show() }
            waitFor("interrupted close safely reopens") { search.currentTransitionState == SearchView.TransitionState.SHOWN }
            capture("reopened")
            i.runOnMainSync { search.hide() }
            waitFor("final closed") { search.currentTransitionState == SearchView.TransitionState.HIDDEN }
            waitFor("final keyboard dismissed") { ViewCompat.getRootWindowInsets(search)?.isVisible(WindowInsetsCompat.Type.ime()) != true }
            SystemClock.sleep(700); capture("final")
            println("SEARCH_MOTION PASS reference=$reference dark=$dark fontScale=$scale sdk=${android.os.Build.VERSION.SDK_INT} edits=report submits=$submitted activations=$clicked")
        } finally {
            i.runOnMainSync { owner?.teardown(); search.setModalForAccessibility(false); (viewport.parent as? ViewGroup)?.removeView(viewport) }
            a.finish()
        }
    }
}

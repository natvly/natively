package com.natively.android

import android.app.UiAutomation
import android.content.Intent
import android.os.SystemClock
import android.util.Log
import android.view.ContextThemeWrapper
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.FrameLayout
import android.widget.LinearLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.button.MaterialButton
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Same traversal protocol for the existing owner and an independent MDC pair.
 * The host driver supplies emulator touchscreen events for each SEARCH_A11Y step.
 */
class SearchAccessibilityAcceptanceTest {
    @Test fun matchedNativeTraversal() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val arguments = InstrumentationRegistry.getArguments()
        val reference = arguments.getString("reference") == "true"
        val entryKind = arguments.getString("entry") ?: "adaptive"
        val integrated = arguments.getString("placement") == "appBar"
        val standalone = entryKind == "icon" || entryKind == "none"
        val expectedEntryLabel = if (entryKind == "icon") "Search" else "Search documents"
        val shellInput = arguments.getString("driver") == "shell"
        // Diagnostic mode changes only traversal swipes; acquisition/activation
        // still use the host touchscreen driver in both comparisons.
        val automation = instrumentation.getUiAutomation(UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val theme = ContextThemeWrapper(activity, com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        val overlay = ContextThemeWrapper(theme, activity.resources.getIdentifier("NativelyAppBarSearchTheme", "style", activity.packageName))
        lateinit var viewport: NativelyViewGroup
        lateinit var searchView: SearchView
        lateinit var entry: View
        var owner: NativelyAppBarSearch? = null
        lateinit var results: LinearLayout
        lateinit var enabled: MaterialButton
        lateinit var disabled: MaterialButton
        var clicks = 0
        val priorAccessibility = mutableMapOf<View, Int>()

        instrumentation.runOnMainSync {
            viewport = NativelyViewGroup(theme)
            val bar = NativelyAppBar.create(theme)
            bar.configure(0, "Documents", View.LAYOUT_DIRECTION_LTR)
            val width = activity.window.decorView.width
            // This fixture is installed at the decor root, unlike a route's already
            // inset content slot. Keep its entry below the real system-bar region.
            val topInset = androidx.core.view.ViewCompat.getRootWindowInsets(activity.window.decorView)
                ?.getInsets(androidx.core.view.WindowInsetsCompat.Type.systemBars())?.top ?: 0
            bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            viewport.addView(bar, NativelyViewGroup.LayoutParams(0, topInset, width, bar.measuredHeight))
            results = LinearLayout(theme).apply { orientation = LinearLayout.VERTICAL; setPadding(40, 60, 40, 0) }
            enabled = MaterialButton(theme).apply {
                text = "Annual report result"
                setOnClickListener { clicks++ }
            }
            disabled = MaterialButton(theme).apply { text = "Unavailable report result"; isEnabled = false }
            results.addView(enabled); results.addView(disabled)
            if (reference) {
                val connected = SearchBar(overlay).apply { hint = "Search documents" }
                entry = connected
                searchView = SearchView(overlay).apply {
                    hint = "Search documents"
                    setupWithSearchBar(if (standalone) null else connected)
                    addView(results, FrameLayout.LayoutParams(-1, -1))
                }
                if (!standalone) bar.setSearchBar(connected, integrated)
                if (entryKind == "icon") {
                    bar.toolbar.menu.add("Search").apply {
                        icon = androidx.appcompat.content.res.AppCompatResources.getDrawable(
                            overlay, com.google.android.material.R.drawable.ic_search_black_24)
                        setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
                        setOnMenuItemClickListener { searchView.show(); true }
                    }
                }
                viewport.addView(searchView, NativelyViewGroup.LayoutParams().apply { fillsPresentationBounds = true })
            } else {
                owner = NativelyAppBarSearch(theme).also {
                    it.apply(buildMap {
                        put("hintText", NativelyValue.StringValue("Search documents"))
                        if (entryKind != "adaptive") put("searchEntry", NativelyValue.StringValue(entryKind))
                        if (integrated) put("searchPlacement", NativelyValue.StringValue("appBar"))
                    })
                    it.attach(bar, viewport)
                    it.attachResults(results)
                }
                entry = owner!!.searchBar
                searchView = owner!!.searchView
            }
            if (entryKind == "none") {
                bar.toolbar.navigationIcon = androidx.appcompat.content.res.AppCompatResources.getDrawable(
                    overlay, com.google.android.material.R.drawable.ic_search_black_24)
                bar.toolbar.navigationContentDescription = "Search documents"
                bar.toolbar.setNavigationOnClickListener {
                    if (reference) searchView.show() else owner!!.setActive(true)
                }
            }
            // Match keyboard-dismissed search in both mappings. Opening with the
            // IME is covered by the real-input acceptance fixture separately.
            searchView.setAutoShowKeyboard(false)
            // The fixture is the whole native screen, not a second accessible
            // screen over the owner's running Dart page.
            val decor = activity.window.decorView as ViewGroup
            for (index in 0 until decor.childCount) {
                val child = decor.getChildAt(index)
                priorAccessibility[child] = child.importantForAccessibility
                child.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            }
            bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
            bar.layoutParams = NativelyViewGroup.LayoutParams(0, topInset, width, bar.measuredHeight)
            decor.addView(viewport, ViewGroup.LayoutParams(-1, -1))
        }
        fun focus(): String {
            val node = automation.rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
            return "${node?.text}/${node?.contentDescription}/${node?.isEnabled}"
        }
        fun capture(name: String) {
            val bitmap = automation.takeScreenshot()
            java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "search-a11y-$reference-$name.png")
                .outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            bitmap.recycle()
        }
        fun gesture(kind: String) {
            Log.i("SEARCH_A11Y", "GESTURE $kind")
            if (shellInput && kind == "RIGHT") {
                val size = automation.takeScreenshot()
                val command = "input swipe ${size.width / 4} ${size.height / 3} ${size.width * 3 / 4} ${size.height / 3} 180"
                size.recycle()
                android.os.ParcelFileDescriptor.AutoCloseInputStream(automation.executeShellCommand(command)).use { it.readBytes() }
            }
            SystemClock.sleep(1400)
            Log.i("SEARCH_A11Y", "FOCUS ${focus()}")
        }
        try {
            SystemClock.sleep(1500)
            val location = IntArray(2)
            instrumentation.runOnMainSync {
                if (standalone) {
                    fun find(view: View): View? {
                        if (view.contentDescription?.toString() == expectedEntryLabel) return view
                        if (view is ViewGroup) for (index in 0 until view.childCount) {
                            find(view.getChildAt(index))?.let { return it }
                        }
                        return null
                    }
                    entry = requireNotNull(find(viewport)) { "Accessible native entry absent: $entryKind" }
                }
                entry.getLocationOnScreen(location)
            }
            gesture("EXPLORE ${location[0] + entry.width / 2} ${location[1] + entry.height / 2}")
            assertTrue("Native entry acquired by touch exploration: ${focus()}", focus().contains(expectedEntryLabel))
            gesture("DOUBLE_TAP")
            assertTrue("Native entry activates search", searchView.isShowing)
            val seen = mutableListOf(focus())
            repeat(8) { gesture("RIGHT"); seen.add(focus()) }
            Log.i("SEARCH_A11Y", "TRAVERSAL reference=$reference driver=${if (shellInput) "shell" else "touchscreen"} $seen")
            capture("traversal")
            assertTrue("Traversal must reach enabled result: $seen", seen.any { it.startsWith("Annual report result/", ignoreCase = true) })
            assertTrue("Traversal must expose disabled result: $seen", seen.any { it.startsWith("Unavailable report result/", ignoreCase = true) && it.endsWith("/false") })
            // Locate it again by traversal, rather than assigning accessibility focus.
            var attempts = 0
            while (!focus().startsWith("Annual report result/", ignoreCase = true) && attempts++ < 8) gesture("LEFT")
            assertTrue("Enabled result acquired by traversal", focus().startsWith("Annual report result/", ignoreCase = true))
            gesture("DOUBLE_TAP")
            instrumentation.runOnMainSync { assertEquals("One activation per TalkBack double tap", 1, clicks) }
            capture("activated")
            instrumentation.runOnMainSync {
                results.removeView(enabled)
                enabled.setOnClickListener(null)
                enabled.isEnabled = false
            }
            gesture("RIGHT")
            assertFalse("Removed focused result loses accessibility authority", focus().startsWith("Annual report result/", ignoreCase = true))
            instrumentation.runOnMainSync { searchView.hide() }
            SystemClock.sleep(1000)
            capture("closed")
            Log.i("SEARCH_A11Y", "RESTORED ${focus()} entry=${entry.isAccessibilityFocused}")
            assertFalse(searchView.isShowing)
            if (standalone) {
                // Independent MDC standalone SearchView returns focus to the page,
                // unlike a connected SearchBar. Require usable native traversal
                // back to the entry, rather than impose the connected anchor policy.
                assertFalse("Hidden results must not retain accessibility focus",
                    focus().contains("report result", ignoreCase = true))
                var entrySteps = 0
                while (!focus().contains(expectedEntryLabel) && entrySteps++ < 8) gesture("RIGHT")
                assertTrue("Page traversal must return to the standalone entry: ${focus()}",
                    focus().contains(expectedEntryLabel))
                gesture("DOUBLE_TAP")
                assertTrue("Restored traversal can reopen search", searchView.isShowing)
            } else {
                assertTrue("Dismissal restores connected native search entry focus", entry.isAccessibilityFocused)
            }
            Log.i("SEARCH_A11Y", "PASS reference=$reference entry=$entryKind integrated=$integrated traversal, disabled discovery, activation, focused removal, dismissal")
        } finally {
            instrumentation.runOnMainSync {
                owner?.teardown()
                searchView.setModalForAccessibility(false)
                (viewport.parent as? ViewGroup)?.removeView(viewport)
                priorAccessibility.forEach { (view, value) -> view.importantForAccessibility = value }
            }
            activity.finish()
        }
    }
}

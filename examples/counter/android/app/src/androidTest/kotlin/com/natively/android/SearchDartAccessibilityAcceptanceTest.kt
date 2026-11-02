package com.natively.android

import android.app.UiAutomation
import android.content.Intent
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Requires search_accessibility_acceptance.dart and the public touch driver. */
class SearchDartAccessibilityAcceptanceTest {
    @Test fun asynchronousFocusedResultRemoval() {
        val i = InstrumentationRegistry.getInstrumentation()
        val automation = i.getUiAutomation(UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))

        fun views(): List<View> {
            val found = mutableListOf<View>()
            fun visit(view: View) {
                found.add(view)
                if (view is ViewGroup) for (index in 0 until view.childCount) visit(view.getChildAt(index))
            }
            i.runOnMainSync { visit(activity.window.decorView) }
            return found
        }
        fun waitFor(label: String, predicate: () -> Boolean) {
            val until = SystemClock.uptimeMillis() + 12000
            while (SystemClock.uptimeMillis() < until) {
                if (predicate()) return
                SystemClock.sleep(60)
            }
            throw AssertionError("Timeout: $label")
        }
        fun focus(): String {
            val node = automation.rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
            return "${node?.text}/${node?.contentDescription}/${node?.isEnabled}"
        }
        fun gesture(kind: String) {
            Log.i("SEARCH_A11Y", "GESTURE $kind")
            SystemClock.sleep(1400)
            Log.i("SEARCH_A11Y", "FOCUS ${focus()}")
        }
        fun result(label: String) = views().filterIsInstance<TextView>().lastOrNull {
            it.isShown && it.text.toString().equals(label, ignoreCase = true)
        }
        fun acquire(label: String) {
            var attempts = 0
            while (!focus().startsWith("$label/", ignoreCase = true) && attempts++ < 12) gesture("RIGHT")
            assertTrue("Traversal reaches $label: ${focus()}", focus().startsWith("$label/", ignoreCase = true))
        }

        try {
            var owner: NativelyAppBarSearch? = null
            waitFor("Dart search mounted") {
                i.runOnMainSync { owner = NativelyAndroidHost.shared?.registry?.values?.filterIsInstance<NativelyAppBarSearch>()?.singleOrNull() }
                owner != null
            }
            val search = owner!!
            i.runOnMainSync { search.searchView.setAutoShowKeyboard(false) }
            val entry = search.searchBar
            val location = IntArray(2)
            i.runOnMainSync { entry.getLocationOnScreen(location) }
            gesture("EXPLORE ${location[0] + entry.width / 2} ${location[1] + entry.height / 2}")
            assertTrue("Entry acquired by exploration: ${focus()}", focus().contains("Search documents"))
            gesture("DOUBLE_TAP")
            waitFor("search shown") { search.searchView.currentTransitionState == SearchView.TransitionState.SHOWN }
            waitFor("Dart result") { result("Annual report result") != null }
            val obsolete = result("Annual report result")!!
            val retained = result("Retained report result")!!
            val resultsRoot = search.searchView.findViewById<ViewGroup>(com.google.android.material.R.id.open_search_view_content_container).getChildAt(0)
            val seen = mutableListOf<String>()
            repeat(8) { gesture("RIGHT"); seen.add(focus()) }
            assertTrue("Disabled result remains discoverable: $seen", seen.any {
                it.startsWith("Unavailable report result/", true) && it.endsWith("/false")
            })
            acquire("Annual report result")
            gesture("DOUBLE_TAP")
            waitFor("async removal and fresh publication") {
                result("Annual report result") == null && result("New report result") != null
            }
            assertFalse("Removed native row detached", obsolete.isAttachedToWindow)
            assertSame("Surviving keyed row identity", retained, result("Retained report result"))
            assertSame("Actual results root retained", resultsRoot,
                search.searchView.findViewById<ViewGroup>(com.google.android.material.R.id.open_search_view_content_container).getChildAt(0))
            gesture("RIGHT")
            assertFalse("Focused obsolete result loses authority", focus().startsWith("Annual report result/", true))
            acquire("Retained report result")
            gesture("DOUBLE_TAP")
            val image = automation.takeScreenshot()
            java.io.File(i.targetContext.getExternalFilesDir(null), "search-dart-a11y-published.png")
                .outputStream().use { image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            image.recycle()
            i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            waitFor("native search closed") { !search.searchView.isShowing }
            SystemClock.sleep(800)
            assertTrue("Dismissal restores native entry focus", entry.isAccessibilityFocused)
            assertSame("Closing does not dispose application results", resultsRoot,
                search.searchView.findViewById<ViewGroup>(com.google.android.material.R.id.open_search_view_content_container).getChildAt(0))
            Log.i("SEARCH_A11Y", "PASS full-Dart async focused removal, identity, disabled discovery, current activation, native dismissal")
        } finally {
            activity.finish()
        }
    }
}

package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Requires the separate search_lifecycle_acceptance.dart application fixture. */
class SearchDartLifecycleAcceptanceTest {
    @Test fun pageAndSheetRemovalThroughDart() {
        val i = InstrumentationRegistry.getInstrumentation()
        fun shell(command: String) {
            android.os.ParcelFileDescriptor.AutoCloseInputStream(i.uiAutomation.executeShellCommand(command)).use { it.readBytes() }
        }
        shell("cmd uimode night no")
        SystemClock.sleep(700)
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))

        fun allViews(): List<View> {
            val result = mutableListOf<View>()
            fun walk(view: View) {
                result.add(view)
                if (view is ViewGroup) for (index in 0 until view.childCount) walk(view.getChildAt(index))
            }
            i.runOnMainSync { android.view.inspector.WindowInspector.getGlobalWindowViews().forEach { walk(it) } }
            return result
        }
        fun find(text: String) = allViews().filterIsInstance<TextView>().lastOrNull {
            it.isShown && it.text.toString().equals(text, ignoreCase = true)
        }
        fun waitFor(label: String, predicate: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 12000
            while (SystemClock.uptimeMillis() < end) {
                if (predicate()) return
                SystemClock.sleep(60)
            }
            val capture = i.uiAutomation.takeScreenshot()
            java.io.File(i.targetContext.getExternalFilesDir(null), "search-lifecycle-failure.png")
                .outputStream().use { capture.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            capture.recycle()
            throw AssertionError("Timeout $label; visible=${allViews().filterIsInstance<TextView>().filter { it.isShown }.map { it.text }}")
        }
        fun tap(text: String) {
            waitFor(text) { find(text) != null }
            val bounds = Rect()
            fun node(): android.view.accessibility.AccessibilityNodeInfo? =
                i.uiAutomation.rootInActiveWindow?.findAccessibilityNodeInfosByText(text)?.lastOrNull {
                    it.isVisibleToUser && it.text?.toString()?.equals(text, ignoreCase = true) == true
                }
            waitFor("accessible window target $text") { node() != null }
            node()!!.getBoundsInScreen(bounds)
            assertTrue("On-screen hit target $text: $bounds", bounds.centerX() in 1 until activity.resources.displayMetrics.widthPixels && bounds.centerY() in 1 until activity.resources.displayMetrics.heightPixels)
            println("DART_SEARCH_TAP $text bounds=$bounds")
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(i.uiAutomation.injectInputEvent(event, true)); event.recycle()
                SystemClock.sleep(60)
            }
            SystemClock.sleep(200)
        }
        fun owners(): List<NativelyAppBarSearch> {
            var result = emptyList<NativelyAppBarSearch>()
            i.runOnMainSync { result = NativelyAndroidHost.shared!!.registry.values.filterIsInstance<NativelyAppBarSearch>() }
            return result
        }
        fun root(owner: NativelyAppBarSearch) = owner.searchView
            .findViewById<ViewGroup>(com.google.android.material.R.id.open_search_view_content_container).getChildAt(0)
        fun ime(owner: NativelyAppBarSearch): Boolean {
            var visible = false
            i.runOnMainSync {
                visible = ViewCompat.getRootWindowInsets(owner.searchView)
                    ?.isVisible(WindowInsetsCompat.Type.ime()) == true
                println("DART_SEARCH_IME visible=$visible focused=${owner.searchView.editText.hasFocus()} state=${owner.searchView.currentTransitionState}")
            }
            return visible
        }
        var dark = false
        fun changeNativeTheme() {
            dark = !dark
            shell("cmd uimode night ${if (dark) "yes" else "no"}")
        }
        var cases = 0
        val arguments = InstrumentationRegistry.getArguments()
        for (route in listOf("Open page", "Open sheet").filter { arguments.getString("route")?.let { selected -> selected == it } ?: true }) {
            for (mode in listOf("Remove owner", "Theme and remove", "Open theme remove", "Close theme remove").filter { arguments.getString("mode")?.let { selected -> selected == it } ?: true }) {
                tap(route)
                waitFor("search owner") { owners().size == 1 }
                val owner = owners().single()
                SystemClock.sleep(1000)
                if (mode == "Open theme remove") {
                    tap(mode)
                } else {
                    tap("Open search")
                    waitFor("shown") { owner.searchView.currentTransitionState == SearchView.TransitionState.SHOWN }
                    val retainedRoot = root(owner)
                    val retired = owner.searchView
                    // SHOWN precedes MDC's keyboard request. Acquire the actual
                    // IME before dismissing it; an early hidden snapshot is not
                    // evidence that the user dismissed a completed opening.
                    waitFor("native keyboard opened") { ime(owner) }
                    i.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                    waitFor("keyboard dismissed before theme") { !ime(owner) }
                    assertTrue("Back dismisses keyboard without closing search", owner.searchView.isShowing)
                    tap("Change theme")
                    changeNativeTheme()
                    waitFor("replacement") {
                        var replaced = false
                        i.runOnMainSync { replaced = owner.searchView !== retired }
                        replaced
                    }
                    // Construction and root transfer are one main-thread
                    // operation. A test-thread read can observe the new editor
                    // before that operation has attached its retained root.
                    i.runOnMainSync {
                        assertSame("Actual results root survives theme reconstruction", retainedRoot, root(owner))
                        assertFalse("Retired surface detached", retired.isAttachedToWindow)
                    }
                    SystemClock.sleep(700)
                    assertFalse("Theme replacement must not reopen dismissed keyboard", ime(owner))
                    // Current callbacks and Dart State still work on the actual results.
                    val annual = allViews().filterIsInstance<TextView>().last { it.isShown && it.text.toString().startsWith("Annual report clicks", true) }
                    val count = annual.text.toString().substringAfterLast(' ').toInt()
                    tap(annual.text.toString())
                    waitFor("current callback once") { find("Annual report clicks ${count + 1}") != null }
                    tap(mode)
                }
                waitFor("Dart route disposal") { owners().isEmpty() && find("Open page") != null }
                SystemClock.sleep(700)
                assertFalse("No orphan search surface", allViews().any { it is SearchView && it.isShown })
                assertFalse("No retained keyboard after page/sheet removal",
                    ViewCompat.getRootWindowInsets(activity.window.decorView)?.isVisible(WindowInsetsCompat.Type.ime()) == true)
                // Native search must no longer be a modal accessibility owner.
                assertFalse("Underlying page remains accessible", allViews().filterIsInstance<TextView>()
                    .filter { it.text.toString().equals("Open page", true) }.all {
                        it.importantForAccessibility == View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
                    })
                println("DART_SEARCH_LIFECYCLE passed route=$route mode=$mode registry=${owners().size}")
                cases++
            }
        }
        shell("cmd uimode night no")
        println("DART_SEARCH_LIFECYCLE $cases cases passed")
    }
}

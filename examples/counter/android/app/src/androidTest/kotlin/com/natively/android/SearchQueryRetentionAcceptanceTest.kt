package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import com.google.android.material.search.SearchView
import org.junit.Assert.*
import org.junit.Test

/** Full Dart query-builder fixture; native inspection supplements real input. */
class SearchQueryRetentionAcceptanceTest {
    @Test fun asyncCompositionRetainsAndDisposesThroughNativeDismissal() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val automation = instrumentation.uiAutomation
        automation.serviceInfo = automation.serviceInfo.apply {
            flags = flags or android.accessibilityservice.AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
        }
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))

        fun views(): List<View> {
            val result = mutableListOf<View>()
            fun walk(view: View) {
                result.add(view)
                if (view is ViewGroup) for (index in 0 until view.childCount) walk(view.getChildAt(index))
            }
            instrumentation.runOnMainSync {
                android.view.inspector.WindowInspector.getGlobalWindowViews().forEach { walk(it) }
            }
            return result
        }
        fun text(label: String) = views().filterIsInstance<TextView>().lastOrNull {
            it.isShown && it.text.toString().equals(label, ignoreCase = true)
        }
        fun waitFor(label: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 12000
            while (SystemClock.uptimeMillis() < end) {
                if (condition()) return
                SystemClock.sleep(40)
            }
            throw AssertionError("Timeout $label: ${views().filterIsInstance<TextView>().filter { it.isShown }.map { it.text }}")
        }
        fun tap(label: String) {
            fun target() = instrumentation.uiAutomation.rootInActiveWindow
                ?.findAccessibilityNodeInfosByText(label)?.lastOrNull {
                    it.isVisibleToUser && it.text?.toString()?.equals(label, ignoreCase = true) == true
                }
            waitFor("target $label") { target() != null }
            val bounds = Rect()
            target()!!.getBoundsInScreen(bounds)
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
            println("QUERY_TAP $label $bounds")
        }
        fun shell(command: String) {
            android.os.ParcelFileDescriptor.AutoCloseInputStream(instrumentation.uiAutomation.executeShellCommand(command))
                .use { it.readBytes() }
        }
        fun capture(name: String) {
            shell("screencap -p /data/local/tmp/query-retention-$name.png")
        }

        waitFor("fixture") { text("Open search") != null }
        val host = NativelyAndroidHost.shared!!
        val search = host.registry.values.filterIsInstance<NativelyAppBarSearch>().single()
        val root = search.resultsRoot as ViewGroup
        val rootId = host.registry.entries.single { it.value === root }.key
        fun descendants(): Set<Long> {
            var ids = emptySet<Long>()
            instrumentation.runOnMainSync {
                ids = host.registry.filterValues { view ->
                    var parent = view.parent
                    while (parent is View && parent !== root) parent = parent.parent
                    parent === root
                }.keys.toSet()
            }
            return ids
        }
        fun open(expected: String) {
            tap("Open search")
            waitFor(expected) { text(expected) != null && search.searchView.currentTransitionState == SearchView.TransitionState.SHOWN }
            assertSame(root, host.registry[rootId])
        }
        fun close() {
            // Native back owns keyboard dismissal and search dismissal. Observe
            // the keyboard state before choosing the second back action.
            shell("input keyevent KEYCODE_BACK")
            waitFor("keyboard dismissed") { !search.searchView.rootWindowInsets!!.isVisible(android.view.WindowInsets.Type.ime()) }
            if (search.searchView.currentTransitionState != SearchView.TransitionState.HIDDEN) shell("input keyevent KEYCODE_BACK")
            waitFor("native dismissal") { search.searchView.currentTransitionState == SearchView.TransitionState.HIDDEN && text("Open search") != null }
            // IME insets become hidden before its touch-receiving window leaves
            // the screen. Do not inject a lower-page tap into that native exit.
            waitFor("IME window removed") {
                automation.windows.none { it.type == android.view.accessibility.AccessibilityWindowInfo.TYPE_INPUT_METHOD }
            }
        }
        fun query(label: String, expected: String) {
            tap(label)
            waitFor("delivered query $expected") { search.searchView.editText.text.toString() == expected }
        }
        open("Report document 1")
        val retained = descendants()
        tap("Report document 1")
        capture("populated")
        close()
        query("Hidden Team query", "Team")
        tap("Inspect counts")
        waitFor("retained State") { text("Mounts 1 disposals 0 retain true") != null }
        assertEquals(retained, descendants())
        open("Team document 1")
        capture("latest-query")
        close()
        query("Error query", "error")
        open("Unable to load documents")
        capture("error")
        close()
        query("Empty query", "empty")
        open("No documents")
        capture("empty")
        close()
        query("Pending query", "pending")
        open("Loading documents")
        close()
        tap("Complete requests")
        query("Hidden Team query", "Team")
        open("Team document 1")
        close()
        query("Pending error query", "pending error")
        open("Loading documents")
        close()
        query("Hidden Team query", "Team")
        open("Team document 1")
        close()
        // The old failure completes after a new query's rows are displayed.
        tap("Complete requests")
        open("Team document 1")
        close()
        tap("Replace controller")
        open("Replacement document 1")
        close()
        val retired = descendants()
        tap("Toggle retention")
        tap("Inspect counts")
        waitFor("released State") { text("Mounts 1 disposals 1 retain false") != null && root.childCount == 0 }
        assertTrue(retired.none { host.registry.containsKey(it) })
        query("Pending query", "pending")
        open("Loading documents")
        assertTrue(descendants().intersect(retired).isEmpty())
        close()
        tap("Inspect counts")
        waitFor("default disposal") { text("Mounts 2 disposals 2 retain false") != null && root.childCount == 0 }
        tap("Complete requests")
        tap("Replace controller")
        open("Replacement document 1")
        close()
        tap("Inspect counts")
        waitFor("fresh reopening") { text("Mounts 3 disposals 3 retain false") != null && root.childCount == 0 }
        capture("disposed")
        tap("Toggle retention")
        open("Replacement document 1")
        close()
        val ownerIds = descendants() + rootId
        tap("Toggle owner")
        tap("Inspect counts")
        waitFor("retained owner disposal") {
            text("Mounts 4 disposals 4 retain true") != null &&
                ownerIds.none { host.registry.containsKey(it) } &&
                host.registry.values.none { it === search }
        }
        tap("Toggle owner")
        tap("Open search")
        waitFor("new owner usable") { text("Replacement document 1") != null }
        tap("Replacement document 1")
        println("QUERY_RETENTION root=$rootId retained-query=pass error=pass empty=pass replacement=pass default-disposal=pass")
    }
}

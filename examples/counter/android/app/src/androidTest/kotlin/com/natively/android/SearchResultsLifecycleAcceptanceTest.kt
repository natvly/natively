package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Runs the complete Dart search_results_lifecycle_acceptance.dart fixture. */
class SearchResultsLifecycleAcceptanceTest {
    @Test fun completedDismissalReleasesDescendantsAndReopensFresh() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))

        fun allViews(): List<View> {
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
        fun text(label: String) = allViews().filterIsInstance<TextView>().lastOrNull {
            it.isShown && it.text.toString().equals(label, ignoreCase = true)
        }
        fun capture(name: String) {
            val bitmap = instrumentation.uiAutomation.takeScreenshot()
            java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "results-lifecycle-$name.png")
                .outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            bitmap.recycle()
        }
        fun systemTheme(dark: Boolean) {
            android.os.ParcelFileDescriptor.AutoCloseInputStream(instrumentation.uiAutomation
                .executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}"))
                .use { it.readBytes() }
        }
        fun waitFor(label: String, predicate: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 12000
            while (SystemClock.uptimeMillis() < end) {
                if (predicate()) return
                SystemClock.sleep(60)
            }
            capture("failure")
            throw AssertionError("Timeout $label; visible=${allViews().filterIsInstance<TextView>().filter { it.isShown }.map { it.text }}")
        }
        fun tap(label: String) {
            fun target() = instrumentation.uiAutomation.rootInActiveWindow
                ?.findAccessibilityNodeInfosByText(label)?.lastOrNull {
                    it.isVisibleToUser && it.text?.toString()?.equals(label, ignoreCase = true) == true
                }
            waitFor("accessible target $label") { target() != null }
            val bounds = Rect()
            target()!!.getBoundsInScreen(bounds)
            assertTrue("On-screen target $label: $bounds", bounds.centerY() in 1 until activity.resources.displayMetrics.heightPixels)
            println("RESULTS_LIFETIME_TAP $label $bounds")
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
        }
        waitFor("Dart fixture") { text("Inspect lifetimes") != null }
        val host = NativelyAndroidHost.shared!!
        lateinit var search: NativelyAppBarSearch
        lateinit var root: ViewGroup
        var rootId = 0L
        instrumentation.runOnMainSync {
            search = host.registry.values.filterIsInstance<NativelyAppBarSearch>().single()
            root = search.resultsRoot as ViewGroup
            rootId = host.registry.entries.single { it.value === root }.key
        }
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
        fun verifyReleased(retired: Set<Long>) {
            instrumentation.runOnMainSync {
                assertSame(root, host.registry[rootId])
                assertTrue(host.registry.values.any { it === search })
                assertTrue("Retired descendants removed from registry: $retired", retired.none { host.registry.containsKey(it) })
                assertEquals("Retained results root is empty", 0, root.childCount)
                println("RESULTS_LIFETIME_RELEASE root=$rootId deleted=$retired")
            }
        }
        var previous = emptySet<Long>()
        for (generation in 1..3) {
            tap("Open search")
            waitFor("shown generation $generation") {
                search.searchView.currentTransitionState == SearchView.TransitionState.SHOWN && text("Results generation $generation") != null
            }
            val initial = descendants()
            assertTrue(initial.isNotEmpty())
            assertTrue("Fresh descendant identities", initial.intersect(previous).isEmpty())
            if (generation == 1) {
                instrumentation.runOnMainSync { search.searchView.editText.requestFocus() }
                android.os.ParcelFileDescriptor.AutoCloseInputStream(instrumentation.uiAutomation.executeShellCommand("input text report"))
                    .use { it.readBytes() }
                // Shell key events use the selected IME language. Assert the actual
                // editing value, rather than assuming a Latin keyboard layout.
                waitFor("query results") {
                    val query = search.searchView.editText.text.toString()
                    query.isNotEmpty() && text("Report $query clicks 0") != null
                }
                val query = search.searchView.editText.text.toString()
                println("RESULTS_LIFETIME_QUERY $query")
                tap("Report $query clicks 0")
                waitFor("current callback once") { text("Report $query clicks 1") != null }
            }
            if (generation == 2) {
                val retiredEditor = search.searchView
                val dark = activity.resources.configuration.uiMode and
                    android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
                    android.content.res.Configuration.UI_MODE_NIGHT_YES
                systemTheme(!dark)
                waitFor("theme reconstruction") { search.searchView !== retiredEditor && text("Results generation 2") != null }
                assertFalse(retiredEditor.isAttachedToWindow)
                assertSame(root, search.resultsRoot)
            }
            capture("generation-$generation")
            previous = descendants()
            tap("Close search")
            waitFor("completed native dismissal") {
                search.searchView.currentTransitionState == SearchView.TransitionState.HIDDEN && text("Inspect lifetimes") != null
            }
            tap("Inspect lifetimes")
            waitFor("Dart disposal $generation") { text("Mounted $generation disposed $generation listeners 0") != null }
            verifyReleased(previous)
            capture("released-$generation")
            val hiddenEditor = search.searchView
            val dark = activity.resources.configuration.uiMode and
                android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
                android.content.res.Configuration.UI_MODE_NIGHT_YES
            systemTheme(!dark)
            waitFor("hidden native theme replacement stays unmounted") {
                search.searchView !== hiddenEditor && text("Mounted $generation disposed $generation listeners 0") != null
            }
            verifyReleased(previous)
        }
        val reversingView = search.searchView
        val sawOpening = java.util.concurrent.atomic.AtomicBoolean(false)
        val completedReversal = java.util.concurrent.atomic.AtomicBoolean(false)
        val reversalListener = SearchView.TransitionListener { _, _, state ->
            if (state == SearchView.TransitionState.SHOWING) sawOpening.set(true)
            if (sawOpening.get() && state == SearchView.TransitionState.HIDDEN) completedReversal.set(true)
        }
        instrumentation.runOnMainSync { reversingView.addTransitionListener(reversalListener) }
        tap("Reverse opening")
        waitFor("observed opening then completed native dismissal") {
            sawOpening.get() && completedReversal.get() && text("Inspect lifetimes") != null
        }
        instrumentation.runOnMainSync { reversingView.removeTransitionListener(reversalListener) }
        tap("Inspect lifetimes")
        waitFor("reversed lifetime disposed") { text("Mounted 4 disposed 4 listeners 0") != null }
        verifyReleased(previous)
        tap("Open search")
        waitFor("usable after interruption") {
            search.searchView.currentTransitionState == SearchView.TransitionState.SHOWN &&
                text("Results generation 5") != null
        }
        capture("usable-reopen")
        val fifth = descendants()
        tap("Close and reopen")
        waitFor("rapid completed close and fresh reopen") { text("Results generation 6") != null }
        val sixth = descendants()
        assertTrue("Old descendants do not survive rapid reopening", fifth.intersect(sixth).isEmpty())
        assertTrue("Old IDs removed", fifth.none { host.registry.containsKey(it) })
        val retainedEditor = search.searchView
        val retainedEnvelope = root.getChildAt(0)
        val retainedGeneration = text("Results generation 6")
        val retainedDisabled = text("Unavailable document")
        tap("Replace controller")
        waitFor("same results after controller replacement") { text("Results generation 6") != null }
        assertSame(retainedEditor, search.searchView)
        assertSame(retainedEnvelope, root.getChildAt(0))
        assertSame(retainedGeneration, text("Results generation 6"))
        assertSame(retainedDisabled, text("Unavailable document"))
        // The fixture deliberately removes its async Report row while loading;
        // that row is not part of the retained-identity assertion.
        waitFor("replacement controller async results") {
            text("Report ${search.searchView.editText.text} clicks 1") != null
        }
        val finalDescendants = descendants()
        tap("Close search")
        waitFor("final completed native dismissal") {
            search.searchView.currentTransitionState == SearchView.TransitionState.HIDDEN && text("Inspect lifetimes") != null
        }
        tap("Inspect lifetimes")
        waitFor("all six results lifetimes disposed") { text("Mounted 6 disposed 6 listeners 0") != null }
        verifyReleased(finalDescendants)
        capture("rapid-reopen-released")
        println("RESULTS_LIFETIME complete root=$rootId normal=3 reversed=1 rapid=1 controllerReplaced=1 disposed=6")
    }
}

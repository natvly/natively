package com.natively.android

import android.content.Intent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import androidx.core.view.ViewCompat
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.bottomsheet.BottomSheetDragHandleView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class SheetOptionsRuntimeTest {
    @Test fun publicEntryPointsPreserveDefaultsOptionsEditingAndTypedResults() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetOptions") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val automation = instrumentation.uiAutomation
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        fun descendants(view: View): Sequence<View> = sequence {
            yield(view)
            if (view is ViewGroup) for (i in 0 until view.childCount) yieldAll(descendants(view.getChildAt(i)))
        }
        fun await(message: String, predicate: () -> Boolean) {
            val deadline = android.os.SystemClock.uptimeMillis() + 15000
            while (android.os.SystemClock.uptimeMillis() < deadline) {
                var ready = false
                instrumentation.runOnMainSync { ready = predicate() }
                if (ready) return
                Thread.sleep(40)
            }
            var observed = ""
            instrumentation.runOnMainSync { observed = host.registry.values.asSequence().flatMap { descendants(it) }.filterIsInstance<TextView>().joinToString(" | ") { it.text.toString() } }
            fail("$message: $observed")
        }
        fun button(text: String) = host.registry.values.filterIsInstance<Button>().single { it.text.toString() == text }
        fun sheet() = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
            .filterIsInstance<NativelySheetFragment>().single()
        fun idle(count: Int) = host.pageNavigators.values.singleOrNull()?.let { it.isIdle && it.committedRouteCount == count } == true
        try {
            await("home") { idle(1) }
            var completions = 0
            for (label in listOf("Routed default", "Imperative default", "Routed configured", "Imperative configured")) {
                instrumentation.runOnMainSync { button(label).performClick() }
                await("$label committed") { idle(2) }
                val wrapper = sheet()
                val dialog = wrapper.requireDialog() as BottomSheetDialog
                val behavior = dialog.behavior
                if (label.endsWith("default")) {
                    instrumentation.runOnMainSync {
                        val stock = BottomSheetDialog(activity)
                        assertEquals(stock.behavior.isFitToContents, behavior.isFitToContents)
                        assertEquals(stock.behavior.peekHeight, behavior.peekHeight)
                        assertEquals(stock.behavior.skipCollapsed, behavior.skipCollapsed)
                        assertEquals(stock.behavior.isHideable, behavior.isHideable)
                        assertEquals(stock.behavior.isDraggable, behavior.isDraggable)
                        assertEquals(stock.behavior.maxWidth, behavior.maxWidth)
                        assertEquals(stock.behavior.maxHeight, behavior.maxHeight)
                        assertFalse(descendants(wrapper.requireView()).any { it is BottomSheetDragHandleView })
                    }
                } else {
                    await("configured half state") { behavior.state == BottomSheetBehavior.STATE_HALF_EXPANDED }
                    instrumentation.runOnMainSync {
                        val density = activity.resources.displayMetrics.density
                        assertFalse(behavior.isFitToContents)
                        assertEquals(.6f, behavior.halfExpandedRatio, .0001f)
                        assertEquals(kotlin.math.round(140 * density).toInt(), behavior.peekHeight)
                        assertEquals(kotlin.math.round(360 * density).toInt(), behavior.maxWidth)
                        assertEquals(kotlin.math.round(700 * density).toInt(), behavior.maxHeight)
                        val surface = dialog.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)!!
                        assertEquals("Configured sheet", ViewCompat.getAccessibilityPaneTitle(surface).toString())
                        assertTrue(descendants(wrapper.requireView()).filterIsInstance<BottomSheetDragHandleView>().single().height > 0)
                    }
                }
                if (label.endsWith("configured")) {
                    var outsideX = 0f
                    var outsideY = 0f
                    instrumentation.runOnMainSync {
                        val surface = dialog.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)!!
                        val rect = android.graphics.Rect()
                        assertTrue(surface.getGlobalVisibleRect(rect))
                        outsideX = rect.exactCenterX()
                        outsideY = rect.top / 2f
                        assertTrue(outsideY > dialog.window!!.decorView.rootWindowInsets.systemWindowInsetTop)
                    }
                    val down = android.os.SystemClock.uptimeMillis()
                    instrumentation.sendPointerSync(android.view.MotionEvent.obtain(down, down,
                        android.view.MotionEvent.ACTION_DOWN, outsideX, outsideY, 0))
                    instrumentation.sendPointerSync(android.view.MotionEvent.obtain(down, down + 20,
                        android.view.MotionEvent.ACTION_UP, outsideX, outsideY, 0))
                    Thread.sleep(350)
                    instrumentation.runOnMainSync {
                        assertTrue("outside dismissal explicitly disabled", dialog.isShowing)
                        val handle = descendants(wrapper.requireView()).filterIsInstance<BottomSheetDragHandleView>().single()
                        assertTrue("native accessible resize", handle.performAccessibilityAction(
                            android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK, null))
                    }
                    await("native accessible resize") {
                        behavior.state == BottomSheetBehavior.STATE_EXPANDED || behavior.state == BottomSheetBehavior.STATE_COLLAPSED
                    }
                    // Material's next action depends on the preceding stable
                    // state. Follow its accessible cycle, never force a state.
                    repeat(2) {
                        if (behavior.state != BottomSheetBehavior.STATE_EXPANDED) {
                            val previous = behavior.state
                            instrumentation.runOnMainSync {
                                descendants(wrapper.requireView()).filterIsInstance<BottomSheetDragHandleView>().single()
                                    .performAccessibilityAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK, null)
                            }
                            await("next native accessible state") {
                                behavior.state != previous && behavior.state in listOf(BottomSheetBehavior.STATE_COLLAPSED,
                                    BottomSheetBehavior.STATE_HALF_EXPANDED, BottomSheetBehavior.STATE_EXPANDED)
                            }
                        }
                    }
                    assertEquals(BottomSheetBehavior.STATE_EXPANDED, behavior.state)
                }
                val selectedState = behavior.state
                var editor: NativelyEditText? = null
                instrumentation.runOnMainSync {
                    editor = host.registry.values.filterIsInstance<NativelyEditText>().single()
                    editor!!.setText("native retained")
                    editor!!.setSelection(4)
                }
                if (label.endsWith("configured")) {
                    instrumentation.runOnMainSync {
                        editor!!.requestFocus()
                        val ime = activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager
                        ime.showSoftInput(editor, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
                    }
                    await("configured keyboard visible") {
                        ViewCompat.getRootWindowInsets(dialog.window!!.decorView)?.isVisible(androidx.core.view.WindowInsetsCompat.Type.ime()) == true
                    }
                    instrumentation.runOnMainSync { editor!!.setSelection(4) }
                }
                Thread.sleep(200)
                instrumentation.runOnMainSync {
                    assertTrue("$label rebuild click", button("Rebuild content").performClick())
                }
                await("content rebuild") {
                    host.registry.values.asSequence().flatMap { descendants(it) }.filterIsInstance<TextView>().any { it.text.toString() == "Sheet content rebuilds: 1" }
                }
                instrumentation.runOnMainSync {
                    assertSame(editor, host.registry.values.filterIsInstance<NativelyEditText>().single())
                    assertEquals("native retained", editor!!.text.toString())
                    assertEquals(4, editor!!.selectionStart)
                    if (label.endsWith("configured")) assertEquals(selectedState, behavior.state)
                }
                if (label.endsWith("configured")) {
                    instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                    await("Back hides keyboard and keeps sheet") {
                        idle(2) && ViewCompat.getRootWindowInsets(dialog.window!!.decorView)?.isVisible(androidx.core.view.WindowInsetsCompat.Type.ime()) == false
                    }
                }
                instrumentation.runOnMainSync { button("Return 42").performClick() }
                completions++
                await("typed completion $completions") {
                    idle(1) && host.registry.values.asSequence().flatMap { descendants(it) }.filterIsInstance<TextView>()
                        .any { it.text.toString() == "Completed: $completions result: 42" }
                }
            }
            instrumentation.runOnMainSync { button("Imperative configured").performClick() }
            await("native dismissal committed") { idle(2) }
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            await("native null result exactly once") {
                idle(1) && host.registry.values.asSequence().flatMap { descendants(it) }.filterIsInstance<TextView>().any { it.text.toString() == "Completed: 5 result: null" }
            }
            instrumentation.runOnMainSync { button("Ordinary page").performClick() }
            await("ordinary page") { idle(2) }
            instrumentation.runOnMainSync { button("Return 42").performClick() }
            await("ordinary page result") {
                idle(1) && host.registry.values.asSequence().flatMap { descendants(it) }.filterIsInstance<TextView>().any { it.text.toString() == "Completed: 6 result: 42" }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }
}

package com.natively.android

import android.content.Intent
import android.view.Choreographer
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import com.natively.counter.NavigationRuntimeProbeActivity
import org.junit.Assert.*
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class NavigationRuntimeProbeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    @Test fun fragmentPreparationUsesOrdinaryDartPipeline() = run(false)
    @Test fun sheetPreparationUsesOrdinaryDartPipeline() = run(true)
    @Test fun preparedPagePredictiveCancellationAndCommit() = fragmentBack(false)
    @Test fun preparedModalPredictiveCancellationAndCommit() = fragmentBack(true)
    // Build with navigation_input_acceptance_main.dart for the two input-fixture tests.
    @Test fun preparedSheetRetainsDartBackedEditing() {
        org.junit.Assume.assumeTrue("Requires the input Dart entrypoint and explicit test argument",
            InstrumentationRegistry.getArguments().getString("navigationInput") == "true")
        checkDartBackedEditing()
    }
    @Test fun expandedSheetInsetsAreRouteLocal() {
        org.junit.Assume.assumeTrue("Requires the input Dart entrypoint and explicit test argument",
            InstrumentationRegistry.getArguments().getString("navigationInput") == "true")
        run(true, input = true) { probe ->
            val host = NativelyAndroidHost.shared
            val sheet = probe.sheet!!
            try { for (rotation in listOf(0, 1)) {
            assertTrue(instrumentation.uiAutomation.setRotation(rotation))
            frames(45)
            instrumentation.runOnMainSync {
                sheet.behavior.state = com.google.android.material.bottomsheet.BottomSheetBehavior.STATE_EXPANDED
            }
            frames(45)
            instrumentation.runOnMainSync {
                val viewport = host.rootView!!
                val window = viewport.rootView
                val point = IntArray(2)
                val windowPoint = IntArray(2)
                viewport.getLocationOnScreen(point)
                window.getLocationOnScreen(windowPoint)
                val bars = window.rootWindowInsets.getInsets(android.view.WindowInsets.Type.systemBars())
                val viewportBottom = point[1] + viewport.height
                // Only a fully contained, settled viewport supports this edge-overlap oracle.
                // A collapsed sheet can extend below the window; that clipping is not an inset.
                assertTrue("Expanded viewport must fit within the window for this oracle",
                    point[1] >= windowPoint[1] && viewportBottom <= windowPoint[1] + window.height)
                val unobscuredBottom = windowPoint[1] + window.height - bars.bottom
                val overlap = maxOf(0, viewportBottom - unobscuredBottom).coerceAtMost(viewport.height)
                android.util.Log.i("NAVIGATION_RUNTIME", "route bottom=$viewportBottom window bottom=${windowPoint[1] + window.height} bars=${bars.bottom} overlap=$overlap reported=${host.lastEnvironmentSnapshot!!.viewPaddingBottom * host.density}")
                assertEquals("Insets must describe route-local overlap, not full window padding",
                    overlap.toDouble(), host.lastEnvironmentSnapshot!!.viewPaddingBottom * host.density, 1.0)
            }
            } } finally { instrumentation.uiAutomation.setRotation(-2) }
        }
    }
    private fun checkDartBackedEditing() = run(true, input = true) { probe ->
        val host = NativelyAndroidHost.shared
        val editor = host.registry.values.filterIsInstance<NativelyEditText>().first()
        val sheet = probe.sheet!!
        frames(30)
        instrumentation.runOnMainSync {
            editor.requestFocus()
            editor.setText("route input")
            editor.setSelection(2, 5)
            (probe.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager)
                .showSoftInput(editor, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT)
        }
        frames(60)
        assertTrue("Real sheet IME", editor.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()))
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        frames(45)
        assertFalse(editor.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()))
        assertEquals(0, sheet.invocations)
        gesture(editor.rootView, cancel = true)
        frames(30)
        assertEquals(1, sheet.cancellations)
        assertEquals(0, sheet.dismissals)
        assertTrue(host.registry.values.any { it === editor })
        assertTrue(editor.hasFocus())
        assertEquals("route input", editor.text.toString())
        assertEquals(2, editor.selectionStart)
        assertEquals(5, editor.selectionEnd)
    }
    private fun fragmentBack(modal: Boolean) = run(false, modal) { probe ->
        frames(30)
        val fragment = probe.supportFragmentManager.findFragmentByTag("runtime-page")!!
        val view = fragment.requireView()
        val root = NativelyAndroidHost.shared.registry[NativelyAndroidHost.shared.mountedContentRoot]!!
        val button = NativelyAndroidHost.shared.registry[2L]!!
        gesture(view.rootView, cancel = true)
        frames(30)
        assertTrue(probe.fragmentStarts > 0)
        assertTrue(probe.fragmentProgresses > 0)
        assertEquals(1, probe.fragmentCancels)
        assertEquals(0, probe.fragmentCommits)
        assertEquals(1, probe.supportFragmentManager.backStackEntryCount)
        assertSame(view, fragment.requireView())
        assertSame(root, NativelyAndroidHost.shared.registry[NativelyAndroidHost.shared.mountedContentRoot])
        assertSame(button, NativelyAndroidHost.shared.registry[2L])
        gesture(view.rootView, cancel = false)
        frames(45)
        assertEquals(1, probe.fragmentCommits)
        assertEquals(0, probe.supportFragmentManager.backStackEntryCount)
    }
    @Test fun preparedSheetPredictiveCancellationAndCommit() = run(true) { probe ->
        val sheet = probe.sheet!!
        val root = NativelyAndroidHost.shared.registry[NativelyAndroidHost.shared.mountedContentRoot]!!
        val button = NativelyAndroidHost.shared.registry[2L]!!
        frames(30)
        gesture(sheet.requireView().rootView, cancel = true)
        frames(30)
        assertEquals(1, sheet.starts)
        assertTrue(sheet.progresses > 0)
        assertEquals(1, sheet.cancellations)
        assertEquals(0, sheet.invocations)
        assertEquals(0, sheet.dismissals)
        assertSame(root, NativelyAndroidHost.shared.registry[NativelyAndroidHost.shared.mountedContentRoot])
        assertSame(button, NativelyAndroidHost.shared.registry[2L])
        assertTrue(sheet.requireDialog().isShowing)
        gesture(sheet.requireView().rootView, cancel = false)
        frames(45)
        assertEquals(2, sheet.starts)
        assertEquals(1, sheet.invocations)
        assertEquals(1, sheet.dismissals)
    }
    @Test fun viewportInsetsIntersectAllEdgesAfterRotation() = run(false) { _ ->
        try {
            for (rotation in listOf(0, 1)) {
                assertTrue(instrumentation.uiAutomation.setRotation(rotation))
                frames(45)
                instrumentation.runOnMainSync {
                    val host = NativelyAndroidHost.shared
                    val view = host.rootView!!
                    val window = view.rootView
                    assertEquals("Physical window rotation", rotation == 1, window.width > window.height)
                    val saved = host.currentWindowInsets
                    val old = android.graphics.Rect(view.left, view.top, view.right, view.bottom)
                    // layout() uses parent coordinates; the oracle uses window coordinates.
                    // A non-edge-to-edge Activity's content parent starts below the status bar.
                    val parentPoint = IntArray(2)
                    val windowPoint = IntArray(2)
                    (view.parent as android.view.View).getLocationOnScreen(parentPoint)
                    window.getLocationOnScreen(windowPoint)
                    val originX = parentPoint[0] - windowPoint[0]
                    val originY = parentPoint[1] - windowPoint[1]
                    val physical = android.graphics.Insets.of(100, 200, 300, 400)
                    val synthetic = android.view.WindowInsets.Builder()
                        .setInsets(android.view.WindowInsets.Type.systemBars(), physical)
                        .setInsets(android.view.WindowInsets.Type.ime(), android.graphics.Insets.of(0, 0, 0, 500))
                        .setInsets(android.view.WindowInsets.Type.systemGestures(), physical).build()
                    try {
                        view.layout(10 - originX, 20 - originY,
                            window.width - 30 - originX, window.height - 40 - originY)
                        host.onWindowInsetsChanged(synthetic)
                        val partial = host.sampleEnvironment()
                        val d = host.density.toDouble()
                        assertEquals(90.0, partial.viewPaddingLeft * d, 0.01)
                        assertEquals(180.0, partial.viewPaddingTop * d, 0.01)
                        assertEquals(270.0, partial.viewPaddingRight * d, 0.01)
                        assertEquals(360.0, partial.viewPaddingBottom * d, 0.01)
                        assertEquals(460.0, partial.viewInsetsBottom * d, 0.01)
                        assertEquals(90.0, partial.systemGestureInsetsLeft * d, 0.01)
                        assertEquals(0.0, partial.paddingBottom, 0.01)
                        view.layout(100 - originX, 200 - originY,
                            window.width - 300 - originX, window.height - 400 - originY)
                        val excluded = host.sampleEnvironment()
                        assertEquals(0.0, excluded.viewPaddingLeft, 0.01)
                        assertEquals(0.0, excluded.viewPaddingTop, 0.01)
                        assertEquals(0.0, excluded.viewPaddingRight, 0.01)
                        assertEquals(0.0, excluded.viewPaddingBottom, 0.01)
                        assertEquals(100.0, excluded.viewInsetsBottom * d, 0.01)
                    } finally {
                        host.currentWindowInsets = saved
                        view.layout(old.left, old.top, old.right, old.bottom)
                        host.updateEnvironment()
                    }
                }
            }
        } finally { instrumentation.uiAutomation.setRotation(-2) }
    }
    private fun frames(count: Int) {
        val latch = CountDownLatch(1)
        instrumentation.runOnMainSync {
            Choreographer.getInstance().postFrameCallback(object : Choreographer.FrameCallback {
                var left = count
                override fun doFrame(time: Long) {
                    if (--left == 0) latch.countDown()
                    else Choreographer.getInstance().postFrameCallback(this)
                }
            })
        }
        assertTrue(latch.await(10, TimeUnit.SECONDS))
    }
    private fun gesture(window: android.view.View, cancel: Boolean) {
        instrumentation.waitForIdleSync()
        instrumentation.runOnMainSync {
            assertTrue("BLOCKED gesture delivery: the probe window has no input focus; " +
                "inspect android-acceptance-window.txt and logcat for a system dialog",
                window.hasWindowFocus())
        }
        val width = window.width.toFloat()
        val y = window.height / 2f
        val down = android.os.SystemClock.uptimeMillis()
        fun motion(action: Int, x: Float) {
            val event = android.view.MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
            assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
            event.recycle()
        }
        motion(android.view.MotionEvent.ACTION_DOWN, 1f)
        for (i in 1..12) { motion(android.view.MotionEvent.ACTION_MOVE, width * .045f * i); frames(1) }
        if (cancel) for (i in 11 downTo 0) {
            motion(android.view.MotionEvent.ACTION_MOVE, maxOf(1f, width * .045f * i)); frames(1)
        }
        motion(android.view.MotionEvent.ACTION_UP, if (cancel) 1f else width * .54f)
    }
    private fun run(sheet: Boolean, modal: Boolean = false, input: Boolean = false, verify: (NavigationRuntimeProbeActivity) -> Unit = {}) {
        val app = instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val booted = CountDownLatch(1)
        instrumentation.runOnMainSync {
            Choreographer.getInstance().postFrameCallback(object : Choreographer.FrameCallback {
                override fun doFrame(time: Long) {
                    val registry = NativelyAndroidHost.shared.registry
                    val ready = if (input) registry.values.any { it is NativelyEditText && it.width > 0 }
                        else (registry[2L]?.width ?: 0) > 0
                    if (ready) booted.countDown()
                    else Choreographer.getInstance().postFrameCallback(this)
                }
            })
        }
        assertTrue("Actual Dart counter boot", booted.await(30, TimeUnit.SECONDS))
        val probe = instrumentation.startActivitySync(Intent(instrumentation.targetContext, NavigationRuntimeProbeActivity::class.java)
            .putExtra("sheet", sheet).putExtra("modal", modal).putExtra("input", input)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as NavigationRuntimeProbeActivity
        try {
            assertTrue("Measured preparation and draw", probe.ready.await(20, TimeUnit.SECONDS))
            probe.failure?.let { throw AssertionError("Native/Dart preparation failed", it) }
            assertTrue(probe.prepared)
            assertTrue(probe.verifiedDraw)
            verify(probe)
        } finally {
            instrumentation.runOnMainSync { probe.restore(); probe.finish(); app.finish() }
        }
    }
}

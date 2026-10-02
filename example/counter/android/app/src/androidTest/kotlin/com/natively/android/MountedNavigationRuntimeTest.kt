package com.natively.android

import android.content.Intent
import android.view.Choreographer
import android.widget.Button
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** Actual runApp -> mutation ABI -> FragmentManager path; no native fixture adapter. */
class MountedNavigationRuntimeTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    private fun awaitCondition(message: String, condition: () -> Boolean) {
        val ready = CountDownLatch(1)
        instrumentation.runOnMainSync {
            Choreographer.getInstance().postFrameCallback(object : Choreographer.FrameCallback {
                private var remaining = 1200
                override fun doFrame(time: Long) {
                    if (condition()) ready.countDown()
                    else if (--remaining > 0) Choreographer.getInstance().postFrameCallback(this)
                }
            })
        }
        val completed = ready.await(25, TimeUnit.SECONDS)
        if (!completed) instrumentation.runOnMainSync {
            android.util.Log.e("MountedNavigationTest", NativelyAndroidHost.shared.registry.entries.joinToString {
                "${it.key}:${it.value.javaClass.simpleName} ${it.value.width}x${it.value.height} parent=${it.value.parent}"
            })
        }
        assertTrue(message, completed)
    }

    @Test fun overlayRoutePushPop() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedOverlay") == "true")
        val sheet = InstrumentationRegistry.getArguments().getString("sheet") == "true"
        val nativeOutside = sheet && InstrumentationRegistry.getArguments().getString("nativeOutside") == "true"
        val nativeAccessibility = sheet &&
            InstrumentationRegistry.getArguments().getString("nativeAccessibility") == "true"
        val nativeDrag = sheet &&
            InstrumentationRegistry.getArguments().getString("nativeDrag") == "true"
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        try {
            awaitCondition("first route is committed") {
                button("Push details")?.isShown == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.ownedRoots?.size == 1
            }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("overlay route is presented") {
                button("Pop details")?.isShown == true &&
                    activity.supportFragmentManager.fragments.any {
                        if (sheet) it is NativelySheetFragment else it is NativelyRouteFragment && it.tag?.endsWith(":2") == true
                    } && NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 2
            }
            if (nativeDrag) {
                var x = 0f
                var startY = 0f
                var endY = 0f
                instrumentation.runOnMainSync {
                    val wrapper = activity.supportFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().single()
                    val root = wrapper.requireView() as android.view.ViewGroup
                    val sheetView = root.getChildAt(1)
                    val origin = IntArray(2)
                    root.getLocationOnScreen(origin)
                    x = origin[0] + root.width / 2f
                    startY = origin[1] + sheetView.top + 32f
                    endY = origin[1] + root.height - 12f
                }
                val down = android.os.SystemClock.uptimeMillis()
                fun touch(action: Int, y: Float) {
                    val event = android.view.MotionEvent.obtain(
                        down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
                touch(android.view.MotionEvent.ACTION_DOWN, startY)
                for (step in 1..18) {
                    touch(android.view.MotionEvent.ACTION_MOVE,
                        startY + (endY - startY) * step / 18f)
                    android.os.SystemClock.sleep(12)
                }
                touch(android.view.MotionEvent.ACTION_UP, endY)
            } else if (nativeAccessibility) instrumentation.runOnMainSync {
                val wrapper = activity.supportFragmentManager.fragments
                    .filterIsInstance<NativelySheetFragment>().single()
                val sheetView = (wrapper.requireView() as android.view.ViewGroup).getChildAt(1)
                assertTrue(sheetView.performAccessibilityAction(
                    android.view.accessibility.AccessibilityNodeInfo.ACTION_DISMISS, null))
            } else if (nativeOutside) {
                var x = 0f
                var y = 0f
                instrumentation.runOnMainSync {
                    val wrapper = activity.supportFragmentManager.fragments.filterIsInstance<NativelySheetFragment>().single()
                    val root = wrapper.requireView() as android.view.ViewGroup
                    val sheetView = root.getChildAt(1)
                    assertTrue("Native scrim must have a visible tap region", sheetView.top > 20)
                    val origin = IntArray(2)
                    root.getLocationOnScreen(origin)
                    x = origin[0] + root.width / 2f
                    y = origin[1] + sheetView.top / 2f
                }
                val down = android.os.SystemClock.uptimeMillis()
                for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                    val event = android.view.MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                    event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                    event.recycle()
                }
            } else instrumentation.runOnMainSync {
                assertTrue(button("Pop details")!!.performClick())
            }
            awaitCondition("overlay route is released exactly once") {
                button(if (nativeOutside || nativeAccessibility || nativeDrag) "Push details" else "Push again (done)") === home && home.isShown &&
                    button("Pop details") == null &&
                    activity.supportFragmentManager.fragments.none { it is NativelySheetFragment } &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun sheetPredictiveCancellationAndCommitThroughRuntime() = predictiveGestureThroughRuntime(true)

    @Test fun pagePredictiveCancellationAndCommitThroughRuntime() = predictiveGestureThroughRuntime(false)

    private fun predictiveGestureThroughRuntime(sheetPresentation: Boolean) {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString(
                if (sheetPresentation) "mountedSheetPredictive" else "mountedPagePredictive") == "true")
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        fun frame() {
            val ready = CountDownLatch(1)
            instrumentation.runOnMainSync {
                Choreographer.getInstance().postFrameCallback { ready.countDown() }
            }
            assertTrue(ready.await(5, TimeUnit.SECONDS))
        }
        fun gesture(width: Float, y: Float, cancel: Boolean) {
            val down = android.os.SystemClock.uptimeMillis()
            fun motion(action: Int, x: Float) {
                val event = android.view.MotionEvent.obtain(
                    down, android.os.SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
            }
            motion(android.view.MotionEvent.ACTION_DOWN, 1f)
            for (i in 1..12) { motion(android.view.MotionEvent.ACTION_MOVE, width * .045f * i); frame() }
            if (cancel) for (i in 11 downTo 0) {
                motion(android.view.MotionEvent.ACTION_MOVE, maxOf(1f, width * .045f * i)); frame()
            }
            motion(android.view.MotionEvent.ACTION_UP, if (cancel) 1f else width * .54f)
        }
        try {
            awaitCondition("first route committed") { button("Push details")?.isShown == true }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("native detail committed") {
                button("Pop details")?.isShown == true &&
                    activity.supportFragmentManager.fragments.any {
                        if (sheetPresentation) it is NativelySheetFragment
                        else it is NativelyRouteFragment && it.tag?.endsWith(":2") == true
                    }
            }
            val nativeOwner = if (sheetPresentation)
                activity.supportFragmentManager.fragments.filterIsInstance<NativelySheetFragment>().single()
            else activity.supportFragmentManager.fragments.filterIsInstance<NativelyRouteFragment>()
                .single { it.tag?.endsWith(":2") == true }
            val detail = button("Pop details")!!
            val root = detail.parent
            val view = nativeOwner.requireView().rootView
            gesture(view.width.toFloat(), view.height / 2f, cancel = true)
            awaitCondition("predictive cancellation retains the same native owner and Dart route") {
                activity.supportFragmentManager.fragments.any { it === nativeOwner } &&
                    button("Pop details") === detail && detail.parent === root && detail.isShown &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 2
            }
            gesture(view.width.toFloat(), view.height / 2f, cancel = false)
            awaitCondition("predictive commit releases exactly one route") {
                button("Push details") === home && home.isShown &&
                    button("Pop details") == null &&
                    activity.supportFragmentManager.fragments.none { it === nativeOwner } &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun firstRoutePushPop() {
        org.junit.Assume.assumeTrue(
            InstrumentationRegistry.getArguments().getString("mountedNavigation") == "true")
        val suffixRemoval = InstrumentationRegistry.getArguments().getString("suffixRemoval") == "true"
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        fun button(title: String) = NativelyAndroidHost.shared.registry.values
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == title }
        try {
            if (InstrumentationRegistry.getArguments().getString("editorNavigation") == "true") {
                awaitCondition("editor route committed and resumed") {
                    button("Focus editor")?.isShown == true &&
                        activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true &&
                        NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>()
                            .singleOrNull()?.importantForAutofill == android.view.View.IMPORTANT_FOR_AUTOFILL_YES
                }
                lateinit var editor: android.widget.EditText
                instrumentation.runOnMainSync {
                    editor = NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>().single()
                    assertTrue(button("Focus editor")!!.performClick())
                }
                awaitCondition("editor focused") { editor.hasFocus() }
                instrumentation.runOnMainSync { assertTrue(button("Cover editor")!!.performClick()) }
                awaitCondition("covered editor loses focus and autofill eligibility") {
                    button("Reveal editor")?.isShown == true && !editor.hasFocus() &&
                        editor.importantForAutofill == android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                }
                instrumentation.runOnMainSync { assertTrue(button("Reveal editor")!!.performClick()) }
                awaitCondition("editor revealed with retained native identity") {
                    button("Cover editor")?.isShown == true && button("Reveal editor") == null &&
                        editor.isShown && !editor.hasFocus() &&
                        editor.importantForAutofill != android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                }
                instrumentation.runOnMainSync {
                    assertSame(editor, NativelyAndroidHost.shared.registry.values.filterIsInstance<android.widget.EditText>().single())
                    assertEquals("Retained editor", editor.text.toString())
                }
                return
            }
            awaitCondition("first Dart route presented") {
                button("Push details")?.let { it.isShown && it.isEnabled } == true &&
                    NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.ownedRoots?.size == 1 &&
                    activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true
            }
            lateinit var home: Button
            instrumentation.runOnMainSync {
                home = button("Push details")!!
                assertTrue(home.performClick())
            }
            awaitCondition("Dart push presented second route") {
                button(if (suffixRemoval) "Push third" else "Pop details")?.let { it.isShown && it.isEnabled } == true &&
                    activity.supportFragmentManager.backStackEntryCount == 1 &&
                    activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true
            }
            if (suffixRemoval) {
                instrumentation.runOnMainSync { assertTrue(button("Push third")!!.performClick()) }
                awaitCondition("third route presented") {
                    button("Return home")?.isShown == true &&
                        activity.supportFragmentManager.backStackEntryCount == 2 &&
                        activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true
                }
                instrumentation.runOnMainSync { assertTrue(button("Return home")!!.performClick()) }
                awaitCondition("suffix removed through application runtime") {
                    button("Push details") === home && home.isShown &&
                        button("Push third") == null && button("Return home") == null &&
                        activity.supportFragmentManager.backStackEntryCount == 0 &&
                        NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
                }
                return
            }
            instrumentation.runOnMainSync {
                assertTrue(NativelyAndroidHost.shared.registry.values.any { it === home })
                assertTrue(button("Pop details")!!.performClick())
            }
            awaitCondition("Dart pop result and native release") {
                button("Push again (done)") === home && home.isShown &&
                    button("Pop details") == null &&
                    activity.supportFragmentManager.backStackEntryCount == 0 &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
            instrumentation.runOnMainSync { assertTrue(home.performClick()) }
            awaitCondition("second public push presented") {
                button("Pop details")?.isShown == true &&
                    activity.supportFragmentManager.backStackEntryCount == 1 &&
                    activity.supportFragmentManager.fragments.lastOrNull()?.isResumed == true
            }
            // Platform back enters the production FragmentManager callback path.
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            awaitCondition("native back returns null and releases detail") {
                button("Push details") === home && home.isShown &&
                    button("Pop details") == null &&
                    activity.supportFragmentManager.backStackEntryCount == 0 &&
                    NativelyAndroidHost.shared.pageNavigators.values.single().ownedRoots.size == 1
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }
}

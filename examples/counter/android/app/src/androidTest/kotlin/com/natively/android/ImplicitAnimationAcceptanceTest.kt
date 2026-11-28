package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import kotlin.math.abs

class ImplicitAnimationAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val automation = instrumentation.uiAutomation

    @Test
    fun sharedLayoutRetargetAndNativeHit() {
        launchCounter()
        val density = instrumentation.targetContext.resources.displayMetrics.density
        val origin = bounds(await("Moving"))
        val stackOrigin = bounds(await("Stack"))
        await("Ends 0")

        tap(bounds(await("Grow")))
        val during = bounds(await("Moving", 4_800) { box ->
            (box.left - origin.left) / density in 95f..175f
        })
        val stackDuring = bounds(await("Stack"))
        assertTrue(stackDuring.left > stackOrigin.left + 20 * density)
        await("Ends 0")
        tap(during)
        await("Hits 1", 2_000)

        val beforeRetarget = bounds(await("Moving")).left
        tap(bounds(await("Retarget")))
        await("Moving", 2_000) { box ->
            box.left < beforeRetarget - 3 * density && box.left > origin.left + 68 * density
        }
        await("Ends 1", 7_000)
        val ending = bounds(await("Moving")).left
        assertTrue("Final offset: ${(ending - origin.left) / density}", abs((ending - origin.left) / density - 64) <= 2)
        println(
            "IMPLICIT_LAYOUT Android sibling x ${origin.left} -> ${during.left} -> $ending; " +
                "Stack x ${stackOrigin.left} -> ${stackDuring.left}",
        )
    }

    @Test
    fun reducedMotionCommitsInShortRun() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("implicitReducedMotion") == "true")
        launchCounter()
        val origin = bounds(await("Moving")).left
        await("Ends 0")
        tap(bounds(await("Grow")))
        await("Ends 1", 2_000)
        val ending = bounds(await("Moving")).left
        val density = instrumentation.targetContext.resources.displayMetrics.density
        assertTrue(abs((ending - origin) / density - 176) <= 2)
    }

    private fun launchCounter() {
        val context = instrumentation.targetContext
        val launch = checkNotNull(context.packageManager.getLaunchIntentForPackage(context.packageName))
        context.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
    }

    private fun await(
        label: String,
        timeout: Long = 8_000,
        geometry: (Rect) -> Boolean = { true },
    ): AccessibilityNodeInfo {
        val deadline = SystemClock.uptimeMillis() + timeout
        do {
            automation.rootInActiveWindow?.let { root ->
                find(root, label)?.let { if (geometry(bounds(it))) return it }
            }
            SystemClock.sleep(50)
        } while (SystemClock.uptimeMillis() < deadline)
        throw AssertionError("Missing native node or expected geometry for $label")
    }

    private fun find(node: AccessibilityNodeInfo, label: String): AccessibilityNodeInfo? {
        if (node.isVisibleToUser && (node.text?.toString() == label || node.contentDescription?.toString() == label)) {
            return node
        }
        for (index in 0 until node.childCount) {
            node.getChild(index)?.let { find(it, label) }?.let { return it }
        }
        return null
    }

    private fun bounds(node: AccessibilityNodeInfo): Rect = Rect().also(node::getBoundsInScreen)

    private fun tap(rect: Rect) {
        val started = SystemClock.uptimeMillis()
        for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(started, SystemClock.uptimeMillis(), action,
                rect.exactCenterX(), rect.exactCenterY(), 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(automation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }
    }
}

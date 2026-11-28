package com.natively.android

import android.app.UiAutomation
import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.accessibility.AccessibilityNodeInfo
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test

class PageViewAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val automation = instrumentation.uiAutomation

    @Test
    fun nativePagingNestedScrollBackAndAccessibility() {
        val context = instrumentation.targetContext
        val launch = checkNotNull(context.packageManager.getLaunchIntentForPackage(context.packageName))
        context.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))

        try {
            assertTrue(text("Open pager").performAction(AccessibilityNodeInfo.ACTION_CLICK))
            text("Page 0.000")
            val pager = awaitNode { it.className == "android.widget.HorizontalScrollView" && it.isScrollable }
            val viewport = bounds(pager)

            drag(viewport, 0.72f, 0.47f, 0.48f, 0.47f, 500, 350)
            text("Page 0.000")
            val fraction = awaitNode { it.text?.startsWith("Fraction ") == true }
                .text.toString().substringAfter(' ').toDouble()
            assertTrue("Fractional drag was $fraction", fraction in 0.10..0.49)
            println("PAGE_VIEW partial-release maximum=$fraction")

            drag(viewport, 0.72f, 0.47f, 0.47f, 0.47f, 350, 0, cancel = true)
            text("Page 0.000")
            drag(viewport, 0.83f, 0.50f, 0.16f, 0.50f, 250, 0)
            text("Page 1.000")
            text("Changes 1")

            val before = bounds(text("Details 2"))
            drag(viewport, 0.55f, 0.86f, 0.50f, 0.30f, 500, 150)
            val after = bounds(text("Details 2"))
            assertTrue("Vertical child did not move. $before → $after", after.top < before.top - 20)
            text("Page 1.000")

            assertTrue(text("Continue").performAction(AccessibilityNodeInfo.ACTION_CLICK))
            text("Page 2.000")
            text("Changes 1,2")

            assertTrue(automation.setRotation(UiAutomation.ROTATION_FREEZE_90))
            val rotated = awaitNode {
                it.className == "android.widget.HorizontalScrollView" &&
                    bounds(it).width() > viewport.width()
            }
            val landscapeWidth = bounds(rotated).width()
            assertTrue(landscapeWidth > viewport.width())
            text("Page 2.000")
            text("Changes 1,2")

            val actions = rotated.actionList.map { it.id }
            assertTrue(AccessibilityNodeInfo.ACTION_SCROLL_FORWARD in actions)
            assertTrue(AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD in actions)
            assertTrue(rotated.performAction(AccessibilityNodeInfo.ACTION_SCROLL_FORWARD))
            text("Page 3.000")
            assertTrue(awaitNode { it.className == "android.widget.HorizontalScrollView" && it.isScrollable }
                .performAction(AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD))
            text("Page 2.000")
            text("Changes 1,2,3,2")

            assertTrue(automation.setRotation(UiAutomation.ROTATION_FREEZE_0))
            val portrait = awaitNode {
                it.className == "android.widget.HorizontalScrollView" &&
                    bounds(it).width() < landscapeWidth
            }
            text("Page 2.000")
            println("PAGE_VIEW widths initial=${viewport.width()} landscape=$landscapeWidth portrait=${bounds(portrait).width()}")
            val screen = bounds(checkNotNull(automation.rootInActiveWindow))
            drag(screen, 0.001f, 0.57f, 0.70f, 0.57f, 450, 0)
            text("Open pager")
        } finally {
            automation.setRotation(UiAutomation.ROTATION_UNFREEZE)
        }
    }

    private fun text(label: String): AccessibilityNodeInfo =
        awaitNode { it.text?.toString() == label || it.contentDescription?.toString() == label }

    private fun awaitNode(predicate: (AccessibilityNodeInfo) -> Boolean): AccessibilityNodeInfo {
        val deadline = SystemClock.uptimeMillis() + 8000
        do {
            automation.rootInActiveWindow?.let { find(it, predicate) }?.let { return it }
            SystemClock.sleep(100)
        } while (SystemClock.uptimeMillis() < deadline)
        throw AssertionError("Expected accessibility node not found")
    }

    private fun find(
        node: AccessibilityNodeInfo,
        predicate: (AccessibilityNodeInfo) -> Boolean
    ): AccessibilityNodeInfo? {
        if (node.isVisibleToUser && predicate(node)) return node
        for (index in 0 until node.childCount) {
            node.getChild(index)?.let { find(it, predicate) }?.let { return it }
        }
        return null
    }

    private fun bounds(node: AccessibilityNodeInfo): Rect =
        Rect().also(node::getBoundsInScreen)

    private fun drag(
        viewport: Rect,
        fromX: Float, fromY: Float,
        toX: Float, toY: Float,
        duration: Long, hold: Long,
        cancel: Boolean = false,
    ) {
        val started = SystemClock.uptimeMillis()
        fun send(action: Int, progress: Float) {
            val x = viewport.left + viewport.width() * (fromX + (toX - fromX) * progress)
            val y = viewport.top + viewport.height() * (fromY + (toY - fromY) * progress)
            val event = MotionEvent.obtain(started, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(automation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }

        send(MotionEvent.ACTION_DOWN, 0f)
        for (step in 1..16) {
            val targetTime = started + duration * step / 16
            SystemClock.sleep((targetTime - SystemClock.uptimeMillis()).coerceAtLeast(0))
            send(MotionEvent.ACTION_MOVE, step / 16f)
        }
        SystemClock.sleep(hold)
        send(if (cancel) MotionEvent.ACTION_CANCEL else MotionEvent.ACTION_UP, 1f)
    }
}

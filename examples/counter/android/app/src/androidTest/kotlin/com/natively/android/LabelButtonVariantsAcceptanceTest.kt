package com.natively.android

import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.R
import com.google.android.material.button.MaterialButton
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Drives the public Counter entry point and compares it to independent stock controls. */
class LabelButtonVariantsAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val labels = listOf("Filled", "Tonal", "Outlined", "Elevated")
    private val styles = listOf(R.attr.materialButtonStyle, R.attr.materialButtonTonalStyle,
        R.attr.materialButtonOutlinedStyle, R.attr.materialButtonElevatedStyle)

    @Test fun ordinaryAndIconButtonsPaintAndActivateInBothAppearances() {
        val activity = instrumentation.startActivitySync(
            Intent(instrumentation.targetContext, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        try {
            fun button(label: String) = waitFor {
                descendants(activity.window.decorView).filterIsInstance<MaterialButton>()
                    .firstOrNull { it.text.toString() == label && it.isShown && it.width > 0 }
            }
            fun counter(value: Int) = waitFor {
                descendants(activity.window.decorView).filterIsInstance<TextView>()
                    .firstOrNull { it.text.toString() == "Activations $value" }
            }
            val visible = labels.flatMap { listOf(button(it), button("$it icon")) }
            val toggleEnabled = button("Toggle enabled")
            val toggleAppearance = button("Toggle appearance")
            val toggleVariant = button("Toggle filled variant")
            var activations = 0

            for (night in listOf(false, true)) {
                if (night) tap(toggleAppearance)
                val (stockMount, references) = onMain {
                    val config = Configuration(activity.resources.configuration)
                    config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                        if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
                    val theme = ContextThemeWrapper(activity.createConfigurationContext(config),
                        R.style.Theme_Material3Expressive_DayNight_NoActionBar)
                    val controls = styles.map { MaterialButton(theme, null, it) }
                    val mount = FrameLayout(activity).apply {
                        alpha = 0f
                        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
                        controls.forEach { addView(it, FrameLayout.LayoutParams(1, 1)) }
                    }
                    (activity.window.decorView as ViewGroup).addView(mount, ViewGroup.LayoutParams(1, 1))
                    mount to controls
                }
                val expectedFill = onMain { references[0].backgroundTintList!!.defaultColor }
                waitFor { visible[0].takeIf { it.backgroundTintList!!.defaultColor == expectedFill } }
                onMain {
                    visible.forEachIndexed { index, actual ->
                        val stock = references[index / 2]
                        stock.jumpDrawablesToCurrentState()
                        actual.jumpDrawablesToCurrentState()
                        assertNotNull(actual.stateListAnimator)
                        assertEquals("${actual.text} elevation", stock.elevation, actual.elevation, 0.01f)
                        assertSame(actual, descendants(activity.window.decorView).first { it === actual })
                        assertColors(stock.backgroundTintList, actual.backgroundTintList)
                        assertColors(stock.textColors, actual.textColors)
                        assertColors(stock.strokeColor, actual.strokeColor)
                        assertEquals(stock.strokeWidth, actual.strokeWidth)
                        assertEquals(stock.paddingTop, actual.paddingTop)
                        assertEquals(stock.minimumHeight, actual.minimumHeight)
                        assertEquals(index % 2 == 1, actual.icon != null)
                        if (index % 2 == 1) {
                            assertEquals(stock.iconSize, actual.iconSize)
                            assertEquals(stock.iconPadding, actual.iconPadding)
                        }
                    }
                    assertTrue("Stock elevated=${references[3].elevation}; filled=${references[0].elevation}",
                        references[3].elevation > references[0].elevation)
                    assertEquals(MaterialButton.ICON_GRAVITY_TEXT_END, visible[5].iconGravity)
                    (stockMount.parent as ViewGroup).removeView(stockMount)
                }
                for (control in visible) {
                    tap(control)
                    counter(++activations)
                }
                tap(toggleEnabled)
                waitFor { visible.takeIf { controls -> controls.none { it.isEnabled } } }
                for (control in visible) tap(control)
                counter(activations)
                tap(toggleEnabled)
                waitFor { visible.takeIf { controls -> controls.all { it.isEnabled } } }
            }
            tap(toggleVariant)
            waitFor { visible[0].takeIf { it.backgroundTintList?.defaultColor == visible[2].backgroundTintList?.defaultColor } }
            assertSame(visible[0], button("Filled"))
            tap(visible[0])
            counter(++activations)
        } finally {
            onMain { activity.finish() }
        }
    }

    private fun assertColors(stock: ColorStateList?, actual: ColorStateList?) {
        assertEquals(stock?.defaultColor, actual?.defaultColor)
        for (state in listOf(-android.R.attr.state_enabled, android.R.attr.state_pressed,
            android.R.attr.state_focused, android.R.attr.state_hovered)) {
            assertEquals(stock?.getColorForState(intArrayOf(state), 0), actual?.getColorForState(intArrayOf(state), 0))
        }
    }

    private fun descendants(view: View): Sequence<View> = sequence {
        yield(view)
        if (view is ViewGroup) for (index in 0 until view.childCount) yieldAll(descendants(view.getChildAt(index)))
    }

    private fun <T : Any> waitFor(match: () -> T?): T {
        val deadline = SystemClock.uptimeMillis() + 7_000
        while (SystemClock.uptimeMillis() < deadline) {
            onMain(match)?.let { return it }
            SystemClock.sleep(30)
        }
        return requireNotNull(onMain(match)) { "Expected visible button, theme or activation count" }
    }

    private fun <T> onMain(block: () -> T): T {
        var result: Result<T>? = null
        instrumentation.runOnMainSync { result = runCatching(block) }
        return checkNotNull(result).getOrThrow()
    }

    private fun tap(view: View) {
        val (x, y) = onMain {
            val location = IntArray(2)
            view.getLocationOnScreen(location)
            (location[0] + view.width / 2f) to (location[1] + view.height / 2f)
        }
        val down = SystemClock.uptimeMillis()
        for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try {
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
            } finally {
                event.recycle()
            }
        }
    }
}

package com.natively.android

import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.bottomnavigation.BottomNavigationView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.FileInputStream

/** Opt-in because the test changes system appearance, restoring it in finally. */
class NavigationThemeRuntimeTest {
    @Test fun retainedBarTracksSystemAppearanceAndClearsPalette() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("navigationTheme") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val automation = instrumentation.uiAutomation

        // The app UID may be denied a system-wide mode change on some targets.
        fun shell(command: String): String = automation.executeShellCommand(command).use {
            FileInputStream(it.fileDescriptor).bufferedReader().readText().trim()
        }

        val originalMode = shell("cmd uimode night").removePrefix("Night mode: ")
        assumeTrue(originalMode in setOf("yes", "no", "auto", "custom_schedule", "custom_bedtime"))
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        lateinit var view: NativelyNavigationBar
        lateinit var bar: BottomNavigationView
        lateinit var second: android.view.MenuItem
        lateinit var originalBackground: android.graphics.drawable.Drawable
        var attached = false

        fun await(check: () -> Boolean) {
            val deadline = android.os.SystemClock.uptimeMillis() + 10000
            while (android.os.SystemClock.uptimeMillis() < deadline) {
                var ready = false
                instrumentation.runOnMainSync { ready = check() }
                if (ready) return
                Thread.sleep(40)
            }
            fail("System appearance did not reach the retained native bar")
        }

        fun assertColors(expected: ColorStateList?, actual: ColorStateList?) {
            assertEquals(expected == null, actual == null)
            if (expected == null || actual == null) return
            for (state in arrayOf(intArrayOf(), intArrayOf(android.R.attr.state_enabled),
                intArrayOf(android.R.attr.state_enabled, android.R.attr.state_checked),
                intArrayOf(-android.R.attr.state_enabled), intArrayOf(android.R.attr.state_pressed))) {
                assertEquals(expected.getColorForState(state, expected.defaultColor),
                    actual.getColorForState(state, actual.defaultColor))
            }
        }

        fun assertNativeDefaults(label: String) {
            val context = ContextThemeWrapper(activity.createConfigurationContext(activity.resources.configuration),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val stock = BottomNavigationView(context)
            assertColors(stock.itemIconTintList, bar.itemIconTintList)
            assertColors(stock.itemTextColor, bar.itemTextColor)
            assertColors(stock.itemActiveIndicatorColor, bar.itemActiveIndicatorColor)
            assertColors(stock.itemRippleColor, bar.itemRippleColor)
            assertColors(stock.backgroundTintList, bar.backgroundTintList)
            assertColors((stock.background as com.google.android.material.shape.MaterialShapeDrawable).fillColor,
                (bar.background as com.google.android.material.shape.MaterialShapeDrawable).fillColor)
            fun surfacePixel(control: BottomNavigationView): Int {
                val bitmap = android.graphics.Bitmap.createBitmap(40, 40, android.graphics.Bitmap.Config.ARGB_8888)
                val drawable = control.background
                val originalBounds = android.graphics.Rect(drawable.bounds)
                drawable.setBounds(0, 0, 40, 40)
                drawable.draw(android.graphics.Canvas(bitmap))
                drawable.bounds = originalBounds
                val pixel = bitmap.getPixel(20, 20)
                bitmap.recycle()
                return pixel
            }
            assertEquals(surfacePixel(stock), surfacePixel(bar))
            assertSame(second, bar.menu.getItem(1))
            assertSame(originalBackground, bar.background)
            assertTrue(second.isChecked)
            android.util.Log.i("NavigationThemeRuntime", "$label surface=${surfacePixel(bar).toUInt().toString(16)} " +
                "icon=${bar.itemIconTintList?.defaultColor?.toUInt()?.toString(16)} selection=${bar.selectedItemId} native-reference=matched")
        }

        fun switchMode(dark: Boolean) {
            val mode = if (dark) "yes" else "no"
            shell("cmd uimode night $mode")
            assertEquals("Night mode: $mode", shell("cmd uimode night"))

            val expected = if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            await { activity.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == expected }
            instrumentation.waitForIdleSync()
        }

        try {
            switchMode(dark = true)
            instrumentation.runOnMainSync {
                view = NativelyNavigationBar(activity) {}
                bar = view.getChildAt(0) as BottomNavigationView
                bar.menu.add(0, 1, 0, "First").setIcon(android.R.drawable.ic_menu_view)
                second = bar.menu.add(0, 2, 1, "Selected").setIcon(android.R.drawable.ic_menu_search)
                second.isChecked = true
                originalBackground = bar.background
                activity.findViewById<FrameLayout>(android.R.id.content).addView(view,
                    FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT,
                        (80 * activity.resources.displayMetrics.density).toInt(), Gravity.BOTTOM))
                attached = true
            }
            instrumentation.waitForIdleSync()
            for (dark in listOf(true, false, true)) {
                switchMode(dark)
                instrumentation.runOnMainSync { assertNativeDefaults("dark=$dark") }
            }
            instrumentation.runOnMainSync {
                view.applyTheme(NativelyThemePalette(1, null, mapOf(
                    "surfaceContainer" to 0xffb2dfdb.toInt(), "onSecondaryContainer" to 0xff00332b.toInt())))
            }
            for (dark in listOf(false, true)) {
                switchMode(dark)
                instrumentation.runOnMainSync {
                    assertEquals(0xffb2dfdb.toInt(), bar.backgroundTintList!!.defaultColor)
                    assertEquals(0xff00332b.toInt(), bar.itemIconTintList!!.getColorForState(
                        intArrayOf(android.R.attr.state_enabled, android.R.attr.state_checked), 0))
                    assertTrue(second.isChecked)
                }
            }
            instrumentation.runOnMainSync {
                view.applyTheme(null)
                assertNativeDefaults("cleared-dark")
            }
            switchMode(dark = false)
            instrumentation.runOnMainSync { assertNativeDefaults("cleared-light") }
        } finally {
            shell("cmd uimode night $originalMode")
            instrumentation.runOnMainSync {
                if (attached) (view.parent as? android.view.ViewGroup)?.removeView(view)
            }
            assertEquals("Night mode: $originalMode", shell("cmd uimode night"))
            android.util.Log.i("NavigationThemeRuntime", "restored-system-mode=$originalMode")
        }
    }
}

package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout
import org.junit.Assert.*
import org.junit.Test

/** Run with the adjacent Dart fixture in a generated LeadingAcceptance project. */
class OverflowAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val host get() = NativelyAndroidHost.shared

    private fun <T> main(block: () -> T): T {
        var result: T? = null
        instrumentation.runOnMainSync { result = block() }
        @Suppress("UNCHECKED_CAST") return result as T
    }

    private fun all(view: View): List<View> = listOf(view) +
        if (view is ViewGroup) (0 until view.childCount).flatMap { all(view.getChildAt(it)) } else emptyList()
    private fun visibleRoutes(): List<NativelyRouteFragment> {
        fun descendants(manager: androidx.fragment.app.FragmentManager): List<NativelyRouteFragment> =
            manager.fragments.flatMap { fragment ->
                (if (fragment is NativelyRouteFragment && fragment.isVisible) listOf(fragment) else emptyList()) +
                    descendants(fragment.childFragmentManager)
            }
        return descendants((host.context as androidx.fragment.app.FragmentActivity).supportFragmentManager)
    }
    private fun views() = visibleRoutes().lastOrNull()?.view?.let(::all) ?: host.registry.values.flatMap(::all).distinct()
    private fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().single { candidate ->
        candidate.toolbar in views()
    }
    private fun status() = views().filterIsInstance<TextView>().single { it.isShown && it.text.startsWith("Callbacks ") }.text.toString()
    private fun button(label: String) = views().filterIsInstance<Button>().single { it.isShown && it.text.toString() == label }
    private fun lead(): View {
        val row = bar().toolbar.parent as ViewGroup
        return if (row.getChildAt(0) !== bar().toolbar) row.getChildAt(0)
        else all(bar().toolbar).filterIsInstance<android.widget.ImageButton>().single()
    }

    private fun await(label: String, predicate: () -> Boolean) {
        val end = SystemClock.uptimeMillis() + 10000
        while (!main(predicate) && SystemClock.uptimeMillis() < end) SystemClock.sleep(30)
        if (!main(predicate)) {
            capture("failed-${label.replace(' ', '-')}")
            main { android.util.Log.e("LeadingAcceptance", "$label routes=${visibleRoutes().size} bars=" +
                host.registry.values.filterIsInstance<NativelyAppBar>().map { "${it.toolbar.isShown}:${it.toolbar.title}:${it.toolbar in views()}" }) }
        }
        assertTrue(label, main(predicate))
        instrumentation.waitForIdleSync()
    }

    private fun point(view: View): Pair<Float, Float> {
        val rect = Rect()
        assertTrue("attached visible target", view.getGlobalVisibleRect(rect))
        assertEquals("target width not clipped", view.width, rect.width())
        assertEquals("target height not clipped", view.height, rect.height())
        val screen = IntArray(2)
        view.getLocationOnScreen(screen)
        return (screen[0] + view.width / 2f) to (screen[1] + view.height / 2f)
    }

    private fun touch(action: Int, down: Long, point: Pair<Float, Float>) {
        val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
        event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
        try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
    }

    private fun tapView(view: () -> View) {
        val p = main { point(view()) }
        val down = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, down, p)
        SystemClock.sleep(60)
        touch(MotionEvent.ACTION_UP, down, p)
        instrumentation.waitForIdleSync()
    }
    private fun tap(label: String) = tapView { button(label) }

    private fun capture(name: String) {
        // State predicates can precede drawing. Capture only after native UI idle
        // and a committed frame, rather than sleeping for an assumed animation.
        instrumentation.uiAutomation.waitForIdle(300, 5000)
        val roots = main {
            android.view.inspector.WindowInspector.getGlobalWindowViews()
                .filter { it.isShown && it.isAttachedToWindow && it.isHardwareAccelerated }
        }
        val frames = java.util.concurrent.CountDownLatch(roots.size)
        main {
            roots.forEach { root ->
                root.viewTreeObserver.registerFrameCommitCallback { frames.countDown() }
                root.invalidate()
            }
        }
        assertTrue("capture frame committed", frames.await(5, java.util.concurrent.TimeUnit.SECONDS))
        val bitmap = instrumentation.uiAutomation.takeScreenshot()
        java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "$name.png").outputStream().use {
            bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
        }
        bitmap.recycle()
    }

    private fun verify(name: String) {
        main {
            val toolbar = bar().toolbar
            val row = toolbar.parent as ViewGroup
            val leading = lead()
            val l = Rect(); val t = Rect()
            assertTrue(leading.getGlobalVisibleRect(l))
            assertTrue(toolbar.getGlobalVisibleRect(t))
            assertEquals(leading.width, l.width())
            assertTrue("usable leading", l.width() >= 40 * leading.resources.displayMetrics.density)
            if (leading.parent === row) {
                assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, row.importantForAccessibility)
                assertFalse(row.isFocusable); assertFalse(row.isClickable)
                assertTrue("logical leading precedes retained Toolbar", if (row.layoutDirection == View.LAYOUT_DIRECTION_RTL)
                    t.right <= l.left else l.right <= t.left)
            }
            val labels = all(toolbar).filterIsInstance<TextView>().filter { it.text.toString().replace(Regex("[\\u200e\\u200f\\u202a-\\u202e\\u2066-\\u2069]"), "") in listOf("Chats", "Updated Chats", "3 unread", "Updated messages") }
            assertTrue("title/subtitle views retained", labels.size >= 2)
            android.util.Log.i("LeadingAcceptance", "$name leading=$l toolbar=$t bar=${bar().width}x${bar().height}" +
                " row=${row.width}x${row.height} title=${labels.map { "${it.text}:${it.width}x${it.height}" }} ids=${System.identityHashCode(toolbar)}/${System.identityHashCode(leading)}")
        }
        capture(name)
    }

    private fun launch() {
        val intent = instrumentation.targetContext.packageManager.getLaunchIntentForPackage(instrumentation.targetContext.packageName)!!
        instrumentation.startActivitySync(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        await("Dart fixture ready") { views().filterIsInstance<TextView>().any { it.isShown && it.text.startsWith("Callbacks ") } }
    }

    private fun shell(command: String) {
        instrumentation.uiAutomation.executeShellCommand(command).use { descriptor ->
            java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes() }
        }
    }

    private fun popupLabels(): List<TextView> = android.view.inspector.WindowInspector.getGlobalWindowViews()
        .flatMap(::all).filterIsInstance<TextView>().filter { it.isShown && it !is Button && it.text.toString() in listOf("Save", "Disabled") }

    private fun popup(label: String) = popupLabels().single { it.text.toString() == label }

    private fun nativePopupColor(disabled: Boolean): Int {
        val current = android.view.ContextThemeWrapper(host.context!!.createConfigurationContext(host.context!!.resources.configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val reference = com.google.android.material.appbar.MaterialToolbar(current)
        val row = android.view.LayoutInflater.from(reference.context).inflate(androidx.appcompat.R.layout.abc_popup_menu_item_layout, null)
        val label = row.findViewById<TextView>(androidx.appcompat.R.id.title)
        return label.textColors.getColorForState(if (disabled) intArrayOf(-android.R.attr.state_enabled)
            else intArrayOf(android.R.attr.state_enabled), label.currentTextColor)
    }

    private fun openMenu() {
        tapView { all(bar().toolbar).single { it.isShown && it.contentDescription?.toString() == "More options" } }
        await("popup Save and Disabled fully visible") {
            popupLabels().size == 2 && popupLabels().all {
                val bounds = Rect()
                it.getGlobalVisibleRect(bounds) && bounds.width() == it.width && bounds.height() == it.height
            }
        }
    }

    private fun closeMenu() {
        tapView { views().filterIsInstance<TextView>().single { it.isShown && it.text.startsWith("Callbacks ") } }
        await("popup dismissed and owner focused") {
            popupLabels().isEmpty() && (host.context as android.app.Activity).hasWindowFocus()
        }
    }

    private fun verifyPopup(name: String) {
        main {
            assertEquals("enabled menu matches independent MDC", nativePopupColor(false), popup("Save").currentTextColor)
            assertEquals("disabled menu matches independent MDC", nativePopupColor(true), popup("Disabled").currentTextColor)
            android.util.Log.i("OverflowAcceptance", "$name Save=${Integer.toHexString(popup("Save").currentTextColor)} Disabled=${Integer.toHexString(popup("Disabled").currentTextColor)}" )
        }
        capture(name)
    }

    @Test fun overflowThemeDefaultsExplicitClearingAndInput() {
        try {
            shell("wm size 960x2142")
            shell("cmd uimode night no")
            launch()
            openMenu(); verifyPopup("overflow-cold-light"); closeMenu()
            val toolbar = main { bar().toolbar }; val leading = main { lead() }
            val save = main { bar().toolbar.menu.getItem(1) }
            tapView(::lead)
            await("leading once") { status().startsWith("Callbacks 1 / 0;") }
            openMenu()
            tapView { popup("Disabled") }
            main { assertTrue(status().contains("save 0;")); assertTrue(status().startsWith("Callbacks 1 / 0;")) }
            closeMenu()
            shell("cmd uimode night yes")
            await("dark configuration") { host.context!!.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK == android.content.res.Configuration.UI_MODE_NIGHT_YES }
            openMenu(); verifyPopup("overflow-mounted-dark")
            shell("cmd uimode night no")
            await("light configuration while popup open") { host.context!!.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK == android.content.res.Configuration.UI_MODE_NIGHT_NO }
            await("retained toolbar native theme refreshed") {
                val row = android.view.LayoutInflater.from(bar().toolbar.context).inflate(
                    androidx.appcompat.R.layout.abc_popup_menu_item_layout, null)
                row.findViewById<TextView>(androidx.appcompat.R.id.title).currentTextColor == nativePopupColor(false)
            }
            val popupRemains = main { popupLabels().isNotEmpty() }
            main {
                android.util.Log.i("OverflowAcceptance", "system-theme popup remains=$popupRemains")
            }
            capture("overflow-open-theme-change")
            val settledPopupRemains = main { popupLabels().isNotEmpty() }
            main { android.util.Log.i("OverflowAcceptance", "settled system-theme popup remains=$settledPopupRemains") }
            if (settledPopupRemains) closeMenu()
            openMenu(); verifyPopup("overflow-reopened-light"); closeMenu()
            shell("cmd uimode night yes")
            await("dark again") { host.context!!.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK == android.content.res.Configuration.UI_MODE_NIGHT_YES }
            // Native menu representation remains native, even when its visible button is explicitly styled.
            for (mode in listOf(1, 2, 0)) {
                tap("Action style")
                await("action style $mode") { status().contains("actionStyle $mode") }
                openMenu(); verifyPopup("overflow-style-$mode-dark"); closeMenu()
            }
            tap("Update")
            await("current callback replaced") { bar().toolbar.title.toString() == "Updated Chats" }
            openMenu(); tapView { popup("Save") }
            await("current Save once") { status().contains("save 10;") }
            tap("RTL")
            await("RTL") { bar().toolbar.layoutDirection == View.LAYOUT_DIRECTION_RTL }
            verify("overflow-leading-rtl")
            openMenu(); verifyPopup("overflow-dark-rtl"); tapView { popup("Save") }
            await("RTL Save once") { status().contains("save 20;") }
            tapView(::lead)
            await("RTL leading current callback once") { status().startsWith("Callbacks 11 / 0;") }
            main { assertSame(toolbar, bar().toolbar); assertSame(leading, lead()); assertSame(save, bar().toolbar.menu.getItem(1)) }
        } finally {
            shell("wm size reset")
            shell("cmd uimode night yes")
        }
    }

    @Test fun explicitVisibleActionStyleAndClearing() {
        try {
            shell("wm size 1600x2142")
            shell("cmd uimode night yes")
            launch()
            val item = main { bar().toolbar.menu.getItem(1) }
            val control = main { item.actionView as com.google.android.material.button.MaterialButton }
            await("visible configured Save") { control.isShown && control.width > 0 }
            for (mode in listOf(1, 2, 0)) {
                tap("Action style")
                await("action style $mode") { status().contains("actionStyle $mode") }
                main {
                    val reference = com.google.android.material.button.MaterialButton(control.context,
                        null, androidx.appcompat.R.attr.borderlessButtonStyle)
                    assertEquals("explicit/shared foreground or current native clear", if (mode == 1)
                        0xffffc107.toInt() else reference.currentTextColor, control.currentTextColor)
                    assertEquals("explicit background or current native clear", if (mode != 0)
                        0xff006a60.toInt() else reference.backgroundTintList!!.defaultColor,
                        control.backgroundTintList!!.defaultColor)
                    assertSame(control, item.actionView)
                }
                capture("overflow-visible-style-$mode")
            }
            tapView { control }
            await("visible Save once") { status().contains("save 1;") }
            tap("Enable")
            await("disabled visible and menu") { !control.isEnabled && !item.isEnabled }
            main {
                val reference = com.google.android.material.button.MaterialButton(control.context,
                    null, androidx.appcompat.R.attr.borderlessButtonStyle).apply { isEnabled = false }
                assertEquals("native disabled foreground after clear", reference.currentTextColor, control.currentTextColor)
            }
            capture("overflow-visible-disabled")
            tap("Enable")
            await("enabled visible and menu restored") { control.isEnabled && item.isEnabled }
        } finally {
            shell("wm size reset")
            shell("cmd uimode night yes")
        }
    }

    @Test fun coldDarkOverflow() {
        try {
            shell("wm size 960x2142")
            shell("cmd uimode night yes")
            launch()
            openMenu(); verifyPopup("overflow-cold-dark"); closeMenu()
        } finally {
            shell("wm size reset")
            shell("cmd uimode night yes")
        }
    }

}

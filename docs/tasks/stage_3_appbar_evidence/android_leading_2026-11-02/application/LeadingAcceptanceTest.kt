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
class LeadingAcceptanceTest {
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
        return rect.exactCenterX() to rect.exactCenterY()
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

    @Test fun variantsPlacementUpdatesAndRealInput() {
        launch()
        val original = main { bar().toolbar }
        for (variant in listOf(2, 3, 4, 5, 6, 0, 1)) {
            await("variant $variant") { status().contains("variant $variant;") }
            verify("variant-$variant-ltr")
            tapView(::lead)
            await("one leading activation $variant") { status().startsWith("Callbacks ${if (variant >= 2) variant - 1 else variant + 6} / 0;") }
            tap("Variant")
        }
        await("restored image-and-text") { status().contains("variant 2;") }
        val leading = main { lead() }
        tap("Update")
        await("title and callback update") { bar().toolbar.title.toString() == "Updated Chats" }
        tapView(::lead)
        await("only current callback") { status().startsWith("Callbacks 17 / 0;") }
        tapView { all(bar().toolbar).single { it.isShown && it.contentDescription?.toString() == "Camera" } }
        await("distinct action callback") { status().startsWith("Callbacks 17 / 10;") }
        tap("Style"); await("explicit style retained control") { lead() === leading }
        verify("explicit-style")
        tap("Style"); tap("Enable")
        await("disabled") { !lead().isEnabled }
        tapView(::lead)
        main { assertTrue(status().startsWith("Callbacks 17 / 10;")) }
        tap("Enable")
        tap("RTL"); await("RTL") { bar().toolbar.layoutDirection == View.LAYOUT_DIRECTION_RTL }
        verify("medium-rtl")
        tap("Size"); await("large") { status().contains("size 2;") }
        verify("large-rtl")
        main { assertSame(original, bar().toolbar) }
        tap("Size"); await("standard") { status().contains("size 0;") }
        verify("standard-rtl")
        // Standard crosses the existing envelope/leaf Element boundary.
        tap("RTL"); tap("Size"); tap("Static")
        await("static medium") { host.registry.values.none { it is NativelyAppBarEnvelope && it.isShown } }
        verify("static-medium-ltr")
        // Static/structural wrapper changes can remount the leaf; ordinary updates above cannot.
        tap("Size"); await("static large") { status().contains("size 2;") }
        verify("static-large-ltr")
    }

    @Test fun nativeCollapseNavigationAndSearchCoexistence() {
        launch()
        verify("expanded-medium")
        val toolbar = main { bar().toolbar }; val leading = main { lead() }
        val envelope = main { host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().single { it.isShown } }
        main { envelope.appBarLayout.setExpanded(false, true) }
        await("native collapse completes") {
            val behavior = (envelope.appBarLayout.layoutParams as androidx.coordinatorlayout.widget.CoordinatorLayout.LayoutParams).behavior as AppBarLayout.Behavior
            behavior.topAndBottomOffset == -envelope.appBarLayout.totalScrollRange
        }
        verify("collapsed-medium")
        main { assertSame(toolbar, bar().toolbar); assertSame(leading, lead()); envelope.appBarLayout.setExpanded(true, true) }
        await("expanded") {
            ((envelope.appBarLayout.layoutParams as androidx.coordinatorlayout.widget.CoordinatorLayout.LayoutParams).behavior as AppBarLayout.Behavior).topAndBottomOffset == 0
        }
        tap("Search")
        await("native search entry") { host.registry.values.any { it is NativelyAppBarSearch } }
        verify("search-closed")
        val search = main { host.registry.values.filterIsInstance<NativelyAppBarSearch>().single() }
        tapView { search.searchBar }
        await("search shown") { search.searchView.currentTransitionState == com.google.android.material.search.SearchView.TransitionState.SHOWN }
        capture("search-open")
        instrumentation.sendStringSync("report")
        await("native editing") { search.searchView.editText.text.toString() == "report" }
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        await("search dismissed") { search.searchView.currentTransitionState == com.google.android.material.search.SearchView.TransitionState.HIDDEN }
        verify("search-dismissed")
        main { assertSame(toolbar, bar().toolbar); assertSame(leading, lead()) }
        tap("Search"); tap("Push page")
        await("pushed page") { bar().toolbar !== toolbar }
        tap("Mode")
        await("native up") { bar().toolbar.navigationIcon != null && (bar().toolbar.parent as ViewGroup).childCount == 1 }
        capture("automatic-up")
        tap("Mode"); await("no leading") { bar().toolbar.navigationIcon == null }
        tap("Mode"); await("explicit leading restored") { (bar().toolbar.parent as ViewGroup).childCount == 2 }
        tapView(::lead)
        await("explicit leading does not pop") { status().startsWith("Callbacks 1 / 0;") }
        tap("Mode"); tapView(::lead)
        await("automatic up popped") { bar().toolbar === toolbar }
        verify("returned-page")
    }
    private fun shell(command: String) {
        instrumentation.uiAutomation.executeShellCommand(command).use { descriptor ->
            java.io.FileInputStream(descriptor.fileDescriptor).readBytes()
        }
    }

    private fun nativeTextColor(): Int {
        val context = host.context!!
        val theme = androidx.appcompat.view.ContextThemeWrapper(
            context.createConfigurationContext(context.resources.configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
        )
        return com.google.android.material.button.MaterialButton(theme, null,
            androidx.appcompat.R.attr.borderlessButtonStyle).currentTextColor
    }

    @Test fun retainedThemeScaleAndIntegratedSearch() {
        launch()
        val toolbar = main { bar().toolbar }; val leading = main { lead() as Button }
        try {
            shell("cmd uimode night no")
            await("light native colors") {
                host.context!!.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
                    android.content.res.Configuration.UI_MODE_NIGHT_NO && leading.currentTextColor == nativeTextColor()
            }
            val light = main { leading.currentTextColor }
            verify("retained-light")
            shell("cmd uimode night yes")
            await("dark native colors") { leading.currentTextColor != light && leading.currentTextColor == nativeTextColor() }
            verify("retained-dark")
            main { assertSame(toolbar, bar().toolbar); assertSame(leading, lead()) }
            tap("Style")
            await("explicit foreground") { leading.currentTextColor == android.graphics.Color.WHITE }
            shell("cmd uimode night no")
            await("explicit survives light") {
                host.context!!.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK ==
                    android.content.res.Configuration.UI_MODE_NIGHT_NO && leading.currentTextColor == android.graphics.Color.WHITE
            }
            tap("Style")
            await("native foreground restored") { leading.currentTextColor == light }
            val initialTextSize = main { leading.textSize }
            shell("settings put system font_scale 1.5")
            await("larger rendered text") { leading.textSize > initialTextSize }
            tap("RTL")
            verify("larger-text-rtl-light")
            val pressedPoint = main { point(lead()) }
            val down = SystemClock.uptimeMillis()
            touch(MotionEvent.ACTION_DOWN, down, pressedPoint)
            capture("larger-text-leading-pressed")
            touch(MotionEvent.ACTION_UP, down, pressedPoint)
            await("current callback with scale") { status().startsWith("Callbacks 1 / 0;") }
            tap("Search"); tap("Placement")
            await("integrated native field") {
                host.registry.values.filterIsInstance<NativelyAppBarSearch>().single().searchBar.parent === toolbar
            }
            verify("integrated-search-rtl")
            val search = main { host.registry.values.filterIsInstance<NativelyAppBarSearch>().single() }
            tapView { search.searchBar }
            await("integrated search shown") { search.searchView.currentTransitionState ==
                com.google.android.material.search.SearchView.TransitionState.SHOWN }
            capture("integrated-search-active")
            instrumentation.sendStringSync("report")
            await("integrated editing") { search.searchView.editText.text.toString() == "report" }
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            await("integrated search hidden") { search.searchView.currentTransitionState ==
                com.google.android.material.search.SearchView.TransitionState.HIDDEN }
            main { assertSame(toolbar, bar().toolbar); assertSame(leading, lead()) }
            verify("integrated-search-dismissed")
        } finally {
            shell("settings put system font_scale 1.0")
            shell("cmd uimode night yes")
        }
    }

    @Test fun narrowCrowdingKeepsDistinctLeadingAndOverflowTargets() {
        try {
            shell("wm size 960x2142")
            launch()
            await("narrow viewport") { bar().toolbar.parent.let { it as View }.width == 960 }
            verify("narrow-medium")
            tapView(::lead)
            await("narrow leading once") { status().startsWith("Callbacks 1 / 0;") }
            tapView { all(bar().toolbar).single { it.isShown && it.contentDescription?.toString() == "Camera" } }
            await("narrow Camera once") { status().startsWith("Callbacks 1 / 1;") }
            tapView { all(bar().toolbar).single { it.isShown && it.contentDescription?.toString() == "More options" } }
            fun node(label: String): android.view.accessibility.AccessibilityNodeInfo? {
                fun find(n: android.view.accessibility.AccessibilityNodeInfo): android.view.accessibility.AccessibilityNodeInfo? {
                    if (n.text?.toString() == label) return n
                    for (index in 0 until n.childCount) n.getChild(index)?.let { find(it)?.let { found -> return found } }
                    return null
                }
                return instrumentation.uiAutomation.rootInActiveWindow?.let(::find)
            }
            val end = SystemClock.uptimeMillis() + 10000
            while (node("Disabled") == null && SystemClock.uptimeMillis() < end) SystemClock.sleep(30)
            val disabledLabel = node("Disabled")!!
            var disabledItem = disabledLabel
            while (!disabledItem.isClickable && !disabledItem.isFocusable && disabledItem.parent != null) {
                disabledItem = disabledItem.parent
            }
            android.util.Log.i("LeadingAcceptance", "overflow label enabled=${disabledLabel.isEnabled}; item=${disabledItem.className} enabled=${disabledItem.isEnabled}")
            assertFalse("Native overflow action row disabled state", disabledItem.isEnabled)
            val disabledBounds = Rect(); disabledItem.getBoundsInScreen(disabledBounds)
            val disabledPoint = disabledBounds.exactCenterX() to disabledBounds.exactCenterY()
            val disabledDown = SystemClock.uptimeMillis()
            touch(MotionEvent.ACTION_DOWN, disabledDown, disabledPoint)
            touch(MotionEvent.ACTION_UP, disabledDown, disabledPoint)
            instrumentation.waitForIdleSync()
            main { assertTrue(status().startsWith("Callbacks 1 / 1;")) }
            val save = node("Save")!!
            val bounds = Rect(); save.getBoundsInScreen(bounds)
            capture("narrow-overflow")
            val p = bounds.exactCenterX() to bounds.exactCenterY()
            val down = SystemClock.uptimeMillis()
            touch(MotionEvent.ACTION_DOWN, down, p); touch(MotionEvent.ACTION_UP, down, p)
            await("overflow Save once without leading activation") { status().startsWith("Callbacks 1 / 2;") }
        } finally {
            shell("wm size reset")
        }
    }

}

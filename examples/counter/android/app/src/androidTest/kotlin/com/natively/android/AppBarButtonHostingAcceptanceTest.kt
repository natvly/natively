package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.ImageButton
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Real Dart fixture, JNI mutations, native placement and pointer input. */
class AppBarButtonHostingAcceptanceTest {
    @Test fun allConstructorsInBothSlots() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().last { it.isShown }
        fun find(view: View, label: String): View? {
            if (view.isShown && (view.contentDescription?.toString() == label ||
                (view is TextView && view.text.toString() == label))) return view
            if (view is ViewGroup) for (i in 0 until view.childCount) find(view.getChildAt(i), label)?.let { return it }
            return null
        }
        fun body(label: String) = host.registry.values.filterIsInstance<Button>()
            .last { it.isShown && it.text.toString() == label }
        fun item(label: String): View = find(bar().toolbar, label)!!
        fun text(label: String) = host.registry.values.filterIsInstance<TextView>().any { it.isShown && it.text.toString() == label }
        fun tap(get: () -> View) {
            await("Navigation idle") { host.pageNavigators.values.all { it.isIdle } }
            val point = main {
                val view = get()
                assertTrue(view.isShown && view.isEnabled && view.width > 0 && view.height > 0)
                val xy = IntArray(2); view.getLocationOnScreen(xy)
                (xy[0] + view.width / 2f) to (xy[1] + view.height / 2f)
            }
            val time = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(time, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        await("Home attached") { host.registry.values.filterIsInstance<Button>().any { it.isShown && it.text.toString() == "Open hosted buttons" } }
        tap { body("Open hosted buttons") }
        for (variant in 0..6) {
            await("Variant $variant") { text("Variant $variant generation 0") }
            await("Navigation settled before geometry") { host.pageNavigators.values.all { it.isIdle } }
            val lead = main { item("Lead 0") }
            val action = main { item("Action 0") }
            main {
                val toolbar = bar().toolbar
                for (control in listOf(lead, action)) {
                    val bounds = android.graphics.Rect()
                    assertTrue(control.getGlobalVisibleRect(bounds))
                    assertTrue("variant=$variant label=${control.contentDescription} allocated=${control.width} visible=${bounds.width()} rect=$bounds", kotlin.math.abs(control.width - bounds.width()) <= 1)
                    assertTrue("Visible height differs only by pixel rounding", kotlin.math.abs(control.height - bounds.height()) <= 1)
                    assertTrue(control.width > 0 && control.height > 0)
                }
                if (variant == 3) assertNotNull(toolbar.navigationIcon) else assertNull(toolbar.navigationIcon)
            }
            // Compare resolved state colors with independently themed MDC controls,
            // while the real Dart/JNI controls stay mounted in both toolbar slots.
            val originalNight = instrumentation.targetContext.resources.configuration.uiMode and
                android.content.res.Configuration.UI_MODE_NIGHT_MASK
            try {
                for ((palettePhase, dark) in listOf(true, false, true).withIndex()) {
                    android.os.ParcelFileDescriptor.AutoCloseInputStream(
                        instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}")
                    ).use { it.readBytes() }
                    val attribute = when (variant) {
                        1, 2 -> androidx.appcompat.R.attr.borderlessButtonStyle
                        4 -> com.google.android.material.R.attr.materialIconButtonFilledStyle
                        5 -> com.google.android.material.R.attr.materialIconButtonFilledTonalStyle
                        6 -> com.google.android.material.R.attr.materialIconButtonOutlinedStyle
                        else -> null
                    }
                    if (attribute != null) {
                        val reference = main {
                            com.google.android.material.button.MaterialButton(android.view.ContextThemeWrapper(
                                instrumentation.targetContext, if (dark)
                                    com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                                else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar),
                                null, attribute)
                        }
                        await("Variant $variant palette dark=$dark") {
                            listOf(item("Lead 0"), item("Action 0")).all {
                                (it as com.google.android.material.button.MaterialButton).textColors.defaultColor ==
                                    reference.textColors.defaultColor
                            }
                        }
                        main {
                            assertSame(lead, item("Lead 0")); assertSame(action, item("Action 0"))
                            for (control in listOf(lead, action)) {
                                val button = control as com.google.android.material.button.MaterialButton
                                for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                                    intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed),
                                    intArrayOf(-android.R.attr.state_enabled))) {
                                    assertEquals(reference.textColors.getColorForState(state, 0),
                                        button.textColors.getColorForState(state, 0))
                                    assertEquals(reference.iconTint?.getColorForState(state, 0),
                                        button.iconTint?.getColorForState(state, 0))
                                }
                            }
                        }
                    }
                    android.util.Log.i("NativelyPalette", "HOSTED variant=$variant dark=$dark materialReference=${attribute != null}")
                    if (palettePhase < 2) {
                        SystemClock.sleep(250)
                        val capture = instrumentation.uiAutomation.takeScreenshot()
                        java.io.File(instrumentation.targetContext.getExternalFilesDir(null),
                            "hosted-palette-$variant-${if (dark) "dark" else "light"}.png").outputStream().use {
                            capture.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                        }
                        capture.recycle()
                    }
                }
            } finally {
                android.os.ParcelFileDescriptor.AutoCloseInputStream(
                    instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (originalNight == android.content.res.Configuration.UI_MODE_NIGHT_YES) "yes" else "no"}")
                ).use { it.readBytes() }
            }
            tap { item("Lead 0") }; tap { item("Action 0") }; tap { item("System Add") }
            await("Primary callbacks once") { text("Counts 1/1/1") }
            tap { body("Update callback") }
            tap { item("Lead 1") }; tap { item("Action 1") }
            await("Current callback once") { text("Counts 3/3/1") }
            assertSame(lead, main { item("Lead 1") })
            assertSame(action, main { item("Action 1") })
            tap { body("Toggle enabled") }
            await("Disabled") { !item("Lead 1").isEnabled && !item("Action 1").isEnabled }
            tap { body("Toggle enabled") }
            tap { body("Toggle RTL") }
            await("RTL") { bar().toolbar.layoutDirection == View.LAYOUT_DIRECTION_RTL }
            tap { item("Lead 1") }
            await("RTL callback") { text("Counts 5/3/1") }
            tap { body("Toggle RTL") }
            if (variant == 3) {
                tap { body("Toggle style") }; tap { item("Action 1") }
                tap { body("Toggle style") }; tap { item("Action 1") }
                await("System/control/system callbacks") { text("Counts 5/7/1") }
            }
            if (variant >= 3) {
                val initialAction = if (variant == 3) 7 else 3
                val materialBackground = main { item("Action 1").background?.constantState }
                for (phase in 1..4) {
                    tap { body("Next bar appearance") }
                    assertSame("iOS appearance retains Android control", action, main { item("Action 1") })
                    assertEquals("iOS appearance retains Material background", materialBackground,
                        main { item("Action 1").background?.constantState })
                    tap { item("Lead 1") }; tap { item("Action 1") }
                    await("iOS bar appearance ignored, current callbacks once") {
                        text("Counts ${5 + phase * 2}/${initialAction + phase * 2}/1")
                    }
                }
            }
            android.util.Log.i("NativelyHosting", "variant=$variant slots=pass retained=pass callbacks=pass rtl=pass")
            tap { body("Next variant") }
        }
        // A 320 dp viewport deliberately crowds text controls in both slots.
        // Let ActionMenuPresenter decide visibility; inspect its real menu and
        // send pointer input rather than invoking callbacks programmatically.
        val automation = instrumentation.uiAutomation
        fun shell(command: String) {
            automation.executeShellCommand(command).use { descriptor ->
                java.io.FileInputStream(descriptor.fileDescriptor).use { it.readBytes() }
            }
        }
        fun node(label: String): android.view.accessibility.AccessibilityNodeInfo? {
            fun search(current: android.view.accessibility.AccessibilityNodeInfo?): android.view.accessibility.AccessibilityNodeInfo? {
                if (current == null) return null
                if (current.isVisibleToUser && (current.text?.toString() == label || current.contentDescription?.toString() == label)) return current
                for (i in 0 until current.childCount) search(current.getChild(i))?.let { return it }
                return null
            }
            return search(automation.rootInActiveWindow)
        }
        fun menuNode(label: String): android.view.accessibility.AccessibilityNodeInfo {
            val end = SystemClock.uptimeMillis() + 5000
            while (node(label) == null && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            return requireNotNull(node(label)) { "Missing native menu entry $label" }
        }
        fun tapNode(label: String) {
            // Popup rows animate into place. Acquire a stable public accessibility
            // hit region before sending a real pointer event.
            val end = SystemClock.uptimeMillis() + 5000
            var previous: android.graphics.Rect? = null
            var stable = 0
            var bounds = android.graphics.Rect()
            do {
                val target = menuNode(label)
                assertTrue("$label enabled", target.isEnabled)
                bounds = android.graphics.Rect().also { target.getBoundsInScreen(it) }
                assertFalse("$label has a real hit region", bounds.isEmpty)
                stable = if (bounds == previous) stable + 1 else 0
                previous = android.graphics.Rect(bounds)
                if (stable < 3) SystemClock.sleep(50)
            } while (stable < 3 && SystemClock.uptimeMillis() < end)
            assertTrue("$label popup geometry settled", stable >= 3)
            android.util.Log.i("NativelyHosting", "tap menu=$label bounds=$bounds")
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        try {
            shell("wm size 780x1600")
            await("Narrow toolbar") { bar().toolbar.width <= 780 }
            tap { body("Next variant") }
            await("Text button variant") { text("Variant 1 generation 0") }
            tap { body("Toggle overflow") }
            tap { body("Update callback") }
            tap { item("Lead 1") }
            await("Leading callback independent") { text("Counts 2/0/0") }
            for (rtl in listOf(false, true)) {
                if (rtl) tap { body("Toggle RTL") }
                // Every visible action is disjoint from explicit leading.
                main {
                    val leadBounds = android.graphics.Rect()
                    item("Lead 1").getGlobalVisibleRect(leadBounds)
                    val toolbar = bar().toolbar
                    for (i in 0 until toolbar.menu.size()) {
                        val control = toolbar.menu.getItem(i).actionView ?: continue
                        val bounds = android.graphics.Rect()
                        if (control.isShown && control.getGlobalVisibleRect(bounds)) {
                            assertEquals(control.width, bounds.width())
                            assertFalse("Action ${toolbar.menu.getItem(i).title} parent=${control.parent} leading=$leadBounds action=$bounds width=${toolbar.width}", android.graphics.Rect.intersects(leadBounds, bounds))
                        }
                    }
                }
                val visibleAction = main { find(bar().toolbar, "Action 1") != null }
                if (visibleAction) tap { item("Action 1") } else {
                    tapNode("More options")
                    assertTrue("Current action is enabled", menuNode("Action 1").isEnabled)
                    tapNode("Action 1")
                }
                val actionCount = if (rtl) 4 else 2
                await("Crowded action invokes current callback once without leading") { text("Counts 2/$actionCount/0") }
                var overflowActivations = 0
                for (i in 0..3) {
                    val label = "Extra $i"
                    if (main { find(bar().toolbar, label) != null }) {
                        tap { item(label) }
                        android.util.Log.i("NativelyHosting", "rtl=$rtl label=$label placement=visible")
                    } else {
                        tapNode("More options")
                        assertTrue("Overflow label/state synchronized", menuNode(label).isEnabled)
                        tapNode(label)
                        overflowActivations++
                        android.util.Log.i("NativelyHosting", "rtl=$rtl label=$label placement=overflow")
                    }
                    val expectedExtras = (0..3).map { index ->
                        (if (rtl) 2 else 0) + (if (index <= i) 2 else 0)
                    }.joinToString("/")
                    await("$label callback exactly once in rtl=$rtl; expected Extras $expectedExtras") {
                        text("Extras $expectedExtras")
                    }
                }
                assertTrue("Native policy places crowded actions in overflow", overflowActivations > 0)
                val each = if (rtl) 4 else 2
                await("Distinct extra callbacks once each") { text("Extras $each/$each/$each/$each") }
                val capture = automation.takeScreenshot()
                val file = java.io.File(instrumentation.targetContext.getExternalFilesDir(null),
                    "hosting-crowded-${if (rtl) "rtl" else "ltr"}.png")
                file.outputStream().use { capture.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                capture.recycle()
            }
            tap { body("Toggle enabled") }
            val disabledOverflowLabel = main {
                (0..3).map { "Extra $it" }.first { find(bar().toolbar, it) == null }
            }
            tapNode("More options")
            assertFalse("Overflow reflects disabled action", menuNode(disabledOverflowLabel).isEnabled)
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            tap { body("Toggle enabled") }
            tap { body("Toggle RTL") }
            tap { body("Toggle overflow") }
            android.util.Log.i("NativelyHosting", "crowded width=320dp rtl=pass currentCallbacks=pass disabled=pass distinctExtras=4/4/4/4 leading=2 action=4 wrongTarget=0")
        } finally {
            shell("wm size reset")
        }
        tap { body("Toggle explicit") }
        await("Implied up restored") { bar().toolbar.navigationIcon != null }
        tap { body("Toggle implied") }
        await("Implied up suppressed") { bar().toolbar.navigationIcon == null }
        tap { body("Toggle implied") }
        fun navigation(): View = bar().toolbar.let { toolbar ->
            (0 until toolbar.childCount).map { toolbar.getChildAt(it) }.filterIsInstance<ImageButton>()
                .single { it.drawable === toolbar.navigationIcon }
        }
        tap { navigation() }
        await("Native up popped") { bar().toolbar.title.toString() == "Hosting home" }
    }
    @Test fun overflowRequiresPrimaryButVisibleLongPressRemainsEnabled() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        fun body(label: String) = host.registry.values.filterIsInstance<Button>()
            .last { it.isShown && it.text.toString() == label }
        fun text(label: String) = host.registry.values.filterIsInstance<TextView>()
            .any { it.isShown && it.text.toString() == label }
        fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().last { it.isShown }
        fun pointer(x: Float, y: Float, hold: Long = 0) {
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                if (action == MotionEvent.ACTION_UP && hold > 0) SystemClock.sleep(hold)
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
                event.source = InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        fun tap(label: String) {
            await("Navigation idle") { host.pageNavigators.values.all { it.isIdle } }
            val point = main {
                val view = body(label)
                val xy = IntArray(2); view.getLocationOnScreen(xy)
                (xy[0] + view.width / 2f) to (xy[1] + view.height / 2f)
            }
            pointer(point.first, point.second)
        }
        val automation = instrumentation.uiAutomation
        fun node(label: String): android.view.accessibility.AccessibilityNodeInfo? {
            fun search(current: android.view.accessibility.AccessibilityNodeInfo?): android.view.accessibility.AccessibilityNodeInfo? {
                if (current == null) return null
                if (current.isVisibleToUser && (current.text?.toString() == label || current.contentDescription?.toString() == label)) return current
                for (i in 0 until current.childCount) search(current.getChild(i))?.let { return it }
                return null
            }
            return search(automation.rootInActiveWindow)
        }
        fun menu(label: String): android.view.accessibility.AccessibilityNodeInfo {
            val end = SystemClock.uptimeMillis() + 5000
            while (node(label) == null && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            return requireNotNull(node(label)) { "No menu entry $label" }
        }
        fun menuTap(label: String) {
            var old = android.graphics.Rect()
            var stable = 0
            val end = SystemClock.uptimeMillis() + 5000
            while (stable < 3 && SystemClock.uptimeMillis() < end) {
                val bounds = android.graphics.Rect().also { menu(label).getBoundsInScreen(it) }
                stable = if (bounds == old) stable + 1 else 0
                old = bounds
                SystemClock.sleep(50)
            }
            assertTrue("Stable menu hit target $label", stable >= 3)
            pointer(old.exactCenterX(), old.exactCenterY())
        }
        await("Home") { text("Open primary buttons") }
        tap("Open primary buttons")
        await("Fixture attached") { text("Primary counts 0/0 generation 0") }
        await("Navigation settled before long press") { host.pageNavigators.values.all { it.isIdle } }
        await("Visible long-press control") {
            val item = bar().toolbar.menu.findItem(bar().toolbar.menu.getItem(0).itemId)
            item.actionView?.isShown == true
        }
        val point = main {
            val control = bar().toolbar.menu.getItem(0).actionView!!
            assertTrue(control.isEnabled)
            val xy = IntArray(2); control.getLocationOnScreen(xy)
            (xy[0] + control.width / 2f) to (xy[1] + control.height / 2f)
        }
        pointer(point.first, point.second, 700)
        await("Visible long press once without primary") { text("Primary counts 0/1 generation 0") }
        tap("Toggle crowd")
        await("Target placed in native overflow") {
            (0 until bar().toolbar.menu.size()).map { bar().toolbar.menu.getItem(it) }
                .single { it.title.toString() == "Press action" }.actionView?.isShown != true
        }
        menuTap("More options")
        assertFalse("Long press alone cannot enable menu activation", menu("Press action").isEnabled)
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        tap("Toggle primary")
        menuTap("More options")
        assertTrue(menu("Press action").isEnabled)
        menuTap("Press action")
        await("Initial primary once") { text("Primary counts 1/1 generation 0") }
        tap("Replace primary")
        menuTap("More options")
        menuTap("Press action")
        await("Only replacement primary once") { text("Primary counts 3/1 generation 1") }
        tap("Toggle primary")
        menuTap("More options")
        assertFalse("Callback-only removal disables menu", menu("Press action").isEnabled)
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        tap("Toggle primary")
        tap("Toggle enabled")
        menuTap("More options")
        assertFalse("Disabled remains disabled", menu("Press action").isEnabled)
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
        tap("Toggle presence")
        await("Removed action absent") {
            (0 until bar().toolbar.menu.size()).none { bar().toolbar.menu.getItem(it).title.toString() == "Press action" }
        }
        android.util.Log.i("NativelyHosting", "primaryOverflow visibleLongPress=1 initial=1 replacement=2 callbackOnlyRemoval=disabled disabled=disabled removed=pass")
    }

}

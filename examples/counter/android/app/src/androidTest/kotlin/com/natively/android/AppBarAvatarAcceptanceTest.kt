package com.natively.android

import android.content.Intent
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import org.json.JSONArray
import org.json.JSONObject

/** Separate app_bar_avatar_main.dart fixture; all activation uses native input. */
class AppBarAvatarAcceptanceTest {
    private fun touch(view: View) {
        val i = InstrumentationRegistry.getInstrumentation()
        i.runOnMainSync { view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true) }
        SystemClock.sleep(250)
        val xy = IntArray(2)
        i.runOnMainSync { view.getLocationOnScreen(xy) }
        val start = SystemClock.uptimeMillis()
        for (kind in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), kind,
                xy[0] + view.width / 2f, xy[1] + view.height / 2f, 0)
            try { i.sendPointerSync(event) } finally { event.recycle() }
        }
        SystemClock.sleep(400)
    }

    @Test fun alreadyOpenOverflowUsesCurrentStateAndRemoval() {
        val i = InstrumentationRegistry.getInstrumentation()
        val automation = i.uiAutomation
        i.startActivitySync(Intent(i.targetContext, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            i.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun waitFor(label: String, read: () -> Boolean) {
            val until = SystemClock.uptimeMillis() + 20000
            while (!main(read) && SystemClock.uptimeMillis() < until) SystemClock.sleep(80)
            assertTrue(label, main(read))
        }
        fun body(name: String) = main { host.registry.values.filterIsInstance<Button>().last { it.text == name } }
        fun all(view: View): List<View> = listOf(view) + if (view is android.view.ViewGroup)
            (0 until view.childCount).flatMap { all(view.getChildAt(it)) } else emptyList()
        waitFor("mounted") { host.registry.values.filterIsInstance<Button>().any { it.text == "Arm overflow changes" } }
        touch(body("Toggle overflow"))
        val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single().toolbar }
        val obsolete = main { (0 until bar.menu.size()).map { bar.menu.getItem(it) }.single { it.title == "Person 7 generation 0" } }
        touch(body("Arm overflow changes"))
        touch(main { all(bar).single { it.contentDescription == "More options" } })
        waitFor("open menu update disabled") { obsolete.title == "Person 7 generation 1" && !obsolete.isEnabled }
        assertFalse("disabled stale item cannot activate", main { bar.menu.performIdentifierAction(obsolete.itemId, 0) })
        waitFor("open menu re-enabled and selected") { obsolete.title == "Person 7 generation 2" && obsolete.isEnabled && obsolete.isChecked }
        android.util.Log.i("AVATAR_OVERFLOW", "enabled showing=${main { bar.isOverflowMenuShowing }}")
        var menuRoot = automation.rootInActiveWindow
        val rootDeadline = SystemClock.uptimeMillis() + 2000
        while (menuRoot == null && SystemClock.uptimeMillis() < rootDeadline) {
            SystemClock.sleep(100); menuRoot = automation.rootInActiveWindow
        }
        assertNotNull("active native overflow window", menuRoot)
        val rows = menuRoot!!.findAccessibilityNodeInfosByText("Person 7 generation 2")
        assertTrue("native open overflow refreshes its label", rows.isNotEmpty())
        assertTrue(rows.first().isEnabled)
        assertTrue(rows.first().performAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_CLICK))
        waitFor("replacement callback once") { host.registry.values.filterIsInstance<TextView>().any { it.text == "Activations 1 · generation 2" } }
        touch(main { all(bar).single { it.contentDescription == "More options" } })
        waitFor("items removed while open") { (0 until bar.menu.size()).none { bar.menu.getItem(it) === obsolete } }
        assertFalse("removed menu id cannot activate", main { bar.menu.performIdentifierAction(obsolete.itemId, 0) })
        waitFor("removed callback stays silent") { host.registry.values.filterIsInstance<TextView>().any { it.text == "Activations 1 · generation 3" } }
        println("AVATAR_OPEN_OVERFLOW_PASS nativeRefresh=true disabled=true callbackReplacement=true removed=true")
    }

    /** Run with TalkBack enabled and the retained public emulator touch driver. */
    @Test fun talkBackTraversalActivationAndSearchRestoration() {
        val i = InstrumentationRegistry.getInstrumentation()
        val automation = i.getUiAutomation(android.app.UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
        i.startActivitySync(Intent(i.targetContext, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun focus(): String {
            val node = automation.rootInActiveWindow?.findFocus(android.view.accessibility.AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
            return "${node?.text}/${node?.contentDescription}/${node?.isEnabled}"
        }
        fun gesture(kind: String) {
            android.util.Log.i("SEARCH_A11Y", "GESTURE $kind")
            SystemClock.sleep(1400)
            android.util.Log.i("SEARCH_A11Y", "FOCUS ${focus()}")
        }
        fun acquire(label: String) {
            var attempts = 0
            while (!focus().contains(label, true) && attempts++ < 35) gesture("RIGHT")
            assertTrue("Traversal reaches $label: ${focus()}", focus().contains(label, true))
        }
        SystemClock.sleep(2000)
        gesture("EXPLORE 370 150")
        val seen = mutableListOf(focus())
        repeat(8) { gesture("RIGHT"); seen.add(focus()) }
        assertTrue("title name traversable: $seen", seen.any { it.contains("Alex Brown") })
        assertTrue("title status traversable: $seen", seen.any { it.contains("Available") })
        assertFalse("decorative initials excluded: $seen", seen.any { it.startsWith("AB/") })
        acquire("Open profile 0")
        gesture("DOUBLE_TAP")
        fun count(value: Int): Boolean {
            var found = false
            i.runOnMainSync { found = host.registry.values.filterIsInstance<TextView>().any { it.text == "Activations $value · generation 0" } }
            return found
        }
        assertTrue("named primary activation once", count(1))
        acquire("Toggle enabled"); gesture("DOUBLE_TAP")
        acquire("Open profile 0")
        assertTrue("disabled action discoverable", focus().endsWith("/false"))
        gesture("DOUBLE_TAP")
        assertTrue("disabled activation silent", count(1))
        acquire("Toggle enabled"); gesture("DOUBLE_TAP")
        acquire("Open search"); gesture("DOUBLE_TAP")
        acquire("Close search"); gesture("DOUBLE_TAP")
        SystemClock.sleep(1000)
        android.util.Log.i("SEARCH_A11Y", "RESTORED ${focus()}")
        assertFalse("dismissed result loses focus", focus().contains("Close search"))
        acquire("Open profile 0"); gesture("DOUBLE_TAP")
        assertTrue("restored control activates once", count(2))
        android.util.Log.i("SEARCH_A11Y", "PASS avatar traversal, decorative exclusion, activation, disable and restoration")
    }

    @Test fun vmReloadRetainsNativeObjectsAndRestartReleasesThem() {
        val i = InstrumentationRegistry.getInstrumentation()
        i.startActivitySync(Intent(i.targetContext, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            i.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun waitFor(label: String, read: () -> Boolean) {
            val until = SystemClock.uptimeMillis() + 150000
            while (!main(read) && SystemClock.uptimeMillis() < until) SystemClock.sleep(100)
            assertTrue(label, main(read))
        }
        fun slot() = host.registry.values.mapNotNull { it.parent as? NativelySubtreeSlot }
            .firstOrNull { it.button?.contentDescription == "Open profile 0" }
        waitFor("fixture mounted") { slot()?.root != null }
        val original = main { java.lang.ref.WeakReference(slot()!!.root!!) to java.lang.ref.WeakReference(slot()!!.button!!) }
        val identities = main { listOf(System.identityHashCode(original.first.get()), System.identityHashCode(original.second.get())) }
        android.util.Log.i("AVATAR_VM", "READY roots=$identities")
        waitFor("actual VM-service source change") { host.registry.values.filterIsInstance<Button>().any { it.text == "Updated content and callback" } }
        assertSame(original.first.get(), main { slot()!!.root })
        assertSame(original.second.get(), main { slot()!!.button })
        android.util.Log.i("AVATAR_VM", "RELOAD_RETAINED roots=$identities")
        waitFor("hot restart creates fresh native root") { slot()?.root != null && slot()!!.root !== original.first.get() }
        repeat(5) { System.gc(); System.runFinalization(); SystemClock.sleep(200) }
        assertNull("restart releases old native root", original.first.get())
        assertNull("restart releases old control and listeners", original.second.get())
        android.util.Log.i("AVATAR_VM", "RESTART_RELEASED")
    }

    @Test fun composedAvatarsUseRetainedNativeControls() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            instrumentation.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        fun body(name: String) = host.registry.values.filterIsInstance<Button>()
            .lastOrNull { it.isShown && it.text.toString() == name }
        fun slots() = host.registry.values.mapNotNull { it.parent as? NativelySubtreeSlot }.distinct()
        fun action(name: String) = slots().firstOrNull { it.button?.contentDescription?.toString() == name }?.button
        fun count(value: Int, generation: Int) = await("current callback exactly once: $value") {
            host.registry.values.filterIsInstance<TextView>().any { it.text.toString() == "Activations $value · generation $generation" }
        }
        fun tap(read: () -> View) {
            main {
                val view = read()
                view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true)
            }
            instrumentation.waitForIdleSync()
            SystemClock.sleep(150)
            val point = main {
                val view = read()
                val xy = IntArray(2)
                view.getLocationOnScreen(xy)
                val visible = Rect()
                assertTrue("native input target visible: ${view.contentDescription ?: (view as? TextView)?.text}",
                    view.getGlobalVisibleRect(visible) && visible.contains(xy[0] + view.width / 2, xy[1] + view.height / 2))
                (xy[0] + view.width / 2f) to (xy[1] + view.height / 2f)
            }
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
            instrumentation.waitForIdleSync()
            SystemClock.sleep(300)
        }
        val trace = JSONArray()
        val folder = java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "avatar").apply { mkdirs() }
        fun capture(name: String) {
            SystemClock.sleep(300)
            android.util.Log.i("AVATAR_CAPTURE", name)
            val image = instrumentation.uiAutomation.takeScreenshot()
            if (image != null) {
                java.io.File(folder, "$name.png").outputStream().use { image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                image.recycle()
            }
            main {
                val geometry = JSONArray()
                for (slot in slots()) {
                    val root = slot.root!!
                    assertTrue(root.width <= slot.preferredWidth && root.height <= slot.preferredHeight)
                    assertFalse(root.isClickable)
                    slot.button?.let {
                        assertSame(slot, it.parent)
                        assertEquals(it.z, root.z, 0.001f)
                        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS, root.importantForAccessibility)
                    }
                    geometry.put(JSONObject().put("name", slot.button?.contentDescription ?: "passive")
                        .put("preferred", JSONArray(listOf(slot.preferredWidth, slot.preferredHeight)))
                        .put("allocation", JSONArray(listOf(root.width, root.height)))
                        .put("slot", JSONArray(listOf(slot.width, slot.height)))
                        .put("root", System.identityHashCode(root)).put("control", System.identityHashCode(slot.button)))
                }
                trace.put(JSONObject().put("phase", name).put("geometry", geometry))
                java.io.File(folder, "geometry.json").writeText(trace.toString(2))
            }
        }
        await("fixture loaded") { body("Update content and callback") != null && action("Open profile 0") != null }
        await("all reservations allocated") { slots().size == 3 && slots().all { (it.root as? android.view.ViewGroup)?.childCount ?: 0 > 0 } }
        val retained = main { slots().single { it.button?.contentDescription == "Open profile 0" } }
        val root = retained.root
        val control = retained.button
        val modeManager = instrumentation.targetContext.getSystemService(android.app.UiModeManager::class.java)
        val originalNightMode = main { modeManager.nightMode }
        fun nightMode(mode: Int) {
            if (android.os.Build.VERSION.SDK_INT < 29) {
                // API24 lacks the uimode shell command. The public API23–28
                // UiModeManager contract applies this change globally.
                main { modeManager.setNightMode(mode) }
            } else {
                val value = when (mode) {
                    android.app.UiModeManager.MODE_NIGHT_YES -> "yes"
                    android.app.UiModeManager.MODE_NIGHT_NO -> "no"
                    else -> "auto"
                }
                instrumentation.uiAutomation.executeShellCommand("cmd uimode night $value").close()
            }
            SystemClock.sleep(800)
        }
        try {
            capture("initial")
            nightMode(android.app.UiModeManager.MODE_NIGHT_NO)
            assertEquals(android.content.res.Configuration.UI_MODE_NIGHT_NO,
                main { instrumentation.targetContext.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK })
            capture("native-light")
            nightMode(android.app.UiModeManager.MODE_NIGHT_YES)
            assertEquals(android.content.res.Configuration.UI_MODE_NIGHT_YES,
                main { instrumentation.targetContext.resources.configuration.uiMode and android.content.res.Configuration.UI_MODE_NIGHT_MASK })
            capture("native-dark")
            tap { body("Toggle image")!! }
            capture("decorative-image")
            tap { body("Toggle image")!! }
            tap { action("Open profile 0")!! }; count(1, 0)
            tap { body("Update content and callback")!! }
            await("updated action") { action("Open profile 1") != null }
            assertSame(control, main { action("Open profile 1") })
            assertSame(root, retained.root)
            tap { action("Open profile 1")!! }; count(11, 1)
            tap { body("Toggle actionable leading")!! }
            tap { action("Leading profile")!! }; count(21, 1)
            tap { body("Toggle enabled")!! }
            assertFalse(main { control!!.isEnabled })
            tap { control!! }; count(21, 1)
            capture("disabled")
            tap { body("Toggle enabled")!! }
            tap { body("Toggle selected")!! }
            tap { body("Toggle image")!! }
            assertSame(root, main { slots().single { it.button === control }.root })
            capture("image-selected")
            tap { body("Toggle native styling")!! }; capture("styled")
            tap { body("Toggle native styling")!! }; capture("cleared")
            tap { body("Toggle long name")!! }; capture("long")
            tap { body("Toggle larger text")!! }; capture("large-text")
            tap { body("Toggle larger text")!! }
            tap { body("Toggle long name")!! }
            tap { body("Toggle RTL")!! }; capture("rtl")
            tap { body("Toggle RTL")!! }
            instrumentation.uiAutomation.executeShellCommand("wm size 900x2000").close()
            SystemClock.sleep(1000)
            capture("narrow")
            instrumentation.uiAutomation.executeShellCommand("wm size reset").close()
            SystemClock.sleep(1000)
            tap { body("Open search")!! }
            await("search results") { body("Close search") != null }
            capture("search")
            tap { body("Close search")!! }
            capture("after-close-input")
            await("restored native action") { action("Open profile 1")?.isShown == true }
            assertSame(control, main { action("Open profile 1") })
            tap { action("Open profile 1")!! }; count(31, 1)
            capture("restored")
            tap { body("Remove or restore avatars")!! }
            await("removed association") { action("Open profile 1") == null }
            tap { body("Remove or restore avatars")!! }
            await("recreated action") { action("Open profile 1") != null }
            await("replacement root receives a fresh offer") {
                slots().filter { it.button != null }.all { (it.root as? android.view.ViewGroup)?.childCount ?: 0 > 0 }
            }
            assertNotSame(control, main { action("Open profile 1") })
            tap { action("Open profile 1")!! }; count(41, 1)
            capture("replacement")
            tap { body("Toggle ordinary title")!! }
            tap { body("Toggle large ordinary bar")!! }
            await("expanded hosted content") {
                slots().filter { it.button != null }.all {
                    val root = it.root as? android.view.ViewGroup
                    root != null && root.childCount > 0 && root.width > 0 && root.height > 0
                }
            }
            capture("ordinary-large")
            val swipeStart = SystemClock.uptimeMillis()
            for (step in 0..12) {
                val event = MotionEvent.obtain(swipeStart, SystemClock.uptimeMillis(),
                    if (step == 0) MotionEvent.ACTION_DOWN else if (step == 12) MotionEvent.ACTION_UP else MotionEvent.ACTION_MOVE,
                    600f, 2100f - step * 120f, 0)
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
                SystemClock.sleep(25)
            }
            capture("ordinary-collapsed")
            tap { body("Toggle large ordinary bar")!! }
            tap { body("Toggle ordinary title")!! }
            tap { body("Toggle overflow")!! }
            capture("overflow-toolbar")
            val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single { it.isShown }.toolbar }
            assertTrue("selected state retained by native overflow", main {
                (0 until bar.menu.size()).map { bar.menu.getItem(it) }.filter { it.title.toString().startsWith("Person ") }
                    .let { it.size == 8 && it.all { item -> item.isCheckable && item.isChecked } }
            })
            fun descendants(view: View): List<View> = listOf(view) +
                if (view is android.view.ViewGroup) (0 until view.childCount).flatMap { descendants(view.getChildAt(it)) } else emptyList()
            tap { descendants(bar).single { it.contentDescription?.toString() == "More options" } }
            SystemClock.sleep(600)
            capture("overflow-menu")
            val menu = instrumentation.uiAutomation.rootInActiveWindow.findAccessibilityNodeInfosByText("Person 7 generation 1")
            assertTrue("essential primary action in native overflow", menu.isNotEmpty())
            val item = menu.first()
            val bounds = Rect(); item.getBoundsInScreen(bounds)
            val down = SystemClock.uptimeMillis()
            for (kind in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), kind, bounds.exactCenterX(), bounds.exactCenterY(), 0)
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
            count(51, 1)
        } finally {
            instrumentation.uiAutomation.executeShellCommand("wm size reset").close()
            nightMode(originalNightMode)
        }
        println("AVATAR_ANDROID_APPLICATION_COMPLETE identity=retained callbacks=1/11/21/31/41/51 nativeOverflow=true")
    }
}

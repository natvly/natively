package com.natively.android

import android.content.Intent
import android.content.res.Configuration
import android.graphics.Rect
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.progressindicator.CircularProgressIndicator
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Actual circular_progress_main app: native input, menus and independently constructed MDC defaults. */
class CircularProgressAcceptanceTest {
    @Test fun vmReloadRetainsProgressAndRestartReleasesIt() {
        val i = InstrumentationRegistry.getInstrumentation()
        i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var result: T? = null
            i.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(label: String, read: () -> Boolean) {
            val deadline = SystemClock.uptimeMillis() + 150000
            while (!main(read) && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(100)
            assertTrue(label, main(read))
        }
        fun progress() = host.registry.values.filterIsInstance<NativelyCircularProgress>()
            .firstOrNull { it.contentDescription == "Uploading documents" }
        await("fixture mounted") { progress() != null }
        val original = main { java.lang.ref.WeakReference(progress()!!) }
        android.util.Log.i("PROGRESS_VM", "READY")
        await("actual VM-service source change") {
            host.registry.values.filterIsInstance<Button>().any { it.text == "Next value reload" }
        }
        assertSame(original.get(), main { progress() })
        android.util.Log.i("PROGRESS_VM", "RELOAD_RETAINED")
        await("restart replaces native progress") { progress() != null && progress() !== original.get() }
        repeat(5) { System.gc(); System.runFinalization(); SystemClock.sleep(200) }
        assertNull("restart releases old drawable/control", original.get())
        android.util.Log.i("PROGRESS_VM", "RESTART_RELEASED")
    }

    /** TalkBack stays enabled; the companion console driver supplies real touch gestures. */
    @Test fun talkBackPassiveOverflowTraversalAndActivation() {
        val i = InstrumentationRegistry.getInstrumentation()
        val automation = i.getUiAutomation(android.app.UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var value: T? = null
            i.runOnMainSync { value = read() }
            @Suppress("UNCHECKED_CAST") return value as T
        }
        fun focus(): String {
            val node = automation.rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
            return "${node?.text}/${node?.contentDescription}/${node?.isEnabled}"
        }
        fun gesture(kind: String) {
            android.util.Log.i("SEARCH_A11Y", "GESTURE $kind")
            SystemClock.sleep(1400)
            android.util.Log.i("SEARCH_A11Y", "FOCUS ${focus()}")
        }
        try {
            val deadline = SystemClock.uptimeMillis() + 20000
            while (!main { host.registry.values.filterIsInstance<Button>().any { it.text == "Overflow" } } && SystemClock.uptimeMillis() < deadline) SystemClock.sleep(100)
            // Setup only. Opening and traversing the menu below uses TalkBack input.
            main { host.registry.values.filterIsInstance<Button>().single { it.text == "Overflow" }.performClick() }
            SystemClock.sleep(700)
            val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single().toolbar }
            fun descendants(root: View): List<View> = listOf(root) + if (root is ViewGroup)
                (0 until root.childCount).flatMap { descendants(root.getChildAt(it)) } else emptyList()
            val rect = main { Rect().also { descendants(bar).single { it.contentDescription == "More options" }.getGlobalVisibleRect(it) } }
            gesture("EXPLORE ${rect.centerX()} ${rect.centerY()}")
            assertTrue("TalkBack reaches native More", focus().contains("More options"))
            gesture("DOUBLE_TAP")
            val seen = mutableListOf(focus())
            repeat(12) {
                if (!focus().contains("Uploading, Step 0")) gesture("RIGHT")
                seen.add(focus())
            }
            assertTrue("TalkBack must read the disabled passive status row: $seen", focus().contains("Uploading, Step 0"))
            assertTrue("Status stays disabled", focus().endsWith("/false"))
            gesture("DOUBLE_TAP")
            assertTrue("Status activation invokes no application action", main {
                host.registry.values.filterIsInstance<TextView>().any { it.text == "Uploading: step 0; activations 0" }
            })
            android.util.Log.i("SEARCH_A11Y", "PASS passive native row readable, disabled and nonactivating")
        } finally { activity.finish() }
    }

    @Test fun mountedModesThemeOverflowAndInput() {
        val i = InstrumentationRegistry.getInstrumentation()
        fun appearance(dark: Boolean) {
            i.uiAutomation.executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}").close()
            SystemClock.sleep(800)
        }
        appearance(false)
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var result: T? = null
            i.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(label: String, read: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(read) && SystemClock.uptimeMillis() < end) SystemClock.sleep(60)
            assertTrue(label, main(read))
        }
        fun tap(view: View) {
            main { view.requestRectangleOnScreen(Rect(0, 0, view.width, view.height), true) }
            SystemClock.sleep(200)
            val rect = main { Rect().also { assertTrue(view.getGlobalVisibleRect(it)) } }
            val time = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(time, SystemClock.uptimeMillis(), action, rect.exactCenterX(), rect.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { i.sendPointerSync(event) } finally { event.recycle() }
            }
            i.waitForIdleSync(); SystemClock.sleep(300)
        }
        fun click(label: String) = tap(main { host.registry.values.filterIsInstance<Button>().last { it.isShown && it.text.toString() == label } })
        fun controls() = host.registry.values.filterIsInstance<NativelyCircularProgress>()
        fun progress() = controls().single { it.contentDescription == "Uploading documents" }
        fun inspectVisibility(stage: String) = main {
            for (control in controls()) {
                val drawable: android.graphics.drawable.Drawable? = if (control.isIndeterminate) control.indeterminateDrawable else control.progressDrawable
                val visible = control.isShown && control.windowVisibility == View.VISIBLE
                assertEquals("$stage: ${control.contentDescription}", visible, drawable!!.isVisible)
                android.util.Log.i("PROGRESS_VISIBILITY", "$stage label=${control.contentDescription} attached=${control.isAttachedToWindow} shown=${control.isShown} drawableVisible=${drawable.isVisible}")
            }
        }
        fun status(step: Int, count: Int) = await("status $step/$count") {
            host.registry.values.filterIsInstance<TextView>().any { it.text.toString() == "Uploading: step $step; activations $count" }
        }
        val folder = java.io.File(i.targetContext.getExternalFilesDir(null), "circular-progress").apply { mkdirs() }
        fun capture(name: String) {
            SystemClock.sleep(300)
            i.uiAutomation.takeScreenshot().let { bitmap ->
                java.io.File(folder, "$name.png").outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                bitmap.recycle()
            }
        }
        try {
            await("four live indicators") { controls().size == 4 && controls().all { it.width > 0 && it.isAttachedToWindow } }
            inspectVisibility("mounted")
            val retained = main { progress() }
            await("native drawable visible") { retained.indeterminateDrawable!!.isVisible }
            fun frame(): android.graphics.Bitmap = main {
                android.graphics.Bitmap.createBitmap(retained.width, retained.height, android.graphics.Bitmap.Config.ARGB_8888).also {
                    retained.draw(android.graphics.Canvas(it))
                }
            }
            val first = frame(); SystemClock.sleep(250); val second = frame()
            assertFalse("Native indeterminate pixels change with time", first.sameAs(second))
            first.recycle(); second.recycle()
            main {
                val reference = CircularProgressIndicator(retained.context).apply {
                    isIndeterminate = false
                    max = 10000
                    setProgressCompat(2500, false)
                }
                val candidate = NativelyCircularProgress(retained.context).apply {
                    configure(retained.properties + ("progressValue" to NativelyValue.DoubleValue(.25)))
                }
                val pair = android.widget.LinearLayout(activity).apply {
                    orientation = android.widget.LinearLayout.HORIZONTAL
                    setBackgroundColor(android.graphics.Color.WHITE)
                    for ((title, view) in listOf("Natively / MDC" to candidate, "Plain MDC 1.14" to reference)) {
                        addView(android.widget.LinearLayout(activity).apply {
                            orientation = android.widget.LinearLayout.VERTICAL
                            setPadding(24, 12, 24, 12)
                            addView(TextView(activity).apply { text = title; setTextColor(android.graphics.Color.BLACK) })
                            addView(view)
                        })
                    }
                }
                pair.measure(View.MeasureSpec.makeMeasureSpec(720, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                pair.layout(0, 0, pair.measuredWidth, pair.measuredHeight)
                val parent = activity.window.decorView as ViewGroup
                parent.addView(pair)
                pair.layout(0, 0, pair.measuredWidth, pair.measuredHeight)
                val bitmap = android.graphics.Bitmap.createBitmap(pair.width, pair.height, android.graphics.Bitmap.Config.ARGB_8888)
                pair.draw(android.graphics.Canvas(bitmap))
                java.io.File(folder, "native-reference-mdc.png").outputStream().use {
                    bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                }
                bitmap.recycle()
                parent.removeView(pair)
            }
            capture("application-light")
            for ((step, value) in listOf(1 to .25, 2 to .75, 3 to 1.0, 4 to 0.0, 5 to null)) {
                click("Next value"); status(step, 0)
                main {
                    assertSame(retained, progress())
                    assertEquals(value == null, retained.isIndeterminate)
                    if (value != null) assertEquals((value * 10000).toInt(), retained.progress)
                }
            }
            click("Style / clear")
            main { assertEquals(0xffbb2200.toInt(), retained.indicatorColor.single()) }
            click("Style / clear")
            for (dark in listOf(true, false)) {
                click("Light / dark")
                appearance(dark)
                main {
                    val config = Configuration(activity.resources.configuration).apply {
                        uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
                    }
                    val reference = CircularProgressIndicator(ContextThemeWrapper(activity.createConfigurationContext(config),
                        com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar))
                    assertSame(retained, progress())
                    assertArrayEquals(reference.indicatorColor, retained.indicatorColor)
                    assertEquals(reference.trackColor, retained.trackColor)
                    assertEquals(reference.trackThickness, retained.trackThickness)
                    assertEquals(reference.indicatorTrackGapSize, retained.indicatorTrackGapSize)
                }
                capture(if (dark) "application-dark" else "application-light-restored")
            }
            click("LTR / RTL"); main { assertEquals(View.LAYOUT_DIRECTION_RTL, retained.layoutDirection) }; click("LTR / RTL")
            click("Text scale"); capture("application-large-text"); click("Text scale")
            click("Arm status update")
            click("Overflow")
            val bar = main { host.registry.values.filterIsInstance<NativelyAppBar>().single() }
            fun descendants(root: View): List<View> = listOf(root) +
                if (root is ViewGroup) (0 until root.childCount).flatMap { descendants(root.getChildAt(it)) } else emptyList()
            val more = main { descendants(bar.toolbar).single { it.contentDescription?.toString() == "More options" } }
            tap(more)
            fun row(): AccessibilityNodeInfo? {
                val matches = i.uiAutomation.rootInActiveWindow?.findAccessibilityNodeInfosByText("Uploading, Step 5") ?: return null
                matches.forEach { android.util.Log.i("PROGRESS_ACCEPTANCE", "MATCH $it") }
                return matches.firstOrNull { it.contentDescription?.toString() == "Uploading, Step 5" }
            }
            val end = SystemClock.uptimeMillis() + 5000
            while (row() == null && SystemClock.uptimeMillis() < end) SystemClock.sleep(100)
            inspectVisibility("overflow-open")
            val passive = row() ?: throw AssertionError("Disabled native row absent from accessibility tree")
            assertEquals("Uploading, Step 5", passive.contentDescription.toString())
            assertFalse(passive.isEnabled)
            assertTrue(passive.isVisibleToUser)
            // Actual screen-reader traversal is a separate test with TalkBack enabled.
            android.util.Log.i("PROGRESS_ACCEPTANCE", "STATUS ${passive} AX_CLICK=${passive.performAction(AccessibilityNodeInfo.ACTION_CLICK)}")
            val rect = Rect(); passive.getBoundsInScreen(rect)
            val time = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(time, SystemClock.uptimeMillis(), action, rect.exactCenterX(), rect.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { i.sendPointerSync(event) } finally { event.recycle() }
            }
            assertFalse("Native disabled row rejects keyboard focus", passive.performAction(AccessibilityNodeInfo.ACTION_FOCUS))
            SystemClock.sleep(200); status(5, 0); capture("overflow-disabled-status")
            status(6, 0)
            val updated = i.uiAutomation.rootInActiveWindow!!.findAccessibilityNodeInfosByText("Uploading, Step 6")
            assertTrue("Already-open Android menu refreshes status", updated.isNotEmpty())
            assertFalse(updated.first().isEnabled)
            i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            click("Overflow")

            val save = main { descendants(bar.toolbar).filterIsInstance<Button>().single { it.contentDescription?.toString() == "Save" } }
            tap(save); status(6, 1)
            click("Callback / enabled"); main { assertFalse(save.isEnabled) }
            click("Callback / enabled"); main { assertTrue(save.isEnabled) }
            tap(save); status(6, 11)
            click("Remove / insert")
            await("retirement hides native drawable") { !retained.isAttachedToWindow && !retained.indeterminateDrawable!!.isVisible }
            click("Remove / insert")
            await("replacement attaches") { progress() !== retained && progress().isAttachedToWindow }
            val replacement = main { progress() }
            click("Navigate")
            await("native destination shown") { host.registry.values.filterIsInstance<Button>().any { it.text == "Return" && it.isShown } }
            main {
                // This native Fragment host intentionally retains the presenter drawable.
                // Coverage is not a View visibility change and must not invent a spinner lifecycle.
                assertTrue(replacement.isAttachedToWindow)
                assertTrue(replacement.isShown)
                android.util.Log.i("PROGRESS_ACCEPTANCE", "Covered presenter remains natively shown; identity=${System.identityHashCode(replacement)}")
            }
            inspectVisibility("navigation-covered")
            click("Return")
            await("return retains and resumes control") { progress() === replacement && replacement.isShown }
            inspectVisibility("navigation-returned")
            // Return to indeterminate before checking native search visibility.
            repeat(4) { click("Next value") }
            val search = main { descendants(activity.window.decorView).filterIsInstance<com.google.android.material.search.SearchBar>().single() }
            tap(search)
            await("native search results shown") { host.registry.values.filterIsInstance<TextView>().any { it.text == "Search documents" && it.isShown } }
            inspectVisibility("search-open")
            capture("application-search")
            i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            SystemClock.sleep(500)
            if (!main { replacement.isShown }) i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            await("search restores retained control") { progress() === replacement && replacement.isShown }
            inspectVisibility("search-closed")
            android.util.Log.i("PROGRESS_ACCEPTANCE", "PASS modes/clamp/style/clear/theme/identity/RTL/text-scale/overflow/input/current-neighbor/disposal/navigation/search")

        } finally {
            activity.finish()
            appearance(true)
        }
    }
}

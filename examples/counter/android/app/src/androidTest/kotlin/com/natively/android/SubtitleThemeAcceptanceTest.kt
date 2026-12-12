package com.natively.android

import android.content.Intent
import android.content.res.Configuration
import android.graphics.Rect
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Requires subtitle_theme_acceptance.dart compiled into Runner. Real Dart/JNI/input. */
class SubtitleThemeAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val host get() = NativelyAndroidHost.shared

    private fun <T> main(block: () -> T): T {
        var value: T? = null
        instrumentation.runOnMainSync { value = block() }
        @Suppress("UNCHECKED_CAST") return value as T
    }

    private fun descendants(view: View): List<View> = listOf(view) +
        if (view is ViewGroup) (0 until view.childCount).flatMap { descendants(view.getChildAt(it)) }
        else emptyList()

    private fun views() = host.registry.values.flatMap { descendants(it) }.distinct()
    private fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().single()
    private fun button(label: String) = views().filterIsInstance<Button>()
        .single { it.isShown && it.text.toString() == label }
    private fun status() = views().filterIsInstance<TextView>()
        .single { it.isShown && it.text.startsWith("Callbacks ") }.text.toString()
    private fun subtitle() = descendants(bar().toolbar).filterIsInstance<TextView>()
        .single { it.text.toString() in listOf("3 documents", "Updated documents") }

    private fun displayedSubtitle(): CharSequence =
        (bar().toolbar.parent as? CollapsingToolbarLayout)?.subtitle ?: bar().toolbar.subtitle ?: ""

    private fun await(message: String, condition: () -> Boolean) {
        val end = SystemClock.uptimeMillis() + 10000
        while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(40)
        assertTrue(message, main(condition))
    }

    private fun touch(action: Int, down: Long, x: Float, y: Float) {
        val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0)
        event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
        try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
    }

    private fun tap(label: String) {
        val point = main {
            val view = button(label)
            val rect = Rect()
            assertTrue("$label attached", view.getGlobalVisibleRect(rect))
            assertTrue("$label unclipped", rect.width() >= view.width - 1 && rect.height() >= view.height - 1)
            rect.exactCenterX() to rect.exactCenterY()
        }
        val down = SystemClock.uptimeMillis()
        touch(MotionEvent.ACTION_DOWN, down, point.first, point.second)
        SystemClock.sleep(50)
        touch(MotionEvent.ACTION_UP, down, point.first, point.second)
        SystemClock.sleep(250)
    }

    private fun night(dark: Boolean) {
        android.os.ParcelFileDescriptor.AutoCloseInputStream(instrumentation.uiAutomation
            .executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}"))
            .use { it.readBytes() }
    }

    private fun capture(name: String) {
        SystemClock.sleep(700)
        val bitmap = instrumentation.uiAutomation.takeScreenshot()
        java.io.File(instrumentation.targetContext.getExternalFilesDir(null), "$name.png")
            .outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
        bitmap.recycle()
    }

    private fun verifyTheme(dark: Boolean, name: String, original: NativelyAppBar,
                            lead: Button, save: Button) {
        val native = main {
            val theme = android.view.ContextThemeWrapper(instrumentation.targetContext, if (dark)
                com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
                com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
            MaterialToolbar(theme).apply { subtitle = "Reference" }
        }
        val expected = main { descendants(native).filterIsInstance<TextView>().single().currentTextColor }
        await("$name current native subtitle color") { subtitle().currentTextColor == expected }
        main {
            assertSame(original, bar()); assertSame(lead, button("Lead")); assertSame(save, button("Save"))
            val actual = subtitle()
            val reference = descendants(native).filterIsInstance<TextView>().single()
            assertEquals(reference.textSize, actual.textSize, 0.01f)
            assertEquals(reference.typeface, actual.typeface)
            assertTrue("native subtitle has a nonempty line", actual.layout != null && actual.layout.lineCount > 0)
            assertTrue("subtitle not vertically clipped", actual.height >= actual.layout.height)
            val displayed = displayedSubtitle()
            assertFalse("no stale metric spans in displayed subtitle", displayed is android.text.Spanned &&
                displayed.getSpans(0, displayed.length, android.text.style.AbsoluteSizeSpan::class.java).isNotEmpty())
            assertFalse("no stale foreground spans in displayed subtitle", displayed is android.text.Spanned &&
                displayed.getSpans(0, displayed.length, android.text.style.ForegroundColorSpan::class.java).isNotEmpty())
            android.util.Log.i("SubtitleAcceptance", "$name color=${Integer.toHexString(expected)} " +
                "bar=${bar().width}x${bar().height} subtitle=${actual.width}x${actual.height} retained=true")
        }
        capture(name)
    }

    @Test fun compactSubtitleRetainsCurrentThemeThroughDart() {
        val originalMode = instrumentation.targetContext.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        try {
            night(false)
            instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            await("Dart fixture mounted") { views().filterIsInstance<TextView>().any { it.text.startsWith("Callbacks ") } }
            tap("Size")
            await("compact static fixture") { bar().toolbar.parent === bar() }
            val original = main { bar() }
            val lead = main { button("Lead") }; val save = main { button("Save") }
            for ((i, dark) in listOf(false, true, false).withIndex()) {
                night(dark)
                SystemClock.sleep(700)
                // Capture before the assertion as well, so the regression's
                // expected failing run retains the actual stale-color image.
                capture("compact-regression-$i")
                verifyTheme(dark, "compact-reference-$i", original, lead, save)
            }
        } finally { night(originalMode == Configuration.UI_MODE_NIGHT_YES) }
    }

    @Test fun mountedSubtitleThemeAndUpdatesThroughDartV15() {
        val originalMode = instrumentation.targetContext.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        try {
            night(false)
            instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            await("Dart fixture mounted") { views().filterIsInstance<TextView>().any { it.text.startsWith("Callbacks ") } }
            var original = main { bar() }
            var lead = main { button("Lead") }; var save = main { button("Save") }
            for ((i, dark) in listOf(false, true, false).withIndex()) {
                night(dark)
                verifyTheme(dark, "static-expanded-$i", original, lead, save)
            }
            tap("Style")
            await("explicit subtitle color projected") {
                val text = displayedSubtitle()
                text is android.text.Spanned && text.getSpans(0, text.length,
                    android.text.style.ForegroundColorSpan::class.java).single().foregroundColor == 0xffc00080.toInt()
            }
            capture("static-explicit-light")
            night(true); SystemClock.sleep(500)
            main {
                val text = displayedSubtitle() as android.text.Spanned
                assertEquals(0xffc00080.toInt(), text.getSpans(0, text.length,
                    android.text.style.ForegroundColorSpan::class.java).single().foregroundColor)
            }
            capture("static-explicit-dark")
            tap("Style")
            await("partial typography without forced color") {
                val text = displayedSubtitle()
                text is android.text.Spanned && text.getSpans(0, text.length,
                    android.text.style.AbsoluteSizeSpan::class.java).single().size ==
                    kotlin.math.ceil(18.0 * bar().resources.displayMetrics.density).toInt() &&
                    text.getSpans(0, text.length, android.text.style.ForegroundColorSpan::class.java).isEmpty()
            }
            capture("static-partial-dark")
            tap("Style")
            verifyTheme(true, "static-cleared-dark", original, lead, save)
            tap("Text"); await("updated label") { bar().toolbar.subtitle.toString() == "Updated documents" }
            tap("Subtitle"); await("subtitle removed") { bar().toolbar.subtitle.isNullOrEmpty() }
            night(false); SystemClock.sleep(300)
            tap("Subtitle"); await("subtitle restored") { bar().toolbar.subtitle.toString() == "Updated documents" }
            verifyTheme(false, "static-restored-light", original, lead, save)
            tap("Align"); await("center compact/start expanded alignment") {
                (bar().toolbar as MaterialToolbar).isSubtitleCentered &&
                    ((bar().toolbar.parent as CollapsingToolbarLayout).expandedTitleGravity and
                        android.view.Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK) == android.view.Gravity.START
            }
            tap("Align"); await("start compact/center expanded alignment") {
                !(bar().toolbar as MaterialToolbar).isSubtitleCentered &&
                    ((bar().toolbar.parent as CollapsingToolbarLayout).expandedTitleGravity and
                        android.view.Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK) == android.view.Gravity.CENTER_HORIZONTAL
            }
            tap("Align"); await("cleared alignment") { !(bar().toolbar as MaterialToolbar).isSubtitleCentered }
            tap("Lead"); tap("Save"); await("callbacks once") { status().startsWith("Callbacks 1 / 1;") }
            tap("Callback"); tap("Lead"); tap("Save")
            await("current callbacks once") { status().startsWith("Callbacks 11 / 11;") }
            tap("Enable"); main { assertFalse(lead.isEnabled); assertFalse(save.isEnabled) }
            tap("Lead"); tap("Save"); main { assertTrue(status().startsWith("Callbacks 11 / 11;")) }
            tap("Enable")
            // Standard compact bar uses the same retained native Toolbar and subtitle view.
            tap("Size"); await("standard static bar") { bar().childCount == 1 && bar().getChildAt(0) === bar().toolbar }
            for ((i, dark) in listOf(false, true, false).withIndex()) {
                night(dark); verifyTheme(dark, "static-compact-$i", original, lead, save)
            }
            tap("Size"); tap("Size"); tap("Mode")
            await("collapsing envelope admitted") { host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().any { it.isShown } }
            original = main { bar() }; lead = main { button("Lead") }; save = main { button("Save") }
            for ((i, dark) in listOf(false, true, false).withIndex()) {
                night(dark); verifyTheme(dark, "collapsing-expanded-$i", original, lead, save)
            }
            tap("Style")
            await("collapsing explicit subtitle color") {
                val text = displayedSubtitle()
                text is android.text.Spanned && text.getSpans(0, text.length,
                    android.text.style.ForegroundColorSpan::class.java).single().foregroundColor == 0xffc00080.toInt()
            }
            capture("collapsing-explicit-light")
            night(true); SystemClock.sleep(700)
            capture("collapsing-explicit-dark")
            tap("Style")
            await("collapsing partial style clears explicit color") {
                val text = displayedSubtitle()
                text is android.text.Spanned && text.getSpans(0, text.length,
                    android.text.style.AbsoluteSizeSpan::class.java).single().size ==
                    kotlin.math.ceil(18.0 * bar().resources.displayMetrics.density).toInt() &&
                    text.getSpans(0, text.length, android.text.style.ForegroundColorSpan::class.java).isEmpty()
            }
            capture("collapsing-partial-dark")
            tap("Style")
            verifyTheme(true, "collapsing-cleared-dark", original, lead, save)
            night(false)
            verifyTheme(false, "collapsing-cleared-light", original, lead, save)

            val scrollPoint = main {
                val list = views().filterIsInstance<NativelyScrollView>().single { it.isShown }
                val r = Rect(); assertTrue(list.getGlobalVisibleRect(r))
                Triple(r.exactCenterX(), r.bottom - 30f, r.top + 30f)
            }
            val down = SystemClock.uptimeMillis()
            touch(MotionEvent.ACTION_DOWN, down, scrollPoint.first, scrollPoint.second)
            for (i in 1..20) {
                SystemClock.sleep(15)
                touch(MotionEvent.ACTION_MOVE, down, scrollPoint.first,
                    scrollPoint.second + (scrollPoint.third - scrollPoint.second) * i / 20)
            }
            touch(MotionEvent.ACTION_UP, down, scrollPoint.first, scrollPoint.third)
            await("real touch collapsed bar") {
                val e = host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().single { it.isShown }
                e.appBarLayout.top <= -e.appBarLayout.totalScrollRange + 1
            }
            for ((i, dark) in listOf(false, true, false).withIndex()) {
                night(dark); verifyTheme(dark, "collapsing-compact-$i", original, lead, save)
            }
            tap("Text"); tap("Subtitle"); tap("Subtitle"); tap("Align"); tap("RTL")
            await("RTL title and subtitle updated") { bar().layoutDirection == View.LAYOUT_DIRECTION_RTL && bar().toolbar.subtitle.toString() == "3 documents" }
            tap("Save"); await("callback current after theme and RTL") { status().startsWith("Callbacks 11 / 21;") }
            capture("collapsing-rtl-final")
            main {
                assertSame(original, bar()); assertSame(lead, button("Lead")); assertSame(save, button("Save"))
                val e = host.registry.values.filterIsInstance<NativelyAppBarEnvelope>().single { it.isShown }
                assertTrue(kotlin.math.abs(e.requestedBodyHeight - e.nativeBodyHeight) <= 1)
            }
            android.util.Log.i("SubtitleAcceptance", "PASS full Dart capability/v15/mount/theme/input path")
        } finally { night(originalMode == Configuration.UI_MODE_NIGHT_YES) }
    }
}

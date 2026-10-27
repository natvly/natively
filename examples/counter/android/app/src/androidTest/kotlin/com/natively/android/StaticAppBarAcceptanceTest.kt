package com.natively.android

import android.content.Intent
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

/** Real Dart static fixture, synchronous JNI fitting and real touch input. */
class StaticAppBarAcceptanceTest {
    /** System uiMode, not a local palette toggle: the same mounted controls and surfaces. */
    @Test fun systemNightModeKeepsDefaultTextOnTheMatchingNativeSurface() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun night(dark: Boolean) {
            android.os.ParcelFileDescriptor.AutoCloseInputStream(
                instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (dark) "yes" else "no"}")
            ).use { it.readBytes() }
        }
        fun descendants(view: View): List<View> = listOf(view) +
            if (view is ViewGroup) (0 until view.childCount).flatMap { descendants(view.getChildAt(it)) }
            else emptyList()
        fun controls() = NativelyAndroidHost.shared.registry.values.flatMap { descendants(it) }.distinct()
            .filterIsInstance<com.google.android.material.button.MaterialButton>()
            .filter { it.isShown && it.text.toString() in listOf("Lead", "Save", "Static size") }
        fun await(message: String, check: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 10000
            while (!main(check) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(check))
        }
        val originalMode = instrumentation.targetContext.resources.configuration.uiMode and
            android.content.res.Configuration.UI_MODE_NIGHT_MASK
        try {
            night(true)
            SystemClock.sleep(500)
            instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            await("Three real Dart controls mounted") { controls().size == 3 }
            val mounted = main { controls().associateBy { it.text.toString() } }
            for ((index, dark) in listOf(true, false, true, false).withIndex()) {
                night(dark)
                val referenceContext = android.view.ContextThemeWrapper(instrumentation.targetContext,
                    if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
                    else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
                val reference = main { com.google.android.material.button.MaterialButton(referenceContext, null,
                    androidx.appcompat.R.attr.borderlessButtonStyle) }
                await("OS palette committed dark=$dark") {
                    controls().size == 3 && controls().all {
                        it.textColors.getColorForState(intArrayOf(android.R.attr.state_enabled), 0) ==
                            reference.textColors.getColorForState(intArrayOf(android.R.attr.state_enabled), 0)
                    }
                }
                main {
                    for (button in controls()) {
                        assertSame("Theme update retains ${button.text}", mounted[button.text.toString()], button)
                        for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                            intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed),
                            intArrayOf(-android.R.attr.state_enabled))) {
                            assertEquals(reference.textColors.getColorForState(state, 0),
                                button.textColors.getColorForState(state, 0))
                        }
                        android.util.Log.i("NativelyPalette", "SYSTEM dark=$dark label=${button.text} text=${Integer.toHexString(button.currentTextColor)} retained=true")
                    }
                }
                SystemClock.sleep(350)
                val image = instrumentation.uiAutomation.takeScreenshot()
                java.io.File(instrumentation.targetContext.getExternalFilesDir(null),
                    "system-palette-$index-${if (dark) "dark" else "light"}.png").outputStream().use {
                    image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it)
                }
                image.recycle()
            }
        } finally {
            night(originalMode == android.content.res.Configuration.UI_MODE_NIGHT_YES)
        }
    }

    @Test fun intrinsicSlotUpdatesRetainControlsAndAllocateBodyOnce() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(message: String, check: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(check) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(check))
        }
        fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>().single { it.isShown }
        fun descendants(view: View): List<View> = listOf(view) +
            if (view is ViewGroup) (0 until view.childCount).flatMap { descendants(view.getChildAt(it)) }
            else emptyList()
        fun button(label: String) = (host.registry.values.toList() + descendants(bar()))
            .distinct().filterIsInstance<Button>()
            .single { it.isShown && it.text.toString() == label }
        fun status() = host.registry.values.filterIsInstance<TextView>()
            .single { it.isShown && it.text.startsWith("Static callbacks:") }
        fun top(view: View) = IntArray(2).also { view.getLocationOnScreen(it) }[1]
        fun tap(label: String) {
            val point = main {
                val view = button(label)
                val rect = android.graphics.Rect()
                assertTrue("$label is visibly attached", view.getGlobalVisibleRect(rect))
                assertTrue("$label has visible width", rect.width() >= view.width - 1)
                rect.exactCenterX() to rect.exactCenterY()
            }
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        await("Static medium bar and body mounted") {
            host.registry.values.filterIsInstance<NativelyAppBar>().any { it.isShown } &&
                host.registry.values.filterIsInstance<TextView>().any { it.text.startsWith("Static callbacks:") }
        }
        val original = main { bar() }
        val lead = main { button("Lead") }
        val save = main { button("Save") }
        val density = original.resources.displayMetrics.density
        var capture = 0
        fun verify(size: Int, changed: Boolean, explicitHeight: Boolean = false) {
            await("Static fitted geometry matches detached independent MDC") {
                val mounted = bar()
                val themed = mounted.toolbar.context
                val reference = CollapsingToolbarLayout(themed, null, if (size == 1)
                    com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                    com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
                val title: CharSequence = if (changed) android.text.SpannableString("Changed static title").apply {
                    setSpan(android.text.style.AbsoluteSizeSpan(kotlin.math.ceil(30 * density).toInt()), 0, length, 33)
                    setSpan(android.text.style.StyleSpan(android.graphics.Typeface.BOLD), 0, length, 33)
                } else "Static Documents"
                reference.title = title
                reference.layoutDirection = mounted.layoutDirection
                reference.addView(MaterialToolbar(themed).apply { this.title = title },
                    CollapsingToolbarLayout.LayoutParams(-1, themed.resources.getDimensionPixelSize(
                        com.google.android.material.R.dimen.m3_appbar_size_compact)))
                val component: View = if (size == 0) MaterialToolbar(themed).apply {
                    this.title = title
                    layoutDirection = mounted.layoutDirection
                } else reference
                component.measure(View.MeasureSpec.makeMeasureSpec(mounted.width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                val expected = if (explicitHeight) kotlin.math.ceil(87 * density).toInt() else component.measuredHeight
                kotlin.math.abs(mounted.height - expected) <= 1 &&
                    kotlin.math.abs(top(status()) - (top(mounted) + mounted.height)) <= 1
            }
            main {
                assertFalse("Static mode has no collapsing envelope", original.isCollapsingMounted)
                assertSame(original, bar()); assertSame(lead, button("Lead")); assertSame(save, button("Save"))
                // Native fitting rounds dp upward to a physical pixel; the
                // mounted dp-to-pixel conversion may round upward once more.
                assertEquals("Fixed size uses clamped 90dp width", kotlin.math.ceil(90.0 * density), lead.width.toDouble(), 1.0)
                android.util.Log.i("NativelyStaticBar", "STATIC size=$size styled=$changed width=${bar().width / density} height=${bar().height / density} bodyTop=${top(status())} retained=true")
            }
            val image = instrumentation.uiAutomation.takeScreenshot()
            val file = java.io.File(instrumentation.targetContext.getExternalFilesDir(null),
                "static-fitting-${capture++}-size$size-styled$changed-explicit$explicitHeight.png")
            file.outputStream().use { image.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
            image.recycle()
        }
        verify(1, false)
        tap("Lead"); tap("Save")
        await("Initial current callbacks") { status().text.toString() == "Static callbacks: 1 / 1" }
        tap("Static size"); verify(2, false)
        tap("Static title style"); verify(2, true)
        tap("Save")
        await("Updated callback used once") { status().text.toString() == "Static callbacks: 1 / 11" }
        tap("Static direction")
        await("RTL applied") { bar().layoutDirection == View.LAYOUT_DIRECTION_RTL }
        verify(2, true)
        tap("Static width")
        await("Width allocation changed") { kotlin.math.abs(bar().width / density - 260) < 1 }
        verify(2, true)
        tap("Static title style"); verify(2, false)
        tap("Save")
        await("Cleared callback is current") { status().text.toString() == "Static callbacks: 1 / 12" }
        tap("Static size"); verify(1, false)
        tap("Static standard"); verify(0, false)
        tap("Static explicit height"); verify(0, false, true)
        tap("Static explicit height"); verify(0, false)
        tap("Static title style"); verify(0, true)
        tap("Static standard"); verify(1, true)
        tap("Static title style"); verify(1, false)
    }
}

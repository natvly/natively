package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.R
import com.google.android.material.progressindicator.CircularProgressIndicator
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

class CircularProgressIdentityAcceptanceTest {
    @Test fun mountedLayoutIdentity() {
        val i = InstrumentationRegistry.getInstrumentation()
        val activity = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(read: () -> T): T {
            var result: T? = null
            i.runOnMainSync { result = read() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun controls() = host.registry.values.filterIsInstance<NativelyCircularProgress>()
        fun await(read: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 25000
            while (!main(read) && SystemClock.uptimeMillis() < end) SystemClock.sleep(20)
            assertTrue(main(read))
        }
        fun next() {
            val rect = main {
                val button = host.registry.values.filterIsInstance<Button>().single { it.text == "Next layout" }
                android.graphics.Rect().also { assertTrue(button.getGlobalVisibleRect(it)) }
            }
            val begin = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                val event = MotionEvent.obtain(begin, SystemClock.uptimeMillis(), action, rect.exactCenterX(), rect.exactCenterY(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { i.sendPointerSync(event) } finally { event.recycle() }
            }
            i.waitForIdleSync()
        }
        val folder = java.io.File(i.targetContext.getExternalFilesDir(null), "progress-identity").apply { mkdirs() }
        var bodyForPixels: NativelyCircularProgress? = null
        fun pixels() = main {
    android.graphics.Bitmap.createBitmap(bodyForPixels!!.width, bodyForPixels!!.height, android.graphics.Bitmap.Config.ARGB_8888).also {
        bodyForPixels!!.draw(android.graphics.Canvas(it))
    }
}
        fun capture(name: String) {
            i.uiAutomation.takeScreenshot().let { bitmap ->
                java.io.File(folder, "$name.png").outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
                bitmap.recycle()
            }
        }
        try {
            await { controls().size == 2 && activity.hasWindowFocus() }
            val body = main { controls().single { it.contentDescription == "Body status" } }
            val bar = main { controls().single { it.contentDescription == "Bar status" } }
            val bodyID = main { host.registry.entries.single { it.value === body }.key }
            val barID = main { host.registry.entries.single { it.value === bar }.key }
            bodyForPixels = body
            val drawable = main { body.indeterminateDrawable }
            val reference = main {
                CircularProgressIndicator(ContextThemeWrapper(activity, R.style.Theme_Material3Expressive_DayNight_NoActionBar)).apply {
                    measure(View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED), View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                }
            }
            for (step in 0..18) {
                await { body.stateDescription == "Step $step" }
                val end = SystemClock.uptimeMillis() + 250
                while (SystemClock.uptimeMillis() < end) {
                    main {
                        assertSame(body, host.registry[bodyID]); assertSame(bar, host.registry[barID])
                        if (step != 17) {
                            assertTrue(body.isIndeterminate); assertTrue(body.indeterminateDrawable!!.isVisible)
                            assertTrue(bar.indeterminateDrawable!!.isVisible)
                        }
                        if (step <= 15) assertSame(drawable, body.indeterminateDrawable)
                    }
                    SystemClock.sleep(20)
                }
                main {
                    val extent = when(step) { 4,7,8 -> 48; 5,9,11 -> 56; else -> null }
                    if (step <= 15 || step == 18) {
                        val density = activity.resources.displayMetrics.density
                        assertEquals(extent?.let { (it * density).toInt() } ?: reference.measuredWidth, body.width)
                        assertEquals(extent?.let { (it * density).toInt() } ?: reference.measuredHeight, body.height)
                    }
                    assertEquals(step == 16 || step == 17, body.waveAmplitude > 0)
                    if (step == 17) assertEquals(5000, body.progress)
                    if (step == 16 || step == 17) assertEquals(0xff006699.toInt(), body.indicatorColor.single())
                    if (step == 18) assertArrayEquals(reference.indicatorColor, body.indicatorColor)
                    android.util.Log.i("PROGRESS_IDENTITY", "step=$step body=$bodyID:${System.identityHashCode(body)} bar=$barID:${System.identityHashCode(bar)} size=${body.width}x${body.height} running=${body.indeterminateDrawable!!.isVisible}")
                }
if (step != 17) {
    val first = pixels()
    SystemClock.sleep(170)
    val second = pixels()
    assertFalse("native animation advances at step $step", first.sameAs(second))
    if (step == 7) {
        for ((name, bitmap) in listOf("native-motion-a" to first, "native-motion-b" to second)) {
            java.io.File(folder, "$name.png").outputStream().use { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
        }
    }
    first.recycle(); second.recycle()
}
                if (step in listOf(0,1,4,7,13,16,18)) capture("android-step-$step")
                if (step == 7) { SystemClock.sleep(170); capture("android-step-7-motion") }
                next()
            }
            await { controls().any { it.stateDescription == "Step 19" } }
            main {
                assertFalse(host.registry.values.any { it === body || it === bar })
                assertFalse(body.indeterminateDrawable!!.isVisible)
                assertFalse(bar.indeterminateDrawable!!.isVisible)
            }
            android.util.Log.i("PROGRESS_IDENTITY", "explicit-key-replacement retired originals")
        } finally { activity.finish() }
    }
}

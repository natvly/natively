package com.natively.android

import android.app.Activity
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.spike.spike_app.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Runs the real Activity, Dart entrypoint, JNI bridge, and Android Views. */
class CounterAcceptanceTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    @Test
    fun nativeButtonUpdatesDartStateAndRetainsViews() {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val activity: Activity = instrumentation.startActivitySync(intent)
        try {
            awaitLabel("Count: 0")
            lateinit var root: View
            lateinit var label: TextView
            lateinit var button: Button
            instrumentation.runOnMainSync {
                val host = NativelyAndroidHost.shared
                root = host.registry.getValue(0)
                label = host.registry.getValue(1) as TextView
                button = host.registry.getValue(2) as Button
                assertEquals(3, host.registry.size)
                assertSame(host.rootView, root.parent)
                assertEquals("Increment", button.text.toString())
                // Independent expected geometry from the canonical Dart fixture.
                val density = activity.resources.displayMetrics.density.toDouble()
                assertEquals(200.0 * density, label.width.toDouble(), 0.5)
                assertEquals(50.0 * density, label.height.toDouble(), 0.5)
                assertEquals(70.0 * density, button.top.toDouble(), 0.5)
            }

            for (count in 1..2) {
                instrumentation.runOnMainSync {
                    assertTrue(button.performClick())
                    // State may change synchronously; native commits must be deferred.
                    assertEquals("Count: ${count - 1}", label.text.toString())
                }
                awaitLabel("Count: $count")
                instrumentation.runOnMainSync {
                    val host = NativelyAndroidHost.shared
                    assertSame(root, host.registry[0])
                    assertSame(label, host.registry[1])
                    assertSame(button, host.registry[2])
                    assertEquals(3, host.registry.size)
                    assertEquals("Increment", button.text.toString())
                }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
            instrumentation.waitForIdleSync()
        }
    }

    private fun awaitLabel(expected: String) {
        val deadline = SystemClock.uptimeMillis() + 30_000
        var actual: String? = null
        do {
            instrumentation.runOnMainSync {
                actual = (NativelyAndroidHost.shared.registry[1] as? TextView)?.text?.toString()
            }
            if (actual == expected) return
            SystemClock.sleep(50)
        } while (SystemClock.uptimeMillis() < deadline)
        fail("Timed out waiting for Dart/native round trip: expected '$expected', got '$actual'")
    }
}

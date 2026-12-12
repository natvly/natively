package com.natively.android

import android.content.Intent
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Independent MDC reference: no Natively sheet or callback forwarding. */
class StockSheetOwnershipTest {
    @Test fun matchedOpeningHeights() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetHeights") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared
        var reference: BottomSheetDialog? = null

        fun await(check: () -> Boolean) {
            val end = android.os.SystemClock.uptimeMillis() + 10000
            while (android.os.SystemClock.uptimeMillis() < end) {
                var ready = false
                instrumentation.runOnMainSync { ready = check() }
                if (ready) return
                Thread.sleep(40)
            }
            fail("opening height fixture did not settle")
        }

        fun record(label: String, dialog: BottomSheetDialog, content: View) {
            val sheet = dialog.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
            val point = IntArray(2)
            sheet.getLocationOnScreen(point)
            val visible = android.graphics.Rect()
            sheet.getGlobalVisibleRect(visible)
            android.util.Log.i("SheetHeights", "$label state=${dialog.behavior.state} window=${dialog.window!!.decorView.height} " +
                "content=${content.height} contentParams=${content.layoutParams.width},${content.layoutParams.height} " +
                "sheet=${sheet.height} top=${point[1]} visible=${visible.height()} density=${activity.resources.displayMetrics.density}")
        }

        fun revealBottomAction(dialog: BottomSheetDialog, action: View, label: String) {
            val point = IntArray(2)
            var start = 0
            instrumentation.runOnMainSync {
                val sheet = dialog.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                sheet.getLocationOnScreen(point)
                start = (point[1] + dialog.window!!.decorView.height) / 2
                action.getLocationOnScreen(point)
                android.util.Log.i("SheetHeights", "$label collapsedActionBottom=${point[1] + action.height}")
            }
            instrumentation.uiAutomation.executeShellCommand("input swipe 540 $start 540 100 500").use {
                java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
            }
            await { dialog.behavior.state == BottomSheetBehavior.STATE_EXPANDED }
            Thread.sleep(300)
            instrumentation.runOnMainSync {
                action.getLocationOnScreen(point)
                val bars = action.rootWindowInsets.getInsets(android.view.WindowInsets.Type.navigationBars()).bottom
                assertTrue(point[1] + action.height <= dialog.window!!.decorView.height - bars)
                android.util.Log.i("SheetHeights", "$label expandedActionBottom=${point[1] + action.height} bars=$bars state=${dialog.behavior.state}")
            }
        }

        try {
            for (short in listOf(false, true)) {
                await { host.pageNavigators.values.singleOrNull()?.let { it.isIdle && it.committedRouteCount == 1 } == true }
                instrumentation.runOnMainSync {
                    host.registry.values.filterIsInstance<android.widget.Button>()
                        .single { it.text.toString() == if (short) "Open short sheet" else "Open sheet" }.performClick()
                }
                await { host.pageNavigators.values.singleOrNull()?.let { it.isIdle && it.committedRouteCount == 2 } == true }
                Thread.sleep(500)
                var nativeHeight = 0
                var contentWidth = 0
                var contentHeight = 0
                val nativeWrapper = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelySheetFragment>().single()
                instrumentation.runOnMainSync {
                    val wrapper = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
                        .filterIsInstance<NativelySheetFragment>().single()
                    record("natively-${if (short) "short" else "full"}", wrapper.requireDialog() as BottomSheetDialog, wrapper.requireView())
                    nativeHeight = wrapper.requireView().height
                    contentWidth = wrapper.requireView().layoutParams.width
                    contentHeight = wrapper.requireView().layoutParams.height
                }
                if (!short) revealBottomAction(nativeWrapper.requireDialog() as BottomSheetDialog,
                    host.registry.values.filterIsInstance<android.widget.Button>().single { it.text.toString() == "Close sheet" }, "natively-full")
                instrumentation.runOnMainSync { nativeWrapper.requireDialog().cancel() }
                await { host.pageNavigators.values.single().let { it.isIdle && it.committedRouteCount == 1 } }
                for (naturalShort in if (short) listOf(false, true) else listOf(false)) {
                    lateinit var stock: BottomSheetDialog
                    lateinit var content: FrameLayout
                    lateinit var bottomAction: android.widget.Button
                    instrumentation.runOnMainSync {
                        stock = BottomSheetDialog(activity)
                        reference = stock
                        content = FrameLayout(stock.context)
                        val childHeight = if (naturalShort) Math.round(200 * activity.resources.displayMetrics.density) else nativeHeight
                        content.addView(android.widget.TextView(stock.context).apply { text = "Short body" },
                            FrameLayout.LayoutParams(-1, childHeight))
                        bottomAction = android.widget.Button(stock.context).apply { text = "Close" }
                        content.addView(bottomAction, FrameLayout.LayoutParams(-1, 117, android.view.Gravity.BOTTOM))
                        stock.setContentView(content, android.view.ViewGroup.LayoutParams(contentWidth,
                            if (naturalShort) android.view.ViewGroup.LayoutParams.WRAP_CONTENT else contentHeight))
                        stock.show()
                    }
                    await { content.height > 0 && stock.window!!.decorView.hasWindowFocus() }
                    Thread.sleep(500)
                    instrumentation.runOnMainSync {
                        record(if (naturalShort) "stock-short-wrap" else "stock-matched-${if (short) "short" else "full"}", stock, content)
                    }
                    if (!short) revealBottomAction(stock, bottomAction, "stock-full")
                    instrumentation.runOnMainSync { stock.dismiss() }
                }
            }
        } finally {
            instrumentation.runOnMainSync { reference?.dismiss(); activity.finish() }
        }
    }

    @Test fun stockDismissalAndPredictiveCancellation() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("stockSheet") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        var dialog: BottomSheetDialog? = null

        fun await(message: String, check: () -> Boolean) {
            val end = android.os.SystemClock.uptimeMillis() + 10000
            while (android.os.SystemClock.uptimeMillis() < end) {
                var ready = false
                instrumentation.runOnMainSync { ready = check() }
                if (ready) return
                Thread.sleep(40)
            }
            fail(message)
        }

        fun gesture(points: List<Pair<Float, Float>>) {
            val down = android.os.SystemClock.uptimeMillis()
            points.forEachIndexed { index, point ->
                val action = when (index) {
                    0 -> MotionEvent.ACTION_DOWN
                    points.lastIndex -> MotionEvent.ACTION_UP
                    else -> MotionEvent.ACTION_MOVE
                }
                val event = MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(), action,
                    point.first, point.second, 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                assertTrue(instrumentation.uiAutomation.injectInputEvent(event, true))
                event.recycle()
                Thread.sleep(25)
            }
        }

        try {
            await("Dart home committed") {
                NativelyAndroidHost.shared.pageNavigators.values.singleOrNull()?.isIdle == true
            }
            for (mode in listOf("outside", "drag", "predictive")) {
                var cancelled = 0
                var dismissed = 0
                val states = mutableListOf<Int>()
                lateinit var stock: BottomSheetDialog
                lateinit var sheet: FrameLayout
                instrumentation.runOnMainSync {
                    stock = BottomSheetDialog(activity)
                    dialog = stock
                    stock.setContentView(FrameLayout(stock.context), android.view.ViewGroup.LayoutParams(
                        -1, activity.window.decorView.height))
                    stock.setOnCancelListener { cancelled++ }
                    stock.setOnDismissListener { dismissed++ }
                    stock.behavior.addBottomSheetCallback(object : BottomSheetBehavior.BottomSheetCallback() {
                        override fun onSlide(view: View, offset: Float) = Unit
                        override fun onStateChanged(view: View, state: Int) { states.add(state) }
                    })
                    stock.show()
                    sheet = stock.findViewById(com.google.android.material.R.id.design_bottom_sheet)!!
                    assertFalse(stock.behavior.skipCollapsed)
                    assertFalse(stock.dismissWithAnimation)
                }
                await("stock sheet ready") { sheet.height > 0 && stock.window!!.decorView.hasWindowFocus() }
                Thread.sleep(350)
                val width = stock.window!!.decorView.width.toFloat()
                val height = stock.window!!.decorView.height.toFloat()
                val location = IntArray(2)
                instrumentation.runOnMainSync { sheet.getLocationOnScreen(location) }
                android.util.Log.i("StockSheetOwnership", "$mode before top=${location[1]} height=${sheet.height} window=$height state=${stock.behavior.state}")
                when (mode) {
                    "outside" -> gesture(listOf(width / 2 to location[1] / 2f, width / 2 to location[1] / 2f))
                    "drag" -> gesture((0..20).map { width / 2 to (location[1] + 20 + (height - location[1] - 21) * it / 20) })
                    else -> {
                        val out = (0..12).map { maxOf(1f, width * .045f * it) to height / 2 }
                        gesture(out + out.reversed())
                        Thread.sleep(400)
                        instrumentation.runOnMainSync {
                            assertTrue(stock.isShowing)
                            assertEquals(0, cancelled)
                            assertEquals(0, dismissed)
                        }
                        gesture(out + listOf(width * .54f to height / 2))
                    }
                }
                Thread.sleep(600)
                android.util.Log.i("StockSheetOwnership", "$mode after state=${stock.behavior.state} cancel=$cancelled dismiss=$dismissed states=$states")
                await("stock $mode dismissed") { dismissed == 1 }
                instrumentation.runOnMainSync {
                    assertEquals(1, cancelled)
                    assertEquals(1, dismissed)
                    android.util.Log.i("StockSheetOwnership", "$mode cancel=$cancelled dismiss=$dismissed states=$states")
                }
            }
        } finally {
            instrumentation.runOnMainSync { dialog?.dismiss(); activity.finish() }
        }
    }
}

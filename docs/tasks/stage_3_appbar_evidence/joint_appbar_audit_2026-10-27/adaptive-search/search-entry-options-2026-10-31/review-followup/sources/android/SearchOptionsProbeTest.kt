package com.natively.android

import android.content.Intent
import android.graphics.Bitmap
import android.view.View
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.acceptance.searchacceptance.SearchOptionsActivity
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.junit.Assert.*
import org.junit.Test

class SearchOptionsProbeTest {
    @Test fun options() {
        val i = InstrumentationRegistry.getInstrumentation()
        val only = InstrumentationRegistry.getArguments().getString("mode")
        for (mode in (only?.let { listOf(it) } ?: listOf("icon", "custom", "row", "field"))) {
            val a = i.startActivitySync(Intent(i.targetContext, SearchOptionsActivity::class.java).putExtra("mode", mode).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as SearchOptionsActivity
            i.waitForIdleSync()
            fun shot(state: String) {
                i.waitForIdleSync()
                // Observe a committed hardware-rendered frame after the query/model update.
                val rendered = CountDownLatch(1)
                i.runOnMainSync {
                    val root = a.window.decorView
                    root.viewTreeObserver.registerFrameCommitCallback { rendered.countDown() }
                    root.invalidate()
                }
                assertTrue("$mode $state rendered frame", rendered.await(8, TimeUnit.SECONDS))
                val b = i.uiAutomation.takeScreenshot()
                java.io.File(i.targetContext.getExternalFilesDir(null), "options-$mode-$state.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
                b.recycle()
                i.runOnMainSync { android.util.Log.i("SEARCH_OPTIONS", "$mode $state toolbar=${a.toolbar.width}x${a.toolbar.height} entry=${a.trigger.width}x${a.trigger.height} field=${a.bar?.width}x${a.bar?.height} editor=${a.search.editText.width}x${a.search.editText.height} search=${a.search.currentTransitionState} query=${a.search.text} activations=${a.activations} submissions=${a.submissions}") }
            }
            shot("idle")
            val opened = CountDownLatch(1)
            val closed = CountDownLatch(1)
            i.runOnMainSync { a.search.addTransitionListener { _, _, n -> if (n == SearchView.TransitionState.SHOWN) opened.countDown(); if (n == SearchView.TransitionState.HIDDEN) closed.countDown() } }
            // Dispatch actual pointer input at the laid-out native target.
            val point = IntArray(2)
            i.runOnMainSync {
                val target = if (mode == "icon") findLabel(a.toolbar, "Search documents")!! else a.trigger
                target.getLocationOnScreen(point); point[0] += target.width / 2; point[1] += target.height / 2
            }
            i.uiAutomation.executeShellCommand("input tap ${point[0]} ${point[1]}").close()
            assertTrue("$mode opening", opened.await(8, TimeUnit.SECONDS))
            val imeReady = CountDownLatch(1)
            i.runOnMainSync {
                val root = a.search.rootView
                root.viewTreeObserver.addOnGlobalLayoutListener {
                    if (root.rootWindowInsets?.isVisible(android.view.WindowInsets.Type.ime()) == true && a.search.editText.hasFocus()) imeReady.countDown()
                }
                if (root.rootWindowInsets?.isVisible(android.view.WindowInsets.Type.ime()) == true && a.search.editText.hasFocus()) imeReady.countDown()
            }
            assertTrue("$mode actual IME visible and editor focused", imeReady.await(8, TimeUnit.SECONDS))
            i.uiAutomation.executeShellCommand("input text report").use { android.os.ParcelFileDescriptor.AutoCloseInputStream(it).readBytes() }
            i.waitForIdleSync()
            i.runOnMainSync { assertEquals("report", a.search.text.toString()); assertEquals(1, a.results.adapter.count) }
            shot("editing")
            i.uiAutomation.executeShellCommand("input keyevent 66").use { android.os.ParcelFileDescriptor.AutoCloseInputStream(it).readBytes() }
            shot("results")
            i.runOnMainSync { a.results.getChildAt(0).getLocationOnScreen(point); point[0] += a.results.getChildAt(0).width / 2; point[1] += a.results.getChildAt(0).height / 2 }
            i.uiAutomation.executeShellCommand("input tap ${point[0]} ${point[1]}").close()
            assertTrue("$mode closing", closed.await(8, TimeUnit.SECONDS))
            shot("dismissed")
            i.runOnMainSync { assertEquals(1, a.activations); assertEquals(1, a.submissions); a.finish() }
        }
    }
    private fun findLabel(view: View, label: String): View? {
        if (view.contentDescription?.toString() == label) return view
        if (view is android.view.ViewGroup) for (n in 0 until view.childCount) findLabel(view.getChildAt(n), label)?.let { return it }
        return null
    }
}

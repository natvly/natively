package com.natively.android

import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.ViewGroup
import android.view.KeyEvent
import androidx.activity.OnBackPressedCallback
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.search.SearchView
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Real system Back, with a lower-priority route callback as an independent oracle. */
class SearchLegacyBackAcceptanceTest {
    @Test fun legacyBackDismissesSearchBeforeTheRouteAndRetiresWithItsOwner() {
        assumeTrue(Build.VERSION.SDK_INT < 33)
        val i = InstrumentationRegistry.getInstrumentation()
        val a = i.startActivitySync(Intent(i.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) as MainActivity
        lateinit var viewport: NativelyViewGroup
        lateinit var search: NativelyAppBarSearch
        var routeBacks = 0
        val route = object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() { routeBacks++ }
        }
        fun await(label: String, condition: () -> Boolean) {
            val until = SystemClock.uptimeMillis() + 10000
            while (SystemClock.uptimeMillis() < until) {
                var ready = false
                i.runOnMainSync { ready = condition() }
                if (ready) return
                SystemClock.sleep(50)
            }
            fail(label)
        }
        i.runOnMainSync {
            a.onBackPressedDispatcher.addCallback(route)
            viewport = NativelyViewGroup(a)
            (a.window.decorView as ViewGroup).addView(viewport, ViewGroup.LayoutParams(-1, -1))
            search = NativelyAppBarSearch(a)
            search.attach(NativelyAppBar.create(a), viewport)
            search.searchView.setAutoShowKeyboard(false)
            search.searchView.setVisible(true)
        }
        try {
            i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            await("System Back must dismiss search without reaching the route") {
                search.searchView.currentTransitionState == SearchView.TransitionState.HIDDEN
            }
            assertEquals(0, routeBacks)
            assertFalse(a.isFinishing)
            i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            await("Hidden search must yield Back to its route") { routeBacks == 1 }
            i.runOnMainSync {
                search.searchView.setVisible(true)
                search.teardown()
            }
            i.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            await("Retired search must not intercept Back") { routeBacks == 2 }
            println("SEARCH_LEGACY_BACK PASS sdk=${Build.VERSION.SDK_INT} routeBacks=$routeBacks")
        } finally {
            i.runOnMainSync {
                search.teardown()
                route.remove()
                (viewport.parent as? ViewGroup)?.removeView(viewport)
                a.finish()
            }
        }
    }
}

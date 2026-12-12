package com.natively.counter

import android.os.Bundle
import android.util.Log
import android.view.*
import android.widget.FrameLayout
import androidx.fragment.app.Fragment
import androidx.fragment.app.FragmentActivity
import androidx.transition.Slide
import com.natively.android.NativelyAndroidHost
import com.natively.android.NativelyViewGroup
import java.util.concurrent.CountDownLatch

/** Debug-only lifecycle probe borrowing the already-running application's single host. */
class NavigationRuntimeProbeActivity : FragmentActivity() {
    val ready = CountDownLatch(1)
    var failure: Throwable? = null
    var original: NativelyViewGroup? = null
    var prepared = false
    var verifiedDraw = false
    var sheet: Sheet? = null
    var fragmentStarts = 0
    var fragmentProgresses = 0
    var fragmentCancels = 0
    var fragmentCommits = 0
    private val containerId = View.generateViewId()
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        original = NativelyAndroidHost.shared.rootView
        setContentView(FrameLayout(this).apply { id = containerId })
        if (intent.getBooleanExtra("sheet", false)) {
            sheet = Sheet().also { it.show(supportFragmentManager, "runtime-sheet") }
        } else {
            supportFragmentManager.addOnBackStackChangedListener(object : androidx.fragment.app.FragmentManager.OnBackStackChangedListener {
                override fun onBackStackChanged() {}
                override fun onBackStackChangeStarted(fragment: Fragment, pop: Boolean) { if (pop) fragmentStarts++ }
                override fun onBackStackChangeProgressed(event: androidx.activity.BackEventCompat) { fragmentProgresses++ }
                override fun onBackStackChangeCancelled() { fragmentCancels++ }
                override fun onBackStackChangeCommitted(fragment: Fragment, pop: Boolean) { if (pop) fragmentCommits++ }
            })
            supportFragmentManager.beginTransaction().setReorderingAllowed(true)
                .add(containerId, Page(), "runtime-page").addToBackStack("probe").commit()
        }
    }
    fun prepare(view: NativelyViewGroup, release: () -> Unit) {
        val host = NativelyAndroidHost.shared
        var passes = 0
        view.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                try {
                    check(++passes <= 4) { "Preparation failed to converge" }
                    check(view.width > 0 && view.height > 0 && view.rootWindowInsets != null)
                    Log.i("NAVIGATION_RUNTIME", "measured ${view.width}x${view.height} pass=$passes insets=${view.rootWindowInsets}")
                    if (host.rootView !== view) host.rootView = view
                    host.onWindowInsetsChanged(view.rootWindowInsets)
                    Log.i("NAVIGATION_RUNTIME", "metrics dispatch returned")
                    host.eventDispatcher!!.invoke(0L, "__natively_runtime_frame__", null)
                    val root = host.registry[host.mountedContentRoot]!!
                    check(root.parent === view)
                    check(root.width == view.width && root.height == view.height) {
                        "Dart root ${root.width}x${root.height}, measured ${view.width}x${view.height}"
                    }
                    if (intent.getBooleanExtra("input", false)) {
                        check(host.registry.values.any { it is com.natively.android.NativelyEditText && it.width > 0 })
                    } else {
                        val button = host.registry[2L]!!
                        check(kotlin.math.abs(button.width - 200 * host.density) <= 1)
                        check(kotlin.math.abs(button.height - 50 * host.density) <= 1)
                    }
                    Log.i("NAVIGATION_RUNTIME", "ordinary Dart commit verified root=${root.width}x${root.height}")
                    prepared = true
                    // Reparenting/mutations can request Android layout. Cancel that draw;
                    // recheck actual metrics at the next measured boundary without a timer.
                    if (view.isLayoutRequested) return false
                    view.viewTreeObserver.removeOnPreDrawListener(this)
                    release()
                    return true
                } catch (error: Throwable) {
                    failure = error
                    ready.countDown()
                    view.viewTreeObserver.removeOnPreDrawListener(this)
                    return false
                }
            }
        })
        view.viewTreeObserver.addOnDrawListener {
            if (failure == null) {
                if (!prepared) failure = AssertionError("Visible draw before content readiness")
                else if (!verifiedDraw) {
                    verifiedDraw = true
                    Log.i("NAVIGATION_RUNTIME", "first content draw prepared=$prepared")
                }
                ready.countDown()
            }
        }
    }
    fun restore() {
        NativelyAndroidHost.shared.rootView = original
        NativelyAndroidHost.shared.eventDispatcher?.invoke(0L, "__natively_runtime_frame__", null)
    }
    class Page : Fragment() {
        override fun onCreate(state: Bundle?) {
            super.onCreate(state)
            val edge = if (requireActivity().intent.getBooleanExtra("modal", false)) Gravity.BOTTOM else Gravity.END
            enterTransition = Slide(edge)
            returnTransition = Slide(edge)
            postponeEnterTransition()
        }
        override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View =
            NativelyViewGroup(requireContext()).also {
                (requireActivity() as NavigationRuntimeProbeActivity).prepare(it) { startPostponedEnterTransition() }
            }
    }
    class Sheet : com.natively.probe.ComposedSheet() {
        override fun createContent(): View = NativelyViewGroup(requireContext()).also {
            (requireActivity() as NavigationRuntimeProbeActivity).prepare(it) {}
        }
        override fun stableState() {
            val host = NativelyAndroidHost.shared
            host.updateEnvironment()
            host.eventDispatcher?.invoke(0L, "__natively_runtime_frame__", null)
        }
    }
}

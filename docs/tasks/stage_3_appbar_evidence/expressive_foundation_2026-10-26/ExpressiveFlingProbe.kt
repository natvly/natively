package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.util.Log
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.coordinatorlayout.widget.CoordinatorLayout
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.graphics.Insets
import androidx.core.widget.NestedScrollView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test
import kotlin.math.roundToInt

/** Disposable independent MDC comparison, with the real fixture's viewport and range. */
class ExpressiveFlingProbe {
    private val ins = InstrumentationRegistry.getInstrumentation()
    private fun <T> main(block: () -> T): T { var value: T? = null; ins.runOnMainSync { value = block() }; @Suppress("UNCHECKED_CAST") return value as T }
    private fun find(view: View): NativelyScrollView? = when(view) {
        is NativelyScrollView -> view
        is ViewGroup -> (0 until view.childCount).firstNotNullOfOrNull { find(view.getChildAt(it)) }
        else -> null
    }
    private fun gesture(root: View, from: Float, to: Float, duration: Long, replay: List<Long>? = null): List<Long> {
        val (x, y, d) = main { val p = IntArray(2); root.getLocationOnScreen(p); Triple(p[0]+root.width/2f, p[1].toFloat(), root.resources.displayMetrics.density) }
        val down = SystemClock.uptimeMillis()
        val times = mutableListOf<Long>()
        fun send(action: Int, position: Float) {
            val now = replay?.get(times.size)?.let { down + it } ?: SystemClock.uptimeMillis()
            while (SystemClock.uptimeMillis() < now) SystemClock.sleep(1)
            times.add(now - down)
            val event = MotionEvent.obtain(down, now, action, x, y+position*d, 0).apply { source = InputDevice.SOURCE_TOUCHSCREEN }
            ins.sendPointerSync(event); event.recycle()
            Log.i("ExpressiveFlingProbe", "input action=$action elapsed=${now-down} yDp=$position")
        }
        send(MotionEvent.ACTION_DOWN, from)
        for(i in 1..6) { val due=down+duration*i/6; while(SystemClock.uptimeMillis()<due) SystemClock.sleep(1); send(MotionEvent.ACTION_MOVE, from+(to-from)*i/6) }
        send(MotionEvent.ACTION_UP, to)
        return times
    }
    @Test fun matchedNativeReference() {
        val activity = ins.startActivitySync(Intent(ins.targetContext, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val end=SystemClock.uptimeMillis()+15000
        while(main { NativelyAndroidHost.shared.registry.values.filterIsInstance<NativelyAppBarEnvelope>().none { it.isShown } } && SystemClock.uptimeMillis()<end) SystemClock.sleep(50)
        SystemClock.sleep(800)
        val envelope=main { NativelyAndroidHost.shared.registry.values.filterIsInstance<NativelyAppBarEnvelope>().single { it.isShown } }
        val list=main { find(envelope)!! }
        val density=main { envelope.resources.displayMetrics.density }
        fun observe(name: String, bar: AppBarLayout, child: View) {
            val samples=mutableListOf<Int>()
            repeat(45) { SystemClock.sleep(100); samples.add(main { child.scrollY }); if(it%5==0) Log.i("ExpressiveFlingProbe", "$name t=${(it+1)*100} yDp=${samples.last()/density} barDp=${main { bar.top/density }}") }
            assertEquals("Settlement has no remaining displacement", 1, samples.takeLast(5).distinct().size)
            Log.i("ExpressiveFlingProbe", "$name settled yDp=${samples.last()/density} barDp=${main { bar.top/density }} rangeDp=${main { bar.totalScrollRange/density }}")
        }
        main { Log.i("ExpressiveFlingProbe", "geometry root=${envelope.width}x${envelope.height} inset=${envelope.topInset} list=${list.width}x${list.height} contentDp=${list.contentHeight} rangeDp=${envelope.appBarLayout.totalScrollRange/density}") }
        gesture(envelope,600f,250f,80)
        observe("natively-up",envelope.appBarLayout,list)
        val (start, contentPixels, viewportPixels) = main { Triple(list.scrollY, (list.contentHeight*density).roundToInt(), list.height) }
        main { Log.i("ExpressiveFlingProbe", "natively-down-start yDp=${list.scrollY/density} barDp=${envelope.appBarLayout.top/density}") }
        val duration = InstrumentationRegistry.getArguments().getString("downDurationMs")?.toLong() ?: 300L
        val downTiming=gesture(envelope,250f,650f,duration)
        observe("natively-down",envelope.appBarLayout,list)
        lateinit var root: CoordinatorLayout
        lateinit var appBar: AppBarLayout
        lateinit var reference: NestedScrollView
        main {
            root=CoordinatorLayout(activity)
            appBar=AppBarLayout(activity).apply { fitsSystemWindows=true }
            val title=CollapsingToolbarLayout(activity,null,com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle).apply {
                this.title="Documents"; titleCollapseMode=CollapsingToolbarLayout.TITLE_COLLAPSE_MODE_SCALE
            }
            title.addView(MaterialToolbar(activity).apply { this.title="Documents" },CollapsingToolbarLayout.LayoutParams(-1,activity.resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)).apply { collapseMode=CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN })
            appBar.addView(title,AppBarLayout.LayoutParams(-1,activity.resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_comp_app_bar_medium_flexible_container_height)).apply { scrollFlags=AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL or AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED })
            root.addView(appBar,CoordinatorLayout.LayoutParams(-1,-2))
            reference=NestedScrollView(activity).apply { addView(View(activity).apply { minimumHeight=contentPixels },FrameLayout.LayoutParams(-1,contentPixels)) }
            root.addView(reference,CoordinatorLayout.LayoutParams(-1,viewportPixels).apply { behavior=AppBarLayout.ScrollingViewBehavior() })
            val parent=activity.findViewById<ViewGroup>(android.R.id.content)
            parent.addView(root,FrameLayout.LayoutParams(envelope.width,envelope.height))
            ViewCompat.dispatchApplyWindowInsets(appBar,WindowInsetsCompat.Builder().setInsets(WindowInsetsCompat.Type.statusBars(),Insets.of(0,envelope.topInset,0,0)).build())
            appBar.setExpanded(false,false)
        }
        SystemClock.sleep(600)
        main { reference.scrollTo(0,start); Log.i("ExpressiveFlingProbe", "reference-start root=${root.width}x${root.height} list=${reference.width}x${reference.height} content=${reference.getChildAt(0).height} yDp=${reference.scrollY/density} barDp=${appBar.top/density} rangeDp=${appBar.totalScrollRange/density}") }
        main { assertEquals(start,reference.scrollY); assertEquals(list.height,reference.height); assertEquals(envelope.appBarLayout.totalScrollRange,appBar.totalScrollRange) }
        gesture(root,250f,650f,duration,downTiming)
        observe("reference-down",appBar,reference)
        main { (root.parent as ViewGroup).removeView(root) }
    }
}

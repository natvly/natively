package com.natively.android

import android.content.Intent
import android.os.SystemClock
import android.view.MotionEvent
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.test.platform.app.InstrumentationRegistry
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Real Dart fixture, JNI mutations and native input. */
class AppBarTitleAcceptanceTest {
    @Test fun titleCallbacksDirectionAndImpliedUp() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.startActivitySync(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val host = NativelyAndroidHost.shared
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        fun await(message: String, condition: () -> Boolean) {
            val end = SystemClock.uptimeMillis() + 15000
            while (!main(condition) && SystemClock.uptimeMillis() < end) SystemClock.sleep(50)
            assertTrue(message, main(condition))
        }
        // A medium/large bar is mounted in its collapsing envelope (ADR-0042 stage 2);
        // its own wrapper is then detached while its Toolbar is shown.
        fun bar() = host.registry.values.filterIsInstance<NativelyAppBar>()
            .last { it.isShown || (it.isCollapsingMounted && it.toolbar.isShown) }
        // MDC grows the collapsing layout by the status-bar inset it covers.
        fun expandedHeight() = (bar().toolbar.parent as View).let { layout ->
            layout.height - (androidx.core.view.ViewCompat.getRootWindowInsets(layout)
                ?.getInsets(androidx.core.view.WindowInsetsCompat.Type.statusBars())?.top ?: 0)
        }
        fun button(text: String) = host.registry.values.filterIsInstance<Button>().last { it.isShown && it.text.toString() == text }
        fun tap(getView: () -> View) {
            await("Navigation settled before touch") { host.pageNavigators.values.all { it.isIdle } }
            val point = main { val v=getView();val xy=IntArray(2);v.getLocationOnScreen(xy);(xy[0]+v.width/2f) to (xy[1]+v.height/2f) }
            val time=SystemClock.uptimeMillis()
            for(action in listOf(MotionEvent.ACTION_DOWN,MotionEvent.ACTION_UP)) {
                val event=MotionEvent.obtain(time,SystemClock.uptimeMillis(),action,point.first,point.second,0)
                event.source=android.view.InputDevice.SOURCE_TOUCHSCREEN
                try { instrumentation.sendPointerSync(event) } finally { event.recycle() }
            }
        }
        fun navigation(): View = bar().toolbar.let { toolbar -> (0 until toolbar.childCount).map { toolbar.getChildAt(it) }
            .filterIsInstance<android.widget.ImageButton>().single { it.drawable === toolbar.navigationIcon } }
        await("Medium page attached") { host.registry.values.filterIsInstance<NativelyAppBar>().any { it.isCollapsingMounted && it.toolbar.isShown && it.toolbar.title.toString()=="Documents" } }
        val original=main { bar() };val toolbar=original.toolbar
        val density=main { original.resources.displayMetrics.density }
        for ((size,height) in listOf("medium" to 112,"large" to 152)) {
            if(size=="large") tap { button("Toggle title size") }
            await("MDC expanded $size height") { kotlin.math.abs(expandedHeight()/density-height)<1 }
            assertSame(toolbar,main { bar().toolbar })
            tap { navigation() }
            val action=main { toolbar.menu.getItem(0).title.toString() }
            fun find(v: View): View? {
                if(v.contentDescription?.toString()==action && v.isClickable) return v
                if(v is android.view.ViewGroup) for(i in 0 until v.childCount) find(v.getChildAt(i))?.let { return it }
                return null
            }
            tap { find(toolbar)!! }
            await("Native callbacks") { host.registry.values.filterIsInstance<TextView>().any { it.text.toString()=="Title callbacks: ${if(size=="medium") 1 else 2} / ${if(size=="medium") 1 else 2}" } }
            tap { button("Toggle title direction") }
            await("RTL changed") { bar().layoutDirection == if(size=="medium") View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR }
            // Collapse under real touch is covered by AppBarCollapseAcceptanceTest.
            android.util.Log.i("NativelyTitle","TITLE $size expanded=${main { expandedHeight()/density }} toolbarRetained=true callbacks=true")
        }
        tap { button("Open standard") }
        await("Standard route up arrow") { bar().toolbar.title.toString()=="Standard title" && bar().toolbar.navigationIcon!=null && host.pageNavigators.values.all { it.isIdle } }
        val standardBar = main { bar() }
        assertNotSame(original, standardBar)
        tap { navigation() }
        await("Standard route detached") { !standardBar.isAttachedToWindow }
        await("Implied up returns to retained large page") { bar()===original && bar().toolbar.title.toString()=="Documents" }
        assertTrue(main { host.registry.values.filterIsInstance<TextView>().any { it.text.toString()=="Title callbacks: 2 / 2" } })
    }
}

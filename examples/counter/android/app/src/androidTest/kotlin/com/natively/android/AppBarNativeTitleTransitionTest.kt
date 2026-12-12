package com.natively.android

import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.SystemClock
import android.view.ContextThemeWrapper
import android.view.MotionEvent
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import androidx.coordinatorlayout.widget.CoordinatorLayout
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.ViewCompat
import androidx.core.widget.NestedScrollView
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Test

/** Paired, mounted comparison; the reference never calls Natively's factory/configuration. */
class AppBarNativeTitleTransitionTest {
    private class Pane(val root: CoordinatorLayout, var appBar: AppBarLayout,
                       val toolbar: MaterialToolbar, val body: NestedScrollView,
                       val native: NativelyAppBar?, var title: CollapsingToolbarLayout) {
        var offset = 0
    }

    @Test fun nativeTransitionsSurviveReversalAndThemeReconstruction() {
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        fun <T> main(block: () -> T): T {
            var result: T? = null
            instrumentation.runOnMainSync { result = block() }
            @Suppress("UNCHECKED_CAST") return result as T
        }
        val activity = instrumentation.startActivitySync(Intent(instrumentation.targetContext,
            MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val directory = java.io.File(activity.getExternalFilesDir(null), "native-title-transition").apply { mkdirs() }
        var clicks = 0

        fun theme(dark: Boolean): Context {
            val config = Configuration(activity.resources.configuration).apply {
                fontScale = 1.3f
                uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                    if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            }
            return ContextThemeWrapper(activity.createConfigurationContext(config), if (dark)
                com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
                com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        }
        fun title(context: Context, styled: Boolean): CharSequence {
            if (!styled) return "Expressive title"
            // Independent public Android typography request, not Natively.metricTitle.
            return android.text.SpannableString("Expressive title").apply {
                setSpan(android.text.style.AbsoluteSizeSpan(
                    kotlin.math.ceil(22 * context.resources.displayMetrics.density).toInt()),
                    0, length, android.text.Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
        }
        fun referenceTitle(context: Context, size: Int, toolbar: MaterialToolbar,
                           styled: Boolean): CollapsingToolbarLayout {
            return CollapsingToolbarLayout(context, null, if (size == 1)
                com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle else
                com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle).apply {
                addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1,
                    resources.getDimensionPixelSize(com.google.android.material.R.dimen.m3_appbar_size_compact)).apply {
                    collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
                })
                this.title = title(context, styled)
                toolbar.title = this.title
            }
        }
        fun pane(context: Context, size: Int, styled: Boolean, natively: Boolean): Pane {
            val root = CoordinatorLayout(context)
            val appBar = AppBarLayout(context)
            val native = if (natively) NativelyAppBar.create(context) else null
            val toolbar = native?.toolbar as? MaterialToolbar ?: MaterialToolbar(context)
            val ctl: CollapsingToolbarLayout
            if (native != null) {
                native.configure(size, title(context, styled), View.LAYOUT_DIRECTION_LTR)
                native.mountCollapsing(appBar)
                ctl = appBar.getChildAt(0) as CollapsingToolbarLayout
            } else {
                ctl = referenceTitle(context, size, toolbar, styled)
                appBar.addView(ctl, AppBarLayout.LayoutParams(-1,
                    context.resources.getDimensionPixelSize(if (size == 1)
                        com.google.android.material.R.dimen.m3_comp_app_bar_medium_flexible_container_height else
                        com.google.android.material.R.dimen.m3_comp_app_bar_large_flexible_container_height)).apply {
                    scrollFlags = AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL or
                        AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED
                })
            }
            toolbar.menu.add("Save").apply {
                setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_ALWAYS)
                setOnMenuItemClickListener { clicks++; true }
            }
            val body = NestedScrollView(context).apply {
                addView(TextView(context).apply { text = (1..150).joinToString("\n") { "Row $it" }; textSize = 18f })
            }
            root.addView(appBar, CoordinatorLayout.LayoutParams(-1, -2).apply { behavior = AppBarLayout.Behavior() })
            root.addView(body, CoordinatorLayout.LayoutParams(-1, -1).apply { behavior = AppBarLayout.ScrollingViewBehavior() })
            val pane = Pane(root, appBar, toolbar, body, native, ctl)
            appBar.addOnOffsetChangedListener(AppBarLayout.OnOffsetChangedListener { _, offset -> pane.offset = offset })
            return pane
        }
        fun move(p: Pane, fraction: Double) {
            val target = -(p.appBar.totalScrollRange * fraction).toInt()
            val behavior = (p.appBar.layoutParams as CoordinatorLayout.LayoutParams).behavior as AppBarLayout.Behavior
            val delta = p.offset - target
            if (delta >= 0) {
                behavior.onNestedPreScroll(p.root, p.appBar, p.body, 0, delta,
                    IntArray(2), ViewCompat.TYPE_TOUCH)
            } else {
                // EXIT_UNTIL_COLLAPSED expands on the child's unconsumed downward scroll.
                behavior.onNestedScroll(p.root, p.appBar, p.body, 0, 0, 0, delta,
                    ViewCompat.TYPE_TOUCH, IntArray(2))
            }
            assertEquals("Requested native collapse fraction $fraction", target, p.offset)
        }
        fun save(name: String) {
            instrumentation.uiAutomation.takeScreenshot().also { bitmap ->
                java.io.File(directory, "$name.png").outputStream().use {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, it)
                }
                bitmap.recycle()
            }
        }
        for (size in listOf(1, 2)) for (styled in listOf(false, true)) {
            val panes = main {
                val context = theme(false)
                val native = pane(context, size, styled, true)
                val reference = pane(context, size, styled, false)
                activity.setContentView(LinearLayout(activity).apply {
                    orientation = LinearLayout.VERTICAL
                    ViewCompat.setOnApplyWindowInsetsListener(this) { view, insets ->
                        val safe = insets.getInsets(WindowInsetsCompat.Type.systemBars() or
                            WindowInsetsCompat.Type.displayCutout())
                        view.setPadding(safe.left, safe.top, safe.right, safe.bottom)
                        insets
                    }
                    ViewCompat.requestApplyInsets(this)
                    for ((label, p) in listOf("Natively" to native, "Independent MDC" to reference)) {
                        addView(TextView(context).apply { text = "$label — size $size, scale 1.3, explicit $styled" })
                        addView(p.root, LinearLayout.LayoutParams(-1, 0, 1f))
                    }
                })
                native to reference
            }
            SystemClock.sleep(400)
            val toolbar = panes.first.toolbar
            for ((themeIndex, dark) in listOf(false, true, false).withIndex()) {
                if (themeIndex > 0) main {
                    val context = theme(dark)
                    for (p in listOf(panes.first, panes.second)) {
                        if (p.native != null) {
                            p.native.unmountCollapsing()
                            p.native.refreshTheme(context)
                        } else {
                            // Public title teardown removes MDC's dummy anchor before reuse.
                            p.title.isTitleEnabled = false
                            p.title.removeView(p.toolbar)
                            p.title = referenceTitle(context, size, p.toolbar, styled)
                        }
                        p.root.removeView(p.appBar)
                        p.appBar = AppBarLayout(context)
                        p.offset = 0
                        p.appBar.addOnOffsetChangedListener(AppBarLayout.OnOffsetChangedListener { _, offset -> p.offset = offset })
                        if (p.native != null) {
                            p.native.mountCollapsing(p.appBar)
                            p.title = p.appBar.getChildAt(0) as CollapsingToolbarLayout
                        } else {
                            p.appBar.addView(p.title, AppBarLayout.LayoutParams(-1,
                                context.resources.getDimensionPixelSize(if (size == 1)
                                    com.google.android.material.R.dimen.m3_comp_app_bar_medium_flexible_container_height else
                                    com.google.android.material.R.dimen.m3_comp_app_bar_large_flexible_container_height)).apply {
                                scrollFlags = AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL or
                                    AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED
                            })
                        }
                        p.root.addView(p.appBar, 0, CoordinatorLayout.LayoutParams(-1, -2).apply {
                            behavior = AppBarLayout.Behavior()
                        })
                    }
                    assertSame(toolbar, panes.first.native!!.toolbar)
                }
                SystemClock.sleep(350)
                // Collapse, reverse before the endpoint, collapse fully, expand, and reverse again.
                for ((step, fraction) in listOf(0.0, 0.25, 0.6, 0.35, 1.0, 0.6, 0.0).withIndex()) {
                    val start = main {
                        -panes.first.offset.toDouble() / panes.first.appBar.totalScrollRange
                    }
                    for (frame in 1..12) {
                        main {
                            val sample = start + (fraction - start) * frame / 12
                            move(panes.first, sample); move(panes.second, sample)
                        }
                        SystemClock.sleep(16)
                    }
                    main {
                        move(panes.first, fraction); move(panes.second, fraction)
                        assertEquals(panes.second.title.titleCollapseMode, panes.first.title.titleCollapseMode)
                        assertEquals(panes.second.appBar.totalScrollRange, panes.first.appBar.totalScrollRange)
                        assertEquals(panes.second.offset, panes.first.offset)
                        assertSame(toolbar, panes.first.toolbar)
                    }
                    SystemClock.sleep(120)
                    main {
                        val bitmaps = listOf(panes.first, panes.second).map { p ->
                            Bitmap.createBitmap(p.appBar.width, p.appBar.height, Bitmap.Config.ARGB_8888).also {
                                p.appBar.draw(Canvas(it))
                            }
                        }
                        var different = 0
                        val pixels = bitmaps.map { bitmap ->
                            IntArray(bitmap.width * bitmap.height).also {
                                bitmap.getPixels(it, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
                            }
                        }
                        for (i in pixels[0].indices) if (pixels[0][i] != pixels[1][i]) different++
                        assertEquals("Independent native title rendering", 0, different)
                        android.util.Log.i("NativeTitleTransition", "size=$size styled=$styled dark=$dark step=$step fraction=$fraction offset=${panes.first.offset} range=${panes.first.appBar.totalScrollRange} mode=${panes.first.title.titleCollapseMode} differentPixels=$different")
                        bitmaps.forEach { it.recycle() }
                    }
                    if (themeIndex < 2 && step in listOf(0, 2, 4)) save("size$size-style$styled-theme$themeIndex-step$step")
                }
            }
            // Real input, once per retained toolbar after all theme reconstructions.
            val point = main {
                fun find(v: View): View? {
                    if (v is TextView && v.text.toString() == "Save") return v
                    if (v is android.view.ViewGroup) for (i in 0 until v.childCount) find(v.getChildAt(i))?.let { return it }
                    return null
                }
                assertTrue("Fixture owns the focused window before injecting input", activity.window.decorView.hasWindowFocus())
                val action = find(toolbar)!!
                val r = android.graphics.Rect(); assertTrue(action.getGlobalVisibleRect(r))
                val location = IntArray(2); action.getLocationOnScreen(location)
                val x = location[0] + action.width / 2f
                val y = location[1] + action.height / 2f
                android.util.Log.i("NativeTitleTransition", "touch=$x,$y visible=$r control=${action.width}x${action.height}")
                x to y
            }
            val before = clicks
            val down = SystemClock.uptimeMillis()
            for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
                MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, point.first, point.second, 0).also {
                    it.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                    try { instrumentation.sendPointerSync(it) } finally { it.recycle() }
                }
            }
            assertEquals(before + 1, main { clicks })
        }
    }
}

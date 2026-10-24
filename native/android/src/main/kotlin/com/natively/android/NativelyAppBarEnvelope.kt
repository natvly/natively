package com.natively.android

import android.content.Context
import android.view.View
import android.view.ViewGroup
import androidx.coordinatorlayout.widget.CoordinatorLayout
import com.google.android.material.appbar.AppBarLayout
import kotlin.math.abs

/**
 * ADR-0042 stage 2, amendment C: MDC collapsing containment as ordinary route
 * content. Dart supplies two children, the AppBar and the Scaffold body.
 *
 * - The AppBar's medium/large layout moves into [appBarLayout], which owns the
 *   bar's height and collapse.
 * - The body keeps the size Dart gives it; ScrollingViewBehavior owns its
 *   vertical position while the bar collapses.
 *
 * Dart's body height must equal what MDC allocates (the envelope minus the
 * collapsed bar). A mismatch is reported through [onBodyMismatch], never
 * silently corrected.
 */
internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(context) {
    val appBarLayout: AppBarLayout = AppBarLayout(context).apply {
        // Scaffold keeps top safe-area handling; the bar must not add insets.
        fitsSystemWindows = false
    }

    private var bar: NativelyAppBar? = null
    private var body: View? = null
    private var requestedBodyHeight = -1

    /** Dart's body height and MDC's allocation, both in pixels. */
    var onBodyMismatch: ((dartHeight: Int, nativeHeight: Int) -> Unit)? = null

    init {
        super.addView(appBarLayout, -1, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
    }

    override fun addView(child: View, index: Int, params: ViewGroup.LayoutParams) {
        when {
            child === appBarLayout -> super.addView(child, index, params)
            child is NativelyAppBar -> {
                check(bar == null || bar === child) { "An AppBar envelope holds one AppBar." }
                bar = child
                child.mountCollapsing(appBarLayout)
            }
            else -> {
                check(body == null || body === child) { "An AppBar envelope holds one body." }
                body = child
                val lp = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT)
                lp.behavior = AppBarLayout.ScrollingViewBehavior()
                super.addView(child, -1, lp)
            }
        }
    }

    override fun removeView(view: View) {
        when {
            view === bar -> {
                bar?.unmountCollapsing()
                bar = null
            }
            view === body -> {
                body = null
                requestedBodyHeight = -1
                super.removeView(view)
            }
            else -> super.removeView(view)
        }
    }

    /** Applies Dart's body size; MDC positions the body. */
    fun setBodySize(view: View, width: Int, height: Int) {
        if (view !== body) return
        val lp = view.layoutParams as LayoutParams
        if (lp.width != width || lp.height != height) {
            lp.width = width
            lp.height = height
            view.layoutParams = lp
        }
        requestedBodyHeight = height
    }

    /** The body height MDC allocates: the envelope minus the collapsed bar. */
    val nativeBodyHeight: Int
        get() = height - (appBarLayout.height - appBarLayout.totalScrollRange)

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        super.onLayout(changed, l, t, r, b)
        if (body == null || requestedBodyHeight < 0 || appBarLayout.height == 0) return
        val native = nativeBodyHeight
        if (abs(native - requestedBodyHeight) > 1) onBodyMismatch?.invoke(requestedBodyHeight, native)
    }
}

package com.natively.android

import android.animation.StateListAnimator
import android.content.Context
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import androidx.coordinatorlayout.widget.CoordinatorLayout
import androidx.core.graphics.Insets
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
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
    /** The theme the AppBarLayout is created under; see [refreshTheme]. */
    private var themeContext: Context = context

    var appBarLayout: AppBarLayout = makeAppBarLayout()
        private set

    /**
     * The top safe-area inset in pixels. The bar's surface extends behind the
     * status bar, as Material app bars do. MDC keeps the inset out of the
     * collapse range and pins the bar below it only when it arrives as window
     * insets, so Dart's value is dispatched to the AppBarLayout that way; the
     * window's own insets never reach it.
     */
    var topInset: Int = 0
        set(value) {
            if (field == value) return
            field = value
            dispatchTopInset()
        }

    private fun makeAppBarLayout() = AppBarLayout(themeContext).apply { fitsSystemWindows = true }

    private fun dispatchTopInset() {
        val insets = WindowInsetsCompat.Builder()
            .setInsets(WindowInsetsCompat.Type.statusBars(), Insets.of(0, topInset, 0, 0))
            .build()
        ViewCompat.dispatchApplyWindowInsets(appBarLayout, insets)
        appBarLayout.requestLayout()
    }

    // Dart owns safe areas; the window's insets are already in topInset.
    override fun dispatchApplyWindowInsets(insets: WindowInsets): WindowInsets = insets

    private var bar: NativelyAppBar? = null
    private var body: View? = null
    private data class LiftDefaults(
        val liftOnScroll: Boolean,
        val animator: StateListAnimator?,
        val targetId: Int,
    )
    private var liftDefaults: LiftDefaults? = null
    private var liftTarget: NativelyScrollView? = null
    private var appliedLiftElevation: Float? = null
    private var requestedLiftElevation: Float? = null

    var requestedBodyWidth = -1
        private set

    var requestedBodyHeight = -1
        private set

    /** Dart's body height and MDC's allocation, both in pixels. */
    var onBodyMismatch: ((dartWidth: Int, nativeWidth: Int, dartHeight: Int, nativeHeight: Int) -> Unit)? = null

    init {
        super.addView(appBarLayout, -1, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
    }

    override fun addView(child: View, index: Int, params: ViewGroup.LayoutParams) {
        when {
            child === appBarLayout -> super.addView(child, index, params)
            child is NativelyAppBar -> {
                check(bar == null || bar === child) { "An AppBar envelope holds one AppBar." }
                bar = child
                child.onCollapsingLayoutAdded = ::dispatchTopInset
                child.mountCollapsing(appBarLayout)
                dispatchTopInset()
            }
            else -> {
                check(body == null || body === child) { "An AppBar envelope holds one body." }
                body = child
                // Frames are normally assigned before insertion. Preserve that Dart
                // request, including when an existing body is reattached.
                val lp = LayoutParams(params.width, params.height)
                requestedBodyWidth = params.width
                requestedBodyHeight = params.height
                lp.behavior = AppBarLayout.ScrollingViewBehavior()
                super.addView(child, -1, lp)
            }
        }
    }

    override fun removeView(view: View) {
        when {
            view === bar -> {
                bar?.onCollapsingLayoutAdded = null
                bar?.unmountCollapsing()
                bar = null
                setScrolledUnderElevation(null)
            }
            view === body -> {
                body = null
                requestedBodyWidth = -1
                requestedBodyHeight = -1
                restoreLift()
                super.removeView(view)
            }
            else -> super.removeView(view)
        }
    }

    /**
     * MDC resolves the bar's surface colour once, at creation. A live
     * light/dark change replaces the AppBarLayout so MDC resolves it again
     * under [theme]; the mounted AppBar moves across with its identity.
     */
    fun refreshTheme(theme: Context) {
        themeContext = theme
        val old = appBarLayout
        restoreLift()
        // The collapse position belongs to the user's scroll, not the theme.
        val offset = ((old.layoutParams as? LayoutParams)?.behavior as? AppBarLayout.Behavior)
            ?.topAndBottomOffset ?: 0
        val fresh = makeAppBarLayout()
        appBarLayout = fresh
        super.removeView(old)
        val params = LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT)
        params.behavior = AppBarLayout.Behavior().apply { topAndBottomOffset = offset }
        super.addView(fresh, 0, params)
        bar?.mountCollapsing(fresh)
        dispatchTopInset()
        refreshLift()
    }

    fun setScrolledUnderElevation(elevation: Float?) {
        requestedLiftElevation = elevation
        refreshLift()
    }

    @Suppress("DEPRECATION")
    private fun refreshLift() {
        val elevation = requestedLiftElevation
        val target = if (elevation == null || !isShown) null else uniqueNestedScroll(body)
        if (elevation == null || target == null) {
            restoreLift()
            return
        }
        if (liftDefaults == null) {
            liftDefaults = LiftDefaults(
                appBarLayout.isLiftOnScroll, appBarLayout.stateListAnimator,
                appBarLayout.liftOnScrollTargetViewId,
            )
            appBarLayout.isLiftOnScroll = true
        }
        if (liftTarget !== target) {
            liftTarget = target
            appBarLayout.setLiftOnScrollTargetView(target)
            appBarLayout.requestLayout()
        }
        if (appliedLiftElevation != elevation) {
            appliedLiftElevation = elevation
            // MDC builds the same state-list animator as its XML elevation.
            appBarLayout.setTargetElevation(elevation)
        }
    }

    // Only the primary-scroll enrollment sets nested scrolling. Stop at
    // another envelope or scroll container, which owns its own descendants.
    private fun uniqueNestedScroll(root: View?): NativelyScrollView? {
        var target: NativelyScrollView? = null
        fun visit(view: View): Boolean {
            if (view.visibility != View.VISIBLE) return true
            when (view) {
                is NativelyScrollView -> if (view.isNestedScrollingEnabled) {
                    if (target != null) return false
                    target = view
                }
                is NativelyAppBarEnvelope -> return true
                is ViewGroup -> for (index in 0 until view.childCount) {
                    if (!visit(view.getChildAt(index))) return false
                }
            }
            return true
        }
        return if (root != null && visit(root)) target else null
    }

    private fun restoreLift() {
        val defaults = liftDefaults ?: return
        appBarLayout.setLiftOnScrollTargetViewId(defaults.targetId)
        appBarLayout.isLiftOnScroll = defaults.liftOnScroll
        appBarLayout.stateListAnimator = defaults.animator
        liftDefaults = null
        liftTarget = null
        appliedLiftElevation = null
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        refreshLift()
    }

    override fun onDetachedFromWindow() {
        restoreLift()
        super.onDetachedFromWindow()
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
        requestedBodyWidth = width
        requestedBodyHeight = height
    }

    /** The body height MDC allocates: the envelope minus the collapsed bar. */
    val nativeBodyHeight: Int
        get() = height - (appBarLayout.height - appBarLayout.totalScrollRange)

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        super.onLayout(changed, l, t, r, b)
        if (body == null || requestedBodyHeight < 0 || appBarLayout.height == 0) return
        val native = nativeBodyHeight
        if (abs(native - requestedBodyHeight) > 1 || abs(width - requestedBodyWidth) > 1) {
            onBodyMismatch?.invoke(requestedBodyWidth, width, requestedBodyHeight, native)
        }
    }
}

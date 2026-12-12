package com.natively.android

import android.content.Context
import androidx.swiperefreshlayout.widget.SwipeRefreshLayout

/** Owns the one ordinary scroll target of the AndroidX viewport. */
internal class NativelyRefreshViewport(context: Context) : SwipeRefreshLayout(context) {
    private var target: NativelyScrollView? = null
    private var requested = false

    var onRequest: (() -> Unit)? = null

    init {
        setOnChildScrollUpCallback { _, _ -> target?.let { it.scrollY > 0 } ?: true }
        setOnRefreshListener {
            val request = onRequest
            if (request == null) {
                isRefreshing = false
            } else if (!requested) {
                requested = true
                request()
            }
        }
    }

    fun attachScroll(scroll: NativelyScrollView) {
        target = scroll
        addView(scroll)
        applyRefreshing(requested)
    }

    fun detachScroll(scroll: NativelyScrollView) {
        isRefreshing = false
        removeView(scroll)
        target = null
    }

    fun applyRefreshing(active: Boolean) {
        requested = active
        if (target != null && isRefreshing != active) isRefreshing = active
    }
}

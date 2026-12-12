package com.natively.android

import android.content.res.ColorStateList
import android.graphics.drawable.LayerDrawable
import android.view.View
import android.widget.ImageButton
import android.widget.TextView
import androidx.appcompat.content.res.AppCompatResources
import com.google.android.material.R
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.color.MaterialColors
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import com.google.android.material.shape.MaterialShapeDrawable

/** Retained paint for the pinned MDC Expressive AppBarWithSearch assembly. */
internal class NativelyAppBarSearchPaint(searchBar: SearchBar, searchView: SearchView) {
    private val entry = searchBar.textView
    private val editor = searchView.editText
    private val toolbar = searchView.toolbar

    // MDC 1.14 has no setters for these paint slots. Retain the native drawables
    // and views so MDC still owns their shapes, alpha and state transitions.
    private val entryShape = (searchBar.background as LayerDrawable).getDrawable(0) as MaterialShapeDrawable
    private val surround = searchView.findViewById<View>(R.id.open_search_view_background)
    private val clear = searchView.findViewById<ImageButton>(R.id.open_search_view_clear_button).apply {
        // The FragmentActivity inflater leaves MDC's app:srcCompat unresolved.
        if (drawable == null) setImageDrawable(AppCompatResources.getDrawable(context, R.drawable.ic_clear_black_24))
    }
    private val transitionLabel = searchView.findViewById<TextView>(R.id.open_search_view_dummy_text_view)

    private val entryTint = entryShape.tintList
    private val surroundTint = surround.backgroundTintList
    private val toolbarTint = toolbar.backgroundTintList
    private val entryText = entry.textColors
    private val entryHint = entry.hintTextColors
    private val queryText = editor.textColors
    private val queryHint = editor.hintTextColors
    private val transitionText = transitionLabel.textColors
    private val transitionHint = transitionLabel.hintTextColors

    private var roles: Map<String, Int>? = null
    private var queryOverride: Int? = null
    private var lift = 0f
    private val liftProgress = object : AppBarLayout.LiftOnScrollProgressListener() {
        override fun onUpdate(elevation: Float, appBarLayoutColor: Int, progress: Float) {
            lift = progress
            paintEntrySurface()
        }
    }

    init {
        if (searchBar.isLiftOnScroll) searchBar.addOnAttachStateChangeListener(object : View.OnAttachStateChangeListener {
            private var parentBar: AppBarLayout? = null

            override fun onViewAttachedToWindow(view: View) {
                val parent = generateSequence(view.parent) { it.parent }.filterIsInstance<AppBarLayout>().firstOrNull()
                parentBar = parent
                lift = if (parent?.isLifted == true) 1f else 0f
                parent?.addLiftOnScrollProgressListener(liftProgress)
                paintEntrySurface()
            }

            override fun onViewDetachedFromWindow(view: View) {
                parentBar?.removeLiftOnScrollProgressListener(liftProgress)
                parentBar = null
                lift = 0f
            }
        })
    }

    fun apply(palette: NativelyThemePalette?, explicitQuery: Int?) {
        val next = palette?.roles
        val schemeChanged = roles != next
        if (schemeChanged || queryOverride != explicitQuery) {
            queryOverride = explicitQuery
            editor.setTextColor((explicitQuery ?: next?.getValue("onSurface"))?.let(ColorStateList::valueOf) ?: queryText)
        }
        if (!schemeChanged) return
        roles = next

        val foreground = next?.getValue("onSurface")?.let(ColorStateList::valueOf)
        val secondary = next?.getValue("onSurfaceVariant")?.let(ColorStateList::valueOf)
        entry.setTextColor(foreground ?: entryText)
        entry.setHintTextColor(secondary ?: entryHint)
        editor.setHintTextColor(secondary ?: queryHint)
        transitionLabel.setTextColor(foreground ?: transitionText)
        transitionLabel.setHintTextColor(secondary ?: transitionHint)

        surround.backgroundTintList = next?.getValue("surfaceContainerLow")?.let(ColorStateList::valueOf) ?: surroundTint
        toolbar.backgroundTintList = next?.getValue("surfaceContainerHigh")?.let(ColorStateList::valueOf) ?: toolbarTint

        // Keep MDC's navigation drawable, including the contained fade-through.
        // A color filter on the button survives the native drawable being rebound.
        val back = (0 until toolbar.childCount).asSequence().map(toolbar::getChildAt)
            .filterIsInstance<ImageButton>().firstOrNull { it.drawable === toolbar.navigationIcon }
        if (foreground != null) back?.setColorFilter(foreground.defaultColor) else back?.clearColorFilter()
        if (secondary != null) clear.setColorFilter(secondary.defaultColor) else clear.clearColorFilter()
        if (next == null) entryShape.tintList = entryTint else paintEntrySurface()
    }

    private fun paintEntrySurface() {
        val scheme = roles ?: return
        // Use the same compositing as MDC's stock lift callback. Its own fill
        // continues to track native lift underneath, including on theme removal.
        entryShape.setTint(MaterialColors.layer(
            scheme.getValue("surfaceContainer"), scheme.getValue("surfaceContainerHighest"), lift))
    }
}

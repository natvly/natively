package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Disposable native comparison; expected colors come from independent MDC controls. */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class SearchThemeProbeTest {
    private fun theme(dark: Boolean): Context = ContextThemeWrapper(
        RuntimeEnvironment.getApplication(), if (dark)
            com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)

    private fun searchTheme(context: Context): Context = ContextThemeWrapper(context,
        context.resources.getIdentifier("NativelyAppBarSearchTheme", "style", context.packageName))

    private fun pixel(view: View, search: Boolean): Int {
        if (view is SearchView) view.setVisible(true)
        view.measure(View.MeasureSpec.makeMeasureSpec(800, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(if (search) 1200 else 200, View.MeasureSpec.EXACTLY))
        view.layout(0, 0, view.measuredWidth, view.measuredHeight)
        val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap))
        val color = bitmap.getPixel(view.width / 2, if (search) view.height - 20 else view.height / 2)
        bitmap.recycle()
        return color
    }

    @Test fun retainedSurfaceComparedWithIndependentCurrentTheme() {
        val light = theme(false)
        val dark = theme(true)
        val retained = NativelyAppBarSearch(light)
        val editor = retained.searchView.editText
        retained.apply(emptyMap(), light)
        val lightBar = pixel(retained.searchBar, false)
        val lightView = pixel(retained.searchView, true)
        val darkBar = pixel(SearchBar(searchTheme(dark)), false)
        val darkView = pixel(SearchView(searchTheme(dark)), true)
        assertNotEquals(lightBar, darkBar)
        assertNotEquals(lightView, darkView)

        retained.apply(emptyMap(), dark)
        val configuration = Configuration(dark.resources.configuration).apply {
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or Configuration.UI_MODE_NIGHT_YES
        }
        retained.searchBar.dispatchConfigurationChanged(configuration)
        retained.searchView.dispatchConfigurationChanged(configuration)
        retained.searchView.elevation = retained.searchView.elevation
        retained.searchView.setupWithSearchBar(retained.searchBar)
        val updatedBar = pixel(retained.searchBar, false)
        val updatedView = pixel(retained.searchView, true)
        println("SEARCH_THEME lightBar=%08x darkReferenceBar=%08x updatedBar=%08x lightView=%08x darkReferenceView=%08x updatedView=%08x".format(
            lightBar, darkBar, updatedBar, lightView, darkView, updatedView))
        // Independent MDC construction supplies the current native surface.
        assertEquals(darkBar, updatedBar)
        assertEquals(darkView, updatedView)
        assertNotSame(editor, retained.searchView.editText)
    }
}

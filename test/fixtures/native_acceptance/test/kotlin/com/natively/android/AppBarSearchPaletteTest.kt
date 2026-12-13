package com.natively.android

import android.app.Activity
import android.content.Context
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.drawable.LayerDrawable
import android.os.Looper
import android.text.Selection
import android.view.ContextThemeWrapper
import android.view.View
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.widget.FrameLayout
import android.widget.ImageButton
import com.google.android.material.R
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import com.google.android.material.shape.MaterialShapeDrawable
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarSearchPaletteTest {
    private fun theme(context: Context = RuntimeEnvironment.getApplication(), dark: Boolean = false): Context =
        ContextThemeWrapper(context, if (dark) R.style.Theme_Material3Expressive_Dark_NoActionBar
            else R.style.Theme_Material3Expressive_Light_NoActionBar)

    private fun stockTheme(context: Context) = ContextThemeWrapper(context,
        context.resources.getIdentifier("NativelyAppBarSearchTheme", "style", context.packageName))

    // Deliberately distinct fixtures from Flutter 3.47.2 ColorScheme.fromSeed
    // using 00AF5A and C7378D. The role values come from the oracle.
    private val green = NativelyThemePalette(0, null, mapOf(
        "surfaceContainer" to 0xffebefe7.toInt(),
        "surfaceContainerHighest" to 0xffdfe4dc.toInt(),
        "surfaceContainerHigh" to 0xffe5eae2.toInt(),
        "surfaceContainerLow" to 0xfff1f5ed.toInt(),
        "onSurface" to 0xff181d18.toInt(),
        "onSurfaceVariant" to 0xff414941.toInt(),
    ))
    private val pink = NativelyThemePalette(0, null, mapOf(
        "surfaceContainer" to 0xfff9eaee.toInt(),
        "surfaceContainerHighest" to 0xffeedfe3.toInt(),
        "surfaceContainerHigh" to 0xfff4e4e9.toInt(),
        "surfaceContainerLow" to 0xfffff0f4.toInt(),
        "onSurface" to 0xff21191d.toInt(),
        "onSurfaceVariant" to 0xff504348.toInt(),
    ))

    private fun shape(bar: SearchBar): MaterialShapeDrawable =
        (bar.background as LayerDrawable).getDrawable(0) as MaterialShapeDrawable

    private fun surround(view: SearchView): View = view.findViewById(R.id.open_search_view_background)

    private fun clear(view: SearchView): ImageButton = view.findViewById(R.id.open_search_view_clear_button)

    private fun back(view: SearchView): ImageButton = (0 until view.toolbar.childCount)
        .map(view.toolbar::getChildAt).filterIsInstance<ImageButton>().single { it.drawable === view.toolbar.navigationIcon }

    @Test fun ownerPaletteStylesDistinctNativeSurfacesWithoutReplacingActiveEditing() {
        val context = theme()
        val owner = NativelyAppBar.create(context)
        val search = NativelyAppBarSearch(context)
        search.attach(owner, NativelyViewGroup(context))

        val entry = search.searchBar
        val view = search.searchView
        val editor = view.editText
        val background = entry.background
        owner.applyTheme(green)
        search.apply(mapOf("hintText" to NativelyValue.StringValue("Find documents")), context)
        assertEquals(0xffebefe7.toInt(), shape(entry).tintList!!.defaultColor)
        assertEquals(0xffe5eae2.toInt(), view.toolbar.backgroundTintList?.defaultColor)
        assertEquals(0xfff1f5ed.toInt(), surround(view).backgroundTintList?.defaultColor)
        assertEquals(0xff181d18.toInt(), entry.textView.currentTextColor)
        assertEquals(0xff181d18.toInt(), editor.currentTextColor)
        assertEquals(0xff414941.toInt(), entry.textView.currentHintTextColor)
        assertEquals(0xff414941.toInt(), editor.currentHintTextColor)
        assertNotNull(clear(view).drawable)
        assertEquals(PorterDuffColorFilter(0xff181d18.toInt(), PorterDuff.Mode.SRC_ATOP), back(view).colorFilter)
        assertEquals(PorterDuffColorFilter(0xff414941.toInt(), PorterDuff.Mode.SRC_ATOP), clear(view).colorFilter)

        view.setVisible(true)
        search.apply(search.properties + ("queryColor" to NativelyValue.ColorValue(0xffb52313L)), context)
        editor.setText("café composing")
        Selection.setSelection(editor.text, 3, 8)
        editor.onCreateInputConnection(EditorInfo())!!.setComposingRegion(5, 14)
        assertEquals(5, BaseInputConnection.getComposingSpanStart(editor.text))
        val editable = editor.text
        val events = mutableListOf<String>()
        search.emit = { name, _ -> events.add(name) }

        owner.applyTheme(pink)
        search.apply(search.properties, context)
        assertSame(view, search.searchView)
        assertSame(entry, search.searchBar)
        assertSame(background, entry.background)
        assertSame(editor, search.searchView.editText)
        assertSame(editable, editor.text)
        assertTrue(view.isShowing)
        assertEquals("café composing", editor.text.toString())
        assertEquals(3, editor.selectionStart)
        assertEquals(8, editor.selectionEnd)
        assertEquals(5, BaseInputConnection.getComposingSpanStart(editor.text))
        assertEquals(14, BaseInputConnection.getComposingSpanEnd(editor.text))
        assertTrue(events.isEmpty())
        assertEquals(0xffb52313.toInt(), editor.currentTextColor)
        assertEquals(0xff21191d.toInt(), entry.textView.currentTextColor)
        assertEquals(0xff504348.toInt(), editor.currentHintTextColor)
        assertEquals(0xfff4e4e9.toInt(), view.toolbar.backgroundTintList?.defaultColor)
        search.apply(search.properties - "queryColor", context)
        assertEquals(0xff21191d.toInt(), editor.currentTextColor)
        search.teardown()
    }

    @Test fun nativeLiftAndOmittedPaletteRestoreIndependentMdcDefaults() {
        val controller = Robolectric.buildActivity(Activity::class.java).setup()
        val activity = controller.get()
        val context = theme(activity)
        val referenceContext = stockTheme(context)
        val search = NativelyAppBarSearch(context)
        val referenceBar = SearchBar(referenceContext)
        val referenceView = SearchView(referenceContext)
        val nativeBar = AppBarLayout(referenceContext).apply { setLiftOnScroll(true) }
        val root = FrameLayout(context).apply { addView(nativeBar) }
        activity.setContentView(root)
        nativeBar.addView(search.searchBar)
        nativeBar.addView(referenceBar)
        val base = shape(referenceBar).fillColor!!.defaultColor

        search.apply(emptyMap(), context, green)
        nativeBar.setLifted(true)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
        assertNotEquals("Independent MDC pill must be lifted", base, shape(referenceBar).fillColor!!.defaultColor)
        assertEquals(0xffdfe4dc.toInt(), shape(search.searchBar).tintList!!.defaultColor)

        search.apply(emptyMap(), context, pink)
        assertEquals(0xffeedfe3.toInt(), shape(search.searchBar).tintList!!.defaultColor)
        search.apply(emptyMap(), context, NativelyThemePalette(0, 0xff00af5a.toInt(), null))
        assertEquals(shape(referenceBar).tintList, shape(search.searchBar).tintList)
        assertEquals(shape(referenceBar).fillColor, shape(search.searchBar).fillColor)
        assertEquals(referenceBar.textView.textColors, search.searchBar.textView.textColors)
        assertEquals(referenceView.editText.hintTextColors, search.searchView.editText.hintTextColors)
        assertEquals(referenceView.editText.textColors, search.searchView.editText.textColors)
        assertEquals(referenceView.toolbar.backgroundTintList, search.searchView.toolbar.backgroundTintList)
        assertEquals(surround(referenceView).backgroundTintList, surround(search.searchView).backgroundTintList)
        assertNull(back(search.searchView).colorFilter)
        assertNull(clear(search.searchView).colorFilter)
        assertNotNull(clear(search.searchView).drawable)

        search.apply(emptyMap(), context, green)
        nativeBar.setLifted(false)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
        assertEquals(base, shape(referenceBar).fillColor!!.defaultColor)
        assertEquals(0xffebefe7.toInt(), shape(search.searchBar).tintList!!.defaultColor)
        controller.pause().stop().destroy()
    }
}

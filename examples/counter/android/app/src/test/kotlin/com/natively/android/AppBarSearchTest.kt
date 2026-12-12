package com.natively.android

import android.content.Context
import android.view.ContextThemeWrapper
import android.view.View
import android.view.MenuItem
import android.widget.LinearLayout
import com.google.android.material.button.MaterialButton
import com.google.android.material.search.SearchView
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarSearchTest {
    private fun theme(dark: Boolean): Context = ContextThemeWrapper(
        RuntimeEnvironment.getApplication(), if (dark)
            com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar else
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)

    @Test fun toolbarEndMarginFollowsTheExpressiveAssemblyStyleInBothDirections() {
        val context = theme(true)
        val width = 1280
        // Pinned MDC Expressive Toolbar XML has 4dp at the logical end.
        // AppBarWithSearch explicitly replaces this parent margin with zero.
        val defaultEnd = (4 * context.resources.displayMetrics.density).toInt()
        for (direction in listOf(View.LAYOUT_DIRECTION_LTR, View.LAYOUT_DIRECTION_RTL)) {
            val bar = NativelyAppBar.create(context)
            bar.configure(2, "Chats", direction)
            val search = NativelyAppBarSearch(context)
            fun assertEndMargin(expected: Int) {
                bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                bar.layout(0, 0, width, bar.measuredHeight)

                val toolbar = bar.toolbar
                val row = toolbar.parent as LinearLayout
                val actual = if (direction == View.LAYOUT_DIRECTION_RTL) toolbar.left else row.width - toolbar.right
                assertEquals("Logical end in direction $direction", expected, actual)
            }

            assertEndMargin(defaultEnd)
            bar.setSearchBar(search.searchBar, integrated = true)
            assertEndMargin(0)
            bar.setSearchBar(null)
            assertEndMargin(defaultEnd)
            bar.refreshTheme(theme(false))
            assertEndMargin(defaultEnd)
        }
    }

    @Test fun paddingMovesNativeControlsWithoutResizingTheirTargets() {
        val context = theme(true)
        val density = context.resources.displayMetrics.density.toDouble()
        val width = (400 * density).toInt()
        val margin = (4 * density).toInt()
        for (direction in listOf(View.LAYOUT_DIRECTION_LTR, View.LAYOUT_DIRECTION_RTL)) {
            val bar = NativelyAppBar.create(context)
            bar.configure(2, "Chats", direction)
            val leading = MaterialButton(context, null,
                com.google.android.material.R.attr.materialIconButtonFilledTonalStyle)
            leading.layoutParams = LinearLayout.LayoutParams(-2, -2)
            bar.setLeadingControl(leading)
            val action = MaterialButton(context, null,
                com.google.android.material.R.attr.materialIconButtonFilledTonalStyle)
            bar.toolbar.menu.add("Add").apply {
                actionView = action
                setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM)
            }
            val row = bar.toolbar.parent as LinearLayout
            val search = NativelyAppBarSearch(context)
            fun layout() {
                bar.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                bar.layout(0, 0, width, bar.measuredHeight)
            }
            fun startGap() = if (direction == View.LAYOUT_DIRECTION_RTL) row.width - leading.right else leading.left
            fun endGap() = if (direction == View.LAYOUT_DIRECTION_RTL) bar.toolbar.left else row.width - bar.toolbar.right

            layout()
            val targetSizes = listOf(leading.width, leading.height, action.width, action.height)
            assertTrue(targetSizes.all { it > 0 })
            for ((start, end) in listOf(12.0 to null, null to 18.0, 12.0 to 18.0, 0.0 to 0.0, null to null)) {
                bar.setHorizontalPadding(start, end, density)
                layout()
                assertEquals(((start ?: 0.0) * density).toInt(), startGap())
                assertEquals(margin + ((end ?: 0.0) * density).toInt(), endGap())
                assertEquals(targetSizes, listOf(leading.width, leading.height, action.width, action.height))
            }
            bar.setHorizontalPadding(12.0, null, density)
            bar.setSearchBar(search.searchBar, integrated = true)
            layout()
            assertEquals((12 * density).toInt(), startGap())
            assertEquals(0, endGap())
            bar.refreshTheme(theme(false))
            layout()
            assertEquals((12 * density).toInt(), startGap())
            assertEquals(0, endGap())
            bar.setSearchBar(null)
            bar.setHorizontalPadding(null, null, density)
            layout()
            assertEquals(0, startGap())
            assertEquals(margin, endGap())
        }
    }

    @Test fun integratedFieldRemainsUsableWhenAttachedAfterExpandedTitleMeasurement() {
        for (size in listOf(1, 2)) for (direction in listOf(0, 1)) {
            val context = theme(false)
            val bar = NativelyAppBar.create(context)
            bar.configure(size, "Documents", direction, "Workspace")
            val leading = com.google.android.material.button.MaterialButton(context).apply {
                text = "Lead"
                layoutParams = android.view.ViewGroup.LayoutParams(-2, -2)
            }
            bar.setLeadingControl(leading)
            fun layout() {
                bar.measure(android.view.View.MeasureSpec.makeMeasureSpec(1280, android.view.View.MeasureSpec.EXACTLY),
                    android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
                bar.layout(0, 0, bar.measuredWidth, bar.measuredHeight)
            }
            // Let MDC install its native title anchor before adding the entry.
            layout()
            val search = NativelyAppBarSearch(context)
            search.apply(mapOf("searchPlacement" to NativelyValue.StringValue("appBar")), context)
            search.attach(bar, NativelyViewGroup(context))
            layout()
            val entry = search.searchBar
            assertTrue("Integrated field must retain a usable native allocation: size=$size direction=$direction",
                entry.width >= entry.minimumHeight && entry.height > 0)
            assertTrue(entry.left >= 0 && entry.right <= bar.toolbar.width)
            assertSame(leading, (bar.toolbar.parent as android.view.ViewGroup).getChildAt(0))
            search.teardown()
        }
    }

    @Test fun iconEntryUsesCurrentNativeActionTintAcrossThemesAndQueryStyleClearing() {
        for (integrated in listOf(false, true)) {
            val light = theme(false)
            val search = NativelyAppBarSearch(light)
            val bar = NativelyAppBar.create(light)
            bar.configure(0, "Documents", android.view.View.LAYOUT_DIRECTION_LTR)
            val properties = buildMap<String, NativelyValue> {
                put("searchEntry", NativelyValue.StringValue("icon"))
                if (integrated) put("searchPlacement", NativelyValue.StringValue("appBar"))
            }
            search.apply(properties, light)
            search.attach(bar, NativelyViewGroup(light))
            val item = bar.toolbar.menu.getItem(0)
            for (dark in listOf(false, true, false)) {
                val current = theme(dark)
                bar.refreshTheme(current)
                val attributes = current.obtainStyledAttributes(intArrayOf(androidx.appcompat.R.attr.colorControlNormal))
                val expected = attributes.getColorStateList(0)!!
                attributes.recycle()
                for (override in listOf(true, false)) {
                    search.apply(if (override) properties + ("queryColor" to NativelyValue.ColorValue(0xffcc2200L)) else properties, current)
                    assertSame(item, bar.toolbar.menu.getItem(0))
                    val actual = androidx.core.view.MenuItemCompat.getIconTintList(item)
                    assertNotNull("Ordinary search item needs the native action tint", actual)
                    for (state in arrayOf(intArrayOf(android.R.attr.state_enabled), intArrayOf(-android.R.attr.state_enabled))) {
                        assertEquals(expected.getColorForState(state, expected.defaultColor),
                            actual!!.getColorForState(state, actual.defaultColor))
                    }
                }
            }
            search.teardown()
        }
    }

    @Test fun everyEntryUsesOnlyItsNativeAffordanceAndRetainsEditorAcrossConfiguration() {
        for (entry in listOf<String?>(null, "icon", "field", "none")) for (integrated in listOf(false, true)) {
            val context = theme(false)
            val search = NativelyAppBarSearch(context)
            val bar = NativelyAppBar.create(context)
            bar.configure(0, "Documents", android.view.View.LAYOUT_DIRECTION_LTR)
            val properties = buildMap<String, NativelyValue> {
                entry?.let { put("searchEntry", NativelyValue.StringValue(it)) }
                if (integrated) put("searchPlacement", NativelyValue.StringValue("appBar"))
            }
            search.apply(properties, context)
            search.attach(bar, NativelyViewGroup(context))
            val editor = search.searchView.editText
            val connected = entry == null || entry == "field"
            assertEquals(connected, search.searchBar.parent != null)
            if (connected) assertEquals(integrated, search.searchBar.parent === bar.toolbar)
            assertEquals(if (entry == "icon") 1 else 0, bar.toolbar.menu.size())
            if (entry == "icon") {
                val item = bar.toolbar.menu.getItem(0)
                assertNotNull(item.icon)
                assertFalse("Search action must have an accessible native label", item.title.isNullOrBlank())
            }
            search.apply(properties + ("hintText" to NativelyValue.StringValue("Find documents")), context)
            assertSame(editor, search.searchView.editText)
            assertEquals(if (entry == "icon") 1 else 0, bar.toolbar.menu.size())
            search.teardown()
            assertEquals(0, bar.toolbar.menu.size())
        }
    }

    @Test fun placementAndClearingRetainTheEditorResultsAndPrimaryToolbar() {
        val context = theme(false)
        val search = NativelyAppBarSearch(context)
        val bar = NativelyAppBar.create(context)
        bar.configure(0, "Documents", android.view.View.LAYOUT_DIRECTION_LTR, "Workspace")
        val toolbar = bar.toolbar
        val viewport = NativelyViewGroup(context)
        search.attach(bar, viewport)
        val results = android.widget.FrameLayout(context)
        search.attachResults(results)
        val editor = search.searchView.editText
        val view = search.searchView
        val entry = search.searchBar
        val events = mutableListOf<String>()
        search.emit = { name, _ -> events.add(name) }
        view.setVisible(true)
        events.clear()
        for (integrated in listOf(true, false, true, false)) {
            val properties = if (integrated) mapOf("searchPlacement" to NativelyValue.StringValue("appBar")) else emptyMap()
            search.apply(properties, context)
            assertSame(toolbar, bar.toolbar)
            assertSame(editor, search.searchView.editText)
            assertSame(view, search.searchView)
            assertSame(entry, search.searchBar)
            assertEquals(integrated, entry.parent === toolbar)
            assertTrue(search.searchView.isShowing)
            assertNotNull(results.parent)
            assertTrue("Placement cannot manufacture activity/editing/lifetime events", events.isEmpty())
        }
        search.teardown()
    }

    @Test fun integratedNativeAssemblyMatchesIndependentDocumentedContainerAndClearsDefaults() {
        val context = theme(false)
        val search = NativelyAppBarSearch(context)
        val bar = NativelyAppBar.create(context)
        bar.configure(0, "Documents", android.view.View.LAYOUT_DIRECTION_LTR, "Workspace")
        val normal = com.google.android.material.appbar.MaterialToolbar(bar.toolbar.context)
        bar.setSearchBar(search.searchBar, true)
        val c = android.view.ContextThemeWrapper(context,
            context.resources.getIdentifier("NativelyAppBarSearchTheme", "style", context.packageName))
        val reference = com.google.android.material.appbar.MaterialToolbar(c)
        val host = com.google.android.material.appbar.AppBarLayout(c)
        assertTrue((bar.toolbar.parent as android.view.View).parent is com.google.android.material.appbar.AppBarLayout)
        val actualHost = (bar.toolbar.parent as android.view.View).parent as com.google.android.material.appbar.AppBarLayout
        assertEquals(host.paddingStart, actualHost.paddingStart)
        assertEquals(host.minimumHeight, actualHost.minimumHeight)
        assertEquals(reference.contentInsetStart, bar.toolbar.contentInsetStart)
        assertEquals(reference.paddingStart, bar.toolbar.paddingStart)
        assertEquals(reference.minimumHeight, bar.toolbar.minimumHeight)
        bar.setSearchBar(search.searchBar, false)
        assertSame(bar, (bar.toolbar.parent as android.view.View).parent)
        assertEquals(normal.contentInsetStart, bar.toolbar.contentInsetStart)
        assertEquals(normal.paddingStart, bar.toolbar.paddingStart)
        assertEquals(normal.minimumHeight, bar.toolbar.minimumHeight)
        search.teardown()
    }

    @Test fun integratedAssemblyRefreshesNativeSurfacesWithoutReplacingToolbar() {
        val light = theme(false)
        val bar = NativelyAppBar.create(light)
        val search = NativelyAppBarSearch(light)
        bar.setSearchBar(search.searchBar, true)
        val toolbar = bar.toolbar
        val host = (toolbar.parent as android.view.View).parent as com.google.android.material.appbar.AppBarLayout
        for (dark in listOf(true, false, true)) {
            val current = theme(dark)
            val referenceContext = ContextThemeWrapper(current,
                com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch)
            val referenceToolbar = com.google.android.material.appbar.MaterialToolbar(referenceContext)
            val referenceHost = com.google.android.material.appbar.AppBarLayout(referenceContext)
            bar.refreshTheme(current)
            fun fill(view: android.view.View) =
                (view.background as? com.google.android.material.shape.MaterialShapeDrawable)?.fillColor
            assertEquals("Current native Toolbar surface", fill(referenceToolbar), fill(toolbar))
            assertEquals("Current native AppBar surface", fill(referenceHost), fill(host))
            assertSame(toolbar, bar.toolbar)
            assertSame(host, (toolbar.parent as android.view.View).parent)
        }
        search.teardown()
    }

    @Test fun editorDefaultsAndPartialTypographyRestoreWithOnlyConstructionThemeReplacement() {
        val search = NativelyAppBarSearch(theme(false))
        for (dark in listOf(false, true, false)) {
            val context = theme(dark)
            val reference = SearchView(ContextThemeWrapper(context,
                context.resources.getIdentifier("NativelyAppBarSearchTheme", "style", context.packageName))).editText
            search.apply(emptyMap(), context)
            val editor = search.searchView.editText
            assertEquals(reference.typeface, editor.typeface)
            assertEquals(reference.textSize, editor.textSize, 0.001f)
            assertEquals(reference.currentTextColor, editor.currentTextColor)

            search.apply(mapOf("queryFontWeight" to NativelyValue.IntValue(700)), context)
            assertTrue(editor.typeface.isBold)
            search.apply(emptyMap(), context)
            assertEquals(reference.typeface, editor.typeface)
            assertSame(editor, search.searchView.editText)
        }
    }

    @Test fun themeReplacementTransfersNativeCompositionAndRetiresEditorCallbacks() {
        val search = NativelyAppBarSearch(theme(false))
        val events = mutableListOf<String>()
        search.emit = { name, _ -> events.add(name) }
        search.apply(mapOf("text" to NativelyValue.StringValue("stale Dart")))
        val oldView = search.searchView
        val oldBar = search.searchBar
        val oldEditor = oldView.editText
        oldEditor.setText("café composing")
        android.text.Selection.setSelection(oldEditor.text, 3, 8)
        oldEditor.onCreateInputConnection(android.view.inputmethod.EditorInfo())!!.setComposingRegion(5, 14)
        assertEquals(5, android.view.inputmethod.BaseInputConnection.getComposingSpanStart(oldEditor.text))
        events.clear()
        val current = search.properties
        search.apply(current, theme(true))
        val editor = search.searchView.editText
        assertNotSame(oldView, search.searchView)
        assertNotSame(oldBar, search.searchBar)
        assertEquals("café composing", editor.text.toString())
        assertEquals(3, editor.selectionStart)
        assertEquals(8, editor.selectionEnd)
        assertEquals(-1, android.view.inputmethod.BaseInputConnection.getComposingSpanStart(editor.text))
        assertEquals(listOf("edit"), events)
        events.clear()
        oldEditor.setText("retired edit")
        oldEditor.onEditorAction(android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH)
        oldBar.performClick()
        assertTrue(events.isEmpty())
        assertEquals("café composing", editor.text.toString())
        search.apply(search.properties, theme(true))
        assertSame(editor, search.searchView.editText)
        search.apply(search.properties + ("queryColor" to NativelyValue.ColorValue(0xffabcdefL)), theme(true))
        assertSame(editor, search.searchView.editText)
        search.apply(search.properties, theme(false))
        assertEquals("café composing", search.searchView.editText.text.toString())
        assertTrue(events.isEmpty())
    }

    @Test fun resultsAndToolbarRemainRetainedAcrossThemeAndActivityTransitions() {
        val context = theme(false)
        val search = NativelyAppBarSearch(context)
        val bar = NativelyAppBar.create(context)
        val toolbar = bar.toolbar
        val viewport = NativelyViewGroup(context)
        val route = android.widget.FrameLayout(context)
        viewport.addView(route)
        search.attach(bar, viewport)
        val results = android.widget.ScrollView(context)
        val content = android.widget.TextView(context).apply { text = "Retained results" }
        results.addView(content)
        search.attachResults(results)
        val events = mutableListOf<String>()
        search.emit = { name, _ -> events.add(name) }
        search.searchView.setVisible(true)
        assertEquals(listOf("searchResultsRequired", "searchActivity"), events)
        events.clear()
        val firstEditor = search.searchView.editText
        for (dark in listOf(true, false)) {
            search.apply(search.properties, theme(dark))
            assertSame(viewport, route.parent)
            assertSame(toolbar, bar.toolbar)
            assertSame(results, content.parent)
            assertTrue(results.parent is android.view.ViewGroup)
            assertTrue(search.searchView.isShowing)
            assertTrue(events.isEmpty())
        }
        firstEditor.setText("late retired input")
        assertTrue(events.isEmpty())
        search.searchView.setVisible(false)
        assertEquals(listOf("searchResultsRequired", "searchActivity"), events)
        events.clear()
        search.apply(search.properties, theme(true))
        assertFalse(search.searchView.isShowing)
        assertTrue(events.isEmpty())
        search.teardown()
        assertNull(search.searchView.parent)
        assertSame(viewport, route.parent)
    }

    @Test fun resultsLifecycleIsOrderedDeduplicatedAndIndependentOfEnvironmentAndRetiredViews() {
        val context = theme(false)
        val search = NativelyAppBarSearch(context)
        val bar = NativelyAppBar.create(context)
        val viewport = NativelyViewGroup(context)
        search.attach(bar, viewport)
        val root = android.widget.FrameLayout(context)
        search.attachResults(root)
        val events = mutableListOf<String>()
        search.emit = { name, bytes -> events.add("$name:${bytes.joinToString()}") }
        val oldView = search.searchView
        oldView.setVisible(true)
        oldView.setVisible(true)
        assertEquals(listOf("searchResultsRequired:1", "searchActivity:1"), events)
        events.clear()
        search.apply(search.properties, theme(true))
        assertTrue("Active construction-theme replacement preserves the results lifetime", events.isEmpty())
        oldView.setVisible(false)
        assertTrue("A retired native view cannot release current results", events.isEmpty())
        search.searchView.setVisible(false)
        search.searchView.setVisible(false)
        assertEquals(listOf("searchResultsRequired:0", "searchActivity:0"), events)
        events.clear()
        search.apply(search.properties, theme(false))
        assertTrue("Hidden theme changes cannot remount results", events.isEmpty())
        assertTrue(root.parent is android.view.ViewGroup)
        search.searchView.setVisible(true)
        assertEquals(listOf("searchResultsRequired:1", "searchActivity:1"), events)
        search.teardown()
    }

    @Test fun nativeAdaptiveSearchEntryMatchesIndependentMaterialToolbarPlacement() {
        val context = theme(false)
        val search = NativelyAppBarSearch(context)
        val bar = NativelyAppBar.create(context)
        bar.configure(0, "Documents", android.view.View.LAYOUT_DIRECTION_LTR)
        bar.setSearchBar(search.searchBar)
        val width = 1400
        bar.measure(android.view.View.MeasureSpec.makeMeasureSpec(width, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        bar.layout(0, 0, width, bar.measuredHeight)
        val entry = search.searchBar
        val row = entry.parent as android.view.View
        assertTrue(entry.width > 0)
        assertTrue(entry.width < row.width)
        // Independent equivalent of MDC 1.14's documented XML example. The
        // Toolbar's own content insets need not center on the entire viewport.
        val referenceRow = com.google.android.material.appbar.MaterialToolbar(entry.context)
        val reference = com.google.android.material.search.SearchBar(entry.context)
        val margin = (8 * context.resources.displayMetrics.density).toInt()
        referenceRow.addView(reference, androidx.appcompat.widget.Toolbar.LayoutParams(
            -1, -2, android.view.Gravity.CENTER).apply {
            marginStart = margin
            marginEnd = margin
        })
        referenceRow.measure(android.view.View.MeasureSpec.makeMeasureSpec(width, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        referenceRow.layout(0, 0, width, referenceRow.measuredHeight)
        assertEquals(reference.left, entry.left)
        assertEquals(reference.right, entry.right)
        assertEquals(reference.height, entry.height)
        val placement = entry.layoutParams as androidx.appcompat.widget.Toolbar.LayoutParams
        assertTrue("MDC's native margins must survive programmatic hosting", placement.marginStart > 0)
        assertEquals(placement.marginStart, placement.marginEnd)
    }

}

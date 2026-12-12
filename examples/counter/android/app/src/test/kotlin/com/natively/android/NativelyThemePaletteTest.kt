package com.natively.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.view.View
import kotlin.math.roundToInt
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [24], manifest = Config.NONE)
class NativelyThemePaletteTest {
    @Test
    @Config(sdk = [34])
    fun compactScaffoldPaintsOnceAroundTheSafeNativeRow() {
        val bar = NativelyAppBar.create(org.robolectric.RuntimeEnvironment.getApplication())
        val toolbar = bar.toolbar
        val margin = (4 * bar.resources.displayMetrics.density).roundToInt()
        val width = 400
        val height = 180
        val density = bar.resources.displayMetrics.density
        val insets = NativelyAppBar.decodeScaffoldInsets("[28,7,12]", density.toDouble())!!
        val (top, left, right) = listOf(28, 7, 12).map { (it * density).roundToInt() }
        val theme = NativelyThemePalette(1, null, mapOf("surface" to Color.GREEN))
        val red = NativelyAppBarPaint(0x80ff0000.toInt(), null, null)

        fun layout(width: Int, height: Int) {
            val exact = View.MeasureSpec.EXACTLY
            bar.measure(View.MeasureSpec.makeMeasureSpec(width, exact),
                View.MeasureSpec.makeMeasureSpec(height, exact))
            bar.layout(0, 0, width, height)
        }

        fun assertSurface(expected: Int) {
            val image = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            image.eraseColor(Color.BLUE)
            bar.draw(Canvas(image))
            for ((x, y) in listOf(0 to 5, 0 to 40, 200 to 40, width - 1 to 40)) {
                assertEquals("surface at $x,$y", expected, image.getPixel(x, y))
            }
            image.recycle()
        }

        layout(width - left - right, height - top)
        val row = toolbar.parent as View
        val toolbarTop = row.top + toolbar.top
        bar.scaffoldInsets = insets
        for (rtl in listOf(false, true)) {
            bar.configure(0, "", if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR)
            bar.applyTheme(theme, red)
            layout(width, height)
            assertEquals(left + if (rtl) margin else 0, row.left + toolbar.left)
            assertEquals(top + toolbarTop, row.top + toolbar.top)
            assertEquals(width - left - right - margin, toolbar.width)
            assertNull(toolbar.background)
            assertSurface(0xff80007f.toInt())
        }

        bar.setLeadingControl(View(bar.context).apply {
            layoutParams = android.widget.FrameLayout.LayoutParams(30, 30)
        })
        val leadingHost = bar.getChildAt(0)
        assertNull(leadingHost.background)
        layout(width, height)
        assertSurface(0xff80007f.toInt())

        bar.applyTheme(theme, NativelyAppBarPaint(Color.TRANSPARENT, null, null))
        assertSurface(Color.BLUE)
        bar.applyTheme(theme, null)
        assertSurface(Color.GREEN)
        bar.scaffoldInsets = null
        bar.applyTheme(null)
        assertNull(bar.background)
        assertNotNull(toolbar.background)
        assertNotNull(leadingHost.background)
        assertEquals(0, bar.paddingTop)
        assertSame(toolbar, bar.toolbar)
    }

    @Test fun compactScaffoldInsetsRejectMalformedPayloads() {
        for (encoded in listOf("[]", "[0,0,0,0]", "[null,0,0]", "[0,\"1\",0]", "[-1,0,0]", "[1e30,0,0]")) {
            assertNull(encoded, NativelyAppBar.decodeScaffoldInsets(encoded, 3.0))
        }
    }

    @Test fun appBarPaletteClearsWithoutReplacingToolbarBackground() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        val bar = NativelyAppBar.create(context)
        val reference = NativelyAppBar.create(context)
        val background = bar.toolbar.background
        bar.applyTheme(NativelyThemePalette(1, null, mapOf("surface" to android.graphics.Color.GREEN,
            "onSurface" to android.graphics.Color.BLACK)))
        assertEquals(android.graphics.Color.GREEN, bar.toolbar.backgroundTintList!!.defaultColor)
        assertSame(background, bar.toolbar.background)
        bar.applyTheme(null)
        assertEquals(reference.toolbar.backgroundTintList, bar.toolbar.backgroundTintList)
        assertSame(background, bar.toolbar.background)
    }

    @Test fun accentOnlyAndInvalidDeclarations() {
        val palette = NativelyThemePalette.decode("[1,1,4279665482,null]")!!
        assertEquals(1, palette.brightness)
        assertEquals(0xff16834a.toInt(), palette.accent)
        assertNull(palette.roles)
        val extended = NativelyThemePalette.decode("[2,1,null,null]")!!
        assertEquals(1, extended.brightness)
        assertNull(extended.accent)
        assertNull(extended.roles)

        for (encoded in listOf("[]", "[3,1,null,null]", "[2,1,[],null]", "[true,1,null,null]",
            "[1,2,null,null]", "[1,1,-1,null]", "[1,1,4294967296,null]",
            "[1,1,1.5,null]", "[1,1,null,{}]", "[1,1,null,null,0,0]")) {
            assertNull(encoded, NativelyThemePalette.decode(encoded))
        }
    }
}

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [24], manifest = Config.NONE)
class NativelySelectedIconTest {
    @Test fun badgePaletteUpdatesAndResetsWithoutReplacingTheBadge() {
        val context = android.view.ContextThemeWrapper(
            org.robolectric.RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar,
        )
        val view = NativelyNavigationBar(context) {}
        val bar = view.getChildAt(0) as com.google.android.material.bottomnavigation.BottomNavigationView
        val home = bar.menu.add(0, 1, 0, "Home")
        val inbox = bar.menu.add(0, 2, 1, "Inbox")
        home.isChecked = true
        val badge = bar.getOrCreateBadge(inbox.itemId)
        badge.text = "8"
        val background = badge.backgroundColor
        val foreground = badge.badgeTextColor
        val description = badge.contentDescription

        for (color in listOf(0xff1a45d1, 0xff006133, 0xff6b148a)) {
            view.applyTheme(NativelyThemePalette(1, null, mapOf(
                "error" to color.toInt(), "onError" to android.graphics.Color.WHITE,
            )))
            assertSame(badge, bar.getBadge(inbox.itemId))
            assertEquals(color.toInt(), badge.backgroundColor)
            assertEquals(android.graphics.Color.WHITE, badge.badgeTextColor)
            assertEquals("8", badge.text)
            assertEquals(description, badge.contentDescription)
            assertTrue(home.isChecked)
        }
        view.applyTheme(null)
        assertSame(badge, bar.getBadge(inbox.itemId))
        assertEquals(background, badge.backgroundColor)
        assertEquals(foreground, badge.badgeTextColor)
        assertEquals("8", badge.text)
        assertEquals(description, badge.contentDescription)
        assertTrue(home.isChecked)
    }

    @Test fun systemBrightnessRefreshAndPaletteClearingRetainSelection() {
        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        val context = android.view.ContextThemeWrapper(
            org.robolectric.RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar,
        )
        val view = NativelyNavigationBar(context) {}
        val bar = view.getChildAt(0) as com.google.android.material.bottomnavigation.BottomNavigationView
        val first = bar.menu.add(0, 1, 0, "First")
        val second = bar.menu.add(0, 2, 1, "Second")
        second.isChecked = true
        val background = bar.background
        val light = bar.itemIconTintList!!.defaultColor

        fun assertCurrentDefaults() {
            val freshContext = android.view.ContextThemeWrapper(context.createConfigurationContext(context.resources.configuration),
                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
            val stock = com.google.android.material.bottomnavigation.BottomNavigationView(freshContext)
            for (state in arrayOf(intArrayOf(), intArrayOf(android.R.attr.state_checked),
                intArrayOf(-android.R.attr.state_enabled), intArrayOf(android.R.attr.state_pressed))) {
                assertEquals(stock.itemIconTintList!!.getColorForState(state, 0), bar.itemIconTintList!!.getColorForState(state, 0))
                assertEquals(stock.itemTextColor!!.getColorForState(state, 0), bar.itemTextColor!!.getColorForState(state, 0))
            }
            assertEquals(stock.backgroundTintList, bar.backgroundTintList)
            assertEquals((stock.background as com.google.android.material.shape.MaterialShapeDrawable).fillColor,
                (bar.background as com.google.android.material.shape.MaterialShapeDrawable).fillColor)
            assertEquals(stock.itemActiveIndicatorColor, bar.itemActiveIndicatorColor)
            assertSame(first, bar.menu.getItem(0))
            assertSame(second, bar.menu.getItem(1))
            assertSame(background, bar.background)
            assertTrue(second.isChecked)
        }

        for (qualifier in listOf("night", "notnight", "night")) {
            org.robolectric.RuntimeEnvironment.setQualifiers(qualifier)
            view.dispatchConfigurationChanged(context.resources.configuration)
            assertCurrentDefaults()
            if (qualifier == "night") assertNotEquals(light, bar.itemIconTintList!!.defaultColor)
        }

        val palette = NativelyThemePalette(1, null, mapOf("surfaceContainer" to android.graphics.Color.GREEN,
            "onSecondaryContainer" to android.graphics.Color.BLUE))
        view.applyTheme(palette)
        assertEquals(android.graphics.Color.GREEN, bar.backgroundTintList!!.defaultColor)
        org.robolectric.RuntimeEnvironment.setQualifiers("notnight")
        view.dispatchConfigurationChanged(context.resources.configuration)
        assertEquals(android.graphics.Color.GREEN, bar.backgroundTintList!!.defaultColor)
        assertTrue(second.isChecked)
        view.applyTheme(null)
        assertCurrentDefaults()
    }

    @Test fun checkedDrawableAndRemovalKeepNativeMenuIdentity() {
        val context = android.view.ContextThemeWrapper(
            org.robolectric.RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar,
        )
        val selector = "[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]"
        val glyph = org.json.JSONArray().put(selector).put(59530).put(24.0).toString()
        val selected = org.json.JSONArray().put(selector).put(58826).put(24.0).toString()
        val view = NativelyNavigationBar(context) {}
        val model = NativelyNavigationBar.Configuration(0, true, false, listOf(
            NativelyNavigationBar.Destination("Home", glyph, true, selected),
            NativelyNavigationBar.Destination("Other", glyph, true),
        ))
        view.configure(model)
        val bar = view.getChildAt(0) as com.google.android.material.bottomnavigation.BottomNavigationView
        val item = bar.menu.getItem(0)
        val states = item.icon as android.graphics.drawable.StateListDrawable
        states.state = intArrayOf(android.R.attr.state_checked)
        val checked = states.current
        states.state = intArrayOf()
        assertNotSame(checked, states.current)
        assertTrue(item.isChecked)
        bar.menu.performIdentifierAction(2, 0)
        assertTrue(item.isChecked)
        view.configure(model.copy(selected = 1))
        assertTrue(bar.menu.getItem(1).isChecked)
        assertSame(item, bar.menu.getItem(0))
        view.configure(model.copy(destinations = model.destinations.map { it.copy(selectedGlyph = null) }))
        assertSame(item, bar.menu.getItem(0))
        assertFalse(item.icon is android.graphics.drawable.StateListDrawable)
    }
}

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [24], manifest = Config.NONE)
class NativelyThemedButtonTest {
    @Test fun legacyPairingCompositesAgainstDeclaredSurface() {
        assertEquals(android.graphics.Color.WHITE, NativelyThemePalette.onAccent(0xff16834a.toInt(), android.graphics.Color.WHITE))
        assertEquals(android.graphics.Color.BLACK, NativelyThemePalette.onAccent(0x8016834a.toInt(), android.graphics.Color.WHITE))
        assertEquals(android.graphics.Color.WHITE, NativelyThemePalette.onAccent(0x8016834a.toInt(), android.graphics.Color.BLACK))
    }

    @Test fun nativeShapeStatesOverridesAndClearingSurviveThemeReplacement() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        for (dark in listOf(false, true)) {
            for (profile in 1..4) {
                val input = NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = profile,
                    brightness = if (dark) 0 else 1, selectable = true, selected = true)
                val button = NativelyMeasurementHost.makeConfiguredButton(context, input)
                val shape = button.shapeAppearance
                val background = button.background
                val originalColors = button.textColors
                val palette = NativelyThemePalette(input.brightness, 0xff16834a.toInt(), null)
                val themedInput = input.copy(nativeTheme = palette)
                val themed = NativelyMeasurementHost.makeConfiguredButton(context, themedInput)
                button.isPressed = true
                NativelyMeasurementHost.applyConfiguredButton(button, themed)
                assertSame(shape, button.shapeAppearance)
                assertSame(background, button.background)
                assertTrue(button.isPressed)
                assertTrue(button.isChecked)
                if (profile == 2) assertEquals(android.graphics.Color.WHITE, button.currentTextColor)
                button.isEnabled = false
                assertTrue(android.graphics.Color.alpha(button.currentTextColor) < 255)
                button.isEnabled = true
                val explicit = NativelyMeasurementHost.makeConfiguredButton(context,
                    themedInput.copy(foreground = android.graphics.Color.MAGENTA))
                NativelyMeasurementHost.applyConfiguredButton(button, explicit)
                assertEquals(android.graphics.Color.MAGENTA, button.currentTextColor)
                val cleared = NativelyMeasurementHost.makeConfiguredButton(context, input)
                NativelyMeasurementHost.applyConfiguredButton(button, cleared)
                assertSame(shape, button.shapeAppearance)
                assertSame(background, button.background)
                for (state in arrayOf(intArrayOf(), intArrayOf(-android.R.attr.state_enabled),
                    intArrayOf(android.R.attr.state_checkable), intArrayOf(android.R.attr.state_checkable, android.R.attr.state_checked))) {
                    assertEquals(originalColors.getColorForState(state, 0), button.textColors.getColorForState(state, 0))
                }
            }
        }
    }

    @Test fun suppliedSchemeOnPrimaryWinsOverLegacyPairing() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        val palette = NativelyThemePalette(1, 0xff16834a.toInt(), mapOf("onPrimary" to android.graphics.Color.CYAN))
        val button = NativelyMeasurementHost.makeConfiguredButton(context,
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 2, nativeTheme = palette))
        assertEquals(android.graphics.Color.CYAN, button.currentTextColor)
    }

    @Test fun labelProfilesMapDistinctRolesAndRestoreNativeColors() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        val roles = mapOf("primary" to Color.BLUE, "onPrimary" to Color.YELLOW,
            "secondaryContainer" to Color.GREEN, "onSecondaryContainer" to Color.MAGENTA,
            "onSurfaceVariant" to Color.RED, "outlineVariant" to Color.CYAN,
            "surfaceContainerLow" to Color.LTGRAY, "onSurface" to Color.BLACK)
        val fills = listOf(Color.BLUE, Color.GREEN, Color.TRANSPARENT, Color.LTGRAY)
        val titles = listOf(Color.YELLOW, Color.MAGENTA, Color.RED, Color.BLUE)
        val disabled = intArrayOf(-android.R.attr.state_enabled)

        for (brightness in listOf(0, 1)) {
            for ((index, profile) in (2..5).withIndex()) {
                val input = NativelyMeasurementHost.ButtonConfiguration("Action", profile = profile, brightness = brightness)
                val button = NativelyMeasurementHost.makeConfiguredButton(context, input)
                val stock = NativelyMeasurementHost.makeConfiguredButton(context, input)
                val themedInput = input.copy(nativeTheme = NativelyThemePalette(brightness, null, roles))
                val themed = NativelyMeasurementHost.makeConfiguredButton(context, themedInput)
                NativelyMeasurementHost.applyConfiguredButton(button, themed)
                assertEquals(fills[index], button.backgroundTintList!!.defaultColor)
                assertEquals(titles[index], button.currentTextColor)
                if (profile == 4) assertEquals(Color.CYAN, button.strokeColor!!.defaultColor)
                assertEquals(Color.alpha(stock.textColors.getColorForState(disabled, 0)),
                    Color.alpha(button.textColors.getColorForState(disabled, 0)))

                val explicit = NativelyMeasurementHost.makeConfiguredButton(context,
                    themedInput.copy(background = Color.WHITE, foreground = Color.BLACK))
                NativelyMeasurementHost.applyConfiguredButton(button, explicit)
                assertEquals(Color.WHITE, button.backgroundTintList!!.defaultColor)
                assertEquals(Color.BLACK, button.currentTextColor)

                NativelyMeasurementHost.applyConfiguredButton(button, stock)
                assertEquals(stock.backgroundTintList!!.defaultColor, button.backgroundTintList!!.defaultColor)
                assertEquals(stock.textColors.defaultColor, button.currentTextColor)
                assertEquals(stock.strokeColor?.defaultColor, button.strokeColor?.defaultColor)
            }
        }
    }

    @Test fun legacyPairingUsesExplicitEnabledFill() {
        val context = org.robolectric.RuntimeEnvironment.getApplication()
        val palette = NativelyThemePalette(1, 0xff16834a.toInt(), null)
        val button = NativelyMeasurementHost.makeConfiguredButton(context,
            NativelyMeasurementHost.ButtonConfiguration("", family = 2, profile = 2,
                background = android.graphics.Color.WHITE, nativeTheme = palette))
        assertEquals(android.graphics.Color.BLACK, button.currentTextColor)
    }
}

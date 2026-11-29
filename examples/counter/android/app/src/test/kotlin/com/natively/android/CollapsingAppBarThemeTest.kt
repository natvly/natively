package com.natively.android

import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.text.SpannableString
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.view.ContextThemeWrapper
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import com.google.android.material.appbar.CollapsingToolbarLayout
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.util.ReflectionHelpers

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class CollapsingAppBarThemeTest {
    @Test fun liftUsesOneVisibleNestedScrollAndRestoresTheSameAnimator() {
        val activity = Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val context = theme(dark = false)
        val envelope = NativelyAppBarEnvelope(context)
        val body = FrameLayout(context)
        val first = NativelyScrollView(context).apply { isNestedScrollingEnabled = true }
        val second = NativelyScrollView(context).apply { isNestedScrollingEnabled = true }
        body.addView(first)
        envelope.addView(body)
        activity.setContentView(envelope)
        val native = envelope.appBarLayout
        val stock = native.stateListAnimator

        envelope.setScrolledUnderElevation(24f)
        val custom = native.stateListAnimator
        assertNotSame(stock, custom)
        envelope.setScrolledUnderElevation(24f)
        assertSame(custom, native.stateListAnimator)

        body.addView(second)
        envelope.setScrolledUnderElevation(24f)
        assertSame(stock, native.stateListAnimator)

        first.visibility = View.INVISIBLE
        envelope.setScrolledUnderElevation(24f)
        assertNotSame(stock, native.stateListAnimator)
        envelope.setScrolledUnderElevation(null)
        assertSame(stock, native.stateListAnimator)
    }

    @Test fun matchingCharactersRetainTheTitleWithItsCurrentSpans() {
        val light = theme(dark = false)
        val dark = theme(dark = true)
        val bar = NativelyAppBar.create(light)
        val toolbar = bar.toolbar
        val initial = Color.rgb(23, 31, 24)
        val current = Color.rgb(221, 235, 218)
        val explicit = Color.MAGENTA
        val direction = View.LAYOUT_DIRECTION_LTR

        bar.configure(2, coloredTitle(initial), direction)
        assertEquals(initial, titleColor(container(bar)))

        bar.refreshTheme(dark)
        val retained = container(bar)
        assertEquals(initial, titleColor(retained))
        bar.configure(2, coloredTitle(current), direction)
        assertEquals(current, titleColor(retained))

        bar.configure(2, coloredTitle(explicit), direction)
        bar.applyTheme(palette(dark = true, container = Color.rgb(37, 45, 38)))
        assertEquals(explicit, titleColor(retained))
        assertEquals("Chats", retained.contentDescription.toString())
        assertSame(retained, container(bar))
        assertSame(toolbar, retained.findViewById<View>(toolbar.id))
    }

    @Test fun resolvedCollapsingForegroundsUpdateAndClearWithTheRetainedLabels() {
        val explicitTitle = Color.argb(182, 20, 50, 100)
        val explicitSubtitle = Color.argb(211, 90, 40, 10)
        val direction = View.LAYOUT_DIRECTION_LTR
        val dark = theme(dark = true)
        val light = theme(dark = false)
        val background = Color.rgb(235, 239, 231)
        val barPaint = NativelyAppBarPaint(null, Color.BLUE, null)

        for (size in listOf(1, 2)) {
            val bar = NativelyAppBar.create(light)
            val toolbar = bar.toolbar
            bar.configure(size, "Chats", direction, "Current conversations",
                titleForeground = explicitTitle, subtitleForeground = explicitSubtitle)
            bar.applyTheme(palette(dark = false, container = background), barPaint)
            val initial = container(bar)

            assertEquals(listOf(explicitTitle, explicitTitle), foregrounds(initial, "collapsingTitleHelper"))
            assertEquals(listOf(explicitSubtitle, explicitSubtitle), foregrounds(initial, "collapsingSubtitleHelper"))

            bar.refreshTheme(dark)
            val refreshed = container(bar)
            assertEquals(listOf(explicitTitle, explicitTitle), foregrounds(refreshed, "collapsingTitleHelper"))
            assertEquals(listOf(explicitSubtitle, explicitSubtitle), foregrounds(refreshed, "collapsingSubtitleHelper"))

            val replacement = Color.RED
            bar.configure(size, "Chats", direction, "Current conversations", titleForeground = replacement)
            bar.applyTheme(null, barPaint)
            val defaultSubtitle = com.google.android.material.appbar.CollapsingToolbarLayout(dark, null,
                if (size == 1) com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle
                else com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
            assertEquals(listOf(replacement, replacement), foregrounds(refreshed, "collapsingTitleHelper"))
            assertEquals(foregrounds(defaultSubtitle, "collapsingSubtitleHelper"),
                foregrounds(refreshed, "collapsingSubtitleHelper"))

            bar.configure(size, "Chats", direction, "Current conversations")
            bar.applyTheme(null, barPaint)
            assertEquals(listOf(Color.BLUE, Color.BLUE), foregrounds(refreshed, "collapsingTitleHelper"))
            assertSame(refreshed, container(bar))
            assertSame(toolbar, refreshed.findViewById<View>(toolbar.id))
        }
    }

    private fun foregrounds(container: CollapsingToolbarLayout, helperName: String): List<Int> {
        val helper = ReflectionHelpers.getField<Any>(container, helperName)
        return listOf("expandedTextColor", "collapsedTextColor").map { field ->
            ReflectionHelpers.getField<android.content.res.ColorStateList>(helper, field).defaultColor
        }
    }

    @Test fun schemeChangesOnlyTheNativeContentScrimColorAndClearingRestoresIt() {
        for (size in listOf(1, 2)) {
            val light = theme(dark = false)
            val dark = theme(dark = true)
            val bar = NativelyAppBar.create(light)
            bar.configure(size, "Chats", View.LAYOUT_DIRECTION_LTR)
            val initial = container(bar)
            val darkReference = NativelyAppBar.create(dark)
            darkReference.configure(size, "Chats", View.LAYOUT_DIRECTION_LTR)
            val expectedDark = container(darkReference)
            val mode = initial.titleCollapseMode
            val trigger = initial.scrimVisibleHeightTrigger
            val statusScrim = initial.statusBarScrim
            val lightScrim = Color.rgb(235, 239, 231)
            val darkScrim = Color.rgb(28, 33, 28)

            bar.applyTheme(palette(dark = false, container = lightScrim))
            assertEquals(rgb(lightScrim), scrim(initial))
            assertEquals(mode, initial.titleCollapseMode)
            assertEquals(trigger, initial.scrimVisibleHeightTrigger)
            assertSame(statusScrim, initial.statusBarScrim)

            bar.refreshTheme(dark)
            bar.applyTheme(palette(dark = true, container = darkScrim))
            val updated = container(bar)
            assertEquals(rgb(darkScrim), scrim(updated))
            assertEquals(expectedDark.titleCollapseMode, updated.titleCollapseMode)
            assertEquals(expectedDark.scrimVisibleHeightTrigger, updated.scrimVisibleHeightTrigger)

            bar.applyTheme(NativelyThemePalette(0, Color.GREEN, null))
            assertEquals(scrim(expectedDark), scrim(updated))
            bar.applyTheme(palette(dark = true, container = darkScrim))
            bar.applyTheme(null)
            assertEquals(scrim(expectedDark), scrim(updated))
            assertSame(updated, container(bar))
        }
    }

    @Test fun recreatingTheNativeEnvelopeKeepsTheCurrentSchemeWithoutAnotherDartUpdate() {
        val dark = theme(dark = true)
        val light = theme(dark = false)
        val envelope = NativelyAppBarEnvelope(dark)
        val bar = NativelyAppBar.create(dark)
        bar.configure(2, "Chats", View.LAYOUT_DIRECTION_LTR)
        envelope.addView(bar)
        val priorHost = envelope.appBarLayout
        val surface = 0xff101010.toInt()
        val collapsed = 0xff1c211c.toInt()
        val darkPalette = palette(dark = true, container = collapsed)
        bar.applyTheme(darkPalette.copy(roles = darkPalette.roles!! + ("surface" to surface)))
        assertEquals(surface, priorHost.backgroundTintList?.defaultColor)

        // This is the native configuration order before Dart publishes a new
        // batch, or with a fixed ThemeMode that publishes no palette change.
        bar.refreshTheme(light)
        envelope.refreshTheme(light)

        val currentHost = envelope.appBarLayout
        assertNotSame(priorHost, currentHost)
        assertEquals(surface, currentHost.backgroundTintList?.defaultColor)
        assertEquals(rgb(collapsed), scrim(container(currentHost)))
        bar.applyTheme(null)
        assertEquals(null, currentHost.backgroundTintList)
    }

    private fun theme(dark: Boolean): Context {
        val app = RuntimeEnvironment.getApplication()
        val configuration = Configuration(app.resources.configuration)
        val mask = Configuration.UI_MODE_NIGHT_MASK
        val night = if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        configuration.uiMode = (configuration.uiMode and mask.inv()) or night
        return ContextThemeWrapper(app.createConfigurationContext(configuration),
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
    }

    private fun palette(dark: Boolean, container: Int) = NativelyThemePalette(
        if (dark) 0 else 1,
        null,
        mapOf(
            "surface" to if (dark) Color.BLACK else Color.WHITE,
            "onSurface" to if (dark) Color.WHITE else Color.BLACK,
            "surfaceContainer" to container,
        ),
    )

    private fun coloredTitle(color: Int) = SpannableString("Chats").apply {
        setSpan(ForegroundColorSpan(color), 0, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

    private fun titleColor(layout: CollapsingToolbarLayout): Int {
        val title = layout.title as Spanned
        return title.getSpans(0, title.length, ForegroundColorSpan::class.java).single().foregroundColor
    }

    private fun container(root: ViewGroup): CollapsingToolbarLayout {
        return root.getChildAt(0) as CollapsingToolbarLayout
    }

    private fun scrim(layout: CollapsingToolbarLayout) =
        rgb((layout.contentScrim as ColorDrawable).color)

    private fun rgb(color: Int) = color and 0xffffff
}

package com.natively.android

import android.view.ContextThemeWrapper
import android.view.View
import com.google.android.material.bottomnavigation.BottomNavigationView
import com.google.android.material.navigation.NavigationBarView
import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [28], manifest = Config.NONE)
class NativelyNavigationBarOptionsTest {
    private val context = ContextThemeWrapper(
        RuntimeEnvironment.getApplication(),
        com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar,
    )
    private val glyph = JSONArray()
        .put("[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]")
        .put(59530)
        .put(24.0)
        .toString()

    @Test fun nativeOptionsUpdateAndClearOnRetainedItems() {
        val widget = NativelyNavigationBar(context) {}
        val bar = widget.getChildAt(0) as BottomNavigationView
        val defaultVisibility = bar.labelVisibilityMode
        val defaultElevation = bar.elevation
        val defaultIndicator = bar.itemActiveIndicatorColor
        val defaultBackground = bar.backgroundTintList
        val declaration = NativelyNavigationBar.Configuration(
            0, true, false,
            listOf(
                NativelyNavigationBar.Destination("Home", glyph, true),
                NativelyNavigationBar.Destination("Other", glyph, true),
            ),
            labels = NavigationBarView.LABEL_VISIBILITY_UNLABELED,
            tooltips = listOf("", "Another destination"),
            appearance = NavigationBarAppearance(0xff123456.toInt(), 12.0, 0xff527abc.toInt()),
        )
        widget.configure(declaration)
        val home = bar.findViewById<View>(1)
        assertNotNull(home)
        assertEquals(NavigationBarView.LABEL_VISIBILITY_UNLABELED, bar.labelVisibilityMode)
        assertNull(home.tooltipText)
        assertEquals("Another destination", bar.findViewById<View>(2).tooltipText.toString())
        assertEquals(0xff123456.toInt(), bar.backgroundTintList?.defaultColor)
        assertEquals(0xff527abc.toInt(), bar.itemActiveIndicatorColor?.defaultColor)
        assertEquals(12 * bar.resources.displayMetrics.density, bar.elevation)

        widget.configure(declaration.copy(
            selected = 1,
            labels = null,
            tooltips = null,
            appearance = NavigationBarAppearance(),
        ))
        assertSame(home, bar.findViewById<View>(1))
        assertEquals(defaultVisibility, bar.labelVisibilityMode)
        assertEquals("Home", home.tooltipText.toString())
        assertEquals("Other", bar.findViewById<View>(2).tooltipText.toString())
        assertEquals(2, bar.selectedItemId)
        assertEquals(defaultElevation, bar.elevation)
        assertEquals(defaultIndicator, bar.itemActiveIndicatorColor)
        assertEquals(defaultBackground, bar.backgroundTintList)
    }

    @Test fun pairedReaderNegotiatesOptionsAndRejectsMalformedVariants() {
        val destinations = JSONArray()
            .put(JSONArray().put(10).put("Home").put(org.json.JSONObject.NULL).put(glyph))
            .put(JSONArray().put(20).put("Other").put(org.json.JSONObject.NULL).put(glyph))
        val legacy = "[0,$destinations]"
        assertTrue(NativelyTabShell.decode(context, legacy)!!.destinations.all { it.enabled })
        val updated = NativelyTabShell.decode(
            context,
            "[0,$destinations,{\"version\":1,\"enabled\":[false,true],\"tooltips\":[null,\"\"],\"labels\":\"alwaysShow\"}]",
        )!!
        assertFalse(updated.destinations[0].enabled)
        assertTrue(updated.destinations[1].enabled)
        assertEquals(listOf(null, ""), updated.tooltips)
        assertEquals(NavigationBarView.LABEL_VISIBILITY_LABELED, updated.labels)
        val styled = NativelyTabShell.decode(
            context,
            """[1,$destinations,{"version":2,"enabled":[false,true],"rtl":true,
                "androidAppearance":{"indicatorShape":"stadium","activeLabel":"medium"}}]""",
        )!!
        assertEquals(1, styled.selected)
        assertEquals(true, styled.rightToLeft)
        assertFalse(styled.destinations[0].enabled)
        assertEquals(emptyList<Float>(), styled.appearance.indicatorCorners)
        assertEquals(com.google.android.material.R.style.TextAppearance_Material3_LabelMedium,
            styled.appearance.activeLabel)

        for (encoded in listOf(
            """{"version":2,"labels":"alwaysHide"}""",
            """{"version":1,"enabled":[1,true]}""",
            """{"version":1,"tooltips":["only one"]}""",
            """{"version":1,"badges":[4,null]}""",
            """{"version":1,"labels":"automatic"}""",
            """{"version":1,"backgroundColor":4294967296}""",
            """{"version":1,"indicatorColor":"red"}""",
            """{"version":1,"elevation":-2}""",
            """{"version":1,"unknown":true}""",
            """{"version":1}""",
        )) {
            assertNull(encoded, NativelyTabShell.decode(context, "[0,$destinations,$encoded]"))
        }
    }

    @Test fun nativeBadgeTextAndRemovalKeepMenuIdentityAndSelection() {
        val intents = mutableListOf<Byte>()
        val widget = NativelyNavigationBar(context, intents::add)
        val declaration = NativelyNavigationBar.Configuration(
            0, true, false,
            listOf(
                NativelyNavigationBar.Destination("Home", glyph, true),
                NativelyNavigationBar.Destination("Other", glyph, true),
            ),
            badges = listOf("", null),
        )
        widget.configure(declaration)
        val bar = widget.getChildAt(0) as BottomNavigationView
        val item = bar.menu.findItem(1)
        val badge = bar.getBadge(1)!!
        assertNull(badge.text)
        for (value in listOf("4", "04")) {
            widget.configure(declaration.copy(badges = listOf(value, null)))
            assertSame(item, bar.menu.findItem(1))
            assertSame(badge, bar.getBadge(1))
            assertEquals(value, badge.text.toString())
            assertEquals(value, badge.contentDescription.toString())
            assertEquals(1, bar.selectedItemId)
        }
        widget.configure(declaration.copy(badges = null))
        assertSame(item, bar.menu.findItem(1))
        assertNull(bar.getBadge(1))
        assertEquals(1, bar.selectedItemId)
        assertTrue(intents.isEmpty())
    }

    @Test fun androidV2PartialColorsAndNativeGeometryRestoreInPlace() {
        val widget = NativelyNavigationBar(context) {}
        val bar = widget.getChildAt(0) as BottomNavigationView
        val items = JSONArray()
            .put(JSONArray().put("Home").put(org.json.JSONObject.NULL).put(glyph).put(true))
            .put(JSONArray().put("Other").put(org.json.JSONObject.NULL).put(glyph).put(true))
        val base = NativelyNavigationBar.decode(context, """[0,true,false,$items,{"version":1,"badges":["4",null]}]""")!!
        widget.configure(base)
        val item = bar.findViewById<View>(1)
        val badge = bar.getBadge(1)
        val icon = bar.itemIconSize
        val labels = bar.itemTextAppearanceActive to bar.horizontalItemTextAppearanceActive
        val tint = bar.itemIconTintList
        val ripple = bar.itemRippleColor
        val ambient = bar.outlineAmbientShadowColor
        val pressed = intArrayOf(android.R.attr.state_enabled, android.R.attr.state_pressed)
        val focused = intArrayOf(android.R.attr.state_enabled, android.R.attr.state_focused)
        val ordinary = intArrayOf(android.R.attr.state_enabled)
        val options = """{"version":2,"badges":["4",null],"androidAppearance":{
            "indicatorShape":[2,8,4,6],"iconSize":36,"activeLabel":"large","inactiveLabel":"small",
            "ripple":[null,null,null,null,4281348144,null,null,null],
            "iconTint":[null,4282401024,null],"shadowColor":4281348144}}"""
        val styled = NativelyNavigationBar.decode(context, "[0,true,false,$items,$options]")!!

        widget.configure(styled)
        assertSame(item, bar.findViewById<View>(1))
        assertSame(badge, bar.getBadge(1))
        assertEquals(1, bar.selectedItemId)
        assertEquals(36.0 * context.resources.displayMetrics.density, bar.itemIconSize.toDouble(), 0.5)
        assertEquals(com.google.android.material.R.style.TextAppearance_Material3_LabelLarge, bar.itemTextAppearanceActive)
        assertEquals(bar.itemTextAppearanceActive, bar.horizontalItemTextAppearanceActive)
        assertEquals(4281348144L.toInt(), bar.itemRippleColor!!.getColorForState(pressed, 0))
        assertEquals(ripple!!.getColorForState(focused, ripple.defaultColor),
            bar.itemRippleColor!!.getColorForState(focused, 0))
        assertEquals(tint!!.getColorForState(ordinary, tint.defaultColor),
            bar.itemIconTintList!!.getColorForState(ordinary, 0))
        assertEquals(4281348144L.toInt(), bar.outlineAmbientShadowColor)
        val bounds = android.graphics.RectF(0f, 0f, 90f, 40f)
        assertEquals(8 * context.resources.displayMetrics.density,
            bar.itemActiveIndicatorShapeAppearance!!.topRightCornerSize.getCornerSize(bounds))

        widget.configure(base)
        assertSame(item, bar.findViewById<View>(1))
        assertSame(badge, bar.getBadge(1))
        assertEquals(icon, bar.itemIconSize)
        assertEquals(labels, bar.itemTextAppearanceActive to bar.horizontalItemTextAppearanceActive)
        for (state in listOf(ordinary, ordinary + android.R.attr.state_checked, intArrayOf())) {
            assertEquals(tint.getColorForState(state, tint.defaultColor),
                bar.itemIconTintList!!.getColorForState(state, 0))
        }
        for (state in listOf(pressed, focused, ordinary, pressed + android.R.attr.state_selected)) {
            assertEquals(ripple.getColorForState(state, ripple.defaultColor),
                bar.itemRippleColor!!.getColorForState(state, 0))
        }
        assertEquals(ambient, bar.outlineAmbientShadowColor)
        assertEquals(1, bar.selectedItemId)

        for (body in listOf(
            """{}""", """{"iconSize":true}""", """{"iconSize":0.01}""",
            """{"indicatorShape":[2,2,2,-1]}""", """{"indicatorShape":null}""",
            """{"activeLabel":"bold"}""", """{"ripple":[null,null,null]}""",
            """{"labelTint":[null,null,null]}""", """{"shadowColor":4294967296}""",
        )) {
            assertNull(body, NativelyNavigationBar.decode(context,
                """[0,true,false,$items,{"version":2,"androidAppearance":$body}]"""))
        }
    }
}

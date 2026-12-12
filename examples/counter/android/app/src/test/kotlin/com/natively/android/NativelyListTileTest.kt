package com.natively.android

import android.app.Application
import android.graphics.Color
import android.graphics.RectF
import android.graphics.drawable.ColorDrawable
import android.view.View
import android.widget.ImageView
import android.widget.TextView
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import com.google.android.material.listitem.ListItemCardView
import com.google.android.material.listitem.ListItemLayout
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [27, 34])
class NativelyListTileTest {
    private val context = RuntimeEnvironment.getApplication()

    @Test
    fun projectedIconTintUpdatesBothRolesAndClearsOnTheSameNativeRow() {
        val icon = """[2,"[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]",59530,false]"""
        fun tinted(argb: String) = icon.dropLast(1) + ",$argb]"
        fun row(leading: String, trailing: String, label: String = "null") =
            """[1,1,1,"Member",null,null,null,$leading,$trailing,$label,false,true,false]"""

        for (invalid in listOf("null", "true", "-1", "1.25", "4294967296", "1,2")) {
            assertNull(invalid, NativelyListTile.Configuration.decode(context, row(tinted(invalid), icon)))
        }
        assertNull(NativelyListTile.Configuration.decode(context, row(icon, tinted("4279246896"), "\"Info\"")))
        val plain = requireNotNull(NativelyListTile.Configuration.decode(context, row(icon, icon)))
        val styled = requireNotNull(NativelyListTile.Configuration.decode(context,
            row(tinted("4279246896"), tinted("4294918211"))))
        val native = NativelyListTile.create(context)
        fun named(role: String): ImageView = native.findViewById(context.resources.getIdentifier(
            "natively_list_tile_$role", "id", context.packageName,
        ))
        val leading = named("leading")
        val trailing = named("decoration")
        val baselineLeading = leading.imageTintList
        val baselineTrailing = trailing.imageTintList
        val density = context.resources.displayMetrics.density
        native.configure(plain)
        val height = native.fit(400.0, -1.0, density)

        native.configure(styled)
        assertEquals(0xff102030.toInt(), leading.imageTintList?.defaultColor)
        assertEquals(0xffff4043.toInt(), trailing.imageTintList?.defaultColor)
        assertEquals(height, native.fit(400.0, -1.0, density), 0.01)
        native.refreshAppearance(NativelyListTile.create(context))
        assertEquals(0xff102030.toInt(), leading.imageTintList?.defaultColor)
        assertEquals(0xffff4043.toInt(), trailing.imageTintList?.defaultColor)

        native.configure(plain)
        assertSame(leading, named("leading"))
        assertSame(trailing, named("decoration"))
        for (state in listOf(intArrayOf(android.R.attr.state_enabled), intArrayOf(-android.R.attr.state_enabled))) {
            assertEquals(baselineLeading?.getColorForState(state, 0), leading.imageTintList?.getColorForState(state, 0))
            assertEquals(baselineTrailing?.getColorForState(state, 0), trailing.imageTintList?.getColorForState(state, 0))
        }
    }

    @Test
    fun styledRowUsesNativePaddingAndHeightFloorAndClearsOnTheSameCard() {
        val descriptor = """[4,1,0,"Member","Phone",null,null,null,null,null,true,true,false,[56,56],[[4279246896,20,700,false,null],null,7,90,false,false,null]]"""
        val parsed = requireNotNull(NativelyListTile.Configuration.decode(context, descriptor))
        for (invalid in listOf(
            descriptor.replace(",7,90", ",-7,90"),
            descriptor.replace(",700,", ",701,"),
            descriptor.replace(",false,false,null]]", ",true,false,null]]"),
        )) {
            assertNull(invalid, NativelyListTile.Configuration.decode(context, invalid))
        }
        val row = NativelyListTile.create(context)
        val card = row.card
        val id = context.resources.getIdentifier("natively_list_tile_title", "id", context.packageName)
        val title = row.findViewById<TextView>(id)
        val defaultColor = title.currentTextColor
        val defaultSize = title.textSize
        val defaultPadding = card.contentPaddingTop
        val density = context.resources.displayMetrics.density

        row.configure(parsed)
        assertEquals(0xff102030.toInt(), title.currentTextColor)
        assertEquals((7 * density).toInt(), card.contentPaddingTop)
        assertEquals(card.contentPaddingTop, card.contentPaddingBottom)
        assertTrue(row.fit(400.0, -1.0, density) >= 90.0)
        assertEquals(50.0, row.fit(400.0, 50.0, density), 0.01)

        row.configure(parsed.copy(style = null))
        assertSame(card, row.card)
        assertEquals(defaultColor, title.currentTextColor)
        assertEquals(defaultSize, title.textSize, 0.01f)
        assertEquals(defaultPadding, card.contentPaddingTop)
        assertTrue(row.fit(400.0, -1.0, density) < 90.0)
    }

    @Test
    fun ordinaryComposedLeadingUsesTheStandardCardAndFixedSlot() {
        val descriptor = """[3,1,0,"Member","Phone",null,null,null,null,null,false,true,false,60,60]"""
        val parsed = requireNotNull(NativelyListTile.Configuration.decode(context, descriptor))
        for (invalid in listOf(
            descriptor.replace(",60,60", ",60,true"),
            descriptor.replace(",60,60", ",-1,60"),
            descriptor.replace(",60,60", ",65536,60"),
            descriptor.replace("[3,1,0,", "[3,1,5,"),
        )) {
            assertNull(invalid, NativelyListTile.Configuration.decode(context, invalid))
        }

        val row = NativelyListTile.create(context)
        val expected = ListItemCardView(row.context).cardBackgroundColor
        row.configure(parsed)
        val density = context.resources.displayMetrics.density
        val height = row.fit(400.0, -1.0, density)
        assertTrue(height >= 60.0)
        assertTrue(row.hasLeadingSlot)
        assertEquals((60 * density).toInt(), row.leadingSlot.measuredWidth)
        assertEquals((60 * density).toInt(), row.leadingSlot.measuredHeight)
        assertEquals(expected, row.card.cardBackgroundColor)
        assertEquals("Member, Phone", row.card.contentDescription)

        row.configure(parsed.copy(leadingSize = null))
        assertFalse(row.hasLeadingSlot)
        assertEquals(View.GONE, row.leadingSlot.visibility)
    }

    @Test
    fun groupedLeadingUsesStockMaterialGroupShapesAndRetainsItsHost() {
        val cases = listOf(
            1 to ListItemLayout.POSITION_SINGLE,
            2 to ListItemLayout.POSITION_FIRST,
            3 to ListItemLayout.POSITION_MIDDLE,
            4 to ListItemLayout.POSITION_LAST,
        )
        val row = NativelyListTile.create(context)
        val slot = row.leadingSlot
        val content = View(row.context)
        slot.addView(content)
        val stockCard = ListItemCardView(row.context)
        val stockGroup = ListItemLayout(row.context).apply { addView(stockCard) }
        val density = row.resources.displayMetrics.density

        for ((position, stockPosition) in cases) {
            val record = """[3,1,$position,"Member","Phone",null,null,null,null,null,true,true,false,56,42]"""
            val parsed = requireNotNull(NativelyListTile.Configuration.decode(row.context, record))
            row.configure(parsed)
            row.fit(300.0, -1.0, density)
            stockGroup.updateAppearance(stockPosition)

            assertSame(slot, row.leadingSlot)
            assertSame(content, slot.getChildAt(0))
            assertEquals((56 * density).toInt(), slot.measuredWidth)
            assertEquals((42 * density).toInt(), slot.measuredHeight)
            val bounds = RectF(0f, 0f, 300f * density, 64f * density)
            val expected = stockCard.shapeAppearanceModel
            val actual = row.card.shapeAppearanceModel
            assertEquals(expected.topLeftCornerSize.getCornerSize(bounds), actual.topLeftCornerSize.getCornerSize(bounds), 0f)
            assertEquals(expected.topRightCornerSize.getCornerSize(bounds), actual.topRightCornerSize.getCornerSize(bounds), 0f)
            assertEquals(expected.bottomLeftCornerSize.getCornerSize(bounds), actual.bottomLeftCornerSize.getCornerSize(bounds), 0f)
            assertEquals(expected.bottomRightCornerSize.getCornerSize(bounds), actual.bottomRightCornerSize.getCornerSize(bounds), 0f)
            assertEquals("Member, Phone", row.card.contentDescription)
        }
    }

    @Test
    fun liveControlsFitAndKeepIndependentActivationOnTheDisabledGroupRow() {
        val raw = """[5,0,2,"Member","Phone",null,null,null,null,null,true,false,false,[48,42],[72,54],null]"""
        val parsed = requireNotNull(NativelyListTile.Configuration.decode(context, raw))
        for (invalid in listOf(
            raw.replace("[72,54]", "[true,54]"),
            raw.replace("[48,42],[72,54]", "null,null"),
            raw.replace("[5,0,2", "[5,0,5"),
        )) {
            assertNull(invalid, NativelyListTile.Configuration.decode(context, invalid))
        }
        val row = NativelyListTile.create(context)
        val toggle = android.widget.Switch(row.context)
        val button = android.widget.Button(row.context)
        var rowHits = 0
        var accessoryHits = 0
        row.onTap = { rowHits++ }
        button.setOnClickListener { accessoryHits++ }
        row.childContainer(0).addView(toggle)
        row.childContainer(1).addView(button)

        row.configure(parsed)
        val density = row.resources.displayMetrics.density
        assertTrue(row.fit(360.0, -1.0, density) >= 54.0)
        assertEquals((48 * density).toInt(), row.childContainer(0).measuredWidth)
        assertEquals((72 * density).toInt(), row.childContainer(1).measuredWidth)
        assertFalse(row.card.isClickable)
        assertTrue(toggle.isEnabled)
        assertTrue(button.isEnabled)
        toggle.performClick()
        button.performClick()
        row.card.performClick()
        assertTrue(toggle.isChecked)
        assertEquals(1, accessoryHits)
        assertEquals(0, rowHits)
    }

    @Test
    fun validatesDescriptorAndPreservesNativeActionsAcrossUpdates() {
        val descriptor = """[1,1,2,"Alerts","Delivery",null,null,null,null,null,true,true,false]"""
        val parsed = requireNotNull(NativelyListTile.Configuration.decode(context, descriptor))
        for (malformed in listOf(
            "$descriptor extra",
            descriptor.replace("true", "1"),
            descriptor.replaceFirst("[1", "[2"),
            """[2,1,5,"Heading",null,null,null,null,null,null,true,true,false]""",
        )) {
            assertNull(malformed, NativelyListTile.Configuration.decode(context, malformed))
        }

        val row = NativelyListTile.create(context)
        val card = row.card
        val button = row.accessory
        var bodyHits = 0
        var trailingHits = 0
        row.onTap = { bodyHits++ }
        row.onTrailingTap = { trailingHits++ }
        val accessory = parsed.copy(trailing = ColorDrawable(Color.BLACK),
            trailingLabel = "Details", trailingEnabled = true)
        row.configure(accessory)
        assertTrue(row.fit(300.0, -1.0, context.resources.displayMetrics.density) >= 48)
        card.performClick()
        button.performClick()
        assertEquals(1, bodyHits)
        assertEquals(1, trailingHits)
        assertEquals("Alerts, Delivery", card.contentDescription)
        assertEquals("Details", button.contentDescription)
        assertFalse(card.isChecked)

        for (input in listOf(accessory.copy(enabled = false), accessory.copy(hasAction = false))) {
            row.configure(input)
            assertSame(card, row.card)
            assertSame(button, row.accessory)
            assertFalse(card.isClickable)
            assertTrue(button.isEnabled)
            card.performClick()
            button.performClick()
        }
        assertEquals(1, bodyHits)
        assertEquals(3, trailingHits)
    }

    @Test
    fun projectedActionMountsOnDemandAndKeepsItsLatestNativeAppearance() {
        val raw = """[1,1,2,"Alerts","Delivery",null,null,null,null,null,true,true,false]"""
        val plain = requireNotNull(NativelyListTile.Configuration.decode(context, raw))
        val row = NativelyListTile.create(context)
        val buttonId = context.resources.getIdentifier("natively_list_tile_accessory", "id", context.packageName)
        val reference = NativelyListTile.create(context)
        val iconTint = android.content.res.ColorStateList.valueOf(Color.MAGENTA)
        val rippleColor = android.content.res.ColorStateList.valueOf(Color.CYAN)
        reference.accessory.iconTint = iconTint
        reference.accessory.rippleColor = rippleColor

        row.configure(plain)
        row.refreshAppearance(reference)
        assertNull(row.findViewById<View>(buttonId))

        var hits = 0
        row.onTrailingTap = { hits++ }
        val active = plain.copy(trailing = ColorDrawable(Color.BLACK), trailingLabel = "Details", trailingEnabled = true)
        row.configure(active)
        val button = row.accessory
        assertSame(button, row.findViewById<View>(buttonId))
        assertEquals("Details", button.contentDescription)
        assertEquals(iconTint, button.iconTint)
        assertEquals(rippleColor, button.rippleColor)
        button.performClick()
        assertEquals(1, hits)

        row.configure(plain)
        assertEquals(View.GONE, button.visibility)
        assertNull(button.contentDescription)
        row.configure(active.copy(trailingLabel = "More details"))
        assertSame(button, row.accessory)
        assertEquals("More details", button.contentDescription)
        button.performClick()
        assertEquals(2, hits)
    }

    @Test
    fun defaultCardColorsMatchStockSelectorsWhenSwitchingGrouping() {
        val raw = """[1,1,2,"Alerts","Delivery",null,null,null,null,null,true,true,false]"""
        for (night in intArrayOf(android.content.res.Configuration.UI_MODE_NIGHT_NO,
            android.content.res.Configuration.UI_MODE_NIGHT_YES)) {
            val configuration = android.content.res.Configuration(context.resources.configuration)
            configuration.uiMode = (configuration.uiMode and
                android.content.res.Configuration.UI_MODE_NIGHT_MASK.inv()) or night
            val row = NativelyListTile.create(context.createConfigurationContext(configuration))
            val grouped = requireNotNull(NativelyListTile.Configuration.decode(row.context, raw))
            val ordinary = grouped.copy(position = 0)
            val standardColor = ListItemCardView(row.context).cardBackgroundColor
            val groupedColor = row.card.cardBackgroundColor

            row.configure(ordinary)
            assertEquals(standardColor, row.card.cardBackgroundColor)
            row.configure(grouped)
            assertEquals(groupedColor, row.card.cardBackgroundColor)
            row.configure(ordinary)
            assertEquals(standardColor, row.card.cardBackgroundColor)
        }
    }

    @Test
    fun passiveLabelHasOneOwnerAndClearsHeadingOnReuse() {
        val group = requireNotNull(NativelyListTile.Configuration.decode(context,
            """[2,1,5,"Preferences",null,"Preference options",null,null,null,null,false,true,false]"""))
        val row = NativelyListTile.create(context)
        row.configure(group)
        val label = row.getChildAt(1)
        assertEquals("Preference options", label.contentDescription)
        assertFalse(label.isClickable)
        assertTrue(androidx.core.view.ViewCompat.isAccessibilityHeading(label))

        row.configure(group.copy(position = 7, title = "Footer", titleLabel = null))
        assertSame(label, row.getChildAt(1))
        assertFalse(AccessibilityNodeInfoCompat.wrap(label.createAccessibilityNodeInfo()).isHeading)
        assertFalse(androidx.core.view.ViewCompat.isAccessibilityHeading(label))
        assertNull(label.contentDescription)
    }
}

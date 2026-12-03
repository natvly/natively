package com.natively.android

import android.app.Application
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.view.View
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat
import com.google.android.material.listitem.ListItemCardView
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
    fun ordinaryComposedLeadingUsesTheStandardCardAndFixedSlot() {
        val descriptor = """[3,1,0,"Member","Phone",null,null,null,null,null,false,true,false,60,60]"""
        val parsed = requireNotNull(NativelyListTile.Configuration.decode(context, descriptor))
        for (invalid in listOf(
            descriptor.replace(",60,60", ",60,true"),
            descriptor.replace(",60,60", ",-1,60"),
            descriptor.replace(",60,60", ",65536,60"),
            descriptor.replace("[3,1,0,", "[3,1,1,"),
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

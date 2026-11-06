package com.natively.android

import android.view.View
import android.view.ViewGroup
import android.widget.Button
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarSubtreeTest {
    private val context get() = RuntimeEnvironment.getApplication()
    private fun atMost(value: Int) = View.MeasureSpec.makeMeasureSpec(value, View.MeasureSpec.AT_MOST)

    @Test fun emptyReservationGrowsWithoutChangingPreferredUnderCompression() {
        val slot = NativelySubtreeSlot(context)
        val root = View(context)
        slot.attach(root)
        slot.measure(atMost(200), atMost(64))
        assertEquals(0, slot.measuredWidth)
        slot.preferredWidth = 32
        slot.preferredHeight = 32
        slot.measure(atMost(20), atMost(24))
        slot.layout(0, 0, slot.measuredWidth, slot.measuredHeight)
        assertEquals(20, root.width)
        assertEquals(24, root.height)
        assertEquals(32, slot.preferredWidth)
        assertEquals(32, slot.preferredHeight)
        assertTrue(slot.clipChildren)
        assertSame(root, slot.root)
    }

    @Test fun nativeButtonInsetsAndControlAreRetained() {
        val button = Button(context).apply {
            minWidth = 0; minimumWidth = 0; minHeight = 0; minimumHeight = 0
            setPadding(7, 3, 11, 5)
        }
        val slot = NativelySubtreeSlot(context, button)
        val root = View(context)
        slot.attach(root)
        slot.preferredWidth = 32
        slot.preferredHeight = 32
        slot.measure(atMost(42), atMost(30))
        slot.layout(0, 0, slot.measuredWidth, slot.measuredHeight)
        assertEquals(24, root.width)
        assertEquals(22, root.height)
        assertEquals(42, button.width)
        assertEquals(30, button.height)
        assertSame(button, slot.button)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS, root.importantForAccessibility)
        assertFalse(root.isClickable)
        slot.constrain = { _, _ -> 60 to 50 }
        slot.measure(atMost(200), atMost(64))
        assertEquals(60, slot.measuredWidth)
        slot.constrain = { w, h -> w to h }
        slot.measure(atMost(200), atMost(64))
        assertEquals(50, slot.measuredWidth)
    }

    @Test fun recycledRootIsReattachedEvenWhenViewIdentityIsReused() {
        val slot = NativelySubtreeSlot(context)
        val content = View(context)
        slot.attach(content)
        slot.lastPayload = byteArrayOf(1)
        slot.removeView(content)
        slot.attach(content)
        assertNull(slot.lastPayload)
        assertSame(slot, content.parent)
        assertEquals(1, slot.childCount)
        slot.attach(content)
        assertEquals(1, slot.childCount)
    }

    @Test fun compactRowPublishesOfferWhenOuterBarDoesNotLayout() {
        val bar = NativelyAppBar.create(context)
        bar.configure(2, "People", View.LAYOUT_DIRECTION_LTR)
        val row = bar.toolbar.parent as ViewGroup
        var notifications = 0
        bar.onSlotLayout = { notifications++ }

        row.measure(View.MeasureSpec.makeMeasureSpec(200, View.MeasureSpec.EXACTLY), atMost(64))
        row.layout(0, 0, row.measuredWidth, row.measuredHeight)

        assertEquals(0, bar.width)
        assertEquals(200, bar.slotOfferWidth)
        assertTrue(notifications > 0)
    }

    @Test fun leadingCompositionRetainsTheReparentedNativeButton() {
        val bar = NativelyAppBar.create(context)
        val button = Button(context)
        button.layoutParams = ViewGroup.LayoutParams(48, 48)
        var activations = 0
        button.setOnClickListener { activations++ }
        bar.setLeadingControl(button)

        // Association first moves the existing button into its passive host.
        (button.parent as ViewGroup).removeView(button)
        val slot = NativelySubtreeSlot(context, button)
        slot.layoutParams = ViewGroup.LayoutParams(56, 56)
        slot.attach(View(context))
        bar.setLeadingControl(slot)

        assertSame(slot, button.parent)
        assertSame(button, slot.getChildAt(0))
        button.performClick()
        assertEquals(1, activations)
        bar.setLeadingControl(slot)
        assertSame(slot, button.parent)

        // Clearing the content association restores that same button directly.
        slot.removeView(button)
        bar.setLeadingControl(button)
        assertSame(bar.toolbar.parent, button.parent)
        assertNull(slot.parent)
        button.performClick()
        assertEquals(2, activations)
    }
}

package com.natively.android

import android.graphics.Color
import android.graphics.RectF
import android.os.Looper
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.fragment.app.FragmentActivity
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.shape.MaterialShapeDrawable
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import java.time.Duration

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class NativelySheetAppearanceTest {
    @Test fun lightSurfaceMatchesStockMaterial() = compareStock(false)

    @Test @Config(qualifiers = "night")
    fun darkSurfaceMatchesStockMaterial() = compareStock(true)

    @Test @Config(sdk = [24])
    fun legacyNavigationIconsKeepContrast() = compareStock(false)

    @Test fun explicitNativeOptionsApplyOnModernRuntime() = configuredOptions()

    @Test @Config(sdk = [24])
    fun explicitNativeOptionsApplyOnMinimumRuntime() = configuredOptions()

    private fun configuredOptions() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        controller.setup().visible()
        val payload = java.nio.ByteBuffer.allocate(128).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            .putShort(0).putShort(0x3fff).put(1).put(0)
        for (value in listOf(100.0, .6, 20.0, 300.0, 600.0)) payload.putDouble(value)
        payload.put(byteArrayOf(0, 0, 0, 0, 0, 1)).putShort(7).put("Options".toByteArray())
        val options = NativelySheetOptions.decode(payload.array().copyOf(payload.position()), 2)
        val fragment = NativelySheetFragment().apply { bind(NativelyRouteFragment(), options = options) }
        fragment.showNow(activity.supportFragmentManager, "options")
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
        val dialog = fragment.requireDialog() as BottomSheetDialog
        val behavior = dialog.behavior
        val density = activity.resources.displayMetrics.density
        assertFalse(fragment.isCancelable)
        assertFalse(behavior.isHideable)
        assertFalse(behavior.isDraggable)
        assertFalse(behavior.isDraggableOnNestedScroll)
        assertFalse(behavior.skipCollapsed)
        assertFalse(behavior.isFitToContents)
        assertEquals(.6f, behavior.halfExpandedRatio, .0001f)
        assertEquals(kotlin.math.round(100 * density).toInt(), behavior.peekHeight)
        assertEquals(kotlin.math.round(20 * density).toInt(), behavior.expandedOffset)
        assertEquals(kotlin.math.round(300 * density).toInt(), behavior.maxWidth)
        assertEquals(kotlin.math.round(600 * density).toInt(), behavior.maxHeight)
        assertEquals(BottomSheetBehavior.STATE_EXPANDED, behavior.state)
        val sheet = dialog.findViewById<android.view.View>(com.google.android.material.R.id.design_bottom_sheet)!!
        assertEquals("Options", androidx.core.view.ViewCompat.getAccessibilityPaneTitle(sheet).toString())
        assertTrue((fragment.requireView() as ViewGroup).getChildAt(0) is com.google.android.material.bottomsheet.BottomSheetDragHandleView)
        dialog.findViewById<android.view.View>(com.google.android.material.R.id.touch_outside)!!.performClick()
        assertTrue(dialog.isShowing)
        fragment.requestHidden()
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
        assertFalse(dialog.isShowing)
        fragment.closeSession()
        controller.pause().stop().destroy()
    }

    private fun compareStock(dark: Boolean) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        controller.setup().visible()

        val reference = BottomSheetDialog(activity)
        reference.setContentView(FrameLayout(reference.context))
        reference.show()
        val fragment = NativelySheetFragment().apply { bind(NativelyRouteFragment()) }
        fragment.showNow(activity.supportFragmentManager, "appearance")
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))

        val stock = reference.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
        val sheet = fragment.requireDialog().findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
        val expected = stock.background as MaterialShapeDrawable
        val actual = sheet.background as MaterialShapeDrawable
        val bounds = RectF(0f, 0f, 400f, 800f)
        assertEquals(expected.fillColor, actual.fillColor)
        assertEquals(expected.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds),
            actual.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds), 0f)
        assertEquals(expected.shapeAppearanceModel.bottomLeftCornerSize.getCornerSize(bounds),
            actual.shapeAppearanceModel.bottomLeftCornerSize.getCornerSize(bounds), 0f)
        assertEquals(reference.behavior.maxWidth, BottomSheetBehavior.from(sheet).maxWidth)
        assertEquals(expected.elevation, actual.elevation, 0f)
        assertEquals(stock.clipToOutline, sheet.clipToOutline)
        assertEquals(reference.behavior.skipCollapsed, BottomSheetBehavior.from(sheet).skipCollapsed)
        assertEquals(reference.window!!.attributes.windowAnimations, fragment.requireDialog().window!!.attributes.windowAnimations)
        assertEquals(reference.window!!.navigationBarColor, fragment.requireDialog().window!!.navigationBarColor)
        reference.dismiss()
        fragment.closeSession()
        controller.pause().stop().destroy()
    }
}

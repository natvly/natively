package com.natively.android

import android.graphics.RectF
import android.graphics.drawable.InsetDrawable
import android.os.Looper
import android.view.ViewGroup
import android.view.WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM
import android.widget.FrameLayout
import androidx.appcompat.app.AlertDialog
import androidx.fragment.app.FragmentActivity
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.google.android.material.shape.MaterialShapeDrawable
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [24, 34], manifest = Config.NONE)
class NativelyFloatingDialogTest {
    @Test fun lightWindowMatchesStockMaterial() = compareStock()

    @Test @Config(qualifiers = "night")
    fun darkWindowMatchesStockMaterial() = compareStock()

    @Test fun stoppedHostReattachesAndClosedSessionCannotDismissTheNextDialog() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(com.google.android.material.R.style.Theme_Material3_DayNight_NoActionBar)
        controller.setup().visible()

        var closedObservations = 0
        val first = show(activity).apply {
            interactionStarted = { closedObservations++ }
            terminalHidden = { closedObservations++ }
        }
        val retained = first.route.requireView()
        val window = first.requireDialog().window
        controller.pause().stop().restart().start().resume().visible()
        shadowOf(Looper.getMainLooper()).idle()

        assertSame(retained, first.route.requireView())
        assertSame(window, first.requireDialog().window)
        assertTrue(first.requireDialog().isShowing)

        first.closeSession()
        val next = show(activity)
        val observations = mutableListOf<String>()
        next.interactionStarted = { observations.add("started") }
        next.terminalHidden = { observations.add("hidden") }
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(0, closedObservations)
        assertTrue(next.requireDialog().isShowing)

        next.requestHidden()
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(listOf("started", "hidden"), observations)
        assertTrue(next.isTerminalHidden)
        controller.pause().stop().destroy()
    }

    private fun compareStock() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        controller.setup().visible()

        val reference = MaterialAlertDialogBuilder(activity).setView(FrameLayout(activity)).show()
        val fragment = show(activity, dismissible = false)
        val dialog = fragment.requireDialog() as AlertDialog
        val custom = dialog.findViewById<ViewGroup>(androidx.appcompat.R.id.customPanel)!!
        val routeView = fragment.route.requireView()
        val expected = shape(reference)
        val actual = shape(dialog)
        val bounds = RectF(0f, 0f, 400f, 800f)

        assertNull(fragment.view)
        assertTrue(custom.isShown)
        assertSame(custom, (routeView.parent as ViewGroup).parent.parent)
        assertFalse(fragment.isCancelable)
        assertEquals(0, dialog.window!!.attributes.flags and FLAG_ALT_FOCUSABLE_IM)
        assertEquals(expected.fillColor, actual.fillColor)
        assertEquals(expected.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds),
            actual.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds), 0f)
        assertEquals(reference.window!!.attributes.windowAnimations, dialog.window!!.attributes.windowAnimations)

        reference.dismiss()
        fragment.closeSession()
        controller.pause().stop().destroy()
    }

    private fun show(activity: FragmentActivity, dismissible: Boolean = true): NativelySheetFragment {
        val options = NativelySheetOptions.decode(byteArrayOf(0, 0, 0, 0xa0.toByte(), if (dismissible) 1 else 0), 2)
        return NativelySheetFragment().apply {
            bind(NativelyRouteFragment(), options = options)
            showNow(activity.supportFragmentManager, "floating")
        }
    }

    private fun shape(dialog: AlertDialog): MaterialShapeDrawable =
        (dialog.window!!.decorView.background as InsetDrawable).drawable as MaterialShapeDrawable
}

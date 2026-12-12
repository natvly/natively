package com.natively.android

import android.content.DialogInterface
import android.graphics.Color
import android.os.Looper
import android.view.View
import android.widget.TextView
import androidx.appcompat.app.AlertDialog
import androidx.core.graphics.ColorUtils
import androidx.fragment.app.FragmentActivity
import com.google.android.material.R
import com.google.android.material.button.MaterialButton
import com.google.android.material.dialog.MaterialAlertDialogBuilder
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
class NativelyActionlessAlertTest {
    @Test fun nativeCancellationHasNoAction() = checkAlert(dismissible = true)

    @Test fun lockedAlertAllowsExplicitCloseWithoutAnAction() = checkAlert(dismissible = false)

    @Test fun stockPaletteUpdatesExistingNativeControlsAndClearsToCurrentDefaults() {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        controller.setup().visible()
        val native = MaterialAlertDialogBuilder(activity)
            .setTitle("Draft").setMessage("Discard?").setPositiveButton("Confirm", null).show()
        val reference = MaterialAlertDialogBuilder(activity)
            .setTitle("Draft").setMessage("Discard?").setPositiveButton("Confirm", null).create()
        reference.create()
        val options = NativelyStockDialogOptions(
            "Draft", "Discard?", true,
            listOf(NativelyStockDialogOptions.Action("Confirm", true, 1)),
        )
        val confirm = native.getButton(AlertDialog.BUTTON_POSITIVE) as MaterialButton
        val referenceConfirm = reference.getButton(AlertDialog.BUTTON_POSITIVE) as MaterialButton
        val shape = requireNotNull(materialAlertSurface(native))
        val disabled = intArrayOf(-android.R.attr.state_enabled)
        val nativeDisabled = referenceConfirm.textColors.getColorForState(disabled, 0)
        val roles = mapOf(
            "surfaceContainerHigh" to 0xffffe0e8.toInt(),
            "onSurface" to 0xff401740.toInt(),
            "onSurfaceVariant" to 0xff553a66.toInt(),
            "primary" to 0xff6d234a.toInt(),
        )
        val scheme = NativelyThemePalette(1, null, roles)

        applyStockAlertColors(native, reference, options, scheme)
        assertSame(shape, materialAlertSurface(native))
        assertSame(confirm, native.getButton(AlertDialog.BUTTON_POSITIVE))
        assertEquals(roles.getValue("surfaceContainerHigh"), shape.fillColor?.defaultColor)
        assertEquals(roles.getValue("onSurface"),
            native.findViewById<TextView>(androidx.appcompat.R.id.alertTitle)?.currentTextColor)
        assertEquals(roles.getValue("onSurfaceVariant"),
            native.findViewById<TextView>(android.R.id.message)?.currentTextColor)
        assertEquals(roles.getValue("primary"), confirm.currentTextColor)
        assertEquals(
            ColorUtils.setAlphaComponent(roles.getValue("onSurface"), Color.alpha(nativeDisabled)),
            confirm.textColors.getColorForState(disabled, 0),
        )

        applyStockAlertColors(native, reference, options, scheme.copy(accent = Color.GREEN))
        assertEquals(Color.GREEN, confirm.currentTextColor)

        applyStockAlertColors(native, reference, options, null)
        assertEquals(materialAlertSurface(reference)?.fillColor?.defaultColor, shape.fillColor?.defaultColor)
        assertEquals(referenceConfirm.currentTextColor, confirm.currentTextColor)
        native.dismiss()
        controller.pause().stop().destroy()
    }

    private fun checkAlert(dismissible: Boolean) {
        val controller = Robolectric.buildActivity(FragmentActivity::class.java)
        val activity = controller.get()
        activity.setTheme(R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        controller.setup().visible()
        val manager = activity.supportFragmentManager

        val reference = MaterialAlertDialogBuilder(activity).setMessage("Live").show()
        assertNoVisibleButtons(reference)
        reference.dismiss()

        val flags = if (dismissible) 5 else 4
        val payload = byteArrayOf(0, 0, 0, 0x90.toByte(), flags.toByte(), 4, 0, 76, 105, 118, 101, 0, 0)
        val options = NativelySheetOptions.decode(payload, 2)
        val descriptor = requireNotNull(options.stockDialog)
        assertTrue(descriptor.actions.isEmpty())
        val presenter = NativelyNavigationPresentation(1, 1, 10, 0, 0)
        val route = NativelyNavigationPresentation(2, 2, 11, 1, 2, options)
        val transaction = NativelyNavigationTransaction(
            NativelyNavigationIdentity(1, 9, 3, 1),
            listOf(presenter),
            listOf(presenter, route),
        )
        var closes = 0
        var shown = 0
        val overlay = NativelyPickerDialog(
            NativelyAndroidHost({ activity }), manager, transaction, route,
            shown = { shown++ },
            terminal = { closed ->
                assertNull(closed.confirmedSelection)
                closes++
            },
        )
        overlay.show("actionless")
        assertTrue(transaction.requestBegin(transaction.identity))
        overlay.publish(transaction.identity)
        manager.executePendingTransactions()
        shadowOf(Looper.getMainLooper()).idle()

        val fragment = manager.findFragmentByTag("actionless") as NativelyStockAlertFragment
        val dialog = fragment.requireDialog() as AlertDialog
        val message = dialog.findViewById<TextView>(android.R.id.message)
        assertEquals("Live", message?.text.toString())
        assertEquals(dismissible, fragment.isCancelable)
        assertNoVisibleButtons(dialog)
        assertEquals(1, shown)
        assertSame(route, overlay.observedPresentation)

        if (dismissible) dialog.cancel() else overlay.requestHidden()
        shadowOf(Looper.getMainLooper()).idle()
        overlay.requestHidden()
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(1, closes)
        assertFalse(dialog.isShowing)
        assertNull(overlay.observedPresentation)
        overlay.closeSession()
        controller.pause().stop().destroy()
    }

    private fun assertNoVisibleButtons(dialog: AlertDialog) {
        for (which in listOf(DialogInterface.BUTTON_POSITIVE, DialogInterface.BUTTON_NEGATIVE,
            DialogInterface.BUTTON_NEUTRAL)) {
            assertFalse(dialog.getButton(which)?.visibility == View.VISIBLE)
        }
    }
}

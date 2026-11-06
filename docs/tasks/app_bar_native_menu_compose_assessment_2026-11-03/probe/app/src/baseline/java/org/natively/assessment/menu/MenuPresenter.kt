package org.natively.assessment.menu

import android.view.View
import android.widget.FrameLayout
import androidx.appcompat.widget.PopupMenu

class MenuPresenter(private val activity: ProbeActivity, private val root: FrameLayout) {
    private var menu: PopupMenu? = null
    private var disposed = false

    fun open(anchor: View) {
        if (disposed) return
        menu?.dismiss()
        menu = PopupMenu(root.context, anchor).apply {
            setForceShowIcon(true)
            menu.add(0, 1, 0, "Profile").setIcon(android.R.drawable.ic_menu_myplaces)
            if (!activity.removed) {
                menu.add(0, 2, 1, "Notifications").apply {
                    setIcon(android.R.drawable.ic_lock_silent_mode_off)
                    isCheckable = true
                    isChecked = activity.checked
                    isEnabled = !activity.disabled
                }
            }
            menu.add(0, 3, 2, "Unavailable").apply {
                setIcon(android.R.drawable.ic_menu_upload)
                isEnabled = false
            }
            if (activity.tint) {
                for (index in 0 until menu.size()) {
                    menu.getItem(index).icon = menu.getItem(index).icon?.mutate()?.apply {
                        setTint(android.graphics.Color.MAGENTA)
                    }
                }
            }
            setOnMenuItemClickListener {
                if (!disposed) activity.select(it.itemId, 1)
                true
            }
            show()
        }
    }

    fun dispose() {
        disposed = true
        menu?.dismiss()
        menu = null
    }
}

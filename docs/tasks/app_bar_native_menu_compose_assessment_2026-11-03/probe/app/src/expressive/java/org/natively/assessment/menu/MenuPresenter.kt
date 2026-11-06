package org.natively.assessment.menu

import android.view.View
import android.widget.FrameLayout
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen

class MenuPresenter(private val activity: ProbeActivity, private val root: FrameLayout) {
    private var expanded by mutableStateOf(false)
    private var bounds by mutableStateOf(IntRect.Zero)
    private var rows by mutableStateOf(emptyList<Int>())
    private var snapshotChecked = false
    private var snapshotDisabled = false
    private var snapshotTint = false
    private var disposed = false
    private var anchor: View? = null
    private val host = ComposeView(root.context)
    private val track = android.view.ViewTreeObserver.OnPreDrawListener {
        anchor?.takeIf { expanded && it.isAttachedToWindow }?.let {
            val position = IntArray(2)
            it.getLocationInWindow(position)
            bounds = IntRect(position[0], position[1], position[0] + it.width, position[1] + it.height)
        }
        true
    }

    init {
        host.isClickable = false
        host.isFocusable = false
        host.setViewCompositionStrategy(ViewCompositionStrategy.DisposeOnViewTreeLifecycleDestroyed)
        root.addView(host, FrameLayout.LayoutParams(1, 1))
        root.viewTreeObserver.addOnPreDrawListener(track)
        host.setContent {
            MaterialExpressiveTheme(colorScheme = if (activity.isDark) darkColorScheme() else expressiveLightColorScheme()) {
                val native = MenuDefaults.rememberDropdownMenuPopupPositionProvider(MenuAnchorPosition.Below)
                val adapter = remember(native) {
                    object : DropdownMenuPopupPositionProvider {
                        override val transformOrigin: TransformOrigin get() = native.transformOrigin

                        override fun calculatePosition(
                            anchorBounds: IntRect,
                            windowSize: IntSize,
                            layoutDirection: LayoutDirection,
                            popupContentSize: IntSize,
                        ): IntOffset = native.calculatePosition(bounds, windowSize, layoutDirection, popupContentSize)
                    }
                }
                Box {
                    DropdownMenuPopup(expanded, { expanded = false }, popupPositionProvider = adapter) {
                        DropdownMenuGroup(MenuDefaults.groupShape(0, 1), modifier = Modifier.verticalScroll(rememberScrollState())) {
                            rows.forEachIndexed { index, id ->
                                val label = when (id) { 1 -> "Profile"; 2 -> "Notifications"; else -> "Unavailable" }
                                val icon = when (id) {
                                    1 -> android.R.drawable.ic_menu_myplaces
                                    2 -> android.R.drawable.ic_lock_silent_mode_off
                                    else -> android.R.drawable.ic_menu_upload
                                }
                                val activate = {
                                    expanded = false
                                    if (!disposed) activity.select(id, 1)
                                }
                                if (id == 2) {
                                    CheckableDropdownMenuItem(
                                        modifier = Modifier.onGloballyPositioned { coordinates ->
                                            android.util.Log.i("MenuBounds", "$label:${coordinates.positionOnScreen()}:${coordinates.size}")
                                        },
                                        checked = snapshotChecked,
                                        onCheckedChange = { activate() },
                                        text = { Text(label) },
                                        shapes = MenuDefaults.itemShape(index, rows.size),
                                        leadingIcon = { Icon(painterResource(icon), null, Modifier.size(MenuDefaults.LeadingIconSize), tint = if (snapshotTint) androidx.compose.ui.graphics.Color.Magenta else LocalContentColor.current) },
                                        trailingContent = if (snapshotChecked) {
                                            { Icon(painterResource(R.drawable.ic_check), null, Modifier.size(MenuDefaults.TrailingIconSize)) }
                                        } else null,
                                        enabled = !snapshotDisabled,
                                    )
                                } else {
                                    DropdownMenuItem(
                                        modifier = Modifier.onGloballyPositioned { coordinates ->
                                            android.util.Log.i("MenuBounds", "$label:${coordinates.positionOnScreen()}:${coordinates.size}")
                                        },
                                        onClick = activate,
                                        text = { Text(label) },
                                        shape = MenuDefaults.itemShape(index, rows.size).shape,
                                        leadingIcon = { Icon(painterResource(icon), null, Modifier.size(MenuDefaults.LeadingIconSize), tint = if (snapshotTint) androidx.compose.ui.graphics.Color.Magenta else LocalContentColor.current) },
                                        enabled = id != 3,
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    fun open(view: View) {
        if (disposed) return
        anchor = view
        val position = IntArray(2)
        view.getLocationInWindow(position)
        bounds = IntRect(position[0], position[1], position[0] + view.width, position[1] + view.height)
        snapshotChecked = activity.checked
        snapshotDisabled = activity.disabled
        snapshotTint = activity.tint
        rows = if (activity.removed) listOf(1, 3) else listOf(1, 2, 3)
        expanded = true
    }

    fun dispose() {
        if (disposed) return
        disposed = true
        expanded = false
        root.viewTreeObserver.removeOnPreDrawListener(track)
        host.disposeComposition()
        root.removeView(host)
        anchor = null
    }
}

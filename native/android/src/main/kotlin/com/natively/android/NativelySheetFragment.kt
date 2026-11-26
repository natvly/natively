package com.natively.android

import android.app.Dialog
import android.content.DialogInterface
import android.content.res.Configuration
import android.os.Bundle
import android.view.ContextThemeWrapper
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.LinearLayout
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDragHandleView
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.fragment.app.DialogFragment
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.shape.MaterialShapeDrawable

/** Stock Material owns modal interaction; the child route owns its measured viewport. */
internal class NativelySheetFragment : DialogFragment() {
    lateinit var route: NativelyRouteFragment
        private set

    var interactionStarted: (() -> Unit)? = null
    var terminalHidden: (() -> Unit)? = null

    private var options: NativelySheetOptions? = null
    private var contentId = 0
    private var initialOptionsApplied = false

    private var sessionClosed = false
    private var dismissalObserved = false
    private var dismissalRequested = false
    private var stagedForReconciliation = false

    // Kept as the existing navigation seam; terminal means actual dialog dismissal,
    // which stock Material does not require to pass through STATE_HIDDEN.
    val isTerminalHidden: Boolean get() = dismissalObserved

    fun bind(route: NativelyRouteFragment, stagedForReconciliation: Boolean = false, options: NativelySheetOptions? = null) {
        check(!isAdded && !this::route.isInitialized)
        this.route = route
        this.options = options
        this.stagedForReconciliation = stagedForReconciliation
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        if (!this::route.isInitialized) sessionClosed = true
    }

    override fun onCreateDialog(state: Bundle?): Dialog {
        options?.bool(10)?.let { isCancelable = it }
        return BottomSheetDialog(requireContext(), theme).apply {
            options?.bool(11)?.let { setCanceledOnTouchOutside(it) }
        }
    }

    override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View {
        val content = NativelyViewGroup(inflater.context).apply {
            id = View.generateViewId()
            measuresSheetContent = true
        }
        contentId = content.id
        if (options?.bool(12) != true) return content
        // This layout contains native sheet chrome and the existing route host;
        // Dart still exclusively measures and positions the route's widget tree.
        return LinearLayout(inflater.context).apply {
            orientation = LinearLayout.VERTICAL
            addView(BottomSheetDragHandleView(inflater.context),
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            addView(content,
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        }
    }

    override fun onViewCreated(view: View, state: Bundle?) {
        if (sessionClosed) return
        childFragmentManager.beginTransaction().setReorderingAllowed(true)
            .add(contentId, route).commitNow()
    }

    override fun onStart() {
        super.onStart()
        applyInitialOptions()
        if (stagedForReconciliation) {
            val window = requireDialog().window ?: error("Sheet requires a dialog window")
            window.setDimAmount(0f)
            window.addFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
            window.addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
            window.attributes = window.attributes.apply { alpha = 0f }
        }
    }

    private fun applyInitialOptions() {
        if (initialOptionsApplied) return
        initialOptionsApplied = true
        val options = options ?: return
        val native = requireDialog() as BottomSheetDialog
        val behavior = native.behavior
        val density = resources.displayMetrics.density
        fun pixels(value: Double): Int {
            val scaled = value * density
            require(scaled <= Int.MAX_VALUE) { "Sheet dimension exceeds native pixel range" }
            return kotlin.math.round(scaled).toInt()
        }
        options.bool(1)?.let { behavior.isFitToContents = it }
        options.number(2)?.let { behavior.peekHeight = if (it == -1.0) BottomSheetBehavior.PEEK_HEIGHT_AUTO else pixels(it) }
        options.number(3)?.let { behavior.halfExpandedRatio = it.toFloat() }
        options.number(4)?.let { behavior.expandedOffset = pixels(it) }
        options.number(5)?.let { behavior.maxWidth = pixels(it) }
        options.number(6)?.let { behavior.maxHeight = pixels(it) }
        options.bool(7)?.let { behavior.isDraggable = it }
        options.bool(8)?.let { behavior.isDraggableOnNestedScroll = it }
        options.bool(9)?.let { behavior.skipCollapsed = it }
        options.bool(10)?.let { behavior.isHideable = it }
        options.paneTitle?.let { title ->
            native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)?.let {
                ViewCompat.setAccessibilityPaneTitle(it, title)
            }
        }
        options.initialState?.let {
            behavior.state = when (it) {
                0 -> BottomSheetBehavior.STATE_COLLAPSED
                1 -> BottomSheetBehavior.STATE_EXPANDED
                else -> BottomSheetBehavior.STATE_HALF_EXPANDED
            }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        refreshAppearance(newConfig)
    }

    private fun refreshAppearance(configuration: Configuration) {
        val activity = activity ?: return
        val native = dialog as? BottomSheetDialog ?: return
        val sheet = native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet) ?: return
        // The Activity handles uiMode without recreation. Resolve the same native
        // theme anew, retaining the dialog, behavior, route and editing objects.
        val activityTheme = activity.packageManager.getActivityInfo(activity.componentName, 0).themeResource
            .takeIf { it != 0 } ?: activity.applicationInfo.theme.takeIf { it != 0 }
            ?: com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
        val themed = ContextThemeWrapper(activity, activityTheme).apply { applyOverrideConfiguration(configuration) }
        val dialogAttributes = themed.obtainStyledAttributes(intArrayOf(com.google.android.material.R.attr.bottomSheetDialogTheme))
        val overlay = try { dialogAttributes.getResourceId(0, 0) } finally { dialogAttributes.recycle() }
        if (overlay != 0) themed.theme.applyStyle(overlay, true)
        val attributes = themed.obtainStyledAttributes(null,
            intArrayOf(com.google.android.material.R.attr.backgroundTint),
            com.google.android.material.R.attr.bottomSheetStyle,
            com.google.android.material.R.style.Widget_Material3_BottomSheet_Modal)
        try { (sheet.background as? MaterialShapeDrawable)?.fillColor = attributes.getColorStateList(0) }
        finally { attributes.recycle() }
        val window = native.window ?: return
        val appearance = themed.obtainStyledAttributes(intArrayOf(android.R.attr.backgroundDimAmount,
            android.R.attr.windowLightStatusBar, android.R.attr.windowLightNavigationBar))
        try {
            if (!stagedForReconciliation) window.setDimAmount(appearance.getFloat(0, 0f))
            WindowCompat.getInsetsController(window, window.decorView).apply {
                isAppearanceLightStatusBars = appearance.getBoolean(1, false)
                isAppearanceLightNavigationBars = appearance.getBoolean(2, false)
            }
        } finally { appearance.recycle() }
        ViewCompat.requestApplyInsets(sheet.rootView)
    }

    fun requestHidden() {
        check(!sessionClosed && !dismissalObserved)
        if (dismissalRequested) return
        dismissalRequested = true
        (requireDialog() as BottomSheetDialog).cancel()
    }

    fun publishReconciliation() {
        check(stagedForReconciliation && !sessionClosed && isAdded)
        stagedForReconciliation = false
        val window = requireDialog().window ?: error("Sheet requires a dialog window")
        window.attributes = window.attributes.apply { alpha = 1f }
        window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
        window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
        refreshAppearance(resources.configuration)
    }

    override fun onDismiss(dialog: DialogInterface) {
        val acknowledge = !sessionClosed && !dismissalObserved
        if (acknowledge) {
            dismissalObserved = true
            interactionStarted?.invoke()
        }
        super.onDismiss(dialog)
        if (acknowledge) terminalHidden?.invoke()
    }

    fun closeSession(dismissNative: Boolean = true) {
        sessionClosed = true
        interactionStarted = null
        terminalHidden = null
        if (this::route.isInitialized) route.closeSession()
        if (dismissNative && isAdded) dismissNow()
    }
}

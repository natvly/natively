package com.natively.android

import android.app.Dialog
import android.app.Activity
import android.content.DialogInterface
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Matrix
import android.graphics.Path
import android.graphics.drawable.InsetDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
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
import androidx.core.view.WindowInsetsCompat
import androidx.fragment.app.DialogFragment
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.color.MaterialColors
import com.google.android.material.dialog.MaterialAlertDialogBuilder
import com.google.android.material.shape.MaterialShapeDrawable
import com.google.android.material.shape.ShapeAppearanceModel
import kotlin.math.roundToInt

/** Stock Material owns modal interaction; the child route owns its measured viewport. */
internal class NativelySheetFragment : DialogFragment() {
    lateinit var route: NativelyRouteFragment
        private set

    var interactionStarted: (() -> Unit)? = null
    var terminalHidden: (() -> Unit)? = null

    private var options: NativelySheetOptions? = null
    private var binding: NativelyDialogBinding? = null
    private var bindingShown = false

    private val isFloatingDialog: Boolean get() = options?.floatingDialogDismissible != null
    private var contentId = 0
    private var initialOptionsApplied = false
    private var openingStopApplied = false
    private var stopExpandedOffset: Int? = null
    private var stockAppearance: SheetAppearance? = null
    private var ownsNavigationBarContrast = false
    private val contentClip = SheetContentClip()

    private var sessionClosed = false
    private var dismissalObserved = false
    private var dismissalRequested = false
    private var stagedForReconciliation = false

    private data class SheetAppearance(
        val fill: ColorStateList?,
        val lightStatusBars: Boolean,
        val lightNavigationBars: Boolean,
        val capturedFill: Boolean = true,
    )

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
        options?.floatingDialogDismissible?.let { dismissible ->
            isCancelable = dismissible
            val builder = MaterialAlertDialogBuilder(requireContext())
            if (contentId == 0) contentId = View.generateViewId()
            val content = NativelyViewGroup(builder.context).apply {
                id = contentId
                measuresSheetContent = true
            }
            val owner = options?.dialogBinding?.let { requireContext().dialogBinding(it) }
            try {
                owner?.configure(builder, null)
                return builder.setView(content).create().apply {
                    setCanceledOnTouchOutside(dismissible)
                    binding = owner
                    bindingShown = false
                }
            } catch (failure: Throwable) {
                owner?.close()
                throw failure
            }
        }
        options?.bool(10)?.let { isCancelable = it }
        return BottomSheetDialog(requireContext(), theme).apply {
            options?.bool(11)?.let { setCanceledOnTouchOutside(it) }
        }
    }

    override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View? {
        // A fragment view would make DialogFragment replace the existing alert hierarchy.
        if (isFloatingDialog) return null

        val stops = options?.stops?.takeIf { it.isNotEmpty() }
        val content = NativelyViewGroup(inflater.context).apply {
            id = View.generateViewId()
            measuresSheetContent = stops == null || stops.size == 1 && stops.first().kind == 0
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
        if (options?.stops?.isNotEmpty() == true) route.prepareSheetGeometry = ::applyStopGeometry
        route.synchronizeSheetSurface = ::synchronizeSheetSurface
        attachRoute()
    }

    private fun attachRoute() {
        childFragmentManager.beginTransaction().setReorderingAllowed(true)
            .add(contentId, route).commitNow()
    }

    override fun onStart() {
        super.onStart()
        if (isFloatingDialog) {
            if (sessionClosed) return
            if (!bindingShown) {
                bindingShown = true
                binding?.onShown(requireDialog() as androidx.appcompat.app.AlertDialog)
            }
            requireDialog().window?.apply {
                setGravity(android.view.Gravity.CENTER)
                setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
                // AppCompat inspects the empty slot before the retained editor is attached.
                clearFlags(WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM)
            }
            if (!route.isAdded) attachRoute()
            return
        }
        applyInitialOptions()
        val native = dialog as? BottomSheetDialog
        val window = native?.window
        if (stockAppearance == null && window != null) {
            val controller = WindowCompat.getInsetsController(window, window.decorView)
            stockAppearance = SheetAppearance(
                null,
                controller.isAppearanceLightStatusBars,
                controller.isAppearanceLightNavigationBars,
                capturedFill = false,
            )
        }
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
        if (options.stops.isNotEmpty()) {
            behavior.isFitToContents = options.stops.size < 3
            behavior.skipCollapsed = false
            val panel = native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet)
            if (panel != null && !(options.stops.size == 1 && options.stops.first().kind == 0)) {
                panel.layoutParams = panel.layoutParams.apply { height = ViewGroup.LayoutParams.MATCH_PARENT }
            }
        }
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

    private fun applyStopGeometry(): Boolean {
        val configuration = options ?: return true
        val native = dialog as? BottomSheetDialog ?: return false
        val behavior = native.behavior
        if (behavior.state == BottomSheetBehavior.STATE_DRAGGING ||
            behavior.state == BottomSheetBehavior.STATE_SETTLING) return true

        val panel = native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet) ?: return false
        if (!initialOptionsApplied || panel.rootWindowInsets == null) return false
        val parentHeight = (panel.parent as View).height
        val bottom = panel.paddingBottom
        val nativeMaximum = behavior.maxHeight.takeIf { it > 0 }?.coerceAtMost(parentHeight) ?: parentHeight
        val maximum = nativeMaximum - bottom
        if (maximum <= 0) return false

        val stops = configuration.stops
        val fitsContent = stops.first().kind == 0
        val contentOnly = fitsContent && stops.size == 1
        val handleHeight = if (configuration.bool(12) == true) {
            ((view as? LinearLayout)?.getChildAt(0)?.height ?: 0)
        } else 0
        val rootInsets = ViewCompat.getRootWindowInsets(panel)
        val gestureBottom = rootInsets?.getInsets(WindowInsetsCompat.Type.mandatorySystemGestures())
            ?.bottom ?: 0
        val minimum = if (bottom == 0 && gestureBottom > 0) {
            (gestureBottom + resources.getDimensionPixelSize(com.google.android.material.R.dimen.mtrl_min_touch_target_size))
                .coerceAtMost(maximum)
        } else 1
        val density = resources.displayMetrics.density.toDouble()
        val requested = stops.map { stop ->
            val height = when (stop.kind) {
                // An expanding child joins full even when Material inserts top
                // status-bar padding at full. Compare with the offer that
                // produced its frame, rather than the next native measure.
                0 -> if (route.reportedExtentFillsOffer) maximum.toDouble()
                    else ((route.reportedSheetExtent ?: maximum) + handleHeight).toDouble()
                1 -> maximum.toDouble()
                2 -> stop.value!!.coerceAtMost(maximum / density) * density
                else -> stop.value!! * maximum
            }
            height.roundToInt().coerceIn(minimum, maximum)
        }
        val positions = requested.sorted()
        val upper = positions.last()
        val lower = if (contentOnly) maximum else positions.first()
        val panelHeight = if (upper + bottom == parentHeight) ViewGroup.LayoutParams.MATCH_PARENT else upper + bottom
        var changed = false
        if (!contentOnly && panel.layoutParams.height != panelHeight) {
            panel.layoutParams = panel.layoutParams.apply { height = panelHeight }
            changed = true
        }
        if (behavior.peekHeight != lower) {
            behavior.peekHeight = lower
            changed = true
        }
        if (positions.size == 3) {
            val expandedOffset = parentHeight - upper - bottom
            val halfOffset = (parentHeight - positions[1] - bottom).coerceAtMost(parentHeight - 1)
            val halfRatio = halfRatio(parentHeight, halfOffset)
            if (stopExpandedOffset != expandedOffset) {
                behavior.expandedOffset = expandedOffset
                stopExpandedOffset = expandedOffset
                changed = true
            }
            if (behavior.halfExpandedRatio != halfRatio) {
                behavior.halfExpandedRatio = halfRatio
                changed = true
            }
        }
        if (!openingStopApplied) {
            openingStopApplied = true
            val initial = configuration.initialStopIndex ?: 0
            val state = when {
                positions.size == 1 || stops[initial].kind == 1 -> BottomSheetBehavior.STATE_EXPANDED
                fitsContent || requested[initial] == positions.first() -> BottomSheetBehavior.STATE_COLLAPSED
                positions.size == 3 && requested[initial] == positions[1] -> BottomSheetBehavior.STATE_HALF_EXPANDED
                else -> BottomSheetBehavior.STATE_EXPANDED
            }
            if (behavior.state != state) behavior.state = state
        }
        if (changed) panel.requestLayout()
        return !changed
    }

    private fun halfRatio(parentHeight: Int, offset: Int): Float {
        // Material truncates the floating-point top coordinate to device pixels.
        var ratio = ((parentHeight - offset - 0.5) / parentHeight).toFloat()
        if ((parentHeight * (1f - ratio)).toInt() < offset) ratio = Math.nextDown(ratio)
        if ((parentHeight * (1f - ratio)).toInt() > offset) ratio = Math.nextUp(ratio)
        return ratio
    }

    private fun synchronizeSheetSurface() = synchronizeSheetSurface(refreshInsets = false)

    private fun synchronizeSheetSurface(refreshInsets: Boolean) {
        if (!this::route.isInitialized) return
        val native = dialog as? BottomSheetDialog ?: return
        val window = native.window ?: return
        val sheet = native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet) ?: return
        val shape = sheet.background as? MaterialShapeDrawable
        contentClip.update(route.view as? NativelyViewGroup, sheet, shape)
        val stock = stockAppearance ?: return
        if (shape == null) {
            if (refreshInsets) ViewCompat.requestApplyInsets(sheet.rootView)
            return
        }
        // Material installs its shape during the first layout. Preserve the
        // installed fill before applying any surface from the route.
        val appearance = if (stock.capturedFill) stock else {
            stock.copy(fill = shape.fillColor, capturedFill = true).also { stockAppearance = it }
        }
        val surface = route.solidSheetSurface
        val fill = surface?.let(ColorStateList::valueOf) ?: appearance.fill
        val controller = WindowCompat.getInsetsController(window, window.decorView)
        val fillChanged = shape.fillColor !== fill
        if (fillChanged) shape.fillColor = fill
        if (fillChanged || refreshInsets) {
            // Material snapshots both its fill and the presenter's status icon
            // appearance in its insets listener. Reseed the latter before
            // redelivery so a later drag out of the status bar restores it.
            controller.isAppearanceLightStatusBars = appearance.lightStatusBars
            ViewCompat.requestApplyInsets(sheet.rootView)
        }

        val coversNavigationBar = surface != null && Build.VERSION.SDK_INT >= 26 &&
            coversBottomNavigationBar(sheet)
        if (coversNavigationBar || ownsNavigationBarContrast) {
            val light = if (coversNavigationBar) MaterialColors.isColorLight(surface!!)
                else appearance.lightNavigationBars
            if (controller.isAppearanceLightNavigationBars != light) {
                controller.isAppearanceLightNavigationBars = light
            }
            ownsNavigationBarContrast = coversNavigationBar
        }
    }

    private fun coversBottomNavigationBar(sheet: View): Boolean {
        val insets = ViewCompat.getRootWindowInsets(sheet) ?: return false
        val bar = insets.getInsets(WindowInsetsCompat.Type.navigationBars())
        val decor = sheet.rootView
        if (bar.bottom <= 0 || sheet.width != decor.width) return false
        val origin = IntArray(2)
        val windowOrigin = IntArray(2)
        sheet.getLocationInWindow(origin)
        decor.getLocationInWindow(windowOrigin)
        return origin[0] == windowOrigin[0] && origin[1] + sheet.height >= windowOrigin[1] + decor.height
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (isFloatingDialog) {
            refreshFloatingDialogSurface(newConfig)
            return
        }
        refreshAppearance(newConfig)
    }

    private fun refreshFloatingDialogSurface(configuration: Configuration) {
        val native = dialog ?: return
        val builder = configuredMaterialAlertBuilder(activity, configuration) ?: return
        refreshMaterialAlertSurface(native, builder.background)
    }

    private fun refreshAppearance(configuration: Configuration) {
        val native = dialog as? BottomSheetDialog ?: return
        val sheet = native.findViewById<View>(com.google.android.material.R.id.design_bottom_sheet) ?: return
        // The Activity handles uiMode without recreation. Resolve the same native
        // theme anew, retaining the dialog, behavior, route and editing objects.
        val themed = configuredMaterialAppearanceContext(activity, configuration) ?: return
        val dialogAttributes = themed.obtainStyledAttributes(intArrayOf(com.google.android.material.R.attr.bottomSheetDialogTheme))
        val overlay = try { dialogAttributes.getResourceId(0, 0) } finally { dialogAttributes.recycle() }
        if (overlay != 0) themed.theme.applyStyle(overlay, true)
        val attributes = themed.obtainStyledAttributes(null,
            intArrayOf(com.google.android.material.R.attr.backgroundTint),
            com.google.android.material.R.attr.bottomSheetStyle,
            com.google.android.material.R.style.Widget_Material3_BottomSheet_Modal)
        val fill = try { attributes.getColorStateList(0) } finally { attributes.recycle() }
        val window = native.window ?: return
        val appearance = themed.obtainStyledAttributes(intArrayOf(android.R.attr.backgroundDimAmount,
            android.R.attr.windowLightStatusBar, android.R.attr.windowLightNavigationBar))
        try {
            if (!stagedForReconciliation) window.setDimAmount(appearance.getFloat(0, 0f))
            val themedAppearance = SheetAppearance(fill, appearance.getBoolean(1, false), appearance.getBoolean(2, false))
            stockAppearance = themedAppearance
            WindowCompat.getInsetsController(window, window.decorView).apply {
                isAppearanceLightStatusBars = themedAppearance.lightStatusBars
                isAppearanceLightNavigationBars = themedAppearance.lightNavigationBars
            }
        } finally { appearance.recycle() }
        synchronizeSheetSurface(refreshInsets = true)
    }

    fun requestHidden() {
        check(!sessionClosed && !dismissalObserved)
        if (dismissalRequested) return
        dismissalRequested = true
        if (isFloatingDialog) requireDialog().dismiss() else (requireDialog() as BottomSheetDialog).cancel()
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

    override fun onDestroyView() {
        contentClip.clear()
        super.onDestroyView()
        val owner = binding
        binding = null
        owner?.close()
    }

    fun closeSession(dismissNative: Boolean = true) {
        sessionClosed = true
        interactionStarted = null
        terminalHidden = null
        if (this::route.isInitialized) {
            route.prepareSheetGeometry = null
            route.synchronizeSheetSurface = null
            route.closeSession()
        }
        if (dismissNative && isAdded) dismissNow()
    }
}

/** Maps the native panel's current shape into the existing Dart content viewport. */
private class SheetContentClip {
    private val path = Path()
    private val contentToPanel = Matrix()
    private val panelToContent = Matrix()
    private val appliedTransform = Matrix()

    private var viewport: NativelyViewGroup? = null
    private var geometry: ShapeGeometry? = null

    private data class ShapeGeometry(
        val drawable: MaterialShapeDrawable,
        val model: ShapeAppearanceModel,
        val width: Int,
        val height: Int,
        val interpolation: Float,
        val scale: Float,
    )

    fun update(content: NativelyViewGroup?, panel: View, shape: MaterialShapeDrawable?) {
        if (content == null || shape == null || panel.width == 0 || panel.height == 0 ||
            !mapPanelToContent(content, panel)) {
            clear()
            return
        }
        if (viewport !== content) clear()
        val next = ShapeGeometry(shape, shape.shapeAppearanceModel, panel.width, panel.height,
            shape.interpolation, shape.scale)
        if (next == geometry && appliedTransform == panelToContent) return

        // This public Material method uses the drawable's current corner
        // interpolation. An independently built model would miss that motion.
        @Suppress("DEPRECATION")
        shape.getPathForSize(next.width, next.height, path)
        if (next.scale != 1f) {
            contentToPanel.setScale(next.scale, next.scale, next.width / 2f, next.height / 2f)
            path.transform(contentToPanel)
        }
        path.transform(panelToContent)

        content.customClipPath = path
        if (viewport == null) content.clipBehavior = 1
        viewport = content
        geometry = next
        appliedTransform.set(panelToContent)
    }

    private fun mapPanelToContent(content: View, panel: View): Boolean {
        contentToPanel.reset()
        var child = content
        while (child !== panel) {
            val parent = child.parent as? View ?: return false
            // Material can transform its direct child during predictive Back.
            contentToPanel.postConcat(child.matrix)
            contentToPanel.postTranslate((child.left - parent.scrollX).toFloat(),
                (child.top - parent.scrollY).toFloat())
            child = parent
        }
        return contentToPanel.invert(panelToContent)
    }

    fun clear() {
        viewport?.let {
            it.customClipPath = null
            it.clipBehavior = 0
        }
        viewport = null
        geometry = null
    }
}

internal fun configuredMaterialAppearanceContext(
    activity: Activity?,
    configuration: Configuration,
): ContextThemeWrapper? {
    activity ?: return null
    val activityTheme = activity.packageManager.getActivityInfo(activity.componentName, 0).themeResource
        .takeIf { it != 0 } ?: activity.applicationInfo.theme.takeIf { it != 0 }
        ?: com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar
    return ContextThemeWrapper(activity, activityTheme).apply { applyOverrideConfiguration(configuration) }
}

internal fun configuredMaterialAlertBuilder(
    activity: Activity?,
    configuration: Configuration,
): MaterialAlertDialogBuilder? {
    val themed = configuredMaterialAppearanceContext(activity, configuration) ?: return null
    val alertTheme = TypedValue()
    // Preserve a dialog overlay set by the app in addition to its base theme.
    activity?.theme?.resolveAttribute(
        com.google.android.material.R.attr.materialAlertDialogTheme, alertTheme, true,
    )
    return MaterialAlertDialogBuilder(themed, alertTheme.resourceId)
}

internal fun materialAlertSurface(dialog: Dialog): MaterialShapeDrawable? {
    val background = dialog.window?.decorView?.background as? InsetDrawable ?: return null
    return background.drawable as? MaterialShapeDrawable
}

internal fun refreshMaterialAlertSurface(dialog: Dialog, reference: Drawable?) {
    val surface = materialAlertSurface(dialog) ?: return
    val configured = reference as? MaterialShapeDrawable ?: return
    surface.fillColor = configured.fillColor
}

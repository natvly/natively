package com.natively.android

import android.app.Dialog
import android.content.DialogInterface
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.window.BackEvent
import android.window.OnBackAnimationCallback
import android.window.OnBackInvokedDispatcher
import androidx.activity.BackEventCompat
import androidx.activity.ComponentDialog
import androidx.activity.OnBackPressedCallback
import androidx.coordinatorlayout.widget.CoordinatorLayout
import androidx.core.view.ViewCompat
import androidx.fragment.app.DialogFragment
import com.google.android.material.bottomsheet.BottomSheetBehavior

/** A native dialog window and scrim around Material's sheet behavior.
 * The child route Fragment keeps the ordinary route metrics and content gate.
 */
internal class NativelySheetFragment : DialogFragment() {
    lateinit var route: NativelyRouteFragment
        private set
    var interactionStarted: (() -> Unit)? = null
    var interactionCancelled: (() -> Unit)? = null
    var terminalHidden: (() -> Unit)? = null
    private lateinit var behavior: BottomSheetBehavior<FrameLayout>
    private var platformBack: OnBackAnimationCallback? = null
    private var ordinaryBack: OnBackPressedCallback? = null
    private var sessionClosed = false
    private var hideCompleted = false
    private var hideRequested = false
    private var stagedForReconciliation = false
    val isTerminalHidden: Boolean get() = hideCompleted

    fun bind(route: NativelyRouteFragment, stagedForReconciliation: Boolean = false) {
        check(!isAdded && !this::route.isInitialized)
        this.route = route
        this.stagedForReconciliation = stagedForReconciliation
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        // A restored dialog has no Dart route binding or navigation authority.
        if (!this::route.isInitialized) sessionClosed = true
        // The dialog must not install a second automatic back dismissal owner.
        isCancelable = false
        setStyle(STYLE_NO_TITLE, android.R.style.Theme_Translucent_NoTitleBar)
    }

    override fun onCreateView(inflater: LayoutInflater, parent: ViewGroup?, state: Bundle?): View {
        val context = requireContext()
        val root = CoordinatorLayout(context)
        val scrim = View(context).apply {
            setBackgroundColor(0x99000000.toInt())
            contentDescription = "Dismiss sheet"
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
            isFocusable = true
            setOnClickListener {
                if (!sessionClosed && !hideCompleted) {
                    interactionStarted?.invoke()
                    behavior.state = BottomSheetBehavior.STATE_HIDDEN
                }
            }
        }
        root.addView(scrim, CoordinatorLayout.LayoutParams(-1, -1))
        val sheet = FrameLayout(context).apply {
            setBackgroundColor(Color.WHITE)
            isClickable = true
            id = View.generateViewId()
        }
        ViewCompat.setAccessibilityPaneTitle(sheet, "Sheet")
        behavior = BottomSheetBehavior<FrameLayout>(context, null).apply {
            isHideable = true
            skipCollapsed = true
            peekHeight = BottomSheetBehavior.PEEK_HEIGHT_AUTO
            addBottomSheetCallback(object : BottomSheetBehavior.BottomSheetCallback() {
                override fun onSlide(bottomSheet: View, slideOffset: Float) = Unit
                override fun onStateChanged(bottomSheet: View, newState: Int) {
                    if (sessionClosed) return
                    when (newState) {
                        BottomSheetBehavior.STATE_DRAGGING -> interactionStarted?.invoke()
                        BottomSheetBehavior.STATE_EXPANDED,
                        BottomSheetBehavior.STATE_COLLAPSED -> interactionCancelled?.invoke()
                        BottomSheetBehavior.STATE_HIDDEN -> {
                            if (!hideCompleted) {
                                // Accessibility dismissal can reach HIDDEN without
                                // a preceding DRAGGING or predictive-back start.
                                interactionStarted?.invoke()
                                hideCompleted = true
                                dismiss()
                            }
                        }
                    }
                }
            })
        }
        root.addView(sheet, CoordinatorLayout.LayoutParams(-1, -1).apply {
            setBehavior(this@NativelySheetFragment.behavior)
        })
        return root
    }

    override fun onViewCreated(view: View, state: Bundle?) {
        if (sessionClosed) return
        val sheet = (view as ViewGroup).getChildAt(1) as FrameLayout
        childFragmentManager.beginTransaction().setReorderingAllowed(true)
            .add(sheet.id, route).commitNow()
    }

    override fun onStart() {
        super.onStart()
        val window = requireDialog().window ?: error("Sheet requires a dialog window")
        window.setBackgroundDrawableResource(android.R.color.transparent)
        window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
        window.setLayout(-1, -1)
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
        if (stagedForReconciliation) {
            window.setDimAmount(0f)
            window.addFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
            window.addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
            window.attributes = window.attributes.apply { alpha = 0f }
        }
        if (sessionClosed || stagedForReconciliation) return
        installBackCallback()
    }

    private fun installBackCallback() {
        val window = requireDialog().window ?: error("Sheet requires a dialog window")
        if (Build.VERSION.SDK_INT >= 34) {
            val callback = object : OnBackAnimationCallback {
                override fun onBackStarted(backEvent: BackEvent) {
                    if (sessionClosed) return
                    interactionStarted?.invoke()
                    behavior.startBackProgress(BackEventCompat(backEvent))
                }
                override fun onBackProgressed(backEvent: BackEvent) {
                    if (!sessionClosed) behavior.updateBackProgress(BackEventCompat(backEvent))
                }
                override fun onBackCancelled() {
                    if (sessionClosed) return
                    behavior.cancelBackProgress()
                    interactionCancelled?.invoke()
                }
                override fun onBackInvoked() {
                    if (!sessionClosed) behavior.handleBackInvoked()
                }
            }
            platformBack = callback
            window.onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_DEFAULT, callback)
        } else {
            val callback = object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() {
                    if (sessionClosed) return
                    interactionStarted?.invoke()
                    behavior.handleBackInvoked()
                }
            }
            ordinaryBack = callback
            (requireDialog() as ComponentDialog).onBackPressedDispatcher.addCallback(callback)
        }
    }

    override fun onStop() {
        platformBack?.let { requireDialog().window?.onBackInvokedDispatcher?.unregisterOnBackInvokedCallback(it) }
        platformBack = null
        ordinaryBack?.remove()
        ordinaryBack = null
        super.onStop()
    }

    fun requestHidden() {
        check(!sessionClosed && !hideCompleted)
        if (hideRequested) return
        hideRequested = true
        behavior.state = BottomSheetBehavior.STATE_HIDDEN
    }

    fun publishReconciliation() {
        check(stagedForReconciliation && !sessionClosed && isAdded)
        stagedForReconciliation = false
        val window = requireDialog().window ?: error("Sheet requires a dialog window")
        window.attributes = window.attributes.apply { alpha = 1f }
        window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
        window.clearFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE)
        installBackCallback()
    }

    override fun onDismiss(dialog: DialogInterface) {
        super.onDismiss(dialog)
        if (!sessionClosed && hideCompleted) terminalHidden?.invoke()
    }

    fun closeSession(dismissNative: Boolean = true) {
        sessionClosed = true
        interactionStarted = null
        interactionCancelled = null
        terminalHidden = null
        route.closeSession()
        if (dismissNative && isAdded) dismissNow()
    }
}

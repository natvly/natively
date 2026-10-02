package com.natively.probe;

import android.content.DialogInterface;
import android.graphics.Color;
import android.os.Bundle;
import android.view.*;
import android.widget.*;
import androidx.activity.*;
import androidx.coordinatorlayout.widget.CoordinatorLayout;
import androidx.fragment.app.DialogFragment;
import com.google.android.material.bottomsheet.BottomSheetBehavior;

/** Disposable shared fixture only: Material owns every sheet movement. */
public class ComposedSheet extends DialogFragment {
    public BottomSheetBehavior<FrameLayout> behavior;
    public FrameLayout sheetView;
    public View content, scrim;
    public int starts, progresses, cancellations, invocations, dismissals, settlements;
    public int outsideRequests, registrations, unregistrations;
    public boolean prematureDismissal;
    public boolean observedAttachedSettling;
    public final java.util.List<Integer> states = new java.util.ArrayList<>();
    private android.window.OnBackAnimationCallback callback;
    private OnBackPressedCallback ordinary;
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        setCancelable(false);
        setStyle(STYLE_NO_TITLE, com.google.android.material.R.style.Theme_MaterialComponents_DayNight_NoActionBar);
    }
    protected View createContent() {
        EditText editor = new EditText(requireContext());
        editor.setText("Composed native sheet");
        editor.setMinHeight(900);
        return editor;
    }
    protected void stableState() {}
    @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
        CoordinatorLayout root = new CoordinatorLayout(requireContext());
        scrim = new View(requireContext());
        scrim.setBackgroundColor(0x99000000);
        scrim.setContentDescription("Dismiss sheet");
        scrim.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);
        scrim.setFocusable(true);
        scrim.setOnClickListener(v -> {
            outsideRequests++;
            behavior.setState(BottomSheetBehavior.STATE_HIDDEN);
        });
        root.addView(scrim, new CoordinatorLayout.LayoutParams(-1, -1));
        sheetView = new FrameLayout(requireContext());
        sheetView.setBackgroundColor(Color.WHITE);
        sheetView.setClickable(true);
        androidx.core.view.ViewCompat.setAccessibilityPaneTitle(sheetView, "Composed sheet");
        content = createContent();
        sheetView.addView(content, new FrameLayout.LayoutParams(-1, -1));
        behavior = new BottomSheetBehavior<>(requireContext(), null);
        behavior.setHideable(true);
        behavior.setSkipCollapsed(true);
        behavior.setPeekHeight(900); // Fixture input, never used as route geometry.
        CoordinatorLayout.LayoutParams params = new CoordinatorLayout.LayoutParams(-1, -1);
        params.setBehavior(behavior);
        root.addView(sheetView, params);
        behavior.addBottomSheetCallback(new BottomSheetBehavior.BottomSheetCallback() {
            @Override public void onSlide(View view, float offset) {}
            @Override public void onStateChanged(View view, int state) {
                states.add(state);
                if (state == BottomSheetBehavior.STATE_SETTLING) {
                    observedAttachedSettling |= requireDialog().isShowing() && view.isAttachedToWindow() && dismissals == 0 && settlements == 0;
                }
                android.util.Log.i("COMPOSED_SHEET", "state=" + state + " settlements=" + settlements);
                if (state == BottomSheetBehavior.STATE_HIDDEN && settlements == 0) {
                    settlements++;
                    dismiss();
                } else if (state == BottomSheetBehavior.STATE_EXPANDED || state == BottomSheetBehavior.STATE_COLLAPSED) {
                    stableState();
                }
            }
        });
        return root;
    }
    @Override public void onStart() {
        super.onStart();
        Window window = requireDialog().getWindow();
        window.setBackgroundDrawableResource(android.R.color.transparent);
        window.clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);
        window.setLayout(-1, -1);
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        if (android.os.Build.VERSION.SDK_INT >= 34) {
            callback = new android.window.OnBackAnimationCallback() {
                public void onBackStarted(android.window.BackEvent event) { starts++; behavior.startBackProgress(new BackEventCompat(event)); }
                public void onBackProgressed(android.window.BackEvent event) { progresses++; behavior.updateBackProgress(new BackEventCompat(event)); }
                public void onBackCancelled() { cancellations++; behavior.cancelBackProgress(); }
                public void onBackInvoked() { invocations++; behavior.handleBackInvoked(); }
            };
            window.getOnBackInvokedDispatcher().registerOnBackInvokedCallback(android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT, callback);
        } else {
            ordinary = new OnBackPressedCallback(true) {
                public void handleOnBackPressed() { invocations++; behavior.handleBackInvoked(); }
            };
            ((ComponentDialog) requireDialog()).getOnBackPressedDispatcher().addCallback(ordinary);
        }
        registrations++;
    }
    @Override public void onStop() {
        if (callback != null) { requireDialog().getWindow().getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(callback); callback = null; unregistrations++; }
        if (ordinary != null) { ordinary.remove(); ordinary = null; unregistrations++; }
        super.onStop();
    }
    @Override public void onDismiss(DialogInterface dialog) {
        dismissals++;
        prematureDismissal |= behavior.getState() != BottomSheetBehavior.STATE_HIDDEN || settlements != 1;
        super.onDismiss(dialog);
    }
}

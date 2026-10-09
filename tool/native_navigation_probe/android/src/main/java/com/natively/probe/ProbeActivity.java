package com.natively.probe;

import android.app.Dialog;
import android.content.DialogInterface;
import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.widget.FrameLayout;
import android.widget.TextView;
import androidx.fragment.app.DialogFragment;
import androidx.fragment.app.FragmentActivity;
import java.util.ArrayList;
import java.util.List;

/** Disposable native capability fixture, not a Natively presentation adapter. */
public class ProbeActivity extends FragmentActivity {
    public static volatile ProbeActivity active;
    public PageGuardProbe pageGuard;
    public final java.util.concurrent.CountDownLatch destroyed = new java.util.concurrent.CountDownLatch(1);
    @Override public void onDestroy() {
        if (pageGuard != null) pageGuard.close("destroy");
        super.onDestroy();
        destroyed.countDown();
    }
    public final List<String> events = new ArrayList<>();
    public Modal modal;
    public Sheet sheet;
    public void showCoordinatedSheet() { sheet = new Sheet(); sheet.coordinated = true; sheet.showNow(getSupportFragmentManager(), "sheet"); }
    public void showEditingSheet() { sheet = new Sheet(); sheet.coordinated = true; sheet.editing = true; sheet.showNow(getSupportFragmentManager(), "sheet"); }
    public void showSheet() { sheet = new Sheet(); sheet.showNow(getSupportFragmentManager(), "sheet"); }
    public static class Sheet extends com.google.android.material.bottomsheet.BottomSheetDialogFragment {
        public int states, slides, dismissals;
        public boolean coordinated;
        public boolean editing;
        public int backStarts, backProgresses, backCancels, backInvocations;
        private android.window.OnBackAnimationCallback backCallback;
        private androidx.activity.OnBackPressedCallback ordinaryCallback;
        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            if (coordinated) setCancelable(false);
        }
        public boolean measured;
        public View content;
        public com.google.android.material.bottomsheet.BottomSheetBehavior<?> behavior;
        @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
            TextView text = editing ? new android.widget.EditText(requireContext()) : new TextView(requireContext());
            text.setText("MATERIAL SHEET\nNative predictive ownership probe");
            text.setTextSize(32);
            text.setMinHeight(900);
            content = text;
            text.getViewTreeObserver().addOnPreDrawListener(new android.view.ViewTreeObserver.OnPreDrawListener() {
                public boolean onPreDraw() {
                    text.getViewTreeObserver().removeOnPreDrawListener(this);
                    measured = text.getWidth() > 0 && text.getHeight() > 0 && text.getRootWindowInsets() != null;
                    ((ProbeActivity) requireActivity()).record("sheet-pre-draw " + text.getWidth() + "x" + text.getHeight() + " insets=" + text.getRootWindowInsets());
                    return true;
                }
            });
            return text;
        }
        @Override public void onStart() {
            super.onStart();
            behavior = ((com.google.android.material.bottomsheet.BottomSheetDialog) requireDialog()).getBehavior();
            if (coordinated) {
                // Public cancelability disables the stock dialog orchestrator. Restore native
                // drag hiding separately; no competing automatic back listener is re-enabled.
                behavior.setHideable(true);
                if (android.os.Build.VERSION.SDK_INT < 34) {
                    ordinaryCallback = new androidx.activity.OnBackPressedCallback(true) {
                        @Override public void handleOnBackPressed() {
                            backInvocations++;
                            ((ProbeActivity) requireActivity()).record("host-sheet-ordinary-invoke");
                            behavior.handleBackInvoked();
                        }
                    };
                    ((androidx.activity.ComponentDialog) requireDialog()).getOnBackPressedDispatcher()
                        .addCallback(ordinaryCallback);
                } else {
                backCallback = new android.window.OnBackAnimationCallback() {
                    public void onBackStarted(android.window.BackEvent event) {
                        backStarts++;
                        ((ProbeActivity) requireActivity()).record("host-sheet-start");
                        behavior.startBackProgress(new androidx.activity.BackEventCompat(event));
                    }
                    public void onBackProgressed(android.window.BackEvent event) {
                        backProgresses++;
                        behavior.updateBackProgress(new androidx.activity.BackEventCompat(event));
                    }
                    public void onBackCancelled() {
                        backCancels++;
                        ((ProbeActivity) requireActivity()).record("host-sheet-cancel");
                        behavior.cancelBackProgress();
                    }
                    public void onBackInvoked() {
                        backInvocations++;
                        ((ProbeActivity) requireActivity()).record("host-sheet-invoke");
                        behavior.handleBackInvoked();
                    }
                };
                requireDialog().getWindow().getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT, backCallback);
                }
            }
            behavior.addBottomSheetCallback(new com.google.android.material.bottomsheet.BottomSheetBehavior.BottomSheetCallback() {
                public void onStateChanged(View view, int state) { states++; ((ProbeActivity) requireActivity()).record("sheet-state " + state); }
                public void onSlide(View view, float offset) { slides++; ((ProbeActivity) requireActivity()).record("sheet-slide " + offset); }
            });
        }
        @Override public void onStop() {
            if (ordinaryCallback != null) {
                ordinaryCallback.remove();
                ordinaryCallback = null;
            }
            if (backCallback != null) {
                requireDialog().getWindow().getOnBackInvokedDispatcher().unregisterOnBackInvokedCallback(backCallback);
                backCallback = null;
            }
            super.onStop();
        }
        @Override public void onDismiss(DialogInterface dialog) {
            dismissals++;
            ((ProbeActivity) requireActivity()).record("sheet-dismiss");
            super.onDismiss(dialog);
        }
    }
    public androidx.fragment.app.Fragment fragmentModal;
    public int fragmentContainerId = View.generateViewId();
    public int starts, progresses, cancels, commits;
    public boolean fragmentMeasured;
    public void showFragmentModal() {
        getSupportFragmentManager().addOnBackStackChangedListener(new androidx.fragment.app.FragmentManager.OnBackStackChangedListener() {
            public void onBackStackChanged() { record("fragment-settled count=" + getSupportFragmentManager().getBackStackEntryCount()); }
            public void onBackStackChangeStarted(androidx.fragment.app.Fragment fragment, boolean pop) { if (pop) { starts++; record("fragment-start " + fragment.getTag()); } }
            public void onBackStackChangeProgressed(androidx.activity.BackEventCompat event) { progresses++; record("fragment-progress " + event.getProgress()); }
            public void onBackStackChangeCancelled() { cancels++; record("fragment-cancel"); }
            public void onBackStackChangeCommitted(androidx.fragment.app.Fragment fragment, boolean pop) { if (pop) { commits++; record("fragment-commit " + fragment.getTag()); } }
        });
        fragmentModal = new FragmentModal();
        getSupportFragmentManager().beginTransaction().setReorderingAllowed(true)
            .add(fragmentContainerId, fragmentModal, "fragment-modal").addToBackStack("modal").commit();
    }
    public static class FragmentModal extends androidx.fragment.app.Fragment {
        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            setEnterTransition(new androidx.transition.Slide(android.view.Gravity.BOTTOM));
            setReturnTransition(new androidx.transition.Slide(android.view.Gravity.BOTTOM));
            postponeEnterTransition();
        }
        @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
            TextView view = new TextView(requireContext());
            view.setBackgroundColor(Color.RED);
            view.setText("ANDROIDX FRAGMENT MODAL");
            view.setTextSize(32);
            view.getViewTreeObserver().addOnPreDrawListener(new android.view.ViewTreeObserver.OnPreDrawListener() {
                public boolean onPreDraw() {
                    view.getViewTreeObserver().removeOnPreDrawListener(this);
                    ProbeActivity activity = (ProbeActivity) requireActivity();
                    activity.fragmentMeasured = view.getWidth() > 0 && view.getHeight() > 0 && view.getRootWindowInsets() != null;
                    activity.record("fragment-pre-draw " + view.getWidth() + "x" + view.getHeight() + " insets=" + view.getRootWindowInsets());
                    // Native prerequisite only. Real Dart readiness is a separate required gate.
                    startPostponedEnterTransition();
                    return true;
                }
            });
            return view;
        }
    }
    public void record(String value) { events.add(value); Log.i("NAVIGATION_PROBE", value); }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        active = this;
        FrameLayout base = new FrameLayout(this);
        base.setId(fragmentContainerId);
        base.setBackgroundColor(Color.BLUE);
        setContentView(base);
    }
    public void showModal() {
        modal = new Modal();
        modal.showNow(getSupportFragmentManager(), "modal");
    }
    public static class Modal extends DialogFragment {
        public View content;
        public int preDraws;
        public int draws;
        public int cancellations;
        public int dismissals;
        public boolean measuredBeforeDraw;
        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            // A non-floating native dialog theme, not merely MATCH_PARENT on a floating dialog.
            setStyle(STYLE_NORMAL, R.style.ProbeTheme);
        }
        @Override public Dialog onCreateDialog(Bundle state) {
            Dialog result = super.onCreateDialog(state);
            ((ProbeActivity) requireActivity()).record("dialog-class=" + result.getClass().getName());
            return result;
        }
        @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
            TextView text = new TextView(requireContext());
            text.setBackgroundColor(Color.RED);
            text.setTextColor(Color.WHITE);
            text.setTextSize(32);
            text.setText("REAL DIALOGFRAGMENT\nNative predictive capability probe");
            content = text;
            content.getViewTreeObserver().addOnPreDrawListener(() -> {
                preDraws++;
                WindowInsets insets = content.getRootWindowInsets();
                if (preDraws == 1) {
                    measuredBeforeDraw = draws == 0 && content.getWidth() > 0 && content.getHeight() > 0 && insets != null;
                    ((ProbeActivity) requireActivity()).record("modal-pre-draw bounds=" + content.getWidth() + "x" + content.getHeight() + " insets=" + insets + " draws=" + draws);
                }
                return true;
            });
            content.getViewTreeObserver().addOnDrawListener(() -> { draws++; });
            return content;
        }
        @Override public void onStart() {
            super.onStart();
            requireDialog().getWindow().setLayout(-1, -1);
        }
        @Override public void onCancel(DialogInterface dialog) {
            cancellations++;
            ((ProbeActivity) requireActivity()).record("modal-onCancel");
            super.onCancel(dialog);
        }
        @Override public void onDismiss(DialogInterface dialog) {
            dismissals++;
            ((ProbeActivity) requireActivity()).record("modal-onDismiss");
            super.onDismiss(dialog);
        }
    }
}

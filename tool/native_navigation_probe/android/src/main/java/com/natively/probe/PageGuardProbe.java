package com.natively.probe;

import android.graphics.Color;
import android.os.Bundle;
import android.view.*;
import android.widget.EditText;
import androidx.activity.BackEventCompat;
import androidx.activity.OnBackPressedCallback;
import androidx.fragment.app.Fragment;
import androidx.fragment.app.FragmentManager;
import androidx.transition.Slide;

/** Disposable acknowledgement-delay fixture. No production bridge or router. */
public final class PageGuardProbe implements FragmentManager.OnBackStackChangedListener {
    public final ProbeActivity activity;
    public int settlements, starts, progresses, cancellations, consumed, guardStarts, guardCancels;
    public int registrations, removals;
    public boolean pending, closed;
    private boolean committedPop;
    private boolean guardedInteraction;
    private OnBackPressedCallback guard;
    private Fragment outgoing;
    private final FragmentManager.FragmentLifecycleCallbacks lifecycle = new FragmentManager.FragmentLifecycleCallbacks() {
        @Override public void onFragmentViewDestroyed(FragmentManager manager, Fragment fragment) {
            activity.record("page-view-destroyed " + fragment.getTag());
            activity.getWindow().getDecorView().post(PageGuardProbe.this::observeSettlement);
        }
    };

    public PageGuardProbe(ProbeActivity activity) {
        this.activity = activity;
        activity.getSupportFragmentManager().addOnBackStackChangedListener(this);
        activity.getSupportFragmentManager().registerFragmentLifecycleCallbacks(lifecycle, false);
    }
    public boolean guarded() { return guard != null; }
    public void push(int number) {
        Page page = new Page();
        Bundle args = new Bundle(); args.putInt("page", number); page.setArguments(args);
        androidx.fragment.app.FragmentTransaction tx = activity.getSupportFragmentManager()
            .beginTransaction().setReorderingAllowed(true);
        Fragment previous = activity.getSupportFragmentManager().findFragmentById(activity.fragmentContainerId);
        if (previous != null) tx.hide(previous);
        tx.add(activity.fragmentContainerId, page, "guard-page-" + number);
        if (number > 0) tx.addToBackStack("guard-page-" + number);
        tx.commit();
    }
    public void onBackStackChangeStarted(Fragment fragment, boolean pop) {
        if (pop) {
            if (outgoing == null || fragment.requireArguments().getInt("page") > outgoing.requireArguments().getInt("page")) outgoing = fragment;
            starts++; activity.record("page-start " + fragment.getTag());
        }
    }
    public void onBackStackChangeProgressed(BackEventCompat event) {
        progresses++; activity.record("page-progress");
    }
    public void onBackStackChangeCancelled() {
        cancellations++; committedPop = false; outgoing = null; activity.record("page-cancel");
    }
    public void onBackStackChangeCommitted(Fragment fragment, boolean pop) {
        if (pop) {
            committedPop = true; activity.record("page-commit " + fragment.getTag());
            activity.getWindow().getDecorView().post(this::observeSettlement);
        }
    }
    public void onBackStackChanged() {
        activity.record("page-changed count=" + activity.getSupportFragmentManager().getBackStackEntryCount());
        observeSettlement();
    }
    public void observeSettlement() {
        if (closed || !committedPop) return;
        if (outgoing == null || outgoing.getView() != null) return;
        outgoing = null;
        committedPop = false;
        if (pending) throw new IllegalStateException("Second native pop before acknowledgement");
        pending = true; settlements++;
        activity.record("page-settled count=" + activity.getSupportFragmentManager().getBackStackEntryCount());
        guard = new OnBackPressedCallback(true) {
            @Override public void handleOnBackStarted(BackEventCompat event) {
                guardedInteraction = true;
                guardStarts++; activity.record("guard-start");
            }
            @Override public void handleOnBackProgressed(BackEventCompat event) {
                activity.record("guard-progress");
            }
            @Override public void handleOnBackCancelled() {
                guardCancels++; activity.record("guard-cancel");
                finishGuardedInteraction();
            }
            @Override public void handleOnBackPressed() {
                consumed++; activity.record("guard-consume");
                finishGuardedInteraction();
            }
        };
        // Last registered wins at the public dispatcher. The original
        // FragmentManager callback remains registered; it owns admitted gestures.
        activity.getOnBackPressedDispatcher().addCallback(guard);
        registrations++; activity.record("guard-register");
    }
    private void finishGuardedInteraction() {
        guardedInteraction = false;
        if (!pending) removeGuard("ack-terminal");
    }
    public void acknowledge() {
        pending = false;
        if (guardedInteraction) activity.record("guard-retain ack-active");
        else removeGuard("ack");
    }
    public void fail() { pending = false; removeGuard("failure"); }
    private void removeGuard(String reason) {
        if (guard == null) return;
        // Clear our reference first: dispatcher removal can synchronously cancel.
        OnBackPressedCallback removed = guard;
        guard = null; guardedInteraction = false;
        removed.setEnabled(false); removed.remove();
        removals++; activity.record("guard-remove " + reason);
    }
    public void close(String reason) {
        closed = true; pending = false; committedPop = false;
        removeGuard(reason);
        activity.getSupportFragmentManager().removeOnBackStackChangedListener(this);
        activity.getSupportFragmentManager().unregisterFragmentLifecycleCallbacks(lifecycle);
    }
    public static final class Page extends Fragment {
        @Override public void onResume() {
            super.onResume();
            ProbeActivity owner = (ProbeActivity) requireActivity();
            if (owner.pageGuard != null) owner.pageGuard.observeSettlement();
        }
        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            setEnterTransition(new Slide(Gravity.END));
            setReturnTransition(new Slide(Gravity.END));
        }
        @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
            int page = requireArguments().getInt("page");
            EditText text = new EditText(requireContext());
            text.setText("PAGE " + page + " — FragmentManager owns this transition");
            text.setTextSize(30); text.setBackgroundColor(new int[]{Color.CYAN, Color.YELLOW, Color.RED}[page]);
            text.setShowSoftInputOnFocus(false);
            return text;
        }
    }
}

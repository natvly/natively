package com.natively.probe;

import android.animation.Animator;
import android.animation.AnimatorSet;
import android.animation.Keyframe;
import android.animation.ObjectAnimator;
import android.animation.PropertyValuesHolder;
import android.graphics.Color;
import android.graphics.Path;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.Choreographer;
import android.view.Gravity;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.view.animation.PathInterpolator;
import android.widget.FrameLayout;
import android.widget.TextView;
import androidx.activity.BackEventCompat;
import androidx.fragment.app.Fragment;
import androidx.fragment.app.FragmentActivity;
import androidx.fragment.app.FragmentManager;
import androidx.fragment.app.FragmentTransaction;
import androidx.lifecycle.Lifecycle;
import androidx.transition.Fade;
import androidx.transition.Slide;
import androidx.transition.TransitionSet;
import com.google.android.material.transition.MaterialSharedAxis;
import com.google.android.material.transition.SlideDistanceProvider;
import java.util.ArrayList;
import java.util.List;

/**
 * Disposable page-transition fixture. It is evidence for a transition choice,
 * not a Natively presentation adapter: no Dart, readiness or settlement protocol.
 *
 * Variants:
 * - legacy: production today. add() + TRANSIT_FRAGMENT_OPEN; the previous page
 *   stays visible, capped at STARTED, and never participates.
 * - aosp: hide()/show() + Animators built from the AOSP activity_{open,close}_
 *   {enter,exit} specification for the running API level.
 * - sharedAxis: hide()/show() + stock MaterialSharedAxis(X) with theme defaults.
 * - sharedAxisTuned: MaterialSharedAxis(X) with AOSP distance/duration/easing.
 * - slideFade: hide()/show() + androidx Slide + Fade.
 */
public final class PageTransitionProbeActivity extends FragmentActivity
        implements FragmentManager.OnBackStackChangedListener {
    public static final String TAG = "PAGE_TRANSITION_PROBE";
    public static final String VARIANT = "variant";

    public final int containerId = View.generateViewId();
    public final List<String> events = new ArrayList<>();
    public String variant;
    public int starts, progresses, cancels, commits;
    public float lastProgress;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        variant = getIntent().getStringExtra(VARIANT);
        if (variant == null) variant = "aosp";
        FrameLayout container = new FrameLayout(this);
        container.setId(containerId);
        container.setBackgroundColor(Color.BLACK);
        setContentView(container);
        getSupportFragmentManager().addOnBackStackChangedListener(this);
        record("variant=" + variant + " sdk=" + Build.VERSION.SDK_INT + " device=" + Build.MODEL);
    }

    public void record(String value) { events.add(value); Log.i(TAG, value); }

    public final Page[] pushed = new Page[2];

    public Page page(int number) {
        return (Page) getSupportFragmentManager().findFragmentByTag("page-" + number);
    }

    /** Pushes page {@code number}; page 0 is the root and has no entry motion. */
    public void push(int number) {
        Page page = Page.create(number, variant);
        pushed[number] = page;
        FragmentManager manager = getSupportFragmentManager();
        FragmentTransaction tx = manager.beginTransaction().setReorderingAllowed(true);
        Page previous = number > 0 ? page(number - 1) : null;
        if (previous != null) {
            if (variant.equals("legacy")) {
                tx.setTransition(FragmentTransaction.TRANSIT_FRAGMENT_OPEN);
                tx.setMaxLifecycle(previous, Lifecycle.State.STARTED);
            } else {
                if (variant.equals("aosp")) {
                    // Public slot API; each Page builds the slot's Animator.
                    tx.setCustomAnimations(R.animator.probe_open_enter, R.animator.probe_open_exit,
                            R.animator.probe_close_enter, R.animator.probe_close_exit);
                }
                // The minimum op that makes the revealed page part of the
                // reversible back-stack record, so a pop animates it.
                tx.hide(previous);
            }
        }
        tx.add(containerId, page, "page-" + number);
        if (previous != null) tx.addToBackStack("page-" + number);
        tx.commit();
    }

    /** Records both pages' animated properties after the next frame is drawn. */
    public void sample(String label) {
        // Page 1 is always the pushed page and page 0 the revealed one. Keep
        // references: FragmentManager stops finding a popping page by tag.
        Page top = pushed[1];
        Page under = pushed[0];
        record(label + " progress=" + lastProgress + " " + describe("top", top) + " " + describe("under", under));
    }

    private static String describe(String name, Page page) {
        if (page == null || page.getView() == null) return name + "=none";
        View view = page.getView();
        float density = view.getResources().getDisplayMetrics().density;
        return String.format(java.util.Locale.ROOT, "%s[hidden=%s tx=%.1fdp alpha=%.2f vis=%s]", name, page.isHidden(),
                view.getTranslationX() / density, view.getAlpha(),
                view.getVisibility() == View.VISIBLE ? "V" : view.getVisibility() == View.GONE ? "G" : "I");
    }

    /** Samples every frame for {@code frames} frames, e.g. across a push. */
    public void sampleFrames(String label, int frames) {
        Choreographer.getInstance().postFrameCallback(new Choreographer.FrameCallback() {
            int left = frames, index;
            @Override public void doFrame(long time) {
                sample(label + "#" + index++);
                if (--left > 0) Choreographer.getInstance().postFrameCallback(this);
            }
        });
    }

    @Override public void onBackStackChanged() {
        record("changed count=" + getSupportFragmentManager().getBackStackEntryCount());
    }
    @Override public void onBackStackChangeStarted(Fragment fragment, boolean pop) {
        record("start " + fragment.getTag() + " pop=" + pop);
        if (pop && "page-1".equals(fragment.getTag())) starts++;
    }
    @Override public void onBackStackChangeProgressed(BackEventCompat event) {
        progresses++; lastProgress = event.getProgress();
    }
    @Override public void onBackStackChangeCancelled() { cancels++; record("cancel"); }
    @Override public void onBackStackChangeCommitted(Fragment fragment, boolean pop) {
        record("commit " + fragment.getTag() + " pop=" + pop);
        if (pop && "page-1".equals(fragment.getTag())) commits++;
    }

    public static final class Page extends Fragment {
        static Page create(int number, String variant) {
            Page page = new Page();
            Bundle args = new Bundle();
            args.putInt("page", number);
            args.putString(VARIANT, variant);
            page.setArguments(args);
            return page;
        }

        String variant() { return requireArguments().getString(VARIANT); }

        @Override public void onCreate(Bundle state) {
            super.onCreate(state);
            switch (variant()) {
                case "sharedAxis":
                    setEnterTransition(new MaterialSharedAxis(MaterialSharedAxis.X, true));
                    setExitTransition(new MaterialSharedAxis(MaterialSharedAxis.X, true));
                    setReenterTransition(new MaterialSharedAxis(MaterialSharedAxis.X, false));
                    setReturnTransition(new MaterialSharedAxis(MaterialSharedAxis.X, false));
                    break;
                case "sharedAxisTuned":
                    setEnterTransition(tunedAxis(true));
                    setExitTransition(tunedAxis(true));
                    setReenterTransition(tunedAxis(false));
                    setReturnTransition(tunedAxis(false));
                    break;
                case "slideFade":
                    setEnterTransition(slideFade(Gravity.END));
                    setExitTransition(slideFade(Gravity.START));
                    setReenterTransition(slideFade(Gravity.START));
                    setReturnTransition(slideFade(Gravity.END));
                    break;
                default:
                    break;
            }
        }

        private MaterialSharedAxis tunedAxis(boolean forward) {
            MaterialSharedAxis axis = new MaterialSharedAxis(MaterialSharedAxis.X, forward);
            axis.setDuration(450);
            axis.setInterpolator(fastOutExtraSlowIn());
            ((SlideDistanceProvider) axis.getPrimaryAnimatorProvider()).setSlideDistance(
                    Math.round(96 * requireContext().getResources().getDisplayMetrics().density));
            return axis;
        }

        private static TransitionSet slideFade(int edge) {
            return new TransitionSet().addTransition(new Slide(edge)).addTransition(new Fade());
        }

        @Override public View onCreateView(LayoutInflater inflater, ViewGroup parent, Bundle state) {
            int number = requireArguments().getInt("page");
            FrameLayout root = new FrameLayout(requireContext());
            root.setBackgroundColor(new int[]{0xFF2E7D32, 0xFF1565C0, 0xFFC62828, 0xFF6A1B9A}[number % 4]);
            TextView label = new TextView(requireContext());
            label.setText("PAGE " + number + "\n" + variant());
            label.setTextSize(40);
            label.setTextColor(Color.WHITE);
            label.setGravity(Gravity.CENTER);
            root.addView(label, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT));
            return root;
        }

        /**
         * FragmentManager owns playback and seeking. This only describes the
         * AOSP activity transition as Animators, which Fragment 1.7+ seeks on
         * API 34+. Legacy view Animations cannot be seeked.
         */
        @Override public Animator onCreateAnimator(int transit, boolean enter, int nextAnim) {
            if (!variant().equals("aosp")) return super.onCreateAnimator(transit, enter, nextAnim);
            float density = getResources().getDisplayMetrics().density;
            int width = requireActivity().getWindow().getDecorView().getWidth();
            // API 33-34 resources translate by 10% of the width; API 35+ by 96dp.
            float distance = Build.VERSION.SDK_INT >= 35 ? 96 * density : 0.1f * width;
            if (nextAnim == R.animator.probe_open_enter) return aosp(distance, 0, fade(0, 0, 50, 133));
            if (nextAnim == R.animator.probe_open_exit) return aosp(0, -distance, null);
            if (nextAnim == R.animator.probe_close_enter) return aosp(-distance, 0, null);
            if (nextAnim == R.animator.probe_close_exit) return aosp(0, distance, fade(1, 1, 35, 118));
            return super.onCreateAnimator(transit, enter, nextAnim);
        }

        /** Alpha keyframes over the whole 450 ms so seeking needs no start delays. */
        private static PropertyValuesHolder fade(float from, float holdUntilStart, int startMs, int endMs) {
            float to = from == 0 ? 1 : 0;
            return PropertyValuesHolder.ofKeyframe(View.ALPHA,
                    Keyframe.ofFloat(0, from),
                    Keyframe.ofFloat(startMs / 450f, holdUntilStart),
                    Keyframe.ofFloat(endMs / 450f, to),
                    Keyframe.ofFloat(1, to));
        }

        private static Animator aosp(float fromX, float toX, PropertyValuesHolder alpha) {
            // FragmentManager sets the target view.
            ObjectAnimator translate = new ObjectAnimator();
            translate.setValues(PropertyValuesHolder.ofFloat(View.TRANSLATION_X, fromX, toX));
            translate.setInterpolator(fastOutExtraSlowIn());
            translate.setDuration(450);
            AnimatorSet set = new AnimatorSet();
            if (alpha == null) {
                set.play(translate);
            } else {
                ObjectAnimator fade = new ObjectAnimator();
                fade.setValues(alpha);
                fade.setDuration(450);
                fade.setInterpolator(null); // linear between keyframes
                set.playTogether(translate, fade);
            }
            return set;
        }

        /** @android:interpolator/fast_out_extra_slow_in path data. */
        static PathInterpolator fastOutExtraSlowIn() {
            Path path = new Path();
            path.moveTo(0, 0);
            path.cubicTo(0.05f, 0, 0.133333f, 0.06f, 0.166666f, 0.4f);
            path.cubicTo(0.208333f, 0.82f, 0.25f, 1, 1, 1);
            return new PathInterpolator(path);
        }
    }
}

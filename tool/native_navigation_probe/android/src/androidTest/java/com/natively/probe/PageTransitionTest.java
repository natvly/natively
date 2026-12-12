package com.natively.probe;

import android.content.Intent;
import android.os.SystemClock;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import org.junit.Test;
import static org.junit.Assert.*;

/**
 * Real gesture-navigation input against FragmentManager-owned page transitions.
 * Logcat tag PAGE_TRANSITION_PROBE carries the sampled motion per variant.
 */
public class PageTransitionTest extends ModalCapabilityTest {
    PageTransitionProbeActivity activity;
    int violations;

    void open(String variant) throws Exception {
        Intent intent = new Intent(instrumentation.getTargetContext(), PageTransitionProbeActivity.class)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra(PageTransitionProbeActivity.VARIANT, variant);
        activity = (PageTransitionProbeActivity) instrumentation.startActivitySync(intent);
        instrumentation.runOnMainSync(() -> activity.push(0));
        frames(30);
    }

    void push() throws Exception {
        instrumentation.runOnMainSync(() -> { activity.push(1); activity.sampleFrames("push", 36); });
        frames(45);
        assertEquals(1, activity.getSupportFragmentManager().getBackStackEntryCount());
    }

    void count(int expected) {
        assertEquals(expected, activity.getSupportFragmentManager().getBackStackEntryCount());
    }

    /** Edge swipe to 54% of the width in 12 steps, sampled after each step. */
    void swipe(boolean cancel, String name) throws Exception {
        View decor = activity.getWindow().getDecorView();
        float w = decor.getWidth(), y = decor.getHeight() / 2f;
        long down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, y);
        for (int i = 1; i <= 12; i++) {
            motion(down, MotionEvent.ACTION_MOVE, w * .045f * i, y);
            frames(2);
            final int step = i;
            instrumentation.runOnMainSync(() -> activity.sample(name + "-hold" + step));
            if (i == 4 || i == 8 || i == 12) screenshot(activity.variant + "-" + name + "-step" + i);
        }
        if (cancel) {
            for (int i = 11; i >= 0; i--) {
                motion(down, MotionEvent.ACTION_MOVE, Math.max(1, w * .045f * i), y);
                frames(1);
            }
        }
        motion(down, MotionEvent.ACTION_UP, cancel ? 1 : w * .54f, y);
        instrumentation.runOnMainSync(() -> activity.sampleFrames(name + "-settle", 36));
        frames(50);
    }

    void assertSettledPage(int number, boolean otherHidden) {
        instrumentation.runOnMainSync(() -> {
            activity.sample("assert-settled-" + number);
            View top = activity.page(number).requireView();
            assertEquals(View.VISIBLE, top.getVisibility());
            assertEquals(0f, top.getTranslationX(), 0.5f);
            assertEquals(1f, top.getAlpha(), 0.01f);
            assertTrue(activity.page(number).isResumed());
            if (number == 1) {
                View under = activity.page(0).requireView();
                int expected = otherHidden ? View.GONE : View.VISIBLE;
                // Recorded rather than asserted so a variant's later phases
                // still produce evidence; summary counts violations.
                if (under.getVisibility() != expected) {
                    violations++;
                    activity.record("VIOLATION hidden page visibility=" + under.getVisibility());
                }
            }
        });
    }

    void run(String variant) throws Exception {
        boolean hides = !variant.equals("legacy");
        open(variant);
        try {
            push();
            assertSettledPage(1, hides);
            instrumentation.runOnMainSync(() -> activity.record("== predictive cancel"));
            swipe(true, "cancel");
            count(1);
            assertEquals(1, activity.cancels);
            assertEquals(0, activity.commits);
            assertTrue(activity.progresses > 0);
            assertSettledPage(1, hides);
            instrumentation.runOnMainSync(() -> activity.record("== predictive commit"));
            swipe(false, "commit");
            count(0);
            assertEquals(1, activity.commits);
            assertNull(activity.page(1));
            assertSettledPage(0, hides);

            instrumentation.runOnMainSync(() -> activity.record("== ordinary back"));
            push();
            instrumentation.runOnMainSync(() -> activity.sampleFrames("key", 36));
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK);
            frames(50);
            count(0);
            assertSettledPage(0, hides);

            instrumentation.runOnMainSync(() -> activity.record("== back during in-flight push"));
            instrumentation.runOnMainSync(() -> { activity.push(1); activity.sampleFrames("inflight", 50); });
            frames(4);
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK);
            frames(60);
            count(0);
            assertSettledPage(0, hides);
            assertEquals("hidden-page visibility violations", 0, violations);
        } finally {
            instrumentation.runOnMainSync(activity::finish);
            frames(10);
        }
    }

    @Test public void legacy() throws Exception { run("legacy"); }
    @Test public void aosp() throws Exception { run("aosp"); }
    @Test public void sharedAxis() throws Exception { run("sharedAxis"); }
    @Test public void sharedAxisTuned() throws Exception { run("sharedAxisTuned"); }
    @Test public void slideFade() throws Exception { run("slideFade"); }
}

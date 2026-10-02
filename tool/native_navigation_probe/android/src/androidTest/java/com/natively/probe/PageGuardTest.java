package com.natively.probe;

import android.content.Intent;
import android.os.SystemClock;
import android.view.*;
import android.widget.EditText;
import org.junit.Test;
import static org.junit.Assert.*;

/** Device input only: no dispatcher injection or custom transition motion. */
public class PageGuardTest extends ModalCapabilityTest {
    ProbeActivity activity;
    PageGuardProbe probe;
    void open() throws Exception {
        activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        instrumentation.runOnMainSync(() -> { probe = new PageGuardProbe(activity); activity.pageGuard = probe; });
        for (int i = 0; i < 3; i++) { final int page = i; instrumentation.runOnMainSync(() -> probe.push(page)); frames(40); }
        assertEquals(2, activity.getSupportFragmentManager().getBackStackEntryCount());
        assertFalse(probe.guarded());
    }
    void edge(boolean cancel, String capture) throws Exception {
        View decor = activity.getWindow().getDecorView();
        float w = decor.getWidth(), y = decor.getHeight() / 2f;
        long down = SystemClock.uptimeMillis(); motion(down, MotionEvent.ACTION_DOWN, 1, y);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, w * .045f * i, y); frames(1); }
        if (capture != null) screenshot(capture);
        if (cancel) for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, w * .045f * i), y); frames(1); }
        motion(down, MotionEvent.ACTION_UP, cancel ? 1 : w * .54f, y); frames(45);
    }
    void button() throws Exception { instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK); frames(45); }
    void count(int expected) { assertEquals(expected, activity.getSupportFragmentManager().getBackStackEntryCount()); }
    void finish() { instrumentation.runOnMainSync(activity::finish); }
    @Test public void predictiveCommitRepeatAckAndCancel() throws Exception {
        open(); try {
            View original = activity.getSupportFragmentManager().findFragmentByTag("guard-page-2").requireView();
            edge(true, "page-guard-first-cancel-progress");
            count(2); assertEquals(1, probe.cancellations); assertEquals(0, probe.settlements);
            assertFalse(probe.guarded()); assertEquals(0, probe.registrations);
            assertSame(original, activity.getSupportFragmentManager().findFragmentByTag("guard-page-2").requireView());
            edge(false, "page-guard-first-commit-progress");
            count(1); assertEquals(1, probe.settlements); assertTrue(probe.guarded());
            assertTrue(probe.progresses > 0); assertNull(activity.getSupportFragmentManager().findFragmentByTag("guard-page-2"));
            int starts = probe.starts, progresses = probe.progresses;
            for (int i = 0; i < 3; i++) edge(false, i == 0 ? "page-guard-blocked-progress" : null);
            edge(true, null);
            count(1); assertEquals(3, probe.consumed); assertEquals(1, probe.guardCancels);
            assertEquals(starts, probe.starts); assertEquals(progresses, probe.progresses);
            assertEquals(1, probe.settlements);
            instrumentation.runOnMainSync(probe::acknowledge);
            assertFalse(probe.guarded()); assertEquals(1, probe.removals);
            edge(false, "page-guard-after-ack-progress");
            count(0); assertEquals(2, probe.settlements); assertTrue(probe.starts > starts);
            instrumentation.runOnMainSync(probe::acknowledge); assertFalse(probe.guarded());
        } finally { finish(); }
    }
    @Test public void ordinaryBackAndCleanup() throws Exception {
        open(); try {
            button(); count(1); assertEquals(1, probe.settlements); assertTrue(probe.guarded());
            button(); button(); count(1); assertEquals(2, probe.consumed); assertEquals(1, probe.settlements);
            instrumentation.runOnMainSync(probe::acknowledge); assertFalse(probe.guarded());
            button(); count(0); assertEquals(2, probe.settlements);
            instrumentation.runOnMainSync(probe::fail); assertFalse(probe.guarded());
            assertEquals(2, probe.removals);
        } finally { finish(); }
    }
    @Test public void acknowledgementDuringConsumedGesture() throws Exception {
        acknowledgementDuringGesture(false);
    }
    @Test public void acknowledgementDuringCancelledGesture() throws Exception {
        acknowledgementDuringGesture(true);
    }
    void acknowledgementDuringGesture(boolean cancel) throws Exception {
        open(); try {
            button(); count(1); assertTrue(probe.guarded());
            View decor = activity.getWindow().getDecorView();
            float w = decor.getWidth(), y = decor.getHeight() / 2f;
            long down = SystemClock.uptimeMillis(); motion(down, MotionEvent.ACTION_DOWN, 1, y);
            for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, w * .045f * i, y); frames(1); }
            assertTrue(probe.guardStarts > 0);
            instrumentation.runOnMainSync(probe::acknowledge);
            assertTrue("Active guarded interaction survives acknowledgement", probe.guarded());
            assertEquals(0, probe.removals);
            if (cancel) for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, w * .045f * i), y); frames(1); }
            motion(down, MotionEvent.ACTION_UP, cancel ? 1 : w * .54f, y); frames(45);
            assertFalse(probe.guarded()); assertEquals(1, probe.removals);
            assertEquals(cancel ? 0 : 1, probe.consumed);
            assertEquals(cancel ? 1 : 0, probe.guardCancels);
            assertEquals("An input begun while guarded must not become a new page pop", 1,
                activity.getSupportFragmentManager().getBackStackEntryCount());
            assertEquals(1, probe.settlements);
            edge(false, null); count(0); assertEquals(2, probe.settlements);
        } finally { finish(); }
    }
    @Test public void imePriorityWhileGuarded() throws Exception {
        open(); try {
            button(); count(1); assertTrue(probe.guarded());
            EditText editor = (EditText) activity.getSupportFragmentManager().findFragmentByTag("guard-page-1").requireView();
            instrumentation.runOnMainSync(() -> {
                editor.setShowSoftInputOnFocus(true); editor.requestFocus();
                ((android.view.inputmethod.InputMethodManager) activity.getSystemService("input_method")).showSoftInput(editor, 0);
            });
            frames(60); assertTrue(editor.getRootWindowInsets().isVisible(WindowInsets.Type.ime()));
            button(); assertFalse(editor.getRootWindowInsets().isVisible(WindowInsets.Type.ime()));
            count(1); assertEquals(0, probe.consumed); assertEquals(1, probe.settlements);
            button(); count(1); assertEquals(1, probe.consumed);
            instrumentation.runOnMainSync(probe::acknowledge); button(); count(0);
        } finally { finish(); }
    }
    @Test public void sessionResetAndDestruction() throws Exception {
        open();
        button(); assertTrue(probe.guarded());
        instrumentation.runOnMainSync(() -> probe.close("session-reset"));
        assertFalse(probe.guarded()); assertEquals(1, probe.removals);
        button(); count(0); assertEquals(0, probe.consumed); assertEquals(1, probe.settlements);
        finish(); frames(10); assertEquals(1, probe.removals);
        open(); button(); assertTrue(probe.guarded()); finish();
        assertTrue("Activity destruction callback", activity.destroyed.await(10, java.util.concurrent.TimeUnit.SECONDS));
        assertFalse(probe.guarded()); assertEquals(1, probe.removals); assertTrue(probe.closed);
    }
}

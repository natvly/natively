package com.natively.probe;

import android.app.Instrumentation;
import android.content.Intent;
import android.graphics.Bitmap;
import android.os.SystemClock;
import android.view.Choreographer;
import android.view.InputDevice;
import android.view.MotionEvent;
import android.view.View;
import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import java.io.File;
import java.io.FileOutputStream;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import static org.junit.Assert.*;

/** Real window/system-back probes; coordinated cases use the approved single owner. */
public class ModalCapabilityTest {
    final Instrumentation instrumentation = InstrumentationRegistry.getInstrumentation();
    void frames(int count) throws Exception {
        CountDownLatch latch = new CountDownLatch(1);
        instrumentation.runOnMainSync(() -> Choreographer.getInstance().postFrameCallback(new Choreographer.FrameCallback() {
            int left = count;
            public void doFrame(long time) {
                if (--left == 0) latch.countDown();
                else Choreographer.getInstance().postFrameCallback(this);
            }
        }));
        assertTrue("Frame boundary timeout", latch.await(10, TimeUnit.SECONDS));
    }
    void motion(long down, int action, float x, float y) {
        MotionEvent event = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0);
        event.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        assertTrue(instrumentation.getUiAutomation().injectInputEvent(event, true));
        event.recycle();
    }
    void screenshot(String name) throws Exception {
        Bitmap bitmap = instrumentation.getUiAutomation().takeScreenshot();
        assertNotNull(bitmap);
        File path = new File(instrumentation.getTargetContext().getExternalFilesDir(null), name + ".png");
        try (FileOutputStream out = new FileOutputStream(path)) { bitmap.compress(Bitmap.CompressFormat.PNG, 100, out); }
        bitmap.recycle();
    }
    @Test public void realFragmentModalPredictiveBack() throws Exception {
        Intent intent = new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(intent);
        instrumentation.runOnMainSync(activity::showFragmentModal);
        frames(45);
        assertTrue(activity.fragmentMeasured);
        View view = activity.fragmentModal.requireView();
        int width = view.getRootView().getWidth(), height = view.getRootView().getHeight();
        screenshot("fragment-before");
        long down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        frames(3);
        screenshot("fragment-progress");
        assertTrue("Native predictive start", activity.starts > 0);
        assertTrue("Native predictive progress", activity.progresses > 0);
        instrumentation.runOnMainSync(() -> activity.record("fragment-held translationY=" + view.getTranslationY()));
        for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, width * .045f * i), height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, 1, height / 2);
        frames(30);
        assertEquals(1, activity.cancels);
        assertEquals(0, activity.commits);
        assertEquals(1, activity.getSupportFragmentManager().getBackStackEntryCount());
        assertSame(view, activity.fragmentModal.requireView());
        screenshot("fragment-cancelled");
        down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, width * .54f, height / 2);
        frames(45);
        assertEquals(1, activity.commits);
        assertEquals(0, activity.getSupportFragmentManager().getBackStackEntryCount());
        screenshot("fragment-committed");
        instrumentation.runOnMainSync(activity::finish);
    }
    @Test public void fragmentModalOrdinaryBack() throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        try {
            instrumentation.runOnMainSync(activity::showFragmentModal);
            frames(45);
            assertTrue(activity.fragmentMeasured);
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK);
            frames(45);
            assertEquals(1, activity.commits);
            assertEquals(0, activity.getSupportFragmentManager().getBackStackEntryCount());
        } finally { instrumentation.runOnMainSync(activity::finish); }
    }
    @Test public void realMaterialSheetBackObservation() throws Exception {
        Intent intent = new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(intent);
        instrumentation.runOnMainSync(activity::showSheet);
        frames(45);
        assertTrue(activity.sheet.measured);
        View view = activity.sheet.content;
        int width = view.getRootView().getWidth(), height = view.getRootView().getHeight();
        screenshot("sheet-before");
        long down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        frames(3);
        screenshot("sheet-progress");

        instrumentation.runOnMainSync(() -> activity.record("sheet-held callbacks states=" + activity.sheet.states + " slides=" + activity.sheet.slides + " scale=" + ((View)view.getParent()).getScaleX()));
        for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, width * .045f * i), height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, 1, height / 2);
        frames(30);
        assertTrue(activity.sheet.requireDialog().isShowing());
        assertEquals(0, activity.sheet.dismissals);
        instrumentation.runOnMainSync(() -> activity.record("sheet-cancelled callbacks states=" + activity.sheet.states + " slides=" + activity.sheet.slides));
        screenshot("sheet-cancelled");
        down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, width * .54f, height / 2);
        frames(45);
        assertEquals(1, activity.sheet.dismissals);
        screenshot("sheet-committed");
        instrumentation.runOnMainSync(activity::finish);
    }
    @Test public void coordinatedSheetOrdinaryBack() throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        instrumentation.runOnMainSync(activity::showCoordinatedSheet);
        frames(30);
        instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK);
        frames(45);
        // Android 16 may synthesize a start for a button/key back sequence.
        // The platform owns that choice; only one invocation/dismissal is required.
        assertTrue(activity.sheet.backStarts <= 1);
        assertEquals(1, activity.sheet.backInvocations);
        assertEquals(1, activity.sheet.dismissals);
        instrumentation.runOnMainSync(activity::finish);
    }
    @Test public void stockSheetOutsideDismisses() throws Exception { outsideDismisses(false); }
    @Test public void coordinatedSheetOutsideDismisses() throws Exception { outsideDismisses(true); }
    private void outsideDismisses(boolean coordinated) throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        try {
            instrumentation.runOnMainSync(() -> {
                if (coordinated) activity.showCoordinatedSheet(); else activity.showSheet();
            });
            frames(45);
            int[] location = new int[2];
            instrumentation.runOnMainSync(() -> activity.sheet.content.getLocationOnScreen(location));
            View decor = activity.sheet.content.getRootView();
            int top = decor.getRootWindowInsets().getInsets(android.view.WindowInsets.Type.systemBars()).top;
            assertTrue("A real outside area must exist above the sheet", location[1] > top + 100);
            float x = decor.getWidth() / 2f, y = (top + location[1]) / 2f;
            long down = SystemClock.uptimeMillis();
            motion(down, MotionEvent.ACTION_DOWN, x, y);
            motion(down, MotionEvent.ACTION_UP, x, y);
            frames(45);
            instrumentation.runOnMainSync(() -> activity.record("outside-tap coordinated=" + coordinated
                + " dismissals=" + activity.sheet.dismissals + " backInvocations=" + activity.sheet.backInvocations));
            assertEquals("A native outside tap must dismiss exactly once", 1, activity.sheet.dismissals);
            assertEquals(0, activity.sheet.backInvocations);
        } finally { instrumentation.runOnMainSync(activity::finish); }
    }
    @Test public void coordinatedSheetAccessibilityDismiss() throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        instrumentation.runOnMainSync(activity::showCoordinatedSheet);
        frames(30);
        instrumentation.runOnMainSync(() -> {
            View sheet = (View) activity.sheet.content.getParent();
            assertTrue("Public Material accessibility dismiss remains available", sheet.performAccessibilityAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_DISMISS, null));
        });
        frames(45);
        assertEquals(1, activity.sheet.dismissals);
        assertEquals(0, activity.sheet.backInvocations);
        instrumentation.runOnMainSync(activity::finish);
    }
    @Test public void coordinatedSheetImeHasPriority() throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        try {
            instrumentation.runOnMainSync(activity::showEditingSheet);
            frames(30);
            android.widget.EditText editor = (android.widget.EditText) activity.sheet.content;
            instrumentation.runOnMainSync(() -> {
                editor.requestFocus();
                editor.setSelection(2, 5);
                ((android.view.inputmethod.InputMethodManager) activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE))
                    .showSoftInput(editor, android.view.inputmethod.InputMethodManager.SHOW_IMPLICIT);
            });
            frames(60);
            assertTrue("Real IME shown", editor.getRootWindowInsets().isVisible(android.view.WindowInsets.Type.ime()));
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK);
            frames(45);
            assertFalse("IME receives first back", editor.getRootWindowInsets().isVisible(android.view.WindowInsets.Type.ime()));
            assertEquals(0, activity.sheet.backInvocations);
            assertEquals(0, activity.sheet.dismissals);
            assertTrue(editor.hasFocus());
            assertEquals(2, editor.getSelectionStart());
            assertEquals(5, editor.getSelectionEnd());
            int width = editor.getRootView().getWidth(), height = editor.getRootView().getHeight();
            long down = SystemClock.uptimeMillis();
            motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
            for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
            for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, width * .045f * i), height / 2); frames(1); }
            motion(down, MotionEvent.ACTION_UP, 1, height / 2);
            frames(30);
            assertEquals(1, activity.sheet.backCancels);
            assertEquals(0, activity.sheet.backInvocations);
            assertEquals(0, activity.sheet.dismissals);
            assertSame(editor, activity.sheet.content);
            assertTrue(editor.hasFocus());
            assertEquals(2, editor.getSelectionStart());
            assertEquals(5, editor.getSelectionEnd());
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK);
            frames(45);
            assertEquals(1, activity.sheet.backInvocations);
            assertEquals(1, activity.sheet.dismissals);
        } finally { instrumentation.runOnMainSync(activity::finish); }
    }
    @Test public void coordinatedSheetNativeDragDismisses() throws Exception {
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        try {
            instrumentation.runOnMainSync(activity::showCoordinatedSheet);
            frames(30);
            View content = activity.sheet.content;
            int[] location = new int[2];
            instrumentation.runOnMainSync(() -> content.getLocationOnScreen(location));
            float x = location[0] + content.getWidth() / 2f;
            float start = location[1] + 50;
            float end = content.getRootView().getHeight() - 100;
            assertTrue(end > start);
            long down = SystemClock.uptimeMillis();
            motion(down, MotionEvent.ACTION_DOWN, x, start);
            for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, x, start + (end - start) * i / 12); frames(1); }
            motion(down, MotionEvent.ACTION_UP, x, end);
            frames(60);
            assertEquals(1, activity.sheet.dismissals);
            assertEquals(0, activity.sheet.backInvocations);
        } finally { instrumentation.runOnMainSync(activity::finish); }
    }
    @Test public void realCoordinatedMaterialSheetBack() throws Exception {
        Intent intent = new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(intent);
        instrumentation.runOnMainSync(activity::showCoordinatedSheet);
        frames(45);
        assertTrue(activity.sheet.measured);
        View view = activity.sheet.content;
        int width = view.getRootView().getWidth(), height = view.getRootView().getHeight();
        screenshot("sheet-before");
        long down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        frames(3);
        screenshot("sheet-progress");

        instrumentation.runOnMainSync(() -> activity.record("sheet-held callbacks states=" + activity.sheet.states + " slides=" + activity.sheet.slides + " scale=" + ((View)view.getParent()).getScaleX()));
        for (int i = 11; i >= 0; i--) { motion(down, MotionEvent.ACTION_MOVE, Math.max(1, width * .045f * i), height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, 1, height / 2);
        frames(30);
        assertTrue(activity.sheet.requireDialog().isShowing());
        assertEquals(0, activity.sheet.dismissals);
        assertEquals(1, activity.sheet.backStarts);
        assertTrue(activity.sheet.backProgresses > 0);
        assertEquals(1, activity.sheet.backCancels);
        assertEquals(0, activity.sheet.backInvocations);
        instrumentation.runOnMainSync(() -> activity.record("sheet-cancelled callbacks states=" + activity.sheet.states + " slides=" + activity.sheet.slides));
        screenshot("sheet-cancelled");
        down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) { motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2); frames(1); }
        motion(down, MotionEvent.ACTION_UP, width * .54f, height / 2);
        frames(45);
        assertEquals(1, activity.sheet.dismissals);
        assertEquals(2, activity.sheet.backStarts);
        assertEquals(1, activity.sheet.backInvocations);
        assertEquals(1, activity.sheet.backCancels);
        screenshot("sheet-committed");
        instrumentation.runOnMainSync(activity::finish);
    }
    @Test public void realFullScreenDialogBackCharacterization() throws Exception {
        Intent intent = new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        ProbeActivity activity = (ProbeActivity) instrumentation.startActivitySync(intent);
        instrumentation.runOnMainSync(activity::showModal);
        frames(30); // Sample completed native entry across frames; not a readiness/measurement gate.
        ProbeActivity.Modal modal = activity.modal;
        assertTrue(modal.measuredBeforeDraw);
        screenshot("modal-before");
        int width = modal.content.getRootView().getWidth();
        int height = modal.content.getRootView().getHeight();
        long down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) {
            motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2);
            frames(1);
        }
        frames(3);
        screenshot("modal-progress");
        instrumentation.runOnMainSync(() -> activity.record("progress content=" + modal.content.getWidth() + "x" + modal.content.getHeight() + " scale=" + modal.content.getScaleX() + "," + modal.content.getScaleY() + " translation=" + modal.content.getTranslationX() + "," + modal.content.getTranslationY() + " dismissals=" + modal.dismissals));
        for (int i = 11; i >= 0; i--) {
            motion(down, MotionEvent.ACTION_MOVE, Math.max(1, width * .045f * i), height / 2);
            frames(1);
        }
        motion(down, MotionEvent.ACTION_UP, 1, height / 2);
        frames(20);
        assertTrue("Cancelled system gesture must retain dialog", modal.requireDialog().isShowing());
        assertEquals(0, modal.dismissals);
        screenshot("modal-cancelled");
        down = SystemClock.uptimeMillis();
        motion(down, MotionEvent.ACTION_DOWN, 1, height / 2);
        for (int i = 1; i <= 12; i++) {
            motion(down, MotionEvent.ACTION_MOVE, width * .045f * i, height / 2);
            frames(1);
        }
        motion(down, MotionEvent.ACTION_UP, width * .54f, height / 2);
        frames(30);
        assertEquals("Genuine system back dismisses once", 1, modal.dismissals);
        assertEquals(1, modal.cancellations);
        screenshot("modal-committed");
        instrumentation.runOnMainSync(activity::finish);
    }
}

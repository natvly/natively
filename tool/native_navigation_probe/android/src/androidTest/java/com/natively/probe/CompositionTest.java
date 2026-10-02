package com.natively.probe;

import android.content.Intent;
import android.os.SystemClock;
import android.view.*;
import android.widget.EditText;
import com.google.android.material.bottomsheet.BottomSheetBehavior;
import org.junit.Test;
import static org.junit.Assert.*;

/** Physical input and public terminal-state observations, never inferred transforms. */
public class CompositionTest extends ModalCapabilityTest {
    ProbeActivity activity;
    ComposedSheet sheet;
    int underlyingClicks;
    void open() throws Exception {
        activity = (ProbeActivity) instrumentation.startActivitySync(new Intent(instrumentation.getTargetContext(), ProbeActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        instrumentation.runOnMainSync(() -> { activity.findViewById(activity.fragmentContainerId).setOnClickListener(v -> underlyingClicks++); sheet = new ComposedSheet(); sheet.showNow(activity.getSupportFragmentManager(), "composed"); });
        frames(45);
        assertEquals(1, sheet.registrations);
        assertEquals(0, sheet.unregistrations);
        assertFalse(sheet.requireDialog() instanceof com.google.android.material.bottomsheet.BottomSheetDialog);
    }
    void finish() { instrumentation.runOnMainSync(activity::finish); }
    void settled() {
        assertEquals(1, sheet.settlements);
        assertEquals(1, sheet.dismissals);
        assertFalse(sheet.prematureDismissal);
        assertEquals(BottomSheetBehavior.STATE_HIDDEN, sheet.behavior.getState());
        assertEquals(1, sheet.unregistrations);
    }
    void tap(float x, float y) { long t=SystemClock.uptimeMillis(); motion(t, MotionEvent.ACTION_DOWN,x,y); motion(t,MotionEvent.ACTION_UP,x,y); }
    void edge(boolean cancel) throws Exception {
        float w=sheet.sheetView.getRootView().getWidth(), y=sheet.sheetView.getRootView().getHeight()/2f;
        long t=SystemClock.uptimeMillis(); motion(t,0,1,y);
        for(int i=1;i<=12;i++){motion(t,2,w*.045f*i,y);frames(1);}
        if(cancel) for(int i=11;i>=0;i--){motion(t,2,Math.max(1,w*.045f*i),y);frames(1);}
        motion(t,1,cancel?1:w*.54f,y);frames(45);
    }
    @Test public void compositionOutsideAndInside() throws Exception {
        open();
        try {
            int[] location=new int[2]; sheet.sheetView.getLocationOnScreen(location);
            // Disable only the fixture editor so a blank sheet tap cannot summon the IME.
            instrumentation.runOnMainSync(() -> sheet.content.setEnabled(false));
            tap(sheet.sheetView.getWidth()/2f, location[1]+50); frames(10);
            assertEquals(0,sheet.outsideRequests); assertEquals(0,sheet.dismissals);
            assertTrue("Public Material accessibility dismissal", sheet.sheetView.createAccessibilityNodeInfo().getActionList().contains(android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction.ACTION_DISMISS));
            android.view.accessibility.AccessibilityNodeInfo active=instrumentation.getUiAutomation().getRootInActiveWindow();
            assertNotNull(active);
            assertEquals(sheet.scrim.createAccessibilityNodeInfo().getWindowId(), active.getWindowId());
            assertNotEquals(activity.getWindow().getDecorView().createAccessibilityNodeInfo().getWindowId(),active.getWindowId());
            tap(sheet.sheetView.getWidth()/2f, location[1]/2f); frames(45);
            assertEquals(1,sheet.outsideRequests); assertEquals(0,sheet.invocations); settled();
            assertTrue(sheet.observedAttachedSettling); assertEquals(0, underlyingClicks);
        } finally {finish();}
    }
    @Test public void compositionAccessibility() throws Exception {
        open();try {
            instrumentation.runOnMainSync(() -> assertTrue(sheet.sheetView.performAccessibilityAction(android.view.accessibility.AccessibilityNodeInfo.ACTION_DISMISS,null)));
            frames(45); settled(); assertEquals(0,sheet.outsideRequests); assertEquals(0,sheet.invocations);
        } finally {finish();}
    }
    @Test public void compositionDrag() throws Exception {
        open();try {
            int[] p=new int[2];sheet.sheetView.getLocationOnScreen(p);
            float x=sheet.sheetView.getWidth()/2f,y=p[1]+50,end=sheet.sheetView.getRootView().getHeight()-100;
            long t=SystemClock.uptimeMillis();motion(t,0,x,y);
            for(int i=1;i<=12;i++){motion(t,2,x,y+(end-y)*i/12);frames(1);}
            motion(t,1,x,end);frames(45);settled();assertEquals(0,sheet.invocations);
        } finally {finish();}
    }
    @Test public void compositionPredictiveAndIme() throws Exception {
        open();try {
            EditText editor=(EditText)sheet.content;
            instrumentation.runOnMainSync(() -> {editor.requestFocus();editor.setSelection(2,5);((android.view.inputmethod.InputMethodManager)activity.getSystemService("input_method")).showSoftInput(editor,0);});
            frames(60);assertTrue(editor.getRootWindowInsets().isVisible(WindowInsets.Type.ime()));
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK);frames(45);
            assertFalse(editor.getRootWindowInsets().isVisible(WindowInsets.Type.ime()));assertEquals(0,sheet.invocations);
            View original=sheet.sheetView;android.app.Dialog dialog=sheet.requireDialog();edge(true);
            assertEquals(1,sheet.starts);assertTrue(sheet.progresses>0);assertEquals(1,sheet.cancellations);
            assertSame(original,sheet.sheetView);assertSame(editor,sheet.content);assertSame(dialog,sheet.requireDialog());
            assertTrue(editor.hasFocus());assertEquals(2,editor.getSelectionStart());assertEquals(5,editor.getSelectionEnd());assertEquals(0,sheet.settlements);
            edge(false);settled();assertEquals(1,sheet.invocations);
        } finally {finish();}
    }
    @Test public void compositionRotationOrdinaryBack() throws Exception {
        open();try {
            assertTrue(instrumentation.getUiAutomation().setRotation(1));frames(45);
            assertTrue(sheet.sheetView.getRootView().getWidth()>sheet.sheetView.getRootView().getHeight());
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK);frames(45);settled();assertEquals(1,sheet.invocations);
        } finally {instrumentation.getUiAutomation().setRotation(-2);finish();}
    }
}

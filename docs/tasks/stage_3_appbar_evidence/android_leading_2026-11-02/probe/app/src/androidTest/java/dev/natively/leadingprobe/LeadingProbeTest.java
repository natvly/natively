package dev.natively.leadingprobe;

import android.content.Context;
import android.content.Intent;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.Rect;
import android.os.SystemClock;
import androidx.test.platform.app.InstrumentationRegistry;
import android.app.Instrumentation;
import org.junit.Test;
import org.junit.Before;
import org.junit.After;
import org.junit.runner.RunWith;
import androidx.test.runner.AndroidJUnit4;
import static org.junit.Assert.*;
import android.util.Log;
import android.view.MotionEvent;
import android.view.View;
import java.io.File;
import java.io.FileOutputStream;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

@RunWith(AndroidJUnit4.class)
public final class LeadingProbeTest {
    private Instrumentation getInstrumentation() { return InstrumentationRegistry.getInstrumentation(); }
    private LeadingActivity activity;

    @Before public void setUp() throws Exception {
        Intent intent = new Intent(getInstrumentation().getTargetContext(), LeadingActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        activity = (LeadingActivity) getInstrumentation().startActivitySync(intent);
        frame();
    }

    @After public void tearDown() throws Exception {
        getInstrumentation().runOnMainSync(() -> activity.finish());
    }

    private void frame() throws Exception {
        CountDownLatch latch = new CountDownLatch(1);
        getInstrumentation().runOnMainSync(() -> activity.content.postOnAnimation(
            () -> activity.content.postOnAnimation(latch::countDown)));
        assertTrue("two frame callbacks", latch.await(10, TimeUnit.SECONDS));
        getInstrumentation().waitForIdleSync();
    }

    private void show(int size, boolean rtl, int variant, float scale, boolean dark, boolean center) throws Exception {
        getInstrumentation().runOnMainSync(() -> activity.show(size, rtl, variant, scale, dark, center));
        frame();
    }

    private void capture(String name) throws Exception {
        Bitmap image = getInstrumentation().getUiAutomation().takeScreenshot();
        File file = new File(activity.getExternalFilesDir(null), name + ".png");
        try (FileOutputStream output = new FileOutputStream(file)) {
            image.compress(Bitmap.CompressFormat.PNG, 100, output);
        }
    }

    private void checkOrder(LeadingActivity.Panel panel) {
        Rect leading = LeadingActivity.Panel.rect(panel.leading);
        Rect toolbar = LeadingActivity.Panel.rect(panel.toolbar);
        assertTrue("leading visible: " + panel.bounds(), leading.width() > 0 && leading.height() > 0);
        assertTrue("toolbar visible: " + panel.bounds(), toolbar.width() > 0);
        assertTrue("native row places leading before the toolbar: " + panel.bounds(),
            panel.rtl ? leading.left >= toolbar.right : leading.right <= toolbar.left);
        assertEquals("no horizontal clipping", panel.leading.getWidth(), leading.width());
    }

    @Test public void testDetachedNativeComposition() throws Exception {
        // This is an independent candidate feasibility test, not Natively regression coverage.
        getInstrumentation().runOnMainSync(() -> {
            for (int size = 0; size < 3; size++) {
                for (boolean rtl : new boolean[] {false, true}) {
                    for (int width : new int[] {320, 600}) {
                        for (int variant : new int[] {0, 5}) {
                            Context context = new android.view.ContextThemeWrapper(activity,
                                com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar);
                            LeadingActivity.Panel panel = new LeadingActivity.Panel(context, true, size, rtl, variant, false);
                            float density = context.getResources().getDisplayMetrics().density;
                            panel.measure(View.MeasureSpec.makeMeasureSpec(Math.round(width * density), View.MeasureSpec.EXACTLY),
                                View.MeasureSpec.makeMeasureSpec(Math.round(400 * density), View.MeasureSpec.EXACTLY));
                            panel.layout(0, 0, panel.getMeasuredWidth(), panel.getMeasuredHeight());
                            assertTrue("nonzero leading", panel.leading.getMeasuredWidth() > 0);
                            assertTrue("native allocation retains toolbar width", panel.toolbar.getMeasuredWidth() > 0);
                            assertTrue("nonoverlapping siblings", rtl
                                ? panel.toolbar.getRight() <= panel.leading.getLeft()
                                : panel.leading.getRight() <= panel.toolbar.getLeft());
                            Log.i("LeadingProbe", "DETACHED size=" + size + " rtl=" + rtl
                                + " widthDp=" + width + " variant=" + variant
                                + " leading=" + panel.leading.getLeft() + ":" + panel.leading.getRight()
                                + " toolbar=" + panel.toolbar.getLeft() + ":" + panel.toolbar.getRight()
                                + " height=" + panel.appBar.getMeasuredHeight());
                        }
                    }
                }
            }
        });
    }

    @Test public void testMountedNativeComposition() throws Exception {
        for (int size = 0; size < 3; size++) {
            for (boolean rtl : new boolean[] {false, true}) {
                show(size, rtl, 0, 1f, false, false);
                checkOrder(activity.candidate);
                capture("size" + size + "-" + (rtl ? "rtl" : "ltr") + "-expanded");
                Log.i("LeadingProbe", "MOUNTED size=" + size + " rtl=" + rtl
                    + " existing " + activity.baseline.bounds() + " candidate " + activity.candidate.bounds());
                if (size != 0) {
                    getInstrumentation().runOnMainSync(() -> {
                        activity.baseline.appBar.setExpanded(false, false);
                        activity.candidate.appBar.setExpanded(false, false);
                    });
                    frame();
                    checkOrder(activity.candidate);
                    capture("size" + size + "-" + (rtl ? "rtl" : "ltr") + "-collapsed");
                }
            }
        }
        for (int variant = 1; variant <= 5; variant++) {
            show(2, true, variant, 1.5f, true, false);
            checkOrder(activity.candidate);
            capture("variant" + variant + "-rtl-largeText-dark");
        }
        show(0, true, 0, 1f, false, true);
        checkOrder(activity.candidate);
        capture("standard-centered-rtl");
    }

    private void tap(View target) {
        Rect rect = LeadingActivity.Panel.rect(target);
        assertFalse("hit target attached", rect.isEmpty());
        long now = SystemClock.uptimeMillis();
        getInstrumentation().sendPointerSync(MotionEvent.obtain(now, now, MotionEvent.ACTION_DOWN,
            rect.centerX(), rect.centerY(), 0));
        getInstrumentation().sendPointerSync(MotionEvent.obtain(now, now + 60, MotionEvent.ACTION_UP,
            rect.centerX(), rect.centerY(), 0));
        getInstrumentation().waitForIdleSync();
    }

    @Test public void testRetainedRowNavigationTransitions() throws Exception {
        for (int size = 0; size < 3; size++) {
            for (boolean rtl : new boolean[] {false, true}) {
                show(size, rtl, 0, 1f, false, false);
                LeadingActivity.Panel panel = activity.candidate;
                View originalToolbar = panel.toolbar;
                View originalLeading = panel.leading;
                tap(panel.leading);
                assertEquals(1, panel.leadingCalls);
                getInstrumentation().runOnMainSync(() -> {
                    panel.row.removeView(panel.leading);
                    panel.toolbar.setNavigationIcon(android.R.drawable.ic_media_previous);
                    panel.toolbar.setNavigationContentDescription("Native up");
                    panel.toolbar.setNavigationOnClickListener(view -> panel.actionCalls++);
                });
                frame();
                java.util.ArrayList<View> controls = new java.util.ArrayList<>();
                panel.toolbar.findViewsWithText(controls, "Native up", View.FIND_VIEWS_WITH_CONTENT_DESCRIPTION);
                assertEquals("one native navigation target", 1, controls.size());
                tap(controls.get(0));
                assertEquals("navigation target receives input", 1, panel.actionCalls);
                getInstrumentation().runOnMainSync(() -> {
                    panel.toolbar.setNavigationIcon(null);
                    panel.toolbar.setNavigationOnClickListener(null);
                });
                frame();
                assertEquals("no leading gives full row to Toolbar", panel.row.getWidth(), panel.toolbar.getWidth());
                getInstrumentation().runOnMainSync(() -> panel.row.addView(panel.leading, 0,
                    new android.widget.LinearLayout.LayoutParams(-2, -2)));
                frame();
                checkOrder(panel);
                assertSame("Toolbar retained across representations", originalToolbar, panel.toolbar);
                assertSame("configured leading retained", originalLeading, panel.leading);
                tap(panel.leading);
                assertEquals(2, panel.leadingCalls);
                assertEquals("custom leading never acquires navigation callback", 1, panel.actionCalls);
                Log.i("LeadingProbe", "TRANSITIONS size=" + size + " rtl=" + rtl + " passed");
            }
        }
    }

    @Test public void testInputAndNativeCollapse() throws Exception {
        show(2, true, 0, 1f, false, false);
        tap(activity.candidate.leading);
        assertEquals(1, activity.candidate.leadingCalls);
        assertEquals(0, activity.candidate.actionCalls);
        java.util.ArrayList<View> actions = new java.util.ArrayList<>();
        activity.candidate.toolbar.findViewsWithText(actions, "Camera",
            View.FIND_VIEWS_WITH_TEXT | View.FIND_VIEWS_WITH_CONTENT_DESCRIPTION);
        View action = actions.isEmpty() ? null : actions.get(0);
        assertNotNull("MDC action accessible by label", action);
        tap(action);
        assertEquals(1, activity.candidate.leadingCalls);
        assertEquals(1, activity.candidate.actionCalls);
        getInstrumentation().runOnMainSync(() -> {
            activity.candidate.appBar.addOnOffsetChangedListener(
                (com.google.android.material.appbar.AppBarLayout.OnOffsetChangedListener) (bar, offset) ->
                    Log.i("LeadingProbe", "MOTION offset=" + offset + " " + activity.candidate.bounds()));
            activity.candidate.appBar.setExpanded(false, true);
        });
        // Wait for native layout's settled offset using its public offset callback.
        CountDownLatch settled = new CountDownLatch(1);
        getInstrumentation().runOnMainSync(() -> activity.candidate.appBar.addOnOffsetChangedListener(
            (com.google.android.material.appbar.AppBarLayout.OnOffsetChangedListener) (bar, offset) -> {
                if (-offset == bar.getTotalScrollRange()) settled.countDown();
            }));
        assertTrue("native collapse settled", settled.await(10, TimeUnit.SECONDS));
        frame();
        checkOrder(activity.candidate);
        tap(activity.candidate.leading);
        assertEquals(2, activity.candidate.leadingCalls);
        assertEquals(1, activity.candidate.actionCalls);
        capture("input-collapsed-rtl");
        Log.i("LeadingProbe", "INPUT leading=" + activity.candidate.leadingCalls
            + " action=" + activity.candidate.actionCalls + " " + activity.candidate.bounds());
    }
}

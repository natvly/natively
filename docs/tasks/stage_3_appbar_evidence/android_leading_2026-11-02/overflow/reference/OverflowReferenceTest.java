package dev.natively.leadingprobe;

import android.content.Intent;
import android.graphics.Rect;
import android.os.SystemClock;
import android.view.View;
import android.view.ViewGroup;
import android.view.MotionEvent;
import android.view.inspector.WindowInspector;
import android.widget.TextView;
import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import static org.junit.Assert.*;
import java.util.ArrayList;
import java.util.List;

public final class OverflowReferenceTest {
    final android.app.Instrumentation input = InstrumentationRegistry.getInstrumentation();
    OverflowActivity activity;
    List<View> all(View root) {
        List<View> views = new ArrayList<>(); views.add(root);
        if (root instanceof ViewGroup) for (int i=0;i<((ViewGroup)root).getChildCount();i++) views.addAll(all(((ViewGroup)root).getChildAt(i)));
        return views;
    }
    TextView label(String text) {
        for (View root : WindowInspector.getGlobalWindowViews()) for (View view : all(root))
            if (view instanceof TextView && view.isShown() && ((TextView)view).getText().toString().equals(text)
                && !(view instanceof android.widget.Button)) return (TextView)view;
        return null;
    }
    void await(String name, java.util.function.BooleanSupplier condition) throws Exception {
        long until=SystemClock.uptimeMillis()+10000; boolean[] result={false};
        do { input.runOnMainSync(() -> result[0]=condition.getAsBoolean()); if(result[0])break; SystemClock.sleep(30); } while(SystemClock.uptimeMillis()<until);
        assertTrue(name,result[0]); input.waitForIdleSync();
    }
    void capture(String name) throws Exception {
        input.getUiAutomation().waitForIdle(300,5000);
        List<View> roots = new ArrayList<>();
        input.runOnMainSync(() -> {
            for (View root : WindowInspector.getGlobalWindowViews())
                if(root.isShown() && root.isAttachedToWindow() && root.isHardwareAccelerated()) roots.add(root);
        });
        java.util.concurrent.CountDownLatch frames = new java.util.concurrent.CountDownLatch(roots.size());
        input.runOnMainSync(() -> {
            for(View root : roots) {
                root.getViewTreeObserver().registerFrameCommitCallback(frames::countDown);
                root.invalidate();
            }
        });
        assertTrue("capture frame committed",frames.await(5,java.util.concurrent.TimeUnit.SECONDS));
        android.graphics.Bitmap image=input.getUiAutomation().takeScreenshot();
        try(java.io.FileOutputStream out=new java.io.FileOutputStream(new java.io.File(activity.getExternalFilesDir(null),name+".png"))) {image.compress(android.graphics.Bitmap.CompressFormat.PNG,100,out);}image.recycle();
    }
    void open() throws Exception {input.runOnMainSync(() -> activity.toolbar.showOverflowMenu());await("popup fully visible",()->{ TextView item=label("Save"); Rect bounds=new Rect(); return item!=null && item.getGlobalVisibleRect(bounds) && bounds.width()==item.getWidth() && bounds.height()==item.getHeight(); });}
    void close() throws Exception {input.runOnMainSync(()->activity.toolbar.hideOverflowMenu());await("popup dismissed",()->label("Save")==null);}
    void log(String state) {input.runOnMainSync(()->android.util.Log.i("OverflowReference",state+" Save="+Integer.toHexString(label("Save").getCurrentTextColor())+" Disabled="+Integer.toHexString(label("Disabled").getCurrentTextColor())));}
    void tap(View view) {
        int[] screen=new int[2]; input.runOnMainSync(()->{ Rect bounds=new Rect(); assertTrue(view.getGlobalVisibleRect(bounds)); assertEquals(view.getWidth(),bounds.width()); assertEquals(view.getHeight(),bounds.height()); view.getLocationOnScreen(screen); });
        float x=screen[0]+view.getWidth()/2f, y=screen[1]+view.getHeight()/2f;
        long now=SystemClock.uptimeMillis(); input.sendPointerSync(MotionEvent.obtain(now,now,MotionEvent.ACTION_DOWN,x,y,0)); SystemClock.sleep(60); input.sendPointerSync(MotionEvent.obtain(now,SystemClock.uptimeMillis(),MotionEvent.ACTION_UP,x,y,0)); input.waitForIdleSync();
    }
    void systemTheme(boolean dark) throws Exception {
        try(android.os.ParcelFileDescriptor descriptor=input.getUiAutomation().executeShellCommand("cmd uimode night "+(dark?"yes":"no"));
            java.io.FileInputStream stream=new java.io.FileInputStream(descriptor.getFileDescriptor())) { while(stream.read()!=-1) {} }
        await("system theme delivered",()->(activity.getResources().getConfiguration().uiMode & 48)==(dark?32:16));
        input.runOnMainSync(()->activity.refresh(dark));
    }
    @Test public void nativePopupThemeAndInput() throws Exception {
        Intent intent=new Intent(input.getTargetContext(),OverflowActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK|Intent.FLAG_ACTIVITY_CLEAR_TASK);
        activity=(OverflowActivity)input.startActivitySync(intent);
        for(boolean dark:new boolean[]{false,true}) for(boolean rtl:new boolean[]{false,true}) {
            systemTheme(dark);
            input.runOnMainSync(()->activity.show(dark,rtl));open();log("cold dark="+dark+" rtl="+rtl);capture("reference-"+(dark?"dark":"light")+(rtl?"-rtl":"-ltr"));close();
        }
        systemTheme(false);
        input.runOnMainSync(()->activity.show(false,false));open();
        systemTheme(true);
        capture("reference-open-theme-change");
        input.runOnMainSync(()->android.util.Log.i("OverflowReference","settled light-to-dark popup remains="+(label("Save")!=null)));
        if(label("Save")!=null) { log("settled light-to-dark existing popup"); close(); }
        open();log("reopened dark");capture("reference-reopened-dark");close();
        systemTheme(false);open();log("reopened light");capture("reference-reopened-light");
        final View[] save={null};input.runOnMainSync(()->save[0]=label("Save"));tap(save[0]);await("Save callback once",()->activity.saveCalls==1);
        tap(activity.leading);await("leading callback once",()->activity.leadingCalls==1);
        systemTheme(true);open();systemTheme(false);
        capture("reference-system-theme-change");
        input.runOnMainSync(()->android.util.Log.i("OverflowReference","settled dark-to-light popup remains="+(label("Save")!=null)));
        if(label("Save")!=null) { log("settled dark-to-light existing popup"); close(); }
        open();log("system reopened light");close();
        input.runOnMainSync(()->activity.finish());
    }
}

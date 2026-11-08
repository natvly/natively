package dev.natively.sizingprobe;

import android.app.Activity;
import android.os.Bundle;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.content.res.ColorStateList;
import android.view.View;
import android.widget.FrameLayout;
import com.google.android.material.button.MaterialButton;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;

/** Disposable independent Material fitting evidence, not production UI. */
public final class SizingActivity extends Activity {
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        FrameLayout root = new FrameLayout(this);
        setContentView(root);
        float density = getResources().getDisplayMetrics().density;
        int target = Math.round(48 * density);
        int inset = Math.round(8 * density);
        MaterialButton button = new MaterialButton(this);
        button.setBackgroundTintList(ColorStateList.valueOf(0xff00ff00));
        button.setInsetTop(inset);
        button.setInsetBottom(inset);
        button.setInsetLeft(inset);
        button.setInsetRight(inset);
        button.setPadding(inset, inset, inset, inset);
        button.setCornerRadius(Math.round(16 * density));
        root.addView(button, new FrameLayout.LayoutParams(target, target));
        button.measure(View.MeasureSpec.makeMeasureSpec(target, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(target, View.MeasureSpec.EXACTLY));
        button.layout(0, 0, target, target);
        Bitmap image = Bitmap.createBitmap(target, target, Bitmap.Config.ARGB_8888);
        button.draw(new Canvas(image));
        int minX = target, minY = target, maxX = -1, maxY = -1;
        for (int y = 0; y < target; y++) {
            for (int x = 0; x < target; x++) {
                int color = image.getPixel(x, y);
                if ((color >>> 24) > 128 && (color & 0x00ffffff) == 0x0000ff00) {
                    minX = Math.min(minX, x); minY = Math.min(minY, y);
                    maxX = Math.max(maxX, x); maxY = Math.max(maxY, y);
                }
            }
        }
        Object original = button.getBackground();
        button.setPressed(true);
        boolean pressedInsets = button.getInsetLeft() == inset;
        button.setPressed(false);
        button.setInsetLeft(0); button.setInsetRight(0);
        button.setInsetTop(0); button.setInsetBottom(0);
        try {
            JSONObject result = new JSONObject();
            result.put("density", density);
            result.put("interaction", target / density);
            result.put("paintWidth", (maxX - minX + 1) / density);
            result.put("paintHeight", (maxY - minY + 1) / density);
            result.put("highlightPreservesInsets", pressedInsets);
            result.put("clearInsets", button.getInsetLeft() == 0 && button.getInsetTop() == 0);
            result.put("managedBackgroundRetained", original == button.getBackground());
            try (FileOutputStream out = new FileOutputStream(new File(getFilesDir(), "fit.json"))) { out.write(result.toString(2).getBytes()); }
            try (FileOutputStream out = new FileOutputStream(new File(getFilesDir(), "button.png"))) { image.compress(Bitmap.CompressFormat.PNG, 100, out); }
        } catch (Exception error) { throw new RuntimeException(error); }
    }
}

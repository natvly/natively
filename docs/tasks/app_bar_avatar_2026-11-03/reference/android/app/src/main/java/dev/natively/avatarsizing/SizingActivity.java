package dev.natively.avatarsizing;

import android.app.Activity;
import android.os.Bundle;
import android.graphics.drawable.ColorDrawable;
import android.view.Gravity;
import android.view.MenuItem;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import androidx.appcompat.widget.Toolbar;
import com.google.android.material.appbar.MaterialToolbar;
import com.google.android.material.button.MaterialButton;
import org.json.JSONArray;
import org.json.JSONObject;

/** Independent native measurement reference, with no Natively dependencies. */
public final class SizingActivity extends Activity {
    private final JSONArray samples = new JSONArray();
    private int step;
    private LinearLayout row;
    private Reservation leading;
    private Reservation title;
    private MaterialToolbar toolbar;
    private MaterialButton action;

    final class Reservation extends View {
        int preferredWidth;
        int preferredHeight;
        int offeredWidth;
        int offeredHeight;

        Reservation() { super(SizingActivity.this); }

        @Override protected void onMeasure(int width, int height) {
            offeredWidth = MeasureSpec.getSize(width);
            offeredHeight = MeasureSpec.getSize(height);
            setMeasuredDimension(resolveSize(preferredWidth, width), resolveSize(preferredHeight, height));
        }

        void preferred(int width, int height) {
            preferredWidth = dp(width);
            preferredHeight = dp(height);
            requestLayout();
        }
    }

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }

    @Override public void onCreate(Bundle saved) {
        super.onCreate(saved);
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(0, dp(32), 0, 0);
        setContentView(page);
        row = new LinearLayout(this);
        row.setGravity(Gravity.CENTER_VERTICAL);
        page.addView(row, new LinearLayout.LayoutParams(-1, dp(64)));
        leading = new Reservation();
        leading.setBackgroundColor(0xff008577);
        row.addView(leading, new LinearLayout.LayoutParams(-2, -2));
        toolbar = new MaterialToolbar(this);
        row.addView(toolbar, new LinearLayout.LayoutParams(0, -1, 1));
        title = new Reservation();
        title.setBackgroundColor(0xffff9800);
        toolbar.addView(title, new Toolbar.LayoutParams(-2, -2, Gravity.START | Gravity.CENTER_VERTICAL));
        action = new MaterialButton(this, null, com.google.android.material.R.attr.materialIconButtonFilledStyle);
        action.setContentDescription("Avatar action");
        toolbar.getMenu().add("Avatar action").setActionView(action).setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
        TextView description = new TextView(this);
        description.setText("Independent MDC sizing reference; teal leading, orange title, native action.");
        page.addView(description);
        row.postDelayed(this::sample, 600);
    }

    private void sample() {
        try {
            JSONObject result = new JSONObject();
            result.put("step", step);
            result.put("density", getResources().getDisplayMetrics().density);
            result.put("row", new JSONArray(new int[] {row.getWidth(), row.getHeight()}));
            result.put("leadingOffer", new JSONArray(new int[] {leading.offeredWidth, leading.offeredHeight}));
            result.put("leading", new JSONArray(new int[] {leading.getWidth(), leading.getHeight()}));
            result.put("titleOffer", new JSONArray(new int[] {title.offeredWidth, title.offeredHeight}));
            result.put("title", new JSONArray(new int[] {title.getWidth(), title.getHeight()}));
            result.put("button", new JSONArray(new int[] {action.getWidth(), action.getHeight()}));
            result.put("buttonInsets", new JSONArray(new int[] {action.getPaddingLeft(), action.getPaddingTop(), action.getPaddingRight(), action.getPaddingBottom()}));
            result.put("buttonMinimum", new JSONArray(new int[] {action.getMinimumWidth(), action.getMinimumHeight()}));
            samples.put(result);
            android.util.Log.i("AVATAR_REFERENCE", result.toString());
            step++;
            if (step == 1) {
                leading.preferred(32,32);
                title.preferred(320,40);
                ColorDrawable image = new ColorDrawable(0xff3f51b5);
                image.setBounds(0, 0, dp(32), dp(32));
                action.setIcon(image);
                action.setIconSize(dp(32));
            } else if (step == 3) {
                row.getLayoutParams().width = dp(260);
                row.requestLayout();
            } else if (step == 4) {
                leading.preferred(40,40);
                title.preferred(100,40);
            } else if (step == 5) {
                row.removeView(leading);
                toolbar.removeView(title);
                toolbar.setTitle("Restored");
            } else if (step == 6) {
                try (java.io.FileOutputStream file = openFileOutput("geometry.json", MODE_PRIVATE)) {
                    file.write(samples.toString(2).getBytes(java.nio.charset.StandardCharsets.UTF_8));
                }
                return;
            }
            row.postDelayed(this::sample, 600);
        } catch (Exception error) { throw new RuntimeException(error); }
    }
}

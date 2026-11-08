package dev.natively.chat.contractsprobe;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.NinePatchDrawable;
import android.os.Bundle;
import android.text.Layout;
import android.widget.LinearLayout;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;

// Independent Android controls; no Natively measurement implementation is used.
public final class ContractsActivity extends Activity {
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        setContentView(root);
        JSONArray rows = new JSONArray();
        float density = getResources().getDisplayMetrics().density;

        try {
            for (String text : new String[]{"Yes", "A longer first line\nYes", "مرحبا بكم", "Hello مرحبا 123", "Garden 🌱", "Yes\n"}) {
                for (int width : new int[]{120, 240}) {
                    for (float scale : new float[]{1f, 1.6f}) {
                        TextView label = new TextView(this);
                        label.setText(text);
                        label.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, 16 * scale * density);
                        label.setPadding(0, 0, 0, 0);
                        int widthPx = Math.round(width * density);
                        label.measure(android.view.View.MeasureSpec.makeMeasureSpec(widthPx, android.view.View.MeasureSpec.EXACTLY),
                            android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED));
                        label.layout(0, 0, widthPx, label.getMeasuredHeight());
                        Layout layout = label.getLayout();
                        JSONArray lines = new JSONArray();
                        for (int line = 0; line < layout.getLineCount(); line++) {
                            lines.put(new JSONObject()
                                .put("left", layout.getLineLeft(line) / density)
                                .put("right", layout.getLineRight(line) / density)
                                .put("top", layout.getLineTop(line) / density)
                                .put("bottom", layout.getLineBottom(line) / density)
                                .put("baseline", layout.getLineBaseline(line) / density)
                                .put("direction", layout.getParagraphDirection(line)));
                        }
                        rows.put(new JSONObject().put("text", text).put("width", width).put("scale", scale)
                            .put("height", label.getMeasuredHeight() / density).put("lines", lines));
                    }
                }
            }
            write("text.json", rows.toString(2));

            Drawable source = getDrawable(getResources().getIdentifier("stretch", "drawable", getPackageName()));
            if (!(source instanceof NinePatchDrawable)) throw new IllegalStateException("Resource did not compile as NinePatchDrawable");
            JSONArray stretches = new JSONArray();
            for (int[] size : new int[][]{{96, 40}, {240, 90}, {16, 16}}) {
                Bitmap bitmap = Bitmap.createBitmap(Math.round(size[0] * density), Math.round(size[1] * density), Bitmap.Config.ARGB_8888);
                source.setBounds(0, 0, bitmap.getWidth(), bitmap.getHeight());
                source.draw(new Canvas(bitmap));
                String name = "stretch-" + size[0] + ".png";
                try (FileOutputStream stream = new FileOutputStream(new File(getFilesDir(), name))) {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream);
                }
                stretches.put(new JSONObject().put("destination", new JSONArray(size)).put("density", density)
                    .put("file", name).put("topLeft", Integer.toHexString(bitmap.getPixel(2, 2)))
                    .put("bottomLeft", Integer.toHexString(bitmap.getPixel(2, bitmap.getHeight() - 3)))
                    .put("center", Integer.toHexString(bitmap.getPixel(bitmap.getWidth() / 2, bitmap.getHeight() / 2))));
            }
            write("stretch.json", stretches.toString(2));
            TextView complete = new TextView(this);
            complete.setText("Native comparisons complete: 24 paragraphs, three nine-patch sizes");
            root.addView(complete);
        } catch (Exception error) {
            throw new IllegalStateException(error);
        }
    }

    private void write(String name, String value) throws Exception {
        try (FileOutputStream stream = new FileOutputStream(new File(getFilesDir(), name))) {
            stream.write(value.getBytes(StandardCharsets.UTF_8));
        }
    }
}

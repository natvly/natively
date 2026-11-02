package dev.natively.leadingprobe;

import android.app.Activity;
import android.content.Context;
import android.content.res.Configuration;
import android.os.Bundle;
import android.view.MenuItem;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import com.google.android.material.appbar.AppBarLayout;
import com.google.android.material.appbar.MaterialToolbar;
import com.google.android.material.button.MaterialButton;

/** Independent MDC 1.14.0: no Natively factories, host or color projection. */
public final class OverflowActivity extends Activity {
    public MaterialToolbar toolbar;
    public MaterialButton leading;
    public TextView status;
    public LinearLayout content;
    public int leadingCalls, saveCalls;

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        ViewCompat.setOnApplyWindowInsetsListener(content, (view, insets) -> {
            androidx.core.graphics.Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
        setContentView(content);
        show(false, false);
    }

    @Override public void onConfigurationChanged(Configuration configuration) {
        super.onConfigurationChanged(configuration);
        refresh((configuration.uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES);
    }

    public Context theme(boolean dark) {
        return new android.view.ContextThemeWrapper(this, dark
            ? com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
            : com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar);
    }

    public void show(boolean dark, boolean rtl) {
        content.removeAllViews();
        Context context = theme(dark);
        AppBarLayout appBar = new AppBarLayout(context);
        content.addView(appBar, new LinearLayout.LayoutParams(-1, -2));
        LinearLayout row = new LinearLayout(context);
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setLayoutDirection(rtl ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
        appBar.addView(row, new AppBarLayout.LayoutParams(-1, -2));
        leading = new MaterialButton(context, null, androidx.appcompat.R.attr.borderlessButtonStyle);
        leading.setText("Lead");
        leading.setIconResource(android.R.drawable.ic_menu_more);
        leading.setOnClickListener(v -> { leadingCalls++; status.setText("Leading " + leadingCalls + "; Save " + saveCalls); });
        row.addView(leading, new LinearLayout.LayoutParams(-2, -2));
        toolbar = new MaterialToolbar(context);
        toolbar.setLayoutDirection(row.getLayoutDirection());
        toolbar.setTitle("Chats");
        toolbar.setSubtitle("3 unread");
        row.addView(toolbar, new LinearLayout.LayoutParams(0, -2, 1));
        toolbar.getMenu().add("Camera").setIcon(android.R.drawable.ic_menu_camera)
            .setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
        MenuItem save = toolbar.getMenu().add("Save");
        MaterialButton button = new MaterialButton(context, null, androidx.appcompat.R.attr.borderlessButtonStyle);
        button.setText("Save");
        save.setActionView(button).setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
        MenuItem disabled = toolbar.getMenu().add("Disabled");
        MaterialButton disabledButton = new MaterialButton(context, null, androidx.appcompat.R.attr.borderlessButtonStyle);
        disabledButton.setText("Disabled"); disabledButton.setEnabled(false);
        disabled.setEnabled(false).setActionView(disabledButton).setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
        toolbar.setOnMenuItemClickListener(item -> { if (item == save) saveCalls++; status.setText("Leading " + leadingCalls + "; Save " + saveCalls); return true; });
        status = new TextView(context);
        status.setText("Independent MDC: native overflow defaults");
        content.addView(status);
    }

    public void refresh(boolean dark) {
        // Supported native styles on this retained context; no copied colors or state lists.
        toolbar.getContext().getTheme().applyStyle(dark
            ? com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
            : com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar, true);
    }
}

package dev.natively.leadingprobe;

import android.app.Activity;
import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Rect;
import android.os.Bundle;
import android.view.Gravity;
import android.view.LayoutInflater;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;
import androidx.coordinatorlayout.widget.CoordinatorLayout;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.widget.NestedScrollView;
import com.google.android.material.appbar.AppBarLayout;
import com.google.android.material.appbar.CollapsingToolbarLayout;
import com.google.android.material.appbar.MaterialToolbar;
import com.google.android.material.button.MaterialButton;

/** Independent native composition only: no Natively factory or host. */
public final class LeadingActivity extends Activity {
    public Panel baseline;
    public Panel candidate;
    public LinearLayout content;

    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        ViewCompat.setOnApplyWindowInsetsListener(content, (view, insets) -> {
            androidx.core.graphics.Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
        setContentView(content);
        show(2, true, 0, 1f, false, false);
    }

    public void show(int size, boolean rtl, int variant, float scale, boolean dark, boolean centered) {
        content.removeAllViews();
        Configuration config = new Configuration(getResources().getConfiguration());
        config.fontScale = scale;
        config.uiMode = (config.uiMode & ~Configuration.UI_MODE_NIGHT_MASK)
            | (dark ? Configuration.UI_MODE_NIGHT_YES : Configuration.UI_MODE_NIGHT_NO);
        Context base = createConfigurationContext(config);
        Context themed = new android.view.ContextThemeWrapper(base,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar);
        baseline = new Panel(themed, false, size, rtl, variant, centered);
        candidate = new Panel(themed, true, size, rtl, variant, centered);
        content.addView(baseline, new LinearLayout.LayoutParams(-1, 0, 1));
        content.addView(candidate, new LinearLayout.LayoutParams(-1, 0, 1));
    }

    public static final class Panel extends LinearLayout {
        public final MaterialToolbar toolbar;
        public final MaterialButton leading;
        public final AppBarLayout appBar;
        public final CollapsingToolbarLayout collapsing;
        public final LinearLayout row;
        public final TextView status;
        public int leadingCalls;
        public int actionCalls;
        public final boolean rtl;
        public final boolean sibling;

        Panel(Context context, boolean sibling, int size, boolean rtl, int variant, boolean centered) {
            super(context);
            this.rtl = rtl;
            this.sibling = sibling;
            setOrientation(VERTICAL);
            setLayoutDirection(rtl ? LAYOUT_DIRECTION_RTL : LAYOUT_DIRECTION_LTR);
            TextView heading = new TextView(context);
            heading.setText(sibling ? "Candidate: native sibling row" : "Existing: Toolbar custom child");
            addView(heading, new LinearLayout.LayoutParams(-1, -2));

            CoordinatorLayout coordinator = new CoordinatorLayout(context);
            addView(coordinator, new LinearLayout.LayoutParams(-1, 0, 1));
            appBar = new AppBarLayout(context);
            appBar.setId(View.generateViewId());
            coordinator.addView(appBar, new CoordinatorLayout.LayoutParams(-1, -2));
            toolbar = new MaterialToolbar(context);
            toolbar.setId(R.id.probe_toolbar);
            toolbar.setTitle("Chats مرحبا");
            toolbar.setSubtitle("Current conversations");
            toolbar.setTitleCentered(centered);
            toolbar.setSubtitleCentered(centered);
            toolbar.setLayoutDirection(getLayoutDirection());
            // Independent text direction must not flip the bar's direction.
            toolbar.setTextDirection(rtl ? TEXT_DIRECTION_LTR : TEXT_DIRECTION_RTL);

            int[] attrs = {
                com.google.android.material.R.attr.materialButtonStyle,
                com.google.android.material.R.attr.materialIconButtonStyle,
                com.google.android.material.R.attr.materialIconButtonFilledStyle,
                com.google.android.material.R.attr.materialIconButtonFilledTonalStyle,
                com.google.android.material.R.attr.materialIconButtonOutlinedStyle,
                androidx.appcompat.R.attr.borderlessButtonStyle
            };
            leading = new MaterialButton(context, null, attrs[variant]);
            leading.setContentDescription("Leading control");
            if (variant == 0) {
                leading.setText("More");
                leading.setIconResource(android.R.drawable.ic_menu_more);
            } else if (variant == 5) {
                leading.setText("More");
            } else {
                leading.setIconResource(android.R.drawable.ic_menu_more);
            }
            leading.setOnClickListener(view -> { leadingCalls++; updateStatus(); });
            toolbar.getMenu().add("Camera").setIcon(android.R.drawable.ic_menu_camera)
                .setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
            toolbar.getMenu().add("Add").setIcon(android.R.drawable.ic_input_add)
                .setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM);
            toolbar.setOnMenuItemClickListener(item -> { actionCalls++; updateStatus(); return true; });

            row = new LinearLayout(context);
            row.setOrientation(HORIZONTAL);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setLayoutDirection(getLayoutDirection());
            if (sibling) {
                row.addView(leading, new LinearLayout.LayoutParams(-2, -2));
                row.addView(toolbar, new LinearLayout.LayoutParams(0, -2, 1));
            } else {
                toolbar.addView(leading, 0, new androidx.appcompat.widget.Toolbar.LayoutParams(
                    -2, -2, Gravity.START | Gravity.CENTER_VERTICAL));
            }
            View chrome = sibling ? row : toolbar;
            if (size == 0) {
                collapsing = null;
                appBar.addView(chrome, new AppBarLayout.LayoutParams(-1, -2));
            } else {
                collapsing = (CollapsingToolbarLayout) LayoutInflater.from(context).inflate(
                    size == 1 ? R.layout.medium : R.layout.large, appBar, false);
                collapsing.setLayoutDirection(getLayoutDirection());
                collapsing.setTitle("Chats مرحبا");
                collapsing.setSubtitle("Current conversations");
                int compact = getResources().getDimensionPixelSize(
                    com.google.android.material.R.dimen.m3_appbar_size_compact);
                CollapsingToolbarLayout.LayoutParams placement =
                    new CollapsingToolbarLayout.LayoutParams(-1, compact);
                placement.setCollapseMode(CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN);
                collapsing.addView(chrome, placement);
                AppBarLayout.LayoutParams params = new AppBarLayout.LayoutParams(-1, -2);
                params.setScrollFlags(AppBarLayout.LayoutParams.SCROLL_FLAG_SCROLL
                    | AppBarLayout.LayoutParams.SCROLL_FLAG_EXIT_UNTIL_COLLAPSED);
                appBar.addView(collapsing, params);
            }
            NestedScrollView scroll = new NestedScrollView(context);
            TextView body = new TextView(context);
            StringBuilder text = new StringBuilder();
            for (int n = 0; n < 80; n++) text.append("Conversation ").append(n).append("\n");
            body.setText(text);
            scroll.addView(body, new ViewGroup.LayoutParams(-1, -2));
            CoordinatorLayout.LayoutParams bodyParams = new CoordinatorLayout.LayoutParams(-1, -1);
            bodyParams.setBehavior(new AppBarLayout.ScrollingViewBehavior());
            coordinator.addView(scroll, bodyParams);
            status = new TextView(context);
            addView(status, new LinearLayout.LayoutParams(-1, -2));
            updateStatus();
        }

        private void updateStatus() {
            status.setText("Leading " + leadingCalls + "; actions " + actionCalls);
        }

        public String bounds() {
            return "leading=" + rect(leading) + " toolbar=" + rect(toolbar)
                + " row=" + rect(row) + " appBar=" + rect(appBar)
                + " collapseRange=" + appBar.getTotalScrollRange()
                + " minHeight=" + (collapsing == null ? -1 : collapsing.getMinimumHeight());
        }

        public static Rect rect(View view) {
            Rect rect = new Rect();
            view.getGlobalVisibleRect(rect);
            return rect;
        }
    }
}

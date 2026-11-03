package dev.natively.centertitlereference;

import android.app.Application;
import android.content.Context;
import android.graphics.drawable.ColorDrawable;
import android.util.TypedValue;
import android.view.ContextThemeWrapper;
import android.view.Gravity;
import android.view.MenuItem;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import androidx.appcompat.widget.Toolbar;
import com.google.android.material.appbar.CollapsingToolbarLayout;
import com.google.android.material.appbar.MaterialToolbar;
import com.google.android.material.search.SearchBar;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.GraphicsMode;
import static org.junit.Assert.*;

/** Independent public MDC construction. No Natively imports or factories. */
@RunWith(RobolectricTestRunner.class)
@Config(application = Application.class, sdk = 34)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
public class CenterTitleReferenceTest {
    private Context context(boolean search) {
        Context themed = new ContextThemeWrapper(RuntimeEnvironment.getApplication(),
                com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar);
        return search ? new ContextThemeWrapper(themed,
                com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch) : themed;
    }

    private Toolbar.LayoutParams searchPlacement(SearchBar search) {
        TypedValue style = new TypedValue();
        assertTrue(search.getContext().getTheme().resolveAttribute(
                com.google.android.material.R.attr.materialSearchBarStyle, style, true));
        android.content.res.TypedArray attributes = search.getContext().obtainStyledAttributes(
                style.resourceId, new int[]{android.R.attr.layout_gravity,
                        android.R.attr.layout_marginStart, android.R.attr.layout_marginEnd});
        Toolbar.LayoutParams params = new Toolbar.LayoutParams(-1, -2);
        if (attributes.hasValue(0)) params.gravity = attributes.getInt(0, params.gravity);
        params.setMarginStart(attributes.getDimensionPixelSize(1, 0));
        params.setMarginEnd(attributes.getDimensionPixelSize(2, 0));
        attributes.recycle();
        return params;
    }

    private void record(boolean custom, boolean rtl, int leading, boolean action,
                        boolean center, boolean search, int width) {
        Context context = context(search);
        int direction = rtl ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR;
        LinearLayout row = new LinearLayout(context);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setLayoutDirection(direction);
        if (leading == 2) {
            View sibling = new View(context);
            row.addView(sibling, new LinearLayout.LayoutParams(120, 48));
        }
        MaterialToolbar toolbar = new MaterialToolbar(context);
        toolbar.setLayoutDirection(direction);
        row.addView(toolbar, new LinearLayout.LayoutParams(0, -2, 1));
        if (leading == 1) {
            ColorDrawable icon = new ColorDrawable(0xff000000);
            icon.setBounds(0, 0, 24, 24);
            toolbar.setNavigationIcon(icon);
        }
        if (action) {
            View target = new View(context);
            target.setLayoutParams(new android.view.ViewGroup.LayoutParams(80, 48));
            toolbar.getMenu().add("Action").setActionView(target)
                    .setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS);
        }
        if (search) {
            SearchBar entry = new SearchBar(context);
            entry.setHint("Search");
            toolbar.addView(entry, 0, searchPlacement(entry));
        }

        View title;
        if (custom) {
            title = new View(context) {
                @Override protected void onMeasure(int widthSpec, int heightSpec) {
                    setMeasuredDimension(resolveSize(100, widthSpec), resolveSize(20, heightSpec));
                }
            };
            toolbar.addView(title, new Toolbar.LayoutParams(-2, -2,
                    (center ? Gravity.CENTER_HORIZONTAL : Gravity.START) | Gravity.CENTER_VERTICAL));
        } else {
            toolbar.setTitle("A long ordinary native title for fitting");
            toolbar.setSubtitle("Native subtitle");
            toolbar.setTitleCentered(center);
            toolbar.setSubtitleCentered(center);
            title = null;
        }
        row.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED));
        row.layout(0, 0, row.getMeasuredWidth(), row.getMeasuredHeight());
        if (!custom) {
            for (int i = 0; i < toolbar.getChildCount(); i++) {
                View child = toolbar.getChildAt(i);
                if (child instanceof TextView && ((TextView) child).getText().toString().startsWith("A long")) title = child;
            }
        }
        assertNotNull(title);
        if (!custom) assertEquals(center, toolbar.isTitleCentered());
        if (!custom && center && title.getWidth() > 0) {
            assertEquals("native label remains centered on Toolbar, not residual-gap midpoint",
                    toolbar.getWidth() / 2.0, (title.getLeft() + title.getRight()) / 2.0, 1.0);
        }
        if (custom && !search) {
            // Hand-derived 100px child fit: native start inset is 16px, or
            // 56px with navigation; an ALWAYS 80px action occupies the far end.
            int nativeStart = leading == 1 ? 56 : 16;
            int nativeEnd = action ? 80 : 16;
            int left = rtl ? nativeEnd : nativeStart;
            int right = toolbar.getWidth() - (rtl ? nativeStart : nativeEnd);
            int expected = center ? Math.max(left, Math.min((toolbar.getWidth() - 100) / 2, right - 100))
                    : rtl ? right - 100 : left;
            assertEquals("composed width", 100, title.getWidth());
            assertEquals("composed placement", expected, title.getLeft());
        }
        String subtitle = "none";
        String entry = "none";
        String menu = "none";
        for (int i = 0; i < toolbar.getChildCount(); i++) {
            View child = toolbar.getChildAt(i);
            String bounds = child.getLeft() + ":" + child.getRight();
            if (child instanceof SearchBar) entry = bounds;
            else if (child instanceof TextView && ((TextView) child).getText().toString().equals("Native subtitle")) {
                subtitle = bounds;
                if (center && child.getWidth() > 0) {
                    assertEquals(toolbar.getWidth() / 2.0, (child.getLeft() + child.getRight()) / 2.0, 1.0);
                }
            }
            else if (child instanceof androidx.appcompat.widget.ActionMenuView) menu = bounds;
        }
        System.out.println("CENTERREF kind=" + (custom ? "custom" : "label") + " rtl=" + rtl
                + " leading=" + leading + " action=" + action + " center=" + center + " search=" + search
                + " row=" + width + " toolbar=" + toolbar.getLeft() + ":" + toolbar.getRight()
                + " title=" + title.getLeft() + ":" + title.getRight() + " titleMeasured=" + title.getMeasuredWidth()
                + " subtitle=" + subtitle + " entry=" + entry + " menu=" + menu);
        if (custom && !search) {
            Toolbar.LayoutParams cleared = (Toolbar.LayoutParams) title.getLayoutParams();
            cleared.gravity = Gravity.START | Gravity.CENTER_VERTICAL;
            title.setLayoutParams(cleared);
            row.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED));
            row.layout(0, 0, row.getMeasuredWidth(), row.getMeasuredHeight());
            int expectedStart = rtl ? toolbar.getWidth() - (leading == 1 ? 56 : 16) - 100
                    : leading == 1 ? 56 : 16;
            assertEquals("clearing restores logical start", expectedStart, title.getLeft());
            assertSame(toolbar, title.getParent());
        }
    }

    @Test public void nativeLabelAndCustomChildAvailableSpace() {
        int count = 0;
        for (boolean custom : new boolean[]{false, true})
            for (boolean rtl : new boolean[]{false, true})
                for (int leading : new int[]{0, 1, 2})
                    for (boolean action : new boolean[]{false, true})
                        for (boolean center : new boolean[]{false, true})
                            for (boolean search : new boolean[]{false, true})
                                for (int width : new int[]{360, 840}) {
                                    record(custom, rtl, leading, action, center, search, width);
                                    count++;
                                }
        assertEquals(192, count);
    }

    @Test public void nativeGravitySettersRetainVerticalIntentAndRestoreDefaults() {
        for (int size : new int[]{com.google.android.material.R.attr.collapsingToolbarLayoutMediumStyle,
                com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle}) {
            for (boolean rtl : new boolean[]{false, true}) {
                CollapsingToolbarLayout bar = new CollapsingToolbarLayout(context(false), null, size);
                bar.setLayoutDirection(rtl ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
                int collapsed = bar.getCollapsedTitleGravity();
                int expanded = bar.getExpandedTitleGravity();
                for (int horizontal : new int[]{Gravity.START, Gravity.CENTER_HORIZONTAL}) {
                    int mask = Gravity.RELATIVE_HORIZONTAL_GRAVITY_MASK;
                    bar.setCollapsedTitleGravity((collapsed & ~mask) | horizontal);
                    bar.setExpandedTitleGravity((expanded & ~mask) | horizontal);
                    assertEquals(horizontal, bar.getCollapsedTitleGravity() & mask);
                    assertEquals(horizontal, bar.getExpandedTitleGravity() & mask);
                    assertEquals(expanded & Gravity.VERTICAL_GRAVITY_MASK,
                            bar.getExpandedTitleGravity() & Gravity.VERTICAL_GRAVITY_MASK);
                }
                bar.setCollapsedTitleGravity(collapsed);
                bar.setExpandedTitleGravity(expanded);
                assertEquals(collapsed, bar.getCollapsedTitleGravity());
                assertEquals(expanded, bar.getExpandedTitleGravity());
                System.out.println("CENTERREF gravity style=" + size + " rtl=" + rtl
                        + " collapsedDefault=" + collapsed + " expandedDefault=" + expanded + " restored=true");
            }
        }
    }
}

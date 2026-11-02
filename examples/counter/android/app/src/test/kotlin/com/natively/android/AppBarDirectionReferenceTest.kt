package com.natively.android

import android.graphics.drawable.ColorDrawable
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.view.MenuItem
import android.view.View
import android.widget.Button
import android.widget.TextView
import androidx.appcompat.widget.ActionMenuView
import androidx.appcompat.widget.Toolbar
import com.google.android.material.appbar.CollapsingToolbarLayout
import com.google.android.material.appbar.MaterialToolbar
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/**
 * Independently configured MDC toolbars, without Natively: the native start
 * slot, title and menu order that Natively's AppBar placement is compared with
 * in LTR and RTL. MDC lays out the navigation slot before the title, and
 * START-gravity custom views after the title; inside a CollapsingToolbarLayout
 * that custom view sits beside the menu in RTL.
 */
@RunWith(RobolectricTestRunner::class)
@Config(application = android.app.Application::class, sdk = [34], manifest = Config.NONE)
class AppBarDirectionReferenceTest {
    private data class Placement(val leading: IntRange, val title: IntRange?, val menu: IntRange)

    private fun layout(rtl: Boolean, navigationSlot: Boolean, title: Boolean): Placement {
        val context = ContextThemeWrapper(RuntimeEnvironment.getApplication(),
            com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
        val toolbar = MaterialToolbar(context)
        toolbar.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
        if (title) toolbar.title = "Chats"
        val leading: View = if (navigationSlot) {
            toolbar.navigationIcon = ColorDrawable(0xFF000000.toInt()).apply { setBounds(0, 0, 48, 48) }
            toolbar.navigationContentDescription = "More"
            (0 until toolbar.childCount).map(toolbar::getChildAt)
                .first { it is android.widget.ImageButton }
        } else {
            Button(context).also {
                it.text = "More"
                toolbar.addView(it, Toolbar.LayoutParams(
                    117, 117, Gravity.START or Gravity.CENTER_VERTICAL))
            }
        }
        for (name in listOf("Camera", "Add")) {
            toolbar.menu.add(name).apply {
                icon = ColorDrawable(0xFF000000.toInt()).apply { setBounds(0, 0, 48, 48) }
                setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS)
            }
        }
        toolbar.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(192, View.MeasureSpec.EXACTLY))
        toolbar.layout(0, 0, 1080, 192)
        val children = (0 until toolbar.childCount).map(toolbar::getChildAt)
        val titleView = children.filterIsInstance<TextView>()
            .firstOrNull { it !is Button && it.text == "Chats" }
        val menu = children.filterIsInstance<ActionMenuView>().single()
        fun range(view: View) = view.left until view.right
        return Placement(range(leading), titleView?.let(::range), range(menu))
    }

    @Test
    fun mdcStartSlotTitleAndMenuOrderInBothDirections() {
        for (rtl in listOf(false, true)) {
            for (navigationSlot in listOf(true, false)) {
                for (title in listOf(true, false)) {
                    val placement = layout(rtl, navigationSlot, title)
                    println("MDCREF rtl=$rtl navigationSlot=$navigationSlot title=$title " +
                        "leading=${placement.leading} title=${placement.title} menu=${placement.menu}")
                    // Start precedes end in reading order: smaller x in LTR,
                    // larger x in RTL.
                    fun before(a: IntRange, b: IntRange) =
                        if (rtl) a.first >= b.last else a.last <= b.first
                    assertTrue("leading before menu", before(placement.leading, placement.menu))
                    val titleRange = placement.title ?: continue
                    assertTrue("title before menu", before(titleRange, placement.menu))
                    if (navigationSlot) {
                        assertTrue("navigation slot before title", before(placement.leading, titleRange))
                    } else {
                        assertTrue("START custom view after title", before(titleRange, placement.leading))
                    }
                }
            }
        }
    }

    @Test
    fun mdcCollapsingToolbarPlacesStartCustomViewInBothDirections() {
        for (rtl in listOf(false, true)) {
            for (title in listOf(true, false)) {
                val context = ContextThemeWrapper(RuntimeEnvironment.getApplication(),
                    com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
                val collapsing = CollapsingToolbarLayout(context, null,
                    com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle)
                collapsing.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
                val toolbar = MaterialToolbar(context)
                collapsing.addView(toolbar, CollapsingToolbarLayout.LayoutParams(
                    CollapsingToolbarLayout.LayoutParams.MATCH_PARENT, 192).apply {
                    collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
                })
                if (title) collapsing.title = "Chats"
                val leading = Button(context).also {
                    it.text = "More"
                    toolbar.addView(it, Toolbar.LayoutParams(117, 117, Gravity.START or Gravity.CENTER_VERTICAL))
                }
                for (name in listOf("Camera", "Add")) {
                    toolbar.menu.add(name).apply {
                        icon = ColorDrawable(0xFF000000.toInt()).apply { setBounds(0, 0, 48, 48) }
                        setShowAsAction(MenuItem.SHOW_AS_ACTION_ALWAYS)
                    }
                }
                collapsing.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED))
                collapsing.layout(0, 0, 1080, collapsing.measuredHeight)
                val children = (0 until toolbar.childCount).map(toolbar::getChildAt)
                val menu = children.filterIsInstance<ActionMenuView>().single()
                println("MDCREF collapsing rtl=$rtl title=$title leading=${leading.left until leading.right} " +
                    "menu=${menu.left until menu.right} toolbarChildren=" +
                    children.joinToString { "${it.javaClass.simpleName}[${it.left},${it.right}]" })
                // MDC lays the START custom view before its collapsing-title
                // placeholder in LTR and after it in RTL, beside the menu.
                val placeholder = children.single { it !== leading && it !== menu }
                if (rtl) {
                    assertTrue("RTL: custom view between menu and placeholder",
                        menu.right <= leading.left && leading.right <= placeholder.left)
                } else {
                    assertTrue("LTR: custom view at start, before placeholder",
                        leading.right <= placeholder.left && placeholder.right <= menu.left)
                }
            }
        }
    }

    /**
     * Toolbar measures START custom views in child order, but lays them out from
     * the start edge in child order for LTR and in reverse child order for RTL,
     * after its own title. A CollapsingToolbarLayout title is a full-width START
     * placeholder custom view: whichever START view is measured before it keeps
     * its width, and anything after it is starved. So a custom leading control
     * can read before the collapsing title only in LTR, and never before a
     * standard bar's title. Only the navigation slot precedes the title in every
     * configuration (mdcStartSlotTitleAndMenuOrderInBothDirections).
     */
    @Test
    fun mdcStartCustomViewCannotPrecedeTitleExceptCollapsingLtr() {
        data class Result(val order: List<String>, val leadingWidth: Int)
        fun layout(rtl: Boolean, collapsing: Boolean, leadingFirstChild: Boolean): Result {
            val context = ContextThemeWrapper(RuntimeEnvironment.getApplication(),
                com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar)
            val toolbar = MaterialToolbar(context)
            val direction = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            val root: View = if (collapsing) CollapsingToolbarLayout(context, null,
                com.google.android.material.R.attr.collapsingToolbarLayoutLargeStyle).also {
                it.addView(toolbar, CollapsingToolbarLayout.LayoutParams(-1, 192).apply {
                    collapseMode = CollapsingToolbarLayout.LayoutParams.COLLAPSE_MODE_PIN
                })
                it.title = "Chats"
                it.layoutDirection = direction
            } else toolbar.also { it.title = "Chats" }
            toolbar.layoutDirection = direction
            fun pass() {
                root.measure(View.MeasureSpec.makeMeasureSpec(1080, View.MeasureSpec.EXACTLY),
                    View.MeasureSpec.makeMeasureSpec(if (collapsing) 0 else 192,
                        if (collapsing) View.MeasureSpec.UNSPECIFIED else View.MeasureSpec.EXACTLY))
                root.layout(0, 0, 1080, root.measuredHeight)
            }
            // A mounted collapsing bar already holds its title placeholder.
            pass()
            val leading = Button(context).also { it.text = "More" }
            val params = Toolbar.LayoutParams(-2, 117, Gravity.START or Gravity.CENTER_VERTICAL)
            if (leadingFirstChild) toolbar.addView(leading, 0, params) else toolbar.addView(leading, params)
            pass()
            val named = (0 until toolbar.childCount).map(toolbar::getChildAt)
                .filter { it === leading || it.width > 0 }.map { child ->
                    when {
                        child === leading -> "leading"
                        child is TextView && child.text == "Chats" -> "title"
                        else -> "placeholder"
                    } to child
                }
            val ordered = if (rtl) named.sortedByDescending { it.second.right } else named.sortedBy { it.second.left }
            return Result(ordered.map { it.first }, leading.width)
        }
        for (collapsing in listOf(false, true)) for (rtl in listOf(false, true)) for (first in listOf(true, false)) {
            val result = layout(rtl, collapsing, first)
            println("MDCORDER collapsing=$collapsing rtl=$rtl leadingFirstChild=$first $result")
            val title = if (collapsing) "placeholder" else "title"
            val readsFirst = result.leadingWidth > 0 && result.order.indexOf("leading") < result.order.indexOf(title)
            assertTrue("collapsing=$collapsing rtl=$rtl first=$first $result",
                readsFirst == (collapsing && !rtl && first))
        }
    }
}

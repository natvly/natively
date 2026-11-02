package com.natively.acceptance.searchacceptance

import android.os.Bundle
import android.view.*
import android.widget.*
import androidx.coordinatorlayout.widget.CoordinatorLayout
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.google.android.material.appbar.AppBarLayout
import com.google.android.material.appbar.MaterialToolbar
import com.google.android.material.button.MaterialButton
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView

/** Disposable independent MDC reference. No Natively host or Dart runtime. */
class SearchOptionsActivity : androidx.fragment.app.FragmentActivity() {
    lateinit var search: SearchView
    lateinit var trigger: View
    lateinit var appBar: AppBarLayout
    lateinit var toolbar: MaterialToolbar
    lateinit var results: ListView
    var bar: SearchBar? = null
    var activations = 0
    var submissions = 0

    private fun findDescription(view: View, label: String): View? {
        if (view.contentDescription?.toString() == label) return view
        if (view is ViewGroup) for (n in 0 until view.childCount) findDescription(view.getChildAt(n), label)?.let { return it }
        return null
    }

    override fun onCreate(state: Bundle?) {
        setTheme(com.natively.acceptance.searchacceptance.R.style.NormalTheme)
        super.onCreate(state)
        val c = ContextThemeWrapper(this, com.google.android.material.R.style.ThemeOverlay_Material3Expressive_AppBarWithSearch)
        val root = CoordinatorLayout(c)
        appBar = AppBarLayout(c)
        toolbar = MaterialToolbar(c).apply {
            navigationIcon = getDrawable(android.R.drawable.ic_menu_view)
            navigationContentDescription = "Home"
        }
        appBar.addView(toolbar, AppBarLayout.LayoutParams(-1, -2))
        root.addView(appBar, CoordinatorLayout.LayoutParams(-1, -2))
        val body = ListView(c)
        body.adapter = ArrayAdapter(c, android.R.layout.simple_list_item_1, listOf("Your workspace", "Annual report", "Product roadmap", "Travel itinerary", "Team handbook", "Research notes", "Meeting summary"))
        root.addView(body, CoordinatorLayout.LayoutParams(-1, -1).apply { behavior = AppBarLayout.ScrollingViewBehavior() })
        search = SearchView(c)
        search.hint = "Search documents"
        results = ListView(c)
        fun update(query: String) {
            val docs = listOf("Annual report", "Product roadmap", "Travel itinerary", "Team handbook", "Research notes", "Meeting summary").filter { it.contains(query, ignoreCase = true) }
            results.adapter = ArrayAdapter(c, android.R.layout.simple_list_item_1, docs)
        }
        update("")
        search.addView(results, ViewGroup.LayoutParams(-1, -1))
        root.addView(search, CoordinatorLayout.LayoutParams(-1, -1))
        results.setOnItemClickListener { _, _, _, _ -> activations++; search.hide() }
        search.editText.addTextChangedListener(object : android.text.TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) { update(s?.toString() ?: ""); bar?.setText(s) }
            override fun afterTextChanged(s: android.text.Editable?) {}
        })
        search.editText.setOnEditorActionListener { _, _, event ->
            if (event == null || event.action == KeyEvent.ACTION_UP) {
                submissions++
                (getSystemService(INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager).hideSoftInputFromWindow(search.editText.windowToken, 0)
            }
            true
        }
        val mode = intent.getStringExtra("mode") ?: "field"
        val create = toolbar.menu.add(0, 101, 0, "New").apply { setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM) }
        toolbar.setOnMenuItemClickListener { item ->
            if (item.itemId == 102) { search.show(); true } else false
        }
        if (mode == "field" || mode == "row") {
            val entry = SearchBar(c).apply { hint = "Search documents" }
            val attrs = c.obtainStyledAttributes(null, intArrayOf(android.R.attr.layout_gravity, android.R.attr.layout_marginStart, android.R.attr.layout_marginEnd), com.google.android.material.R.attr.materialSearchBarStyle, 0)
            val params = androidx.appcompat.widget.Toolbar.LayoutParams(-1, -2, attrs.getInt(0, Gravity.CENTER)).apply { marginStart = attrs.getDimensionPixelSize(1, 0); marginEnd = attrs.getDimensionPixelSize(2, 0) }
            attrs.recycle()
            if (mode == "field") toolbar.addView(entry, params)
            else {
                toolbar.title = ""
                appBar.addView(entry, AppBarLayout.LayoutParams(params))
            }
            search.setupWithSearchBar(entry)
            bar = entry
            trigger = entry
        } else {
            toolbar.title = "Documents"
            toolbar.subtitle = "Personal workspace"
            if (mode == "icon") {
                val item = toolbar.menu.add(0, 102, 1, "Search documents").setIcon(android.R.drawable.ic_menu_search)
                item.setShowAsAction(MenuItem.SHOW_AS_ACTION_IF_ROOM)
                
                toolbar.post { trigger = toolbar.findViewById<View>(item.itemId) ?: toolbar }
            } else {
                toolbar.navigationIcon = getDrawable(android.R.drawable.ic_menu_search)
                toolbar.navigationContentDescription = "Open search"
                toolbar.setNavigationOnClickListener { search.show() }
                toolbar.post { trigger = findDescription(toolbar, "Open search")!! }
            }
        }
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            appBar.setPadding(bars.left, bars.top, bars.right, 0)
            body.setPadding(bars.left, 0, bars.right, bars.bottom)
            insets
        }
        setContentView(root)
    }
}

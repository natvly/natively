package com.natively.android

import android.content.Context
import android.graphics.Typeface
import android.text.Editable
import android.text.Selection
import android.text.SpanWatcher
import android.text.Spannable
import android.text.TextWatcher
import android.util.TypedValue
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.BaseInputConnection
import android.widget.FrameLayout
import androidx.activity.OnBackPressedCallback
import androidx.activity.findViewTreeOnBackPressedDispatcherOwner
import com.google.android.material.search.SearchBar
import com.google.android.material.search.SearchView
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.lang.ref.WeakReference

/** Registry association only. MDC owns the editor, modal container and motion. */
internal class NativelyAppBarSearch(context: Context) : View(context) {
    companion object {
        private fun searchContext(context: Context): Context {
            val style = context.resources.getIdentifier("NativelyAppBarSearchTheme", "style", context.packageName)
            require(style != 0) { "AppBar.search requires the NativelyAppBarSearchTheme resource from the generated Android integration." }
            return android.view.ContextThemeWrapper(context, style)
        }

        internal fun createSearchView(context: Context) = SearchView(searchContext(context))

        private val indices = listOf("selectionBase", "selectionExtent", "composingStart", "composingEnd")
        fun valid(name: String, value: NativelyValue): Boolean {
            val known = name in indices || name in setOf("text", "hintText", "resultsRoot", "queryColor",
                "queryFontFamily", "queryFontSize", "queryFontWeight", "queryFontStyle", "searchPlacement", "searchEntry")
            if (value is NativelyValue.NullValue) return known
            return when (name) {
                "text", "hintText", "queryFontFamily" -> value is NativelyValue.StringValue
                "searchPlacement" -> value == NativelyValue.StringValue("appBar")
                "searchEntry" -> value is NativelyValue.StringValue && value.value in setOf("icon", "field", "none")
                "queryColor" -> value.isPaintColor
                "resultsRoot" -> value is NativelyValue.IntValue && value.value > 0
                in indices -> value is NativelyValue.IntValue && value.value in -1L..Int.MAX_VALUE.toLong()
                "queryFontSize" -> value is NativelyValue.DoubleValue && value.value.isFinite() && value.value > 0 && value.value <= 4096
                "queryFontWeight" -> value is NativelyValue.IntValue && value.value in 100L..900L && value.value % 100L == 0L
                "queryFontStyle" -> value is NativelyValue.IntValue && value.value in 0L..1L
                else -> false
            }
        }

        fun validEditing(p: Map<String, NativelyValue>): Boolean {
            val count = (p["text"] as? NativelyValue.StringValue)?.value?.length ?: 0
            fun index(key: String) = (p[key] as? NativelyValue.IntValue)?.value ?: -1L
            val a = index(indices[0]); val b = index(indices[1])
            val c = index(indices[2]); val d = index(indices[3])
            return ((a == -1L && b == -1L) || a in 0L..count.toLong() && b in 0L..count.toLong()) &&
                ((c == -1L && d == -1L) || c in 0L..count.toLong() && d in c..count.toLong())
        }
    }

    var searchView = createSearchView(context)
        private set
    var searchBar = SearchBar(searchContext(context))
        private set
    private var paint = NativelyAppBarSearchPaint(searchBar, searchView)
    private var constructionTheme = constructionTheme(context)
    var properties: Map<String, NativelyValue> = emptyMap()
        private set
    var emit: ((String, ByteArray) -> Unit)? = null
    var environment: ((View) -> ByteArray)? = null
    private var bar: NativelyAppBar? = null
    private var entryItem: android.view.MenuItem? = null
    private val entryItemId = View.generateViewId()
    private val connectedEntry get() = properties["searchEntry"] !in listOf(
        NativelyValue.StringValue("icon"), NativelyValue.StringValue("none"))

    private fun configureEntry() {
        val owner = bar ?: return
        owner.setSearchBar(if (connectedEntry) searchBar else null,
            connectedEntry && properties["searchPlacement"] == NativelyValue.StringValue("appBar"))
        if (properties["searchEntry"] == NativelyValue.StringValue("icon")) {
            val item = entryItem ?: owner.toolbar.menu.add(0, entryItemId, 0, "")
                .also { entryItem = it }
            // The integrated SearchBar style intentionally hides its navigation
            // icon. Use MDC's own search drawable for the ordinary menu entry.
            item.title = searchBar.navigationContentDescription?.takeIf { it.isNotBlank() }
                ?: context.getString(androidx.appcompat.R.string.abc_searchview_description_search)
            item.icon = androidx.appcompat.content.res.AppCompatResources.getDrawable(
                searchBar.context, com.google.android.material.R.drawable.ic_search_black_24)
            // Ordinary menu items use the Toolbar's current action theme, not
            // SearchBar's separate navigation-icon overlay.
            androidx.core.view.MenuItemCompat.setIconTintList(item, owner.actionIconTint)
            item.setShowAsAction(android.view.MenuItem.SHOW_AS_ACTION_IF_ROOM)
            item.setOnMenuItemClickListener { setActive(true); true }
        } else {
            owner.toolbar.menu.removeItem(entryItemId)
            entryItem = null
        }
    }

    internal class ResultsRelease(val root: ViewGroup, children: List<View>, val association: Any) {
        // The registry and publication hold own lifetime retention, not this
        // proof (which may outlive deletion after another dismissal).
        private val capturedChildren = children.map(::WeakReference).toMutableList()

        val children: List<View> get() = capturedChildren.mapNotNull { it.get() }

        var consumed = false
            set(value) {
                field = value
                if (value) capturedChildren.clear()
            }
    }

    internal val resultsRoot: View? get() = result
    private var resultsRelease: ResultsRelease? = null
    private var releaseAssociation = Any()

    internal fun releaseFor(root: ViewGroup, old: View): ResultsRelease? =
        resultsRelease?.takeIf { ownsRelease(it, root, old) }

    internal fun ownsRelease(release: ResultsRelease, root: ViewGroup, old: View): Boolean =
        !release.consumed && release.association === releaseAssociation && result === root && release.root === root && bar != null &&
            release.children.any { it === old }

    private var result: View? = null
    private var applying = false
    private var reportedActive = false
    private var reportedResultsRequired = false
    private var ownerVisible = true
    private var lastEnvironment: ByteArray? = null
    private val editor get() = searchView.editText

    private var legacyBack: OnBackPressedCallback? = null
    private val legacyBackAttachment = object : OnAttachStateChangeListener {
        override fun onViewAttachedToWindow(view: View) { connectLegacyBack() }
        override fun onViewDetachedFromWindow(view: View) {
            legacyBack?.remove()
            legacyBack = null
        }
    }

    private fun connectLegacyBack() {
        // MDC registers its platform back callback on API 33+. Earlier
        // runtimes require the host's existing Activity dispatcher integration.
        if ((android.os.Build.VERSION.SDK_INT >= 33 && connectedEntry) || legacyBack != null) return
        val dispatcher = checkNotNull(searchView.findViewTreeOnBackPressedDispatcherOwner()) {
            "Attached AppBar search requires its Activity back dispatcher"
        }.onBackPressedDispatcher
        val callback = object : OnBackPressedCallback(
            searchView.currentTransitionState != SearchView.TransitionState.HIDDEN
        ) {
            override fun handleOnBackPressed() { searchView.handleBackInvoked() }
        }
        legacyBack = callback
        dispatcher.addCallback(callback)
    }

    private val spans = object : SpanWatcher {
        override fun onSpanAdded(text: Spannable, what: Any, start: Int, end: Int) { edited() }
        override fun onSpanRemoved(text: Spannable, what: Any, start: Int, end: Int) { edited() }
        override fun onSpanChanged(text: Spannable, what: Any, oldStart: Int, oldEnd: Int, newStart: Int, newEnd: Int) { edited() }
    }
    private val layoutListener = android.view.ViewTreeObserver.OnGlobalLayoutListener {
        val root = result
        if (ownerVisible && root != null && root.isAttachedToWindow && root.width > 0 && root.height > 0) {
            val bytes = environment?.invoke(root)
            if (bytes != null && lastEnvironment?.contentEquals(bytes) != true) {
                lastEnvironment = bytes
                emit?.invoke("searchEnvironment", bytes)
            }
        }
    }
    private val transition = SearchView.TransitionListener { source, _, state ->
        // Retired editors and superseded transition callbacks have no authority.
        if (source !== searchView || source.currentTransitionState != state) return@TransitionListener
        if (!ownerVisible && state != SearchView.TransitionState.HIDDEN) {
            searchView.setVisible(false)
            return@TransitionListener
        }
        legacyBack?.isEnabled = state != SearchView.TransitionState.HIDDEN
        when (state) {
            SearchView.TransitionState.SHOWING, SearchView.TransitionState.SHOWN -> reportResultsRequired(true)
            SearchView.TransitionState.HIDDEN -> reportResultsRequired(false)
            SearchView.TransitionState.HIDING -> Unit
        }
        if (state == SearchView.TransitionState.SHOWN || state == SearchView.TransitionState.HIDDEN) {
            val active = state == SearchView.TransitionState.SHOWN
            if (active != reportedActive) {
                reportedActive = active
                emit?.invoke("searchActivity", byteArrayOf(if (active) 1 else 0))
            }
        }
    }

    private fun reportResultsRequired(required: Boolean) {
        if (required == reportedResultsRequired) return
        if (!required) (result as? ViewGroup)?.let { root ->
            resultsRelease = ResultsRelease(root, (0 until root.childCount).map(root::getChildAt), releaseAssociation)
        }
        reportedResultsRequired = required
        emit?.invoke("searchResultsRequired", byteArrayOf(if (required) 1 else 0))
    }

    private val textWatcher = object : TextWatcher {
        override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
        override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
        override fun afterTextChanged(s: Editable) {
            s.setSpan(spans, 0, s.length, android.text.Spanned.SPAN_INCLUSIVE_INCLUSIVE)
            edited()
        }
    }

    init {
        visibility = GONE
        connect()
    }

    private fun connect() {
        searchView.setupWithSearchBar(if (connectedEntry) searchBar else null)
        searchView.addOnAttachStateChangeListener(legacyBackAttachment)
        if (searchView.isAttachedToWindow) connectLegacyBack()
        searchView.addTransitionListener(transition)
        editor.addTextChangedListener(textWatcher)
        // A hardware Enter arrives as the search action on key down and, once
        // that is consumed, again on key up. The pair is one native submit.
        editor.setOnEditorActionListener { _, action, event ->
            if (event?.keyCode == android.view.KeyEvent.KEYCODE_ENTER &&
                event.action == android.view.KeyEvent.ACTION_UP) {
                true
            } else if (action == android.view.inputmethod.EditorInfo.IME_ACTION_SEARCH) {
                val bytes = editor.text.toString().toByteArray(Charsets.UTF_8)
                emit?.invoke("submit", ByteBuffer.allocate(4 + bytes.size).order(ByteOrder.LITTLE_ENDIAN)
                    .putInt(bytes.size).put(bytes).array())
                true
            } else false
        }
        editor.text?.setSpan(spans, 0, editor.length(), android.text.Spanned.SPAN_INCLUSIVE_INCLUSIVE)
        searchView.viewTreeObserver.addOnGlobalLayoutListener(layoutListener)
    }

    private fun disconnect() {
        legacyBack?.remove()
        legacyBack = null
        searchView.removeOnAttachStateChangeListener(legacyBackAttachment)
        searchView.removeTransitionListener(transition)
        searchView.viewTreeObserver.removeOnGlobalLayoutListener(layoutListener)
        editor.removeTextChangedListener(textWatcher)
        editor.text?.removeSpan(spans)
        editor.setOnEditorActionListener(null)
        searchBar.setOnClickListener(null)
        // Detachment also unregisters MDC's back and touch-mode associations.
        searchView.setAutoShowKeyboard(false)
        searchView.setModalForAccessibility(false)
        // MDC's in-flight animation still owns this retired pair. Keep its
        // internal association until that animation releases it; nulling it
        // makes the contained animation dereference a missing SearchBar.
        // Application listeners are gone and the detached pair cannot publish.
    }

    private fun constructionTheme(theme: Context): List<Any> {
        val themed = searchContext(theme)
        val attributes = intArrayOf(
            android.R.attr.colorBackground, android.R.attr.textColorPrimary,
            android.R.attr.textColorSecondary, android.R.attr.fontFamily,
            com.google.android.material.R.attr.colorSurface,
            com.google.android.material.R.attr.colorSurfaceContainer,
            com.google.android.material.R.attr.colorOnSurface,
            com.google.android.material.R.attr.colorOnSurfaceVariant,
            androidx.appcompat.R.attr.colorPrimary,
            com.google.android.material.R.attr.materialSearchBarStyle,
            com.google.android.material.R.attr.materialSearchViewStyle,
        )
        val values = themed.obtainStyledAttributes(attributes)
        val key = mutableListOf<Any>()
        try {
            for (i in attributes.indices) {
                val value = TypedValue()
                values.getValue(i, value)
                key.add(listOf(value.type, value.data, value.resourceId, value.string?.toString()))
            }
        } finally { values.recycle() }
        val configuration = themed.resources.configuration
        key.add(configuration.fontScale)
        key.add(configuration.densityDpi)
        key.add(configuration.locales.toLanguageTags())
        return key
    }

    /** Only construction resources permit replacement; application/results identity survives. */
    private fun refreshConstructionTheme(theme: Context): Boolean {
        val key = constructionTheme(theme)
        if (key == constructionTheme) return false

        val old = searchView
        val viewport = old.parent as? ViewGroup
        val index = viewport?.indexOfChild(old) ?: -1
        val placement = old.layoutParams
        val active = old.isShowing
        val focused = editor.hasFocus()
        val keyboard = androidx.core.view.ViewCompat.getRootWindowInsets(old)
            ?.isVisible(androidx.core.view.WindowInsetsCompat.Type.ime()) == true
        val nativeText = editor.text.toString()
        val selection = listOf(editor.selectionStart, editor.selectionEnd)
        val composing = BaseInputConnection.getComposingSpanStart(editor.text) >= 0
        val accessibleEditor = editor.isAccessibilityFocused

        disconnect()
        result?.let { (it.parent as? ViewGroup)?.removeView(it) }
        viewport?.removeView(old)
        searchView = createSearchView(theme)
        searchBar = SearchBar(searchContext(theme))
        paint = NativelyAppBarSearchPaint(searchBar, searchView)
        constructionTheme = key
        editor.setText(nativeText)
        if (selection.all { it in 0..nativeText.length }) {
            Selection.setSelection(editor.text, selection[0], selection[1])
        }
        searchBar.setText(editor.text)
        configureEntry()
        result?.let { searchView.addView(it, FrameLayout.LayoutParams(-1, -1)) }
        if (viewport != null) viewport.addView(searchView, index, placement)
        // Finish a theme-interrupted transition at its native destination.
        // Connect listeners afterwards: no synthetic close/open activity pair.
        searchView.setVisible(active)
        if (focused && active) editor.requestFocus()
        if (accessibleEditor && active) editor.performAccessibilityAction(
            android.view.accessibility.AccessibilityNodeInfo.ACTION_ACCESSIBILITY_FOCUS, null)
        if (focused && active && keyboard) {
            val input = theme.getSystemService(Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager
            input.restartInput(editor)
            input.showSoftInput(editor, 0)
        }
        connect()
        transition.onStateChanged(searchView, old.currentTransitionState, searchView.currentTransitionState)
        return composing
    }

    fun attach(owner: NativelyAppBar, viewport: NativelyViewGroup, ownerVisible: Boolean = true) {
        if (bar !== owner) {
            releaseAssociation = Any()
            resultsRelease = null
            bar?.setSearchBar(null)
            bar?.toolbar?.menu?.removeItem(entryItemId)
            entryItem = null
            bar = owner
            configureEntry()
        }
        if (this.ownerVisible && !ownerVisible) {
            this.ownerVisible = false
            if (searchView.currentTransitionState != SearchView.TransitionState.HIDDEN) {
                searchView.clearFocusAndHideKeyboard()
                searchView.setVisible(false)
            }
        }
        this.ownerVisible = ownerVisible
        if (!ownerVisible) {
            (searchView.parent as? ViewGroup)?.removeView(searchView)
        } else if (searchView.parent !== viewport) {
            (searchView.parent as? ViewGroup)?.removeView(searchView)
            viewport.addView(searchView, NativelyViewGroup.LayoutParams().apply { fillsPresentationBounds = true })
        }
    }

    fun attachResults(root: View) {
        if (result === root) return
        releaseAssociation = Any()
        resultsRelease?.consumed = true
        resultsRelease = null
        (root.parent as? ViewGroup)?.removeView(root)
        result?.let { (it.parent as? ViewGroup)?.removeView(it) }
        result = root
        searchView.addView(root, FrameLayout.LayoutParams(-1, -1))
    }

    /** Paint-only refresh: never replay the authored query or editor selection. */
    fun refreshAdaptiveColorPaint() {
        paint.apply(bar?.palette, properties["queryColor"].paintArgb(context))
    }

    fun apply(next: Map<String, NativelyValue>, theme: Context = context, palette: NativelyThemePalette? = bar?.palette) {
        val previous = properties
        val oldView = searchView
        applying = true
        var endedComposition = false
        try {
            endedComposition = refreshConstructionTheme(theme)
            val queryColor = next["queryColor"].paintArgb(context)
            if (next == previous && searchView === oldView) {
                configureEntry()
                paint.apply(palette, queryColor)
                return
            }
            properties = next.toMap()
            if (previous["searchEntry"] != next["searchEntry"]) {
                searchView.setupWithSearchBar(if (connectedEntry) searchBar else null)
                legacyBack?.remove()
                legacyBack = null
                if (searchView.isAttachedToWindow) connectLegacyBack()
            }
            configureEntry()
            if (previous["text"] != next["text"]) editor.setText((next["text"] as? NativelyValue.StringValue)?.value ?: "")
            val hint = (next["hintText"] as? NativelyValue.StringValue)?.value
            searchBar.hint = hint
            searchView.hint = hint
            // A detached native editor supplies current themed fields. Partial
            // requests merge with those fields, never a stale overridden value.
            val native = createSearchView(theme).editText
            paint.apply(palette, queryColor)
            val family = (next["queryFontFamily"] as? NativelyValue.StringValue)?.value
            val requestedWeight = (next["queryFontWeight"] as? NativelyValue.IntValue)?.value?.toInt()
            val requestedItalic = (next["queryFontStyle"] as? NativelyValue.IntValue)?.value?.let { it == 1L }
            if (family == null && requestedWeight == null && requestedItalic == null) {
                // A null TextView typeface is itself the platform-default request.
                editor.typeface = native.typeface
            } else {
                val nativeFace = native.typeface ?: Typeface.DEFAULT
                val weight = requestedWeight ?: if (android.os.Build.VERSION.SDK_INT >= 28)
                    nativeFace.weight else if (nativeFace.isBold) 700 else 400
                val italic = requestedItalic ?: nativeFace.isItalic
                val face = family?.let { Typeface.create(it, Typeface.NORMAL) } ?: nativeFace
                editor.typeface = if (android.os.Build.VERSION.SDK_INT >= 28) Typeface.create(face, weight, italic)
                    else Typeface.create(face, (if (weight >= 600) Typeface.BOLD else Typeface.NORMAL) or
                        (if (italic) Typeface.ITALIC else Typeface.NORMAL))
            }
            val size = (next["queryFontSize"] as? NativelyValue.DoubleValue)?.value
            if (size != null) editor.setTextSize(TypedValue.COMPLEX_UNIT_SP, size.toFloat())
            else editor.setTextSize(TypedValue.COMPLEX_UNIT_PX, native.textSize)
            if ((indices + "text").any { previous[it] != next[it] }) {
                fun offset(key: String) = (next[key] as? NativelyValue.IntValue)?.value?.toInt() ?: -1
                val text = editor.text!!
                BaseInputConnection.removeComposingSpans(text)
                val c = offset(indices[2]); val d = offset(indices[3])
                if (c >= 0 && d > c) {
                    // Use the public InputConnection operation for composing intent.
                    Selection.setSelection(text, c, d)
                    editor.onCreateInputConnection(android.view.inputmethod.EditorInfo())
                        ?.setComposingRegion(c, d)
                }
                val a = offset(indices[0]); val b = offset(indices[1])
                if (a >= 0 && b >= 0) Selection.setSelection(text, a, b)
            }
            searchBar.setText(editor.text)
        } finally { applying = false }
        // Ending the old IME session commits its composing characters. Report
        // that one editing-value change; never reinsert the old composing span.
        if (endedComposition) edited()
    }

    private fun edited() {
        if (applying) return
        val text = editor.text ?: return
        val next = properties.toMutableMap()
        next["text"] = NativelyValue.StringValue(text.toString())
        val values = listOf(Selection.getSelectionStart(text), Selection.getSelectionEnd(text),
            BaseInputConnection.getComposingSpanStart(text), BaseInputConnection.getComposingSpanEnd(text))
        indices.zip(values).forEach { (key, value) -> next[key] = NativelyValue.IntValue(value.toLong()) }
        if ((indices + "text").all { properties[it] == next[it] }) return
        properties = next
        searchBar.setText(text)
        val utf8 = text.toString().toByteArray(Charsets.UTF_8)
        val buffer = ByteBuffer.allocate(4 + utf8.size + 16).order(ByteOrder.LITTLE_ENDIAN).putInt(utf8.size).put(utf8)
        values.forEach { buffer.putInt(it) }
        emit?.invoke("edit", buffer.array())
    }

    fun setActive(active: Boolean) {
        if (!active) searchView.hide()
        else if (ownerVisible) searchView.show()
    }

    fun teardown() {
        releaseAssociation = Any()
        resultsRelease?.consumed = true
        resultsRelease = null
        emit = null
        environment = null
        disconnect()
        searchView.setVisible(false)
        (searchView.parent as? ViewGroup)?.removeView(searchView)
        bar?.setSearchBar(null)
        bar?.toolbar?.menu?.removeItem(entryItemId)
        entryItem = null
        bar = null
        result = null
    }
}

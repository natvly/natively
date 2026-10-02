package com.natively.android

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Path
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.Layout
import android.text.Editable
import android.text.InputType
import android.text.SpannableString
import android.text.Spanned
import android.text.TextWatcher
import android.text.method.KeyListener
import android.text.method.PasswordTransformationMethod
import android.text.style.AbsoluteSizeSpan
import android.text.style.ForegroundColorSpan
import android.view.inputmethod.BaseInputConnection
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.util.Base64
import android.util.Log
import android.util.TypedValue
import android.view.Choreographer
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.ViewOutlineProvider
import android.view.autofill.AutofillManager
import android.view.autofill.AutofillValue
import android.widget.Button
import android.widget.EditText
import android.view.WindowInsets
import android.widget.TextView
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.ArrayDeque
import java.util.IdentityHashMap
import org.json.JSONArray

/**
 * Event key identifying an event registration by node ID and event type name.
 */
data class EventKey(val nodeId: Long, val eventType: String)

/**
 * Snapshot of platform environment metrics matching the 176-byte NATE v2 binary wire protocol.
 */
data class NativelyEnvironmentSnapshot(
    val logicalWidth: Double = 0.0,
    val logicalHeight: Double = 0.0,
    val devicePixelRatio: Double = 1.0,
    val paddingLeft: Double = 0.0,
    val paddingTop: Double = 0.0,
    val paddingRight: Double = 0.0,
    val paddingBottom: Double = 0.0,
    val viewPaddingLeft: Double = 0.0,
    val viewPaddingTop: Double = 0.0,
    val viewPaddingRight: Double = 0.0,
    val viewPaddingBottom: Double = 0.0,
    val viewInsetsLeft: Double = 0.0,
    val viewInsetsTop: Double = 0.0,
    val viewInsetsRight: Double = 0.0,
    val viewInsetsBottom: Double = 0.0,
    val systemGestureInsetsLeft: Double = 0.0,
    val systemGestureInsetsTop: Double = 0.0,
    val systemGestureInsetsRight: Double = 0.0,
    val systemGestureInsetsBottom: Double = 0.0,
    val textScaleFactor: Double = 1.0,
    val orientation: Int = 0, // 0 = portrait, 1 = landscape
    val textDirection: Int = 1 // 0 = rtl, 1 = ltr
) {
    fun encode(): ByteArray {
        val buffer = ByteBuffer.allocate(176).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(0x4554414E) // 'NATE'
        buffer.putInt(2) // environment wire version 2
        buffer.putDouble(logicalWidth)
        buffer.putDouble(logicalHeight)
        buffer.putDouble(devicePixelRatio)
        buffer.putDouble(paddingLeft)
        buffer.putDouble(paddingTop)
        buffer.putDouble(paddingRight)
        buffer.putDouble(paddingBottom)
        buffer.putDouble(viewPaddingLeft)
        buffer.putDouble(viewPaddingTop)
        buffer.putDouble(viewPaddingRight)
        buffer.putDouble(viewPaddingBottom)
        buffer.putDouble(viewInsetsLeft)
        buffer.putDouble(viewInsetsTop)
        buffer.putDouble(viewInsetsRight)
        buffer.putDouble(viewInsetsBottom)
        buffer.putInt(orientation)
        buffer.putInt(textDirection)
        buffer.putDouble(systemGestureInsetsLeft)
        buffer.putDouble(systemGestureInsetsTop)
        buffer.putDouble(systemGestureInsetsRight)
        buffer.putDouble(systemGestureInsetsBottom)
        buffer.putDouble(textScaleFactor)
        return buffer.array()
    }
}

/**
 * Stable native type for Natively's selectable read-only text control.
 *
 * The logical control type must not depend on the mutable `isTextSelectable`
 * flag because `enableInteractiveSelection` can toggle that flag at runtime
 * while the same native object remains a selectable-text node.
 */
class NativelySelectableTextView(context: Context) : TextView(context)

/** Genuine Android editor used by Phase 13. Selection, cursor and IME remain native. */
class NativelyEditText(context: Context) : EditText(context), TextWatcher {
    var nodeId: Long? = null
    var host: NativelyAndroidHost? = null
    var isProgrammaticUpdate = false
    var desiredSelectionBase = -1
    var desiredSelectionExtent = -1
    var desiredComposingStart = -1
    var desiredComposingEnd = -1

    var nativelySingleLine = true
    var nativelyKeyboardType = 0
    var numberSigned = false
    var numberDecimal = false
    var nativelyTextCapitalization = 3
    var nativelyAutocorrect = true
    var nativelyEnableSuggestions = true
    var nativelyObscureText = false
    var nativelyTextInputAction = 2
    var nativelyPlaceholder: String? = null
    var nativelyPlaceholderColor: Long? = null
    var nativelyPlaceholderFontSize: Double? = null
    var nativelyPlaceholderFontWeight: Int? = null
    var nativelyPlaceholderFontStyle: Int? = null
    var nativelyPlaceholderFontFamily: String? = null
    var nativelyAutofillGroupId: String? = null
    var nativelyAutofillHints: List<String> = emptyList()
    private val defaultContentPaddingLeft =
        NativelyDensity.toLogicalPixels(paddingLeft, resources.displayMetrics.density)
    private val defaultContentPaddingTop =
        NativelyDensity.toLogicalPixels(paddingTop, resources.displayMetrics.density)
    private val defaultContentPaddingRight =
        NativelyDensity.toLogicalPixels(paddingRight, resources.displayMetrics.density)
    private val defaultContentPaddingBottom =
        NativelyDensity.toLogicalPixels(paddingBottom, resources.displayMetrics.density)
    var nativelyContentPaddingLeft = defaultContentPaddingLeft
    var nativelyContentPaddingTop = defaultContentPaddingTop
    var nativelyContentPaddingRight = defaultContentPaddingRight
    var nativelyContentPaddingBottom = defaultContentPaddingBottom
    private var nativelyReadOnly = false
    private var editableKeyListener: KeyListener? = keyListener
    private val composingInputConnection = object : BaseInputConnection(this, true) {
        override fun getEditable(): Editable? = this@NativelyEditText.text
    }

    init {
        addTextChangedListener(this)
        setOnFocusChangeListener { _, focused -> nodeId?.let { host?.dispatchFocusChange(it, focused) } }
        setOnEditorActionListener { _, _, _ ->
            // Multiline newline belongs to the native editor and must remain an
            // ordinary edit instead of becoming a submit event.
            if (nativelyTextInputAction == 12 && !nativelySingleLine) {
                return@setOnEditorActionListener false
            }
            nodeId?.let { host?.dispatchTextSubmit(it, text?.toString().orEmpty()) }
            true
        }
    }

    override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}

    override fun onTouchEvent(event: MotionEvent): Boolean {
        // Reserve an overflowing editor's gesture before a scrolling ancestor
        // can intercept its first MOVE. EditText still owns scrolling, caret,
        // selection and touch slop; no offsets or editing state are replayed.
        if (event.actionMasked == MotionEvent.ACTION_DOWN && isEnabled &&
            !nativelySingleLine && (canScrollVertically(-1) || canScrollVertically(1))) {
            parent?.requestDisallowInterceptTouchEvent(true)
        }
        val handled = super.onTouchEvent(event)
        if (event.actionMasked == MotionEvent.ACTION_UP ||
            event.actionMasked == MotionEvent.ACTION_CANCEL) {
            parent?.requestDisallowInterceptTouchEvent(false)
        }
        return handled
    }

    override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
    override fun afterTextChanged(editable: Editable?) {
        if (!isProgrammaticUpdate) nodeId?.let { host?.dispatchTextEdit(it, this) }
    }

    /** Android autofill mutates both text and selection; expose it as one edit transaction. */
    override fun autofill(value: AutofillValue) {
        isProgrammaticUpdate = true
        try {
            super.autofill(value)
        } finally {
            isProgrammaticUpdate = false
        }
        nodeId?.let { host?.dispatchTextEdit(it, this) }
    }

    override fun onSelectionChanged(selStart: Int, selEnd: Int) {
        super.onSelectionChanged(selStart, selEnd)
        if (!isProgrammaticUpdate) nodeId?.let { host?.dispatchTextEdit(it, this) }
    }

    fun setReadOnly(readOnly: Boolean) {
        if (nativelyReadOnly == readOnly) return
        nativelyReadOnly = readOnly
        rebuildInputType()
    }

    fun setObscureText(obscure: Boolean) {
        if (nativelyObscureText == obscure) return
        nativelyObscureText = obscure
        rebuildInputType()
    }

    fun rebuildPlaceholder(density: Float) {
        val value = nativelyPlaceholder
        if (value == null) {
            hint = null
            return
        }
        val styled = SpannableString(value)
        if (value.isNotEmpty()) {
            nativelyPlaceholderColor?.let { color ->
                styled.setSpan(
                    ForegroundColorSpan(NativelyTextStyleResolver.resolveColor(color)),
                    0,
                    value.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }
            nativelyPlaceholderFontSize?.let { size ->
                styled.setSpan(
                    AbsoluteSizeSpan(
                        NativelyTextStyleResolver.resolveTextSizePx(size, density).toInt()
                    ),
                    0,
                    value.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }
            if (nativelyPlaceholderFontWeight != null ||
                nativelyPlaceholderFontStyle != null ||
                nativelyPlaceholderFontFamily != null
            ) {
                styled.setSpan(
                    CustomTypefaceSpan(
                        NativelyTextStyleResolver.resolveTypeface(
                            context,
                            nativelyPlaceholderFontFamily,
                            nativelyPlaceholderFontWeight ?: 400,
                            nativelyPlaceholderFontStyle ?: 0
                        )
                    ),
                    0,
                    value.length,
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE
                )
            }
        }
        hint = styled
    }

    fun applyContentPadding(density: Float) {
        setPadding(
            NativelyDensity.toDevicePixels(nativelyContentPaddingLeft, density),
            NativelyDensity.toDevicePixels(nativelyContentPaddingTop, density),
            NativelyDensity.toDevicePixels(nativelyContentPaddingRight, density),
            NativelyDensity.toDevicePixels(nativelyContentPaddingBottom, density)
        )
    }

    fun resetContentPadding(name: String) {
        when (name) {
            "contentPaddingLeft" -> nativelyContentPaddingLeft = defaultContentPaddingLeft
            "contentPaddingTop" -> nativelyContentPaddingTop = defaultContentPaddingTop
            "contentPaddingRight" -> nativelyContentPaddingRight = defaultContentPaddingRight
            "contentPaddingBottom" -> nativelyContentPaddingBottom = defaultContentPaddingBottom
        }
    }

    fun setTextInputAction(action: Int) {
        nativelyTextInputAction = action
        imeOptions = when (action) {
            0 -> EditorInfo.IME_ACTION_NONE
            1 -> EditorInfo.IME_ACTION_UNSPECIFIED
            2 -> EditorInfo.IME_ACTION_DONE
            3 -> EditorInfo.IME_ACTION_GO
            4 -> EditorInfo.IME_ACTION_SEARCH
            5 -> EditorInfo.IME_ACTION_SEND
            6 -> EditorInfo.IME_ACTION_NEXT
            7 -> EditorInfo.IME_ACTION_PREVIOUS
            12 -> EditorInfo.IME_ACTION_NONE
            else -> EditorInfo.IME_ACTION_UNSPECIFIED
        }
    }

    private var focusOnAttachment = false

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (focusOnAttachment) {
            focusOnAttachment = false
            setNativeFocus(true)
        }
    }

    fun setNativeFocus(focused: Boolean) {
        // Creation properties precede event registration and hierarchy insertion.
        // A detached request would emit its gain before Dart can observe it and
        // before Android can transfer focus away from the previous sibling.
        focusOnAttachment = focused && !isAttachedToWindow
        if (focusOnAttachment) return
        if (focused) {
            requestFocus()
            // A text action reaches Dart before the destination editor is
            // selected, so Android may finish the source editor's IME action
            // before the focus mutation returns. Re-assert the ordinary
            // platform contract after the mutation batch: a focused editable
            // view owns the active input method. This does not synthesize
            // traversal in the host; Dart still chooses the eligible logical
            // destination and Android still owns the editor/IME session.
            post {
                if (!hasFocus() || !isEnabled || !isAttachedToWindow) return@post
                val inputMethodManager =
                    context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
                inputMethodManager?.showSoftInput(this, InputMethodManager.SHOW_IMPLICIT)
            }
            return
        }

        // Clearing Android View focus does not itself guarantee that the IME
        // is dismissed. Only request an IME hide when this editor still owns
        // native focus so a stale false mutation from a field-to-field focus
        // transfer cannot dismiss the keyboard belonging to the new editor.
        val shouldDismissKeyboard = hasFocus()
        val token = windowToken
        clearFocus()
        if (shouldDismissKeyboard) {
            val inputMethodManager =
                context.getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            inputMethodManager?.hideSoftInputFromWindow(token, 0)
        }
    }

    fun rebuildInputType() {
        var flags = when (nativelyKeyboardType) {
            0 -> InputType.TYPE_CLASS_TEXT
            1 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            2 -> InputType.TYPE_CLASS_NUMBER
            3 -> InputType.TYPE_CLASS_PHONE
            4 -> InputType.TYPE_CLASS_DATETIME
            5 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
            6 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
            7 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
            8 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PERSON_NAME
            9 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_POSTAL_ADDRESS
            10 -> InputType.TYPE_NULL
            11 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
            12 -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
            else -> InputType.TYPE_CLASS_TEXT
        }

        when (flags and InputType.TYPE_MASK_CLASS) {
            InputType.TYPE_CLASS_NUMBER -> {
                if (numberSigned) flags = flags or InputType.TYPE_NUMBER_FLAG_SIGNED
                if (numberDecimal) flags = flags or InputType.TYPE_NUMBER_FLAG_DECIMAL
                if (nativelyObscureText) {
                    flags = flags or InputType.TYPE_NUMBER_VARIATION_PASSWORD
                }
            }
            InputType.TYPE_CLASS_TEXT -> {
                flags = flags or when (nativelyTextCapitalization) {
                    0 -> InputType.TYPE_TEXT_FLAG_CAP_WORDS
                    1 -> InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                    2 -> InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS
                    else -> 0
                }
                if (nativelyObscureText) {
                    flags = flags or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
                    flags = flags or InputType.TYPE_TEXT_VARIATION_PASSWORD
                } else {
                    if (nativelyAutocorrect) flags = flags or InputType.TYPE_TEXT_FLAG_AUTO_CORRECT
                    if (!nativelyEnableSuggestions) {
                        // Match Android's native Flutter-engine mapping: some
                        // IMEs ignore NO_SUGGESTIONS unless the visible-password
                        // variation accompanies it.
                        flags = flags or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS
                        flags = flags or InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
                    }
                }
            }
        }

        val wasProgrammatic = isProgrammaticUpdate
        isProgrammaticUpdate = true
        try {
            if (nativelyReadOnly) {
                // `keyListener = null` is Android's genuine read-only editing
                // gate. Preserve the last editable listener for restoration,
                // then update only EditorInfo/input-type metadata. Calling the
                // public `inputType` setter while read-only can recreate or
                // normalise the KeyListener and lose flags such as SIGNED/CAPS.
                keyListener?.let { editableKeyListener = it }
                keyListener = null
                setRawInputType(flags)
            } else {
                // TYPE_NULL and read-only mode can both leave the current
                // KeyListener null. Restore the native editor listener before
                // applying the canonical input-type flags.
                if (keyListener == null) {
                    keyListener = editableKeyListener
                }
                inputType = flags
                keyListener?.let { editableKeyListener = it }
            }
            transformationMethod = if (nativelyObscureText) {
                PasswordTransformationMethod.getInstance()
            } else {
                null
            }
            isCursorVisible = true
            isFocusable = true
            isFocusableInTouchMode = true
            applyEditingRanges()
        } finally {
            isProgrammaticUpdate = wasProgrammatic
        }
    }

    fun applyEditingRanges() {
        val length = text?.length ?: 0
        if (desiredSelectionBase in 0..length && desiredSelectionExtent in 0..length) {
            setSelection(desiredSelectionBase, desiredSelectionExtent)
        }
        val editable = text ?: return
        if (desiredComposingStart == -1 && desiredComposingEnd == -1) {
            BaseInputConnection.removeComposingSpans(editable)
        } else if (desiredComposingStart in 0..length && desiredComposingEnd in desiredComposingStart..length) {
            BaseInputConnection.removeComposingSpans(editable)
            composingInputConnection.setComposingRegion(desiredComposingStart, desiredComposingEnd)
        }
    }

    fun cleanup() {
        focusOnAttachment = false
        removeTextChangedListener(this)
        onFocusChangeListener = null
        setOnEditorActionListener(null)
        nodeId = null
        host = null
    }
}

/**
 * Android Native Host managing the platform view registry, two-phase mutation
 * commits, Dart layout application, and native-to-Dart event dispatching.
 *
 * Invariants:
 * - Threading: All View mutations and event dispatches execute on the Android UI thread.
 * - Two-phase commit: Phase A pre-validates complete batch against shadow state.
 *   If any check fails, zero changes are made to live views.
 * - Dart-owned layout: Structural geometry comes strictly from Dart layout calculations,
 *   converted to device pixels via [NativelyDensity]. Android layout systems (LinearLayout,
 *   ConstraintLayout) never determine Natively structural geometry.
 * - Identity preservation: Retained controls preserve their underlying View instances
 *   across compatible property updates.
 * - Clean event teardown: Events must be unregistered before deleting an owning node.
 */
class NativelyAndroidHost(
    val contextProvider: () -> Context?,
    private val mainThreadChecker: () -> Boolean = {
        Looper.myLooper() != null && Looper.myLooper() == Looper.getMainLooper()
    }
) {
    var lastAutofillContextAction: String? = null
        private set
    val context: Context? get() = contextProvider()
    var navigationEpoch: Long = allocateEpoch()
        private set
    companion object {
        private var lastEpoch = 0L
        @Synchronized
        private fun allocateEpoch(): Long {
            if (lastEpoch == Long.MAX_VALUE) return 0L
            lastEpoch += 1
            return lastEpoch
        }
        @JvmStatic
        var shared: NativelyAndroidHost = NativelyAndroidHost({ null })
    }

    /**
     * Active platform view registry mapping logical NativeNodeId to live Android Views.
     */
    val registry = LinkedHashMap<Long, View>()
    internal val pageNavigators = mutableMapOf<Long, NativelyPageNavigation>()

    /** Platform allocations performed by the most recent committed batch. */
    var lastMutationBatchCreatedViewCount: Int = 0
        private set

    /** Transaction-local platform view rebinds performed by the most recent batch. */
    var lastMutationBatchReusedViewCount: Int = 0
        private set

    private data class RecyclableViewDefaults(
        val background: Drawable?,
        val foreground: Drawable?,
        val alpha: Float,
        val visibility: Int,
        val isEnabled: Boolean,
        val isClickable: Boolean,
        val isFocusable: Boolean,
        val isLongClickable: Boolean,
        val clipToOutline: Boolean,
        val outlineProvider: ViewOutlineProvider?,
        val textColors: ColorStateList?,
        val typeface: Typeface?,
        val textSizePx: Float?,
        val includeFontPadding: Boolean?,
        val gravity: Int?,
        val paddingLeft: Int,
        val paddingTop: Int,
        val paddingRight: Int,
        val paddingBottom: Int,
    )

    /**
     * Baseline host styling for recyclable platform objects. IdentityHashMap is
     * deliberate: two Android Views are never interchangeable because equals()
     * happens to return true.
     */
    private val recyclableViewDefaults = IdentityHashMap<View, RecyclableViewDefaults>()

    /**
     * Parent-child relationship tracking in the native host.
     */
    val childrenMap = HashMap<Long, MutableList<Long>>()
    val nodeParents = HashMap<Long, Long>()

    /**
     * Registered event listeners and keys.
     */
    val registeredEvents = HashSet<EventKey>()

    data class TextViewStyle(
        var family: String? = null,
        var size: Double = 14.0,
        var weight: Int = 400,
        var style: Int = 0
    )
    val textStyles = HashMap<Long, TextViewStyle>()

    data class BorderSideConfig(val width: Double = 0.0, val color: Long = 0L, val style: Int = 1)
    data class ShadowConfig(val color: Long = 0L, val dx: Double = 0.0, val dy: Double = 0.0, val blur: Double = 0.0, val spread: Double = 0.0, val style: Int = 0)

    class NodeDecorationState {
        var backgroundColor: Long? = null
        var borderWidth: Double? = null
        var borderColor: Long? = null
        var borderStyle: Int = 1
        var perSideBorders: Array<BorderSideConfig>? = null
        var borderRadius: Double = 0.0
        var borderRadiusCorners: FloatArray? = null
        var shape: Int = 0
        var isClipOval: Boolean = false
        var clipBehavior: Int = 0
        var gradientType: String? = null
        var gradientColors: String? = null
        var gradientStops: String? = null
        var shadows = ArrayList<ShadowConfig>()
        var imageUri: String? = null
        // DecorationImage without a centre slice defaults to BoxFit.scaleDown.
        var imageFit: Int = 6
        var imageRepeat: Int = 3
        var imageOpacity: Double = 1.0
        var imageScale: Double = 1.0
        var imageAlignment: Pair<Double, Double> = 0.0 to 0.0
        var backgroundBlendMode: Int? = null
        var isForeground: Boolean = false
        var rawTransformString: String? = null
        var transformAlignment: Pair<Double, Double>? = null
        var transformOrigin: Pair<Double, Double>? = null
        var transformHitTests: Boolean = true

        var bitmap: Bitmap? = null
        var imageError: String? = null
        var decorationDrawable: NativelyBoxDecorationDrawable? = null
    }

    val decorationStates = HashMap<Long, NodeDecorationState>()

    fun getDecorationState(nodeId: Long): NodeDecorationState? = decorationStates[nodeId]

    fun getOrCreateDecorationState(nodeId: Long): NodeDecorationState {
        return decorationStates.getOrPut(nodeId) { NodeDecorationState() }
    }

    /**
     * Externally owned platform container root view, held weakly or directly.
     */
    var rootView: NativelyViewGroup? = null
        set(value) {
            field = value
            val id = mountedContentRoot
            if (id != null && value != null) {
                val view = registry[id]
                if (view != null) {
                    (view.parent as? ViewGroup)?.removeView(view)
                    value.addView(view)
                }
            }
            updateEnvironment()
        }

    var currentWindowInsets: WindowInsets? = null
    var lastEnvironmentSnapshot: NativelyEnvironmentSnapshot? = null
    private var imeActuallyVisible = false

    fun onWindowInsetsChanged(insets: WindowInsets) {
        currentWindowInsets = insets
        imeActuallyVisible = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            insets.isVisible(WindowInsets.Type.ime())
        } else {
            @Suppress("DEPRECATION")
            val transientBottom = insets.systemWindowInsetBottom - insets.stableInsetBottom
            transientBottom > 0
        }
        updateEnvironment()
    }

    fun sampleEnvironment(): NativelyEnvironmentSnapshot = sampleEnvironment(rootView)

    // Presentation containers share the window-edge intersection mapping without
    // replacing the application root or updating its environment cache.
    internal fun sampleEnvironment(view: View?): NativelyEnvironmentSnapshot {
        val d = density.toDouble().coerceAtLeast(1.0)
        val w = if (view != null && view.width > 0) view.width.toDouble() / d else 0.0
        val h = if (view != null && view.height > 0) view.height.toDouble() / d else 0.0

        var pLeft = 0.0
        var pTop = 0.0
        var pRight = 0.0
        var pBottom = 0.0

        var vpLeft = 0.0
        var vpTop = 0.0
        var vpRight = 0.0
        var vpBottom = 0.0

        var viLeft = 0.0
        var viTop = 0.0
        var viRight = 0.0
        var viBottom = 0.0

        var sgLeft = 0.0
        var sgTop = 0.0
        var sgRight = 0.0
        var sgBottom = 0.0

        val insets = currentWindowInsets ?: view?.rootWindowInsets
        if (insets != null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val systemBars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                vpLeft = systemBars.left.toDouble() / d
                vpTop = systemBars.top.toDouble() / d
                vpRight = systemBars.right.toDouble() / d
                vpBottom = systemBars.bottom.toDouble() / d

                val ime = insets.getInsets(WindowInsets.Type.ime())
                viLeft = ime.left.toDouble() / d
                viTop = ime.top.toDouble() / d
                viRight = ime.right.toDouble() / d
                viBottom = ime.bottom.toDouble() / d

                val systemGestures = insets.getInsets(WindowInsets.Type.systemGestures())
                sgLeft = systemGestures.left.toDouble() / d
                sgTop = systemGestures.top.toDouble() / d
                sgRight = systemGestures.right.toDouble() / d
                sgBottom = systemGestures.bottom.toDouble() / d

                pLeft = Math.max(0.0, vpLeft - viLeft)
                pTop = Math.max(0.0, vpTop - viTop)
                pRight = Math.max(0.0, vpRight - viRight)
                pBottom = Math.max(0.0, vpBottom - viBottom)
            } else {
                @Suppress("DEPRECATION")
                val currentLeft = insets.systemWindowInsetLeft.toDouble() / d
                @Suppress("DEPRECATION")
                val currentTop = insets.systemWindowInsetTop.toDouble() / d
                @Suppress("DEPRECATION")
                val currentRight = insets.systemWindowInsetRight.toDouble() / d
                @Suppress("DEPRECATION")
                val currentBottom = insets.systemWindowInsetBottom.toDouble() / d

                @Suppress("DEPRECATION")
                val stableLeft = insets.stableInsetLeft.toDouble() / d
                @Suppress("DEPRECATION")
                val stableTop = insets.stableInsetTop.toDouble() / d
                @Suppress("DEPRECATION")
                val stableRight = insets.stableInsetRight.toDouble() / d
                @Suppress("DEPRECATION")
                val stableBottom = insets.stableInsetBottom.toDouble() / d

                var cutoutLeft = 0.0
                var cutoutTop = 0.0
                var cutoutRight = 0.0
                var cutoutBottom = 0.0
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val cutout = insets.displayCutout
                    if (cutout != null) {
                        cutoutLeft = cutout.safeInsetLeft.toDouble() / d
                        cutoutTop = cutout.safeInsetTop.toDouble() / d
                        cutoutRight = cutout.safeInsetRight.toDouble() / d
                        cutoutBottom = cutout.safeInsetBottom.toDouble() / d
                    }
                }

                vpLeft = Math.max(stableLeft, cutoutLeft)
                vpTop = Math.max(stableTop, cutoutTop)
                vpRight = Math.max(stableRight, cutoutRight)
                vpBottom = Math.max(stableBottom, cutoutBottom)

                // Legacy WindowInsets does not expose Type.ime(). A system
                // window inset that grows beyond the persistent stable/cutout
                // inset is treated as transient full-edge obstruction.
                viLeft = if (currentLeft > vpLeft) currentLeft else 0.0
                viTop = if (currentTop > vpTop) currentTop else 0.0
                viRight = if (currentRight > vpRight) currentRight else 0.0
                viBottom = if (currentBottom > vpBottom) currentBottom else 0.0

                pLeft = Math.max(0.0, vpLeft - viLeft)
                pTop = Math.max(0.0, vpTop - viTop)
                pRight = Math.max(0.0, vpRight - viRight)
                pBottom = Math.max(0.0, vpBottom - viBottom)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    @Suppress("DEPRECATION")
                    val systemGestures = insets.systemGestureInsets
                    sgLeft = systemGestures.left.toDouble() / d
                    sgTop = systemGestures.top.toDouble() / d
                    sgRight = systemGestures.right.toDouble() / d
                    sgBottom = systemGestures.bottom.toDouble() / d
                }
            }
        }

        // WindowInsets describe window-edge regions, not padding already consumed by
        // an enclosing native container. Intersect each region with this viewport.
        if (view != null && insets != null) {
            val window = view.rootView
            val origin = IntArray(2)
            val windowOrigin = IntArray(2)
            view.getLocationInWindow(origin)
            window.getLocationInWindow(windowOrigin)
            val left = (origin[0] - windowOrigin[0]).toDouble() / d
            val top = (origin[1] - windowOrigin[1]).toDouble() / d
            val right = left + w
            val bottom = top + h
            val windowWidth = window.width.toDouble() / d
            val windowHeight = window.height.toDouble() / d
            fun overlap(start: Double, end: Double, edgeStart: Double, edgeEnd: Double): Double =
                maxOf(0.0, minOf(end, edgeEnd) - maxOf(start, edgeStart))
            val intersectsX = overlap(left, right, 0.0, windowWidth) > 0.0
            val intersectsY = overlap(top, bottom, 0.0, windowHeight) > 0.0
            fun localLeft(size: Double) = if (intersectsY) overlap(left, right, 0.0, minOf(size, windowWidth)) else 0.0
            fun localTop(size: Double) = if (intersectsX) overlap(top, bottom, 0.0, minOf(size, windowHeight)) else 0.0
            fun localRight(size: Double) = if (intersectsY) overlap(left, right, maxOf(0.0, windowWidth - size), windowWidth) else 0.0
            fun localBottom(size: Double) = if (intersectsX) overlap(top, bottom, maxOf(0.0, windowHeight - size), windowHeight) else 0.0
            vpLeft = localLeft(vpLeft)
            vpTop = localTop(vpTop)
            vpRight = localRight(vpRight)
            vpBottom = localBottom(vpBottom)
            viLeft = localLeft(viLeft)
            viTop = localTop(viTop)
            viRight = localRight(viRight)
            viBottom = localBottom(viBottom)
            sgLeft = localLeft(sgLeft)
            sgTop = localTop(sgTop)
            sgRight = localRight(sgRight)
            sgBottom = localBottom(sgBottom)
            pLeft = maxOf(0.0, vpLeft - viLeft)
            pTop = maxOf(0.0, vpTop - viTop)
            pRight = maxOf(0.0, vpRight - viRight)
            pBottom = maxOf(0.0, vpBottom - viBottom)
        }

        val orientation = if (w > h) 1 else 0
        val textDir = if (view?.layoutDirection == View.LAYOUT_DIRECTION_RTL) 0 else 1
        val configuredTextScale = contextProvider()?.resources?.configuration?.fontScale?.toDouble() ?: 1.0
        val textScale = if (configuredTextScale.isFinite() && configuredTextScale > 0.0) configuredTextScale else 1.0

        return NativelyEnvironmentSnapshot(
            logicalWidth = w,
            logicalHeight = h,
            devicePixelRatio = d,
            paddingLeft = pLeft,
            paddingTop = pTop,
            paddingRight = pRight,
            paddingBottom = pBottom,
            viewPaddingLeft = vpLeft,
            viewPaddingTop = vpTop,
            viewPaddingRight = vpRight,
            viewPaddingBottom = vpBottom,
            viewInsetsLeft = viLeft,
            viewInsetsTop = viTop,
            viewInsetsRight = viRight,
            viewInsetsBottom = viBottom,
            systemGestureInsetsLeft = sgLeft,
            systemGestureInsetsTop = sgTop,
            systemGestureInsetsRight = sgRight,
            systemGestureInsetsBottom = sgBottom,
            textScaleFactor = textScale,
            orientation = orientation,
            textDirection = textDir
        )
    }

    fun updateEnvironment(): Boolean {
        val snapshot = sampleEnvironment()
        if (snapshot.logicalWidth <= 0.0 || snapshot.logicalHeight <= 0.0) {
            // Transient detach/unmeasured states are not valid Dart viewport
            // snapshots. Do not cache them, so the next measured state still
            // dispatches even if other fields are unchanged.
            return false
        }
        if (!imeActuallyVisible) {
            registry.values.forEach { view ->
                (view as? NativelyScrollView)?.clearKeyboardRangeWhenHidden()
            }
        }
        if (lastEnvironmentSnapshot == snapshot) {
            return false
        }
        lastEnvironmentSnapshot = snapshot
        val bytes = snapshot.encode()
        eventDispatcher?.invoke(0L, "__natively_environment__", bytes)
        return true
    }

    /**
     * Readiness follows the currently attached platform container.
     */
    val isHostReady: Boolean
        get() = rootView != null

    private var explicitDensity: Float? = null

    /**
     * Screen density for converting Dart logical units (dp) to device pixels.
     */
    var density: Float
        get() = explicitDensity ?: (contextProvider()?.resources?.displayMetrics?.density ?: 1.0f)
        set(value) {
            explicitDensity = value
        }

    /**
     * Currently mounted logical content root.
     */
    var mountedContentRoot: Long? = null
        private set

    /**
     * Event dispatcher callback into C++/Dart runtime:
     * (nodeId: Long, eventType: String, payload: ByteArray?) -> Unit
     */
    var eventDispatcher: ((Long, String, ByteArray?) -> Unit)? = null

    private var runtimeFrameScheduled = false
    private val runtimeFrameCallback = Choreographer.FrameCallback {
        runtimeFrameScheduled = false
        eventDispatcher?.invoke(0L, "__natively_runtime_frame__", null)
    }

    private val decoder = NativelyWireDecoder()

    // -------------------------------------------------------------------------
    // Content Root Mounting
    // -------------------------------------------------------------------------

    fun mountContentRoot(nodeId: Long): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }
        val view = registry[nodeId] ?: return NativelyWireError.UNKNOWN_NODE_ID
        if (nodeParents[nodeId] != null) {
            return NativelyWireError.INVALID_PARENT
        }
        // Presentation ownership is not a logical node-parent edge. A staged
        // or detached exit root remains reserved until navigation releases it.
        if (pageNavigators.values.any { nodeId in it.ownedRoots }) {
            return NativelyWireError.INVALID_PARENT
        }

        val previous = mountedContentRoot
        if (previous != null && previous != nodeId) {
            val prevView = registry[previous]
            (prevView?.parent as? ViewGroup)?.removeView(prevView)
        }
        mountedContentRoot = nodeId

        val root = rootView
        if (root != null) {
            (view.parent as? ViewGroup)?.removeView(view)
            root.addView(view)
        }
        return NativelyWireError.OK
    }

    // -------------------------------------------------------------------------
    // Mutation Application (Two-Phase Commit)
    // -------------------------------------------------------------------------

    fun applyMutations(buffer: ByteBuffer): NativelyWireError {
        if (!mainThreadChecker()) {
            return NativelyWireError.THREAD_VIOLATION
        }
        if (!isHostReady) {
            return NativelyWireError.HOST_NOT_READY
        }

        val commands: List<NativelyCommand>
        try {
            commands = decoder.decode(buffer)
        } catch (e: NativelyWireException) {
            return e.error
        } catch (e: Exception) {
            return NativelyWireError.TRUNCATED_BUFFER
        }

        // Shadow state for Phase A validation
        val shadowNodes = HashSet(registry.keys)
        val shadowTypes = HashMap<Long, String>()
        for ((id, view) in registry) {
            shadowTypes[id] = when (view) {
                is TextView -> when {
                    view is Button -> "UIButton"
                    view is NativelySelectableTextView -> "UITextView"
                    view is NativelyEditText -> "UITextField"
                    else -> "UILabel"
                }
                is NativelyScrollView -> "UIScrollView"
                is NativelyViewGroup -> "UIView"
                else -> "UIView"
            }
        }
        val shadowParents = HashMap(nodeParents)
        val shadowChildren = HashMap<Long, MutableList<Long>>()
        for ((id, list) in childrenMap) {
            shadowChildren[id] = ArrayList(list)
        }
        val shadowEvents = HashSet(registeredEvents)
        val navigationRoots = pageNavigators.values.flatMap { it.ownedRoots }.toMutableSet()
        val navigationContainers = mutableSetOf<Long>()
        val navigatorIds = (pageNavigators.keys + commands.filterIsInstance<NativelyCommand.Navigation>()
            .map { it.command.identity.navigator }).toSet()
        navigatorIds.forEach { navigator ->
            var node: Long? = navigator.takeIf { it in registry }
            while (node != null && navigationContainers.add(node)) node = nodeParents[node]
        }
        val navigationReady = mutableMapOf<Long, MutableSet<Long>>()
        val navigationTransitions = mutableSetOf<Long>()

        // ---------------------------------------------------------------------
        // Phase A: Validate complete batch against shadow state
        // ---------------------------------------------------------------------
        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.Navigation -> {
                    val command = cmd.command
                    val owner = pageNavigators[command.identity.navigator]
                    val navigator = command.identity.navigator
                    try {
                        if (command.action in listOf(1, 3, 4) && !navigationTransitions.add(navigator))
                            return NativelyWireError.INVALID_NAVIGATION
                        if (command.action == 1) {
                            if (owner == null) {
                                val activity = context as? androidx.fragment.app.FragmentActivity
                                    ?: return NativelyWireError.NAVIGATION_UNAVAILABLE
                                val container = registry[navigator] as? NativelyViewGroup
                                    ?: return NativelyWireError.NAVIGATION_UNAVAILABLE
                                if (!container.isAttachedToWindow || activity.isDestroyed ||
                                    activity.supportFragmentManager.isStateSaved ||
                                    container.rootView !== activity.window.decorView.rootView)
                                    return NativelyWireError.NAVIGATION_UNAVAILABLE
                                if (command.identity.epoch != navigationEpoch || navigationEpoch == 0L ||
                                    command.identity.transaction % 2L != 1L ||
                                    shadowChildren[navigator]?.isNotEmpty() == true || container.childCount != 0)
                                    return NativelyWireError.INVALID_NAVIGATION
                                val desired = command.project(emptyList(), 0, { it in shadowNodes })
                                if (desired.size != 1 || desired.single().kind != 0 ||
                                    desired.single().root in navigationContainers ||
                                    desired.single().root in navigationRoots ||
                                    shadowParents[desired.single().root] != null ||
                                    registry[desired.single().root]?.parent != null)
                                    return NativelyWireError.INVALID_NAVIGATION
                                navigationRoots.add(desired.single().root)
                            } else owner.projectPreparation(command, { it in shadowNodes },
                                { it !in navigationRoots && shadowParents[it] == null && registry[it]?.parent == null })
                                ?.forEach { navigationRoots.add(it.root) }
                        } else {
                            if (owner == null) return NativelyWireError.NAVIGATION_UNAVAILABLE
                            if (!owner.acceptsControl(command, navigationReady[navigator] ?: emptySet()))
                                return NativelyWireError.INVALID_NAVIGATION
                            if (command.action == 2) {
                                val root = owner.rootForPresentation(command.presentation) ?: return NativelyWireError.INVALID_NAVIGATION
                                if (root !in shadowNodes || shadowParents[root] != null) return NativelyWireError.INVALID_PARENT
                                navigationReady.getOrPut(navigator) { mutableSetOf() }.add(command.presentation)
                            }
                            if (command.action == 4) navigationRoots.removeAll(owner.releasableRoots(command) ?: emptySet())
                        }
                    } catch (error: NativelyWireException) {
                        return error.error
                    } catch (error: IllegalArgumentException) {
                        return NativelyWireError.INVALID_NAVIGATION
                    } catch (error: IllegalStateException) {
                        return NativelyWireError.INVALID_NAVIGATION
                    }
                }
                is NativelyCommand.CreateNode -> {
                    val type = cmd.type
                    if (!isSupportedViewType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.DUPLICATE_NODE_ID
                    }
                    shadowNodes.add(cmd.id)
                    shadowTypes[cmd.id] = type
                    shadowChildren[cmd.id] = ArrayList()
                }

                is NativelyCommand.DeleteNode -> {
                    if (cmd.id in navigationRoots || cmd.id in navigationContainers) return NativelyWireError.INVALID_PARENT
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.id] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if ((shadowChildren[cmd.id] ?: emptyList()).isNotEmpty()) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowEvents.any { it.nodeId == cmd.id }) {
                        return NativelyWireError.ACTIVE_EVENT_REGISTRATIONS
                    }
                    shadowNodes.remove(cmd.id)
                    shadowTypes.remove(cmd.id)
                    shadowChildren.remove(cmd.id)
                }

                is NativelyCommand.InsertChild -> {
                    if (cmd.parentId in navigatorIds) return NativelyWireError.INVALID_PARENT
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || !isContainerType(parentType)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != null) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    // Validate against earlier operations in this batch as well
                    // as the committed hierarchy before touching Android Views.
                    var ancestor: Long? = cmd.parentId
                    while (ancestor != null) {
                        if (ancestor == cmd.childId) {
                            return NativelyWireError.INVALID_PARENT
                        }
                        ancestor = shadowParents[ancestor]
                    }
                    val list = shadowChildren[cmd.parentId] ?: ArrayList()
                    if (list.contains(cmd.childId) || cmd.index < 0 || cmd.index > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.index, cmd.childId)
                    shadowChildren[cmd.parentId] = list
                    shadowParents[cmd.childId] = cmd.parentId
                }

                is NativelyCommand.RemoveChild -> {
                    if (cmd.childId in navigationContainers) return NativelyWireError.INVALID_PARENT
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    if (!list.remove(cmd.childId)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    shadowParents.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    if (cmd.childId in navigationRoots) return NativelyWireError.INVALID_PARENT
                    if (cmd.parentId == cmd.childId) {
                        return NativelyWireError.SELF_PARENTING
                    }
                    if (!shadowNodes.contains(cmd.parentId) || !shadowNodes.contains(cmd.childId)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val parentType = shadowTypes[cmd.parentId]
                    if (parentType == null || !isContainerType(parentType)) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    if (shadowParents[cmd.childId] != cmd.parentId) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    val list = shadowChildren[cmd.parentId] ?: return NativelyWireError.INVALID_PARENT
                    val oldIndex = list.indexOf(cmd.childId)
                    if (oldIndex == -1) {
                        return NativelyWireError.INVALID_PARENT
                    }
                    list.removeAt(oldIndex)
                    if (cmd.newIndex < 0 || cmd.newIndex > list.size) {
                        return NativelyWireError.INVALID_CHILD_INDEX
                    }
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    if (!cmd.x.isFinite() || !cmd.y.isFinite() || !cmd.width.isFinite() || !cmd.height.isFinite() ||
                        cmd.width < 0.0 || cmd.height < 0.0) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                }

                is NativelyCommand.SetProperty -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!validatePropertyType(type, cmd.name, cmd.value)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }

                is NativelyCommand.RegisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.add(key)
                }

                is NativelyCommand.UnregisterEvent -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (!isValidEventForType(type, cmd.eventType)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    val key = EventKey(cmd.id, cmd.eventType)
                    if (!shadowEvents.contains(key)) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                    shadowEvents.remove(key)
                }

                is NativelyCommand.ScrollTo -> {
                    if (!shadowNodes.contains(cmd.id)) {
                        return NativelyWireError.UNKNOWN_NODE_ID
                    }
                    val type = shadowTypes[cmd.id]
                    if (type == null || !isScrollType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    if (!cmd.offset.isFinite() || cmd.offset < 0.0) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                    if (cmd.animated && cmd.curveId > 4) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }

                is NativelyCommand.EnsureVisible -> {
                    if (!shadowNodes.contains(cmd.id)) return NativelyWireError.UNKNOWN_NODE_ID
                    val type = shadowTypes[cmd.id]
                    if (type == null || !isScrollType(type)) {
                        return NativelyWireError.UNSUPPORTED_VIEW_TYPE
                    }
                    val geometry = doubleArrayOf(
                        cmd.descendantX, cmd.descendantY,
                        cmd.descendantWidth, cmd.descendantHeight,
                        cmd.paddingLeft, cmd.paddingTop, cmd.paddingRight, cmd.paddingBottom,
                        cmd.viewportInsetLeft, cmd.viewportInsetTop,
                        cmd.viewportInsetRight, cmd.viewportInsetBottom
                    )
                    if (geometry.any { !it.isFinite() } ||
                        cmd.descendantWidth < 0.0 || cmd.descendantHeight < 0.0 ||
                        geometry.copyOfRange(4, 12).any { it < 0.0 }) {
                        return NativelyWireError.INVALID_GEOMETRY
                    }
                    if (cmd.animated && cmd.curveId > 4) {
                        return NativelyWireError.INVALID_PROPERTY_TYPE
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live Android Views (committed)
        // ---------------------------------------------------------------------
        val context = contextProvider() ?: return NativelyWireError.HOST_NOT_READY
        val currentDensity = density
        val scrollBatchNeedsRemap = LinkedHashMap<Long, Boolean>()
        val editingStateNodes = LinkedHashSet<Long>()
        val recyclePool = HashMap<String, ArrayDeque<View>>()
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0

        for (cmd in commands) {
            when (cmd) {
                is NativelyCommand.Navigation -> {
                    val command = cmd.command
                    val owner = pageNavigators[command.identity.navigator] ?: run {
                        val container = registry.getValue(command.identity.navigator) as NativelyViewGroup
                        if (container.id == View.NO_ID) container.id = View.generateViewId()
                        NativelyPageNavigation(this, container.id, navigationEpoch, command.identity.navigator)
                    }
                    val accepted = when (command.action) {
                        1 -> { owner.prepare(command); true }
                        2 -> owner.contentReady(command)
                        3 -> owner.begin(command)
                        4 -> owner.acknowledge(command)
                        5 -> owner.query(command)
                        else -> false
                    }
                    if (!accepted) return NativelyWireError.NAVIGATION_FAILED
                }
                is NativelyCommand.CreateNode -> {
                    val recycleKey = recyclingKeyForType(cmd.type)
                    val recycled = recycleKey?.let { recyclePool[it]?.pollLast() }
                    val view = if (recycled != null) {
                        resetRecyclableView(recycled)
                        lastMutationBatchReusedViewCount++
                        recycled
                    } else {
                        lastMutationBatchCreatedViewCount++
                        createPlatformView(context, cmd.type, currentDensity)
                    }

                    registry[cmd.id] = view
                    if (view is NativelyEditText) {
                        view.nodeId = cmd.id
                        view.host = this
                    }
                    childrenMap[cmd.id] = ArrayList()
                    if (view is NativelyScrollView) {
                        view.beginHostBatchUpdate()
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                }

                is NativelyCommand.DeleteNode -> {
                    cleanupNodeResources(cmd.id)
                    val view = registry.remove(cmd.id)
                    (view?.parent as? ViewGroup)?.removeView(view)
                    if (view != null) {
                        val recycleKey = recyclingKeyForView(view)
                        if (recycleKey != null) {
                            resetRecyclableView(view)
                            recyclePool.getOrPut(recycleKey) { ArrayDeque() }.addLast(view)
                        } else {
                            recyclableViewDefaults.remove(view)
                        }
                    }
                    childrenMap.remove(cmd.id)
                    textStyles.remove(cmd.id)
                    if (mountedContentRoot == cmd.id) {
                        mountedContentRoot = null
                    }
                }

                is NativelyCommand.InsertChild -> {
                    val parent = registry[cmd.parentId] ?: continue
                    val child = registry[cmd.childId] ?: continue
                    (child.parent as? ViewGroup)?.removeView(child)
                    if (parent is NativelyScrollView) {
                        parent.insertContentChild(child, cmd.index)
                    } else if (parent is ViewGroup) {
                        parent.addView(child, cmd.index)
                    }
                    nodeParents[cmd.childId] = cmd.parentId
                    val list = childrenMap.getOrPut(cmd.parentId) { ArrayList() }
                    list.add(cmd.index, cmd.childId)
                }

                is NativelyCommand.RemoveChild -> {
                    val parent = registry[cmd.parentId]
                    val child = registry[cmd.childId]
                    if (parent is NativelyScrollView && child != null) {
                        parent.removeContentChild(child)
                    } else if (parent is ViewGroup && child != null) {
                        parent.removeView(child)
                    }
                    nodeParents.remove(cmd.childId)
                    childrenMap[cmd.parentId]?.remove(cmd.childId)
                }

                is NativelyCommand.MoveChild -> {
                    val parent = registry[cmd.parentId] ?: continue
                    val child = registry[cmd.childId] ?: continue
                    if (parent is NativelyScrollView) {
                        parent.moveContentChild(child, cmd.newIndex)
                    } else if (parent is ViewGroup) {
                        parent.removeView(child)
                        parent.addView(child, cmd.newIndex)
                    }
                    val list = childrenMap[cmd.parentId] ?: continue
                    list.remove(cmd.childId)
                    list.add(cmd.newIndex, cmd.childId)
                }

                is NativelyCommand.SetFrame -> {
                    val view = registry[cmd.id] ?: continue
                    val rect = NativelyDensity.toDeviceRect(cmd.x, cmd.y, cmd.width, cmd.height, currentDensity)
                    if (view is NativelyScrollView) {
                        if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                            view.beginHostBatchUpdate()
                        }
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                    val parent = view.parent as? NativelyViewGroup
                    if (parent != null) {
                        parent.setChildFrame(view, rect.x, rect.y, rect.width, rect.height)
                    } else {
                        val lp = (view.layoutParams as? NativelyViewGroup.LayoutParams)
                            ?: NativelyViewGroup.LayoutParams()
                        lp.x = rect.x
                        lp.y = rect.y
                        lp.width = rect.width
                        lp.height = rect.height
                        view.layoutParams = lp
                        view.layout(rect.x, rect.y, rect.x + rect.width, rect.y + rect.height)
                    }
                    applyDecoration(view, cmd.id)
                    applyTransform(view, cmd.id)
                }

                is NativelyCommand.SetProperty -> {
                    val view = registry[cmd.id] ?: continue
                    applyProperty(view, cmd.id, cmd.name, cmd.value)
                    if (view is NativelyEditText &&
                        (cmd.name == "text" ||
                            cmd.name == "selectionBase" ||
                            cmd.name == "selectionExtent" ||
                            cmd.name == "composingStart" ||
                            cmd.name == "composingEnd")
                    ) {
                        editingStateNodes.add(cmd.id)
                    }
                    if (view is NativelyScrollView &&
                        (cmd.name == "scrollDirection" ||
                            cmd.name == "reverse" ||
                            cmd.name == "textDirection" ||
                            cmd.name == "contentWidth" ||
                            cmd.name == "contentHeight" ||
                            cmd.name == "preparedScrollMin" ||
                            cmd.name == "preparedScrollMax")
                    ) {
                        if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                            view.beginHostBatchUpdate()
                        }
                        scrollBatchNeedsRemap[cmd.id] = true
                    }
                }

                is NativelyCommand.RegisterEvent -> {
                    registerEvent(cmd.id, cmd.eventType)
                }

                is NativelyCommand.UnregisterEvent -> {
                    unregisterEvent(cmd.id, cmd.eventType)
                }

                is NativelyCommand.ScrollTo -> {
                    val scrollView = registry[cmd.id] as? NativelyScrollView ?: continue
                    if (!scrollBatchNeedsRemap.containsKey(cmd.id)) {
                        scrollView.beginHostBatchUpdate()
                    }
                    scrollView.jumpTo(cmd.offset, cmd.animated, cmd.durationMicros, cmd.curveId)
                    // Explicit scroll is authoritative at this point in command
                    // order. Later geometry/mapping commands can request remap.
                    scrollBatchNeedsRemap[cmd.id] = false
                }

                is NativelyCommand.EnsureVisible -> {
                    val scrollView = registry[cmd.id] as? NativelyScrollView ?: continue
                    scrollView.ensureVisible(
                        NativelyEnsureVisibleRequest(
                            cmd.descendantX, cmd.descendantY,
                            cmd.descendantWidth, cmd.descendantHeight,
                            cmd.paddingLeft, cmd.paddingTop,
                            cmd.paddingRight, cmd.paddingBottom,
                            cmd.viewportInsetLeft, cmd.viewportInsetTop,
                            cmd.viewportInsetRight, cmd.viewportInsetBottom,
                            cmd.animated, cmd.durationMicros, cmd.curveId
                        )
                    )
                }
            }
        }

        // Selection and composing form one editing state. Apply the complete
        // state once per canonical batch rather than exposing transient mixed
        // ranges to EditText while individual properties are arriving.
        for (id in editingStateNodes) {
            val editor = registry[id] as? NativelyEditText ?: continue
            val wasProgrammatic = editor.isProgrammaticUpdate
            editor.isProgrammaticUpdate = true
            try {
                editor.applyEditingRanges()
            } finally {
                editor.isProgrammaticUpdate = wasProgrammatic
            }
        }

        // Reconcile logical -> physical scroll coordinates only after the
        // complete property batch has landed. This prevents transient command
        // ordering (for example axis before new content extent) from clamping
        // away the preserved logical position.
        for ((id, needsRemap) in scrollBatchNeedsRemap) {
            (registry[id] as? NativelyScrollView)?.endHostBatchUpdate(needsRemap)
        }

        // The pool exists only for this canonical mutation transaction. Any
        // detached object not rebound by a matching CREATE is intentionally
        // released rather than becoming a persistent cache.
        for (bucket in recyclePool.values) {
            for (view in bucket) {
                recyclableViewDefaults.remove(view)
            }
        }

        return NativelyWireError.OK
    }

    // -------------------------------------------------------------------------
    // Property Validation & Application
    // -------------------------------------------------------------------------

    private fun isScrollType(type: String): Boolean =
        type == "UIScrollView" || type == "ScrollView"

    private fun isSupportedViewType(type: String): Boolean =
        isTextType(type) || isSelectableTextType(type) || isEditableTextType(type) || isButtonType(type) || isContainerType(type) || isScrollType(type)

    private fun isEditableTextType(type: String): Boolean =
        type == "UITextField" || type == "NativelyTextView"

    private fun isSelectableTextType(type: String): Boolean =
        type == "UITextView"

    private fun isTextType(type: String): Boolean =
        type == "UILabel" || type == "TextView" || type == "Text"

    private fun isAnyTextType(type: String): Boolean =
        isTextType(type) || isSelectableTextType(type) || isEditableTextType(type)

    private fun isButtonType(type: String): Boolean =
        type == "UIButton" || type == "Button"

    private fun isContainerType(type: String): Boolean =
        type == "UIView" || type == "ViewGroup" || type == "FrameLayout" || type == "View" || isScrollType(type)

    private fun isValidEventForType(type: String?, eventType: String): Boolean {
        if (eventType == "navigation" && type == "UIView") return true
        if (eventType == "onTap") return true
        if (eventType == "onPressed" && type != null && isButtonType(type)) return true
        if (eventType == "scroll" && type != null && isScrollType(type)) return true
        if (eventType == "scrollAnimationEnd" && type != null && isScrollType(type)) return true
        if (eventType in setOf("edit", "submit", "focusChange") && type != null && isEditableTextType(type)) return true
        return false
    }

    private fun validatePropertyType(viewType: String?, name: String, value: NativelyValue): Boolean {
        return when (name) {
            "backgroundColor" -> value is NativelyValue.ColorValue || value is NativelyValue.NullValue
            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> value.value in 0.0..1.0
                is NativelyValue.NullValue -> true
                else -> false
            }
            "hidden" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "text" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue ||
                        value is NativelyValue.AttributedTextValue ||
                        value is NativelyValue.NullValue)
            "title" -> (viewType == null || isButtonType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "textColor" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.ColorValue || value is NativelyValue.NullValue)
            "fontSize" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue)
            "fontWeight" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value in 100..900) || value is NativelyValue.NullValue)
            "fontStyle" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "fontFamily" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "textAlign" -> (viewType == null || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value in 0L..2L) || value is NativelyValue.NullValue)
            "interactiveSelectionEnabled" -> (viewType == null || isSelectableTextType(viewType)) &&
                    (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "semanticsLabel" -> (viewType == null || isAnyTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "borderWidth" -> (value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue
            "borderColor" -> value is NativelyValue.ColorValue || value is NativelyValue.NullValue
            "borderStyle" -> value is NativelyValue.IntValue || value is NativelyValue.NullValue
            "borders" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "borderRadius" -> (value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue
            "borderRadiusCorners" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "shape" -> (value is NativelyValue.IntValue && value.value in 0L..2L) || value is NativelyValue.NullValue
            "clipOval" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "clipBehavior" -> (value is NativelyValue.IntValue && value.value in 0L..1L) || value is NativelyValue.NullValue
            "transform" -> when (value) {
                is NativelyValue.StringValue -> isSupported2dTransform(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "transformAlignment", "transformOrigin" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "transformHitTests" -> (value is NativelyValue.BoolValue && value.value) || value is NativelyValue.NullValue
            "gradientType" -> when (value) {
                is NativelyValue.StringValue -> isSupportedGradientDescriptor(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "gradientColors", "gradientStops" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "shadows" -> when (value) {
                is NativelyValue.StringValue -> hasOnlyNormalBlurStyles(value.value)
                is NativelyValue.NullValue -> true
                else -> false
            }
            "imageUri" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "imageFit" -> (value is NativelyValue.IntValue && value.value in 0L..6L) || value is NativelyValue.NullValue
            "imageRepeat" -> (value is NativelyValue.IntValue && value.value in 0L..3L) || value is NativelyValue.NullValue
            "imageOpacity" -> (value is NativelyValue.DoubleValue && value.value in 0.0..1.0) || value is NativelyValue.NullValue
            "imageScale" -> (value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue
            "imageAlignment" -> value is NativelyValue.StringValue || value is NativelyValue.NullValue
            "backgroundBlendMode" -> value is NativelyValue.NullValue
            "isForeground" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "scrollDirection" -> (value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue
            "keyboardDismissBehavior" -> (viewType == null || isScrollType(viewType)) &&
                ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "reverse" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "textDirection" ->
                (viewType == null || isScrollType(viewType) || isAnyTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && (value.value == 0L || value.value == 1L)) || value is NativelyValue.NullValue)
            "contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax" -> (value is NativelyValue.DoubleValue && !value.value.isNaN() && !value.value.isInfinite() && value.value >= 0.0) || value is NativelyValue.NullValue
            "scrollEnabled", "scrollbarVisible" -> value is NativelyValue.BoolValue || value is NativelyValue.NullValue
            "placeholder" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "placeholderColor" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.ColorValue || value is NativelyValue.NullValue)
            "placeholderFontSize" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.DoubleValue && value.value > 0.0) || value is NativelyValue.NullValue)
            "placeholderFontWeight" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 100..900) || value is NativelyValue.NullValue)
            "placeholderFontStyle" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..1L) || value is NativelyValue.NullValue)
            "placeholderFontFamily" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    ((value is NativelyValue.DoubleValue && value.value >= 0.0) || value is NativelyValue.NullValue)
            "isFocused", "readOnly", "obscureText", "autocorrect", "enableSuggestions",
            "numberSigned", "numberDecimal", "enabled", "selectAllOnFocus" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "keyboardType" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..12L) || value is NativelyValue.NullValue)
            "textInputAction" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && (value.value in 0L..7L || value.value == 12L)) || value is NativelyValue.NullValue)
            "textCapitalization" -> (viewType == null || isEditableTextType(viewType)) &&
                ((value is NativelyValue.IntValue && value.value in 0L..3L) || value is NativelyValue.NullValue)
            "selectionBase", "selectionExtent", "composingStart", "composingEnd" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    ((value is NativelyValue.IntValue && value.value >= -1L) || value is NativelyValue.NullValue)
            "autofillEnabled" -> (viewType == null || isEditableTextType(viewType)) &&
                (value is NativelyValue.BoolValue || value is NativelyValue.NullValue)
            "autofillHints", "autofillGroupId" ->
                (viewType == null || isEditableTextType(viewType)) &&
                    (value is NativelyValue.StringValue || value is NativelyValue.NullValue)
            "finishAutofillContext" -> (viewType == null || isContainerType(viewType)) &&
                value is NativelyValue.StringValue &&
                (value.value == "commit" || value.value == "cancel")
            else -> false
        }
    }

    private fun isSupported2dTransform(serialized: String): Boolean {
        val m = serialized.split(',').mapNotNull { it.toDoubleOrNull() }
        if (m.size != 16 || m.any { !it.isFinite() }) return false
        val e = 1e-9
        if (kotlin.math.abs(m[2]) > e || kotlin.math.abs(m[3]) > e ||
            kotlin.math.abs(m[6]) > e || kotlin.math.abs(m[7]) > e ||
            kotlin.math.abs(m[8]) > e || kotlin.math.abs(m[9]) > e ||
            kotlin.math.abs(m[10] - 1.0) > e || kotlin.math.abs(m[11]) > e ||
            kotlin.math.abs(m[14]) > e || kotlin.math.abs(m[15] - 1.0) > e) return false
        return kotlin.math.abs(m[0] * m[4] + m[1] * m[5]) <= e
    }

    private fun isSupportedGradientDescriptor(descriptor: String): Boolean {
        val p = descriptor.split(',')
        fun tileAt(index: Int) = p.getOrNull(index)?.toIntOrNull() == 0
        return when (p.firstOrNull()) {
            "linear" -> p.size in 6..7 && tileAt(5)
            "radial" -> p.size in 8..9 && tileAt(7) &&
                p[1].toDoubleOrNull() == p[4].toDoubleOrNull() &&
                p[2].toDoubleOrNull() == p[5].toDoubleOrNull() &&
                p[6].toDoubleOrNull() == 0.0
            "sweep" -> p.size in 6..7 && tileAt(5) &&
                ((p[4].toDoubleOrNull() ?: return false) -
                    (p[3].toDoubleOrNull() ?: return false) - 2.0 * Math.PI).let { kotlin.math.abs(it) <= 1e-9 }
            else -> false
        }
    }

    private fun hasOnlyNormalBlurStyles(serialized: String): Boolean =
        serialized.split(';').all { record ->
            val parts = record.split(',')
            parts.size >= 4 && (parts.getOrNull(5)?.toIntOrNull() ?: 0) == 0
        }


    private fun applyProperty(view: View, nodeId: Long, name: String, value: NativelyValue) {
        when (name) {
            "backgroundColor" -> when (value) {
                is NativelyValue.ColorValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundColor = value.argb
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundColor = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "opacity" -> when (value) {
                is NativelyValue.DoubleValue -> view.alpha = value.value.toFloat()
                is NativelyValue.NullValue -> view.alpha = 1.0f
                else -> {}
            }

            "hidden" -> when (value) {
                is NativelyValue.BoolValue -> view.visibility = if (value.value) View.INVISIBLE else View.VISIBLE
                is NativelyValue.NullValue -> view.visibility = View.VISIBLE
                else -> {}
            }

            "text" -> when (value) {
                is NativelyValue.StringValue -> {
                    if (view is NativelyEditText) {
                        view.isProgrammaticUpdate = true
                        try {
                            if (view.text?.toString() != value.value) {
                                // Keep the live Editable/InputConnection during formatter
                                // corrections; setText restarts the IME and drops queued input.
                                view.editableText.replace(0, view.length(), value.value)
                            }
                        } finally {
                            view.isProgrammaticUpdate = false
                        }
                    } else {
                        (view as? TextView)?.text = value.value
                    }
                }
                is NativelyValue.AttributedTextValue -> {
                    (view as? TextView)?.let { tv ->
                        tv.text = NativelyTextStyleResolver.buildSpannable(
                            value.value,
                            contextProvider(),
                            density
                        )
                    }
                }
                is NativelyValue.NullValue -> (view as? TextView)?.text = ""
                else -> {}
            }

            "title" -> when (value) {
                is NativelyValue.StringValue -> (view as? Button)?.text = value.value
                is NativelyValue.NullValue -> (view as? Button)?.text = ""
                else -> {}
            }

            "textColor" -> when (value) {
                is NativelyValue.ColorValue -> (view as? TextView)?.setTextColor(NativelyTextStyleResolver.resolveColor(value.argb))
                is NativelyValue.NullValue -> (view as? TextView)?.setTextColor(Color.BLACK)
                else -> {}
            }

            "fontSize" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.size = 14.0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontWeight" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.weight = 400
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontStyle" -> when (value) {
                is NativelyValue.IntValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = value.value.toInt()
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.style = 0
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "fontFamily" -> when (value) {
                is NativelyValue.StringValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = value.value
                    updateTextViewFont(view, style)
                }
                is NativelyValue.NullValue -> {
                    val style = textStyles.getOrPut(nodeId) { TextViewStyle() }
                    style.family = null
                    updateTextViewFont(view, style)
                }
                else -> {}
            }

            "textAlign" -> when (value) {
                is NativelyValue.IntValue -> {
                    val hGravity = when (value.value) {
                        0L -> Gravity.LEFT
                        1L -> Gravity.RIGHT
                        2L -> Gravity.CENTER_HORIZONTAL
                        else -> Gravity.START
                    }
                    (view as? TextView)?.let { tv ->
                        tv.gravity = (tv.gravity and Gravity.VERTICAL_GRAVITY_MASK) or hGravity
                    }
                }
                is NativelyValue.NullValue -> {
                    (view as? TextView)?.let { tv ->
                        tv.gravity = (tv.gravity and Gravity.VERTICAL_GRAVITY_MASK) or Gravity.START
                    }
                }
                else -> {}
            }

            "interactiveSelectionEnabled" -> when (value) {
                is NativelyValue.BoolValue -> {
                    (view as? NativelySelectableTextView)?.let { selectable ->
                        selectable.setTextIsSelectable(value.value)
                        // setTextIsSelectable(false) may restore TextView's prior
                        // clickable state. Keep an admitted onTap callback live
                        // without re-enabling long-press selection.
                        if (registeredEvents.any {
                                it.nodeId == nodeId &&
                                    it.eventType != "scroll" &&
                                    it.eventType != "scrollAnimationEnd"
                            }) {
                            selectable.isClickable = true
                        }
                    }
                }
                is NativelyValue.NullValue ->
                    (view as? NativelySelectableTextView)?.setTextIsSelectable(true)
                else -> {}
            }

            "placeholder" -> when (value) {
                is NativelyValue.StringValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.nativelyPlaceholder = value.value
                    editor.rebuildPlaceholder(density)
                }
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.nativelyPlaceholder = null
                    editor.rebuildPlaceholder(density)
                }
                else -> {}
            }
            "placeholderColor", "placeholderFontSize", "placeholderFontWeight",
            "placeholderFontStyle", "placeholderFontFamily" ->
                applyPlaceholderStyle(view as? NativelyEditText, name, value)
            "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom" ->
                applyEditableContentPadding(view as? NativelyEditText, name, value)
            "isFocused" -> when (value) {
                is NativelyValue.BoolValue ->
                    (view as? NativelyEditText)?.setNativeFocus(value.value)
                is NativelyValue.NullValue ->
                    (view as? NativelyEditText)?.setNativeFocus(false)
                else -> {}
            }
            "readOnly" -> when (value) {
                is NativelyValue.BoolValue -> (view as? NativelyEditText)?.setReadOnly(value.value)
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.setReadOnly(false)
                else -> {}
            }
            "enabled" -> when (value) {
                is NativelyValue.BoolValue -> view.isEnabled = value.value
                is NativelyValue.NullValue -> view.isEnabled = true
                else -> {}
            }
            "obscureText" -> when (value) {
                is NativelyValue.BoolValue -> (view as? NativelyEditText)?.setObscureText(value.value)
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.setObscureText(false)
                else -> {}
            }
            "keyboardType", "numberSigned", "numberDecimal", "textCapitalization",
            "autocorrect", "enableSuggestions" -> applyEditableInputType(view as? NativelyEditText, name, value)
            "textInputAction" -> when (value) {
                is NativelyValue.IntValue -> (view as? NativelyEditText)?.setTextInputAction(value.value.toInt())
                is NativelyValue.NullValue -> (view as? NativelyEditText)?.let { editor ->
                    editor.setTextInputAction(if (editor.nativelySingleLine) 2 else 12)
                }
                else -> {}
            }
            "selectionBase", "selectionExtent", "composingStart", "composingEnd" -> {
                val editor = view as? NativelyEditText
                val offset = (value as? NativelyValue.IntValue)?.value?.toInt() ?: -1
                when (name) {
                    "selectionBase" -> editor?.desiredSelectionBase = offset
                    "selectionExtent" -> editor?.desiredSelectionExtent = offset
                    "composingStart" -> editor?.desiredComposingStart = offset
                    "composingEnd" -> editor?.desiredComposingEnd = offset
                }
                // Applied atomically once after the complete mutation batch.
            }
            "selectAllOnFocus" -> {
                val enabled = (value as? NativelyValue.BoolValue)?.value ?: false
                (view as? NativelyEditText)?.setSelectAllOnFocus(enabled)
            }
            "autofillEnabled" -> {
                val editor = view as? NativelyEditText
                val enabled = (value as? NativelyValue.BoolValue)?.value ?: false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    editor?.importantForAutofill = if (enabled) {
                        View.IMPORTANT_FOR_AUTOFILL_YES
                    } else {
                        View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
                    }
                    if (!enabled) editor?.setAutofillHints(null)
                }
            }
            "autofillHints" -> {
                val editor = view as? NativelyEditText
                val canonical = when (value) {
                    is NativelyValue.StringValue -> parseAutofillHints(value.value)
                    else -> emptyList()
                }
                editor?.nativelyAutofillHints = canonical
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    editor?.setAutofillHints(
                        *canonical.map(::mapAndroidAutofillHint).toTypedArray()
                    )
                }
            }
            "autofillGroupId" -> {
                (view as? NativelyEditText)?.nativelyAutofillGroupId =
                    (value as? NativelyValue.StringValue)?.value
            }
            "finishAutofillContext" -> {
                lastAutofillContextAction = (value as? NativelyValue.StringValue)?.value
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val manager = view.context.getSystemService(AutofillManager::class.java)
                    when (lastAutofillContextAction) {
                        "commit" -> manager?.commit()
                        "cancel" -> manager?.cancel()
                    }
                }
            }
            "semanticsLabel" -> when (value) {
                is NativelyValue.StringValue -> view.contentDescription = value.value
                is NativelyValue.NullValue -> view.contentDescription = null
                else -> {}
            }

            "borderWidth" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderWidth = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderWidth = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderColor" -> when (value) {
                is NativelyValue.ColorValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderColor = value.argb
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderColor = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderStyle" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderStyle = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderStyle = 1
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borders" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val sideStrings = value.value.split(";")
                    if (sideStrings.size == 4) {
                        fun parseSide(str: String): BorderSideConfig {
                            val parts = str.split(",")
                            if (parts.size == 3) {
                                val w = parts[0].toDoubleOrNull() ?: 0.0
                                val c = parts[1].toLongOrNull() ?: 0L
                                val st = parts[2].toIntOrNull() ?: 1
                                return BorderSideConfig(w, c, st)
                            }
                            return BorderSideConfig()
                        }
                        state.perSideBorders = arrayOf(
                            parseSide(sideStrings[0]),
                            parseSide(sideStrings[1]),
                            parseSide(sideStrings[2]),
                            parseSide(sideStrings[3])
                        )
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.perSideBorders = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderRadius" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadius = value.value
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadius = 0.0
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "borderRadiusCorners" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val corners = value.value.split(",").mapNotNull { it.toFloatOrNull() }
                    if (corners.size == 8) {
                        state.borderRadiusCorners = corners.toFloatArray()
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.borderRadiusCorners = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "shape" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shape = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shape = 0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "clipOval" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isClipOval = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isClipOval = false
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "clipBehavior" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.clipBehavior = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.clipBehavior = 0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientType" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientType = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientType = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientColors" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientColors = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientColors = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "gradientStops" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientStops = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.gradientStops = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "shadows" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val parts = value.value.split(";")
                    val list = ArrayList<ShadowConfig>()
                    for (item in parts) {
                        val sub = item.split(",")
                        if (sub.size >= 5) {
                            val color = sub[0].toLongOrNull() ?: 0L
                            val dx = sub[1].toDoubleOrNull() ?: 0.0
                            val dy = sub[2].toDoubleOrNull() ?: 0.0
                            val blur = sub[3].toDoubleOrNull() ?: 0.0
                            val spread = if (sub.size >= 6) sub[4].toDoubleOrNull() ?: 0.0 else 0.0
                            val style = if (sub.size >= 6) sub[5].toIntOrNull() ?: 0 else 0
                            list.add(ShadowConfig(color, dx, dy, blur, spread, style))
                        }
                    }
                    state.shadows = list
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.shadows.clear()
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageUri" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageUri = value.value
                    loadImage(value.value, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageUri = null
                    state.bitmap = null
                    state.imageError = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageFit" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageFit = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageFit = 6
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageRepeat" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageRepeat = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageRepeat = 3
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageOpacity" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageOpacity = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageOpacity = 1.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageScale" -> when (value) {
                is NativelyValue.DoubleValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageScale = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageScale = 1.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "imageAlignment" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.imageAlignment = p[0] to p[1]
                    }
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.imageAlignment = 0.0 to 0.0
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "backgroundBlendMode" -> when (value) {
                is NativelyValue.IntValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundBlendMode = value.value.toInt()
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.backgroundBlendMode = null
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "isForeground" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isForeground = value.value
                    applyDecoration(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.isForeground = false
                    applyDecoration(view, nodeId)
                }
                else -> {}
            }

            "transform" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.rawTransformString = value.value
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.rawTransformString = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformAlignment" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.transformAlignment = p[0] to p[1]
                    }
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformAlignment = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformOrigin" -> when (value) {
                is NativelyValue.StringValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    val p = value.value.split(",").mapNotNull { it.toDoubleOrNull() }
                    if (p.size == 2) {
                        state.transformOrigin = p[0] to p[1]
                    }
                    applyTransform(view, nodeId)
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformOrigin = null
                    applyTransform(view, nodeId)
                }
                else -> {}
            }

            "transformHitTests" -> when (value) {
                is NativelyValue.BoolValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformHitTests = value.value
                }
                is NativelyValue.NullValue -> {
                    val state = getOrCreateDecorationState(nodeId)
                    state.transformHitTests = true
                }
                else -> {}
            }

            "scrollDirection" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.IntValue -> view.scrollDirection = value.value.toInt()
                    is NativelyValue.NullValue -> view.scrollDirection = 0
                    else -> {}
                }
            }

            "keyboardDismissBehavior" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.IntValue -> view.keyboardDismissBehavior = value.value.toInt()
                    is NativelyValue.NullValue -> view.keyboardDismissBehavior = 0
                    else -> {}
                }
            }

            "reverse" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.isReverse = value.value
                    is NativelyValue.NullValue -> view.isReverse = false
                    else -> {}
                }
            }

            "textDirection" -> when (view) {
                is NativelyScrollView -> when (value) {
                    is NativelyValue.IntValue -> view.logicalTextDirection = value.value.toInt()
                    is NativelyValue.NullValue -> view.logicalTextDirection = 1
                    else -> {}
                }
                is TextView -> {
                    when (value) {
                        is NativelyValue.IntValue -> {
                            val isRtl = value.value == 0L
                            // Flutter TextDirection is explicit paragraph direction.
                            // Set both Android textDirection (bidi heuristic) and
                            // layoutDirection so START/END gravity and paragraph
                            // direction resolve consistently on the native view.
                            view.textDirection = if (isRtl) {
                                View.TEXT_DIRECTION_RTL
                            } else {
                                View.TEXT_DIRECTION_LTR
                            }
                            view.layoutDirection = if (isRtl) {
                                View.LAYOUT_DIRECTION_RTL
                            } else {
                                View.LAYOUT_DIRECTION_LTR
                            }
                        }
                        is NativelyValue.NullValue -> {
                            view.textDirection = View.TEXT_DIRECTION_INHERIT
                            view.layoutDirection = View.LAYOUT_DIRECTION_INHERIT
                        }
                        else -> {}
                    }
                }
            }

            "contentWidth" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.contentWidth = value.value
                    is NativelyValue.NullValue -> view.contentWidth = 0.0
                    else -> {}
                }
            }

            "contentHeight" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.contentHeight = value.value
                    is NativelyValue.NullValue -> view.contentHeight = 0.0
                    else -> {}
                }
            }

            "preparedScrollMin" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.preparedScrollMin = value.value
                    is NativelyValue.NullValue -> view.preparedScrollMin = 0.0
                    else -> {}
                }
            }

            "preparedScrollMax" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.DoubleValue -> view.preparedScrollMax = value.value
                    is NativelyValue.NullValue -> view.preparedScrollMax = Double.MAX_VALUE
                    else -> {}
                }
            }

            "scrollEnabled" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.isScrollEnabled = value.value
                    is NativelyValue.NullValue -> view.isScrollEnabled = true
                    else -> {}
                }
            }

            "scrollbarVisible" -> if (view is NativelyScrollView) {
                when (value) {
                    is NativelyValue.BoolValue -> view.scrollbarVisible = value.value
                    is NativelyValue.NullValue -> view.scrollbarVisible = false
                    else -> {}
                }
            }
        }
    }

    fun applyDecoration(view: View, nodeId: Long) {
        val state = decorationStates[nodeId] ?: return
        val currentDensity = density
        val drawable = state.decorationDrawable ?: NativelyBoxDecorationDrawable(currentDensity).also {
            state.decorationDrawable = it
        }
        drawable.updateDensity(currentDensity)

        drawable.backgroundColor = state.backgroundColor?.toInt()
        drawable.shape = state.shape
        drawable.isClipOval = state.isClipOval
        drawable.borderRadius = NativelyDensity.toDevicePixels(state.borderRadius, currentDensity).toFloat()
        drawable.borderRadiusCorners = state.borderRadiusCorners?.map { NativelyDensity.toDevicePixels(it.toDouble(), currentDensity).toFloat() }?.toFloatArray()
        drawable.borderWidth = NativelyDensity.toDevicePixels(state.borderWidth ?: 0.0, currentDensity).toFloat()
        drawable.borderColor = state.borderColor?.toInt()
        drawable.borderStyle = state.borderStyle
        drawable.perSideBorders = state.perSideBorders
        drawable.gradientType = state.gradientType
        drawable.gradientColors = state.gradientColors?.split(",")?.mapNotNull { it.toLongOrNull()?.toInt() }?.toIntArray()
        drawable.gradientStops = state.gradientStops?.takeIf { it.isNotEmpty() }?.split(",")?.mapNotNull { it.toFloatOrNull() }?.toFloatArray()
        drawable.shadows = state.shadows
        drawable.bitmap = state.bitmap
        drawable.imageFit = state.imageFit
        drawable.imageRepeat = state.imageRepeat
        drawable.imageOpacity = state.imageOpacity.toFloat()
        drawable.imageScale = state.imageScale.toFloat()
        drawable.imageAlignment = state.imageAlignment
        drawable.backgroundBlendMode = state.backgroundBlendMode

        if (state.isForeground) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                view.foreground = drawable
            }
            if (view.background === drawable) {
                view.background = null
            }
        } else {
            view.background = drawable
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                if (view.foreground === drawable) {
                    view.foreground = null
                }
            }
        }
        (view as? NativelyEditText)?.applyContentPadding(currentDensity)

        // Clipping
        if (state.clipBehavior != 0) {
            if (state.shape == 1) {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        val shortestSide = Math.min(v.width, v.height)
                        val left = (v.width - shortestSide) / 2
                        val top = (v.height - shortestSide) / 2
                        outline.setOval(left, top, left + shortestSide, top + shortestSide)
                    }
                }
                view.clipToOutline = true
            } else if (state.shape == 2 || state.isClipOval) {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setOval(0, 0, v.width, v.height)
                    }
                }
                view.clipToOutline = true
            } else if (state.borderRadiusCorners != null) {
                // Asymmetric corners: delegate clip path to parent ViewGroup
                (view.parent as? NativelyViewGroup)?.setChildClipPath(view, drawable.currentPath)
                if (view is NativelyViewGroup) {
                    view.customClipPath = drawable.currentPath
                    view.clipBehavior = state.clipBehavior
                }
            } else if (state.borderRadius > 0.0) {
                val rPx = NativelyDensity.toDevicePixels(state.borderRadius, currentDensity).toFloat()
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setRoundRect(0, 0, v.width, v.height, rPx)
                    }
                }
                view.clipToOutline = true
            } else {
                view.outlineProvider = object : ViewOutlineProvider() {
                    override fun getOutline(v: View, outline: Outline) {
                        outline.setRect(0, 0, v.width, v.height)
                    }
                }
                view.clipToOutline = true
            }
            if (view is NativelyViewGroup) {
                view.clipBehavior = state.clipBehavior
            }
        } else {
            view.outlineProvider = ViewOutlineProvider.BACKGROUND
            view.clipToOutline = false
            (view.parent as? NativelyViewGroup)?.setChildClipPath(view, null)
            if (view is NativelyViewGroup) {
                view.clipBehavior = 0
                view.customClipPath = null
            }
        }
    }

    fun applyTransform(view: View, nodeId: Long) {
        val state = decorationStates[nodeId]
        val s = state?.rawTransformString
        if (s == null) {
            view.rotation = 0f
            view.scaleX = 1f
            view.scaleY = 1f
            view.translationX = 0f
            view.translationY = 0f
            return
        }

        val nums = s.split(",").mapNotNull { it.toDoubleOrNull() }
        if (nums.size != 16) return

        // Reject unsupported 3D / perspective transforms
        if (Math.abs(nums[2]) > 1e-5 || Math.abs(nums[6]) > 1e-5 ||
            Math.abs(nums[8]) > 1e-5 || Math.abs(nums[9]) > 1e-5 ||
            Math.abs(nums[10] - 1.0) > 1e-5 ||
            Math.abs(nums[3]) > 1e-5 || Math.abs(nums[7]) > 1e-5 ||
            Math.abs(nums[11]) > 1e-5 || Math.abs(nums[15] - 1.0) > 1e-5) {
            return
        }

        val a = nums[0]
        val b = nums[1]
        val c = nums[4]
        val d = nums[5]

        val det = a * d - b * c
        val rotRad: Double
        val sx: Float
        val sy: Float

        if (a < 0 && d >= 0 && det < 0) {
            sx = -Math.hypot(a, b).toFloat()
            sy = Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(-b, -a)
        } else if (d < 0 && a >= 0 && det < 0) {
            sx = Math.hypot(a, b).toFloat()
            sy = -Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(b, a)
        } else if (a < 0 && d < 0 && det > 0 && Math.abs(b) < 1e-6 && Math.abs(c) < 1e-6) {
            sx = a.toFloat()
            sy = d.toFloat()
            rotRad = 0.0
        } else {
            sx = Math.hypot(a, b).toFloat()
            sy = if (det < 0) -Math.hypot(c, d).toFloat() else Math.hypot(c, d).toFloat()
            rotRad = Math.atan2(b, a)
        }
        val rotDeg = Math.toDegrees(rotRad).toFloat()

        val currentDensity = density
        val tx = NativelyDensity.toDevicePixels(nums[12], currentDensity).toFloat()
        val ty = NativelyDensity.toDevicePixels(nums[13], currentDensity).toFloat()

        val width = view.width.toFloat()
        val height = view.height.toFloat()
        val align = state.transformAlignment
        val orig = state.transformOrigin

        val pivotX = if (align != null) {
            ((align.first + 1.0) / 2.0 * width).toFloat() + (orig?.let { NativelyDensity.toDevicePixels(it.first, currentDensity).toFloat() } ?: 0f)
        } else if (orig != null) {
            NativelyDensity.toDevicePixels(orig.first, currentDensity).toFloat()
        } else {
            0f
        }

        val pivotY = if (align != null) {
            ((align.second + 1.0) / 2.0 * height).toFloat() + (orig?.let { NativelyDensity.toDevicePixels(it.second, currentDensity).toFloat() } ?: 0f)
        } else if (orig != null) {
            NativelyDensity.toDevicePixels(orig.second, currentDensity).toFloat()
        } else {
            0f
        }

        view.pivotX = pivotX
        view.pivotY = pivotY
        view.rotation = rotDeg
        view.scaleX = sx
        view.scaleY = sy
        view.translationX = tx
        view.translationY = ty
    }

    private fun imageLogLabel(uri: String): String {
        if (!uri.startsWith("http://") && !uri.startsWith("https://")) {
            return uri
        }
        return try {
            val url = URL(uri)
            buildString {
                append(url.protocol)
                append("://")
                append(url.host)
                if (url.port != -1) {
                    append(":")
                    append(url.port)
                }
                append(url.path)
            }
        } catch (_: Throwable) {
            uri.substringBefore("?").substringBefore("#")
        }
    }

    private fun emitImageDiagnostic(nodeId: Long, message: String) {
        val dispatcher = eventDispatcher
        if (dispatcher != null) {
            dispatcher(
                nodeId,
                "__natively_diagnostic__",
                message.toByteArray(Charsets.UTF_8)
            )
            return
        }

        // Fallback for host-only tests or startup paths without a Dart callback.
        Log.e("NativelyImage", message)
    }

    private fun reportImageError(
        state: NodeDecorationState,
        nodeId: Long,
        uri: String,
        reason: String
    ) {
        val message = "Natively Image Error [node=$nodeId] ${imageLogLabel(uri)}: $reason"
        state.imageError = message
        emitImageDiagnostic(nodeId, message)
    }

    private fun decodeImageBytes(bytes: ByteArray): Bitmap? {
        if (bytes.isEmpty()) return null

        BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { return it }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            return try {
                val source = ImageDecoder.createSource(ByteBuffer.wrap(bytes))
                ImageDecoder.decodeBitmap(source) { decoder, _, _ ->
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                }
            } catch (_: Throwable) {
                null
            }
        }

        return null
    }

    private fun completeImageLoad(
        view: View,
        state: NodeDecorationState,
        nodeId: Long,
        uri: String,
        bitmap: Bitmap?
    ) {
        if (registry[nodeId] !== view || state.imageUri != uri) return

        if (bitmap == null) {
            reportImageError(
                state = state,
                nodeId = nodeId,
                uri = uri,
                reason = "Downloaded/read bytes could not be decoded as a supported image."
            )
        } else {
            state.bitmap = bitmap
            state.imageError = null
        }
        applyDecoration(view, nodeId)
    }

    private fun loadImage(uri: String, nodeId: Long) {
        val view = registry[nodeId] ?: return
        val state = getOrCreateDecorationState(nodeId)

        // A new provider must not leave the previous provider's bitmap visible.
        state.bitmap = null
        state.imageError = null

        when {
            uri.startsWith("memory:") -> {
                val base64 = uri.removePrefix("memory:")
                try {
                    val bytes = Base64.decode(base64, Base64.DEFAULT)
                    val bitmap = decodeImageBytes(bytes)
                    if (bitmap == null) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "MemoryImage bytes are not a decodable image."
                        )
                    } else {
                        state.bitmap = bitmap
                    }
                } catch (error: Throwable) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "MemoryImage base64 payload is invalid (${error.message ?: error.javaClass.simpleName})."
                    )
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("file://") -> {
                val path = uri.removePrefix("file://")
                val file = java.io.File(path)
                if (!file.isFile) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "FileImage path does not exist or is not a file: \"$path\"."
                    )
                } else {
                    val bitmap = try {
                        decodeImageBytes(file.readBytes())
                    } catch (error: Throwable) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "Failed to read FileImage \"$path\" (${error.message ?: error.javaClass.simpleName})."
                        )
                        null
                    }
                    if (bitmap != null) {
                        state.bitmap = bitmap
                    } else if (state.imageError == null) {
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "FileImage \"$path\" could not be decoded."
                        )
                    }
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("asset://") -> {
                val assetName = uri.removePrefix("asset://")
                val context = contextProvider()
                if (context == null) {
                    reportImageError(
                        state,
                        nodeId,
                        uri,
                        "Android Context is unavailable while resolving asset \"$assetName\"."
                    )
                } else {
                    val candidates = listOf(
                        "natively_assets/$assetName",
                        assetName,
                    ).distinct()
                    var bytes: ByteArray? = null
                    var lastError: Throwable? = null
                    for (candidate in candidates) {
                        try {
                            bytes = context.assets.open(candidate).use { it.readBytes() }
                            break
                        } catch (error: Throwable) {
                            lastError = error
                        }
                    }

                    val assetBytes = bytes
                    if (assetBytes == null) {
                        val errorDetail =
                            lastError?.message ?: lastError?.javaClass?.simpleName ?: "not found"
                        reportImageError(
                            state,
                            nodeId,
                            uri,
                            "Asset \"$assetName\" was not found/read from the Android asset bundle. " +
                                "Declare it under natively.assets in pubspec.yaml and rerun " +
                                "natively run/build, or provide it as a native Android asset. " +
                                "($errorDetail)"
                        )
                    } else {
                        val bitmap = decodeImageBytes(assetBytes)
                        if (bitmap == null) {
                            reportImageError(
                                state,
                                nodeId,
                                uri,
                                "Asset \"$assetName\" exists but could not be decoded as an image."
                            )
                        } else {
                            state.bitmap = bitmap
                        }
                    }
                }
                applyDecoration(view, nodeId)
            }

            uri.startsWith("http://") || uri.startsWith("https://") -> {
                // Clear any previous image immediately while the new request resolves.
                applyDecoration(view, nodeId)

                Thread {
                    var conn: HttpURLConnection? = null
                    try {
                        conn = URL(uri).openConnection() as HttpURLConnection
                        conn.doInput = true
                        conn.instanceFollowRedirects = true
                        conn.connectTimeout = 15_000
                        conn.readTimeout = 20_000
                        conn.setRequestProperty(
                            "Accept",
                            "image/png,image/jpeg,image/webp,image/gif,*/*;q=0.5"
                        )
                        conn.setRequestProperty("User-Agent", "Natively/0.1")
                        conn.connect()

                        val status = conn.responseCode
                        val contentType = conn.contentType ?: "unknown"
                        if (status !in 200..299) {
                            Handler(Looper.getMainLooper()).post {
                                if (registry[nodeId] === view && state.imageUri == uri) {
                                    reportImageError(
                                        state,
                                        nodeId,
                                        uri,
                                        "NetworkImage request failed with HTTP $status " +
                                            "(Content-Type: $contentType)."
                                    )
                                    applyDecoration(view, nodeId)
                                }
                            }
                            return@Thread
                        }

                        val bytes = conn.inputStream.use { it.readBytes() }
                        val bitmap = decodeImageBytes(bytes)

                        Handler(Looper.getMainLooper()).post {
                            if (registry[nodeId] === view && state.imageUri == uri) {
                                if (bitmap == null) {
                                    reportImageError(
                                        state,
                                        nodeId,
                                        uri,
                                        "NetworkImage response could not be decoded " +
                                            "(HTTP $status, Content-Type: $contentType, ${bytes.size} bytes)."
                                    )
                                    applyDecoration(view, nodeId)
                                } else {
                                    state.bitmap = bitmap
                                    state.imageError = null
                                    applyDecoration(view, nodeId)
                                }
                            }
                        }
                    } catch (error: Throwable) {
                        Handler(Looper.getMainLooper()).post {
                            if (registry[nodeId] === view && state.imageUri == uri) {
                                reportImageError(
                                    state,
                                    nodeId,
                                    uri,
                                    "NetworkImage request failed " +
                                        "(${error.message ?: error.javaClass.simpleName})."
                                )
                                applyDecoration(view, nodeId)
                            }
                        }
                    } finally {
                        conn?.disconnect()
                    }
                }.start()
            }

            else -> {
                reportImageError(
                    state,
                    nodeId,
                    uri,
                    "Unsupported image URI scheme."
                )
                applyDecoration(view, nodeId)
            }
        }
    }

    // -------------------------------------------------------------------------
    // Transaction-local Native View Recycling
    // -------------------------------------------------------------------------

    private fun recyclingKeyForType(type: String): String? = when {
        isScrollType(type) -> null
        isButtonType(type) -> "UIButton"
        isSelectableTextType(type) -> "UITextView"
        isTextType(type) -> "UILabel"
        type == "UIView" -> "UIView"
        else -> null
    }

    private fun recyclingKeyForView(view: View): String? = when (view) {
        is NativelyScrollView -> null
        is NativelyEditText -> null
        is Button -> "UIButton"
        is NativelySelectableTextView -> "UITextView"
        is TextView -> "UILabel"
        is NativelyViewGroup -> "UIView"
        else -> null
    }

    private fun captureRecyclableDefaults(view: View) {
        if (recyclableViewDefaults.containsKey(view)) return
        val textView = view as? TextView
        recyclableViewDefaults[view] = RecyclableViewDefaults(
            background = view.background,
            foreground = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) view.foreground else null,
            alpha = view.alpha,
            visibility = view.visibility,
            isEnabled = view.isEnabled,
            isClickable = view.isClickable,
            isFocusable = view.isFocusable,
            isLongClickable = view.isLongClickable,
            clipToOutline = view.clipToOutline,
            outlineProvider = view.outlineProvider,
            textColors = textView?.textColors,
            typeface = textView?.typeface,
            textSizePx = textView?.textSize,
            includeFontPadding = textView?.includeFontPadding,
            gravity = textView?.gravity,
            paddingLeft = view.paddingLeft,
            paddingTop = view.paddingTop,
            paddingRight = view.paddingRight,
            paddingBottom = view.paddingBottom,
        )
    }

    /**
     * Scrubs all admitted mutable state before a physical View is rebound to a
     * different logical NativeNodeId. This preserves Dart lifecycle semantics:
     * logical Elements/State are still destroyed normally; only the detached
     * platform object is recycled.
     */
    private fun resetRecyclableView(view: View) {
        (view.parent as? ViewGroup)?.removeView(view)
        view.setOnClickListener(null)
        view.clearAnimation()
        // Android View.setLayoutParams does not accept null. Recycled views may
        // still carry the previous logical child's Natively layout metadata, so
        // replace it with neutral host-owned params before rebinding. A later
        // SetFrame mutation will populate the real Dart-owned geometry.
        if (view.layoutParams != null) {
            view.layoutParams = NativelyViewGroup.LayoutParams()
        }

        val defaults = recyclableViewDefaults[view]
        view.background = defaults?.background
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            view.foreground = defaults?.foreground
        }
        view.alpha = defaults?.alpha ?: 1.0f
        view.visibility = defaults?.visibility ?: View.VISIBLE
        view.isEnabled = defaults?.isEnabled ?: true
        view.isClickable = defaults?.isClickable ?: false
        view.isFocusable = defaults?.isFocusable ?: false
        view.isLongClickable = defaults?.isLongClickable ?: false
        view.isSelected = false
        view.isActivated = false
        view.isPressed = false
        view.contentDescription = null

        view.rotation = 0.0f
        view.rotationX = 0.0f
        view.rotationY = 0.0f
        view.scaleX = 1.0f
        view.scaleY = 1.0f
        view.translationX = 0.0f
        view.translationY = 0.0f
        view.pivotX = 0.0f
        view.pivotY = 0.0f

        view.clipToOutline = defaults?.clipToOutline ?: false
        view.outlineProvider = defaults?.outlineProvider ?: ViewOutlineProvider.BACKGROUND

        if (view is NativelyViewGroup) {
            view.removeAllViews()
            view.clipBehavior = 0
            view.customClipPath = null
            view.childClipPaths.clear()
        }

        if (view is TextView) {
            if (view is NativelySelectableTextView) {
                view.setTextIsSelectable(true)
            }
            view.text = ""
            defaults?.textColors?.let { view.setTextColor(it) }
            view.typeface = defaults?.typeface
            defaults?.textSizePx?.let {
                view.setTextSize(TypedValue.COMPLEX_UNIT_PX, it)
            }
            defaults?.includeFontPadding?.let { view.includeFontPadding = it }
            defaults?.gravity?.let { view.gravity = it }
            view.textDirection = View.TEXT_DIRECTION_INHERIT
            view.setPadding(
                defaults?.paddingLeft ?: 0,
                defaults?.paddingTop ?: 0,
                defaults?.paddingRight ?: 0,
                defaults?.paddingBottom ?: 0,
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && view !is Button) {
                view.breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                view.hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
            }
        }
    }

    private fun createPlatformView(context: Context, type: String, density: Float): View {
        val view: View = when {
            isEditableTextType(type) -> NativelyEditText(context).apply {
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                nativelySingleLine = type == "UITextField"
                isSingleLine = nativelySingleLine
                if (!nativelySingleLine) {
                    gravity = (gravity and Gravity.VERTICAL_GRAVITY_MASK.inv()) or Gravity.TOP
                }
                nativelyKeyboardType = if (nativelySingleLine) 0 else 1
                nativelyTextInputAction = if (nativelySingleLine) 2 else 12
                rebuildInputType()
                setTextInputAction(nativelyTextInputAction)
            }
            isSelectableTextType(type) -> NativelySelectableTextView(context).apply {
                setTextIsSelectable(true)
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                }
            }
            isTextType(type) -> TextView(context).apply {
                setPadding(0, 0, 0, 0)
                includeFontPadding = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    breakStrategy = Layout.BREAK_STRATEGY_SIMPLE
                    hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
                }
            }
            isButtonType(type) -> Button(context).apply {
                setPadding(0, 0, 0, 0)
            }
            isScrollType(type) -> NativelyScrollView(context).apply {
                this.density = density
            }
            else -> NativelyViewGroup(context)
        }

        if (recyclingKeyForType(type) != null) {
            captureRecyclableDefaults(view)
        }
        return view
    }

    fun cleanupNodeResources(nodeId: Long) {
        val view = registry[nodeId]
        (view as? NativelyScrollView)?.cleanup()
        (view as? NativelyEditText)?.cleanup()
        val state = decorationStates.remove(nodeId)
        if (state != null) {
            state.bitmap = null
            state.decorationDrawable = null
        }
        if (view != null) {
            (view.parent as? NativelyViewGroup)?.setChildClipPath(view, null)
        }
    }



    private fun updateTextViewFont(view: View, style: TextViewStyle) {
        val textView = view as? TextView ?: return
        NativelyTextStyleResolver.applyMetricStyle(
            textView = textView,
            context = contextProvider(),
            fontFamily = style.family,
            fontSize = style.size,
            fontWeight = style.weight,
            fontStyle = style.style,
            density = density
        )
    }

    private fun applyPlaceholderStyle(
        editor: NativelyEditText?,
        name: String,
        value: NativelyValue
    ) {
        editor ?: return
        when (name) {
            "placeholderColor" -> editor.nativelyPlaceholderColor =
                (value as? NativelyValue.ColorValue)?.argb
            "placeholderFontSize" -> editor.nativelyPlaceholderFontSize =
                (value as? NativelyValue.DoubleValue)?.value
            "placeholderFontWeight" -> editor.nativelyPlaceholderFontWeight =
                (value as? NativelyValue.IntValue)?.value?.toInt()
            "placeholderFontStyle" -> editor.nativelyPlaceholderFontStyle =
                (value as? NativelyValue.IntValue)?.value?.toInt()
            "placeholderFontFamily" -> editor.nativelyPlaceholderFontFamily =
                (value as? NativelyValue.StringValue)?.value
        }
        editor.rebuildPlaceholder(density)
    }

    private fun applyEditableContentPadding(
        editor: NativelyEditText?,
        name: String,
        value: NativelyValue
    ) {
        editor ?: return
        if (value is NativelyValue.NullValue) {
            editor.resetContentPadding(name)
            editor.applyContentPadding(density)
            return
        }
        val amount = (value as? NativelyValue.DoubleValue)?.value ?: return
        when (name) {
            "contentPaddingLeft" -> editor.nativelyContentPaddingLeft = amount
            "contentPaddingTop" -> editor.nativelyContentPaddingTop = amount
            "contentPaddingRight" -> editor.nativelyContentPaddingRight = amount
            "contentPaddingBottom" -> editor.nativelyContentPaddingBottom = amount
        }
        editor.applyContentPadding(density)
    }

    private fun applyEditableInputType(editor: NativelyEditText?, name: String, value: NativelyValue) {
        editor ?: return
        when (name) {
            "keyboardType" -> editor.nativelyKeyboardType =
                (value as? NativelyValue.IntValue)?.value?.toInt()
                    ?: if (editor.nativelySingleLine) 0 else 1
            "numberSigned" -> editor.numberSigned = (value as? NativelyValue.BoolValue)?.value ?: false
            "numberDecimal" -> editor.numberDecimal = (value as? NativelyValue.BoolValue)?.value ?: false
            "textCapitalization" -> editor.nativelyTextCapitalization =
                (value as? NativelyValue.IntValue)?.value?.toInt() ?: 3
            "autocorrect" -> editor.nativelyAutocorrect = (value as? NativelyValue.BoolValue)?.value ?: true
            "enableSuggestions" -> editor.nativelyEnableSuggestions =
                (value as? NativelyValue.BoolValue)?.value ?: true
        }
        editor.rebuildInputType()
    }

    private fun parseAutofillHints(serialized: String): List<String> {
        return runCatching {
            val array = JSONArray(serialized)
            (0 until array.length()).map { array.getString(it) }
        }.getOrDefault(emptyList())
    }

    private fun mapAndroidAutofillHint(hint: String): String = when (hint) {
        "name" -> View.AUTOFILL_HINT_NAME
        "username" -> View.AUTOFILL_HINT_USERNAME
        "email" -> View.AUTOFILL_HINT_EMAIL_ADDRESS
        "telephoneNumber" -> View.AUTOFILL_HINT_PHONE
        "password" -> View.AUTOFILL_HINT_PASSWORD
        "newPassword" -> "newPassword"
        "postalAddress" -> View.AUTOFILL_HINT_POSTAL_ADDRESS
        "postalCode" -> View.AUTOFILL_HINT_POSTAL_CODE
        "addressCity" -> "addressLocality"
        "addressState" -> "addressRegion"
        "countryName" -> "addressCountry"
        "givenName" -> "personGivenName"
        "familyName" -> "personFamilyName"
        "streetAddressLine1" -> "streetAddress"
        "streetAddressLine2" -> "extendedAddress"
        "oneTimeCode" -> "smsOTPCode"
        else -> throw IllegalArgumentException("Unsupported canonical autofill hint: $hint")
    }

    // -------------------------------------------------------------------------
    // Event Registration & Dispatch
    // -------------------------------------------------------------------------

    private fun registerEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        if (!registeredEvents.add(key)) return
        val view = registry[nodeId] ?: return

        if (eventType == "scroll") {
            if (view is NativelyScrollView) {
                view.onScroll = { logicalOffset ->
                    dispatchScroll(nodeId, logicalOffset)
                }
            }
        } else if (eventType == "scrollAnimationEnd") {
            if (view is NativelyScrollView) {
                view.onScrollAnimationEnd = { logicalOffset ->
                    dispatchScrollAnimationEnd(nodeId, logicalOffset)
                }
            }
        } else if (eventType == "onTap" || eventType == "onPressed") {
            view.setOnClickListener {
                // Dispatches logical onPressed and legacy onTap
                dispatch(nodeId, "onPressed")
                dispatch(nodeId, "onTap")
            }
        }
    }

    private fun unregisterEvent(nodeId: Long, eventType: String) {
        val key = EventKey(nodeId, eventType)
        registeredEvents.remove(key)

        if (eventType == "scroll") {
            (registry[nodeId] as? NativelyScrollView)?.onScroll = null
        } else if (eventType == "scrollAnimationEnd") {
            (registry[nodeId] as? NativelyScrollView)?.onScrollAnimationEnd = null
        } else if (eventType == "onTap" || eventType == "onPressed") {
            val hasRemainingClickEvents = registeredEvents.any {
                it.nodeId == nodeId && (it.eventType == "onTap" || it.eventType == "onPressed")
            }
            if (!hasRemainingClickEvents) {
                registry[nodeId]?.setOnClickListener(null)
            }
        }
    }

    private fun scheduleRuntimeFrame() {
        if (runtimeFrameScheduled) return
        runtimeFrameScheduled = true
        Choreographer.getInstance().postFrameCallback(runtimeFrameCallback)
    }

    private fun dispatchScroll(nodeId: Long, logicalOffset: Double) {
        val buffer = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putDouble(logicalOffset)
        dispatch(nodeId, "scroll", buffer.array())
        // Dart may have dirtied a lazy viewport while handling the synchronous
        // event. Service that pending work at the next platform frame boundary.
        scheduleRuntimeFrame()
    }

    private fun dispatchScrollAnimationEnd(nodeId: Long, logicalOffset: Double) {
        val buffer = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putDouble(logicalOffset)
        dispatch(nodeId, "scrollAnimationEnd", buffer.array())
    }

    fun dispatchTextEdit(nodeId: Long, editor: NativelyEditText) {
        val text = editor.text?.toString().orEmpty()
        val textBytes = text.toByteArray(Charsets.UTF_8)
        val editable = editor.text
        val composingStart = editable?.let { BaseInputConnection.getComposingSpanStart(it) } ?: -1
        val composingEnd = editable?.let { BaseInputConnection.getComposingSpanEnd(it) } ?: -1
        // Future canonical corrections may change only text. Retain native
        // ranges as the baseline for properties absent from that sparse batch.
        editor.desiredSelectionBase = editor.selectionStart
        editor.desiredSelectionExtent = editor.selectionEnd
        editor.desiredComposingStart = composingStart
        editor.desiredComposingEnd = composingEnd
        val buffer = ByteBuffer.allocate(4 + textBytes.size + 16).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(textBytes.size)
        buffer.put(textBytes)
        buffer.putInt(editor.selectionStart)
        buffer.putInt(editor.selectionEnd)
        buffer.putInt(composingStart)
        buffer.putInt(composingEnd)
        dispatch(nodeId, "edit", buffer.array())
    }

    fun dispatchTextSubmit(nodeId: Long, text: String) {
        val bytes = text.toByteArray(Charsets.UTF_8)
        val buffer = ByteBuffer.allocate(4 + bytes.size).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(bytes.size)
        buffer.put(bytes)
        dispatch(nodeId, "submit", buffer.array())
    }

    fun dispatchFocusChange(nodeId: Long, focused: Boolean) {
        dispatch(nodeId, "focusChange", byteArrayOf(if (focused) 1 else 0))
    }

    fun dispatch(nodeId: Long, eventType: String, payload: ByteArray? = null) {
        val key = EventKey(nodeId, eventType)
        if (registeredEvents.contains(key)) {
            eventDispatcher?.invoke(nodeId, eventType, payload)
        }
    }

    /**
     * Programmatically injects an event for test verification.
     */
    fun triggerEvent(nodeId: Long, eventType: String): Int {
        val key = EventKey(nodeId, eventType)
        if (!registry.containsKey(nodeId) || !registeredEvents.contains(key) || eventDispatcher == null) {
            return -1
        }
        dispatch(nodeId, eventType)
        return 0
    }

    /**
     * Resets all host state (views, hierarchy, events, dispatcher).
     */
    fun reset() {
        navigationEpoch = 0L
        pageNavigators.values.toList().forEach { it.close() }
        if (runtimeFrameScheduled && mainThreadChecker()) {
            Choreographer.getInstance().removeFrameCallback(runtimeFrameCallback)
        }
        runtimeFrameScheduled = false
        for (key in ArrayList(registeredEvents)) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for (id in ArrayList(registry.keys)) {
            cleanupNodeResources(id)
        }
        for (view in registry.values) {
            (view.parent as? ViewGroup)?.removeView(view)
        }
        registry.clear()
        childrenMap.clear()
        nodeParents.clear()
        textStyles.clear()
        decorationStates.clear()
        recyclableViewDefaults.clear()
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0
        mountedContentRoot = null
        eventDispatcher = null
        explicitDensity = null
        lastEnvironmentSnapshot = null
        currentWindowInsets = null
        imeActuallyVisible = false
        lastAutofillContextAction = null
        navigationEpoch = allocateEpoch()
    }
}

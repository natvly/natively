package com.natively.android

import android.content.Context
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
import android.view.MotionEvent
import android.view.View
import android.view.Gravity
import android.view.autofill.AutofillValue
import android.widget.EditText
import android.widget.TextView
import org.json.JSONArray

internal data class NativelyHostedGlyph(
    val selector: String,
    val scalar: Int,
    val size: Double?,
    val scale: Double,
    val inheritsTint: Boolean,
) {
    companion object {
        fun decode(context: Context, descriptor: String): NativelyHostedGlyph {
            val values = JSONArray(descriptor)
            require(values.length() == 7 && values.isNull(0))
            val selector = values.get(1) as String
            val scalar = (values.get(2) as Number).toDouble()
            val weight = (values.get(3) as Number).toDouble()
            val size = if (values.isNull(4)) null else (values.get(4) as Number).toDouble()
            val scale = (values.get(5) as Number).toDouble()
            val inheritsTint = values.get(6) as Boolean
            require(scalar in 0.0..0x10ffff.toDouble() && scalar == scalar.toInt().toDouble())
            require(weight in 100.0..900.0 && weight % 100 == 0.0)
            require(JSONArray(selector).getDouble(2) == weight)
            require(scale.isFinite() && scale > 0 &&
                (size == null || size > 0 && size <= 4096 && scale == 1.0 && inheritsTint))
            NativelyTextStyleResolver.glyphLabel(context, JSONArray(listOf(selector, scalar, size ?: 1.0)).toString())
            return NativelyHostedGlyph(selector, scalar.toInt(), size, scale, inheritsTint)
        }
    }
}

/** Keeps a button's passive bundled glyph in the ordinary native label slot. */
internal class NativelyLabel(context: Context) : TextView(context) {
    var hostedGlyph: NativelyHostedGlyph? = null
        set(value) {
            if (field == value) return
            field = value
            renderedKey = null
            foreground = null
            if (value != null) foregroundGravity = Gravity.CENTER
        }

    private var renderedKey: Triple<NativelyHostedGlyph, Double, Float>? = null
    private var renderedTint: Int? = null

    fun updateHostedGlyph(button: NativelyConfiguredButton) {
        val glyph = hostedGlyph ?: return
        val density = resources.displayMetrics.density
        val size = glyph.size ?: button.defaultIconSize / density.toDouble() * glyph.scale
        val key = Triple(glyph, size, density)
        if (renderedKey != key) {
            foreground = NativelyTextStyleResolver.bundledGlyph(context, glyph.selector, glyph.scalar, size, false, density)
            renderedKey = key
            renderedTint = null
        }
        val tint = if (glyph.inheritsTint) {
            button.iconTint?.let { it.getColorForState(button.drawableState, it.defaultColor) }
                ?: button.currentTextColor
        } else currentTextColor
        if (renderedTint != tint) {
            foreground?.setTint(tint)
            renderedTint = tint
        }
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
        setOnFocusChangeListener { _, focused ->
            nodeId?.let { host?.dispatchFocusChange(it, focused) }
        }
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

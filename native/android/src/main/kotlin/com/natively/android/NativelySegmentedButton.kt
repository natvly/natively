package com.natively.android

import android.content.Context
import android.util.JsonReader
import android.util.JsonToken
import android.view.ContextThemeWrapper
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import com.google.android.material.R
import com.google.android.material.button.MaterialButton
import com.google.android.material.button.MaterialButtonToggleGroup
import com.google.android.material.shape.ShapeAppearanceModel
import java.io.StringReader

/** Uses the MDC group for checked state, shape, layout, and accessibility. */
internal class NativelySegmentedButton(context: Context) : MaterialButtonToggleGroup(
    ContextThemeWrapper(context, R.style.Theme_Material3Expressive_DayNight_NoActionBar)
) {
    data class Segment(val token: Int, val title: String, val enabled: Boolean)

    data class Configuration(val rows: List<Segment> = emptyList(), val selection: Int? = null) {
        val hasValidSelection: Boolean get() = rows.any { it.token == selection }

        fun update(name: String, value: NativelyValue): Configuration = when (name) {
            "segmentDescriptor" -> copy(rows = decodeRows((value as NativelyValue.StringValue).value)!!)
            "segmentSelection" -> copy(selection = (value as NativelyValue.IntValue).value.toInt())
            else -> this
        }
    }

    private data class SegmentView(val view: MaterialButton, val defaultShape: ShapeAppearanceModel)

    private val views = mutableMapOf<Int, SegmentView>()
    private var applyingConfiguration = false

    var configuration = Configuration()
        private set
    var onSelection: ((Int) -> Unit)? = null

    init {
        orientation = HORIZONTAL
        isSingleSelection = true
        isSelectionRequired = true
        addOnButtonCheckedListener { _, id, checked ->
            if (!applyingConfiguration && checked && isEnabled) {
                val row = configuration.rows.firstOrNull { views[it.token]?.view?.id == id }
                if (row != null && row.enabled && row.token != configuration.selection) {
                    configuration = configuration.copy(selection = row.token)
                    onSelection?.invoke(row.token)
                }
            }
        }
    }

    private fun newButton(): SegmentView {
        val button = MaterialButton(context, null, R.attr.materialButtonOutlinedStyle)
        button.id = View.generateViewId()
        return SegmentView(button, button.shapeAppearanceModel)
    }

    private fun applyRows(rows: List<Segment>) {
        val active = rows.mapTo(mutableSetOf()) { it.token }
        val retired = views.keys.filter { it !in active }
        for (token in retired) removeView(views.remove(token)!!.view)

        for ((index, row) in rows.withIndex()) {
            val entry = views.getOrPut(row.token, ::newButton)
            val button = entry.view
            if (getChildAt(index) !== button) {
                if (button.parent === this) removeView(button)
                button.shapeAppearanceModel = entry.defaultShape
                addView(button, index, LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT,
                ))
            }
            if (button.text.toString() != row.title) button.text = row.title
            button.isEnabled = isEnabled && row.enabled
        }
        configuration = configuration.copy(rows = rows)
    }

    fun applyProperty(name: String, value: NativelyValue): Boolean {
        when (name) {
            "textDirection" -> {
                layoutDirection = when ((value as? NativelyValue.StringValue)?.value) {
                    "rtl" -> LAYOUT_DIRECTION_RTL
                    "ltr" -> LAYOUT_DIRECTION_LTR
                    else -> LAYOUT_DIRECTION_INHERIT
                }
                return true
            }
            "enabled" -> {
                isEnabled = (value as NativelyValue.BoolValue).value
                for (row in configuration.rows) views[row.token]!!.view.isEnabled = isEnabled && row.enabled
                return true
            }
            "segmentDescriptor", "segmentSelection" -> Unit
            else -> return false
        }

        applyingConfiguration = true
        try {
            if (name == "segmentDescriptor") {
                applyRows(decodeRows((value as NativelyValue.StringValue).value)!!)
            } else {
                configuration = configuration.update(name, value)
            }
            val button = views[configuration.selection]?.view
            if (button != null && checkedButtonId != button.id) check(button.id)
        } finally {
            applyingConfiguration = false
        }
        return true
    }

    fun loadMeasurementTitles(titles: List<String>) {
        applyRows(titles.mapIndexed { index, title -> Segment(index + 1, title, true) })
    }

    companion object {
        private fun validTitle(title: String): Boolean = title.isNotBlank() &&
            title.none { it == '\u0000' || it == '\r' || it == '\n' || it == '\u0085' || it == '\u2028' || it == '\u2029' }

        fun decodeTitles(encoded: String): List<String>? = decodeArray(encoded) {
            buildList {
                while (hasNext()) add(readTitle())
                require(isNotEmpty())
            }
        }

        private fun <T> decodeArray(encoded: String, read: JsonReader.() -> T): T? {
            if (encoded.toByteArray(Charsets.UTF_8).size > 32768) return null
            return runCatching {
                JsonReader(StringReader(encoded)).use { reader ->
                    reader.beginArray()
                    val result = reader.read()
                    reader.endArray()
                    require(reader.peek() == JsonToken.END_DOCUMENT)
                    result
                }
            }.getOrNull()
        }

        private fun JsonReader.readTitle(): String {
            require(peek() == JsonToken.STRING)
            return nextString().also { require(validTitle(it)) }
        }

        private fun decodeRows(encoded: String): List<Segment>? = decodeArray(encoded) {
            require(peek() == JsonToken.NUMBER && nextInt() == 1)
            val tokens = mutableSetOf<Int>()
            beginArray()
            val rows = buildList {
                while (hasNext()) {
                    beginArray()
                    require(peek() == JsonToken.NUMBER)
                    val token = nextInt()
                    require(token > 0 && tokens.add(token))
                    add(Segment(token, readTitle(), nextBoolean()))
                    endArray()
                }
                require(isNotEmpty())
            }
            endArray()
            rows
        }

        fun validProperty(name: String, value: NativelyValue): Boolean = when (name) {
            "segmentDescriptor" -> value is NativelyValue.StringValue && decodeRows(value.value) != null
            "segmentSelection" -> value is NativelyValue.IntValue && value.value in 1L..Int.MAX_VALUE.toLong()
            "enabled" -> value is NativelyValue.BoolValue
            "textDirection" -> value is NativelyValue.NullValue ||
                value is NativelyValue.StringValue && value.value in setOf("ltr", "rtl")
            else -> false
        }
    }
}

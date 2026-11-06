package dev.natively.bodymenu

import android.content.Context
import android.content.res.Configuration
import android.content.res.ColorStateList
import android.graphics.*
import android.graphics.drawable.BitmapDrawable
import android.os.Bundle
import android.util.TypedValue
import android.view.ContextThemeWrapper
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import androidx.fragment.app.FragmentActivity
import com.google.android.material.button.MaterialButton

// Independent MDC controls. No Natively factory, measurement or rendering calls.
open class ButtonReferenceActivity : FragmentActivity() {
    override fun attachBaseContext(base: Context) {
        val config = Configuration(base.resources.configuration)
        config.fontScale = if (this is LargeButtonReferenceActivity) 1.8f else 1f
        config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (this is DarkButtonReferenceActivity) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        super.attachBaseContext(base.createConfigurationContext(config))
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val requestScale = resources.configuration.fontScale
        // Match the admitted scalar font input, not Android 14 nonlinear SP.
        val nativeDefaults = Configuration(resources.configuration).apply { fontScale = 1f }
        val themed = ContextThemeWrapper(createConfigurationContext(nativeDefaults), com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val root = LinearLayout(themed).apply { orientation = LinearLayout.VERTICAL }
        androidx.core.view.ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(androidx.core.view.WindowInsetsCompat.Type.systemBars())
            view.setPadding(0, bars.top, 0, bars.bottom)
            insets
        }
        root.setBackgroundColor(if (this is DarkButtonReferenceActivity) Color.BLACK else Color.WHITE)
        val count = TextView(themed)
        root.addView(count)
        var calls = 0
        var mode = 0
        var rtl = false
        val buttons = listOf("Font20", "Plus20", "Red plus", "Override", "Children").map { name ->
            MaterialButton(themed, null, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
                text = name
                isAllCaps = false
                setSingleLine(true)
                if (name != "Font20") {
                    val pixels = (iconSize.takeIf { it > 0 } ?: (24 * resources.displayMetrics.density).toInt())
                    val bitmap = Bitmap.createBitmap(pixels, pixels, Bitmap.Config.ARGB_8888)
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        typeface = Typeface.createFromAsset(assets, "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf")
                        textSize = pixels.toFloat()
                        color = Color.BLACK
                    }
                    val glyph = "\ue047"
                    Canvas(bitmap).drawText(glyph, (pixels - paint.measureText(glyph)) / 2,
                        pixels / 2f - (paint.fontMetrics.ascent + paint.fontMetrics.descent) / 2, paint)
                    icon = BitmapDrawable(resources, bitmap)
                    iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
                }
                setOnClickListener { calls++; count.text = "Calls $calls; mode $mode" }
                root.addView(this, LinearLayout.LayoutParams(-2, -2))
            }
        }
        val defaultText = buttons.map { it.textColors }
        val defaultIcon = buttons.map { it.iconTint }
        val defaultFont = buttons.map { it.textSize }
        fun update() {
            count.text = "Calls $calls; mode $mode"
            root.layoutDirection = if (rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            buttons.forEachIndexed { index, button ->
                val name = button.text.toString()
                val foreground = if (name == "Children") 0xff9c27b0.toInt() else if (mode == 1) Color.GREEN else Color.RED
                button.isEnabled = mode != 3
                if (mode == 2) {
                    button.setTextColor(defaultText[index])
                    button.iconTint = defaultIcon[index]
                    button.setTextSize(TypedValue.COMPLEX_UNIT_PX, defaultFont[index] * requestScale)
                } else {
                    button.setTextSize(TypedValue.COMPLEX_UNIT_PX,
                        (if (name == "Children") 26f else 20f) * requestScale * resources.displayMetrics.density)
                    button.setTextColor(ColorStateList(arrayOf(intArrayOf(-android.R.attr.state_enabled), intArrayOf()), intArrayOf(if (name == "Children") foreground else 0xff888888.toInt(), foreground)))
                    val icon = if (name == "Children") 0xffff9800.toInt() else if (name == "Override") Color.GREEN else foreground
                    button.iconTint = ColorStateList(arrayOf(intArrayOf(-android.R.attr.state_enabled), intArrayOf()), intArrayOf(if (name == "Children" || name == "Override") icon else 0xff888888.toInt(), icon))
                }
            }
        }
        root.addView(MaterialButton(themed, null, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
            text = "Next style"; isAllCaps = false
            setOnClickListener { mode = (mode + 1) % 4; update() }
        })
        root.addView(MaterialButton(themed, null, androidx.appcompat.R.attr.borderlessButtonStyle).apply {
            text = "Toggle direction"; isAllCaps = false
            setOnClickListener { rtl = !rtl; update() }
        })
        setContentView(root)
        update()
    }
}
class LargeButtonReferenceActivity : ButtonReferenceActivity()
class DarkButtonReferenceActivity : ButtonReferenceActivity()

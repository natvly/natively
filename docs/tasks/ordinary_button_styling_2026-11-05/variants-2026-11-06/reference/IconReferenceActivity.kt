package dev.natively.bodymenu

import android.content.Context
import android.content.res.Configuration
import android.content.res.ColorStateList
import android.graphics.*
import android.graphics.drawable.BitmapDrawable
import android.os.Bundle
import android.view.ContextThemeWrapper
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView
import androidx.fragment.app.FragmentActivity
import com.google.android.material.button.MaterialButton

// Independent public MDC button reference; no Natively factory or measurement.
open class IconReferenceActivity : FragmentActivity() {
    override fun attachBaseContext(base: Context) {
        val config = Configuration(base.resources.configuration).apply {
            fontScale = if (this@IconReferenceActivity is LargeIconReferenceActivity) 1.8f else 1f
            uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (this@IconReferenceActivity is DarkIconReferenceActivity) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        }
        super.attachBaseContext(base.createConfigurationContext(config))
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val themed = ContextThemeWrapper(this, com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val root = LinearLayout(themed).apply { orientation = LinearLayout.VERTICAL }
        androidx.core.view.ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(androidx.core.view.WindowInsetsCompat.Type.systemBars())
            view.setPadding(0, bars.top, 0, bars.bottom); insets
        }
        root.setBackgroundColor(if (this is DarkIconReferenceActivity) Color.BLACK else Color.WHITE)
        val count = TextView(themed)
        root.addView(count)
        val row = LinearLayout(themed)
        root.addView(row)
        var profile = 1
        var mode = 0
        var calls = 0
        fun update() {
            count.text = "Calls $calls; profile $profile; mode $mode"
            row.removeAllViews()
            val attr = when (profile) {
                1 -> com.google.android.material.R.attr.materialIconButtonStyle
                2 -> com.google.android.material.R.attr.materialIconButtonFilledStyle
                3 -> com.google.android.material.R.attr.materialIconButtonFilledTonalStyle
                else -> com.google.android.material.R.attr.materialIconButtonOutlinedStyle
            }
            for (label in listOf("Body ordinary", "Body menu")) {
                val button = MaterialButton(themed, null, attr)
                button.text = ""
                button.contentDescription = label
                button.isAllCaps = false
                button.setSingleLine(true)
                button.gravity = Gravity.CENTER
                button.iconGravity = MaterialButton.ICON_GRAVITY_TEXT_START
                val px = if (mode == 3) kotlin.math.ceil(30 * resources.displayMetrics.density.toDouble()).toInt() else button.iconSize.takeIf { it > 0 } ?: (24 * resources.displayMetrics.density).toInt()
                val bitmap = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    typeface = Typeface.createFromAsset(assets, "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf")
                    textSize = px.toFloat(); color = Color.BLACK
                }
                Canvas(bitmap).drawText("\ue047", (px - paint.measureText("\ue047")) / 2,
                    px / 2f - (paint.fontMetrics.ascent + paint.fontMetrics.descent) / 2, paint)
                button.icon = BitmapDrawable(resources, bitmap)
                when (mode) {
                    1 -> button.iconTint = ColorStateList.valueOf(0xff00ff00.toInt())
                    2 -> button.iconTint = ColorStateList.valueOf(0xffff0000.toInt())
                    3 -> {
                        button.iconTint = ColorStateList.valueOf(0xff0000ff.toInt())
                        button.iconSize = px
                        val padding = kotlin.math.ceil(10 * resources.displayMetrics.density.toDouble()).toInt()
                        // Explicit padding replaces managed vertical insets in the accepted mapping.
                        button.insetTop = 0
                        button.insetBottom = 0
                        button.setPadding(padding, padding, padding, padding)
                        button.strokeWidth = kotlin.math.ceil(2 * resources.displayMetrics.density.toDouble()).toInt()
                        button.strokeColor = ColorStateList.valueOf(0xff00ff00.toInt())
                    }
                    4 -> button.iconTint = ColorStateList.valueOf(0xffef9a9a.toInt())
                }
                button.isEnabled = mode != 4
                button.setOnClickListener { calls++; count.text = "Calls $calls; profile $profile; mode $mode" }
                row.addView(button)
            }
        }
        root.addView(MaterialButton(themed).apply {
            text = "Next style"; isAllCaps = false
            setOnClickListener { mode = (mode + 1) % 6; update() }
        })
        root.addView(MaterialButton(themed).apply {
            text = "Next variant"; isAllCaps = false
            setOnClickListener { profile = profile % 4 + 1; update() }
        })
        setContentView(root)
        update()
    }
}
class DarkIconReferenceActivity : IconReferenceActivity()
class LargeIconReferenceActivity : IconReferenceActivity()

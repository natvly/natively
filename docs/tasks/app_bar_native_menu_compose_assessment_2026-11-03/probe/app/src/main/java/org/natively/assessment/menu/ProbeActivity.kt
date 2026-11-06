package org.natively.assessment.menu

import android.content.res.Configuration
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.fragment.app.FragmentActivity
import com.google.android.material.button.MaterialButton
import com.google.android.material.appbar.MaterialToolbar
import java.util.Locale

// Independent native evidence. No Natively implementation is imported.
class ProbeActivity : FragmentActivity() {
    private lateinit var root: FrameLayout
    private lateinit var status: TextView
    private lateinit var presenter: MenuPresenter

    var checked = true
    var generation = 1
    var removed = false
    var disabled = false
    var tint = false
    var events = 0
    var isDark = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val configuration = Configuration(baseContext.resources.configuration)
        isDark = intent.getBooleanExtra("dark", false)
        tint = intent.getBooleanExtra("tint", false)
        configuration.uiMode = (configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            if (isDark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        configuration.fontScale = intent.getFloatExtra("font", 1f)
        configuration.setLayoutDirection(if (intent.getBooleanExtra("rtl", false)) Locale.forLanguageTag("ar") else Locale.ENGLISH)
        // A fresh native theme resolves defaults against this configuration.
        // Leave the Activity/global configuration and emulator settings untouched.
        val uiContext = android.view.ContextThemeWrapper(createConfigurationContext(configuration), R.style.ProbeTheme)

        root = FrameLayout(uiContext).apply { layoutDirection = configuration.layoutDirection }
        val column = LinearLayout(uiContext).apply { orientation = LinearLayout.VERTICAL }
        root.addView(column, FrameLayout.LayoutParams(-1, -1))
        root.setBackgroundColor(if (isDark) Color.rgb(20, 20, 24) else Color.rgb(250, 247, 253))
        root.setOnApplyWindowInsetsListener { _, insets ->
            val bars = insets.getInsets(android.view.WindowInsets.Type.systemBars())
            root.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }

        val toolbar = MaterialToolbar(uiContext).apply { title = "Menu probe" }
        column.addView(toolbar, LinearLayout.LayoutParams(-1, dp(64)))
        val avatar = MaterialButton(uiContext).apply {
            text = "BE"
            contentDescription = "Account menu"
            cornerRadius = dp(28)
            minWidth = 0
            minimumWidth = 0
            setPadding(0, 0, 0, 0)
        }
        toolbar.addView(avatar, androidx.appcompat.widget.Toolbar.LayoutParams(dp(56), dp(56), Gravity.START))
        val action = MaterialButton(uiContext, null, com.google.android.material.R.attr.materialIconButtonStyle).apply {
            icon = getDrawable(android.R.drawable.ic_menu_manage)
            contentDescription = "Options menu"
        }
        toolbar.addView(action, androidx.appcompat.widget.Toolbar.LayoutParams(dp(56), dp(56), Gravity.END))

        status = TextView(uiContext).apply {
            textSize = 16f
            setTextColor(if (isDark) Color.WHITE else Color.BLACK)
            setPadding(dp(16), dp(20), dp(16), dp(20))
        }
        column.addView(status)
        presenter = MenuPresenter(this, root)
        action.setOnClickListener { presenter.open(action) }
        avatar.setOnClickListener { presenter.open(avatar) }

        for (label in listOf("Replace callback", "Remove item", "Disable item", "Clear tint", "Remove owner")) {
            column.addView(MaterialButton(uiContext).apply {
                text = label
                setOnClickListener {
                    mutate(label)
                }
            })
        }
        renderStatus()
        setContentView(root)
        root.post {
            for (view in listOf(avatar, action)) {
                val rect = android.graphics.Rect()
                view.getGlobalVisibleRect(rect)
                Log.i("MenuBounds", "${view.contentDescription}:$rect")
            }
        }

        // Optional timed mutation while the native popup owns focus/input.
        val mutation = intent.getStringExtra("mutation")
        if (mutation != null) {
            action.setOnClickListener {
                presenter.open(action)
                root.postDelayed({ mutate(mutation) }, 1800)
            }
        }
    }

    fun select(id: Int, token: Int) {
        if (isDestroyed || token != 1 || (id == 2 && (removed || disabled))) {
            Log.i("MenuProbe", "rejected id=$id token=$token generation=$generation")
            return
        }
        if (id == 3) return
        events++
        if (id == 2) checked = !checked
        Log.i("MenuProbe", "selected id=$id generation=$generation events=$events")
        renderStatus()
    }

    private fun mutate(label: String) {
        when (label) {
            "Replace callback" -> generation++
            "Remove item" -> removed = true
            "Disable item" -> disabled = true
            "Clear tint" -> tint = false
            "Remove owner" -> presenter.dispose()
        }
        renderStatus()
    }

    private fun renderStatus() {
        status.text = "Independent ${BuildConfig.FLAVOR} probe\nNative View triggers · API ${android.os.Build.VERSION.SDK_INT}\nEvents: $events · callback: $generation · checked: $checked\nRemoved: $removed · disabled: $disabled"
    }

    override fun onDestroy() {
        presenter.dispose()
        super.onDestroy()
    }

    fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
}

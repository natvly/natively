package dev.natively.bodymenu

// Independent public Compose menu: no Natively imports.
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.compose.ui.platform.ComposeView
import androidx.compose.runtime.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.painter.BitmapPainter
import androidx.compose.material3.LocalContentColor

class StateColorReferenceActivity : ComponentActivity() {
    @OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        super.onCreate(savedInstanceState)
        setContentView(ComposeView(this).apply { setContent {
            MaterialExpressiveTheme(colorScheme = if (intent.getBooleanExtra("dark", false)) darkColorScheme() else expressiveLightColorScheme()) {
                Surface(Modifier.fillMaxSize()) {
                    var open by remember { mutableStateOf(false) }
                    var styled by remember { mutableStateOf(true) }
                    var enabled by remember { mutableStateOf(false) }
                    var calls by remember { mutableStateOf(0) }
                    Column(Modifier.padding(32.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally) {
                        Text("Selections $calls; styled $styled; enabled $enabled")
                        Box {
                            Button(onClick = { open = true }) { Text("Body menu") }
                            DropdownMenuPopup(expanded = open, onDismissRequest = { open = false },
                                popupPositionProvider = MenuDefaults.rememberDropdownMenuPopupPositionProvider(MenuAnchorPosition.Above)) {
                                DropdownMenuGroup(MenuDefaults.groupShape(0, 1)) {
                                    val context = LocalContext.current
                                    val bitmap = remember {
                                        val px = kotlin.math.ceil(24 * context.resources.displayMetrics.density).toInt()
                                        android.graphics.Bitmap.createBitmap(px, px, android.graphics.Bitmap.Config.ARGB_8888).also { image ->
                                            val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                                                typeface = android.graphics.Typeface.createFromAsset(context.assets, "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf")
                                                textSize = px.toFloat(); color = android.graphics.Color.BLACK
                                            }
                                            val fm = paint.fontMetrics
                                            android.graphics.Canvas(image).drawText(String(Character.toChars(0xe491)), 0f, (px - fm.ascent - fm.descent) / 2, paint)
                                        }.asImageBitmap()
                                    }
                                    for ((index, label) in listOf("Red command", "Disabled red", "Blue override", "Disabled green", "Purple explicit").withIndex()) {
                                        val active = index % 2 == 0 || enabled
                                        val fg = if (active) Color.Red else Color(0xffef9a9a)
                                        val tint = if (index == 4) Color(0xff9c27b0) else if (index >= 2) {
                                            if (active) Color(0xff2457a6) else Color(0xff81c784)
                                        } else fg
                                        val defaults = MenuDefaults.itemColors()
                                        val colors = if (styled) defaults.copy(textColor = fg, disabledTextColor = fg) else defaults
                                        DropdownMenuItem(onClick = { check(active); calls++; open = false }, enabled = active,
                                            text = { Text(label) }, shape = MenuDefaults.itemShape(index, 5).shape,
                                            colors = colors, leadingIcon = {
                                                Icon(BitmapPainter(bitmap), null, Modifier.size(MenuDefaults.LeadingIconSize),
                                                    tint = if (styled) tint else LocalContentColor.current)
                                            })
                                    }
                                }
                            }
                        }
                        TextButton(onClick = { enabled = !enabled }) { Text("Toggle enabled") }
                        TextButton(onClick = { styled = !styled }) { Text("Toggle styling") }
                    }
                }
            }
        } })
    }
}

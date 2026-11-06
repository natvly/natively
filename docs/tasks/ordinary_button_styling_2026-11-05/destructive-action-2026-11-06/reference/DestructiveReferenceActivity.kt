package dev.natively.bodymenu

// Independent official Compose controls; no Natively imports or presenter reuse.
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

class DestructiveReferenceActivity : ComponentActivity() {
    @OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        super.onCreate(savedInstanceState)
        setContentView(ComposeView(this).apply { setContent {
            MaterialExpressiveTheme(colorScheme = if (intent.getBooleanExtra("dark", false)) darkColorScheme() else expressiveLightColorScheme()) {
                Surface(Modifier.fillMaxSize()) {
                    var open by remember { mutableStateOf(false) }
                    var nested by remember { mutableStateOf(false) }
                    var mode by remember { mutableStateOf(0) }
                    var calls by remember { mutableStateOf(0) }
                    Column(Modifier.padding(32.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally) {
                        Text("Selections $calls; mode $mode; tick 0")
                        Box {
                            Button(onClick = { open = true; nested = false }) { Text("Body menu") }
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
                                            android.graphics.Canvas(image).drawText(String(Character.toChars(0xe1b9)), 0f, (px - fm.ascent - fm.descent) / 2, paint)
                                        }.asImageBitmap()
                                    }
                                    val labels = if (nested) listOf("Nested delete") else listOf("Delete", "Disabled delete", "Styled delete", "Disabled styled", "Explicit icon", "More")
                                    for ((index, label) in labels.withIndex()) {
                                        val active = nested || index != 1 && index != 3
                                        val role = mode == 1 || mode == 2
                                        val fg: Color? = if (mode == 2 && index in 2..4) { if (active) Color.Red else Color(0xffef9a9a) } else null
                                        val image: Color? = if (mode == 2 && index == 4) Color(0xff9c27b0) else if (mode == 2 && index in 2..3) { if (active) Color(0xff2457a6) else Color(0xff81c784) } else null
                                        val defaults = MenuDefaults.itemColors()
                                        val colors = defaults.copy(textColor = fg ?: if (role) MaterialTheme.colorScheme.error else defaults.textColor,
                                            disabledTextColor = fg ?: defaults.disabledTextColor)
                                        DropdownMenuItem(onClick = {
                                            check(active)
                                            if (!nested && index == 5) nested = true else { calls++; open = false }
                                        }, enabled = active, text = { Text(label) }, shape = MenuDefaults.itemShape(index, labels.size).shape,
                                            colors = if (!nested && index == 5) defaults else colors,
                                            leadingIcon = if (!nested && index == 5) null else ({
                                                Icon(BitmapPainter(bitmap), null, Modifier.size(MenuDefaults.LeadingIconSize),
                                                    tint = image ?: if (role && active) MaterialTheme.colorScheme.error else LocalContentColor.current)
                                            }))
                                    }
                                }
                            }
                        }
                        TextButton(onClick = { mode = (mode + 1) % 4 }) { Text("Next mode") }
                    }
                }
            }
        } })
    }
}

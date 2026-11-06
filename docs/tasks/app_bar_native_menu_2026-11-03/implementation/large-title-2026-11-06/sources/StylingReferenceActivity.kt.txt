package dev.natively.bodymenu

// Independent official Material3 Expressive reference; no Natively presenter use.
import android.os.Bundle
import androidx.fragment.app.FragmentActivity
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*

open class StylingReferenceActivity : FragmentActivity() {
    override fun attachBaseContext(base: android.content.Context) {
        val config = android.content.res.Configuration(base.resources.configuration)
        config.fontScale = if (this is LargeStylingReferenceActivity) 1.8f else 1f
        super.attachBaseContext(base.createConfigurationContext(config))
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val dark = intent.getBooleanExtra("dark", false)
        val rtl = intent.getBooleanExtra("rtl", false)
        // Font scaling comes from the Activity context, like the application host.
        setContentView(ComposeView(this).apply { setContent {
            CompositionLocalProvider(LocalLayoutDirection provides (if (rtl) LayoutDirection.Rtl else LayoutDirection.Ltr)) {
                MaterialExpressiveTheme(colorScheme = if (dark) darkColorScheme() else expressiveLightColorScheme()) {
                    Surface(Modifier.fillMaxSize()) {
                        var open by remember { mutableStateOf(false) }
                        var styled by remember { mutableStateOf(true) }
                        var checked by remember { mutableStateOf(false) }
                        var child by remember { mutableStateOf(false) }
                        var selections by remember { mutableIntStateOf(0) }
                        Column(Modifier.padding(top = 80.dp), horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally) {
                            Text("Selections $selections; styled $styled")
                            Box {
                                Button(onClick = { open = true }) { Text("Body menu") }
                                DropdownMenuPopup(expanded = open, onDismissRequest = { open = false }) {
                                    DropdownMenuGroup(MenuDefaults.groupShape(0, 1)) {
                                        val defaults = MenuDefaults.itemColors()
                                        val colors = if (styled) defaults.copy(textColor = Color(0xff8a1748), disabledTextColor = Color(0xff888888),
                                            containerColor = Color(0xffffe0ee), disabledContainerColor = Color(0xffffe0ee)) else defaults
                                        val padding = if (styled) PaddingValues.Absolute(if (rtl) 12.dp else 24.dp, 10.dp, if (rtl) 24.dp else 12.dp, 10.dp)
                                            else MenuDefaults.DropdownMenuSelectableItemContentPadding
                                        DropdownMenuItem(onClick = { selections++; open = false }, text = {
                                            Text("Profile", style = if (styled) LocalTextStyle.current.copy(fontSize = 20.sp, fontWeight = FontWeight.W700) else LocalTextStyle.current)
                                        }, shape = MenuDefaults.itemShape(0, 4).shape, leadingIcon = {
                                            val context = LocalContext.current
                                            val bitmap = remember {
                                                val pixels = kotlin.math.ceil(24 * context.resources.displayMetrics.density).toInt()
                                                android.graphics.Bitmap.createBitmap(pixels, pixels, android.graphics.Bitmap.Config.ARGB_8888).also { image ->
                                                    val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                                                        typeface = android.graphics.Typeface.createFromAsset(context.assets, "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf")
                                                        textSize = pixels.toFloat()
                                                        color = android.graphics.Color.BLACK
                                                    }
                                                    val glyph = "\ue491"
                                                    android.graphics.Canvas(image).drawText(glyph, (pixels - paint.measureText(glyph)) / 2,
                                                        pixels / 2f - (paint.fontMetrics.ascent + paint.fontMetrics.descent) / 2, paint)
                                                }.asImageBitmap()
                                            }
                                            Icon(bitmap, null, Modifier.size(if (styled) 28.dp else MenuDefaults.LeadingIconSize),
                                                tint = if (styled) Color(0xff2457a6) else LocalContentColor.current)
                                        }, colors = colors, contentPadding = padding)
                                        DropdownMenuItem(onClick = { error("Disabled row activated") }, text = {
                                            Text("Disabled export", style = if (styled) LocalTextStyle.current.copy(fontSize = 20.sp, fontWeight = FontWeight.W700) else LocalTextStyle.current)
                                        }, enabled = false, colors = colors, contentPadding = padding, shape = MenuDefaults.itemShape(1, 4).shape)
                                        CheckableDropdownMenuItem(checked = checked, onCheckedChange = { checked = it; open = false },
                                            text = { Text("Show completed") }, shapes = MenuDefaults.itemShape(2, 4),
                                            trailingContent = if (checked) { { ReferenceGlyph(0xe156) } } else null)
                                        Box {
                                            DropdownMenuItem(onClick = { child = true }, text = { Text("More") }, shape = MenuDefaults.itemShape(3, 4).shape,
                                                trailingContent = { ReferenceGlyph(0xe15f, rtl) })
                                            DropdownMenuPopup(expanded = child, onDismissRequest = { child = false },
                                                popupPositionProvider = MenuDefaults.rememberDropdownMenuPopupPositionProvider(MenuAnchorPosition.End)) {
                                                DropdownMenuGroup(MenuDefaults.groupShape(0, 1)) {
                                                    DropdownMenuItem(onClick = { selections++; child = false; open = false }, text = {
                                                        Text("Nested profile", style = if (styled) LocalTextStyle.current.copy(fontSize = 20.sp, fontWeight = FontWeight.W700) else LocalTextStyle.current)
                                                    }, colors = colors, contentPadding = padding, shape = MenuDefaults.itemShape(0, 1).shape)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            TextButton(onClick = { styled = !styled }) { Text("Toggle styling") }
                        }
                    }
                }
            }
        } })
    }
}

@Composable
private fun ReferenceGlyph(code: Int, mirror: Boolean = false) {
    val context = LocalContext.current
    val bitmap = remember(code, mirror) {
        val pixels = kotlin.math.ceil(24 * context.resources.displayMetrics.density).toInt()
        android.graphics.Bitmap.createBitmap(pixels, pixels, android.graphics.Bitmap.Config.ARGB_8888).also { image ->
            val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
                typeface = android.graphics.Typeface.createFromAsset(context.assets, "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf")
                textSize = pixels.toFloat()
                color = android.graphics.Color.BLACK
            }
            val glyph = String(Character.toChars(code))
            val canvas = android.graphics.Canvas(image)
            if (mirror) canvas.scale(-1f, 1f, pixels / 2f, pixels / 2f)
            canvas.drawText(glyph, (pixels - paint.measureText(glyph)) / 2,
                pixels / 2f - (paint.fontMetrics.ascent + paint.fontMetrics.descent) / 2, paint)
        }.asImageBitmap()
    }
    Icon(bitmap, null, Modifier.size(MenuDefaults.TrailingIconSize))
}

class LargeStylingReferenceActivity : StylingReferenceActivity()

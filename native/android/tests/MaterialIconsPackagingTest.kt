package com.natively.android

import android.content.ContextWrapper
import android.content.res.AssetManager
import android.graphics.drawable.BitmapDrawable
import java.io.File
import java.util.zip.ZipFile
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** Run in a generated app's unit-test source set with -Dnatively.packaging.apk. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], manifest = Config.NONE, application = android.app.Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class MaterialIconsPackagingTest {
    @Test
    fun finalApkSingleFontResolvesAndRendersDistinctNativeGlyphs() {
        val apk = File(requireNotNull(System.getProperty("natively.packaging.apk")))
        val font = "natively_assets/packages/natively_widgets/assets/MaterialIcons-Regular.otf"
        ZipFile(apk).use { zip ->
            val fonts = zip.entries().asSequence()
                .filter { it.name.endsWith("MaterialIcons-Regular.otf") }.toList()
            assertEquals(listOf("assets/$font"), fonts.map { it.name })
            assertNotNull(zip.getEntry("assets/natively_assets/packages/natively_widgets/assets/MaterialIcons_LICENSE.txt"))
            assertNotNull(zip.getEntry("assets/natively_assets/packages/natively_widgets/assets/MaterialIcons_NOTICE.md"))
        }

        // Read the release APK itself, not the unit-test project's asset tree.
        val assets = AssetManager::class.java.getDeclaredConstructor().newInstance()
        val cookie = AssetManager::class.java.getMethod("addAssetPath", String::class.java)
            .invoke(assets, apk.absolutePath) as Int
        assertTrue(cookie > 0)
        val context = object : ContextWrapper(RuntimeEnvironment.getApplication()) {
            override fun getAssets(): AssetManager = assets
        }
        val selector = "[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]"
        val bitmaps = listOf(0xe047, 0xe5d2).map { scalar ->
            val drawable = NativelyTextStyleResolver.bundledGlyph(
                context, selector, scalar, 24.0, false, 2f
            ) as BitmapDrawable
            drawable.bitmap.apply {
                assertEquals(48, width)
                assertEquals(48, height)
                System.getProperty("natively.packaging.results")?.let { path ->
                    val folder = File(path).apply { mkdirs() }
                    val preview = android.graphics.Bitmap.createBitmap(width, height,
                        android.graphics.Bitmap.Config.ARGB_8888)
                    val glyph = this
                    android.graphics.Canvas(preview).apply {
                        drawColor(android.graphics.Color.WHITE)
                        drawBitmap(glyph, 0f, 0f, null)
                    }
                    File(folder, "material-${scalar.toString(16)}.png").outputStream().use {
                        assertTrue(preview.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it))
                    }
                }
            }
        }
        val pixels = bitmaps.map { bitmap ->
            IntArray(bitmap.width * bitmap.height).also {
                bitmap.getPixels(it, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
                assertTrue("Native glyph must contain visible ink", it.count { p -> p ushr 24 > 0 } > 20)
            }
        }
        assertFalse("Two different Material icons must not render the same fallback", pixels[0].contentEquals(pixels[1]))
        assets.close()
    }
}

package com.natively.android

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.view.View
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], manifest = Config.NONE, application = android.app.Application::class)
class NativeControlSizingTest {
    @Test fun compactButtonRetainsTargetPressedFeedbackAndClears() {
        val context = RuntimeEnvironment.getApplication()
        val input = NativelyMeasurementHost.ButtonConfiguration(
            title = "", family = 2, profile = 2, iconTag = 3,
            background = Color.GREEN, padding = listOf(0.0, 0.0, 0.0, 0.0),
            visualInsetX = 8.0, visualInsetY = 8.0, hasVisualSizing = true)
        val button = NativelyMeasurementHost.makeConfiguredButton(context, input, 1f)
        button.measure(View.MeasureSpec.makeMeasureSpec(48, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(48, View.MeasureSpec.EXACTLY))
        button.layout(0, 0, 48, 48)
        button.layoutParams = android.view.ViewGroup.LayoutParams(48, 48)
        val animator = button.stateListAnimator
        assertEquals(48, button.width)
        assertEquals(48, button.height)
        assertEquals(8, button.insetLeft)
        assertEquals(8, button.insetTop)
        button.isPressed = true
        assertEquals(8, button.insetTop)
        button.isPressed = false

        val cleared = input.copy(visualInsetX = 0.0, visualInsetY = 0.0)
        NativelyMeasurementHost.applyConfiguredButton(button,
            NativelyMeasurementHost.makeConfiguredButton(context, cleared, 1f))
        assertEquals(0, button.insetLeft)
        assertEquals(0, button.insetTop)
        assertSame(animator, button.stateListAnimator)
        assertEquals(48, button.width)

        val ordinary = cleared.copy(hasVisualSizing = false)
        val defaultButton = NativelyMeasurementHost.makeConfiguredButton(context, ordinary, 1f)
        NativelyMeasurementHost.applyConfiguredButton(button, defaultButton)
        assertEquals(defaultButton.insetLeft, button.insetLeft)
        assertEquals(defaultButton.insetTop, button.insetTop)
        assertSame(animator, button.stateListAnimator)
    }

    @Test fun sharedDecorationPaintIsSeparateFromTouchBoundsAndCanClear() {
        val decoration = NativelyBoxDecorationDrawable(1f)
        decoration.backgroundColor = Color.GREEN
        decoration.setBounds(0, 0, 100, 48)
        decoration.visibleHeight = 28f
        val image = Bitmap.createBitmap(100, 48, Bitmap.Config.ARGB_8888)
        decoration.draw(Canvas(image))
        assertEquals(0, Color.alpha(image.getPixel(50, 5)))
        assertEquals(Color.GREEN, image.getPixel(50, 12))
        assertEquals(Color.GREEN, image.getPixel(50, 35))
        assertEquals(0, Color.alpha(image.getPixel(50, 43)))
        assertEquals(48, decoration.bounds.height())

        decoration.visibleHeight = null
        image.eraseColor(Color.TRANSPARENT)
        decoration.draw(Canvas(image))
        assertEquals(Color.GREEN, image.getPixel(50, 5))
        assertEquals(Color.GREEN, image.getPixel(50, 43))
    }
}

package com.natively.android

import android.content.Intent
import android.graphics.RectF
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import com.google.android.material.bottomsheet.BottomSheetBehavior
import com.google.android.material.bottomsheet.BottomSheetDialog
import com.google.android.material.shape.MaterialShapeDrawable
import com.natively.counter.MainActivity
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Runs android_sheet_appearance_main.dart through the public Router and ABI. */
class NativelySheetRuntimeTest {
    @Test fun changingSheetContentRetainsEditingAndSettles() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetSizing") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(Intent(instrumentation.targetContext, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared

        fun await(message: String, predicate: () -> Boolean) {
            val deadline = android.os.SystemClock.uptimeMillis() + 10000
            while (android.os.SystemClock.uptimeMillis() < deadline) {
                var ready = false
                instrumentation.runOnMainSync { ready = predicate() }
                if (ready) return
                Thread.sleep(40)
            }
            fail(message)
        }
        fun button(label: String) = host.registry.values.filterIsInstance<Button>()
            .single { it.text.toString() == label }

        fun descendants(view: android.view.View): Sequence<android.view.View> = sequence {
            yield(view)
            if (view is ViewGroup) for (index in 0 until view.childCount) yieldAll(descendants(view.getChildAt(index)))
        }

        try {
            await("home ready") { host.pageNavigators.values.singleOrNull()?.let { it.isIdle && it.committedRouteCount == 1 } == true }
            instrumentation.runOnMainSync {
                val page = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelyRouteFragment>().single()
                assertEquals("ordinary page remains full height", activity.window.decorView.height, page.requireView().height)
            }
            instrumentation.runOnMainSync { button("Open changing sheet").performClick() }
            await("changing sheet committed") { host.pageNavigators.values.single().let { it.isIdle && it.committedRouteCount == 2 } }
            val wrapper = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
                .filterIsInstance<NativelySheetFragment>().single()
            val dialog = wrapper.requireDialog() as BottomSheetDialog
            val viewport = wrapper.route.requireView()
            val editor = host.registry.values.filterIsInstance<NativelyEditText>().single { it.nativelyPlaceholder == "Changing editor" }
            var metricsEvents = 0
            val nativeGeometry = mutableMapOf<String, Pair<Int, Int>>()
            val prior = host.eventDispatcher
            instrumentation.runOnMainSync {
                host.eventDispatcher = { id, type, payload ->
                    if (type == "navigation" && payload?.get(2)?.toInt() == 2) metricsEvents++
                    prior?.invoke(id, type, payload)
                }
            }
            try {
                fun stable(label: String): Int {
                    Thread.sleep(500)
                    var before = 0
                    var height = 0
                    instrumentation.runOnMainSync { before = metricsEvents; height = viewport.height }
                    Thread.sleep(400)
                    instrumentation.runOnMainSync {
                        assertEquals("$label must not oscillate", height, viewport.height)
                        assertEquals("$label metrics must settle", before, metricsEvents)
                        val rect = android.graphics.Rect()
                        assertTrue(viewport.getGlobalVisibleRect(rect))
                        rect.intersect(0, 0, dialog.window!!.decorView.width, dialog.window!!.decorView.height)
                        val observed = descendants(viewport).filterIsInstance<android.widget.TextView>()
                            .first { it.text.startsWith("Viewport:") }.text.toString()
                        val expected = String.format(java.util.Locale.US, "%.1f", rect.height() / activity.resources.displayMetrics.density)
                        assertTrue("actual visible viewport $observed expected $expected", observed.startsWith("Viewport: $expected "))
                        val bars = viewport.rootWindowInsets.getInsets(android.view.WindowInsets.Type.navigationBars()).bottom
                        val ime = viewport.rootWindowInsets.getInsets(android.view.WindowInsets.Type.ime()).bottom
                        val obstructionTop = dialog.window!!.decorView.height - maxOf(bars, ime)
                        val action = IntArray(2)
                        button("Shrink content").getLocationOnScreen(action)
                        assertTrue("visible action clears system/IME-resized window",
                            action[1] + button("Shrink content").height <= obstructionTop)
                        val overlap = (rect.bottom - (dialog.window!!.decorView.height - ime)).coerceIn(0, rect.height())
                        val expectedInset = String.format(java.util.Locale.US, "%.1f", overlap / activity.resources.displayMetrics.density)
                        assertTrue("IME intersection is reported once", observed.endsWith("inset: $expectedInset"))
                        val nativeSheet = dialog.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                        val nativePosition = IntArray(2)
                        nativeSheet.getLocationOnScreen(nativePosition)
                        nativeGeometry[label] = nativeSheet.height to nativePosition[1]
                        android.util.Log.i("SheetSizing", "$label content=$height visible=${rect.height()} sheet=${nativeSheet.height} top=${nativePosition[1]} window=${dialog.window!!.decorView.height} bars=$bars ime=$ime state=${dialog.behavior.state} metrics=$metricsEvents $observed")
                    }
                    return height
                }

                val initial = stable("initial")
                instrumentation.runOnMainSync { button("Grow content").performClick() }
                await("content grows") { viewport.height > initial }
                val grown = stable("grown")
                instrumentation.runOnMainSync { button("Shrink content").performClick() }
                await("content shrinks") { viewport.height < initial }
                val shrunk = stable("shrunk")
                assertTrue(grown > initial && initial > shrunk)

                instrumentation.runOnMainSync {
                    editor.requestFocus()
                    editor.setText("retained")
                    editor.setSelection(3)
                    (activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager)
                        .showSoftInput(editor, 0)
                }
                val editable = editor.text
                await("real IME visible") { viewport.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()) }
                stable("ime")
                instrumentation.runOnMainSync { button("Grow content").performClick() }
                stable("ime-grown")
                instrumentation.runOnMainSync {
                    assertSame(editable, editor.text)
                    assertTrue(editor.hasFocus())
                    assertEquals(3, editor.selectionStart)
                }
                instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                await("IME hides") { !viewport.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()) }
                stable("ime-hidden")

                instrumentation.runOnMainSync { dialog.cancel() }
                await("route dismissed") { host.pageNavigators.values.single().let { it.isIdle && it.committedRouteCount == 1 } }
                lateinit var stock: BottomSheetDialog
                lateinit var stockContent: FrameLayout
                lateinit var stockEditor: android.widget.EditText
                instrumentation.runOnMainSync {
                    stock = BottomSheetDialog(activity)
                    stockContent = FrameLayout(stock.context)
                    stockEditor = android.widget.EditText(stock.context)
                    stockContent.addView(stockEditor, FrameLayout.LayoutParams(-1, 120))
                    stockContent.minimumHeight = initial
                    stock.setContentView(stockContent, ViewGroup.LayoutParams(-1, -2))
                    stock.show()
                }
                try {
                    for ((label, extent) in listOf("initial" to initial, "grown" to grown, "shrunk" to shrunk,
                            "ime" to shrunk, "ime-grown" to grown, "ime-hidden" to grown)) {
                        instrumentation.runOnMainSync {
                            stockContent.minimumHeight = extent
                            stockContent.requestLayout()
                            if (label == "ime") {
                                stockEditor.requestFocus()
                                (activity.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as android.view.inputmethod.InputMethodManager)
                                    .showSoftInput(stockEditor, 0)
                            }
                        }
                        if (label == "ime") await("stock IME visible") { stockContent.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()) }
                        if (label == "ime-hidden") {
                            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                            await("stock IME hides") { !stockContent.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()) }
                        }
                        Thread.sleep(700)
                        instrumentation.runOnMainSync {
                            assertEquals(extent, stockContent.height)
                            val sheet = stock.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                            val point = IntArray(2)
                            sheet.getLocationOnScreen(point)
                            assertEquals(BottomSheetBehavior.STATE_COLLAPSED, stock.behavior.state)
                            assertEquals("matched stock $label extent and position", nativeGeometry[label], sheet.height to point[1])
                            android.util.Log.i("SheetSizing", "stock-$label content=${stockContent.height} sheet=${sheet.height} top=${point[1]} window=${stock.window!!.decorView.height} state=${stock.behavior.state}")
                        }
                    }
                } finally {
                    instrumentation.runOnMainSync { stock.dismiss() }
                }
            } finally {
                instrumentation.runOnMainSync { host.eventDispatcher = prior }
            }
        } finally {
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Test fun publicSheetUsesMaterialSurfaceAndFullWindow() = exercise(false)

    @Test fun coldDarkEditorAndSheetRetainNativeAppearance() = exercise(true)

    private fun exercise(startDark: Boolean) {
        assumeTrue(InstrumentationRegistry.getArguments().getString("sheetAppearance") == "true")
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (startDark) "yes" else "no"}").use {
            java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
        }
        val monitor = instrumentation.addMonitor(MainActivity::class.java.name, null, false)
        instrumentation.targetContext.startActivity(
            Intent(instrumentation.targetContext, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        val activity = instrumentation.waitForMonitorWithTimeout(monitor, 10000) as MainActivity
        instrumentation.removeMonitor(monitor)
        val host = NativelyAndroidHost.shared

        fun await(message: String, predicate: () -> Boolean) {
            val deadline = android.os.SystemClock.uptimeMillis() + 15000
            while (android.os.SystemClock.uptimeMillis() < deadline) {
                var ready = false
                instrumentation.runOnMainSync { ready = predicate() }
                if (ready) return
                Thread.sleep(50)
            }
            instrumentation.runOnMainSync {
                android.util.Log.e("SheetAcceptance", host.pageNavigators.values.joinToString {
                    "count=${it.committedRouteCount} idle=${it.isIdle} fragments=" +
                        it.ownerFragment.childFragmentManager.fragments.joinToString { fragment ->
                            "${fragment.javaClass.simpleName}:${fragment.isResumed}:${fragment.view?.width}x${fragment.view?.height}"
                        }
                })
            }
            fail(message)
        }

        fun descendants(view: android.view.View): Sequence<android.view.View> = sequence {
            yield(view)
            if (view is ViewGroup) for (index in 0 until view.childCount) {
                yieldAll(descendants(view.getChildAt(index)))
            }
        }

        fun button(label: String) = host.registry.values.asSequence().flatMap(::descendants)
            .filterIsInstance<Button>().firstOrNull { it.text.toString() == label && it.isShown }

        fun sheetFragment() = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
            .filterIsInstance<NativelySheetFragment>().single()

        fun swipe(x: Float, start: Float, end: Float) {
            val down = android.os.SystemClock.uptimeMillis()
            for (step in 0..20) {
                val event = android.view.MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(),
                    when (step) {
                        0 -> android.view.MotionEvent.ACTION_DOWN
                        20 -> android.view.MotionEvent.ACTION_UP
                        else -> android.view.MotionEvent.ACTION_MOVE
                    }, x, start + (end - start) * step / 20, 0)
                instrumentation.sendPointerSync(event)
                event.recycle()
                Thread.sleep(25)
            }
        }

        fun click(view: android.view.View) {
            val point = IntArray(2)
            instrumentation.runOnMainSync {
                view.getLocationOnScreen(point)
                point[0] += view.width / 2
                point[1] += view.height / 2
            }
            val down = android.os.SystemClock.uptimeMillis()
            for (action in listOf(android.view.MotionEvent.ACTION_DOWN, android.view.MotionEvent.ACTION_UP)) {
                val event = android.view.MotionEvent.obtain(down, android.os.SystemClock.uptimeMillis(),
                    action, point[0].toFloat(), point[1].toFloat(), 0)
                event.source = android.view.InputDevice.SOURCE_TOUCHSCREEN
                instrumentation.sendPointerSync(event)
                event.recycle()
                Thread.sleep(60)
            }
        }

        await("home ready") {
            button("Open sheet") != null && host.pageNavigators.values.singleOrNull()?.let {
                it.isIdle && it.committedRouteCount == 1
            } == true
        }
        val priorDispatcher = host.eventDispatcher
        var settlements = 0
        try {
            instrumentation.runOnMainSync {
                host.eventDispatcher = { id, type, payload ->
                    if (type == "navigation" && payload?.get(2)?.toInt() == 4) settlements++
                    if (type == "navigation" && payload?.get(2)?.toInt() != 2) android.util.Log.i("SheetAcceptance",
                        "navigation id=$id event=${payload?.get(2)}")
                    priorDispatcher?.invoke(id, type, payload)
                }
            }
            instrumentation.runOnMainSync { assertTrue(button("Open sheet")!!.performClick()) }
            await("sheet ready") {
                button("Close sheet") != null && host.pageNavigators.values.singleOrNull()?.isIdle == true
            }

            // Expanding content has a stock collapsed fold. A real upward drag
            // reveals its lower actions before checking system-bar clearance.
            val openingSheet = sheetFragment().requireDialog()
                .findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
            val openingLocation = IntArray(2)
            await("sheet window owns input") { sheetFragment().requireDialog().window!!.decorView.hasWindowFocus() }
            Thread.sleep(500)
            instrumentation.runOnMainSync { openingSheet.getLocationOnScreen(openingLocation) }
            val dragStart = (openingLocation[1] + sheetFragment().requireDialog().window!!.decorView.height) / 2
            instrumentation.uiAutomation.executeShellCommand("input swipe 540 $dragStart 540 100 500").use {
                java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
            }
            await("native sheet expanded") { BottomSheetBehavior.from(openingSheet).state == BottomSheetBehavior.STATE_EXPANDED }

            instrumentation.runOnMainSync {
                val wrapper = host.pageNavigators.values.single().ownerFragment.childFragmentManager.fragments
                    .filterIsInstance<NativelySheetFragment>().single()
                val root = wrapper.requireDialog().window!!.decorView as ViewGroup
                val sheet = wrapper.requireDialog().findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                val surface = sheet.background as MaterialShapeDrawable
                val route = wrapper.route.requireView()
                assertNull(route.background)
                    val window = wrapper.requireDialog().window!!
                assertEquals(window.decorView.height, root.height)
                val location = IntArray(2)
                root.getLocationInWindow(location)
                assertEquals(0, location[1])
                val close = button("Close sheet")!!
                close.getLocationInWindow(location)
                val inset = root.rootWindowInsets.getInsets(android.view.WindowInsets.Type.navigationBars()).bottom
                assertTrue("SafeArea action clears navigation region",
                    location[1] + close.height <= root.height - inset)

                val reference = BottomSheetDialog(activity)
                reference.setContentView(FrameLayout(reference.context))
                reference.show()
                val referenceRoot = reference.window!!.decorView
                referenceRoot.measure(
                    android.view.View.MeasureSpec.makeMeasureSpec(root.width, android.view.View.MeasureSpec.EXACTLY),
                    android.view.View.MeasureSpec.makeMeasureSpec(root.height, android.view.View.MeasureSpec.EXACTLY))
                referenceRoot.layout(0, 0, root.width, root.height)
                val stock = reference.findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                val expected = stock.background as MaterialShapeDrawable
                val bounds = RectF(0f, 0f, sheet.width.toFloat(), sheet.height.toFloat())
                assertEquals(expected.fillColor, surface.fillColor)
                assertEquals(expected.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds),
                    surface.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds), 0f)
                assertEquals(reference.behavior.maxWidth, BottomSheetBehavior.from(sheet).maxWidth)
                android.util.Log.i("SheetAcceptance", "window=${root.width}x${root.height} sheetTop=${sheet.top} " +
                    "color=${surface.fillColor?.defaultColor} corner=${surface.shapeAppearanceModel.topLeftCornerSize.getCornerSize(bounds)} " +
                    "navigationInset=$inset actionBottom=${location[1] + close.height}")
                reference.dismiss()
            }

            val wrapper = sheetFragment()
            await("sheet regains focus after stock reference") { wrapper.requireDialog().window!!.decorView.hasWindowFocus() }
            val sheet = wrapper.requireDialog().findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
            val editor = host.registry.values.filterIsInstance<NativelyEditText>()
                .single { it.nativelyPlaceholder == "Sheet editor" }
            instrumentation.runOnMainSync {
                assertNativeEditor(editor, activity, startDark)
                assertAccessoryDecoration(host, startDark)
            }
            click(editor)
            await("sheet keyboard visible") {
                sheet.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime())
            }
            instrumentation.runOnMainSync {
                assertTrue(editor.onCreateInputConnection(android.view.inputmethod.EditorInfo())!!
                    .commitText("sheet", 1))
            }
            instrumentation.runOnMainSync {
                val close = button("Close sheet")!!
                val point = IntArray(2)
                close.getLocationInWindow(point)
                val keyboard = sheet.rootWindowInsets.getInsets(android.view.WindowInsets.Type.ime()).bottom
                assertTrue("Resized action clears keyboard", point[1] + close.height <= sheet.rootView.height - keyboard)
            }
            val editedText = editor.text.toString()
            assertTrue("The current IME accepted text", editedText.isNotEmpty())
            val editable = editor.text
            val selection = editor.selectionStart to editor.selectionEnd

            val originalSurface = sheet.background as MaterialShapeDrawable
            val originalColor = originalSurface.fillColor
            instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (startDark) "no" else "yes"}").use {
                java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
            }
            await("retained surface switches theme") { originalSurface.fillColor != originalColor }
            await("native IME returns after configuration change") {
                sheet.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime())
            }
            instrumentation.runOnMainSync {
                assertSame(originalSurface, sheet.background)
                assertSame(wrapper, sheetFragment())
                assertEquals(editedText, editor.text.toString())
                assertSame(editable, editor.text)
                assertEquals(selection, editor.selectionStart to editor.selectionEnd)
                assertTrue(editor.hasFocus())
                assertTrue(sheet.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()))
                assertNativeEditor(editor, activity, !startDark)
            }
            repeat(2) {
                instrumentation.runOnMainSync { assertTrue(button("Toggle appearance")!!.performClick()) }
                await("explicit style applied") { editor.nativelyPlaceholderColor == 0xff339966L }
                instrumentation.runOnMainSync {
                    assertEquals(0xff8844cc.toInt(), editor.currentTextColor)
                    val bitmap = android.graphics.Bitmap.createBitmap(editor.width, editor.height,
                        android.graphics.Bitmap.Config.ARGB_8888)
                    editor.background.draw(android.graphics.Canvas(bitmap))
                    assertEquals("Explicit black underline remains black", 0xff000000.toInt(),
                        bitmap.getPixel(editor.width / 2, editor.height - 1))
                    bitmap.recycle()
                    assertSame(editable, editor.text)
                    assertTrue(editor.hasFocus())
                    assertTrue(button("Toggle appearance")!!.performClick())
                }
                await("explicit hint cleared") { editor.nativelyPlaceholderColor == null }
                instrumentation.runOnMainSync { assertNativeEditor(editor, activity, !startDark) }
            }
            instrumentation.uiAutomation.executeShellCommand("cmd uimode night ${if (startDark) "yes" else "no"}").use {
                java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
            }
            await("retained surface switches back") { originalSurface.fillColor == originalColor }
            await("native IME returns after second configuration change") {
                sheet.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime())
            }
            instrumentation.runOnMainSync {
                assertNativeEditor(editor, activity, startDark)
                assertAccessoryDecoration(host, startDark)
                assertSame(editable, editor.text)
                assertEquals(selection, editor.selectionStart to editor.selectionEnd)
                assertTrue(editor.hasFocus())
            }
            instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
            await("Back hides keyboard before sheet") {
                !sheet.rootWindowInsets.isVisible(android.view.WindowInsets.Type.ime()) &&
                    host.pageNavigators.values.single().committedRouteCount == 2
            }

            instrumentation.runOnMainSync { assertTrue(button("Close sheet")!!.performClick()) }
            await("dismissal restored presenter") {
                button("Open sheet") != null && host.pageNavigators.values.singleOrNull()?.committedRouteCount == 1
            }

            for (dismissal in listOf("outside", "drag", "back")) {
                await("presenter ready for $dismissal") { host.pageNavigators.values.single().isIdle }
                click(button("Open sheet")!!)
                await("reopened sheet for $dismissal") {
                    button("Close sheet") != null && host.pageNavigators.values.single().isIdle
                }
                val activeSheet = sheetFragment().requireDialog().findViewById<FrameLayout>(com.google.android.material.R.id.design_bottom_sheet)!!
                val position = IntArray(2)
                instrumentation.runOnMainSync { activeSheet.getLocationOnScreen(position) }
                when (dismissal) {
                    "outside" -> swipe(activeSheet.width / 2f, position[1] / 2f, position[1] / 2f)
                    "drag" -> swipe(activeSheet.width / 2f, position[1] + 20f, activeSheet.rootView.height - 1f)
                    else -> instrumentation.sendKeyDownUpSync(android.view.KeyEvent.KEYCODE_BACK)
                }
                await("$dismissal restores same presenter") {
                    button("Open sheet") != null && host.pageNavigators.values.single().let {
                        it.isIdle && it.committedRouteCount == 1
                    }
                }
                android.util.Log.i("SheetAcceptance", "$dismissal dismissal passed")
            }
            assertEquals("Four pushes and four actual dismissals settle exactly once", 8, settlements)
        } finally {
            instrumentation.uiAutomation.executeShellCommand("cmd uimode night no").use {
                java.io.FileInputStream(it.fileDescriptor).bufferedReader().readText()
            }
            instrumentation.runOnMainSync {
                host.eventDispatcher = priorDispatcher
                activity.finish()
            }
        }
    }

    private fun assertNativeEditor(editor: NativelyEditText, activity: MainActivity, dark: Boolean) {
        val reference = android.widget.EditText(android.view.ContextThemeWrapper(activity,
            if (dark) com.google.android.material.R.style.Theme_Material3Expressive_Dark_NoActionBar
            else com.google.android.material.R.style.Theme_Material3Expressive_Light_NoActionBar))
        fun pixels(drawable: android.graphics.drawable.Drawable, state: IntArray): IntArray {
            val bitmap = android.graphics.Bitmap.createBitmap(240, 96, android.graphics.Bitmap.Config.ARGB_8888)
            drawable.bounds = android.graphics.Rect(0, 0, 240, 96)
            drawable.state = state
            drawable.jumpToCurrentState()
            drawable.draw(android.graphics.Canvas(bitmap))
            val result = IntArray(240 * 96)
            bitmap.getPixels(result, 0, 240, 0, 0, 240, 96)
            bitmap.recycle()
            return result
        }
        val originalBounds = android.graphics.Rect(editor.background.bounds)
        val originalState = editor.background.state
        try {
            for (state in listOf(intArrayOf(android.R.attr.state_enabled),
                intArrayOf(android.R.attr.state_enabled, android.R.attr.state_focused))) {
                assertEquals(reference.textColors.getColorForState(state, 0), editor.textColors.getColorForState(state, 0))
                assertEquals(reference.hintTextColors.getColorForState(state, 0), editor.hintTextColors.getColorForState(state, 0))
                assertTrue("Native editor background parity dark=$dark state=${state.toList()}",
                    pixels(reference.background, state).contentEquals(pixels(editor.background, state)))
            }
        } finally {
            editor.background.bounds = originalBounds
            editor.background.state = originalState
        }
    }

    private fun assertAccessoryDecoration(host: NativelyAndroidHost, dark: Boolean) {
        for ((hint, expected) in listOf("Default accessory" to 0xff000000.toInt(),
            "Explicit accessory" to 0xffbb3355.toInt())) {
            val editor = host.registry.values.filterIsInstance<NativelyEditText>()
                .single { it.nativelyPlaceholder == hint }
            val decoration = generateSequence(editor.parent as? android.view.View) {
                it.parent as? android.view.View
            }.first { view ->
                val id = host.registry.entries.firstOrNull { it.value === view }?.key
                val state = id?.let(host::getDecorationState)
                state?.perSideBorders != null || (state?.borderWidth ?: 0.0) > 0.0
            }
            assertTrue("Accessory decoration spans editor and suffix", decoration.width > editor.width)
            val bitmap = android.graphics.Bitmap.createBitmap(decoration.width, decoration.height,
                android.graphics.Bitmap.Config.ARGB_8888)
            decoration.background.draw(android.graphics.Canvas(bitmap))
            val pixel = if (hint == "Default accessory") bitmap.getPixel(decoration.width - 10, decoration.height - 1)
                else bitmap.getPixel(decoration.width - 1, decoration.height / 2)
            bitmap.recycle()
            assertEquals("Shared accessory border retains its declared color", expected, pixel)
            android.util.Log.i("SheetAcceptance", "accessory=$hint dark=$dark editorWidth=${editor.width} " +
                "decorationWidth=${decoration.width} border=${Integer.toHexString(pixel)}")
        }
    }
}

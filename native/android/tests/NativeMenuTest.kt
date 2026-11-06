package com.natively.android

import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Pure host validation; presentation acceptance uses the actual generated application. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], manifest = Config.NONE, application = android.app.Application::class)
class NativeMenuTest {
    @Test fun destructiveFiveIsExplicitStrictAndKeepsDisabledAuthority() {
        val json = org.json.JSONObject(valid).put("version", 5)
        val rows = json.getJSONArray("items")
        for (index in 0 until rows.length()) rows.getJSONObject(index)
            .put("children", org.json.JSONObject.NULL).put("style", org.json.JSONObject.NULL)
            .put("checked", org.json.JSONObject.NULL).put("destructive", true)
        val menu = parse(json.toString())
        assertTrue(menu.rows[0].destructive)
        assertTrue(menu.rows[1].destructive)
        assertTrue(menu.selectable(1))
        assertFalse(menu.selectable(2))
        assertNull(menu.rows[0].tint)
        assertNull(menu.rows[0].style)

        val branch = org.json.JSONObject(rows.getJSONObject(0).toString())
            .put("token", "0000000000000003").put("destructive", false)
            .put("children", org.json.JSONArray().put(rows.getJSONObject(0)))
        json.put("items", org.json.JSONArray().put(branch))
        val nested = parse(json.toString())
        assertFalse(nested.rows[0].destructive)
        assertTrue(nested.rows[0].children!![0].destructive)
        assertTrue(nested.selectable(1))
        assertFalse(nested.selectable(3))
        branch.put("destructive", true)
        try { parse(json.toString()); fail("Destructive branch accepted") } catch (_: Exception) { }

        json.put("items", rows)
        val row = rows.getJSONObject(0)
        for (value in listOf<Any>(org.json.JSONObject.NULL, "true", 1)) {
            row.put("destructive", value)
            try { parse(json.toString()); fail("Invalid destructive boolean accepted") } catch (_: Exception) { }
        }
        row.remove("destructive")
        try { parse(json.toString()); fail("Missing destructive boolean accepted") } catch (_: Exception) { }
        row.put("destructive", true).put("checked", true)
        try { parse(json.toString()); fail("Destructive check accepted") } catch (_: Exception) { }
        row.put("checked", org.json.JSONObject.NULL).put("destructive", false)
        assertFalse(parse(json.toString()).rows[0].destructive)
        for (index in 0 until rows.length()) rows.getJSONObject(index).remove("destructive")
        json.put("version", 4)
        assertFalse(parse(json.toString()).rows[0].destructive)
        json.put("version", 3)
        for (index in 0 until rows.length()) rows.getJSONObject(index).remove("style")
        assertFalse(parse(json.toString()).rows[0].destructive)
    }

    @Test fun currentStateColorsDoNotEnableDisabledRowsAndCanClear() {
        val json = org.json.JSONObject(valid).put("version", 4)
        val rows = json.getJSONArray("items")
        for (index in 0 until rows.length()) rows.getJSONObject(index)
            .put("children", org.json.JSONObject.NULL).put("style", org.json.JSONObject.NULL)
        val row = rows.getJSONObject(0).put("checked", org.json.JSONObject.NULL)
        for ((enabled, color) in listOf(true to 0xffff0000L, false to 0xffef9a9aL,
                                       false to 0xff81c784L, true to 0xff2457a6L)) {
            row.put("enabled", enabled).put("iconColor", color)
            row.put("style", org.json.JSONObject().put("foregroundColor", color)
                .put("backgroundColor", org.json.JSONObject.NULL).put("textStyle", org.json.JSONObject.NULL)
                .put("padding", org.json.JSONObject.NULL).put("iconSize", org.json.JSONObject.NULL))
            val menu = parse(json.toString())
            assertEquals(color.toInt(), menu.rows[0].tint)
            assertEquals(color.toInt(), menu.rows[0].style!!.foregroundColor)
            assertEquals(enabled, menu.selectable(1))
        }
        row.put("iconColor", org.json.JSONObject.NULL).put("style", org.json.JSONObject.NULL)
        val cleared = parse(json.toString())
        assertNull(cleared.rows[0].tint)
        assertNull(cleared.rows[0].style)
    }

    @Test fun commandStyleFourIsStrictAndDoesNotChangeSelectionAuthority() {
        val json = org.json.JSONObject(valid).put("version", 4)
        val items = json.getJSONArray("items")
        for (index in 0 until items.length()) items.getJSONObject(index)
            .put("children", org.json.JSONObject.NULL).put("style", org.json.JSONObject.NULL)
        items.getJSONObject(0).put("checked", org.json.JSONObject.NULL)
        val style = org.json.JSONObject("""{"foregroundColor":4279383126,"backgroundColor":4293848814,"textStyle":{"fontSize":18,"fontWeight":700,"fontStyle":1,"fontFamily":"serif"},"padding":[2,4,8,6],"iconSize":30}""")
        items.getJSONObject(0).put("style", style)
        val menu = parse(json.toString())
        assertEquals(18.0, menu.rows[0].style!!.textStyle!!.fontSize)
        assertEquals(listOf(2.0, 4.0, 8.0, 6.0), menu.rows[0].style!!.padding)
        assertTrue(menu.selectable(1))
        assertFalse(menu.selectable(2))
        for (malformed in listOf(
            json.toString().replace("\"iconSize\":30", "\"iconSize\":-1"),
            json.toString().replace("\"foregroundColor\":4279383126", "\"foregroundColor\":true"),
            json.toString().replace("\"fontWeight\":700", "\"fontWeight\":650"),
            json.toString().replace("\"fontSize\":18", "\"fontSize\":false"),
            json.toString().replace("\"checked\":null", "\"checked\":true"),
            json.toString().replace("\"iconSize\":30", "\"unknown\":null,\"iconSize\":30")
        )) {
            try { parse(malformed); fail("Invalid style accepted") } catch (_: Exception) { }
        }
        items.getJSONObject(0).put("style", org.json.JSONObject.NULL)
        assertNull(parse(json.toString()).rows[0].style)
    }

    @Test fun anchorUsesControlFrameNotItsScrolledContent() {
        val activity = org.robolectric.Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val root = android.widget.FrameLayout(activity)
        activity.setContentView(root)
        val button = android.widget.Button(activity)
        root.addView(button, android.widget.FrameLayout.LayoutParams(48, 48).apply {
            leftMargin = 140; topMargin = 260
        })
        root.measure(android.view.View.MeasureSpec.makeMeasureSpec(400, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(800, android.view.View.MeasureSpec.EXACTLY))
        root.layout(0, 0, 400, 800)
        val rootPosition = IntArray(2).also { root.getLocationInWindow(it) }
        val expected = androidx.compose.ui.unit.IntRect(rootPosition[0] + 140, rootPosition[1] + 260,
            rootPosition[0] + 188, rootPosition[1] + 308)

        assertEquals(expected, NativelyAppBarMenu.anchorBoundsInWindow(button))
        // TextView/MaterialButton can scroll their content independently of the
        // control frame. Neither positive nor negative content scroll moves it.
        for (offset in listOf(524288, -120)) {
            button.scrollTo(offset, 17)
            assertEquals(expected, NativelyAppBarMenu.anchorBoundsInWindow(button))
        }
        activity.finish()
    }

    @Test fun anchorTracksAncestorScrollClippingDirectionAndRetainedMovement() {
        val activity = org.robolectric.Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val root = android.widget.FrameLayout(activity)
        activity.setContentView(root)
        val viewport = android.widget.FrameLayout(activity).apply { clipChildren = true }
        root.addView(viewport, android.widget.FrameLayout.LayoutParams(100, 100).apply {
            leftMargin = 40; topMargin = 80
        })
        val button = android.view.View(activity)
        viewport.addView(button, android.widget.FrameLayout.LayoutParams(48, 48).apply {
            leftMargin = 80; topMargin = 60
        })
        root.measure(android.view.View.MeasureSpec.makeMeasureSpec(400, android.view.View.MeasureSpec.EXACTLY),
            android.view.View.MeasureSpec.makeMeasureSpec(800, android.view.View.MeasureSpec.EXACTLY))
        root.layout(0, 0, 400, 800)
        val position = IntArray(2).also { root.getLocationInWindow(it) }
        fun expected(left: Int, top: Int, right: Int, bottom: Int) =
            androidx.compose.ui.unit.IntRect(position[0] + left, position[1] + top,
                position[0] + right, position[1] + bottom)

        assertEquals(expected(120, 140, 140, 180), NativelyAppBarMenu.anchorBoundsInWindow(button))
        viewport.scrollTo(30, 20)
        assertEquals(expected(90, 120, 138, 168), NativelyAppBarMenu.anchorBoundsInWindow(button))
        button.layoutDirection = android.view.View.LAYOUT_DIRECTION_RTL
        assertEquals(expected(90, 120, 138, 168), NativelyAppBarMenu.anchorBoundsInWindow(button))
        button.translationX = 7f
        button.translationY = 5f
        assertEquals(expected(97, 125, 140, 173), NativelyAppBarMenu.anchorBoundsInWindow(button))
        button.translationX = 200f
        assertNull(NativelyAppBarMenu.anchorBoundsInWindow(button))
        viewport.removeView(button)
        assertNull(NativelyAppBarMenu.anchorBoundsInWindow(button))
        activity.finish()
    }

    private val valid = """{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Show Completed","enabled":true,"checked":false,"icon":null,"iconColor":null},{"token":"0000000000000002","label":"Export","enabled":false,"checked":null,"icon":null,"iconColor":null}]}"""
    private fun parse(value: String) = NativelyNativeMenu.parse(RuntimeEnvironment.getApplication(), value)

    @Test fun hierarchyValidatesWholeTreeAndSelectsOnlyCurrentEnabledLeaves() {
        val leaf = """{"token":"0000000000000003","label":"Checked","enabled":true,"checked":true,"icon":null,"iconColor":null,"children":null}"""
        val empty = """{"token":"0000000000000004","label":"Empty","enabled":false,"checked":null,"icon":null,"iconColor":null,"children":[]}"""
        val branch = """{"token":"0000000000000002","label":"Branch","enabled":true,"checked":null,"icon":null,"iconColor":null,"children":[$leaf]}"""
        val encoded = """{"version":3,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[$branch,$empty]}"""
        val menu = parse(encoded)
        assertTrue(menu.selectable(3))
        assertFalse(menu.selectable(2))
        assertFalse(menu.selectable(4))
        assertEquals(true, menu.rows[0].children!![0].checked)
        assertFalse(menu.rows[1].enabled)
        for (invalid in listOf(
            encoded.replace("0000000000000003", "0000000000000002"),
            encoded.replace("\"children\":null", "\"children\":false"),
            encoded.replace("\"checked\":null", "\"checked\":true"),
            encoded.replace("\"version\":3", "\"version\":2"),
            encoded.replace("\"0000000000000007\"", "7777777777777777"),
            encoded.replace("\"enabled\":false", "\"enabled\":true")
        )) {
            try { parse(invalid); fail("Invalid hierarchy accepted") } catch (_: Exception) { }
        }
        for (type in listOf("IconButton", "TextButton", "UIButton", "AppBarIconButton")) {
            assertTrue(isValidEventForType(type, "nativeMenuSelect"))
            assertTrue(isValidEventForType(type, "nativeMenuLifecycle"))
        }
        assertFalse(isValidEventForType("UIView", "nativeMenuSelect"))
    }

    @Test fun composedBodyV23UsesNativeFittingAndRejectsNoncanonicalContent() {
        val context = RuntimeEnvironment.getApplication()
        val c = NativelyMeasurementHost.currentButtonContext(context)
        fun wire(): java.nio.ByteBuffer {
            val b = java.nio.ByteBuffer.allocate(4096).order(java.nio.ByteOrder.LITTLE_ENDIAN)
            fun string(value: String) { val bytes = value.toByteArray(); b.putShort(bytes.size.toShort()).put(bytes) }
            b.putInt(0x4d54414e).putInt(23).putInt(1).putInt(0)
            b.putInt(0).putShort(1).putShort(0).putShort(2).putShort(1).putInt(3).putLong(c.serial)
            string(c.resource); string(c.locale); b.putDouble(c.density); string(""); string("")
            b.putDouble(14.0).putShort(400).put(0).put(0).put(0).put(0).putShort(0)
            for (value in listOf(1.0, 0.0, -1.0, 0.0, -1.0)) b.putDouble(value)
            b.put(1).put(0).put(0).put(0)
            repeat(36 + 40) { b.put(0) }
            b.putDouble(32.0).putDouble(24.0)
            b.putInt(16, b.position() - 16).putInt(12, b.position() - 16)
            b.flip(); return b
        }
        val response = java.nio.ByteBuffer.allocate(1024).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        assertEquals(68L, NativelyMeasurementHost.measureBatch(wire(), response, context))
        assertEquals(23, response.getInt(4))
        assertEquals(0, response.getInt(24))
        val themed = android.view.ContextThemeWrapper(context,
            com.google.android.material.R.style.Theme_Material3Expressive_DayNight_NoActionBar)
        val reference = com.google.android.material.button.MaterialButton(themed, null,
            com.google.android.material.R.attr.materialIconButtonStyle).apply {
            text = ""; isAllCaps = false; setSingleLine(true)
            typeface = android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.NORMAL)
            setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, (14 * c.density).toFloat())
            layoutDirection = android.view.View.LAYOUT_DIRECTION_RTL
            gravity = android.view.Gravity.CENTER
            icon = object : android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT) {
                override fun getIntrinsicWidth() = kotlin.math.ceil(32 * c.density).toInt()
                override fun getIntrinsicHeight() = kotlin.math.ceil(24 * c.density).toInt()
            }
            iconSize = 0; iconPadding = 0
            iconGravity = com.google.android.material.button.MaterialButton.ICON_GRAVITY_TEXT_START
            measure(android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED),
                android.view.View.MeasureSpec.makeMeasureSpec(0, android.view.View.MeasureSpec.UNSPECIFIED))
        }
        assertEquals(reference.measuredWidth / c.density, response.getDouble(28), 0.001)
        assertEquals(reference.measuredHeight / c.density, response.getDouble(36), 0.001)
        val malformed = wire().apply { put(limit() - 17, 1) }
        val status = NativelyMeasurementHost.measureBatch(malformed, response, context)
        assertTrue(status < 0 || response.getInt(24) < 0)
    }

    @Test fun associationVersionTwoRequiresPositiveOwner() {
        val current = valid
        assertEquals(7L, parse(current).owner)
        try {
            NativelyNativeMenu.parse(RuntimeEnvironment.getApplication(), current, minimumVersion = 3)
            fail("A body association cannot use the flat AppBar v2 contract")
        } catch (_: IllegalArgumentException) { }
        for (owner in listOf("0000000000000000", "8000000000000000", "7")) {
            try { parse(current.replace("0000000000000007", owner)); fail("Invalid owner accepted") } catch (_: Exception) { }
        }
    }

    @Test fun essentialStatesAndAndroidSizeNoOp() {
        val menu = parse(valid)
        assertTrue(menu.canOpen)
        assertEquals(false, menu.rows[0].checked)
        assertNull(menu.rows[1].checked)
        assertFalse(menu.rows[1].enabled)
        assertTrue(parse(valid.replace("\"iosPreferredElementSize\":null", "\"iosPreferredElementSize\":1")).canOpen)
        assertFalse(parse(valid.replace("\"enabled\":true", "\"enabled\":false")).canOpen)
        assertFalse(parse("""{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[]}""").canOpen)
    }

    @Test fun invalidDescriptorsFailBeforePresentation() {
        for (invalid in listOf(
            valid.replace("\"version\":2", "\"version\":2.0"),
            valid.replace("\"owner\":\"0000000000000007\",", ""),
            valid.replace("\"version\":2,\"owner\":\"0000000000000007\"", "\"version\":1"),
            valid.replace("0000000000000002", "0000000000000001"),
            valid.replace("0000000000000001", "8000000000000001"),
            valid.replace("0000000000000001", "0000000000000000"),
            valid.replace("Show Completed", " "),
            valid.replace("\"checked\":false", "\"checked\":0"),
            valid.replace("\"iconColor\":null", "\"iconColor\":4294967296"),
            valid.replace("\"icon\":null", "\"icon\":{\"kind\":\"symbol\",\"name\":\"person\"}"),
            valid.replace("\"version\":2", "\"extra\":1,\"version\":2")
        )) {
            try { parse(invalid); fail("Invalid descriptor accepted") } catch (_: Exception) { }
        }
    }
}

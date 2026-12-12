package com.natively.android

internal fun isScrollType(type: String): Boolean =
    type == "UIScrollView" || type == "ScrollView"

internal fun isSupportedViewType(type: String): Boolean =
    type == "NativeParagraph" || type == "NativeListTile" || type == "NativeSwitch" ||
    type == "NativeSlider" || type == "NativeLinearProgress" || type == "NativeSegmentedButton" ||
        type == "UIImageView" || type == "NativeCircularProgress" ||
        type in setOf("NavigationShell", "NavigationBar") || isTextType(type) || isSelectableTextType(type) ||
        isEditableTextType(type) || isButtonType(type) || isContainerType(type) || isScrollType(type)

internal fun isEditableTextType(type: String): Boolean =
    type == "UITextField" || type == "NativelyTextView"

internal fun isSelectableTextType(type: String): Boolean =
    type == "UITextView"

internal fun isTextType(type: String): Boolean =
    type == "UILabel" || type == "TextView" || type == "Text"

internal fun isAnyTextType(type: String): Boolean =
    type == "NativeParagraph" || isTextType(type) || isSelectableTextType(type) || isEditableTextType(type)

internal fun isButtonType(type: String): Boolean =
    type == "UIButton" || type == "Button" || type == "TextButton" || type == "IconButton" || type == "AppBarIconButton"

internal fun isContainerType(type: String): Boolean =
    type == "UIView" || type == "IndexedStack" || type == "ViewGroup" || type == "FrameLayout" || type == "View" || type == "AppBar" ||
        type == "AppBarEnvelope" || type == "AppBarSearch" || type == "GlassContainer" ||
        type == "NativeRefreshIndicator" || isScrollType(type)

internal fun isValidEventForType(type: String?, eventType: String): Boolean {
    if (type == "NativeSwitch" || eventType == "switchChanged") {
        return type == "NativeSwitch" && eventType == "switchChanged"
    }
    if (type == "NativeSlider" || eventType == "sliderChanged") {
        return type == "NativeSlider" && eventType == "sliderChanged"
    }
    if (type == "NativeSegmentedButton" || eventType == "segmentChanged") {
        return type == "NativeSegmentedButton" && eventType == "segmentChanged"
    }
    if (type == "NativeRefreshIndicator" || eventType == "refreshRequested") {
        return type == "NativeRefreshIndicator" && eventType == "refreshRequested"
    }
    if (type == "NativeLinearProgress") return false
    if (type == "NativeListTile") return eventType == "onTap" || eventType == "onTrailingTap"
    if (type == "UIImageView" || type == "NativeCircularProgress" || type == "GlassContainer") return false
    if (type == "NavigationShell") return eventType in setOf("tabIntent", "tabViewport")
    if (type == "NavigationBar") return eventType == "tabIntent"
    if (type == "AppBarSearch" && eventType in setOf("edit", "submit", "focusChange", "searchActivity", "searchEnvironment", "searchResultsRequired")) return true
    if (eventType in setOf("nativeMenuSelect", "nativeMenuLifecycle") && type in setOf("AppBarIconButton", "IconButton", "TextButton", "UIButton")) return true
    if ((eventType == "hostedBounds" || eventType == "imageState") && type == "UIView") return true
    if (eventType == "navigation" && type == "UIView") return true
    if (eventType == "onTap") return true
    if (eventType == "onPressed" && type != null && (isButtonType(type) || type == "AppBar")) return true
    if (type in setOf("TextButton", "IconButton", "AppBarIconButton") && eventType in setOf("onLongPress", "buttonPressed", "buttonHover", "buttonFocus")) return true
    if (eventType == "scroll" && type != null && isScrollType(type)) return true
    if (eventType == "scrollAnimationEnd" && type != null && isScrollType(type)) return true
    if (eventType in setOf("edit", "submit", "focusChange") && type != null && isEditableTextType(type)) return true
    return false
}


internal fun isSupported2dTransform(serialized: String): Boolean {
    val m = serialized.split(',').mapNotNull { it.toDoubleOrNull() }
    if (m.size != 16 || m.any { !it.isFinite() }) return false
    val e = 1e-9
    if (kotlin.math.abs(m[2]) > e || kotlin.math.abs(m[3]) > e ||
        kotlin.math.abs(m[6]) > e || kotlin.math.abs(m[7]) > e ||
        kotlin.math.abs(m[8]) > e || kotlin.math.abs(m[9]) > e ||
        kotlin.math.abs(m[10] - 1.0) > e || kotlin.math.abs(m[11]) > e ||
        kotlin.math.abs(m[14]) > e || kotlin.math.abs(m[15] - 1.0) > e) return false
    return kotlin.math.abs(m[0] * m[4] + m[1] * m[5]) <= e
}

internal fun isSupportedGradientDescriptor(descriptor: String): Boolean {
    val p = descriptor.split(',')
    fun tileAt(index: Int) = p.getOrNull(index)?.toIntOrNull() == 0
    return when (p.firstOrNull()) {
        "linear" -> p.size in 6..7 && tileAt(5)
        "radial" -> p.size in 8..9 && tileAt(7) &&
            p[1].toDoubleOrNull() == p[4].toDoubleOrNull() &&
            p[2].toDoubleOrNull() == p[5].toDoubleOrNull() &&
            p[6].toDoubleOrNull() == 0.0
        "sweep" -> p.size in 6..7 && tileAt(5) &&
            ((p[4].toDoubleOrNull() ?: return false) -
                (p[3].toDoubleOrNull() ?: return false) - 2.0 * Math.PI).let { kotlin.math.abs(it) <= 1e-9 }
        else -> false
    }
}

internal fun hasOnlyNormalBlurStyles(serialized: String): Boolean =
    serialized.split(';').all { record ->
        val parts = record.split(',')
        parts.size >= 4 && (parts.getOrNull(5)?.toIntOrNull() ?: 0) == 0
    }

internal fun isPassiveNativeContent(type: String?): Boolean = type in setOf("UIView", "UIImageView", "UILabel", "NativeParagraph", "NativeCircularProgress")

internal fun decorationCenterSlice(value: NativelyValue): android.graphics.RectF? {
    val encoded = (value as? NativelyValue.StringValue)?.value ?: return null
    val components = encoded.split(',')
    if (components.size != 4) return null
    val numbers = components.map { it.toDoubleOrNull() ?: return null }
    if (numbers.any { !it.isFinite() || !it.toFloat().isFinite() } ||
        numbers[0] <= 0 || numbers[1] <= 0 ||
        numbers[2] <= numbers[0] || numbers[3] <= numbers[1]) return null
    return android.graphics.RectF(numbers[0].toFloat(), numbers[1].toFloat(),
        numbers[2].toFloat(), numbers[3].toFloat())
}

internal fun managedDecorationAssetName(name: String): Boolean =
    name.isNotEmpty() && !name.startsWith('/') && !name.contains('\\') &&
        name.split('/').all { it.isNotEmpty() && it != "." && it != ".." }

internal fun decorationSlicePixels(
    slice: android.graphics.RectF,
    scale: Double,
    width: Int,
    height: Int
): IntArray? {
    val divisions = listOf(slice.left, slice.right, slice.top, slice.bottom).map {
        val value = it * scale
        if (!value.isFinite() || value > Int.MAX_VALUE) return null
        kotlin.math.floor(value + 0.5).toInt()
    }
    if (divisions[0] <= 0 || divisions[1] <= divisions[0] || divisions[1] >= width ||
        divisions[2] <= 0 || divisions[3] <= divisions[2] || divisions[3] >= height) return null
    return divisions.toIntArray()
}

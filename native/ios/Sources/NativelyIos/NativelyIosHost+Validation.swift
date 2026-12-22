import Foundation
import CoreFoundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#endif

extension NativelyIosHost {
    /// Keeps the ABI admission contract equal to Android View's 2D transform
    /// surface. UIKit could accept richer CATransform3D values, but admitting
    /// them here would make the cross-platform API silently asymmetric.
    private func isSupported2DTransform(_ serialized: String) -> Bool {
        let values = serialized.split(separator: ",").compactMap { Double($0) }
        guard values.count == 16, values.allSatisfy({ $0.isFinite }) else { return false }
        let e = 1e-9
        guard abs(values[2]) <= e, abs(values[3]) <= e,
              abs(values[6]) <= e, abs(values[7]) <= e,
              abs(values[8]) <= e, abs(values[9]) <= e,
              abs(values[10] - 1) <= e, abs(values[11]) <= e,
              abs(values[14]) <= e, abs(values[15] - 1) <= e else { return false }
        // The two 2D basis vectors must be orthogonal; otherwise the matrix
        // contains shear that Android View cannot represent with scale/rotate.
        return abs(values[0] * values[4] + values[1] * values[5]) <= e
    }

    private func isSupportedGradientDescriptor(_ descriptor: String) -> Bool {
        let p = descriptor.split(separator: ",").map(String.init)
        func tileIsClamp(_ index: Int) -> Bool {
            guard p.indices.contains(index), let tile = Int(p[index]) else { return false }
            return tile == 0
        }
        switch p.first {
        case "linear":
            return (p.count == 6 || p.count == 7) && tileIsClamp(5)
        case "radial":
            guard (p.count == 8 || p.count == 9), tileIsClamp(7),
                  let cx = Double(p[1]), let cy = Double(p[2]),
                  let fx = Double(p[4]), let fy = Double(p[5]),
                  let focalRadius = Double(p[6]) else { return false }
            return cx == fx && cy == fy && focalRadius == 0
        case "sweep":
            guard (p.count == 6 || p.count == 7), tileIsClamp(5),
                  let start = Double(p[3]), let end = Double(p[4]) else { return false }
            return abs((end - start) - 2.0 * Double.pi) <= 1e-9
        default:
            return false
        }
    }

    private func hasOnlyNormalBlurStyles(_ serialized: String) -> Bool {
        if serialized.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") {
            return Self.decodeColorShadows(serialized) != nil
        }
        return serialized.split(separator: ";").allSatisfy { record in
            let fields = record.split(separator: ",")
            guard fields.count >= 4 else { return false }
            return fields.count < 6 || Int(fields[5]) == 0
        }
    }

    /// Strict positive decimal lengths bounded by the final action count.
    func appBarGroupLengths(_ encoded: String, count: Int) -> [Int]? {
        if encoded.isEmpty { return count == 0 ? [] : nil }
        var remaining = count
        var result: [Int] = []
        for field in encoded.split(separator: ",", omittingEmptySubsequences: false) {
            guard let length = Int(field), length > 0, length <= remaining,
                  String(length) == field else { return nil }
            remaining -= length
            result.append(length)
        }
        return remaining == 0 ? result : nil
    }

    func validTabEvent(type: String?, event: String) -> Bool {
        if type == "NavigationShell" {
            return event == "tabIntent" || event == "tabViewport" || event == "tabAccessoryViewport" ||
                event == "tabSectionIntent"
        }
        if type == "NavigationBar" {
            return event == "tabIntent" || event == "tabChrome" || event == "tabObstruction" ||
                event == "tabAccessoryViewport" || event == "tabHostedScroll"
        }
        return event != "tabIntent" && event != "tabViewport" && event != "tabChrome" &&
            event != "tabObstruction" && event != "tabAccessoryViewport" && event != "tabSectionIntent" &&
            event != "tabHostedScroll"
    }

    func validatePropertyType(viewType: String?, name: String, value: NativelyValue) -> Bool {
        if viewType == "AppBarIconButton", name == "buttonBackground",
           value.colorDescription?.canBeViewTint == false { return false }
        if name == "stockDialogUpdate", viewType == "UIView" {
            guard case .stringValue(let encoded) = value else { return false }
            return NativelyAlertUpdate.decode(encoded) != nil
        }
        if name == "nativeTheme", ["NavigationBar", "NavigationShell", "AppBar", "UIView"].contains(viewType ?? "") {
            if value == .nullValue { return true }
            guard case .stringValue(let encoded) = value else { return false }
            return NativelyThemePalette.decode(encoded) != nil
        }
        #if canImport(UIKit)
        if viewType == "AppBarIconButton", name == "buttonArtworkProfile" {
            if value == .nullValue { return true }
            guard case .intValue(let profile) = value else { return false }
            return (1...4).contains(profile)
        }
        if name == "navigationArtwork" {
            if viewType == "UIView" { return value == .boolValue(true) }
            return ["NavigationBar", "NavigationShell", "AppBarIconButton"].contains(viewType ?? "") &&
                NativelyTabArtwork.decode(value) != nil
        }
        #endif
        if viewType == "NavigationShell" {
            #if canImport(UIKit)
            if name == "navigationShell", case .stringValue(let encoded) = value {
                return NativelyTabShellView.Configuration.decode(encoded) != nil
            }
            #endif
            return false
        }
        if name == "hidden" {
            guard viewType != "AppBar", viewType != "AppBarIconButton",
                  viewType != "AppBarSearch" else { return false }
            if case .boolValue = value { return true }
            return value == .nullValue
        }
        if viewType == "GlassContainer" {
            #if canImport(UIKit)
            if name == "glassForegroundBlur", natively_ios_glass_morph_version() == 1 {
                return value == .boolValue(true) || value == .nullValue
            }
            if name == "glassAppearance" {
                if case .stringValue(let value) = value {
                    return NativelyGlassAppearance.decode(value) != nil
                }
                return value == .nullValue
            }
            #endif
            return false
        }
        if viewType == "GlassGroup" {
            if name == "glassMorph", natively_ios_glass_morph_version() == 1 {
                return value == .boolValue(true) || value == .nullValue
            }
            guard name == "glassSpacing" else { return false }
            if case .doubleValue(let distance) = value { return distance.isFinite && distance >= 0 }
            return value == .nullValue
        }
        if viewType == "NavigationBar" {
            #if canImport(UIKit)
            if name == "navigationBar", case .stringValue(let encoded) = value {
                return NativelyNavigationBarView.Configuration.decode(encoded) != nil
            }
            #endif
            return false
        }
        if let valid = NativelyImageWire.valid(viewType, name, value) { return valid }
        #if canImport(UIKit)
        if viewType == "NativeSwitch" {
            switch (name, value) {
            case ("checked", .boolValue), ("enabled", .boolValue),
                 ("semanticsLabel", .stringValue), ("semanticsLabel", .nullValue):
                return true
            default:
                return false
            }
        }
        if viewType == "NativeSlider" { return NativelySlider.validProperty(name, value) }
        if viewType == "NativeTimePicker" {
            guard name == "timePickerInitialMinutes", case .intValue(let minutes) = value else { return false }
            return (0..<1440).contains(minutes)
        }
        if viewType == "NativeDatePicker" {
            guard #available(iOS 16.0, *), name == "datePickerDescriptor",
                  case .stringValue(let encoded) = value else { return false }
            return NativelyDatePicker.Descriptor(encoded) != nil
        }
        if viewType == "NativeSegmentedButton" { return NativelySegmentedButton.validProperty(name, value) }
        if viewType == "NativeRefreshIndicator" {
            if case .boolValue = value { return name == "refreshing" }
            return false
        }
        if viewType == "NativeLinearProgress" { return NativelyLinearProgress.validProperty(name, value) }
        if viewType == "NativeCircularProgress" { return NativelyCircularProgress.validProperty(name, value) }
        if viewType == "AppBarSearch" { return NativelyAppBarSearch.valid(name, value) }
        if viewType == "AppBar" && name == "searchNode" {
            if value == .nullValue { return true }
            if case .intValue(let id) = value { return id > 0 }
            return false
        }
        if name == "menuAnchor" {
            if value == .nullValue { return ["AppBarIconButton", "IconButton", "TextButton", "UIButton"].contains(viewType ?? "") }
            guard [5, 6].contains(natively_ios_app_bar_menu_abi_version()) else { return false }
            guard ["AppBarIconButton", "IconButton", "TextButton", "UIButton"].contains(viewType ?? ""), case .stringValue(let encoded) = value else { return false }
            guard let menu = try? NativelyNativeMenu.parse(encoded,
                minimumVersion: viewType == "AppBarIconButton" ? 2 : 3) else { return false }
            return natively_ios_app_bar_menu_abi_version() != 6 || menu.supportsActionSheet
        }
        if viewType == "IconButton" && name == "hostedSubtreeRoot" {
            if case .intValue(let id) = value { return id > 0 }; return value == .nullValue
        }
        if viewType == "IconButton" && name == "hostedSubtreeMode" { return value == .nullValue || value == .intValue(1) }
        if ["TextButton", "IconButton"].contains(viewType ?? "") {
            return NativelyMeasurementHost.validButtonProperty(name, value)
        }
        if viewType == "AppBarIconButton" {
            if name == "buttonIOSBarForegroundColor" {
                if case .nullValue = value { return true }
                guard #available(iOS 26.0, *) else { return false }
                if value.isColorValue { return true }
                return false
            }
            if name == "buttonIOSBarSharesBackground" || name == "buttonIOSBarProminent" {
                if case .nullValue = value { return true }
                guard #available(iOS 26.0, *) else { return false }
                if case .boolValue = value { return true }
                return false
            }
            if name == "hostedSubtreeRoot" {
                if case .intValue(let id) = value { return id > 0 }
                return value == .nullValue
            }
            if name == "hostedStatusText" {
                if value == .nullValue { return true }
                if case .stringValue(let text) = value { return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf8.count <= 65535 }
                return false
            }
            if name == "hostedSubtreeMode" {
                return value == .nullValue || value == .intValue(0) || value == .intValue(1)
            }
            if name == "buttonHostedGeneric" {
                return value == .nullValue || value == .boolValue(true)
            }
            if name == "buttonHostedControl" {
                if case .nullValue = value { return true }
                return value == .intValue(1)
            }
            if NativelyMeasurementHost.hostedBoundsProperties.contains(name) {
                if case .nullValue = value { return true }
                if case .doubleValue(let number) = value { return number.isFinite && number >= 0 }
                return false
            }
            return NativelyMeasurementHost.validButtonProperty(name, value)
        }
        if name == "hostedPreferredWidth" || name == "hostedPreferredHeight" {
            guard viewType == "UIView" else { return false }
            if case .doubleValue(let size) = value { return size.isFinite && size >= 0 && size <= Double(Int32.max) }
            return value == .nullValue
        }
        if viewType == "AppBar" {
            if name == "iosLeadingSupplementsBackButton" {
                if case .boolValue = value { return true }
                return value == .nullValue
            }
            if name == "iosBackButtonTitle" || name == "iosBackIndicatorText" {
                if case .stringValue = value { return true }
                return value == .nullValue
            }
            if name == "appBarPaint" {
                if case .nullValue = value { return true }
                if case .stringValue(let encoded) = value { return NativelyAppBarPaint.decode(encoded) != nil }
                return false
            }
            if name == "appBarTitleSize" {
                if case .nullValue = value { return true }
                if case .intValue(let size) = value { return (0...2).contains(size) }
                return false
            }
            if name == "appBarLeadingId" || name == "appBarTitleRoot" {
                if case .nullValue = value { return true }
                if case .intValue(let id) = value { return id > 0 }
                return false
            }
            if name == "appBarAutomaticallyImplyLeading" {
                if case .nullValue = value { return true }
                if case .boolValue = value { return true }
                return false
            }
            if name == "appBarIOSActionGroups" {
                if case .nullValue = value { return true }
                guard #available(iOS 26.0, *) else { return false }
                if case .stringValue = value { return true }
                return false
            }
            if name == "appBarDirection" {
                if case .nullValue = value { return true }
                if case .intValue(let direction) = value { return direction == 0 || direction == 1 }
                return false
            }
            if name == "appBarTitleAlignment" || name == "appBarExpandedTitleAlignment" {
                if case .nullValue = value { return true }
                if case .intValue(let alignment) = value { return alignment == 1 || alignment == 2 }
                return false
            }
            if name.hasPrefix("appBarSubtitle.") {
                let field = String(name.dropFirst("appBarSubtitle.".count))
                guard ["text", "fontFamily", "textColor", "fontSize", "fontWeight",
                       "fontStyle", "textDirection"].contains(field) else { return false }
                if case .nullValue = value { return true }
                switch (field, value) {
                case ("text", .stringValue), ("fontFamily", .stringValue), ("textColor", .colorValue), ("textColor", .extendedColorValue):
                    return true
                case ("fontSize", .doubleValue(let size)):
                    return size.isFinite && size > 0 && size <= 4096
                case ("fontWeight", .intValue(let weight)):
                    return (100...900).contains(weight) && weight % 100 == 0
                case ("fontStyle", .intValue(let number)), ("textDirection", .intValue(let number)):
                    return number == 0 || number == 1
                default: return false
                }
            }
            if name.hasPrefix("appBarTitle.") {
                return validatePropertyType(viewType: "UILabel", name: String(name.dropFirst("appBarTitle.".count)), value: value)
            }
            return false
        }
        #endif
        switch name {
        case "backgroundColor":
            if value.isColorValue { return true }
            if case .nullValue = value { return true }

        case "opacity":
            if case .doubleValue(let d) = value { return d >= 0 && d <= 1 }
            if case .nullValue = value { return true }

        case "text":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .attributedText(let text) = value {
                    return text.runs.allSatisfy { $0.fontSize > 0 || (viewType == "UITextView" || viewType == "NativeParagraph") && $0.fontSize == 0 }
                }
                if case .nullValue = value { return true }
            }

        case "title":
            if viewType == nil || viewType == "UIButton" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textColor":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if value.isColorValue { return true }
                if case .nullValue = value { return true }
            }

        case "maxLines":
            guard viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" else { return false }
            if case .intValue(let count) = value { return count > 0 && count <= Int64(Int32.max) }
            if case .nullValue = value { return true }

        case "textSoftWrap":
            guard viewType == nil || viewType == "NativeParagraph" || viewType == "UITextView" else { return false }
            if case .boolValue = value { return true }
            return value == .nullValue

        case "sectionHeading":
            guard viewType == "NativeParagraph" else { return false }
            if case .boolValue = value { return true }
            return value == .nullValue

        case "groupedList":
            #if canImport(UIKit)
            guard viewType == "NativeGroupedList", case .stringValue(let descriptor) = value else { return false }
            return NativelyGroupedListConfiguration.decode(descriptor) != nil
            #else
            return false
            #endif

        case "textOverflow":
            guard viewType == nil || viewType == "NativeParagraph" || viewType == "UITextView" else { return false }
            if case .intValue(let mode) = value { return mode == 0 || viewType == "NativeParagraph" && (1...3).contains(mode) }
            return value == .nullValue

        case "fontSize":

            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let d) = value { return d.isFinite && (d > 0 || ((viewType == "UITextView" || viewType == "NativeParagraph") && d == 0)) }
                if case .nullValue = value { return true }
            }

        case "fontWeight":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let w) = value { return w >= 100 && w <= 900 }
                if case .nullValue = value { return true }
            }

        case "fontStyle":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let s) = value { return s == 0 || s == 1 }
                if case .nullValue = value { return true }
            }

        case "hostedButtonGlyph":
            #if canImport(UIKit)
            guard viewType == "UILabel", #available(iOS 17.0, *) else { return false }
            switch value {
            case .nullValue: return true
            case .stringValue(let descriptor): return (try? NativelyHostedSymbol(descriptor)) != nil
            default: return false
            }
            #else
            return false
            #endif
        case "systemSymbol":
            guard viewType == "UILabel" else { return false }
            if case .nullValue = value { return true }
            if case .stringValue(let descriptor) = value {
                #if canImport(UIKit)
                return (try? NativelyTextStyleResolver.systemSymbolLabel(descriptor)) != nil
                #else
                return false
                #endif
            }

        case "fontFamily":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textAlign":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let a) = value { return a >= 0 && a <= 2 }
                if case .nullValue = value { return true }
            }

        case "interactiveSelectionEnabled":
            if viewType == nil || viewType == "UITextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "semanticsLabel":
            if viewType == nil || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "borderWidth":
            if case .doubleValue(let d) = value { return d >= 0 }
            if case .nullValue = value { return true }

        case "borderColor":
            if value.isColorValue { return true }
            if case .nullValue = value { return true }

        case "borderStyle":
            if case .intValue = value { return true }
            if case .nullValue = value { return true }

        case "borders":
            if case .stringValue(let encoded) = value {
                return !encoded.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") || Self.decodeColorBorders(encoded) != nil
            }
            if case .nullValue = value { return true }

        case "borderRadius":
            if case .doubleValue(let d) = value { return d >= 0 }
            if case .nullValue = value { return true }

        case "borderRadiusCorners":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "shape":
            if case .intValue(let s) = value { return s >= 0 && s <= 2 }
            if case .nullValue = value { return true }

        case "clipOval":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "clipBehavior":
            if case .intValue(let c) = value { return c >= 0 && c <= 1 }
            if case .nullValue = value { return true }

        case "transform":
            if case .stringValue(let s) = value { return isSupported2DTransform(s) }
            if case .nullValue = value { return true }

        case "transformAlignment", "transformOrigin":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "transformHitTests":
            if case .boolValue(let b) = value { return b }
            if case .nullValue = value { return true }

        case "gradientType":
            if case .stringValue(let descriptor) = value { return isSupportedGradientDescriptor(descriptor) }
            if case .nullValue = value { return true }

        case "gradientColors":
            if case .stringValue(let encoded) = value {
                return !encoded.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") || NativelyColor.decodeList(encoded) != nil
            }
            return value == .nullValue
        case "gradientStops":

            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "shadows":
            if case .stringValue(let serialized) = value { return hasOnlyNormalBlurStyles(serialized) }
            if case .nullValue = value { return true }

        case "imageCenterSlice":
            return value == .nullValue || decorationCenterSlice(value) != nil

        case "imageUri":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "imageFit":
            if case .intValue(let fit) = value { return fit >= 0 && fit <= 6 }
            if case .nullValue = value { return true }

        case "imageRepeat":
            if case .intValue(let repeatMode) = value { return repeatMode >= 0 && repeatMode <= 3 }
            if case .nullValue = value { return true }

        case "imageOpacity":
            if case .doubleValue(let d) = value { return d >= 0 && d <= 1 }
            if case .nullValue = value { return true }

        case "imageScale":
            if case .doubleValue(let d) = value { return d > 0 }
            if case .nullValue = value { return true }

        case "imageAlignment":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "backgroundBlendMode":
            // Phase 9 defers background blend modes on iOS. Core Animation's
            // compositingFilter is not an admitted iOS rendering contract here,
            // so only property removal is accepted.
            if case .nullValue = value { return true }

        case "isForeground":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "scrollDirection":
            if case .intValue(let dir) = value { return dir == 0 || dir == 1 }
            if case .nullValue = value { return true }

        case "contentScrollView":
            if viewType == "NativeGroupedList" {
                guard natively_ios_grouped_list_app_bar_abi_version() == 1 else { return false }
                if case .boolValue = value { return true }
                return value == .nullValue
            }
            if viewType == nil || viewType == "UIScrollView" ||
                viewType == "ScrollView" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "keyboardDismissBehavior":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" {
                if case .intValue(let behavior) = value { return (0...2).contains(behavior) }
                if case .nullValue = value { return true }
            }

        case "reverse":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "keepsEndVisible", "scrollPageSnapping":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textDirection":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" || viewType == "NativePlainList" || viewType == "NativeParagraph" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let dir) = value { return dir == 0 || dir == 1 }
                if case .nullValue = value { return true }
            }

        case "contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax":
            if case .doubleValue(let d) = value { return !d.isNaN && !d.isInfinite && d >= 0 }
            if case .nullValue = value { return true }


        case "scrollEnabled", "scrollbarVisible":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        // Phase 13: Text input properties
        case "placeholder":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "placeholderColor":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if value.isColorValue { return true }
                if case .nullValue = value { return true }
            }

        case "placeholderFontSize":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let size) = value { return size > 0 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontWeight":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let weight) = value { return weight >= 100 && weight <= 900 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontStyle":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let style) = value { return style == 0 || style == 1 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontFamily":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "editorVisualHeight":
            if viewType == nil || viewType == "UIView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let height) = value { return height.isFinite && height >= 0 }
                if case .nullValue = value { return true }
            }

        case "groupedListCanvas":
            if viewType == "UIView" {
                switch value {
                case .boolValue, .nullValue: return true
                case .colorValue, .extendedColorValue: return (10...11).contains(natively_ios_list_tile_version())
                default: return false
                }
            }
            guard viewType == "NativeGroupedList", (10...11).contains(natively_ios_list_tile_version()) else { return false }
            switch value {
            case .colorValue, .extendedColorValue, .boolValue(false), .nullValue: return true
            default: return false
            }

        case "contentInsetAdjustmentBehavior":
            guard ["UIScrollView", "NativePlainList", "NativeGroupedList"].contains(viewType),
                  natively_ios_content_inset_adjustment_abi_version() == 1 else { return false }
            if case .intValue(let mode) = value { return (0...3).contains(mode) }
            return value == .nullValue

        case "scrollIndicatorBottomInset":
            guard viewType == "UIScrollView",
                  natively_ios_ordinary_scroll_indicator_abi_version() == 1 else { return false }
            if case .doubleValue(let amount) = value { return amount.isFinite && amount >= 0 }
            return value == .nullValue

        case "groupedListIndicatorBottomInset":
            guard viewType == "NativeGroupedList",
                  natively_ios_grouped_list_scroll_indicator_abi_version() == 1 else { return false }
            if case .doubleValue(let amount) = value { return amount.isFinite && amount >= 0 }
            return value == .nullValue

        case "groupedListAutomaticInsets":
            guard viewType == "NativeGroupedList" else { return false }
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }
            return false

        case "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom":
            if viewType == "NativeGroupedList" {
                guard ["contentPaddingTop", "contentPaddingBottom"].contains(name) else { return false }
                if case .doubleValue(let inset) = value { return inset >= 0 }
                if case .nullValue = value { return true }
                return false
            }
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" || viewType == "NativePlainList" {
                if case .doubleValue(let inset) = value { return inset >= 0 }
                if case .nullValue = value { return true }
            }

        case "isFocused":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "readOnly":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "obscureText":
            if viewType == nil || viewType == "UITextField" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "autocorrect":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "enableSuggestions":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "keyboardType":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let k) = value { return k >= 0 && k <= 12 }
                if case .nullValue = value { return true }
            }

        case "textInputAction":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                // UIKit has no Previous return-key glyph, but the neutral key
                // can still submit action 7 for Dart-owned reverse traversal.
                if case .intValue(let a) = value { return a >= 1 && a <= 12 }
                if case .nullValue = value { return true }
            }

        case "textCapitalization":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let c) = value { return c >= 0 && c <= 3 }
                if case .nullValue = value { return true }
            }

        case "selectionBase", "selectionExtent", "composingStart", "composingEnd":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let offset) = value { return offset >= -1 }
                if case .nullValue = value { return true }
            }

        case "autofillEnabled":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "autofillHints", "autofillGroupId":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "finishAutofillContext":
            if viewType == nil || viewType == "UIView" {
                if case .stringValue(let action) = value {
                    return action == "commit" || action == "cancel"
                }
            }

        case "enabled":
            if viewType == nil || viewType == "UIButton" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "numberSigned", "numberDecimal", "selectAllOnFocus":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        default:
            break
        }
        return false
    }

}

func isPassiveNativeContent(_ type: String?) -> Bool {
    ["UIView", "UIImageView", "UILabel", "NativeParagraph", "NativeCircularProgress"].contains(type ?? "")
}

#if canImport(UIKit)
import UIKit

/// Immutable native projection; the existing host resolves action validity.
struct NativelyNativeMenu {
    struct Row {
        let token: UInt64
        let label: String
        let enabled: Bool
        let checked: Bool?
        let image: UIImage?
        var children: [Row]? = nil
        var destructive: Bool = false
        var styled: Bool = false
    }

    let enabled: Bool
    let owner: UInt64
    let elementSize: Int?
    let rows: [Row]

    func selectable(_ token: UInt64) -> Bool {
        func contains(_ rows: [Row]) -> Bool {
            rows.contains { row in
                guard row.enabled else { return false }
                if let children = row.children { return contains(children) }
                return row.token == token
            }
        }
        return enabled && contains(rows)
    }
    var canOpen: Bool { enabled && !rows.isEmpty }

    /// UIAlertAction has no public checked, image, hierarchy or row-style mapping.
    var supportsActionSheet: Bool {
        elementSize == nil && rows.allSatisfy {
            $0.checked == nil && $0.image == nil && $0.children == nil && !$0.styled
        }
    }

    func actionSheet(select: @escaping (UInt64) -> Void, cancel: @escaping () -> Void) -> UIAlertController? {
        guard supportsActionSheet else { return nil }
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        for row in rows {
            let action = UIAlertAction(title: row.label, style: row.destructive ? .destructive : .default) { _ in
                select(row.token)
            }
            action.isEnabled = row.enabled
            sheet.addAction(action)
        }
        sheet.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Native menu cancellation"), style: .cancel) { _ in cancel() })
        return sheet
    }

    enum Invalid: Error { case descriptor }

    static func parse(_ encoded: String, minimumVersion: UInt64 = 2) throws -> NativelyNativeMenu {
        func fail() throws -> Never { throw Invalid.descriptor }
        func object(_ value: Any, _ keys: Set<String>) throws -> [String: Any] {
            guard let result = value as? [String: Any], Set(result.keys) == keys else { try fail() }
            return result
        }
        func boolean(_ value: Any?) throws -> Bool {
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { try fail() }
            return number.boolValue
        }
        func integer(_ value: Any?) throws -> UInt64 {
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  !["f", "d"].contains(String(cString: number.objCType)), number.int64Value >= 0 else { try fail() }
            return number.uint64Value
        }
        func dimension(_ value: Any?) throws {
            if value is NSNull { return }
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue.isFinite, number.doubleValue >= 0 else { try fail() }
        }
        func validateStyle(_ value: Any) throws {
            let style = try object(value, ["foregroundColor", "backgroundColor", "textStyle", "padding", "iconSize"])
            for key in ["foregroundColor", "backgroundColor"] where !(style[key] is NSNull) {
                guard let color = style[key], (try? NativelyColor.decodeRecord(color)) != nil else { try fail() }
            }
            try dimension(style["iconSize"])
            if !(style["padding"] is NSNull) {
                guard let insets = style["padding"] as? [Any], insets.count == 4 else { try fail() }
                for inset in insets {
                    guard !(inset is NSNull) else { try fail() }
                    try dimension(inset)
                }
            }
            if !(style["textStyle"] is NSNull) {
                let text = try object(style["textStyle"]!, ["fontSize", "fontWeight", "fontStyle", "fontFamily"])
                try dimension(text["fontSize"])
                if !(text["fontWeight"] is NSNull) {
                    let weight = try integer(text["fontWeight"])
                    guard (100...900).contains(weight), weight % 100 == 0 else { try fail() }
                }
                if !(text["fontStyle"] is NSNull) {
                    guard try integer(text["fontStyle"]) <= 1 else { try fail() }
                }
                guard text["fontFamily"] is NSNull || text["fontFamily"] is String else { try fail() }
            }
        }

        let data = Data(encoded.utf8)

        let raw = try JSONSerialization.jsonObject(with: data)
        guard let fields = raw as? [String: Any] else { try fail() }
        let version = try integer(fields["version"])
        guard (minimumVersion...5).contains(version) else { try fail() }
        let json = try object(raw, ["version", "owner", "enabled", "iosPreferredElementSize", "items"])
        guard let items = json["items"] as? [Any] else { try fail() }
        guard let text = json["owner"] as? String, text.range(of: "^[0-7][0-9a-f]{15}$", options: .regularExpression) != nil,
              let owner = UInt64(text, radix: 16), owner > 0 else { try fail() }
        let size: Int?
        if json["iosPreferredElementSize"] is NSNull { size = nil }
        else {
            let value = try integer(json["iosPreferredElementSize"])
            guard (1...3).contains(value) else { try fail() }
            size = Int(value)
        }
        var tokens = Set<UInt64>()
        func parseRows(_ items: [Any]) throws -> [Row] { try items.map { item -> Row in
            let keys: Set<String> = version >= 3 ? ["token", "label", "enabled", "checked", "icon", "iconColor", "children"] : ["token", "label", "enabled", "checked", "icon", "iconColor"]
            let styledKeys = version >= 4 ? keys.union(["style"]) : keys
            let row = try object(item, version == 5 ? styledKeys.union(["destructive"]) : styledKeys)

            guard let text = row["token"] as? String, text.range(of: "^[0-7][0-9a-f]{15}$", options: .regularExpression) != nil,
                  let token = UInt64(text, radix: 16), token > 0, tokens.insert(token).inserted,
                  let label = row["label"] as? String, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { try fail() }
            let checked = row["checked"] is NSNull ? nil : try boolean(row["checked"])
            let tint: NativelyColor?
            if row["iconColor"] is NSNull { tint = nil }
            else {
                guard let value = row["iconColor"], let color = try? NativelyColor.decodeRecord(value) else { try fail() }
                tint = color
            }
            var image: UIImage?
            if !(row["icon"] is NSNull) {
                let icon = try object(row["icon"]!, ["kind", "name"])
                guard icon["kind"] as? String == "symbol", let name = icon["name"] as? String,
                      let resource = UIImage(systemName: name) else { try fail() }
                image = tint.map { resource.withTintColor(NativelyTextStyleResolver.resolveColor($0), renderingMode: .alwaysOriginal) } ?? resource
            }
            guard size != 1 || image != nil else { try fail() }
            let enabled = try boolean(row["enabled"])
            var children: [Row]?
            if version >= 3, !(row["children"] is NSNull) {
                guard let nested = row["children"] as? [Any], checked == nil,
                      enabled == !nested.isEmpty else { try fail() }
                children = try parseRows(nested)
            }
            if version >= 4, !(row["style"] is NSNull) {
                guard checked == nil, children == nil else { try fail() }
                // Public UIAction has no arbitrary title/geometry/background
                // styling. Validate neutral data; final image tint is above.
                try validateStyle(row["style"]!)
            }
            let destructive = version == 5 ? try boolean(row["destructive"]) : false
            guard !destructive || (checked == nil && children == nil) else { try fail() }
            return Row(token: token, label: label, enabled: enabled, checked: checked, image: image, children: children, destructive: destructive, styled: version >= 4 && !(row["style"] is NSNull))

        }
        }
        return NativelyNativeMenu(enabled: try boolean(json["enabled"]), owner: owner, elementSize: size, rows: try parseRows(items))
    }

    func menu(title: String = "", select: @escaping (UInt64) -> Void) -> UIMenu {
        func elements(_ rows: [Row]) -> [UIMenuElement] {
            rows.map { row in
                if let children = row.children, !children.isEmpty {
                    return UIMenu(title: row.label, image: row.image, children: elements(children))
                }
                var attributes: UIMenuElement.Attributes = row.enabled ? [] : .disabled
                if row.destructive { attributes.insert(.destructive) }
                return UIAction(title: row.label, image: row.image, attributes: attributes,
                    state: row.checked == true ? .on : .off) { _ in select(row.token) }
            }
        }
        let menu = UIMenu(title: title, children: elements(rows))
        if #available(iOS 16.0, *), let elementSize {
            switch elementSize {
            case 1: menu.preferredElementSize = .small
            case 2: menu.preferredElementSize = .medium
            default: menu.preferredElementSize = .large
            }
        }
        return menu
    }
}
#endif

/// ADR-0048 metadata. IDs remain strings so JSON cannot round signed-64 values.
enum NativelyImageWire {
    static func id(_ value: Any) -> UInt64? {
        guard let text = value as? String, text.count == 16,
              text.unicodeScalars.allSatisfy({ (48...57).contains($0.value) || (97...102).contains($0.value) }),
              let result = UInt64(text, radix: 16), result > 0, result <= UInt64(Int64.max) else { return nil }
        return result
    }

    static func number(_ value: Any) -> Double? {
        guard let value = value as? NSNumber,
              CFGetTypeID(value) != CFBooleanGetTypeID(), value.doubleValue.isFinite else { return nil }
        return value.doubleValue
    }

    static func array(_ value: NativelyValue, count: Int) -> [Any]? {
        guard case .stringValue(let text) = value,
              let data = text.data(using: .utf8),
              let fields = try? JSONSerialization.jsonObject(with: data) as? [Any],
              fields.count == count, number(fields[0]) == 1 else { return nil }
        return fields
    }

    static func source(_ value: NativelyValue) -> (token: String, uri: String, scale: Double)? {
        guard let fields = array(value, count: 4), id(fields[1]) != nil,
              let uri = fields[2] as? String, let scale = number(fields[3]), scale > 0 else { return nil }
        if uri.hasPrefix("asset://") {
            let key = String(uri.dropFirst(8))
            guard !key.isEmpty, !key.hasPrefix("/"), !key.split(separator: "/").contains("..") else { return nil }
        } else {
            guard let url = URL(string: uri), ["http", "https"].contains(url.scheme ?? ""),
                  !(url.host ?? "").isEmpty else { return nil }
        }
        return (fields[1] as! String, uri, scale)
    }

    static func owner(_ value: NativelyValue) -> (id: UInt64, token: String)? {
        guard let fields = array(value, count: 3), let owner = id(fields[1]), id(fields[2]) != nil else { return nil }
        return (owner, fields[2] as! String)
    }

    static func valid(_ type: String?, _ name: String, _ value: NativelyValue) -> Bool? {
        if name == "imageSource" { return type == "UIView" && (value == .nullValue || source(value) != nil) }
        if name == "imageOwner" { return type == "UIImageView" && (value == .nullValue || owner(value) != nil) }
        if ["imageMirror", "imageExcludeSemantics", "imageSemanticLabel"].contains(name), type != "UIImageView" { return false }
        guard type == "UIImageView" else { return nil }
        if value == .nullValue { return ["imageFit", "imageAlignment", "imageMirror", "imageSemanticLabel", "imageExcludeSemantics"].contains(name) }
        switch (name, value) {
        case ("imageFit", .intValue(let fit)): return (0...6).contains(fit)
        case ("imageAlignment", .stringValue(let text)):
            let values = text.split(separator: ",", omittingEmptySubsequences: false)
            return values.count == 2 && values.allSatisfy { Double($0)?.isFinite == true }
        case ("imageMirror", .boolValue), ("imageExcludeSemantics", .boolValue), ("imageSemanticLabel", .stringValue): return true
        default: return false
        }
    }
}

@_cdecl("natively_ios_decoration_image_stretch_version")
public func natively_ios_decoration_image_stretch_version() -> UInt32 { 1 }

@_cdecl("natively_ios_image_abi_version")
public func natively_ios_image_abi_version() -> UInt32 { 1 }

extension NativelyIosHost {
    func managedDecorationAssetName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix("/") && !name.contains("\\") &&
            name.split(separator: "/", omittingEmptySubsequences: false).allSatisfy {
                !$0.isEmpty && $0 != "." && $0 != ".."
            }
    }

    func decorationCenterSlice(_ value: NativelyValue) -> CGRect? {
        guard case .stringValue(let encoded) = value else { return nil }
        let fields = encoded.split(separator: ",", omittingEmptySubsequences: false)
        let values = fields.compactMap { Double($0) }
        guard fields.count == 4, values.count == 4, values.allSatisfy({ $0.isFinite }),
              values[0] > 0, values[1] > 0,
              values[2] > values[0], values[3] > values[1] else { return nil }
        return CGRect(x: values[0], y: values[1], width: values[2] - values[0], height: values[3] - values[1])
    }
}

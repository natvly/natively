import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#else
import CoreText
#endif

#if canImport(UIKit)
/// Observes the existing UIButton interaction; does not recognise or replay contact.
final class NativelyConfiguredButton: UIButton {
    var stateEvent: ((String, Bool) -> Void)?
    var permitsFocus = true

    override var canBecomeFocused: Bool { permitsFocus && isEnabled && super.canBecomeFocused }

    override var isHighlighted: Bool {
        didSet {
            if oldValue != isHighlighted { stateEvent?("buttonPressed", isHighlighted) }
        }
    }

    override var isEnabled: Bool {
        didSet {
            if oldValue && !isEnabled {
                cancelTracking(with: nil)
                isHighlighted = false
            }
        }
    }

    override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        if context.previouslyFocusedView === self || context.nextFocusedView === self {
            stateEvent?("buttonFocus", isFocused)
        }
    }

    func requestNativeFocus(_ acquire: Bool) {
        guard let system = UIFocusSystem(for: self) else { return }
        if acquire { system.requestFocusUpdate(to: self) }
        else if let window = window { system.requestFocusUpdate(to: window) }
        system.updateFocusIfNeeded()
    }
}
#endif

/// Handles native text measurement requests across the C ABI.
///
/// Conforms to docs/FFI_ABI.md and ADR-0012.
public enum NativelyMeasurementHost {
    #if canImport(UIKit)
    /// Value inputs shared by detached fitting and configured live controls.
    /// Bounds describe the outer native leaf, never a Natively child layout.
    struct ButtonConfiguration {
        let title: String
        var fontSize: Double = 14
        var textScale: Double = 1
        var fontWeight: UInt16 = 400
        var fontStyle: UInt8 = 0
        var fontFamily: String? = nil
        var direction: UInt8 = 1
        var alignment: UInt8 = 0
        var brightness: UInt8 = 1
        var foreground: UIColor? = nil
        var semanticsLabel: String? = nil
        var padding: UIEdgeInsets? = nil
        var resolvedForeground: Bool = false
        var background: UIColor? = nil
        var overlay: UIColor? = nil
        var verticalAlignment: Int = 0
    }

    static func configureButton(_ button: UIButton, input: ButtonConfiguration) {
        let font = NativelyTextStyleResolver.resolveFont(
            fontFamily: input.fontFamily,
            fontSize: input.fontSize * input.textScale,
            fontWeight: input.fontWeight,
            fontStyle: input.fontStyle
        )

        button.overrideUserInterfaceStyle = input.brightness == 0 ? .dark : .light
        button.semanticContentAttribute = input.direction == 0
            ? .forceRightToLeft : .forceLeftToRight
        switch input.alignment {
        case 1: button.contentHorizontalAlignment = .left
        case 2: button.contentHorizontalAlignment = .right
        default: button.contentHorizontalAlignment = .center
        }
        button.contentVerticalAlignment =
            input.verticalAlignment < 0 ? .top : input.verticalAlignment > 0 ? .bottom : .center

        button.accessibilityLabel = input.semanticsLabel ?? input.title
        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.lineBreakMode = .byTruncatingTail

        // A system button without a configuration owns the traditional native
        // press fade. Installing .plain() selects a different feedback profile.
        // These value setters do not replay or clear the active contact state.
        button.setTitle(input.title, for: .normal)
        button.titleLabel?.font = font
        button.setTitleColor(input.foreground, for: .normal)
        button.setTitleColor(input.resolvedForeground ? input.foreground : nil, for: .disabled)
        button.contentEdgeInsets = input.padding ?? .zero
        button.backgroundColor = buttonBackground(input.background, overlay: input.overlay)
    }

    // Resolve the caller's colour overlay over its background, leaving UIKit's
    // managed highlight feedback intact. Neither colour affects fit.
    private static func buttonBackground(_ background: UIColor?, overlay: UIColor?) -> UIColor? {
        guard let overlay = overlay else { return background }
        guard let background = background else { return overlay }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        overlay.getRed(&r, green: &g, blue: &b, alpha: &a)
        background.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        let alpha = a + ba * (1 - a)
        guard alpha > 0 else { return .clear }
        return UIColor(red: (r*a + br*ba*(1-a))/alpha,
            green: (g*a + bg*ba*(1-a))/alpha,
            blue: (b*a + bb*ba*(1-a))/alpha, alpha: alpha)
    }

    static func makeConfiguredButton(_ input: ButtonConfiguration) -> UIButton {
        let button = NativelyConfiguredButton(type: .system)
        configureButton(button, input: input)
        return button
    }

    static func applyConfiguredButton(
        _ button: UIButton, template: UIButton, input: ButtonConfiguration
    ) {
        button.isEnabled = template.isEnabled
        button.overrideUserInterfaceStyle = template.overrideUserInterfaceStyle
        button.semanticContentAttribute = template.semanticContentAttribute
        button.contentHorizontalAlignment = template.contentHorizontalAlignment
        button.contentVerticalAlignment = template.contentVerticalAlignment

        button.accessibilityLabel = template.accessibilityLabel
        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.lineBreakMode = .byTruncatingTail
        button.setTitle(template.title(for: .normal), for: .normal)
        button.titleLabel?.font = template.titleLabel?.font

        // Copy declared inputs, not titleColor(for:), whose fallback can turn
        // an absent colour into a frozen system value and lose inherited tint.
        button.setTitleColor(input.foreground, for: .normal)
        button.setTitleColor(input.resolvedForeground ? input.foreground : nil, for: .disabled)
        button.contentEdgeInsets = template.contentEdgeInsets
        button.backgroundColor = template.backgroundColor
    }

    static func buttonConfiguration(_ properties: [String: NativelyValue]) throws -> ButtonConfiguration {
        func integer(_ name: String) throws -> Int64 {
            guard case .intValue(let value)? = properties[name] else { throw ButtonFittingError.configuration }
            return value
        }
        func number(_ name: String) throws -> Double {
            guard case .doubleValue(let value)? = properties[name], value.isFinite, value > 0 else {
                throw ButtonFittingError.configuration
            }
            return value
        }
        func string(_ name: String) throws -> String {
            guard case .stringValue(let value)? = properties[name], value.utf8.count <= 65535 else {
                throw ButtonFittingError.configuration
            }
            return value
        }
        let context = try currentButtonContext()
        guard try integer("buttonFamily") == 1, try integer("buttonStyle") == 1,
              [1, 2].contains(try integer("buttonMappingVersion")), try integer("buttonMetricContext") == Int64(context.serial),
              try number("buttonDensity") == context.density,
              try string("buttonResourceIdentity") == context.resource,
              try string("buttonLocale") == context.locale,
              try integer("buttonLinePolicy") == 0,
              case .boolValue? = properties["enabled"] else { throw ButtonFittingError.configuration }
        let title = try string("title")
        guard !title.unicodeScalars.contains(where: { [10,13,133,8232,8233].contains(Int($0.value)) }) else {
            throw ButtonFittingError.configuration
        }
        let weight = try integer("buttonFontWeight")
        let style = try integer("buttonFontStyle")
        let direction = try integer("textDirection")
        let alignment = try integer("buttonAlignment")
        let brightness = try integer("buttonBrightness")
        guard (100...900).contains(weight), weight % 100 == 0, (0...1).contains(style),
              (0...1).contains(direction), (0...3).contains(alignment), (0...1).contains(brightness) else {
            throw ButtonFittingError.configuration
        }
        let size = try number("buttonFontSize")
        let scale = try number("buttonTextScale")
        guard (size * scale).isFinite else { throw ButtonFittingError.configuration }
        var input = ButtonConfiguration(title: title, fontSize: size, textScale: scale,
            fontWeight: UInt16(weight), fontStyle: UInt8(style), direction: UInt8(direction),
            alignment: UInt8(alignment), brightness: UInt8(brightness))
        if properties["buttonFontFamily"] != nil { input.fontFamily = try string("buttonFontFamily") }
        if properties["semanticsLabel"] != nil { input.semanticsLabel = try string("semanticsLabel") }
        if case .colorValue(let argb)? = properties["textColor"] {
            input.foreground = NativelyTextStyleResolver.resolveColor(argb)
        }
        if properties["buttonPaddingMode"] != nil {
            let mode = try integer("buttonPaddingMode")
            guard try integer("buttonMappingVersion") == 2, mode == 0 || mode == 1 else {
                throw ButtonFittingError.configuration
            }
            var values: [Double] = []
            for name in ["buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom"] {
                guard case .doubleValue(let value)? = properties[name], value.isFinite, value >= 0,
                      mode == 1 || value == 0 else { throw ButtonFittingError.configuration }
                values.append(value)
            }
            if mode == 1 {
                input.padding = UIEdgeInsets(top: values[1], left: values[0], bottom: values[3], right: values[2])
            }
        } else if try integer("buttonMappingVersion") == 2 {
            throw ButtonFittingError.configuration
        }
        if case .boolValue(let resolved)? = properties["buttonResolvedForeground"] { input.resolvedForeground = resolved }
        if case .colorValue(let argb)? = properties["buttonBackground"] { input.background = NativelyTextStyleResolver.resolveColor(argb) }
        if case .colorValue(let argb)? = properties["buttonOverlay"] { input.overlay = NativelyTextStyleResolver.resolveColor(argb) }
        if let value = properties["buttonVerticalAlignment"] {
            guard case .doubleValue(let vertical) = value, [-1.0, 0.0, 1.0].contains(vertical) else { throw ButtonFittingError.configuration }
            input.verticalAlignment = Int(vertical)
        }
        if let value = properties["buttonFocusRequest"] {
            guard case .intValue(let serial) = value, serial >= 0, case .boolValue? = properties["buttonFocusTarget"] else { throw ButtonFittingError.configuration }
        }
        return input
    }

    static func validButtonProperty(_ name: String, _ value: NativelyValue) -> Bool {
        let known = ["title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale",
            "buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext", "buttonFontWeight",
            "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness",
            "buttonDensity", "buttonFontSize", "buttonTextScale", "textColor", "enabled",
            "buttonPaddingMode", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom",
            "buttonResolvedForeground", "buttonBackground", "buttonOverlay", "buttonVerticalAlignment", "buttonFocusRequest", "buttonFocusTarget", "buttonCanRequestFocus"]
        guard known.contains(name) else { return false }
        if case .nullValue = value { return true }
        switch name {
        case "title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale":
            if case .stringValue = value { return true }
        case "buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext", "buttonFontWeight",
             "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness", "buttonPaddingMode", "buttonFocusRequest":
            if case .intValue = value { return true }
        case "buttonDensity", "buttonFontSize", "buttonTextScale", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom", "buttonVerticalAlignment":
            if case .doubleValue = value { return true }
        case "textColor", "buttonBackground", "buttonOverlay": if case .colorValue = value { return true }
        case "enabled", "buttonResolvedForeground", "buttonFocusTarget", "buttonCanRequestFocus": if case .boolValue = value { return true }
        default: return false
        }
        return false
    }

    // A preferred-size query does not allocate the outer frame. ADR-0037 E's
    // verified single-line mapping leaves final constraint application to Dart.
    static func fitButton(
        _ input: ButtonConfiguration,
        minWidth: Double = 0,
        maxWidth: Double = -1,
        minHeight: Double = 0,
        maxHeight: Double = -1
    ) throws -> CGSize {
        guard Thread.isMainThread else { throw ButtonFittingError.thread }
        guard input.fontSize.isFinite, input.fontSize > 0,
              input.textScale.isFinite, input.textScale > 0,
              (input.fontSize * input.textScale).isFinite,
              validButtonBounds(minWidth, maxWidth),
              validButtonBounds(minHeight, maxHeight),
              input.padding.map({ [$0.left, $0.top, $0.right, $0.bottom].allSatisfy { $0.isFinite && $0 >= 0 } }) ?? true else {
            throw ButtonFittingError.configuration
        }

        let button = makeConfiguredButton(input)
        defer {
            button.configurationUpdateHandler = nil
        }

        let size = button.systemLayoutSizeFitting(
            UIView.layoutFittingCompressedSize,
            withHorizontalFittingPriority: .fittingSizeLevel,
            verticalFittingPriority: .fittingSizeLevel
        )
        guard size.width.isFinite, size.width >= 0,
              size.height.isFinite, size.height >= 0 else {
            throw ButtonFittingError.result
        }
        return size
    }

    private static func validButtonBounds(_ minimum: Double, _ maximum: Double) -> Bool {
        minimum.isFinite && minimum >= 0 &&
            (maximum == -1 || (maximum.isFinite && maximum >= minimum))
    }

    enum ButtonFittingError: Error {
        case thread, configuration, result
    }
    #endif

    #if canImport(UIKit)
    struct ButtonMeasurementContext: Equatable {
        let serial: UInt64
        let density: Double
        let locale: String
        let resource: String
    }

    private struct ButtonResourceInputs: Equatable {
        let density: Double
        let locale: String
        let category: String
        let resource: String
    }

    private static var buttonResourceInputs: ButtonResourceInputs?
    private static var buttonContextSerial: UInt64 = 0

    static func invalidateButtonContext() {
        buttonResourceInputs = nil
    }

    static func currentButtonContext() throws -> ButtonMeasurementContext {
        guard Thread.isMainThread else { throw ButtonWireError(code: -14) }
        guard let root = NativelyIosHost.shared.rootView else { throw ButtonWireError(code: -19) }
        let density = Double(root.window?.screen.scale ?? UIScreen.main.scale)
        let locale = Locale.current.identifier
        let resource =
            "UIKit/\(ProcessInfo.processInfo.operatingSystemVersionString)/TextButton/system-default/map2"
        guard density.isFinite, density > 0, !locale.isEmpty,
              locale.utf8.count <= 65535, resource.utf8.count <= 65535 else {
            throw ButtonWireError(code: -19)
        }
        let inputs = ButtonResourceInputs(density: density, locale: locale,
            category: root.traitCollection.preferredContentSizeCategory.rawValue, resource: resource)
        if inputs != buttonResourceInputs {
            guard buttonContextSerial < UInt64(Int64.max) else { throw ButtonWireError(code: -19) }
            buttonContextSerial += 1
            buttonResourceInputs = inputs
        }
        return ButtonMeasurementContext(serial: buttonContextSerial, density: density,
            locale: locale, resource: resource)
    }

    private struct ButtonWireError: Error {
        let code: Int32
    }

    private struct ButtonWireReader {
        let bytes: UnsafeRawBufferPointer
        var offset: Int

        mutating func u8() throws -> UInt8 {
            guard offset < bytes.count else { throw ButtonWireError(code: -5) }
            defer { offset += 1 }
            return bytes[offset]
        }
        mutating func u16() throws -> UInt16 {
            guard let value = readUInt16LE(bytes, at: &offset) else { throw ButtonWireError(code: -5) }
            return value
        }
        mutating func u32() throws -> UInt32 {
            guard let value = readUInt32LE(bytes, at: &offset) else { throw ButtonWireError(code: -5) }
            return value
        }
        mutating func u64() throws -> UInt64 {
            guard let value = readUInt64LE(bytes, at: &offset) else { throw ButtonWireError(code: -5) }
            return value
        }
        mutating func double() throws -> Double {
            guard let value = readDoubleLE(bytes, at: &offset) else { throw ButtonWireError(code: -5) }
            return value
        }
        mutating func string() throws -> String {
            let length = Int(try u16())
            guard length <= bytes.count - offset else { throw ButtonWireError(code: -5) }
            guard let value = String(data: Data(bytes[offset..<(offset + length)]), encoding: .utf8) else {
                throw ButtonWireError(code: -16)
            }
            offset += length
            return value
        }
    }

    private struct ButtonFitRecord {
        let serial: UInt64
        let resource: String
        let locale: String
        let density: Double
        let configuration: ButtonConfiguration
        let minWidth: Double
        let maxWidth: Double
        let minHeight: Double
        let maxHeight: Double
        let status: Int32
    }

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func appendString(_ value: String, to data: inout Data) {
        appendLE(UInt16(value.utf8.count), to: &data)
        data.append(contentsOf: value.utf8)
    }

    private static func buttonResponseRecord(kind: UInt16, status: Int32, body: Data = Data()) -> Data {
        var result = Data()
        appendLE(UInt32(12 + body.count), to: &result)
        appendLE(kind, to: &result)
        appendLE(UInt16(0), to: &result)
        appendLE(status, to: &result)
        result.append(body)
        return result
    }

    private static func measureButtons(
        request: UnsafeRawBufferPointer, count: UInt32, version: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>
    ) -> Int32 {
        // Complete framing is established before fitting or touching the output.
        var ranges: [Range<Int>] = []
        var cursor = 16
        guard UInt64(count) <= UInt64((request.count - 16) / 8) else { return -5 }
        for _ in 0..<count {
            let start = cursor
            guard let length = readUInt32LE(request, at: &cursor), length >= 8,
                  Int(length) <= request.count - start else { return -5 }
            cursor = start + Int(length)
            ranges.append(start..<cursor)
        }
        guard cursor == request.count else { return -15 }
        if count == 0 {
            guard responseCapacity >= 16 else { return -107 }
        }
        var kind: UInt16?
        var fits: [ButtonFitRecord] = []
        var contextStatus: Int32 = 0
        do {
            for range in ranges {
                let bytes = UnsafeRawBufferPointer(rebasing: request[range])
                var reader = ButtonWireReader(bytes: bytes, offset: 4)
                let currentKind = try reader.u16()
                let flags = try reader.u16()
                if let kind, currentKind != kind { return -103 }
                kind = currentKind
                if currentKind == 0 {
                    guard count == 1 else { return -103 }
                    let family = try reader.u16()
                    let style = try reader.u16()
                    contextStatus = flags != 0 ? -103 : (family == 1 && style == 1 ? 0 : -102)
                } else if currentKind == 1 {
                    let family = try reader.u16()
                    let style = try reader.u16()
                    let mapping = try reader.u32()
                    let serial = try reader.u64()
                    let resource = try reader.string()
                    let locale = try reader.string()
                    let density = try reader.double()
                    let title = try reader.string()
                    let fontFamily = try reader.string()
                    let fontSize = try reader.double()
                    let weight = try reader.u16()
                    let fontStyle = try reader.u8()
                    let direction = try reader.u8()
                    let alignment = try reader.u8()
                    let linePolicy = try reader.u8()
                    let reserved = try reader.u16()
                    let scale = try reader.double()
                    let minWidth = try reader.double()
                    let maxWidth = try reader.double()
                    let minHeight = try reader.double()
                    let maxHeight = try reader.double()
                    let brightness = try reader.u8()
                    let trailing = [try reader.u8(), try reader.u8(), try reader.u8()]
                    var padding: UIEdgeInsets? = nil
        var resolvedForeground: Bool = false
        var background: UIColor? = nil
        var overlay: UIColor? = nil
        var verticalAlignment: Int = 0
                    var validPadding = true
                    if version == 4 {
                        let mode = try reader.u8()
                        let paddingReserved = [try reader.u8(), try reader.u8(), try reader.u8()]
                        let values = [try reader.double(), try reader.double(), try reader.double(), try reader.double()]
                        validPadding = mode <= 1 && paddingReserved.allSatisfy { $0 == 0 } &&
                            values.allSatisfy { $0.isFinite && $0 >= 0 && (mode == 1 || $0 == 0) }
                        if mode == 1 && validPadding {
                            padding = UIEdgeInsets(top: values[1], left: values[0], bottom: values[3], right: values[2])
                        }
                    }
                    let valid = validPadding && flags == 0 && reserved == 0 && trailing.allSatisfy { $0 == 0 } &&
                        fontSize.isFinite && fontSize > 0 && scale.isFinite && scale > 0 &&
                        (fontSize * scale).isFinite && weight >= 100 && weight <= 900 && weight % 100 == 0 &&
                        fontStyle <= 1 && direction <= 1 && alignment <= 3 && linePolicy == 0 && brightness <= 1 &&
                        !title.contains("\n") && !title.contains("\r") &&
                        !resource.isEmpty && !locale.isEmpty && density.isFinite && density > 0 &&
                        serial > 0 && serial <= UInt64(Int64.max) &&
                        validButtonBounds(minWidth, maxWidth) && validButtonBounds(minHeight, maxHeight)
                    let profile = family == 1 && style == 1 && mapping == (version == 4 ? 2 : 1)
                    let status: Int32 = !profile ? -102 : (valid ? 0 : -103)
                    fits.append(ButtonFitRecord(serial: serial, resource: resource, locale: locale, density: density,
                        configuration: ButtonConfiguration(title: title, fontSize: fontSize, textScale: scale,
                            fontWeight: weight, fontStyle: fontStyle, fontFamily: fontFamily.isEmpty ? nil : fontFamily,
                            direction: direction, alignment: alignment, brightness: brightness, padding: padding),
                        minWidth: minWidth, maxWidth: maxWidth, minHeight: minHeight, maxHeight: maxHeight, status: status))
                } else {
                    // Unknown kinds remain record errors; their bodies have no admitted schema.
                    reader.offset = bytes.count
                    contextStatus = -101
                }
                guard reader.offset == bytes.count else { return -15 }
            }
            // Reserve complete fit records before any fit, including error cases.
            // Context capacity is checked against its complete reply below.
            if kind != 0 && responseCapacity < 16 + UInt64(count) * 52 { return -107 }
            var payload = Data()
            if let kind, kind != 1 {
                if contextStatus != 0 {
                    for _ in 0..<count {
                        payload.append(buttonResponseRecord(kind: kind, status: contextStatus))
                    }
                } else {
                    let context = try currentButtonContext()
                    var body = Data()
                    appendLE(UInt32(1), to: &body)
                    appendLE(UInt32(version == 4 ? 2 : 1), to: &body)
                    appendLE(context.serial, to: &body)
                    appendLE(context.density.bitPattern, to: &body)
                    appendString(context.locale, to: &body)
                    appendString(context.resource, to: &body)
                    payload.append(buttonResponseRecord(kind: 0, status: 0, body: body))
                }
            } else if kind == 1 {
                let context = try currentButtonContext()
                for fit in fits {
                    var status = fit.status
                    var body = Data()
                    if status == 0 && (fit.serial != context.serial || fit.resource != context.resource ||
                        fit.locale != context.locale || fit.density != context.density) { status = -104 }
                    if status == 0 {
                        do {
                            let size = try fitButton(fit.configuration, minWidth: fit.minWidth, maxWidth: fit.maxWidth,
                                minHeight: fit.minHeight, maxHeight: fit.maxHeight)
                            appendLE(Double(size.width).bitPattern, to: &body)
                            appendLE(Double(size.height).bitPattern, to: &body)
                            appendLE(UInt64(0), to: &body) // No baseline; seven reserved bytes.
                            appendLE(UInt64(0), to: &body) // Baseline value.
                            appendLE(context.serial, to: &body)
                        } catch ButtonFittingError.result { status = -106 }
                        catch { status = -105 }
                    }
                    payload.append(buttonResponseRecord(kind: 1, status: status, body: body))
                }
            }
            var response = Data()
            appendLE(UInt32(0x5254414E), to: &response)
            appendLE(version, to: &response)
            appendLE(count, to: &response)
            appendLE(UInt32(payload.count), to: &response)
            response.append(payload)
            guard UInt64(response.count) <= responseCapacity else { return -107 }
            response.copyBytes(to: responseBytes, count: response.count)
            outResponseLen.pointee = UInt64(response.count)
            return 0
        } catch let error as ButtonWireError { return error.code }
        catch { return -105 }
    }
    #endif

    private struct MeasurementSpan {
        let start: Int
        let end: Int
        let fontSize: Double
        let fontWeight: UInt16
        let fontStyle: UInt8
        let fontFamily: String?
    }

    #if !canImport(UIKit)
    /// Returns the native Core Text bounds of the first `maxLines` laid-out
    /// lines. Measuring those fragments directly avoids rounding drift between
    /// a three-line value and a longer value capped to three visible lines.
    private static func cappedCoreTextSize(
        attributedString: CFAttributedString,
        framesetter: CTFramesetter,
        maxWidth: Double,
        maxLines: Int32,
        fallback: CGSize
    ) -> CGSize {
        guard maxLines > 0 else { return fallback }
        let width = maxWidth >= 0.0 ? CGFloat(maxWidth) : max(1.0, ceil(fallback.width))
        let path = CGPath(
            rect: CGRect(x: 0.0, y: 0.0, width: width, height: 1_000_000.0),
            transform: nil
        )
        let frame = CTFramesetterCreateFrame(
            framesetter,
            CFRange(location: 0, length: CFAttributedStringGetLength(attributedString)),
            path,
            nil
        )
        let lines = CTFrameGetLines(frame) as NSArray
        let visibleCount = min(Int(maxLines), lines.count)
        guard visibleCount > 0 else { return .zero }

        var origins = [CGPoint](repeating: .zero, count: lines.count)
        CTFrameGetLineOrigins(frame, CFRange(location: 0, length: 0), &origins)
        var minimumY = CGFloat.greatestFiniteMagnitude
        var maximumY = -CGFloat.greatestFiniteMagnitude
        var measuredWidth = 0.0
        for index in 0..<visibleCount {
            let line = lines[index] as! CTLine
            var ascent: CGFloat = 0.0
            var descent: CGFloat = 0.0
            var leading: CGFloat = 0.0
            let lineWidth = CTLineGetTypographicBounds(
                line,
                &ascent,
                &descent,
                &leading
            )
            minimumY = min(minimumY, origins[index].y - CGFloat(descent))
            maximumY = max(maximumY, origins[index].y + CGFloat(ascent))
            measuredWidth = max(
                measuredWidth,
                Double(origins[index].x) + lineWidth
            )
        }
        return CGSize(
            width: ceil(measuredWidth),
            height: ceil(maximumY - minimumY)
        )
    }
    #endif

    /// Measures a batch of text requests from a binary `NATM` buffer and writes the results
    /// into a `NATR` response buffer.
    public static func measureBatch(
        requestBytes: UnsafePointer<UInt8>,
        requestLen: UInt64,
        responseBytes: UnsafeMutablePointer<UInt8>,
        responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>
    ) -> Int32 {
        outResponseLen.pointee = 0
        guard requestLen <= UInt64(Int.max), responseCapacity <= UInt64(Int.max) else { return -2 }
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return -14 // NATIVELY_ERROR_THREAD_VIOLATION
        }
        #endif

        if requestLen < 16 {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        let reqBuffer = UnsafeRawBufferPointer(start: requestBytes, count: Int(requestLen))
        var inOffset = 0

        // Read 16-byte header
        guard let magic = readUInt32LE(reqBuffer, at: &inOffset),
              let version = readUInt32LE(reqBuffer, at: &inOffset),
              let count = readUInt32LE(reqBuffer, at: &inOffset),
              let payloadLen = readUInt32LE(reqBuffer, at: &inOffset) else {
            return -5 // NATIVELY_ERROR_TRUNCATED_BUFFER
        }

        if magic != 0x4D54414E { // 'NATM'
            return -3 // NATIVELY_ERROR_INVALID_MAGIC
        }
        #if canImport(UIKit)
        if version == 3 || version == 4 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureButtons(request: reqBuffer, count: count, version: version, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        #endif
        if version != 1 && version != 2 {
            return -4 // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }
        if requestLen != 16 + UInt64(payloadLen) {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        let requiredResponseCapacity = 16 + UInt64(count) * 28
        if responseCapacity < requiredResponseCapacity {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        var outOffset = 16
        let respBuffer = UnsafeMutableRawBufferPointer(start: responseBytes, count: Int(responseCapacity))

        for _ in 0..<count {
            // Read content length
            guard let contentLen16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5 // Truncated
            }
            let contentLen = Int(contentLen16)

            // Read content bytes
            if inOffset + contentLen > requestLen { return -5 }
            let contentData = Data(reqBuffer[inOffset..<(inOffset + contentLen)])
            guard let content = String(data: contentData, encoding: .utf8) else {
                return -16 // Malformed UTF8
            }
            inOffset += contentLen

            // Read fontSize (8), fontWeight (2), fontStyle (1), familyLen (2)
            guard let fontSize = readDoubleLE(reqBuffer, at: &inOffset),
                  let fontWeight = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5
            }
            guard inOffset < reqBuffer.count else { return -5 }
            let fontStyle = reqBuffer[inOffset]
            inOffset += 1

            guard let familyLen16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                return -5
            }
            let familyLen = Int(familyLen16)

            // Read family bytes
            if inOffset + familyLen > requestLen { return -5 }
            let familyData = Data(reqBuffer[inOffset..<(inOffset + familyLen)])
            guard let family = String(data: familyData, encoding: .utf8) else {
                return -16
            }
            inOffset += familyLen

            // Read maxWidth (8), maxHeight (8), maxLines (4), textScaleFactor (8)
            guard let maxWidth = readDoubleLE(reqBuffer, at: &inOffset),
                  let _ = readDoubleLE(reqBuffer, at: &inOffset), // maxHeight: Dart applies this constraint after intrinsic measurement.
                  let maxLines = readInt32LE(reqBuffer, at: &inOffset),
                  let textScaleFactor = readDoubleLE(reqBuffer, at: &inOffset) else {
                return -5
            }
            guard maxLines == -1 || maxLines > 0 else {
                return -12 // NATIVELY_ERROR_INVALID_PROPERTY_TYPE
            }

            let effectiveScale = (textScaleFactor > 0.0) ? textScaleFactor : 1.0
            let effectiveSize = (fontSize > 0.0 ? fontSize : 14.0) * effectiveScale

            var spans: [MeasurementSpan] = []
            if version >= 2 {
                guard let spanCount16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                    return -5
                }
                let spanCount = Int(spanCount16)
                let utf16Count = (content as NSString).length
                spans.reserveCapacity(spanCount)

                for _ in 0..<spanCount {
                    guard let start32 = readUInt32LE(reqBuffer, at: &inOffset),
                          let end32 = readUInt32LE(reqBuffer, at: &inOffset),
                          let spanFontSize = readDoubleLE(reqBuffer, at: &inOffset),
                          let spanFontWeight = readUInt16LE(reqBuffer, at: &inOffset) else {
                        return -5
                    }
                    guard inOffset < reqBuffer.count else { return -5 }
                    let spanFontStyle = reqBuffer[inOffset]
                    inOffset += 1

                    guard let spanFamilyLen16 = readUInt16LE(reqBuffer, at: &inOffset) else {
                        return -5
                    }
                    let spanFamilyLen = Int(spanFamilyLen16)
                    if inOffset + spanFamilyLen > requestLen { return -5 }
                    let spanFamilyData = Data(reqBuffer[inOffset..<(inOffset + spanFamilyLen)])
                    guard let spanFamily = String(data: spanFamilyData, encoding: .utf8) else {
                        return -16
                    }
                    inOffset += spanFamilyLen

                    let start = Int(start32)
                    let end = Int(end32)
                    guard start <= end, end <= utf16Count else {
                        return -12 // NATIVELY_ERROR_INVALID_PROPERTY_TYPE
                    }
                    guard spanFontSize.isFinite, spanFontSize > 0.0 else {
                        return -12
                    }
                    guard spanFontWeight == 0 || (100...900).contains(spanFontWeight) else {
                        return -12
                    }
                    guard spanFontStyle <= 1 else {
                        return -12
                    }

                    spans.append(MeasurementSpan(
                        start: start,
                        end: end,
                        fontSize: spanFontSize,
                        fontWeight: spanFontWeight,
                        fontStyle: spanFontStyle,
                        fontFamily: spanFamily.isEmpty ? nil : spanFamily
                    ))
                }
            }

            let measuredWidth: Double
            let measuredHeight: Double
            let baseline: Double

            #if canImport(UIKit)
            let baseFont = NativelyTextStyleResolver.resolveFont(
                fontFamily: family.isEmpty ? nil : family,
                fontSize: effectiveSize,
                fontWeight: fontWeight,
                fontStyle: fontStyle
            )
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.lineBreakMode = .byWordWrapping
            let attrStr = NSMutableAttributedString(
                string: content,
                attributes: [
                    .font: baseFont,
                    .paragraphStyle: paragraphStyle,
                ]
            )
            for span in spans {
                let range = NSRange(location: span.start, length: span.end - span.start)
                if range.length == 0 { continue }
                let spanEffectiveSize = (span.fontSize > 0.0 ? span.fontSize : effectiveSize)
                let font = NativelyTextStyleResolver.resolveFont(
                    fontFamily: span.fontFamily ?? (family.isEmpty ? nil : family),
                    fontSize: spanEffectiveSize,
                    fontWeight: span.fontWeight,
                    fontStyle: span.fontStyle
                )
                attrStr.addAttribute(.font, value: font, range: range)
            }
            let maxW = (maxWidth >= 0.0) ? CGFloat(maxWidth) : CGFloat.greatestFiniteMagnitude
            let constraintSize = CGSize(width: maxW, height: CGFloat.greatestFiniteMagnitude)
            let unboundedRect = attrStr.boundingRect(
                with: constraintSize,
                // UILabel fitting excludes additional typographic leading. Including
                // it overestimates wrapped custom-font heights (Stage 1 oracle).
                options: [.usesLineFragmentOrigin],
                context: nil
            )
            if maxLines > 0 {
                // A fixed-line editable is a native scrolling viewport. TextKit
                // supplies the intrinsic geometry of only the visible line
                // fragments; UIKit's UITextView remains responsible for
                // scrolling the complete value inside the resulting frame.
                let layoutManager = NSLayoutManager()
                let storage = NSTextStorage(attributedString: attrStr)
                let containerWidth = maxWidth >= 0.0
                    ? CGFloat(maxWidth)
                    : max(1.0, ceil(unboundedRect.width))
                let textContainer = NSTextContainer(
                    size: CGSize(width: containerWidth, height: CGFloat.greatestFiniteMagnitude)
                )
                textContainer.lineFragmentPadding = 0.0
                textContainer.maximumNumberOfLines = Int(maxLines)
                textContainer.lineBreakMode = .byWordWrapping
                layoutManager.addTextContainer(textContainer)
                storage.addLayoutManager(layoutManager)
                layoutManager.ensureLayout(for: textContainer)
                let usedRect = layoutManager.usedRect(for: textContainer)
                measuredWidth = Double(ceil(usedRect.width))
                measuredHeight = Double(ceil(usedRect.height))
            } else {
                measuredWidth = Double(ceil(unboundedRect.width))
                measuredHeight = Double(ceil(unboundedRect.height))
            }
            if let firstSpan = spans.first {
                let firstFont = NativelyTextStyleResolver.resolveFont(
                    fontFamily: firstSpan.fontFamily ?? (family.isEmpty ? nil : family),
                    fontSize: (firstSpan.fontSize > 0.0 ? firstSpan.fontSize : effectiveSize),
                    fontWeight: firstSpan.fontWeight,
                    fontStyle: firstSpan.fontStyle
                )
                baseline = Double(firstFont.ascender)
            } else {
                baseline = Double(baseFont.ascender)
            }
            #else
            if !spans.isEmpty {
                let attrStr = CFAttributedStringCreateMutable(kCFAllocatorDefault, 0)
                CFAttributedStringReplaceString(attrStr, CFRangeMake(0, 0), content as CFString)
                for span in spans {
                    let range = CFRangeMake(span.start, span.end - span.start)
                    if range.length == 0 { continue }
                    let spanEffectiveSize = (span.fontSize > 0.0 ? span.fontSize : effectiveSize)
                    let font = NativelyTextStyleResolver.resolveCTFont(
                        fontFamily: span.fontFamily ?? (family.isEmpty ? nil : family),
                        fontSize: spanEffectiveSize,
                        fontWeight: span.fontWeight,
                        fontStyle: span.fontStyle
                    )
                    CFAttributedStringSetAttribute(attrStr, range, kCTFontAttributeName, font)
                }
                let framesetter = CTFramesetterCreateWithAttributedString(attrStr!)
                var fitRange = CFRangeMake(0, 0)
                let maxW = (maxWidth >= 0.0) ? CGFloat(maxWidth) : CGFloat.greatestFiniteMagnitude
                let constraintSize = CGSize(width: maxW, height: CGFloat.greatestFiniteMagnitude)
                let suggestedSize = CTFramesetterSuggestFrameSizeWithConstraints(
                    framesetter,
                    CFRangeMake(0, 0),
                    nil,
                    constraintSize,
                    &fitRange
                )
                let visibleSize = cappedCoreTextSize(
                    attributedString: attrStr!,
                    framesetter: framesetter,
                    maxWidth: maxWidth,
                    maxLines: maxLines,
                    fallback: suggestedSize
                )
                measuredWidth = Double(ceil(visibleSize.width))
                measuredHeight = Double(ceil(visibleSize.height))
                let firstFont = NativelyTextStyleResolver.resolveCTFont(
                    fontFamily: spans[0].fontFamily ?? (family.isEmpty ? nil : family),
                    fontSize: (spans[0].fontSize > 0.0 ? spans[0].fontSize : effectiveSize),
                    fontWeight: spans[0].fontWeight,
                    fontStyle: spans[0].fontStyle
                )
                baseline = Double(CTFontGetAscent(firstFont))
            } else {
                let font = NativelyTextStyleResolver.resolveCTFont(
                    fontFamily: family.isEmpty ? nil : family,
                    fontSize: effectiveSize,
                    fontWeight: fontWeight,
                    fontStyle: fontStyle
                )
                let maxW = (maxWidth >= 0.0) ? CGFloat(maxWidth) : CGFloat.greatestFiniteMagnitude
                let constraintSize = CGSize(width: maxW, height: CGFloat.greatestFiniteMagnitude)

                let attrStr = CFAttributedStringCreateMutable(kCFAllocatorDefault, 0)
                CFAttributedStringReplaceString(attrStr, CFRangeMake(0, 0), content as CFString)
                CFAttributedStringSetAttribute(attrStr, CFRangeMake(0, content.utf16.count), kCTFontAttributeName, font)
                let framesetter = CTFramesetterCreateWithAttributedString(attrStr!)
                var fitRange = CFRangeMake(0, 0)
                let suggestedSize = CTFramesetterSuggestFrameSizeWithConstraints(
                    framesetter,
                    CFRangeMake(0, 0),
                    nil,
                    constraintSize,
                    &fitRange
                )
                let visibleSize = cappedCoreTextSize(
                    attributedString: attrStr!,
                    framesetter: framesetter,
                    maxWidth: maxWidth,
                    maxLines: maxLines,
                    fallback: suggestedSize
                )
                measuredWidth = Double(ceil(visibleSize.width))
                measuredHeight = Double(ceil(visibleSize.height))
                baseline = Double(CTFontGetAscent(font))
            }
            #endif

            // Write 28-byte result record:
            // width: float64 (8)
            // height: float64 (8)
            // baseline: float64 (8)
            // status: int32 (4)
            writeDoubleLE(measuredWidth, to: respBuffer, at: &outOffset)
            writeDoubleLE(measuredHeight, to: respBuffer, at: &outOffset)
            writeDoubleLE(baseline, to: respBuffer, at: &outOffset)
            writeInt32LE(0, to: respBuffer, at: &outOffset)
        }

        // Write 16-byte response header:
        // magic: uint32 = 0x5254414E ('NATR')
        // version: uint32 = request version
        // count: uint32
        // payloadLen: uint32 = count * 28
        var headerOffset = 0
        writeUInt32LE(0x5254414E, to: respBuffer, at: &headerOffset)
        writeUInt32LE(version, to: respBuffer, at: &headerOffset)
        writeUInt32LE(count, to: respBuffer, at: &headerOffset)
        writeUInt32LE(UInt32(count * 28), to: respBuffer, at: &headerOffset)

        outResponseLen.pointee = requiredResponseCapacity
        return 0 // NATIVELY_OK
    }

    // MARK: - Unaligned Little-Endian Wire Helpers

    private static func readUInt16LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt16? {
        guard o + 2 <= b.count else { return nil }
        var value: UInt16 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 2)]) }
        o += 2
        return UInt16(littleEndian: value)
    }

    private static func readUInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt32? {
        guard o + 4 <= b.count else { return nil }
        var value: UInt32 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 4)]) }
        o += 4
        return UInt32(littleEndian: value)
    }

    private static func readInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> Int32? {
        guard let u = readUInt32LE(b, at: &o) else { return nil }
        return Int32(bitPattern: u)
    }

    private static func readUInt64LE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> UInt64? {
        guard o + 8 <= b.count else { return nil }
        var value: UInt64 = 0
        withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: b[o..<(o + 8)]) }
        o += 8
        return UInt64(littleEndian: value)
    }

    private static func readDoubleLE(_ b: UnsafeRawBufferPointer, at o: inout Int) -> Double? {
        guard let bits = readUInt64LE(b, at: &o) else { return nil }
        return Double(bitPattern: bits)
    }

    private static func writeUInt32LE(_ value: UInt32, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { b[o..<(o + 4)].copyBytes(from: $0) }
        o += 4
    }

    private static func writeInt32LE(_ value: Int32, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        writeUInt32LE(UInt32(bitPattern: value), to: b, at: &o)
    }

    private static func writeDoubleLE(_ value: Double, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        var le = value.bitPattern.littleEndian
        withUnsafeBytes(of: &le) { b[o..<(o + 8)].copyBytes(from: $0) }
        o += 8
    }
}

// MARK: - C ABI Export

@_cdecl("natively_ios_measure_text")
public func natively_ios_measure_text(
    _ requestBytes: UnsafePointer<UInt8>?,
    _ requestLen: UInt64,
    _ responseBytes: UnsafeMutablePointer<UInt8>?,
    _ responseCapacity: UInt64,
    _ outResponseLen: UnsafeMutablePointer<UInt64>?
) -> Int32 {
    outResponseLen?.pointee = 0
    guard let requestBytes, let responseBytes, let outResponseLen else {
        return -1 // NATIVELY_ERROR_NULL_POINTER
    }
    return NativelyMeasurementHost.measureBatch(
        requestBytes: requestBytes,
        requestLen: requestLen,
        responseBytes: responseBytes,
        responseCapacity: responseCapacity,
        outResponseLen: outResponseLen
    )
}

// Configured-button capability is independent of mutation ABI v5.
@_cdecl("natively_ios_measurement_abi_version")
public func natively_ios_measurement_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 3
    #else
    return 2
    #endif
}

// Styled text fitting is negotiated separately; legacy clients still see 3.
@_cdecl("natively_ios_styled_button_measurement_abi_version")
public func natively_ios_styled_button_measurement_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 4
    #else
    return 0
    #endif
}

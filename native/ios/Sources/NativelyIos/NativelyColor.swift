import Foundation
import CoreFoundation
#if canImport(UIKit)
import UIKit
#endif

/// Immutable ADR-0078 color data. It contains no view, callback or wire pointer.
public indirect enum NativelyColor: Equatable {
    case literal(NativelyColorComponents)
    case role(String, fallback: NativelyColor)
    case values(NativelyColor, Double?, Double?, Double?, Double?, Int?)
    case legacy(String, NativelyColor, Int)
    case lerp(NativelyColor?, NativelyColor?, Double)
    case over(NativelyColor, NativelyColor)

    var containsInheritedTint: Bool {
        switch self {
        case .literal: return false
        case .role(let name, _): return name == "tintColor"
        case .values(let source, _, _, _, _, _), .legacy(_, let source, _): return source.containsInheritedTint
        case .lerp(let left, let right, _): return left?.containsInheritedTint == true || right?.containsInheritedTint == true
        case .over(let left, let right): return left.containsInheritedTint || right.containsInheritedTint
        }
    }

    var canBeViewTint: Bool {
        if !containsInheritedTint { return true }
        switch self {
        case .role: return true
        case .values(let source, _, nil, nil, nil, nil): return source.canBeViewTint
        default: return false
        }
    }

    public static func decode(_ data: Data) throws -> NativelyColor {
        let object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        return try decodeRecord(object)
    }

    public static func decodeRecord(_ object: Any) throws -> NativelyColor {
        func number(_ value: Any) throws -> Double {
            guard let number = value as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite
            else { throw NativelyWireError.invalidPropertyType }
            return number.doubleValue
        }
        func integer(_ value: Any) throws -> Int {
            if let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                let kind = String(cString: number.objCType)
                if ["q", "i", "s", "c"].contains(kind) { return Int(number.int64Value) }
                if ["Q", "I", "S", "C"].contains(kind), number.uint64Value <= UInt64(Int.max) { return Int(number.uint64Value) }
            }
            let value = try number(value)

            guard value.rounded(.towardZero) == value, value >= Double(Int.min), value < Double(Int.max)
            else { throw NativelyWireError.invalidPropertyType }
            return Int(value)
        }
        func space(_ value: Any) throws -> Int {
            let value = try integer(value)
            guard (0...2).contains(value) else { throw NativelyWireError.invalidPropertyType }
            return value
        }
        func optionalNumber(_ value: Any) throws -> Double? {
            value is NSNull ? nil : try number(value)
        }
        func alpha(_ value: Double) throws -> Double {
            guard (0...1).contains(value) else { throw NativelyWireError.invalidPropertyType }
            return value
        }

        if let value = object as? NSNumber {
            let integer = try integer(value)
            guard integer >= 0, integer <= 0xffffffff else { throw NativelyWireError.invalidPropertyType }
            return .literal(NativelyColorComponents(argb: UInt32(integer)))
        }
        guard let row = object as? [Any], row.count >= 2,
              try integer(row[0]) == 1 else { throw NativelyWireError.invalidPropertyType }
        switch try integer(row[1]) {
        case 0:
            guard row.count == 7 else { throw NativelyWireError.invalidPropertyType }
            return .literal(NativelyColorComponents(a: try alpha(number(row[3])), r: try number(row[4]),
                g: try number(row[5]), b: try number(row[6]), space: try space(row[2])))
        case 1:
            guard row.count == 4, let name = row[2] as? String, roleNames.contains(name)
            else { throw NativelyWireError.invalidPropertyType }
            return .role(name, fallback: try decodeRecord(row[3]))
        case 2:
            guard row.count == 8 else { throw NativelyWireError.invalidPropertyType }
            let a = try optionalNumber(row[3])
            if let a { _ = try alpha(a) }
            return .values(try decodeRecord(row[2]), a, try optionalNumber(row[4]), try optionalNumber(row[5]),
                try optionalNumber(row[6]), row[7] is NSNull ? nil : try space(row[7]))
        case 3:
            guard row.count == 5, let operation = row[2] as? String,
                  ["alpha", "red", "green", "blue"].contains(operation)
            else { throw NativelyWireError.invalidPropertyType }
            return .legacy(operation, try decodeRecord(row[3]), try integer(row[4]))
        case 4:
            guard row.count == 5, !(row[2] is NSNull && row[3] is NSNull)
            else { throw NativelyWireError.invalidPropertyType }
            return .lerp(row[2] is NSNull ? nil : try decodeRecord(row[2]),
                row[3] is NSNull ? nil : try decodeRecord(row[3]), try number(row[4]))
        case 5:
            guard row.count == 4 else { throw NativelyWireError.invalidPropertyType }
            return .over(try decodeRecord(row[2]), try decodeRecord(row[3]))
        default: throw NativelyWireError.invalidPropertyType
        }
    }

    public var isAdaptive: Bool {
        switch self {
        case .literal: return false
        case .role: return true
        case .values(let source, _, _, _, _, _), .legacy(_, let source, _): return source.isAdaptive
        case .lerp(let left, let right, _): return left?.isAdaptive == true || right?.isAdaptive == true
        case .over(let front, let back): return front.isAdaptive || back.isAdaptive
        }
    }

    /// Resolves only immutable arithmetic against role values supplied by the
    /// native owner. The operation never calls Dart or structural measurement.
    public func resolved(role: (String) -> NativelyColorComponents) -> NativelyColorComponents {
        switch self {
        case .literal(let value): return value
        case .role(let name, _): return role(name)
        case .values(let source, let a, let r, let g, let b, let target):
            var value = source.resolved(role: role)
            value.a = a ?? value.a; value.r = r ?? value.r
            value.g = g ?? value.g; value.b = b ?? value.b
            return value.converted(to: target ?? value.space)
        case .legacy(let operation, let source, let replacement):
            let packed = source.resolved(role: role).argb
            let channel = UInt32(truncatingIfNeeded: replacement) & 255
            let shift = ["alpha": 24, "red": 16, "green": 8, "blue": 0][operation]!
            return NativelyColorComponents(argb: (packed & ~(255 << shift)) | (channel << shift))
        case .lerp(let left, let right, let fraction):
            guard let left else {
                var value = right!.resolved(role: role)
                value.a = min(1, max(0, value.a * fraction)); return value
            }
            guard let right else {
                var value = left.resolved(role: role)
                value.a = min(1, max(0, value.a * (1 - fraction))); return value
            }
            let l = left.resolved(role: role), r = right.resolved(role: role)
            let space = NativelyColorComponents.common(l.space, r.space)
            let x = l.converted(to: space), y = r.converted(to: space)
            func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * fraction }
            func rgb(_ a: Double, _ b: Double) -> Double { space == 1 ? mix(a, b) : min(1, max(0, mix(a, b))) }
            return NativelyColorComponents(a: min(1, max(0, mix(x.a, y.a))),
                r: rgb(x.r, y.r), g: rgb(x.g, y.g), b: rgb(x.b, y.b), space: space)
        case .over(let front, let back):
            let f = front.resolved(role: role), b = back.resolved(role: role)
            let space = NativelyColorComponents.common(f.space, b.space)
            let x = f.converted(to: space), y = b.converted(to: space)
            if x.a == 0 { return y }
            let remainder = y.a * (1 - x.a), alpha = x.a + remainder
            return NativelyColorComponents(a: alpha, r: (x.r * x.a + y.r * remainder) / alpha,
                g: (x.g * x.a + y.g * remainder) / alpha, b: (x.b * x.a + y.b * remainder) / alpha, space: space)
        }
    }

    public static let roleNames: Set<String> = [
        "black", "darkGray", "lightGray", "white", "gray", "red", "green", "blue", "cyan", "yellow", "magenta", "orange", "purple", "brown", "clear",
        "systemRed", "systemGreen", "systemBlue", "systemOrange", "systemYellow", "systemPink", "systemPurple", "systemTeal", "systemIndigo", "systemBrown", "systemMint", "systemCyan",
        "systemGray", "systemGray2", "systemGray3", "systemGray4", "systemGray5", "systemGray6", "tintColor", "label", "secondaryLabel", "tertiaryLabel", "quaternaryLabel", "link", "placeholderText", "separator", "opaqueSeparator",
        "systemBackground", "secondarySystemBackground", "tertiarySystemBackground", "systemGroupedBackground", "secondarySystemGroupedBackground", "tertiarySystemGroupedBackground", "systemFill", "secondarySystemFill", "tertiarySystemFill", "quaternarySystemFill", "lightText", "darkText"
    ]
}

/// Numeric color data, shared by the descriptor evaluator and snapshot boundary.
public struct NativelyColorComponents: Equatable {
    public var a: Double
    public var r: Double
    public var g: Double
    public var b: Double
    public var space: Int

    public init(a: Double, r: Double, g: Double, b: Double, space: Int) {
        self.a = a; self.r = r; self.g = g; self.b = b; self.space = space
    }

    public init(argb: UInt32) {
        self.init(a: Double((argb >> 24) & 255) / 255, r: Double((argb >> 16) & 255) / 255,
            g: Double((argb >> 8) & 255) / 255, b: Double(argb & 255) / 255, space: 0)
    }

    public var argb: UInt32 {
        func byte(_ v: Double) -> UInt32 { UInt32(min(255, max(0, (v * 255).rounded()))) }
        return byte(a) << 24 | byte(r) << 16 | byte(g) << 8 | byte(b)
    }

    static func common(_ x: Int, _ y: Int) -> Int {
        x == 1 || y == 1 ? 1 : x == 2 || y == 2 ? 2 : 0
    }

    public func converted(to target: Int) -> NativelyColorComponents {
        if target == space { return self }
        var result = self
        result.space = target
        if (space == 2) != (target == 2) {
            func decode(_ v: Double) -> Double { abs(v) <= 0.04045 ? v / 12.92 : (v < 0 ? -1 : 1) * pow((abs(v) + 0.055) / 1.055, 2.4) }
            func encode(_ v: Double) -> Double { abs(v) <= 0.0031308 ? 12.92 * v : (v < 0 ? -1 : 1) * (1.055 * pow(abs(v), 1 / 2.4) - 0.055) }
            let x = decode(r), y = decode(g), z = decode(b)
            if space == 2 {
                result.r = encode(1.2249401762805598 * x - 0.2249401762805598 * y)
                result.g = encode(-0.0420569547096882 * x + 1.0420569547096882 * y)
                result.b = encode(-0.0196375545903344 * x - 0.0786360455506318 * y + 1.0982736001409662 * z)
            } else {
                result.r = encode(0.8224619687143623 * x + 0.1775380312856377 * y)
                result.g = encode(0.0331941988509616 * x + 0.9668058011490384 * y)
                result.b = encode(0.0170826307211200 * x + 0.0723974406639634 * y + 0.9105199286149166 * z)
            }
        }
        if target != 1 {
            result.r = min(1, max(0, result.r)); result.g = min(1, max(0, result.g)); result.b = min(1, max(0, result.b))
        }
        return result
    }
}

#if canImport(UIKit)
extension NativelyColor {
    /// Retains UIKit's own semantic UIColor. Derived values evaluate using the
    /// traits UIKit passes, without querying global application appearance.
    func uiColor() -> UIColor {
        if case .role(let name, _) = self { return Self.systemColor(name) }
        if case .values(let source, let alpha, nil, nil, nil, nil) = self {
            return alpha.map { source.uiColor().withAlphaComponent(CGFloat($0)) } ?? source.uiColor()
        }
        if !isAdaptive { return resolved { _ in preconditionFailure("Numeric color has no role") }.uiColor() }
        return UIColor { traits in self.snapshot(in: traits).uiColor() }
    }

    func snapshot(in traits: UITraitCollection) -> NativelyColorComponents {
        resolved { name in
            let native = Self.systemColor(name).resolvedColor(with: traits)
            let cg = native.cgColor
            let extended = CGColorSpace(name: CGColorSpace.extendedSRGB)!
            let value = cg.converted(to: extended, intent: .relativeColorimetric, options: nil)!
            let c = value.components!
            return NativelyColorComponents(a: Double(value.alpha), r: Double(c[0]), g: Double(c[1]), b: Double(c[2]), space: 1)
        }
    }

    private static func systemColor(_ name: String) -> UIColor {
        switch name {
        case "black": return .black
        case "darkGray": return .darkGray
        case "lightGray": return .lightGray
        case "white": return .white
        case "gray": return .gray
        case "red": return .red
        case "green": return .green
        case "blue": return .blue
        case "cyan": return .cyan
        case "yellow": return .yellow
        case "magenta": return .magenta
        case "orange": return .orange
        case "purple": return .purple
        case "brown": return .brown
        case "clear": return .clear
        case "systemRed": return .systemRed
        case "systemGreen": return .systemGreen
        case "systemBlue": return .systemBlue
        case "systemOrange": return .systemOrange
        case "systemYellow": return .systemYellow
        case "systemPink": return .systemPink
        case "systemPurple": return .systemPurple
        case "systemTeal": return .systemTeal
        case "systemIndigo": return .systemIndigo
        case "systemBrown": return .systemBrown
        case "systemMint": return .systemMint
        case "systemCyan": return .systemCyan
        case "systemGray": return .systemGray
        case "systemGray2": return .systemGray2
        case "systemGray3": return .systemGray3
        case "systemGray4": return .systemGray4
        case "systemGray5": return .systemGray5
        case "systemGray6": return .systemGray6
        case "tintColor": return .tintColor
        case "label": return .label
        case "secondaryLabel": return .secondaryLabel
        case "tertiaryLabel": return .tertiaryLabel
        case "quaternaryLabel": return .quaternaryLabel
        case "link": return .link
        case "placeholderText": return .placeholderText
        case "separator": return .separator
        case "opaqueSeparator": return .opaqueSeparator
        case "systemBackground": return .systemBackground
        case "secondarySystemBackground": return .secondarySystemBackground
        case "tertiarySystemBackground": return .tertiarySystemBackground
        case "systemGroupedBackground": return .systemGroupedBackground
        case "secondarySystemGroupedBackground": return .secondarySystemGroupedBackground
        case "tertiarySystemGroupedBackground": return .tertiarySystemGroupedBackground
        case "systemFill": return .systemFill
        case "secondarySystemFill": return .secondarySystemFill
        case "tertiarySystemFill": return .tertiarySystemFill
        case "quaternarySystemFill": return .quaternarySystemFill
        case "lightText": return .lightText
        case "darkText": return .darkText
        default: preconditionFailure("Validated UIKit role expected")
        }
    }
}

extension NativelyColorComponents {
    func uiColor() -> UIColor {
        if space == 0 {
            // Preserve UIKit's existing sRGB constructor and representation for
            // legacy colors; UIColor may use an extended-sRGB backing space.
            return UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: CGFloat(a))
        }
        let name = space == 2 ? CGColorSpace.displayP3 : (space == 1 ? CGColorSpace.extendedSRGB : CGColorSpace.sRGB)
        let rgb = CGColorSpace(name: name)!
        return UIColor(cgColor: CGColor(colorSpace: rgb, components: [r, g, b, a].map { CGFloat($0) })!)
    }
}
#endif

extension NativelyValue {
    var isColorValue: Bool {
        switch self {
        case .colorValue, .extendedColorValue: return true
        default: return false
        }
    }

    var colorDescription: NativelyColor? {
        switch self {
        case .colorValue(let argb): return .literal(NativelyColorComponents(argb: argb))
        case .extendedColorValue(let color): return color
        default: return nil
        }
    }

    #if canImport(UIKit)
    var uiColor: UIColor? { colorDescription?.uiColor() }
    #endif
}

#if canImport(UIKit)
@_cdecl("natively_ios_color_abi_version")
public func natively_ios_color_abi_version() -> UInt32 { 1 }

/// Optional bounded read; no incoming pointer escapes this UI-thread call.
@_cdecl("natively_ios_resolve_color")
public func natively_ios_resolve_color(
    _ nodeId: UInt64,
    _ record: UnsafePointer<UInt8>?,
    _ length: UInt32,
    _ rgba: UnsafeMutablePointer<Double>?,
    _ space: UnsafeMutablePointer<UInt32>?
) -> Int32 {
    guard Thread.isMainThread else { return NativelyWireError.threadViolation.rawValue }
    guard let record, let rgba, let space else { return NativelyWireError.nullBuffer.rawValue }
    guard length > 0 else { return NativelyWireError.invalidLength.rawValue }
    guard let view = NativelyIosHost.shared.nativeView(nodeId) else { return NativelyWireError.unknownNodeId.rawValue }
    do {
        let color = try NativelyColor.decode(Data(bytes: record, count: Int(length)))
        let value = color.snapshot(in: view.traitCollection)
        guard [value.a, value.r, value.g, value.b].allSatisfy(\.isFinite), (0...1).contains(value.a)
        else { return NativelyWireError.invalidPropertyType.rawValue }
        rgba[0] = value.a; rgba[1] = value.r; rgba[2] = value.g; rgba[3] = value.b
        space.pointee = UInt32(value.space)
        return 0
    } catch { return NativelyWireError.invalidPropertyType.rawValue }
}
#endif

extension NativelyColor {
    static func descriptorItems(_ encoded: String) -> [Any]? {
        guard let bytes = encoded.data(using: .utf8),
              let row = try? JSONSerialization.jsonObject(with: bytes) as? [Any],
              row.count == 2, let version = row[0] as? NSNumber,
              CFGetTypeID(version) != CFBooleanGetTypeID(), version.doubleValue == 1,
              let items = row[1] as? [Any] else { return nil }
        return items
    }

    static func decodeList(_ encoded: String) -> [NativelyColor]? {
        guard let rows = descriptorItems(encoded) else { return nil }
        return try? rows.map(decodeRecord)
    }

    static func finiteNumber(_ value: Any) -> Double? {
        guard let number = value as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }
}

extension NativelyIosHost {
    static func decodeColorBorders(_ encoded: String) -> [BorderSideConfig]? {
        guard let rows = NativelyColor.descriptorItems(encoded), rows.count == 4 else { return nil }
        var sides: [BorderSideConfig] = []
        for item in rows {
            guard let row = item as? [Any], row.count == 3,
                  let width = NativelyColor.finiteNumber(row[0]), width >= 0,
                  let style = NativelyColor.finiteNumber(row[2]), style == 0 || style == 1,
                  let color = try? NativelyColor.decodeRecord(row[1]) else { return nil }
            sides.append(BorderSideConfig(width: width, color: 0, style: Int(style), colorValue: color))
        }
        return sides
    }

    static func decodeColorShadows(_ encoded: String) -> [ShadowConfig]? {
        guard let rows = NativelyColor.descriptorItems(encoded) else { return nil }
        var shadows: [ShadowConfig] = []
        for item in rows {
            guard let row = item as? [Any], row.count == 6,
                  let color = try? NativelyColor.decodeRecord(row[0]),
                  let dx = NativelyColor.finiteNumber(row[1]), let dy = NativelyColor.finiteNumber(row[2]),
                  let blur = NativelyColor.finiteNumber(row[3]), blur >= 0,
                  let spread = NativelyColor.finiteNumber(row[4]), NativelyColor.finiteNumber(row[5]) == 0
            else { return nil }
            shadows.append(ShadowConfig(color: 0, dx: dx, dy: dy, blur: blur, spread: spread, style: 0, colorValue: color))
        }
        return shadows
    }
}

extension NativelyColor: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: UInt32) {
        self = .literal(NativelyColorComponents(argb: value))
    }
}

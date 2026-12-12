import Foundation
import CoreFoundation

/// Immutable validated paint input. Platform controls retain interaction ownership.
struct NativelyThemePalette {
    let brightness: Int
    let accent: NativelyColor?
    let roles: [String: NativelyColor]?
    let surface: NativelyColor?

    init(brightness: Int, accent: UInt32?, roles: [String: UInt32]?, surface: UInt32?) {
        self.brightness = brightness
        self.accent = accent.map { .literal(NativelyColorComponents(argb: $0)) }
        self.roles = roles?.mapValues { .literal(NativelyColorComponents(argb: $0)) }
        self.surface = surface.map { .literal(NativelyColorComponents(argb: $0)) }
    }

    private init(brightness: Int, colorAccent: NativelyColor?, colorRoles: [String: NativelyColor]?, colorSurface: NativelyColor?) {
        self.brightness = brightness; self.accent = colorAccent
        self.roles = colorRoles; self.surface = colorSurface
    }

    private static let roleNames: Set<String> = [
        "primary", "onPrimary", "primaryContainer", "onPrimaryContainer",
        "primaryFixed", "primaryFixedDim", "onPrimaryFixed", "onPrimaryFixedVariant",
        "secondary", "onSecondary", "secondaryContainer", "onSecondaryContainer",
        "secondaryFixed", "secondaryFixedDim", "onSecondaryFixed", "onSecondaryFixedVariant",
        "tertiary", "onTertiary", "tertiaryContainer", "onTertiaryContainer",
        "tertiaryFixed", "tertiaryFixedDim", "onTertiaryFixed", "onTertiaryFixedVariant",
        "error", "onError", "errorContainer", "onErrorContainer",
        "surface", "onSurface", "surfaceDim", "surfaceBright",
        "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer", "surfaceContainerHigh",
        "surfaceContainerHighest", "onSurfaceVariant", "outline", "outlineVariant",
        "shadow", "scrim", "inverseSurface", "onInverseSurface",
        "inversePrimary", "surfaceTint",
    ]

    static func decode(_ encoded: String) -> NativelyThemePalette? {
        func integer(_ value: Any) -> UInt32? {
            guard let number = value as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue.isFinite,
                  number.doubleValue >= 0, number.doubleValue <= Double(UInt32.max),
                  number.doubleValue.rounded(.towardZero) == number.doubleValue else { return nil }
            return number.uint32Value
        }
        guard let values = (try? JSONSerialization.jsonObject(with: Data(encoded.utf8))) as? [Any],
              (4...5).contains(values.count), let version = integer(values[0]), (1...2).contains(version),
              let brightness = integer(values[1]), brightness <= 1 else { return nil }
        func color(_ value: Any) -> NativelyColor? {
            if version == 1 { return integer(value).map { .literal(NativelyColorComponents(argb: $0)) } }
            return try? NativelyColor.decodeRecord(value)
        }
        let accent = values[2] is NSNull ? nil : color(values[2])

        guard values[2] is NSNull || accent != nil else { return nil }
        var roles: [String: NativelyColor]?
        if !(values[3] is NSNull) {
            guard let raw = values[3] as? [String: Any], Set(raw.keys) == roleNames else { return nil }
            var parsed: [String: NativelyColor] = [:]
            for (name, value) in raw {
                guard let color = color(value) else { return nil }
                parsed[name] = color
            }
            roles = parsed
        }
        let surface = values.count == 5 ? color(values[4]) : nil
        guard values.count == 4 || surface != nil else { return nil }
        guard accent?.canBeViewTint != false, roles?["primary"]?.canBeViewTint != false,
              roles?["onSurfaceVariant"]?.canBeViewTint != false else { return nil }
        return NativelyThemePalette(brightness: Int(brightness), colorAccent: accent, colorRoles: roles, colorSurface: surface)
    }
}

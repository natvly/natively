import Foundation
import CoreFoundation

/// Immutable validated paint input. Platform controls retain interaction ownership.
struct NativelyThemePalette {
    let brightness: Int
    let accent: UInt32?
    let roles: [String: UInt32]?
    let surface: UInt32?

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
              (4...5).contains(values.count), integer(values[0]) == 1,
              let brightness = integer(values[1]), brightness <= 1 else { return nil }
        let accent = values[2] is NSNull ? nil : integer(values[2])
        guard values[2] is NSNull || accent != nil else { return nil }
        var roles: [String: UInt32]?
        if !(values[3] is NSNull) {
            guard let raw = values[3] as? [String: Any], Set(raw.keys) == roleNames else { return nil }
            var parsed: [String: UInt32] = [:]
            for (name, value) in raw {
                guard let color = integer(value) else { return nil }
                parsed[name] = color
            }
            roles = parsed
        }
        let surface = values.count == 5 ? integer(values[4]) : nil
        guard values.count == 4 || surface != nil else { return nil }
        return NativelyThemePalette(brightness: Int(brightness), accent: accent, roles: roles, surface: surface)
    }
}

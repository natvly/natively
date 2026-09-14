import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
#else
import CoreText
#endif

/// Shared text-style resolution for native iOS measurement and control rendering.
///
/// Invariant: ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
public enum NativelyTextStyleResolver {
    #if canImport(UIKit)
    public static func resolveFont(
        fontFamily: String?,
        fontSize: Double,
        fontWeight: UInt16,
        fontStyle: UInt8
    ) -> UIFont {
        let size = CGFloat(fontSize > 0.0 ? fontSize : 14.0)
        let weight = resolveFontWeight(fontWeight)
        var font: UIFont

        if let family = fontFamily, !family.isEmpty {
            // Resolve family, weight and style as one effective descriptor. A
            // plain UIFont(name:size:) lookup can silently pin the regular face
            // and ignore the requested weight.
            let familyDescriptor = UIFontDescriptor(fontAttributes: [
                .family: family,
                .traits: [UIFontDescriptor.TraitKey.weight: weight],
            ])
            let familyCandidate = UIFont(descriptor: familyDescriptor, size: size)

            if familyCandidate.familyName.caseInsensitiveCompare(family) == .orderedSame {
                font = familyCandidate
            } else if let exact = UIFont(name: family, size: size) {
                let weightedDescriptor = exact.fontDescriptor.addingAttributes([
                    .traits: [UIFontDescriptor.TraitKey.weight: weight],
                ])
                font = UIFont(descriptor: weightedDescriptor, size: size)
            } else {
                font = UIFont.systemFont(ofSize: size, weight: weight)
            }
        } else {
            font = UIFont.systemFont(ofSize: size, weight: weight)
        }

        if fontStyle == 1 { // italic
            if let descriptor = font.fontDescriptor.withSymbolicTraits(.traitItalic) {
                font = UIFont(descriptor: descriptor, size: size)
            }
        }
        return font
    }

    public static func resolveFontWeight(_ weight: UInt16) -> UIFont.Weight {
        switch weight {
        case 100: return .ultraLight
        case 200: return .thin
        case 300: return .light
        case 400: return .regular
        case 500: return .medium
        case 600: return .semibold
        case 700: return .bold
        case 800: return .heavy
        case 900: return .black
        default: return .regular
        }
    }

    public static func resolveColor(_ argb: UInt32) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xff) / 255.0
        let r = CGFloat((argb >> 16) & 0xff) / 255.0
        let g = CGFloat((argb >> 8) & 0xff) / 255.0
        let b = CGFloat(argb & 0xff) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
    public static func resolveNativeFont(
        fontFamily: String?,
        fontSize: Double,
        fontWeight: UInt16,
        fontStyle: UInt8
    ) -> UIFont {
        resolveFont(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: fontWeight,
            fontStyle: fontStyle
        )
    }
    #else
    // CoreText fallback for non-UIKit macOS compilation and testing
    public static func resolveCTFont(
        fontFamily: String?,
        fontSize: Double,
        fontWeight: UInt16,
        fontStyle: UInt8
    ) -> CTFont {
        let size = CGFloat(fontSize > 0.0 ? fontSize : 14.0)
        if let family = fontFamily, !family.isEmpty,
           let font = CTFontCreateWithName(family as CFString, size, nil) as CTFont? {
            return font
        }
        if fontWeight >= 700 {
            if let boldFont = CTFontCreateUIFontForLanguage(.emphasizedSystem, size, nil) {
                return boldFont
            }
        }
        if let systemFont = CTFontCreateUIFontForLanguage(.system, size, nil) {
            return systemFont
        }
        return CTFontCreateWithName("Helvetica" as CFString, size, nil)
    }

    public static func resolveColor(_ argb: UInt32) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xff) / 255.0
        let r = CGFloat((argb >> 16) & 0xff) / 255.0
        let g = CGFloat((argb >> 8) & 0xff) / 255.0
        let b = CGFloat(argb & 0xff) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
    public static func resolveNativeFont(
        fontFamily: String?,
        fontSize: Double,
        fontWeight: UInt16,
        fontStyle: UInt8
    ) -> CTFont {
        resolveCTFont(
            fontFamily: fontFamily,
            fontSize: fontSize,
            fontWeight: fontWeight,
            fontStyle: fontStyle
        )
    }
    #endif
}

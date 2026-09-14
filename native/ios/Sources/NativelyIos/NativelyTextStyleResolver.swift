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
        let wantsItalic = fontStyle == 1

        if let family = fontFamily, !family.isEmpty,
           let familyFont = resolveFamilyFont(
               family: family,
               size: size,
               weight: weight,
               italic: wantsItalic
           ) {
            return familyFont
        }

        var font = UIFont.systemFont(ofSize: size, weight: weight)
        if wantsItalic {
            let traits = font.fontDescriptor.symbolicTraits.union(.traitItalic)
            if let descriptor = font.fontDescriptor.withSymbolicTraits(traits) {
                font = UIFont(descriptor: descriptor, size: size)
            }
        }
        return font
    }

    /// Resolves an installed face within a requested family using UIKit's
    /// descriptor metadata rather than relying on PostScript face-name text.
    ///
    /// Weight and style are selected together so applying italic cannot drop
    /// the previously selected weight.
    private static func resolveFamilyFont(
        family: String,
        size: CGFloat,
        weight: UIFont.Weight,
        italic: Bool
    ) -> UIFont? {
        let names = UIFont.fontNames(forFamilyName: family)

        var bestFont: UIFont?
        var bestScore = CGFloat.greatestFiniteMagnitude

        for name in names {
            guard let candidate = UIFont(name: name, size: size) else {
                continue
            }

            let descriptor = candidate.fontDescriptor
            let traitDictionary =
                descriptor.object(forKey: .traits)
                as? [UIFontDescriptor.TraitKey: Any]

            let candidateWeight: CGFloat
            if let number = traitDictionary?[.weight] as? NSNumber {
                candidateWeight = CGFloat(truncating: number)
            } else if descriptor.symbolicTraits.contains(.traitBold) {
                candidateWeight = UIFont.Weight.bold.rawValue
            } else {
                candidateWeight = UIFont.Weight.regular.rawValue
            }

            let candidateItalic =
                descriptor.symbolicTraits.contains(.traitItalic)

            var score = abs(candidateWeight - weight.rawValue)
            if candidateItalic != italic {
                // UIFont weight raw values occupy a much smaller range, so
                // this forces a matching style to win whenever one exists.
                score += 10.0
            }

            if score < bestScore {
                bestScore = score
                bestFont = candidate
            }
        }

        if var font = bestFont {
            if italic &&
                !font.fontDescriptor.symbolicTraits.contains(.traitItalic) {
                let traits =
                    font.fontDescriptor.symbolicTraits.union(.traitItalic)
                if let descriptor =
                    font.fontDescriptor.withSymbolicTraits(traits) {
                    font = UIFont(descriptor: descriptor, size: size)
                }
            }
            return font
        }

        // Compatibility fallback when the caller supplied an exact
        // PostScript/face name rather than a family name.
        if var exact = UIFont(name: family, size: size) {
            if italic &&
                !exact.fontDescriptor.symbolicTraits.contains(.traitItalic) {
                let traits =
                    exact.fontDescriptor.symbolicTraits.union(.traitItalic)
                if let descriptor =
                    exact.fontDescriptor.withSymbolicTraits(traits) {
                    exact = UIFont(descriptor: descriptor, size: size)
                }
            }
            return exact
        }

        return nil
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

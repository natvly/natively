import Foundation
import CoreGraphics
#if canImport(UIKit)
import UIKit
import CoreText
import CryptoKit
#else
import CoreText
#endif

/// Shared text-style resolution for native iOS measurement and control rendering.
///
/// Invariant: ADR-0012 Section 7: Measurement and rendering MUST share effective style resolution.
public enum NativelyTextStyleResolver {
    #if canImport(UIKit)
    // Native resource cache belongs to the existing font resolver. Font bundle
    // changes require a native rebuild/restart; Dart reload never swaps faces.
    private struct BundledFace {
        let url: URL
        let postScriptName: String
        let digest: String
    }

    private static var bundledFaces: [String: BundledFace]?
    private static var bundledDigest = "none"
    private static let glyphImages: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 16 * 1024 * 1024
        cache.countLimit = 32
        return cache
    }()

    static func glyphLabel(_ descriptor: String) throws -> (UIFont, String) {
        guard let values = try JSONSerialization.jsonObject(with: Data(descriptor.utf8)) as? [Any],
              values.count == 3, let selector = values[0] as? String,
              let scalar = values[1] as? UInt32, let size = values[2] as? Double,
              size.isFinite, size > 0, size <= 4096 else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        let font = try bundledGlyphFont(selector: selector, codePoint: scalar, size: size)
        return (font, String(UnicodeScalar(scalar)!))
    }

    private static func bundledGlyphFont(selector: String, codePoint: UInt32, size: Double) throws -> UIFont {
        try loadBundledFonts()
        guard let face = bundledFaces?[selector], UnicodeScalar(codePoint) != nil,
              let font = UIFont(name: face.postScriptName, size: CGFloat(size)) else {
            throw NativelyMeasurementHost.ButtonFittingError.configuration
        }
        let ctFont = CTFontCreateWithName(face.postScriptName as CFString, CGFloat(size), nil)
        guard CFCharacterSetIsLongCharacterMember(CTFontCopyCharacterSet(ctFont), codePoint) else {
            throw NativelyMeasurementHost.ButtonFittingError.configuration
        }
        return font
    }

    private static func boundedData(_ url: URL, maximum: Int) throws -> Data {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let count = values.fileSize, count <= maximum else {
            throw NativelyMeasurementHost.ButtonFittingError.configuration
        }
        let data = try Data(contentsOf: url)
        guard data.count <= maximum else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        return data
    }

    static func bundledFontIdentity() throws -> String {
        try loadBundledFonts()
        return bundledDigest
    }

    private static func loadBundledFonts() throws {
        guard bundledFaces == nil else { return }
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("NativelyAssets"),
              FileManager.default.fileExists(atPath: root.appendingPathComponent("font_manifest.json").path)
        else { bundledFaces = [:]; return }
        let manifest = try boundedData(root.appendingPathComponent("font_manifest.json"), maximum: 1024 * 1024)
        guard manifest.count <= 1024 * 1024,
              let object = try JSONSerialization.jsonObject(with: manifest) as? [String: Any],
              object["version"] as? Int == 1, let entries = object["fonts"] as? [[String: Any]],
              entries.count <= 256 else { throw NativelyMeasurementHost.ButtonFittingError.configuration }

        var faces: [String: BundledFace] = [:]
        var identities: [(String, String)] = []
        var names = Set<String>()
        for entry in entries {
            guard let family = entry["family"] as? String, !family.isEmpty,
                  let asset = entry["asset"] as? String,
                  let weight = entry["weight"] as? Int, (100...900).contains(weight), weight % 100 == 0,
                  let style = entry["style"] as? String, ["normal", "italic"].contains(style),
                  let digest = entry["sha256"] as? String, digest.count == 64, digest.allSatisfy({ "0123456789abcdef".contains($0) }),
                  entry["package"] is NSNull || entry["package"] is String,
                  !asset.hasPrefix("/"), !asset.contains("\\"),
                  asset.split(separator: "/", omittingEmptySubsequences: false).allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
            else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
            let package = entry["package"] ?? NSNull()
            let selectorValues: [Any] = [package, family, weight, style]
            let selector = String(decoding: try JSONSerialization.data(withJSONObject: selectorValues, options: .withoutEscapingSlashes), as: UTF8.self)
            guard faces[selector] == nil else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
            let url = root.appendingPathComponent(asset)
            guard url.resolvingSymlinksInPath().path.hasPrefix(root.resolvingSymlinksInPath().path + "/") else {
                throw NativelyMeasurementHost.ButtonFittingError.configuration
            }
            let bytes = try boundedData(url, maximum: 32 * 1024 * 1024)
            guard bytes.count <= 32 * 1024 * 1024,
                  SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == digest,
                  let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
                  descriptors.count == 1,
                  let name = CTFontDescriptorCopyAttribute(descriptors[0], kCTFontNameAttribute) as? String
            else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
            guard names.insert(name).inserted else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
            faces[selector] = BundledFace(url: url, postScriptName: name, digest: digest)
            let id = String(decoding: try JSONSerialization.data(withJSONObject: selectorValues + [asset], options: .withoutEscapingSlashes), as: UTF8.self)
            identities.append((id, digest))
        }
        // Validate the complete manifest before publishing or registering a face.
        // A failed registration rolls back only this resolver's registrations.
        var registered: [URL] = []
        do {
            for face in faces.values {
                var registrationError: Unmanaged<CFError>?
                guard CTFontManagerRegisterFontsForURL(face.url as CFURL, .process, &registrationError) else {
                    throw NativelyMeasurementHost.ButtonFittingError.configuration
                }
                registered.append(face.url)
            }
        } catch {
            for url in registered { CTFontManagerUnregisterFontsForURL(url as CFURL, .process, nil) }
            throw error
        }
        let canonical = identities.sorted { $0.0 < $1.0 }.map { $0.0 + "\t" + $0.1 + "\n" }.joined()
        bundledDigest = SHA256.hash(data: Data(canonical.utf8)).map { String(format: "%02x", $0) }.joined()
        bundledFaces = faces
    }

    static func bundledGlyph(selector: String, codePoint: UInt32, size: Double, mirrored: Bool) throws -> UIImage {
        guard size.isFinite, size >= 0, size * Double(UIScreen.main.scale) <= 4096,
              let scalar = UnicodeScalar(codePoint) else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        // Validate the selected face even when its allocated square is empty.
        let font = try bundledGlyphFont(selector: selector, codePoint: codePoint, size: max(size, 1))
        if size == 0 { return UIImage().withRenderingMode(.alwaysTemplate) }

        let key = "\(selector)/\(codePoint)/\(size)/\(mirrored)/\(UIScreen.main.scale)" as NSString
        if let image = glyphImages.object(forKey: key) { return image }
        let text = String(scalar) as NSString
        let measured = text.size(withAttributes: [.font: font])
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format).image { context in
            if mirrored { context.cgContext.translateBy(x: size, y: 0); context.cgContext.scaleBy(x: -1, y: 1) }
            text.draw(at: CGPoint(x: (size - measured.width) / 2, y: (size - measured.height) / 2),
                      withAttributes: [.font: font, .foregroundColor: UIColor.black])
        }
        let template = image.withRenderingMode(.alwaysTemplate)
        glyphImages.setObject(template, forKey: key, cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return template
    }

    static func buildAttributedString(_ content: NativelyAttributedText) -> NSAttributedString {
        let result = NSMutableAttributedString(string: content.text)
        for run in content.runs {
            let range = NSRange(location: Int(run.start), length: Int(run.end - run.start))
            var attributes: [NSAttributedString.Key: Any] = [
                .font: resolveFont(fontFamily: run.fontFamily, fontSize: run.fontSize,
                    fontWeight: run.fontWeight, fontStyle: run.fontStyle)
            ]
            if let color = run.color { attributes[.foregroundColor] = resolveColor(color) }
            result.addAttributes(attributes, range: range)
        }
        return result
    }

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

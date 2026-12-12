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
    public static func resolveColor(_ description: NativelyColor) -> UIColor {
        #if canImport(UIKit)
        return description.uiColor()
        #else
        return resolveColor(description.resolved { _ in preconditionFailure("UIKit role requires UIKit") }.converted(to: 0).argb)
        #endif
    }

    #if canImport(UIKit)
    // Native resource cache belongs to the existing font resolver. Font bundle
    // changes require a native rebuild/restart; Dart reload never swaps faces.
    // Packaged faces are registered for text fonts and the measurement
    // context's identity. No icon font is drawn on iOS (ADR-0038).
    private struct BundledFace {
        let url: URL
        let postScriptName: String
        let digest: String
    }

    private static var bundledFaces: [String: BundledFace]?
    private static var bundledDigest = "none"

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

    // ADR-0038: an explicitly selected SF Symbol, resolved by name as a live
    // template image. Dart selects existing curated pairs; all other names keep
    // UIKit's adaptation. Nothing is mirrored or rasterised. Unavailability fails.
    struct UnavailableSymbol: Error, CustomStringConvertible {
        let name: String
        let introducedIn: String?
        let running: OperatingSystemVersion

        var description: String {
            let requirement = introducedIn.map { "requires iOS \($0)" } ?? "is unavailable"
            return "SF Symbol '\(name)' \(requirement); this device runs iOS " +
                "\(running.majorVersion).\(running.minorVersion).\(running.patchVersion). " +
                "Select an available SFSymbol explicitly. No substitute is rendered."
        }
    }

    // Kept separate from UIImage lookup so availability boundaries can be tested
    // without pretending a current simulator is an older operating system.
    static func validateSymbolAvailability(name: String, running: OperatingSystemVersion) throws {
        guard let introduction = NativelySymbolCatalogue.introduced[name] else { return }
        let parts = introduction.split(separator: ".").compactMap { Int($0) }
        let required = [parts[0], parts.count > 1 ? parts[1] : 0, parts.count > 2 ? parts[2] : 0]
        let actual = [running.majorVersion, running.minorVersion, running.patchVersion]
        if actual.lexicographicallyPrecedes(required) {
            throw UnavailableSymbol(name: name, introducedIn: introduction, running: running)
        }
    }

    static func systemSymbol(name: String, size: Double?, weight: UInt16) throws -> UIImage {
        guard !name.isEmpty, name.utf8.count <= 65535, size == nil || (size!.isFinite && size! > 0 && size! <= 4096),
              let symbolWeight = symbolWeight(weight)
        else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        let running = ProcessInfo.processInfo.operatingSystemVersion
        do {
            try validateSymbolAvailability(name: name, running: running)
            // An explicit point size must not acquire a larger contextual symbol
            // scale when a glass button displays it. Native-size symbols retain
            // the control's default configuration.
            guard let image = UIImage(systemName: name, withConfiguration:
                size.map { UIImage.SymbolConfiguration(pointSize: CGFloat($0), weight: symbolWeight, scale: .medium) }
                    ?? UIImage.SymbolConfiguration(weight: symbolWeight)) else {
                throw UnavailableSymbol(name: name,
                    introducedIn: NativelySymbolCatalogue.introduced[name], running: running)
            }
            return image.withRenderingMode(.alwaysTemplate)
        } catch let error as UnavailableSymbol {
            // The v6 transport keeps its existing rejection status. Preserve the
            // actionable resource/version reason in the native application log.
            NSLog("Natively: %@", error.description)
            throw error
        }
    }

    /// The `Icon` leaf's `systemSymbol` descriptor: `[name, pointSize, weight]`.
    static func systemSymbolLabel(_ descriptor: String) throws -> UIImage {
        guard let values = try JSONSerialization.jsonObject(with: Data(descriptor.utf8)) as? [Any],
              values.count == 3, let name = values[0] as? String,
              let size = values[1] as? Double, let weight = values[2] as? Int,
              (100...900).contains(weight), weight % 100 == 0
        else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        return try systemSymbol(name: name, size: size, weight: UInt16(weight))
    }

    static func symbolWeight(_ value: UInt16) -> UIImage.SymbolWeight? {
        switch value {
        case 100: return .ultraLight
        case 200: return .thin
        case 300: return .light
        case 400: return .regular
        case 500: return .medium
        case 600: return .semibold
        case 700: return .bold
        case 800: return .heavy
        case 900: return .black
        default: return nil
        }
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
        fontStyle: UInt8,
        allowZeroSize: Bool = false
    ) -> UIFont {
        // The weighted system-font overload substitutes a default size for zero.
        // The ordinary overload preserves the explicitly empty native font.
        if allowZeroSize && fontSize == 0 { return UIFont.systemFont(ofSize: 0) }
        let size = CGFloat(fontSize > 0.0 || (allowZeroSize && fontSize == 0) ? fontSize : 14.0)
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

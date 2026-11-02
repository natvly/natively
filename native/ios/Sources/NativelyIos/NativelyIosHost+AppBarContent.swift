import Foundation
#if canImport(UIKit)
import UIKit

extension NativelyIosHost {
    // The OS gate is distinct from the host's projection capability. The major
    // parameter also makes the intentional legacy no-op independently testable.
    static func applyAppBarSubtitle(_ item: UINavigationItem, properties: [String: NativelyValue],
        operatingSystemMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) {
        guard operatingSystemMajor >= 26 else { return }
        if #available(iOS 26.0, *) {
            guard case .stringValue(let text)? = properties["appBarSubtitle.text"] else {
                item.__attributedSubtitle = nil
                item.__largeAttributedSubtitle = nil
                item.subtitle = nil
                item.largeSubtitle = nil
                return
            }
            let appearance = UINavigationBarAppearance()
            item.__attributedSubtitle = NSAttributedString(string: text,
                attributes: subtitleAttributes(properties, defaults: appearance.subtitleTextAttributes))
            item.__largeAttributedSubtitle = NSAttributedString(string: text,
                attributes: subtitleAttributes(properties, defaults: appearance.largeSubtitleTextAttributes))
        }
    }

    private static func subtitleAttributes(_ properties: [String: NativelyValue],
        defaults: [NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any] {
        let prefix = "appBarSubtitle."
        var attributes: [NSAttributedString.Key: Any] = [:]
        if case .colorValue(let color)? = properties[prefix + "textColor"] {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        if case .intValue(let direction)? = properties[prefix + "textDirection"] {
            let paragraph = NSMutableParagraphStyle()
            paragraph.baseWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
            attributes[.paragraphStyle] = paragraph
        }
        let fontKeys = ["fontFamily", "fontSize", "fontWeight", "fontStyle"]
        if fontKeys.contains(where: { properties[prefix + $0] != nil }),
           let nativeFont = defaults[.font] as? UIFont {
            // Named dynamic-type descriptors can retain their original face despite
            // added weight traits. Resolve explicit font fields from the public
            // native family/traits while preserving every omitted field.
            var descriptor = UIFontDescriptor(fontAttributes: [
                .family: nativeFont.familyName,
                .traits: nativeFont.fontDescriptor.object(forKey: .traits) ?? [:],
            ])
            var size = nativeFont.pointSize
            if case .stringValue(let family)? = properties[prefix + "fontFamily"] {
                descriptor = descriptor.withFamily(family)
            }
            if case .doubleValue(let explicitSize)? = properties[prefix + "fontSize"] { size = explicitSize }
            if case .intValue(let weight)? = properties[prefix + "fontWeight"] {
                let weights: [Int64: UIFont.Weight] = [100: .ultraLight, 200: .thin, 300: .light,
                    400: .regular, 500: .medium, 600: .semibold, 700: .bold, 800: .heavy, 900: .black]
                var traits = descriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any] ?? [:]
                traits[.weight] = (weights[weight] ?? .regular).rawValue
                descriptor = descriptor.addingAttributes([.traits: traits])
            }
            if case .intValue(let style)? = properties[prefix + "fontStyle"] {
                var traits = descriptor.symbolicTraits
                if style == 1 { traits.insert(.traitItalic) } else { traits.remove(.traitItalic) }
                descriptor = descriptor.withSymbolicTraits(traits) ?? descriptor
            }
            attributes[.font] = UIFont(descriptor: descriptor, size: size)
        }
        return attributes
    }

    func applyAppBarTitle(_ item: UINavigationItem, properties: [String: NativelyValue]) -> [NSAttributedString.Key: Any] {
        let prefix = "appBarTitle."
        if case .stringValue(let title)? = properties[prefix + "text"] {
            // An explicit title direction applies only to the title text, as an
            // isolate inside the bar's own direction (appBarDirection).
            if case .intValue(let direction)? = properties[prefix + "textDirection"] {
                item.title = (direction == 0 ? "\u{2067}" : "\u{2066}") + title + "\u{2069}"
            } else { item.title = title }
        } else { item.title = nil }
        var attributes: [NSAttributedString.Key: Any] = [:]
        if case .colorValue(let color)? = properties[prefix + "textColor"] {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        if case .doubleValue(let size)? = properties[prefix + "fontSize"] {
            let weight: UInt16
            if case .intValue(let value)? = properties[prefix + "fontWeight"] { weight = UInt16(value) }
            else { weight = 400 }
            let style: UInt8
            if case .intValue(let value)? = properties[prefix + "fontStyle"] { style = UInt8(value) }
            else { style = 0 }
            let family: String?
            if case .stringValue(let value)? = properties[prefix + "fontFamily"] { family = value }
            else { family = nil }
            attributes[.font] = NativelyTextStyleResolver.resolveFont(fontFamily: family,
                fontSize: size, fontWeight: weight, fontStyle: style)
        }
        return attributes
    }

}
#endif

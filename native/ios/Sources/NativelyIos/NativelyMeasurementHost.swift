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
    var menuRequestAllowed: (() -> Bool)?
    var menuConfigured: ((UIContextMenuConfiguration) -> Void)?
    var menuDisplayed: ((UIContextMenuConfiguration) -> Void)?
    var menuEnding: ((UIContextMenuConfiguration) -> Void)?
    var menuEnded: ((UIContextMenuConfiguration) -> Void)?
    var menuAttachmentChanged: (() -> Void)?
    var hostedContentLayout: (() -> Void)?
    weak var composedGlyphOwner: NativelySubtreeSlot?
    var composedGlyphAppearance: NativelyMeasurementHost.ButtonConfiguration?

    override func updateConfiguration() {
        super.updateConfiguration()
        composedGlyphOwner?.refreshGlyphs()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        menuAttachmentChanged?()
    }

    override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
        configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        if let menuRequestAllowed, !menuRequestAllowed() { return nil }
        let configuration = super.contextMenuInteraction(interaction, configurationForMenuAtLocation: location)
        if let configuration { menuConfigured?(configuration) }
        return configuration
    }

    override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
        willDisplayMenuFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?) {
        super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
        menuDisplayed?(configuration)
    }

    override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
        willEndFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?) {
        super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
        menuEnding?(configuration)
        let ended = menuEnded
        if let animator { animator.addCompletion { ended?(configuration) } }
        else { ended?(configuration) }
    }

    var permitsFocus = true
    var stadiumShape = false
    // Private leaf fitting only. UINavigationBar retains placement and overflow.
    var hostedBounds: [String: NativelyValue]? {
        didSet { invalidateIntrinsicContentSize() }
    }

    override var intrinsicContentSize: CGSize {
        let natural = super.intrinsicContentSize
        guard let properties = hostedBounds else { return natural }
        func dimension(_ axis: String, _ natural: CGFloat) -> CGFloat {
            func value(_ name: String) -> CGFloat? {
                if case .doubleValue(let value)? = properties["buttonHosted" + name + axis] {
                    return CGFloat(value)
                }
                return nil
            }
            return min(max(value("Fixed") ?? natural, value("Min") ?? 0), value("Max") ?? .greatestFiniteMagnitude)
        }
        return CGSize(width: dimension("Width", natural.width), height: dimension("Height", natural.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if stadiumShape { layer.cornerRadius = min(bounds.width, bounds.height) / 2 }
        hostedContentLayout?()
        composedGlyphOwner?.refreshGlyphs()
    }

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
    private static var measurementDepth = 0
    static var isMeasuring: Bool { measurementDepth != 0 }
    #endif
    fileprivate typealias RecordDiagnostic = (Int32, UInt32?, UInt16?, String) -> Void

    // Feature admission, not the framework deployment floor. Kept numeric so
    // both availability branches can be unit tested without claiming execution.
    static func menuVersion(forIOS version: OperatingSystemVersion) -> UInt32 {
        if version.majorVersion > 17 || (version.majorVersion == 17 && version.minorVersion >= 4) { return 5 }
        return version.majorVersion >= 16 ? 6 : 0
    }

    // One ceiling for the advertised content wire protocol, property admission,
    // and wire dispatch. Feature-specific minimum versions remain independent.
    static let contentButtonMeasurementABIVersion: UInt32 = 11
    static var contentButtonMappingVersion: Int64 {
        Int64(contentButtonMeasurementABIVersion - 2)
    }


    #if canImport(UIKit)
    /// Value inputs shared by detached fitting and configured live controls.
    /// Bounds describe the outer native leaf, never a Natively child layout.
    struct ButtonConfiguration {
        let title: String
        var family: UInt16 = 1
        var profile: UInt16 = 1
        var selected = false
        var fontSize: Double = 14
        var textScale: Double = 1
        var fontWeight: UInt16 = 400
        var fontStyle: UInt8 = 0
        var fontFamily: String? = nil
        var direction: UInt8 = 1
        var alignment: UInt8 = 0
        var brightness: UInt8 = 1
        var foreground: UIColor? = nil
        var nativeTheme: NativelyThemePalette? = nil

        var ambientTint: UIColor? {
            (nativeTheme?.accent ?? nativeTheme?.roles?["primary"]).map(NativelyTextStyleResolver.resolveColor)
        }

        var semanticsLabel: String? = nil
        var padding: UIEdgeInsets? = nil
        var resolvedForeground: Bool = false
        var hosted = false
        var visualInsetX: CGFloat = 0
        var visualInsetY: CGFloat = 0
        var background: UIColor? = nil
        var overlay: UIColor? = nil
        var verticalAlignment: Int = 0
        var attributedTitle: NativelyAttributedText? = nil
        var iconTag: UInt8 = 0
        var iconSelector: String = ""
        /// ADR-0038 tag 3: the direction-resolved SF Symbol name and its weight.
        var iconSymbol: String = ""
        var iconSymbolWeight: UInt16 = 0
        var iconCodePoint: UInt32 = 0
        var iconSize: Double = 0
        var iosControlSize: UInt8 = 0
        var iosAppearance: UInt8 = 0
        var iosCornerStyle: UInt8 = 0
        var iosNativeStyle = false
        var foregroundStates: [String: UIColor] = [:]
        var backgroundStates: [String: UIColor] = [:]
        var barProminent = false
        var borderWidthSpecified = false
        var cornerRadiusSpecified = false
        var iconGap: Double = 0
        var iconPlacement: UInt8 = 0
        var iconMirror: Bool = false
        var iconImage: UIImage? = nil
        var iconColor: UIColor? = nil
        var borderWidth: Double = 0
        var borderColor: UIColor? = nil
        var shape: Int = 0
        var cornerRadius: Double = 0
        var clips: Bool = false
        var semanticRole: Bool = true

        var labelVariant: UInt16? {
            family == 1 && profile > 1 && iosAppearance == 0 && !iosNativeStyle ? profile : nil
        }

        var usesNativeConfiguration: Bool {
            family == 2 || labelVariant != nil || iosAppearance != 0 || iosNativeStyle ||
                visualInsetX > 0 || visualInsetY > 0
        }

        /// Unstyled toolbar icons are content, as with the existing hosted text
        /// path. Selecting a standalone glass factory adds its own fitting and
        /// surface merely because a UIButton is needed for native interaction.
        /// Explicit factories, geometry and state palettes keep that owner.
        var usesToolbarContentOnlyIcon: Bool {
            guard #available(iOS 26.0, *) else { return false }
            // Semantic bar styles resolve plain content for every constructor
            // profile. Explicit plain factories carry iosNativeStyle instead.
            let semanticBarContent = iosAppearance == 1 && !iosNativeStyle
            let implicitTonal = profile == 3 && iosAppearance == 0
            return hosted && family == 2 && (profile == 1 || profile == 2 || implicitTonal || semanticBarContent) &&
                (iosAppearance == 0 || semanticBarContent || barProminent) &&
                (!iosNativeStyle || barProminent) && iosControlSize == 0 && iosCornerStyle == 0 &&
                (iconTag == 0 || iconTag == 2 || iconTag == 4) && padding == nil &&
                background == nil && overlay == nil && shape == 0 &&
                !borderWidthSpecified && !cornerRadiusSpecified && borderColor == nil &&
                foregroundStates.isEmpty && backgroundStates.isEmpty
        }

        /// Constructor defaults and explicit overrides resolve once for both
        /// native construction and hosted toolbar background ownership.
        var effectiveIOSAppearance: UInt8 {
            if usesToolbarContentOnlyIcon { return 1 }
            if iosAppearance != 0 { return iosAppearance }
            if family == 1 {
                switch labelVariant {
                case 2: return 4 // filled
                case 3: return 3 // tinted
                case 4, 5: return 6 // outlined and elevated use the stock bordered configuration
                default: return 1 // plain
                }
            }
            if #available(iOS 26.0, *) { return profile == 2 ? 10 : 9 }
            return profile == 2 ? 4 : 1
        }
    }

    static func configureButton(_ button: UIButton, input: ButtonConfiguration) {
        // UIButton.Configuration uses the control tint to resolve its default
        // fill. Explicit content colors belong in the configuration.
        button.tintColor = input.usesNativeConfiguration
            ? input.ambientTint : (input.iconColor ?? input.foreground ?? input.ambientTint)
        (button as? NativelyConfiguredButton)?.composedGlyphAppearance = input
        defer {
            if button.isEnabled { button.accessibilityTraits.remove(.notEnabled) }
            else { button.accessibilityTraits.insert(.notEnabled) }
        }
        if input.family == 0 {
            button.setTitle(input.title, for: .normal)
            button.semanticContentAttribute = input.direction == 0 ? .forceRightToLeft : .forceLeftToRight
            button.accessibilityLabel = input.title
            return
        }
        if input.usesNativeConfiguration {
            configureNativeButton(button, input: input)
            return
        }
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
        button.setAttributedTitle(input.attributedTitle.map(NativelyTextStyleResolver.buildAttributedString), for: .normal)
        button.setImage(input.iconImage, for: .normal)
        button.titleLabel?.font = font
        button.setTitleColor(input.foreground, for: .normal)
        button.setTitleColor(input.resolvedForeground ? input.foreground : nil, for: .disabled)
        var insets = input.padding ?? .zero
        if input.iconTag != 0 {
            // Public UIButton insets reserve the title/image gap; UIKit still
            // arranges and highlights its own image and title views.
            let halfGap = CGFloat(input.iconGap / 2)
            insets.left += halfGap
            insets.right += halfGap
            let sign: CGFloat = (input.direction == 0) == (input.iconPlacement == 0) ? -1 : 1
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -sign * halfGap, bottom: 0, right: sign * halfGap)
            button.titleEdgeInsets = UIEdgeInsets(top: 0, left: sign * halfGap, bottom: 0, right: -sign * halfGap)
            if input.iconPlacement == 1 {
                button.semanticContentAttribute = input.direction == 0 ? .forceLeftToRight : .forceRightToLeft
            }
            button.titleLabel?.semanticContentAttribute = input.direction == 0 ? .forceRightToLeft : .forceLeftToRight
        } else {
            button.imageEdgeInsets = .zero
            button.titleEdgeInsets = .zero
        }
        button.contentEdgeInsets = insets
        button.backgroundColor = buttonBackground(input.background, overlay: input.overlay)
        button.tintColor = input.iconColor ?? input.foreground ?? input.ambientTint
        button.layer.borderWidth = CGFloat(input.borderWidth)
        button.layer.borderColor = input.borderColor?.cgColor
        button.layer.cornerRadius = CGFloat(input.cornerRadius)
        (button as? NativelyConfiguredButton)?.stadiumShape = input.shape == 2
        button.clipsToBounds = input.clips
        if input.semanticRole { button.accessibilityTraits.insert(.button) }
        else { button.accessibilityTraits.remove(.button) }
    }

    private static func iconConfiguration(_ input: ButtonConfiguration) -> UIButton.Configuration {
        var configuration: UIButton.Configuration = .plain()
        switch input.effectiveIOSAppearance {
        case 1: configuration = .plain()
        case 2: configuration = .gray()
        case 3: configuration = .tinted()
        case 4: configuration = .filled()
        case 5: configuration = .borderless()
        case 6: configuration = .bordered()
        case 7: configuration = .borderedTinted()
        case 8: configuration = .borderedProminent()
        case 9...12:
            if #available(iOS 26.0, *) {
                switch input.effectiveIOSAppearance {
                case 9: configuration = .glass()
                case 10: configuration = .prominentGlass()
                case 11: configuration = .clearGlass()
                default: configuration = .prominentClearGlass()
                }
            }
        default: break
        }
        switch input.iosCornerStyle {
        case 1: configuration.cornerStyle = .fixed
        case 2: configuration.cornerStyle = .dynamic
        case 3: configuration.cornerStyle = .small
        case 4: configuration.cornerStyle = .medium
        case 5: configuration.cornerStyle = .large
        case 6: configuration.cornerStyle = .capsule
        default: break
        }
        switch input.iosControlSize {
        case 1: configuration.buttonSize = .mini
        case 2: configuration.buttonSize = .small
        case 3: configuration.buttonSize = .medium
        case 4: configuration.buttonSize = .large
        default: break
        }
        configuration.image = input.iconImage
        configuration.baseForegroundColor = input.family == 2
            ? (input.iconColor ?? input.foreground) : input.foreground
        if input.family == 1 {
            configuration.title = input.title
            if let content = input.attributedTitle {
                configuration.attributedTitle = AttributedString(NativelyTextStyleResolver.buildAttributedString(content))
            }
            let font = NativelyTextStyleResolver.resolveFont(fontFamily: input.fontFamily,
                fontSize: input.fontSize * input.textScale, fontWeight: input.fontWeight, fontStyle: input.fontStyle)
            configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var outgoing = incoming
                outgoing.font = font
                // Match the separately resolved image input. A base colour alone
                // lets UIButton substitute a tint-derived title during native
                // presentation dimming, before the toolbar dims both content views.
                if input.hosted, input.attributedTitle == nil, let foreground = input.foreground {
                    outgoing.uiKit.foregroundColor = foreground
                }
                return outgoing
            }
            configuration.imagePadding = input.iconGap
            configuration.imagePlacement = input.iconPlacement == 0 ? .leading : .trailing
            // A per-symbol colour is independent of the title. Unstyled template
            // images inherit the toolbar's adaptive tint through UIKit instead.
            if let color = input.iconColor {
                configuration.image = input.iconImage?.withTintColor(color, renderingMode: .alwaysOriginal)
            }
        }
        if input.family == 2, let color = input.iconColor ?? input.foreground {
            // Native glass and toolbar appearance can override template tint.
            // Resolve explicit image color as for text/image content; omitted
            // colors keep the template and UIKit's adaptive default.
            configuration.image = input.iconImage?.withTintColor(color, renderingMode: .alwaysOriginal)
        }
        if input.iosNativeStyle {
            configuration.baseBackgroundColor = input.background
        } else if let background = buttonBackground(input.background, overlay: input.overlay) {
            configuration.background.backgroundColor = background
        }
        if let padding = input.padding {
            configuration.contentInsets = NSDirectionalEdgeInsets(
                top: padding.top, leading: input.direction == 0 ? padding.right : padding.left,
                bottom: padding.bottom, trailing: input.direction == 0 ? padding.left : padding.right)
        }
        if input.borderWidth > 0 || (input.iosNativeStyle || input.labelVariant == 4) && input.borderWidthSpecified {
            configuration.background.strokeWidth = input.borderWidth
            if let color = input.borderColor { configuration.background.strokeColor = color }
            else if !input.iosNativeStyle { configuration.background.strokeColor = .separator }
        }
        if input.shape == 1 || input.cornerRadiusSpecified {
            configuration.background.cornerRadius = CGFloat(input.cornerRadius)
        }
        if input.shape == 2 { configuration.cornerStyle = .capsule }
        // Keep UIButton's entire frame interactive. Its native configuration
        // owns both the inset background and content, including pressed states.
        if input.visualInsetX > 0 || input.visualInsetY > 0 {
            configuration.background.backgroundInsets.top += input.visualInsetY
            configuration.background.backgroundInsets.bottom += input.visualInsetY
            configuration.background.backgroundInsets.leading += input.visualInsetX
            configuration.background.backgroundInsets.trailing += input.visualInsetX
            configuration.contentInsets.top += input.visualInsetY
            configuration.contentInsets.bottom += input.visualInsetY
            configuration.contentInsets.leading += input.visualInsetX
            configuration.contentInsets.trailing += input.visualInsetX
        }
        return configuration
    }

    // UIKit invokes this handler for its own transient states. The immutable base
    // prevents one state's overrides from becoming another state's defaults.
    private static func installStateColors(_ button: UIButton, input: ButtonConfiguration) {
        if input.usesToolbarContentOnlyIcon {
            button.configurationUpdateHandler = nil
            button.configuration = nil
            let image = input.barProminent
                ? input.iconImage?.withTintColor(input.iconColor ?? input.foreground ?? .white, renderingMode: .alwaysOriginal)
                : input.iconImage
            button.setImage(image, for: .normal)
            button.tintColor = input.iconColor ?? input.foreground ?? input.ambientTint ?? .label
            return
        }
        let base = iconConfiguration(input)
        guard !input.foregroundStates.isEmpty || !input.backgroundStates.isEmpty else {
            button.configurationUpdateHandler = nil
            if button.configuration != base { button.configuration = base }
            return
        }
        button.configurationUpdateHandler = { control in
            func color(_ palette: [String: UIColor]) -> UIColor? {
                if !control.isEnabled, let value = palette["Disabled"] { return value }
                if control.isHighlighted, let value = palette["Highlighted"] { return value }
                if control.isSelected, let value = palette["Selected"] { return value }
                if control.isFocused, let value = palette["Focused"] { return value }
                return nil
            }
            let foreground = color(input.foregroundStates)
            var configuration = base
            if (input.hosted && input.family == 1) || input.family == 2, let foreground {
                var stateInput = input
                stateInput.foreground = foreground
                stateInput.iconColor = foreground
                configuration = iconConfiguration(stateInput)
            } else {
                configuration.baseForegroundColor = foreground ?? base.baseForegroundColor
                if input.family == 1, let foreground {
                    configuration.image = input.iconImage?.withTintColor(foreground, renderingMode: .alwaysOriginal)
                }
            }
            configuration.baseBackgroundColor = color(input.backgroundStates) ?? base.baseBackgroundColor
            if control.configuration != configuration { control.configuration = configuration }
        }
        button.configurationUpdateHandler?(button)
    }

    private static func configureNativeButton(_ button: UIButton, input: ButtonConfiguration) {
        button.isSelected = input.selected
        installStateColors(button, input: input)
        button.contentHorizontalAlignment = input.alignment == 1 ? .left : input.alignment == 2 ? .right : .center
        button.contentVerticalAlignment = input.verticalAlignment < 0 ? .top : input.verticalAlignment > 0 ? .bottom : .center
        button.clipsToBounds = input.clips
        if input.semanticRole { button.accessibilityTraits.insert(.button) }
        else { button.accessibilityTraits.remove(.button) }
        button.overrideUserInterfaceStyle = input.brightness == 0 ? .dark : .light
        button.semanticContentAttribute = input.direction == 0 ? .forceRightToLeft : .forceLeftToRight
        button.isSelected = input.selected
        button.accessibilityLabel = input.semanticsLabel ?? (input.family == 1 ? input.title : nil)
        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.lineBreakMode = .byTruncatingTail
        if input.selected { button.accessibilityTraits.insert(.selected) }
        else { button.accessibilityTraits.remove(.selected) }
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
        _ button: UIButton, template: UIButton, input: ButtonConfiguration,
        foregroundChanged: Bool = true, iconChanged: Bool = true
    ) {
        if let owner = button as? NativelyConfiguredButton {
            owner.composedGlyphAppearance = input
            if owner.composedGlyphOwner != nil { owner.setNeedsLayout() }
        }
        defer {
            if button.isEnabled { button.accessibilityTraits.remove(.notEnabled) }
            else { button.accessibilityTraits.insert(.notEnabled) }
        }
        if input.family == 0 {
            // Clearing explicit styling restores the retained generic button to
            // the same native defaults as a newly constructed one.
            button.configurationUpdateHandler = nil
            button.configuration = nil
            button.tintColor = nil
            button.setAttributedTitle(nil, for: .normal)
            button.setImage(nil, for: .normal)
            button.setTitle(input.title, for: .normal)
            button.setTitleColor(template.titleColor(for: .normal), for: .normal)
            button.setTitleColor(template.titleColor(for: .disabled), for: .disabled)
            button.backgroundColor = template.backgroundColor
            button.layer.borderWidth = template.layer.borderWidth
            button.layer.borderColor = template.layer.borderColor
            button.layer.cornerRadius = template.layer.cornerRadius
            button.contentEdgeInsets = template.contentEdgeInsets
            button.imageEdgeInsets = template.imageEdgeInsets
            button.titleEdgeInsets = template.titleEdgeInsets
            button.overrideUserInterfaceStyle = template.overrideUserInterfaceStyle
            button.isSelected = template.isSelected
            button.accessibilityTraits = template.accessibilityTraits
            button.accessibilityLabel = input.title
            button.semanticContentAttribute = template.semanticContentAttribute
            button.isEnabled = template.isEnabled
            return
        }
        if input.usesNativeConfiguration {
            // Clear legacy setters when changing representation on the retained
            // UIButton; they otherwise override Configuration's new content.
            if button.configuration == nil { button.tintColor = nil }
            button.backgroundColor = nil
            button.layer.borderWidth = 0
            button.layer.borderColor = nil
            button.layer.cornerRadius = 0
            (button as? NativelyConfiguredButton)?.stadiumShape = false
            button.setTitle(nil, for: .normal)
            button.setAttributedTitle(nil, for: .normal)
            button.setImage(nil, for: .normal)
            if button.isEnabled != template.isEnabled { button.isEnabled = template.isEnabled }
            if button.isSelected != input.selected { button.isSelected = input.selected }
            button.tintColor = input.ambientTint
            installStateColors(button, input: input)
            if button.contentHorizontalAlignment != template.contentHorizontalAlignment {
                button.contentHorizontalAlignment = template.contentHorizontalAlignment
            }
            if button.contentVerticalAlignment != template.contentVerticalAlignment {
                button.contentVerticalAlignment = template.contentVerticalAlignment
            }
            if button.clipsToBounds != template.clipsToBounds { button.clipsToBounds = template.clipsToBounds }
            if input.semanticRole { button.accessibilityTraits.insert(.button) }
            else { button.accessibilityTraits.remove(.button) }
            if button.overrideUserInterfaceStyle != template.overrideUserInterfaceStyle {
                button.overrideUserInterfaceStyle = template.overrideUserInterfaceStyle
            }
            if button.semanticContentAttribute != template.semanticContentAttribute {
                button.semanticContentAttribute = template.semanticContentAttribute
            }
            if button.accessibilityLabel != template.accessibilityLabel {
                button.accessibilityLabel = template.accessibilityLabel
            }
            if input.selected { button.accessibilityTraits.insert(.selected) }
            else { button.accessibilityTraits.remove(.selected) }
            return
        }
        button.configurationUpdateHandler = nil
        button.configuration = nil
        // The detached template resolves resource defaults. Only changed live
        // values are assigned; UIKit retains ownership of the active contact.
        if button.isEnabled != template.isEnabled { button.isEnabled = template.isEnabled }
        if button.overrideUserInterfaceStyle != template.overrideUserInterfaceStyle {
            button.overrideUserInterfaceStyle = template.overrideUserInterfaceStyle
        }
        if button.semanticContentAttribute != template.semanticContentAttribute {
            button.semanticContentAttribute = template.semanticContentAttribute
        }
        if button.contentHorizontalAlignment != template.contentHorizontalAlignment {
            button.contentHorizontalAlignment = template.contentHorizontalAlignment
        }
        if button.contentVerticalAlignment != template.contentVerticalAlignment {
            button.contentVerticalAlignment = template.contentVerticalAlignment
        }

        if button.accessibilityLabel != template.accessibilityLabel {
            button.accessibilityLabel = template.accessibilityLabel
        }
        if button.title(for: .normal) != template.title(for: .normal) {
            button.setTitle(template.title(for: .normal), for: .normal)
        }
        let attributed = template.attributedTitle(for: .normal)
        if button.attributedTitle(for: .normal) != attributed {
            button.setAttributedTitle(attributed, for: .normal)
        }
        if iconChanged {
            button.setImage(template.image(for: .normal), for: .normal)
            button.tintColor = input.iconColor ?? input.foreground ?? input.ambientTint
        }
        if button.imageEdgeInsets != template.imageEdgeInsets { button.imageEdgeInsets = template.imageEdgeInsets }
        if button.titleEdgeInsets != template.titleEdgeInsets { button.titleEdgeInsets = template.titleEdgeInsets }
        if button.titleLabel?.semanticContentAttribute != template.titleLabel?.semanticContentAttribute {
            button.titleLabel?.semanticContentAttribute = template.titleLabel?.semanticContentAttribute ?? .unspecified
        }
        if button.layer.borderWidth != template.layer.borderWidth { button.layer.borderWidth = template.layer.borderWidth }
        if button.layer.borderColor != template.layer.borderColor { button.layer.borderColor = template.layer.borderColor }
        let configured = button as? NativelyConfiguredButton
        if configured?.stadiumShape != (input.shape == 2) {
            configured?.stadiumShape = input.shape == 2
            button.setNeedsLayout()
        }
        if input.shape != 2 && button.layer.cornerRadius != template.layer.cornerRadius {
            button.layer.cornerRadius = template.layer.cornerRadius
        }
        if button.clipsToBounds != template.clipsToBounds { button.clipsToBounds = template.clipsToBounds }
        if input.semanticRole { button.accessibilityTraits.insert(.button) }
        else { button.accessibilityTraits.remove(.button) }
        if button.titleLabel?.font != template.titleLabel?.font {
            button.titleLabel?.font = template.titleLabel?.font
        }

        // Compare declared inputs at the host boundary. titleColor(for:) has
        // a UIKit fallback and cannot distinguish an absent colour from tint.
        if foregroundChanged {
            button.setTitleColor(input.foreground, for: .normal)
            button.setTitleColor(input.resolvedForeground ? input.foreground : nil, for: .disabled)
        }
        if button.contentEdgeInsets != template.contentEdgeInsets {
            button.contentEdgeInsets = template.contentEdgeInsets
        }
        if button.backgroundColor != template.backgroundColor {
            button.backgroundColor = template.backgroundColor
        }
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
        let family = try integer("buttonFamily")
        let profile = try integer("buttonStyle")
        let mapping = try integer("buttonMappingVersion")
        guard (family == 1 && (profile == 1 || ((2...5).contains(profile) && mapping >= 9))) ||
              (family == 2 && (1...4).contains(profile) && mapping >= 3)
        else { throw ButtonFittingError.configuration }
        guard
              (1...contentButtonMappingVersion).contains(mapping), try integer("buttonMetricContext") == Int64(context.serial),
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
        if case .stringValue(let encoded)? = properties["nativeTheme"] {
            guard let theme = NativelyThemePalette.decode(encoded) else { throw ButtonFittingError.configuration }
            input.nativeTheme = theme
        }
        input.family = UInt16(family)
        input.profile = UInt16(profile)
        if case .boolValue(let selected)? = properties["buttonSelected"] { input.selected = selected }
        if let value = properties["buttonIOSControlSize"] {
            guard case .intValue(let size) = value, (1...4).contains(size), (family == 2 && mapping >= 6) || (family == 1 && mapping >= 9) else {
                throw ButtonFittingError.configuration
            }
            input.iosControlSize = UInt8(size)
        }
        let styleNames = ["buttonIOSAppearance", "buttonIOSCornerStyle", "buttonIOSNativeStyle"] +
            ["Foreground", "Background"].flatMap { group in
                ["Disabled", "Highlighted", "Selected", "Focused"].map { "buttonIOS\(group)\($0)" }
            }
        if styleNames.contains(where: { properties[$0] != nil }) {
            guard (family == 2 && mapping >= 7) || (family == 1 && mapping >= 9) else { throw ButtonFittingError.configuration }
        }
        if properties["buttonIOSAppearance"] != nil {
            let value = try integer("buttonIOSAppearance")
            guard (1...12).contains(value) else { throw ButtonFittingError.configuration }
            input.iosAppearance = UInt8(value)
        }
        if properties["buttonIOSCornerStyle"] != nil {
            let value = try integer("buttonIOSCornerStyle")
            guard (1...6).contains(value) else { throw ButtonFittingError.configuration }
            input.iosCornerStyle = UInt8(value)
        }
        if case .boolValue(let value)? = properties["buttonIOSNativeStyle"] { input.iosNativeStyle = value }
        for state in ["Disabled", "Highlighted", "Selected", "Focused"] {
            if let color = properties["buttonIOSForeground\(state)"]?.uiColor {
                input.foregroundStates[state] = color
            }
            if let color = properties["buttonIOSBackground\(state)"]?.uiColor {
                input.backgroundStates[state] = color
            }
        }
        if family == 2 && !title.isEmpty { throw ButtonFittingError.configuration }
        if properties["buttonFontFamily"] != nil { input.fontFamily = try string("buttonFontFamily") }
        if properties["semanticsLabel"] != nil { input.semanticsLabel = try string("semanticsLabel") }
        if let color = properties["textColor"]?.uiColor {
            input.foreground = color
        }
        if properties["buttonPaddingMode"] != nil {
            let mode = try integer("buttonPaddingMode")
            guard try integer("buttonMappingVersion") >= 2, mode == 0 || mode == 1 else {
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
        } else if try integer("buttonMappingVersion") >= 2 {
            throw ButtonFittingError.configuration
        }
        if case .boolValue(let resolved)? = properties["buttonResolvedForeground"] { input.resolvedForeground = resolved }
        if let color = properties["buttonBackground"]?.uiColor { input.background = color }
        if let color = properties["buttonOverlay"]?.uiColor { input.overlay = color }
        if let value = properties["buttonVerticalAlignment"] {
            guard case .doubleValue(let vertical) = value, [-1.0, 0.0, 1.0].contains(vertical) else { throw ButtonFittingError.configuration }
            input.verticalAlignment = Int(vertical)
        }
        if let value = properties["buttonFocusRequest"] {
            guard case .intValue(let serial) = value, serial >= 0, case .boolValue? = properties["buttonFocusTarget"] else { throw ButtonFittingError.configuration }
        }
        if let value = properties["buttonAttributedTitle"] {
            guard try integer("buttonMappingVersion") >= 3,
                  case .attributedText(let content) = value, content.text == title,
                  !content.runs.isEmpty || title.isEmpty else { throw ButtonFittingError.configuration }
            input.attributedTitle = content
        }
        if properties["buttonIconTag"] != nil {
            let mapping = try integer("buttonMappingVersion")
            guard (3...contentButtonMappingVersion).contains(mapping) else { throw ButtonFittingError.configuration }
            let tag = try integer("buttonIconTag")
            let scalar = try integer("buttonIconCodePoint")
            let placement = try integer("buttonIconPlacement")
            let weight = try integer("buttonIconFontWeight")
            // ADR-0038: iOS icons are SF Symbols (3/4) or an empty square (2); no
            // icon font (1) is rendered on iOS.
            guard (2...4).contains(tag), (0...1).contains(placement),
                  scalar >= 0 && scalar <= 0x10ffff,
                  case .boolValue(let mirror)? = properties["buttonIconMirror"],
                  case .doubleValue(let gap)? = properties["buttonIconGap"], gap.isFinite, gap >= 0, gap <= 4096
            else { throw ButtonFittingError.configuration }
            input.iconTag = UInt8(tag)
            input.iconCodePoint = UInt32(scalar)
            input.iconPlacement = UInt8(placement)
            input.iconMirror = mirror
            input.iconSelector = try string("buttonIconSelector")
            guard case .doubleValue(let size)? = properties["buttonIconSize"], size.isFinite, size >= 0 else { throw ButtonFittingError.configuration }
            input.iconSize = size
            input.iconGap = gap
            guard input.iconSize <= 4096 else { throw ButtonFittingError.configuration }
            if tag >= 3 {
                // A system symbol is a distinct resource kind, never a font glyph.
                guard mapping >= 4, tag != 4 || (mapping >= 5 && size == 0), input.iconSelector.isEmpty, scalar == 0, !mirror,
                      (100...900).contains(weight), weight % 100 == 0 else { throw ButtonFittingError.configuration }
                input.iconSymbol = try string("buttonIconSymbol")
                input.iconSymbolWeight = UInt16(weight)
            } else {
                guard input.iconSelector.isEmpty, weight == 0, scalar == 0, !mirror else { throw ButtonFittingError.configuration }
            }
        }
        if let color = properties["buttonIconColor"]?.uiColor { input.iconColor = color }
        if case .doubleValue(let width)? = properties["buttonBorderWidth"] {
            guard width.isFinite, width >= 0 else { throw ButtonFittingError.configuration }
            input.borderWidth = width
            input.borderWidthSpecified = true
        }
        if let color = properties["buttonBorderColor"]?.uiColor { input.borderColor = color }
        if properties["buttonShape"] != nil {
            let shape = try integer("buttonShape")
            guard (1...2).contains(shape) else { throw ButtonFittingError.configuration }
            input.shape = Int(shape)
        }
        if case .doubleValue(let radius)? = properties["buttonCornerRadius"] {
            guard radius.isFinite, radius >= 0, input.shape == 1 || (input.iosNativeStyle && (1...2).contains(input.iosCornerStyle)) else { throw ButtonFittingError.configuration }
            input.cornerRadius = radius
            input.cornerRadiusSpecified = true
        }
        if case .boolValue(let clips)? = properties["buttonClip"] { input.clips = clips }
        for name in ["buttonVisualInsetX", "buttonVisualInsetY"] {
            if case .doubleValue(let inset)? = properties[name] {
                guard inset.isFinite, inset >= 0 else { throw ButtonFittingError.configuration }
                if name == "buttonVisualInsetX" { input.visualInsetX = CGFloat(inset) }
                else { input.visualInsetY = CGFloat(inset) }
            }
        }
        if case .boolValue(let role)? = properties["buttonSemanticRole"] { input.semanticRole = role }
        return try prepareButtonContent(input)
    }

    private static func prepareButtonContent(_ input: ButtonConfiguration) throws -> ButtonConfiguration {
        var prepared = input
        if input.iosAppearance >= 9 {
            guard #available(iOS 26.0, *) else { throw ButtonFittingError.configuration }
        }
        guard input.iconTag != 1 else { throw ButtonFittingError.configuration }
        if input.iconTag >= 3 {
            prepared.iconImage = try NativelyTextStyleResolver.systemSymbol(name: input.iconSymbol,
                size: input.iconTag == 4 ? nil : input.iconSize, weight: input.iconSymbolWeight)
        } else if input.iconTag == 2 {
            prepared.iconImage = input.iconSize == 0 ? UIImage() : UIGraphicsImageRenderer(size: CGSize(width: input.iconSize, height: input.iconSize)).image { _ in }
        }
        return prepared
    }

    static let hostedBoundsProperties: Set<String> = [
        "buttonHostedMinWidth", "buttonHostedMinHeight", "buttonHostedMaxWidth", "buttonHostedMaxHeight",
        "buttonHostedFixedWidth", "buttonHostedFixedHeight"
    ]

    static func hostedButtonConfiguration(_ properties: [String: NativelyValue],
        contentSize: CGSize? = nil) throws -> ButtonConfiguration {
        guard properties["buttonHostedControl"] == .intValue(1),
              properties["buttonIOSBarForegroundColor"] == nil else {
            throw ButtonFittingError.configuration
        }
        for axis in ["Width", "Height"] {
            func value(_ name: String, _ fallback: Double) throws -> Double {
                guard let entry = properties["buttonHosted" + name + axis] else { return fallback }
                guard case .doubleValue(let number) = entry, number.isFinite, number >= 0 else {
                    throw ButtonFittingError.configuration
                }
                return number
            }
            let minimum = try value("Min", 0)
            let maximum = try value("Max", .greatestFiniteMagnitude)
            guard minimum <= maximum else { throw ButtonFittingError.configuration }
            _ = try value("Fixed", 0)
        }
        let barProperties: Set<String> = ["buttonIOSBarSharesBackground", "buttonIOSBarProminent"]
        guard !properties.keys.contains(where: { $0.hasPrefix("buttonIOSBar") && !barProperties.contains($0) }) else {
            throw ButtonFittingError.configuration
        }
        var input = try buttonConfiguration(properties.filter {
            $0.key != "buttonHostedControl" && $0.key != "buttonHostedGeneric" && $0.key != "hostedSubtreeRoot" && $0.key != "hostedSubtreeMode" && !barProperties.contains($0.key) && !hostedBoundsProperties.contains($0.key)
        })
        if let contentSize {
            guard contentSize.width.isFinite, contentSize.height.isFinite,
                contentSize.width >= 0, contentSize.height >= 0 else { throw ButtonFittingError.configuration }
            // Reserve native image geometry without rasterizing the subtree.
            // UIKit fits this extent under toolbar compression; nominal
            // configuration insets do not describe that final allocation.
            input.iconImage = contentSize.width > 0 && contentSize.height > 0
                ? UIGraphicsImageRenderer(size: contentSize).image { _ in }.withRenderingMode(.alwaysOriginal)
                : nil
        }
        input.hosted = true
        if let generic = properties["buttonHostedGeneric"] {
            guard generic == .boolValue(true), input.family == 1 else { throw ButtonFittingError.configuration }
        }
        if properties["buttonIOSBarProminent"] == .boolValue(true) {
            guard #available(iOS 26.0, *) else { throw ButtonFittingError.configuration }
            // Content-only custom view; the prominent bar item supplies the fill
            // and native toolbar press interaction. Preserve explicit colours.
            input.iosAppearance = 1
            input.barProminent = true
            input.background = nil
            if !input.resolvedForeground { input.foreground = .white }
            // A template image otherwise inherits the bar's adaptive tint,
            // independently of the prominent label's foreground. Resolve its
            // default separately so explicit text-only colours stay text-only.
            if input.family == 1 && input.iconColor == nil { input.iconColor = .white }
        }
        if input.family == 2 && input.iosAppearance == 1 && !input.iosNativeStyle &&
            !input.usesToolbarContentOnlyIcon {
            // Explicit geometry/palettes and pre-glass runtimes keep the
            // existing plain factory's colour/border semantics. Only eligible
            // contextual content omits the standalone configuration.
            input.iosNativeStyle = true
        }
        if input.family == 1 {
            guard case .intValue(let mapping)? = properties["buttonMappingVersion"], mapping >= 9 else {
                throw ButtonFittingError.configuration
            }
            if input.iosAppearance == 0 { input.iosAppearance = 1 }
            // A plain hosted label uses the adaptive toolbar foreground in
            // every UIKit state. A nil base colour falls back to UIButton's
            // standalone accent when highlighted, even if its resting title
            // inherited the navigation bar's foreground. Explicit colours and
            // appearances keep their own configuration and state resolution.
            if !input.resolvedForeground && properties["buttonIOSBarProminent"] != .boolValue(true) {
                input.foreground = input.iosAppearance == 1 && input.ambientTint == nil ? .label : nil
            }
        }
        return input
    }

    static let barItemProperties: Set<String> = [
        "buttonIconTag", "buttonIconSelector", "buttonIconCodePoint", "buttonIconFontWeight",
        "buttonIconSymbol", "buttonIconSize", "buttonIconMirror", "buttonIconColor", "textColor", "enabled",
        "buttonSelected", "semanticsLabel", "textDirection", "buttonIOSBarSharesBackground",
        "buttonIOSBarProminent", "buttonIOSBarForegroundColor", "nativeTheme", "title"
    ]

    static func barItemConfiguration(_ properties: [String: NativelyValue]) throws -> ButtonConfiguration {
        guard properties.keys.allSatisfy({ barItemProperties.contains($0) }),
              case .intValue(let tag)? = properties["buttonIconTag"], tag == 0 || (2...4).contains(tag),
              case .stringValue(let selector)? = properties["buttonIconSelector"],
              case .intValue(let scalar)? = properties["buttonIconCodePoint"], (0...0x10ffff).contains(scalar),
              case .intValue(let weight)? = properties["buttonIconFontWeight"],
              case .doubleValue(let size)? = properties["buttonIconSize"], size.isFinite, (0...4096).contains(size),
              case .boolValue(let mirror)? = properties["buttonIconMirror"],
              case .boolValue? = properties["enabled"], case .boolValue? = properties["buttonSelected"],
              case .intValue(let direction)? = properties["textDirection"], (0...1).contains(direction)
        else { throw ButtonFittingError.configuration }
        let title: String
        if tag == 0 {
            guard case .stringValue(let text)? = properties["title"],
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  scalar == 0, size == 0, properties["buttonIconSymbol"] == nil,
                  properties["buttonIOSBarForegroundColor"] == nil
            else { throw ButtonFittingError.configuration }
            title = text
        } else {
            guard properties["title"] == nil else { throw ButtonFittingError.configuration }
            title = ""
        }
        var symbol = ""
        if tag >= 3 {
            guard tag != 4 || size == 0, selector.isEmpty, scalar == 0, !mirror, (100...900).contains(weight), weight % 100 == 0,
                  case .stringValue(let name)? = properties["buttonIconSymbol"], !name.isEmpty
            else { throw ButtonFittingError.configuration }
            symbol = name
        } else if !selector.isEmpty || weight != 0 || scalar != 0 || mirror {
            throw ButtonFittingError.configuration
        }
        var input = ButtonConfiguration(title: title, direction: UInt8(direction))
        if case .stringValue(let encoded)? = properties["nativeTheme"] {
            guard let theme = NativelyThemePalette.decode(encoded) else { throw ButtonFittingError.configuration }
            input.nativeTheme = theme
        }
        input.iconSymbol = symbol
        input.iconSymbolWeight = tag >= 3 ? UInt16(weight) : 0
        input.iconTag = UInt8(tag)
        input.iconSelector = selector
        input.iconCodePoint = UInt32(scalar)
        input.iconSize = size
        input.iconMirror = mirror
        if let color = (properties["buttonIconColor"] ?? properties["textColor"])?.uiColor {
            input.iconColor = color
        }
        if case .stringValue(let label)? = properties["semanticsLabel"] { input.semanticsLabel = label }
        if case .boolValue(let selected)? = properties["buttonSelected"] { input.selected = selected }
        var prepared = try prepareButtonContent(input)
        if let value = properties["buttonIOSBarForegroundColor"] {
            guard #available(iOS 26.0, *),
                  properties["buttonIOSBarProminent"] == .boolValue(true),
                  let color = value.uiColor else {
                throw ButtonFittingError.configuration
            }
            // A prominent item's tint controls its fill. Supply authored ink
            // through the symbol image while UIKit keeps the toolbar surface.
            prepared.iconImage = prepared.iconImage?.withTintColor(
                color, renderingMode: .alwaysOriginal
            )
        }
        return prepared
    }

    static func validButtonProperty(_ name: String, _ value: NativelyValue) -> Bool {
        if ["textColor", "buttonIconColor"].contains(name),
           value.colorDescription?.canBeViewTint == false { return false }
        if name == "nativeTheme" {
            if value == .nullValue { return true }
            guard case .stringValue(let encoded) = value else { return false }
            return NativelyThemePalette.decode(encoded) != nil
        }
        if ["Foreground", "Background"].contains(where: { group in
            ["Disabled", "Highlighted", "Selected", "Focused"].contains { name == "buttonIOS\(group)\($0)" }
        }) {
            if case .nullValue = value { return true }
            if value.isColorValue { return true }
            return false
        }
        let known = ["buttonIOSNativeStyle", "buttonIOSAppearance", "buttonIOSCornerStyle", "title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale",
            "buttonIOSControlSize", "buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext", "buttonFontWeight",
            "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness",
            "buttonDensity", "buttonFontSize", "buttonTextScale", "textColor", "enabled",
            "buttonPaddingMode", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom", "buttonVisualInsetX", "buttonVisualInsetY",
            "buttonResolvedForeground", "buttonBackground", "buttonOverlay", "buttonVerticalAlignment", "buttonFocusRequest", "buttonFocusTarget", "buttonCanRequestFocus", "buttonAttributedTitle", "buttonIconTag", "buttonIconSelector", "buttonIconSymbol", "buttonIconCodePoint",
            "buttonIconFontWeight", "buttonIconSize", "buttonIconGap", "buttonIconPlacement", "buttonIconMirror", "buttonIconColor",
            "buttonBorderWidth", "buttonBorderColor", "buttonShape", "buttonCornerRadius", "buttonClip", "buttonSemanticRole", "buttonEnableFeedback", "buttonSelected", "buttonSelectable"]
        guard known.contains(name) else { return false }
        if case .nullValue = value { return true }
        switch name {
        case "title", "semanticsLabel", "buttonFontFamily", "buttonResourceIdentity", "buttonLocale", "buttonIconSelector", "buttonIconSymbol":
            if case .stringValue = value { return true }
        case "buttonIOSAppearance", "buttonIOSCornerStyle", "buttonIOSControlSize", "buttonFamily", "buttonStyle", "buttonMappingVersion", "buttonMetricContext", "buttonFontWeight",
             "buttonFontStyle", "textDirection", "buttonAlignment", "buttonLinePolicy", "buttonBrightness", "buttonPaddingMode", "buttonFocusRequest", "buttonIconTag", "buttonIconCodePoint", "buttonIconFontWeight", "buttonIconPlacement", "buttonShape":
            if case .intValue = value { return true }
        case "buttonDensity", "buttonFontSize", "buttonTextScale", "buttonPaddingLeft", "buttonPaddingTop", "buttonPaddingRight", "buttonPaddingBottom", "buttonVisualInsetX", "buttonVisualInsetY", "buttonVerticalAlignment", "buttonIconSize", "buttonIconGap", "buttonBorderWidth", "buttonCornerRadius":
            if case .doubleValue = value { return true }
        case "textColor", "buttonBackground", "buttonOverlay", "buttonIconColor", "buttonBorderColor": if value.isColorValue { return true }
        case "buttonIOSNativeStyle", "enabled", "buttonResolvedForeground", "buttonFocusTarget", "buttonCanRequestFocus", "buttonIconMirror", "buttonClip", "buttonSemanticRole", "buttonEnableFeedback", "buttonSelected", "buttonSelectable": if case .boolValue = value { return true }
        case "buttonAttributedTitle": if case .attributedText = value { return true }
        default: return false
        }
        return false
    }

    // A preferred-size query does not allocate the outer frame. ADR-0037 E's
    // verified single-line mapping leaves final constraint application to Dart.
    @available(iOS 17.0, *)
    static func fitComposedSymbol(_ stock: UIImage, input: ButtonConfiguration,
        category: UIContentSizeCategory) -> (CGSize, UIImage.SymbolConfiguration?) {
        var reference = input
        reference.iconTag = 4
        reference.iconImage = stock
        let button = makeConfiguredButton(reference)
        button.traitOverrides.preferredContentSizeCategory = category
        button.updateTraitsIfNeeded()
        button.frame.size = button.sizeThatFits(.zero)
        button.setNeedsLayout()
        button.layoutIfNeeded()

        let configuration = button.imageView?.preferredSymbolConfiguration
        if reference.usesToolbarContentOnlyIcon, let image = button.imageView {
            // The legacy system button's image rectangle can differ from the
            // image view's own preferred size after a content-size change.
            return (image.bounds.size, configuration)
        }

        let image = UIImageView(image: stock)
        image.traitOverrides.preferredContentSizeCategory = category
        image.updateTraitsIfNeeded()
        image.preferredSymbolConfiguration = configuration
        return (image.sizeThatFits(.zero), configuration)
    }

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

        let prepared = try prepareButtonContent(input)
        let button = makeConfiguredButton(prepared)
        // The detached fitting control must use the content-size category that
        // already identifies its measurement context. UIKit also uses this trait
        // for native configuration insets and symbol sizing, beyond font points.
        if #available(iOS 17.0, *), let root = NativelyIosHost.shared.rootView {
            button.traitOverrides.preferredContentSizeCategory = root.traitCollection.preferredContentSizeCategory
            button.updateTraitsIfNeeded()
        }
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
        let legibility: Int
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
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let resource =
            "UIKit/\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)/TextButton/system-default/map3/fonts/\(try NativelyTextStyleResolver.bundledFontIdentity())"
        guard density.isFinite, density > 0, !locale.isEmpty,
              locale.utf8.count <= 65535, resource.utf8.count <= 65535 else {
            throw ButtonWireError(code: -19)
        }
        let inputs = ButtonResourceInputs(density: density, locale: locale,
            category: root.traitCollection.preferredContentSizeCategory.rawValue,
            legibility: root.traitCollection.legibilityWeight.rawValue, resource: resource)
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

    // v5 extends the existing record reader; no separate content protocol.
    // v6 (ADR-0038) admits icon tag 3, a system symbol named by the resource field.
    private static func readButtonContent(_ reader: inout ButtonWireReader,
        input: inout ButtonConfiguration, version: UInt32) throws -> Bool {
        let mode = try reader.u8()
        input.iconTag = try reader.u8()
        input.iconPlacement = try reader.u8()
        let mirror = try reader.u8()
        let count = try reader.u16()
        let reserved = try reader.u16()
        input.iconCodePoint = try reader.u32()
        input.iconSize = try reader.double()
        input.iconGap = try reader.double()
        let selectorLength = Int(try reader.u32())
        let faceWeight = try reader.u16()
        let reserved2 = try reader.u16()
        let runsLength = Int(try reader.u32())
        guard selectorLength <= 65535, selectorLength <= reader.bytes.count - reader.offset,
              runsLength <= reader.bytes.count - reader.offset - selectorLength else {
            throw ButtonWireError(code: -5)
        }
        guard let selector = String(data: Data(reader.bytes[reader.offset..<(reader.offset + selectorLength)]), encoding: .utf8) else {
            throw ButtonWireError(code: -16)
        }
        input.iconSelector = selector
        input.iconMirror = mirror == 1
        reader.offset += selectorLength
        let runEnd = reader.offset + runsLength
        var valid = mode <= 1 && input.iconTag <= (version >= 7 ? 4 : version >= 6 ? 3 : 2) && input.iconPlacement <= 1 && mirror <= 1 && reserved == 0 && reserved2 == 0
        let units = Array(input.title.utf16)
        var runs: [NativelyTextRun] = []
        var previous: UInt32 = 0
        for _ in 0..<count {
            let start = try reader.u32(), end = try reader.u32()
            let size = try reader.double(), weight = try reader.u16()
            let style = try reader.u8(), family = try reader.string()
            let splitSurrogate = end > 0 && end < units.count && (0xd800...0xdbff).contains(units[Int(end)-1])
            valid = valid && start == previous && start < end && end <= units.count && !splitSurrogate &&
                size.isFinite && size > 0 && weight >= 100 && weight <= 900 && weight % 100 == 0 && style <= 1
            runs.append(.init(start: start, end: end, fontSize: size, fontWeight: weight,
                fontStyle: style, fontFamily: family.isEmpty ? nil : family))
            previous = end
        }
        guard reader.offset == runEnd else { throw ButtonWireError(code: -15) }
        valid = valid && (mode == 0 ? count == 0 : previous == units.count)
        if mode == 1 { input.attributedTitle = .init(text: input.title, runs: runs) }
        if input.iconTag == 0 {
            valid = valid && selector.isEmpty && faceWeight == 0 && input.iconCodePoint == 0 &&
                input.iconSize == 0 && input.iconGap == 0 && input.iconPlacement == 0 && mirror == 0
        } else {
            valid = valid && input.iconSize.isFinite && input.iconSize >= 0 && input.iconSize <= 4096 &&
                input.iconGap.isFinite && input.iconGap >= 0 && input.iconGap <= 4096
            if input.iconTag == 2 {
                valid = valid && selector.isEmpty && faceWeight == 0 && input.iconCodePoint == 0 && mirror == 0
            } else if input.iconTag >= 3 {
                valid = valid && (input.iconTag != 4 || input.iconSize == 0) && !selector.isEmpty && input.iconCodePoint == 0 && mirror == 0 &&
                    faceWeight >= 100 && faceWeight <= 900 && faceWeight % 100 == 0
                input.iconSelector = ""
                input.iconSymbol = selector
                input.iconSymbolWeight = faceWeight
            } else {
                // ADR-0038: kind 1 (an icon-font glyph) is not rendered on iOS.
                valid = false
            }
        }
        return valid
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
        var glyphOwner: UInt64? = nil
    }

    private struct SymbolFitRecord {
        let serial: UInt64
        let resource: String
        let locale: String
        let density: Double
        let name: String
        let pointSize: Double
        let weight: UInt16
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

    private static func measureProgress(request: UnsafeRawBufferPointer, count: UInt32, version: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>, diagnostic: RecordDiagnostic?) -> Int32 {
        guard count > 0, count <= 4096, request.count <= 16 * 1024 * 1024 else { return -2 }
        do {
            let current = try currentButtonContext()
            var reader = ButtonWireReader(bytes: request, offset: 16)
            var payload = Data()
            for index in 0..<count {
                let start = reader.offset
                let length = Int(try reader.u32())
                guard length >= 88, length <= 1024 * 1024, length <= request.count - start else { return -5 }
                let bounded = UnsafeRawBufferPointer(rebasing: request[start..<(start + length)])
                var r = ButtonWireReader(bytes: bounded, offset: 4)
                guard try r.u16() == 4, try r.u16() == 0, try r.u32() == (version == 22 ? 2 : 1) else { return -103 }
                let serial = try r.u64()
                let resource = try r.string(), locale = try r.string()
                let density = try r.double()
                let brightness = try r.u8(), direction = try r.u8()
                let mode = try r.u8(), reserved = try r.u8(), mask = try r.u32()
                let stroke = try r.double(), gap = try r.double()
                let minW = try r.double(), maxW = try r.double()
                let minH = try r.double(), maxH = try r.double()
                var selectedStyle: UInt8 = 0
                if version == 22 {
                    let variant = try r.u8()
                    selectedStyle = try r.u8()
                    guard variant == 0, (1...2).contains(selectedStyle), try r.u16() == 0 else { return -103 }
                }
                guard r.offset == length else { return -15 }
                guard !resource.isEmpty, !locale.isEmpty, density.isFinite, density > 0,
                    brightness <= 1, direction <= 1, mode == 0, reserved == 0, mask == 0,
                    stroke.bitPattern == 0, gap.bitPattern == 0,
                    validButtonBounds(minW, maxW), validButtonBounds(minH, maxH) else { return -103 }
                guard serial == current.serial, resource == current.resource, locale == current.locale,
                    density == current.density else {
                    diagnostic?(-104, index, 4, "UIKit progress fitting uses a different measurement context than this request.")
                    return -104
                }
                let control = NativelyCircularProgress()
                var properties: [String: NativelyValue] = ["progressMappingVersion": .intValue(version == 22 ? 2 : 1),
                    "progressMetricContextSerial": .intValue(Int64(serial)),
                    "progressBrightness": .intValue(Int64(brightness)), "progressDirection": .intValue(Int64(direction))]
                if selectedStyle != 0 { properties["progressIOSStyle"] = .stringValue(selectedStyle == 1 ? "medium" : "large") }
                try NativelyCircularProgress.validate(properties)
                control.configure(properties)
                let natural = control.sizeThatFits(CGSize(width: maxW == -1 ? .greatestFiniteMagnitude : maxW,
                    height: maxH == -1 ? .greatestFiniteMagnitude : maxH))
                let width = min(maxW == -1 ? .greatestFiniteMagnitude : maxW, max(minW, Double(natural.width)))
                let height = min(maxH == -1 ? .greatestFiniteMagnitude : maxH, max(minH, Double(natural.height)))
                var body = Data()
                appendLE(width.bitPattern, to: &body); appendLE(height.bitPattern, to: &body)
                appendLE(UInt64(0), to: &body); appendLE(UInt64(0), to: &body); appendLE(serial, to: &body)
                payload.append(buttonResponseRecord(kind: 4, status: 0, body: body))
                reader.offset = start + length
            }
            guard reader.offset == request.count else { return -15 }
            var response = Data()
            appendLE(UInt32(0x5254414E), to: &response); appendLE(version, to: &response)
            appendLE(count, to: &response); appendLE(UInt32(payload.count), to: &response)
            response.append(payload)
            guard UInt64(response.count) <= responseCapacity else { return -107 }
            response.copyBytes(to: responseBytes, count: response.count)
            outResponseLen.pointee = UInt64(response.count)
            return 0
        } catch let error as ButtonWireError { return error.code }
        catch { return -105 }
    }

    private static func measureButtons(

        request: UnsafeRawBufferPointer, count: UInt32, version: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>, diagnostic: RecordDiagnostic?
    ) -> Int32 {
        // Complete framing is established before fitting or touching the output.
        guard request.count <= 16 * 1024 * 1024 else { return -2 }
        var ranges: [Range<Int>] = []
        var cursor = 16
        guard UInt64(count) <= UInt64((request.count - 16) / 8) else { return -5 }
        for _ in 0..<count {
            let start = cursor
            guard let length = readUInt32LE(request, at: &cursor), length >= 8, length <= 1024 * 1024,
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
        var symbols: [SymbolFitRecord] = []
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
                    guard count == 1 && version != 26 else { return -103 }
                    let family = try reader.u16()
                    let style = try reader.u16()
                    contextStatus = flags != 0 ? -103 : ((family == 1 && style == 1) || (family == 2 && (1...4).contains(style) && version >= 5) ? 0 : -102)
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
                    var validPadding = true
                    if version >= 4 {
                        let mode = try reader.u8()
                        let paddingReserved = [try reader.u8(), try reader.u8(), try reader.u8()]
                        let values = [try reader.double(), try reader.double(), try reader.double(), try reader.double()]
                        validPadding = mode <= 1 && paddingReserved.allSatisfy { $0 == 0 } &&
                            values.allSatisfy { $0.isFinite && $0 >= 0 && (mode == 1 || $0 == 0) }
                        if mode == 1 && validPadding {
                            padding = UIEdgeInsets(top: values[1], left: values[0], bottom: values[3], right: values[2])
                        }
                    }
                    var configuration = ButtonConfiguration(title: title, fontSize: fontSize, textScale: scale,
                        fontWeight: weight, fontStyle: fontStyle, fontFamily: fontFamily.isEmpty ? nil : fontFamily,
                        direction: direction, alignment: alignment, brightness: brightness, padding: padding)
                    configuration.iosControlSize = version >= 8 ? trailing[0] : 0
                    configuration.iosAppearance = version >= 9 ? trailing[1] : 0
                    configuration.iosCornerStyle = version >= 9 ? trailing[2] : 0
                    let validStyle = version >= 9
                        ? (trailing[1] <= 12 && trailing[2] <= 6 &&
                            (family == 2 || (family == 1 && version >= 11) || (trailing[1] == 0 && trailing[2] == 0)))
                        : (trailing[1] == 0 && trailing[2] == 0)
                    let canonicalSubtree = version != 23 ||
                        (reader.bytes.count - reader.offset >= 56 && reader.bytes[reader.offset..<(reader.offset + 40)].allSatisfy { $0 == 0 })
                    let validContent = try (version < 5 || readButtonContent(&reader, input: &configuration, version: version))
                    var validPreferred = true
                    if version == 23 {
                        let width = try reader.double()
                        let height = try reader.double()
                        validPreferred = family == 2 && title.isEmpty && [width, height].allSatisfy {
                            $0.isFinite && $0 >= 0 && ($0 * density).isFinite && $0 * density <= 0x3fffffff
                        }
                        if validPreferred && width > 0 && height > 0 {
                            configuration.iconImage = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
                                .image { _ in }.withRenderingMode(.alwaysOriginal)
                        }
                    }
                    configuration.family = family
                    configuration.profile = style
                    let glyphOwner = version == 26 ? try reader.u64() : nil
                    let appearanceFlags = version == 26 ? try reader.u32() : 0
                    let validGlyph = glyphOwner == nil ||
                        (family == 2 && configuration.iconTag == 4 && configuration.attributedTitle == nil &&
                            glyphOwner! <= UInt64(Int64.max) && appearanceFlags <= 7 &&
                            (glyphOwner! != 0 || appearanceFlags & 2 == 0))
                    if let glyphOwner {
                        configuration.hosted = glyphOwner != 0
                        configuration.iosNativeStyle = appearanceFlags & 1 != 0
                        if appearanceFlags & 4 != 0 { configuration.borderWidthSpecified = true }
                        if appearanceFlags & 2 != 0 {
                            configuration.iosAppearance = 1
                            configuration.barProminent = true
                        }
                        if configuration.hosted && configuration.iosAppearance == 1 &&
                            !configuration.usesToolbarContentOnlyIcon {
                            configuration.iosNativeStyle = true
                        }
                    }
                    let valid = validGlyph && canonicalSubtree && validPreferred && validContent && validPadding && flags == 0 && reserved == 0 && (version >= 8 ? (trailing[0] <= 4 && (trailing[0] == 0 || family == 2 || (family == 1 && version >= 11)) && validStyle) : trailing.allSatisfy { $0 == 0 }) &&
                        fontSize.isFinite && fontSize > 0 && scale.isFinite && scale > 0 &&
                        (fontSize * scale).isFinite && weight >= 100 && weight <= 900 && weight % 100 == 0 &&
                        fontStyle <= 1 && direction <= 1 && alignment <= 3 && linePolicy == 0 && brightness <= 1 &&
                        !title.contains("\n") && !title.contains("\r") &&
                        !resource.isEmpty && !locale.isEmpty && density.isFinite && density > 0 &&
                        serial > 0 && serial <= UInt64(Int64.max) &&
                        validButtonBounds(minWidth, maxWidth) && validButtonBounds(minHeight, maxHeight)
                    let profile = ((family == 1 && (style == 1 || ((2...5).contains(style) && version >= 11))) ||
                        (family == 2 && (1...4).contains(style) && version >= 5 && title.isEmpty)) && mapping == ((version == 23 || version == 26) ? 9 : version - 2)
                    let status: Int32 = !profile ? -102 : (valid ? 0 : -103)
                    fits.append(ButtonFitRecord(serial: serial, resource: resource, locale: locale, density: density,
                        configuration: configuration,
                        minWidth: minWidth, maxWidth: maxWidth, minHeight: minHeight, maxHeight: maxHeight, status: status, glyphOwner: glyphOwner))
                } else if currentKind == 2 && version >= 6 && version != 26 {
                    let mapping = try reader.u32()
                    let serial = try reader.u64()
                    let resource = try reader.string()
                    let locale = try reader.string()
                    let density = try reader.double()
                    let name = try reader.string()
                    let pointSize = try reader.double()
                    let weight = try reader.u16()
                    let reserved = try reader.u16()
                    let valid = flags == 0 && reserved == 0 && !name.isEmpty &&
                        !resource.isEmpty && !locale.isEmpty && density.isFinite && density > 0 &&
                        serial > 0 && serial <= UInt64(Int64.max) &&
                        pointSize.isFinite && pointSize > 0 && pointSize <= 4096 &&
                        weight >= 100 && weight <= 900 && weight % 100 == 0
                    let status: Int32 = mapping != version - 2 ? -102 : (valid ? 0 : -103)
                    symbols.append(SymbolFitRecord(serial: serial, resource: resource, locale: locale,
                        density: density, name: name, pointSize: pointSize, weight: weight, status: status))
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
            if let kind, kind != 1 && !(kind == 2 && version >= 6) {
                if contextStatus != 0 {
                    for _ in 0..<count {
                        payload.append(buttonResponseRecord(kind: kind, status: contextStatus))
                    }
                } else {
                    let context = try currentButtonContext()
                    var body = Data()
                    appendLE(UInt32(1), to: &body)
                    appendLE(version - 2, to: &body)
                    appendLE(context.serial, to: &body)
                    appendLE(context.density.bitPattern, to: &body)
                    appendString(context.locale, to: &body)
                    appendString(context.resource, to: &body)
                    if version >= 10 {
                        let os = ProcessInfo.processInfo.operatingSystemVersion
                        appendLE(UInt32(os.majorVersion), to: &body)
                        appendLE(UInt32(os.minorVersion), to: &body)
                        appendLE(UInt32(os.patchVersion), to: &body)
                    }
                    payload.append(buttonResponseRecord(kind: 0, status: 0, body: body))
                }
            } else if kind == 1 {
                let context = try currentButtonContext()
                for (index, fit) in fits.enumerated() {
                    var status = fit.status
                    var body = Data()
                    if status == 0 && (fit.serial != context.serial || fit.resource != context.resource ||
                        fit.locale != context.locale || fit.density != context.density) {
                        status = -104
                        diagnostic?(status, UInt32(index), 1, "UIKit button fitting uses a different measurement context than this request.")
                    }
                    if status == 0 {
                        do {
                            let size: CGSize
                            if let owner = fit.glyphOwner {
                                guard #available(iOS 17.0, *) else {
                                    diagnostic?(-105, UInt32(index), 1, "Composed system-symbol fitting requires iOS 17 or newer.")
                                    throw ButtonFittingError.configuration
                                }
                                guard let category = NativelyIosHost.shared.composedGlyphCategory(owner) else {
                                    diagnostic?(-105, UInt32(index), 1, owner == 0
                                        ? "The UIKit root view did not provide a content-size category for symbol fitting."
                                        : "The hosted UIKit control did not provide a content-size category for symbol fitting.")
                                    throw ButtonFittingError.configuration
                                }
                                let input = fit.configuration
                                let stock = try NativelyTextStyleResolver.systemSymbol(
                                    name: input.iconSymbol, size: nil, weight: input.iconSymbolWeight)
                                size = fitComposedSymbol(stock, input: input, category: category).0
                                guard size.width.isFinite && size.width > 0 && size.height.isFinite && size.height > 0 else {
                                    throw ButtonFittingError.result
                                }
                            } else {
                                size = try fitButton(fit.configuration, minWidth: fit.minWidth, maxWidth: fit.maxWidth,
                                    minHeight: fit.minHeight, maxHeight: fit.maxHeight)
                            }
                            appendLE(Double(size.width).bitPattern, to: &body)
                            appendLE(Double(size.height).bitPattern, to: &body)
                            appendLE(UInt64(0), to: &body) // No baseline; seven reserved bytes.
                            appendLE(UInt64(0), to: &body) // Baseline value.
                            appendLE(context.serial, to: &body)
                        } catch ButtonFittingError.result {
                            status = -106
                            diagnostic?(status, UInt32(index), 1, "UIKit returned invalid dimensions for the configured button.")
                        } catch let error as NativelyTextStyleResolver.UnavailableSymbol {
                            status = -105
                            diagnostic?(status, UInt32(index), 1, symbolRejectionReason(error))
                        }
                        catch { status = -105 }
                    }
                    payload.append(buttonResponseRecord(kind: 1, status: status, body: body))
                }
            }
            if kind == 2 && version >= 6 {
                let context = try currentButtonContext()
                for (index, symbol) in symbols.enumerated() {
                    var status = symbol.status
                    var body = Data()
                    if status == 0 && (symbol.serial != context.serial || symbol.resource != context.resource ||
                        symbol.locale != context.locale || symbol.density != context.density) {
                        status = -104
                        diagnostic?(status, UInt32(index), 2, "UIKit symbol fitting uses a different measurement context than this request.")
                    }
                    if status == 0 {
                        do {
                            let image = try NativelyTextStyleResolver.systemSymbol(name: symbol.name,
                                size: symbol.pointSize, weight: symbol.weight)
                            let size = image.size
                            guard size.width.isFinite && size.height.isFinite && size.width >= 0 && size.height >= 0
                                else { throw ButtonFittingError.result }
                            appendLE(Double(size.width).bitPattern, to: &body)
                            appendLE(Double(size.height).bitPattern, to: &body)
                            appendLE(UInt64(0), to: &body)
                            appendLE(UInt64(0), to: &body)
                            appendLE(context.serial, to: &body)
                        } catch ButtonFittingError.result {
                            status = -106
                            diagnostic?(status, UInt32(index), 2, "UIKit returned invalid dimensions for the requested SF Symbol.")
                        } catch let error as NativelyTextStyleResolver.UnavailableSymbol {
                            status = -105
                            diagnostic?(status, UInt32(index), 2, symbolRejectionReason(error))
                        }
                        catch { status = -105 }
                    }
                    payload.append(buttonResponseRecord(kind: 2, status: status, body: body))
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

    private static func symbolRejectionReason(_ error: NativelyTextStyleResolver.UnavailableSymbol) -> String {
        if let version = error.introducedIn {
            return "The requested SF Symbol requires iOS \(version)."
        }
        return "UIKit could not resolve the requested SF Symbol."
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
    #if canImport(UIKit)
    // An unmounted collection can retain self-sizing results from the
    // previous content size category. Reuse it within the metric context.
    private static var listTileFitter: (serial: UInt64, view: NativelyStandaloneListTile)?

    private static func measureListTiles(
        _ request: UnsafeRawBufferPointer, count: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>
    ) -> Int32 {
        let resultLength = 16 + 32 * Int(count)
        guard (1...4096).contains(count), responseCapacity >= UInt64(resultLength) else { return -2 }
        guard let root = NativelyIosHost.shared.rootView,
              let context = try? currentButtonContext() else { return -19 }
        let tile: NativelyStandaloneListTile
        if let cached = listTileFitter, cached.serial == context.serial {
            tile = cached.view
        } else {
            tile = NativelyStandaloneListTile()
            listTileFitter = (context.serial, tile)
        }
        var offset = 16
        var results = [(Double, Double)]()
        results.reserveCapacity(Int(count))
        for index in 1...count {
            let start = offset
            guard let size = readUInt32LE(request, at: &offset), (33...32800).contains(size),
                  Int(size) <= request.count - start,
                  readUInt32LE(request, at: &offset) == index else { return -5 }
            guard readUInt64LE(request, at: &offset) == context.serial,
                  let width = readDoubleLE(request, at: &offset), (0...65535).contains(width),
                  let maxHeight = readDoubleLE(request, at: &offset),
                  maxHeight == -1 || (0...65535).contains(maxHeight) else { return -15 }
            let end = start + Int(size)
            guard let descriptor = String(bytes: request[offset..<end], encoding: .utf8) else { return -16 }
            guard let row = NativelyGroupedListConfiguration.decodeStandalone(descriptor) else { return -15 }
            offset = end

            var fitted: CGFloat = 0
            root.traitCollection.performAsCurrent {
                tile.configure(row)
                fitted = tile.fit(width: width, maxHeight: maxHeight == -1 ? nil : maxHeight,
                    traits: root.traitCollection)
            }
            guard fitted.isFinite, fitted >= 0 else { return -106 }
            results.append((width, Double(fitted)))
        }
        guard offset == request.count else { return -2 }

        let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: resultLength)
        offset = 0
        writeUInt32LE(0x5254414e, to: response, at: &offset)
        writeUInt32LE(30, to: response, at: &offset)
        writeUInt32LE(count, to: response, at: &offset)
        writeUInt32LE(32 * count, to: response, at: &offset)
        for (index, size) in results.enumerated() {
            writeUInt32LE(UInt32(index + 1), to: response, at: &offset)
            writeUInt32LE(0, to: response, at: &offset)
            writeUInt32LE(UInt32(truncatingIfNeeded: context.serial), to: response, at: &offset)
            writeUInt32LE(UInt32(context.serial >> 32), to: response, at: &offset)
            writeDoubleLE(size.0, to: response, at: &offset)
            writeDoubleLE(size.1, to: response, at: &offset)
        }
        outResponseLen.pointee = UInt64(resultLength)
        return 0
    }
    #endif

    public static func measureBatch(
        requestBytes: UnsafePointer<UInt8>,
        requestLen: UInt64,
        responseBytes: UnsafeMutablePointer<UInt8>,
        responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>
    ) -> Int32 {
        return measureBatch(requestBytes: requestBytes, requestLen: requestLen, responseBytes: responseBytes,
            responseCapacity: responseCapacity, outResponseLen: outResponseLen, diagnostic: nil)
    }

    fileprivate static func measureBatch(
        requestBytes: UnsafePointer<UInt8>,
        requestLen: UInt64,
        responseBytes: UnsafeMutablePointer<UInt8>,
        responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>,
        diagnostic: RecordDiagnostic?
    ) -> Int32 {
        outResponseLen.pointee = 0
        guard requestLen <= UInt64(Int.max), responseCapacity <= UInt64(Int.max) else { return -2 }
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return -14 // NATIVELY_ERROR_THREAD_VIOLATION
        }
        let scoped = NativelyIosHost.shared.admitsStandaloneAccessoryMeasurement
        if scoped != nil && isMeasuring { return -14 }
        measurementDepth += 1
        defer { measurementDepth -= 1 }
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
        if let admitted = scoped,
           !admitted || version != 25 || count != 1 {
            return -4 // Only detached ordinary text fits the active scope.
        }
        if version == 31 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureSwitches(reqBuffer, count: count, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        if version == 32 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureSliders(reqBuffer, count: count, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        if version == 33 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureLinearProgress(reqBuffer, count: count, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        if version == 34 {
            guard requestLen == 16 + UInt64(payloadLen), requestLen <= 16 * 1024 * 1024 else { return -2 }
            return measureSegmentedButtons(reqBuffer, count: count, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        if version == 30 {
            guard requestLen == 16 + UInt64(payloadLen), payloadLen <= 16 * 1024 * 1024 - 16 else { return -2 }
            return measureListTiles(reqBuffer, count: count, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen)
        }
        if version == 27 {
            guard count == 1, payloadLen > 16, UInt64(payloadLen) <= 16 * 1024 * 1024 - 16,
                  requestLen == 16 + UInt64(payloadLen), responseCapacity >= 24 else { return -2 }
            guard let width = readDoubleLE(reqBuffer, at: &inOffset), width.isFinite, width > 0,
                  let heightLimit = readDoubleLE(reqBuffer, at: &inOffset),
                  heightLimit == -1 || (heightLimit.isFinite && heightLimit >= 0),
                  let config = String(bytes: reqBuffer[inOffset...], encoding: .utf8),
                  let model = NativelyNavigationBarView.Configuration.decode(config) else { return -15 }
            let bar = NativelyNavigationBarView(frame: .zero)
            bar.configure(model)
            let height = Double(bar.sizeThatFits(CGSize(width: width, height: heightLimit == -1 ? .greatestFiniteMagnitude : heightLimit)).height)
            guard height.isFinite, height >= 0 else { return -106 }
            let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: 24)
            var offset = 0
            writeUInt32LE(0x5254414e, to: response, at: &offset)
            writeUInt32LE(version, to: response, at: &offset)
            writeUInt32LE(1, to: response, at: &offset)
            writeUInt32LE(8, to: response, at: &offset)
            writeDoubleLE(height, to: response, at: &offset)
            outResponseLen.pointee = 24
            return 0
        }
        if version == 20 || version == 22 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureProgress(request: reqBuffer, count: count, version: version, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen, diagnostic: diagnostic)
        }
        if (3...contentButtonMeasurementABIVersion).contains(version) || version == 23 || version == 26 {
            guard requestLen == 16 + UInt64(payloadLen) else { return -2 }
            return measureButtons(request: reqBuffer, count: count, version: version, responseBytes: responseBytes,
                responseCapacity: responseCapacity, outResponseLen: outResponseLen, diagnostic: diagnostic)
        }
        #endif
        #if canImport(UIKit)
        let isParagraph = version == 24
        let isTextOptions = version == 25
        #else
        let isParagraph = false
        let isTextOptions = false
        #endif
        let isTypedText = isParagraph || isTextOptions
        if version != 1 && version != 2 && !isTypedText {
            return -4 // NATIVELY_ERROR_UNSUPPORTED_VERSION
        }
        if requestLen != 16 + UInt64(payloadLen) {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        if isTypedText && (count == 0 || count > 4096 || payloadLen > 16 * 1024 * 1024 - 16) { return -2 }
        let resultLength: UInt32 = isParagraph ? 84 : isTextOptions ? 40 : 28
        let requiredResponseCapacity = 16 + UInt64(count) * UInt64(resultLength)
        if responseCapacity < requiredResponseCapacity {
            return -2 // NATIVELY_ERROR_INVALID_LENGTH
        }

        var outOffset = 16
        let respBuffer = UnsafeMutableRawBufferPointer(start: responseBytes, count: Int(responseCapacity))

        for _ in 0..<count {
            var paragraphEnd = 0
            var embeddedEnd = 0
            if isTypedText {
                let suffixLength: UInt32 = isTextOptions ? 28 : 20
                let start = inOffset
                guard let length = readUInt32LE(reqBuffer, at: &inOffset),
                      let kind = readUInt16LE(reqBuffer, at: &inOffset),
                      let flags = readUInt16LE(reqBuffer, at: &inOffset),
                      let embedded = readUInt32LE(reqBuffer, at: &inOffset),
                      kind == (isTextOptions ? 6 : 5), flags == 0, length >= suffixLength,
                      Int(length) <= reqBuffer.count - start,
                      embedded == length - suffixLength else { return -12 }
                paragraphEnd = start + Int(length)
                embeddedEnd = inOffset + Int(embedded)
            }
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
                  let maxHeight = readDoubleLE(reqBuffer, at: &inOffset), // Dart applies ordinary text height constraints.
                  let maxLines = readInt32LE(reqBuffer, at: &inOffset),
                  let textScaleFactor = readDoubleLE(reqBuffer, at: &inOffset) else {
                return -5
            }
            guard maxLines == -1 || maxLines > 0 else {
                return -12 // NATIVELY_ERROR_INVALID_PROPERTY_TYPE
            }

            let effectiveScale = (textScaleFactor > 0.0) ? textScaleFactor : 1.0
            let effectiveSize = (fontSize > 0.0 || (isTextOptions && fontSize == 0) ? fontSize : 14.0) * effectiveScale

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
                    guard spanFontSize.isFinite, isTextOptions ? spanFontSize >= 0 : spanFontSize > 0 else {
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

            var paragraphAlignment: Int32 = -1
            var paragraphDirection: Int32 = 1
            var paragraphSoftWrap = true
            var paragraphOverflow: UInt32 = 0
            if isTypedText {
                guard inOffset == embeddedEnd,
                      let alignment = readInt32LE(reqBuffer, at: &inOffset),
                      let direction = readInt32LE(reqBuffer, at: &inOffset),
                      (-1...2).contains(alignment), (0...1).contains(direction),
                      maxWidth.isFinite, (isTextOptions ? maxWidth >= 0 || maxWidth == -1 : maxWidth >= 0),
                      maxHeight == -1, (isTextOptions || maxLines == -1),
                      fontSize.isFinite, (isTextOptions ? fontSize >= 0 : fontSize > 0),
                      textScaleFactor.isFinite, textScaleFactor > 0,
                      (fontWeight == 0 || (100...900).contains(fontWeight)),
                      fontStyle <= 1, (isTextOptions || spans.isEmpty) else { return -12 }
                if isTextOptions {
                    guard let wrap = readUInt32LE(reqBuffer, at: &inOffset),
                          let overflow = readUInt32LE(reqBuffer, at: &inOffset),
                          wrap <= 1, overflow <= 3 else { return -12 }
                    paragraphSoftWrap = wrap == 1
                    paragraphOverflow = overflow
                }
                guard inOffset == paragraphEnd else { return -12 }
                paragraphAlignment = alignment
                paragraphDirection = direction
            }

            let measuredWidth: Double
            let measuredHeight: Double
            let baseline: Double

            #if canImport(UIKit)
            let baseFont = NativelyTextStyleResolver.resolveFont(
                fontFamily: family.isEmpty ? nil : family,
                fontSize: effectiveSize,
                fontWeight: fontWeight,
                fontStyle: fontStyle,
                allowZeroSize: isTextOptions
            )
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.lineBreakMode = .byWordWrapping
            if isTypedText {
                paragraphStyle.alignment = paragraphAlignment == 0 ? .left : paragraphAlignment == 1 ? .right : paragraphAlignment == 2 ? .center : .natural
                paragraphStyle.baseWritingDirection = paragraphDirection == 0 ? .rightToLeft : .leftToRight
            }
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
                let spanEffectiveSize = (span.fontSize > 0.0 || isTextOptions ? span.fontSize : effectiveSize)
                let font = NativelyTextStyleResolver.resolveFont(
                    fontFamily: span.fontFamily ?? (family.isEmpty ? nil : family),
                    fontSize: spanEffectiveSize,
                    fontWeight: span.fontWeight,
                    fontStyle: span.fontStyle,
                    allowZeroSize: isTextOptions
                )
                attrStr.addAttribute(.font, value: font, range: range)
            }
            if isTextOptions {
                let result = measureReadOnlyParagraph(
                    attrStr, font: baseFont, width: maxWidth < 0 ? .greatestFiniteMagnitude : CGFloat(maxWidth),
                    direction: paragraphDirection, softWrap: paragraphSoftWrap,
                    maxLines: max(0, Int(maxLines)), textOptions: true, overflow: Int(paragraphOverflow)
                )
                writeUInt32LE(40, to: respBuffer, at: &outOffset)
                writeUInt32LE(6, to: respBuffer, at: &outOffset)
                writeInt32LE(0, to: respBuffer, at: &outOffset)
                for value in result.values.prefix(3) { writeDoubleLE(Double(value), to: respBuffer, at: &outOffset) }
                writeInt32LE(0, to: respBuffer, at: &outOffset)
                continue
            }
            if isParagraph {
                let result = measureReadOnlyParagraph(attrStr, font: baseFont, width: CGFloat(maxWidth), direction: paragraphDirection)
                writeUInt32LE(84, to: respBuffer, at: &outOffset)
                writeUInt32LE(5, to: respBuffer, at: &outOffset)
                writeInt32LE(0, to: respBuffer, at: &outOffset)
                for value in result.values { writeDoubleLE(Double(value), to: respBuffer, at: &outOffset) }
                writeInt32LE(result.direction, to: respBuffer, at: &outOffset)
                writeUInt32LE(0, to: respBuffer, at: &outOffset)
                continue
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

        if isTypedText && inOffset != reqBuffer.count { return -2 }

        // Write 16-byte response header:
        // magic: uint32 = 0x5254414E ('NATR')
        // version: uint32 = request version
        // count: uint32
        // payloadLen: uint32 = count * 28
        var headerOffset = 0
        writeUInt32LE(0x5254414E, to: respBuffer, at: &headerOffset)
        writeUInt32LE(version, to: respBuffer, at: &headerOffset)
        writeUInt32LE(count, to: respBuffer, at: &headerOffset)
        writeUInt32LE(count * resultLength, to: respBuffer, at: &headerOffset)

        outResponseLen.pointee = requiredResponseCapacity
        return 0 // NATIVELY_OK
    }

    #if canImport(UIKit)
    /// Measurement twin of the existing passive UITextView display owner.
    /// Line positions describe the requested allocation; width is its natural fit.
    static func measureReadOnlyParagraph(_ text: NSAttributedString, font: UIFont,
                                        width: CGFloat, direction: Int32, softWrap: Bool = true,
                                        maxLines: Int = 0, textOptions: Bool = false, overflow: Int = 0) -> (values: [CGFloat], direction: Int32) {
        if textOptions {
            // Ordinary Text paints with NativelyParagraph's label (ADR-0050);
            // measure with the same label configuration.
            let label = paragraphMeasurementLabel
            label.attributedText = nil
            label.textAlignment = .natural
            label.font = font
            label.attributedText = text
            let result = NativelyParagraph.configure(label, width: width, softWrap: softWrap,
                overflow: overflow, maxLines: maxLines, direction: direction)
            return ([result.width, result.height, result.baseline, 0, 0, 0, 0, 0], direction == 0 ? -1 : 1)
        }
        let view = readOnlyMeasurementView(textOptions: textOptions, width: width)
        view.font = font
        view.attributedText = text
        let fit = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        view.frame.size = CGSize(width: width, height: fit.height)
        let manager = view.layoutManager
        manager.ensureLayout(for: view.textContainer)

        var naturalWidth: CGFloat = 0
        var firstBaseline: CGFloat?
        var final = CGRect.zero
        var finalBaseline: CGFloat = 0
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: view.textContainer)) {
            fragment, used, _, range, _ in
            naturalWidth = max(naturalWidth, used.width)
            let baseline = fragment.minY + manager.location(forGlyphAt: range.location).y
            firstBaseline = firstBaseline ?? baseline
            final = used
            finalBaseline = baseline
        }
        // A native extra fragment represents empty text or a trailing newline.
        // Do not borrow the preceding glyph line's occupied interval.
        if manager.extraLineFragmentTextContainer != nil {
            final = manager.extraLineFragmentUsedRect
            finalBaseline = final.minY + font.ascender
            firstBaseline = firstBaseline ?? finalBaseline
        }
        let height = textOptions ? ceil(final.maxY) : max(fit.height, final.maxY)
        let resolved = view.baseWritingDirection(for: view.endOfDocument, in: .backward)
        return ([min(width, ceil(naturalWidth)), height, firstBaseline ?? 0,
                 final.minX, final.maxX, final.minY, final.maxY, finalBaseline],
                resolved == .rightToLeft ? -1 : resolved == .leftToRight ? 1 : direction == 0 ? -1 : 1)
    }

    /// Reused for every Text paragraph measurement (main thread, synchronous).
    /// Each use replaces its text, font, alignment and line options.
    private static let paragraphMeasurementLabel: NativelyParagraphLabel = {
        let label = NativelyParagraphLabel()
        NativelyParagraph.prepare(label)
        return label
    }()

    /// Measurement runs on the main thread and is synchronous, so one passive
    /// UITextView per path is reused instead of constructing a TextKit stack
    /// for every paragraph (the dominant cost while lazily scrolling many
    /// rows). Each use restores every input the path reads, so results do not
    /// depend on the previous paragraph.
    private static var measurementViews: [Bool: (view: UITextView, container: (
        widthTracks: Bool, heightTracks: Bool, maxLines: Int, lineBreak: NSLineBreakMode))] = [:]
    private static var measurementTypingAttributes: [Bool: [NSAttributedString.Key: Any]] = [:]

    private static func readOnlyMeasurementView(textOptions: Bool, width: CGFloat) -> UITextView {
        let entry: (view: UITextView, container: (
            widthTracks: Bool, heightTracks: Bool, maxLines: Int, lineBreak: NSLineBreakMode))
        if let cached = measurementViews[textOptions] {
            entry = cached
        } else {
            let view = UITextView(frame: .zero, textContainer: nil)
            view.isEditable = false
            view.isSelectable = false
            view.isScrollEnabled = false
            view.textContainerInset = .zero
            view.textContainer.lineFragmentPadding = 0
            let container = view.textContainer
            entry = (view, (container.widthTracksTextView, container.heightTracksTextView,
                            container.maximumNumberOfLines, container.lineBreakMode))
            measurementViews[textOptions] = entry
            measurementTypingAttributes[textOptions] = view.typingAttributes
        }

        let view = entry.view
        view.attributedText = nil
        view.textAlignment = .natural
        // Typing attributes outlive the text. UIKit positions the blank final
        // line (empty text, trailing newline) with them, so a previous
        // paragraph's alignment or direction must not carry over.
        view.typingAttributes = measurementTypingAttributes[textOptions] ?? [:]
        view.textContainer.widthTracksTextView = entry.container.widthTracks
        view.textContainer.heightTracksTextView = entry.container.heightTracks
        view.textContainer.maximumNumberOfLines = entry.container.maxLines
        view.textContainer.lineBreakMode = entry.container.lineBreak
        view.frame = CGRect(x: 0, y: 0, width: width, height: 0)
        if entry.container.widthTracks {
            view.textContainer.size = CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        }
        return view
    }
    #endif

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

    #if canImport(UIKit)
    private static func measureSegmentedButtons(_ bytes: UnsafeRawBufferPointer, count: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>) -> Int32 {
        guard (1...4096).contains(count) else { return -2 }
        let responseSize = 16 + Int(count) * 28
        guard responseCapacity >= UInt64(responseSize) else { return -107 }
        guard let root = NativelyIosHost.shared.rootView,
              let context = try? currentButtonContext() else { return -19 }

        var offset = 16
        var requests: [[String]] = []
        for _ in 0..<count {
            let start = offset
            guard let length = readUInt32LE(bytes, at: &offset), (17...32784).contains(length),
                  start + Int(length) <= bytes.count, readUInt32LE(bytes, at: &offset) == 10 else { return -103 }
            guard readUInt64LE(bytes, at: &offset) == context.serial else { return -104 }
            let end = start + Int(length)
            guard let titles = (try? JSONSerialization.jsonObject(with: Data(bytes[offset..<end]))) as? [String],
                  !titles.isEmpty, titles.allSatisfy(NativelySegmentedButton.validTitle) else { return -103 }
            requests.append(titles)
            offset = end
        }
        guard offset == bytes.count else { return -2 }

        var sizes: [CGSize] = []
        root.traitCollection.performAsCurrent {
            sizes = requests.map { UISegmentedControl(items: $0).sizeThatFits(.zero) }
        }
        guard sizes.allSatisfy({ $0.width.isFinite && $0.height.isFinite && $0.width > 0 && $0.height > 0 }) else {
            return -106
        }

        let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: responseSize)
        offset = 0
        writeUInt32LE(0x5254414e, to: response, at: &offset)
        writeUInt32LE(34, to: response, at: &offset)
        writeUInt32LE(count, to: response, at: &offset)
        writeUInt32LE(count * 28, to: response, at: &offset)
        for size in sizes {
            writeDoubleLE(Double(size.width), to: response, at: &offset)
            writeDoubleLE(Double(size.height), to: response, at: &offset)
            writeDoubleLE(-1, to: response, at: &offset)
            writeInt32LE(0, to: response, at: &offset)
        }
        outResponseLen.pointee = UInt64(responseSize)
        return 0
    }

    private static func measureLinearProgress(_ bytes: UnsafeRawBufferPointer, count: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>) -> Int32 {
        guard (1...4096).contains(count), bytes.count == 16 + Int(count) * 32 else { return -2 }
        let length = 16 + Int(count) * 28
        guard responseCapacity >= UInt64(length) else { return -107 }
        guard let root = NativelyIosHost.shared.rootView,
              let context = try? currentButtonContext() else { return -19 }

        var requests: [(width: Double, indeterminate: Bool)] = []
        var offset = 16
        for _ in 0..<count {
            guard readUInt32LE(bytes, at: &offset) == 32,
                  readUInt32LE(bytes, at: &offset) == 9 else { return -103 }
            guard readUInt64LE(bytes, at: &offset) == context.serial else { return -104 }
            guard let width = readDoubleLE(bytes, at: &offset), width.isFinite,
                  width > 0, width <= Double(Int32.max),
                  let mode = readUInt64LE(bytes, at: &offset), mode <= 1 else { return -103 }
            requests.append((width, mode == 1))
        }

        var barSize = CGSize.zero
        var spinnerSize = CGSize.zero
        root.traitCollection.performAsCurrent {
            barSize = UIProgressView(progressViewStyle: .default).intrinsicContentSize
            spinnerSize = UIActivityIndicatorView(style: .medium).intrinsicContentSize
        }
        for request in requests {
            let height = request.indeterminate ? spinnerSize.height : barSize.height
            guard height.isFinite && height > 0 else { return -106 }
            if request.indeterminate && request.width < spinnerSize.width { return -106 }
        }

        let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: length)
        offset = 0
        writeUInt32LE(0x5254414e, to: response, at: &offset)
        writeUInt32LE(33, to: response, at: &offset)
        writeUInt32LE(count, to: response, at: &offset)
        writeUInt32LE(count * 28, to: response, at: &offset)
        for request in requests {
            let height = request.indeterminate ? spinnerSize.height : barSize.height
            writeDoubleLE(request.width, to: response, at: &offset)
            writeDoubleLE(Double(height), to: response, at: &offset)
            writeDoubleLE(-1, to: response, at: &offset)
            writeInt32LE(0, to: response, at: &offset)
        }
        outResponseLen.pointee = UInt64(length)
        return 0
    }

    private static func measureSliders(_ bytes: UnsafeRawBufferPointer, count: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>) -> Int32 {
        guard (1...4096).contains(count), bytes.count == 16 + Int(count) * 24 else { return -2 }
        let length = 16 + Int(count) * 28
        guard responseCapacity >= UInt64(length) else { return -107 }
        guard let root = NativelyIosHost.shared.rootView,
              let context = try? currentButtonContext() else { return -19 }

        var widths: [Double] = []
        var offset = 16
        for _ in 0..<count {
            guard readUInt32LE(bytes, at: &offset) == 24,
                  readUInt32LE(bytes, at: &offset) == 8 else { return -103 }
            guard readUInt64LE(bytes, at: &offset) == context.serial else { return -104 }
            guard let width = readDoubleLE(bytes, at: &offset), width.isFinite,
                  width > 0, width <= Double(Int32.max) else { return -103 }
            widths.append(width)
        }
        var fittedHeight: CGFloat?
        root.traitCollection.performAsCurrent {
            let control = NativelySlider(frame: .zero)
            control.semanticContentAttribute = .forceLeftToRight
            let height = control.intrinsicContentSize.height
            guard height.isFinite && height > 0 else { return }
            for width in widths {
                let bounds = CGRect(x: 0, y: 0, width: width, height: height)
                control.bounds = bounds
                let track = control.trackRect(forBounds: bounds)
                let first = control.thumbRect(forBounds: bounds, trackRect: track, value: 0)
                let last = control.thumbRect(forBounds: bounds, trackRect: track, value: 1)
                guard track.width > 0, last.midX > first.midX else { return }
            }
            fittedHeight = height
        }
        guard let height = fittedHeight else { return -106 }

        let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: length)
        offset = 0
        writeUInt32LE(0x5254414e, to: response, at: &offset)
        writeUInt32LE(32, to: response, at: &offset)
        writeUInt32LE(count, to: response, at: &offset)
        writeUInt32LE(count * 28, to: response, at: &offset)
        for width in widths {
            writeDoubleLE(width, to: response, at: &offset)
            writeDoubleLE(Double(height), to: response, at: &offset)
            writeDoubleLE(-1, to: response, at: &offset)
            writeInt32LE(0, to: response, at: &offset)
        }
        outResponseLen.pointee = UInt64(length)
        return 0
    }

    private static func measureSwitches(_ bytes: UnsafeRawBufferPointer, count: UInt32,
        responseBytes: UnsafeMutablePointer<UInt8>, responseCapacity: UInt64,
        outResponseLen: UnsafeMutablePointer<UInt64>) -> Int32 {
        guard (1...4096).contains(count), bytes.count == 16 + Int(count) * 16 else { return -2 }
        let length = 16 + Int(count) * 28
        guard responseCapacity >= UInt64(length) else { return -107 }
        guard let root = NativelyIosHost.shared.rootView,
              let context = try? currentButtonContext() else { return -19 }

        var offset = 16
        for _ in 0..<count {
            guard readUInt32LE(bytes, at: &offset) == 16,
                  readUInt32LE(bytes, at: &offset) == 7 else { return -103 }
            guard readUInt64LE(bytes, at: &offset) == context.serial else { return -104 }
        }
        var natural = CGSize.zero
        root.traitCollection.performAsCurrent {
            natural = UISwitch(frame: .zero).intrinsicContentSize
        }
        guard natural.width.isFinite, natural.width > 0,
              natural.height.isFinite, natural.height > 0 else { return -106 }

        let response = UnsafeMutableRawBufferPointer(start: responseBytes, count: length)
        offset = 0
        writeUInt32LE(0x5254414e, to: response, at: &offset)
        writeUInt32LE(31, to: response, at: &offset)
        writeUInt32LE(count, to: response, at: &offset)
        writeUInt32LE(count * 28, to: response, at: &offset)
        for _ in 0..<count {
            writeDoubleLE(Double(natural.width), to: response, at: &offset)
            writeDoubleLE(Double(natural.height), to: response, at: &offset)
            writeDoubleLE(-1, to: response, at: &offset)
            writeInt32LE(0, to: response, at: &offset)
        }
        outResponseLen.pointee = UInt64(length)
        return 0
    }

    #endif

    private static func writeInt32LE(_ value: Int32, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        writeUInt32LE(UInt32(bitPattern: value), to: b, at: &o)
    }

    private static func writeDoubleLE(_ value: Double, to b: UnsafeMutableRawBufferPointer, at o: inout Int) {
        var le = value.bitPattern.littleEndian
        withUnsafeBytes(of: &le) { b[o..<(o + 8)].copyBytes(from: $0) }
        o += 8
    }
}

@_cdecl("natively_ios_switch_abi_version")
public func natively_ios_switch_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_slider_abi_version")
public func natively_ios_slider_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_linear_progress_abi_version")
public func natively_ios_linear_progress_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_segmented_button_abi_version")
public func natively_ios_segmented_button_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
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

@_cdecl("natively_ios_measure_text_with_diagnostics_v1")
public func natively_ios_measure_text_with_diagnostics_v1(
    _ requestBytes: UnsafePointer<UInt8>?,
    _ requestLen: UInt64,
    _ responseBytes: UnsafeMutablePointer<UInt8>?,
    _ responseCapacity: UInt64,
    _ outResponseLen: UnsafeMutablePointer<UInt64>?,
    _ diagnosticBytes: UnsafeMutablePointer<UInt8>?,
    _ diagnosticCapacity: UInt64,
    _ outDiagnosticLength: UnsafeMutablePointer<UInt64>?
) -> Int32 {
    outResponseLen?.pointee = 0
    outDiagnosticLength?.pointee = 0
    guard let requestBytes, let responseBytes, let outResponseLen else { return -1 }
    let diagnostic: NativelyMeasurementHost.RecordDiagnostic?
    if let diagnosticBytes, let outDiagnosticLength, diagnosticCapacity > 16 {
        diagnostic = { status, index, kind, reason in
            guard outDiagnosticLength.pointee == 0, !reason.isEmpty else { return }
            let text = Data(reason.utf8)
            let length = 16 + text.count
            guard length <= Int(min(diagnosticCapacity, 256)) else { return }
            var wire = Data()
            func append<T: FixedWidthInteger>(_ number: T) {
                var value = number.littleEndian
                withUnsafeBytes(of: &value) { wire.append(contentsOf: $0) }
            }
            append(status)
            append(index ?? UInt32.max)
            append(kind ?? UInt16.max)
            append(UInt16(0))
            append(UInt32(text.count))
            wire.append(text)
            wire.copyBytes(to: diagnosticBytes, count: wire.count)
            outDiagnosticLength.pointee = UInt64(wire.count)
        }
    } else {
        diagnostic = nil
    }
    return NativelyMeasurementHost.measureBatch(
        requestBytes: requestBytes, requestLen: requestLen, responseBytes: responseBytes,
        responseCapacity: responseCapacity, outResponseLen: outResponseLen, diagnostic: diagnostic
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

/// Optional native title/image fitting. Older hosts remain discoverable as v3/v4.
@_cdecl("natively_ios_content_button_measurement_abi_version")
public func natively_ios_content_button_measurement_abi_version() -> UInt32 {
    NativelyMeasurementHost.contentButtonMeasurementABIVersion
}

@_cdecl("natively_ios_app_bar_button_abi_version")
public func natively_ios_app_bar_button_abi_version() -> UInt32 {
    if #available(iOS 17.4, *) { return 5 }
    if #available(iOS 16.0, *) { return 3 }
    return 0
}

@_cdecl("natively_ios_native_theme_abi_version")
public func natively_ios_native_theme_abi_version() -> UInt32 { 1 }

@_cdecl("natively_ios_label_button_variants_abi_version")
public func natively_ios_label_button_variants_abi_version() -> UInt32 { 1 }

// Protocol compatibility is available even where the OS subtitle is a no-op.
@_cdecl("natively_ios_app_bar_content_abi_version")
public func natively_ios_app_bar_content_abi_version() -> UInt32 {
    if #available(iOS 16.0, *) { return 5 }
    return 2
}

@_cdecl("natively_ios_app_bar_paint_version")
public func natively_ios_app_bar_paint_version() -> UInt32 { 1 }

@_cdecl("natively_ios_app_bar_search_entry_version")
public func natively_ios_app_bar_search_entry_version() -> UInt32 { 1 }

@_cdecl("natively_ios_platform_sheet_options_version")
public func natively_ios_platform_sheet_options_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 16.0, *) { return 2 }
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_navigation_bar_options_version")
public func natively_ios_navigation_bar_options_version() -> UInt32 {
    #if canImport(UIKit)
    let majorVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    if majorVersion >= 27, UIDevice.current.userInterfaceIdiom == .pad { return 16 }
    if supportsLegacyStandaloneAccessoryUnderlap(majorVersion: majorVersion) { return 13 }
    #endif
    return 12
}

@_cdecl("natively_ios_detached_search_version")
public func natively_ios_detached_search_version() -> UInt32 { 1 }

@_cdecl("natively_ios_standalone_persistent_search_version")
public func natively_ios_standalone_persistent_search_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_navigation_bar_appearance_version")
public func natively_ios_navigation_bar_appearance_version() -> UInt32 {
    #if canImport(UIKit)
    return ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 18 ? 1 : 0
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_navigation_bar_badge_appearance_version")
public func natively_ios_navigation_bar_badge_appearance_version() -> UInt32 { 1 }

@_cdecl("natively_ios_app_bar_search_placement_version")
public func natively_ios_app_bar_search_placement_version() -> UInt32 { 1 }
@_cdecl("natively_ios_app_bar_search_abi_version")
public func natively_ios_app_bar_search_abi_version() -> UInt32 { 1 }
@_cdecl("natively_ios_app_bar_search_results_lifecycle_version")
public func natively_ios_app_bar_search_results_lifecycle_version() -> UInt32 { 1 }

@_cdecl("natively_search_results_release_publication_capability")
public func nativelySearchResultsReleasePublicationCapability() -> UInt32 { 1 }

// Independent property capability; measurement envelope versions are unchanged.
@_cdecl("natively_ios_scroll_keyboard_dismissal_version")
public func natively_ios_scroll_keyboard_dismissal_version() -> UInt32 { 1 }

@_cdecl("natively_ios_scroll_paging_version")
public func natively_ios_scroll_paging_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_list_section_heading_version")
public func natively_ios_list_section_heading_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_search_scroll_policy_abi_version")
public func natively_ios_search_scroll_policy_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_content_inset_adjustment_abi_version")
public func natively_ios_content_inset_adjustment_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_ordinary_scroll_indicator_abi_version")
public func natively_ios_ordinary_scroll_indicator_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_grouped_list_scroll_indicator_abi_version")
public func natively_ios_grouped_list_scroll_indicator_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_grouped_list_app_bar_abi_version")
public func natively_ios_grouped_list_app_bar_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_list_tile_version")
public func natively_ios_list_tile_version() -> UInt32 {
    #if canImport(UIKit)
    return 11
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_app_bar_subtree_abi_version")
public func natively_ios_app_bar_subtree_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 17.0, *) { return 3 }
    return 2
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_circular_progress_abi_version")
public func natively_ios_circular_progress_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 2
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_passive_app_bar_actions_abi_version")
public func natively_ios_passive_app_bar_actions_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_app_bar_menu_abi_version")
public func natively_ios_app_bar_menu_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return NativelyMeasurementHost.menuVersion(forIOS: ProcessInfo.processInfo.operatingSystemVersion)
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_paragraph_metrics_version")
public func natively_ios_paragraph_metrics_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_text_paragraph_options_version")
public func natively_ios_text_paragraph_options_version() -> UInt32 {
    #if canImport(UIKit)
    return 2
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_navigation_artwork_version")
public func natively_ios_navigation_artwork_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_glass_version")
public func natively_ios_glass_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 2 }
    #endif
    return 0
}

@_cdecl("natively_ios_glass_fallback_version")
public func natively_ios_glass_fallback_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 0 }
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_glass_morph_version")
public func natively_ios_glass_morph_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 26.0, *) { return 1 }
    #endif
    return 0
}

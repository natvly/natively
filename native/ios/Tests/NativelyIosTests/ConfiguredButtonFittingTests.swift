import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class ConfiguredButtonFittingTests: XCTestCase {
    func testIconExplicitImageColorSurvivesGlassAndClearsOnRetainedControl() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        let image = try XCTUnwrap(UIImage(systemName: "plus"))

        for profile: UInt16 in [1, 2, 3, 4] {
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2,
                profile: profile, iconTag: 4, iconImage: image)
            let button = NativelyMeasurementHost.makeConfiguredButton(input)
            let identity = ObjectIdentifier(button)
            button.menu = UIMenu(children: [UIAction(title: "Current") { _ in }])

            for color: UIColor? in [.red, .blue, nil] {
                input.iconColor = color
                let template = NativelyMeasurementHost.makeConfiguredButton(input)
                NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input,
                    foregroundChanged: true, iconChanged: true)
                var reference: UIButton.Configuration = profile == 2 ? .prominentGlass() : .glass()
                reference.image = color.map { image.withTintColor($0, renderingMode: .alwaysOriginal) } ?? image
                reference.baseForegroundColor = color

                XCTAssertEqual(button.configuration?.image?.renderingMode, reference.image?.renderingMode,
                    "Explicit image color must survive the glass factory, not only reach baseForegroundColor")
                XCTAssertEqual(button.configuration?.baseForegroundColor, reference.baseForegroundColor)
                XCTAssertEqual(ObjectIdentifier(button), identity)
                XCTAssertEqual(button.menu?.children.first?.title, "Current")
            }

            input.foregroundStates = ["Disabled": .systemPink]
            let template = NativelyMeasurementHost.makeConfiguredButton(input)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
            button.isEnabled = false
            button.configurationUpdateHandler?(button)
            XCTAssertEqual(button.configuration?.image?.renderingMode, .alwaysOriginal)
            XCTAssertEqual(button.configuration?.baseForegroundColor, .systemPink)
        }
    }

    func testImplicitTonalAppBarUsesNativeContentFittingAndPreservesExplicitFactories() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Contextual glass requires iOS 26") }
        let image = try XCTUnwrap(UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(weight: .regular)))
        let reference = UIButton(type: .system)
        reference.setImage(image, for: .normal)
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2,
            profile: 3, hosted: true, iconTag: 4, iconImage: image)
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let identity = ObjectIdentifier(button)
        XCTAssertTrue(input.usesToolbarContentOnlyIcon, "Implicit tonal toolbar content must not acquire standalone glass insets")
        XCTAssertNil(button.configuration)
        XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)
        button.menu = UIMenu(children: [UIAction(title: "Current") { _ in }])
        for explicit in [true, false] {
            input.iosAppearance = explicit ? 9 : 0
            input.iosNativeStyle = explicit
            let template = NativelyMeasurementHost.makeConfiguredButton(input)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
            XCTAssertEqual(ObjectIdentifier(button), identity)
            XCTAssertEqual(button.menu?.children.first?.title, "Current")
            XCTAssertEqual(button.configuration != nil, explicit)
        }
        input.padding = UIEdgeInsets(top: 3, left: 7, bottom: 5, right: 11)
        XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration)
        input.padding = nil
        input.foregroundStates = ["Highlighted": UIColor.red]
        XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration)
        input.foregroundStates = [:]
        input.hosted = false
        XCTAssertFalse(input.usesToolbarContentOnlyIcon)
        XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration,
            "Body tonal buttons retain their standalone factory")
    }


    func testSemanticBarWirePreservesExplicitConfigurationFallback() throws {
        let host = NativelyIosHost.shared
        let oldRoot = host.rootView
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        host.rootView = window.rootViewController!.view
        defer { host.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()
        var properties: [String: NativelyValue] = [
            "title": .stringValue(""), "enabled": .boolValue(true),
            "buttonFamily": .intValue(2), "buttonStyle": .intValue(3),
            "buttonHostedControl": .intValue(1), "buttonIOSAppearance": .intValue(1),
            "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
            "buttonMetricContext": .intValue(Int64(context.serial)),
            "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
            "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
            "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
            "textDirection": .intValue(1), "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
            "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
            "buttonIconTag": .intValue(4), "buttonIconSymbol": .stringValue("ellipsis"),
            "buttonIconSelector": .stringValue(""), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(0),
            "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
            "buttonIconMirror": .boolValue(false), "buttonSelected": .boolValue(false)
        ]
        for edge in ["Left", "Top", "Right", "Bottom"] { properties["buttonPadding" + edge] = .doubleValue(0) }
        let contextual = try NativelyMeasurementHost.hostedButtonConfiguration(properties)
        if #available(iOS 26.0, *) { XCTAssertTrue(contextual.usesToolbarContentOnlyIcon) }
        else { XCTAssertTrue(contextual.iosNativeStyle) }

        properties["buttonBackground"] = .colorValue(0xffffcc00)
        properties["buttonIOSForegroundHighlighted"] = .colorValue(0xffff0000)
        let styled = try NativelyMeasurementHost.hostedButtonConfiguration(properties)
        XCTAssertTrue(styled.iosNativeStyle, "Keep configured colour semantics when contextual fitting is ineligible")
        let button = NativelyMeasurementHost.makeConfiguredButton(styled)
        XCTAssertEqual(button.configuration?.baseBackgroundColor, styled.background)
        XCTAssertNotNil(button.configurationUpdateHandler)
        properties.removeValue(forKey: "buttonBackground")
        properties.removeValue(forKey: "buttonIOSForegroundHighlighted")
        let cleared = try NativelyMeasurementHost.hostedButtonConfiguration(properties)
        if #available(iOS 26.0, *) { XCTAssertTrue(cleared.usesToolbarContentOnlyIcon) }
    }

    func testSemanticBarIconsKeepContextualFittingAcrossProfilesAndClearing() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native toolbar glass requires iOS 26") }
        let image = try XCTUnwrap(UIImage(systemName: "ellipsis"))
        let reference = UIButton(type: .system)
        reference.setImage(image, for: .normal)
        let button = UIButton(type: .system)
        let identity = ObjectIdentifier(button)
        button.menu = UIMenu(children: [UIAction(title: "Current action") { _ in }])

        for profile: UInt16 in [1, 2, 3, 4] {
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2,
                profile: profile, hosted: true, iconTag: 4, iosAppearance: 1,
                iconImage: image)
            for prominent in [false, true] {
                input.barProminent = prominent
                for explicitFactory in [false, true, false] {
                    input.iosNativeStyle = explicitFactory
                    let template = NativelyMeasurementHost.makeConfiguredButton(input)
                    NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
                    XCTAssertEqual(ObjectIdentifier(button), identity)
                    XCTAssertEqual(button.menu?.children.first?.title, "Current action")
                    if explicitFactory && (!prominent || profile > 2) {
                        XCTAssertNotNil(button.configuration, "Existing configured content remains configured")
                    } else {
                        XCTAssertNil(button.configuration, "Semantic bar content must not acquire standalone insets")
                        XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)
                    }
                }
            }
            input.barProminent = false
            input.iosNativeStyle = false
            input.padding = UIEdgeInsets(top: 3, left: 7, bottom: 5, right: 11)
            XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration,
                "Explicit geometry retains its configuration")
            input.padding = nil
            input.hosted = false
            XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration,
                "Body and standalone buttons do not inherit AppBar fitting")
        }
    }

    func testHostedDefaultIconsUseToolbarContentAndRetainExplicitConfiguration() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native toolbar glass requires iOS 26") }
        let image = try XCTUnwrap(UIImage(systemName: "ellipsis"))
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2,
            hosted: true, iconTag: 4, iconImage: image)
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let identity = ObjectIdentifier(button)
        let menu = UIMenu(children: [UIAction(title: "Profile") { _ in }])
        button.menu = menu

        // The independent content-only reference leaves fitting and the surface
        // to the toolbar, rather than selecting standalone glass factory insets.
        let reference = UIButton(type: .system)
        reference.setImage(image, for: .normal)
        reference.tintColor = .label
        XCTAssertNil(button.configuration)
        XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)

        for (appearance, prominent, foreground) in [
            (UInt8(9), false, UIColor.red as UIColor?),
            (UInt8(1), false, nil),
            (UInt8(0), false, UIColor.red),
            (UInt8(1), true, UIColor.white),
            (UInt8(0), false, nil)
        ] {
            input.iosAppearance = appearance
            input.iosNativeStyle = appearance != 0 && !prominent
            input.barProminent = prominent
            input.foreground = foreground
            input.background = appearance == 9 ? .yellow : nil
            let template = NativelyMeasurementHost.makeConfiguredButton(input)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
            XCTAssertEqual(ObjectIdentifier(button), identity)
            XCTAssertEqual(button.menu?.children.first?.title, "Profile")
            if input.iosNativeStyle {
                XCTAssertNotNil(button.configuration, "Explicit factories remain explicit")
                XCTAssertEqual(button.configuration?.baseForegroundColor, foreground)
                XCTAssertEqual(button.configuration?.baseBackgroundColor, input.background)
            } else {
                XCTAssertNil(button.configuration, "Clearing restores toolbar-owned fitting")
                XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)
                XCTAssertEqual(button.tintColor, foreground ?? .label)
                if prominent {
                    XCTAssertEqual(button.image(for: .normal)?.renderingMode, .alwaysOriginal,
                        "Keep the existing prominent glyph contrast correction")
                }
            }
        }

        input.foregroundStates = ["Highlighted": .yellow]
        let styled = NativelyMeasurementHost.makeConfiguredButton(input)
        XCTAssertNotNil(styled.configuration, "Explicit palettes retain their native owner")
        XCTAssertNotNil(styled.configurationUpdateHandler)
        input.foregroundStates = [:]
        input.padding = UIEdgeInsets(top: 3, left: 7, bottom: 5, right: 11)
        XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration)
        input.padding = nil
        input.hosted = false
        XCTAssertNotNil(NativelyMeasurementHost.makeConfiguredButton(input).configuration,
            "Standalone IconButtons retain their native glass default")
    }

    func testV9StyleWireMatchesUIKitAndRejectsInvalidSelectors() throws {
        let host = NativelyIosHost.shared
        let oldRoot = host.rootView
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        host.rootView = window.rootViewController!.view
        defer { host.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()
        func request(appearance: UInt8, corner: UInt8, version: UInt8 = 9) -> [UInt8] {
            var body: [UInt8] = []
            func number<T: FixedWidthInteger>(_ value: T) {
                var little = value.littleEndian
                withUnsafeBytes(of: &little) { body.append(contentsOf: $0) }
            }
            func string(_ value: String) { number(UInt16(value.utf8.count)); body.append(contentsOf: value.utf8) }
            number(UInt32((version == 23 ? 192 : 176) + context.resource.utf8.count + context.locale.utf8.count))
            number(UInt16(1)); number(UInt16(0)); number(UInt16(2)); number(UInt16(1))
            number(UInt32(version == 23 ? 9 : version - 2)); number(context.serial)
            string(context.resource); string(context.locale); number(context.density.bitPattern)
            string(""); string(""); number(Double(14).bitPattern)
            number(UInt16(400)); body.append(contentsOf: [0,1,0,0,0,0])
            for value: Double in [1,0,-1,0,-1] { number(value.bitPattern) }
            body.append(contentsOf: [1,4,appearance,corner])
            body.append(contentsOf: [UInt8](repeating: 0, count: 36 + 40))
            if version == 23 { number(Double(32).bitPattern); number(Double(24).bitPattern) }
            var result: [UInt8] = [0x4e,0x41,0x54,0x4d,version,0,0,0,1,0,0,0]
            var length = UInt32(body.count).littleEndian
            withUnsafeBytes(of: &length) { result.append(contentsOf: $0) }
            return result + body
        }
        // E2 field table is assembled here independently of the Dart encoder.
        let composed = exchange(request(appearance: 3, corner: 6, version: 23), capacity: 68)
        XCTAssertEqual(composed.0, 0)
        XCTAssertEqual(read32(composed.2, at: 24), 0)
        let composedReference = UIButton(type: .system)
        var composedConfiguration = UIButton.Configuration.tinted()
        composedConfiguration.buttonSize = .large
        composedConfiguration.cornerStyle = .capsule
        composedConfiguration.image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 24)).image { _ in }
        composedReference.configuration = composedConfiguration
        let composedSize = composedReference.sizeThatFits(.zero)
        XCTAssertEqual(Double(bitPattern: read64(composed.2, at: 28)), composedSize.width)
        XCTAssertEqual(Double(bitPattern: read64(composed.2, at: 36)), composedSize.height)
        var noncanonical = request(appearance: 3, corner: 6, version: 23)
        noncanonical[noncanonical.count - 56] = 1
        let invalidComposed = exchange(noncanonical, capacity: 68)
        XCTAssertEqual(invalidComposed.0, 0)
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(invalidComposed.2, at: 24))), -103)

        let advertised = UInt8(natively_ios_content_button_measurement_abi_version())
        let current = exchange(request(appearance: 3, corner: 6, version: advertised), capacity: 68)
        XCTAssertEqual(current.0, 0)
        XCTAssertEqual(read32(current.2, at: 24), 0)
        XCTAssertGreaterThan(Double(bitPattern: read64(current.2, at: 28)), 0)
        var unsupportedMapping = request(appearance: 3, corner: 6, version: advertised)
        unsupportedMapping[28] = advertised - 1
        let rejectedMapping = exchange(unsupportedMapping, capacity: 68)
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(rejectedMapping.2, at: 24))), -102)
        let unsupportedWire = exchange(request(appearance: 3, corner: 6, version: advertised + 1), capacity: 68)
        XCTAssertEqual(unsupportedWire.0, -4)
        XCTAssertEqual(unsupportedWire.1, 0)

        let result = exchange(request(appearance: 3, corner: 6), capacity: 68)
        XCTAssertEqual(result.0, 0)
        XCTAssertEqual(read32(result.2, at: 24), 0)
        let reference = UIButton(type: .system)
        var configuration = UIButton.Configuration.tinted()
        configuration.buttonSize = .large
        configuration.cornerStyle = .capsule
        reference.configuration = configuration
        let size = reference.sizeThatFits(.zero)
        XCTAssertEqual(Double(bitPattern: read64(result.2, at: 28)), size.width)
        XCTAssertEqual(Double(bitPattern: read64(result.2, at: 36)), size.height)
        for malformed in [request(appearance: 13, corner: 0), request(appearance: 0, corner: 7),
                          request(appearance: 1, corner: 0, version: 8)] {
            let failure = exchange(malformed, capacity: 68)
            XCTAssertEqual(failure.0, 0)
            XCTAssertEqual(Int32(bitPattern: UInt32(read32(failure.2, at: 24))), -103)
        }
    }

    func testSystemBackgroundDefaultsAndForegroundOnlyRenderedParity() throws {
        for brightness: UInt8 in [1, 0] {
            for (name, input) in [
                ("default", NativelyMeasurementHost.ButtonConfiguration(title: "Continue", brightness: brightness)),
                ("foreground", .init(title: "Continue", brightness: brightness, foreground: .systemBlue)),
                ("font-padding", .init(title: "Continue", fontSize: 18, brightness: brightness,
                    padding: UIEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)))
            ] {
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                let reference = appearanceReference(input)
                XCTAssertEqual(
                    button.backgroundColor,
                    reference.backgroundColor, name)
                try assertRenderedParity(button, reference, name: "\(name)-\(brightness)")
                button.configurationUpdateHandler = nil
            }
        }
    }

    func testConfiguredForegroundDoesNotRetintTheFactoryBackground() throws {
        let palette = NativelyThemePalette(brightness: 1, accent: 0xff1859ae, roles: nil, surface: nil)
        let accent = NativelyTextStyleResolver.resolveColor(UInt32(0xff1859ae))

        for (profile, factory) in [(UInt16(2), UIButton.Configuration.filled()), (3, .tinted())] {
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "Continue", profile: profile)
            input.nativeTheme = palette
            let button = NativelyMeasurementHost.makeConfiguredButton(input)
            let identity = ObjectIdentifier(button)

            for (state, brightness, foreground) in [
                ("light", UInt8(1), UIColor.systemRed as UIColor?),
                ("dark", 0, UIColor.systemOrange),
                ("clear", 0, nil),
            ] {
                input.brightness = brightness
                input.foreground = foreground
                let updated = NativelyMeasurementHost.makeConfiguredButton(input)
                let reference = UIButton(type: .system)
                reference.tintColor = accent
                reference.overrideUserInterfaceStyle = brightness == 0 ? .dark : .light
                var appearance = factory
                appearance.title = "Continue"
                appearance.baseForegroundColor = foreground
                appearance.titleTextAttributesTransformer = .init { attributes in
                    var attributes = attributes
                    attributes.font = .systemFont(ofSize: 14)
                    return attributes
                }
                reference.configuration = appearance

                NativelyMeasurementHost.applyConfiguredButton(button, template: updated, input: input)
                XCTAssertEqual(ObjectIdentifier(button), identity)
                XCTAssertEqual(button.tintColor, accent, "\(profile) \(state) retains the inherited fill tint")
                try assertRenderedParity(button, reference, name: "foreground-\(profile)-\(state)", saveCapture: false)
            }
        }
    }

    func testRetainedBackgroundReplacementClearingAndExplicitTransparency() throws {
        let button = NativelyMeasurementHost.makeConfiguredButton(.init(title: "Continue"))
        let identity = ObjectIdentifier(button)
        for (name, background, overlay) in [
            ("red-fill", UIColor.red as UIColor?, nil as UIColor?),
            ("green-fill", UIColor.green, nil),
            ("cleared-fill", nil, nil),
            ("explicit-transparent", UIColor.clear, nil),
            ("overlay-only", nil, UIColor.red.withAlphaComponent(0.5)),
            ("removed-overlay", nil, nil)
        ] {
            let input = NativelyMeasurementHost.ButtonConfiguration(title: "Continue",
                background: background, overlay: overlay)
            let template = NativelyMeasurementHost.makeConfiguredButton(input)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
            let reference = appearanceReference(input)
            XCTAssertEqual(ObjectIdentifier(button), identity)
            XCTAssertEqual(
                button.backgroundColor,
                reference.backgroundColor, name)
            try assertRenderedParity(button, reference, name: name)
            template.configurationUpdateHandler = nil
        }
        button.configurationUpdateHandler = nil
    }

    func testRetainedSystemStateAndHeldStyleRenderedParity() throws {
        let button = NativelyMeasurementHost.makeConfiguredButton(.init(title: "Continue"))
        let identity = ObjectIdentifier(button)
        for brightness: UInt8 in [1, 0] {
            for (name, enabled, highlighted, size, foreground) in [
                ("normal", true, false, 18.0, UIColor.systemBlue),
                ("pressed", true, true, 18.0, UIColor.systemBlue),
                ("held-style", true, true, 22.0, UIColor.systemBlue),
                ("cancelled", true, false, 22.0, UIColor.systemBlue),
                ("disabled", false, false, 22.0, UIColor.systemGray),
                ("reenabled", true, false, 22.0, UIColor.systemBlue)
            ] {
                button.isHighlighted = highlighted
                let input = NativelyMeasurementHost.ButtonConfiguration(title: "Continue",
                    fontSize: size, brightness: brightness, foreground: foreground,
                    padding: UIEdgeInsets(top: 12, left: 20, bottom: 12, right: 20),
                    resolvedForeground: true)
                let template = NativelyMeasurementHost.makeConfiguredButton(input)
                template.isEnabled = enabled
                NativelyMeasurementHost.configureButton(template, input: input)
                NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
                let reference = appearanceReference(input, enabled: enabled)
                reference.isHighlighted = highlighted
                XCTAssertEqual(ObjectIdentifier(button), identity)
                XCTAssertEqual(button.isHighlighted, highlighted, "Retained updates preserve contact")
                XCTAssertEqual(button.isEnabled, enabled)
                try assertRenderedParity(button, reference, name: "\(name)-\(brightness)")
                XCTAssertEqual(button.titleLabel?.textColor, reference.titleLabel?.textColor)
                XCTAssertEqual(button.canBecomeFocused, reference.canBecomeFocused)
                template.configurationUpdateHandler = nil
            }
        }
        button.configurationUpdateHandler = nil
    }

    // Independent legacy system reference. No configuration, factory or shared
    // font resolver supplies the expected native appearance or preferred size.
    private func appearanceReference(_ input: NativelyMeasurementHost.ButtonConfiguration,
        enabled: Bool = true) -> UIButton {
        let reference = referenceButton(size: input.fontSize * input.textScale, dark: input.brightness == 0)
        reference.setTitleColor(input.foreground, for: .normal)
        reference.setTitleColor(
            input.resolvedForeground ? input.foreground : nil, for: .disabled)
        reference.contentEdgeInsets = input.padding ?? .zero
        reference.backgroundColor = input.overlay ?? input.background
        reference.isEnabled = enabled
        return reference
    }

    private func assertRenderedParity(_ button: UIButton, _ reference: UIButton, name: String,
                                      saveCapture: Bool = true) throws {
        let directory = URL(fileURLWithPath: "/tmp/natively-system-fade-20261012/rendered")
        if saveCapture {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 240, height: 90))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.frame = window.bounds
        defer { window.isHidden = true }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        for (surface, backing) in [("white", UIColor.white), ("nonwhite", UIColor(red: 0.3, green: 0.5, blue: 0.4, alpha: 1))] {
            controller.view.backgroundColor = backing
            var pixels: [Data] = []
            for (role, control) in [("candidate", button), ("reference", reference)] {
                controller.view.addSubview(control)
                control.frame = CGRect(x: 20, y: 15, width: 200, height: 60)
                control.setNeedsLayout()
                controller.view.layoutIfNeeded()
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
                let image = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { context in
                    controller.view.layer.render(in: context.cgContext)
                }
                if saveCapture {
                    try XCTUnwrap(image.pngData()).write(to: directory.appendingPathComponent("\(name)-\(surface)-\(role).png"))
                }
                let data = try XCTUnwrap(image.cgImage?.dataProvider?.data) as Data
                XCTAssertGreaterThan(Set(data).count, 4, "The capture must contain rendered content")
                pixels.append(data)
                XCTAssertEqual(control.bounds, CGRect(x: 0, y: 0, width: 200, height: 60))
                control.removeFromSuperview()
            }
            XCTAssertEqual(pixels[0].count, pixels[1].count)
            let differences = zip(pixels[0], pixels[1]).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
            print("BUTTON_RENDER \(name) surface=\(surface) differentChannels=\(differences)")
            XCTAssertEqual(
                differences, 0,
                "Rendered \(name) on \(surface) must match independent default system UIKit")
        }
    }

    func testTaggedButtonWireContextFittingAndClosedFailures() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let oldRoot = NativelyIosHost.shared.rootView
        NativelyIosHost.shared.rootView = controller.view
        defer { NativelyIosHost.shared.rootView = oldRoot; window.isHidden = true }
        let count = NativelyIosHost.shared.registry.count
        let subviews = controller.view.subviews.count
        let context = try NativelyMeasurementHost.currentButtonContext()
        XCTAssertEqual(natively_ios_measurement_abi_version(), 3)
        let contextRequest: [UInt8] = [0x4e,0x41,0x54,0x4d,3,0,0,0,1,0,0,0,12,0,0,0,
            12,0,0,0,0,0,0,0,1,0,1,0]
        let queried = exchange(contextRequest, capacity: 131126)
        XCTAssertEqual(queried.status, 0)
        XCTAssertEqual(read64(queried.bytes, at: 36), context.serial)
        XCTAssertEqual(Double(bitPattern: read64(queried.bytes, at: 44)), context.density)
        XCTAssertEqual(queried.length, UInt64(56 + context.locale.utf8.count + context.resource.utf8.count))

        var numericQuery = contextRequest
        numericQuery[4] = 10
        let numeric = exchange(numericQuery, capacity: 131138)
        XCTAssertEqual(numeric.status, 0)
        XCTAssertEqual(numeric.length, queried.length + 12)
        XCTAssertEqual(read32(numeric.bytes, at: 32), 8)
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let offset = Int(numeric.length) - 12
        XCTAssertEqual(read32(numeric.bytes, at: offset), UInt64(os.majorVersion))
        XCTAssertEqual(read32(numeric.bytes, at: offset + 4), UInt64(os.minorVersion))
        XCTAssertEqual(read32(numeric.bytes, at: offset + 8), UInt64(os.patchVersion))

        let request = buttonRequest(context: context)
        let fitted = exchange(request, capacity: 68)
        let reference = referenceButton(size: 14)
        let preferred = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        XCTAssertEqual(fitted.status, 0)
        XCTAssertEqual(fitted.length, 68)
        XCTAssertEqual(Double(bitPattern: read64(fitted.bytes, at: 28)), Double(preferred.width), accuracy: 0.001)
        XCTAssertEqual(Double(bitPattern: read64(fitted.bytes, at: 36)), Double(preferred.height), accuracy: 0.001)
        XCTAssertEqual(read64(fitted.bytes, at: 60), context.serial)
        XCTAssertEqual(read64(fitted.bytes, at: 44), 0)
        XCTAssertEqual(read64(fitted.bytes, at: 52), 0)
        XCTAssertEqual(NativelyIosHost.shared.registry.count, count)
        XCTAssertEqual(controller.view.subviews.count, subviews)

        var invalidSerial = request
        for index in 32..<40 { invalidSerial[index] = 0 }
        let rejected = exchange(invalidSerial, capacity: 68)
        XCTAssertEqual(rejected.status, 0)
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(rejected.bytes, at: 24))), -103)
        let changed = try NativelyMeasurementHost.currentButtonContext()
        XCTAssertEqual(changed, context)
        NativelyMeasurementHost.invalidateButtonContext()
        let renewed = try NativelyMeasurementHost.currentButtonContext()
        XCTAssertGreaterThan(renewed.serial, context.serial)
        let oldStamp = exchange(request, capacity: 68)
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(oldStamp.bytes, at: 24))), -104)

        let capacity = exchange(buttonRequest(context: renewed), capacity: 67)
        XCTAssertEqual(capacity.status, -107)
        XCTAssertEqual(capacity.length, 0)
        let truncated = exchange(Array(request.dropLast()), capacity: 68)
        XCTAssertEqual(truncated.status, -2)
        XCTAssertEqual(truncated.length, 0)
        var invalidFont = buttonRequest(context: renewed)
        let fontOffset = 16 + 40 + renewed.resource.utf8.count + renewed.locale.utf8.count + 8
        invalidFont.replaceSubrange(fontOffset..<(fontOffset + 8), with: [0,0,0,0,0,0,0xf8,0x7f])
        let invalid = exchange(invalidFont, capacity: 68)
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(invalid.bytes, at: 24))), -103)
        let empty: [UInt8] = [0x4e,0x41,0x54,0x4d,3,0,0,0,0,0,0,0,0,0,0,0]
        XCTAssertEqual(exchange(empty, capacity: 16).length, 16)
    }

    func testNativeTitleV5IndependentExtensionAndClosedFailures() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let oldRoot = NativelyIosHost.shared.rootView
        NativelyIosHost.shared.rootView = controller.view
        defer { NativelyIosHost.shared.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()
        var request = buttonRequest(context: context, version: 4)
        // Independent little-endian v5 extension: rich Continue, transparent
        // 24-point image, 8-point gap, trailing placement, one bold 18-point run.
        let extensionHex = "0102010001000000000000000000000000003840000000000000204000000000000000001500000000000000080000000000000000003240bc02000000"
        let bytes = stride(from: 0, to: extensionHex.count, by: 2).map { offset -> UInt8 in
            let start = extensionHex.index(extensionHex.startIndex, offsetBy: offset)
            return UInt8(extensionHex[start..<extensionHex.index(start, offsetBy: 2)], radix: 16)!
        }
        request.append(contentsOf: bytes)
        request[4] = 5
        request[28] = 3
        for (offset, value) in [(12, request.count - 16), (16, request.count - 16)] {
            for index in 0..<4 { request[offset + index] = UInt8(truncatingIfNeeded: value >> (index * 8)) }
        }
        let response = exchange(request, capacity: 68)
        XCTAssertEqual(response.status, 0)
        XCTAssertEqual(read32(response.bytes, at: 24), 0)
        let reference = UIButton(type: .system)
        reference.setAttributedTitle(NSAttributedString(string: "Continue", attributes: [.font: UIFont.systemFont(ofSize: 18, weight: .bold)]), for: .normal)
        reference.setImage(UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24)).image { _ in }, for: .normal)
        reference.contentEdgeInsets = .init(top: 0, left: 4, bottom: 0, right: 4)
        reference.semanticContentAttribute = .forceRightToLeft
        let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        XCTAssertEqual(Double(bitPattern: read64(response.bytes, at: 28)), Double(expected.width), accuracy: 0.001)
        XCTAssertEqual(Double(bitPattern: read64(response.bytes, at: 36)), Double(expected.height), accuracy: 0.001)
        XCTAssertEqual(read32(response.bytes, at: 4), 5)
        XCTAssertEqual(exchange(request, capacity: 67).status, -107)
        // ADR-0038: icon kind 1 (an icon-font glyph) is not rendered on iOS.
        var fontIcon = request
        fontIcon[fontIcon.count - bytes.count + 1] = 1
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(exchange(fontIcon, capacity: 68).bytes, at: 24))), -103)
        var invalid = request
        invalid[invalid.count - bytes.count + 6] = 1
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(exchange(invalid, capacity: 68).bytes, at: 24))), -103)
        var splitRun = request
        splitRun[splitRun.count - 17] = 9
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(exchange(splitRun, capacity: 68).bytes, at: 24))), -103)
        XCTAssertEqual(exchange(Array(request.dropLast()), capacity: 68).status, -2)
    }

    func testV8ControlSizeWireMatchesIndependentUIKit() throws {
        guard #available(iOS 26.0, *) else { return }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        let oldRoot = NativelyIosHost.shared.rootView
        NativelyIosHost.shared.rootView = window.rootViewController?.view
        defer { NativelyIosHost.shared.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()
        var request = buttonRequest(context: context, version: 4)
        let titleOffset = 52 + context.resource.utf8.count + context.locale.utf8.count
        request.removeSubrange((titleOffset + 2)..<(titleOffset + 10))
        request[titleOffset] = 0
        request[4] = 8
        request[24] = 2 // IconButton family
        request[28] = 6 // mapping version
        let sizeOffset = request.count - 39
        request[sizeOffset] = 4 // large
        var content = [UInt8](repeating: 0, count: 40)
        content[1] = 3 // explicit SF Symbol
        for index in 0..<8 { content[12 + index] = UInt8(truncatingIfNeeded: Double(25).bitPattern >> (index * 8)) }
        content[28] = 4 // UTF-8 length of plus
        content[32] = 0x58; content[33] = 0x02 // weight 600
        request += content + Array("plus".utf8)
        for offset in [12, 16] {
            for index in 0..<4 { request[offset + index] = UInt8(truncatingIfNeeded: (request.count - 16) >> (index * 8)) }
        }
        let response = exchange(request, capacity: 68)
        XCTAssertEqual(response.status, 0)
        XCTAssertEqual(read32(response.bytes, at: 24), 0)
        var configuration = UIButton.Configuration.glass()
        configuration.buttonSize = .large
        configuration.image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 25, weight: .semibold))
        let reference = UIButton(configuration: configuration)
        let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        XCTAssertEqual(Double(bitPattern: read64(response.bytes, at: 28)), expected.width, accuracy: 0.001)
        XCTAssertEqual(Double(bitPattern: read64(response.bytes, at: 36)), expected.height, accuracy: 0.001)
        request[sizeOffset] = 5
        XCTAssertEqual(Int32(bitPattern: UInt32(read32(exchange(request, capacity: 68).bytes, at: 24))), -103)
    }

    func testNativeTitleRetainedShapeClipAndAccessibilityState() {
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "Save", fontSize: 18,
            foreground: .red, padding: .init(top: 10, left: 16, bottom: 10, right: 16))
        input.borderWidth = 2
        input.borderColor = .purple
        input.shape = 1
        input.cornerRadius = 8
        input.clips = true
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let identity = ObjectIdentifier(button)
        button.frame = CGRect(x: 0, y: 0, width: 160, height: 48)
        button.isHighlighted = true

        XCTAssertNil(button.configuration)
        XCTAssertNil(button.backgroundColor)
        XCTAssertEqual(button.layer.borderWidth, 2)
        XCTAssertEqual(button.layer.borderColor, UIColor.purple.cgColor)
        XCTAssertEqual(button.layer.cornerRadius, 8)
        XCTAssertTrue(button.clipsToBounds)
        XCTAssertTrue(button.accessibilityTraits.contains(.button))
        XCTAssertFalse(button.accessibilityTraits.contains(.notEnabled))

        input.semanticRole = false
        input.shape = 2
        let stadium = NativelyMeasurementHost.makeConfiguredButton(input)
        NativelyMeasurementHost.applyConfiguredButton(button, template: stadium, input: input)
        button.layoutIfNeeded()
        XCTAssertEqual(ObjectIdentifier(button), identity)
        XCTAssertTrue(button.isHighlighted, "Style changes preserve UIKit contact")
        XCTAssertEqual(button.layer.cornerRadius, 24)
        XCTAssertFalse(button.accessibilityTraits.contains(.button))

        stadium.isEnabled = false
        NativelyMeasurementHost.applyConfiguredButton(button, template: stadium, input: input)
        XCTAssertFalse(button.isHighlighted)
        XCTAssertTrue(button.accessibilityTraits.contains(.notEnabled))
        input.semanticRole = true
        input.shape = 0
        input.cornerRadius = 0
        input.borderWidth = 0
        input.borderColor = nil
        input.clips = false
        let cleared = NativelyMeasurementHost.makeConfiguredButton(input)
        NativelyMeasurementHost.applyConfiguredButton(button, template: cleared, input: input)
        XCTAssertEqual(ObjectIdentifier(button), identity)
        XCTAssertTrue(button.isEnabled)
        XCTAssertTrue(button.accessibilityTraits.contains(.button))
        XCTAssertFalse(button.accessibilityTraits.contains(.notEnabled))
        XCTAssertEqual(button.layer.borderWidth, 0)
        XCTAssertNil(button.layer.borderColor)
        XCTAssertEqual(button.layer.cornerRadius, 0)
        XCTAssertFalse(button.clipsToBounds)
    }

    func testStyledV4PaddingParityValidationAndLegacyDispatch() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let previous = NativelyIosHost.shared.rootView
        NativelyIosHost.shared.rootView = controller.view
        defer { NativelyIosHost.shared.rootView = previous; window.isHidden = true }
        XCTAssertEqual(natively_ios_styled_button_measurement_abi_version(), 4)
        XCTAssertEqual(natively_ios_measurement_abi_version(), 3)
        let context = try NativelyMeasurementHost.currentButtonContext()
        let query: [UInt8] = [0x4e,0x41,0x54,0x4d,4,0,0,0,1,0,0,0,12,0,0,0,
            12,0,0,0,0,0,0,0,1,0,1,0]
        let response = exchange(query, capacity: 131126)
        XCTAssertEqual(response.status, 0)
        XCTAssertEqual(read32(response.bytes, at: 32), 2)
        let padding = UIEdgeInsets(top: 3, left: 7, bottom: 5, right: 13)
        let request = buttonRequest(context: context, version: 4, padding: [7,3,13,5])
        let fitted = exchange(request, capacity: 68)
        XCTAssertEqual(fitted.status, 0)
        XCTAssertEqual(read32(fitted.bytes, at: 4), 4)
        XCTAssertEqual(read32(fitted.bytes, at: 24), 0)
        let reference = referenceButton(size: 14)
        reference.contentEdgeInsets = .init(top: 3, left: 7, bottom: 5, right: 13)
        let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        let live = NativelyMeasurementHost.makeConfiguredButton(.init(title: "Continue", padding: padding))
        XCTAssertEqual(live.intrinsicContentSize, expected)
        XCTAssertEqual(Double(bitPattern: read64(fitted.bytes, at: 28)), Double(expected.width), accuracy: 0.001)
        XCTAssertEqual(Double(bitPattern: read64(fitted.bytes, at: 36)), Double(expected.height), accuracy: 0.001)
        XCTAssertEqual(live.contentEdgeInsets, reference.contentEdgeInsets)
        XCTAssertEqual(exchange(request, capacity: 67).status, -107)
        XCTAssertEqual(exchange(Array(request.dropLast()), capacity: 68).status, -2)
        for offset in [request.count-35, request.count-34, request.count-33] {
            var malformed = request; malformed[offset] = 1
            XCTAssertEqual(read32(exchange(malformed, capacity: 68).bytes, at: 24), UInt64(UInt32(bitPattern: -103)))
        }
        for invalid in [-1.0, Double.nan, Double.infinity] {
            let bad = buttonRequest(context: context, version: 4, padding: [invalid,3,13,5])
            XCTAssertEqual(read32(exchange(bad, capacity: 68).bytes, at: 24), UInt64(UInt32(bitPattern: -103)))
        }
        var badMode = request; badMode[badMode.count-36] = 0
        XCTAssertEqual(read32(exchange(badMode, capacity: 68).bytes, at: 24), UInt64(UInt32(bitPattern: -103)))
        let nativeDefault = exchange(buttonRequest(context: context, version: 4), capacity: 68)
        let legacy = exchange(buttonRequest(context: context), capacity: 68)
        XCTAssertEqual(Array(nativeDefault.bytes[24...]), Array(legacy.bytes[24...]))
    }

    func testHeldStyleUpdateRetainsNativeStateAndDisabledForeground() throws {
        let button = NativelyMeasurementHost.makeConfiguredButton(.init(title: "Continue", foreground: .red))
        let identity = ObjectIdentifier(button)
        button.isHighlighted = true
        let next = NativelyMeasurementHost.ButtonConfiguration(title: "Changed", fontSize: 18,
            foreground: .blue, resolvedForeground: true, background: .white,
            overlay: UIColor.red.withAlphaComponent(0.5))
        let prepared = NativelyMeasurementHost.makeConfiguredButton(next)
        NativelyMeasurementHost.applyConfiguredButton(button, template: prepared, input: next)
        XCTAssertEqual(ObjectIdentifier(button), identity)
        XCTAssertTrue(button.isHighlighted)
        XCTAssertEqual(button.backgroundColor, UIColor(red: 1, green: 0.5, blue: 0.5, alpha: 1))
        let disabled = NativelyMeasurementHost.ButtonConfiguration(title: "Changed", foreground: .gray,
            resolvedForeground: true)
        let disabledTemplate = NativelyMeasurementHost.makeConfiguredButton(disabled)
        disabledTemplate.isEnabled = false
        NativelyMeasurementHost.configureButton(disabledTemplate, input: disabled)
        NativelyMeasurementHost.applyConfiguredButton(button, template: disabledTemplate, input: disabled)
        XCTAssertFalse(button.isHighlighted)
        XCTAssertEqual(button.titleColor(for: .disabled), UIColor.gray)
        XCTAssertNil(button.configuration)
    }

    private func exchange(_ request: [UInt8], capacity: Int) -> (status: Int32, length: UInt64, bytes: [UInt8]) {
        var response = [UInt8](repeating: 0xAA, count: capacity)
        var length: UInt64 = 999
        let status = request.withUnsafeBufferPointer { input in
            response.withUnsafeMutableBufferPointer { output in
                natively_ios_measure_text(input.baseAddress, UInt64(input.count), output.baseAddress,
                    UInt64(output.count), &length)
            }
        }
        return (status, length, Array(response.prefix(Int(length))))
    }

    private func buttonRequest(context: NativelyMeasurementHost.ButtonMeasurementContext,
                               version: UInt8 = 3, padding: [Double]? = nil) -> [UInt8] {
        var record: [UInt8] = []
        func number<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { record.append(contentsOf: $0) }
        }
        func string(_ value: String) { number(UInt16(value.utf8.count)); record.append(contentsOf: value.utf8) }
        number(UInt32((version == 4 ? 136 : 100) + context.resource.utf8.count + context.locale.utf8.count + 8))
        number(UInt16(1)); number(UInt16(0)); number(UInt16(1)); number(UInt16(1))
        number(UInt32(version == 4 ? 2 : 1)); number(context.serial)
        string(context.resource); string(context.locale); number(context.density.bitPattern)
        string("Continue"); string(""); number(Double(14).bitPattern)
        number(UInt16(400)); record.append(contentsOf: [0,1,0,0,0,0])
        for value: Double in [1,20,20,12,12] { number(value.bitPattern) }
        record.append(contentsOf: [1,0,0,0])
        if version == 4 {
            record.append(contentsOf: [padding == nil ? 0 : 1, 0, 0, 0])
            for value in padding ?? [0, 0, 0, 0] { number(value.bitPattern) }
        }
        var result: [UInt8] = [0x4e,0x41,0x54,0x4d,version,0,0,0,1,0,0,0]
        var length = UInt32(record.count).littleEndian
        withUnsafeBytes(of: &length) { result.append(contentsOf: $0) }
        return result + record
    }

    private func read64(_ bytes: [UInt8], at offset: Int) -> UInt64 {
        (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[offset + $1]) << ($1 * 8) }
    }

    private func read32(_ bytes: [UInt8], at offset: Int) -> UInt64 {
        (0..<4).reduce(UInt64(0)) { $0 | UInt64(bytes[offset + $1]) << ($1 * 8) }
    }

    func testNativeContrastAndFocusEligibilityMetricParity() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        let content = UIViewController()
        controller.addChild(content)
        controller.view.addSubview(content.view)
        content.didMove(toParent: controller)
        content.view.frame = controller.view.bounds
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let expected = referenceButton(size: 28).intrinsicContentSize
        for contrast in [UIAccessibilityContrast.normal, .high] {
            controller.setOverrideTraitCollection(UITraitCollection(accessibilityContrast: contrast), forChild: content)
            for dark in [false, true] {
                let button = NativelyMeasurementHost.makeConfiguredButton(
                    .init(title: "Continue", fontSize: 14, textScale: 2, brightness: dark ? 0 : 1))
                let reference = referenceButton(size: 28, dark: dark)
                for (index, control) in [button, reference].enumerated() {
                    control.frame = CGRect(x: 40, y: 100 + index * 80, width: 180, height: 60)
                    content.view.addSubview(control)
                }
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
                content.view.layoutIfNeeded()
                XCTAssertEqual(button.traitCollection.accessibilityContrast, contrast)
                XCTAssertEqual(reference.traitCollection.accessibilityContrast, contrast)
                XCTAssertEqual(button.intrinsicContentSize, expected)
                XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)
                XCTAssertEqual(button.titleLabel?.font, reference.titleLabel?.font)
                XCTAssertEqual(button.canBecomeFocused, reference.canBecomeFocused)
                if let focus = UIFocusSystem(for: content.view), button.canBecomeFocused {
                    focus.requestFocusUpdate(to: button)
                    focus.updateFocusIfNeeded()
                    XCTAssertEqual(button.intrinsicContentSize, expected)
                }
                print("BUTTON_CONTRAST contrast=\(contrast.rawValue) dark=\(dark) size=\(button.intrinsicContentSize) focusEligible=\(button.canBecomeFocused) focused=\(button.isFocused)")
                button.configurationUpdateHandler = nil
                button.removeFromSuperview()
                reference.removeFromSuperview()
            }
        }
    }

    func testRequiredSelfConstraintsQueryDoesNotAllocateFrame() {
        // Required self constraints affect this independent system-button fitting
        // query. Fitting alone does not allocate a frame.
        let reference = referenceButton(size: 14)
        let view = UIView()
        for candidate in [view, reference] {
            candidate.translatesAutoresizingMaskIntoConstraints = false
            let constraints = [
                candidate.widthAnchor.constraint(equalToConstant: 20),
                candidate.heightAnchor.constraint(equalToConstant: 12),
            ]
            NSLayoutConstraint.activate(constraints)
            defer { NSLayoutConstraint.deactivate(constraints) }
            XCTAssertTrue(constraints.allSatisfy { $0.isActive && $0.priority == .required })
            XCTAssertEqual(candidate.constraints.count, 2)
            let actual = candidate.systemLayoutSizeFitting(
                UIView.layoutFittingCompressedSize,
                withHorizontalFittingPriority: .fittingSizeLevel,
                verticalFittingPriority: .fittingSizeLevel
            )
            print(
                "BUTTON_FIT_CONSTRAINT_CONTROL class=\(type(of: candidate)) active=\(constraints.map(\.isActive)) priorities=\(constraints.map { $0.priority.rawValue }) expected=(20,12) actual=\(actual)"
            )
            XCTAssertEqual(actual, CGSize(width: 20, height: 12))
            XCTAssertEqual(candidate.frame, .zero)
            XCTAssertNil(candidate.superview)
        }
    }

    // Independent native control: do not use the implementation's factory or
    // font resolver to compute the expected natural size.
    private func referenceButton(size: CGFloat, dark: Bool = false) -> UIButton {
        let reference = UIButton(type: .system)
        reference.overrideUserInterfaceStyle = dark ? .dark : .light
        reference.setTitle("Continue", for: .normal)
        reference.titleLabel?.font = UIFont.systemFont(ofSize: size, weight: .regular)
        reference.titleLabel?.numberOfLines = 1
        reference.titleLabel?.lineBreakMode = .byTruncatingTail
        reference.accessibilityLabel = "Continue"
        reference.semanticContentAttribute = .forceLeftToRight
        reference.contentHorizontalAlignment = .center
        return reference
    }

    func testFittingQueryVersusAllocatedNativeGeometry() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.isHidden = false
        defer { window.isHidden = true }

        for font in [14.0, 28.0] {
            let query = referenceButton(size: font)
            let natural = query.intrinsicContentSize
            let raw = try NativelyMeasurementHost.fitButton(.init(title: "Continue", fontSize: font))
            XCTAssertEqual(raw, natural)
            XCTAssertEqual(query.titleLabel?.font.pointSize, CGFloat(font))
            XCTAssertNil(query.superview)

            for allocated in [natural, CGSize(width: 180, height: 60),
                              CGSize(width: 20, height: 12), CGSize(width: 24, height: 16)] {
                query.translatesAutoresizingMaskIntoConstraints = false
                let required = [query.widthAnchor.constraint(equalToConstant: allocated.width),
                                query.heightAnchor.constraint(equalToConstant: allocated.height)]
                NSLayoutConstraint.activate(required)
                let compressed = query.systemLayoutSizeFitting(
                    UIView.layoutFittingCompressedSize,
                    withHorizontalFittingPriority: .fittingSizeLevel,
                    verticalFittingPriority: .fittingSizeLevel
                )
                let target = query.systemLayoutSizeFitting(
                    allocated,
                    withHorizontalFittingPriority: .required,
                    verticalFittingPriority: .required
                )
                print("BUTTON_QUERY font=\(font) natural=\(natural) compressed=\(compressed) target=\(allocated) requiredResult=\(target) active=\(required.map(\.isActive)) priorities=\(required.map { $0.priority.rawValue }) autoresizing=\(query.translatesAutoresizingMaskIntoConstraints)")
                NSLayoutConstraint.deactivate(required)
                let reference = referenceButton(size: font)
                let candidate = NativelyMeasurementHost.makeConfiguredButton(.init(title: "Continue", fontSize: font))
                for button in [reference, candidate] {
                    controller.view.addSubview(button)
                    button.frame = CGRect(origin: CGPoint(x: 40, y: 100), size: allocated)
                    button.setNeedsLayout()
                    button.layoutIfNeeded()
                    let label = try XCTUnwrap(button.titleLabel)
                    print("BUTTON_ALLOCATION font=\(font) candidate=\(button === candidate) raw=\(raw) final=\(allocated) frame=\(button.frame) bounds=\(button.bounds) title=\(label.frame) titleIntrinsic=\(label.intrinsicContentSize) lines=\(label.numberOfLines) break=\(label.lineBreakMode.rawValue) clips=\(button.clipsToBounds)/\(label.clipsToBounds) accessibility=\(button.accessibilityFrame) centerHit=\(button.point(inside: CGPoint(x: allocated.width/2, y: allocated.height/2), with: nil)) outsideHit=\(button.point(inside: CGPoint(x: -1, y: -1), with: nil))")
                    XCTAssertEqual(button.frame.size, allocated)
                    XCTAssertEqual(button.bounds.size, allocated)
                    XCTAssertEqual(button.accessibilityLabel ?? button.title(for: .normal), "Continue")
                    XCTAssertTrue(button.point(inside: CGPoint(x: allocated.width/2, y: allocated.height/2), with: nil))
                    XCTAssertFalse(button.point(inside: CGPoint(x: -1, y: -1), with: nil))
                }
                let candidateFrame = try XCTUnwrap(candidate.titleLabel).frame
                let referenceFrame = try XCTUnwrap(reference.titleLabel).frame
                XCTAssertEqual(candidateFrame.minX, referenceFrame.minX, accuracy: 0.001)
                XCTAssertEqual(candidateFrame.minY, referenceFrame.minY, accuracy: 0.001)
                XCTAssertEqual(candidateFrame.width, referenceFrame.width, accuracy: 0.001)
                XCTAssertEqual(candidateFrame.height, referenceFrame.height, accuracy: 0.001)
                XCTAssertEqual(candidate.titleLabel?.font, reference.titleLabel?.font)
                XCTAssertEqual(candidate.titleLabel?.lineBreakMode, .byTruncatingTail)
                XCTAssertEqual(candidate.titleLabel?.numberOfLines, 1)
                reference.removeFromSuperview()
                candidate.configurationUpdateHandler = nil
                candidate.removeFromSuperview()
            }
        }
    }

    func testConfiguredButtonFittingConstraintsAndNativeInsets() throws {
        for size in [14.0, 28.0] {
            let input = NativelyMeasurementHost.ButtonConfiguration(
                title: "Continue", fontSize: size
            )
            let reference = referenceButton(size: size)
            let expected = reference.intrinsicContentSize
            let measured = try NativelyMeasurementHost.fitButton(input)
            print("BUTTON_FIT unbounded font=\(size) reference=\(expected) measured=\(measured)")
            XCTAssertEqual(measured.width, expected.width, accuracy: 0.001)
            XCTAssertEqual(measured.height, expected.height, accuracy: 0.001)
            XCTAssertEqual(reference.contentEdgeInsets, .zero)
            XCTAssertNil(reference.configuration)
            let padded = NativelyMeasurementHost.makeConfiguredButton(
                .init(
                    title: "Continue", fontSize: size,
                    padding: .init(top: 12, left: 20, bottom: 12, right: 20)))
            let paddedReference = referenceButton(size: size)
            paddedReference.contentEdgeInsets = .init(top: 12, left: 20, bottom: 12, right: 20)
            XCTAssertEqual(padded.intrinsicContentSize, paddedReference.intrinsicContentSize)
            XCTAssertGreaterThan(padded.intrinsicContentSize.width, expected.width)
            XCTAssertGreaterThan(padded.intrinsicContentSize.height, expected.height)

            let tight = try NativelyMeasurementHost.fitButton(
                input, minWidth: 20, maxWidth: 20, minHeight: 12, maxHeight: 12
            )
            XCTAssertEqual(tight, expected)
            let loose = try NativelyMeasurementHost.fitButton(
                input, maxWidth: 24, maxHeight: 16
            )
            XCTAssertEqual(loose, expected)
            // Final 20 × 12 / 24 × 16 allocation, internal layout and input
            // bounds are independently checked by the attached comparison.
            XCTAssertEqual(reference.frame, .zero)
            XCTAssertNil(reference.superview)
        }
    }

    func testLegacyTextImageForegroundUsesControlTintAcrossRetainedUpdates() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 430, height: 800))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.tintColor = .systemBlue
        defer { window.isHidden = true }

        let image = try XCTUnwrap(UIImage(systemName: "plus"))
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "Add", fontSize: 20,
            foreground: .red, iconTag: 4, iconGap: 8, iconImage: image, iconColor: .red)
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let identity = ObjectIdentifier(button)
        let reference = UIButton(type: .system)
        reference.setTitle("Add", for: .normal)
        reference.titleLabel?.font = .systemFont(ofSize: 20)
        reference.setImage(image, for: .normal)
        reference.setTitleColor(.red, for: .normal)
        reference.tintColor = .red
        for (index, control) in [button, reference].enumerated() {
            control.frame = CGRect(x: 20, y: 100 + index * 80, width: 240, height: 60)
            controller.view.addSubview(control)
        }

        for dark in [false, true] {
            controller.overrideUserInterfaceStyle = dark ? .dark : .light
            for color: UIColor? in [.red, .systemGreen, nil] {
                input.foreground = color == nil ? nil : .red
                input.iconColor = color
                let template = NativelyMeasurementHost.makeConfiguredButton(input)
                NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input,
                    foregroundChanged: true, iconChanged: true)
                reference.tintColor = color
                reference.setTitleColor(input.foreground, for: .normal)
                controller.view.layoutIfNeeded()
                for enabled in [true, false] {
                    button.isEnabled = enabled
                    reference.isEnabled = enabled
                    button.layoutIfNeeded()
                    reference.layoutIfNeeded()
                    XCTAssertEqual(button.imageView?.tintColor, reference.imageView?.tintColor,
                        "The image inherits the UIButton tint, not a transient UIImageView override")
                    XCTAssertEqual(button.titleLabel?.textColor, reference.titleLabel?.textColor)
                    XCTAssertEqual(ObjectIdentifier(button), identity)
                    XCTAssertNil(button.configuration)
                }
            }
        }
    }

    func testGlassTitleFontMatchesIndependentMeasurementAndDrawing() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 430, height: 800))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        for withIcon in [false, true] {
            for size in [14.0, 20.0, 26.0] {
                let image = withIcon ? UIImage(systemName: "plus") : nil
                let input = NativelyMeasurementHost.ButtonConfiguration(
                    title: "Continue", fontSize: size, foreground: .red,
                    iconTag: withIcon ? 4 : 0, iconSymbol: withIcon ? "plus" : "",
                    iconSymbolWeight: 400,
                    iosControlSize: 4, iosAppearance: 9, iosNativeStyle: true,
                    iconGap: 8, iconImage: image, iconColor: withIcon ? .red : nil)
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                var configuration = UIButton.Configuration.glass()
                configuration.buttonSize = .large
                configuration.title = "Continue"
                configuration.baseForegroundColor = .red
                configuration.image = image?.withTintColor(.red, renderingMode: .alwaysOriginal)
                configuration.imagePadding = 8
                configuration.titleTextAttributesTransformer = .init { incoming in
                    var outgoing = incoming
                    outgoing.font = .systemFont(ofSize: size)
                    return outgoing
                }
                let reference = UIButton(configuration: configuration)
                for control in [button, reference] {
                    controller.view.addSubview(control)
                    control.sizeToFit()
                    control.layoutIfNeeded()
                }
                XCTAssertEqual(try NativelyMeasurementHost.fitButton(input), reference.intrinsicContentSize)
                XCTAssertEqual(button.titleLabel?.font.pointSize, CGFloat(size))
                XCTAssertEqual(button.titleLabel?.font, reference.titleLabel?.font)
                XCTAssertEqual(button.titleLabel?.bounds.size, reference.titleLabel?.bounds.size)
                button.removeFromSuperview()
                reference.removeFromSuperview()
            }
        }
    }

    func testGlassScaledFittingMatchesLiveTraitEnvironment() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        let host = NativelyIosHost.shared
        let oldRoot = host.rootView
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        let controller = UIViewController()
        controller.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer {
            host.rootView = oldRoot
            window.isHidden = true
        }

        let scale = UIFontMetrics.default.scaledValue(for: 14, compatibleWith: controller.traitCollection) / 14
        for withIcon in [false, true] {
            for size in [14.0, 20.0, 26.0] {
                let image = withIcon ? UIImage(systemName: "plus") : nil
                let input = NativelyMeasurementHost.ButtonConfiguration(
                    title: "Continue", fontSize: size, textScale: Double(scale), foreground: .red,
                    iconTag: withIcon ? 4 : 0, iconSymbol: withIcon ? "plus" : "",
                    iconSymbolWeight: 400, iosControlSize: 4, iosAppearance: 9, iosNativeStyle: true,
                    iconGap: 4, iconImage: image, iconColor: withIcon ? .red : nil)
                var configuration = UIButton.Configuration.glass()
                configuration.buttonSize = .large
                configuration.title = "Continue"
                configuration.image = image?.withTintColor(.red, renderingMode: .alwaysOriginal)
                configuration.imagePadding = 4
                configuration.titleTextAttributesTransformer = .init { incoming in
                    var outgoing = incoming
                    outgoing.font = .systemFont(ofSize: size * scale)
                    return outgoing
                }
                let reference = UIButton(configuration: configuration)
                controller.view.addSubview(reference)
                reference.sizeToFit()
                reference.layoutIfNeeded()
                let fitted = try NativelyMeasurementHost.fitButton(input)
                print("SCALED FIT \(size) icon=\(withIcon) scale=\(scale) measured=\(fitted) native=\(reference.intrinsicContentSize)")
                XCTAssertEqual(fitted, reference.intrinsicContentSize,
                    "Measurement must use the same native content-size traits as live drawing")
                reference.removeFromSuperview()
            }
        }
    }

    func testLegacyImageTintClearsWhenReturningToGenericButton() {
        let button = NativelyMeasurementHost.makeConfiguredButton(
            .init(title: "Add", foreground: .red, iconTag: 4,
                iconImage: UIImage(systemName: "plus"), iconColor: .red))
        let parent = UIView()
        parent.tintColor = .systemGreen
        parent.addSubview(button)

        let generic = NativelyMeasurementHost.ButtonConfiguration(title: "Continue", family: 0)
        let template = NativelyMeasurementHost.makeConfiguredButton(generic)
        NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: generic)

        XCTAssertEqual(button.tintColor, .systemGreen)
        XCTAssertNil(button.image(for: .normal))
        XCTAssertNil(button.configuration)
    }

    func testSystemForegroundClearingAndNativeTintInheritance() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let button = NativelyMeasurementHost.makeConfiguredButton(
            .init(title: "Continue", fontSize: 28, foreground: .red, semanticsLabel: "Proceed"))
        let reference = referenceButton(size: 28)
        reference.setTitleColor(.red, for: .normal)
        let identity = ObjectIdentifier(button)
        for (index, control) in [button, reference].enumerated() {
            control.frame = CGRect(x: 40, y: 100 + index * 80, width: 180, height: 60)
            controller.view.addSubview(control)
        }

        func compare(_ state: String) {
            controller.view.layoutIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            XCTAssertNil(button.configuration, state)
            XCTAssertNil(button.configurationUpdateHandler, state)
            XCTAssertEqual(button.titleLabel?.textColor, reference.titleLabel?.textColor, state)
            XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize, state)
            XCTAssertEqual(ObjectIdentifier(button), identity, state)
        }

        compare("enabled")
        button.isHighlighted = true
        reference.isHighlighted = true
        compare("highlighted")
        button.isEnabled = false
        reference.isEnabled = false
        reference.cancelTracking(with: nil)
        reference.isHighlighted = false
        compare("disabled")
        XCTAssertFalse(button.isHighlighted)
        button.isEnabled = true
        reference.isEnabled = true
        compare("reenabled")

        NativelyMeasurementHost.configureButton(button, input: .init(title: "Continue", fontSize: 14, brightness: 0))
        reference.overrideUserInterfaceStyle = .dark
        reference.titleLabel?.font = UIFont.systemFont(ofSize: 14)
        reference.setTitleColor(nil, for: .normal)
        controller.view.tintColor = .systemGreen
        compare("override-cleared-inherited-tint")
        XCTAssertEqual(button.titleLabel?.textColor, .systemGreen)
        XCTAssertEqual(button.accessibilityLabel, "Continue")
        XCTAssertEqual(button.titleLabel?.font.pointSize, 14)
    }

    func testConfiguredButtonScaleOnceAndMetricStateInvariance() throws {
        let input = NativelyMeasurementHost.ButtonConfiguration(
            title: "Continue", fontSize: 14, textScale: 2
        )
        let expected = referenceButton(size: 28).intrinsicContentSize
        XCTAssertEqual(try NativelyMeasurementHost.fitButton(input), expected)

        for dark in [false, true] {
            let control = NativelyMeasurementHost.makeConfiguredButton(
                .init(title: "Continue", fontSize: 14, textScale: 2, brightness: dark ? 0 : 1)
            )
            let natural = control.intrinsicContentSize
            XCTAssertEqual(natural, expected)
            for enabled in [true, false] {
                for highlighted in [false, true] {
                    control.isEnabled = enabled
                    control.isHighlighted = highlighted
                    XCTAssertEqual(control.intrinsicContentSize, natural)
                    XCTAssertNil(control.superview)
                    XCTAssertTrue(control.allTargets.isEmpty)
                }
            }
            control.configurationUpdateHandler = nil
        }
    }

    func testConfiguredButtonRetainedFontAndForegroundClear() throws {
        let button = NativelyMeasurementHost.makeConfiguredButton(
            .init(title: "Continue", fontSize: 28, foreground: .red, semanticsLabel: "Proceed")
        )
        let identity = ObjectIdentifier(button)
        button.isHighlighted = true
        XCTAssertEqual(button.titleColor(for: .normal), .red)
        NativelyMeasurementHost.configureButton(
            button, input: .init(title: "Changed", fontSize: 14, brightness: 0)
        )
        XCTAssertEqual(ObjectIdentifier(button), identity)
        XCTAssertTrue(button.isHighlighted)
        XCTAssertEqual(button.accessibilityLabel, "Changed")
        XCTAssertEqual(button.title(for: .normal), "Changed")
        XCTAssertNil(button.configuration)
        let reference = referenceButton(size: 14, dark: true)
        reference.setTitle("Changed", for: .normal)
        XCTAssertEqual(button.intrinsicContentSize, reference.intrinsicContentSize)
        XCTAssertNil(button.superview)
        XCTAssertTrue(button.allTargets.isEmpty)
        button.configurationUpdateHandler = nil
    }
}
#endif

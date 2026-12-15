import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

/// ADR-0038 kind 3: live SF Symbols, resolved by name and weight, with direction
/// chosen in Dart as a fixed variant. Expected images come from UIKit directly.
final class AdaptiveIconTests: XCTestCase {
    func testSmallControlRetainsUIKitInsetsInBothAppearances() throws {
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "Edit")
        input.iosNativeStyle = true
        input.iosAppearance = 4
        input.iosControlSize = 2
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        var stock = UIButton.Configuration.filled()
        stock.buttonSize = .small
        stock.title = "Edit"
        stock.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var result = attributes
            result.font = UIFont.systemFont(ofSize: 14)
            return result
        }
        let reference = UIButton(configuration: stock)

        for appearance in [UIUserInterfaceStyle.light, .dark] {
            button.overrideUserInterfaceStyle = appearance
            reference.overrideUserInterfaceStyle = appearance
            let actual = try XCTUnwrap(button.configuration)
            XCTAssertEqual(actual.buttonSize, .small)
            XCTAssertEqual(actual.contentInsets, reference.configuration?.contentInsets)
            XCTAssertEqual(button.sizeThatFits(.zero), reference.sizeThatFits(.zero))
        }
    }

    func testExpandedStylesFitIndependentUIKitFactories() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Includes glass factories") }
        let factories: [UIButton.Configuration] = [
            .plain(), .gray(), .tinted(), .filled(), .borderless(), .bordered(),
            .borderedTinted(), .borderedProminent(), .glass(), .prominentGlass(),
            .clearGlass(), .prominentClearGlass()
        ]
        let corners: [UIButton.Configuration.CornerStyle] = [.fixed, .dynamic, .small, .medium, .large, .capsule]
        for (index, factory) in factories.enumerated() {
            for (cornerIndex, corner) in corners.enumerated() {
                var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
                input.family = 2
                input.iosNativeStyle = true
                input.iosAppearance = UInt8(index + 1)
                input.iosCornerStyle = UInt8(cornerIndex + 1)
                input.iosControlSize = 4
                input.iconTag = 3
                input.iconSymbol = "plus"
                input.iconSize = 25
                input.iconSymbolWeight = 600
                input.iconImage = try NativelyTextStyleResolver.systemSymbol(name: "plus", size: 25, weight: 600)
                input.padding = UIEdgeInsets(top: 4, left: 9, bottom: 6, right: 12)
                input.foreground = .red
                input.background = .blue
                input.borderWidth = 2
                input.borderWidthSpecified = true
                input.borderColor = .green
                input.cornerRadius = 9
                input.cornerRadiusSpecified = cornerIndex < 2
                let actual = NativelyMeasurementHost.makeConfiguredButton(input)

                var expected = factory
                expected.buttonSize = .large
                expected.cornerStyle = corner
                expected.image = UIImage(systemName: "plus", withConfiguration:
                    UIImage.SymbolConfiguration(pointSize: 25, weight: .semibold, scale: .medium))
                expected.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 9, bottom: 6, trailing: 12)
                expected.baseForegroundColor = .red
                expected.baseBackgroundColor = .blue
                expected.background.strokeWidth = 2
                expected.background.strokeColor = .green
                if cornerIndex < 2 { expected.background.cornerRadius = 9 }
                let reference = UIButton(type: .system)
                reference.configuration = expected
                reference.overrideUserInterfaceStyle = .light
                reference.semanticContentAttribute = .forceLeftToRight
                let actualConfiguration = try XCTUnwrap(actual.configuration)
                let referenceConfiguration = try XCTUnwrap(reference.configuration)
                XCTAssertEqual(pixels(of: try XCTUnwrap(actualConfiguration.image)),
                    pixels(of: try XCTUnwrap(referenceConfiguration.image)))
                XCTAssertEqual(actualConfiguration.buttonSize, referenceConfiguration.buttonSize)
                XCTAssertEqual(actualConfiguration.cornerStyle, referenceConfiguration.cornerStyle)
                XCTAssertEqual(actualConfiguration.contentInsets, referenceConfiguration.contentInsets)
                XCTAssertEqual(actualConfiguration.baseForegroundColor, referenceConfiguration.baseForegroundColor)
                XCTAssertEqual(actualConfiguration.baseBackgroundColor, referenceConfiguration.baseBackgroundColor)
                XCTAssertEqual(actualConfiguration.background.cornerRadius, referenceConfiguration.background.cornerRadius)
                XCTAssertEqual(actualConfiguration.background.strokeWidth, referenceConfiguration.background.strokeWidth)
                XCTAssertEqual(actualConfiguration.background.strokeColor, referenceConfiguration.background.strokeColor)
                XCTAssertEqual(try NativelyMeasurementHost.fitButton(input), reference.sizeThatFits(.zero))

                // Radius, stroke and color are rendering-only inputs: the wire
                // metric projection must fit identically when they are absent.
                input.foreground = nil
                input.background = nil
                input.borderWidth = 0
                input.borderWidthSpecified = false
                input.borderColor = nil
                input.cornerRadiusSpecified = false
                XCTAssertEqual(try NativelyMeasurementHost.fitButton(input), reference.sizeThatFits(.zero))
            }
        }
    }

    func testStatePaletteUsesUIKitUpdatesAndClearsWithoutReplacingButton() throws {
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
        input.family = 2
        input.iosNativeStyle = true
        input.iosAppearance = 3
        input.foreground = .black
        input.background = .white
        input.foregroundStates = ["Highlighted": .red, "Selected": .green, "Disabled": .gray]
        input.backgroundStates = ["Highlighted": .blue]
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        window.rootViewController!.view.addSubview(button)
        defer { window.isHidden = true; button.configurationUpdateHandler = nil }
        button.frame = CGRect(x: 20, y: 20, width: 60, height: 60)

        // State transitions are driven by UIKit; no Natively apply or Dart event.
        button.isHighlighted = true
        button.layoutIfNeeded()
        XCTAssertEqual(button.configuration?.baseForegroundColor, .red)
        XCTAssertEqual(button.configuration?.baseBackgroundColor, .blue)
        button.isHighlighted = false
        button.layoutIfNeeded()
        XCTAssertEqual(button.configuration?.baseForegroundColor, .black)
        XCTAssertEqual(button.configuration?.baseBackgroundColor, .white)
        button.isSelected = true
        button.layoutIfNeeded()
        XCTAssertEqual(button.configuration?.baseForegroundColor, .green)
        button.isEnabled = false
        button.layoutIfNeeded()
        XCTAssertEqual(button.configuration?.baseForegroundColor, .gray)

        input.foregroundStates = [:]
        input.backgroundStates = [:]
        input.foreground = .purple
        let template = NativelyMeasurementHost.makeConfiguredButton(input)
        NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
        XCTAssertNil(button.configurationUpdateHandler)
        button.isHighlighted = true
        button.layoutIfNeeded()
        XCTAssertEqual(button.configuration?.baseForegroundColor, .purple)
    }

    func testExplicitSymbolSizeSurvivesNativeControlLayout() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        for name in ["plus", "square.and.arrow.down"] {
            for pointSize in [25.0, 40.0] {
                let expected = try XCTUnwrap(UIImage(systemName: name, withConfiguration:
                    UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular, scale: .medium)))
                for controlSize: UInt8 in [0, 1, 2, 3, 4] {
                    var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
                    input.family = 2
                    input.iconTag = 3
                    input.iconSymbol = name
                    input.iconSize = pointSize
                    input.iconSymbolWeight = 400
                    input.iosControlSize = controlSize
                    input.iconImage = try NativelyTextStyleResolver.systemSymbol(name: name, size: pointSize, weight: 400)
                    let button = NativelyMeasurementHost.makeConfiguredButton(input)
                    window.rootViewController!.view.addSubview(button)
                    button.sizeToFit()
                    button.layoutIfNeeded()

                    // The displayed bounds expose contextual scale resolution;
                    // checking only configuration.image.size misses it.
                    let displayed = try XCTUnwrap(button.imageView)
                    XCTAssertEqual(displayed.bounds.width, expected.size.width, accuracy: 0.001)
                    XCTAssertEqual(displayed.bounds.height, expected.size.height, accuracy: 0.001)
                    XCTAssertEqual(button.bounds.size, try NativelyMeasurementHost.fitButton(input))
                    button.removeFromSuperview()
                    button.configurationUpdateHandler = nil
                }
            }
        }
    }

    func testNativeDefaultIconButtonsFitLikeIndependentUIKitControls() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        for profile: UInt16 in [1, 2, 3, 4] {
            var input = NativelyMeasurementHost.ButtonConfiguration(title: "", direction: 1)
            input.family = 2
            input.profile = profile
            input.padding = nil
            input.iconTag = 4
            input.iconSymbol = "square.and.arrow.down"
            input.iconSymbolWeight = 400
            input.iconSize = 0
            input.iconImage = try NativelyTextStyleResolver.systemSymbol(
                name: input.iconSymbol, size: nil, weight: 400)
            let actual = NativelyMeasurementHost.makeConfiguredButton(input)
            let reference = UIButton(type: .system)
            var config: UIButton.Configuration = profile == 2 ? .prominentGlass() : .glass()
            config.image = UIImage(systemName: "square.and.arrow.down",
                withConfiguration: UIImage.SymbolConfiguration(weight: .regular))
            reference.configuration = config
            let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize,
                withHorizontalFittingPriority: .fittingSizeLevel, verticalFittingPriority: .fittingSizeLevel)
            let fit = try NativelyMeasurementHost.fitButton(input)
            XCTAssertEqual(fit, expected, "profile \(profile)")
            XCTAssertEqual(actual.configuration?.background.strokeWidth, config.background.strokeWidth)
            XCTAssertEqual(actual.configuration?.image?.size, config.image?.size)
            actual.isHighlighted = true
            XCTAssertTrue(actual.isHighlighted)
            actual.isHighlighted = false
            XCTAssertFalse(actual.isHighlighted)
            print("NATIVE_BUTTON_DEFAULT profile=\(profile) size=\(fit) image=\(config.image!.size)")
        }
    }

    func testControlSizeFitsUIKitWithoutChangingExplicitSymbol() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
        input.family = 2
        input.iconTag = 3
        input.iconSymbol = "plus"
        input.iconSymbolWeight = 600
        input.iconSize = 25
        let image = try XCTUnwrap(UIImage(systemName: "plus", withConfiguration:
            UIImage.SymbolConfiguration(pointSize: 25, weight: .semibold)))
        var widths: [CGFloat] = []
        for (code, size) in [(UInt8(1), UIButton.Configuration.Size.mini), (2, .small), (3, .medium), (4, .large)] {
            input.iosControlSize = code
            var config = UIButton.Configuration.glass()
            config.buttonSize = size
            config.image = image
            let reference = UIButton(configuration: config)
            let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
            let fit = try NativelyMeasurementHost.fitButton(input)
            var prepared = input
            prepared.iconImage = try NativelyTextStyleResolver.systemSymbol(name: "plus", size: 25, weight: 600)
            let live = NativelyMeasurementHost.makeConfiguredButton(prepared)
            XCTAssertEqual(fit.width, expected.width, accuracy: 0.001)
            XCTAssertEqual(fit.height, expected.height, accuracy: 0.001)
            XCTAssertEqual(live.configuration?.buttonSize, size)
            XCTAssertEqual(live.configuration?.image?.size, image.size)
            widths.append(fit.width)
        }
        XCTAssertGreaterThan(widths.last!, widths.first!)
    }

    func testExplicitIconSizeFitsIndependentUIKitButton() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass requires iOS 26") }
        for name in ["square.and.arrow.down", "plus"] {
            for (wireWeight, weight) in [(UInt16(400), UIImage.SymbolWeight.regular), (600, .semibold)] {
                var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
                input.family = 2
                input.iconTag = 3
                input.iconSymbol = name
                input.iconSymbolWeight = wireWeight
                input.iconSize = 25

                // The oracle is a separately configured UIKit control, not
                // Natively's symbol resolver or fitting implementation.
                var configuration = UIButton.Configuration.glass()
                configuration.image = try XCTUnwrap(UIImage(systemName: name,
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 25, weight: weight)))
                let reference = UIButton(configuration: configuration)
                let expected = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
                let actual = try NativelyMeasurementHost.fitButton(input)

                XCTAssertEqual(actual.width, expected.width, accuracy: 0.001)
                XCTAssertEqual(actual.height, expected.height, accuracy: 0.001)
                print("EXPLICIT_ICON_FIT symbol=\(name) weight=\(wireWeight) actual=\(actual) reference=\(expected)")
            }
        }
    }

    func testGeneratedCatalogueResolvesEveryAvailableSymbol() throws {
        let running = ProcessInfo.processInfo.operatingSystemVersion
        var resolved = 0
        var unavailable = 0
        for name in NativelySymbolCatalogue.introduced.keys.sorted() {
            do {
                try NativelyTextStyleResolver.validateSymbolAvailability(name: name, running: running)
            } catch {
                unavailable += 1
                XCTAssertThrowsError(try NativelyTextStyleResolver.systemSymbol(name: name, size: 24, weight: 400))
                continue
            }
            try autoreleasepool {
                let image = try NativelyTextStyleResolver.systemSymbol(name: name, size: 24, weight: 400)
                let reference = try XCTUnwrap(UIImage(systemName: name,
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)), name)
                XCTAssertTrue(image.isSymbolImage, name)
                XCTAssertEqual(image.size, reference.size, name)
                XCTAssertGreaterThan(image.size.width, 0, name)
                XCTAssertGreaterThan(image.size.height, 0, name)
            }
            resolved += 1
        }
        XCTAssertGreaterThan(resolved, 0)
        print("SYMBOL_CATALOGUE_SWEEP resolved=\(resolved) unavailable=\(unavailable)")
    }

    func testSymbolAvailabilityBoundariesAreExplicit() throws {
        // Apple's recorded introduction for 2h is iOS 17.0. These are pure
        // version-policy checks, not evidence of rendering on an iOS 16 device.
        let older = OperatingSystemVersion(majorVersion: 16, minorVersion: 9, patchVersion: 0)
        XCTAssertThrowsError(try NativelyTextStyleResolver.validateSymbolAvailability(name: "2h", running: older)) { error in
            let message = String(describing: error)
            XCTAssertTrue(message.contains("2h"))
            XCTAssertTrue(message.contains("requires iOS 17.0"))
            XCTAssertTrue(message.contains("16.9.0"))
            XCTAssertTrue(message.contains("No substitute"))
        }
        for version in [OperatingSystemVersion(majorVersion: 17, minorVersion: 0, patchVersion: 0),
                        OperatingSystemVersion(majorVersion: 18, minorVersion: 0, patchVersion: 0)] {
            XCTAssertNoThrow(try NativelyTextStyleResolver.validateSymbolAvailability(name: "2h", running: version))
        }
    }

    func testSystemSymbolResolvesTheNamedLiveSymbolAtItsWeight() throws {
        for name in ["square.and.arrow.down", "checkmark", "arrow.left", "arrow.right"] {
            for (wire, weight) in [(400, UIImage.SymbolWeight.regular), (700, .bold)] {
                let image = try NativelyTextStyleResolver.systemSymbol(name: name, size: 24, weight: UInt16(wire))
                let reference = try XCTUnwrap(UIImage(systemName: name,
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: weight)))
                XCTAssertTrue(image.isSymbolImage, name)
                XCTAssertEqual(image.renderingMode, .alwaysTemplate, name)
                XCTAssertEqual(image.size, reference.size, "\(name) \(wire)")
                XCTAssertEqual(pixels(of: image), pixels(of: reference.withRenderingMode(.alwaysTemplate)),
                    "\(name) \(wire)")
            }
        }
        let regular = try NativelyTextStyleResolver.systemSymbol(name: "checkmark", size: 24, weight: 400)
        let bold = try NativelyTextStyleResolver.systemSymbol(name: "checkmark", size: 24, weight: 700)
        XCTAssertNotEqual(pixels(of: regular), pixels(of: bold))
    }

    func testSystemSymbolFailsClosed() {
        let invalid: [(String, Double, UInt16)] = [
            ("natively.not.a.symbol", 24, 400), ("", 24, 400), ("checkmark", 24, 450),
            ("checkmark", 24, 0), ("checkmark", 0, 400), ("checkmark", .nan, 400), ("checkmark", 5000, 400)]
        for (name, size, weight) in invalid {
            XCTAssertThrowsError(try NativelyTextStyleResolver.systemSymbol(name: name, size: size, weight: weight),
                "\(name) \(size) \(weight)")
        }
        XCTAssertNoThrow(try NativelyTextStyleResolver.systemSymbolLabel(#"["checkmark",24,400]"#))
        for descriptor in [#"["checkmark",24]"#, #"["checkmark","24",400]"#, #"[1,24,400]"#,
                           #"["natively.not.a.symbol",24,400]"#, "checkmark"] {
            XCTAssertThrowsError(try NativelyTextStyleResolver.systemSymbolLabel(descriptor), descriptor)
        }
    }

    func testBarItemCarriesTheSymbolAsItsOwnKind() throws {
        let properties: [String: NativelyValue] = [
            "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("square.and.arrow.down"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(24),
            "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
            "buttonSelected": .boolValue(false), "textDirection": .intValue(1)]
        let input = try NativelyMeasurementHost.barItemConfiguration(properties)
        let reference = try XCTUnwrap(UIImage(systemName: "square.and.arrow.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)))
        let image = try XCTUnwrap(input.iconImage)
        XCTAssertTrue(image.isSymbolImage)
        XCTAssertEqual(pixels(of: image), pixels(of: reference.withRenderingMode(.alwaysTemplate)))

        let rejected: [(String, NativelyValue?)] = [
            ("buttonIconMirror", .boolValue(true)), ("buttonIconSelector", .stringValue("x")),
            ("buttonIconCodePoint", .intValue(0xe550)), ("buttonIconFontWeight", .intValue(0)),
            ("buttonIconFontWeight", .intValue(450)), ("buttonIconSymbol", nil),
            ("buttonIconSymbol", .stringValue("")), ("buttonIconSymbol", .stringValue("natively.not.a.symbol")),
            // An icon-font glyph (kind 1) is never rendered on iOS.
            ("buttonIconTag", .intValue(1))]
        for (name, value) in rejected {
            var invalid = properties
            invalid[name] = value
            XCTAssertThrowsError(try NativelyMeasurementHost.barItemConfiguration(invalid), "\(name) \(String(describing: value))")
        }
    }

    /// The open acceptance gate in ADR-0038 depends on containers drawing a fixed
    /// variant as itself in either native direction. This records that on the
    /// running iOS version only; it says nothing about other versions.
    func testFixedDirectionalVariantsAreNotMirroredByNativeContainers() throws {
        guard #available(iOS 17, *) else { throw XCTSkip("Per-view layoutDirection overrides need iOS 17") }
        print("ADAPTIVE_ICON_DIRECTION os=\(UIDevice.current.systemVersion)")
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 300))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        func render(_ name: String, in container: String, direction: UITraitEnvironmentLayoutDirection) throws -> [UInt8] {
            let image = try NativelyTextStyleResolver.systemSymbol(name: name, size: 24, weight: 400)
            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
            parent.backgroundColor = .white
            parent.traitOverrides.layoutDirection = direction
            window.rootViewController!.view.addSubview(parent)
            defer { parent.removeFromSuperview() }
            let crop: CGRect
            switch container {
            case "label":
                let label = UILabel(frame: CGRect(x: 180, y: 30, width: 40, height: 40))
                label.attributedText = NSAttributedString(attachment: NSTextAttachment(image: image))
                label.textColor = .black
                label.textAlignment = .center
                parent.addSubview(label)
                crop = label.frame
            default:
                let button = UIButton(type: .system)
                button.frame = CGRect(x: 180, y: 30, width: 40, height: 40)
                button.setImage(image, for: .normal)
                button.tintColor = .black
                parent.addSubview(button)
                crop = button.frame
            }
            parent.layoutIfNeeded()
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            let rendered = UIGraphicsImageRenderer(bounds: crop, format: format).image { context in
                parent.layer.render(in: context.cgContext)
            }
            return pixels(of: rendered, tint: false)
        }

        // The navigation-bar item is not compared here: on iOS 27 `layer.render`
        // in this package runner does not capture bar content. Its direction is
        // covered by the hosted AppBar flows.
        for container in ["label", "button"] {
            let ltrLeft = try render("arrow.left", in: container, direction: .leftToRight)
            let rtlLeft = try render("arrow.left", in: container, direction: .rightToLeft)
            let ltrRight = try render("arrow.right", in: container, direction: .leftToRight)
            let rtlRight = try render("arrow.right", in: container, direction: .rightToLeft)
            let same = differences(rtlLeft, ltrLeft) + differences(rtlRight, ltrRight)
            let mirrored = differences(rtlLeft, ltrRight) + differences(rtlRight, ltrLeft)
            print("ADAPTIVE_ICON_DIRECTION container=\(container) sameVariant=\(same) mirroredVariant=\(mirrored)")
            XCTAssertGreaterThan(differences(ltrLeft, ltrRight), 0, container)
            XCTAssertLessThan(same * 4, mirrored,
                "\(container): an RTL container must draw arrow.left as arrow.left, not mirror it")
        }
    }

    /// Measurement (`fitButton`) and rendering (the property path a mounted
    /// IconButton uses) build the symbol from one configuration.
    func testIconButtonMeasurementAndRenderingShareTheSymbolConfiguration() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let oldRoot = NativelyIosHost.shared.rootView
        NativelyIosHost.shared.rootView = controller.view
        defer { NativelyIosHost.shared.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()
        var properties: [String: NativelyValue] = [
            "title": .stringValue(""), "enabled": .boolValue(true),
            "buttonFamily": .intValue(2), "buttonStyle": .intValue(1), "buttonMappingVersion": .intValue(4),
            "buttonMetricContext": .intValue(Int64(context.serial)), "buttonDensity": .doubleValue(context.density),
            "buttonResourceIdentity": .stringValue(context.resource), "buttonLocale": .stringValue(context.locale),
            "buttonFontSize": .doubleValue(14), "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400),
            "buttonFontStyle": .intValue(0), "textDirection": .intValue(1), "buttonAlignment": .intValue(0),
            "buttonLinePolicy": .intValue(0), "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
            "buttonPaddingLeft": .doubleValue(0), "buttonPaddingTop": .doubleValue(0),
            "buttonPaddingRight": .doubleValue(0), "buttonPaddingBottom": .doubleValue(0),
            "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("square.and.arrow.down"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(700), "buttonIconSize": .doubleValue(24),
            "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0), "buttonIconMirror": .boolValue(false)]
        let rendered = try NativelyMeasurementHost.buttonConfiguration(properties)
        let reference = try NativelyTextStyleResolver.systemSymbol(name: "square.and.arrow.down", size: 24, weight: 700)
        let image = try XCTUnwrap(rendered.iconImage)
        XCTAssertEqual(image.size, reference.size)
        XCTAssertEqual(pixels(of: image), pixels(of: reference))

        var measured = NativelyMeasurementHost.ButtonConfiguration(title: "", direction: 1)
        measured.family = 2
        measured.profile = 1
        // Match the rendered properties' native-default padding mode (0).
        measured.padding = nil
        measured.iconTag = 3
        measured.iconSymbol = "square.and.arrow.down"
        measured.iconSymbolWeight = 700
        measured.iconSize = 24
        let fitted = try NativelyMeasurementHost.fitButton(measured)
        let button = NativelyMeasurementHost.makeConfiguredButton(rendered)
        defer { button.configurationUpdateHandler = nil }
        let allocated = button.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize,
            withHorizontalFittingPriority: .fittingSizeLevel, verticalFittingPriority: .fittingSizeLevel)
        XCTAssertEqual(fitted.width, allocated.width, accuracy: 0.001)
        XCTAssertEqual(fitted.height, allocated.height, accuracy: 0.001)

        XCTAssertTrue(NativelyMeasurementHost.validButtonProperty("buttonIOSControlSize", .intValue(4)))
        XCTAssertTrue(NativelyMeasurementHost.validButtonProperty("buttonIOSControlSize", .nullValue))
        XCTAssertFalse(NativelyMeasurementHost.validButtonProperty("buttonIOSControlSize", .stringValue("large")))
        XCTAssertFalse(NativelyMeasurementHost.barItemProperties.contains("buttonIOSControlSize"))
        // Canonical property updates retain the button and preserve symbol size.
        properties["buttonMappingVersion"] = .intValue(6)
        properties["buttonIOSControlSize"] = .intValue(4)
        let large = try NativelyMeasurementHost.buttonConfiguration(properties)
        let largeTemplate = NativelyMeasurementHost.makeConfiguredButton(large)
        NativelyMeasurementHost.applyConfiguredButton(button, template: largeTemplate, input: large)
        XCTAssertEqual(button.configuration?.buttonSize, .large)
        XCTAssertEqual(button.configuration?.image?.size, image.size)
        properties["buttonIOSControlSize"] = nil
        let cleared = try NativelyMeasurementHost.buttonConfiguration(properties)
        let defaultTemplate = NativelyMeasurementHost.makeConfiguredButton(cleared)
        NativelyMeasurementHost.applyConfiguredButton(button, template: defaultTemplate, input: cleared)
        XCTAssertEqual(button.configuration?.buttonSize, defaultTemplate.configuration?.buttonSize)
        XCTAssertEqual(button.configuration?.image?.size, image.size)
        properties["buttonIOSControlSize"] = .intValue(5)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(properties))
        properties["buttonIOSControlSize"] = .intValue(4)
        properties["buttonMappingVersion"] = .intValue(5)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(properties))
        properties["buttonIOSControlSize"] = nil
        properties["buttonMappingVersion"] = .intValue(6)

        let beforeStyle = properties
        properties["buttonMappingVersion"] = .intValue(7)
        properties["buttonIOSNativeStyle"] = .boolValue(true)
        properties["buttonIOSAppearance"] = .intValue(3)
        properties["buttonIOSCornerStyle"] = .intValue(1)
        properties["buttonCornerRadius"] = .doubleValue(8)
        properties["buttonBorderWidth"] = .doubleValue(0)
        properties["buttonIOSForegroundHighlighted"] = .colorValue(0xffff0000)
        for (key, value) in properties { XCTAssertTrue(NativelyMeasurementHost.validButtonProperty(key, value), key) }
        let styled = try NativelyMeasurementHost.buttonConfiguration(properties)
        let styledTemplate = NativelyMeasurementHost.makeConfiguredButton(styled)
        NativelyMeasurementHost.applyConfiguredButton(button, template: styledTemplate, input: styled)
        XCTAssertEqual(button.configuration?.cornerStyle, .fixed)
        XCTAssertEqual(button.configuration?.background.cornerRadius, 8)
        XCTAssertEqual(button.configuration?.background.strokeWidth, 0)
        XCTAssertEqual(styled.foregroundStates["Highlighted"], UIColor.red)
        properties["buttonIOSAppearance"] = .intValue(13)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(properties))
        properties["buttonIOSAppearance"] = .intValue(3)
        properties["buttonMappingVersion"] = .intValue(6)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(properties))
        properties = beforeStyle

        // A different weight is a different configuration in both paths.
        properties["buttonIconFontWeight"] = .intValue(400)
        let regular = try NativelyMeasurementHost.buttonConfiguration(properties)
        XCTAssertNotEqual(pixels(of: try XCTUnwrap(regular.iconImage)), pixels(of: image))
        measured.iconSymbolWeight = 450
        XCTAssertThrowsError(try NativelyMeasurementHost.fitButton(measured))

        // ADR-0038: no icon font on iOS, whatever its family.
        var font = properties
        font["buttonIconTag"] = .intValue(1)
        font["buttonIconSymbol"] = nil
        font["buttonIconCodePoint"] = .intValue(0xe550)
        font["buttonIconSelector"] = .stringValue(#"["natively_widgets","MaterialIcons",400,"normal"]"#)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(font))
        font["buttonIconSelector"] = .stringValue(#"[null,"AppIcons",400,"normal"]"#)
        XCTAssertThrowsError(try NativelyMeasurementHost.buttonConfiguration(font))
        var glyph = NativelyMeasurementHost.ButtonConfiguration(title: "", direction: 1)
        glyph.family = 2
        glyph.padding = .zero
        glyph.iconTag = 1
        glyph.iconCodePoint = 0xe550
        glyph.iconSize = 24
        glyph.iconSelector = #"["natively_widgets","MaterialIcons",400,"normal"]"#
        XCTAssertThrowsError(try NativelyMeasurementHost.fitButton(glyph))
    }

    func testStandaloneSymbolWireMeasuresNaturalBoundsAndRejectsInvalidRequests() throws {
        let host = NativelyIosHost.shared
        let oldRoot = host.rootView
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        host.rootView = window.rootViewController!.view
        defer { host.rootView = oldRoot; window.isHidden = true }
        let context = try NativelyMeasurementHost.currentButtonContext()

        func request(_ name: String, _ size: Double, _ weight: UInt16, serial: UInt64? = nil, version: UInt32 = 6) -> [UInt8] {
            var bytes = [UInt8]()
            func number<T: FixedWidthInteger>(_ value: T) {
                var little = value.littleEndian
                withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
            }
            func string(_ value: String) {
                number(UInt16(value.utf8.count)); bytes.append(contentsOf: value.utf8)
            }
            let length = 46 + context.resource.utf8.count + context.locale.utf8.count + name.utf8.count
            number(UInt32(0x4D54414E)); number(version); number(UInt32(1)); number(UInt32(length))
            number(UInt32(length)); number(UInt16(2)); number(UInt16(0)); number(version - 2)
            number(serial ?? context.serial); string(context.resource); string(context.locale)
            number(context.density.bitPattern); string(name); number(size.bitPattern)
            number(weight); number(UInt16(0))
            return bytes
        }
        func exchange(_ request: [UInt8], capacity: Int = 68) -> (Int32, UInt64, [UInt8]) {
            var bytes = [UInt8](repeating: 0xAA, count: capacity)
            var length: UInt64 = 999
            let status = request.withUnsafeBufferPointer { input in
                bytes.withUnsafeMutableBufferPointer { output in
                    natively_ios_measure_text(input.baseAddress, UInt64(input.count), output.baseAddress,
                        UInt64(capacity), &length)
                }
            }
            return (status, length, bytes)
        }
        func integer(_ bytes: [UInt8], _ offset: Int, _ count: Int) -> UInt64 {
            (0..<count).reduce(0) { $0 | UInt64(bytes[offset + $1]) << ($1 * 8) }
        }

        func exchangeWithDiagnostic(_ request: [UInt8], capacity: Int = 256)
            -> (status: Int32, length: UInt64, response: [UInt8], reasonLength: UInt64, diagnostic: [UInt8]) {
            var response = [UInt8](repeating: 0xAA, count: 68)
            var diagnostic = [UInt8](repeating: 0xAA, count: 256)
            var length: UInt64 = 999
            var reasonLength: UInt64 = 999
            let status = request.withUnsafeBufferPointer { input in
                response.withUnsafeMutableBufferPointer { output in
                    diagnostic.withUnsafeMutableBufferPointer { details in
                        natively_ios_measure_text_with_diagnostics_v1(
                            input.baseAddress, UInt64(input.count), output.baseAddress, UInt64(output.count),
                            &length, details.baseAddress, UInt64(capacity), &reasonLength)
                    }
                }
            }
            return (status, length, response, reasonLength, diagnostic)
        }

        let missingSymbol = request("missing.natively.symbol", 24, 400)
        let legacy = exchange(missingSymbol)
        let rejected = exchangeWithDiagnostic(missingSymbol)
        XCTAssertEqual(rejected.status, legacy.0)
        XCTAssertEqual(rejected.length, legacy.1)
        XCTAssertEqual(rejected.response, legacy.2)
        XCTAssertEqual(integer(rejected.diagnostic, 0, 4), UInt64(UInt32(bitPattern: -105)))
        XCTAssertEqual(integer(rejected.diagnostic, 4, 4), 0)
        XCTAssertEqual(integer(rejected.diagnostic, 8, 2), 2)
        XCTAssertEqual(integer(rejected.diagnostic, 10, 2), 0)
        let reason = Array(rejected.diagnostic.dropFirst(16).prefix(Int(integer(rejected.diagnostic, 12, 4))))
        XCTAssertEqual(rejected.reasonLength, UInt64(16 + reason.count))
        XCTAssertEqual(String(decoding: reason, as: UTF8.self), "UIKit could not resolve the requested SF Symbol.")

        let shortBuffer = exchangeWithDiagnostic(missingSymbol, capacity: 17)
        XCTAssertEqual(shortBuffer.status, legacy.0)
        XCTAssertEqual(shortBuffer.response, legacy.2)
        XCTAssertEqual(shortBuffer.reasonLength, 0)
        XCTAssertTrue(shortBuffer.diagnostic.allSatisfy { $0 == 0xAA })

        let validSymbol = request("checkmark", 24, 400)
        let success = exchangeWithDiagnostic(validSymbol)
        XCTAssertEqual(success.status, 0)
        XCTAssertEqual(success.response, exchange(validSymbol).2)
        XCTAssertEqual(success.reasonLength, 0)

        for name in ["square.and.arrow.down", "checkmark", "arrow.left", "arrow.right"] {
            for size in [16.0, 24.0, 48.0] {
                for (weight, nativeWeight) in [(UInt16(400), UIImage.SymbolWeight.regular), (700, .bold)] {
                    let (status, length, bytes) = exchange(request(name, size, weight))
                    XCTAssertEqual(status, 0); XCTAssertEqual(length, 68)
                    XCTAssertEqual(integer(bytes, 20, 2), 2)
                    XCTAssertEqual(integer(bytes, 24, 4), 0)
                    let reference = try XCTUnwrap(UIImage(systemName: name,
                        withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: nativeWeight)))
                    XCTAssertEqual(Double(bitPattern: integer(bytes, 28, 8)), reference.size.width)
                    XCTAssertEqual(Double(bitPattern: integer(bytes, 36, 8)), reference.size.height)
                    XCTAssertEqual(integer(bytes, 60, 8), context.serial)
                }
            }
        }
        let advertised = natively_ios_content_button_measurement_abi_version()
        let current = exchange(request("checkmark", 24, 400, version: advertised))
        XCTAssertEqual(current.0, 0)
        XCTAssertEqual(integer(current.2, 24, 4), 0)
        XCTAssertGreaterThan(Double(bitPattern: integer(current.2, 28, 8)), 0)
        var nextMapping = request("checkmark", 24, 400, version: advertised)
        nextMapping[24] = UInt8(advertised - 1)
        XCTAssertEqual(integer(exchange(nextMapping).2, 24, 4), UInt64(UInt32(bitPattern: -102)))
        XCTAssertEqual(exchange(request("checkmark", 24, 400, version: advertised + 1)).0, -4)

        let (v7Status, v7Length, v7Bytes) = exchange(request("checkmark", 24, 400, version: 7))
        XCTAssertEqual(v7Status, 0)
        XCTAssertEqual(v7Length, 68)
        XCTAssertEqual(integer(v7Bytes, 4, 4), 7)
        XCTAssertEqual(integer(v7Bytes, 24, 4), 0)
        var wrongMapping = request("checkmark", 24, 400, version: 7)
        wrongMapping[24] = 4
        XCTAssertEqual(integer(exchange(wrongMapping).2, 24, 4), UInt64(UInt32(bitPattern: -102)))

        for (input, expected) in [
            (request("missing.natively.symbol", 24, 400), Int32(-105)),
            (request("checkmark", 0, 400), -103),
            (request("checkmark", 24, 450), -103),
            (request("checkmark", 24, 400, serial: context.serial + 1), -104)] {
            let (status, _, bytes) = exchange(input)
            XCTAssertEqual(status, 0)
            XCTAssertEqual(Int32(bitPattern: UInt32(integer(bytes, 24, 4))), expected)
        }
        let (status, length, bytes) = exchange(request("checkmark", 24, 400), capacity: 67)
        XCTAssertEqual(status, -107); XCTAssertEqual(length, 0)
        XCTAssertTrue(bytes.allSatisfy { $0 == 0xAA })
        let malformed = Array(request("checkmark", 24, 400).dropLast())
        let (malformedStatus, malformedLength, untouched) = exchange(malformed)
        XCTAssertNotEqual(malformedStatus, 0); XCTAssertEqual(malformedLength, 0)
        XCTAssertTrue(untouched.allSatisfy { $0 == 0xAA })
    }

    private func differences(_ a: [UInt8], _ b: [UInt8]) -> Int {
        guard a.count == b.count else { return max(a.count, b.count) }
        return zip(a, b).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
    }
}

/// RGBA bytes of an image drawn into a fixed sRGB context.
func pixels(of image: UIImage, tint: Bool = true) -> [UInt8] {
    let format = UIGraphicsImageRendererFormat()
    format.scale = image.scale
    let drawn = UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
        (tint ? image.withTintColor(.black) : image).draw(at: .zero)
    }
    guard let cgImage = drawn.cgImage else { return [] }
    let width = cgImage.width, height = cgImage.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    bytes.withUnsafeMutableBytes { raw in
        guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    return bytes
}
#endif

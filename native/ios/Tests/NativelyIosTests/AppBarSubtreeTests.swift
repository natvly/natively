import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class AppBarSubtreeTests: XCTestCase {
    func testAppBarPaintRejectsMalformedAndIndependentChannels() throws {
        XCTAssertEqual(NativelyAppBarPaint.decode("[1,4279308561,null,0]"),
                       NativelyAppBarPaint(background: 0xff111111, foreground: nil, shadow: 0))
        for invalid in ["{}", "[1]", "[1,null,null,null]", "[2,0,null,null]", "[true,0,null,null]",
                        "[1,true,null,null]", "[1,-1,null,null]", "[1,1.3,null,null]",
                        "[1,4294967296,null,null]", "[1,0,null,null,0]"] {
            XCTAssertNil(NativelyAppBarPaint.decode(invalid), invalid)
        }
    }

    @MainActor
    func testNativeTitleTypographyKeepsOmittedCompactAndExpandedSizes() throws {
        let defaults = UINavigationBarAppearance()
        let input: [String: NativelyValue] = [
            "appBarTitle.fontWeight": .intValue(400),
            "appBarTitle.textColor": .colorValue(0xff112233),
        ]
        let compact = NativelyIosHost.appBarLabelAttributes(input, prefix: "appBarTitle.",
                                                            defaults: defaults.titleTextAttributes)
        let expanded = NativelyIosHost.appBarLabelAttributes(input, prefix: "appBarTitle.",
                                                             defaults: defaults.largeTitleTextAttributes)
        let nativeCompact = try XCTUnwrap(defaults.titleTextAttributes[.font] as? UIFont)
        let nativeExpanded = try XCTUnwrap(defaults.largeTitleTextAttributes[.font] as? UIFont)
        XCTAssertEqual((compact[.font] as? UIFont)?.pointSize, nativeCompact.pointSize)
        XCTAssertEqual((expanded[.font] as? UIFont)?.pointSize, nativeExpanded.pointSize)
        XCTAssertGreaterThan(nativeExpanded.pointSize, nativeCompact.pointSize)
        XCTAssertEqual(compact[.foregroundColor] as? UIColor, NativelyTextStyleResolver.resolveColor(UInt32(0xff112233)))
    }


    func testTitlePlacementClearsWithoutReplacingNativeContentOrBack() {
        let host = NativelyIosHost()
        let item = UINavigationItem(title: "Contact")
        let content = UIView()
        let action = UIBarButtonItem(title: "Call", style: .plain, target: nil, action: nil)
        item.titleView = content
        item.rightBarButtonItem = action
        item.backButtonTitle = "Previous"

        for alignment: Int64? in [1, 2, nil, 1, nil] {
            var properties: [String: NativelyValue] = ["appBarTitle.text": .stringValue("Contact")]
            if let alignment { properties["appBarTitleAlignment"] = .intValue(alignment) }
            _ = host.applyAppBarTitle(item, properties: properties)

            XCTAssertEqual(item.style, alignment == 1 ? .browser : .navigator)
            XCTAssertTrue(item.titleView === content)
            XCTAssertTrue(item.rightBarButtonItem === action)
            XCTAssertEqual(item.backButtonTitle, "Previous")
            XCTAssertEqual(item.title, "Contact")
        }

        _ = host.applyAppBarTitle(item, properties: [:])
        XCTAssertEqual(item.style, .navigator)
        XCTAssertNil(item.title)
        XCTAssertTrue(item.titleView === content, "The existing subtree owner removes composition separately")
        XCTAssertEqual(natively_ios_app_bar_content_abi_version(), 5)
    }

    func testDefaultAvatarFittingKeepsLiveContentAndToolbarOwnership() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native toolbar glass requires iOS 26") }
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2,
            hosted: true, iconTag: 0)
        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        let slot = NativelySubtreeSlot(button: button)
        let root = UIView()
        let badge = UIView()
        root.addSubview(badge)
        root.backgroundColor = .purple
        root.layer.cornerRadius = 16
        slot.attach(root, decorative: true)
        let identity = ObjectIdentifier(button)

        for extent: CGFloat in [32, 40, 24, 32] {
            // Only the native image reservation is empty. The application views
            // remain live descendants and are never projected into that image.
            let reservation = UIGraphicsImageRenderer(size: CGSize(width: extent, height: extent)).image { _ in }
            input.iconImage = reservation.withRenderingMode(.alwaysOriginal)
            let template = NativelyMeasurementHost.makeConfiguredButton(input)
            NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
            let reference = UIButton(type: .system)
            reference.setImage(reservation, for: .normal)
            slot.preferred = reservation.size
            slot.frame.size = slot.intrinsicContentSize
            slot.setNeedsLayout()
            slot.layoutIfNeeded()
            reference.frame.size = reference.intrinsicContentSize
            reference.layoutIfNeeded()

            XCTAssertNil(button.configuration)
            XCTAssertEqual(slot.intrinsicContentSize, reference.intrinsicContentSize)
            XCTAssertEqual(root.frame, reference.imageView?.frame)
            XCTAssertTrue(slot.content === root)
            XCTAssertTrue(badge.superview === root)
            XCTAssertEqual(ObjectIdentifier(button), identity)
            XCTAssertEqual(root.backgroundColor, .purple)
            XCTAssertEqual(root.layer.cornerRadius, 16)
        }
        button.isEnabled = false
        XCTAssertNil(slot.hitTest(CGPoint(x: 16, y: 16), with: nil))
        button.isEnabled = true
        XCTAssertNotNil(slot.hitTest(CGPoint(x: 16, y: 16), with: nil))
    }

    func testBodySlotPreservesOuterFrameAndSoleAccessibleButton() {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.filled()
        configuration.image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 24)).image { _ in }
        button.configuration = configuration
        button.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
        let slot = NativelySubtreeSlot(button: button, body: true)
        button.addSubview(slot)
        slot.frame = button.bounds
        let content = UIView()
        slot.attach(content, decorative: true)
        for extent: CGFloat in [32, 40, 24] {
            slot.preferred = CGSize(width: extent, height: 24)
            button.layoutIfNeeded()
            slot.setNeedsLayout()
            slot.layoutIfNeeded()
            XCTAssertEqual(button.frame.size, CGSize(width: 100, height: 50))
            XCTAssertEqual(slot.frame.size, CGSize(width: 100, height: 50))
            XCTAssertTrue(slot.button === button)
            XCTAssertTrue(slot.superview === button)
            XCTAssertNil(slot.accessibilityElements, "A body overlay must not enumerate its ancestor")
            XCTAssertTrue(button.isAccessibilityElement)
            XCTAssertTrue(content.accessibilityElementsHidden)
            XCTAssertNil(slot.hitTest(CGPoint(x: 10, y: 10), with: nil))
        }
    }

    func testDetachedRootIsReattachedWhenItsViewIsReused() {
        let slot = NativelySubtreeSlot()
        let content = UIView()
        slot.attach(content, decorative: true)
        slot.lastPayload = [1]
        content.removeFromSuperview()
        slot.attach(content, decorative: true)
        XCTAssertNil(slot.lastPayload)
        XCTAssertTrue(content.superview === slot)
        slot.attach(content, decorative: true)
        XCTAssertEqual(slot.subviews.count, 1)
    }

    func testEmptyReservationPreferredGrowthAndCompressedAllocation() {
        let slot = NativelySubtreeSlot()
        let content = UIView()
        slot.attach(content, decorative: true)
        XCTAssertEqual(slot.intrinsicContentSize, .zero)
        XCTAssertTrue(content.accessibilityElementsHidden)
        XCTAssertFalse(content.isUserInteractionEnabled)
        slot.preferred = CGSize(width: 32, height: 32)
        XCTAssertEqual(slot.frame.size, CGSize(width: 32, height: 32))
        XCTAssertEqual(slot.sizeThatFits(CGSize(width: 20, height: 24)), CGSize(width: 20, height: 24))
        slot.frame.size = CGSize(width: 20, height: 24)
        slot.layoutIfNeeded()
        XCTAssertEqual(content.frame, CGRect(x: 0, y: 0, width: 20, height: 24))
        XCTAssertEqual(slot.preferred, CGSize(width: 32, height: 32))
        XCTAssertTrue(slot.clipsToBounds)
        slot.preferred = CGSize(width: 40, height: 32)
        XCTAssertEqual(slot.frame.width, 40)
        XCTAssertTrue(slot.content === content)
    }

    func testNativeButtonInsetsBoundsAndInputRemainOnControl() {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.filled()
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 7, bottom: 5, trailing: 11)
        configuration.image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { _ in }
        button.configuration = configuration
        let slot = NativelySubtreeSlot(button: button)
        let content = UIView()
        slot.attach(content, decorative: false)
        XCTAssertTrue(button.isAccessibilityElement)
        XCTAssertEqual(slot.accessibilityElements?.count, 1)
        slot.preferred = CGSize(width: 32, height: 32)
        XCTAssertGreaterThanOrEqual(slot.intrinsicContentSize.width, 50)
        XCTAssertGreaterThanOrEqual(slot.intrinsicContentSize.height, 40)
        slot.frame.size = CGSize(width: 42, height: 30)
        slot.layoutIfNeeded()
        XCTAssertEqual(button.frame, slot.bounds)
        XCTAssertEqual(content.frame, button.imageView!.frame.intersection(button.bounds))
        XCTAssertEqual(content.bounds.width, 32)
        XCTAssertGreaterThan(content.bounds.height, 22)
        XCTAssertTrue(slot.hitTest(CGPoint(x: 10, y: 10), with: nil) === button)
        button.isEnabled = false
        XCTAssertNil(slot.hitTest(CGPoint(x: 10, y: 10), with: nil))
        XCTAssertTrue(content.accessibilityElementsHidden)
        slot.properties = ["buttonHostedFixedWidth": .doubleValue(60)]
        XCTAssertEqual(slot.intrinsicContentSize.width, 60)
        slot.properties = [:]
        XCTAssertEqual(slot.intrinsicContentSize.width, 50)
    }

    @MainActor
    func testComposedContentUsesNativeImageAllocationInBothToolbarSlots() {
        for leading in [true, false] {
            let page = UIViewController()
            let navigation = UINavigationController(rootViewController: page)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
            window.rootViewController = navigation
            window.makeKeyAndVisible()
            defer { window.isHidden = true }

            let native = UIButton(type: .system)
            var configuration = UIButton.Configuration.filled()
            configuration.image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { _ in }
            native.configuration = configuration
            let nativeItem = UIBarButtonItem(customView: native)
            let button = UIButton(type: .system)
            button.configuration = .filled()
            let slot = NativelySubtreeSlot(button: button)
            let content = UIView()
            slot.attach(content, decorative: false)
            let hostedItem = UIBarButtonItem(customView: slot)
            page.navigationItem.leftBarButtonItem = leading ? hostedItem : nativeItem
            page.navigationItem.rightBarButtonItem = leading ? nativeItem : hostedItem
            navigation.view.layoutIfNeeded()
            slot.layoutIfNeeded()
            XCTAssertEqual(content.bounds.size, .zero, "Initial empty reservation")

            button.configuration = configuration
            slot.preferred = CGSize(width: 32, height: 32)
            navigation.view.setNeedsLayout()
            navigation.view.layoutIfNeeded()
            slot.layoutIfNeeded()
            native.layoutIfNeeded()
            XCTAssertEqual(native.imageView!.bounds.size, CGSize(width: 32, height: 32))
            XCTAssertEqual(content.bounds.size, native.imageView!.bounds.size,
                "Configuration insets are fitting preferences, not the final content rectangle")

            for insets in [NSDirectionalEdgeInsets(top: 3, leading: 7, bottom: 5, trailing: 11),
                NSDirectionalEdgeInsets(top: 20, leading: 25, bottom: 15, trailing: 18),
                UIButton.Configuration.filled().contentInsets] {
                configuration.contentInsets = insets
                native.configuration = configuration
                button.configuration = configuration
                slot.preferred = CGSize(width: 32, height: 32)
                slot.invalidateIntrinsicContentSize()
                slot.frame.size = slot.intrinsicContentSize
                native.invalidateIntrinsicContentSize()
                navigation.view.setNeedsLayout()
                navigation.view.layoutIfNeeded()
                slot.setNeedsLayout()
                slot.layoutIfNeeded()
                native.layoutIfNeeded()
                XCTAssertEqual(content.frame, native.imageView!.frame.intersection(native.bounds))
                XCTAssertTrue(slot.content === content)
                XCTAssertTrue(slot.button === button)
                button.isSelected.toggle()
                button.isEnabled.toggle()
                button.layoutIfNeeded()
                slot.setNeedsLayout()
                slot.layoutIfNeeded()
                XCTAssertEqual(content.frame, button.imageView!.frame.intersection(button.bounds))
            }
        }
    }

    func testCapabilityIsIndependentOfButtonAndSearchCapabilities() {
        if #available(iOS 17.0, *) {
            XCTAssertEqual(natively_ios_app_bar_subtree_abi_version(), 3)
        } else {
            XCTAssertEqual(natively_ios_app_bar_subtree_abi_version(), 2)
        }
    }

    @MainActor
    func testComposedGlyphMatchesMountedUIKitImageAndTint() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native toolbar glass requires iOS 26") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        let page = UIViewController()
        let navigation = UINavigationController(rootViewController: page)
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        for category in [UIContentSizeCategory.small, .large, .accessibilityLarge] {
            for appearance: UInt8 in [0, 1, 9, 10] {
                let referenceSlot = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 48))
                page.navigationItem.rightBarButtonItem = UIBarButtonItem(customView: referenceSlot)
                window.traitOverrides.preferredContentSizeCategory = category
                window.layoutIfNeeded()
                navigation.navigationBar.layoutIfNeeded()

                let symbol = try XCTUnwrap(UIImage(systemName: "phone",
                    withConfiguration: UIImage.SymbolConfiguration(weight: .regular)))
                let reference = UIButton(type: .system)
                referenceSlot.addSubview(reference)
                reference.updateTraitsIfNeeded()
                if appearance == 0 {
                    reference.tintColor = .label
                    reference.setImage(symbol, for: .normal)
                } else {
                    var configuration: UIButton.Configuration =
                        appearance == 1 ? .plain() : appearance == 9 ? .glass() : .prominentGlass()
                    configuration.image = symbol
                    reference.configuration = configuration
                }
                reference.frame.size = reference.intrinsicContentSize
                reference.layoutIfNeeded()
                let referenceImage = try XCTUnwrap(reference.imageView)
                let effectiveCategory = reference.traitCollection.preferredContentSizeCategory

                var input = NativelyMeasurementHost.ButtonConfiguration(title: "", family: 2, hosted: true)
                input.iosAppearance = appearance
                input.iosNativeStyle = appearance != 0
                let (fit, _) = NativelyMeasurementHost.fitComposedSymbol(symbol, input: input,
                    category: effectiveCategory)
                let scope = "appearance \(appearance), requested \(category), effective \(effectiveCategory)"
                XCTAssertEqual(fit.width, referenceImage.bounds.width, accuracy: 0.34, scope)
                XCTAssertEqual(fit.height, referenceImage.bounds.height, accuracy: 0.34, scope)

                input.iconTag = 2
                input.iconImage = UIGraphicsImageRenderer(size: fit).image { _ in }
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                let slot = NativelySubtreeSlot(button: button)
                let label = NativelyLabel(frame: CGRect(origin: .zero, size: fit))
                let root = UIView()
                root.addSubview(label)
                label.hostedGlyph = try NativelyHostedSymbol("[\"phone\",null,null,400,null,1,true]")
                slot.attach(root, decorative: true)
                slot.containingBar = { [weak navigation] in navigation?.navigationBar }
                var offered = false
                slot.boundsChanged = { _, _, _ in offered = true }
                XCTAssertNil(button.window)
                slot.publishBounds()
                XCTAssertFalse(offered, scope)
                XCTAssertNil(slot.glyphContentSizeCategory, scope)
                slot.frame.size = slot.intrinsicContentSize
                page.navigationItem.leftBarButtonItem = UIBarButtonItem(customView: slot)
                navigation.navigationBar.layoutIfNeeded()
                XCTAssertTrue(offered, scope)
                XCTAssertEqual(slot.glyphContentSizeCategory, effectiveCategory, scope)
                slot.preferred = fit
                slot.layoutIfNeeded()
                let image = try XCTUnwrap(label.subviews.first as? UIImageView)
                XCTAssertEqual(image.bounds.size, fit, scope)

                for interfaceStyle in [UIUserInterfaceStyle.light, .dark] {
                    window.overrideUserInterfaceStyle = interfaceStyle
                    input.brightness = interfaceStyle == .dark ? 0 : 1
                    let template = NativelyMeasurementHost.makeConfiguredButton(input)
                    NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
                    reference.overrideUserInterfaceStyle = interfaceStyle
                    window.layoutIfNeeded()
                    for enabled in [true, false, true] {
                        button.isEnabled = enabled
                        reference.isEnabled = enabled
                        button.isSelected.toggle()
                        reference.isSelected = button.isSelected
                        button.updateConfiguration()
                        reference.updateConfiguration()
                        button.layoutIfNeeded()
                        reference.layoutIfNeeded()
                        slot.refreshGlyphs()
                        let tint = try XCTUnwrap(image.tintColor)
                        let expected = try XCTUnwrap(reference.imageView?.tintColor)
                        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
                        var referenceRed: CGFloat = 0, referenceGreen: CGFloat = 0
                        var referenceBlue: CGFloat = 0, referenceAlpha: CGFloat = 0
                        XCTAssertTrue(tint.resolvedColor(with: button.traitCollection)
                            .getRed(&red, green: &green, blue: &blue, alpha: &alpha), scope)
                        XCTAssertTrue(expected.resolvedColor(with: reference.traitCollection)
                            .getRed(&referenceRed, green: &referenceGreen, blue: &referenceBlue,
                                alpha: &referenceAlpha), scope)
                        XCTAssertEqual(red, referenceRed, accuracy: 0.005, scope)
                        XCTAssertEqual(green, referenceGreen, accuracy: 0.005, scope)
                        XCTAssertEqual(blue, referenceBlue, accuracy: 0.005, scope)
                        XCTAssertEqual(alpha, referenceAlpha, accuracy: 0.005, scope)
                        XCTAssertTrue(label.subviews.first === image)
                    }
                }

                label.textColor = .systemPurple
                label.hostedGlyph = try NativelyHostedSymbol("[\"phone\",null,null,400,null,1,false]")
                slot.refreshGlyphs()
                XCTAssertEqual(image.tintColor, .systemPurple, scope)
                XCTAssertEqual(image.bounds.size, fit, scope)
                label.hostedGlyph = nil
                XCTAssertNil(image.superview)
                XCTAssertTrue(label.superview === root)
                page.navigationItem.leftBarButtonItem = nil
            }
        }
    }

    @MainActor
    func testNavigationBarRoutesRealHitToBackingButton() {
        let page = UIViewController()
        let navigation = UINavigationController(rootViewController: page)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let button = UIButton(type: .system)
        button.configuration = .filled()
        button.accessibilityLabel = "Profile"
        let item = UIBarButtonItem(customView: button)
        page.navigationItem.rightBarButtonItem = item
        let slot = NativelySubtreeSlot(button: button)
        item.customView = slot
        slot.attach(UIView(), decorative: false)
        slot.preferred = CGSize(width: 32, height: 32)
        navigation.view.layoutIfNeeded()
        navigation.navigationBar.layoutIfNeeded()
        slot.layoutIfNeeded()
        let point = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: window)
        XCTAssertTrue(window.hitTest(point, with: nil) === button,
            "slot=\(slot.frame) button=\(button.frame) hit=\(String(describing: window.hitTest(point, with: nil)))")
    }
}
#endif

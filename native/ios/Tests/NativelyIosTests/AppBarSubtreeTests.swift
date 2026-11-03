import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class AppBarSubtreeTests: XCTestCase {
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
        XCTAssertEqual(natively_ios_app_bar_subtree_abi_version(), 1)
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

#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

private var handoffEvents: [String] = []
private var handoffInsideEnvironment = false
private var handoffInheritedDuration: TimeInterval = 0

private func recordKeyboardHandoff(
    _ node: UInt64,
    _ type: UnsafePointer<CChar>?,
    _ bytes: UnsafePointer<UInt8>?,
    _ length: UInt64
) {
    guard let type else { return }

    switch String(cString: type) {
    case "__natively_environment__":
        handoffInsideEnvironment = true
        handoffEvents.append("environment entered")
        handoffInsideEnvironment = false
        handoffEvents.append("environment returned")

    case "__natively_runtime_frame__":
        XCTAssertFalse(handoffInsideEnvironment)
        handoffInheritedDuration = UIView.inheritedAnimationDuration
        handoffEvents.append("frame offered")

    default:
        break
    }
}

@MainActor
final class KeyboardGeometryHandoffTests: XCTestCase {
    func testHiddenGuideUsesTheViewportBottomWithoutChangingTheRootGuide() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Requires explicit guide safe-area policy") }

        let host = NativelyIosHost()
        let controller = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer {
            host.reset()
            window.isHidden = true
        }

        let view = try XCTUnwrap(controller.view)
        controller.additionalSafeAreaInsets.bottom = 26
        let rootGuide = view.keyboardLayoutGuide
        rootGuide.usesBottomSafeArea = true
        view.layoutIfNeeded()
        let rootGuideHeight = rootGuide.layoutFrame.height
        XCTAssertGreaterThan(rootGuideHeight, 0)

        host.rootView = view
        view.layoutIfNeeded()

        let observer = try XCTUnwrap(view.subviews.compactMap {
            $0 as? NativelyKeyboardObservation
        }.first)
        observer.observeKeyboardPresentation()
        XCTAssertTrue(view.constraints.contains {
            $0.firstItem === observer && $0.firstAttribute == .top &&
                $0.secondItem === rootGuide && $0.secondAttribute == .top
        }, "Keyboard motion must come from the route window's animated root guide")
        let observedFrame = try XCTUnwrap(observer.dockedGuideFrame(in: window))
        XCTAssertEqual(observedFrame.height, 0)
        XCTAssertEqual(observedFrame.minY, window.convert(view.bounds, from: view).maxY)
        XCTAssertEqual(rootGuide.layoutFrame.height, rootGuideHeight)
        XCTAssertEqual(host.sampleEnvironment().viewInsetsBottom, 0)
        XCTAssertGreaterThanOrEqual(host.sampleEnvironment().viewPaddingBottom, 26)

        host.rootView = nil
        XCTAssertNil(observer.superview)
        XCTAssertNil(observer.dockedGuideFrame(in: window))
        XCTAssertEqual(rootGuide.layoutFrame.height, rootGuideHeight)
    }

    func testDockedKeyboardCoversTheVisibleWidthOfATranslatedPage() throws {
        let host = NativelyIosHost()
        let controller = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.frame = window.bounds
        host.rootView = controller.view

        defer {
            host.reset()
            window.isHidden = true
            window.rootViewController = nil
        }

        let page = UIView(frame: controller.view.bounds)
        controller.view.addSubview(page)
        let observer = try XCTUnwrap(controller.view.subviews.compactMap {
            $0 as? NativelyKeyboardObservation
        }.first)
        let docked = CGRect(x: 0, y: 500, width: 400, height: 300)
        observer.changed?(controller.view.convert(docked, to: nil))

        // UINavigationController slides a full-width page beyond the window
        // during a push/pop. The keyboard covers its exposed width throughout.
        for translation in [-120.0, 120.0] {
            page.transform = CGAffineTransform(translationX: translation, y: 0)
            XCTAssertEqual(host.sampleEnvironment(in: page).viewInsetsBottom, 300)
        }

        page.transform = CGAffineTransform(translationX: 400, y: 0)
        XCTAssertEqual(host.sampleEnvironment(in: page).viewInsetsBottom, 0)
    }

    func testOfferFollowsEnvironmentReturnWithinNativeTransaction() throws {
        let host = NativelyIosHost.shared
        host.reset()

        let controller = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.frame = window.bounds
        host.rootView = controller.view
        controller.view.layoutIfNeeded()

        defer {
            host.reset()
            window.isHidden = true
            window.rootViewController = nil
        }

        let observer = try XCTUnwrap(controller.view.subviews.first {
            $0 is NativelyKeyboardObservation
        } as? NativelyKeyboardObservation)

        handoffEvents = []
        handoffInsideEnvironment = false
        handoffInheritedDuration = 0
        host.eventDispatcher = recordKeyboardHandoff

        UIView.animate(withDuration: 0.4) {
            let docked = CGRect(x: 0, y: 500, width: 400, height: 300)
            observer.changed?(controller.view.convert(docked, to: nil))
        }

        XCTAssertEqual(handoffEvents, [
            "environment entered",
            "environment returned",
            "frame offered",
        ])
        XCTAssertGreaterThan(handoffInheritedDuration, 0)
        XCTAssertEqual(host.lastEnvironmentSnapshot?.viewInsetsBottom, 300)

        observer.changed?(controller.view.convert(CGRect(x: 0, y: 500, width: 400, height: 300), to: nil))
        XCTAssertEqual(handoffEvents.count, 3, "Identical geometry must not offer another frame")
    }
}
#endif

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
        observer.frame = CGRect(x: 0, y: 500, width: 400, height: 300)
        observer.layoutSubviews()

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
            observer.frame = CGRect(x: 0, y: 500, width: 400, height: 300)
            observer.layoutSubviews()
        }

        XCTAssertEqual(handoffEvents, [
            "environment entered",
            "environment returned",
            "frame offered",
        ])
        XCTAssertGreaterThan(handoffInheritedDuration, 0)
        XCTAssertEqual(host.lastEnvironmentSnapshot?.viewInsetsBottom, 300)

        observer.layoutSubviews()
        XCTAssertEqual(handoffEvents.count, 3, "Identical geometry must not offer another frame")
    }
}
#endif

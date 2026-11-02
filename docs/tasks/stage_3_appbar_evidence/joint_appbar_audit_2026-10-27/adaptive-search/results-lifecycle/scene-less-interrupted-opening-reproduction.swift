// Historical unsuitable harness, retained for reproduction only.
// See focused-review-followup.md. Not a production or selected test source.
import XCTest
import UIKit
@testable import NativelyIos

final class SceneLessOpeningReproduction: XCTestCase {
    @MainActor
    func testActualUIKitOpeningReversedBeforePublicActiveCompletesReleasesResults() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow(frame: UIScreen.main.bounds)
        window.frame = UIScreen.main.bounds
        let page = ResultsLifecyclePage()
        let appeared = expectation(description: "Origin page appeared")
        page.appeared = { appeared.fulfill() }
        page.view.backgroundColor = .systemBackground
        let navigation = UINavigationController(rootViewController: page)
        let search = NativelyAppBarSearch()
        search.attach(to: page)
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        navigation.view.layoutIfNeeded()
        wait(for: [appeared], timeout: 5)
        page.appeared = nil
        let delegate = ResultsLifecycleTrace(search)
        search.controller.delegate = delegate
        let released = expectation(description: "UIKit relinquished interrupted search")
        var required = [UInt8]()
        search.emit = { name, bytes in
            print("RESULTS_UIKIT_CALLBACK \(name) \(bytes) active=\(search.controller.isActive) presenter=\(search.controller.presentingViewController != nil)")
            if name == "searchResultsRequired" {
                required.append(bytes[0])
                if bytes == [1] {
                    DispatchQueue.main.async {
                        print("RESULTS_TRACE reverse presenter=\(search.controller.presentingViewController != nil)")
                        search.setActive(false)
                    }
                } else { released.fulfill() }
            }
        }
        search.setActive(true)
        wait(for: [released], timeout: 5)
        XCTAssertEqual(required, [1, 0])
        XCTAssertFalse(search.controller.isActive)
        XCTAssertNil(search.controller.presentingViewController)
        search.teardown()
        window.isHidden = true
    }

}
#if canImport(UIKit)
@MainActor private final class ResultsLifecycleTrace: NSObject, UISearchControllerDelegate {
    let owner: NativelyAppBarSearch
    init(_ owner: NativelyAppBarSearch) { self.owner = owner }
    func willPresentSearchController(_ controller: UISearchController) {
        print("RESULTS_TRACE willPresent active=\(controller.isActive) coordinator=\(controller.transitionCoordinator != nil)")
        owner.willPresentSearchController(controller)
        controller.transitionCoordinator?.animate(alongsideTransition: nil) { context in
            print("RESULTS_TRACE completed cancelled=\(context.isCancelled) active=\(controller.isActive) presented=\(controller.presentingViewController != nil)")
        }
    }
    func didPresentSearchController(_ controller: UISearchController) {
        print("RESULTS_TRACE didPresent active=\(controller.isActive)")
        owner.didPresentSearchController(controller)
    }
    func willDismissSearchController(_ controller: UISearchController) {
        print("RESULTS_TRACE willDismiss active=\(controller.isActive) coordinator=\(controller.transitionCoordinator != nil) presenter=\(controller.presentingViewController != nil)")
        owner.willDismissSearchController(controller)
        controller.transitionCoordinator?.animate(alongsideTransition: nil) { context in
            print("RESULTS_TRACE dismissed cancelled=\(context.isCancelled) active=\(controller.isActive) presented=\(controller.presentingViewController != nil)")
        }
    }
    func didDismissSearchController(_ controller: UISearchController) {
        print("RESULTS_TRACE didDismiss active=\(controller.isActive) presented=\(controller.presentingViewController != nil)")
        owner.didDismissSearchController(controller)
    }
}
#endif

#if canImport(UIKit)
@MainActor private final class ResultsLifecyclePage: UIViewController {
    var appeared: (() -> Void)?
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appeared?()
    }
}
#endif

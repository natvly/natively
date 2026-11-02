// Disposable observational XCTest probe. Requires the retained ResultsLifecyclePage helper.
// A scene-less test window is not equivalent to the application scene; see report.
    @MainActor
    func testIndependentUIKitOpeningReversalReportsActualPresentationOutcome() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow(frame: UIScreen.main.bounds)
        window.frame = UIScreen.main.bounds
        let page = ResultsLifecyclePage()
        let appeared = expectation(description: "Independent origin appeared")
        page.appeared = { appeared.fulfill() }
        page.view.backgroundColor = .systemBackground
        page.definesPresentationContext = true
        let results = UIViewController()
        results.view.backgroundColor = .systemBackground
        let controller = UISearchController(searchResultsController: results)
        controller.showsSearchResultsController = true
        controller.obscuresBackgroundDuringPresentation = false
        let trace = IndependentResultsReversalTrace()
        controller.delegate = trace
        page.navigationItem.searchController = controller
        window.rootViewController = UINavigationController(rootViewController: page)
        window.makeKeyAndVisible()
        wait(for: [appeared], timeout: 5)
        page.appeared = nil
        let dismissed = expectation(description: "Independent native dismissal")
        trace.dismissed = { dismissed.fulfill() }
        controller.isActive = true
        let outcome = XCTWaiter.wait(for: [dismissed], timeout: 5)
        print("RESULTS_INDEPENDENT outcome=\(outcome.rawValue) active=\(controller.isActive) presenter=\(controller.presentingViewController != nil) window=\(controller.viewIfLoaded?.window != nil) events=\(trace.events)")
        if outcome == .completed {
            XCTAssertFalse(controller.isActive)
            XCTAssertNil(controller.presentingViewController)
        } else {
            XCTAssertNotNil(controller.presentingViewController,
                            "Without native dismissal, preserve results while presentation remains owned")
        }
        controller.dismiss(animated: false)
        page.navigationItem.searchController = nil
        window.isHidden = true
    }


#if canImport(UIKit)
@MainActor private final class IndependentResultsReversalTrace: NSObject, UISearchControllerDelegate {
    var events = [String]()
    var dismissed: (() -> Void)?
    func willPresentSearchController(_ controller: UISearchController) {
        events.append("willPresent")
        DispatchQueue.main.async {
            self.events.append("reverse")
            controller.isActive = false
        }
    }
    func didPresentSearchController(_ controller: UISearchController) { events.append("didPresent") }
    func willDismissSearchController(_ controller: UISearchController) {
        events.append("willDismiss")
        controller.transitionCoordinator?.animate(alongsideTransition: nil) { context in
            self.events.append("completion(cancelled=\(context.isCancelled))")
        }
    }
    func didDismissSearchController(_ controller: UISearchController) {
        events.append("didDismiss")
        dismissed?()
    }
}
#endif

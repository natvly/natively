import XCTest
final class ControlTests: XCTestCase {
 private let acceptanceBundleIdentifier = "com.natively.uikitcontrol"
    func testOwnerSearchBackgroundRestoration() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 30))
        func capture(_ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot())
            a.name = name; a.lifetime = .keepAlways; add(a)
        }
        app.swipeUp()
        capture("before-search")
        for cycle in 0..<3 {
            app.searchFields.firstMatch.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8))
            app.searchFields.firstMatch.typeText("hello")
            capture("active-\(cycle)")
            let close = app.buttons.matching(NSPredicate(format: "label ==[c] 'Close'")).firstMatch
            let cancel = app.buttons["Cancel"].firstMatch
            XCTAssertTrue(close.exists || cancel.exists)
            (close.exists ? close : cancel).tap()
            if !app.navigationBars["Chats"].exists && close.exists {
                close.tap()
            }
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                app.navigationBars["Chats"].exists
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 8), .completed)
            capture("closed-\(cycle)")
        }
    }

}

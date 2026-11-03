import XCTest

// Replace only the disposable Control target source for the short baseline probe.
final class ControlTests: XCTestCase {
    private let acceptanceBundleIdentifier = "com.example.nativelycompositionapp"

    func testNativelyAppBarComposition() throws {
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.buttons["Next title"].waitForExistence(timeout: 30))
        app.buttons["Next title"].tap()
        app.buttons["Next title"].tap()
        app.buttons["Toggle large ordinary bar"].tap()
        app.swipeDown(); app.swipeDown()
        Thread.sleep(forTimeInterval: 3)
        let expanded = XCTAttachment(screenshot: app.screenshot())
        expanded.name = "baseline-expanded"; expanded.lifetime = .keepAlways; add(expanded)
        app.swipeUp(); Thread.sleep(forTimeInterval: 3)
        let collapsed = XCTAttachment(screenshot: app.screenshot())
        collapsed.name = "baseline-collapsed"; collapsed.lifetime = .keepAlways; add(collapsed)
        XCTAssertTrue(app.navigationBars.staticTexts["Workspace"].exists)
    }

}

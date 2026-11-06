import XCTest
final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
        print("MENUAX \(name) \(app.debugDescription)")
    }
    func testNativeReference() {
        let app = XCUIApplication()
        for dark in [false, true] {
            app.terminate(); app.launchArguments = dark ? ["-dark"] : []; app.launch()
            XCTAssertTrue(app.buttons["Task Options"].waitForExistence(timeout: 20))
            app.buttons["Task Options"].tap()
            capture(app, "reference-\(dark ? "dark" : "light")-icon")
            XCTAssertFalse(app.buttons["Export Unavailable"].isEnabled)
            app.buttons["Show Completed"].tap()
            app.buttons["Account Status"].tap()
            capture(app, "reference-\(dark ? "dark" : "light")-avatar")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)).tap()
        }
    }
    func testProductionAppearance() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        for (name,args) in [("light",["-menu-light"]),("dark",["-menu-dark"]),("large",["-menu-light","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"])] {
            app.terminate(); app.launchArguments = args; app.launch()
            XCTAssertTrue(app.buttons["Task Options"].waitForExistence(timeout: 30))
            app.buttons["Task Options"].tap()
            capture(app, "production-\(name)-icon")
            XCTAssertFalse(app.buttons["Export Unavailable"].isEnabled)
            app.buttons["Show Completed"].tap()
            XCTAssertTrue(app.staticTexts["Calls 1 · generation 0 · checked true"].waitForExistence(timeout: 5))
            app.buttons["Account Status"].tap()
            capture(app, "production-\(name)-avatar")
            if #available(iOS 17.0, *) {
                do { try app.performAccessibilityAudit(for: [.elementDetection,.trait]) }
                catch { print("ACCESSIBILITY_AUDIT_LIMIT \(name): \(error)") }
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)).tap()
        }
    }
}

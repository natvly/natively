import XCTest
final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        print("MENU STATE \(name): \(app.debugDescription)")
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func exercise(_ id: String, name: String, dark: Bool) {
        let app = XCUIApplication(bundleIdentifier: id)
        app.launchArguments = [dark ? "-menu-dark" : "-menu-light"]
        app.launch()
        XCTAssertTrue(app.buttons["Body menu"].waitForExistence(timeout: 30))
        for (index, trigger) in ["Leading menu", "Action avatar", "Body menu", "Body avatar"].enumerated() {
            app.buttons[trigger].tap()
            XCTAssertTrue(app.buttons["Red command"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["Disabled red"].isEnabled)
            XCTAssertFalse(app.buttons["Disabled green"].isEnabled)
            capture(app, "\(name)-styled-\(index)")
            let row = app.buttons["Disabled red"]
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["Red command"].exists)
            app.buttons["Red command"].tap()
            XCTAssertTrue(app.staticTexts["Selections \(index + 1); styled true; enabled false"].waitForExistence(timeout: 5))
        }
        app.buttons["Toggle enabled"].tap()
        app.buttons["Body menu"].tap()
        XCTAssertTrue(app.buttons["Disabled red"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Disabled red"].isEnabled)
        capture(app, "\(name)-enabled")
        app.buttons["Disabled red"].tap()
        XCTAssertTrue(app.staticTexts["Selections 5; styled true; enabled true"].waitForExistence(timeout: 5))
        app.buttons["Toggle styling"].tap()
        app.buttons["Toggle enabled"].tap()
        app.buttons["Body avatar"].tap()
        XCTAssertTrue(app.buttons["Red command"].waitForExistence(timeout: 5))
        capture(app, "\(name)-cleared")
        XCTAssertFalse(app.buttons["Disabled red"].isEnabled)
        app.buttons["Blue override"].tap()
        XCTAssertTrue(app.staticTexts["Selections 6; styled false; enabled false"].waitForExistence(timeout: 5))
    }
    func testApplicationLight() { exercise("dev.natively.bodymenu", name: "application-light", dark: false) }
    func testApplicationDark() { exercise("dev.natively.bodymenu", name: "application-dark", dark: true) }
    func testReferenceLight() { exercise("dev.natively.bodydriver20261104", name: "reference-light", dark: false) }
    func testReferenceDark() { exercise("dev.natively.bodydriver20261104", name: "reference-dark", dark: true) }
}

import XCTest

final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        print("STYLING AX \(name): \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func exercise(_ app: XCUIApplication, name: String, dark: Bool, rtl: Bool, large: Bool = false) {
        if dark { app.launchArguments.append("-menu-dark") }
        if large { app.launchArguments.append("-menu-large") }
        if !dark { app.launchArguments.append("-menu-light") }
        app.launch()
        XCTAssertTrue(app.buttons["Body menu"].waitForExistence(timeout: 30))
        if rtl { app.buttons["Toggle direction"].tap() }
        capture(app, "\(name)-idle")
        for (index, trigger) in ["Leading menu", "Action avatar", "Body menu", "Body avatar"].enumerated() {
            app.buttons[trigger].tap()
            XCTAssertTrue(app.buttons["Profile"].waitForExistence(timeout: 5), trigger)
            XCTAssertFalse(app.buttons["Disabled export"].isEnabled)
            capture(app, "\(name)-\(index)-styled")
            app.buttons["Profile"].tap()
            XCTAssertTrue(app.staticTexts["Selections \(index + 1); styled true"].waitForExistence(timeout: 5))
        }
        app.buttons["Body menu"].tap()
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Nested profile"].waitForExistence(timeout: 5))
        capture(app, "\(name)-submenu")
        app.buttons["Nested profile"].tap()
        XCTAssertTrue(app.staticTexts["Selections 5; styled true"].waitForExistence(timeout: 5))
        app.buttons["Body avatar"].tap()
        app.buttons["Show completed"].tap()
        app.buttons["Toggle styling"].tap()
        app.buttons["Body avatar"].tap()
        XCTAssertTrue(app.buttons["Profile"].waitForExistence(timeout: 5))
        capture(app, "\(name)-cleared-checked")
        app.buttons["Profile"].tap()
        XCTAssertTrue(app.staticTexts["Selections 6; styled false"].waitForExistence(timeout: 5))
        capture(app, "\(name)-dismissed")
    }

    func testApplicationOverflow() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.bodymenu")
        app.launchArguments = ["-menu-light"]
        app.launch()
        XCTAssertTrue(app.buttons["Toggle overflow"].waitForExistence(timeout: 30))
        app.buttons["Toggle overflow"].tap()
        capture(app, "application-overflow-idle")
        let more = app.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        capture(app, "application-overflow-container")
        app.buttons["Extra menu 0"].tap()
        capture(app, "application-overflow-callback")
        // UIKit owns the native wrapper for an overflowed application menu.
        if !app.buttons["Profile"].exists {
            app.menuItems["Extra menu 0"].tap()
        }
        XCTAssertTrue(app.buttons["Profile"].waitForExistence(timeout: 5))
        capture(app, "application-overflow-styled")
        app.buttons["Profile"].tap()
        XCTAssertTrue(app.staticTexts["Selections 1; styled true"].waitForExistence(timeout: 5))

    }

    func testApplicationLargeRTL()
 { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodymenu"), name: "application-large-rtl", dark: false, rtl: true, large: true) }
    func testReferenceLargeRTL() { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodydriver20261104"), name: "reference-large-rtl", dark: false, rtl: true, large: true) }

    func testApplicationLight() { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodymenu"), name: "application-light", dark: false, rtl: false) }
    func testApplicationDarkRTL() { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodymenu"), name: "application-dark-rtl", dark: true, rtl: true) }
    func testReferenceLight() { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodydriver20261104"), name: "reference-light", dark: false, rtl: false) }
    func testReferenceDarkRTL() { exercise(XCUIApplication(bundleIdentifier: "dev.natively.bodydriver20261104"), name: "reference-dark-rtl", dark: true, rtl: true) }
}

import XCTest

final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        print("DESTRUCTIVE AX \(name): \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func exercise(reference: Bool, dark: Bool) {
        let app = XCUIApplication(bundleIdentifier: reference ? "dev.natively.bodydriver20261104" : "dev.natively.bodymenu")
        app.launchArguments = [dark ? "-menu-dark" : "-menu-light"]
        app.launch()
        XCTAssertTrue(app.buttons["Next mode"].waitForExistence(timeout: 30))
        let name = "\(reference ? "reference" : "application")-\(dark ? "dark" : "light")"
        var calls = 0
        for mode in 0...3 {
            app.buttons["Body menu"].tap()
            XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
            capture(app, "\(name)-m\(mode)")
            XCTAssertFalse(app.buttons["Disabled delete"].isEnabled)
            XCTAssertFalse(app.buttons["Disabled styled"].isEnabled)
            app.buttons["Disabled delete"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["Delete"].exists)
            app.buttons["Styled delete"].tap()
            calls += 1
            XCTAssertTrue(app.staticTexts["Selections \(calls); mode \(mode); tick 0"].exists)
            for label in ["Leading menu", "Action avatar", "Body avatar"] {
                app.buttons[label].tap()
                app.buttons["Delete"].tap()
                calls += 1
                XCTAssertTrue(app.staticTexts["Selections \(calls); mode \(mode); tick 0"].exists)
            }
            app.buttons["Body menu"].tap()
            app.buttons["More"].tap()
            capture(app, "\(name)-m\(mode)-submenu")
            app.buttons["Nested delete"].tap()
            calls += 1
            XCTAssertTrue(app.staticTexts["Selections \(calls); mode \(mode); tick 0"].exists)
            app.buttons["Next mode"].tap()
        }
        if !reference {
            app.buttons["Update avatar"].tap()
            app.buttons["Action avatar"].tap()
            app.buttons["Explicit icon"].tap()
            calls += 1
            XCTAssertTrue(app.staticTexts["Selections \(calls); mode 0; tick 1"].exists)
        }
        capture(app, name + "-final")
    }

    func testApplicationLight() { exercise(reference: false, dark: false) }
    func testApplicationDark() { exercise(reference: false, dark: true) }
    func testReferenceLight() { exercise(reference: true, dark: false) }
    func testReferenceDark() { exercise(reference: true, dark: true) }
}

import XCTest

final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        print("VARIANT AX \(name): \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func exercise(dark: Bool = false, large: Bool = false) {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.bodymenu")
        app.launchArguments = [dark ? "-menu-dark" : "-menu-light"] + (large ? ["-menu-large"] : [])
        app.launch()
        XCTAssertTrue(app.buttons["Next variant"].waitForExistence(timeout: 30))
        let name = "application-\(dark ? "dark" : "light")\(large ? "-large" : "")"
        var calls = 0
        for profile in 1...4 {
            capture(app, "\(name)-p\(profile)-default")
            for label in ["Body ordinary", "Body menu", "Leading menu", "Action ordinary", "Action menu", "Avatar ordinary", "Avatar menu"] {
                app.buttons[label].tap()
                if label.contains("menu") { app.buttons[label + " select"].tap() }
                calls += 1
                XCTAssertTrue(app.staticTexts["Calls \(calls); profile \(profile); mode 0; tick 0"].exists)
            }
            for mode in 1...5 {
                app.buttons["Next style"].tap()
                capture(app, "\(name)-p\(profile)-m\(mode)")
                if mode == 2 {
                    app.buttons["Body menu"].tap()
                    app.buttons["Body menu select"].tap()
                    calls += 1
                }
                if mode == 4 {
                    for label in ["Body ordinary", "Body menu", "Leading menu", "Action ordinary", "Action menu", "Avatar ordinary", "Avatar menu", "Natively Button"] {
                        let button = app.buttons[label]
                        XCTAssertFalse(button.isEnabled, label)
                        button.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
                    }
                    XCTAssertTrue(app.staticTexts["Calls \(calls); profile \(profile); mode 4; tick 0"].exists)
                }
            }
            app.buttons["Next style"].tap()
            app.buttons["Next variant"].tap()
        }
        app.buttons["Update avatar"].tap()
        capture(app, name + "-avatar-update")
        app.buttons["Toggle direction"].tap()
        app.buttons["Avatar menu"].tap()
        app.buttons["Avatar menu select"].tap()
        calls += 1
        capture(app, name + "-rtl")
        XCTAssertTrue(app.staticTexts["Calls \(calls); profile 1; mode 0; tick 1"].exists)
        app.buttons["Natively Button"].tap()
        calls += 1
        XCTAssertTrue(app.staticTexts["Calls \(calls); profile 1; mode 0; tick 1"].exists)
    }

func testColorComparison() {
    let app = XCUIApplication(bundleIdentifier: "dev.natively.bodymenu")
    app.launchArguments = ["-menu-light"]
    app.launch()
    XCTAssertTrue(app.buttons["Next style"].waitForExistence(timeout: 30))
    app.buttons["Next style"].tap()
    app.buttons["Next style"].tap()
    for profile in 1...4 {
        capture(app, "color-p\(profile)-m2")
        app.buttons["Next variant"].tap()
    }
}

    func testVariantsLight() { exercise() }
    func testVariantsDark() { exercise(dark: true) }
    func testVariantsLarge() { exercise(large: true) }

    func testReferenceLight() { reference() }
    func testReferenceDark() { reference(dark: true) }
    private func reference(dark: Bool = false) {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.bodydriver20261104")
        app.launchArguments = [dark ? "-menu-dark" : "-menu-light"]
        app.launch()
        XCTAssertTrue(app.buttons["Next variant"].waitForExistence(timeout: 20))
        for profile in 1...4 {
            for mode in 0...5 {
                capture(app, "reference-\(dark ? "dark" : "light")-p\(profile)-m\(mode)")
                if mode == 2 {
                    app.buttons["Body ordinary"].tap()
                    app.buttons["Body menu"].tap()
                    app.buttons["Body menu select"].tap()
                }
                if mode == 4 { XCTAssertFalse(app.buttons["Body menu"].isEnabled) }
                app.buttons["Next style"].tap()
            }
            app.buttons["Next variant"].tap()
        }
    }
}

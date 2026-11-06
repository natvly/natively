import XCTest

final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        print("BUTTON AX \(name): \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func exercise(reference: Bool = false, baseline: Bool = false, dark: Bool = false, large: Bool = false) {
        let app = XCUIApplication(bundleIdentifier: reference ? "dev.natively.bodydriver20261104" : "dev.natively.bodymenu")
        app.launchArguments = [dark ? "-menu-dark" : "-menu-light"] + (large ? ["-menu-large"] : [])
        app.launch()
        XCTAssertTrue(app.buttons["Next style"].waitForExistence(timeout: 30))
        let name = "\(reference ? "reference" : baseline ? "before" : "after")-\(dark ? "dark" : "light")\(large ? "-large" : "")"
        capture(app, name + "-idle")
        if baseline { return }
        for (index, label) in ["Font20", "Plus20", "Red plus", "Override", "Children", "L", "A"].enumerated() {
            app.buttons[label].tap()
            XCTAssertTrue(app.staticTexts["Calls \(index + 1); mode 0"].waitForExistence(timeout: 3))
        }
        app.buttons["Next style"].tap()
        capture(app, name + "-updated")
        app.buttons["Next style"].tap()
        capture(app, name + "-cleared")
        app.buttons["Next style"].tap()
        XCTAssertFalse(app.buttons["Plus20"].isEnabled)
        capture(app, name + "-disabled")
        app.buttons["Next style"].tap()
        app.buttons["Toggle direction"].tap()
        capture(app, name + "-rtl")
        app.buttons["Red plus"].tap()
        XCTAssertTrue(app.staticTexts["Calls 8; mode 0"].waitForExistence(timeout: 3))
    }
    func testBefore() { exercise(baseline: true) }
    func testAfterLight() { exercise() }
    func testAfterDark() { exercise(dark: true) }
    func testAfterLarge() { exercise(large: true) }
    func testReferenceLight() { exercise(reference: true) }
    func testReferenceDark() { exercise(reference: true, dark: true) }
    func testReferenceLarge() { exercise(reference: true, large: true) }

    private func disabledInput(reference: Bool) {
        let app = XCUIApplication(bundleIdentifier: reference ? "dev.natively.bodydriver20261104" : "dev.natively.bodymenu")
        app.launchArguments = ["-menu-light"]
        app.launch()
        XCTAssertTrue(app.buttons["Next style"].waitForExistence(timeout: 30))
        for _ in 0..<3 { app.buttons["Next style"].tap() }
        XCTAssertTrue(app.staticTexts["Calls 0; mode 3"].waitForExistence(timeout: 3))
        for label in ["Font20", "Plus20", "Red plus", "L", "A"] {
            let button = app.buttons[label]
            XCTAssertFalse(button.isEnabled)
            button.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.staticTexts["Calls 0; mode 3"].exists)
        }
        capture(app, reference ? "reference-disabled-input" : "application-disabled-input")
    }

    func testApplicationDisabledInput() { disabledInput(reference: false) }
    func testReferenceDisabledInput() { disabledInput(reference: true) }
}

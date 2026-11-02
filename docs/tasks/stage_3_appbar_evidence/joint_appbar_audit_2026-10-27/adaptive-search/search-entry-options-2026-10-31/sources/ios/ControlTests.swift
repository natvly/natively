import XCTest

final class ControlTests: XCTestCase {
    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testNativeOptions() throws {
        let modes = ProcessInfo.processInfo.environment["PROBE_MODES"]?.split(separator: ",").map(String.init) ?? ["custom", "icon-dark", "stacked-dark"]
        for mode in modes {
            let app = XCUIApplication(bundleIdentifier: "com.natively.uikitcontrol")
            app.launchArguments = ["-mode", mode]
            app.launch()
            XCTAssertTrue(app.staticTexts["Your workspace"].waitForExistence(timeout: 10))
            shot("\(mode)-idle")
            let field = app.searchFields.firstMatch
            if mode.hasPrefix("custom") {
                app.buttons["Open search"].tap()
            } else if field.exists && field.isHittable {
                field.tap()
            } else {
                let button = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'search'")).firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 5), app.debugDescription)
                button.tap()
            }
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8), "\(mode) keyboard: \(app.debugDescription)")
            let editing = app.searchFields.firstMatch
            editing.typeText("report")
            XCTAssertTrue(app.staticTexts["Annual report"].waitForExistence(timeout: 5))
            shot("\(mode)-editing")
            // Proposal probe verifies entry/filtering/selection. The headless host reports an off-screen keyboard; it cannot establish software-key submission.
            app.tables["Search results"].cells.firstMatch.tap()
            XCTAssertTrue(app.staticTexts["Opened Annual report"].waitForExistence(timeout: 8))
            shot("\(mode)-dismissed")
            let text = XCTAttachment(string: app.debugDescription)
            text.name = "\(mode)-hierarchy"
            text.lifetime = .keepAlways
            add(text)
            app.terminate()
        }
    }
}

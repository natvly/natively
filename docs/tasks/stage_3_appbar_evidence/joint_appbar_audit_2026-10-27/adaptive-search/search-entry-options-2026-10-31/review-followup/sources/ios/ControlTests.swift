import XCTest

final class ControlTests: XCTestCase {
    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testNativeOptions() throws {
        let modes = ProcessInfo.processInfo.environment["PROBE_MODES"]?.split(separator: ",").map(String.init) ?? ["titlefield"]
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
            guard app.keyboards.firstMatch.waitForExistence(timeout: 8) else {
                shot("\(mode)-no-keyboard")
                XCTFail("\(mode) keyboard absent: \(app.debugDescription)")
                app.terminate()
                continue
            }
            let keyboard = app.keyboards.firstMatch
            let screen = XCUIScreen.main.screenshot().image.size
            print("REVIEW mode=\(mode) keyboard=\(keyboard.frame) screen=\(screen) field=\(app.searchFields.firstMatch.frame)")
            shot("\(mode)-keyboard")
            let editing = app.searchFields.firstMatch
            editing.typeText("report")
            XCTAssertTrue(app.staticTexts["Annual report"].waitForExistence(timeout: 5))
            shot("\(mode)-editing")
            let key = keyboard.buttons["Search"]
            if key.exists && key.isHittable { key.tap() }
            shot("\(mode)-results")
            app.tables["Search results"].cells.firstMatch.tap()
            XCTAssertTrue(app.staticTexts["Opened Annual report"].waitForExistence(timeout: 8))
            XCTAssertFalse(app.tables["Search results"].exists)
            shot("\(mode)-dismissed")
            let text = XCTAttachment(string: app.debugDescription)
            text.name = "\(mode)-hierarchy"
            text.lifetime = .keepAlways
            add(text)
            // Reuse the same native field/controller after its completed dismissal.
            if mode.hasPrefix("titlefield") {
                XCTAssertTrue(app.searchFields.firstMatch.isHittable)
                app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'house' OR label == 'Home'")).firstMatch.tap()
                XCTAssertTrue(app.staticTexts["Home selected"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.buttons["New"].isHittable)
                app.buttons["New"].tap()
                XCTAssertTrue(app.staticTexts["New selected"].waitForExistence(timeout: 5))
                app.searchFields.firstMatch.tap()
                XCTAssertTrue(app.tables["Search results"].waitForExistence(timeout: 5))
                shot("\(mode)-reopened")
            }
            app.terminate()
        }
    }
}

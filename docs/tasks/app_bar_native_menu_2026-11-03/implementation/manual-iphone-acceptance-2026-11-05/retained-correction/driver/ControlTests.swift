import XCTest
import UIKit

final class ControlTests: XCTestCase {
    func testRetainedIconAvatarMenu() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.bodymenu")
        app.launch()
        XCTAssertTrue(app.buttons["A leading icon"].waitForExistence(timeout: 30))
        capture(app, "initial-icon")
        select(app, trigger: "A leading icon", count: 1)
        select(app, trigger: "A action avatar", count: 2)

        app.buttons["Swap AppBar icon and avatar"].tap()
        XCTAssertTrue(app.buttons["A leading avatar"].waitForExistence(timeout: 4))
        capture(app, "retained-avatar")
        select(app, trigger: "A leading avatar", count: 3)
        select(app, trigger: "A action icon", count: 4)
        capture(app, "retained-avatar-selected")

        app.buttons["Replace callbacks"].tap()
        select(app, trigger: "A top body icon", count: 5, generation: 1)
        app.buttons["Swap AppBar icon and avatar"].tap()
        select(app, trigger: "A leading icon", count: 6, generation: 1)
        select(app, trigger: "A action avatar", count: 7, generation: 1)
        capture(app, "both-slots-restored")

        app.buttons["Toggle enabled"].tap()
        for name in ["A leading icon", "A action avatar", "A top body icon", "A top body avatar"] {
            XCTAssertFalse(app.buttons[name].isEnabled, name)
        }
        app.buttons["A leading icon"].tap()
        XCTAssertFalse(app.buttons["A leading icon select"].exists)
        app.buttons["Toggle enabled"].tap()
        select(app, trigger: "A action avatar", count: 8, generation: 1)
        capture(app, "restored-after-disabled")
    }

    private func select(_ app: XCUIApplication, trigger: String, count: Int, generation: Int = 0) {
        XCTAssertTrue(app.buttons[trigger].waitForExistence(timeout: 4))
        app.buttons[trigger].tap()
        let row = app.buttons[trigger + " select"]
        XCTAssertTrue(row.waitForExistence(timeout: 4), trigger)
        if trigger == "A leading avatar" { capture(app, "retained-avatar-open") }
        row.tap()
        let status = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "generation \(generation) selections \(count)")).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 4), "Exactly one current selection for \(trigger)")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        print("TRACE \(Date().timeIntervalSince1970) \(name) \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

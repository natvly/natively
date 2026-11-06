import XCTest
final class ControlTests: XCTestCase {
    func testRetainedMenus() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        for (index, label) in ["Schedule callback update", "Schedule action removal", "Schedule menu disable", "Schedule owner removal"].enumerated() {
            app.terminate(); app.launch()
            let schedule = app.buttons[label]
            XCTAssertTrue(schedule.waitForExistence(timeout: 30))
            if !schedule.isHittable { app.swipeUp() }
            schedule.tap()
            app.buttons["Task Options"].tap()
            Thread.sleep(forTimeInterval: 9)
            let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "retained-\(index)"; shot.lifetime = .keepAlways; add(shot)
            print("RETAINEDAX \(index) \(app.debugDescription)")
            let row = app.buttons["Show Completed"].firstMatch
            if index < 2 && row.exists { row.tap() }
            else if row.exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.85)).tap() }
            app.swipeDown()
            let status = index == 0 ? "Calls 1 · generation 1 · checked true" : "Calls 0 · generation 0 · checked false"
            XCTAssertTrue(app.staticTexts[status].waitForExistence(timeout: 10), status)
            if index == 3 { XCTAssertFalse(app.buttons["Task Options"].exists) }
        }
    }
}

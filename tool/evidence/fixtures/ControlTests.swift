import XCTest

final class ControlTests: XCTestCase {
    func testToolingInput() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Increment"].waitForExistence(timeout: 10))
        print("BUTTON_COMPARISON_READY")
        Thread.sleep(forTimeInterval: 2)
        app.buttons["Increment"].tap()
        XCTAssertEqual(app.buttons["Increment"].label, "Count 1")
        let field = app.textFields["Tooling input"]
        field.tap()
        field.typeText("migration")
        XCTAssertEqual(field.value as? String, "migration")
        print("FG_THEME dark")
        Thread.sleep(forTimeInterval: 2)
        print("FG_CAPTURE native-input")
        print("FG_PRESS native-input")
        Thread.sleep(forTimeInterval: 3)
        print("PASS native tooling input")
    }
}

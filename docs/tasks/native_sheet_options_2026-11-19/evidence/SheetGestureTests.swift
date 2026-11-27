import XCTest

final class SheetGestureTests: XCTestCase {
    func testNativeSheetGesturesKeyboardAndAccessibility() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { XCUIDevice.shared.orientation = .portrait; app.terminate() }
        XCTAssertTrue(app.buttons["Routed configured"].waitForExistence(timeout: 15))
        app.buttons["Routed configured"].tap()
        XCTAssertTrue(app.buttons["Return 42"].waitForExistence(timeout: 10))
        let field = app.textFields.firstMatch
        field.tap()
        field.typeText(" native input")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 8))
        app.buttons["Rebuild content"].tap()
        XCTAssertTrue(app.staticTexts["Sheet content rebuilds: 1"].waitForExistence(timeout: 5))
        XCTAssertTrue((field.value as? String)?.contains("native input") == true)
        app.buttons["Return 42"].tap()
        XCTAssertTrue(app.staticTexts["Completed: 1 result: 42"].waitForExistence(timeout: 8))
        app.buttons["Custom detent"].tap()
        XCTAssertTrue(app.buttons["Return 42"].waitForExistence(timeout: 10))
        let grabber = app.buttons["Sheet Grabber"]
        XCTAssertTrue(grabber.isHittable)
        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.width > app.frame.height }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [landscape], timeout: 8), .completed)
        XCTAssertTrue(grabber.isHittable)
        XCTAssertGreaterThan(grabber.frame.midY, app.frame.height * 0.4)
        XCTAssertLessThan(grabber.frame.midY, app.frame.height)
        XCUIDevice.shared.orientation = .portrait
        let portrait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in app.frame.height > app.frame.width }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [portrait], timeout: 8), .completed)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: app.frame.midX, dy: app.frame.height * 0.15)))
        XCTAssertTrue(app.staticTexts["Sheet end"].isHittable)
        grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: app.frame.midX, dy: app.frame.height - 5)))
        XCTAssertTrue(app.staticTexts["Completed: 2 result: null"].waitForExistence(timeout: 10))
    }
}

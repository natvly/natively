import XCTest

final class ControlTests: XCTestCase {
    func testCircularProgressActualInput() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.terminate(); app.launch()
        func tap(_ text: String) {
            XCTAssertTrue(app.buttons[text].waitForExistence(timeout: 10), app.debugDescription)
            if !app.buttons[text].isHittable { app.swipeUp() }
            app.buttons[text].tap()
        }
        func capture(_ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot())
            a.name = name; a.lifetime = .keepAlways; add(a)
        }
        func appearance(_ style: String) throws {
            let request = "/tmp/progress7-appearance-" + style
            try style.write(toFile: request, atomically: true, encoding: .utf8)
            let deadline = Date().addingTimeInterval(10)
            while !FileManager.default.fileExists(atPath: request + "-done") && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
            XCTAssertTrue(FileManager.default.fileExists(atPath: request + "-done"))
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(app.buttons["Next value"].waitForExistence(timeout: 30))
        print("PROGRESS_INITIAL_AX \(app.debugDescription)")
        capture("progress-ios-light")
        tap("Style / clear"); capture("progress-ios-styled"); tap("Style / clear")
        tap("Light / dark"); try appearance("dark"); capture("progress-ios-dark")
        tap("Light / dark"); try appearance("light"); capture("progress-ios-light-restored")
        tap("LTR / RTL"); capture("progress-ios-rtl"); tap("LTR / RTL")
        tap("Text scale"); capture("progress-ios-large-text"); tap("Text scale")
        tap("Next value"); tap("Arm status update"); tap("Overflow")
        let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 10), app.debugDescription)
        more.tap()
        print("PROGRESS_OVERFLOW_AX \(app.debugDescription)")
        let status = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Uploading, Step 1'")).firstMatch
        XCTAssertTrue(status.waitForExistence(timeout: 5), "Passive status must remain readable in native overflow")
        XCTAssertFalse(status.isEnabled)
        status.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Uploading: step 1; activations 0"].exists)
        XCTAssertTrue(app.staticTexts["Uploading: step 2; activations 0"].waitForExistence(timeout: 12))
        XCTAssertTrue(status.exists, "UIKit open-menu status is a snapshot")
        capture("progress-ios-overflow-snapshot")
        app.typeKey(XCUIKeyboardKey.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Uploading: step 2; activations 0"].exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.7)).tap()
        more.tap()
        let updated = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Uploading, Step 2'")).firstMatch
        XCTAssertTrue(updated.waitForExistence(timeout: 5)); XCTAssertFalse(updated.isEnabled)
        capture("progress-ios-overflow-updated")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.7)).tap()
        tap("Overflow"); tap("Save")
        XCTAssertTrue(app.staticTexts["Uploading: step 2; activations 1"].waitForExistence(timeout: 5))
        tap("Callback / enabled"); XCTAssertFalse(app.buttons["Save"].isEnabled)
        tap("Callback / enabled"); tap("Save")
        XCTAssertTrue(app.staticTexts["Uploading: step 2; activations 11"].waitForExistence(timeout: 5))
        tap("Remove / insert"); capture("progress-ios-removed"); tap("Remove / insert")
        tap("Navigate"); XCTAssertTrue(app.buttons["Return"].waitForExistence(timeout: 10)); capture("progress-ios-detail"); tap("Return")
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Search documents"].waitForExistence(timeout: 10))
        capture("progress-ios-search")
        print("PROGRESS_SEARCH_AX \(app.debugDescription)")
    }
}

import XCTest

final class ControlTests: XCTestCase {
    func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func enterReport(_ app: XCUIApplication) {
        for letter in ["r", "e", "p", "o", "r", "t"] {
            let key = app.keyboards.keys.matching(NSPredicate(format: "label ==[c] %@", letter)).firstMatch
            XCTAssertTrue(key.isHittable, app.debugDescription)
            key.tap()
        }
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
    }

    func resultsVisible(_ app: XCUIApplication) -> Bool {
        let predicate = NSPredicate { _, _ in
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Result '")).allElementsBoundByIndex.contains { $0.isHittable }
        }
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 8) == .completed
    }

    func testCorrectionsDart() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 15), app.debugDescription)
        shot("correction-idle")
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        app.searchFields.firstMatch.tap()
        let keyboardVisible = NSPredicate { _, _ in
            let keyboard = app.keyboards.firstMatch
            return keyboard.exists && keyboard.frame.intersects(app.windows.firstMatch.frame) && keyboard.buttons["Search"].isHittable
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: keyboardVisible, object: nil)], timeout: 8), .completed, app.debugDescription)
        enterReport(app)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        print("KEYBOARD \(app.keyboards.firstMatch.frame) Search=\(app.keyboards.buttons["Search"].frame)")
        shot("correction-first-keyboard")
        print("CORRECTION first \(app.debugDescription)")
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 0.05,
            thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)))
        let gone = NSPredicate { _, _ in !app.keyboards.firstMatch.exists }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: nil)], timeout: 6), .completed, app.debugDescription)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        shot("correction-scrolled-keyboard-hidden")
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.keyboards.buttons["Search"].isHittable, app.debugDescription)
        app.keyboards.buttons["Search"].tap()
        shot("correction-submitted")
        app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        shot("correction-first-dismissed")
        for cycle in 1...3 {
            app.buttons["Open search"].tap()
            XCTAssertTrue(resultsVisible(app), app.debugDescription)
            shot("correction-reopen-\(cycle)")
            print("CORRECTION reopen=\(cycle) \(app.debugDescription)")
            app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        }
        app.buttons["Retention true"].tap()
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        shot("correction-dispose-first")
        app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        shot("correction-dispose-reopen")
        app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
        XCTAssertTrue(app.textFields["Ordinary editor"].waitForExistence(timeout: 8))
        app.textFields["Ordinary editor"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)).press(forDuration: 0.05,
            thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: nil)], timeout: 6), .completed, app.debugDescription)
        shot("correction-ordinary-drag")
    }

    func testCorrectionsReference() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.uikitcontrol")
        app.launchArguments = ["-mode", "correction"]
        app.launch()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 15), app.debugDescription)
        shot("correction-idle")
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        app.searchFields.firstMatch.tap()
        let keyboardVisible = NSPredicate { _, _ in
            let keyboard = app.keyboards.firstMatch
            return keyboard.exists && keyboard.frame.intersects(app.windows.firstMatch.frame) && keyboard.buttons["Search"].isHittable
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: keyboardVisible, object: nil)], timeout: 8), .completed, app.debugDescription)
        enterReport(app)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        print("KEYBOARD \(app.keyboards.firstMatch.frame) Search=\(app.keyboards.buttons["Search"].frame)")
        shot("correction-first-keyboard")
        print("CORRECTION first \(app.debugDescription)")
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).press(forDuration: 0.05,
            thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.32)))
        let gone = NSPredicate { _, _ in !app.keyboards.firstMatch.exists }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: nil)], timeout: 6), .completed, app.debugDescription)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        shot("correction-scrolled-keyboard-hidden")
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.keyboards.buttons["Search"].isHittable, app.debugDescription)
        app.keyboards.buttons["Search"].tap()
        shot("correction-submitted")
        app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        shot("correction-first-dismissed")
        for cycle in 1...3 {
            app.buttons["Open search"].tap()
            XCTAssertTrue(resultsVisible(app), app.debugDescription)
            shot("correction-reopen-\(cycle)")
            print("CORRECTION reopen=\(cycle) \(app.debugDescription)")
            app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        }
    }

    func testCorrectionsIntegratedDark() throws {
        continueAfterFailure = false
        for native in [true, false] {
            let app = XCUIApplication(bundleIdentifier: native ? "com.natively.uikitcontrol" : "com.natively.acceptance.searchacceptance")
            if native { app.launchArguments = ["-mode", "correction"] }
            app.launch()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 15))
            // Keep appBar placement for this matched dark comparison.
            shot("integrated-dark-\(native ? "reference" : "dart")-idle")
            for cycle in 0..<3 {
                app.buttons["Open search"].tap()
                XCTAssertTrue(resultsVisible(app), app.debugDescription)
                shot("integrated-dark-\(native ? "reference" : "dart")-open-\(cycle)")
                if cycle == 0 {
                    app.searchFields.firstMatch.tap()
                    XCTAssertTrue(app.keyboards.keys.matching(NSPredicate(format: "label ==[c] 'r'")).firstMatch.waitForExistence(timeout: 6))
                    enterReport(app)
                    shot("integrated-dark-\(native ? "reference" : "dart")-typing")
                    let window = app.windows.firstMatch
                    window.coordinate(withNormalizedOffset: CGVector(dx:0.5,dy:0.62)).press(forDuration:0.05, thenDragTo:window.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.32)))
                    XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in !app.keyboards.firstMatch.exists },object:nil)],timeout:6),.completed)
                }
                app.buttons.matching(NSPredicate(format:"label MATCHES[c] 'close'")).firstMatch.tap()
                XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout:8))
            }
            shot("integrated-dark-\(native ? "reference" : "dart")-closed")
        }
    }

    func testCorrectionsRapidReversal() throws {
        continueAfterFailure = false
        for native in [true, false] {
            let app = XCUIApplication(bundleIdentifier: native ? "com.natively.uikitcontrol" : "com.natively.acceptance.searchacceptance")
            if native { app.launchArguments = ["-mode", "correction"] }
            app.launch()
            XCTAssertTrue(app.buttons["Reverse opening"].waitForExistence(timeout: 15), app.debugDescription)
            for cycle in 0..<2 {
                app.buttons["Reverse opening"].tap()
                let hidden = NSPredicate { _, _ in app.buttons["Open search"].isHittable && !app.searchFields.firstMatch.isHittable }
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: hidden, object: nil)], timeout: 8), .completed, app.debugDescription)
                shot("reversed-\(native ? "reference" : "dart")-\(cycle)")
                app.buttons["Open search"].tap()
                XCTAssertTrue(resultsVisible(app), app.debugDescription)
                shot("reversal-reopened-\(native ? "reference" : "dart")-\(cycle)")
                app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
                XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
            }
        }
    }

}

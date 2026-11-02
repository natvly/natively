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
        XCTAssertFalse(modes.isEmpty, "An empty mode list must not pass acceptance")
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
            XCTAssertTrue(editing.isHittable, app.debugDescription)
            editing.typeText("report")
            XCTAssertTrue(app.staticTexts["Annual report"].waitForExistence(timeout: 5))
            shot("\(mode)-editing")
            let key = keyboard.buttons["Search"]
            XCTAssertTrue(key.exists && key.isHittable, app.debugDescription)
            key.tap()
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
    func testDartEntries() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.staticTexts["Search entries"].waitForExistence(timeout: 15), app.debugDescription)
        let modes = ProcessInfo.processInfo.environment["PROBE_MODES"]?.split(separator: ",").map(String.init) ?? ["adaptive automatic", "adaptive appBar", "icon automatic", "icon appBar", "field automatic", "field appBar", "none automatic", "none appBar"]
        XCTAssertFalse(modes.isEmpty, "An empty mode list must not pass acceptance")
        for mode in modes {
            let select = app.buttons[mode]
            XCTAssertTrue(select.waitForExistence(timeout: 5), app.debugDescription)
            select.tap()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8), app.debugDescription)
            shot("dart-\(mode)-idle")
            if mode.hasPrefix("none") {
                app.buttons["Open search"].tap()
            } else if app.searchFields.firstMatch.exists && app.searchFields.firstMatch.isHittable {
                app.searchFields.firstMatch.tap()
            } else {
                let search = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Search documents' OR label == 'Search'")).firstMatch
                XCTAssertTrue(search.waitForExistence(timeout: 5), app.debugDescription)
                search.tap()
            }
            let nativeEditor = app.searchFields.firstMatch
            XCTAssertTrue(nativeEditor.waitForExistence(timeout: 8), app.debugDescription)
            let ready = NSPredicate { _, _ in app.searchFields.allElementsBoundByIndex.contains { $0.isHittable } }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: nil)], timeout: 8), .completed, app.debugDescription)
            print("ENTRY before typing mode=\(mode) fields=\(app.searchFields.allElementsBoundByIndex.map { "\($0.frame) \($0.value ?? "nil") hittable=\($0.isHittable)" })")
            app.typeText("report")
            // A delivered tap targets the currently editing native field, not
            // the separate idle field retained by inline hosting.
            let editing = app.searchFields.allElementsBoundByIndex.first {
                ($0.value as? String) == "report" && $0.isHittable
            }
            XCTAssertNotNil(editing, app.debugDescription)
            editing?.tap()
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(keyboard.waitForExistence(timeout: 8), app.debugDescription)
            let screen = XCUIScreen.main.screenshot().image.size
            print("ENTRY mode=\(mode) keyboard=\(keyboard.frame) screen=\(screen)")
            XCTAssertTrue(keyboard.frame.intersects(CGRect(origin: .zero, size: screen)), "Visible software keyboard must intersect captured screen")
            shot("dart-\(mode)-keyboard")
            let submit = keyboard.buttons["Search"]
            XCTAssertTrue(submit.waitForExistence(timeout: 5) && submit.isHittable, app.debugDescription)
            submit.tap()
            XCTAssertTrue(app.staticTexts["Submitted 1 report"].waitForExistence(timeout: 8), app.debugDescription)
            XCTAssertTrue(app.buttons["report report result"].waitForExistence(timeout: 8), app.debugDescription)
            shot("dart-\(mode)-results")
            app.buttons["report report result"].tap()
            XCTAssertTrue(app.staticTexts["Activated 1"].waitForExistence(timeout: 5), app.debugDescription)
            app.buttons["Close search"].tap()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8), app.debugDescription)
            shot("dart-\(mode)-dismissed")
            app.buttons["Open search"].tap()
            XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8), app.debugDescription)
            shot("dart-\(mode)-reopened")
            app.buttons["Remove page"].tap()
            XCTAssertTrue(app.staticTexts["Search entries"].waitForExistence(timeout: 10), app.debugDescription)
        }
        app.terminate()
    }
    func testDartInlineRTLAndLargerText() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.buttons["field appBar"].waitForExistence(timeout: 15))
        app.buttons["field appBar"].tap()
        XCTAssertTrue(app.buttons["Change direction"].waitForExistence(timeout: 8))
        app.buttons["Change direction"].tap()
        XCTAssertTrue(app.staticTexts["Dark false RTL true"].waitForExistence(timeout: 8))
        app.buttons["Change theme"].tap()
        XCTAssertTrue(app.staticTexts["Dark true RTL true"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.searchFields.firstMatch.isHittable)
        shot("dart-inline-rtl-larger-dark-idle")
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8))
        app.typeText("report")
        let editing = app.searchFields.allElementsBoundByIndex.first {
            ($0.value as? String) == "report" && $0.isHittable
        }
        XCTAssertNotNil(editing, app.debugDescription)
        editing?.tap()
        let keyboard = app.keyboards.firstMatch
        let screen = XCUIScreen.main.screenshot().image.size
        let ready = NSPredicate { _, _ in
            keyboard.exists && keyboard.frame.intersects(CGRect(origin: .zero, size: screen)) &&
                keyboard.buttons["Search"].isHittable
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: nil)], timeout: 8), .completed, app.debugDescription)
        shot("dart-inline-rtl-larger-dark-keyboard")
        let key = keyboard.buttons["Search"]
        key.tap()
        XCTAssertTrue(app.staticTexts["Submitted 1 report"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["report report result"].isHittable)
        shot("dart-inline-rtl-larger-dark-results")
        app.buttons["report report result"].tap()
        XCTAssertTrue(app.staticTexts["Activated 1"].waitForExistence(timeout: 8))
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 8))
        shot("dart-inline-rtl-larger-dark-dismissed")
        app.buttons["Return home"].tap()
        XCTAssertTrue(app.staticTexts["Search entries"].waitForExistence(timeout: 8))
        app.terminate()
    }

    func testDartDirectUpdatesAndCustomTriggers() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.buttons["none automatic"].waitForExistence(timeout: 15))
        app.buttons["none automatic"].tap()
        XCTAssertTrue(app.buttons["Open leading"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.searchFields.firstMatch.exists, "none has no idle field")
        app.buttons["Open leading"].tap()
        XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8))
        let editor = app.searchFields.firstMatch
        XCTAssertTrue(editor.isHittable)
        app.typeText("report")
        XCTAssertTrue(app.buttons["report report result"].waitForExistence(timeout: 8))
        shot("direct-light-editing")
        app.buttons["Change active style"].tap()
        shot("direct-explicit-style")
        app.buttons["Change active style"].tap()
        app.buttons["Change active theme"].tap()
        shot("direct-dark-cleared-style")
        XCTAssertTrue(app.buttons["report report result"].isHittable)
        app.buttons["Change active theme"].tap()
        editor.tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "error")
        XCTAssertTrue(app.staticTexts["Unable to load documents"].waitForExistence(timeout: 8), app.debugDescription)
        shot("direct-error")
        editor.tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "empty")
        XCTAssertTrue(app.staticTexts["No documents"].waitForExistence(timeout: 8))
        shot("direct-empty")
        editor.tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "team")
        XCTAssertTrue(app.buttons["team report result"].waitForExistence(timeout: 8))
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        let action = app.buttons.matching(NSPredicate(format: "label == 'add' OR label == 'plus' OR label == 'Add'")).firstMatch
        XCTAssertTrue(action.exists && action.isHittable, app.debugDescription)
        action.tap()
        XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8))
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Retention false"].waitForExistence(timeout: 8))
        app.buttons["Retention false"].tap()
        app.buttons["Open search"].tap()
        XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8))
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        app.buttons["Open search"].tap()
        XCTAssertTrue(app.buttons["Close search"].waitForExistence(timeout: 8))
        shot("direct-retained-reopen")
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Inspect counts"].waitForExistence(timeout: 8))
        app.buttons["Inspect counts"].tap()
        XCTAssertTrue(app.staticTexts["Mounts 3 disposals 2"].waitForExistence(timeout: 8), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Submission 0 activation 0 leading 1 action 1"].exists)
        app.buttons["Retention true"].tap()
        app.buttons["Inspect counts"].tap()
        XCTAssertTrue(app.staticTexts["Mounts 3 disposals 3"].waitForExistence(timeout: 8), app.debugDescription)
        app.buttons["Return home"].tap()
        XCTAssertTrue(app.buttons["Direct sheet"].waitForExistence(timeout: 8))
        app.buttons["Direct sheet"].tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        app.buttons["Open search"].tap()
        XCTAssertTrue(app.buttons["Remove page"].waitForExistence(timeout: 8))
        app.buttons["Remove page"].tap()
        XCTAssertTrue(app.staticTexts["Search entries"].waitForExistence(timeout: 10))
        shot("direct-sheet-removed")
        app.terminate()
    }

}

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
            let frame = key.frame
            XCTAssertTrue(app.windows.firstMatch.frame.contains(frame), "Key is off-screen: \(frame)")
            app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
        }
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
    }

    func resultsVisible(_ app: XCUIApplication) -> Bool {
        let predicate = NSPredicate { _, _ in
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Result '")).allElementsBoundByIndex.contains { $0.isHittable }
        }
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 8) == .completed
    }

    func testKeyboardPolicies() throws { try keyboardPolicies(reference: false) }
    func testKeyboardPoliciesReference() throws { try keyboardPolicies(reference: true) }
    func keyboardPolicies(reference: Bool) throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: reference ? "com.natively.uikitcontrol" : "com.natively.acceptance.searchacceptance")
        for policy in ["manual", "onDrag", "interactive"] {
            if reference { app.launchArguments = ["-mode", "correction", "-keyboardPolicy", policy] }
            app.launch()
            if !reference {
                XCTAssertTrue(app.buttons["Policy \(policy)"].waitForExistence(timeout:15), app.debugDescription)
                app.buttons["Policy \(policy)"].tap()
            }
            let open = app.buttons[reference ? "Open search" : "Open programmatically"]
            XCTAssertTrue(open.waitForExistence(timeout:10)); open.tap()
            XCTAssertTrue(resultsVisible(app), app.debugDescription)
            app.searchFields.firstMatch.tap()
            XCTAssertTrue(app.keyboards.buttons["Search"].waitForExistence(timeout:8))
            enterReport(app)
            shot("policy-\(reference ? "native" : "dart")-\(policy)-keyboard")
            let window = app.windows.firstMatch
            let top = app.keyboards.firstMatch.frame.minY
            let start = window.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:220,dy:top-120))
            // AX keyboard bounds exclude the candidate strip. This short drag ends
            // above that strip; it tests on-drag dismissal without crossing the keyboard.
            let partial = window.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:220,dy:top-65))
            start.press(forDuration:0.05,thenDragTo:partial,withVelocity:120,thenHoldForDuration:0.2)
            func visible() -> Bool { app.keyboards.buttons["Search"].isHittable }
            shot("policy-\(reference ? "native" : "dart")-\(policy)-short-release")
            if policy == "onDrag" {
                XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in !visible() },object:nil)],timeout:6),.completed)
            } else { XCTAssertTrue(visible(), app.debugDescription) }
            if policy == "interactive" {
                let down = window.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:220,dy:app.keyboards.firstMatch.frame.minY-120))
                down.press(forDuration:0.05,thenDragTo:window.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.96)),withVelocity:150,thenHoldForDuration:0.4)
                XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in !visible() },object:nil)],timeout:6),.completed)
                shot("policy-\(reference ? "native" : "dart")-interactive-completed")
            }
            XCTAssertTrue(app.searchFields.matching(NSPredicate(format:"value ==[c] 'report'")).firstMatch.exists)
            app.terminate()
        }
    }

    func testInteractivePartialReference() throws { try interactivePartial(reference: true) }
    func testInteractivePartialDart() throws { try interactivePartial(reference: false) }

    func interactivePartial(reference: Bool) throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: reference ? "com.natively.uikitcontrol" : "com.natively.acceptance.searchacceptance")
        if reference { app.launchArguments = ["-mode", "correction", "-keyboardPolicy", "interactive"] }
        app.launch()
        if !reference {
            XCTAssertTrue(app.buttons["Policy interactive"].waitForExistence(timeout: 15))
            app.buttons["Policy interactive"].tap()
        }
        let open = app.buttons[reference ? "Open search" : "Open programmatically"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        open.tap()
        XCTAssertTrue(resultsVisible(app))
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.keyboards.buttons["Search"].waitForExistence(timeout: 8))
        // Coordinate taps use the currently observed public key bounds. The
        // software keyboard must remain visible; editor typeText can hide it.
        enterReport(app)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        app.searchFields.firstMatch.tap()
        let softwareKeyboard = NSPredicate { _, _ in
            app.keyboards.firstMatch.frame.intersects(app.windows.firstMatch.frame) && app.keyboards.buttons["Search"].isHittable
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: softwareKeyboard, object: nil)], timeout: 8), .completed)
        let window = app.windows.firstMatch
        let keyboardTop = app.keyboards.firstMatch.frame.minY
        let start = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 220, dy: keyboardTop - 120))
        let partial = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 220, dy: keyboardTop + 15))
        print("INTERACTIVE_PARTIAL reference=\(reference) keyboardTop=\(keyboardTop) start=\(keyboardTop - 120) end=\(keyboardTop + 15)")
        shot("interactive-partial-before")
        // The independent native run establishes this downward release dismisses.
        // Continuous upward reversal requires a multi-segment touch driver; this
        // straight-path XCTest gesture does not claim cancellation coverage.
        start.press(forDuration: 0.05, thenDragTo: partial, withVelocity: 60, thenHoldForDuration: 1)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !app.keyboards.buttons["Search"].isHittable }, object: nil)], timeout: 6), .completed)
        XCTAssertTrue(app.searchFields.matching(NSPredicate(format: "value ==[c] 'report'")).firstMatch.exists)
        shot("interactive-partial-released")
        app.searchFields.firstMatch.tap()
        XCTAssertTrue(app.keyboards.buttons["Search"].isHittable)
        app.keyboards.buttons["Search"].tap()
        shot("interactive-keyboard-reopened-and-submitted")
        app.terminate()
    }

    func testOwnerNativeSpacing() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.uikitcontrol")
        app.launchArguments = ["-mode", "correction"]
        app.launch()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 10))
        shot("owner-reference-idle")
        for cycle in 0..<3 {
            app.buttons["Open search"].tap()
            XCTAssertTrue(resultsVisible(app), app.debugDescription)
            shot("owner-reference-open-\(cycle)")
            print("OWNERREFERENCE cycle=\(cycle) \(app.debugDescription)")
            app.buttons["Close search"].tap()
            XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        }
    }

    func testOwnerSpacing() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.staticTexts["Chats"].waitForExistence(timeout: 20), app.debugDescription)
        shot("owner-idle")
        print("OWNER idle \(app.debugDescription)")
        for cycle in 0..<3 {
            let open = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'search'")).firstMatch
            XCTAssertTrue(open.isHittable, app.debugDescription)
            open.tap()
            let row = app.staticTexts["Item 0"]
            XCTAssertTrue(row.waitForExistence(timeout: 8), app.debugDescription)
            shot("owner-open-\(cycle)")
            print("OWNER cycle=\(cycle) \(app.debugDescription)")
            if cycle == 0 {
                app.searchFields.firstMatch.tap()
                XCTAssertTrue(app.keyboards.buttons["Search"].waitForExistence(timeout: 5), app.debugDescription)
                shot("owner-keyboard")
                app.keyboards.buttons["Search"].tap()
                shot("owner-submitted")
            }
            let close = app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch
            XCTAssertTrue(close.isHittable, app.debugDescription)
            close.tap()
            XCTAssertTrue(app.staticTexts["Chats"].waitForExistence(timeout: 8))
        }
    }

    func testDirectNativeRetainedOffset() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.uikitcontrol")
        app.launchArguments = ["-mode", "correction-direct"]
        app.launch()
        for cycle in 0..<2 {
            XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 8))
            app.searchFields.firstMatch.tap()
            XCTAssertTrue(resultsVisible(app))
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 360))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 210)))
            shot("direct-native-reopened-\(cycle)")
            print("DIRECT_NATIVE cycle=\(cycle) \(app.debugDescription)")
            if cycle == 0 {
                let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.8))
                let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.3))
                for _ in 0..<9 { start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 600, thenHoldForDuration: 0.1) }
                XCTAssertTrue(app.staticTexts["Result 39"].isHittable)
                shot("direct-native-bottom")
            }
            let close = app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch
            XCTAssertTrue(close.isHittable, app.debugDescription)
            close.tap()
        }
        app.terminate()
    }

    func testOwnerBottomSpacing() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.acceptance.searchacceptance")
        app.launch()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 20))
        let open = app.searchFields.firstMatch
        open.tap()
        XCTAssertTrue(app.staticTexts["Item 0"].waitForExistence(timeout: 8))
        // Empty query disables Search. Start above the actual keyboard and use
        // the owner's onDrag list policy instead of tapping a disabled key.
        XCTAssertTrue(app.keyboards.firstMatch.frame.minY > 400)
        let surface = app.windows.firstMatch
        surface.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 360))
            .press(forDuration: 0.05, thenDragTo: surface.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 210)))
        let keyboardHidden = NSPredicate { _, _ in !app.keyboards.buttons["Search"].isHittable }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: keyboardHidden, object: nil)], timeout: 8), .completed)
        shot("owner-current-top")
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.80))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.30))
        var drags = 0
        while !app.staticTexts["Item 49"].isHittable && drags < 24 {
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 900, thenHoldForDuration: 0.1)
            drags += 1
        }
        XCTAssertTrue(app.staticTexts["Item 49"].isHittable, app.debugDescription)
        // Two further native drags reach and release the real end, rather than
        // assuming the last label becoming visible proves end padding.
        for _ in 0..<2 {
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 300, thenHoldForDuration: 0.1)
        }
        shot("owner-current-bottom")
        print("OWNERBOTTOM drags=\(drags) \(app.debugDescription)")
        app.buttons.matching(NSPredicate(format: "label MATCHES[c] 'close'")).firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 8))
        open.tap()
        let reopenedKeyboard = NSPredicate { _, _ in app.keyboards.buttons["Search"].isHittable }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: reopenedKeyboard, object: nil)], timeout: 8), .completed)
        XCTAssertTrue(app.keyboards.firstMatch.frame.minY > 400)
        surface.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 360))
            .press(forDuration: 0.05, thenDragTo: surface.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 300, dy: 210)))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: keyboardHidden, object: nil)], timeout: 8), .completed)
        XCTAssertTrue(app.staticTexts["Item 49"].isHittable, app.debugDescription)
        shot("owner-current-bottom-retained-reopen")
        app.terminate()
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
            XCTAssertTrue(app.buttons["Annual report result"].waitForExistence(timeout:8), app.debugDescription)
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
        XCTAssertTrue(app.buttons["Annual report result"].waitForExistence(timeout:8), app.debugDescription)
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
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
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
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Retention false"].waitForExistence(timeout: 8))
        app.buttons["Retention false"].tap()
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Open search"].waitForExistence(timeout: 8))
        app.buttons["Open search"].tap()
        XCTAssertTrue(resultsVisible(app), app.debugDescription)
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

import XCTest
import UIKit

final class ControlTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "dev.natively.example.chat")


    func testReaderNativeShort() {
        runReaderNative(long: false)
    }

    func testReaderNativeLong() {
        runReaderNative(long: true)
    }

    private func runReaderNative(long: Bool) {
        continueAfterFailure = false
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.chat.keyboardprobe")
        probe.terminate()
        probe.launchArguments = long ? ["--long"] : []
        probe.launch()
        let editor = probe.textViews["probe-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        editor.typeText("Observed keyboard draft\nSecond line")
        XCTAssertTrue(probe.keyboards.firstMatch.exists)
        let start = probe.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = probe.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: probe.frame.midX, dy: editor.frame.maxY + 10))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 1.0)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        if long {
            if !probe.keyboards.firstMatch.exists { editor.tap() }
            let bottom = probe.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
            start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
            editor.tap()
            XCTAssertTrue(probe.keyboards.firstMatch.exists)
        }
    }


    func testReaderLongCurrent() {
        continueAfterFailure = false
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        development("Load older messages")
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Observed keyboard draft\nSecond line")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("reader-long-start")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: editor.frame.maxY + 10))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 1.0)
        capture("reader-long-partial-released")
        if !app.keyboards.firstMatch.exists { editor.tap() }
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        capture("reader-long-dismissed")
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.value as? String, "Observed keyboard draft\nSecond line")
        capture("reader-long-reopened")
    }

    func testVisibleKeyboardPrerequisite() {
        continueAfterFailure = false
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        editor.tap()
        let visible = NSPredicate { _, _ in editor.frame.maxY < 700 }
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))
        capture("keyboard-visible-prerequisite")
    }

    func testHumanHistoryPrerequisite() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        development("Load older messages")
        for _ in 0..<3 { app.scrollViews.firstMatch.swipeDown() }

        let newest = app.textViews.matching(NSPredicate(format: "value BEGINSWITH %@", "Perfect")).firstMatch
        XCTAssertFalse(newest.isHittable)
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("History reversal draft")
        let visible = NSPredicate { _, _ in editor.frame.maxY < 700 }
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))

        let candidates = app.textViews.allElementsBoundByIndex.filter {
            let text = $0.value as? String ?? ""
            return text != "History reversal draft" && text.count > 25 && $0.frame.minY > 180 && $0.frame.maxY < editor.frame.minY
        }
        XCTAssertFalse(candidates.isEmpty)
        print("HUMAN_HISTORY_ANCHOR value=\(candidates[0].value ?? "") frame=\(candidates[0].frame)")
        capture("human-history-reversal-before")
    }

    func testMatchedNativeBackWithoutCount() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--native-back"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        let native = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        native.name = "matched-uikit-no-count"
        native.lifetime = .keepAlways
        add(native)
        print("MATCHED_UIKIT\n\(probe.debugDescription)")
        probe.terminate()

        app.terminate()
        app.launchEnvironment.removeValue(forKey: "DYLD_INSERT_LIBRARIES")
        app.launch()
        tap("Open garden chat")
        capture("matched-natively-no-count")
        print("MATCHED_NATIVELY\n\(app.debugDescription)")
    }

    func testIntegratedTitlePlacement() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "DYLD_INSERT_LIBRARIES")
        app.launch()
        tap("Open garden chat")
        let name = app.staticTexts["Robin Oak"].firstMatch
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        XCTAssertLessThan(name.frame.minX, 160)
        XCTAssertGreaterThanOrEqual(name.frame.minX, back.frame.maxX)
        capture("title-leading-normal-light")
        XCUIDevice.shared.appearance = .dark
        capture("title-leading-normal-dark")
        development("Larger text (1.6×): false")
        capture("title-leading-large-dark")
        XCTAssertTrue(name.exists)
        XCTAssertTrue(app.staticTexts["Online"].exists)
        development("RTL layout: false")
        capture("title-leading-large-rtl-dark")
        development("Narrow body (280): false")
        capture("title-leading-large-rtl-narrow-dark")
        XCUIDevice.shared.appearance = .light
        capture("title-leading-large-rtl-narrow-light")
        development("Narrow body (280): true")
        development("RTL layout: true")
        development("Larger text (1.6×): true")
        menu("Chat details")
        capture("title-details")
        back.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        capture("title-return")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let finish = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: finish)
        XCTAssertTrue(app.buttons["Open garden chat"].waitForExistence(timeout: 8))
        capture("title-native-back-completed")
    }

    func testHeaderLocalScale() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "DYLD_INSERT_LIBRARIES")
        app.launch()
        tap("Open garden chat")
        capture("header-scale-normal-dark")
        development("Larger text (1.6×): false")
        capture("header-scale-large-dark")
        let name = app.staticTexts["Robin Oak"].firstMatch
        XCTAssertTrue(name.exists)
        XCTAssertTrue(app.staticTexts["Online"].exists)
        XCUIDevice.shared.appearance = .light
        capture("header-scale-large-light")
        development("Larger text (1.6×): true")
        capture("header-scale-cleared-light")
        XCTAssertEqual(app.buttons.matching(identifier: "Call and chat options").count, 1)
    }

    func testTitleInteractiveCancellation() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment.removeValue(forKey: "DYLD_INSERT_LIBRARIES")
        app.launch()
        tap("Open garden chat")
        capture("title-before-interactive-cancel")

        let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.45))
        let partial = app.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.45))
        origin.press(forDuration: 0.1, thenDragTo: partial,
                     withVelocity: .slow, thenHoldForDuration: 0.8)
        XCTAssertTrue(app.buttons["Call and chat options"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Open garden chat"].isHittable)
        capture("title-after-interactive-cancel")

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Open garden chat"].waitForExistence(timeout: 5))
        capture("title-after-native-back-tap")
    }

    func testChatDismissInsideCommit() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Visible native commit draft\nSecond line ")
        editor.tap()
        let visible = NSPredicate { _, _ in editor.frame.maxY < 700 }
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        capture("commit-dismiss-before")
        app.keyboards.keys["q"].tap()
        let hidden = NSPredicate { _, _ in editor.frame.minY > 800 }
        expectation(for: hidden, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(editor.value as? String, "Visible native commit draft\nSecond line q")
        capture("commit-dismiss-after")
        editor.tap()
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        editor.typeText(" retained")
        let updated = editor.value as? String ?? ""
        XCTAssertTrue(updated.contains("Visible native commit draft\nSecond line q"))
        XCTAssertTrue(updated.contains(" retained"))
        XCTAssertEqual(updated.count, "Visible native commit draft\nSecond line q retained".count)
        capture("commit-dismiss-reopened")
    }

    func testChatOlderDismissInsideCommit() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        development("Load older messages")
        for _ in 0..<3 { app.scrollViews.firstMatch.swipeDown() }
        let newest = app.textViews.matching(NSPredicate(format: "value BEGINSWITH %@", "Perfect")).firstMatch
        XCTAssertFalse(newest.isHittable)
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Visible native commit draft\nSecond line ")
        editor.tap()
        let visible = NSPredicate { _, _ in editor.frame.maxY < 700 }
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        capture("commit-dismiss-before")
        app.keyboards.keys["q"].tap()
        let hidden = NSPredicate { _, _ in editor.frame.minY > 800 }
        expectation(for: hidden, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(editor.value as? String, "Visible native commit draft\nSecond line q")
        capture("commit-dismiss-after")
        editor.tap()
        expectation(for: visible, evaluatedWith: editor)
        waitForExpectations(timeout: 5)
        editor.typeText(" retained")
        let updated = editor.value as? String ?? ""
        XCTAssertTrue(updated.contains("Visible native commit draft\nSecond line q"))
        XCTAssertTrue(updated.contains(" retained"))
        XCTAssertEqual(updated.count, "Visible native commit draft\nSecond line q retained".count)
        capture("commit-dismiss-reopened")
    }

    func testPassiveBackCount() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light

        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        for arguments in [
            ["--browser", "--native-back"],
            ["--browser", "--passive-count"],
            ["--browser", "--passive-count", "--count-plain"],
        ] {
            probe.terminate()
            probe.launchArguments = arguments
            probe.launch()
            XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
            probe.buttons["Open title probe"].tap()
            XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))

            print("PASSIVE_NORMAL \(arguments)\n\(probe.debugDescription)")
            let normal = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            normal.name = "passive-normal-\(arguments.joined(separator: "-"))"
            normal.lifetime = .keepAlways
            add(normal)

            probe.buttons["Record"].tap()
            let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
            back.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: 15, dy: 22)).press(forDuration: 3)
            print("PASSIVE_RELEASE \(arguments)\n\(probe.debugDescription)")
        }
    }

    func testPassiveCountTargeting() {
        continueAfterFailure = false
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--browser", "--passive-count", "--count-plain"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))

        let count = probe.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 98, dy: 84))
        count.tap()
        XCTAssertTrue(probe.buttons["Browser"].exists, "Passive count does not activate native Back")
        count.press(forDuration: 2)
        XCTAssertTrue(probe.buttons["Browser"].exists, "Passive count does not open native Back history")
        let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
        back.tap()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 5))
        print("PASSIVE_COUNT_TARGETING nativeBack=44x44; count center tap/hold does not activate or open history; native arrow tap pops")
    }

    func testIndicatorBackCount() {
        continueAfterFailure = false
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--browser", "--indicator-count"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        print("INDICATOR_NORMAL\n\(probe.debugDescription)")
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "indicator-count-normal"
        image.lifetime = .keepAlways
        add(image)
        probe.buttons["Record"].tap()
        let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
        back.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: back.frame.width - 10, dy: 22)).press(forDuration: 3)
        print("INDICATOR_RELEASE\n\(probe.debugDescription)")
    }

    func testIndicatorRetainedTargeting() {
        continueAfterFailure = false
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--browser", "--indicator-count"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        for label in ["Count update", "No back count", "No back count", "RTL", "Large", "Narrow"] {
            probe.buttons[label].tap()
            let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            picture.name = "indicator-" + label
            picture.lifetime = .keepAlways
            add(picture)
            print("INDICATOR_UPDATE " + label + "\n" + probe.debugDescription)
        }
        probe.buttons["Record"].tap()
        probe.buttons["Narrow"].tap()
        probe.buttons["RTL"].tap()
        let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
        back.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: back.frame.width - 10, dy: 22)).tap()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 5), "Count side of native Back activates pop")
    }

    func testIndicatorObservedUpdate() {
        continueAfterFailure = false
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--browser", "--indicator-count"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        for (control, expected) in [("Count update", "Indicator 4"), ("No back count", "Indicator cleared"), ("No back count", "Indicator 3")] {
            probe.buttons[control].tap()
            XCTAssertTrue(probe.staticTexts[expected].waitForExistence(timeout: 5))
            probe.buttons["Record"].tap()
            let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            picture.name = expected
            picture.lifetime = .keepAlways
            add(picture)
            print("OBSERVED " + expected + "\n" + probe.debugDescription)
        }
    }

    func testBackMenuRepresentation() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launchArguments = ["--browser", "--back-representation"]
        probe.launch()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        probe.buttons["Open title probe"].tap()
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        print("REPRESENTATION_NORMAL\n\(probe.debugDescription)")
        let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
        back.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 15, dy: 22)).press(forDuration: 3)
        print("REPRESENTATION_AFTER_HOLD\n\(probe.debugDescription)")
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "menu-representation-release"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testBackHistoryArrowHold() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        for arguments in [["--browser", "--back-image"], ["--browser", "--back-item"], ["--browser"], ["--browser", "--native-back"]] {
            probe.terminate()
            probe.launchArguments = arguments
            probe.launch()
            XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
            probe.buttons["Open title probe"].tap()
            XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
            let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
            let arrow = back.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 15, dy: 22))
            arrow.press(forDuration: 3)
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "arrow-hold-\(arguments.joined(separator: "-"))"
            attachment.lifetime = .keepAlways
            add(attachment)
            print("ARROW_HISTORY \(arguments)\n\(probe.debugDescription)")
            if probe.buttons["Browser"].exists {
                probe.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
                probe.buttons["Record"].tap()
            }
        }
    }

    func testPublicBackDestinations() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        func record(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            print("BACK_DESTINATION \(name)\n\(probe.debugDescription)")
        }
        for mode in ["--back-title", "--back-item", "--native-back", "--depth-three"] {
            probe.terminate()
            probe.launchArguments = ["--browser", mode]
            probe.launch()
            XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
            probe.buttons["Open title probe"].tap()
            XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
            record("\(mode)-normal")
            let back = probe.navigationBars.buttons.matching(NSPredicate(format: "label != %@", "Call menu")).firstMatch
            print("NATIVE_BACK \(mode) \(back.debugDescription)")
            back.press(forDuration: 2.0)
            record("\(mode)-history")
            if probe.buttons["Browser"].exists {
                probe.buttons["Record"].tap()
            }
        }
    }

    func testPublicTitlePlacement() {

        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let probe = XCUIApplication(bundleIdentifier: "dev.natively.titleplacementprobe")
        probe.terminate()
        probe.launch()
        func tapProbe(_ label: String) {
            let button = probe.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        func record(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            print("TITLE_PROBE \(name)\n\(probe.debugDescription)")
        }
        tapProbe("Open title probe")
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        record("navigator-composed")
        tapProbe("Browser")
        record("browser-composed")
        tapProbe("Plain")
        record("browser-plain")
        tapProbe("Plain")
        tapProbe("Large")
        record("browser-large")
        tapProbe("Large")
        tapProbe("RTL")
        record("browser-rtl")
        tapProbe("Narrow")
        record("browser-narrow-rtl")
        tapProbe("Large")
        record("browser-narrow-large-rtl")
        tapProbe("Large")
        tapProbe("Narrow")
        tapProbe("RTL")
        tapProbe("Back item title")
        record("browser-back-item-title")
        tapProbe("Back item title")
        probe.navigationBars.buttons.firstMatch.press(forDuration: 1.4)
        record("browser-back-held")
        probe.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        tapProbe("No back count")
        record("browser-minimal-back")
        tapProbe("Record")
        probe.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        record("native-pop")
        probe.terminate()
        probe.launchArguments = ["--browser"]
        probe.launch()
        tapProbe("Open title probe")
        XCTAssertTrue(probe.buttons["Browser"].waitForExistence(timeout: 8))
        record("browser-pushed")
        tapProbe("Record")
        probe.swipeRight()
        XCTAssertTrue(probe.buttons["Open title probe"].waitForExistence(timeout: 8))
        record("browser-interactive-pop")
    }

    func testIntegratedPartialKeyboardDismissal() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Native cancellation draft")

        for distance in [5.0, 15.0, 30.0] {
            editor.tap()
            let onscreen = NSPredicate { _, _ in
                self.app.keyboards.firstMatch.exists && self.app.keyboards.firstMatch.frame.minY < self.app.frame.maxY - 200
            }
            expectation(for: onscreen, evaluatedWith: app)
            waitForExpectations(timeout: 5)

            let keyboard = app.keyboards.firstMatch.frame
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: 220, dy: editor.frame.minY - 100))
            let end = origin.withOffset(CGVector(dx: 220, dy: editor.frame.maxY + 2 + distance))
            print("PARTIAL_GESTURE distance=\(distance) keyboard=\(keyboard) editor=\(editor.frame)")
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 0.8)
            XCTAssertEqual(editor.value as? String, "Native cancellation draft")
            capture("partial-guide-\(Int(distance))-open-\(app.keyboards.firstMatch.exists)")
            print("PARTIAL_RESULT keyboard=\(app.keyboards.firstMatch.frame) editor=\(editor.frame)")
        }
    }

    func testIntegratedKeyboardAndHistory() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")

        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Integrated native draft\nSecond line")
        capture("integrated-keyboard-open")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.value as? String, "Integrated native draft\nSecond line")
        capture("integrated-keyboard-dismissed")
        editor.tap()
        editor.typeText(" continued")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        let draft = editor.value as? String ?? ""
        XCTAssertEqual(draft.count, "Integrated native draft\nSecond line continued".count)
        capture("integrated-keyboard-reopened")

        tap("Attachments")
        capture("integrated-native-navigation-dismissal")
        back()
        XCTAssertEqual(editor.value as? String, draft)
        development("Larger text (1.6×): false")
        development("Load older messages")
        for _ in 0..<3 { app.scrollViews.firstMatch.swipeDown() }

        let latest = app.textViews.matching(NSPredicate(format: "value BEGINSWITH %@", "Perfect")).firstMatch
        XCTAssertFalse(latest.isHittable, "Must actually be reading older history")
        let candidates = app.textViews.allElementsBoundByIndex.filter {
            let value = $0.value as? String ?? ""
            return value != draft && value.count > 25 && $0.frame.minY > 180 && $0.frame.maxY < editor.frame.minY
        }
        XCTAssertFalse(candidates.isEmpty)
        let value = candidates[0].value as! String
        let anchor = app.textViews.matching(NSPredicate(format: "value == %@", value)).firstMatch
        let before = anchor.frame.minY
        capture("integrated-reader-before")
        development("Simulate incoming")
        capture("integrated-reader-after-incoming")
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        development("Load older messages")
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        XCUIDevice.shared.appearance = .dark
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        XCTAssertEqual(editor.value as? String, draft)
        capture("integrated-reader-after")
        print("INTEGRATED_READER anchor=\(value) before=\(before) after=\(anchor.frame.minY)")
editor.tap()
XCTAssertTrue(app.keyboards.firstMatch.exists)
XCTAssertEqual(editor.value as? String, draft)
capture("integrated-history-keyboard-open")
start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
XCTAssertFalse(app.keyboards.firstMatch.exists)
XCTAssertEqual(editor.value as? String, draft)
capture("integrated-history-keyboard-dismissed")
editor.tap()
XCTAssertTrue(app.keyboards.firstMatch.exists)
XCTAssertEqual(editor.value as? String, draft)
capture("integrated-history-keyboard-reopened")

    }

    func testOpenCurrent() {
        continueAfterFailure = false
        tap("Open garden chat")
        capture("ios-integrated-current")
    }

    func testObservedKeyboardMotion() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launchEnvironment["DYLD_INSERT_LIBRARIES"] = "/tmp/KeyboardTrace.dylib"
        app.launch()
        tap("Open garden chat")

        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Observed keyboard draft\nSecond line")
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))
        capture("ios-observed-keyboard-shown")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: editor.frame.maxY + 10))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 1.0)
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Partial release must cancel dismissal")
        XCTAssertEqual(editor.value as? String, "Observed keyboard draft\nSecond line")
        capture("ios-observed-keyboard-cancelled")

        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.value as? String, "Observed keyboard draft\nSecond line")
        capture("ios-observed-keyboard-dismissed")

        editor.tap()
        editor.typeText(" retained")
        let reopened = editor.value as? String ?? ""
        XCTAssertTrue(reopened.contains("Observed keyboard draft\nSecond line"))
        XCTAssertTrue(reopened.contains(" retained"))
        XCTAssertEqual(reopened.count, "Observed keyboard draft\nSecond line retained".count)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))
        capture("ios-observed-keyboard-reopened")
    }

    func testOriginalReaderSequence() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launch()
        tap("Open garden chat")

        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Retained lazy draft\nSecond line")
        tap("Send message")
        editor.typeText("Immediate lazy continuation")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom)
        for _ in 0..<3 { app.scrollViews.firstMatch.swipeDown() }

        let anchor = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Have you seen the new garden beds?"
        )).firstMatch
        XCTAssertTrue(anchor.isHittable)
        let before = anchor.frame.minY
        capture("ios-original-reader-before-pagination")
        development("Load older messages")
        capture("ios-original-reader-after-pagination")
        let afterPagination = anchor.frame.minY
        development("Simulate incoming")
        capture("ios-original-reader-after-incoming")
        print("CHAT_ORIGINAL_READER before=\(before) pagination=\(afterPagination) incoming=\(anchor.frame.minY)")
        let incoming = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Local incoming"
        )).firstMatch
        XCTAssertTrue(incoming.isHittable, "The original sequence remains at the end")
        XCTAssertEqual(editor.value as? String, "Immediate lazy continuation")
    }

    func testReaderPaginationAtLargerText() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launch()
        tap("Open garden chat")
        development("Larger text (1.6×): false")
        for _ in 0..<3 { app.scrollViews.firstMatch.swipeDown() }

        let editor = app.textViews.firstMatch
        let candidates = app.staticTexts.allElementsBoundByIndex.filter {
            $0.frame.minY > 180 && $0.frame.maxY < editor.frame.minY && $0.label.count > 25
        }
        XCTAssertFalse(candidates.isEmpty)
        let anchorLabel = candidates[0].label
        let anchor = app.staticTexts.matching(NSPredicate(format: "label == %@", anchorLabel)).firstMatch
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Perfect 😊"
        )).firstMatch.isHittable, "The reader must be away from the latest message")
        let before = anchor.frame.minY
        capture("ios-large-reader-before-pagination")
        development("Load older messages")
        capture("ios-large-reader-after-pagination")
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        development("Simulate incoming")
        capture("ios-large-reader-after-incoming")
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        XCUIDevice.shared.appearance = .light
        XCTAssertEqual(anchor.frame.minY, before, accuracy: 1)
        capture("ios-large-reader-light")
    }

    func testFinalAppearance() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launch()
        tap("Open garden chat")
        capture("ios-final-appearance-light")
        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)
        capture("ios-final-appearance-dark")
        XCTAssertEqual(app.buttons.matching(identifier: "Call and chat options").count, 1)
        menu("Voice call")
        back()
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Final draft")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        tap("Send message")
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertTrue(app.buttons["Camera"].exists)
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("ios-final-appearance-sent")
    }

    func testNativeCallComposition() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launch()
        tap("Open garden chat")
        capture("ios-native-call-light")
        XCUIDevice.shared.appearance = .dark
        capture("ios-native-call-dark-empty-hidden")
        XCUIDevice.shared.appearance = .light
        XCTAssertEqual(app.buttons.matching(identifier: "Call and chat options").count, 1)
        menu("Voice call")
        back()

        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Retained call draft")
        XCUIDevice.shared.appearance = .dark
        capture("ios-native-call-dark-focused")
        XCTAssertEqual(editor.value as? String, "Retained call draft")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        development("RTL layout: false")
        capture("ios-native-call-rtl")
        development("Larger text (1.6×): false")
        development("Narrow body (280): false")
        capture("ios-native-call-narrow-large-rtl")
        XCTAssertEqual(editor.value as? String, "Retained call draft")
        menu("Voice call")
        back()
        development("RTL layout: true")
        development("Larger text (1.6×): true")
        development("Narrow body (280): true")
        editor.tap()
        editor.typeText(" continued")
        let continued = editor.value as? String ?? ""
        XCTAssertTrue(continued.contains("Retained call draft"))
        XCTAssertTrue(continued.contains(" continued"))
        XCTAssertEqual(continued.count, "Retained call draft continued".count)
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("ios-native-call-retained-return")
    }

    func testActualNarrowComposer() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launch()
        tap("Open garden chat")
        development("Narrow body (280): false")
        let editor = app.textViews.firstMatch
        let plus = app.buttons["Attachments"]
        let voice = app.buttons["Voice message"]
        XCTAssertEqual(voice.frame.maxX - plus.frame.minX, 280, accuracy: 1)
        XCTAssertEqual(plus.frame.width, 48, accuracy: 0.5)
        XCTAssertEqual(voice.frame.width, 48, accuracy: 0.5)
        XCTAssertLessThanOrEqual(plus.frame.maxX, editor.frame.minX + 0.5)
        capture("ios-actual-narrow-light-empty")
        editor.tap()
        editor.typeText("Narrow draft")
        XCTAssertFalse(app.buttons["Camera"].exists)
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("ios-actual-narrow-light-typing")
        development("Larger text (1.6×): false")
        development("RTL layout: false")
        XCTAssertEqual(editor.value as? String, "Narrow draft")
        XCUIDevice.shared.appearance = .dark
        capture("ios-actual-narrow-dark-large-rtl")
        editor.tap()
        editor.typeText("\nSecond line\nThird line")
        let multiline = editor.value as? String ?? ""
        XCTAssertTrue(multiline.contains("Narrow draft"))
        XCTAssertTrue(multiline.contains("Second line"))
        XCTAssertGreaterThan(editor.frame.height, 48)
        capture("ios-actual-narrow-multiline")
        tap("Send message")
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertTrue(app.buttons["Camera"].exists)
        XCTAssertTrue(app.buttons["Voice message"].exists)
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("ios-actual-narrow-restored-empty")
        menu("Voice call")
        back()
        capture("ios-actual-narrow-call-return")
    }

    func testNativeSmallPartial() {
        continueAfterFailure = false
        let native = XCUIApplication(bundleIdentifier: "dev.natively.chat.keyboardprobe")
        native.terminate()
        native.launch()
        let editor = native.textViews["probe-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        let onscreen = NSPredicate { _, _ in
            native.keyboards.firstMatch.exists && native.keyboards.firstMatch.frame.minY < native.frame.maxY - 200
        }
        expectation(for: onscreen, evaluatedWith: native)
        waitForExpectations(timeout: 8)
        editor.typeText("Native comparison draft")
        editor.tap()
        let fitted = NSPredicate { _, _ in editor.frame.maxY < 700 }
        expectation(for: fitted, evaluatedWith: native)
        waitForExpectations(timeout: 8)
        let origin = native.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: 220, dy: editor.frame.minY - 100))
        let end = origin.withOffset(CGVector(dx: 220, dy: editor.frame.maxY + 5))
        print("NATIVE_PARTIAL_BEFORE editor=\(editor.frame) keyboard=\(native.keyboards.firstMatch.frame)")
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 0.8)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "native-five-point-release"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("NATIVE_PARTIAL_AFTER editor=\(editor.frame) keyboardExists=\(native.keyboards.firstMatch.exists)")
        XCTAssertEqual(editor.value as? String, "Native comparison draft")
    }

    func testNativeGeometryComparison() {
        continueAfterFailure = false
        let native = XCUIApplication(bundleIdentifier: "dev.natively.chat.keyboardprobe")
        native.launch()
        let editor = native.textViews["probe-editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        XCTAssertTrue(native.keyboards.keys.matching(NSPredicate(format: "label ==[c] 'g'")).firstMatch.isHittable,
                      "Independent UIKit probe must have an onscreen keyboard")
        editor.typeText("Native geometry comparison")
        Thread.sleep(forTimeInterval: 1)

        let start = native.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.50))
        let partial = native.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.67))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: .slow, thenHoldForDuration: 0.5)
        Thread.sleep(forTimeInterval: 1)

        if !native.keyboards.firstMatch.exists { editor.tap() }
        let bottom = native.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1)
        editor.tap()
        Thread.sleep(forTimeInterval: 1)
        native.terminate()
    }

    func testLazyHistoryAndKeyboard() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launch()
        tap("Open garden chat")
        capture("ios-lazy-empty-dark")
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Retained lazy draft\nSecond line")
        capture("ios-lazy-multiline-open")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.67))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: .slow, thenHoldForDuration: 0.5)
        capture("ios-lazy-partial-release")
        XCTAssertEqual(editor.value as? String, "Retained lazy draft\nSecond line")
        if !app.keyboards.firstMatch.exists { editor.tap() }
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        capture("ios-lazy-dismissed")
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.value as? String, "Retained lazy draft\nSecond line")
        tap("Send message")
        editor.typeText("Immediate lazy continuation")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        capture("ios-lazy-immediate-continuation")

        start.press(forDuration: 0.1, thenDragTo: bottom)
        // The initial history fits the hidden-keyboard viewport. Swiping it
        // cannot establish an older-reader precondition. Load history first.
        development("Load older messages")
        capture("ios-lazy-history-at-end")
        development("Simulate incoming")
        let incoming = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Local incoming"
        )).firstMatch
        XCTAssertTrue(incoming.isHittable, "A reader at the end follows incoming content")

        app.scrollViews.firstMatch.swipeDown()
        let candidates = app.staticTexts.allElementsBoundByIndex.filter {
            $0.frame.minY > 180 && $0.frame.maxY < editor.frame.minY && $0.label.count > 25
        }
        XCTAssertFalse(candidates.isEmpty)
        let anchor = candidates[0]
        let label = anchor.label
        let y = anchor.frame.minY
        capture("ios-lazy-older-before")
        let retained = app.staticTexts[label].firstMatch
        XCTAssertTrue(retained.exists)
        development("Simulate incoming")
        XCTAssertEqual(retained.frame.minY, y, accuracy: 1)
        capture("ios-lazy-older-incoming")
        XCUIDevice.shared.appearance = .light
        XCTAssertEqual(retained.frame.minY, y, accuracy: 1)
        XCTAssertEqual(editor.value as? String, "Immediate lazy continuation")
        capture("ios-lazy-older-light")
        for _ in 0..<4 { app.scrollViews.firstMatch.swipeUp() }
        capture("ios-lazy-fast-return")
    }

    func capture(_ name: String) {
        // Allow the system appearance transition to settle before visual evidence.
        // This wait belongs to the external UI driver, never the application.
        Thread.sleep(forTimeInterval: 0.8)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("CHAT_CAPTURE \(name)\n\(app.debugDescription)")
    }

    func tap(_ label: String) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 8), label)
        button.tap()
    }

    func menu(_ action: String) {
        tap("Call and chat options")
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", action)).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 8), action)
        item.tap()
    }

    func back() { app.navigationBars.buttons.firstMatch.tap() }

    func development(_ action: String) {
        menu("Development tools")
        tap(action)
        back()
    }

    func testThemeSwitch() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launch()
        tap("Open garden chat")
        capture("ios-theme-dark-empty")
        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 1)
        capture("ios-theme-light-empty")
        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)

        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        editor.typeText("Retained theme draft")
        capture("ios-theme-dark-focused")
        let before = editor.frame

        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(editor.value as? String, "Retained theme draft")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.frame, before)
        capture("ios-theme-light-focused")

        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(editor.value as? String, "Retained theme draft")
        XCTAssertEqual(editor.frame, before)
        capture("ios-theme-dark-focused-return")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        let finish = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.60))
        start.press(forDuration: 0.05, thenDragTo: finish)
        Thread.sleep(forTimeInterval: 1)
        capture("ios-theme-dark-scrolled")
        let anchor = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Good idea.")).firstMatch
        XCTAssertTrue(anchor.waitForExistence(timeout: 8))
        let anchorFrame = anchor.frame

        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(editor.value as? String, "Retained theme draft")
        XCTAssertEqual(anchor.frame, anchorFrame)
        capture("ios-theme-light-scrolled")

        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(editor.value as? String, "Retained theme draft")
        XCTAssertEqual(anchor.frame, anchorFrame)
        capture("ios-theme-dark-scrolled-return")
    }

    func dismissKeyboard() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        let finish = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.60))
        start.press(forDuration: 0.05, thenDragTo: finish)
    }

    func testChatInteraction() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launch()
        tap("Open garden chat")
        capture("ios-empty")
        XCTAssertTrue(app.buttons["Voice message"].exists)
        XCTAssertFalse(app.buttons["Send message"].exists)
        XCTAssertFalse(app.buttons["Dismiss keyboard"].exists)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reply to'")).firstMatch.exists)

        for (control, title) in [("Attachments", "Attachments"), ("Stickers", "Stickers"), ("Camera", "Camera"), ("Voice message", "Voice messages")] {
            let button = app.buttons[control].firstMatch
            XCTAssertGreaterThanOrEqual(button.frame.width, 48)
            XCTAssertGreaterThanOrEqual(button.frame.height, 48)
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "are unavailable in this example")).firstMatch.waitForExistence(timeout: 8), title)
            back()
        }
        menu("Voice call")
        capture("ios-unavailable-action")
        back()

        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        let initialHeight = editor.frame.height
        editor.typeText("A garden plan")
        XCTAssertTrue(app.buttons["Send message"].waitForExistence(timeout: 8))
        capture("ios-populated")
        XCUIDevice.shared.appearance = .light
        capture("ios-light-populated")
        XCUIDevice.shared.appearance = .dark
        editor.typeText("\nSecond line\nThird line")
        let grown = expectation(for: NSPredicate { _, _ in editor.frame.height > initialHeight + 5 }, evaluatedWith: editor)
        wait(for: [grown], timeout: 8)
        capture("ios-multiline")
        XCUIDevice.shared.appearance = .light
        capture("ios-light-multiline")
        XCUIDevice.shared.appearance = .dark
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        let keyboard = app.keyboards.firstMatch.frame
        print("CHAT_KEYBOARD app=\(app.frame) keyboard=\(keyboard) editor=\(editor.frame)")
        XCTAssertTrue(keyboard.intersects(app.frame))
        XCTAssertLessThanOrEqual(editor.frame.maxY, keyboard.minY + 1)
        let grownHeight = editor.frame.height
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 11))
        let shrunk = expectation(for: NSPredicate { _, _ in editor.frame.height < grownHeight - 5 }, evaluatedWith: editor)
        wait(for: [shrunk], timeout: 8)
        capture("ios-shrunk")
        editor.typeText("\nThird line")
        tap("Send message")
        let sent = app.staticTexts.allElementsBoundByIndex.filter {
            $0.label == "A garden plan Second line Third line"
        }
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertTrue(app.buttons["Voice message"].exists)
        capture("ios-sent")
        dismissKeyboard()
        capture("ios-keyboard-closed")
        XCUIDevice.shared.appearance = .light
        capture("ios-light-keyboard-closed")
        XCUIDevice.shared.appearance = .dark

        menu("Development tools")
        let reply = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reply to local-1")).firstMatch
        if !reply.isHittable { app.scrollViews.firstMatch.swipeUp() }
        XCTAssertTrue(reply.waitForExistence(timeout: 8))
        reply.tap()
        XCTAssertTrue(app.buttons["Cancel reply"].waitForExistence(timeout: 8))
        capture("ios-reply-preview")
        tap("Cancel reply")
        XCTAssertFalse(app.buttons["Cancel reply"].exists)
        menu("Development tools")
        let replyAgain = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reply to local-1")).firstMatch
        if !replyAgain.isHittable { app.scrollViews.firstMatch.swipeUp() }
        replyAgain.tap()
        editor.tap()
        editor.typeText("Quoted garden plan")
        tap("Send message")
        capture("ios-quoted-sent")
        dismissKeyboard()

        development("Advance delivery locally")
        development("Simulate incoming")
        capture("ios-incoming")
        dismissKeyboard()
        capture("ios-reading-older")
        development("Simulate incoming")
        capture("ios-incoming-while-reading")
        development("Load older messages")
        capture("ios-older-loaded")

        editor.tap()
        editor.typeText("Retained draft")
        menu("Chat details")
        capture("ios-details")
        back()
        XCTAssertEqual(editor.value as? String, "Retained draft")
        capture("ios-returned")
        menu("Development tools")
        tap("RTL layout: false")
        tap("Larger text (1.6×): false")
        tap("Narrow body (280): false")
        capture("ios-development-tools")
        back()
        capture("ios-rtl-large-narrow")
        XCTAssertFalse(app.buttons["Camera"].exists)
        for label in ["Attachments", "Stickers", "Send message"] {
            XCTAssertTrue(app.buttons[label].isHittable, label)
        }
        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 1)
        capture("ios-light")
        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)
        capture("ios-dark")
    }
    func testMultilinePublication() {
        continueAfterFailure = false
        app.terminate()
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        editor.tap()
        let draft = "A garden plan\nSecond line\nThird line"
        editor.typeText(draft)
        tap("Send message")
        capture("ios-multiline-publication")
        XCTAssertEqual(app.staticTexts.allElementsBoundByIndex.filter { $0.label == "A garden plan Second line Third line" }.count, 1)
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
    }

    func testNativeSelection() throws {
        continueAfterFailure = false
        app.terminate()
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Keep selected text")
        editor.press(forDuration: 1.2)
        capture("ios-selection-native-menu")
        let selectAll = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Select All")).firstMatch
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        capture("ios-selection-before-theme")
        XCUIDevice.shared.appearance = .light
        capture("ios-selection-light")
        XCUIDevice.shared.appearance = .dark
        capture("ios-selection-dark")
        editor.typeText("Replacement")
        XCTAssertEqual(editor.value as? String, "Replacement")
        capture("ios-selection-replaced")
    }

    func testSymbolChoices() {
        let names = ["note", "face.smiling", "doc", "square"]
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 480, height: 140))
        let image = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 480, height: 140))
            for (index, name) in names.enumerated() {
                let x = CGFloat(index * 120)
                let symbol = UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: 44))!
                    .withTintColor(.black, renderingMode: .alwaysOriginal)
                symbol.draw(at: CGPoint(x: x + 30, y: 20))
                (name as NSString).draw(at: CGPoint(x: x + 10, y: 100), withAttributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.black])
            }
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = "public-symbol-choices"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testDraftTransitions() throws {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .dark
        app.terminate()
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch
        let emptyWidth = editor.frame.width
        capture("ios-final-dark-empty-hidden")
        XCUIDevice.shared.appearance = .light
        capture("ios-final-light-empty-hidden")
        XCUIDevice.shared.appearance = .dark
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        Thread.sleep(forTimeInterval: 0.7)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame),
                      "An offscreen keyboard accessibility node is not visible-keyboard evidence")
        capture("ios-final-dark-empty-focused")
        editor.typeText("a")
        XCTAssertFalse(app.buttons["Camera"].exists)
        XCTAssertTrue(app.buttons["Send message"].exists)
        XCTAssertEqual(editor.frame.width, emptyWidth + 48, accuracy: 0.5)
        capture("ios-final-first-character")
        editor.typeText("bc")
        XCTAssertEqual(editor.value as? String, "abc")
        editor.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        XCTAssertTrue(app.buttons["Camera"].exists)
        XCTAssertTrue(app.buttons["Voice message"].exists)
        XCTAssertEqual(editor.frame.width, emptyWidth, accuracy: 0.5)
        capture("ios-final-deleted-empty")

        for letter in ["g", "a", "r"] {
            app.keyboards.keys.matching(NSPredicate(format: "label ==[c] %@", letter)).firstMatch.tap()
        }
        let composing = editor.value as! String
        XCTAssertEqual(composing.lowercased(), "gar")
        capture("ios-final-native-keyboard-prefix")
        XCUIDevice.shared.appearance = .light
        capture("ios-final-light-native-keyboard-prefix")
        XCTAssertEqual(editor.value as? String, composing)
        for letter in ["d", "e", "n"] {
            app.keyboards.keys.matching(NSPredicate(format: "label ==[c] %@", letter)).firstMatch.tap()
        }
        app.keyboards.keys["space"].tap()
        XCTAssertEqual((editor.value as! String).trimmingCharacters(in: .whitespaces).lowercased(), "garden")
        capture("ios-final-native-keyboard-committed")
        tap("Send message")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertEqual(editor.value as? String, "")
        XCTAssertTrue(app.buttons["Camera"].exists)
        editor.typeText("Immediate continuation")
        XCTAssertEqual(editor.value as? String, "Immediate continuation")
        capture("ios-final-immediate-continuation")
        tap("Send message")

        for index in 0..<3 {
            let text = "Quick message \(index)"
            editor.typeText(text)
            tap("Send message")
            XCTAssertEqual(editor.value as? String, "")
            XCTAssertTrue(app.keyboards.firstMatch.exists)
            XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", text, text + ", ")).count, 1)
        }
        capture("ios-final-rapid-sent")
        editor.typeText("First line\nSecond line\nThird line")
        capture("ios-final-light-multiline")
        XCUIDevice.shared.appearance = .dark
        capture("ios-final-dark-multiline")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        tap("Send message")
        editor.typeText("Retained draft")
        menu("Development tools")
        tap("Larger text (1.6×): false")
        tap("Narrow body (280): false")
        back()
        capture("ios-final-dark-narrow-large")
        XCUIDevice.shared.appearance = .light
        capture("ios-final-light-narrow-large")
        XCTAssertEqual(editor.value as? String, "Retained draft")
    }

    func testCompactTargetsAndDismissal() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        app.terminate()
        app.launch()
        tap("Open garden chat")
        let editor = app.textViews.firstMatch

        for label in ["Attachments", "Stickers", "Camera", "Voice message"] {
            let button = app.buttons[label].firstMatch
            XCTAssertGreaterThanOrEqual(button.frame.width, 48)
            XCTAssertGreaterThanOrEqual(button.frame.height, 48)
            print("COMPACT_TARGET \(label) \(button.frame)")
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "are unavailable in this example")).firstMatch.waitForExistence(timeout: 8))
            back()
        }

        let sticker = app.buttons["Stickers"].firstMatch
        XCTAssertLessThanOrEqual(editor.frame.maxX, sticker.frame.minX + 0.5)
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.5)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame),
                      "Keyboard must be onscreen before testing dismissal")
        editor.typeText("Retained gesture draft\nSecond line")
        capture("ios-final-dismissal-before")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.67))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: .slow, thenHoldForDuration: 0.4)
        capture("ios-final-dismissal-partial-release")
        XCTAssertEqual(editor.value as? String, "Retained gesture draft\nSecond line")
        if !app.keyboards.firstMatch.exists { editor.tap() }

        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: bottom, withVelocity: .slow, thenHoldForDuration: 0.3)
        capture("ios-final-dismissal-completed")
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))
        XCTAssertEqual(editor.value as? String, "Retained gesture draft\nSecond line")
        capture("ios-final-dismissal-reopened")
    }

}

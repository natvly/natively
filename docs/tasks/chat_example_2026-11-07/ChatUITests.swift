import XCTest
import UIKit

final class ControlTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "dev.natively.example.chat")

    func testObservedKeyboardMotion() {
        continueAfterFailure = false
        app.terminate()
        XCUIDevice.shared.appearance = .light
        app.launch()
        tap("Open garden chat")

        let editor = app.textViews.firstMatch
        editor.tap()
        editor.typeText("Observed keyboard draft\nSecond line")
        XCTAssertTrue(app.keyboards.firstMatch.frame.intersects(app.frame))
        capture("ios-observed-keyboard-shown")

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let partial = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.64))
        start.press(forDuration: 0.1, thenDragTo: partial, withVelocity: .slow, thenHoldForDuration: 0.4)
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
        XCTAssertEqual(editor.value as? String, "Observed keyboard draft\nSecond line retained")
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

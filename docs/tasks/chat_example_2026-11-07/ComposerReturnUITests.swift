import XCTest

final class ComposerReturnTests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "dev.natively.example.chat.acceptance")
    private let newest = "Perfect 😊\nمرحبا بالحديقة — welcome to the garden!"

    func testAttachmentsToolbar() { verifyReturn("Attachments", edge: false) }
    func testAttachmentsEdge() { verifyReturn("Attachments", edge: true) }
    func testStickersToolbar() { verifyReturn("Stickers", edge: false) }
    func testStickersEdge() { verifyReturn("Stickers", edge: true) }

    func testNewestThroughComposerGrowthAndKeyboardDismissal() {
        continueAfterFailure = false
        app.launch()
        button("Open garden chat").tap()
        development("Load older messages")
        assertNewestVisible(newest, footer: "11:43", stage: "keyboard closed")

        let editor = tryEditor(alignedWith: button("Attachments").frame)
        editor.tap()
        editor.typeText("One line")
        waitForKeyboard(visible: true)
        let singleLineBottom = messageList().frame.maxY
        assertNewestVisible(newest, footer: "11:43", stage: "keyboard open")

        let draft = "One line\nAnother line\nThird line"
        editor.typeText("\nAnother line\nThird line")
        XCTAssertTrue(self.editor(containing: draft).waitForExistence(timeout: 5))
        XCTAssertLessThan(messageList().frame.maxY, singleLineBottom - 10, "The multiline draft must grow the composer")
        assertNewestVisible(newest, footer: "11:43", stage: "multiline growth")

        dragTowardKeyboard(to: 0.94, velocity: .slow)
        waitForKeyboard(visible: false)
        XCTAssertTrue(self.editor(containing: draft).exists)

        // The downward history drag also moves the native scroll position.
        messageList().swipeUp()
        assertNewestVisible(newest, footer: "11:43", stage: "back at the end after dismissal")

        self.editor(containing: draft).tap()
        waitForKeyboard(visible: true)
        assertNewestVisible(newest, footer: "11:43", stage: "keyboard reopened")
    }

    func testOlderReaderThroughKeyboardAndBack() {
        continueAfterFailure = false
        app.launch()
        button("Open garden chat").tap()
        development("Load older messages")
        let list = messageList()
        list.swipeDown()
        let anchor = list.descendants(matching: .textView).allElementsBoundByIndex.first {
            $0.frame.minY > 165 && $0.frame.maxY < 415 && ($0.value as? String ?? "").count > 15
        }
        guard let anchor, let value = anchor.value as? String else {
            XCTFail("Expected an older row above the keyboard region")
            return
        }
        let row = message(value, in: list)
        XCTAssertTrue(row.isHittable)
        XCTAssertFalse(message(newest, in: list).isHittable)
        let startY = row.frame.minY

        let editor = tryEditor(alignedWith: button("Attachments").frame)
        editor.tap()
        editor.typeText("older draft")
        waitForKeyboard(visible: true)
        XCTAssertEqual(row.frame.minY, startY, accuracy: 1)

        button("Attachments").tap()
        let title = app.navigationBars.staticTexts["Attachments"]
        XCTAssertTrue(title.waitForExistence(timeout: 6))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 6))
        waitForKeyboard(visible: true)
        XCTAssertEqual(row.frame.minY, startY, accuracy: 1)
        XCTAssertFalse(message(newest, in: list).isHittable)

        dragTowardKeyboard(to: 0.94, velocity: .slow)
        waitForKeyboard(visible: false)
        XCTAssertTrue(row.isHittable)
        XCTAssertEqual(row.frame.minY, startY, accuracy: 1)
    }

    private func verifyReturn(_ destination: String, edge: Bool) {
        continueAfterFailure = false
        app.launch()
        button("Open garden chat").tap()
        development("Load older messages")
        assertNewestVisible(newest, footer: "11:43", stage: "before focus")
        let attachments = button("Attachments")
        let initialEditor = tryEditor(alignedWith: attachments.frame)
        initialEditor.tap()
        let keyboard = app.keyboards.firstMatch
        initialEditor.typeText("return draft")
        waitForKeyboard(visible: true)
        assertNewestVisible(newest, footer: "11:43", stage: "before destination")

        let editor = editor(containing: "return draft")
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 34, dy: 19)).tap()
        key("s").tap()
        let draft = self.editor(containing: "returns draft")
        XCTAssertTrue(draft.waitForExistence(timeout: 4))
        let before = draft.frame
        XCTAssertLessThan(before.maxY, keyboard.frame.minY)
        button(destination).tap()
        let destinationTitle = app.navigationBars.staticTexts[destination]
        XCTAssertTrue(destinationTitle.waitForExistence(timeout: 5))
        if edge {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.008, dy: 0.47))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.47))
            start.press(forDuration: 0.01, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.15)
        } else {
            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.isHittable)
            back.tap()
        }
        XCTAssertTrue(destinationTitle.waitForNonExistence(timeout: 6))
        XCTAssertTrue(draft.waitForExistence(timeout: 6))
        XCTAssertTrue(draft.isHittable)
        waitForKeyboard(visible: true)
        XCTAssertLessThan(draft.frame.maxY, keyboard.frame.minY)
        XCTAssertEqual(draft.frame.minY, before.minY, accuracy: 1)
        assertNewestVisible(newest, footer: "11:43", stage: "returned from \(destination), edge=\(edge)")
        key("w").tap()
        let retainedCaret = self.editor(containing: "returnsw draft")
        XCTAssertTrue(retainedCaret.waitForExistence(timeout: 4), "Keyboard input must preserve the interior caret")
        // Restore the verified draft with the native delete key so the sent
        // phrase contains only recognized words and a numeric suffix.
        let delete = key("delete")
        XCTAssertTrue(delete.isHittable)
        delete.tap()
        XCTAssertTrue(draft.waitForExistence(timeout: 4))
        let composerFrame = draft.frame

        // Tap the empty part of the same native editor, beyond the text.
        draft.coordinate(withNormalizedOffset: CGVector(dx: 0.76, dy: 0.5)).tap()
        draft.typeText(" 42")
        let sent = "returns draft 42"
        let ready = self.editor(containing: sent)
        XCTAssertTrue(ready.waitForExistence(timeout: 4), "The on-screen editor must accept a physical tap and further text")
        button("Send message").tap()

        assertNewestVisible(sent, footer: "12:01, sent", stage: "sent after \(destination), edge=\(edge)")
        let cleared = tryEditor(alignedWith: button("Attachments").frame)
        XCTAssertTrue(cleared.exists)
        XCTAssertEqual(cleared.value as? String ?? "", "")
        XCTAssertTrue(key("k").isHittable)
        key("k").tap()
        let nextDraft = app.textViews.matching(NSPredicate(format: "value ==[c] %@", "k")).firstMatch
        XCTAssertTrue(nextDraft.waitForExistence(timeout: 4))
        XCTAssertTrue(message(sent, in: messageList()).exists)
        print("COMPOSER_RETURN verified destination=\(destination) edge=\(edge) frame=\(composerFrame) sent=\(sent)")
    }

    private func assertNewestVisible(_ body: String, footer: String, stage: String) {
        let list = messageList()
        let text = message(body, in: list)
        guard text.waitForExistence(timeout: 5) else {
            print(app.debugDescription)
            XCTFail("Newest message missing at \(stage)")
            return
        }
        let textFrame = text.frame
        let status = list.staticTexts[footer].firstMatch
        guard status.exists else {
            print(app.debugDescription)
            XCTFail("Newest message status missing at \(stage)")
            return
        }
        let editor = tryEditor(alignedWith: button("Attachments").frame)
        let bubble = textFrame.union(status.frame).insetBy(dx: 0, dy: -5)
        let viewport = list.frame.intersection(app.frame)
        let visibleBottom = min(viewport.maxY, editor.frame.minY)
        let gap = visibleBottom - bubble.maxY
        print("NEWEST_VISIBILITY \(stage) bubble=\(bubble) viewport=\(viewport) editor=\(editor.frame) gap=\(gap)")
        XCTAssertGreaterThan(bubble.width, 0, stage)
        XCTAssertGreaterThanOrEqual(bubble.minY, viewport.minY, stage)
        XCTAssertLessThanOrEqual(bubble.maxY, visibleBottom, stage)
        // MessageList contributes 10 points and the newest row contributes 4.
        XCTAssertEqual(gap, 14, accuracy: 1, stage)
    }

    private func messageList() -> XCUIElement {
        let viewport = app.frame
        let list = app.scrollViews.allElementsBoundByIndex.first {
            let frame = $0.frame
            return abs(frame.minX - viewport.minX) < 1 && abs(frame.width - viewport.width) < 1
                && frame.minY < viewport.midY && frame.height > 240
        }
        XCTAssertNotNil(list, "Expected the Chat history scroll view")
        return list ?? app.scrollViews.firstMatch
    }

    private func waitForKeyboard(visible: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let keyboard = app.keyboards.firstMatch
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let onScreen = keyboard.exists && keyboard.frame.intersection(self.app.frame).height > 100
            return onScreen == visible
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 8), .completed,
                       "Expected keyboard visible=\(visible). Keyboard=\(keyboard.exists ? keyboard.frame : .zero)",
                       file: file, line: line)
    }

    private func message(_ value: String, in list: XCUIElement) -> XCUIElement {
        list.descendants(matching: .textView).matching(
            NSPredicate(format: "label == %@ OR value == %@", value, value)
        ).firstMatch
    }

    private func development(_ title: String) {
        button("Call and chat options").tap()
        let item = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@", "Development tools")
        ).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 6))
        item.tap()
        button(title).tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(button("Attachments").exists)
    }

    private func dragTowardKeyboard(to vertical: CGFloat, velocity: XCUIGestureVelocity) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: vertical))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: 0.3)
    }

    private func key(_ letter: String) -> XCUIElement {
        app.keyboards.keys.matching(NSPredicate(format: "label ==[c] %@", letter)).firstMatch
    }

    private func button(_ name: String) -> XCUIElement {
        let button = app.buttons[name].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 6), name)
        return button
    }

    private func editor(containing value: String) -> XCUIElement {
        app.textViews.matching(NSPredicate(format: "value == %@", value)).firstMatch
    }

    private func tryEditor(alignedWith attachment: CGRect) -> XCUIElement {
        let editor = app.textViews.allElementsBoundByIndex.first {
            let frame = $0.frame
            return frame.intersects(app.frame) && frame.maxX > attachment.maxX
                && frame.minX >= attachment.maxX - 3 && abs(frame.maxY - attachment.maxY) <= 5
        }
        XCTAssertNotNil(editor, "Expected native editor on the Attachments row")
        return editor ?? app.textViews.firstMatch
    }
}

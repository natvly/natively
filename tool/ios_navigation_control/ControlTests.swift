import XCTest

final class PlatformSheetStopsTests: XCTestCase {
    func testContentOnlyScaffoldFitsAndResizes() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { app.terminate() }

        let title = app.navigationBars.staticTexts["Scaffold detent"]
        let viewport = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Viewport: ")).firstMatch
        let close = app.buttons["Close detent"]
        let short = app.buttons["Short content"]
        XCTAssertTrue(short.waitForExistence(timeout: 20))

        func height() -> Int {
            Int(viewport.label.split(separator: " ").last ?? "") ?? 0
        }

        func open(_ label: String) {
            app.buttons[label].tap()
            XCTAssertTrue(title.waitForExistence(timeout: 10), label)
            XCTAssertTrue(viewport.waitForExistence(timeout: 10), label)
            XCTAssertTrue(close.isHittable, label)
        }

        func closeAndReturn() {
            close.tap()
            wait("return from sheet or page") { short.isHittable }
        }

        open("Default sheet")
        let full = height()
        XCTAssertGreaterThan(full, 600)
        closeAndReturn()

        open("Short content")
        let fitted = height()
        let grabber = app.buttons["Sheet Grabber"]
        XCTAssertTrue(grabber.isHittable)
        let fittedY = grabber.frame.midY
        NSLog("SCAFFOLD-DETENT default=%d fitted=%d grabberY=%.1f", full, fitted, fittedY)
        XCTAssertGreaterThan(fitted, 120, "Native AppBar and safe area are included")
        XCTAssertLessThan(fitted, full / 2, "The short body must not open at the full detent")
        XCTAssertGreaterThanOrEqual(viewport.frame.minY, app.navigationBars.firstMatch.frame.maxY - 1)

        let grow = app.buttons["Grow body"]
        XCTAssertTrue(grow.isHittable)
        grow.tap()
        wait("grow by the authored 120 points") { abs(height() - fitted - 120) <= 1 }
        let grown = height()
        let grownY = grabber.frame.midY
        XCTAssertGreaterThan(fittedY - grownY, 100, "The visible UIKit grabber moves with the logical detent")

        app.buttons["Shrink body"].tap()
        wait("shrink to the original content detent") { height() == fitted }
        XCTAssertEqual(grabber.frame.midY, fittedY, accuracy: 2)
        closeAndReturn()

        open("Expanding content")
        let expanding = height()
        XCTAssertEqual(Double(expanding), Double(full), accuracy: 2)
        closeAndReturn()

        open("Content and large")
        let mixed = height()
        XCTAssertEqual(Double(mixed), Double(full), accuracy: 2)
        closeAndReturn()

        open("Ordinary page")
        let ordinary = height()
        XCTAssertEqual(Double(ordinary), Double(app.frame.height), accuracy: 2)
        NSLog("SCAFFOLD-DETENT grown=%d grownGrabberY=%.1f restored=%d expanding=%d mixed=%d ordinary=%d",
              grown, grownY, fitted, expanding, mixed, ordinary)
        closeAndReturn()
    }

    func testContentOnlyScaffoldKeepsItsUIKitPrimaryScroll() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { app.terminate() }

        let open = app.buttons["Primary scroll"]
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        open.tap()

        let row = app.staticTexts["Scrollable row 1"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let bar = app.navigationBars.firstMatch
        let viewport = app.scrollViews.firstMatch
        XCTAssertTrue(viewport.exists)
        let barEnd = bar.frame.maxY
        let start = row.frame.minY
        let top = viewport.frame.minY
        NSLog("SCROLL-DETENT viewportY=%.1f barEnd=%.1f firstRowY=%.1f", top, barEnd, start)
        XCTAssertLessThan(top, barEnd - 20, "Native viewport remains under the bar")
        XCTAssertEqual(start, barEnd, accuracy: 2, "UIKit adjusts only one top inset")
        viewport.swipeUp()
        XCTAssertFalse(row.exists)
        XCTAssertTrue(app.staticTexts["Scrollable row 13"].exists)

        app.buttons["Close scroll"].tap()
        wait("return from scroll sheet") { open.isHittable }
    }

    func testNativeDetentsAndEditor() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer {
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
        XCTAssertTrue(app.staticTexts["Android stops: false, iOS content: true"].waitForExistence(timeout: 20))

        app.buttons["Fit picker"].tap()
        let choice = app.buttons["Choose 42"]
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        let shortY = choice.frame.midY
        app.buttons["Resize picker"].tap()
        wait("fit-content growth") { choice.frame.midY < shortY - 35 }
        app.buttons["Resize picker"].tap()
        wait("fit-content shrink") { abs(choice.frame.midY - shortY) < 3 }
        choice.tap()
        XCTAssertTrue(app.staticTexts["Result: 42"].waitForExistence(timeout: 10))

        app.buttons["Content then full"].tap()
        let grabber = app.buttons["Sheet Grabber"]
        XCTAssertTrue(grabber.waitForExistence(timeout: 10))
        let contentY = grabber.frame.midY
        drag(grabber, in: app, to: app.frame.height * 0.15)
        wait("expanded content sheet") { grabber.frame.midY < contentY - 200 }
        let fullY = grabber.frame.midY
        drag(grabber, in: app, to: contentY - 35)
        wait("returned to content height") { abs(grabber.frame.midY - contentY) < 6 }
        choice.tap()
        XCTAssertTrue(app.buttons["Mixed stops"].waitForExistence(timeout: 10))

        app.buttons["Mixed stops"].tap()
        XCTAssertTrue(grabber.waitForExistence(timeout: 10))
        let middleY = grabber.frame.midY
        XCTAssertGreaterThan(middleY, fullY + 100)
        XCTAssertLessThan(middleY, app.frame.maxY - 180)
        drag(grabber, in: app, to: app.frame.height * 0.15)
        wait("mixed full") { abs(grabber.frame.midY - fullY) < 10 }
        drag(grabber, in: app, to: middleY - 20)
        wait("middle detent") { abs(grabber.frame.midY - middleY) < 10 }
        drag(grabber, in: app, to: app.frame.maxY - 145)
        wait("mixed fixed") { grabber.exists && grabber.frame.midY > middleY + 100 }
        let fixedY = grabber.frame.midY
        drag(grabber, in: app, to: middleY + 20)
        wait("returned to middle detent") { abs(grabber.frame.midY - middleY) < 10 }
        NSLog("PLATFORM-SHEET iOS grabber y full=%.1f middle=%.1f fixed=%.1f content=%.1f",
              fullY, middleY, fixedY, contentY)

        XCUIDevice.shared.orientation = .landscapeLeft
        wait("compact orientation") { app.frame.width > app.frame.height }
        XCUIDevice.shared.orientation = .portrait
        wait("portrait geometry restored") { app.frame.height > app.frame.width && grabber.exists }
        let viewport = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Viewport: ")).firstMatch
        XCTAssertTrue(viewport.waitForExistence(timeout: 8))
        viewport.tap()
        XCTAssertTrue(app.staticTexts["Result: 12"].waitForExistence(timeout: 10))

        app.buttons["Coincident stops"].tap()
        XCTAssertTrue(grabber.waitForExistence(timeout: 10))
        wait("expanding content opens at the full position") { abs(grabber.frame.midY - fullY) < 10 }
        XCTAssertTrue(viewport.waitForExistence(timeout: 8))
        let fullViewport = viewport.label
        viewport.tap()

        app.buttons["Native defaults"].tap()
        XCTAssertTrue(viewport.waitForExistence(timeout: 8))
        XCTAssertEqual(viewport.label, fullViewport)
        XCTAssertFalse(grabber.exists)
        viewport.tap()

        app.buttons["Full editor"].tap()
        XCTAssertTrue(app.staticTexts["Add Note"].waitForExistence(timeout: 10))
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap()
        editor.typeText("native note")
        XCTAssertTrue((editor.value as? String)?.contains("native note") == true)
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Result: 27"].waitForExistence(timeout: 10))
    }

    private func wait(_ description: String, _ condition: @escaping () -> Bool) {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 8), .completed, description)
    }

    private func drag(_ grabber: XCUIElement, in app: XCUIApplication, to y: CGFloat) {
        let origin = app.coordinate(withNormalizedOffset: .zero)
        grabber.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: app.frame.midX, dy: y)))
    }
}
import UIKit

final class ControlTests: XCTestCase {
    /// Separate logo/status/count fixture; all activation uses application input.
    func testNativelyAppBarComposition() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.buttons["Next count"].waitForExistence(timeout: 30))
        defer { XCUIDevice.shared.appearance = .light }
        func tap(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 8), label)
            button.tap()
        }
        func capture(_ name: String) {
            Thread.sleep(forTimeInterval: 0.6)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "composition-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func count(_ value: Int, _ generation: Int = 1) {
            XCTAssertTrue(app.staticTexts["Composition activations \(value) · generation \(generation)"].waitForExistence(timeout: 8))
        }
        capture("logo-9")
        tap("Open inbox, 9 unread"); count(1, 0)
        tap("Next count"); capture("logo-10")
        tap("Next count"); capture("logo-100")
        tap("Next count"); capture("badge-removed")
        tap("Next count"); capture("badge-restored")
        tap("Next leading"); capture("decorative-status")
        tap("Toggle status"); capture("status-removed")
        tap("Toggle status")
        tap("Next leading")
        tap("Open Alex profile, available"); count(2, 0)
        tap("Replace callback")
        tap("Open inbox, 9 unread"); count(12)
        tap("Toggle enabled")
        XCTAssertFalse(app.buttons["Open inbox, 9 unread"].isEnabled)
        XCTAssertFalse(app.buttons["Open Alex profile, available"].isEnabled)
        capture("disabled")
        tap("Toggle enabled"); tap("Toggle selected")
        tap("Toggle styling"); capture("styled")
        tap("Toggle styling"); capture("cleared")
        tap("Next title")
        tap("Next count"); tap("Next count"); capture("title-status-100")
        tap("Next count"); capture("title-count-removed")
        tap("Next count"); capture("title-count-restored")
        tap("Next count"); tap("Next count")
        tap("Toggle status"); capture("title-no-status")
        tap("Toggle status")
        tap("Toggle larger text"); capture("larger-text")
        tap("Toggle larger text")
        tap("Toggle RTL"); capture("rtl")
        tap("Toggle RTL")
        XCUIDevice.shared.appearance = .light; capture("native-light")
        XCUIDevice.shared.appearance = .dark; capture("native-dark")
        tap("Open search")
        XCTAssertTrue(app.staticTexts["Search messages"].waitForExistence(timeout: 8))
        capture("search")
        tap("Close search")
        tap("Open inbox, 100 unread"); count(22)
        capture("restored")
        tap("Next title"); tap("Toggle large ordinary bar")
        let list = try XCTUnwrap(listViewport(app, containing: "Toggle large ordinary bar"))
        // Enter the scroll edge from a genuinely scrolled position. Pulling
        // down on an already resting list may only produce an elastic bounce.
        list.swipeUp()
        list.swipeDown(velocity: .fast)
        list.swipeDown(velocity: .fast)
        Thread.sleep(forTimeInterval: 3)
        capture("ordinary-expanded")
        XCTAssertTrue(app.navigationBars.staticTexts["Workspace"].exists)
        list.swipeUp()
        // A screenshot during native deceleration does not establish settled collapse.
        Thread.sleep(forTimeInterval: 3)
        capture("ordinary-collapsed")
        // AX presence/hittability alone does not prove painted title visibility.
        // The paired observer checks native geometry; inspect retained transition pixels too.
        XCTAssertTrue(app.navigationBars.staticTexts["Workspace"].exists)
        tap("Toggle large ordinary bar"); tap("Next title")
        tap("Toggle overflow")
        let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap(); capture("overflow")
        tap("Inbox 7, 100 unread"); count(32)
        tap("Toggle overflow")
        tap("Open inbox, 100 unread"); count(42)
    }

    /// Runs with the separate app_bar_avatar_main.dart acceptance fixture.
    func testNativelyAppBarAvatarComposition() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.buttons["Update content and callback"].waitForExistence(timeout: 30))
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "avatar-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func count(_ value: Int, _ generation: Int) {
            XCTAssertTrue(app.staticTexts["Activations \(value) · generation \(generation)"].waitForExistence(timeout: 8))
        }
        capture("initial")
        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 1)
        capture("native-light")
        XCUIDevice.shared.appearance = .dark
        Thread.sleep(forTimeInterval: 1)
        capture("native-dark")
        app.buttons["Toggle image"].tap()
        capture("decorative-image")
        app.buttons["Toggle image"].tap()
        app.buttons["Open profile 0"].tap()
        count(1, 0)
        app.buttons["Update content and callback"].tap()
        app.buttons["Open profile 1"].tap()
        count(11, 1)
        app.buttons["Toggle actionable leading"].tap()
        app.buttons["Leading profile"].tap()
        count(21, 1)
        app.buttons["Toggle enabled"].tap()
        XCTAssertFalse(app.buttons["Leading profile"].isEnabled)
        XCTAssertFalse(app.buttons["Open profile 1"].isEnabled)
        capture("disabled")
        app.buttons["Toggle enabled"].tap()
        app.buttons["Toggle selected"].tap()
        app.buttons["Toggle image"].tap()
        capture("image-selected")
        app.buttons["Toggle native styling"].tap()
        capture("styled")
        app.buttons["Toggle native styling"].tap()
        capture("cleared")
        app.buttons["Toggle larger text"].tap()
        capture("normal-large")
        app.buttons["Toggle larger text"].tap()
        app.buttons["Toggle long name"].tap()
        capture("long-name")
        app.buttons["Toggle larger text"].tap()
        capture("long-large")
        app.buttons["Toggle larger text"].tap()
        app.buttons["Toggle long name"].tap()
        app.buttons["Toggle RTL"].tap()
        capture("rtl")
        app.buttons["Toggle RTL"].tap()
        app.buttons["Open search"].tap()
        XCTAssertTrue(app.staticTexts["Search people"].waitForExistence(timeout: 8))
        capture("search")
        app.buttons["Close search"].tap()
        XCTAssertTrue(app.buttons["Leading profile"].waitForExistence(timeout: 8))
        app.buttons["Leading profile"].tap()
        count(31, 1)
        capture("restored")
        app.buttons["Toggle ordinary title"].tap()
        app.buttons["Toggle large ordinary bar"].tap()
        Thread.sleep(forTimeInterval: 1)
        capture("ordinary-large")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        capture("ordinary-collapsed")
        app.buttons["Toggle large ordinary bar"].tap()
        app.buttons["Toggle ordinary title"].tap()
        app.buttons["Remove or restore avatars"].tap()
        XCTAssertFalse(app.buttons["Leading profile"].exists)
        XCTAssertFalse(app.buttons["Open profile 1"].exists)
        app.buttons["Remove or restore avatars"].tap()
        app.buttons["Open profile 1"].tap()
        count(41, 1)
        app.buttons["Toggle overflow"].tap()
        let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Acquire real UIKit composed-action overflow")
        capture("overflow-toolbar")
        more.tap()
        let person = app.buttons["Person 7 generation 1"]
        XCTAssertTrue(person.waitForExistence(timeout: 5))
        XCTAssertTrue(person.isEnabled)
        capture("overflow-menu")
        person.tap()
        count(51, 1)
    }

    /// The native More menu snapshots its rows until dismissal. Run against the
    /// isolated avatar fixture and independently constructed UIKit reference.
    func testNativelyAppBarAvatarOpenOverflow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["Toggle overflow"].waitForExistence(timeout: 20))
        app.buttons["Toggle overflow"].tap()
        app.buttons["Arm overflow changes"].tap()
        let armed = Date()
        func waitForPhase(_ phase: Int) {
            Thread.sleep(forTimeInterval: max(0, Double(phase * 12) + 0.6 - Date().timeIntervalSince(armed)))
        }
        let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.tap()
        let old = app.buttons["Person 7 generation 0"]
        XCTAssertTrue(old.waitForExistence(timeout: 3))
        waitForPhase(1)
        XCTAssertTrue(old.exists, "UIKit keeps the visible menu snapshot")
        old.tap()
        XCTAssertTrue(app.staticTexts["Activations 0 · generation 1"].waitForExistence(timeout: 3),
          "visible stale enabled row must not invoke a disabled current action")
        more.tap()
        let disabled = app.buttons["Person 7 generation 1"]
        XCTAssertTrue(disabled.waitForExistence(timeout: 3))
        XCTAssertFalse(disabled.isEnabled)
        waitForPhase(2)
        XCTAssertTrue(disabled.exists)
        XCTAssertFalse(disabled.isEnabled, "already-open UIKit menu remains a snapshot")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.7)).tap()
        more.tap()
        let enabled = app.buttons["Person 7 generation 2"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 3))
        XCTAssertTrue(enabled.isEnabled)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "avatar-open-overflow-refreshed-on-reopen"
        attachment.lifetime = .keepAlways
        add(attachment)
        enabled.tap()
        XCTAssertTrue(app.staticTexts["Activations 1 · generation 2"].waitForExistence(timeout: 3))
        more.tap()
        waitForPhase(3)
        if app.buttons["Person 7 generation 2"].exists {
            app.buttons["Person 7 generation 2"].tap()
        }
        XCTAssertTrue(app.staticTexts["Activations 1 · generation 3"].waitForExistence(timeout: 3),
          "removed action must not activate from the old native snapshot")
    }

    // Generated acceptance supplies the built app's identity through the
    // scheme. Direct example runs retain their existing counter target.
    private var acceptanceBundleIdentifier: String {
        let value = ProcessInfo.processInfo.environment["NATIVELY_ACCEPTANCE_BUNDLE_ID"] ?? ""
        return value.isEmpty || value.hasPrefix("$(") ? "com.natively.example.counter" : value
    }

    /// Uses app_bar_button_hosting_acceptance.dart, never the owner's example.
    func testNativelyHostedButtons() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open hosted buttons"].waitForExistence(timeout: 30))
        app.buttons["Open hosted buttons"].tap()
        let bar = app.navigationBars["Buttons"]
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        for variant in 0..<7 {
            XCTAssertTrue(app.staticTexts["Variant \(variant) generation 0"].waitForExistence(timeout: 5))
            let leading = bar.buttons["Lead 0"]
            let action = bar.buttons["Action 0"]
            XCTAssertTrue(leading.waitForExistence(timeout: 5))
            XCTAssertTrue(leading.isHittable && action.isHittable)
            XCTAssertGreaterThan(leading.frame.width, 0)
            XCTAssertGreaterThan(action.frame.width, 0)
            XCTAssertTrue(bar.frame.contains(leading.frame) && bar.frame.contains(action.frame))
            XCTAssertFalse(leading.frame.intersects(action.frame))
            leading.tap()
            action.tap()
            bar.buttons["System Add"].tap()
            XCTAssertTrue(app.staticTexts["Counts 1/1/1"].waitForExistence(timeout: 5))
            app.buttons["Update callback"].tap()
            bar.buttons["Lead 1"].tap()
            bar.buttons["Action 1"].tap()
            XCTAssertTrue(app.staticTexts["Counts 3/3/1"].waitForExistence(timeout: 5), "Only the latest callback, once per activation")
            app.buttons["Toggle enabled"].tap()
            let disabled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !bar.buttons["Lead 1"].isEnabled && !bar.buttons["Action 1"].isEnabled
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [disabled], timeout: 5), .completed)
            app.buttons["Toggle enabled"].tap()
            app.buttons["Toggle RTL"].tap()
            XCTAssertTrue(bar.buttons["Lead 1"].isHittable && bar.buttons["Action 1"].isHittable)
            bar.buttons["Lead 1"].tap()
            XCTAssertTrue(app.staticTexts["Counts 5/3/1"].waitForExistence(timeout: 5))
            app.buttons["Toggle RTL"].tap()
            if [1, 2, 3].contains(variant) {
                for phase in ["styled", "cleared"] {
                    app.buttons["Toggle style"].tap()
                    bar.buttons["Lead 1"].tap()
                    bar.buttons["Action 1"].tap()
                    let attachment = XCTAttachment(screenshot: app.screenshot())
                    attachment.name = "shared-style-\(variant)-\(phase)"
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
                XCTAssertTrue(app.staticTexts["Counts 9/7/1"].waitForExistence(timeout: 5), "Style updates/clearing in both slots retain exactly-once activation")
            }
            if variant >= 3 {
                let initialLead = variant == 3 ? 9 : 5
                let initialAction = variant == 3 ? 7 : 3
                for phase in 1...4 {
                    app.buttons["Next bar appearance"].tap()
                    let lead = bar.buttons["Lead 1"]
                    let action = bar.buttons["Action 1"]
                    XCTAssertTrue(lead.isHittable && action.isHittable)
                    XCTAssertFalse(lead.frame.intersects(action.frame))
                    lead.tap()
                    action.tap()
                    XCTAssertTrue(app.staticTexts["Counts \(initialLead + phase * 2)/\(initialAction + phase * 2)/1"].waitForExistence(timeout: 5))
                    let attachment = XCTAttachment(screenshot: app.screenshot())
                    attachment.name = "icon-variant-\(variant)-bar-appearance-\(phase)"
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
            print("HOSTED_BUTTON variant=\(variant) leading=pass actions=pass callbacks=pass disabled=pass rtl=pass frames=\(bar.buttons["Lead 1"].frame)/\(bar.buttons["Action 1"].frame)")
            app.buttons["Next variant"].tap()
        }
        // Explicit custom leading never pops. Removing it restores native back;
        // disabling implication removes that back without changing route state.
        app.buttons["Toggle explicit"].tap()
        XCTAssertTrue(bar.buttons["Hosting home"].isHittable)
        app.buttons["Toggle implied"].tap()
        XCTAssertFalse(bar.buttons["Hosting home"].exists)
        app.buttons["Toggle implied"].tap()
        bar.buttons["Hosting home"].tap()
        XCTAssertTrue(app.navigationBars["Hosting home"].waitForExistence(timeout: 10))
        print("HOSTED_BUTTON automatic-leading=pass no-leading=pass custom-does-not-pop=pass")
    }

    func testNativelyMixedToolbarForeground() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open mixed buttons"].waitForExistence(timeout: 30))
        app.buttons["Open mixed buttons"].tap()
        let bar = app.navigationBars["Mixed"]
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "mixed-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        for phase in ["default", "override", "cleared"] {
            for label in ["Camera", "Add", "Prominent"] {
                XCTAssertTrue(bar.buttons[label].isHittable)
                bar.buttons[label].tap()
            }
            capture(phase)
            if phase != "cleared" { app.buttons["Toggle foreground"].tap() }
        }
        XCTAssertTrue(app.staticTexts["Mixed counts 3/3/3"].waitForExistence(timeout: 5))
        app.buttons["Toggle mixed RTL"].tap()
        capture("rtl")
        app.buttons["Toggle custom"].tap()
        XCTAssertFalse(bar.buttons["Add"].exists)
        bar.buttons["Prominent"].tap()
        capture("system-only")
        app.buttons["Toggle custom"].tap()
        XCTAssertTrue(bar.buttons["Add"].waitForExistence(timeout: 5))
        bar.buttons["Add"].tap()
        XCTAssertTrue(app.staticTexts["Mixed counts 3/4/4"].waitForExistence(timeout: 5))
        capture("custom-restored")
        print("MIXED_TOOLBAR default override cleared rtl system/custom callbacks=pass")
    }

    func testNativelyHostedToolbarPressForeground() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open mixed buttons"].waitForExistence(timeout: 30))
        app.buttons["Open mixed buttons"].tap()
        let bar = app.navigationBars["Mixed"]
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        for phase in ["default", "override", "cleared"] {
            let add = bar.buttons["Add"]
            XCTAssertTrue(add.isHittable)
            print("TOOLBAR_PRESS begin phase=\(phase) frame=\(add.frame)")
            add.press(forDuration: 1)
            print("TOOLBAR_PRESS released phase=\(phase)")
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "toolbar-press-released-" + phase
            attachment.lifetime = .keepAlways
            self.add(attachment)
            if phase != "cleared" { app.buttons["Toggle foreground"].tap() }
        }
        XCTAssertTrue(app.staticTexts["Mixed counts 0/3/0"].waitForExistence(timeout: 5))
    }

    func testNativelyProminentTextButtons() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open prominent buttons"].waitForExistence(timeout: 30))
        app.buttons["Open prominent buttons"].tap()
        let bar = app.navigationBars["Prominent text"]
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        var count = 0
        for image in [false, true] {
            if image { app.buttons["Toggle image"].tap() }
            for phase in ["default", "fill", "foreground", "plain", "restored"] {
                if phase == "fill" { app.buttons["Toggle fill"].tap() }
                if phase == "foreground" { app.buttons["Toggle text color"].tap() }
                if phase == "plain" || phase == "restored" { app.buttons["Toggle prominence"].tap() }
                let lead = bar.buttons["Lead"]
                let action = bar.buttons["Add"]
                XCTAssertTrue(lead.isHittable && action.isHittable)
                XCTAssertFalse(lead.frame.intersects(action.frame))
                lead.tap()
                XCTAssertTrue(app.staticTexts["Prominent counts \(count + 1)/\(count)/\(count)"].waitForExistence(timeout: 5), "One leading activation in \(phase)")
                action.press(forDuration: 0.4)
                XCTAssertTrue(app.staticTexts["Prominent counts \(count + 1)/\(count + 1)/\(count)"].waitForExistence(timeout: 5), "One action activation in \(phase)")
                bar.buttons["System"].tap()
                count += 1
                XCTAssertTrue(app.staticTexts["Prominent counts \(count)/\(count)/\(count)"].waitForExistence(timeout: 5))
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "prominent-image-\(image)-\(phase)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            app.buttons["Toggle enabled"].tap()
            XCTAssertFalse(bar.buttons["Lead"].isEnabled)
            XCTAssertFalse(bar.buttons["Add"].isEnabled)
            XCTAssertTrue(bar.buttons["System"].isEnabled)
            app.buttons["Toggle enabled"].tap()
            app.buttons["Toggle direction"].tap()
            XCTAssertTrue(bar.buttons["Lead"].isHittable && bar.buttons["Add"].isHittable)
            bar.buttons["Lead"].tap()
            bar.buttons["Add"].tap()
            bar.buttons["System"].tap()
            count += 1
            XCTAssertTrue(app.staticTexts["Prominent counts \(count)/\(count)/\(count)"].waitForExistence(timeout: 5))
            let rtl = XCTAttachment(screenshot: app.screenshot())
            rtl.name = "prominent-image-\(image)-rtl"
            rtl.lifetime = .keepAlways
            add(rtl)
            app.buttons["Toggle direction"].tap()
            app.buttons["Toggle fill"].tap()
            app.buttons["Toggle text color"].tap()
        }
        print("PROMINENT_TEXT bothSlots text/image default/fill/foreground plain/restored disabled rtl callbacksOnce=pass")
    }

    func testNativelyHostedButtonOverflow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open hosted buttons"].waitForExistence(timeout: 30))
        app.buttons["Open hosted buttons"].tap()
        XCTAssertTrue(app.navigationBars["Buttons"].waitForExistence(timeout: 15))
        app.buttons["Toggle overflow"].tap()
        let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5), "Acquire real UIKit overflow")
        more.tap()
        let initial = app.buttons["Action 0"]
        XCTAssertTrue(initial.waitForExistence(timeout: 5))
        XCTAssertTrue(initial.isEnabled)
        initial.tap()
        XCTAssertTrue(app.staticTexts["Counts 0/1/0"].waitForExistence(timeout: 5))
        app.buttons["Update callback"].tap()
        app.buttons["Toggle enabled"].tap()
        more.tap()
        let current = app.buttons["Action 1"]
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertFalse(current.isEnabled)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        app.buttons["Toggle enabled"].tap()
        more.tap()
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertTrue(current.isEnabled)
        current.tap()
        XCTAssertTrue(app.staticTexts["Counts 0/3/0"].waitForExistence(timeout: 5), "Updated callback fires once; disabled menu activation adds nothing")
        print("HOSTED_OVERFLOW label=pass disabled=pass currentCallback=pass exactlyOnce=pass")
    }

    func testNativelyStatusBarScrollToTop() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.staticTexts["Item 0"].waitForExistence(timeout: 30))
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.exists)
        var reached = false
        for _ in 0..<60 {
            scroll.swipeUp(velocity: XCUIGestureVelocity(rawValue: 5000))
            let visible = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Item '")).allElementsBoundByIndex
                .filter { $0.frame.intersects(scroll.frame) }
            if visible.contains(where: { (Int($0.label.dropFirst(5)) ?? 0) >= 200 }) {
                reached = true
                break
            }
        }
        // Each preceding row has 80 pt vertical padding plus text and a 10 pt
        // separator: row 200 is necessarily beyond 20,000 pt on this fixture.
        XCTAssertTrue(reached, "Must exercise a distant prepared window")
        print("STATUS_TOP distant_row=200_or_more")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 80, dy: 24)).tap()
        let first = app.staticTexts["Item 0"]
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            first.exists && first.frame.intersects(scroll.frame)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 15), .completed)
        let settledFrame = first.frame
        let until = Date().addingTimeInterval(1.2)
        while Date() < until {
            XCTAssertEqual(first.frame.minY, settledFrame.minY, accuracy: 1.0 / 3.0 + 0.001, "No movement beyond pixel rounding after UIKit settles")
        }
        print("STATUS_TOP settled_first=\(settledFrame) stable_seconds=1.2")
    }

    func testNativelyLargeTitleStageOne() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        let bar = app.navigationBars["Documents"]
        XCTAssertTrue(bar.waitForExistence(timeout: 25))
        func wait(_ message: String, _ condition: @escaping () -> Bool) {
            let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 10), .completed, message)
        }
        wait("Fresh expanded medium title") { bar.frame.height > 90 }
        let expanded = bar.frame.height
        bar.buttons["Title leading"].tap()
        bar.buttons["Title action"].tap()
        XCTAssertTrue(app.staticTexts["Title callbacks: 1 / 1"].waitForExistence(timeout: 5))
        app.buttons["Toggle title size"].tap()
        wait("Medium and large use the same UIKit appearance") { abs(bar.frame.height - expanded) < 1 }
        app.buttons["Toggle title direction"].tap()
        wait("Effective RTL placement") { bar.staticTexts["Documents"].frame.midX > bar.frame.midX }
        app.buttons["Toggle title direction"].tap()
        wait("Effective LTR placement") { bar.staticTexts["Documents"].frame.midX < bar.frame.midX }
        app.swipeUp()
        wait("Native scroll collapse") { bar.frame.height < expanded - 30 }
        app.swipeDown()
        app.swipeDown()
        wait("Native scroll re-expansion") { abs(bar.frame.height - expanded) < 1 }
        app.buttons["Open standard"].tap()
        let standard = app.navigationBars["Standard title"]
        XCTAssertTrue(standard.waitForExistence(timeout: 10))
        XCTAssertLessThan(standard.frame.height, expanded - 30)
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        edge.press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.13, dy: 0.55)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(standard.exists, "Short native swipe cancels without losing the standard route")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.55)),
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        wait("Large title restored after native back") { abs(bar.frame.height - expanded) < 1 }
        XCTAssertTrue(app.staticTexts["Title callbacks: 1 / 1"].exists)
        print("LARGE_TITLE_STAGE1 expanded=\(expanded) callbacks=pass rtl=pass collapse=pass reexpand=pass nativeBack=pass")
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "large-title-stage1"
        capture.lifetime = .keepAlways
        add(capture)
    }

    /// An RTL AppBar on one route must not make the next LTR route RTL: chrome
    /// direction is host output, not the pushed route's measured environment.
    func testNativelyRouteDirectionDoesNotLeakIntoPushedRoute() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        let bar = app.navigationBars["Documents"]
        XCTAssertTrue(bar.waitForExistence(timeout: 25))
        func wait(_ message: String, _ condition: @escaping () -> Bool) {
            let check = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [check], timeout: 10), .completed, message)
        }
        app.buttons["Toggle title direction"].tap()
        wait("Large route is RTL") { bar.staticTexts["Documents"].frame.midX > bar.frame.midX }

        app.buttons["Open standard"].tap()
        let standard = app.navigationBars["Standard title"]
        XCTAssertTrue(standard.waitForExistence(timeout: 10))
        let back = standard.buttons.element(boundBy: 0)
        wait("Pushed LTR route keeps a leading-edge back button") {
            back.exists && back.frame.midX < standard.frame.midX
        }

        back.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        wait("Returned route remains RTL") { bar.staticTexts["Documents"].frame.midX > bar.frame.midX }
        print("ROUTE_DIRECTION_LEAK standardBackLeading=pass returnedRTL=pass")
    }

    func testNativelyLargeTitleFreshAndSheet() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        XCTAssertTrue(app.buttons["Open fresh large"].waitForExistence(timeout: 25))
        app.buttons["Open fresh large"].tap()
        let fresh = app.navigationBars["Fresh large"]
        XCTAssertTrue(fresh.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(fresh.frame.height, 90)
        let body = app.staticTexts["Non-scrolling large body"]
        XCTAssertTrue(body.exists)
        XCTAssertGreaterThanOrEqual(body.frame.minY, fresh.frame.maxY)
        XCTAssertTrue(fresh.buttons["Close large page"].exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.55)),
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(fresh.exists, "Hidden system back keeps UIKit's observed no-pop behavior")
        fresh.buttons["Close large page"].tap()
        XCTAssertTrue(app.buttons["Open large sheet"].waitForExistence(timeout: 10))
        app.buttons["Open large sheet"].tap()
        let sheet = app.navigationBars["Large sheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(sheet.frame.height, 90)
        let initialY = sheet.frame.minY
        sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: -8))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(sheet.exists)
        XCTAssertLessThan(sheet.frame.minY, initialY - 50, "Native sheet expands its detent")
        XCTAssertTrue(sheet.buttons["Close large page"].exists)
        sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: -8))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)),
                   withVelocity: .fast, thenHoldForDuration: 0.1)
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10), "UIKit owns sheet dismissal")
        XCTAssertTrue(app.navigationBars["Documents"].exists)
        print("LARGE_TITLE_FRESH_SHEET freshExpanded=pass safeArea=pass hiddenBack=retained prominentAction=pass detent=pass nativeDismiss=pass")
    }

    func testNativelyAppBarLeadingSwipes() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        for edge in [true, false] {
            app.terminate()
            app.launch()
            let home = app.buttons["Open leading detail"]
            XCTAssertTrue(home.waitForExistence(timeout: 20))
            home.tap()
            let detail = app.navigationBars["Leading detail"]
            XCTAssertTrue(detail.waitForExistence(timeout: 10))
            func swipe() {
                app.coordinate(withNormalizedOffset: CGVector(dx: edge ? 0.01 : 0.35, dy: 0.55))
                    .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.55)),
                           withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            swipe()
            XCTAssertTrue(home.waitForExistence(timeout: 10), "Baseline must pop")
            home.tap()
            XCTAssertTrue(detail.waitForExistence(timeout: 10))
            app.buttons["Toggle custom leading"].tap()
            let custom = detail.buttons["Custom leading"]
            XCTAssertTrue(custom.waitForExistence(timeout: 5))
            swipe()
            XCTAssertTrue(custom.exists, "UIKit replacement preserves the page without gesture compensation")
            custom.tap()
            XCTAssertTrue(app.staticTexts["Custom taps: 1"].waitForExistence(timeout: 5))
            app.buttons["Toggle custom leading"].tap()
            XCTAssertTrue(custom.waitForNonExistence(timeout: 5))
            swipe()
            XCTAssertTrue(home.waitForExistence(timeout: 10), "Removing custom leading restores native back")
            print("NATIVELY_LEADING_SWIPES edge=\(edge) baseline=pop custom=retained callback=1 removed=pop")
        }
    }

    func testNativelySheetAppBar() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let add = app.buttons["Add"]
        XCTAssertTrue(add.waitForExistence(timeout: 20))
        add.tap()
        let bar = app.navigationBars["Sheet actions"]
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        XCTAssertEqual(bar.buttons.count, 1)
        XCTAssertGreaterThanOrEqual(app.staticTexts["Sheet body"].frame.minY, bar.frame.maxY - 1)
        let mediumY = bar.frame.minY
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "sheet-appbar-medium"
        screenshot.lifetime = .keepAlways
        self.add(screenshot)
        let dragStart = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        dragStart.press(forDuration: 0.1,
            thenDragTo: dragStart.withOffset(CGVector(dx: 0, dy: 25)),
            withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(bar.exists)
        XCTAssertTrue(app.buttons["Close sheet"].isHittable)
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
        let expanded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in bar.frame.minY < mediumY - 50 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [expanded], timeout: 5), .completed)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Home actions"].waitForExistence(timeout: 10))
        XCTAssertTrue(add.isHittable)
        add.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        bar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)), withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(app.navigationBars["Home actions"].waitForExistence(timeout: 10))
        XCTAssertTrue(add.isHittable)
        add.tap()
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        XCTAssertEqual(bar.buttons.count, 1)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Home actions"].waitForExistence(timeout: 10))
        XCTAssertTrue(add.isHittable)
    }

    func testNativelyNotesSwipe() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        XCTAssertTrue(app.navigationBars["Notes"].waitForExistence(timeout: 20))

        app.navigationBars["Notes"].buttons["Open packing checklist"].tap()
        XCTAssertTrue(app.navigationBars["Packing checklist"].waitForExistence(timeout: 10))

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertTrue(app.navigationBars["Notes"].waitForExistence(timeout: 5))
    }

    func testNativelyMixedChromeSwipes() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 20))

        func tap(_ title: String) {
            let button = app.buttons[title]
            for _ in 0..<5 {
                if button.exists && button.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(button.isHittable, app.debugDescription)
            button.tap()
        }

        // ADR-0024 excludes touches on controls; use the blank lower edge.
        func edge(_ end: Double) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.9))
                .press(forDuration: 0.1,
                       thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: end, dy: 0.9)),
                       withVelocity: .slow, thenHoldForDuration: 0.2)
        }

        tap("Push no-chrome page")
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        edge(0.18)
        XCTAssertTrue(app.staticTexts["Detail body"].exists)
        edge(0.85)
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 10))

        tap("Push no-chrome page")
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        tap("Push AppBar page")
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
        edge(0.85)
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.navigationBars["Detail actions"].exists)
        edge(0.85)
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 10))
    }

    func testManagedReferenceLeadingEdgeSwipe() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-managed-appbar-reference"]
        app.launch()
        let push = app.buttons["Push reference page"]
        XCTAssertTrue(push.waitForExistence(timeout: 10))
        push.tap()
        XCTAssertTrue(app.navigationBars["Reference detail"].waitForExistence(timeout: 10))
        let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        origin.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 10))
        try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath:
            "/tmp/natively-primary-scroll-20261013/reference-after-swipe.png"))
    }

    func testNativelyManagedPrimaryPush() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        tapManagedDemoButton("Push AppBar page", in: app)
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
    }

    func testNativelyManagedPrimarySwipeAndPushFromPlain() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
        swipeManagedPage(in: app)
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 10))
        tapManagedDemoButton("Push no-chrome page", in: app)
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        tapManagedDemoButton("Push AppBar page", in: app)
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
    }

    func testNativelyManagedPrimaryPushFromPlain() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        tapManagedDemoButton("Return page", in: app)
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 10))
        tapManagedDemoButton("Push no-chrome page", in: app)
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.navigationBars.count, 0)
        tapManagedDemoButton("Push AppBar page", in: app)
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
    }

    func testNativelyManagedPrimarySwipeToPlain() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 10))
        swipeManagedPage(in: app)
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.navigationBars.count, 0)
    }

    private func swipeManagedPage(in app: XCUIApplication) {
        let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        origin.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    private func tapManagedDemoButton(_ title: String, in app: XCUIApplication) {
        for _ in 0..<6 {
            let button = app.buttons.matching(identifier: title).allElementsBoundByIndex.last
            if let button, button.isHittable,
               !app.navigationBars.allElementsBoundByIndex.contains(where: { $0.frame.intersects(button.frame) }) {
                button.tap()
                return
            }
            app.swipeUp()
        }
        XCTFail("Could not reach \(title) through the native scroll view")
    }

    func testManagedAppBarNativeDirectionMapping() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (name, options) in [
            ("container", ["-rtl-container"]),
            ("bar", ["-rtl-container", "-rtl-bar"])
        ] {
            app.launchArguments = ["-managed-appbar-reference"] + options
            app.launch()
            let save = app.buttons["Save action"]
            let back = app.buttons["Back action"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            if name == "container" {
                XCTAssertLessThan(save.frame.minX, back.frame.minX)
            } else {
                XCTAssertGreaterThan(save.frame.minX, back.frame.minX)
            }
            try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath:
                "/tmp/natively-ios-managed-appbar-20261013/reference-rtl-\(name).png"))
            app.terminate()
        }
    }

    // The visible list can be covered at its center by its own controls.
    // Ask UIKit for the target's scroll ancestor, then verify the actual
    // target is hittable before tapping it.
    private func listViewport(_ app: XCUIApplication, containing name: String) -> XCUIElement? {
        app.scrollViews.containing(.button, identifier: name).allElementsBoundByIndex.last {
            $0.frame.intersects(app.frame) && !$0.frame.isEmpty
        }
    }

    func testNativelyManagedAppBarPublicFlow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.staticTexts["managed-appbar-inspection"].waitForExistence(timeout: 30))
        let captures = URL(fileURLWithPath: "/tmp/natively-ios-managed-appbar-20261013")
        try FileManager.default.createDirectory(at: captures, withIntermediateDirectories: true)

        func reach(_ name: String) -> XCUIElement {
            for _ in 0..<8 {
                let target = app.buttons.matching(identifier: name).allElementsBoundByIndex.last
                let viewport = listViewport(app, containing: name)
                if let target, target.isHittable {
                    if name.hasSuffix("action") { return target }
                    if viewport == nil && app.frame.contains(target.frame) { return target }
                    if let viewport {
                        let bars = app.navigationBars.allElementsBoundByIndex.filter { $0.isHittable }
                        let covered = bars.contains { $0.frame.intersects(target.frame) }
                        if viewport.frame.contains(target.frame) && !covered { return target }
                    }
                }
                guard let target, let viewport else {
                    // A lazy row has no accessibility ancestor until scrolled into view.
                    if let list = app.scrollViews.allElementsBoundByIndex.last(where: {
                        !$0.frame.isEmpty && $0.frame.intersects(app.frame)
                    }) {
                        list.swipeUp()
                    } else {
                        Thread.sleep(forTimeInterval: 0.25)
                    }
                    continue
                }
                let earlier = target.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: earlier ? 0.25 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.94, dy: earlier ? 0.8 : 0.25)))
            }
            XCTFail("No uncovered native target: \(name)")
            return app.buttons[name]
        }
        func capture(_ name: String) throws {
            try app.screenshot().pngRepresentation.write(to: captures.appendingPathComponent("input-\(name).png"))
        }
        func counter(_ taps: Int, callback: Int) {
            XCTAssertTrue(app.staticTexts["Taps: \(taps) / long: 0 / callback: \(callback)"].waitForExistence(timeout: 5))
        }

        try capture("initial")
        app.scrollViews.firstMatch.swipeUp()
        try capture("scrolled")
        reach("Save action").press(forDuration: 0.8)
        counter(1, callback: 1)
        reach("Replace callback").tap()
        reach("Rebuild parent").tap()
        reach("Save action").tap()
        counter(2, callback: 2)
        reach("Reorder actions").tap()
        XCTAssertGreaterThan(reach("Save action").frame.minX, reach("Back action").frame.minX)
        reach("Save action").tap()
        counter(3, callback: 2)
        reach("Toggle selection").tap()
        reach("Toggle enabled").tap()
        XCTAssertFalse(reach("Save action").isEnabled)
        reach("Toggle enabled").tap()
        reach("Change direction").tap()
        XCTAssertLessThan(reach("Save action").frame.minX, reach("Back action").frame.minX)
        reach("Change direction").tap()
        reach("Behind: on").tap()
        try capture("normal")
        reach("Behind: off").tap()

        reach("Push AppBar page").tap()
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 8))
        try capture("detail")
        // UIKit's content-pop gesture must begin outside native controls. The
        // visually narrow labels are hosted by full-width button hit targets.
        let viewport = try XCTUnwrap(app.scrollViews.allElementsBoundByIndex.last)
        let visible = viewport.frame.intersection(app.frame)
        let occupied = app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.map(\.frame)
            + app.navigationBars.allElementsBoundByIndex.filter { $0.isHittable }.map(\.frame)
        let bands = occupied.map { $0.intersection(visible) }.filter { !$0.isNull }
        let edges = ([visible.minY, visible.maxY] + bands.flatMap { [$0.minY, $0.maxY] }).sorted()
        let gaps = zip(edges, edges.dropFirst()).filter { lower, upper in
            upper - lower > 44 && !bands.contains { $0.minY < upper && $0.maxY > lower }
        }
        guard let gap = gaps.max(by: { $0.1 - $0.0 < $1.1 - $1.0 }) else {
            XCTFail("No measured blank content region for UIKit's content-pop gesture")
            return
        }
        let y = (gap.0 + gap.1) / 2
        let dy = (y - viewport.frame.minY) / viewport.frame.height
        for dx in [0.35, 0.48] {
            let point = CGPoint(x: viewport.frame.minX + viewport.frame.width * dx, y: y)
            XCTAssertTrue(visible.contains(point))
            XCTAssertFalse(occupied.contains { $0.contains(point) })
        }
        let start = viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: dy))
        let partial = viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: dy))
        // Release below UIKit's completion threshold with no forward fling.
        start.press(forDuration: 0.05, thenDragTo: partial,
            withVelocity: .slow, thenHoldForDuration: 0.25)
        XCTAssertTrue(app.navigationBars["Detail actions"].waitForExistence(timeout: 5))
        let back = app.navigationBars["Detail actions"].buttons.matching(identifier: "Native actions").firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 8))
        counter(3, callback: 2)

        reach("Push no-chrome page").tap()
        XCTAssertTrue(app.staticTexts["Detail body"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["Native actions"].isHittable)
        reach("Return page").tap()
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 8))
        reach("Open sheet").tap()
        XCTAssertTrue(app.staticTexts["Bare sheet"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["Native actions"].isHittable)
        reach("Dismiss sheet").tap()
        XCTAssertTrue(app.navigationBars["Native actions"].waitForExistence(timeout: 8))
        reach("Remove action").tap()
        XCTAssertFalse(app.buttons["Back action"].exists)
        reach("Save action").tap()
        counter(4, callback: 2)
        try capture("complete")
        print("MANAGED_APPBAR_PUBLIC_INPUT_COMPLETE")
    }


    func testManagedAppBarTitleAttributesPreserveNativeAppearance() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-managed-appbar-reference", "-title-attributes-only"]
        app.launch()
        XCTAssertTrue(app.buttons["Save action"].waitForExistence(timeout: 5))
        app.scrollViews.firstMatch.swipeUp()
        try app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath:
            "/tmp/natively-ios-managed-appbar-20261013/reference-title-attributes-scrolled.png"))
    }

    func testManagedAppBarReferenceAppearance() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (name, options) in [
            ("default", [String]()),
            ("title-appearance", ["-resolved-title-appearance"]),
            ("allocated-viewport", ["-allocated-safe-viewport"])
        ] {
            app.launchArguments = ["-managed-appbar-reference"] + options
            app.launch()
            XCTAssertTrue(app.buttons["Save action"].waitForExistence(timeout: 5))
            let resting = app.screenshot()
            try resting.pngRepresentation.write(to: URL(fileURLWithPath:
                "/tmp/natively-ios-managed-appbar-20261013/reference-\(name)-rest.png"))
            app.scrollViews.firstMatch.swipeUp()
            let scrolled = app.screenshot()
            try scrolled.pngRepresentation.write(to: URL(fileURLWithPath:
                "/tmp/natively-ios-managed-appbar-20261013/reference-\(name)-scrolled.png"))
            app.buttons["Save action"].press(forDuration: 0.8)
            app.terminate()
        }
    }


    func testNativelyIconButtonAppBarDirection() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.staticTexts["stage3-inspection"].waitForExistence(timeout: 45))
        app.buttons["Reorder actions"].tap()
        app.buttons["Change direction"].tap()
        let save = app.buttons["Save action"]
        let back = app.buttons["Back action"]
        let mirrored = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in save.frame.minX < back.frame.minX },
            object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [mirrored], timeout: 5), .completed)
    }

    func testNativelyIconButtonAppBarPublicFlow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.staticTexts["stage3-inspection"].waitForExistence(timeout: 45))

        func reach(_ name: String) -> XCUIElement {
            for _ in 0..<8 {
                let matches = app.buttons.matching(identifier: name).allElementsBoundByIndex
                if let target = matches.last(where: { $0.isHittable }) {
                    if name.hasSuffix("action") { return target }
                    let visible = listViewport(app, containing: name)?.frame ?? app.frame
                    if visible.contains(target.frame) { return target }
                }
                guard let target = matches.last,
                      let viewport = listViewport(app, containing: name) else {
                    // A lazy row has no accessibility ancestor until scrolled into view.
                    if let list = app.scrollViews.allElementsBoundByIndex.last(where: {
                        !$0.frame.isEmpty && $0.frame.intersects(app.frame)
                    }) {
                        list.swipeUp()
                    } else {
                        Thread.sleep(forTimeInterval: 0.25)
                    }
                    continue
                }
                let earlier = target.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: earlier ? 0.2 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.94, dy: earlier ? 0.8 : 0.2)))
            }
            XCTFail("No uncovered native target: \(name)")
            return app.buttons[name]
        }
        func counter(_ taps: Int, _ long: Int = 0, _ callback: Int = 1) {
            XCTAssertTrue(app.staticTexts["Taps: \(taps) / long: \(long) / callback: \(callback)"].waitForExistence(timeout: 5))
        }
        reach("Save action").press(forDuration: 0.8); counter(1)
        reach("Rebuild parent").tap()
        reach("Replace callback").tap()
        reach("Save action").tap(); counter(2, 0, 2)
        reach("Reorder actions").tap()
        let save = reach("Save action")
        let back = reach("Back action")
        let check = app.buttons["Check action"]
        XCTAssertGreaterThan(save.frame.minX, back.frame.minX)
        XCTAssertGreaterThan(back.frame.minX, check.frame.minX)
        save.tap(); counter(3, 0, 2)
        reach("Toggle selection").tap()
        reach("Toggle enabled").tap()
        let disabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == false"), object: app.buttons["Save action"])
        XCTAssertEqual(XCTWaiter.wait(for: [disabled], timeout: 5), .completed)
        reach("Toggle enabled").tap()
        reach("Change tint").tap()
        reach("Change tint").tap()
        reach("Toggle selection").tap()
        reach("Standard icon").press(forDuration: 0.9); counter(3, 1, 2)
        for name in ["Filled icon", "Tonal icon", "Outlined icon"] {
            reach(name).press(forDuration: 0.8)
        }
        counter(6, 1, 2)
        reach("Focus standard").tap()
        reach("Change direction").tap()
        XCTAssertLessThan(reach("Save action").frame.minX, reach("Back action").frame.minX)
        reach("Change direction").tap()
        reach("Update during hold").tap()
        reach("Standard icon").press(forDuration: 2.8); counter(6, 2, 2)
        let cancelled = reach("Standard icon")
        cancelled.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.08, thenDragTo: app.scrollViews.firstMatch.coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)))
        counter(6, 2, 2)
        reach("Remove action").tap()
        XCTAssertFalse(app.buttons["Back action"].exists)
        reach("Open sheet").tap()
        // iOS sheets are ineligible for AppBar under controller-managed chrome.
        XCTAssertTrue(app.staticTexts["Bare sheet"].waitForExistence(timeout: 8))
        reach("Dismiss sheet").tap()
        XCTAssertTrue(app.staticTexts["Native actions"].waitForExistence(timeout: 8))
        reach("Save action").tap(); counter(7, 2, 2)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Stage 3 public completion"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("STAGE3_ICON_APPBAR_PUBLIC_INPUT_COMPLETE")
    }

    func testNativelyNativeTitleIconPublicFlow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.staticTexts["native-content-inspection"].waitForExistence(timeout: 35))

        func reach(_ name: String) -> XCUIElement {
            let target = app.buttons[name]
            XCTAssertTrue(target.waitForExistence(timeout: 8))
            for _ in 0..<8 {
                let viewport = app.scrollViews.firstMatch
                if target.isHittable && viewport.frame.contains(target.frame) { return target }
                let earlier = target.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: earlier ? 0.2 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.92, dy: earlier ? 0.8 : 0.2)))
            }
            XCTFail("No uncovered measured target: \(name)")
            return target
        }
        func counter(_ saves: Int, _ long: Int = 0) {
            XCTAssertTrue(app.staticTexts["Native content saves: \(saves) / long: \(long)"].waitForExistence(timeout: 5))
        }
        reach("Native content action").tap(); counter(1)
        reach("Native content action").tap(); counter(2)
        reach("Native content action").press(forDuration: 0.9); counter(2, 1)
        reach("Content direction").tap()
        reach("Native content action").tap(); counter(3, 1)
        reach("Content direction").tap()
        reach("Content foreground").tap()
        reach("Native content action").tap(); counter(4, 1)
        reach("Content foreground").tap()
        reach("Content enabled").tap()
        let disabled = NSPredicate(format: "enabled == false")
        let disabledWait = XCTNSPredicateExpectation(predicate: disabled, object: app.buttons["Native content action"])
        XCTAssertEqual(XCTWaiter.wait(for: [disabledWait], timeout: 5), .completed)
        reach("Content enabled").tap()
        reach("Content icon").tap()
        reach("Content rich title").tap()
        reach("Content rich title").tap()
        reach("Content icon").tap()
        reach("Content outline").tap()
        reach("Content outline").tap()
        reach("Content focus").tap()
        reach("Content update during contact").tap()
        reach("Native content action").press(forDuration: 0.9); counter(4, 2)
        let cancelled = reach("Native content action")
        cancelled.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.scrollViews.firstMatch.coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: 0.14)))
        counter(4, 2)
        reach("Remove content action").tap()
        XCTAssertFalse(app.buttons["Native content action"].exists)
        reach("Restore content action").tap()
        reach("Native content action").tap(); counter(5, 2)
        print("NATIVE_TITLE_ICON_PUBLIC_INPUT_COMPLETE")
    }

    func testNativelyTextButtonCallbackUpdates() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.staticTexts["text-button-update-inspection"].waitForExistence(timeout: 30))

        func reach(_ name: String) -> XCUIElement {
            let target = app.buttons[name]
            XCTAssertTrue(target.waitForExistence(timeout: 8))
            for _ in 0..<6 {
                let viewport = app.scrollViews.firstMatch
                if target.isHittable && viewport.frame.contains(target.frame) { return target }
                let earlier = target.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: earlier ? 0.2 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.92, dy: earlier ? 0.8 : 0.2)))
            }
            XCTFail("No uncovered measured target: \(name)")
            return target
        }
        var saves = 0
        func save(_ label: String = "Save", hold: Double = 0) {
            if hold == 0 { reach(label).tap() } else { reach(label).press(forDuration: hold) }
            saves += 1
            XCTAssertTrue(app.staticTexts["Saved \(saves) times"].waitForExistence(timeout: 5))
        }
        for _ in 0..<4 { save() }
        save(hold: 0.8)
        for _ in 0..<3 { reach("Callback system reference").tap() }
        reach("Callback system reference").press(forDuration: 3)
        XCTAssertTrue(app.staticTexts["UIKit saves 4"].exists)
        // Starting a native scroll on Save cancels activation.
        let cancelled = reach("Save")
        cancelled.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: app.scrollViews.firstMatch.coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: 0.16)))
        XCTAssertTrue(app.staticTexts["Saved 5 times"].exists)
        reach("Rebuild unchanged").tap()
        XCTAssertTrue(app.staticTexts["Parent rebuilds: 1"].exists)
        for _ in 0..<2 {
            reach("Change Save label").tap()
            XCTAssertTrue(app.buttons["Saved"].exists)
            reach("Change Save label").tap()
            XCTAssertTrue(app.buttons["Save"].exists)
        }
        reach("Change Save foreground").tap()
        save()
        reach("Change Save foreground").tap()
        reach("Update while held").tap()
        save(hold: 3)
        XCTAssertTrue(app.staticTexts["Parent rebuilds: 2"].exists)
        reach("Disable Save").tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        reach("Enable Save").tap()
        XCTAssertTrue(app.buttons["Save"].isEnabled)
        save()
        print("TEXT_BUTTON_CALLBACK_INPUT_COMPLETE")
    }

    func testNativelyTextButtonImplicitOverlayPublicFlow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.staticTexts["text-button-overlay-inspection"].waitForExistence(timeout: 30))

        func reach(_ label: String) -> XCUIElement {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            for _ in 0..<6 {
                let viewport = app.scrollViews.firstMatch
                if button.isHittable && viewport.frame.contains(button.frame) { return button }
                let earlier = button.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: earlier ? 0.2 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.9, dy: earlier ? 0.8 : 0.2)))
            }
            XCTFail("No uncovered native target: \(label)")
            return button
        }

        var saves = 0
        func activate(_ label: String, held: Bool = false) {
            let button = reach(label)
            if held { button.press(forDuration: 0.8) } else { button.tap() }
            saves += 1
            XCTAssertTrue(app.staticTexts["Saved \(saves) times"].waitForExistence(timeout: 5))
        }

        activate("Save")
        activate("Save", held: true)
        reach("Disable Save").tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        reach("Enable Save").tap()
        XCTAssertTrue(app.buttons["Save"].isEnabled)

        activate("Save changes")
        activate("Save changes", held: true)
        let reference = app.buttons["Overlay system reference"]
        XCTAssertTrue(reference.waitForExistence(timeout: 5))
        reference.press(forDuration: 0.8)
        reach("Change style").tap()
        XCTAssertTrue(app.buttons["Restore style"].waitForExistence(timeout: 5))
        activate("Save changes")
        activate("Save changes", held: true)
        reference.press(forDuration: 0.8)
        reach("Restore style").tap()

        // A real touch beginning on the button must yield to UIKit scrolling.
        let styled = reach("Save changes")
        let viewport = app.scrollViews.firstMatch
        styled.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: viewport.coordinate(
                withNormalizedOffset: CGVector(dx: 0.5, dy: 0.18)))
        XCTAssertTrue(app.staticTexts["Saved \(saves) times"].exists,
            "Scrolling cancels activation rather than invoking Save changes")
        reach("Tap or hold").press(forDuration: 1)
        XCTAssertTrue(app.staticTexts["Taps: 0 / Long presses: 1"].waitForExistence(timeout: 5))
        print("IMPLICIT_OVERLAY_INPUT_COMPLETE saves=\(saves) native quick taps/holds/scroll cancellation/long press")
    }

    func testNativelyOrdinaryTextScaleFlow() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        func reveal(_ element: XCUIElement) {
            XCTAssertTrue(element.waitForExistence(timeout: 15))
            for _ in 0..<8 {
                let viewport = app.scrollViews.firstMatch
                if viewport.frame.contains(element.frame) && element.isHittable { return }
                let earlier = element.frame.midY < viewport.frame.midY
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: earlier ? 0.2 : 0.8))
                    .press(forDuration: 0.05, thenDragTo: viewport.coordinate(
                        withNormalizedOffset: CGVector(dx: 0.08, dy: earlier ? 0.8 : 0.2)))
            }
            XCTFail("No uncovered measured target: \(element)")
        }
        let marker = app.staticTexts["text-scale-inspection"]
        for step in 0...2 {
            reveal(marker)
            let wait = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                marker.value as? String == "step=\(step)"
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 15), .completed)
            if step < 2 {
                let button = app.buttons["Change scale"]
                reveal(button)
                button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
    }

    func testNativelyStyledTextButtonPublicFlow() throws {
        try runStyledTextButtonPublicFlow(appearanceOnly: false)
    }

    func testNativelyLabelButtonVariants() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let labels = ["Filled", "Tonal", "Outlined", "Elevated"].flatMap { [$0, "\($0) icon"] }
        let buttons = labels.map { app.buttons[$0] }
        XCTAssertTrue(buttons[0].waitForExistence(timeout: 20), app.debugDescription)

        var activations = 0
        for appearance in ["light", "dark"] {
            if appearance == "dark" { app.buttons["Toggle appearance"].tap() }
            XCTAssertTrue(app.staticTexts["Appearance \(appearance)"].waitForExistence(timeout: 8))
            let capture = XCTAttachment(screenshot: app.screenshot())
            capture.name = "label-buttons-\(appearance)"
            capture.lifetime = .keepAlways
            add(capture)

            for button in buttons {
                XCTAssertTrue(button.isHittable && button.isEnabled, button.label)
                button.tap()
                activations += 1
                XCTAssertTrue(app.staticTexts["Activations \(activations)"].waitForExistence(timeout: 5))
            }
            app.buttons["Toggle enabled"].tap()
            for button in buttons {
                XCTAssertFalse(button.isEnabled, button.label)
                button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
            XCTAssertTrue(app.staticTexts["Activations \(activations)"].exists)
            app.buttons["Toggle enabled"].tap()
        }

        app.buttons["Toggle filled variant"].tap()
        buttons[0].tap()
        XCTAssertTrue(app.staticTexts["Activations \(activations + 1)"].waitForExistence(timeout: 5))
    }

    func testNativelyStyledTextButtonAppearanceFlow() throws {
        continueAfterFailure = false
        try runStyledTextButtonPublicFlow(appearanceOnly: true)
    }

    private func runStyledTextButtonPublicFlow(appearanceOnly: Bool) throws {
        print("STYLED_BUTTON_INPUT_PROFILE appearanceOnly=\(appearanceOnly)")
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let inspection = app.staticTexts["styled-inspection"]
        XCTAssertTrue(inspection.waitForExistence(timeout: 30), app.debugDescription)
        func reach(_ label: String) -> XCUIElement {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10), label)
            for _ in 0..<7 {
                let viewport = app.scrollViews.firstMatch
                // The covering page uses an ordinary Column. Both pages must
                // expose a measured, uncovered target before native input.
                let visibleFrame = viewport.exists ? viewport.frame : app.frame
                if visibleFrame.contains(button.frame) && button.isHittable { return button }
                guard viewport.exists else {
                    XCTFail("No uncovered measured native target \(label)")
                    return button
                }
                let earlier = button.frame.midY < viewport.frame.midY
                let start = viewport.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.08, dy: earlier ? 0.2 : 0.8))
                let end = viewport.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.08, dy: earlier ? 0.8 : 0.2))
                start.press(forDuration: 0.05, thenDragTo: end)
            }
            XCTFail("No uncovered measured native target \(label)")
            return button
        }
        func phase(_ value: String, _ taps: Int, _ longs: Int) {
            // The status is a real Dart label inside the lazy native scroll
            // viewport. Reveal it before querying AX; offscreen labels are not
            // necessarily exposed by UIKit's accessibility snapshot.
            for _ in 0..<7 {
                let viewport = app.scrollViews.firstMatch
                XCTAssertTrue(viewport.exists)
                if inspection.exists && viewport.frame.contains(inspection.frame) { break }
                viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.2))
                    .press(
                        forDuration: 0.05,
                        thenDragTo: viewport.coordinate(
                            withNormalizedOffset: CGVector(dx: 0.08, dy: 0.8)))
            }
            XCTAssertTrue(
                inspection.exists && app.scrollViews.firstMatch.frame.contains(inspection.frame),
                "Measured status label revealed")
            let expected = "Styled phase: \(value) / tap: \(taps) / long: \(longs)"
            let wait = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in
                    guard inspection.exists, let text = inspection.value as? String,
                        let sample = try? JSONSerialization.jsonObject(with: Data(text.utf8))
                            as? [String: Any]
                    else { return false }
                    return sample["status"] as? String == expected
                        && sample["retained"] as? Bool == true
                }, object: nil)
            XCTAssertEqual(
                XCTWaiter.wait(for: [wait], timeout: 15), .completed,
                "\(expected); observed \(String(describing: inspection.value))")
        }
        func tap(_ label: String) throws {
            let target = reach(label)
            let viewport = app.scrollViews.firstMatch
            if !viewport.exists {
                target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                return
            }
            var measuredFrame: CGRect?
            let wait = XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in
                    guard let text = inspection.value as? String,
                        let sample = try? JSONSerialization.jsonObject(with: Data(text.utf8))
                            as? [String: Any],
                        let targets = sample["targets"] as? [String: Any],
                        let live = targets[label] as? [String: Any],
                        let x = live["x"] as? Double, let y = live["y"] as? Double,
                        let width = live["width"] as? Double, let height = live["height"] as? Double
                    else { return false }
                    let frame = CGRect(x: x, y: y, width: width, height: height)
                    let accessible = target.frame
                    guard abs(frame.midX - accessible.midX) < 1,
                        abs(frame.midY - accessible.midY) < 1,
                        viewport.frame.contains(frame), live["uncovered"] as? Bool == true
                    else { return false }
                    measuredFrame = frame
                    return true
                }, object: nil)
            let outcome = XCTWaiter.wait(for: [wait], timeout: 5)
            XCTAssertEqual(
                outcome, .completed, "Live UIKit/AX geometry and uncovered hit for \(label)")
            let frame = try XCTUnwrap(measuredFrame, "No verified live point for \(label)")
            print("STYLED_BUTTON_INPUT \(label) frame=\(frame)")
            app.coordinate(withNormalizedOffset: .zero)
                .withOffset(
                    CGVector(dx: frame.midX - app.frame.minX, dy: frame.midY - app.frame.minY)
                ).tap()
        }
        phase("ready", 0, 0)
        // Query the actual UIKit accessibility snapshot before native activation.
        XCTAssertEqual(app.buttons.matching(identifier: "Styled action").count, 1)
        try tap("Styled action")
        phase("tap", 1, 0)
        reach("Styled action").press(forDuration: 0.9)
        phase("long", 1, 1)
        // Native movement into the scroll view cancels the button; no synthetic callback.
        let action = reach("Styled action")
        let viewport = app.scrollViews.firstMatch
        action.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.1,
            thenDragTo: viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.65)))
        phase("long", 1, 1)
        try tap("Press only")
        phase("press-only", 1, 1)
        reach("Styled action").press(forDuration: 0.9)
        phase("tap", 2, 1)
        try tap("Long only")
        phase("long-only", 2, 1)
        try tap("Styled action")
        phase("long-only", 2, 1)
        reach("Styled action").press(forDuration: 0.9)
        phase("long", 2, 2)
        try tap("Disable styled")
        phase("disabled", 2, 2)
        XCTAssertFalse(app.buttons["Styled action"].isEnabled)
        try tap("Both callbacks")
        phase("both", 2, 2)
        try tap("Change style")
        phase("style", 2, 2)
        try tap("Child colour")
        phase("child", 2, 2)
        try tap("Child colour")
        phase("child-cleared", 2, 2)
        try tap("Change scale")
        phase("scale", 2, 2)
        try tap("Update while held")
        phase("armed", 2, 2)
        reach("Styled action").press(forDuration: 0.25)
        phase("tap", 3, 2)
        try tap("Disable during hold")
        phase("disable-armed", 3, 2)
        reach("Styled action").press(forDuration: 0.25)
        phase("contact-disabled", 3, 2)
        try tap("Both callbacks")
        phase("both", 3, 2)
        try tap("Request button focus")
        XCTAssertEqual(app.keyboards.count, 0)
        if appearanceOnly {
            // Natural Row shares the demo's tap callback. Compare it after the
            // original callback assertions, then prove its one activation.
            _ = reach("Styled action")
            print("SYSTEM_FADE_COMPARISON_INPUT_BEGIN")
            let reference = app.buttons["System fade reference"]
            XCTAssertTrue(reference.waitForExistence(timeout: 10))
            XCTAssertTrue(reference.isHittable)
            reference.press(forDuration: 0.9)
            phase("both", 3, 2)
            reach("Natural Row").press(forDuration: 0.9)
            phase("tap", 4, 2)
            print("SYSTEM_FADE_COMPARISON_INPUT_COMPLETE")
            try app.screenshot().pngRepresentation.write(
                to: URL(fileURLWithPath: "/tmp/natively-text-button-ios-public-restored.png"))
            print("STYLED_BUTTON_APPEARANCE_INPUT_COMPLETE removal-not-run")
            return
        }
        try tap("Cover styled")
        XCTAssertTrue(app.staticTexts["TextButton covered page"].waitForExistence(timeout: 15))
        try tap("Return")
        XCTAssertTrue(app.staticTexts["TextButton covered page"].waitForNonExistence(timeout: 15))
        try tap("Remove styled")
        phase("removed", 3, 2)
        XCTAssertTrue(app.buttons["Styled action"].waitForNonExistence(timeout: 10))
        try tap("Finish styled")
        phase("complete", 3, 2)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "styled-text-button-complete"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testNativelyTextButtonPublicFlow() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let inspection = app.staticTexts["text-button-inspection"]
        XCTAssertTrue(inspection.waitForExistence(timeout: 30), app.debugDescription)
        func phase(_ name: String, _ calls: String) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let value = inspection.value as? String,
                    let s = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any]
                    else { return false }
                return s["phase"] as? String == name && s["retained"] as? Bool == true &&
                    s["calls"] as? String == calls
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed, name)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "text-button-" + name
            shot.lifetime = .keepAlways
            add(shot)
            print("TEXT_BUTTON_UI \(name) \(String(describing: inspection.value))")
        }
        func tap(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10), app.debugDescription)
            let frame = button.frame
            XCTAssertTrue(app.frame.contains(frame), "Full measured button inside foreground window")
            XCTAssertGreaterThan(frame.width, 0)
            XCTAssertGreaterThan(frame.height, 0)
            XCTAssertEqual(app.keyboards.count, 0)
            if button.isEnabled { XCTAssertTrue(button.isHittable, app.debugDescription) }
            // The dedicated fixture has no slots/overlays; the hosted observer
            // independently verifies the retained current native frame.
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        phase("ready", "Old: 0 / New: 0")
        XCTAssertEqual(app.buttons.matching(identifier: "Projected action").count, 1)
        tap("Projected action"); phase("old-tap", "Old: 1 / New: 0")
        tap("Disable"); phase("disabled", "Old: 1 / New: 0")
        XCTAssertFalse(app.buttons["Projected action"].isEnabled)
        tap("Projected action"); phase("disabled", "Old: 1 / New: 0")
        tap("Enable latest"); phase("reenabled", "Old: 1 / New: 0")
        tap("Projected action"); phase("new-tap-1", "Old: 1 / New: 1")
        for (control, checkpoint) in [("Change title", "renamed"), ("Change font", "font"),
            ("Red foreground", "red"), ("Clear foreground", "clear"), ("Scale text", "scaled"),
            ("Dark appearance", "dark")] {
            tap(control); phase(checkpoint, "Old: 1 / New: 1")
        }
        let target = app.buttons["Projected action"].frame
        tap("Open page")
        XCTAssertTrue(app.staticTexts["TextButton covered page"].waitForExistence(timeout: 15))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: target.midX - app.frame.minX, dy: target.midY - app.frame.minY)).tap()
        tap("Return")
        XCTAssertTrue(app.staticTexts["TextButton covered page"].waitForNonExistence(timeout: 15))
        tap("Restore check"); phase("restored", "Old: 1 / New: 1")
        tap("Projected action"); phase("new-tap-2", "Old: 1 / New: 2")
        tap("Remove"); phase("removed", "Old: 1 / New: 2")
        XCTAssertTrue(app.buttons["Projected action"].waitForNonExistence(timeout: 10))
        tap("Finish")
    }

    func testNativelyButtonCompatibleUpdates() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let inspection = app.staticTexts["button-update-inspection"]
        XCTAssertTrue(inspection.waitForExistence(timeout: 30))

        func expect(_ phase: String, label: String, calls: String) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let value = inspection.value as? String,
                      let sample = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any]
                else { return false }
                return sample["phase"] as? String == phase && sample["label"] as? String == label &&
                    sample["calls"] as? String == calls && sample["retained"] as? Bool == true &&
                    sample["displayed"] as? Bool == true
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed, phase)
            print("BUTTON_UPDATE_UI \(String(describing: inspection.value))")
        }

        func control(_ label: String) -> XCUIElement {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            XCTAssertTrue(app.frame.contains(button.frame))
            XCTAssertGreaterThan(button.frame.width, 0)
            XCTAssertGreaterThan(button.frame.height, 0)
            XCTAssertEqual(app.keyboards.count, 0)
            if button.isEnabled { XCTAssertTrue(button.isHittable) }
            return button
        }

        func tap(_ label: String) {
            control(label).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }

        expect("ready", label: "Save", calls: "Old: 0 / New: 0")
        let originalFrame = control("Save").frame
        tap("Save")
        expect("old-tap", label: "Save", calls: "Old: 1 / New: 0")
        for iteration in 0..<8 {
            let label = iteration.isMultiple(of: 2) ? "Saved" : "Save"
            tap("Change label")
            expect("renamed", label: label, calls: "Old: 1 / New: 0")
            XCTAssertEqual(control(label).frame, originalFrame)
        }
        tap("Replace callback")
        expect("callback-updated", label: "Save", calls: "Old: 1 / New: 0")
        tap("Save")
        expect("new-tap-1", label: "Save", calls: "Old: 1 / New: 1")
        tap("Disable")
        expect("disabled", label: "Save", calls: "Old: 1 / New: 1")
        tap("Save")
        expect("disabled", label: "Save", calls: "Old: 1 / New: 1")
        tap("Enable latest")
        expect("reenabled", label: "Save", calls: "Old: 1 / New: 1")
        tap("Restore check")
        expect("restored", label: "Save", calls: "Old: 1 / New: 1")
        tap("Save")
        expect("new-tap-2", label: "Save", calls: "Old: 1 / New: 2")
        tap("Update during hold")
        control("Save").press(forDuration: 3)
        expect("new-tap-3", label: "Saved", calls: "Old: 1 / New: 3")

        // A genuine drag ending outside the measured control cancels activation.
        let target = control("Saved")
        target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: app.staticTexts["Natively Button demo"]
                .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        expect("new-tap-3", label: "Saved", calls: "Old: 1 / New: 3")
        tap("Finish")
    }

    func testNativelyButtonLabelDisabled() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let inspection = app.staticTexts["button-inspection"]
        XCTAssertTrue(inspection.waitForExistence(timeout: 30))
        var targetFrame = CGRect.zero
        func phase(_ name: String, _ calls: String) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let value = inspection.value as? String,
                    let s = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any]
                    else { return false }
                return s["phase"] as? String == name && s["retained"] as? Bool == true &&
                    s["calls"] as? String == calls
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed, name)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "button-" + name
            shot.lifetime = .keepAlways
            add(shot)
            print("BUTTON_UI \(name) \(String(describing: inspection.value))")
        }
        func tap(_ label: String) {
            let button = app.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10))
            let frame = button.frame
            XCTAssertTrue(app.frame.contains(frame), "Full measured button inside foreground window")
            XCTAssertGreaterThan(frame.width, 0)
            XCTAssertGreaterThan(frame.height, 0)
            XCTAssertEqual(app.keyboards.count, 0)
            // Disabled controls intentionally are not isHittable. A genuine
            // coordinate tap at their measured centre proves native suppression.
            if button.isEnabled { XCTAssertTrue(button.isHittable) }
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        phase("ready", "Old: 0 / New: 0")
        targetFrame = app.buttons["Save"].frame
        tap("Save"); phase("old-tap", "Old: 1 / New: 0")
        tap("Disable"); phase("disabled", "Old: 1 / New: 0")
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        tap("Save"); phase("disabled", "Old: 1 / New: 0")
        tap("Enable latest"); phase("reenabled", "Old: 1 / New: 0")
        tap("Save"); phase("new-tap-1", "Old: 1 / New: 1")
        tap("Change label"); phase("renamed", "Old: 1 / New: 1")
        XCTAssertEqual(app.buttons["Saved"].frame, targetFrame)
        tap("Open page")
        XCTAssertTrue(app.staticTexts["Button covered page"].waitForExistence(timeout: 15))
        // Convert the previously measured root hit point to the app coordinate
        // space. The covering page must own this touch rather than the old button.
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: targetFrame.midX - app.frame.minX, dy: targetFrame.midY - app.frame.minY)).tap()
        tap("Return")
        XCTAssertTrue(app.staticTexts["Button covered page"].waitForNonExistence(timeout: 15))
        tap("Restore check"); phase("restored", "Old: 1 / New: 1")
        tap("Saved"); phase("new-tap-2", "Old: 1 / New: 2")
        tap("Remove"); phase("removed", "Old: 1 / New: 2")
        XCTAssertTrue(app.buttons["Saved"].waitForNonExistence(timeout: 10))
        tap("Finish")
    }

    func testNativelyScaffoldBottomSpacing() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let viewport = app.scrollViews["spacing-inspection"]
        XCTAssertTrue(app.staticTexts["Natively Scaffold demo"].waitForExistence(timeout: 30))
        app.buttons["Top: off"].tap()
        app.buttons["Bottom: off"].tap()
        XCTAssertTrue(viewport.waitForExistence(timeout: 15))
        func phase(_ name: String) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let value = viewport.value as? String,
                    let s = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any]
                    else { return false }
                return s["phase"] as? String == name && s["retained"] as? Bool == true
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 15), .completed, name)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "spacing-" + name
            shot.lifetime = .keepAlways
            add(shot)
            print("SPACING_UI \(name) \(String(describing: viewport.value))")
        }
        phase("bare-hidden")
        app.buttons["Bar safe: off"].tap()
        phase("safe-hidden")
        app.buttons["Focus visible"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("spacing")
        phase("safe-keyboard")
        app.buttons["Bar safe: on"].tap()
        phase("bare-keyboard")
        app.buttons["Hide keyboard"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        phase("bare-hidden")
        let increment = app.buttons["Increment"]
        for _ in 0..<8 {
            let frame = increment.frame
            let visible = viewport.frame
            if visible.contains(CGPoint(x: frame.midX, y: frame.midY)) { break }
            let upper = viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            let lower = viewport.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            upper.press(forDuration: 0.1, thenDragTo: lower, withVelocity: .slow,
                thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(viewport.frame.contains(CGPoint(x: increment.frame.midX, y: increment.frame.midY)))
        increment.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Count: 1 / light"].waitForExistence(timeout: 10))
        increment.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    func testFlutterScaffoldBottomSpacing() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.comparison.nativelySpacingFlutterPublic")
        app.activate()
        XCTAssertTrue(app.staticTexts["Natively Scaffold demo"].waitForExistence(timeout: 30))
        app.buttons["Top: off"].tap()
        app.buttons["Bottom: off"].tap()

        func record(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "flutter-spacing-" + name
            shot.lifetime = .keepAlways
            add(shot)
            print("FLUTTER_SPACING_UI \(name) \(app.debugDescription)")
        }

        record("bare-hidden")
        app.buttons["Bar safe: off"].tap()
        XCTAssertTrue(app.buttons["Bar safe: on"].waitForExistence(timeout: 10))
        record("safe-hidden")
        app.buttons["Focus visible"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("spacing")
        record("safe-keyboard")
        app.buttons["Bar safe: on"].tap()
        XCTAssertTrue(app.buttons["Bar safe: off"].waitForExistence(timeout: 10))
        record("bare-keyboard")
        app.buttons["Hide keyboard"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        record("bare-restored")
    }

    func testNativelyThemeRotation() {
        let device = XCUIDevice.shared
        let oldOrientation = device.orientation
        let oldAppearance = device.appearance
        defer {
            device.orientation = oldOrientation
            device.appearance = oldAppearance
        }

        device.orientation = .portrait
        device.appearance = .light
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        XCTAssertTrue(app.staticTexts["Natively theme demo"].waitForExistence(timeout: 30))

        var count = 0
        for mode in ["Light", "Dark"] {
            app.buttons[mode].tap()
            app.buttons["Increment"].tap()
            count += 1
            XCTAssertTrue(app.staticTexts["Count: \(count)"].waitForExistence(timeout: 10))
            for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
                device.orientation = orientation
                // XCTest waits for UIKit quiescence; movies capture the intervening frames.
                XCTAssertTrue(app.staticTexts["Selected theme: \(mode.lowercased())"].exists)
                XCTAssertTrue(app.staticTexts["Count: \(count)"].exists)
                XCTAssertTrue(app.staticTexts["Local amber override"].exists)
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "rotation-\(mode)-\(orientation.rawValue)"
                shot.lifetime = .keepAlways
                add(shot)
                print("ROTATION_UI \(mode) \(orientation.rawValue) \(app.debugDescription)")
            }
        }

        app.buttons["Increment"].tap()
        XCTAssertTrue(app.staticTexts["Count: 3"].waitForExistence(timeout: 10))
        app.buttons["Light"].tap()
        XCTAssertTrue(app.staticTexts["Selected theme: light"].waitForExistence(timeout: 10))
    }

    // External controls and real keyboard for the installed shared Dart target.
    func testNativelyScaffoldManualReturn() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        if !app.scrollViews["scaffold-native-inspection"].exists { app.launch() }
        XCTAssertTrue(app.staticTexts["Natively Scaffold demo"].waitForExistence(timeout: 30))
        // Other mounted checkpoints may have changed these public controls.
        for title in ["Top: on", "Bottom: on", "SafeArea: on", "Height: 80"] {
            if app.buttons[title].exists { app.buttons[title].tap() }
        }
        if app.staticTexts["Count: 0 / dark"].exists { app.buttons["Change theme"].tap() }
        app.buttons["Resize: on"].tap()
        app.buttons["Focus final"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        let viewport = app.scrollViews.containing(.staticText,
            identifier: "Natively Scaffold demo").firstMatch
        let editor = app.textFields["Final editor"]
        // Type through the current responder; do not ask XCTest to reveal it.
        app.typeText("manual")
        func settle() {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let value = viewport.value as? String,
                      let data = value.data(using: .utf8),
                      let sample = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                else { return false }
                return sample["dragging"] as? Bool == false &&
                    sample["decelerating"] as? Bool == false
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed,
                "Native inspection must prove the drag and deceleration ended")
        }
        func capture(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "manual-" + name; shot.lifetime = .keepAlways; add(shot)
            print("SCAFFOLD_MANUAL \(name) viewport=\(viewport.frame) field=\(editor.frame) keyboard=\(app.keyboards.firstMatch.frame) native=\(String(describing: viewport.value))")
        }
        func drag(towardsEnd: Bool) {
            let visibleHeight = min(viewport.frame.maxY,
                app.keyboards.firstMatch.frame.minY) - viewport.frame.minY
            let origin = viewport.coordinate(withNormalizedOffset: .zero)
            let upper = origin.withOffset(CGVector(dx: viewport.frame.width * 0.5,
                dy: visibleHeight * 0.25))
            let lower = origin.withOffset(CGVector(dx: viewport.frame.width * 0.5,
                dy: visibleHeight * 0.8))
            (towardsEnd ? lower : upper).press(forDuration: 0.1,
                thenDragTo: towardsEnd ? upper : lower,
                withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        capture("initial")
        drag(towardsEnd: false)
        drag(towardsEnd: false)
        settle()
        capture("away")
        let away = editor.frame
        // Quiescent screenshots after a real gesture verify the settled view.
        capture("away-settled")
        XCTAssertEqual(editor.frame, away, "No automatic replay after user scrolling")
        for _ in 0..<4 { drag(towardsEnd: true) }
        settle()
        capture("returned")
        XCTAssertLessThanOrEqual(editor.frame.maxY, app.keyboards.firstMatch.frame.minY + 1,
            "The field must be reachable after release, outside elastic overscroll")
        XCTAssertEqual(editor.value as? String, "manual")
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        viewport.swipeDown(velocity: .fast)
        viewport.swipeDown(velocity: .fast)
        app.buttons["Increment"].tap()
    }

    func testNativelyScaffoldBodyExtension() throws {
        // Stop at the first failed requirement before using its geometry.
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.scrollViews["extension-root-inspection"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["Scaffold sheet demo"].exists,
            "The paired flow must start on the fresh root, without a presented sheet")
        var sheet = false
        func viewport() -> XCUIElement {
            app.scrollViews[sheet ? "extension-sheet-inspection" : "extension-root-inspection"]
        }
        func sample() throws -> [String: Any] {
            let value = try XCTUnwrap(viewport().value as? String)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
        }
        func action(_ title: String) -> XCUIElement {
            let buttons = app.buttons.matching(identifier: title).allElementsBoundByIndex
            return buttons.last { $0.isHittable } ?? app.buttons[title].firstMatch
        }
        func tap(_ title: String) {
            XCTAssertTrue(action(title).waitForExistence(timeout: 10), title)
            if title.hasPrefix("Bar taps:") { action(title).tap(); return }
            for attempt in 0...6 {
                let target = action(title).frame
                var visible = viewport().frame
                if let s = try? sample(), let top = s["top"] as? [Double], top.count == 4 {
                    let edge = top[1] + top[3]
                    if edge > visible.minY { visible = CGRect(x: visible.minX, y: edge, width: visible.width, height: max(0, visible.maxY - edge)) }
                }
                if let s = try? sample(), let bottom = s["bottom"] as? [Double], bottom.count == 4 {
                    visible.size.height = max(0, min(visible.maxY, bottom[1]) - visible.minY)
                }
                if app.keyboards.firstMatch.exists {
                    visible.size.height = max(0, min(visible.maxY, app.keyboards.firstMatch.frame.minY) - visible.minY)
                }
                let point = target.intersection(visible)
                if !point.isNull && point.height >= 8 && action(title).isHittable {
                    action(title).coordinate(withNormalizedOffset: .zero)
                      .withOffset(CGVector(dx: point.midX - target.minX, dy: point.midY - target.minY)).tap()
                    return
                }
                XCTAssertGreaterThan(visible.height, 20, "Uncovered measured viewport for \(title)")
                if attempt == 6 { break }
                let origin = viewport().coordinate(withNormalizedOffset: .zero)
                let earlier = target.midY < visible.midY
                // Start in the measured viewport's middle, away from the
                // controls near its top. Shorten the drag as the target nears
                // the uncovered edge, rather than repeatedly overshooting it.
                let distance = earlier
                  ? visible.minY + target.height / 2 + 8 - target.midY
                  : target.midY - (visible.maxY - target.height / 2 - 8)
                let travel = min(visible.height * 0.45, max(40, distance))
                let from = visible.midY
                let to = from + (earlier ? travel : -travel)
                let offset = (try? sample()["offset"] as? Double) ?? -1
                print("EXTENSION_SCROLL \(title) attempt=\(attempt) target=\(target) uncovered=\(visible) offset=\(offset)")
                origin.withOffset(CGVector(dx: visible.width * 0.1, dy: from - viewport().frame.minY))
                  .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: visible.width * 0.1, dy: to - viewport().frame.minY)),
                    withVelocity: .slow, thenHoldForDuration: 0.2)
                settle()
            }
            XCTFail("No uncovered native hit point for \(title) after six scrolls")
        }
        func settle() {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let s = try? sample() else { return false }
                return s["dragging"] as? Bool == false && s["decelerating"] as? Bool == false
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
        }
        func keyboardGeometryVisible() {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (try? sample()["keyboardOverlap"] as? Double) ?? 0 > 0
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
        }
        func geometry(_ name: String, extended: Bool, safe: Bool, tall: Bool = false) throws {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let s = try? sample(), let r = s["localRoute"] as? [Double],
                  let b = s["localBody"] as? [Double], let top = s["localTop"] as? [Double],
                  let bottom = s["localBottom"] as? [Double],
                  r.count == 4, b.count == 4,
                  top.count == 4, bottom.count == 4 else { return false }
                let expectedY = r[1] + (extended && !safe ? 0 : (s["safeTop"] as? Double ?? 0) + (tall ? 80 : 56))
                let k = s["keyboardOverlap"] as? Double ?? 0
                let resize = s["resize"] as? Bool ?? true
                let v = s["safeBottom"] as? Double ?? 0
                let p = !resize && k > 0 ? v : max(0, v - k)
                let d = bottom[3] + (s["barSafe"] as? Bool == true ? p : 0)
                let e = r[1] + r[3] - max(resize ? k : 0, d)
                let bodyEnd = s["bottomExtended"] as? Bool == true && !safe && (resize ? k : 0) <= d ? r[1] + r[3] : e
                return abs(b[1] - expectedY) < 1 && abs(b[1] + b[3] - bodyEnd) < 1 &&
                  abs(bottom[1] - (r[1] + r[3] - d)) < 1 &&
                  abs(top[3] - (tall ? 80 : 56)) < 1 && s["dragging"] as? Bool == false && s["decelerating"] as? Bool == false
            }, object: nil)
            let result = XCTWaiter.wait(for: [expectation], timeout: 15)
            XCTAssertEqual(result, .completed, name)
            let s = try sample()
            XCTAssertEqual(s["retained"] as? Bool, true)
            let route = try XCTUnwrap((s["localRoute"] as? [Double]).flatMap {
                $0.count == 4 ? $0 : nil
            }, "Measured route rectangle for \(name)")
            let bottom = try XCTUnwrap((s["localBottom"] as? [Double]).flatMap {
                $0.count == 4 ? $0 : nil
            }, "Measured bottom rectangle for \(name)")
            let overlap = try XCTUnwrap(s["keyboardOverlap"] as? Double)
            let resize = try XCTUnwrap(s["resize"] as? Bool)
            let safeBar = try XCTUnwrap(s["barSafe"] as? Bool)
            let v = try XCTUnwrap(s["safeBottom"] as? Double)
            let p = !resize && overlap > 0 ? v : max(0, v - overlap)
            let d = bottom[3] + (safeBar ? p : 0)
            XCTAssertEqual(bottom[1] + d, route[1] + route[3], accuracy: 1)
            XCTAssertEqual(bottom[3], try XCTUnwrap(s["independentTextHeight"] as? Double), accuracy: 1)
            if overlap > d { XCTAssertGreaterThanOrEqual(bottom[1], route[1] + route[3] - overlap) }
            let fab = try XCTUnwrap((s["localAction"] as? [Double]).flatMap {
                $0.count == 4 ? $0 : nil
            }, "Measured action rectangle for \(name)")
            XCTAssertEqual(fab[1] + fab[3], route[1] + route[3] - max(resize ? overlap : 0, d) - 16, accuracy: 1)
            print("EXTENSION_UI \(name) \(s)")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "extension-" + name; shot.lifetime = .keepAlways; add(shot)
        }
        tap("Top: off"); tap("Bottom: off")
        try geometry("root-default", extended: false, safe: false)
        tap("Bottom extend: off"); try geometry("root-bottom-extended", extended: false, safe: false)
        tap("Extend: off"); try geometry("root-extended", extended: true, safe: false)
        XCTAssertTrue(action("Action: 0").isHittable)
        tap("Action: 0")
        XCTAssertTrue(action("Action: 1").waitForExistence(timeout:10))
        tap("Bar taps: 0")
        XCTAssertTrue(action("Bar taps: 1").waitForExistence(timeout: 10))
        tap("SafeArea: off"); try geometry("root-safe", extended: true, safe: true)
        tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("extended")
        keyboardGeometryVisible()
        try geometry("root-keyboard", extended: true, safe: true)
        tap("Bar safe: off"); try geometry("root-safe-bar-keyboard", extended: true, safe: true)
        tap("Resize: on"); try geometry("root-resize-false-keyboard", extended: true, safe: true)
        tap("Resize: off"); tap("Bar safe: on")
        tap("Height: 56"); try geometry("root-tall-keyboard", extended: true, safe: true, tall: true)
        XCTAssertEqual(try sample()["focus"] as? Bool, true)
        XCTAssertEqual(try sample()["text"] as? String, "extended")
        XCTAssertEqual(try sample()["selection"] as? Int, 8)
        tap("Focus final")
        let finalField = app.textFields["Final editor"].firstMatch
        let revealed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            finalField.isHittable && finalField.frame.maxY <= app.keyboards.firstMatch.frame.minY + 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [revealed], timeout: 10), .completed)
        app.typeText("final")
        XCTAssertEqual(finalField.value as? String, "final")
        tap("Focus visible")
        XCTAssertEqual(try sample()["text"] as? String, "extended")
        let view = viewport(), origin = view.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: view.frame.width * 0.1, dy: view.frame.height * 0.8))
          .press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: view.frame.width * 0.1, dy: view.frame.height * 0.2)),
            withVelocity: .slow, thenHoldForDuration: 0.2)
        settle()
        XCTAssertGreaterThan(try sample()["offset"] as? Double ?? 0, 0)
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        // Scroll back through real native gestures before using public controls.
        for _ in 0..<4 { viewport().swipeDown(); settle() }
        try geometry("root-hidden", extended: true, safe: true, tall: true)
        tap("SafeArea: on"); try geometry("root-hidden-raw", extended: true, safe: false, tall: true)
        tap("SafeArea: off")
        tap("Extend: on"); try geometry("root-restored", extended: false, safe: true, tall: true)
        tap("Open sheet"); sheet = true
        XCTAssertTrue(viewport().waitForExistence(timeout: 15))
        XCTAssertLessThan(try XCTUnwrap(try sample()["localRoute"] as? [Double])[3], 874)
        tap("Top: off"); tap("Bottom: off")
        tap("Bottom extend: off"); try geometry("sheet-bottom-extended", extended:false, safe:false)
        tap("Extend: off"); tap("SafeArea: off")
        try geometry("sheet-extended", extended: true, safe: true)
        tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("sheet")
        keyboardGeometryVisible()
        try geometry("sheet-keyboard", extended: true, safe: true)
        XCTAssertEqual(try sample()["selection"] as? Int, 5)
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try geometry("sheet-hidden", extended: true, safe: true)
        tap("SafeArea: on"); try geometry("sheet-hidden-raw", extended: true, safe: false)
        tap("SafeArea: off")
        tap("Extend: on"); try geometry("sheet-restored", extended: false, safe: true)
        tap("Dismiss sheet"); sheet = false
        XCTAssertTrue(viewport().waitForExistence(timeout: 15))
        XCTAssertEqual(try sample()["text"] as? String, "extended")
        tap("Increment")
    }

    func testNativelyScaffoldFloatingAction() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        XCTAssertTrue(app.scrollViews["floating-root-inspection"].waitForExistence(timeout: 30))
        var sheet = false
        func viewport() -> XCUIElement {
            app.scrollViews[sheet ? "floating-sheet-inspection" : "floating-root-inspection"]
        }
        func sample() throws -> [String: Any] {
            let value = try XCTUnwrap(viewport().value as? String)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
        }
        func action(_ title: String) -> XCUIElement {
            let buttons = app.buttons.matching(identifier: title).allElementsBoundByIndex
            return buttons.last { $0.isHittable } ?? app.buttons[title].firstMatch
        }
        func tap(_ title: String) {
            XCTAssertTrue(action(title).waitForExistence(timeout: 10), title)
            action(title).tap()
        }
        func settle() {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let s = try? sample() else { return false }
                return s["dragging"] as? Bool == false && s["decelerating"] as? Bool == false
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
        }
        func keyboardGeometryVisible() {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (try? sample()["keyboardOverlap"] as? Double) ?? 0 > 0
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
        }
        func geometry(_ name: String, bars: Bool, resize: Bool = true, identity: Bool = true) throws {
            settle()
            let s = try sample()
            let r = try XCTUnwrap(s["localRoute"] as? [Double])
            let a = try XCTUnwrap(s["localAction"] as? [Double])
            XCTAssertEqual(a.count, 4)
            guard a.count == 4 else { return }
            let obstruction = try XCTUnwrap(s["keyboardOverlap"] as? Double)
            let residual = max(0, (s["safeBottom"] as? Double ?? 0) - obstruction)
            let bottom = try XCTUnwrap(s["localBottom"] as? [Double])
            if bars { XCTAssertEqual(bottom.count, 4) }
            let d = bars && bottom.count == 4 ? bottom[3] : 0
            XCTAssertEqual(a[0] + a[2], r[0] + r[2] - 16, accuracy: 1)
            XCTAssertEqual(a[1] + a[3], r[1] + r[3] - max(resize ? obstruction : 0, d) - (bars ? 0 : residual) - 16, accuracy: 1)
            XCTAssertEqual(a[2], 112, accuracy: 1); XCTAssertEqual(a[3], 48, accuracy: 1)
            XCTAssertEqual(s["bodyRetained"] as? Bool, true)
            if identity { XCTAssertEqual(s["actionRetained"] as? Bool, true) }
            print("FLOAT_UI \(name) \(s)")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "floating-" + name; shot.lifetime = .keepAlways; add(shot)
        }
        func drag(end: Bool) {
            let view = viewport(), origin = view.coordinate(withNormalizedOffset: .zero)
            let upper = origin.withOffset(CGVector(dx: view.frame.width * 0.2, dy: view.frame.height * 0.2))
            let lower = origin.withOffset(CGVector(dx: view.frame.width * 0.2, dy: view.frame.height * 0.8))
            (end ? lower : upper).press(forDuration: 0.1, thenDragTo: end ? upper : lower,
                withVelocity: .slow, thenHoldForDuration: 0.2)
            settle()
        }
        try geometry("root-body-only", bars: false)
        for _ in 0..<3 { drag(end: true) }
        let body = action("Body taps: 0"), floating = action("Action: 0")
        XCTAssertTrue(body.frame.contains(CGPoint(x: floating.frame.midX, y: floating.frame.midY)), "Real overlap required")
        floating.tap()
        XCTAssertTrue(action("Action: 1").waitForExistence(timeout: 10))
        XCTAssertTrue(action("Body taps: 0").exists, "Floating tap must not dispatch to body")
        body.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 24, dy: body.frame.height / 2)).tap()
        XCTAssertTrue(action("Body taps: 1").waitForExistence(timeout: 10))
        for _ in 0..<3 { drag(end: false) }
        tap("Top: off"); tap("Bottom: off"); try geometry("root-bars", bars: true)
        tap("Height: 56"); try geometry("root-tall", bars: true)
        tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("floating")
        try geometry("root-keyboard", bars: true)
        tap("Change theme")
        let focused = try sample()
        XCTAssertEqual(focused["focus"] as? Bool, true)
        XCTAssertEqual(focused["text"] as? String, "floating")
        XCTAssertEqual(focused["selection"] as? Int, 8)
        tap("Resize: on")
        keyboardGeometryVisible()
        try geometry("root-no-resize", bars: true, resize: false)
        tap("Resize: off")
        try geometry("root-resize-restored", bars: true)
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try geometry("root-hidden", bars: true)
        tap("Floating: on")
        XCTAssertFalse(action("Action: 1").exists)
        XCTAssertEqual(try sample()["bodyRetained"] as? Bool, true)
        tap("Floating: off")
        tap("Open sheet"); sheet = true
        XCTAssertTrue(viewport().waitForExistence(timeout: 15))
        try geometry("sheet-body-only", bars: false)
        tap("Top: off"); tap("Bottom: off"); try geometry("sheet-bars", bars: true)
        tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        app.typeText("sheet")
        keyboardGeometryVisible()
        try geometry("sheet-keyboard", bars: true)
        XCTAssertEqual(try sample()["focus"] as? Bool, true)
        XCTAssertEqual(try sample()["selection"] as? Int, 5)
        app.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try geometry("sheet-hidden", bars: true)
        tap("Dismiss sheet"); sheet = false
        XCTAssertTrue(viewport().waitForExistence(timeout: 15))
        XCTAssertEqual(try sample()["text"] as? String, "floating")
        tap("Increment")
        // The mounted inspector verifies this terminal marker before its
        // runner tears down the application.
    }

    func testNativelyScaffoldDemo() throws {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        XCTAssertTrue(app.staticTexts["Natively Scaffold demo"].waitForExistence(timeout: 30),
                      "Install lib/scaffold_demo.dart, not Counter main.dart")
        func capture(_ name: String) {
            let a = XCTAttachment(screenshot: app.screenshot())
            a.name = "scaffold-" + name; a.lifetime = .keepAlways; add(a)
            print("SCAFFOLD_UI \(name) \(app.debugDescription)")
        }
        func tap(_ name: String) throws {
            let matches = viewport().buttons.matching(identifier: name)
            XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
            let button = try XCTUnwrap(matches.allElementsBoundByIndex.first { $0.isHittable },
                                       "A visible control is required: " + name)
            button.tap()
        }
        var inSheet = false
        func viewport() -> XCUIElement {
            app.scrollViews.containing(.staticText, identifier:
                inSheet ? "Scaffold sheet demo" : "Natively Scaffold demo").firstMatch
        }
        try tap("Without Scaffold")
        XCTAssertTrue(app.buttons["Body-only Scaffold"].waitForExistence(timeout: 10))
        try tap("Body-only Scaffold")
        try tap("Increment")
        XCTAssertTrue(app.staticTexts["Count: 1 / light"].waitForExistence(timeout: 10))
        let initialViewport = viewport().frame
        let firstY = app.staticTexts["Natively Scaffold demo"].frame.minY
        capture("body-only")
        try tap("Top: off"); try tap("Bottom: off")
        let top = app.staticTexts["Generic top slot"]
        let bottom = app.staticTexts["Generic bottom slot"]
        XCTAssertTrue(bottom.waitForExistence(timeout: 10))
        XCTAssertEqual(top.frame.height, 56, accuracy: 1)
        XCTAssertEqual(top.frame.minY, firstY, accuracy: 1)
        XCTAssertGreaterThan(bottom.frame.height, 0)
        XCTAssertEqual(viewport().frame.minY, top.frame.maxY, accuracy: 1)
        XCTAssertEqual(viewport().frame.maxY, bottom.frame.minY, accuracy: 1)
        try tap("Height: 56")
        XCTAssertTrue(app.buttons["Height: 80"].waitForExistence(timeout: 10))
        XCTAssertEqual(top.frame.height, 80, accuracy: 1)
        try tap("SafeArea: off")
        XCTAssertTrue(app.buttons["SafeArea: on"].waitForExistence(timeout: 10))
        XCTAssertEqual(viewport().frame.minY, top.frame.maxY, accuracy: 1)
        try tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        let visible = app.textFields["Visible editor"]
        visible.typeText("retained")
        capture("resize-keyboard")
        XCTAssertEqual(bottom.frame.maxY, app.frame.maxY, accuracy: 1)
        XCTAssertGreaterThanOrEqual(bottom.frame.minY, app.keyboards.firstMatch.frame.minY)
        XCTAssertEqual(viewport().frame.maxY,
            min(app.keyboards.firstMatch.frame.minY, bottom.frame.minY), accuracy: 1)
        visible.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try tap("Resize: on")
        try tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        // Bare Text remains anchored; resize false leaves body geometry at D.
        XCTAssertEqual(bottom.frame.maxY, app.frame.maxY, accuracy: 1)
        XCTAssertEqual(viewport().frame.maxY, bottom.frame.minY, accuracy: 1)
        capture("no-resize-keyboard")
        visible.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try tap("Change theme")
        XCTAssertTrue(app.staticTexts["Count: 1 / dark"].waitForExistence(timeout: 10))
        XCTAssertEqual(visible.value as? String, "retained")
        try tap("Resize: off")
        try tap("Focus final")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        let final = app.textFields["Final editor"]
        XCTAssertTrue(final.waitForExistence(timeout: 10), app.debugDescription)
        final.typeText("last")
        XCTAssertLessThanOrEqual(final.frame.maxY, app.keyboards.firstMatch.frame.minY + 1)
        capture("final-editor")
        final.typeText("\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        // Genuine native scrolling returns to the existing controls.
        viewport().swipeDown(velocity: .fast)
        viewport().swipeDown(velocity: .fast)
        try tap("Open sheet")
        XCTAssertTrue(app.staticTexts["Scaffold sheet demo"].waitForExistence(timeout: 15),
                      app.debugDescription)
        inSheet = true
        XCTAssertLessThan(viewport().frame.height, initialViewport.height)
        capture("sheet")
        try tap("Top: off"); try tap("Bottom: off")
        try tap("Focus visible")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        viewport().textFields["Visible editor"].typeText("sheet\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10))
        try tap("Dismiss sheet")
        XCTAssertTrue(app.staticTexts["Natively Scaffold demo"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Count: 1 / dark"].exists)
        capture("returned")
    }

    // Drives the installed public Dart demo, not the UIKit control application.
    func testNativelyThemeDemoSmoke() {
        let device = XCUIDevice.shared
        let previousAppearance = device.appearance
        defer { device.appearance = previousAppearance }

        device.appearance = .light
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        XCTAssertTrue(app.staticTexts["Natively theme demo"].waitForExistence(timeout: 30),
                      "Install lib/theme_demo.dart before running this smoke check")

        func observe(_ name: String, system: String, selected: String, count: Int) {
            XCTAssertTrue(app.staticTexts["System brightness: \(system)"]
                .waitForExistence(timeout: 10), app.debugDescription)
            XCTAssertTrue(app.staticTexts["Selected theme: \(selected)"]
                .waitForExistence(timeout: 10), app.debugDescription)
            XCTAssertTrue(app.staticTexts["Count: \(count)"].exists, app.debugDescription)
            XCTAssertTrue(app.staticTexts["Local amber override"].exists)
            XCTAssertTrue(app.staticTexts["Outside the local scope"].exists)

            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "theme-demo-\(name)"
            attachment.lifetime = .keepAlways
            add(attachment)
            print("THEME_DEMO \(name) system=\(system) selected=\(selected) count=\(count)")
        }

        observe("initial-light", system: "light", selected: "light", count: 0)
        app.buttons["Increment"].tap()
        XCTAssertTrue(app.staticTexts["Count: 1"].waitForExistence(timeout: 10))
        device.appearance = .dark
        observe("system-dark", system: "dark", selected: "dark", count: 1)
        device.appearance = .light
        observe("system-light", system: "light", selected: "light", count: 1)

        app.buttons["Light"].tap()
        device.appearance = .dark
        observe("explicit-light-os-dark", system: "dark", selected: "light", count: 1)
        app.buttons["Dark"].tap()
        device.appearance = .light
        observe("explicit-dark-os-light", system: "light", selected: "dark", count: 1)
        app.buttons["System"].tap()
        observe("return-system-light", system: "light", selected: "light", count: 1)
    }

    override func setUp() {
        super.setUp()
        UIApplication.shared.isIdleTimerDisabled = true
    }

    override func tearDown() {
        UIApplication.shared.isIdleTimerDisabled = false
        super.tearDown()
    }

    func testNativelySheetFastExpansionGeometry() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        let push = app.buttons["Push details"]
        XCTAssertTrue(push.waitForExistence(timeout: 30), app.debugDescription)
        push.tap()
        XCTAssertTrue(app.buttons["Pop details"].waitForExistence(timeout: 20), app.debugDescription)

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.50))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.17))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .fast, thenHoldForDuration: 0.2)

        XCTAssertTrue(app.buttons["Pop details"].waitForExistence(timeout: 10),
                      "The same sheet must remain usable after expansion")

        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.45))
        end.press(forDuration: 0.4, thenDragTo: lower,
                  withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(app.buttons["Pop details"].isHittable)

        lower.press(forDuration: 0.3, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(app.buttons["Pop details"].isHittable)

        app.buttons["Pop details"].tap()
        XCTAssertTrue(app.buttons["Push again (done)"].waitForExistence(timeout: 15),
                      "Sheet dismissal must return to home with one result")
    }

    func testNativelyHeldSheetDismissalCancellationDuringScopedRetirement() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        let schedule = app.buttons["Remove sheet scope in 16 seconds"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 30), app.debugDescription)
        schedule.tap()
        XCTAssertTrue(app.buttons["Sheet retirement scheduled"].waitForExistence(timeout: 5))

        app.buttons["Open sheet"].tap()
        XCTAssertTrue(app.buttons["Sheet content"].waitForExistence(timeout: 15))

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.58))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.75))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 20)

        XCTAssertTrue(app.staticTexts["Sheet scope retired"].waitForExistence(timeout: 15),
                      "The sheet owner must retire after the held UIKit interaction ends")
        XCTAssertTrue(app.staticTexts["Sheet result: null"].waitForExistence(timeout: 15),
                      "The committed sheet result must settle once after scoped retirement")
    }

    func testNativelyHeldSheetDismissalCommitDuringScopedRetirement() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        let schedule = app.buttons["Remove sheet scope in 16 seconds"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 30), app.debugDescription)
        schedule.tap()
        XCTAssertTrue(app.buttons["Sheet retirement scheduled"].waitForExistence(timeout: 5))

        app.buttons["Open sheet"].tap()
        XCTAssertTrue(app.buttons["Sheet content"].waitForExistence(timeout: 15))

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.58))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.94))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 20)

        XCTAssertTrue(app.staticTexts["Sheet scope retired"].waitForExistence(timeout: 15),
                      "The sheet owner must retire after the held UIKit interaction ends")
        XCTAssertTrue(app.staticTexts["Sheet result: null"].waitForExistence(timeout: 15),
                      "The committed sheet result must settle once after scoped retirement")
    }

    func testNativelyHeldSheetCancellationRetainsSiblingAndDisposesOnce() {
        verifyHeldSheetSiblingRetirement(commit: false)
    }

    func testNativelyHeldSheetCommitRetainsSiblingAndDisposesOnce() {
        verifyHeldSheetSiblingRetirement(commit: true)
    }

    private func verifyHeldSheetSiblingRetirement(commit: Bool) {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        let schedule = app.buttons["Remove sheet scope in 16 seconds"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Home committed"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Push B detail"].waitForExistence(timeout: 15),
                      "The independent sibling must mount before the sheet interaction")
        schedule.tap()
        XCTAssertTrue(app.buttons["Sheet retirement scheduled"].waitForExistence(timeout: 5))

        app.buttons["Open sheet"].tap()
        XCTAssertTrue(app.buttons["Sheet content"].waitForExistence(timeout: 15))

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.58))
        let end = app.coordinate(withNormalizedOffset:
            CGVector(dx: 0.50, dy: commit ? 0.94 : 0.75))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 20)

        XCTAssertTrue(app.staticTexts["Sheet scope retired"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Sheet result: null"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Sheet releases: 1 routes=2"]
            .waitForExistence(timeout: 15),
            "One scoped native release must settle both committed route lifetimes")
        XCTAssertTrue(app.staticTexts["Sheet disposed: home=1 detail=1 during lease=0"]
            .waitForExistence(timeout: 15),
            "Both route States must dispose once, after the native lease ends")
        XCTAssertTrue(app.buttons["Push B detail"].isHittable,
                      "Retiring the sheet must not disable independent B")
        app.buttons["Push B detail"].tap()
        let popB = app.buttons["Pop B detail"]
        XCTAssertTrue(popB.waitForExistence(timeout: 15))
        popB.tap()
        XCTAssertTrue(app.staticTexts["B result: done"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Sheet releases: 1 routes=2"].exists,
                      "Sibling navigation must not release the retired sheet again")
    }

    func testNativelyTimedIdleRuntimeTraffic() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        XCTAssertTrue(app.buttons["Push A detail"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["Push B detail"].waitForExistence(timeout: 15))
        verifyIdleInterval(app, phase: "both-mounted")

        app.buttons["Remove A"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH 'A disposed: root=1'"
        )).firstMatch.waitForExistence(timeout: 15),
            "The old A root must finish native release before the second interval")
        verifyIdleInterval(app, phase: "a-released")
    }

    private func verifyIdleInterval(_ app: XCUIApplication, phase: String) {
        app.buttons["Observe idle for 6 seconds"].tap()
        let result = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Idle traffic: '")
        ).firstMatch
        let completed = expectation(for: NSPredicate(
            format: "label CONTAINS 'commits='"
        ), evaluatedWith: result)
        wait(for: [completed], timeout: 15)
        print("IDLE_RUNTIME_TRAFFIC \(phase) \(result.label)")
        XCTAssertTrue(result.label.hasSuffix("commits=0 events=0"), result.label)
    }

    func testGateEMatchedPublicationAccessibility() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()

        let removeA = app.buttons["Remove A"]
        let pushB = app.buttons["Push B detail"]
        XCTAssertTrue(removeA.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(pushB.isHittable, app.debugDescription)

        removeA.tap()
        let recreateA = app.buttons["Recreate A"]
        XCTAssertTrue(recreateA.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.staticTexts["A retired"].waitForExistence(timeout: 15))

        recreateA.tap()
        let pushA = app.buttons["Push A detail"]
        XCTAssertTrue(pushA.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertFalse(app.staticTexts["A retired"].exists,
                       "The old A branch must leave accessibility traversal")
        XCTAssertTrue(pushA.isHittable, app.debugDescription)
        XCTAssertTrue(pushB.isHittable, app.debugDescription)

        pushA.tap()
        let popA = app.buttons["Pop A detail"]
        XCTAssertTrue(popA.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(popA.isHittable, app.debugDescription)
        popA.tap()
        XCTAssertTrue(app.staticTexts["A result: done; B result: pending"]
            .waitForExistence(timeout: 15), app.debugDescription)

        pushB.tap()
        let popB = app.buttons["Pop B detail"]
        XCTAssertTrue(popB.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(popB.isHittable, app.debugDescription)
        popB.tap()
        XCTAssertTrue(app.staticTexts["A result: done; B result: done"]
            .waitForExistence(timeout: 15), app.debugDescription)
    }

    func testGateDProductionButtonPublication() {
        let app = launchGateD(mode: "button")

        let old = app.buttons["gate-d-old-button"]
        XCTAssertTrue(old.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(old.isHittable)
        old.press(forDuration: 5)

        let status = app.staticTexts["gate-d-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10), app.debugDescription)
        let outcome = status.label
        print("GATE_D_BUTTON_UI_STATUS \(outcome)")
        XCTAssertTrue(outcome.contains("PUBLISH_OK") ||
                      outcome.contains("NAV_SETTLED acknowledged=true"), outcome)
        XCTAssertTrue(outcome.contains("candidateRetained=true"), outcome)
        XCTAssertTrue(outcome.contains("order=PUBLISH-start,UIKit-cancel,PUBLISHED,PUBLISH-return") ||
                      outcome.contains("order=PUBLISH-start,UIKit-end,PUBLISHED,PUBLISH-return"), outcome)
        XCTAssertTrue(outcome.contains("old=0"), outcome)
        XCTAssertTrue(app.buttons["gate-d-candidate-button"].exists, app.debugDescription)
        XCTAssertFalse(old.exists)
        XCTAssertFalse(app.otherElements["gate-d-pan-target"].exists)
        XCTAssertFalse(app.scrollViews["gate-d-scroll"].exists)
        let candidate = app.buttons["gate-d-candidate-button"]
        let sibling = app.buttons["gate-d-b-button"]
        XCTAssertTrue(candidate.isHittable)
        XCTAssertTrue(sibling.isHittable)
        candidate.tap()
        sibling.tap()
        let actionOutcome = status.label
        print("GATE_D_BUTTON_ACTION_STATUS \(actionOutcome)")
        XCTAssertTrue(actionOutcome.contains("old=0"), actionOutcome)
        XCTAssertTrue(actionOutcome.contains("B=1"), actionOutcome)
        XCTAssertTrue(actionOutcome.contains("candidate=1"), actionOutcome)
    }

    func testGateDProductionViewLocalPanPublication() {
        let app = launchGateD(mode: "recognizer")
        let pan = app.otherElements["gate-d-pan-target"]
        XCTAssertTrue(pan.waitForExistence(timeout: 15), app.debugDescription)

        let start = pan.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        let end = pan.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 5)

        assertGateDPublished(app, mode: "recognizer")
    }

    func testGateDProductionActiveScrollPublication() {
        let app = launchGateD(mode: "drag")
        let scroll = app.scrollViews["gate-d-scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 15), app.debugDescription)

        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
        let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 5)

        assertGateDPublished(app, mode: "drag")
    }

    func testGateDProductionDeceleratingScrollPublication() {
        let app = launchGateD(mode: "deceleration")
        let scroll = app.scrollViews["gate-d-scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 15), app.debugDescription)

        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .fast, thenHoldForDuration: 0)

        assertGateDPublished(app, mode: "deceleration")
    }

    func testGateDProductionInteractiveBackPublicationCancel() {
        assertBackPublicationRejected(commit: false)
    }

    func testGateDProductionInteractiveBackPublicationCommit() {
        assertBackPublicationRejected(commit: true)
    }

    private func assertBackPublicationRejected(commit: Bool) {
        let app = launchGateD(mode: "back")
        let status = app.staticTexts["gate-d-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 15), app.debugDescription)
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "BACK_READY pages=2"),
            object: status
        )
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed, status.label)

        let screen = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let start = screen.withOffset(CGVector(dx: 12, dy: 450))
        let end = screen.withOffset(CGVector(dx: commit ? 260 : 75, dy: 450))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 5)

        let terminal = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS %@", "BACK_TERMINAL"),
            object: status
        )
        XCTAssertEqual(XCTWaiter.wait(for: [terminal], timeout: 10), .completed, status.label)
        let outcome = status.label
        print("GATE_D_BACK_UI_STATUS \(outcome)")
        XCTAssertTrue(outcome.contains("backRejected=true"), outcome)
        XCTAssertTrue(outcome.contains("backInteractive=true"), outcome)
        XCTAssertTrue(outcome.contains("backOwnerRetained=true"), outcome)
        XCTAssertTrue(outcome.contains("published=false"), outcome)
        XCTAssertTrue(outcome.contains("backSettlements=1"), outcome)
        XCTAssertTrue(outcome.contains(commit ? "backOutcome=committed" : "backOutcome=cancelled"), outcome)
        XCTAssertTrue(outcome.contains(commit ? "backPages=1" : "backPages=2"), outcome)
    }

    private func launchGateD(mode: String) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = [
            "--natively-gate-d-publication",
            "--gate-d-mode=\(mode)",
            "--natively-acceptance-keep-awake",
        ]
        app.launch()
        return app
    }

    private func assertGateDPublished(_ app: XCUIApplication, mode: String) {
        let status = app.staticTexts["gate-d-status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10), app.debugDescription)
        let outcome = status.label
        print("GATE_D_\(mode.uppercased())_UI_STATUS \(outcome)")
        XCTAssertTrue(outcome.contains("published=true"), outcome)
        XCTAssertTrue(outcome.contains("old=0"), outcome)
        XCTAssertTrue(app.buttons["gate-d-candidate-button"].exists, app.debugDescription)
        XCTAssertFalse(app.buttons["gate-d-old-button"].exists)
        XCTAssertTrue(app.buttons["gate-d-b-button"].isHittable)
    }

    func testNativelyPhysicalHeldScopedRetirementCancelAndCommit() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake", "-NativelyGestureTrace"]
        app.launch()

        let pushA = app.buttons["Push A detail"]
        let schedule = app.buttons["Remove A in 16 seconds"]
        let retired = app.buttons["Recreate A"]
        let result = app.staticTexts["A result: null; B result: pending"]
        XCTAssertTrue(pushA.waitForExistence(timeout: 30), app.debugDescription)

        func retireDuringHeldSwipe(commit: Bool) {
            pushA.tap()
            XCTAssertTrue(app.buttons["Pop A detail"].waitForExistence(timeout: 10))
            XCTAssertTrue(schedule.waitForExistence(timeout: 5))
            schedule.tap()
            XCTAssertTrue(app.buttons["A retirement scheduled"].waitForExistence(timeout: 5))

            // The mounted fixture removes the Navigator after sixteen seconds.
            // Keep the actual UIKit back interaction held across that removal.
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.31))
            let end = app.coordinate(withNormalizedOffset:
                CGVector(dx: commit ? 0.86 : 0.19, dy: 0.31))
            start.press(forDuration: 0.1, thenDragTo: end,
                        withVelocity: .slow, thenHoldForDuration: 20)
            XCTAssertTrue(retired.waitForExistence(timeout: 15),
                          "The retired A scope must release after the held UIKit interaction")
            print("NATIVELY_RETIRE_UI_AFTER_\(commit ? "COMMIT" : "CANCEL"): " +
                  app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
            XCTAssertTrue(result.waitForExistence(timeout: 15),
                          "The committed detail result must settle once after native release")
            let expectedDisposals = commit ? 2 : 1
            XCTAssertTrue(app.staticTexts[
                "A disposed: root=\(expectedDisposals) detail=\(expectedDisposals); during lease=0"
            ].waitForExistence(timeout: 15),
                "Each mounted A route must dispose once after, never during, the held native interaction")
            XCTAssertTrue(app.buttons["Push B detail"].exists,
                          "The sibling Navigator must remain usable")
            print("NATIVELY_PHYSICAL_RETIREMENT_\(commit ? "COMMIT" : "CANCEL")_PASS")
        }

        retireDuringHeldSwipe(commit: false)
        retired.tap()
        XCTAssertTrue(pushA.waitForExistence(timeout: 10))
        retireDuringHeldSwipe(commit: true)

        let pushB = app.buttons["Push B detail"]
        pushB.tap()
        let popB = app.buttons["Pop B detail"]
        XCTAssertTrue(popB.waitForExistence(timeout: 10))
        popB.tap()
        XCTAssertTrue(app.staticTexts["A result: null; B result: done"].waitForExistence(timeout: 10))
    }

    func testNativelyHeldBackTerminalAfterA2Mounts() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake", "-NativelyGestureTrace"]
        app.launch()

        let pushA = app.buttons["Push A detail"]
        XCTAssertTrue(pushA.waitForExistence(timeout: 30), app.debugDescription)
        XCTAssertTrue(pushA.isHittable, app.debugDescription)
        let pushPoint = app.coordinate(withNormalizedOffset: CGVector(
            dx: pushA.frame.midX / app.frame.width,
            dy: pushA.frame.midY / app.frame.height
        ))
        pushPoint.tap()
        guard app.buttons["Pop A detail"].waitForExistence(timeout: 10) else {
            XCTFail("A detail did not open before the held Back: \(app.debugDescription)")
            return
        }

        let schedule = app.buttons["Remove A in 16 seconds"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 5))
        schedule.tap()
        XCTAssertTrue(app.buttons["A retirement scheduled"].waitForExistence(timeout: 5))

        // XCUITest holds the accepted UIKit interaction across logical A
        // retirement and the mounted A2 creation, then releases it to commit.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.48))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.48))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 20)

        print("NATIVELY_BACK_OVERLAP_UI_AFTER_COMMIT: " +
              app.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
        guard app.buttons["Push A2 detail"].waitForExistence(timeout: 15) else {
            XCTFail("A2 must be mounted after old A retires during the held Back: \(app.debugDescription)")
            return
        }
        XCTAssertTrue(app.staticTexts["A result: null; B result: pending"].exists)
        XCTAssertTrue(app.staticTexts["A2 result: pending; A2 disposed: root=0 detail=0"].exists)
        XCTAssertTrue(app.staticTexts["A disposed: root=1 detail=1; during lease=0"].waitForExistence(timeout: 15))

        app.buttons["Push A2 detail"].tap()
        XCTAssertTrue(app.buttons["Pop A2 detail"].waitForExistence(timeout: 10))
        app.buttons["Pop A2 detail"].tap()
        XCTAssertTrue(app.staticTexts["A2 result: done; A2 disposed: root=0 detail=1"].waitForExistence(timeout: 10))

        app.buttons["Push B detail"].tap()
        XCTAssertTrue(app.buttons["Pop B detail"].waitForExistence(timeout: 10))
        app.buttons["Pop B detail"].tap()
        XCTAssertTrue(app.staticTexts["A result: null; B result: done"].waitForExistence(timeout: 10))
    }

    func testNativelyFormScreenBackWithKeyboardOpen() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["--natively-acceptance-keep-awake"]
        app.launch()
        let home = app.buttons["Push details"]
        let form = app.buttons["Submit"]
        if !form.exists {
            XCTAssertTrue(home.waitForExistence(timeout: 30), app.debugDescription)
            home.tap()
        }
        XCTAssertTrue(form.waitForExistence(timeout: 30), app.debugDescription)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.exists, "This regression exercises Back without dismissing the keyboard")
        XCTAssertGreaterThan(keyboard.frame.minY, app.frame.height * 0.18,
                             "The back gestures must start in the page, above the keyboard")
        let editor = app.textFields.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.typeText("qa27")
        XCTAssertTrue((editor.value as? String)?.contains("qa27") == true)

        let edgeStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.04, dy: 0.18))
        edgeStart.press(forDuration: 0.1,
                        thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.18)),
                        withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(form.waitForExistence(timeout: 5), "Cancelled edge swipe retains FormScreen")
        XCTAssertFalse(home.exists)
        XCTAssertTrue(keyboard.exists, "Cancelled Back must retain the native editor and keyboard")
        XCTAssertTrue((editor.value as? String)?.contains("qa27") == true)
        edgeStart.press(forDuration: 0.1,
                        thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.18)))
        XCTAssertTrue(home.waitForExistence(timeout: 10), "Completed edge swipe returns Home")
        XCTAssertTrue(form.waitForNonExistence(timeout: 10))

        home.tap()
        XCTAssertTrue(form.waitForExistence(timeout: 10))
        let contentStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.18))
        contentStart.press(forDuration: 0.1,
                           thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.18)))
        if #available(iOS 26.0, *) {
            XCTAssertTrue(home.waitForExistence(timeout: 10), "Completed content swipe returns Home")
            XCTAssertTrue(form.waitForNonExistence(timeout: 10))
        } else {
            XCTAssertTrue(form.waitForExistence(timeout: 5), "Older iOS keeps Back at the edge")
            XCTAssertFalse(home.exists)
            edgeStart.press(forDuration: 0.1,
                            thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.86, dy: 0.18)))
            XCTAssertTrue(home.waitForExistence(timeout: 10), "Leading-edge Back still returns Home")
        }
    }

    func testNativelyGesturePriorityWithRealNestedScrolling() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let open = app.buttons["Open gesture priority"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let edgeButton = app.buttons["Edge action"]
        let contentButton = app.buttons["Content action"]
        XCTAssertTrue(edgeButton.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(contentButton.exists)

        // Neither button navigates; a pan beginning on it must remain its own input.
        let edgeStart = edgeButton.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5))
        edgeStart.press(forDuration: 0.1,
                        thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.17)))
        XCTAssertTrue(edgeButton.exists, "Leading-edge control pan must not pop")
        let contentStart = contentButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        contentStart.press(forDuration: 0.1,
                           thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.23)))
        XCTAssertTrue(contentButton.exists, "Content control pan must not pop")
        contentButton.tap()
        XCTAssertFalse(app.staticTexts["Control taps 0"].exists,
                       "The control must remain actionable after competing pans")

        let horizontal = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Horizontal offset '")).firstMatch
        XCTAssertTrue(horizontal.waitForExistence(timeout: 5))
        let horizontalItem = app.staticTexts["Horizontal item 0"]
        XCTAssertTrue(horizontalItem.waitForExistence(timeout: 5), app.debugDescription)
        let horizontalStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.41))
        let horizontalEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.41))
        horizontalStart.press(forDuration: 0.1, thenDragTo: horizontalEnd)
        XCTAssertGreaterThan(Double(horizontal.label.split(separator: " ").last ?? "0") ?? 0, 0,
                             "Horizontal scroll inside vertical list must retain its pan")
        XCTAssertTrue(edgeButton.exists)

        let verticalStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.76))
        let verticalEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.42))
        verticalStart.press(forDuration: 0.1, thenDragTo: verticalEnd)
        let vertical = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Vertical offset '")).firstMatch
        XCTAssertTrue(vertical.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(Double(vertical.label.split(separator: " ").last ?? "0") ?? 0, 0,
                             "The vertical list must actually scroll")
        XCTAssertTrue(edgeButton.exists)

        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.70))
        edge.press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.19, dy: 0.70)),
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(edgeButton.exists, "Edge cancel over vertical scroll retains route")
        edge.press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.87, dy: 0.70)))
        XCTAssertTrue(open.waitForExistence(timeout: 10), "Edge commit over vertical scroll returns home")
        XCTAssertTrue(edgeButton.waitForNonExistence(timeout: 10))
    }

    func testNativelyPriorityPageEditorSelectionAndContentBack() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let open = app.buttons["Open gesture priority"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let edgeButton = app.buttons["Edge action"]
        XCTAssertTrue(edgeButton.waitForExistence(timeout: 20), app.debugDescription)
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        field.typeText(" ABC")
        XCTAssertEqual(field.value as? String, "Selection stays here ABC")
        let fieldStart = field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        fieldStart.press(forDuration: 0.1,
                         thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.23)))
        XCTAssertTrue(edgeButton.exists, "The editable control retains its pan")
        XCTAssertEqual(field.value as? String, "Selection stays here ABC")

        let selectable = app.textViews.containing(NSPredicate(format: "value CONTAINS 'Select this native'")).firstMatch
        XCTAssertTrue(selectable.waitForExistence(timeout: 5), app.debugDescription)
        selectable.press(forDuration: 1.0)
        XCTAssertTrue(edgeButton.exists, "Native read-only text selection must not pop")
        selectable.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.29)))
        XCTAssertTrue(edgeButton.exists, "Selectable text pan must not start back")

        let contentStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.70))
        contentStart.press(forDuration: 0.1,
                           thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.70)),
                           withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(edgeButton.exists, "Content cancellation retains the route")
        XCTAssertEqual(field.value as? String, "Selection stays here ABC")
        contentStart.press(forDuration: 0.1,
                           thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.70)))
        XCTAssertTrue(open.waitForExistence(timeout: 10), "Content commit returns home once")
        XCTAssertTrue(edgeButton.waitForNonExistence(timeout: 10))
    }

    func testNativelyRotationDuringActiveInteractiveBack() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let open = app.buttons["Open gesture priority"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let detail = app.buttons["Edge action"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        defer { XCUIDevice.shared.orientation = .portrait }

        let rotated = expectation(description: "Rotated while the back pan is held")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            XCUIDevice.shared.orientation = .landscapeLeft
            rotated.fulfill()
        }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.70))
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.40, dy: 0.70))
        start.press(forDuration: 0.1, thenDragTo: mid,
                    withVelocity: .slow, thenHoldForDuration: 3)
        wait(for: [rotated], timeout: 5)
        XCTAssertTrue(detail.waitForExistence(timeout: 10),
                      "The subthreshold interaction must cancel after rotation")
        XCTAssertFalse(open.exists, "Rotation must not expose the home route as committed")
        XCUIDevice.shared.orientation = .portrait
        let finish = app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.70))
        start.press(forDuration: 0.1, thenDragTo: finish)
        XCTAssertTrue(open.waitForExistence(timeout: 10), "The next gesture still works")
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10))
    }

    // Run with the CLI-managed fixture and issue `R` while the drag is held.
    // The test itself must not relaunch or reset the app, which would bypass
    // the normal runtime/session reset path under examination.
    func testNativelyHotRestartDuringActiveInteractiveBack() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let open = app.buttons["Open gesture priority"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let detail = app.buttons["Edge action"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        print("NATIVELY_RESET_HOLD_READY")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.70))
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.40, dy: 0.70))
        start.press(forDuration: 0.1, thenDragTo: mid,
                    withVelocity: .slow, thenHoldForDuration: 10)
        XCTAssertTrue(open.waitForExistence(timeout: 20),
                      "Hot restart restores the single initial route")
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10))
        open.tap()
        XCTAssertTrue(detail.waitForExistence(timeout: 20),
                      "The new session can push after active-interaction reset")
        let finish = app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.70))
        start.press(forDuration: 0.1, thenDragTo: finish)
        XCTAssertTrue(open.waitForExistence(timeout: 10),
                      "The new session can settle a native pop")
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10))
    }

    func testNativelyReducedMotionInteractiveBack() {
        XCTAssertTrue(UIAccessibility.isReduceMotionEnabled,
                      "Enable Reduce Motion in simulator Settings before this check")
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let open = app.buttons["Open gesture priority"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let detail = app.buttons["Edge action"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.70))
        edge.press(forDuration: 0.1,
                   thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.19, dy: 0.70)),
                   withVelocity: .slow, thenHoldForDuration: 0.5)
        XCTAssertTrue(detail.exists, "Reduce Motion cancellation retains detail")
        XCTAssertFalse(open.exists)
        let content = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.70))
        content.press(forDuration: 0.1,
                      thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.70)))
        XCTAssertTrue(open.waitForExistence(timeout: 10),
                      "Reduce Motion completion returns to home")
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10))
    }

    func testNativelyPublicFormVerticalDragAndInteractiveBack() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let home = app.buttons["Push details"]
        let form = app.staticTexts["Form"]
        if !form.exists {
            XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
            home.tap()
        }
        XCTAssertTrue(form.waitForExistence(timeout: 20), app.debugDescription)
        let verticalStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48))
        let verticalEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        verticalStart.press(forDuration: 0.1, thenDragTo: verticalEnd)
        XCTAssertTrue(form.exists, "A vertical drag must not pop the form")

        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.26))
        let cancel = app.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.26))
        edge.press(forDuration: 0.1, thenDragTo: cancel,
                   withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(form.exists, "Cancelled edge swipe must retain the scrollable form")

        let commit = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.26))
        edge.press(forDuration: 0.1, thenDragTo: commit)
        XCTAssertTrue(home.waitForExistence(timeout: 10),
                      "Edge swipe through a vertical list must pop exactly once")
        XCTAssertTrue(form.waitForNonExistence(timeout: 10))
    }

    func testNativelyPublicPushOnly() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let home = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push'")).firstMatch
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        print("NAV_BENCH_TAP_WALL \(Date().timeIntervalSince1970)")
        home.tap()
        XCTAssertTrue(app.buttons["Pop details"].waitForExistence(timeout: 20), app.debugDescription)
    }

    func testNativelyPublicPopOnly() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        detail.tap()
        XCTAssertTrue(app.buttons["Push again (done)"].waitForExistence(timeout: 20), app.debugDescription)
    }

    func testNativelyPublicRepeatedPushPop() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        for run in 0..<5 {
            let home = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push'")).firstMatch
            XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
            print("NAV_UI_RUN \(run) push")
            home.tap()
            let detail = app.buttons["Pop details"]
            XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
            print("NAV_UI_RUN \(run) pop")
            detail.tap()
            XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
            XCTAssertTrue(detail.waitForNonExistence(timeout: 20), app.debugDescription)
        }
    }

    func testNativelyPublicRapidRepeatedActions() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.doubleTap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        detail.doubleTap()
        XCTAssertTrue(app.buttons["Push again (done)"].waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(detail.waitForNonExistence(timeout: 20), app.debugDescription)
    }

    func testNativelyPublicPushPopResult() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        let detail = app.buttons["Pop details"]
        guard detail.waitForExistence(timeout: 5) else {
            XCTFail(app.debugDescription)
            return
        }
        detail.tap()
        XCTAssertTrue(app.buttons["Push again (done)"].waitForExistence(timeout: 20), app.debugDescription)
    }
    func testNativelySingleEdgePopDiagnostic() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(home.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10), app.debugDescription)
    }

    func testNativelyNoChromeInteractiveFallback() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        let cancelStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let cancelEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.55))
        cancelStart.press(forDuration: 0.1, thenDragTo: cancelEnd, withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Cancelled edge swipe must retain detail")
        let middleStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        let middleEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        middleStart.press(forDuration: 0.1, thenDragTo: middleEnd)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Short content swipe must cancel")
        let commitStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let commitEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        commitStart.press(forDuration: 0.1, thenDragTo: commitEnd)
        XCTAssertTrue(home.waitForExistence(timeout: 10), "Committed edge swipe must return home")
        XCTAssertFalse(detail.exists)
        let rootStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let rootEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        rootStart.press(forDuration: 0.1, thenDragTo: rootEnd)
        XCTAssertTrue(home.waitForExistence(timeout: 5), "Root edge swipe must not pop")
    }
    func testNativelyContentAreaBackKeepsControlsInteractive() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.activate()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)

        // Blank route content admits the same native interaction as the edge.
        let blankStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.70))
        let shortEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.70))
        blankStart.press(forDuration: 0.1, thenDragTo: shortEnd,
                         withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Content swipe cancellation retains detail")

        let commitEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.70))
        blankStart.press(forDuration: 0.1, thenDragTo: commitEnd)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Push'")).firstMatch
            .waitForExistence(timeout: 10), "Content swipe commits once")
        XCTAssertTrue(detail.waitForNonExistence(timeout: 10))
    }
    func testNativelyRTL() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launchArguments = ["-NativelyAcceptanceRTL"]
        app.launch()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20), app.debugDescription)
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(home.waitForExistence(timeout: 10), "RTL leading-edge swipe must pop")
        XCTAssertFalse(detail.exists)
    }
    func testNativelyEditorCancellationAndResult() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let open = app.buttons["Open probe detail"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let detail = app.buttons["Pop detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 25), app.debugDescription)
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10), app.debugDescription)
        field.tap()
        field.typeText(" ABC")
        XCTAssertEqual(field.value as? String, "Retained detail ABC")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Editor must own a visible keyboard before the swipe")
        let cancelStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.30))
        let cancelEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.30))
        cancelStart.press(forDuration: 0.1, thenDragTo: cancelEnd, withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Retained detail ABC")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Cancelled swipe must retain editing ownership")
        let commitEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.30))
        cancelStart.press(forDuration: 0.1, thenDragTo: commitEnd)
        XCTAssertTrue(app.buttons["Probe home returned 1"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(detail.exists)
    }
    func testNativelyContentSwipeRespectsEditorAndButton() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let open = app.buttons["Open probe detail"]
        XCTAssertTrue(open.waitForExistence(timeout: 20), app.debugDescription)
        open.tap()
        let detail = app.buttons["Pop detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20), app.debugDescription)

        // The action on this button focuses the editor but never pops a route.
        let focusButton = app.buttons["Focus detail editor"]
        XCTAssertTrue(focusButton.waitForExistence(timeout: 5))
        let buttonStart = focusButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let buttonEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.3))
        buttonStart.press(forDuration: 0.1, thenDragTo: buttonEnd)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "A control pan must not start back")

        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(" ABC")
        XCTAssertEqual(field.value as? String, "Retained detail ABC")
        let fieldStart = field.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        fieldStart.press(forDuration: 0.1, thenDragTo: buttonEnd)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Editor pan must not start back")
        XCTAssertEqual(field.value as? String, "Retained detail ABC")

        let blankStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.45))
        let shortEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.48, dy: 0.45))
        blankStart.press(forDuration: 0.1, thenDragTo: shortEnd,
                         withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Content cancel retains route")
        XCTAssertEqual(field.value as? String, "Retained detail ABC")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Content cancel retains keyboard")
    }
    func testNativelyMidHold() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: mid, withVelocity: .slow, thenHoldForDuration: 5)
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
    }
    func testNativelyAcceptanceMidHold() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let open = app.buttons["Open probe detail"]
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        open.tap()
        let detail = app.buttons["Pop detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: mid, withVelocity: .slow, thenHoldForDuration: 5)
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
    }
    func testNativelyOverlayBlocksPageEdgePop() {
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        let home = app.buttons["Push details"]
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        home.tap()
        let detail = app.buttons["Pop details"]
        XCTAssertTrue(detail.waitForExistence(timeout: 20))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertTrue(detail.waitForExistence(timeout: 5), "Overlay owns its interaction")
        detail.tap()
        XCTAssertTrue(app.buttons["Push again (done)"].waitForExistence(timeout: 10),
                      "Overlay dismisses through its own route and returns its result")
    }
    func testVisibleMidHold() {
        let app = XCUIApplication()
        app.launch()
        let home = app.buttons["UIKit Control Root"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        home.tap()
        let detail = app.buttons["UIKit Control Detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.55))
        let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: mid, withVelocity: .slow, thenHoldForDuration: 5)
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
    }
    func testCustomEdge() {
        let app = XCUIApplication()
        app.launchArguments = ["-custom"]
        app.launch()
        let root = app.buttons["UIKit Control Root"]
        XCTAssertTrue(root.waitForExistence(timeout: 10))
        root.tap()
        XCTAssertTrue(app.buttons["UIKit Control Detail"].waitForExistence(timeout: 10))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end)
    }
    func testVisibleBar() { check(hidden: false, expectedPop: true) }
    func testVisibleBarPushBench() {
        let app = XCUIApplication()
        app.launchArguments = ["-ControlNavigationBench"]
        app.launch()
        let home = app.buttons["UIKit Control Root"]
        XCTAssertTrue(home.waitForExistence(timeout: 10))
        home.tap()
        XCTAssertTrue(app.buttons["UIKit Control Detail"].waitForExistence(timeout: 10))
    }
    func testHiddenBar() { check(hidden: true, expectedPop: false) }
    func testVisibleContentSwipe() { checkContentSwipe(hidden: false, expectedPop: true) }
    func testHiddenContentSwipe() { checkContentSwipe(hidden: true, expectedPop: false) }
    func testHiddenGeometryBaseline() { checkCandidate(mode: "-hidden", swipe: false) }
    func testChromelessBar() { checkCandidate(mode: "-chromeless", swipe: true) }
    func testExtendedBar() { checkCandidate(mode: "-extended", swipe: true) }

    private func checkCandidate(mode: String, swipe: Bool) {
        let app = XCUIApplication()
        app.launchArguments = [mode]
        app.launch()
        let root = app.buttons["UIKit Control Root"]
        XCTAssertTrue(root.waitForExistence(timeout: 10))
        root.tap()
        let detail = app.buttons["UIKit Control Detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        sleep(1)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Control \(mode) detail before swipe"
        attachment.lifetime = .keepAlways
        add(attachment)
        if swipe {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.55))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
            start.press(forDuration: 0.1, thenDragTo: end)
            let popped = root.waitForExistence(timeout: 4) && !detail.exists
            print("CANDIDATE_RESULT mode=\(mode) popped=\(popped)")
            XCTAssertTrue(popped)
        }
    }

    private func check(hidden: Bool, expectedPop: Bool) {
        let app = XCUIApplication()
        app.launchArguments = hidden ? ["-hidden"] : []
        app.launch()
        let root = app.buttons["UIKit Control Root"]
        XCTAssertTrue(root.waitForExistence(timeout: 10))
        XCTAssertTrue(root.isHittable)
        root.tap()
        let detail = app.buttons["UIKit Control Detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        XCTAssertTrue(detail.isHittable)
        sleep(1)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end)
        let popped = app.buttons["UIKit Control Root"].waitForExistence(timeout: 4) && !detail.exists
        print("CONTROL_RESULT hidden=\(hidden) popped=\(popped)")
        XCTAssertEqual(popped, expectedPop)
    }

    private func checkContentSwipe(hidden: Bool, expectedPop: Bool) {
        let app = XCUIApplication()
        app.launchArguments = hidden ? ["-hidden"] : []
        app.launch()
        let root = app.buttons["UIKit Control Root"]
        XCTAssertTrue(root.waitForExistence(timeout: 10))
        root.tap()
        let detail = app.buttons["UIKit Control Detail"]
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.55))
        start.press(forDuration: 0.1, thenDragTo: end,
                    withVelocity: .slow, thenHoldForDuration: 0.2)
        let popped = root.waitForExistence(timeout: 4) && !detail.exists
        print("CONTROL_CONTENT_RESULT hidden=\(hidden) popped=\(popped)")
        XCTAssertEqual(popped, expectedPop)
    }

    // Requires the retained SearchRemovalTimingFixture.dart.txt diagnostic target.
    // Retained diagnostic source: adaptive-search/SearchRemovalTimingFixture.dart.txt.
    func testSearchActivationAfterRemovalPreparation() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        func button(_ label: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        for route in ["Open page", "Open sheet"] {
            XCTAssertTrue(button(route).waitForExistence(timeout: 20))
            button(route).tap()
            XCTAssertTrue(button("Remove with late search").waitForExistence(timeout: 10))
            button("Remove with late search").tap()
            XCTAssertTrue(button("Open page").waitForExistence(timeout: 10))
            XCTAssertFalse(app.searchFields.firstMatch.exists)
            XCTAssertFalse(app.keyboards.firstMatch.exists)
            XCTAssertTrue(button("Open page").isHittable)

            // Exercise the surviving route, then reopen real results to prove
            // no retired handoff can consume the next page's callbacks.
            button("Open page").tap()
            XCTAssertTrue(button("Open search").waitForExistence(timeout: 10))
            button("Open search").tap()
            let annual = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Annual report clicks")).firstMatch
            XCTAssertTrue(annual.waitForExistence(timeout: 8))
            let count = Int(annual.label.components(separatedBy: " ").last!)!
            annual.tap()
            XCTAssertTrue(button("Annual report clicks \(count + 1)").waitForExistence(timeout: 5))
            button("Remove owner").tap()
            XCTAssertTrue(button("Open page").waitForExistence(timeout: 10))
            XCTAssertTrue(button("Open page").isHittable)
            XCTAssertFalse(app.searchFields.firstMatch.exists)
            print("LATE_SEARCH_REMOVAL route=\(route) survived and current callback activated once")
        }
    }

    // Requires lib/search_lifecycle_acceptance.dart, separate from the owner example.
    func testSearchDartPageAndSheetLifecycle() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.launch()
        func button(_ label: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        for route in ["Open page", "Open sheet"] {
            for mode in ["Remove owner", "Theme and remove", "Open theme remove", "Close theme remove", "Open cancel remove"] {
                XCTAssertTrue(button(route).waitForExistence(timeout: 20))
                button(route).tap()
                XCTAssertTrue(button("Open search").waitForExistence(timeout: 10))
                if !mode.hasPrefix("Open ") {
                    button("Open search").tap()
                    XCTAssertTrue(button("Change theme").waitForExistence(timeout: 8))
                    let resultsState = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Results state ")).firstMatch.label
                    button("Change theme").tap()
                    XCTAssertTrue(app.staticTexts[resultsState].exists, "Theme keeps the results State")
                    XCTAssertTrue(button("Change style").isHittable)
                    button("Change style").tap()
                    button("Change style").tap()

                    let annual = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", "Annual report clicks")).firstMatch
                    XCTAssertTrue(annual.isHittable)
                    let count = Int(annual.label.components(separatedBy: " ").last!)!
                    annual.tap()
                    XCTAssertTrue(button("Annual report clicks \(count + 1)").waitForExistence(timeout: 5))
                    if mode == "Remove owner" {
                        let editor = app.searchFields.firstMatch
                        XCTAssertTrue(editor.isHittable)
                        editor.tap()
                        editor.typeText("annual")
                        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
                        XCTAssertEqual(editor.value as? String, "annual")
                    }
                }
                XCTAssertTrue(button(mode).waitForExistence(timeout: 5))
                button(mode).tap()
                XCTAssertTrue(button("Open page").waitForExistence(timeout: 10))
                let noKeyboard = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !app.keyboards.firstMatch.exists }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [noKeyboard], timeout: 5), .completed)
                XCTAssertFalse(app.searchFields.firstMatch.exists, "No orphan native search editor")
                XCTAssertTrue(button("Open page").isHittable, "Underlying page regains interaction")
                print("DART_SEARCH_LIFECYCLE route=\(route) mode=\(mode) passed")
            }
        }
    }
    // Independent lifetime observation. The async-results test below remains required.
    func testSearchResultsCloseReopenWithoutQuery() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        func button(_ text: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "results-lifecycle-isolated-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertTrue(button("Open search").waitForExistence(timeout: 30))
        for generation in 1...2 {
            button("Open search").tap()
            XCTAssertTrue(app.staticTexts["Results generation \(generation)"].waitForExistence(timeout: 8))
            capture("opened-\(generation)")
            XCTAssertTrue(button("Close search").isHittable)
            button("Close search").tap()
            XCTAssertTrue(button("Inspect lifetimes").waitForExistence(timeout: 8))
            button("Inspect lifetimes").tap()
            XCTAssertTrue(app.staticTexts["Mounted \(generation) disposed \(generation) listeners 0"].waitForExistence(timeout: 5), app.debugDescription)
            capture("closed-\(generation)")
        }
        button("Reverse opening").tap()
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            button("Inspect lifetimes").isHittable && !app.searchFields.firstMatch.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 8), .completed)
        button("Inspect lifetimes").tap()
        XCTAssertTrue(app.staticTexts["Mounted 3 disposed 3 listeners 0"].waitForExistence(timeout: 5), app.debugDescription)
        capture("interrupted-opening")
        button("Open search").tap()
        XCTAssertTrue(app.staticTexts["Results generation 4"].waitForExistence(timeout: 8))
        XCTAssertTrue(button("Close search").isHittable)
        capture("usable-after-interruption")
    }

    // Observational run; the existing hidden-completion acceptance remains separate.
    func testSearchResultsOpeningReversalObservation() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()
        let reverse = app.buttons.matching(NSPredicate(format: "label ==[c] %@", "Reverse opening")).firstMatch
        XCTAssertTrue(reverse.waitForExistence(timeout: 30))
        reverse.tap()
        let observable = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.staticTexts["Results generation 1"].exists ||
                app.buttons.matching(NSPredicate(format: "label ==[c] %@", "Inspect lifetimes")).firstMatch.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [observable], timeout: 8), .completed)
        print("RESULTS_REVERSAL_APPLICATION \(app.debugDescription)")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "results-opening-reversal-observed"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // Separate results-lifecycle fixture, not the owner's example.
    func testSearchResultsDisposalLifecycle() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()
        func button(_ text: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch
        }
        func text(_ value: String) -> XCUIElement { app.staticTexts[value] }
        func waitForDismissal(_ generation: Int) {
            let completed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !text("Results generation \(generation)").exists && button("Inspect lifetimes").isHittable
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [completed], timeout: 8), .completed)
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "results-lifecycle-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertTrue(button("Open search").waitForExistence(timeout: 30))
        button("Open search").tap()
        XCTAssertTrue(text("Results generation 1").waitForExistence(timeout: 8))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("report")
        let report = button("Report report clicks 0")
        XCTAssertTrue(report.waitForExistence(timeout: 8))
        report.tap()
        XCTAssertTrue(button("Report report clicks 1").waitForExistence(timeout: 5))
        capture("first-results")
        button("Close search").tap()
        waitForDismissal(1)
        button("Inspect lifetimes").tap()
        XCTAssertTrue(text("Mounted 1 disposed 1 listeners 0").waitForExistence(timeout: 5))
        capture("released")
        button("Hidden theme").tap()
        XCTAssertTrue(text("Mounted 1 disposed 1 listeners 0").waitForExistence(timeout: 5))
        button("Open search").tap()
        XCTAssertTrue(text("Results generation 2").waitForExistence(timeout: 8))
        // UIKit clears the query on native dismissal. Results disposal must not
        // add a query reset or require retention contrary to that native policy.
        XCTAssertTrue(button("Report  clicks 1").waitForExistence(timeout: 8))
        button("Active theme").tap()
        XCTAssertTrue(text("Results generation 2").waitForExistence(timeout: 5))
        capture("fresh-reopen")
        button("Close search").tap()
        waitForDismissal(2)
        button("Inspect lifetimes").tap()
        XCTAssertTrue(text("Mounted 2 disposed 2 listeners 0").waitForExistence(timeout: 5))
        button("Reverse opening").tap()
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            button("Inspect lifetimes").isHittable && !text("Results generation 3").exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 8), .completed)
        button("Inspect lifetimes").tap()
        XCTAssertTrue(text("Mounted 3 disposed 3 listeners 0").waitForExistence(timeout: 5), app.debugDescription)
        capture("interrupted-release")
        button("Open search").tap()
        XCTAssertTrue(text("Results generation 4").waitForExistence(timeout: 8))
        capture("usable-after-interruption")
        button("Close and reopen").tap()
        XCTAssertTrue(text("Results generation 5").waitForExistence(timeout: 8))
        XCTAssertFalse(text("Results generation 4").exists)
        button("Replace controller").tap()
        XCTAssertTrue(text("Results generation 5").waitForExistence(timeout: 5))
        let replacementField = app.searchFields.firstMatch
        replacementField.tap()
        replacementField.typeText("current")
        let current = button("Report current clicks 1")
        XCTAssertTrue(current.waitForExistence(timeout: 8))
        current.tap()
        XCTAssertTrue(button("Report current clicks 2").waitForExistence(timeout: 5))
        capture("rapid-reopen-replaced-controller")
        button("Close search").tap()
        waitForDismissal(5)
        button("Inspect lifetimes").tap()
        XCTAssertTrue(text("Mounted 5 disposed 5 listeners 0").waitForExistence(timeout: 5))
    }

    /// The fixture consumes its presentation-local safe area for every state.
    func testSearchQueryResultsSafeArea() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()

        func button(_ label: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        func verify(_ label: String, resultButton: Bool = false) {
            button("Open search").tap()
            let message = resultButton ? button(label) : app.staticTexts[label]
            XCTAssertTrue(message.waitForExistence(timeout: 10), app.debugDescription)
            let statusBar = XCUIApplication(bundleIdentifier: "com.apple.springboard").statusBars.firstMatch
            XCTAssertTrue(statusBar.exists, app.debugDescription)
            XCTAssertGreaterThanOrEqual(message.frame.minY, statusBar.frame.maxY)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(message.frame))
            XCTAssertTrue(message.isHittable, app.debugDescription)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "query-safe-area-" + label
            attachment.lifetime = .keepAlways
            add(attachment)
            button("close").tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                button("Inspect counts").isHittable && !button("close").exists && !app.keyboards.firstMatch.exists
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
        }

        XCTAssertTrue(button("Open search").waitForExistence(timeout: 30))
        verify("Report document 1", resultButton: true)
        button("Pending query").tap()
        verify("Loading documents")
        button("Error query").tap()
        verify("Unable to load documents")
        button("Empty query").tap()
        verify("No documents")
    }

    /// Full query-builder fixture, including Text/ListView replacement.
    func testSearchQueryRetentionComposition() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()
        func button(_ label: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        func wait(_ label: String) {
            XCTAssertTrue(app.staticTexts[label].waitForExistence(timeout: 10), app.debugDescription)
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "query-retention-" + name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func open(_ expected: String) {
            button("Open search").tap()
            XCTAssertTrue(button(expected).waitForExistence(timeout: 10) || app.staticTexts[expected].exists, app.debugDescription)
        }
        func close() {
            let cancel = button("close")
            XCTAssertTrue(cancel.waitForExistence(timeout: 5), app.debugDescription)
            cancel.tap()
            let completed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                button("Inspect counts").isHittable && !button("close").exists && !app.keyboards.firstMatch.exists
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [completed], timeout: 10), .completed, app.debugDescription)
        }
        XCTAssertTrue(button("Open search").waitForExistence(timeout: 30))
        open("Report document 1")
        button("Report document 1").tap()
        capture("populated")
        close()
        button("Hidden Team query").tap()
        button("Inspect counts").tap()
        wait("Mounts 1 disposals 0 retain true")
        open("Team document 1")
        capture("latest-query")
        close()
        button("Error query").tap()
        open("Unable to load documents")
        capture("error")
        close()
        button("Empty query").tap()
        open("No documents")
        capture("empty")
        close()
        button("Pending query").tap()
        open("Loading documents")
        close()
        button("Complete requests").tap()
        button("Hidden Team query").tap()
        open("Team document 1")
        close()
        button("Pending error query").tap()
        open("Loading documents")
        close()
        button("Hidden Team query").tap()
        open("Team document 1")
        close()
        button("Complete requests").tap()
        // UIKit may clear the native query on dismissal; supply the fixture's
        // current application query before observing the stale failure.
        button("Hidden Team query").tap()
        open("Team document 1")
        close()
        button("Replace controller").tap()
        open("Replacement document 1")
        close()
        button("Toggle retention").tap()
        button("Inspect counts").tap()
        wait("Mounts 1 disposals 1 retain false")
        button("Pending query").tap()
        open("Loading documents")
        close()
        button("Inspect counts").tap()
        wait("Mounts 2 disposals 2 retain false")
        button("Complete requests").tap()
        button("Replace controller").tap()
        open("Replacement document 1")
        close()
        button("Inspect counts").tap()
        wait("Mounts 3 disposals 3 retain false")
        capture("disposed")
    }

    func testSearchQueryRetainedOwnerRemoval() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.terminate()
        app.launch()
        func button(_ label: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
        }
        XCTAssertTrue(button("Open search").waitForExistence(timeout: 30))
        button("Open search").tap()
        XCTAssertTrue(button("Report document 1").waitForExistence(timeout: 10))
        button("close").tap()
        let completed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            button("Inspect counts").isHittable && !button("close").exists && !app.keyboards.firstMatch.exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [completed], timeout: 10), .completed)
        button("Inspect counts").tap()
        XCTAssertTrue(app.staticTexts["Mounts 1 disposals 0 retain true"].waitForExistence(timeout: 5))
        button("Toggle owner").tap()
        button("Inspect counts").tap()
        XCTAssertTrue(app.staticTexts["Mounts 1 disposals 1 retain true"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.searchFields.firstMatch.exists, app.debugDescription)
        button("Toggle owner").tap()
        button("Replace controller").tap()
        button("Open search").tap()
        XCTAssertTrue(button("Replacement document 1").waitForExistence(timeout: 10))
        button("Replacement document 1").tap()
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "query-retention-new-owner"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

}

final class PageViewAcceptanceTests: XCTestCase {
    func testUIKitPagingReference() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-paging-reference"]
        app.launch()

        let open = app.buttons["UIKit Control Root"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        wait(app, "UIKit page 2.000")
        let next = app.buttons["Accessibility next page"]
        next.tap()
        XCTAssertEqual(next.value as? String, "Unhandled")
        wait(app, "UIKit page 2.000")

        performEdgeBack(app)
        XCTAssertTrue(open.waitForExistence(timeout: 8))
    }


    func testNativePagingAndNestedScrolling() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: ProcessInfo.processInfo.environment["NATIVELY_PAGE_APP_ID"]
            ?? "com.natively.example.counter")
        let device = XCUIDevice.shared
        device.orientation = .portrait
        defer { device.orientation = .portrait }
        app.launch()

        let open = app.buttons["Open pager"]
        XCTAssertTrue(open.waitForExistence(timeout: 8))
        open.tap()
        wait(app, "Page 0.000")

        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 8))
        drag(scroll, from: (0.72, 0.48), to: (0.48, 0.48), velocity: .slow, hold: 0.35)
        wait(app, "Page 0.000")
        let fractional = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Fraction '")).firstMatch
        let sample = Double(fractional.label.dropFirst("Fraction ".count))
        XCTAssertGreaterThan(sample ?? 0, 0.10)
        XCTAssertLessThan(sample ?? 1, 0.49)
        print("PAGE_VIEW partial-release maximum=\(sample ?? -1)")

        drag(scroll, from: (0.82, 0.50), to: (0.18, 0.50), velocity: .fast, hold: 0.05)
        wait(app, "Page 1.000")
        wait(app, "Changes 1")

        let slide = app.staticTexts["Details 2"]
        let before = slide.frame.minY
        drag(scroll, from: (0.56, 0.81), to: (0.49, 0.26), velocity: .slow, hold: 0.1)
        XCTAssertLessThan(slide.frame.minY, before - 20)
        wait(app, "Page 1.000")

        app.buttons["Continue"].tap()
        wait(app, "Page 2.000")
        wait(app, "Changes 1,2")

        device.orientation = .landscapeLeft
        wait(app, "Page 2.000")
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        XCTAssertTrue(app.staticTexts["Slide 3"].exists)

        device.orientation = .portrait
        wait(app, "Page 2.000")
        XCTAssertLessThan(app.frame.width, app.frame.height)
        wait(app, "Changes 1,2")

        performEdgeBack(app)
        XCTAssertTrue(open.waitForExistence(timeout: 8))
    }

    private func performEdgeBack(_ app: XCUIApplication) {
        let left = app.coordinate(withNormalizedOffset: .init(dx: 0.005, dy: 0.57))
        let right = app.coordinate(withNormalizedOffset: .init(dx: 0.85, dy: 0.57))
        left.press(forDuration: 0.1, thenDragTo: right, withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    private func drag(_ scroll: XCUIElement, from: (CGFloat, CGFloat), to: (CGFloat, CGFloat),
                      velocity: XCUIGestureVelocity, hold: TimeInterval) {
        let start = scroll.coordinate(withNormalizedOffset: .init(dx: from.0, dy: from.1))
        let end = scroll.coordinate(withNormalizedOffset: .init(dx: to.0, dy: to.1))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: velocity, thenHoldForDuration: hold)
    }

    private func wait(_ app: XCUIApplication, _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[label].waitForExistence(timeout: 8), label, file: file, line: line)
    }
}

final class ImplicitAnimationAcceptanceTests: XCTestCase {
    func testSystemReduceMotionCommitsInShortRun() {
        continueAfterFailure = false
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()

        let reduceMotion = settings.switches["Reduce Motion"]
        let motion = settings.cells.containing(.staticText, identifier: "Motion").firstMatch
        if !reduceMotion.exists {
            if !motion.exists {
                let accessibility = settings.cells.containing(.staticText, identifier: "Accessibility").firstMatch
                for _ in 0..<4 where !accessibility.isHittable { settings.swipeUp() }
                XCTAssertTrue(accessibility.isHittable)
                accessibility.tap()
            }
            XCTAssertTrue(motion.waitForExistence(timeout: 4))
            motion.tap()
        }

        XCTAssertTrue(reduceMotion.waitForExistence(timeout: 4))
        let wasOn = reduceMotion.value as? String == "1"
        let toggle = reduceMotion.coordinate(withNormalizedOffset: .init(dx: 0.92, dy: 0.5))
        NSLog("IMPLICIT_LAYOUT iOS Reduce Motion initial=%@", String(describing: reduceMotion.value))
        addTeardownBlock {
            settings.activate()
            if (reduceMotion.value as? String == "1") != wasOn { toggle.tap() }
            settings.terminate()
        }
        if !wasOn { toggle.tap() }
        XCTAssertTrue(wait(2) { reduceMotion.value as? String == "1" }, "Settings did not enable Reduce Motion")

        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["System motion reduced"].exists)
        let moving = app.buttons["Moving"]
        let origin = moving.frame.minX
        XCTAssertTrue(app.staticTexts["Ends 0"].exists)
        app.buttons["Grow"].tap()
        XCTAssertTrue(app.staticTexts["Ends 1"].waitForExistence(timeout: 2))
        XCTAssertEqual(moving.frame.minX - origin, 176, accuracy: 2)
    }

    func testSharedLayoutRetargetAndNativeHit() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { app.terminate() }

        let moving = app.buttons["Moving"]
        let stack = app.staticTexts["Stack"]
        let origin = moving.frame
        let stackOrigin = stack.frame
        XCTAssertTrue(moving.isHittable)
        XCTAssertTrue(app.staticTexts["Ends 0"].exists)

        app.buttons["Grow"].tap()
        XCTAssertTrue(wait(4.8) {
            let delta = moving.frame.minX - origin.minX
            return delta >= 95 && delta < 176
        }, "The sibling should cross an intermediate layout position")
        let duringGrowth = moving.frame
        let stackDuring = stack.frame
        XCTAssertGreaterThan(stackDuring.minX, stackOrigin.minX + 20)
        XCTAssertTrue(app.staticTexts["Ends 0"].exists)
        let point = app.coordinate(withNormalizedOffset: .zero).withOffset(
            CGVector(dx: duringGrowth.midX, dy: duringGrowth.midY))
        point.tap()
        XCTAssertTrue(app.staticTexts["Hits 1"].waitForExistence(timeout: 2))

        let beforeRetarget = moving.frame.minX
        app.buttons["Retarget"].tap()
        XCTAssertTrue(wait(2) {
            let x = moving.frame.minX
            return x < beforeRetarget - 3 && x > origin.minX + 68
        }, "Retarget should move back through an intermediate position")
        XCTAssertTrue(app.staticTexts["Ends 1"].waitForExistence(timeout: 7))
        XCTAssertEqual(moving.frame.minX - origin.minX, 64, accuracy: 2)
        NSLog("IMPLICIT_LAYOUT iOS sibling x %.1f -> %.1f -> %.1f; Stack x %.1f -> %.1f",
              origin.minX, duringGrowth.minX, moving.frame.minX,
              stackOrigin.minX, stackDuring.minX)
    }

    private func wait(_ timeout: TimeInterval, _ check: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        repeat {
            if check() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        } while Date() < end
        return false
    }
}

final class FreshLineAnimatedDecorationAcceptanceTests: XCTestCase {
    func testOnboardingContinueRequestsRoundedIndicatorTransition() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.example.freshline")
        app.launch()
        defer { app.terminate() }

        let next = app.buttons["Continue"]
        for _ in 0..<3 where !next.isHittable { app.swipeUp() }
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        XCTAssertTrue(next.isHittable)
        let move = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Move it before")
        ).firstMatch
        let nextTitle = move.isHittable ? "Get paid when" : "Move it before"

        let first = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        first.name = "Indicator before Continue"
        first.lifetime = .keepAlways
        add(first)

        next.tap()
        let moved = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", nextTitle)
        ).firstMatch
        XCTAssertTrue(moved.waitForExistence(timeout: 5))
        RunLoop.current.run(until: Date().addingTimeInterval(0.85))
        XCTAssertTrue(moved.isHittable)

        let second = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        second.name = "Indicator after Continue"
        second.lifetime = .keepAlways
        add(second)
    }
}

final class DividerPaintAcceptanceTests: XCTestCase {
    func testMountedDividerThemeUpdate() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
        app.launch()
        defer { app.terminate() }

        func capture(_ name: String) {
            let result = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            result.name = name
            result.lifetime = .keepAlways
            add(result)
        }

        XCTAssertTrue(app.staticTexts["Divider theme"].waitForExistence(timeout: 8))
        capture("divider-before")

        app.buttons["Switch divider theme"].tap()
        XCTAssertTrue(app.staticTexts["Updated divider theme"].waitForExistence(timeout: 6))
        capture("divider-after")
    }
}

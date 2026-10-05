import XCTest
import UIKit

final class ControlTests: XCTestCase {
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
}

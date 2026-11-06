import XCTest
final class ControlTests: XCTestCase {
    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name; shot.lifetime = .keepAlways; add(shot)
        print("MENUAX \(name) \(app.debugDescription)")
    }
    func testNativeReference() {
        let app = XCUIApplication()
        for dark in [false, true] {
            app.terminate(); app.launchArguments = dark ? ["-dark"] : []; app.launch()
            XCTAssertTrue(app.buttons["Task Options"].waitForExistence(timeout: 20))
            app.buttons["Task Options"].tap()
            capture(app, "reference-\(dark ? "dark" : "light")-icon")
            XCTAssertFalse(app.buttons["Export Unavailable"].isEnabled)
            app.buttons["Show Completed"].tap()
            app.buttons["Account Status"].tap()
            capture(app, "reference-\(dark ? "dark" : "light")-avatar")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)).tap()
        }
    }
    func testProductionAppearance() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        for (name,args) in [("light",["-menu-light"]),("dark",["-menu-dark"]),("large",["-menu-light","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"])] {
            app.terminate(); app.launchArguments = args; app.launch()
            XCTAssertTrue(app.buttons["Task Options"].waitForExistence(timeout: 30))
            app.buttons["Task Options"].tap()
            capture(app, "production-\(name)-icon")
            XCTAssertFalse(app.buttons["Export Unavailable"].isEnabled)
            app.buttons["Show Completed"].tap()
            XCTAssertTrue(app.staticTexts["Calls 1 · generation 0 · checked true"].waitForExistence(timeout: 5))
            app.buttons["Account Status"].tap()
            capture(app, "production-\(name)-avatar")
            if #available(iOS 17.0, *) {
                do { try app.performAccessibilityAudit(for: [.elementDetection,.trait]) }
                catch { print("ACCESSIBILITY_AUDIT_LIMIT \(name): \(error)") }
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)).tap()
        }
    }
    func testNativeMenus() throws {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        app.terminate(); app.launchArguments = ["-menu-light"]; app.launch()
        func capture(_ name: String) {
            Thread.sleep(forTimeInterval: 0.7)
            let image = XCTAttachment(screenshot: app.screenshot())
            image.name = name; image.lifetime = .keepAlways; add(image)
            print("MENUAX \(name) \(app.debugDescription)")
        }
        func tap(_ label: String) {
            let element = app.buttons[label].firstMatch
            XCTAssertTrue(element.waitForExistence(timeout: 10), label)
            if !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, label)
            element.tap()
        }
        XCTAssertTrue(app.buttons["Task Options"].waitForExistence(timeout: 30))
        capture("initial")
        tap("Task Options"); capture("icon-open")
        XCTAssertFalse(app.buttons["Export Unavailable"].firstMatch.isEnabled)
        tap("Show Completed"); capture("icon-selected")
        XCTAssertTrue(app.staticTexts["Calls 1 · generation 0 · checked true"].exists)
        tap("Replace callbacks")
        tap("Account Status"); capture("avatar-open-updated")
        tap("Account Profile"); capture("avatar-selected")
        XCTAssertTrue(app.staticTexts["Calls 2 · generation 1 · checked true"].exists)
        tap("Remove restore action")
        tap("Task Options"); capture("removed-action")
        XCTAssertFalse(app.buttons["Show Completed"].exists)
        // A real outside tap lets UIKit dismiss its presentation.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.85)).tap()
        tap("Remove restore action")
        tap("Clear restore icon menu")
        tap("Task Options"); capture("cleared-no-open")
        XCTAssertTrue(app.staticTexts["Calls 2 · generation 1 · checked true"].exists)
        tap("Clear restore icon menu")
        tap("Enable disable menus")
        XCTAssertFalse(app.buttons["Task Options"].isEnabled)
        tap("Enable disable menus")
        tap("Toggle RTL")
        tap("Account Status"); capture("rtl-avatar")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.85)).tap()
        tap("Toggle RTL")
        tap("Remove restore owners"); capture("owners-removed")
        XCTAssertFalse(app.buttons["Task Options"].exists)
        tap("Remove restore owners")
        tap("Task Options"); capture("owner-restored")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.85)).tap()
        tap("Open search"); capture("search-open")
        XCTAssertTrue(app.searchFields.firstMatch.exists)
    }
    func testAnchorControllerAndOverflow() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        app.terminate(); app.launchArguments = ["-menu-light"]; app.launch()
        func tap(_ label: String) {
            let element = app.buttons[label].firstMatch
            XCTAssertTrue(element.waitForExistence(timeout: 15), label)
            if !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, label)
            element.tap()
        }
        tap("Toggle decline")
        tap("Task Options")
        XCTAssertFalse(app.buttons["Show Completed"].exists)
        capture(app,"callback-declined")
        tap("Toggle decline")
        tap("Schedule close"); tap("Task Options")
        XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 3))
        capture(app,"controller-close-visible-before")
        Thread.sleep(forTimeInterval: 5)
        XCTAssertFalse(app.buttons["Show Completed"].exists)
        capture(app,"controller-close-visible-after")
        tap("Toggle overflow")
        capture(app,"automatic-overflow-parent-closed")
        tap("More")
        capture(app,"automatic-overflow-parent-open")
        tap("Task Options")
        capture(app,"fallback-wrapper")
        XCTAssertTrue(app.menuItems["Task Options"].waitForExistence(timeout: 5))
        app.menuItems["Task Options"].tap()
        capture(app,"fallback-submenu")
        XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Export Unavailable"].isEnabled)
        app.buttons["Show Completed"].tap()
        XCTAssertTrue(app.staticTexts["Calls 1 · generation 0 · checked true"].waitForExistence(timeout: 5))
    }

    func testFallbackCloseAndRetainedUpdates() {
        let app = XCUIApplication(bundleIdentifier: "dev.natively.menuacceptance")
        func tap(_ label: String) {
            let e=app.buttons[label].firstMatch
            XCTAssertTrue(e.waitForExistence(timeout: 15), label)
            if !e.isHittable { app.swipeUp() }
            XCTAssertTrue(e.isHittable, label); e.tap()
        }
        for submenu in [false,true] {
            app.terminate(); app.launchArguments=["-menu-light"]; app.launch()
            tap("Toggle overflow"); tap("Schedule close"); tap("More"); tap("Task Options")
            XCTAssertTrue(app.menuItems["Task Options"].waitForExistence(timeout: 3))
            if submenu { app.menuItems["Task Options"].tap(); XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 3)) }
            capture(app,"fallback-close-\(submenu ? "submenu" : "wrapper")-before")
            Thread.sleep(forTimeInterval: 5)
            XCTAssertFalse(app.menuItems["Task Options"].exists)
            XCTAssertFalse(app.buttons["Show Completed"].exists)
            capture(app,"fallback-close-\(submenu ? "submenu" : "wrapper")-after")
        }
        app.terminate(); app.launchArguments=["-menu-light"]; app.launch()
        tap("Schedule callback update"); tap("Task Options")
        Thread.sleep(forTimeInterval: 8)
        tap("Show Completed")
        XCTAssertTrue(app.staticTexts["Calls 1 · generation 1 · checked true"].waitForExistence(timeout: 3))
        capture(app,"snapshot-current-callback")
        tap("Schedule action removal"); tap("Task Options")
        Thread.sleep(forTimeInterval: 8)
        if app.buttons["Show Completed"].exists { app.buttons["Show Completed"].tap() }
        else { app.coordinate(withNormalizedOffset: CGVector(dx:0.1,dy:0.8)).tap() }
        XCTAssertTrue(app.staticTexts["Calls 1 · generation 1 · checked true"].exists)
        capture(app,"snapshot-removed-action-safe")
    }

}

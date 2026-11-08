import XCTest
import UIKit

final class ControlTests: XCTestCase {
    func testNativeHeaderFitting() {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "dev.natively.chat.contractsprobe")
        app.launchArguments = ["--existing-slot"]
        app.launch()
        app.buttons["Open comparison"].tap()
        app.buttons["Large"].tap()
        app.buttons["Bounded"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-bounded-large")
        app.buttons["Narrow"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-bounded-narrow")
    }

    func testNativeContracts() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication(bundleIdentifier: "dev.natively.chat.contractsprobe")
        app.launchArguments = ["--existing-slot"]
        app.launch()
        app.buttons["Open comparison"].tap()
        XCTAssertTrue(app.navigationBars.buttons["7"].exists)
        XCTAssertTrue(app.staticTexts["Robin Oak"].exists)
        app.buttons["Record"].tap()
        capture(app, "native-header-default")
        app.navigationBars.buttons["7"].tap()
        XCTAssertTrue(app.buttons["Open comparison"].waitForExistence(timeout: 3))
        app.buttons["Open comparison"].tap()
        app.buttons["Large"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-large")
        app.buttons["Narrow"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-narrow-large")
        app.buttons["RTL"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-narrow-large-rtl")
        app.buttons["Clear"].tap()
        app.buttons["Record"].tap()
        capture(app, "native-header-cleared")
        XCTAssertFalse(app.staticTexts["Robin Oak"].exists)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

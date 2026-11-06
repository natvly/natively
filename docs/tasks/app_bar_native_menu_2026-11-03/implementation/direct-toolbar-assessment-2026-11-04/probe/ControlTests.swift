import XCTest

final class ControlTests: XCTestCase {
  func capture(_ app: XCUIApplication, _ name: String) {
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }
  func dismiss(_ app: XCUIApplication) {
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.85)).tap()
    XCTAssertTrue(app.buttons["Show Completed"].waitForNonExistence(timeout: 5))
  }
  func testDirectToolbar() {
    let app = XCUIApplication()
    for theme in ["light", "dark"] {
      app.launchArguments = [theme]
      app.launch()
      XCTAssertTrue(app.buttons["Direct menu"].waitForExistence(timeout: 10))
      for phase in 0..<4 {
        let ordinary = app.buttons["Ordinary"].firstMatch
        let direct = app.buttons["Direct menu"].firstMatch
        print("MATCHED_FRAME \(theme) \(phase) ordinary=\(ordinary.frame) direct=\(direct.frame)")
        XCTAssertEqual(ordinary.frame.width, direct.frame.width, accuracy: 0.01)
        XCTAssertEqual(ordinary.frame.height, direct.frame.height, accuracy: 0.01)
        XCTAssertEqual(ordinary.frame.midY, direct.frame.midY, accuracy: 0.01)
        capture(app, "\(theme)-\(phase)-idle")
        direct.tap()
        XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Export…"].isEnabled)
        capture(app, "\(theme)-\(phase)-open")
        app.buttons["Show Completed"].tap()
        XCTAssertTrue(app.buttons["Show Completed"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Status"].label.contains("calls \(phase+1)"))
        XCTAssertTrue(app.staticTexts["Status"].label.contains("primary 0 notifications 0"))
        capture(app, "\(theme)-\(phase)-dismissed")
        direct.tap()
        XCTAssertTrue(app.buttons["Current action"].waitForExistence(timeout: 5))
        dismiss(app)
        app.buttons["Next pair"].tap()
      }
      app.buttons["Replace callbacks"].tap()
      app.buttons["Direct menu"].tap()
      app.buttons["Current action"].tap()
      XCTAssertTrue(app.staticTexts["Status"].label.contains("calls 5 generation 2"))
      XCTAssertTrue(app.staticTexts["Status"].label.contains("selected 2"))
      app.buttons["Toggle enabled"].tap()
      XCTAssertFalse(app.buttons["Direct menu"].isEnabled)
      app.buttons["Direct menu"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
      XCTAssertFalse(app.buttons["Show Completed"].exists)
      capture(app, "\(theme)-disabled")
      app.buttons["Toggle enabled"].tap()
      app.buttons["Next pair"].tap()
      app.buttons["Next pair"].tap()
      app.buttons["Replace image"].tap()
      capture(app, "\(theme)-replaced-image")
      app.buttons["Clear image"].tap()
      capture(app, "\(theme)-cleared-image")
      app.buttons["Next pair"].tap()
      app.buttons["Next pair"].tap()
      app.buttons["Primary action mode"].tap()
      app.buttons["Direct menu"].tap()
      XCTAssertFalse(app.buttons["Show Completed"].exists)
      XCTAssertTrue(app.staticTexts["Status"].label.contains("primary 1"))
      capture(app, "\(theme)-primary-declines")
      app.buttons["Direct menu"].press(forDuration: 1.1)
      XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 5))
      capture(app, "\(theme)-long-press-bypasses-primary")
      dismiss(app)
      app.buttons["Direct mode"].tap()
      app.buttons["Overflow mode"].tap()
      capture(app, "\(theme)-overflow-idle")
      print("OVERFLOW_TREE \(app.debugDescription)")
      if app.buttons["More"].exists {
        app.buttons["More"].tap()
        capture(app, "\(theme)-overflow-open")
        print("OVERFLOW_OPEN_TREE \(app.debugDescription)")
        app.buttons["Direct menu"].tap()
        XCTAssertTrue(app.buttons["Show Completed"].waitForExistence(timeout: 5))
        capture(app, "\(theme)-overflow-submenu")
        app.buttons["Current action"].tap()
        XCTAssertTrue(app.staticTexts["Status"].label.contains("calls 6 generation 2"))
      }
      app.terminate()
    }
  }

  func testRetainedSnapshotAndRemoval() {
    let app = XCUIApplication()
    for action in ["Retire current", "Disable owner", "Remove owner"] {
      app.launchArguments = ["light", "lifecycle"]
      app.launch()
      XCTAssertTrue(app.buttons["Direct menu"].waitForExistence(timeout: 10))
      app.buttons["Direct menu"].tap()
      XCTAssertTrue(app.buttons[action].waitForExistence(timeout: 5))
      app.buttons[action].tap()
      capture(app, action + "-after-update")
      print("LIFECYCLE_AFTER \(action) \(app.debugDescription)")
      if app.buttons["Current action"].exists { app.buttons["Current action"].tap() }
      XCTAssertTrue(app.staticTexts["Status"].label.contains("calls 0"))
      capture(app, action + "-after-stale-selection")
      app.terminate()
    }
  }
}

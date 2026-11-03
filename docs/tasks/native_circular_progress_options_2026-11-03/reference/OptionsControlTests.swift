import XCTest

final class ControlTests: XCTestCase {
  func testProgressOptionsActualInput() throws {
    continueAfterFailure = false
    let app = XCUIApplication(bundleIdentifier: "com.natively.example.counter")
    app.terminate()
    app.launch()
    func tap(_ label: String) {
      let button = app.buttons[label]
      XCTAssertTrue(button.waitForExistence(timeout: 15), app.debugDescription)
      if !button.isHittable { app.swipeUp() }
      button.tap()
    }
    func capture(_ name: String) {
      let attachment = XCTAttachment(screenshot: app.screenshot())
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }
    func appearance(_ style: String) throws {
      let request = "/tmp/progress-options-appearance-" + style
      try style.write(toFile: request, atomically: true, encoding: .utf8)
      let deadline = Date().addingTimeInterval(15)
      while !FileManager.default.fileExists(atPath: request + "-done") && Date() < deadline {
        Thread.sleep(forTimeInterval: 0.1)
      }
      XCTAssertTrue(FileManager.default.fileExists(atPath: request + "-done"))
      Thread.sleep(forTimeInterval: 1)
    }
    XCTAssertTrue(app.buttons["iOS medium / large / clear"].waitForExistence(timeout: 30))
    capture("options-ios-default")
    tap("Android flat / wavy / clear")
    tap("Android flat / wavy / clear")
    capture("options-ios-android-wavy-no-size-effect")
    tap("iOS medium / large / clear")
    tap("iOS medium / large / clear")
    capture("options-ios-large-light-a")
    Thread.sleep(forTimeInterval: 0.2)
    capture("options-ios-large-light-b")
    print("OPTIONS_LARGE_AX \(app.debugDescription)")
    let activityState = String(describing: app.activityIndicators["Uploading documents"].value)
    for _ in 0..<5 {
      tap("Next value")
      let body = app.activityIndicators["Uploading documents"]
      XCTAssertTrue(body.exists, app.debugDescription)
      XCTAssertEqual(String(describing: body.value), activityState, "Numeric input must preserve UIKit activity-state metadata")
    }
    capture("options-ios-shared-numeric-activity")
    tap("Style / clear")
    capture("options-ios-large-colored")
    tap("Style / clear")
    tap("Light / dark")
    try appearance("dark")
    capture("options-ios-large-dark")
    tap("Light / dark")
    try appearance("light")
    capture("options-ios-large-restored")
    tap("LTR / RTL")
    tap("Text scale")
    capture("options-ios-large-rtl-scale")
    tap("Text scale")
    tap("LTR / RTL")
    tap("iOS medium / large / clear")
    capture("options-ios-cleared-medium")
    tap("iOS medium / large / clear")
    tap("iOS medium / large / clear")
    tap("Remove / insert")
    tap("Remove / insert")
    tap("Overflow")
    let more = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'more'"))
      .firstMatch
    XCTAssertTrue(more.waitForExistence(timeout: 5), app.debugDescription)
    more.tap()
    let status = app.descendants(matching: .any).matching(
      NSPredicate(format: "label == 'Uploading, Step 5'")
    ).firstMatch
    XCTAssertTrue(status.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertFalse(status.isEnabled)
    status.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    capture("options-ios-passive-overflow")
    print("OPTIONS_PASSIVE_AX \(app.debugDescription)")
    XCTAssertTrue(app.staticTexts["Uploading: step 5; activations 0"].exists)
    // Close native menu using a point in the body.
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
    tap("Overflow")
    tap("Navigate")
    XCTAssertTrue(app.staticTexts["Progress detail"].waitForExistence(timeout: 5))
    tap("Return")
    tap("iOS medium / large / clear")
    capture("options-ios-after-navigation-clear")
  }
}

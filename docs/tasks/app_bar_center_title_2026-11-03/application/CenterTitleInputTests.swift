import XCTest

/// Input only: no scroll offsets, alignment setters, or controller dismissal.
final class ControlTests: XCTestCase {
  func testCenterTitleRetainedInput() throws {
    let app = XCUIApplication(bundleIdentifier: "dev.natively.centertitleacceptance")
    app.activate()
    XCTAssertTrue(app.buttons["Next alignment"].waitForExistence(timeout: 30))

    func capture(_ name: String) {
      Thread.sleep(forTimeInterval: 1.1)
      let attachment = XCTAttachment(screenshot: app.screenshot())
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }
    func tap(_ label: String) {
      let button = app.buttons[label].firstMatch
      XCTAssertTrue(button.waitForExistence(timeout: 5), label)
      if !button.isHittable { app.swipeUp() }
      XCTAssertTrue(button.isHittable, label)
      button.tap()
    }
    func cycle(_ prefix: String) {
      capture(prefix + "-null")
      tap("Next alignment"); capture(prefix + "-true")
      tap("Next alignment"); capture(prefix + "-false")
      tap("Next alignment"); capture(prefix + "-cleared")
    }

    cycle("plain")
    tap("Toggle composed")
    cycle("composed")
    tap("Action input")
    tap("Leading input")
    capture("composed-current-callbacks")
    tap("Next alignment"); tap("Next alignment")
    tap("Toggle leading")
    tap("Toggle RTL")
    cycle("composed-rich-rtl")
    tap("Toggle RTL")
    tap("Toggle leading")
    tap("Toggle composed")
    tap("Toggle large")
    app.swipeDown()
    capture("large-expanded")
    app.swipeUp()
    capture("large-collapsed")
    tap("Action input")
    capture("large-collapsed-retained-update")
    app.swipeDown()
    capture("large-expanded-after-update")
    tap("Next alignment"); tap("Next alignment")
    tap("Open search")
    let field = app.searchFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 5))
    field.tap(); field.typeText("needle")
    capture("search-open")
    for index in 0..<3 {
      tap("Next alignment in search")
      XCTAssertEqual(field.value as? String, "needle")
      capture("search-retained-\(index)")
    }
    // This 26.4 native search presents an icon-only circular close control
    // immediately after the field (see the retained search-open screenshot).
    // Tap that rendered control using the field's actual screen geometry.
    print("SEARCH_CONTROLS \(app.buttons.allElementsBoundByIndex.map { ($0.label, $0.frame) })")
    field.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
      .withOffset(CGVector(dx: 36, dy: 0)).tap()
    XCTAssertTrue(app.buttons["Next alignment"].waitForExistence(timeout: 5))
    capture("search-native-cancel")
    tap("Finish assessment")
  }
}

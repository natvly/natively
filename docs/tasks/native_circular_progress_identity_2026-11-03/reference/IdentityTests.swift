import UIKit
import XCTest
@testable import Runner

final class IdentityTests: XCTestCase {
  @MainActor
  func testMountedLayoutIdentity() throws {
    let host = NativelyIosHost.shared
    func indicators() -> [UIActivityIndicatorView] {
      host.registry.values.compactMap { $0 as? UIActivityIndicatorView }
    }
    func waitFor(_ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(25)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
      XCTAssertTrue(condition())
    }
    waitFor { indicators().count == 2 }
    let body = try XCTUnwrap(indicators().first { $0.accessibilityLabel == "Body status" })
    let bar = try XCTUnwrap(indicators().first { $0.accessibilityLabel == "Bar status" })
    let bodyID = host.registry.first { $0.value === body }!.key
    let barID = host.registry.first { $0.value === bar }!.key
    let reference = UIActivityIndicatorView(style: .medium)
    let intrinsic = reference.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
    func capture(_ name: String) {
      let window = body.window!
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
      }
      let attachment = XCTAttachment(image: image)
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }
    for step in 0...18 {
      waitFor { body.accessibilityValue == "Step \(step)" }
      // Observe continuously through relayout; UIKit must keep the same live
      // controls animating, not replace them and restart on the next frame.
      let end = Date().addingTimeInterval(0.25)
      while Date() < end {
        XCTAssertTrue(host.registry[bodyID] === body)
        XCTAssertTrue(host.registry[barID] === bar)
        XCTAssertTrue(body.isAnimating)
var ancestor: UIView? = bar
var visible = bar.window != nil && bar.bounds.width > 0 && bar.bounds.height > 0
while let view = ancestor {
  visible = visible && !view.isHidden && view.alpha > 0
  ancestor = view.superview
}
XCTAssertEqual(bar.isAnimating, visible, "native visibility owns AppBar suspension")
if !visible {
  print("PROGRESS_IDENTITY transient-refit step=(step) barBounds=(bar.bounds) attached=(bar.window != nil)")
}
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
      XCTAssertTrue(bar.isAnimating, "settled AppBar remains visible and animated")
      let extent: CGFloat? = [4, 7, 8].contains(step) ? 48 : [5, 9, 11].contains(step) ? 56 : nil
      let expected = extent.map { CGSize(width: $0, height: $0) }
        ?? (step == 16 || step == 17 ? UIActivityIndicatorView(style: .large).sizeThatFits(CGSize(width: 1000, height: 1000)) : intrinsic)
      XCTAssertEqual(body.bounds.width, expected.width, accuracy: 0.01)
      XCTAssertEqual(body.bounds.height, expected.height, accuracy: 0.01)
      XCTAssertEqual(body.style, step == 16 || step == 17 ? .large : .medium)
      if step == 16 || step == 17 {
        XCTAssertEqual(body.color, UIColor(red: 0, green: 0.4, blue: 0.6, alpha: 1))
      } else {
        reference.overrideUserInterfaceStyle = .light
        XCTAssertEqual(body.color?.resolvedColor(with: reference.traitCollection),
          reference.color?.resolvedColor(with: reference.traitCollection))
      }
      XCTAssertEqual(body.accessibilityValue, "Step \(step)")
      print("PROGRESS_IDENTITY step=\(step) body=\(bodyID):\(ObjectIdentifier(body)) bar=\(barID):\(ObjectIdentifier(bar)) size=\(body.bounds.size) animating=\(body.isAnimating),\(bar.isAnimating)")
      if [0, 1, 4, 7, 13, 16, 18].contains(step) { capture("ios-step-\(step)") }
      if step == 7 {
        RunLoop.main.run(until: Date().addingTimeInterval(0.17))
        capture("ios-step-7-motion")
      }
      let next = try XCTUnwrap(host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == "Next layout" })
      next.sendActions(for: .touchUpInside)
    }
    waitFor { indicators().contains { $0.accessibilityValue == "Step 19" } }
    XCTAssertFalse(host.registry.values.contains { $0 === body || $0 === bar })
    XCTAssertFalse(body.isAnimating)
    XCTAssertFalse(bar.isAnimating)
    print("PROGRESS_IDENTITY explicit-key-replacement retired originals")
  }
}

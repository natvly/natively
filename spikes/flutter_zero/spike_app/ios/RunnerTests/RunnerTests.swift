import Flutter
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  @MainActor
  func testCounterUIKitRoundTripRetainsObjects() {
    let ready = NSPredicate { _, _ in phase4CommitCount == 1 }
    expectation(for: ready, evaluatedWith: nil)
    waitForExpectations(timeout: 30)
    let host = NativelyIosHost.shared
    guard let label = host.registry[1] as? UILabel,
          let button = host.registry[2] as? UIButton,
          let root = host.registry[0] else { return XCTFail("Canonical host must create all three real UIKit objects") }
    XCTAssertEqual(label.text, "Count: 0")
    XCTAssertEqual(button.title(for: .normal), "Increment")
    XCTAssertEqual(label.frame, CGRect(x: 0, y: 0, width: 200, height: 50))
    XCTAssertEqual(button.frame, CGRect(x: 0, y: 70, width: 200, height: 50))
    XCTAssertTrue(root.superview === host.rootView)
    XCTAssertEqual(root.subviews.count, 2)
    XCTAssertEqual(phase4CommitCount, 1)
    button.sendActions(for: .touchUpInside)
    XCTAssertEqual(phase4CommitCount, 1, "No reentrant render commit during UIKit event")
    expectation(for: NSPredicate { _, _ in phase4CommitCount == 2 }, evaluatedWith: nil)
    waitForExpectations(timeout: 10)
    XCTAssertEqual(label.text, "Count: 1")
    XCTAssertTrue(host.registry[1] === label)
    XCTAssertTrue(host.registry[2] === button)
    XCTAssertTrue(host.registry[0] === root)
    XCTAssertEqual(phase4MaterializedCount, 1)
    XCTAssertEqual(host.registry.count, 3)
    // Independent wire vector: UNREGISTER_EVENT(2, "onPressed").
    let unregister = Data([
      0x4e, 0x41, 0x54, 0x56, 1, 0, 0, 0, 1, 0, 0, 0, 20, 0, 0, 0,
      9, 2, 0, 0, 0, 0, 0, 0, 0, 9, 0,
      0x6f, 0x6e, 0x50, 0x72, 0x65, 0x73, 0x73, 0x65, 0x64
    ])
    unregister.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    button.sendActions(for: .touchUpInside)
    XCTAssertEqual(phase4CommitCount, 2)
    XCTAssertEqual(label.text, "Count: 1")
    host.reset()
    XCTAssertNil(host.eventDispatcher)
    XCTAssertTrue(host.registry.isEmpty)
    XCTAssertNil(root.superview)
    button.sendActions(for: .touchUpInside)
    XCTAssertEqual(phase4CommitCount, 2)
    print("PHASE4 UIKIT PASSED: UIButton.sendActions -> Dart setState -> one local commit; UILabel === retained; commits=2, materialized=1")
  }
}

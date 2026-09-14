import Flutter
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  @MainActor
  func testCustomFamilyResolvesWeightAndStyleTogether() {
    let font = NativelyTextStyleResolver.resolveFont(
      fontFamily: "Helvetica Neue",
      fontSize: 18,
      fontWeight: 700,
      fontStyle: 1
    )

    XCTAssertEqual(font.familyName, "Helvetica Neue")
    XCTAssertTrue(
      font.fontDescriptor.symbolicTraits.contains(.traitBold),
      "Requested custom-family weight must resolve a bold face: \(font.fontName)"
    )
    XCTAssertTrue(
      font.fontDescriptor.symbolicTraits.contains(.traitItalic),
      "Requested custom-family style must resolve an italic face: \(font.fontName)"
    )
  }

  @MainActor
  func testMeasurementMatchesUIKitWrapping() {
    for text in ["Words wrap across several lines of native text", "Wide WWW and narrow iii — café 🚀"] {
      for width in [CGFloat(55), CGFloat(120)] {
        let label = UILabel()
        label.text = text
        label.font = UIFont.systemFont(ofSize: 14, weight: .regular)
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        let expected = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))

        // Independent NATM vector, exercising the actual exported host query.
        var payload = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
          var little = value.littleEndian
          withUnsafeBytes(of: &little) { payload.append(contentsOf: $0) }
        }
        append(UInt16(text.utf8.count))
        payload.append(contentsOf: text.utf8)
        append(Double(14).bitPattern)
        append(UInt16(400))
        append(UInt8(0))
        append(UInt16(0))
        append(Double(width).bitPattern)
        append(Double(-1).bitPattern)
        append(Int32(0))
        append(Double(1).bitPattern)
        var request = Data()
        for value in [UInt32(0x4D54414E), 1, 1, UInt32(payload.count)] {
          var little = value.littleEndian
          withUnsafeBytes(of: &little) { request.append(contentsOf: $0) }
        }
        request.append(payload)
        var response = [UInt8](repeating: 0, count: 44)
        var length: UInt64 = 0
        let status = request.withUnsafeBytes { bytes in
          response.withUnsafeMutableBufferPointer { output in
            natively_ios_measure_text(bytes.baseAddress!.assumingMemoryBound(to: UInt8.self), UInt64(request.count), output.baseAddress!, 44, &length)
          }
        }
        XCTAssertEqual(status, 0)
        XCTAssertEqual(length, 44)
        let measured = response.withUnsafeBytes { bytes in
          CGSize(width: Double(bitPattern: UInt64(littleEndian: bytes.loadUnaligned(fromByteOffset: 16, as: UInt64.self))),
                 height: Double(bitPattern: UInt64(littleEndian: bytes.loadUnaligned(fromByteOffset: 24, as: UInt64.self))))
        }
        XCTAssertEqual(measured.width, ceil(expected.width), accuracy: 1, "\(text), width=\(width)")
        XCTAssertEqual(measured.height, ceil(expected.height), accuracy: 1, "\(text), width=\(width)")
      }
    }
    print("PHASE6 UIKIT MEASUREMENT PASSED: native NATM query matches UILabel wrapping")
  }

  @MainActor
  func testCounterUIKitRoundTripRetainsObjects() {
    let ready = NSPredicate { _, _ in phase4CommitCount == 1 }

    expectation(for: ready, evaluatedWith: nil)
    waitForExpectations(timeout: 30)

    let host = NativelyIosHost.shared

    guard
      let label = host.registry[1] as? UILabel,
      let button = host.registry[2] as? UIButton,
      let root = host.registry[0]
    else {
      return XCTFail(
        "Canonical host must create all three real UIKit objects"
      )
    }

    XCTAssertEqual(label.text, "Count: 0")
    XCTAssertEqual(button.title(for: .normal), "Increment")
    XCTAssertEqual(label.numberOfLines, 0)
    XCTAssertEqual(label.lineBreakMode, .byWordWrapping)
    XCTAssertEqual(label.font.pointSize, 14.0, accuracy: 0.01)

    XCTAssertEqual(
      label.frame,
      CGRect(x: 0, y: 0, width: 200, height: 50)
    )

    XCTAssertEqual(
      button.frame,
      CGRect(x: 0, y: 70, width: 200, height: 50)
    )

    XCTAssertTrue(root.superview === host.rootView)
    XCTAssertEqual(root.subviews.count, 2)
    XCTAssertEqual(phase4CommitCount, 1)

    button.sendActions(for: .touchUpInside)

    XCTAssertEqual(
      phase4CommitCount,
      1,
      "No reentrant render commit during UIKit event"
    )

    expectation(
      for: NSPredicate { _, _ in phase4CommitCount == 2 },
      evaluatedWith: nil
    )

    waitForExpectations(timeout: 10)

    XCTAssertEqual(label.text, "Count: 1")

    XCTAssertTrue(host.registry[1] === label)
    XCTAssertTrue(host.registry[2] === button)
    XCTAssertTrue(host.registry[0] === root)

    XCTAssertEqual(phase4MaterializedCount, 1)
    XCTAssertEqual(host.registry.count, 3)

    // Independent wire vector:
    // UNREGISTER_EVENT(2, "onPressed").
    let unregister = Data([
      0x4e, 0x41, 0x54, 0x56,
      1, 0, 0, 0,
      1, 0, 0, 0,
      20, 0, 0, 0,
      9,
      2, 0, 0, 0, 0, 0, 0, 0,
      9, 0,
      0x6f, 0x6e, 0x50, 0x72, 0x65,
      0x73, 0x73, 0x65, 0x64,
    ])

    unregister.withUnsafeBytes {
      XCTAssertEqual(
        host.applyMutations(buffer: $0),
        .ok
      )
    }

    // Event-triggered rendering is deliberately deferred. An immediate
    // commit-count assertion would therefore not prove that the callback
    // did not fire. Keep the run loop alive and require that no third
    // render commit is scheduled.
    let noCommitAfterUnregister = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in
        phase4CommitCount > 2
      },
      object: nil
    )

    noCommitAfterUnregister.isInverted = true

    button.sendActions(for: .touchUpInside)

    wait(
      for: [noCommitAfterUnregister],
      timeout: 0.5
    )

    XCTAssertEqual(phase4CommitCount, 2)
    XCTAssertEqual(label.text, "Count: 1")

    host.reset()

    XCTAssertNil(host.eventDispatcher)
    XCTAssertTrue(host.registry.isEmpty)
    XCTAssertNil(root.superview)

    // Intentionally retain the old UIButton reference. Reset must detach
    // its event path and clear the native-to-Dart dispatcher, so sending
    // another real UIKit action must not schedule Dart render work.
    let noCommitAfterReset = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in
        phase4CommitCount > 2
      },
      object: nil
    )

    noCommitAfterReset.isInverted = true

    button.sendActions(for: .touchUpInside)

    wait(
      for: [noCommitAfterReset],
      timeout: 0.5
    )

    XCTAssertEqual(phase4CommitCount, 2)

    print(
      "PHASE4 UIKIT PASSED: "
        + "UIButton.sendActions -> Dart setState -> one local commit; "
        + "unregister/reset block deferred redispatch; "
        + "UILabel === retained; commits=2, materialized=1"
    )
  }
}

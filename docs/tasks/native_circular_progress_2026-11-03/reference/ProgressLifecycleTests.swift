// Retained progress-only hosted driver extracted without editing the owner test file.
import Flutter
import UIKit
import XCTest
@testable import Runner

@MainActor
private final class NativeSequenceFrameObserver: NSObject {
  var onFrame: (() -> Void)?
  private var displayLink: CADisplayLink?

  func start() {
    let link = CADisplayLink(target: self, selector: #selector(observeFrame))
    link.add(to: .main, forMode: .common)
    displayLink = link
  }

  func stop() {
    displayLink?.invalidate()
    displayLink = nil
  }

  @objc private func observeFrame() {
    onFrame?()
  }
}


final class RunnerTests: XCTestCase {
  @MainActor
  func testCircularProgressLifecycleInspection() throws {
    let host = NativelyIosHost.shared
    let observer = NativeSequenceFrameObserver()
    weak var original: UIActivityIndicatorView?
    var phase = 0
    var identityChangedDuringReload = false
    observer.onFrame = {
      let current = host.registry.values.compactMap { $0 as? UIActivityIndicatorView }
        .first { $0.accessibilityLabel == "Uploading documents" }
      if phase == 0, let current {
        original = current
        phase = 1
        print("PROGRESS_VM READY")
      } else if phase == 1, host.registry.values.contains(where: {
        ($0 as? UIButton)?.title(for: .normal) == "Next value reload"
      }) {
        identityChangedDuringReload = current !== original
        phase = 2
        print("PROGRESS_VM RELOAD_RETAINED")
      } else if phase == 2, let current, current !== original {
        phase = 3
      } else if phase == 3, original == nil {
        phase = 4
        print("PROGRESS_VM RESTART_RELEASED")
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(180)
    while Date() < deadline && phase != 4 {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertEqual(phase, 4, "actual VM-service reload/restart required")
    XCTAssertFalse(identityChangedDuringReload)
  }

  @MainActor
  func testCircularProgressVisibilityAcrossNativePresentation() throws {
    let host = NativelyIosHost.shared
    func settle(_ duration: TimeInterval = 0.8) {
      RunLoop.main.run(until: Date().addingTimeInterval(duration))
    }
    func waitFor(_ label: String, _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(15)
      while Date() < deadline && !condition() { settle(0.02) }
      XCTAssertTrue(condition(), label)
      settle()
    }
    func indicators() -> [UIActivityIndicatorView] {
      host.registry.values.compactMap { $0 as? UIActivityIndicatorView }
    }
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
    }
    func activate(_ title: String) throws {
      try XCTUnwrap(button(title)).sendActions(for: .touchUpInside)
      settle()
    }
    func inspect(_ stage: String) {
      for indicator in indicators() {
        var ancestor: UIView? = indicator
        var hidden = false
        while let view = ancestor {
          hidden = hidden || view.isHidden || view.alpha == 0
          ancestor = view.superview
        }
        let visible = indicator.window != nil && !hidden &&
          indicator.bounds.width > 0 && indicator.bounds.height > 0
        XCTAssertEqual(indicator.isAnimating, visible,
          "\(stage): \(indicator.accessibilityLabel ?? "decorative")")
        print("PROGRESS_VISIBILITY \(stage) label=\(indicator.accessibilityLabel ?? "decorative") attached=\(indicator.window != nil) hidden=\(hidden) bounds=\(indicator.bounds.size) animating=\(indicator.isAnimating)")
      }
    }

    waitFor("progress fixture") { indicators().count == 4 }
    inspect("mounted")
    weak var original = indicators().first { $0.accessibilityLabel == "Uploading documents" }
    try activate("Overflow")
    inspect("overflowed")
    try activate("Overflow")
    inspect("inline-restored")
    try activate("Navigate")
    waitFor("destination") { button("Return") != nil }
    inspect("navigation-covered")
    try activate("Return")
    waitFor("presenter returned") { button("Return") == nil }
    inspect("navigation-returned")
    let search = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyAppBarSearch }.first)
    search.setActive(true)
    settle(2)
    inspect("search-open")
    search.setActive(false)
    settle(2)
    inspect("search-closed")
    XCTAssertTrue(indicators().contains { $0 === original })
    try activate("Remove / insert")
    waitFor("removed progress released") { original == nil }
    inspect("removed")
    try activate("Remove / insert")
    waitFor("replacement progress") { indicators().count == 4 }
    inspect("reinserted")
  }

}

import Flutter
import UIKit
import XCTest
import ObjectiveC.runtime
@testable import Runner

private var sFlexEventNodeId: UInt64 = 0
private var sFlexEventType: String = ""
private var sFlexEventCount: Int = 0
private var sFlexEventRecords: [(UInt64, String)] = []
private var sTextInputNodeId: UInt64 = 0
private var sTextInputEventType: String = ""
private var sTextInputPayload = Data()
private var sTextInputEventTypes: [String] = []
private var sRetirementEvent: ((String, Data) -> Void)?
private var sForwardingRuntimeEvent: NativelyEventDispatcher?
private var sRuntimeRetirementEvent: ((UInt64, String, Data) -> Void)?
private var sWithholdNextRuntimePublished = false
private var sWithheldRuntimePublished: (UInt64, Data)?

@MainActor
private final class SearchResultsLifecyclePage: UIViewController {
  var appeared: (() -> Void)?

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    appeared?()
  }
}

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

private func forwardingRuntimeRetirementEvent(
  nodeId: UInt64,
  eventTypePtr: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLen: UInt64
) {
  let name = eventTypePtr.map(String.init(cString:)) ?? ""
  let bytes = payload.map { Data(bytes: $0, count: Int(payloadLen)) } ?? Data()
  sRuntimeRetirementEvent?(
    nodeId,
    name,
    bytes
  )
  if sWithholdNextRuntimePublished && name == "publication" && bytes.count == 60 && bytes[2] == 2 {
    sWithholdNextRuntimePublished = false
    sWithheldRuntimePublished = (nodeId, bytes)
    return
  }
  sForwardingRuntimeEvent?(nodeId, eventTypePtr, payload, payloadLen)
}

private func retirementEventDispatcher(
  nodeId: UInt64,
  eventTypePtr: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLen: UInt64
) {
  sRetirementEvent?(
    eventTypePtr.map(String.init(cString:)) ?? "",
    payload.map { Data(bytes: $0, count: Int(payloadLen)) } ?? Data()
  )
}

@available(iOS 16.0, *)
private final class ImmediateEditMenuAnimator: NSObject, UIEditMenuInteractionAnimating {
  func addAnimations(_ animations: @escaping () -> Void) {
    animations()
  }

  func addCompletion(_ completion: @escaping () -> Void) {
    completion()
  }
}

private func flexEventDispatcher(
  nodeId: UInt64,
  eventTypePtr: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLen: UInt64
) {
  sFlexEventNodeId = nodeId
  if let ptr = eventTypePtr {
    sFlexEventType = String(cString: ptr)
  }
  sFlexEventRecords.append((nodeId, sFlexEventType))
  sFlexEventCount += 1
}

private var publicationRecoveryEvents: [(UInt8, UInt8)] = []
private var publicationRecoveryErrors: [Int32] = []
private var dropNextPublicationTerminal = false

private func publicationRecoveryDispatcher(
  nodeId: UInt64,
  eventTypePtr: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLen: UInt64
) {
  guard nodeId == 100 || nodeId == 200 || nodeId == 107,
        eventTypePtr.map({ String(cString: $0) }) == "publication",
        let payload, payloadLen == 60 else { return }
  if dropNextPublicationTerminal && (payload[2] == 3 || payload[2] == 4) {
    dropNextPublicationTerminal = false
    return
  }
  publicationRecoveryEvents.append((payload[2], payload[55]))
  let error = (0..<4).reduce(UInt32(0)) { $0 | UInt32(payload[56 + $1]) << ($1 * 8) }
  publicationRecoveryErrors.append(Int32(bitPattern: error))
}

private func textInputEventDispatcher(
  nodeId: UInt64,
  eventTypePtr: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLen: UInt64
) {
  sTextInputNodeId = nodeId
  sTextInputEventType = eventTypePtr.map(String.init(cString:)) ?? ""
  sTextInputEventTypes.append(sTextInputEventType)
  if let payload, payloadLen > 0 {
    sTextInputPayload = Data(bytes: payload, count: Int(payloadLen))
  } else {
    sTextInputPayload = Data()
  }
}

/// Test-only lifecycle observer; all content still comes from the running Dart app.
private final class SheetPreparationProbe: UIViewController {
  var prepare: (() -> Void)?
  var inspectFrame: (() -> Void)?
  var updateMetrics: (() -> Void)?
  var events: [String] = []
  var displayLink: CADisplayLink?
  var prepared = false
  var observedFrame = false

  func record(_ event: String) {
    events.append(event)
    let coordinator = transitionCoordinator
    print("NAVIGATION_BOUNDARY \(event) bounds=\(view.bounds) safe=\(view.safeAreaInsets) window=\(String(describing: view.window?.bounds)) container=\(String(describing: presentationController?.containerView?.bounds)) animated=\(String(describing: coordinator?.isAnimated)) interactive=\(String(describing: coordinator?.isInteractive)) progress=\(String(describing: coordinator?.percentComplete)) commits=\(phase4CommitCount)")
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    record("willAppear")
    displayLink = CADisplayLink(target: self, selector: #selector(frame))
    displayLink?.add(to: .main, forMode: .common)
  }

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    record("isAppearing-enter")
    prepare?()
    prepared = true
    record("isAppearing-return")
  }

  override func viewWillLayoutSubviews() {
    super.viewWillLayoutSubviews()
    record("willLayout")
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    record("didLayout")
    if prepared { updateMetrics?() }
  }

  override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    if prepared { updateMetrics?() }
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    record("didAppear")
  }

  @objc private func frame() {
    guard prepared, !observedFrame, view.layer.presentation() != nil else { return }
    observedFrame = true
    record("first-display-link-with-presentation-layer")
    inspectFrame?()
    displayLink?.invalidate()
    displayLink = nil
  }
}

private final class StagedAppearanceProbe: UIViewController {
  var appeared = false

  override func viewIsAppearing(_ animated: Bool) {
    super.viewIsAppearing(animated)
    appeared = true
  }
}

private var sThemeRotationCompletions = 0

// Test-only callback observation; no geometry or scheduling is written here.
private final class ThemeRotationProbeController: NativelyViewController {
  override func viewWillTransition(to size: CGSize,
    with coordinator: UIViewControllerTransitionCoordinator) {
    print("ROTATION_CALLBACK \(CACurrentMediaTime()) will size=\(size) bounds=\(view.bounds) safe=\(view.safeAreaInsets) duration=\(coordinator.transitionDuration)")
    print("ROTATION_OWNER presentation=\(NativelyIosHost.shared.presentationController === self) root=\(NativelyIosHost.shared.rootView === self.view)")
    super.viewWillTransition(to: size, with: coordinator)
    coordinator.animate(alongsideTransition: { _ in
      print("ROTATION_CALLBACK \(CACurrentMediaTime()) alongside bounds=\(self.view.bounds) safe=\(self.view.safeAreaInsets)")
    }, completion: { _ in
      sThemeRotationCompletions += 1
      print("ROTATION_CALLBACK \(CACurrentMediaTime()) complete bounds=\(self.view.bounds)")
    })
  }

  override func viewDidLayoutSubviews() {
    print("ROTATION_CALLBACK \(CACurrentMediaTime()) layout bounds=\(view.bounds) safe=\(view.safeAreaInsets)")
    super.viewDidLayoutSubviews()
  }
}

/// Records actual setters on one live button; restored when the scoped test ends.
@MainActor
private final class ButtonWriteObserver {
  weak var target: UIButton?
  var writes: [String] = []
  private var originals: [(Method, IMP)] = []

  func start() {
    let titleSelector = #selector(UIButton.setTitle(_:for:))
    let titleMethod = class_getInstanceMethod(UIButton.self, titleSelector)!
    let titleIMP = method_getImplementation(titleMethod)
    let titleOriginal = unsafeBitCast(titleIMP,
      to: (@convention(c) (UIButton, Selector, NSString?, UInt) -> Void).self)
    let titleBlock: @convention(block) (UIButton, NSString?, UInt) -> Void = { [weak self] button, value, state in
      if self?.target === button { self?.writes.append("title:\(state):\(value ?? "nil")") }
      titleOriginal(button, titleSelector, value, state)
    }
    originals.append((titleMethod, titleIMP))
    method_setImplementation(titleMethod, imp_implementationWithBlock(titleBlock))

    let colorSelector = #selector(UIButton.setTitleColor(_:for:))
    let colorMethod = class_getInstanceMethod(UIButton.self, colorSelector)!
    let colorIMP = method_getImplementation(colorMethod)
    let colorOriginal = unsafeBitCast(colorIMP,
      to: (@convention(c) (UIButton, Selector, UIColor?, UInt) -> Void).self)
    let colorBlock: @convention(block) (UIButton, UIColor?, UInt) -> Void = { [weak self] button, value, state in
      if self?.target === button { self?.writes.append("color:\(state):\(String(describing: value))") }
      colorOriginal(button, colorSelector, value, state)
    }
    originals.append((colorMethod, colorIMP))
    method_setImplementation(colorMethod, imp_implementationWithBlock(colorBlock))
  }

  func stop() {
    for (method, original) in originals {
      let replacement = method_setImplementation(method, original)
      imp_removeBlock(replacement)
    }
    originals.removeAll()
  }
}

@MainActor
private func paintLabel(_ view: UIView) -> UILabel? {
  if let paragraph = view as? NativelyParagraph {
    return paragraph.label
  }
  return view as? UILabel
}

@MainActor
private func textAllocation(_ label: UILabel) -> UIView {
  if let paragraph = label.superview as? NativelyParagraph {
    return paragraph
  }
  return label
}

// The Dart fixtures request the Material red 500 swatch.
private let materialRed = UIColor(red: 244 / 255, green: 67 / 255, blue: 54 / 255, alpha: 1)

final class RunnerTests: XCTestCase {
  // XCTest can start before UIKit activates the host. Only wait when a
  // test needs an active scene. UI drivers may activate their own observers.
  @MainActor
  private func requireActiveScene(file: StaticString = #filePath, line: UInt = #line) throws -> UIWindowScene {
    func current() -> UIWindowScene? {
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .first { $0.activationState == .foregroundActive }
    }

    if let scene = current() { return scene }

    let active = expectation(forNotification: UIScene.didActivateNotification, object: nil) {
      $0.object is UIWindowScene
    }
    wait(for: [active], timeout: 5)
    return try XCTUnwrap(current(), file: file, line: line)
  }

  @MainActor
  func testNavigationBarOptionsValidateAndClearPairedEnablement() {
    let rows = #"[[10,"Home","house",null],[20,"Other","star",null]]"#
    let legacy = "[0,\(rows)]"
    let configured = "[0,\(rows),{\"version\":1,\"enabled\":[false,true]}]"
    XCTAssertEqual(NativelyTabShellView.Configuration.decode(legacy)?.destinations.map(\.enabled),
                   [true, true])
    XCTAssertEqual(NativelyTabShellView.Configuration.decode(configured)?.destinations.map(\.enabled),
                   [false, true])
    let malformed = [
      #"{"version":2,"enabled":[true,true]}"#,
      #"{"version":true,"enabled":[true,true]}"#,
      #"{"version":1,"enabled":[1,true]}"#,
      #"{"version":1,"enabled":[true]}"#,
      #"{"version":1,"labels":"alwaysHide","enabled":[true,true]}"#,
    ]
    for options in malformed {
      XCTAssertNil(NativelyTabShellView.Configuration.decode("[0,\(rows),\(options)]"), options)
    }
  }

  @MainActor
  func testStandaloneBadgesKeepNativeItemAndSelection() throws {
    let rows = #"[["Home","house",null,true],["Other","star",null,true]]"#
    let bar = NativelyNavigationBarView(frame: .zero)
    var intents: [UInt8] = []
    bar.onIntent = { intents.append($0) }
    let initial = "[0,true,false,\(rows),{\"version\":1,\"badges\":[\"\",null]}]"
    bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(initial)))
    let item = try XCTUnwrap(bar.selectedItem)
    XCTAssertEqual(item.badgeValue, "")
    for badge in ["4", "04"] {
      let next = "[0,true,false,\(rows),{\"version\":1,\"badges\":[\"\(badge)\",null]}]"
      bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode(next)))
      XCTAssertTrue(bar.selectedItem === item)
      XCTAssertEqual(item.badgeValue, badge)
    }
    let invalid = "[0,true,false,\(rows),{\"version\":1,\"badges\":[4,null]}]"
    XCTAssertNil(NativelyNavigationBarView.Configuration.decode(invalid))
    bar.configure(try XCTUnwrap(NativelyNavigationBarView.Configuration.decode("[0,true,false,\(rows)]")))
    XCTAssertTrue(bar.selectedItem === item)
    XCTAssertNil(item.badgeValue)
    XCTAssertTrue(intents.isEmpty)
  }

  @MainActor
  func testCircularProgressLifecycleInspection() throws {
    try XCTSkipUnless(
      ProcessInfo.processInfo.environment["NATIVELY_PROGRESS_VM_LIFECYCLE"] == "1",
      "Opt-in progress acceptance requires circular_progress_main.dart; see maintained-hosted-tests.md."
    )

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
    try XCTSkipUnless(
      ProcessInfo.processInfo.environment["NATIVELY_PROGRESS_VISIBILITY"] == "1",
      "Opt-in progress acceptance requires circular_progress_main.dart; see maintained-hosted-tests.md."
    )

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

  @MainActor
  func testAppBarAvatarLifecycleInspection() throws {

    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-avatar-ios")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let observer = NativeSequenceFrameObserver()
    weak var originalRoot: UIView?
    weak var originalControl: UIBarButtonItem?
    var identities: [String] = []
    var phase = 0
    var failures = Set<String>()
    var records: [[String: Any]] = []
    func record(_ name: String) {
      print("AVATAR_VM \(name) roots=\(identities)")
      records.append(["phase": name, "identities": identities])
      try? JSONSerialization.data(withJSONObject: records, options: [.sortedKeys])
        .write(to: directory.appendingPathComponent("lifecycle.json"), options: .atomic)
    }
    observer.onFrame = {
      let page = host.pageNavigators.values.first?.controller.topViewController
      guard let item = page?.navigationItem else { return }
      // UIKit groups decorative leading content and trailing actions on iOS 16+.
      let leading: [UIBarButtonItem]
      let trailing: [UIBarButtonItem]
      if #available(iOS 16.0, *) {
        leading = item.leadingItemGroups.flatMap(\.barButtonItems)
        trailing = item.trailingItemGroups.flatMap(\.barButtonItems)
      } else {
        leading = item.leftBarButtonItems ?? []
        trailing = item.rightBarButtonItems ?? []
      }
      let current = trailing.first { $0.accessibilityLabel == "Open profile 0" }
      let avatar = leading.compactMap { ($0.customView as? NativelySubtreeSlot)?.content }.first
      if phase == 0, let root = avatar, let control = current {
        originalRoot = root
        originalControl = control
        identities = [String(describing: Unmanaged.passUnretained(root).toOpaque()),
          String(describing: Unmanaged.passUnretained(control).toOpaque())]
        phase = 1
        record("READY")
      } else if phase == 1, host.registry.values.contains(where: {
        ($0 as? UIButton)?.title(for: .normal) == "Updated content and callback"
      }) {
        if avatar !== originalRoot || current !== originalControl { failures.insert("reload identity") }
        phase = 2
        record("RELOAD_RETAINED")
      } else if phase == 2, let current, current !== originalControl, let avatar, avatar !== originalRoot {
        phase = 3
      } else if phase == 3, originalRoot == nil, originalControl == nil {
        phase = 4
        record("RESTART_RELEASED")
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(180)
    while Date() < deadline && phase != 4 {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertEqual(phase, 4, "actual VM-service reload/restart required")
    XCTAssertTrue(failures.isEmpty, String(describing: failures))
  }

  @MainActor
  func testAppBarCompositionInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-composition-ios")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let observer = NativeSequenceFrameObserver()
    var retained: UIBarButtonItem?
    var failures = Set<String>()
    var trace: [[String: Any]] = []
    var lastSignature = ""
    var counter = ""
    var transientFrames: [[String: Any]] = []
    var sizingSignature = ""
    var sizingChangedAt = Date()
    var settledSamples = 0
    var capturedTransitions = 0
    var needsSettledImage = false
    var titleHeight: CGFloat = -1
    var titleHeightChangedAt = Date()
    var settledTitleHeights: [CGFloat] = []
    var capturedTitleHeight = CGFloat.greatestFiniteMagnitude
    var titleFrameCount = 0
    func captureTransition(_ suffix: String, slot: UIView) {
      let image = UIGraphicsImageRenderer(bounds: slot.bounds).image { context in
        slot.layer.render(in: context.cgContext)
      }
      try? image.pngData()?.write(to: directory.appendingPathComponent(suffix + ".png"))
    }
    observer.onFrame = {
      counter = host.registry.values.compactMap { paintLabel($0)?.text }
        .first(where: { $0.hasPrefix("Composition activations ") }) ?? counter
      let slots = host.registry.compactMap { id, view -> (UInt64, UIView, NativelySubtreeSlot)? in
        guard let slot = view.superview as? NativelySubtreeSlot else { return nil }
        return (id, view, slot)
      }
      let navigation = host.pageNavigators.values.first?.controller
      let items = navigation?.topViewController?.navigationItem.rightBarButtonItems ?? []
      if let current = items.first(where: { $0.accessibilityLabel?.hasPrefix("Open inbox") == true }) {
        if let previous = retained, previous !== current { failures.insert("compatible item identity") }
        if current.customView != nil || current.image == nil { failures.insert("expected system image item") }
        retained = current
      }
      for item in items where item.accessibilityLabel?.hasPrefix("Inbox ") == true {
        if #available(iOS 16.0, *), item.menuRepresentation?.title != item.accessibilityLabel { failures.insert("missing overflow label") }
      }
      var frames: [[String: Any]] = []
      var frameViolations: [String] = []
      for (id, root, slot) in slots {
        guard slot.window != nil, root.bounds.width > 0 else { continue }
        if slot.button?.accessibilityLabel?.hasPrefix("Open inbox") == true && !slot.isHidden {
          func inspect(_ parent: UIView) {
            for child in parent.subviews {
              if !parent.bounds.insetBy(dx: -0.5, dy: -0.5).contains(child.frame) {
                frameViolations.append("\(child.frame) / \(parent.bounds)")
              }
              inspect(child)
            }
          }
          inspect(root)
        }
        frames.append(["id": id, "name": slot.button?.accessibilityLabel ?? "passive",
          "preferred": [slot.preferred.width, slot.preferred.height],
          "allocation": [root.bounds.width, root.bounds.height],
          "slot": [slot.bounds.width, slot.bounds.height],
          "enabled": slot.button?.isEnabled ?? true,
          "selected": slot.button?.isSelected ?? false,
          "root": String(describing: Unmanaged.passUnretained(root).toOpaque()),
          "control": slot.button.map { String(describing: Unmanaged.passUnretained($0).toOpaque()) } ?? "none"])
      }
      frames.sort { ($0["id"] as! UInt64) < ($1["id"] as! UInt64) }
      let sizing = String(describing: frames.map { [$0["id"]!, $0["preferred"]!, $0["allocation"]!] })
      if sizing != sizingSignature {
        sizingSignature = sizing
        sizingChangedAt = Date()
      }
      if !frameViolations.isEmpty {
        if capturedTransitions < 4, !needsSettledImage,
           let slot = slots.first(where: { $0.2.button?.accessibilityLabel?.hasPrefix("Open inbox") == true })?.2 {
          captureTransition("refit-\(capturedTransitions)-transient", slot: slot)
          needsSettledImage = true
        }
        transientFrames.append(["time": Date().timeIntervalSince1970,
          "sinceAllocationChange": Date().timeIntervalSince(sizingChangedAt),
          "violations": frameViolations, "frames": frames])
        if Date().timeIntervalSince(sizingChangedAt) > 0.5 {
          failures.insert("persistent overflow after native allocation settled: \(frameViolations)")
        }
      } else if Date().timeIntervalSince(sizingChangedAt) > 0.5 {
        settledSamples += 1
        if needsSettledImage,
           let slot = slots.first(where: { $0.2.button?.accessibilityLabel?.hasPrefix("Open inbox") == true })?.2 {
          captureTransition("refit-\(capturedTransitions)-settled", slot: slot)
          capturedTransitions += 1
          needsSettledImage = false
        }
      }
      let bar = navigation?.navigationBar
      // UIKit may draw cached title content while model UILabel ancestors have
      // zero alpha. Record that tree diagnostically; inspect captured pixels for
      // title visibility rather than treating model alpha as painted output.
      var titleLabels: [[String: Any]] = []
      func inspectTitle(_ view: UIView, visible: Bool) {
        let visible = visible && !view.isHidden && view.alpha > 0.01
        if let label = view as? UILabel, label.text == "Workspace" {
          var painted = label.convert(label.bounds, to: bar)
          var ancestor: UIView? = label
          while let current = ancestor, current !== bar {
            if current.clipsToBounds {
              painted = painted.intersection(current.convert(current.bounds, to: bar))
            }
            ancestor = current.superview
          }
          if let bar { painted = painted.intersection(bar.bounds) }
          let hasPixels = visible && !painted.isNull && painted.width > 1 && painted.height > 1
          titleLabels.append(["frame": NSCoder.string(for: label.convert(label.bounds, to: bar)),
            "visible": visible, "insideClip": hasPixels, "color": String(describing: label.textColor)])
        }
        for child in view.subviews { inspectTitle(child, visible: visible) }
      }
      if let bar { inspectTitle(bar, visible: true) }
      if let bar, bar.topItem?.title == "Workspace", bar.topItem?.largeTitleDisplayMode == .always {
        if bar.bounds.height != titleHeight {
          titleHeight = bar.bounds.height
          titleHeightChangedAt = Date()
        }
        if Date().timeIntervalSince(titleHeightChangedAt) > 0.5,
           !settledTitleHeights.contains(where: { abs($0 - bar.bounds.height) < 1 }) {
          settledTitleHeights.append(bar.bounds.height)
        }
        if !settledTitleHeights.isEmpty, titleFrameCount < 12,
           abs(capturedTitleHeight - bar.bounds.height) > 4, let window = bar.window {
          capturedTitleHeight = bar.bounds.height
          let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
          }
          try? image.pngData()?.write(to: directory.appendingPathComponent("title-transition-\(titleFrameCount).png"))
          titleFrameCount += 1
        }
      }
      let scrollFrames = host.registry.values.compactMap { $0 as? UIScrollView }.map { scroll in
        ["frame": NSCoder.string(for: scroll.convert(scroll.bounds, to: scroll.window)),
          "offset": scroll.contentOffset.y, "inset": scroll.adjustedContentInset.top,
          "contentSize": NSCoder.string(for: scroll.contentSize)] as [String: Any]
      }
      let title: [String: Any] = ["scrolls": scrollFrames, "text": bar?.topItem?.title ?? "nil",
        "labels": titleLabels,
        "attributes": String(describing: bar?.titleTextAttributes),
        "custom": bar?.topItem?.titleView != nil,
        "largeMode": bar?.topItem?.largeTitleDisplayMode.rawValue ?? -1,
        "prefersLarge": bar?.prefersLargeTitles ?? false,
        "barHeight": bar?.bounds.height ?? 0]
      let signature = counter + String(data: (try? JSONSerialization.data(withJSONObject: title, options: [.sortedKeys])) ?? Data(), encoding: .utf8)! + String(data: (try? JSONSerialization.data(withJSONObject: frames, options: [.sortedKeys])) ?? Data(), encoding: .utf8)!
      if signature != lastSignature {
        lastSignature = signature
        trace.append(["counter": counter, "frames": frames, "title": title])
        try? JSONSerialization.data(withJSONObject: trace, options: [.sortedKeys])
          .write(to: directory.appendingPathComponent("geometry.json"), options: .atomic)
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(240)
    while Date() < deadline && counter != "Composition activations 42 · generation 1" {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    RunLoop.main.run(until: Date().addingTimeInterval(5))
    XCTAssertEqual(counter, "Composition activations 42 · generation 1")
    try JSONSerialization.data(withJSONObject: transientFrames, options: [.sortedKeys])
      .write(to: directory.appendingPathComponent("transient-frames.json"), options: .atomic)
    XCTAssertGreaterThan(settledSamples, 0)
    XCTAssertGreaterThan((settledTitleHeights.max() ?? 0) - (settledTitleHeights.min() ?? 0), 1,
      "real input must expose distinct settled expanded/collapsed native allocations: \(settledTitleHeights)")
    XCTAssertNotNil(retained)
    XCTAssertTrue(failures.isEmpty, String(describing: failures))
    print("COMPOSITION_APPLICATION_COMPLETE samples=\(trace.count) settled=\(settledSamples) transient=\(transientFrames.count) titleHeights=\(settledTitleHeights) failures=\(failures)")
  }

  @MainActor
  func testAppBarAvatarCompositionInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-avatar-ios")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let observer = NativeSequenceFrameObserver()
    var action: UIBarButtonItem?
    var removed = false
    var failures = Set<String>()
    var trace: [[String: Any]] = []
    var lastSignature = ""
    var counter = ""
    observer.onFrame = {
      counter = host.registry.values.compactMap { paintLabel($0)?.text }
        .first(where: { $0.hasPrefix("Activations ") }) ?? counter
      let slots = host.registry.compactMap { id, view -> (UInt64, UIView, NativelySubtreeSlot)? in
        guard let slot = view.superview as? NativelySubtreeSlot else { return nil }
        return (id, view, slot)
      }
      let page = host.pageNavigators.values.first?.controller.topViewController
      let items = page?.navigationItem.rightBarButtonItems ?? []
      if let current = items.first(where: { $0.accessibilityLabel?.hasPrefix("Open profile") == true }) {
        if let action, !removed && action !== current { failures.insert("compatible action identity") }
        if current.customView != nil || current.image == nil { failures.insert("expected system profile item") }
        action = current
      } else if action != nil && page?.navigationItem.leftBarButtonItem == nil && items.isEmpty {
        removed = true
      }
      var frames: [[String: Any]] = []
      for (id, root, slot) in slots {
        guard slot.window != nil, root.bounds.width > 0 else { continue }
        if root.bounds.width > slot.preferred.width + 0.34 || root.bounds.height > slot.preferred.height + 0.34 {
          failures.insert("allocation exceeds preferred")
        }
        if let button = slot.button, button.superview !== slot { failures.insert("button detached") }
        frames.append(["id": id, "name": slot.button?.accessibilityLabel ?? "passive",
          "preferred": [slot.preferred.width, slot.preferred.height],
          "allocation": [root.bounds.width, root.bounds.height],
          "slot": [slot.bounds.width, slot.bounds.height],
          "enabled": slot.button?.isEnabled ?? true,
          "itemEnabled": host.nativeItem(id)?.isEnabled ?? true,
          "root": String(describing: Unmanaged.passUnretained(root).toOpaque()),
          "control": slot.button.map { String(describing: Unmanaged.passUnretained($0).toOpaque()) } ?? "none"])
      }
      frames.sort { ($0["id"] as! UInt64) < ($1["id"] as! UInt64) }
      let signature = counter + String(data: (try? JSONSerialization.data(withJSONObject: frames, options: [.sortedKeys])) ?? Data(), encoding: .utf8)!
      if signature != lastSignature {
        lastSignature = signature
        trace.append(["counter": counter, "frames": frames])
        try? JSONSerialization.data(withJSONObject: trace, options: [.sortedKeys])
          .write(to: directory.appendingPathComponent("geometry.json"), options: .atomic)
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(240)
    while Date() < deadline && counter != "Activations 51 · generation 1" {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    RunLoop.main.run(until: Date().addingTimeInterval(3))
    XCTAssertEqual(counter, "Activations 51 · generation 1")
    XCTAssertNotNil(action)
    XCTAssertTrue(removed)
    XCTAssertTrue(failures.isEmpty, String(describing: failures))
    print("AVATAR_APPLICATION_COMPLETE samples=\(trace.count) failures=\(failures)")
  }

  @MainActor
  func testManagedAppBarPublicInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-ios-managed-appbar-20261013")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let observer = NativeSequenceFrameObserver()
    var root: UIViewController?
    var originalBar: UINavigationBar?
    var originalItems: [String: UIBarButtonItem] = [:]
    var observed = Set<String>()
    var captures = Set<String>()
    var heldFrames = 0
    var identityFailures = 0
    var finalCounter = ""
    var trace: [[String: Any]] = []
    var interactiveTransition: UIViewControllerTransitionCoordinator?
    var gestureTrace = Set<String>()

    func capture(_ name: String, window: UIWindow) {
      guard captures.insert(name).inserted else { return }
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      try? image.pngData()?.write(to: directory.appendingPathComponent("public-\(name).png"))
    }
    func highlighted(_ view: UIView) -> Bool {
      if let control = view as? UIControl, control.isHighlighted { return true }
      return view.subviews.contains(where: highlighted)
    }

    observer.onFrame = {
      let labels = host.registry.values.compactMap { paintLabel($0) }
      guard let heading = labels.first(where: { $0.text == "IconButton and AppBar" }) else { return }
      textAllocation(heading).accessibilityIdentifier = "managed-appbar-inspection"
      if root == nil {
        var responder: UIResponder? = heading
        while responder != nil && !(responder is UIViewController) { responder = responder?.next }
        root = responder as? UIViewController
      }
      guard let root, let navigation = root.navigationController,
            let window = navigation.view.window else { return }
      let bar = navigation.navigationBar
      if originalBar == nil { originalBar = bar }
      if bar !== originalBar { identityFailures += 1 }
      for item in root.navigationItem.rightBarButtonItems ?? [] {
        let name = item.accessibilityLabel ?? ""
        if let original = originalItems[name], original !== item { identityFailures += 1 }
        originalItems[name] = item
        if item.customView != nil { identityFailures += 1 }
      }
      let order = root.navigationItem.rightBarButtonItems?.map { $0.accessibilityLabel ?? "" } ?? []
      if order == ["Save action", "Back action", "Check action"] { observed.insert("reordered") }
      if originalItems.count == 3 && !order.contains("Back action") { observed.insert("removed") }
      if originalItems["Save action"]?.isEnabled == false { observed.insert("disabled") }
      if originalItems["Save action"]?.isSelected == true { observed.insert("selected") }
      if navigation.view.effectiveUserInterfaceLayoutDirection == .rightToLeft {
        observed.insert("rtl")
        capture("rtl", window: window)
      }
      if highlighted(bar), heldFrames < 18 {
        heldFrames += 1
        capture("item-contact-\(heldFrames)", window: window)
      }

      var ancestor = heading.superview
      while ancestor != nil && !(ancestor is UIScrollView) { ancestor = ancestor?.superview }
      if let scroll = ancestor as? UIScrollView, navigation.topViewController === root {
        // Approved primary-scroll integration (2026-10-13): the managed primary
        // scroll fills the route under the bar regardless of
        // extendBodyBehindAppBar; UIKit's automatic adjustment keeps resting
        // content below the bar.
        let viewport = scroll.convert(scroll.bounds, to: root.view)
        if viewport.minY <= 0 {
          observed.insert("extended")
          capture("extended", window: window)
        } else {
          identityFailures += 1
        }
        if scroll.contentInsetAdjustmentBehavior == .automatic,
           scroll.adjustedContentInset.top >= root.view.safeAreaInsets.top - 0.5 {
          observed.insert("adjusted")
        }
        if scroll.contentOffset.y > 40 {
          observed.insert("scrolled")
          capture("scrolled", window: window)
        }
        if let counter = labels.first(where: {
          $0.text?.hasPrefix("Taps:") == true && $0.isDescendant(of: root.view)
        }) { finalCounter = counter.text ?? "" }
      }
      let top = navigation.topViewController
      if top?.navigationItem.title == "Detail actions", #available(iOS 26.0, *) {
        let gestureState = "edge=\(String(describing: navigation.interactivePopGestureRecognizer?.isEnabled)) content=\(String(describing: navigation.interactiveContentPopGestureRecognizer?.isEnabled)) interactive=\(String(describing: navigation.transitionCoordinator?.isInteractive))"
        if gestureTrace.insert(gestureState).inserted {
          print("MANAGED_APPBAR_DETAIL \(gestureState)")
        }
      }
      if let coordinator = navigation.transitionCoordinator, coordinator.isInteractive,
         interactiveTransition == nil {
        interactiveTransition = coordinator
        observed.insert("interactive-back")
        coordinator.notifyWhenInteractionChanges { context in
          if context.isCancelled { observed.insert("cancelled-back") }
        }
      }
      if top !== root && top?.navigationItem.title == "Detail actions" {
        observed.insert("detail")
        if navigation.isNavigationBarHidden { identityFailures += 1 }
        capture("detail", window: window)
      }
      if top !== root && navigation.isNavigationBarHidden {
        observed.insert("no-chrome")
        capture("no-chrome", window: window)
      }
      if labels.contains(where: { $0.text == "Bare sheet" && $0.window != nil }) {
        observed.insert("sheet")
        capture("sheet", window: window)
      } else if observed.contains("sheet"), top === root {
        observed.insert("restored")
        capture("restored", window: window)
      }
      let state = observed.sorted().joined(separator: ",") + finalCounter
      if trace.last?["state"] as? String != state {
        trace.append(["state": state, "stackCount": navigation.viewControllers.count,
          "hidden": navigation.isNavigationBarHidden, "safeTop": root.view.safeAreaInsets.top,
          "barFrame": NSCoder.string(for: bar.frame), "identityFailures": identityFailures])
        try? JSONSerialization.data(withJSONObject: trace, options: [.sortedKeys])
          .write(to: directory.appendingPathComponent("public-progress.json"), options: [.atomic])
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(180)
    while Date() < deadline && !(observed.contains("restored") && finalCounter == "Taps: 4 / long: 0 / callback: 2") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertEqual(identityFailures, 0)
    XCTAssertGreaterThan(heldFrames, 1, "Inspect intermediate real system-item contact frames")
    XCTAssertTrue(observed.isSuperset(of: ["extended", "adjusted", "scrolled", "reordered",
      "disabled", "selected", "rtl", "detail", "interactive-back", "cancelled-back",
      "no-chrome", "sheet", "restored"]))
    XCTAssertEqual(finalCounter, "Taps: 4 / long: 0 / callback: 2")
    print("MANAGED_APPBAR_PUBLIC observed=\(observed.sorted()) heldFrames=\(heldFrames) failures=\(identityFailures)")

    // Keep the hosted app alive while the independent input test verifies its
    // final accessibility label and captures the completed public frame.
    RunLoop.main.run(until: Date().addingTimeInterval(10))
  }

  /// Runs the standalone leaf's Dart -> v6 measurement -> UIKit path.
  @MainActor
  func testStandaloneSymbolNaturalBounds() throws {
    func inkSize(_ size: CGSize, draw: (CGContext) -> Void) throws -> CGSize {
      let width = Int(ceil(size.width)), height = Int(ceil(size.height))
      let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.translateBy(x: 0, y: CGFloat(height))
      context.scaleBy(x: 1, y: -1)
      UIGraphicsPushContext(context)
      draw(context)
      UIGraphicsPopContext()
      let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
      var minX = width, minY = height, maxX = -1, maxY = -1
      for y in 0..<height {
        for x in 0..<width where bytes[(y * width + x) * 4 + 3] > 8 {
          minX = min(minX, x); maxX = max(maxX, x)
          minY = min(minY, y); maxY = max(maxY, y)
        }
      }
      XCTAssertGreaterThanOrEqual(maxX, 0, "The symbol must draw visible content")
      return CGSize(width: maxX - minX + 1, height: maxY - minY + 1)
    }

    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(15)
    while Date() < deadline && host.registry.values.filter({
      $0.accessibilityLabel?.hasPrefix("Natural symbol ") == true && $0.window != nil
    }).count != 3 {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    for pointSize in [16.0, 24.0, 48.0] {
      let label = try XCTUnwrap(host.registry.values.compactMap { paintLabel($0) }.first {
        $0.accessibilityLabel == "Natural symbol \(Int(pointSize))" && $0.window != nil
      })
      let reference = try XCTUnwrap(UIImage(systemName: "square.and.arrow.down",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)))
      XCTAssertEqual(label.bounds.width, reference.size.width, accuracy: 0.001)
      XCTAssertEqual(label.bounds.height, reference.size.height, accuracy: 0.001)
      let text = try XCTUnwrap(label.attributedText)
      let attachment = try XCTUnwrap(text.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment)
      XCTAssertTrue(attachment.image?.isSymbolImage == true)
      // UIKit normalises attachment bounds on readback. Compare rendered ink
      // to an independent native image rather than asserting that internal field.
      let drawn = try inkSize(label.bounds.size) { label.layer.render(in: $0) }
      let expected = try inkSize(reference.size) { _ in
        reference.withTintColor(.black).draw(at: .zero)
      }
      XCTAssertEqual(drawn.width, expected.width, accuracy: 2.01)
      XCTAssertEqual(drawn.height, expected.height, accuracy: 2.01)
      print("SYMBOL_NATURAL_BOUNDS pointSize=\(pointSize) frame=\(label.frame) image=\(reference.size)")
    }
  }

  @MainActor
  func testManagedAppBarInitialFrame() throws {
    let host = NativelyIosHost.shared
    // The first frame is staged until publication, so registry presence alone
    // is not the published frame: wait until the heading is in the window.
    let deadline = Date().addingTimeInterval(15)
    while Date() < deadline && !host.registry.values.contains(where: {
      paintLabel($0)?.text == "IconButton and AppBar" && $0.window != nil
    }) {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    print("MANAGED_INITIAL registry=\(host.registry.count) owners=\(host.pageNavigators.count) root=\(String(describing: host.rootView))")
    for owner in host.pageNavigators.values {
      print("MANAGED_INITIAL controller=\(owner.controller) routes=\(owner.controller.viewControllers) hidden=\(owner.controller.isNavigationBarHidden) roots=\(owner.ownedRoots)")
    }
    let heading = try XCTUnwrap(host.registry.values.compactMap { paintLabel($0) }
      .first { $0.text == "IconButton and AppBar" && $0.window != nil })
    var responder: UIResponder? = heading
    while responder != nil && !(responder is UIViewController) { responder = responder?.next }
    let route = try XCTUnwrap(responder as? UIViewController)
    let navigation = try XCTUnwrap(route.navigationController)
    XCTAssertFalse(navigation.isNavigationBarHidden)
    XCTAssertTrue(navigation.navigationBar.topItem === route.navigationItem)
    XCTAssertEqual(route.navigationItem.title, "Native actions")
    XCTAssertEqual(route.navigationItem.rightBarButtonItems?.count, 3)
    XCTAssertNil(route.navigationItem.standardAppearance)
    XCTAssertNil(route.navigationItem.scrollEdgeAppearance)
    XCTAssertTrue(navigation.navigationBar.titleTextAttributes?.isEmpty ?? true)
    XCTAssertGreaterThan(route.view.safeAreaInsets.top, 0)
    XCTAssertGreaterThanOrEqual(heading.convert(heading.bounds, to: route.view).minY,
      route.view.safeAreaInsets.top)
    if let window = heading.window {
      let captures = URL(fileURLWithPath: "/tmp/natively-ios-managed-appbar-20261013")
      try FileManager.default.createDirectory(at: captures, withIntermediateDirectories: true)
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
      }
      try image.pngData()?.write(to: captures.appendingPathComponent("first-app-frame.png"))
    }
    print("MANAGED_GEOMETRY route=\(route.view.bounds) safe=\(route.view.safeAreaInsets) bar=\(navigation.navigationBar.frame) heading=\(heading.convert(heading.bounds, to: route.view))")
  }


  /// Runs with `lib/managed_app_bar_body_acceptance.dart`. A non-scrolling body
  /// beneath a managed bar, direct or extracted, starts at the measured safe edge.
  /// An explicitly extended body starts at zero and still exposes the inset.
  @MainActor
  func testManagedAppBarPlainBodyInspection() throws {
    let observer = NativeSequenceFrameObserver()
    var safeLabel: UILabel?
    var satisfied = Set<Int>()
    var last: [Int: String] = [:]
    var identityFailures = 0
    var retainedWrapper = false

    observer.onFrame = {
      let labels = NativelyIosHost.shared.registry.values.compactMap { paintLabel($0) }
      guard let safe = labels.first(where: { $0.text == "Safe top" }),
        let bare = labels.first(where: { $0.text == "Bare top" }),
        let media = labels.first(where: { $0.text?.hasPrefix("Media top: ") == true }),
        let phaseLabel = labels.first(where: { $0.text?.hasPrefix("Phase: ") == true }),
        let wrapper = labels.first(where: { $0.text?.hasPrefix("Wrapper states: ") == true }),
        let phase = Int(phaseLabel.text!.split(separator: " ")[1]),
        let mediaTop = Double(media.text!.dropFirst("Media top: ".count))
      else { return }
      if safeLabel == nil { safeLabel = safe } else if safeLabel !== safe { identityFailures += 1 }

      var responder: UIResponder? = safe
      while responder != nil && !(responder is UIViewController) { responder = responder?.next }
      guard let route = responder as? UIViewController,
        let navigation = route.navigationController else { return }
      let safeTop = Double(route.view.safeAreaInsets.top)
      let allocation = textAllocation(safe)
      let contentFrame = allocation.convert(allocation.bounds, to: route.view)
      let contentTop = Double(contentFrame.minY)
      let contentLeft = Double(contentFrame.minX)
      let barBottom = Double(navigation.navigationBar.convert(navigation.navigationBar.bounds, to: route.view).maxY)
      let bareAllocation = textAllocation(bare)
      let bareTop = Double(bareAllocation.convert(bareAllocation.bounds, to: route.view).minY)
      let behind = phase == 1 || phase == 3
      last[phase] = "media=\(mediaTop) safe=\(safeTop) bare=\(bareTop) content=\(contentTop),\(contentLeft) bar=\(barBottom) \(phaseLabel.text!)"

      if phase == 4 && wrapper.text == "Wrapper states: 1" { retainedWrapper = true }
      if !navigation.isNavigationBarHidden,
        navigation.navigationBar.topItem === route.navigationItem,
        route.navigationItem.title == "Plain body",
        abs(safeTop - barBottom) <= 0.5,
        abs(mediaTop - (behind ? safeTop : 0)) <= 0.5,
        abs(bareTop - (behind ? 0 : safeTop)) <= 0.5,
        // The fixture pads its SafeArea content by 16 on every side.
        abs(contentTop - (safeTop + 16)) <= 0.5,
        abs(contentLeft - (Double(route.view.safeAreaInsets.left) + 16)) <= 0.5
      {
        satisfied.insert(phase)
      }
    }
    observer.start()
    defer { observer.stop() }

    let deadline = Date().addingTimeInterval(30)
    while Date() < deadline && !(satisfied.count == 5 && retainedWrapper) {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    for phase in last.keys.sorted() { print("MANAGED_PLAIN_BODY phase=\(phase) \(last[phase]!)") }
    print("MANAGED_PLAIN_BODY satisfied=\(satisfied.sorted()) retainedWrapper=\(retainedWrapper) identityFailures=\(identityFailures)")
    XCTAssertEqual(satisfied, [0, 1, 2, 3, 4], "Every direct/extracted, behind off/on configuration")
    XCTAssertTrue(retainedWrapper, "The extracted bar's wrapper State survives a compatible update")
    XCTAssertEqual(identityFailures, 0, "The body's native label is retained across bar changes")
    observer.stop()

    // One keyboard show and hide: the managed bar, the body and the editor keep
    // native identity, and the explicit SafeArea still starts at the bar.
    let label = try XCTUnwrap(safeLabel)
    var responder: UIResponder? = label
    while responder != nil && !(responder is UIViewController) { responder = responder?.next }
    let route = try XCTUnwrap(responder as? UIViewController)
    let navigation = try XCTUnwrap(route.navigationController)
    let bar = navigation.navigationBar
    let item = route.navigationItem
    let editor = try XCTUnwrap(NativelyIosHost.shared.registry.values.compactMap { $0 as? UITextField }
      .first { $0.placeholder == "Keyboard editor" || $0.attributedPlaceholder?.string == "Keyboard editor" })
    var keyboard = CGRect.zero
    let center = NotificationCenter.default
    let shown = center.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: .main) {
      keyboard = $0.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
    }
    let hidden = center.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
      keyboard = .zero
    }
    defer { center.removeObserver(shown); center.removeObserver(hidden) }

    func check(_ phase: String) {
      let content = label.convert(label.bounds, to: route.view).minY
      XCTAssertTrue(navigation.navigationBar === bar && bar.topItem === item && !navigation.isNavigationBarHidden, "\(phase): bar retained")
      XCTAssertTrue(safeLabel === label && label.window != nil, "\(phase): body label retained")
      XCTAssertTrue(NativelyIosHost.shared.registry.values.contains { $0 === editor }, "\(phase): editor retained")
      XCTAssertEqual(content, route.view.safeAreaInsets.top + 16, accuracy: 0.5, "\(phase): padded SafeArea content below the bar")
      print("MANAGED_PLAIN_BODY \(phase) keyboard=\(keyboard) content=\(content) safe=\(route.view.safeAreaInsets) firstResponder=\(editor.isFirstResponder)")
    }

    XCTAssertTrue(editor.becomeFirstResponder(), "UIKit accepts focus on the native editor")
    let showDeadline = Date().addingTimeInterval(10)
    while Date() < showDeadline && keyboard.height == 0 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    XCTAssertGreaterThan(keyboard.height, 0, "The software keyboard is shown")
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    check("keyboard-shown")

    XCTAssertTrue(editor.resignFirstResponder())
    let hideDeadline = Date().addingTimeInterval(10)
    while Date() < hideDeadline && keyboard.height > 0 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    XCTAssertEqual(keyboard.height, 0, "The software keyboard is hidden")
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    check("keyboard-hidden")
  }

  /// Runs with `lib/managed_app_bar_lifecycle_acceptance.dart`: route replacement,
  /// a nested Navigator with its own managed bar, its scoped retirement and its
  /// recreation, each checked against the actual UIKit controllers and items.
  @MainActor
  func testManagedAppBarLifecycleInspection() throws {
    let host = NativelyIosHost.shared
    let observer = NativeSequenceFrameObserver()
    var seen = Set<String>()
    var failures: [String] = []
    weak var routeA: UIViewController?
    weak var firstNested: UINavigationController?
    var outer: UINavigationController?
    var outerItemB: UINavigationItem?
    var recreated: UINavigationController?

    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }.first { $0.text == text && $0.window != nil }
    }
    func route(of view: UIView) -> UIViewController? {
      var responder: UIResponder? = view
      while responder != nil && !(responder is UIViewController) { responder = responder?.next }
      return responder as? UIViewController
    }
    func items(_ item: UINavigationItem?) -> [String] {
      item?.rightBarButtonItems?.map { $0.accessibilityLabel ?? "" } ?? []
    }
    func fail(_ message: String) { if !failures.contains(message) { failures.append(message) } }

    observer.onFrame = {
      if let page = label("Page A"), let a = route(of: page), let nav = a.navigationController {
        if outer == nil { outer = nav }
        if nav.navigationBar.topItem === a.navigationItem, a.navigationItem.title == "Route A",
          items(a.navigationItem) == ["A action"], !nav.isNavigationBarHidden
        {
          routeA = a
          seen.insert("a")
        }
      }

      if let stage = label("Route B stage: 0") ?? label("Route B stage: 1") ?? label("Route B stage: 2"),
        let b = route(of: stage), let nav = b.navigationController
      {
        if let outer, nav !== outer { fail("route replacement changed the root UINavigationController") }
        if let outerItemB, b.navigationItem !== outerItemB { fail("route B's navigationItem was replaced") }
        if nav.viewControllers.count == 1, nav.navigationBar.topItem === b.navigationItem,
          b.navigationItem.title == "Route B", items(b.navigationItem) == ["B action"]
        {
          outerItemB = b.navigationItem
          seen.insert("replaced")
          if seen.contains("a") && routeA == nil { seen.insert("a-released") }
        }
      }

      if let nestedPage = label("Nested page"), let page = route(of: nestedPage),
        let nested = page.navigationController, let outer, nested !== outer
      {
        let safeTop = page.view.safeAreaInsets.top
        let contentTop = nestedPage.convert(nestedPage.bounds, to: page.view).minY
        let barBottom = nested.navigationBar.convert(nested.navigationBar.bounds, to: page.view).maxY
        let configured = !nested.isNavigationBarHidden && nested.navigationBar.topItem === page.navigationItem
          && page.navigationItem.title == "Nested" && items(page.navigationItem) == ["Nested action"]
          && abs(contentTop - (safeTop + 16)) <= 0.5 && safeTop >= barBottom - 0.5
          && outer.navigationBar.topItem === outerItemB && outerItemB?.title == "Route B"
        if configured && label("Route B stage: 0") != nil {
          firstNested = nested
          seen.insert("nested")
          print("MANAGED_LIFECYCLE nested safe=\(safeTop) content=\(contentTop) bar=\(barBottom) owners=\(host.pageNavigators.count)")
        }
        if configured && label("Route B stage: 2") != nil && seen.contains("retired") {
          recreated = nested
          seen.insert("recreated")
        }
      }

      if label("Nested retired") != nil, seen.contains("nested") {
        if host.pageNavigators.count == 1 { seen.insert("retired") }
        if firstNested == nil { seen.insert("nested-released") }
        if outer?.navigationBar.topItem !== outerItemB { fail("retirement changed the outer bar's item") }
      }
    }
    observer.start()
    defer { observer.stop() }

    let required: Set<String> = ["a", "replaced", "a-released", "nested", "retired", "nested-released", "recreated"]
    let deadline = Date().addingTimeInterval(30)
    while Date() < deadline && !seen.isSuperset(of: required) {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    print("MANAGED_LIFECYCLE seen=\(seen.sorted()) owners=\(host.pageNavigators.count) failures=\(failures)")
    XCTAssertTrue(seen.isSuperset(of: required), "Observed \(seen.sorted())")
    XCTAssertTrue(failures.isEmpty, failures.joined(separator: "; "))
    XCTAssertNotNil(recreated)
  }

  /// Runs with `lib/icon_button_app_bar_demo.dart`. Dark appearance, a large
  /// content size and landscape arrive through public UIKit trait/geometry
  /// APIs; the managed bar, its items and the standalone profiles must keep
  /// native identity while UIKit re-resolves appearance, insets and fonts.
  @MainActor
  func testManagedAppBarEnvironmentInspection() throws {
    guard #available(iOS 17, *) else { throw XCTSkip("Trait overrides require iOS 17") }
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-appbar-acceptance-20261021")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let names = ["Standard icon", "Filled icon", "Tonal icon", "Outlined icon"]

    func wait(_ message: String, _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(15)
      while Date() < deadline && !condition() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
      XCTAssertTrue(condition(), message)
      RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    }
    func heading() -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }.first { $0.text == "IconButton and AppBar" && $0.window != nil }
    }
    func profiles() -> [UIButton] {
      names.compactMap { name in
        host.registry.values.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == name && $0.window != nil }
      }
    }

    wait("Public demo content") { heading() != nil && profiles().count == 4 }
    let label = try XCTUnwrap(heading())
    var responder: UIResponder? = label
    while responder != nil && !(responder is UIViewController) { responder = responder?.next }
    let route = try XCTUnwrap(responder as? UIViewController)
    let navigation = try XCTUnwrap(route.navigationController)
    let window = try XCTUnwrap(label.window)
    let scene = try XCTUnwrap(window.windowScene)
    let bar = navigation.navigationBar
    let item = route.navigationItem
    let items = item.rightBarButtonItems ?? []
    let buttons = profiles()
    var ancestor = label.superview
    while ancestor != nil && !(ancestor is UIScrollView) { ancestor = ancestor?.superview }
    let scroll = try XCTUnwrap(ancestor as? UIScrollView)
    let baseFont = label.font.pointSize
    XCTAssertEqual(items.count, 3)

    func retained(_ phase: String) {
      XCTAssertTrue(heading() === label, "\(phase): body label retained")
      XCTAssertTrue(route.navigationController === navigation && navigation.navigationBar === bar, "\(phase): bar retained")
      XCTAssertTrue(bar.topItem === item && !navigation.isNavigationBarHidden, "\(phase): navigationItem retained")
      XCTAssertEqual((item.rightBarButtonItems ?? []).map(ObjectIdentifier.init), items.map(ObjectIdentifier.init), "\(phase): bar items retained")
      XCTAssertEqual(profiles().map(ObjectIdentifier.init), buttons.map(ObjectIdentifier.init), "\(phase): profiles retained")
      let viewport = scroll.convert(scroll.bounds, to: route.view)
      XCTAssertLessThanOrEqual(viewport.minY, 0, "\(phase): primary scroll stays full-bleed")
      XCTAssertEqual(scroll.contentInsetAdjustmentBehavior, .automatic, "\(phase)")
      XCTAssertEqual(scroll.adjustedContentInset.top, route.view.safeAreaInsets.top, accuracy: 0.5, "\(phase): UIKit inset tracks the safe area")
      let barBottom = bar.convert(bar.bounds, to: route.view).maxY
      XCTAssertEqual(route.view.safeAreaInsets.top, barBottom, accuracy: 0.5, "\(phase): safe area ends at the bar")
      print("MANAGED_ENVIRONMENT \(phase) route=\(route.view.bounds.size) safe=\(route.view.safeAreaInsets.top) bar=\(barBottom) font=\(label.font.pointSize) style=\(bar.traitCollection.userInterfaceStyle.rawValue) text=\(label.textColor.resolvedColor(with: label.traitCollection))")
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
      }
      try? image.pngData()?.write(to: directory.appendingPathComponent("ios-\(phase).png"))
    }

    retained("baseline")
    // The same quantities the independent UIKit reference logs (MANAGED_REFERENCE).
    print("MANAGED_COMPARISON safe=\(route.view.safeAreaInsets) bar=\(bar.frame) scroll=\(scroll.frame) " +
      "observed=\(route.contentScrollView(for: .top) === scroll) adjusted=\(scroll.adjustedContentInset) " +
      "offset=\(scroll.contentOffset) behavior=\(scroll.contentInsetAdjustmentBehavior.rawValue) items=\(items.count) " +
      "standard=\(item.standardAppearance == nil ? "nil" : "set") scrollEdge=\(item.scrollEdgeAppearance == nil ? "nil" : "set")")

    window.overrideUserInterfaceStyle = .dark
    wait("Dark appearance reaches the bar") { bar.traitCollection.userInterfaceStyle == .dark }
    retained("dark")

    window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraLarge
    wait("Large content size rescales body text") { (heading()?.font.pointSize ?? 0) > baseFont + 4 }
    retained("large-text")

    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { error in
      XCTFail("Landscape rejected: \(error)")
    }
    wait("Landscape route") { route.view.bounds.width > route.view.bounds.height }
    retained("landscape")

    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { error in
      XCTFail("Portrait rejected: \(error)")
    }
    wait("Portrait route") { route.view.bounds.width < route.view.bounds.height }
    window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
    window.overrideUserInterfaceStyle = .unspecified
    wait("Default text size restored") { abs((heading()?.font.pointSize ?? 0) - baseFont) < 0.5 }
    retained("restored")
  }

  @MainActor
  func testIconButtonAppBarDirectionInspection() throws {
    let observer = NativeSequenceFrameObserver()
    var sawRTL = false
    // ADR-0038: the back action's live SF Symbol is the fixed variant for the
    // bar's direction, chosen in Dart; the item image is never mirrored.
    var symbols = Set<String>()
    var symbolMismatches = 0
    func shows(_ image: UIImage?, _ name: String) -> Bool {
      guard let image, image.isSymbolImage,
            let expected = UIImage(systemName: name,
              withConfiguration: UIImage.SymbolConfiguration(weight: .regular)),
            expected.size == image.size else { return false }
      func png(_ symbol: UIImage) -> Data? {
        UIGraphicsImageRenderer(size: symbol.size).image { _ in
          symbol.withTintColor(.black).draw(at: .zero)
        }.pngData()
      }
      return png(image) == png(expected)
    }
    observer.onFrame = {
      let host = NativelyIosHost.shared
      guard let heading = host.registry.values.compactMap({ paintLabel($0) })
        .first(where: { $0.text == "IconButton and AppBar" }) else { return }
      // The route's navigation controller owns managed chrome; the bar is not
      // a registry view. Use the same owner as the public-flow observer below.
      var responder: UIResponder? = heading
      while responder != nil && !(responder is UIViewController) { responder = responder?.next }
      guard let bar = (responder as? UIViewController)?.navigationController?.navigationBar,
            bar.topItem?.title == "Native actions" else { return }
      textAllocation(heading).accessibilityIdentifier = "stage3-inspection"
      let rtl = bar.semanticContentAttribute == .forceRightToLeft
      if let back = bar.topItem?.rightBarButtonItems?.first(where: { $0.accessibilityLabel == "Back action" }) {
        let expected = rtl ? "arrow.right" : "arrow.left"
        if shows(back.image, expected) { symbols.insert(expected) } else { symbolMismatches += 1 }
      }
      if !sawRTL && rtl {
        sawRTL = true
        print("STAGE3_RTL_NATIVE semantic=\(bar.semanticContentAttribute.rawValue) trait=\(bar.traitCollection.layoutDirection.rawValue) effective=\(bar.effectiveUserInterfaceLayoutDirection.rawValue)")
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(45)
    while Date() < deadline && !(sawRTL && symbols.count == 2) {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(sawRTL, "The public Directionality update reaches the retained native bar")
    print("STAGE3_RTL_SYMBOLS os=\(UIDevice.current.systemVersion) seen=\(symbols.sorted()) mismatches=\(symbolMismatches)")
    XCTAssertEqual(symbols, ["arrow.left", "arrow.right"], "The back action shows each direction's fixed symbol")
    XCTAssertEqual(symbolMismatches, 0, "No frame shows the other direction's symbol")
    RunLoop.main.run(until: Date().addingTimeInterval(10))
  }

  @MainActor
  func testIconButtonAppBarPublicInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-stage3-icon-appbar-20261013/public-ios")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let observer = NativeSequenceFrameObserver()
    var originalBar: UINavigationBar?
    var originalItems: [String: UIBarButtonItem] = [:]
    var originalButtons: [String: (UInt64, UIButton, UIView)] = [:]
    var pressed = Set<String>()
    var captures = Set<String>()
    var contacts: [String: (pressed: Bool, began: Date)] = [:]
    var itemHeld = false
    var trace: [[String: Any]] = []
    var reordered = false
    var removed = false
    var sheet = false
    var restored = false
    var disabled = false
    var selected = false
    var contactUpdate = false
    var lastCounter = ""
    var failures = 0
    let names = ["Standard icon", "Filled icon", "Tonal icon", "Outlined icon"]

    observer.onFrame = {
      let labels = host.registry.values.compactMap { paintLabel($0) }
      guard let heading = labels.first(where: { $0.text == "IconButton and AppBar" }) else { return }
      textAllocation(heading).accessibilityIdentifier = "stage3-inspection"
      // Controller-managed chrome (2026-10-13): the route's UINavigationController
      // owns the bar; it is not a Natively registry view.
      var responder: UIResponder? = heading
      while responder != nil && !(responder is UIViewController) { responder = responder?.next }
      guard let rootBar = (responder as? UIViewController)?.navigationController?.navigationBar,
            rootBar.topItem?.title == "Native actions" else { return }
      if originalBar == nil { originalBar = rootBar }
      if rootBar !== originalBar { failures += 1 }
      let items = rootBar.topItem?.rightBarButtonItems ?? []
      func highlighted(_ view: UIView) -> Bool {
        if let control = view as? UIControl, control.isHighlighted { return true }
        return view.subviews.contains(where: highlighted)
      }
      if highlighted(rootBar), !itemHeld, let window = rootBar.window {
        itemHeld = true
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
          window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        try? image.pngData()?.write(to: directory.appendingPathComponent("system-item-held.png"))
      }
      for item in items {
        let name = item.accessibilityLabel ?? ""
        if let original = originalItems[name] {
          if original !== item { failures += 1 }
        } else { originalItems[name] = item }
        if item.customView != nil { failures += 1 }
        XCTAssertNotNil(item.image)
      }
      // UIKit stores trailing items outside-in, independently of Dart reading order.
      let itemNames = items.map { $0.accessibilityLabel ?? "" }
      if itemNames == ["Save action", "Back action", "Check action"] { reordered = true }
      if originalItems.count == 3 && !itemNames.contains("Back action") { removed = true }
      if let save = originalItems["Save action"] {
        if !save.isEnabled { disabled = true }
        if save.isSelected { selected = true }
      }
      // A presented sheet has no navigation controller and is bar-less on iOS.
      let bareSheet = labels.contains { $0.text == "Bare sheet" && $0.window != nil }
      if bareSheet { sheet = true }
      if sheet && !bareSheet { restored = true }
      if let counter = labels.first(where: { $0.text?.hasPrefix("Taps:") == true && $0.window != nil }) {
        lastCounter = counter.text ?? ""
      }
      for name in names {
        guard let entry = host.registry.first(where: {
          ($0.value as? UIButton)?.accessibilityLabel == name && $0.value.window != nil
        }), let button = entry.value as? UIButton, let parent = button.superview else { continue }
        if let original = originalButtons[name], !sheet {
          if original.0 != entry.key || original.1 !== button || original.2 !== parent { failures += 1 }
        } else if !sheet { originalButtons[name] = (entry.key, button, parent) }
        XCTAssertEqual(button.buttonType, .system)
        XCTAssertTrue(button.accessibilityTraits.contains(.button))
        if #available(iOS 26, *) { XCTAssertNotNil(button.configuration) }
        if button.isHighlighted {
          pressed.insert(name)
          if name == "Standard icon" && button.configuration?.baseForegroundColor == materialRed {
            contactUpdate = true
          }
        }
        if contacts[name]?.pressed != button.isHighlighted {
          contacts[name] = (button.isHighlighted, Date())
        }
        // Sample sustained real contact after UIKit has had presentation frames,
        // rather than treating the first highlighted flag as visible feedback.
        if button.isHighlighted, let contact = contacts[name],
            Date().timeIntervalSince(contact.began) < 0.2 { continue }
        let captureKey = "\(name)-\(button.isHighlighted)-\(button.isEnabled)-\(lastCounter)"
        if captures.insert(captureKey).inserted, let window = button.window {
          let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
          }
          try? image.pngData()?.write(to: directory.appendingPathComponent("frame-\(captures.count).png"))
          trace.append(["capture": captures.count, "name": name, "pressed": button.isHighlighted,
            "counter": lastCounter, "items": itemNames,
            "object": String(describing: Unmanaged.passUnretained(button).toOpaque()),
            "frame": [button.frame.minX, button.frame.minY, button.frame.width, button.frame.height]])
          // Preserve observed frames even if the simulator interrupts the flow.
          try? JSONSerialization.data(withJSONObject: trace, options: [.sortedKeys])
            .write(to: directory.appendingPathComponent("progress.json"), options: [.atomic])
        }
      }
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(240)
    while Date() < deadline && !(restored && lastCounter == "Taps: 7 / long: 2 / callback: 2") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    // Keep the hosted application alive while the independent input driver
    // observes the final rendered counter and captures its completion frame.
    RunLoop.main.run(until: Date().addingTimeInterval(10))
    XCTAssertEqual(failures, 0, "UIKit items and compatible controls retain native identity")
    XCTAssertEqual(originalButtons.count, 4)
    XCTAssertEqual(pressed, Set(names), "Each real native profile receives genuine contact")
    XCTAssertTrue(reordered && removed && sheet && restored)
    XCTAssertTrue(disabled && selected && contactUpdate)
    XCTAssertTrue(itemHeld, "System-managed bar items receive genuine held input")
    XCTAssertEqual(lastCounter, "Taps: 7 / long: 2 / callback: 2")
    try JSONSerialization.data(withJSONObject: ["frames": trace, "identityFailures": failures,
      "reordered": reordered, "removed": removed, "sheet": sheet, "restored": restored,
      "disabled": disabled, "selected": selected, "contactUpdate": contactUpdate,
      "pressed": Array(pressed)], options: [.sortedKeys]).write(to: directory.appendingPathComponent("trace.json"))
    print("STAGE3_ICON_APPBAR_PUBLIC_INSPECTION_COMPLETE frames=\(trace.count) identityFailures=\(failures)")
  }

  @MainActor
  func testNativeTitleIconPublicInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-h4-native-title-20261012/public-ios")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    var retained: (UInt64, UIButton, UIView)?
    var phases = Set<String>()
    var frames: [[String: Any]] = []
    var captured = Set<String>()
    var minimumTitle: CGFloat = 1
    var minimumImage: CGFloat = 1
    var removed = false
    var restored = false
    var disabled = false
    var reenabled = false
    var contactUpdate = false
    var failures = 0
    var lastCounter = ""
    let observer = NativeSequenceFrameObserver()

    func strength(_ view: UIView, control: UIButton) -> CGFloat {
      var result: CGFloat = (view as? UILabel)?.textColor.cgColor.alpha ?? 1
      var current: UIView? = view
      while let value = current {
        result *= CGFloat(value.layer.presentation()?.opacity ?? value.layer.opacity)
        if value === control { break }
        current = value.superview
      }
      return result
    }

    observer.onFrame = {
      let labels = host.registry.values.compactMap { $0 as? UILabel }
      guard let heading = labels.first(where: { $0.text == "Native title and icon" }),
        let status = labels.first(where: { $0.text?.hasPrefix("Content: ") == true }),
        let counter = labels.first(where: { $0.text?.hasPrefix("Native content saves:") == true }) else { return }
      heading.accessibilityIdentifier = "native-content-inspection"
      lastCounter = counter.text ?? ""
      let button = host.registry.values.compactMap { $0 as? UIButton }.first {
        $0.accessibilityLabel == "Native content action"
      }
      guard let button else {
        if retained != nil { removed = true }
        return
      }
      if retained == nil, let entry = host.registry.first(where: { $0.value === button }),
        let parent = button.superview {
        retained = (entry.key, button, parent)
      }
      guard let initial = retained, let window = button.window else { return }
      if removed { restored = true }
      if !removed && (host.registry[initial.0] !== initial.1 || button !== initial.1 || button.superview !== initial.2) {
        failures += 1
      }
      if button.configuration != nil || button.backgroundColor != nil { failures += 1 }
      if !button.isEnabled { disabled = true }
      if disabled && button.isEnabled { reenabled = true }
      let phase = status.text ?? ""
      if button.isHighlighted && phase.contains("red") { contactUpdate = true }
      let titleStrength = button.titleLabel.map { strength($0, control: button) } ?? 1
      let imageStrength = button.imageView.map { strength($0, control: button) } ?? 1
      if button.isHighlighted {
        minimumTitle = min(minimumTitle, titleStrength)
        if button.image(for: .normal) != nil { minimumImage = min(minimumImage, imageStrength) }
      }
      if phases.insert(phase).inserted {
        XCTAssertTrue(button.accessibilityTraits.contains(.button))
        XCTAssertEqual(button.accessibilityLabel, "Native content action")
        XCTAssertEqual(button.titleLabel?.numberOfLines, 1)
        XCTAssertEqual(button.clipsToBounds, false)
        if phase.contains(" / icon / ") {
          // ADR-0038: the live SF Symbol configured at 24 points, in its own bounds.
          let symbol = UIImage(systemName: "square.and.arrow.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .regular))!
          XCTAssertEqual(button.image(for: .normal)?.isSymbolImage, true)
          XCTAssertEqual(button.image(for: .normal)?.size.width ?? 0, symbol.size.width, accuracy: 0.01)
          XCTAssertEqual(button.image(for: .normal)?.size.height ?? 0, symbol.size.height, accuracy: 0.01)
          button.layoutIfNeeded()
          if let image = button.imageView, let title = button.titleLabel {
            if phase.contains(" / rtl / ") {
              XCTAssertGreaterThanOrEqual(image.frame.minX, title.frame.maxX + 3)
            } else {
              XCTAssertGreaterThanOrEqual(title.frame.minX, image.frame.maxX + 3)
            }
          }
        } else {
          XCTAssertNil(button.image(for: .normal))
        }
        if phase.hasSuffix(" / rich") {
          let title = button.attributedTitle(for: .normal)
          XCTAssertNotNil(title)
          if let title, let range = title.string.range(of: "document") {
            let font = title.attribute(.font, at: NSRange(range, in: title.string).location, effectiveRange: nil) as? UIFont
            XCTAssertEqual(font?.pointSize ?? 0, 18, accuracy: 0.01)
            XCTAssertTrue(font?.fontDescriptor.symbolicTraits.contains(.traitBold) == true)
          }
        } else { XCTAssertNil(button.attributedTitle(for: .normal)) }
      }
      let key = "\(phase)-\(button.isHighlighted)-\(lastCounter)"
      if (titleStrength < 0.8 || !button.isHighlighted) && captured.insert(key).inserted {
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
          window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        try? image.pngData()?.write(to: directory.appendingPathComponent("frame-\(captured.count).png"))
      }
      frames.append(["phase": phase, "counter": lastCounter, "pressed": button.isHighlighted,
        "titleStrength": titleStrength, "imageStrength": imageStrength,
        "title": button.titleLabel?.text ?? "", "object": String(describing: Unmanaged.passUnretained(button).toOpaque()),
        "image": button.image(for: .normal) != nil,
        "frame": [button.frame.minX, button.frame.minY, button.frame.width, button.frame.height]])
    }
    observer.start()
    defer { observer.stop() }
    let deadline = Date().addingTimeInterval(220)
    while Date() < deadline && !(restored && lastCounter == "Native content saves: 5 / long: 2") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertEqual(failures, 0, "Compatible updates retain the native control, parent and default appearance")
    XCTAssertTrue(removed && restored)
    XCTAssertTrue(disabled && reenabled)
    XCTAssertTrue(contactUpdate)
    XCTAssertLessThan(minimumTitle, 0.8, "Actual public rich title visibly fades during genuine contact")
    XCTAssertLessThan(minimumImage, 0.8, "The live SF Symbol participates in native image feedback")
    XCTAssertEqual(lastCounter, "Native content saves: 5 / long: 2")
    try JSONSerialization.data(withJSONObject: ["frames": frames, "phases": Array(phases),
      "minimumTitle": minimumTitle, "minimumImage": minimumImage, "identityFailures": failures], options: [.sortedKeys])
      .write(to: directory.appendingPathComponent("trace.json"))
    print("NATIVE_TITLE_ICON_PUBLIC_RESULT phases=\(phases.count) frames=\(frames.count) title=\(minimumTitle) image=\(minimumImage) counter=\(lastCounter)")
    RunLoop.main.run(until: Date().addingTimeInterval(3))
  }

  @MainActor
  func testTextButtonCallbackUpdatesPublicInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-textbutton-updates-20261012/ios-public")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let writes = ButtonWriteObserver()
    writes.start()
    defer { writes.stop() }

    // Same content container and scroll recognizer as the real Dart button.
    let reference = UIButton(type: .system)
    reference.setTitle("Save", for: .normal)
    reference.titleLabel?.font = UIFont.systemFont(ofSize: 14)
    reference.accessibilityLabel = "Callback system reference"
    let referenceCounter = UILabel()
    referenceCounter.font = UIFont.systemFont(ofSize: 14)
    referenceCounter.text = "UIKit saves 0"
    var referenceSaves = 0
    var referenceUpdate: Timer?
    var referenceRed = false
    reference.addAction(UIAction { _ in
      referenceUpdate?.invalidate()
      referenceUpdate = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { _ in
        guard reference.isHighlighted else { return }
        referenceRed = true
        reference.setTitleColor(materialRed, for: .normal)
        reference.setTitleColor(materialRed, for: .disabled)
      }
    }, for: .touchDown)
    reference.addAction(UIAction { _ in
      referenceSaves += 1
      referenceCounter.text = "UIKit saves \(referenceSaves)"
    }, for: .touchUpInside)

    var target: UIButton?
    var id: UInt64?
    weak var parent: UIView?
    var frames: [[String: Any]] = []
    var phases = Set<String>()
    var captured = Set<String>()
    var heldUpdate = false
    var disabled = false
    var reenabled = false
    var minimum: [String: CGFloat] = [:]
    var invalidFrames = 0
    var counterWrites = 0
    var lastSaves = ""
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      let labels = host.registry.values.compactMap { $0 as? UILabel }
      guard let heading = labels.first(where: { $0.text == "TextButton examples" }),
        let counter = labels.first(where: { $0.text?.hasPrefix("Saved ") == true }),
        let rebuild = labels.first(where: { $0.text?.hasPrefix("Parent rebuilds:") == true }) else { return }
      if target == nil {
        target = host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == "Save" }
        guard let button = target, let container = button.superview else { return }
        id = host.registry.first { $0.value === button }?.key
        parent = container
        writes.target = button
        container.addSubview(reference)
        container.addSubview(referenceCounter)
        reference.frame = CGRect(x: button.frame.minX + 140, y: button.frame.minY,
          width: button.frame.width, height: button.frame.height)
        referenceCounter.frame = CGRect(x: counter.frame.minX + 140, y: counter.frame.minY,
          width: 160, height: counter.frame.height)
      }
      guard let button = target, let node = id, let window = button.window else { return }
      if host.registry[node] !== button || button.superview !== parent || button.isHidden || button.alpha != 1 {
        invalidFrames += 1
      }
      XCTAssertNil(button.configuration)
      XCTAssertNil(button.backgroundColor)
      let saves = counter.text ?? ""
      if saves != lastSaves {
        // Until label/style controls are exercised, callbacks must only update the sibling.
        if phases.isEmpty || (button.title(for: .normal) == "Save" && !phases.contains("Saved")) {
          counterWrites = writes.writes.count
        }
        lastSaves = saves
      }
      phases.insert(button.title(for: .normal) ?? "")
      if !button.isEnabled { disabled = true }
      if disabled && button.isEnabled { reenabled = true }
      if rebuild.text == "Parent rebuilds: 2" && button.isHighlighted { heldUpdate = true }

      var strengths: [String: CGFloat] = [:]
      for (role, control) in [("natively", button), ("system", reference)] {
        guard let label = control.titleLabel else { continue }
        let opacity = CGFloat(label.layer.presentation()?.opacity ?? label.layer.opacity)
        let strength = label.textColor.resolvedColor(with: label.traitCollection).cgColor.alpha * opacity
        strengths[role] = strength
        if control.isHighlighted { minimum[role] = min(minimum[role] ?? 1, strength) }
        let key = "\(role)-\(control.isHighlighted)-\(saves)-\(rebuild.text ?? "")"
        if (strength < 0.8 || (control.isHighlighted &&
          (rebuild.text == "Parent rebuilds: 2" || referenceRed))) && captured.insert(key).inserted {
          let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
          }
          try? image.pngData()?.write(to: directory.appendingPathComponent("contact-\(captured.count).png"))
        }
      }
      let sample: [String: Any] = ["saves": saves, "rebuild": rebuild.text ?? "",
        "title": button.title(for: .normal) ?? "", "rendered": button.titleLabel?.text ?? "",
        "pressed": button.isHighlighted, "systemPressed": reference.isHighlighted,
        "systemForegroundChanged": referenceRed,
        "strength": strengths, "writes": writes.writes.count,
        "id": node, "object": String(describing: Unmanaged.passUnretained(button).toOpaque()),
        "frame": [button.frame.minX, button.frame.minY, button.frame.width, button.frame.height]]
      frames.append(sample)
      heading.accessibilityIdentifier = "text-button-update-inspection"
      heading.accessibilityValue = String(data: (try? JSONSerialization.data(withJSONObject: sample)) ?? Data(), encoding: .utf8)
    }
    observer.start()
    defer {
      observer.stop()
      referenceUpdate?.invalidate()
      reference.removeFromSuperview()
      referenceCounter.removeFromSuperview()
    }
    let deadline = Date().addingTimeInterval(150)
    while Date() < deadline && !(reenabled && heldUpdate && referenceSaves == 4 && lastSaves == "Saved 8 times") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertEqual(invalidFrames, 0)
    XCTAssertTrue(heldUpdate)
    XCTAssertTrue(disabled && reenabled)
    XCTAssertEqual(referenceSaves, 4)
    XCTAssertEqual(lastSaves, "Saved 8 times")
    XCTAssertEqual(counterWrites, 0, "Sibling callbacks must not assign any native button title/colour")
    XCTAssertEqual(writes.writes.filter { $0.hasPrefix("title:") }.count, 4,
      "Only four deliberate label changes may assign the retained native title")
    for role in ["natively", "system"] {
      XCTAssertLessThan(try XCTUnwrap(minimum[role]), 0.8, "Actual native title fades under genuine contact")
    }
    XCTAssertEqual(try XCTUnwrap(minimum["natively"]), try XCTUnwrap(minimum["system"]), accuracy: 0.03)
    try JSONSerialization.data(withJSONObject: ["frames": frames, "writes": writes.writes], options: [.sortedKeys])
      .write(to: directory.appendingPathComponent("trace.json"))
    print("TEXT_BUTTON_CALLBACK_RESULT frames=\(frames.count) counterWrites=\(counterWrites) writes=\(writes.writes) minimum=\(minimum) heldUpdate=\(heldUpdate)")
    RunLoop.main.run(until: Date().addingTimeInterval(8))
  }

  @MainActor
  func testTextButtonImplicitOverlayPublicInspection() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/natively-text-button-overlay-20261012/public-corrected")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

    // Independent traditional UIKit control, beside the actual public Dart demo.
    let reference = UIButton(type: .system)
    reference.setTitle("Save changes", for: .normal)
    reference.accessibilityLabel = "Overlay system reference"
    reference.contentEdgeInsets = .init(top: 10, left: 16, bottom: 10, right: 16)

    var retained: [String: (UInt64, UIButton)] = [:]
    var held = Set<String>()
    var minimumStrength: [String: CGFloat] = [:]
    var contacts: [String: (pressed: Bool, changed: Date, captured: Bool)] = [:]
    var disabledSeen = false
    var reenabledSeen = false
    var scrollCancelled = false
    var complete = false
    var referenceFont: CGFloat = 0

    func sample(_ control: UIButton, role: String) {
      guard let label = control.titleLabel, let window = control.window else { return }
      var strength = label.textColor.resolvedColor(with: label.traitCollection).cgColor.alpha
      var view: UIView? = label
      while let current = view {
        strength *= CGFloat(current.layer.presentation()?.opacity ?? current.layer.opacity)
        if current === control { break }
        view = current.superview
      }
      minimumStrength[role] = min(minimumStrength[role] ?? 1, strength)
      if contacts[role]?.pressed != control.isHighlighted {
        contacts[role] = (control.isHighlighted, Date(), false)
      }
      guard let contact = contacts[role], !contact.captured,
        Date().timeIntervalSince(contact.changed) >= 0.16 else { return }
      contacts[role]?.captured = true
      let state = control.isHighlighted ? "held" : "released"
      if control.isHighlighted { held.insert(role) }
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      do {
        try image.pngData()?.write(to: directory.appendingPathComponent("\(role)-\(state).png"))
      } catch { XCTFail("Contact appearance capture: \(error)") }
      print("IMPLICIT_OVERLAY_CONTACT role=\(role) state=\(state) strength=\(strength) background=\(String(describing: control.backgroundColor))")
    }

    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      let labels = host.registry.values.compactMap { $0 as? UILabel }
      let buttons = host.registry.values.compactMap { $0 as? UIButton }
      guard let heading = labels.first(where: { $0.text == "TextButton examples" }),
        let styled = buttons.first(where: { $0.title(for: .normal) == "Save changes" }),
        let basic = buttons.first(where: { $0.title(for: .normal) == "Save" }),
        let window = styled.window else { return }

      for (name, control) in [("styled", styled), ("basic", basic)] {
        guard let id = host.registry.first(where: { $0.value === control })?.key else {
          XCTFail("Missing native identity for \(name)"); return
        }
        if let original = retained[name] {
          XCTAssertEqual(id, original.0)
          XCTAssertTrue(control === original.1, "Style and callback updates retain the native button")
        } else { retained[name] = (id, control) }
        XCTAssertNil(control.configuration)
        XCTAssertNil(control.backgroundColor, "Foreground-derived overlays must never fill UIKit buttons, including during contact")
      }
      if !basic.isEnabled { disabledSeen = true }
      if disabledSeen && basic.isEnabled { reenabledSeen = true }

      let font = styled.titleLabel?.font.pointSize ?? 0
      let red = font == 22
      if referenceFont != font {
        reference.titleLabel?.font = UIFont.systemFont(ofSize: red ? 22 : 18)
        reference.setTitleColor(red ? materialRed
          : UIColor(red: 103 / 255, green: 80 / 255, blue: 164 / 255, alpha: 1), for: .normal)
        referenceFont = font
      }
      let fit = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
      XCTAssertEqual(styled.bounds.width, fit.width, accuracy: 1)
      XCTAssertEqual(styled.bounds.height, fit.height, accuracy: 1)
      XCTAssertEqual(styled.titleColor(for: .normal), reference.titleColor(for: .normal))
      XCTAssertEqual(styled.contentEdgeInsets, reference.contentEdgeInsets)

      if reference.superview == nil { window.addSubview(reference) }
      let frame = styled.convert(styled.bounds, to: window)
      reference.frame = CGRect(x: window.bounds.maxX - fit.width - 24,
        y: frame.minY, width: fit.width, height: fit.height)
      reference.isHidden = !window.bounds.contains(reference.frame)
      sample(styled, role: red ? "styled-red" : "styled-purple")
      sample(reference, role: red ? "system-red" : "system-purple")
      sample(basic, role: "default")

      if let scroll = host.registry.values.compactMap({ $0 as? NativelyScrollView }).first,
        scroll.isDragging && !styled.isHighlighted && scroll.contentOffset.y > 10 {
        scrollCancelled = true
      }
      let status = labels.first(where: { $0.text?.hasPrefix("Taps:") == true })?.text ?? ""
      complete = status == "Taps: 0 / Long presses: 1"
      heading.accessibilityIdentifier = "text-button-overlay-inspection"
      heading.accessibilityValue = "ready font=\(font)"
    }
    observer.start()
    defer { observer.stop(); reference.removeFromSuperview() }
    let deadline = Date().addingTimeInterval(120)
    while Date() < deadline && !complete {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(complete, "The paired genuine-input driver must finish the public demo flow")
    XCTAssertTrue(disabledSeen && reenabledSeen)
    XCTAssertTrue(scrollCancelled, "Native scrolling must cancel the button contact")
    let roles: Set<String> = ["default", "styled-purple", "system-purple", "styled-red", "system-red"]
    XCTAssertTrue(held.isSuperset(of: roles), "Genuine held captures missing: \(roles.subtracting(held))")
    for role in roles {
      XCTAssertLessThan(try XCTUnwrap(minimumStrength[role]), 1,
        "The real rendered title must fade, not just set isHighlighted")
    }
    for color in ["purple", "red"] {
      XCTAssertEqual(try XCTUnwrap(minimumStrength["styled-" + color]),
        try XCTUnwrap(minimumStrength["system-" + color]), accuracy: 0.02)
    }
    print("IMPLICIT_OVERLAY_RESULT held=\(held) minimumStrength=\(minimumStrength) retained=\(retained.mapValues { $0.0 }) cancelled=\(scrollCancelled)")
    RunLoop.main.run(until: Date().addingTimeInterval(8))
  }

  @MainActor
  func testOrdinaryTextScaleMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(100)
    var retained: [UInt64: UILabel] = [:]
    var seen = 0
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      let labels = host.registry.values.compactMap { $0 as? UILabel }
      guard let heading = labels.first(where: { $0.text == "Styled native TextButton" }),
        let status = labels.first(where: { $0.text?.hasPrefix("Styled phase:") == true }),
        let input = labels.first(where: { $0.text?.hasPrefix("Input hover:") == true }),
        let window = heading.window else { return }
      let rows = [heading, status, input]
      let font = heading.font.pointSize
      let step = seen == 0 && font == 14 ? 0
        : seen == 1 && font == 21 ? 1
        : seen == 2 && font == 14 ? 2 : -1
      if step >= 0 {
        let expectedFont: CGFloat = step == 1 ? 21 : 14
        guard rows.allSatisfy({ $0.font.pointSize == expectedFont }),
          window.bounds.contains(heading.convert(heading.bounds, to: window)) else { return }
        var geometry: [[String: Any]] = []
        for label in rows {
          guard let id = host.registry.first(where: { $0.value === label })?.key else {
            XCTFail("Missing ordinary Text native identity"); return
          }
          if seen == 0 { retained[id] = label }
          XCTAssertTrue(retained[id] === label, "Compatible Text retains its native label")
          // Independent stock UILabel; do not call Natively measurement here.
          let reference = UILabel()
          reference.text = label.text
          reference.font = UIFont.systemFont(ofSize: step == 1 ? 21 : 14)
          reference.numberOfLines = 0
          let fit = reference.sizeThatFits(CGSize(width: label.bounds.width,
            height: .greatestFiniteMagnitude))
          XCTAssertEqual(label.font.pointSize, reference.font.pointSize)
          XCTAssertGreaterThanOrEqual(label.bounds.height + 0.01, fit.height)
          XCTAssertEqual(label.bounds.height, ceil(fit.height), accuracy: 1)
          geometry.append(["text": label.text ?? "", "font": font,
            "allocatedHeight": label.bounds.height, "nativeFitHeight": fit.height,
            "width": label.bounds.width, "y": label.frame.minY, "id": id])
        }
        XCTAssertEqual(status.frame.minY, heading.frame.maxY, accuracy: 0.01)
        XCTAssertEqual(input.frame.minY, status.frame.maxY, accuracy: 0.01)
        print("ORDINARY_TEXT_SCALE step=\(step) rows=\(geometry)")
        let directory = URL(fileURLWithPath: "/tmp/natively-text-scale-20261012")
        do {
          let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
          }
          try image.pngData()?.write(to: directory.appendingPathComponent("ios-scale-\(step).png"))
        } catch { XCTFail("Text scale capture: \(error)") }
        seen += 1
      }
      heading.accessibilityIdentifier = "text-scale-inspection"
      heading.accessibilityValue = "step=\(seen - 1)"
    }
    observer.start()
    defer { observer.stop() }
    while Date() < deadline && seen < 3 {
      RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
    XCTAssertEqual(seen, 3, "Actual public runtime scale 1.0 -> 1.5 -> 1.0")
    RunLoop.main.run(until: Date().addingTimeInterval(15))
  }

  @MainActor
  func testStyledTextButtonPublicMountedInspection() throws {
    try inspectStyledTextButtonPublicFlow(appearanceOnly: false)
  }

  /// Runs with `lib/label_button_variants_main.dart`.
  @MainActor
  func testLabelButtonVariantsMountedInspection() throws {
    let host = NativelyIosHost.shared
    let variants = ["Filled", "Tonal", "Outlined", "Elevated"]
    let labels = variants.flatMap { [$0, "\($0) icon"] }
    func mountedButtons() -> [UIButton] {
      let buttons = host.registry.values.compactMap { $0 as? UIButton }
      return labels.compactMap { label in
        buttons.first { $0.accessibilityLabel == label && $0.window != nil && $0.bounds.width > 0 }
      }
    }
    let deadline = Date().addingTimeInterval(20)
    while mountedButtons().count < labels.count && Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.03))
    }
    let buttons = mountedButtons()
    guard buttons.count == labels.count else {
      XCTFail("Expected all \(labels.count) public button controls, found \(buttons.count)")
      return
    }
    let references: [UIButton.Configuration] = [.filled(), .tinted(), .bordered(), .bordered()]

    for (index, button) in buttons.enumerated() {
      let variant = index / 2
      let configuration = try XCTUnwrap(button.configuration)
      let reference = references[variant]
      XCTAssertEqual(configuration.contentInsets, reference.contentInsets, labels[index])
      XCTAssertEqual(configuration.cornerStyle, reference.cornerStyle, labels[index])
      XCTAssertEqual(configuration.image == nil, index % 2 == 0, labels[index])
      XCTAssertEqual(configuration.background.strokeWidth, reference.background.strokeWidth)
      if #available(iOS 18.0, *), variant >= 2 {
        let actual = configuration.background.shadowProperties
        let stock = reference.background.shadowProperties
        XCTAssertEqual(actual.opacity, stock.opacity)
        XCTAssertEqual(actual.radius, stock.radius)
        XCTAssertEqual(actual.offset, stock.offset)
      }
    }
    XCTAssertEqual(buttons[5].configuration?.imagePlacement, .trailing)
  }

  @MainActor
  func testOutlinedLabelPressUsesStockBorderedForegroundWithAppTint() throws {
    let window = try XCTUnwrap(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows).first(where: \.isKeyWindow)
    )
    let green: UInt32 = 0xff00af5a

    func titleHue(_ button: UIButton) throws -> UIColor {
      let label = try XCTUnwrap(button.titleLabel)
      let attributedColor = label.attributedText.flatMap { title in
        title.length > 0 ? title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor : nil
      }
      let color = try XCTUnwrap(attributedColor ?? label.textColor)
      return color.resolvedColor(with: label.traitCollection).withAlphaComponent(1)
    }

    for withIcon in [false, true] {
      let image = withIcon
        ? try XCTUnwrap(UIImage(systemName: "apple.logo")).withRenderingMode(.alwaysTemplate)
        : nil
      var input = NativelyMeasurementHost.ButtonConfiguration(title: "Action")
      input.profile = 4
      input.nativeTheme = NativelyThemePalette(brightness: 1, accent: green, roles: nil, surface: nil)
      input.iconImage = image
      input.iconTag = withIcon ? 4 : 0
      let subject = NativelyMeasurementHost.makeConfiguredButton(input)

      var configuration = UIButton.Configuration.bordered()
      configuration.title = "Action"
      configuration.image = image
      let reference = UIButton(configuration: configuration)
      reference.tintColor = NativelyTextStyleResolver.resolveColor(green)
      reference.overrideUserInterfaceStyle = .light

      subject.frame = CGRect(x: 20, y: 150, width: 140, height: 50)
      reference.frame = subject.frame.offsetBy(dx: 150, dy: 0)
      window.addSubview(subject)
      window.addSubview(reference)
      defer {
        subject.removeFromSuperview()
        reference.removeFromSuperview()
      }

      for highlighted in [false, true, false] {
        subject.isHighlighted = highlighted
        reference.isHighlighted = highlighted
        RunLoop.main.run(until: Date().addingTimeInterval(0.18))
        XCTAssertEqual(try titleHue(subject), try titleHue(reference), "icon=\(withIcon), held=\(highlighted)")
      }
    }
  }

  @MainActor
  func testOutlinedLabelRespectsExplicitAppearanceAndNativeStateColors() throws {
    var input = NativelyMeasurementHost.ButtonConfiguration(title: "Action")
    input.profile = 4
    input.iosAppearance = 4 // explicit filled configuration
    input.iosNativeStyle = true
    input.background = .black
    input.foreground = .purple
    input.foregroundStates = ["Highlighted": .red, "Disabled": .gray]
    input.iconImage = try XCTUnwrap(UIImage(systemName: "apple.logo"))
    let button = NativelyMeasurementHost.makeConfiguredButton(input)
    let reference = UIButton.Configuration.filled()

    XCTAssertEqual(button.configuration?.contentInsets, reference.contentInsets)
    XCTAssertEqual(button.configuration?.baseBackgroundColor, .black)
    XCTAssertEqual(button.configuration?.baseForegroundColor, .purple)
    let savedImage = try XCTUnwrap(button.configuration?.image)

    button.isHighlighted = true
    button.configurationUpdateHandler?(button)
    XCTAssertEqual(button.configuration?.baseForegroundColor, .red)
    XCTAssertEqual(button.configuration?.image?.renderingMode, .alwaysOriginal)

    button.isEnabled = false
    button.configurationUpdateHandler?(button)
    XCTAssertEqual(button.configuration?.baseForegroundColor, .gray)

    button.isEnabled = true
    button.isHighlighted = false
    button.configurationUpdateHandler?(button)
    XCTAssertEqual(button.configuration?.baseForegroundColor, .purple)
    XCTAssertEqual(button.configuration?.image?.renderingMode, savedImage.renderingMode)
  }

  @MainActor
  func testRetainedLabelUsesNewStatePaletteOnNativeHighlight() throws {
    let window = try XCTUnwrap(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows).first(where: \.isKeyWindow)
    )
    var input = NativelyMeasurementHost.ButtonConfiguration(title: "Action")
    input.profile = 2
    input.nativeTheme = NativelyThemePalette(brightness: 1, accent: 0xff00af5a, roles: nil, surface: nil)
    let button = NativelyMeasurementHost.makeConfiguredButton(input)
    button.frame = CGRect(x: 20, y: 150, width: 130, height: 50)
    window.addSubview(button)
    defer { button.removeFromSuperview() }
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))

    input.iosAppearance = 1
    input.iosNativeStyle = true
    input.foreground = .purple
    input.foregroundStates = ["Highlighted": .red]
    let template = NativelyMeasurementHost.makeConfiguredButton(input)
    NativelyMeasurementHost.applyConfiguredButton(button, template: template, input: input)
    XCTAssertEqual(button.configuration?.baseForegroundColor, .purple)

    button.isHighlighted = true
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    XCTAssertEqual(button.configuration?.baseForegroundColor, .red)

    button.isHighlighted = false
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    XCTAssertEqual(button.configuration?.baseForegroundColor, .purple)
  }

  @MainActor
  func testStyledTextButtonAppearanceMountedInspection() throws {
    try inspectStyledTextButtonPublicFlow(appearanceOnly: true)
  }

  @MainActor
  private func inspectStyledTextButtonPublicFlow(appearanceOnly: Bool) throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(210)
    var target: UIButton?
    var id: UInt64?
    weak var parent: UIView?
    var seen = Set<String>()
    var heldUpdate = false
    var contactDisabled = false
    var appearanceComplete = false
    var font: CGFloat = 18
    var color = UIColor(red: 0, green: 122 / 255, blue: 1, alpha: 1)
    var removalGeometry: (scroll: NativelyScrollView, height: CGFloat,
      extent: CGFloat, finish: UIButton, id: UInt64, y: CGFloat)?
    // This independent default system button exists only in the mounted test.
    // The paired driver touches it and the actual Dart-created TextButton.
    let systemReference = UIButton(type: .system)
    systemReference.accessibilityLabel = "System fade reference"
    systemReference.setTitle("Save", for: .normal)
    systemReference.contentEdgeInsets = .init(top: 12, left: 20, bottom: 12, right: 20)
    let captureDirectory = URL(fileURLWithPath: "/tmp/natively-system-fade-20261012/public")
    try FileManager.default.createDirectory(at: captureDirectory, withIntermediateDirectories: true)
    var captures = 0
    var contacts: [String: (pressed: Bool, changed: Date, captured: Bool)] = [:]
    var minimumStrength: [String: CGFloat] = [:]
    var restingStrength: [String: CGFloat] = [:]

    func visibleTitleStrength(_ control: UIButton) -> CGFloat {
      guard let label = control.titleLabel else { return 1 }
      var result = label.textColor.resolvedColor(with: label.traitCollection).cgColor.alpha
      var view: UIView? = label
      while let current = view {
        result *= CGFloat(current.layer.presentation()?.opacity ?? current.layer.opacity)
        if current === control { break }
        view = current.superview
      }
      return result
    }

    func captureContact(_ control: UIButton, role: String, phase: String) {
      guard let window = control.window else { return }
      let strength = visibleTitleStrength(control)
      if control.isHighlighted {
        minimumStrength[role] = min(minimumStrength[role] ?? 1, strength)
      } else if contacts[role] == nil {
        restingStrength[role] = strength
      }
      if contacts[role]?.pressed != control.isHighlighted {
        contacts[role] = (control.isHighlighted, Date(), false)
      }
      guard let contact = contacts[role], !contact.captured,
        Date().timeIntervalSince(contact.changed) >= 0.15
      else { return }
      contacts[role]?.captured = true
      captures += 1
      let state = control.isHighlighted ? "held" : "released"
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      do {
        try image.pngData()?.write(
          to: captureDirectory.appendingPathComponent(
            "\(captures)-\(role)-\(phase)-\(state).png"))
      } catch { XCTFail("Native interaction capture failed: \(error)") }
      print(
        "SYSTEM_FADE_CAPTURE role=\(role) phase=\(phase) state=\(state) strength=\(strength) title=\(String(describing: control.titleLabel?.textColor))"
      )
    }

    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      guard
        let marker = host.registry.values.compactMap({ $0 as? UILabel }).first(where: {
          ($0.text ?? "").hasPrefix("Styled phase:")
        }), let status = marker.text
      else { return }
      let phase = String(status.dropFirst("Styled phase: ".count)).components(separatedBy: " / ")[0]
      if target == nil {
        target = host.registry.values.compactMap { $0 as? UIButton }.first {
          $0.accessibilityLabel == "Styled action"
        }
        guard let button = target else { return }
        id = host.registry.first { $0.value === button }?.key
        parent = button.superview
      }
      guard let button = target, let node = id else { return }
      let removed = phase == "removed" || phase == "complete"
      guard removed || button.titleLabel != nil else { return }
      // The status label can advance after publication has removed the control.
      // Freeze the old geometry once its actual native registration is gone.
      if !removed, host.registry[node] === button, button.superview === parent,
        let scroll = parent?.superview as? NativelyScrollView,
        let finish = host.registry.values.compactMap({ $0 as? UIButton }).first(where: {
          ($0.accessibilityLabel ?? $0.title(for: .normal)) == "Finish styled"
        }), let finishId = host.registry.first(where: { $0.value === finish })?.key
      {
        removalGeometry = (scroll, button.frame.height, scroll.contentSize.height,
          finish, finishId, finish.frame.minY)
      }
      if phase == "style" { font = 22 }
      if phase == "scale" { font = 33 }
      if phase == "held-update" { font = 27 }
      if phase == "child" { color = materialRed }
      if phase == "child-cleared" {
        color = UIColor(red: 0, green: 122 / 255, blue: 1, alpha: 1)
      }
      let disabled = phase == "disabled" || phase == "contact-disabled"
      let retained = removed ? host.registry[node] == nil : host.registry[node] === button
      if appearanceOnly, let window = button.window {
        if systemReference.superview == nil { window.addSubview(systemReference) }
        let frame = button.convert(button.bounds, to: window)
        systemReference.frame = CGRect(
          x: frame.minX - frame.width - 12,
          y: frame.minY, width: frame.width, height: frame.height)
        systemReference.isHidden = !window.bounds.contains(systemReference.frame)
        if !seen.contains(phase) {
          systemReference.titleLabel?.font = UIFont.systemFont(ofSize: font)
          systemReference.setTitleColor(phase == "ready" ? nil : color, for: .normal)
          systemReference.setTitleColor(
            disabled ? UIColor(red: 142 / 255, green: 142 / 255, blue: 147 / 255, alpha: 1) : color,
            for: .disabled)
        }
        // A phase can recur after disable-during-contact. Restore the reference
        // on the actual enabled transition, including previously seen phases.
        if systemReference.isEnabled == disabled { systemReference.isEnabled = !disabled }
        captureContact(button, role: "natively", phase: phase)
        captureContact(systemReference, role: "system", phase: phase)
        if let natural = host.registry.values.compactMap({ $0 as? UIButton }).first(where: {
          $0.accessibilityLabel == "Natural Row"
        }) {
          captureContact(natural, role: "default-natively", phase: phase)
        }
      }
      // Compare driver geometry with live UIKit geometry, rather than assuming
      // an accessibility target remains current after native scrolling.
      var targets: [String: Any] = [:]
      for control in host.registry.values.compactMap({ $0 as? UIButton }) {
        guard let label = control.accessibilityLabel ?? control.title(for: .normal),
          let window = control.window
        else { continue }
        let frame = control.convert(control.bounds, to: window)
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let hit = window.hitTest(center, with: nil)

        // Bound JSON observation precision to a millionth of a point. UIKit's
        // coordinate conversion can put an exact viewport edge a few floating
        // point ulps outside it; the driver still checks the complete rectangle
        // and the hit test above uses the unrounded, live native point.
        let observed = [frame.minX, frame.minY, frame.width, frame.height].map {
          ($0 * 1_000_000).rounded() / 1_000_000
        }
        targets[label] = [
          "x": observed[0], "y": observed[1],
          "width": observed[2], "height": observed[3],
          "uncovered": hit === control || hit?.isDescendant(of: control) == true,
        ]
      }
      let sample: [String: Any] = [
        "phase": phase, "status": status, "retained": retained,
        "pressed": button.isHighlighted, "enabled": button.isEnabled,
        "font": button.titleLabel?.font.pointSize ?? 0, "heldUpdate": heldUpdate,
        "focus": button.isFocused, "firstResponder": button.isFirstResponder,
        "targets": targets,
      ]
      marker.accessibilityIdentifier = "styled-inspection"
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        marker.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
      if appearanceOnly && contactDisabled && phase == "both" {
        appearanceComplete = true
      }
      guard seen.insert(phase).inserted else { return }
      XCTAssertTrue(retained)
      if !removed {
        XCTAssertTrue(button.superview === parent)
        XCTAssertEqual(button.titleLabel!.font.pointSize, font, accuracy: 0.02)
        XCTAssertEqual(button.isEnabled, !disabled)
        XCTAssertFalse(button.isFirstResponder, "Button focus does not request editor/IME ownership")
        // UIKit initializes these getters when its accessibility service first
        // queries the app. The driver verifies the initial Button AX snapshot;
        // subsequent phases independently inspect the retained native role.
        if phase != "ready" {
          XCTAssertTrue(button.isAccessibilityElement)
          XCTAssertTrue(button.accessibilityTraits.contains(.button))
          XCTAssertEqual(button.accessibilityTraits.contains(.notEnabled), disabled)
        }
        XCTAssertEqual(
          host.registry.values.compactMap { $0 as? UIButton }.filter {
            $0.accessibilityLabel == "Styled action"
          }.count, 1)
        XCTAssertFalse(
          host.registry.values.compactMap { $0 as? UILabel }.contains { $0.text == "Save" })
        let reference = UIButton(type: .system)
        reference.setTitle("Save", for: .normal)
        reference.titleLabel?.font = UIFont.systemFont(ofSize: font)
        reference.contentEdgeInsets = .init(top: 12, left: 20, bottom: 12, right: 20)
        // Dart resolves the declared disabled foreground before native mapping.
        // The independent UIKit reference receives that same fixture value.
        let foreground =
          disabled
          ? UIColor(red: 142 / 255, green: 142 / 255, blue: 147 / 255, alpha: 1) : color
        reference.setTitleColor(foreground, for: .normal)
        reference.setTitleColor(foreground, for: .disabled)
        reference.isEnabled = !disabled
        reference.isHighlighted = button.isHighlighted
        let fit = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        reference.frame = button.bounds
        reference.layoutIfNeeded()
        XCTAssertNil(
          button.configuration, "Traditional system feedback requires the default profile")
        XCTAssertEqual(button.titleColor(for: .normal), foreground)
        if appearanceOnly {
          XCTAssertNil(button.backgroundColor,
            "styleFrom foreground styling does not request a UIKit pressed fill")
        }
        if phase != "ready" {
          XCTAssertEqual(
            button.titleLabel?.textColor, reference.titleLabel?.textColor,
            "Live foreground agrees with the independent default system button")
        }
        XCTAssertEqual(button.bounds.width, fit.width, accuracy: 1)
        XCTAssertEqual(button.bounds.height, fit.height, accuracy: 1)
        if phase == "ready" {
          for name in ["Row", "Column", "Center", "Finite", "Scroll"] {
            let natural = host.registry.values.compactMap { $0 as? UIButton }.first {
              $0.accessibilityLabel == "Natural " + name
            }
            XCTAssertNotNil(natural, name)
            guard let control = natural else { continue }
            XCTAssertGreaterThan(control.bounds.width, 0)
            if appearanceOnly {
              XCTAssertNil(control.configuration, name)
              XCTAssertNil(control.backgroundColor, name)
              XCTAssertEqual(control.titleLabel?.text, "Save")
            }
            XCTAssertEqual(control.bounds.height, fit.height, accuracy: 1)
            if name != "Finite" { XCTAssertEqual(control.bounds.width, fit.width, accuracy: 1) }
          }
          let sized = host.registry.values.compactMap { $0 as? UIButton }.first {
            $0.accessibilityLabel == "Sized action"
          }
          XCTAssertEqual(sized?.bounds.height, 54)
        }
        if phase == "held-update" {
          XCTAssertTrue(
            button.isHighlighted, "UIKit contact remains live during the style transaction")
          heldUpdate = button.isHighlighted
        }
        if phase == "contact-disabled" {
          XCTAssertFalse(button.isHighlighted)
          contactDisabled = !button.isEnabled && !button.isHighlighted
        }
      } else {
        XCTAssertNil(button.superview)
        XCTAssertNil(button.configurationUpdateHandler)
        XCTAssertTrue(button.allTargets.isEmpty)
        if let baseline = removalGeometry {
          XCTAssertTrue(baseline.scroll.contentContainer === parent)
          XCTAssertTrue(host.registry[baseline.id] === baseline.finish)
          XCTAssertTrue(baseline.finish.superview === parent)
          XCTAssertEqual(baseline.finish.frame.minY, baseline.y - baseline.height, accuracy: 1)
          XCTAssertEqual(baseline.scroll.contentSize.height,
            baseline.extent - baseline.height, accuracy: 1)
        } else {
          XCTFail("Missing independently measured pre-removal scroll geometry")
        }
      }
      print("STYLED_BUTTON_NATIVE \(sample)")
    }
    observer.start()
    defer { observer.stop(); systemReference.removeFromSuperview() }
    print("STYLED_BUTTON_INSPECTION_READY")
    while Date() < deadline && !seen.contains("complete")
      && !(appearanceComplete && minimumStrength["system"] != nil
        && minimumStrength["default-natively"] != nil)
    {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    var required: Set<String> = [
      "ready", "tap", "long", "press-only", "long-only", "disabled",
      "both", "style", "child", "child-cleared", "scale", "armed", "held-update", "disable-armed",
      "contact-disabled",
    ]
    if !appearanceOnly { required.formUnion(["removed", "complete"]) }
    XCTAssertTrue(seen.isSuperset(of: required), "Observed \(seen)")
    XCTAssertTrue(heldUpdate)
    XCTAssertTrue(contactDisabled)
    if appearanceOnly {
      XCTAssertTrue(appearanceComplete)
      // Keep the mounted inspection available for the paired driver's final
      // real focus request and screen capture, without attempting removal.
      RunLoop.main.run(until: Date().addingTimeInterval(10))
      for role in ["system", "natively", "default-natively"] {
        let baseline = try XCTUnwrap(
          restingStrength[role], "Missing resting appearance for " + role)
        let held = try XCTUnwrap(
          minimumStrength[role], "Missing genuine held appearance for " + role)
        XCTAssertLessThan(
          held, baseline, "Visible title strength must decrease under genuine touch")
        print("SYSTEM_FADE_RESULT role=\(role) resting=\(baseline) heldMinimum=\(held)")
      }
      XCTAssertEqual(
        try XCTUnwrap(minimumStrength["natively"]),
        try XCTUnwrap(minimumStrength["system"]), accuracy: 0.02,
        "Observed native feedback agrees with independent system control; no fixed alpha expected")
    } else if seen.contains("complete") {
      // The paired driver still reveals and reads the completion label after
      // its real final tap. Keep this test's app alive for that observation;
      // this harness grace period does not establish publication readiness.
      RunLoop.main.run(until: Date().addingTimeInterval(10))
    }
  }

  @MainActor
  func testTextButtonPublicMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(180)
    var target: UIButton?
    var targetId: UInt64?
    var sibling: UILabel?
    var siblingId: UInt64?
    weak var originalParent: UIView?
    var samples: [[String: Any]] = []
    var phases = Set<String>()
    var fontSize: CGFloat = 14
    var dark = false

    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      guard let marker = host.registry.values.compactMap({ $0 as? UILabel }).first(where: {
        ($0.text ?? "").hasPrefix("TextButton phase:") }), let phaseText = marker.text else { return }
      let phase = String(phaseText.dropFirst("TextButton phase: ".count))
      if target == nil {
        target = host.registry.values.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == "Projected action" }
        guard let button = target else { return }
        targetId = host.registry.first { $0.value === button }?.key
        sibling = host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == "Old: 0 / New: 0" }
        siblingId = host.registry.first { $0.value === sibling }?.key
        originalParent = button.superview
      }
      guard let button = target, let id = targetId, let status = sibling,
        let statusId = siblingId else { return }
      if phase == "font" { fontSize = 26 }
      if phase == "scaled" { fontSize = 39 }
      if phase == "dark" { dark = true }
      let removed = phase == "removed" || phase == "complete"
      let enabled = phase != "disabled"
      let registered = !(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered)?.isEmpty ?? true)
      let retained = removed ? host.registry[id] == nil : host.registry[id] === button
      guard retained && host.registry[statusId] === status else { return }
      if !removed {
        guard button.titleLabel != nil,
          abs(button.titleLabel!.font.pointSize - fontSize) < 0.01,
          button.isEnabled == enabled, registered == enabled else { return }
        // UIKit exposes its native accessibility traits when the accessibility
        // session starts. Publish readiness after that same bounded observation,
        // then retain the full accessibility assertions for every checkpoint.
        guard button.isAccessibilityElement,
          button.accessibilityTraits.contains(.button) else { return }
      }
      let frame = button.convert(button.bounds, to: button.window)
      let sample: [String: Any] = ["phase": phase, "id": id,
        "retained": retained, "calls": status.text ?? "", "enabled": button.isEnabled,
        "title": button.title(for: .normal) ?? "",
        "fontPoints": button.titleLabel?.font.pointSize ?? 0,
        "registered": registered, "dark": dark,
        "frame": [frame.minX, frame.minY, frame.width, frame.height],
        "accessibleButton": button.isAccessibilityElement && button.accessibilityTraits.contains(.button)]
      marker.accessibilityIdentifier = "text-button-inspection"
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        marker.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
      if phases.insert(phase).inserted {
        XCTAssertTrue(retained)
        XCTAssertTrue(host.registry[statusId] === status)
        if !removed {
          XCTAssertTrue(button.superview === originalParent)
          XCTAssertEqual(button.isEnabled, enabled)
          XCTAssertEqual(button.accessibilityTraits.contains(.notEnabled), !enabled)
          XCTAssertEqual(button.accessibilityLabel, "Projected action")
          XCTAssertTrue(button.isAccessibilityElement)
          XCTAssertTrue(button.accessibilityTraits.contains(.button))
          XCTAssertEqual(host.registry.values.compactMap { $0 as? UIButton }.filter {
            $0.accessibilityLabel == "Projected action" }.count, 1)
          XCTAssertFalse(host.registry.values.compactMap { $0 as? UILabel }.contains {
            $0.text == "Save" || $0.text == "Saved" })
          XCTAssertEqual(button.overrideUserInterfaceStyle, dark ? .dark : .light)
          XCTAssertEqual(button.titleLabel!.font.pointSize, fontSize, accuracy: 0.01)
          XCTAssertEqual(button.titleLabel!.numberOfLines, 1)
          XCTAssertEqual(button.titleLabel!.lineBreakMode, .byTruncatingTail)
          // Independent public-native preferred fit for the currently allocated
          // title/font. Dart's loose parent caps it at 90 points high.
          let reference = UIButton(type: .system)
          reference.overrideUserInterfaceStyle = dark ? .dark : .light
          reference.setTitle(button.title(for: .normal), for: .normal)
          reference.titleLabel?.font = UIFont.systemFont(ofSize: fontSize)
          let preferred = reference.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
          XCTAssertEqual(button.bounds.width, preferred.width, accuracy: 1)
          XCTAssertEqual(button.bounds.height, min(90, preferred.height), accuracy: 1)
          if phase == "red" {
            XCTAssertTrue(button.titleLabel!.textColor.isEqual(materialRed))
          }
          if phase == "clear" {
            XCTAssertNil(button.configuration)
            XCTAssertFalse(button.titleLabel!.textColor.isEqual(materialRed))
          }
        } else {
          XCTAssertNil(button.superview)
          XCTAssertFalse(registered)
          XCTAssertNil(button.configurationUpdateHandler)
          XCTAssertEqual(host.triggerEvent(nodeId: id, eventType: "onPressed"), -1)
        }
        samples.append(sample)
        print("TEXT_BUTTON_NATIVE \(sample)")
      }
    }
    observer.start()
    defer { observer.stop() }
    print("TEXT_BUTTON_INSPECTION_READY")
    while Date() < deadline && !phases.contains("complete") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(phases.isSuperset(of: ["ready", "old-tap", "disabled", "reenabled",
      "new-tap-1", "renamed", "font", "red", "clear", "scaled", "dark", "covered",
      "restored", "new-tap-2", "removed", "complete"]), "Observed phases: \(phases)")
    let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys]),
      uniformTypeIdentifier: "public.json")
    attachment.name = "text-button-public-native"
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testButtonCompatibleUpdatesMountedInspection() throws {
    let host = NativelyIosHost.shared
    let observer = NativeSequenceFrameObserver()
    let deadline = Date().addingTimeInterval(150)
    var target: UIButton?
    var targetId: UInt64?
    weak var originalParent: UIView?
    var originalFrame = CGRect.zero
    var frames = 0
    var invalidFrames = 0
    var labelTransitions = 0
    var previousTitle = ""
    var heldUpdateObserved = false
    var highlightedFrames = 0
    var minimumTitleOpacity: Float = 1
    var phases = Set<String>()
    var samples: [[String: Any]] = []
    var captured = Set<String>()

    observer.onFrame = {
      guard let marker = host.registry.values.compactMap({ $0 as? UILabel }).first(where: {
        ($0.text ?? "").hasPrefix("Button phase:")
      }), let phaseText = marker.text else { return }
      let phase = String(phaseText.dropFirst("Button phase: ".count))
      if target == nil {
        target = host.registry.values.compactMap { $0 as? UIButton }.first { $0.currentTitle == "Save" }
        guard let button = target else { return }
        targetId = host.registry.first { $0.value === button }?.key
        originalParent = button.superview
        originalFrame = button.frame
        previousTitle = "Save"
      }
      guard let button = target, let id = targetId else { return }
      frames += 1
      let title = button.title(for: .normal) ?? ""
      let retained = host.registry[id] === button && button.superview === originalParent
      let displayed = button.window != nil && !button.isHidden && button.alpha == 1 &&
        button.frame == originalFrame
      if !retained || !displayed { invalidFrames += 1 }
      if title != previousTitle {
        labelTransitions += 1
        previousTitle = title
      }
      let titleOpacity = button.titleLabel?.layer.presentation()?.opacity ??
        button.titleLabel?.layer.opacity ?? 1
      if button.isHighlighted {
        highlightedFrames += 1
        minimumTitleOpacity = min(minimumTitleOpacity, titleOpacity)
      }
      if phase == "held-update" && button.isHighlighted && title == "Saved" {
        heldUpdateObserved = true
      }
      let calls = host.registry.values.compactMap { $0 as? UILabel }.first {
        ($0.text ?? "").hasPrefix("Old:")
      }?.text ?? ""
      let sample: [String: Any] = [
        "phase": phase, "id": id, "object": String(describing: Unmanaged.passUnretained(button).toOpaque()),
        "label": title, "renderedLabel": button.titleLabel?.text ?? "",
        "retained": retained, "displayed": displayed, "calls": calls,
        "enabled": button.isEnabled, "highlighted": button.isHighlighted,
        "titleOpacity": titleOpacity, "labelTransitions": labelTransitions,
        "heldUpdateObserved": heldUpdateObserved,
        "frame": [button.frame.minX, button.frame.minY, button.frame.width, button.frame.height]
      ]
      marker.accessibilityIdentifier = "button-update-inspection"
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        marker.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
      let captureKey = "\(phase)-\(title)-\(button.isHighlighted)"
      if captured.insert(captureKey).inserted {
        phases.insert(phase)
        samples.append(sample)
        print("BUTTON_UPDATE_NATIVE \(sample)")
        if let window = button.window {
          let image = UIGraphicsImageRenderer(bounds: window.bounds).image { context in
            window.layer.render(in: context.cgContext)
          }
          let attachment = XCTAttachment(image: image)
          attachment.name = "button-update-" + captureKey
          attachment.lifetime = .keepAlways
          self.add(attachment)
        }
      }
    }
    observer.start()
    defer { observer.stop() }
    print("BUTTON_UPDATE_INSPECTION_READY")
    while Date() < deadline && !phases.contains("complete") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(phases.isSuperset(of: ["ready", "old-tap", "renamed", "callback-updated",
      "new-tap-1", "disabled", "reenabled", "restored", "held-update", "complete"]))
    XCTAssertGreaterThan(frames, 100)
    XCTAssertEqual(invalidFrames, 0, "Retained, attached native control on every displayed frame")
    XCTAssertEqual(labelTransitions, 9)
    XCTAssertTrue(heldUpdateObserved, "Label update preserves the genuine active UIKit press")
    XCTAssertGreaterThan(highlightedFrames, 10)
    XCTAssertLessThan(minimumTitleOpacity, 0.9, "Actual native feedback continues during contact")
    let attachment = XCTAttachment(
      data: try JSONSerialization.data(withJSONObject: [
        "samples": samples, "frames": frames, "invalidFrames": invalidFrames,
        "highlightedFrames": highlightedFrames, "minimumTitleOpacity": minimumTitleOpacity
      ], options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
    attachment.name = "button-compatible-updates-native"
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testButtonLabelDisabledMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(150)
    var target: UIButton?
    var targetId: UInt64?
    var sibling: UILabel?
    var siblingId: UInt64?
    var originalFrame = CGRect.zero
    weak var originalParent: UIView?
    var samples: [[String: Any]] = []
    var phases = Set<String>()

    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      guard let marker = host.registry.values.compactMap({ $0 as? UILabel }).first(where: {
        ($0.text ?? "").hasPrefix("Button phase:") }), let phaseText = marker.text else { return }
      let phase = String(phaseText.dropFirst("Button phase: ".count))
      if target == nil {
        target = host.registry.values.compactMap { $0 as? UIButton }.first { $0.currentTitle == "Save" }
        guard let button = target else { return }
        targetId = host.registry.first { $0.value === button }?.key
        sibling = host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == "Old: 0 / New: 0" }
        siblingId = host.registry.first { $0.value === sibling }?.key
        originalFrame = button.frame
        originalParent = button.superview
      }
      guard let button = target, let id = targetId, let status = sibling,
        let statusId = siblingId else { return }
      let removed = phase == "removed" || phase == "complete"
      let expectedEnabled = phase != "disabled"
      let title = button.title(for: .normal) ?? ""
      let registered = !(button.actions(forTarget: host, forControlEvent: .touchUpInside)?.isEmpty ?? true)
      let retained = removed ? host.registry[id] == nil : host.registry[id] === button
      let valid = retained && host.registry[statusId] === status &&
        (removed ? button.superview == nil && !registered : button.isEnabled == expectedEnabled && registered == expectedEnabled)
      guard valid else { return }
      let frame = button.convert(button.bounds, to: button.window)
      let label = button.titleLabel
      let fit = label?.sizeThatFits(button.bounds.size) ?? .zero
      let sample: [String: Any] = ["phase": phase, "id": id,
        "enabled": button.isEnabled, "registered": registered, "label": title,
        "accessibilityLabel": button.accessibilityLabel ?? title,
        "accessibilityNotEnabled": button.accessibilityTraits.contains(.notEnabled),
        "firstResponder": button.isFirstResponder,
        "contentSizeCategory": button.traitCollection.preferredContentSizeCategory.rawValue,
        "fontSize": label?.font.pointSize ?? 0,
        "labelFit": [fit.width, fit.height],
        "frame": [frame.minX, frame.minY, frame.width, frame.height],
        "retained": retained, "calls": status.text ?? "", "removed": removed]
      marker.accessibilityIdentifier = "button-inspection"
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        marker.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
      if phases.insert(phase).inserted {
        XCTAssertTrue(retained)
        XCTAssertTrue(host.registry[statusId] === status)
        if !removed {
          XCTAssertTrue(button.superview === originalParent)
          // Compare in the retained parent's coordinates. UIKit owns the
          // covering page's presentation and may move that parent on screen.
          XCTAssertEqual(button.frame, originalFrame)
          XCTAssertEqual(button.isEnabled, expectedEnabled)
          XCTAssertEqual(button.accessibilityTraits.contains(.notEnabled), !expectedEnabled)
          XCTAssertLessThanOrEqual(fit.width, button.bounds.width)
          XCTAssertLessThanOrEqual(fit.height, button.bounds.height)
          XCTAssertEqual(button.accessibilityLabel ?? title, title)
        } else {
          XCTAssertNil(button.superview)
          XCTAssertFalse(registered)
          XCTAssertEqual(host.triggerEvent(nodeId: id, eventType: "onPressed"), -1)
        }
        samples.append(sample)
        print("BUTTON_NATIVE \(sample)")
      }
    }
    observer.start()
    defer { observer.stop() }
    print("BUTTON_INSPECTION_READY")
    while Date() < deadline && !phases.contains("complete") {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(phases.isSuperset(of: ["ready", "old-tap", "disabled", "reenabled",
      "new-tap-1", "renamed", "covered", "restored", "new-tap-2", "removed", "complete"]))
    let data = try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "button-label-disabled-native"
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @available(iOS 16.0, *)
  @MainActor
  func testThemeDemoRotationGeometryAndIdentity() throws {
    let host = NativelyIosHost.shared

    func waitUntil(_ message: String, _ condition: () -> Bool) {
      let end = Date().addingTimeInterval(15)
      while !condition() && Date() < end {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertTrue(condition(), message)
    }

    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == text }
    }
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.currentTitle == title }
    }

    waitUntil("Unchanged public theme demo mounted") { label("Natively theme demo") != nil }
    let controller = try XCTUnwrap(host.presentationController as? NativelyViewController)
    let scene = try XCTUnwrap(controller.view.window?.windowScene)
    let originalClass = try XCTUnwrap(object_getClass(controller))
    object_setClass(controller, ThemeRotationProbeController.self)
    defer { object_setClass(controller, originalClass) }

    let originalDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = originalDispatcher
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = originalDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }
    sRuntimeRetirementEvent = { _, name, bytes in
      if name == "__natively_environment__" {
        let width = bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 8, as: Double.self) }
        let height = bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 16, as: Double.self) }
        print("ROTATION_ENV \(CACurrentMediaTime()) \(width)x\(height) bytes=\(bytes.count)")
      }
      if name == "navigation", bytes.count == 231, bytes[2] == 2 {
        let width = bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 63, as: Double.self) }
        let height = bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 71, as: Double.self) }
        print("ROTATION_ROUTE_ENV \(CACurrentMediaTime()) \(width)x\(height) bytes=176")
      }
      if name == "__natively_runtime_frame__" {
        print("ROTATION_FLUSH_BEGIN \(CACurrentMediaTime()) commits=\(phase4CommitCount)")
      }
    }

    let retained = host.registry
    let title = try XCTUnwrap(label("Natively theme demo"))
    let increment = try XCTUnwrap(button("Increment"))
    let light = try XCTUnwrap(button("Light"))
    let dark = try XCTUnwrap(button("Dark"))

    light.sendActions(for: .touchUpInside)
    increment.sendActions(for: .touchUpInside)
    waitUntil("Counter incremented") { label("Count: 1") != nil }
    let background = try XCTUnwrap(host.registry.values.first {
      $0.backgroundColor == UIColor(red: 240 / 255, green: 245 / 255, blue: 1, alpha: 1)
    })
    let amber = try XCTUnwrap(host.registry.values.first {
      $0.backgroundColor == UIColor(red: 1, green: 227 / 255, blue: 161 / 255, alpha: 1)
    })

    let observer = NativeSequenceFrameObserver()
    var samples: [[String: Any]] = []
    var startBounds: CGRect?
    var startTitle: CGRect?
    var observedAnimatedFrames = 0

    func rect(_ r: CGRect) -> [Double] {
      [Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)]
    }

    observer.onFrame = {
      let root = controller.view!
      let rootDisplay = root.layer.presentation()?.bounds ?? root.bounds
      let backgroundDisplay = background.layer.presentation()?.bounds ?? background.bounds
      let titleDisplay = title.layer.presentation()?.frame ?? title.frame

      // Compare displayed geometry against UIKit's independently observed
      // container, including every intermediate sample, not just endpoints.
      XCTAssertEqual(backgroundDisplay.width, rootDisplay.width, accuracy: 0.5)
      XCTAssertEqual(backgroundDisplay.height, rootDisplay.height, accuracy: 0.5)
      if let startBounds, let startTitle, root.bounds.width != startBounds.width {
        let progress = (rootDisplay.width - startBounds.width)
          / (root.bounds.width - startBounds.width)
        let safe = root.safeAreaInsets
        let target = CGRect(x: safe.left + 24, y: safe.top + 24,
                            width: root.bounds.width - safe.left - safe.right - 48,
                            height: startTitle.height)
        XCTAssertEqual(titleDisplay.minX,
                       startTitle.minX + (target.minX - startTitle.minX) * progress, accuracy: 0.5)
        XCTAssertEqual(titleDisplay.minY,
                       startTitle.minY + (target.minY - startTitle.minY) * progress, accuracy: 0.5)
        XCTAssertEqual(titleDisplay.width,
                       startTitle.width + (target.width - startTitle.width) * progress, accuracy: 0.5)
        if progress > 0.01 && progress < 0.99 { observedAnimatedFrames += 1 }
      }

      samples.append([
        "time": CACurrentMediaTime(), "commits": phase4CommitCount,
        "rootModel": rect(root.bounds),
        "rootDisplay": rect(root.layer.presentation()?.bounds ?? root.bounds),
        "backgroundModel": rect(background.bounds),
        "backgroundDisplay": rect(background.layer.presentation()?.bounds ?? background.bounds),
        "titleModel": rect(title.frame),
        "titleDisplay": rect(title.layer.presentation()?.frame ?? title.frame),
        "safe": [root.safeAreaInsets.left, root.safeAreaInsets.top,
                 root.safeAreaInsets.right, root.safeAreaInsets.bottom],
        "coordinator": controller.transitionCoordinator != nil,
        "rootColor": String(describing: root.backgroundColor),
        "backgroundAnimations": background.layer.animationKeys() ?? [],
        "titleAnimations": title.layer.animationKeys() ?? [],
      ])
    }
    observer.start()
    defer { observer.stop() }

    var count = 1
    for mode in ["light", "dark"] {
      if mode == "dark" {
        dark.sendActions(for: .touchUpInside)
        increment.sendActions(for: .touchUpInside)
        count = 2
      }
      waitUntil("Theme selected") { label("Selected theme: \(mode)") != nil }
      for orientation in [UIInterfaceOrientationMask.landscapeLeft, .portrait] {
        startBounds = controller.view.bounds
        startTitle = title.frame
        let previousAnimatedFrames = observedAnimatedFrames
        let expectedCompletion = sThemeRotationCompletions + 1
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientation)) { error in
          XCTFail("System size transition failed: \(error)")
        }
        waitUntil("Native container reaches requested orientation") {
          orientation == .portrait ? controller.view.bounds.height > controller.view.bounds.width
            : controller.view.bounds.width > controller.view.bounds.height
        }
        waitUntil("Transition completes") { sThemeRotationCompletions == expectedCompletion }
        XCTAssertGreaterThan(observedAnimatedFrames, previousAnimatedFrames,
                             "Observe genuine intermediate native geometry for each rotation")
        // Permit the existing deferred Dart turn; endpoint expectations use UIKit bounds.
        waitUntil("Background covers actual measured container") {
          background.bounds.size == controller.view.bounds.size
        }
        XCTAssertEqual(background.convert(background.bounds, to: controller.view), controller.view.bounds)
        XCTAssertEqual(title.convert(title.bounds, to: controller.view).minX,
                       controller.view.safeAreaInsets.left + 24, accuracy: 0.5)
        XCTAssertEqual(title.convert(title.bounds, to: controller.view).minY,
                       controller.view.safeAreaInsets.top + 24, accuracy: 0.5)
        XCTAssertNotNil(label("Count: \(count)"))
        XCTAssertNotNil(label("Local amber override"))
        XCTAssertEqual(amber.backgroundColor,
                       UIColor(red: 1, green: 227 / 255, blue: 161 / 255, alpha: 1))
        XCTAssertNil(background.layer.animationKeys(), "Rotation leaves no background animation")
        XCTAssertNil(title.layer.animationKeys(), "Rotation leaves no control animation")
        for (id, view) in retained { XCTAssertTrue(host.registry[id] === view, "Retained object \(id)") }
        print("ROTATION_ENDPOINT \(mode) bounds=\(controller.view.bounds) background=\(background.bounds) title=\(title.frame) registry=\(retained.map { "\($0.key):\(ObjectIdentifier($0.value))" }.sorted())")
        startBounds = nil
        startTitle = nil
      }
    }

    increment.sendActions(for: .touchUpInside)
    light.sendActions(for: .touchUpInside)
    waitUntil("Ordinary updates after rotation") {
      label("Count: 3") != nil && label("Selected theme: light") != nil
    }

    let data = try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "rotation-presentation-samples"
    attachment.lifetime = .keepAlways
    add(attachment)
    print("ROTATION_SAMPLES \(String(decoding: data, as: UTF8.self))")
  }

  // Native object inspection accompanies the external genuine-input flow.
  @MainActor
  func testScaffoldBottomSpacingMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(180)
    var originals: [(UInt64, UIView)] = []
    var samples: [[String: Any]] = []
    var phases = Set<String>()
    var keyboard = CGRect.zero

    let center = NotificationCenter.default
    let changed = center.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
      object: nil, queue: .main) { note in
        keyboard = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
    }
    let hidden = center.addObserver(forName: UIResponder.keyboardDidHideNotification,
      object: nil, queue: .main) { _ in keyboard = .zero }
    defer { center.removeObserver(changed); center.removeObserver(hidden) }
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      guard let root = host.rootView, let window = root.window,
        let bottom = host.registry.values.compactMap({ $0 as? UILabel }).first(where: {
          $0.text == "Generic bottom slot" && $0.window != nil }),
        let editor = host.registry.values.compactMap({ $0 as? UITextField }).first(where: {
          $0.placeholder == "Visible editor" && $0.window != nil }),
        let scroll = host.registry.values.compactMap({ $0 as? NativelyScrollView }).first(where: {
          editor.isDescendant(of: $0) }),
        let action = host.registry.values.compactMap({ $0 as? UIButton }).first(where: {
          ($0.title(for: .normal) ?? "").hasPrefix("Action:") }) else { return }
      if originals.isEmpty {
        originals = [editor, scroll, action].compactMap { view in
          host.registry.first { $0.value === view }.map { ($0.key, view) }
        }
      }
      let safe = host.registry.values.compactMap { $0 as? UIButton }.contains {
        $0.title(for: .normal) == "Bar safe: on" }
      let e = host.sampleEnvironment()
      let k = CGFloat(e.viewInsetsBottom)
      let resize = !host.registry.values.compactMap { $0 as? UIButton }.contains {
        $0.title(for: .normal) == "Resize: off" }
      let p = CGFloat(!resize && k > 0 ? e.viewPaddingBottom : e.paddingBottom)
      let body = scroll.convert(scroll.bounds, to: root)
      let bar = bottom.convert(bottom.bounds, to: root)
      let fab = action.convert(action.bounds, to: root)
      let d = bottom.bounds.height + (safe ? p : 0)
      // UIFont line metrics are an independent native source, not a Dart fixture.
      let intrinsic = ceil(bottom.font.lineHeight)
      let contentEnd = root.bounds.height - max(resize ? k : 0, d)
      let stable = abs(bar.minY - (root.bounds.height - d)) < 1 &&
        abs(body.maxY - contentEnd) < 1 && abs(fab.maxY - (contentEnd - 16)) < 1
      guard stable else { return }

      let phase = "\(safe ? "safe" : "bare")-\(k > 0 ? "keyboard" : "hidden")"
      let sample: [String: Any] = ["phase": phase,
        "root": [root.bounds.width, root.bounds.height],
        "textHeight": bottom.bounds.height, "independentFontLineHeight": intrinsic, "D": d,
        "P": [e.paddingLeft, e.paddingTop, e.paddingRight, e.paddingBottom],
        "V": [e.viewPaddingLeft, e.viewPaddingTop, e.viewPaddingRight, e.viewPaddingBottom],
        "I": [e.viewInsetsLeft, e.viewInsetsTop, e.viewInsetsRight, k],
        "body": [body.minX, body.minY, body.width, body.height],
        "bottom": [bar.minX, bar.minY, bar.width, bar.height],
        "action": [fab.minX, fab.minY, fab.width, fab.height],
        "keyboard": [keyboard.minX, keyboard.minY, keyboard.width, keyboard.height],
        "retained": originals.allSatisfy { host.registry[$0.0] === $0.1 }]
      scroll.accessibilityIdentifier = "spacing-inspection"
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        scroll.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
      if phases.insert(phase).inserted {
        XCTAssertEqual(bottom.bounds.height, intrinsic, accuracy: 1)
        XCTAssertTrue(originals.allSatisfy { host.registry[$0.0] === $0.1 })
        samples.append(sample)
        print("SPACING_NATIVE \(sample)")
      }
      _ = window
    }
    observer.start()
    defer { observer.stop() }
    print("SPACING_INSPECTION_READY")
    var completed = false

    while Date() < deadline {
      // The external driver verifies Count 1 before its second real tap signals
      // completion, so XCTest teardown cannot race its final UI assertion.
      let done = host.registry.values.compactMap { $0 as? UILabel }.contains { $0.text == "Count: 2 / light" }
      if done && phases.count == 4 { completed = true; break }
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(completed, "External spacing flow completed before deadline")
    XCTAssertEqual(phases, Set(["bare-hidden", "safe-hidden", "bare-keyboard", "safe-keyboard"]))
    let data = try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "bottom-spacing-native"
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testScaffoldBodyExtensionMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(360)
    var keyboard: CGRect = .zero
    let center = NotificationCenter.default
    let notifications = [UIResponder.keyboardWillShowNotification,
      UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification].map { name in
      center.addObserver(forName: name, object: nil, queue: .main) { note in
        keyboard = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
      }
    }
    let hidden = center.addObserver(forName: UIResponder.keyboardDidHideNotification,
      object: nil, queue: .main) { _ in keyboard = .zero }
    defer {
      for notification in notifications { center.removeObserver(notification) }
      center.removeObserver(hidden)
    }
    var originals: [String: [(UInt64, UIView)]] = [:]
    var annotated: [(NativelyScrollView, String?, String?)] = []
    var capturedBars: Set<String> = []
    var sawKeyboard: Set<String> = []
    var sawDrag = false
    var sawExtended = false
    var sawTall = false
    var observations: [[String: Any]] = []
    var lastSamples: [String: [String: Any]] = [:]
    func label(_ title: String) -> UILabel? {
      host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == title && $0.window != nil }
    }
    func route(_ child: UIView) -> UIView? {
      var responder: UIResponder? = child.next
      while let current = responder {
        if let controller = current as? UIViewController { return controller.view }
        responder = current.next
      }
      return nil
    }
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      for (name, title) in [("root", "Natively Scaffold demo"), ("sheet", "Scaffold sheet demo")] {
        guard let heading = label(title), let container = route(heading), let window = container.window,
          let editor = host.registry.values.compactMap({ $0 as? UITextField }).first(where: {
            $0.placeholder == "Visible editor" && $0.isDescendant(of: container) }),
          let scroll = host.registry.values.compactMap({ $0 as? NativelyScrollView }).first(where: {
            editor.isDescendant(of: $0) }) else { continue }
        let action = host.registry.values.compactMap { $0 as? UIButton }.first {
          ($0.title(for: .normal) ?? "").hasPrefix("Action:") && $0.isDescendant(of: container) }
        let top = host.registry.values.compactMap { $0 as? UILabel }.first {
          $0.text == "Generic top slot" && $0.isDescendant(of: container) }
        let bottom = host.registry.values.compactMap { $0 as? UILabel }.first {
          $0.text == "Generic bottom slot" && $0.isDescendant(of: container) }
        if originals[name] == nil, let action {
          originals[name] = [editor, scroll, action, scroll.superview!].compactMap { view in
            host.registry.first { $0.value === view }.map { ($0.key, view) }
          }
          annotated.append((scroll, scroll.accessibilityIdentifier, scroll.accessibilityValue))
          scroll.accessibilityIdentifier = "extension-\(name)-inspection"
        }
        if let top, let bottom, !capturedBars.contains(name) {
          originals[name]?.append(contentsOf: ([top, bottom] as [UIView]).compactMap { view in
            host.registry.first { $0.value === view }.map { ($0.key, view) }
          })
          capturedBars.insert(name)
        }
        guard let original = originals[name] else { continue }
        func rect(_ view: UIView) -> [CGFloat] {
          let frame = view.convert(view.bounds, to: window)
          return [frame.minX, frame.minY, frame.width, frame.height]
        }
        let keyboardLocal = container.convert(keyboard, from: nil)
        let local = container.bounds
        let overlap = keyboard.isEmpty ? 0 : max(0,
          min(local.maxY, keyboardLocal.maxY) - max(local.minY, keyboardLocal.minY))
        let body = scroll.convert(scroll.bounds, to: container)
        func localRect(_ view: UIView) -> [CGFloat] {
          let frame = view.convert(view.bounds, to: container)
          return [frame.minX, frame.minY, frame.width, frame.height]
        }
        let retained = original.allSatisfy { host.registry[$0.0] === $0.1 }
        if overlap > 0 { sawKeyboard.insert(name) }
        sawDrag = sawDrag || scroll.isDragging
        sawExtended = sawExtended || (top != nil && abs(body.minY) < 1)
        sawTall = sawTall || (top?.bounds.height == 80)
        let sample: [String: Any] = [
          "route": rect(container), "body": rect(scroll), "top": top.map(rect) ?? [], "bottom": bottom.map(rect) ?? [],
          "localRoute": [local.minX, local.minY, local.width, local.height],
          "localBody": [body.minX, body.minY, body.width, body.height],
          "localTop": top.map(localRect) ?? [], "localBottom": bottom.map(localRect) ?? [],
          "localAction": action.map(localRect) ?? [],
          "bottomExtended": host.registry.values.compactMap { $0 as? UIButton }.contains {
            $0.title(for: .normal) == "Bottom extend: on" && $0.isDescendant(of: container) },
          "barSafe": host.registry.values.compactMap { $0 as? UIButton }.contains {
            $0.title(for: .normal) == "Bar safe: on" && $0.isDescendant(of: container) },
          "resize": !host.registry.values.compactMap { $0 as? UIButton }.contains {
            $0.title(for: .normal) == "Resize: off" && $0.isDescendant(of: container) },
          "independentTextHeight": bottom.map { ceil($0.font.lineHeight) } ?? 0,
          "keyboard": [keyboard.minX, keyboard.minY, keyboard.width, keyboard.height],
          "safeTop": container.safeAreaInsets.top, "safeBottom": container.safeAreaInsets.bottom,
          "keyboardOverlap": overlap, "offset": scroll.contentOffset.y,
          "dragging": scroll.isDragging, "decelerating": scroll.isDecelerating,
          "retained": retained, "focus": editor.isFirstResponder, "text": editor.text ?? "",
          "selection": editor.selectedTextRange.map { editor.offset(from: editor.beginningOfDocument, to: $0.start) } ?? -1]
        if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
          scroll.accessibilityValue = String(decoding: data, as: UTF8.self)
        }
        if lastSamples[name]?["localBody"] as? [CGFloat] != sample["localBody"] as? [CGFloat] ||
            lastSamples[name]?["keyboardOverlap"] as? CGFloat != overlap ||
            lastSamples[name]?["text"] as? String != editor.text {
          var saved = sample; saved["name"] = name; observations.append(saved)
          lastSamples[name] = sample
        }
      }
    }
    observer.start()
    defer {
      observer.stop()
      for (scroll, identifier, value) in annotated {
        scroll.accessibilityIdentifier = identifier; scroll.accessibilityValue = value
      }
      host.rootView?.window?.endEditing(true)
    }
    print("EXTENSION_INSPECTION_READY")
    while label("Count: 1 / light") == nil && Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertNotNil(label("Count: 1 / light"), "External public-demo flow must complete")
    XCTAssertEqual(sawKeyboard, Set(["root", "sheet"]))
    XCTAssertTrue(sawExtended); XCTAssertTrue(sawTall); XCTAssertTrue(sawDrag)
    let root = try XCTUnwrap(originals["root"])
    for (id, view) in root { XCTAssertTrue(host.registry[id] === view) }
    let editor = try XCTUnwrap(root.first?.1 as? UITextField)
    XCTAssertEqual(editor.text, "extended")
    XCTAssertEqual(editor.selectedTextRange.map { editor.offset(from: editor.beginningOfDocument, to: $0.start) }, 8)
    let data = try JSONSerialization.data(withJSONObject: observations, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "extension-native-observations"; attachment.lifetime = .keepAlways; add(attachment)
    print("EXTENSION_NATIVE \(String(decoding: data, as: UTF8.self))")
  }

  @MainActor
  func testScaffoldFloatingActionMountedInspection() throws {
    let host = NativelyIosHost.shared
    let deadline = Date().addingTimeInterval(360)
    var keyboard: CGRect = .zero
    let center = NotificationCenter.default
    let notifications = [UIResponder.keyboardWillShowNotification,
      UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification].map { name in
      center.addObserver(forName: name, object: nil, queue: .main) { note in
        keyboard = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect ?? .zero
      }
    }
    let hidden = center.addObserver(forName: UIResponder.keyboardDidHideNotification,
      object: nil, queue: .main) { _ in keyboard = .zero }
    defer {
      for notification in notifications { center.removeObserver(notification) }
      center.removeObserver(hidden)
    }
    var originals: [String: [(UInt64, UIView)]] = [:]
    var annotated: [(NativelyScrollView, String?, String?)] = []
    var sawKeyboard: Set<String> = []
    var sawDrag = false
    var sawRemoval = false
    var observations: [[String: Any]] = []
    var lastSamples: [String: [String: Any]] = [:]
    func label(_ title: String) -> UILabel? {
      host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == title && $0.window != nil }
    }
    func route(_ child: UIView) -> UIView? {
      var responder: UIResponder? = child.next
      while let current = responder {
        if let controller = current as? UIViewController { return controller.view }
        responder = current.next
      }
      return nil
    }
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      for (name, title) in [("root", "Natively Scaffold demo"), ("sheet", "Scaffold sheet demo")] {
        guard let heading = label(title), let container = route(heading), let window = container.window,
          let editor = host.registry.values.compactMap({ $0 as? UITextField }).first(where: {
            $0.placeholder == "Visible editor" && $0.isDescendant(of: container) }),
          let scroll = host.registry.values.compactMap({ $0 as? NativelyScrollView }).first(where: {
            editor.isDescendant(of: $0) }) else { continue }
        let action = host.registry.values.compactMap { $0 as? UIButton }.first {
          ($0.title(for: .normal) ?? "").hasPrefix("Action:") && $0.isDescendant(of: container) }
        if originals[name] == nil, let action {
          originals[name] = [editor, scroll, action].compactMap { view in
            host.registry.first { $0.value === view }.map { ($0.key, view) }
          }
          annotated.append((scroll, scroll.accessibilityIdentifier, scroll.accessibilityValue))
          scroll.accessibilityIdentifier = "floating-\(name)-inspection"
        }
        guard let original = originals[name] else { continue }
        func rect(_ view: UIView) -> [CGFloat] {
          let frame = view.convert(view.bounds, to: window)
          return [frame.minX, frame.minY, frame.width, frame.height]
        }
        let keyboardLocal = container.convert(keyboard, from: nil)
        let local = container.bounds
        let overlap = keyboard.isEmpty ? 0 : max(0,
          min(local.maxY, keyboardLocal.maxY) - max(local.minY, keyboardLocal.minY))
        let actionLocal = action.map { $0.convert($0.bounds, to: container) }
        let bottomLocal = host.registry.values.compactMap { $0 as? UILabel }.first {
          $0.text == "Generic bottom slot" && $0.isDescendant(of: container)
        }.map { $0.convert($0.bounds, to: container) }

        let bodyRetained = original.prefix(2).allSatisfy { host.registry[$0.0] === $0.1 }
        let actionRetained = action == nil || host.registry[original[2].0] === action
        if overlap > 0 { sawKeyboard.insert(name) }
        sawDrag = sawDrag || scroll.isDragging
        sawRemoval = sawRemoval || (name == "root" && action == nil)
        let sample: [String: Any] = [
          "route": rect(container), "body": rect(scroll), "action": action.map(rect) ?? [],
          "localRoute": [local.minX, local.minY, local.width, local.height],
          "localAction": actionLocal.map { [$0.minX, $0.minY, $0.width, $0.height] } ?? [],
          "localBottom": bottomLocal.map { [$0.minX, $0.minY, $0.width, $0.height] } ?? [],
          "safeBottom": container.safeAreaInsets.bottom, "keyboardOverlap": overlap,
          "offset": scroll.contentOffset.y, "dragging": scroll.isDragging,
          "decelerating": scroll.isDecelerating, "bodyRetained": bodyRetained,
          "actionRetained": actionRetained, "focus": editor.isFirstResponder,
          "text": editor.text ?? "", "selection": editor.selectedTextRange.map {
            editor.offset(from: editor.beginningOfDocument, to: $0.start) } ?? -1]
        if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
          scroll.accessibilityValue = String(decoding: data, as: UTF8.self)
        }
        if overlap > 0 && editor.text == (name == "root" ? "floating" : "sheet") {
          XCTAssertTrue(bodyRetained)
          // Removal/reinsertion intentionally gives the action a new identity.
          if !sawRemoval { XCTAssertTrue(actionRetained) }
        }
        if lastSamples[name]?["keyboardOverlap"] as? CGFloat != overlap ||
            lastSamples[name]?["text"] as? String != editor.text ||
            lastSamples[name]?["actionRetained"] as? Bool != actionRetained {
          var saved = sample; saved["name"] = name; observations.append(saved)
          lastSamples[name] = sample
        }
      }
    }
    observer.start()
    defer {
      observer.stop()
      for (scroll, identifier, value) in annotated {
        scroll.accessibilityIdentifier = identifier; scroll.accessibilityValue = value
      }
      host.rootView?.window?.endEditing(true)
    }
    print("FLOAT_INSPECTION_READY")
    while label("Count: 1 / dark") == nil && Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertNotNil(label("Count: 1 / dark"), "External public-demo flow must complete")
    XCTAssertEqual(sawKeyboard, Set(["root", "sheet"]))
    XCTAssertTrue(sawDrag)
    XCTAssertTrue(sawRemoval)
    let root = try XCTUnwrap(originals["root"])
    for (id, view) in root.prefix(2) { XCTAssertTrue(host.registry[id] === view) }
    let editor = try XCTUnwrap(root.first?.1 as? UITextField)
    XCTAssertEqual(editor.text, "floating")
    XCTAssertEqual(editor.selectedTextRange.map { editor.offset(from: editor.beginningOfDocument, to: $0.start) }, 8)
    let data = try JSONSerialization.data(withJSONObject: observations, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "floating-native-observations"; attachment.lifetime = .keepAlways; add(attachment)
    print("FLOAT_NATIVE \(String(decoding: data, as: UTF8.self))")
  }

  // Actual shared Dart demo views, never a substitute native fixture.
  @MainActor
  func testScaffoldManualInputMountedInspection() throws {
    let host = NativelyIosHost.shared
    let end = Date().addingTimeInterval(180)
    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == text }
    }
    while label("Natively Scaffold demo") == nil && Date() < end {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? UITextField }
      .first { $0.placeholder == "Final editor" })
    let scroll = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyScrollView }
      .first { editor.isDescendant(of: $0) })
    let editorId = try XCTUnwrap(host.registry.first { $0.value === editor }?.key)
    let scrollId = try XCTUnwrap(host.registry.first { $0.value === scroll }?.key)
    let previousIdentifier = scroll.accessibilityIdentifier
    let previousValue = scroll.accessibilityValue
    scroll.accessibilityIdentifier = "scaffold-native-inspection"
    let observer = NativeSequenceFrameObserver()
    var samples: [[String: Any]] = []
    observer.onFrame = {
      let field = editor.convert(editor.bounds, to: host.rootView)
      let viewport = scroll.convert(scroll.bounds, to: host.rootView)
      let sample: [String: Any] = [
        "offset": scroll.contentOffset.y, "content": scroll.contentSize.height,
        "viewport": NSCoder.string(for: viewport), "field": NSCoder.string(for: field),
        "preparedMax": scroll.preparedScrollMax, "extra": scroll.keyboardExtraEndRange,
        "dragging": scroll.isDragging, "decelerating": scroll.isDecelerating,
        "rootInset": host.sampleEnvironment().viewInsetsBottom,
        "focus": editor.isFirstResponder, "text": editor.text ?? "",
        "selectionStart": editor.selectedTextRange.map {
          editor.offset(from: editor.beginningOfDocument, to: $0.start) } ?? -1,
        "selectionEnd": editor.selectedTextRange.map {
          editor.offset(from: editor.beginningOfDocument, to: $0.end) } ?? -1,
        "editorRetained": host.registry[editorId] === editor,
        "scrollRetained": host.registry[scrollId] === scroll]
      samples.append(sample)
      if let data = try? JSONSerialization.data(withJSONObject: sample, options: [.sortedKeys]) {
        scroll.accessibilityValue = String(decoding: data, as: UTF8.self)
      }
    }
    observer.start()
    defer {
      observer.stop()
      scroll.accessibilityIdentifier = previousIdentifier
      scroll.accessibilityValue = previousValue
      host.rootView?.window?.endEditing(true)
    }
    print("SCAFFOLD_INSPECTION_READY drive the existing external manual sequence")
    while label("Count: 1 / light") == nil && Date() < end {
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertNotNil(label("Count: 1 / light"), "External genuine-input sequence must finish")
    XCTAssertTrue(samples.contains { $0["dragging"] as? Bool == true })
    XCTAssertTrue(host.registry[editorId] === editor)
    XCTAssertTrue(host.registry[scrollId] === scroll)
    XCTAssertEqual(editor.text, "manual")
    XCTAssertTrue(samples.contains {
      $0["focus"] as? Bool == true && $0["text"] as? String == "manual" &&
      $0["selectionStart"] as? Int == 6 && $0["selectionEnd"] as? Int == 6
    }, "Actual focused editor retains its native selection after text input")
    XCTAssertEqual(scroll.keyboardExtraEndRange, 0, accuracy: 0.001)
    let data = try JSONSerialization.data(withJSONObject: samples, options: [.sortedKeys])
    let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
    attachment.name = "scaffold-manual-native-samples"; attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testScaffoldDemoMountedKeyboardGeometryAndIdentity() throws {
    let host = NativelyIosHost.shared
    func waitUntil(_ label: String, _ condition: () -> Bool) {
      let end = Date().addingTimeInterval(15)
      while !condition() && Date() < end {
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
      XCTAssertTrue(condition(), label)
    }
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { $0 as? UILabel }.first { $0.text == text }
    }
    waitUntil("Shared Dart target mounted") {
      label("Natively Scaffold demo") != nil && button("Top: off") != nil
    }
    let window = try XCTUnwrap(host.rootView?.window)
    let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? UITextField }
      .first { $0.placeholder == "Visible editor" })
    let editorId = try XCTUnwrap(host.registry.first { $0.value === editor }?.key)
    let scroll = try XCTUnwrap(host.registry.values.compactMap { $0 as? UIScrollView }
      .first { editor.isDescendant(of: $0) })
    let scrollId = try XCTUnwrap(host.registry.first { $0.value === scroll }?.key)
    try XCTUnwrap(button("Top: off")).sendActions(for: .touchUpInside)
    waitUntil("Top mounted") { label("Generic top slot") != nil }
    try XCTUnwrap(button("Bottom: off")).sendActions(for: .touchUpInside)
    waitUntil("Bottom mounted") { label("Generic bottom slot") != nil }
    let bottom = try XCTUnwrap(label("Generic bottom slot"))
    let bottomId = try XCTUnwrap(host.registry.first { $0.value === bottom }?.key)
    XCTAssertTrue(host.registry[editorId] === editor)
    XCTAssertTrue(host.registry[scrollId] === scroll)

    func routeView(containing view: UIView) throws -> UIView {
      var responder: UIResponder? = view.next
      while let current = responder {
        if let controller = current as? UIViewController { return controller.view }
        responder = current.next
      }
      throw NSError(domain: "Scaffold inspection", code: 1)
    }
    let parentRoute = try routeView(containing: editor)
    let parentBounds = parentRoute.bounds
    var metrics: [Data] = []
    let originalDispatcher = host.eventDispatcher
    let originalForwarding = sForwardingRuntimeEvent
    let originalObservation = sRuntimeRetirementEvent
    sForwardingRuntimeEvent = originalDispatcher
    sRuntimeRetirementEvent = { _, name, bytes in
      if name == "navigation", bytes.count == 231, bytes[2] == 2 { metrics.append(bytes) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = originalDispatcher
      sForwardingRuntimeEvent = originalForwarding
      sRuntimeRetirementEvent = originalObservation
    }
    func inset(_ bytes: Data) -> Double {
      bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 175, as: Double.self) }
    }
    var keyboardEnd: CGRect?
    let center = NotificationCenter.default
    let observer = center.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
      object: nil, queue: .main) { notification in
        keyboardEnd = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
    }
    defer { center.removeObserver(observer); window.endEditing(true) }
    try XCTUnwrap(button("Focus visible")).sendActions(for: .touchUpInside)
    waitUntil("UIKit keyboard frame received and editor focused") {
      keyboardEnd != nil && editor.isFirstResponder
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    let environment = host.sampleEnvironment()
    print("SCAFFOLD_NOTIFICATION frame=\(String(describing: keyboardEnd)) " +
      "focused=\(editor.isFirstResponder) rootI=\(environment.viewInsetsBottom)")
    let keyboard = try XCTUnwrap(keyboardEnd)
    let bottomWindow = bottom.convert(bottom.bounds, to: window)
    let viewport = scroll.convert(scroll.bounds, to: window)
    print("SCAFFOLD_MOUNTED keyboard=\(keyboard) root=\(window.bounds) " +
      "rootI=\(environment.viewInsetsBottom) bottom=\(bottomWindow) " +
      "viewport=\(viewport) offset=\(scroll.contentOffset) ids=\(editorId),\(scrollId),\(bottomId)")
    editor.insertText("retained")
    let text = editor.text
    let selection = editor.selectedTextRange.map {
      (editor.offset(from: editor.beginningOfDocument, to: $0.start),
       editor.offset(from: editor.beginningOfDocument, to: $0.end))
    }
    try XCTUnwrap(button("Change theme")).sendActions(for: .touchUpInside)
    waitUntil("Theme changed") { label("Count: 0 / dark") != nil }
    XCTAssertTrue(host.registry[editorId] === editor)
    XCTAssertTrue(host.registry[scrollId] === scroll)
    XCTAssertTrue(host.registry[bottomId] === bottom)
    XCTAssertTrue(editor.isFirstResponder)
    XCTAssertEqual(editor.text, text)
    XCTAssertEqual(editor.selectedTextRange.map {
      editor.offset(from: editor.beginningOfDocument, to: $0.start) }, selection?.0)
    XCTAssertEqual(editor.selectedTextRange.map {
      editor.offset(from: editor.beginningOfDocument, to: $0.end) }, selection?.1)
    XCTAssertGreaterThan(environment.viewInsetsBottom, 0)
    let parentWindow = parentRoute.convert(parentRoute.bounds, to: window)
    XCTAssertEqual(bottomWindow.maxY, parentWindow.maxY, accuracy: 1)
    XCTAssertGreaterThanOrEqual(bottomWindow.minY, keyboard.minY)
    XCTAssertEqual(viewport.maxY,
      parentWindow.maxY - max(CGFloat(environment.viewInsetsBottom), bottomWindow.height), accuracy: 1)
    XCTAssertEqual(parentRoute.bounds, parentBounds,
      "Keyboard refresh must not require a route bounds change")
    XCTAssertTrue(metrics.contains { inset($0) > 0 }, "Route v2 receives keyboard obstruction")
    let beforeDuplicate = metrics.count
    for owner in Array(host.pageNavigators.values) { owner.refreshEnvironment(); owner.refreshEnvironment() }
    XCTAssertEqual(metrics.count, beforeDuplicate, "Complete metric snapshots deduplicate")

    window.endEditing(true)
    waitUntil("Keyboard hide reaches root and unchanged route") {
      host.sampleEnvironment().viewInsetsBottom == 0 && metrics.last.map(inset) == 0
    }
    XCTAssertEqual(parentRoute.bounds, parentBounds)
    try XCTUnwrap(button("Resize: on")).sendActions(for: .touchUpInside)
    waitUntil("Resize disabled") { button("Resize: off") != nil }
    try XCTUnwrap(button("Focus visible")).sendActions(for: .touchUpInside)
    waitUntil("Second real keyboard obstruction") { host.sampleEnvironment().viewInsetsBottom > 0 }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    XCTAssertEqual(bottom.convert(bottom.bounds, to: window).maxY,
      parentRoute.convert(parentRoute.bounds, to: window).maxY, accuracy: 1)
    XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 0.5,
      "Already visible editor does not introduce duplicate reveal compensation")
    window.endEditing(true)
    waitUntil("Keyboard hidden before sheet") { host.sampleEnvironment().viewInsetsBottom == 0 }

    try XCTUnwrap(button("Open sheet")).sendActions(for: .touchUpInside)
    waitUntil("Actual shared Dart sheet mounted") { label("Scaffold sheet demo") != nil }
    let sheetTitle = try XCTUnwrap(label("Scaffold sheet demo"))
    let sheetRoute = try routeView(containing: sheetTitle)
    waitUntil("Sheet content attached to actual window") { sheetTitle.window === window }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    func sheetButton(_ title: String) throws -> UIButton {
      try XCTUnwrap(host.registry.values.compactMap { $0 as? UIButton }.first {
        $0.title(for: .normal) == title && $0.isDescendant(of: sheetRoute)
      })
    }
    let sheetEditor = try XCTUnwrap(host.registry.values.compactMap { $0 as? UITextField }
      .first { $0.placeholder == "Visible editor" && $0.isDescendant(of: sheetRoute) })
    let sheetScroll = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyScrollView }
      .first { sheetEditor.isDescendant(of: $0) })
    let sheetBounds = sheetRoute.bounds
    XCTAssertLessThan(sheetBounds.height, parentBounds.height)
    try sheetButton("Top: off").sendActions(for: .touchUpInside)
    waitUntil("Sheet top slot mounted") {
      host.registry.values.compactMap { $0 as? UILabel }.contains {
        $0.text == "Generic top slot" && $0.isDescendant(of: sheetRoute)
      }
    }
    try sheetButton("Bottom: off").sendActions(for: .touchUpInside)
    waitUntil("Sheet generic slots mounted") {
      host.registry.values.compactMap { $0 as? UILabel }.contains {
        $0.text == "Generic bottom slot" && $0.isDescendant(of: sheetRoute)
      }
    }
    let sheetBottom = try XCTUnwrap(host.registry.values.compactMap { $0 as? UILabel }
      .first { $0.text == "Generic bottom slot" && $0.isDescendant(of: sheetRoute) })
    try sheetButton("Focus visible").sendActions(for: .touchUpInside)
    waitUntil("Sheet actual keyboard") { sheetEditor.isFirstResponder && host.sampleEnvironment().viewInsetsBottom > 0 }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    let actualKeyboard = try XCTUnwrap(keyboardEnd)
    let sheetRect = sheetRoute.convert(sheetRoute.bounds, to: window)
    let keyboardWindow = window.convert(actualKeyboard, from: nil)
    let overlap = sheetRect.intersection(keyboardWindow)
    let local = host.sampleEnvironment(in: sheetRoute)
    XCTAssertEqual(local.viewInsetsBottom, overlap.height, accuracy: 0.5)
    // UIKit may expand its sheet when editing begins. Use its measured
    // post-keyboard container; Natively does not freeze presentation geometry.
    XCTAssertLessThan(sheetRoute.bounds.height, parentBounds.height)
    XCTAssertEqual(sheetBottom.convert(sheetBottom.bounds, to: window).maxY,
      sheetRect.maxY, accuracy: 1)
    XCTAssertEqual(sheetScroll.convert(sheetScroll.bounds, to: window).maxY,
      sheetRect.maxY - max(overlap.height, sheetBottom.bounds.height), accuracy: 1)
    print("SCAFFOLD_SHEET root=\(window.bounds) route=\(sheetRect) keyboard=\(keyboardWindow) localI=\(local.viewInsetsBottom) viewport=\(sheetScroll.convert(sheetScroll.bounds, to: window))")
    sheetEditor.insertText("sheet")
    window.endEditing(true)
    waitUntil("Sheet hide propagated") { host.sampleEnvironment(in: sheetRoute).viewInsetsBottom == 0 }
    try sheetButton("Dismiss sheet").sendActions(for: .touchUpInside)
    waitUntil("Return preserves parent") { label("Scaffold sheet demo") == nil && label("Count: 0 / dark") != nil }
    XCTAssertTrue(host.registry[editorId] === editor)
    XCTAssertTrue(host.registry[scrollId] === scroll)
    XCTAssertEqual(editor.text, text)
  }

  private weak var observedNavigation: UINavigationController?
  private var interactiveOutcomes: [Bool] = []
  private var acceptedScrollTerminal: XCTestExpectation?
  private var scopedInteractiveBegin: (() -> Void)?

  @MainActor
  // Expected chrome behavior comes from UIKit's own default results controller
  // in an identical hierarchy, not from Natively's selection implementation.
  func testManagedResultsContentScrollMatchesUIKitDefaultInScene() throws {
    let scene = try requireActiveScene()
    func spin(_ t: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }
    func scroller(_ name: String, horizontal: Bool = false) -> UIScrollView {
      let s = UIScrollView(); s.accessibilityIdentifier = name
      s.contentSize = horizontal ? CGSize(width: 4000, height: 10) : CGSize(width: 10, height: 6000)
      s.backgroundColor = horizontal ? .systemTeal : .systemYellow
      return s
    }
    // Compositions: root view with scroll views laid out by frames.
    typealias Build = (UIView) -> [UIScrollView]
    let compositions: [(String, Build)] = Array([
      ("A single vertical", { r in let v = scroller("V"); v.frame = r.bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]; r.addSubview(v); return [v] }),
      ("B horizontal before vertical", { r in
        let h = scroller("H", horizontal: true); h.frame = CGRect(x: 0, y: 0, width: r.bounds.width, height: 120)
        let v = scroller("V"); v.frame = CGRect(x: 0, y: 120, width: r.bounds.width, height: r.bounds.height - 120)
        r.addSubview(h); r.addSubview(v); return [h, v] }),
      ("C sibling verticals", { r in
        let a = scroller("V1"); a.frame = CGRect(x: 0, y: 0, width: r.bounds.width, height: r.bounds.height / 2)
        let b = scroller("V2"); b.frame = CGRect(x: 0, y: r.bounds.height / 2, width: r.bounds.width, height: r.bounds.height / 2)
        r.addSubview(a); r.addSubview(b); return [a, b] }),
      ("D vertical containing horizontal", { r in
        let v = scroller("Vouter"); v.frame = r.bounds
        let h = scroller("Hinner", horizontal: true); h.frame = CGRect(x: 0, y: 300, width: r.bounds.width, height: 120)
        v.addSubview(h); r.addSubview(v); return [v, h] }),
      ("E horizontal pager containing vertical", { r in
        let h = scroller("Hpager", horizontal: true); h.frame = r.bounds
        let v = scroller("Vpage"); v.frame = r.bounds
        h.addSubview(v); r.addSubview(h); return [h, v] }),
      ("F wrapped vertical", { r in
        let w = UIView(frame: r.bounds); let w2 = UIView(frame: r.bounds)
        let v = scroller("Vdeep"); v.frame = r.bounds
        w2.addSubview(v); w.addSubview(w2); r.addSubview(w); return [v] }),
    ])
    final class PlainResults: UIViewController {}
    // mode: 0 = composition present before activation; 1 = loading then content
    // after activation; 2 = first composition replaced by a fresh one after activation.
    func run(_ name: String, _ build: Build, target: Int, kind: String, mode: Int) -> String {
      let window = UIWindow(windowScene: scene)
      let page = UIViewController()
      page.title = "Chats"
      page.view.backgroundColor = .systemBackground
      page.navigationItem.largeTitleDisplayMode = .always
      let results: UIViewController = kind == "uikit" ? PlainResults() : NativelySearchResultsController()
      results.view.backgroundColor = .systemBackground
      let root = UIView(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
      results.view.addSubview(root)
      let search = UISearchController(searchResultsController: results)
      search.showsSearchResultsController = true
      page.navigationItem.searchController = search
      page.navigationItem.hidesSearchBarWhenScrolling = false
      if #available(iOS 26.0, *) {
        page.navigationItem.preferredSearchBarPlacement = .integratedButton
        page.navigationItem.searchBarPlacementAllowsToolbarIntegration = false
      } else if #available(iOS 16.0, *) { page.navigationItem.preferredSearchBarPlacement = .stacked }
      let nav = UINavigationController(rootViewController: page)
      nav.navigationBar.prefersLargeTitles = true
      page.definesPresentationContext = true
      window.rootViewController = nav
      window.makeKeyAndVisible()
      defer { search.isActive = false; spin(0.6); window.isHidden = true }
      spin(0.6)
      root.frame = results.view.bounds
      var scrolls: [UIScrollView] = []
      if mode == 0 || mode == 2 { scrolls = build(root) }
      if mode == 1 { let spinner = UIActivityIndicatorView(style: .large); spinner.center = root.center; root.addSubview(spinner); spinner.startAnimating() }
      search.isActive = true
      spin(1.0)
      root.frame = results.view.bounds
      if mode == 1 {
        root.subviews.forEach { $0.removeFromSuperview() }
        scrolls = build(root)
        spin(0.4)
      }
      if mode == 2 {
        let old = scrolls
        old.forEach { $0.removeFromSuperview() }
        scrolls = build(root)
        for v in scrolls { v.accessibilityIdentifier = v.accessibilityIdentifier! + "'" }
        spin(0.4)
      }
      let bar0 = nav.navigationBar.frame.maxY
      let selected = results.contentScrollView(for: .top)?.accessibilityIdentifier ?? "nil"
      let s = scrolls[target]
      let horizontal = s.contentSize.width > s.contentSize.height
      s.setContentOffset(horizontal ? CGPoint(x: 400, y: 0) : CGPoint(x: 0, y: 400), animated: false)
      spin(0.6)
      let bar1 = nav.navigationBar.frame.maxY
      return String(format: "%@ scroll %@: bar %.0f -> %.0f %@ (cs.top=%@)", kind, s.accessibilityIdentifier!, bar0, bar1,
                    bar1 < bar0 - 1 ? "COLLAPSES" : "no-change", selected)
    }
    var collapsingCases = 0
    for (name, build) in compositions {
      let count = build(UIView(frame: CGRect(x: 0, y: 0, width: 440, height: 956))).count
      for mode in [0, 1, 2] {
        if mode != 0 && !(name.hasPrefix("A") || name.hasPrefix("B")) { continue }
        for target in 0..<count {
          let reference = run(name, build, target: target, kind: "uikit", mode: mode)
          let natively = run(name, build, target: target, kind: "natively", mode: mode)
          if reference.contains("COLLAPSES") { collapsingCases += 1 }
          XCTAssertEqual(reference.contains("COLLAPSES"), natively.contains("COLLAPSES"),
                         "[\(name)] mode \(mode): UIKit \(reference) vs Natively \(natively)")
        }
      }
    }
    if #available(iOS 26.0, *) {
      XCTAssertGreaterThan(collapsingCases, 0, "The reference must exercise native large-title collapse")
    } else {
      // Earlier stacked search keeps hidesNavigationBarDuringPresentation's
      // default, so active search leaves UIKit no large title to collapse.
      XCTAssertEqual(collapsingCases, 0, "UIKit reference unexpectedly collapsed before iOS 26")
    }
  }
  @MainActor
  func testDirectSearchReopeningLeavesRetainedResultsInsetAndOffsetToDartInScene() throws {
    let scene = try requireActiveScene()
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let page = SearchResultsLifecyclePage()
    let appeared = expectation(description: "Scene-backed page completed appearance")
    page.appeared = { appeared.fulfill() }
    page.view.backgroundColor = .systemBackground
    window.rootViewController = UINavigationController(rootViewController: page)
    window.makeKeyAndVisible()
    wait(for: [appeared], timeout: 5)
    page.appeared = nil

    // Entry none presents its search controller directly.
    let search = NativelyAppBarSearch()
    let direct: [String: NativelyValue] = ["searchEntry": .stringValue("none")]
    search.apply(direct)
    search.attach(to: page)
    search.associationIsCurrent = { true }
    search.apply(direct)
    defer {
      search.teardown()
      window.isHidden = true
      previousKey?.makeKeyAndVisible()
    }

    // A retained results root already hosts its scroll view, as after a first
    // opening with retainResultsOnClose. Dart consumes the local safe area.
    let root = UIView()
    let scroll = NativelyScrollView(frame: .zero)
    scroll.contentSize = CGSize(width: window.bounds.width, height: 8000)
    root.addSubview(scroll)
    search.attachResults(root)
    scroll.frame = window.bounds
    scroll.contentOffset = CGPoint(x: 0, y: 900)

    func settle(presented: Bool) {
      let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        (search.controller.presentingViewController != nil) == presented &&
          (search.results.viewIfLoaded?.window != nil) == presented &&
          search.controller.transitionCoordinator == nil
      }, object: nil)
      wait(for: [done], timeout: 20)
    }

    for cycle in 0..<3 {
      search.setActive(true)
      settle(presented: true)
      XCTAssertGreaterThan(search.results.view.safeAreaInsets.top, 0, "cycle \(cycle): real local safe area")
      XCTAssertEqual(scroll.contentInset, .zero, "cycle \(cycle): no second native top inset")
      XCTAssertEqual(scroll.adjustedContentInset, .zero, "cycle \(cycle)")
      XCTAssertEqual(scroll.contentOffset.y, 900, accuracy: 0.5, "cycle \(cycle): retained offset")
      search.setActive(false)
      settle(presented: false)
    }
  }

  @MainActor
  func testSearchResultsInterruptedOpeningCompletesCleanupInScene() throws {
    let scene = try requireActiveScene()
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let page = SearchResultsLifecyclePage()
    let appeared = expectation(description: "Scene-backed page completed appearance")
    page.appeared = { appeared.fulfill() }
    page.view.backgroundColor = .systemBackground
    let navigation = UINavigationController(rootViewController: page)
    window.rootViewController = navigation
    window.makeKeyAndVisible()
    wait(for: [appeared], timeout: 5)
    page.appeared = nil
    XCTAssertTrue(page.view.window === window)
    XCTAssertTrue(window.windowScene === scene)

    let host = NativelyIosHost()
    host.rootView = page.view
    XCTAssertEqual(host.setPresentationController(page), .ok)
    func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
      buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    defer {
      sRetirementEvent = nil
      host.reset()
      window.isHidden = true
      previousKey?.makeKeyAndVisible()
    }
    let owner = try NativelyPageNavigation(host: host, container: page.view,
      epoch: host.navigationEpoch, navigator: 9)
    XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
    let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
      root: 10, presenter: 0, kind: 0)
    let transaction = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 9, transaction: 1, revision: 0)
    var generation: UInt64 = 0
    var began = false
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "navigation", bytes.count >= 55, bytes[2] == 2 {
        generation = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
      }
      guard name == "__natively_runtime_frame__", generation > 1, !began else { return }
      do {
        XCTAssertTrue(try owner.control(.init(action: 2, identity: transaction,
          presentation: 1, generation: generation)))
        if generation > 1 && !began {
          began = true
          XCTAssertTrue(try owner.control(.init(action: 3, identity: transaction)))
        }
      } catch { XCTFail("Scene route readiness failed: \(error)") }
    }
    try owner.prepare(.init(action: 1,
      identity: .init(epoch: host.navigationEpoch, navigator: 9, transaction: 1, revision: 0),
      edits: [.init(kind: 1, index: 0, incoming: route)]))
    XCTAssertEqual(apply([
      .createNode(id: 90, viewType: "AppBar"),
      .createNode(id: 91, viewType: "AppBarSearch"),
      .createNode(id: 1, viewType: "UIView"),
      .createNode(id: 2, viewType: "UIView"),
      .createNode(id: 3, viewType: "UIButton"),
      .setFrame(id: 1, x: 0, y: 0, width: 300, height: 600),
      .setFrame(id: 2, x: 0, y: 0, width: 300, height: 600),
      .setFrame(id: 3, x: 0, y: 0, width: 100, height: 40),
      .insertChild(parentId: 1, childId: 2, index: 0),
      .insertChild(parentId: 2, childId: 3, index: 0),
      .setProperty(id: 91, name: "resultsRoot", value: .intValue(1)),
      .setProperty(id: 90, name: "searchNode", value: .intValue(91)),
      .insertChild(parentId: 90, childId: 91, index: 0),
      .insertChild(parentId: 10, childId: 90, index: 0),
      .registerEvent(id: 3, eventType: "onPressed")
    ]), .ok)
    let search = try XCTUnwrap(host.nativeView(91) as? NativelyAppBarSearch)
    let root = try XCTUnwrap(host.nativeView(1))
    let editor = search.controller
    let routePage = try XCTUnwrap(owner.viewController(forRoot: 10))
    let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
      routePage.viewIfLoaded?.window === window && routePage.transitionCoordinator == nil
    }, object: nil)
    wait(for: [visible], timeout: 5)
    search.attach(to: routePage)
    search.attachResults(root)
    var required = [UInt8]()
    var publicActivity = [UInt8]()
    let hidden = expectation(description: "Interrupted opening actually completed hidden")
    let reopened = expectation(description: "Fresh lifetime completed opening")
    let closedAgain = expectation(description: "Fresh lifetime completed dismissal")
    var reverseOpening = true
    search.emit = { name, bytes in
      print("SCENE_RESULTS \(name) \(bytes) active=\(editor.isActive) presented=\(editor.presentingViewController != nil)")
      if name == "searchActivity" {
        publicActivity.append(bytes[0])
        if bytes == [1] && !reverseOpening { reopened.fulfill() }
      }
      guard name == "searchResultsRequired" else { return }
      required.append(bytes[0])
      if bytes == [1] && reverseOpening {
        // Reverse on the next main turn, as in the historical reproduction;
        // release must come from UIKit completion, never from this request.
        DispatchQueue.main.async { search.setActive(false) }
      } else if bytes == [0] {
        if reverseOpening { hidden.fulfill() } else { closedAgain.fulfill() }
      }
    }
    func capture(_ name: String) {
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      let attachment = XCTAttachment(image: image)
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }
    capture("scene-before-opening")
    search.setActive(true)
    wait(for: [hidden], timeout: 8)
    XCTAssertEqual(required, [1, 0])
    XCTAssertTrue(publicActivity.isEmpty, "Reversal must precede public active completion")
    XCTAssertFalse(editor.isActive)
    XCTAssertNil(editor.presentingViewController)
    capture("scene-interrupted-opening-hidden")

    func cleanup(_ oldId: UInt64, _ childId: UInt64, _ publication: UInt64, _ baseline: UInt64) throws {
      let old = try XCTUnwrap(host.nativeView(oldId))
      let release = try XCTUnwrap(search.releaseFor(root, old: old))
      let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
        boundaryNodeId: 1, publicationId: publication,
        expectedPublishedGeneration: baseline, candidateRootId: 0)
      XCTAssertEqual(host.openPublication(.init(identity: identity, oldRootId: oldId, scopeKind: 0)), .ok)
      XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
        requirements: [], mutations: [])), .ok)
      let removal: [NativelyCommand] = [
        .unregisterEvent(id: childId, eventType: "onPressed"),
        .removeChild(parentId: oldId, childId: childId), .deleteNode(id: childId),
        .removeChild(parentId: 1, childId: oldId), .deleteNode(id: oldId)
      ]
      let publish = NativelyPublicationPublish(identity: identity, stageRevision: 1,
        mutationBytes: Data(), mutations: removal)
      XCTAssertEqual(host.publishPublication(publish), .ok)
      XCTAssertEqual(host.publishPublication(publish), .ok)
      XCTAssertTrue(release.consumed)
      XCTAssertNil(host.nativeView(oldId))
      XCTAssertNil(host.nativeView(childId))
      XCTAssertTrue(host.nativeView(1) === root)
      XCTAssertTrue(search.controller === editor)
    }
    try cleanup(2, 3, 1, 0)
    XCTAssertEqual(apply([
      .createNode(id: 4, viewType: "UIView"),
      .createNode(id: 5, viewType: "UIButton"),
      .setFrame(id: 4, x: 0, y: 0, width: 300, height: 600),
      .setFrame(id: 5, x: 0, y: 0, width: 100, height: 40),
      .insertChild(parentId: 1, childId: 4, index: 0),
      .insertChild(parentId: 4, childId: 5, index: 0),
      .registerEvent(id: 5, eventType: "onPressed")
    ]), .ok)
    reverseOpening = false
    search.setActive(true)
    wait(for: [reopened], timeout: 8)
    capture("scene-fresh-lifetime-presented")
    // A duplicate old dismissal callback cannot release a presented lifetime.
    search.didDismissSearchController(editor)
    XCTAssertEqual(required, [1, 0, 1])
    XCTAssertTrue(host.nativeView(5)?.superview === host.nativeView(4))
    search.setActive(false)
    wait(for: [closedAgain], timeout: 8)
    XCTAssertEqual(required, [1, 0, 1, 0])
    try cleanup(4, 5, 2, 1)
    capture("scene-fresh-lifetime-hidden")
    search.teardown()
    search.didDismissSearchController(editor)
    XCTAssertEqual(required, [1, 0, 1, 0])
  }

  @MainActor
  func testIosPrepublicationNativeSequenceCoherenceInExistingScene() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()
    XCTAssertTrue(root.view.window === window)
    XCTAssertEqual(scene.windows.filter { !$0.isHidden && $0.isKeyWindow }.count, 1)

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    let observer = NativeSequenceFrameObserver()
    defer {
      observer.stop()
      sRetirementEvent = nil
      host.reset()
    }

    func apply(_ commands: [NativelyCommand], _ boundary: String) {
      let batch = buildBatchBuffer(commands: commands)
      batch.withUnsafeBytes {
        XCTAssertEqual(host.applyMutations(buffer: $0), .ok, boundary)
      }
    }
    func navigation(_ navigator: UInt64) -> NativelyNavigationIdentity {
      NativelyNavigationIdentity(epoch: host.navigationEpoch,
        navigator: navigator, transaction: 1, revision: 0)
    }
    func page(_ rootId: UInt64) -> NativelyNavigationPresentation {
      NativelyNavigationPresentation(lifetime: 1, presentation: 1,
        root: rootId, presenter: 0, kind: 0)
    }
    func capture(_ name: String) {
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      let attachment = XCTAttachment(image: image)
      attachment.name = name
      attachment.lifetime = .keepAlways
      add(attachment)
    }

    // Literal ordinary batches derived by ios_prepublication_sequence_test.dart.
    // Only the session epoch varies because it belongs to this real native host.
    apply([
      .createNode(id: 0, viewType: "UIView"),
      .createNode(id: 1, viewType: "UIView"),
      .createNode(id: 2, viewType: "UILabel"),
      .createNode(id: 3, viewType: "UIView"),
      .setFrame(id: 0, x: 0, y: 0, width: 400, height: 800),
      .setFrame(id: 1, x: 0, y: 0, width: 400, height: 800),
      .setFrame(id: 2, x: 50, y: 190, width: 100, height: 20),
      .setFrame(id: 3, x: 200, y: 0, width: 200, height: 400),
      .setProperty(id: 2, name: "fontSize", value: .doubleValue(14)),
      .setProperty(id: 2, name: "fontStyle", value: .intValue(0)),
      .setProperty(id: 2, name: "fontWeight", value: .intValue(400)),
      .setProperty(id: 2, name: "text", value: .stringValue("A retired")),
      .setProperty(id: 2, name: "textDirection", value: .intValue(1)),
      .registerEvent(id: 3, eventType: "navigation"),
      .insertChild(parentId: 0, childId: 1, index: 0),
      .insertChild(parentId: 1, childId: 2, index: 0),
      .insertChild(parentId: 1, childId: 3, index: 1),
    ], "retired A and B container")
    XCTAssertEqual(host.mountContentRoot(0), .ok)

    let oldA = try XCTUnwrap(host.registry[2] as? UILabel)
    let boundary = try XCTUnwrap(host.registry[1])
    let bContainer = try XCTUnwrap(host.registry[3])
    XCTAssertTrue(oldA.superview === boundary)
    XCTAssertEqual(boundary.subviews.firstIndex(of: oldA), 0)
    XCTAssertEqual(oldA.frame, CGRect(x: 50, y: 190, width: 100, height: 20))
    XCTAssertTrue(bContainer.superview === boundary)
    XCTAssertTrue(boundary.window === window)

    var measuredGeneration: UInt64?
    var metricsExpectation = expectation(description: "B actual native metrics")
    var settledExpectation = expectation(description: "B native settlement")
    var runtimeFrameWork: (() -> Void)?
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "__natively_runtime_frame__" {
        // Generation 1 is the provisional pre-push sample; readiness waits
        // for authoritative route geometry.
        guard (measuredGeneration ?? 0) > 1 else { return }
        let work = runtimeFrameWork
        runtimeFrameWork = nil
        work?()
        return
      }
      guard name == "navigation", bytes.count > 2 else { return }
      if bytes[2] == 2, bytes.count >= 55 {
        let generation = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
        guard generation > 1 else { return }
        let first = measuredGeneration == nil
        measuredGeneration = generation
        if first { metricsExpectation.fulfill() }
      } else if bytes[2] == 4 {
        settledExpectation.fulfill()
      }
    }

    let bIdentity = navigation(3)
    let bContentCommands: [NativelyCommand] = [
      .createNode(id: 5, viewType: "UILabel"),
      .setFrame(id: 4, x: 0, y: 0, width: 200, height: 400),
      .setFrame(id: 5, x: 0, y: 0, width: 200, height: 400),
      .setProperty(id: 5, name: "fontSize", value: .doubleValue(14)),
      .setProperty(id: 5, name: "fontStyle", value: .intValue(0)),
      .setProperty(id: 5, name: "fontWeight", value: .intValue(400)),
      .setProperty(id: 5, name: "text", value: .stringValue("B live")),
      .setProperty(id: 5, name: "textDirection", value: .intValue(1)),
      .insertChild(parentId: 4, childId: 5, index: 0),
    ]
    runtimeFrameWork = {
      let generation = measuredGeneration ?? 0
      let ready = NativelyNavigationCommand(action: 2, identity: bIdentity,
        presentation: 1, generation: generation)
      apply(bContentCommands + [
        .navigation(ready),
        .navigation(NativelyNavigationCommand(action: 3, identity: bIdentity)),
      ], "B content ready and begin")
    }
    apply([
      .createNode(id: 4, viewType: "UIView"),
      .navigation(NativelyNavigationCommand(action: 1, identity: bIdentity,
        edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page(4))])),
    ], "B prepare")
    wait(for: [metricsExpectation], timeout: 8)
    wait(for: [settledExpectation], timeout: 8)
    apply([.navigation(NativelyNavigationCommand(action: 4, identity: bIdentity,
      outcome: 0, actualRevision: 1))], "B settlement acknowledgement")
    let bOwner = try XCTUnwrap(host.pageNavigators[3])
    let bRoute = try XCTUnwrap(bOwner.controller.viewControllers.first)
    let bContent = try XCTUnwrap(host.registry[5] as? UILabel)
    XCTAssertTrue(bRoute.view.window === window)
    XCTAssertTrue(bContent.window === window)

    // Establish a genuinely presented old-A/B baseline before replacement.
    let baselineDisplay = expectation(description: "retired A and B displayed")
    var baselineFrames = 0
    observer.onFrame = {
      baselineFrames += 1
      if baselineFrames == 2 {
        capture("old-A-retired-displayed")
        baselineDisplay.fulfill()
      }
    }
    observer.start()
    wait(for: [baselineDisplay], timeout: 8)

    var precontentDisplayFrames = 0
    observer.onFrame = {
      guard host.registry[2] == nil, host.registry[8] == nil else { return }
      precontentDisplayFrames += 1
      if precontentDisplayFrames <= 4 {
        capture("replacement-precontent-display-\(precontentDisplayFrames)")
      }
    }

    // This is the first ordinary replacement commit. It removes old A before
    // the later Navigator prepare and measured contentReady transactions exist.
    apply([
      .removeChild(parentId: 1, childId: 2),
      .deleteNode(id: 2),
      .createNode(id: 6, viewType: "UIView"),
      .setFrame(id: 6, x: 0, y: 0, width: 200, height: 400),
      .registerEvent(id: 6, eventType: "navigation"),
      .insertChild(parentId: 1, childId: 6, index: 0),
    ], "A ordinary replacement")
    let newA = try XCTUnwrap(host.registry[6])
    XCTAssertNil(oldA.superview)
    XCTAssertFalse(newA === oldA)
    XCTAssertTrue(newA.superview === boundary)
    XCTAssertTrue(newA.window === window)
    XCTAssertTrue(newA.subviews.isEmpty)
    XCTAssertEqual(boundary.subviews.count, 2)
    XCTAssertTrue(host.pageNavigators[3] === bOwner)
    XCTAssertTrue(host.registry[5] === bContent)
    XCTAssertTrue(bContent.window === window)
    capture("replacement-after-first-native-batch")

    metricsExpectation = expectation(description: "A actual native metrics")
    settledExpectation = expectation(description: "A native settlement")
    measuredGeneration = nil
    let aIdentity = navigation(6)
    var aRootDetachedAtReady = false
    runtimeFrameWork = {
      aRootDetachedAtReady = host.registry[7]?.window == nil
      let generation = measuredGeneration ?? 0
      apply([
        .createNode(id: 8, viewType: "UILabel"),
        .setFrame(id: 7, x: 0, y: 0, width: 200, height: 400),
        .setFrame(id: 8, x: 0, y: 0, width: 200, height: 400),
        .setProperty(id: 8, name: "fontSize", value: .doubleValue(14)),
        .setProperty(id: 8, name: "fontStyle", value: .intValue(0)),
        .setProperty(id: 8, name: "fontWeight", value: .intValue(400)),
        .setProperty(id: 8, name: "text", value: .stringValue("A fresh")),
        .setProperty(id: 8, name: "textDirection", value: .intValue(1)),
        .insertChild(parentId: 7, childId: 8, index: 0),
        .navigation(NativelyNavigationCommand(action: 2, identity: aIdentity,
          presentation: 1, generation: generation)),
        .navigation(NativelyNavigationCommand(action: 3, identity: aIdentity)),
      ], "A content ready and begin")
    }
    // The next framework flush is separate from the replacement commit.
    DispatchQueue.main.async {
      apply([
        .createNode(id: 7, viewType: "UIView"),
        .navigation(NativelyNavigationCommand(action: 1, identity: aIdentity,
          edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page(7))])),
      ], "A prepare on later turn")
    }
    wait(for: [metricsExpectation], timeout: 8)
    XCTAssertTrue(aRootDetachedAtReady)
    let aOwner = try XCTUnwrap(host.pageNavigators[6])
    let aRoute = try XCTUnwrap(aOwner.controller.viewControllers.first)
    XCTAssertTrue(aOwner.controller.parent === root)
    XCTAssertTrue(aRoute.parent === aOwner.controller)
    XCTAssertTrue(aRoute.view.window === window)
    wait(for: [settledExpectation], timeout: 8)
    apply([.navigation(NativelyNavigationCommand(action: 4, identity: aIdentity,
      outcome: 0, actualRevision: 1))], "A settlement acknowledgement")

    observer.stop()
    capture("new-A-coherently-visible")
    XCTAssertGreaterThan(precontentDisplayFrames, 0)
    XCTAssertTrue(host.registry[8]?.window === window)
    XCTAssertTrue(host.pageNavigators[3] === bOwner)
    XCTAssertTrue(host.registry[5] === bContent)
  }

  func testPublicationOpenMatchesDartV5ExternalLiteral() throws {
    // Literal from packages/natively_ffi/test/fixtures/publication_open_v8.hex
    // (v8 adds a u16 count of additional exit roots after the scope kind).
    let fixture = "4e4154560900000001000000390000000d0133000000010000000000000002000000000000000300000000000000000000000000000004000000000000000500000000000000000000"
    let bytes = stride(from: 0, to: fixture.count, by: 2).map { offset in
      let start = fixture.index(fixture.startIndex, offsetBy: offset)
      let end = fixture.index(start, offsetBy: 2)
      return UInt8(fixture[start..<end], radix: 16)!
    }
    XCTAssertEqual(bytes.count, 73)

    let decoder = NativelyWireDecoder()
    let commands = try bytes.withUnsafeBytes { try decoder.decode(buffer: $0) }

    let body = Array(bytes.dropFirst(22))
    let open = try body.withUnsafeBytes { try decoder.decodePublicationOpenBody($0) }
    XCTAssertEqual(open.additionalExitRootIds, [])
    XCTAssertEqual(open.identity.sessionEpoch, 1)
    XCTAssertEqual(open.identity.boundaryNodeId, 2)
    XCTAssertEqual(open.identity.publicationId, 3)
    XCTAssertEqual(open.identity.expectedPublishedGeneration, 0)
    XCTAssertEqual(open.identity.candidateRootId, 4)
    XCTAssertEqual(open.oldRootId, 5)
    XCTAssertEqual(open.scopeKind, 0)
    XCTAssertEqual(commands, [.publicationOpen(open)])
  }

  func testPublicationStageMatchesDartV5ExternalLiteral() throws {
    let fixture = "4e 41 54 56 09 00 00 00 01 00 00 00 9a 00 00 00 0d 02 94 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 01 00 04 00 00 00 00 00 00 00 07 00 00 00 00 00 00 00 08 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 3a 00 00 00 01 04 00 00 00 00 00 00 00 06 00 55 49 56 69 65 77 06 04 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 49 40 00 00 00 00 00 00 4e 40"
    let bytes = fixture.split(separator: " ").compactMap { UInt8($0, radix: 16) }
    XCTAssertEqual(bytes.count, 170)

    let decoder = NativelyWireDecoder()
    let commands = try bytes.withUnsafeBytes { try decoder.decode(buffer: $0) }

    let body = Array(bytes.dropFirst(22))
    let stage = try body.withUnsafeBytes { try decoder.decodePublicationStageBody($0) }
    XCTAssertEqual(stage.identity.sessionEpoch, 1)
    XCTAssertEqual(stage.identity.boundaryNodeId, 2)
    XCTAssertEqual(stage.identity.publicationId, 3)
    XCTAssertEqual(stage.identity.candidateRootId, 4)
    XCTAssertEqual(stage.revision, 1)
    XCTAssertEqual(stage.requirements.count, 1)
    XCTAssertEqual(stage.requirements[0].navigatorNodeId, 4)
    XCTAssertEqual(stage.requirements[0].presentationId, 7)
    XCTAssertEqual(stage.requirements[0].contentRootId, 8)
    XCTAssertEqual(stage.requirements[0].metricsGeneration, 1)
    XCTAssertEqual(stage.mutations.count, 2)
    XCTAssertEqual(commands, [.publicationStage(stage)])

    for length in 0..<body.count {
      let truncated = Array(body.prefix(length))
      XCTAssertThrowsError(try truncated.withUnsafeBytes {
        try decoder.decodePublicationStageBody($0)
      }, "Truncated STAGE body accepted at \(length) bytes")
    }
    var trailing = body
    trailing.append(0)
    XCTAssertThrowsError(try trailing.withUnsafeBytes {
      try decoder.decodePublicationStageBody($0)
    }) { error in
      XCTAssertEqual(error as? NativelyWireError, .invalidPublication)
    }
    var malformed = body
    malformed[90] = 0xff
    XCTAssertThrowsError(try malformed.withUnsafeBytes {
      try decoder.decodePublicationStageBody($0)
    }) { error in
      XCTAssertEqual(error as? NativelyWireError, .unknownOpcode)
    }
  }

  func testPublicationPublishMatchesDartV5ExternalLiteral() throws {
    let fixture = "4e 41 54 56 09 00 00 00 01 00 00 00 7e 00 00 00 0d 03 78 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 01 00 00 00 00 00 00 00 04 00 00 00 40 00 00 00 05 02 00 00 00 00 00 00 00 05 00 00 00 00 00 00 00 02 05 00 00 00 00 00 00 00 01 04 00 00 00 00 00 00 00 06 00 55 49 56 69 65 77 03 02 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 00 00 00 00"
    let bytes = fixture.split(separator: " ").compactMap { UInt8($0, radix: 16) }
    let decoder = NativelyWireDecoder()
    XCTAssertEqual(NativelyWireDecoder.abiVersion, 9)
    let commands = try bytes.withUnsafeBytes { try decoder.decode(buffer: $0) }

    let body = Array(bytes.dropFirst(22))
    let publish = try body.withUnsafeBytes { try decoder.decodePublicationPublishBody($0) }
    XCTAssertEqual(publish.identity.sessionEpoch, 1)
    XCTAssertEqual(publish.identity.boundaryNodeId, 2)
    XCTAssertEqual(publish.identity.publicationId, 3)
    XCTAssertEqual(publish.identity.expectedPublishedGeneration, 0)
    XCTAssertEqual(publish.identity.candidateRootId, 4)
    XCTAssertEqual(publish.stageRevision, 1)
    XCTAssertEqual(publish.mutations.count, 4)
    XCTAssertEqual(publish.mutationBytes, Data(body.dropFirst(56)))
    XCTAssertEqual(commands, [.publicationPublish(publish)])

    for length in 0..<body.count {
      let truncated = Array(body.prefix(length))
      XCTAssertThrowsError(try truncated.withUnsafeBytes {
        try decoder.decodePublicationPublishBody($0)
      }, "Truncated PUBLISH body accepted at \(length) bytes")
    }
    var trailing = body
    trailing.append(0)
    XCTAssertThrowsError(try trailing.withUnsafeBytes {
      try decoder.decodePublicationPublishBody($0)
    })
    var malformed = body
    malformed[56] = 0x0d
    XCTAssertThrowsError(try malformed.withUnsafeBytes {
      try decoder.decodePublicationPublishBody($0)
    })
  }

  func testPublicationRecoveryActionsMatchDartV5ExternalLiterals() throws {
    let decoder = NativelyWireDecoder()
    let fixtures: [(String, Int)] = [
      ("4e 41 54 56 09 00 00 00 01 00 00 00 2f 00 00 00 0d 04 29 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00 01", 4),
      ("4e 41 54 56 09 00 00 00 01 00 00 00 2e 00 00 00 0d 05 28 00 00 00 01 00 00 00 00 00 00 00 02 00 00 00 00 00 00 00 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 04 00 00 00 00 00 00 00", 5)
    ]

    for (fixture, action) in fixtures {
      let bytes = fixture.split(separator: " ").compactMap { UInt8($0, radix: 16) }
      XCTAssertEqual(bytes.count, action == 4 ? 63 : 62)
      let commands = try bytes.withUnsafeBytes { try decoder.decode(buffer: $0) }

      let body = Array(bytes.dropFirst(22))
      if action == 4 {
        let abort = try body.withUnsafeBytes { try decoder.decodePublicationAbortBody($0) }
        XCTAssertEqual(abort.identity.sessionEpoch, 1)
        XCTAssertEqual(abort.identity.boundaryNodeId, 2)
        XCTAssertEqual(abort.identity.publicationId, 3)
        XCTAssertEqual(abort.identity.expectedPublishedGeneration, 0)
        XCTAssertEqual(abort.identity.candidateRootId, 4)
        XCTAssertEqual(abort.reason, 1)
        XCTAssertEqual(commands, [.publicationAbort(abort)])
      } else {
        let query = try body.withUnsafeBytes { try decoder.decodePublicationQueryStatusBody($0) }
        XCTAssertEqual(query.sessionEpoch, 1)
        XCTAssertEqual(query.boundaryNodeId, 2)
        XCTAssertEqual(query.publicationId, 3)
        XCTAssertEqual(query.expectedPublishedGeneration, 0)
        XCTAssertEqual(query.candidateRootId, 4)
        XCTAssertEqual(commands, [.publicationQueryStatus(query)])
      }

      for length in 0..<body.count {
        let truncated = Array(body.prefix(length))
        XCTAssertThrowsError(try truncated.withUnsafeBytes {
          if action == 4 { _ = try decoder.decodePublicationAbortBody($0) }
          else { _ = try decoder.decodePublicationQueryStatusBody($0) }
        })
      }
      var trailing = body
      trailing.append(0)
      XCTAssertThrowsError(try trailing.withUnsafeBytes {
        if action == 4 { _ = try decoder.decodePublicationAbortBody($0) }
        else { _ = try decoder.decodePublicationQueryStatusBody($0) }
      })
    }
  }

  @MainActor
  func testExternalPublicationHandoffUsesTheRealSceneAndEventPath() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let container = UIViewController()
    root.addChild(container)
    container.view.frame = root.view.bounds
    root.view.addSubview(container.view)
    container.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = container.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      sRetirementEvent = nil
      host.reset()
      container.willMove(toParent: nil)
      container.view.removeFromSuperview()
      container.removeFromParent()
    }

    func apply(_ bytes: Data) -> NativelyWireError {
      bytes.withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    XCTAssertEqual(apply(buildBatchBuffer(commands: [
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .setFrame(id: 100, x: 0, y: 0, width: 300, height: 400),
      .setFrame(id: 101, x: 0, y: 0, width: 300, height: 400),
      .insertChild(parentId: 100, childId: 101, index: 0),
    ])), .ok)
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let boundary = try XCTUnwrap(host.registry[100])
    let old = try XCTUnwrap(host.registry[101])
    XCTAssertTrue(boundary.window === window)

    let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 102)
    let open = NativelyPublicationOpen(identity: identity, oldRootId: 101, scopeKind: 0)
    let staged: [NativelyCommand] = [
      .createNode(id: 102, viewType: "UIView"),
      .setFrame(id: 102, x: 0, y: 0, width: 300, height: 400),
    ]
    let stage = NativelyPublicationStage(identity: identity, revision: 1,
      requirements: [], mutations: staged)
    let final: [NativelyCommand] = [
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ] + staged + [.insertChild(parentId: 100, childId: 102, index: 0)]
    let finalBytes = Data(buildBatchBuffer(commands: final).dropFirst(16))
    let publish = NativelyPublicationPublish(identity: identity, stageRevision: 1,
      mutationBytes: finalBytes, mutations: final)

    var events: [Data] = []
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "publication" { events.append(bytes) }
    }

    var malformed = publicationPacket(.publicationOpen(open))
    malformed.removeLast()
    XCTAssertEqual(apply(malformed), .invalidLength)
    XCTAssertNil(host.registry[102])
    XCTAssertTrue(old.superview === boundary)

    XCTAssertEqual(apply(publicationPacket(.publicationOpen(open))), .ok)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(old.accessibilityElementsHidden)

    var malformedStage = publicationPacket(.publicationStage(stage))
    malformedStage.removeLast()
    XCTAssertEqual(apply(malformedStage), .invalidLength)
    XCTAssertNil(host.registry[102])
    XCTAssertTrue(old.superview === boundary)

    XCTAssertEqual(apply(publicationPacket(.publicationStage(stage))), .ok)
    let candidate = try XCTUnwrap(host.registry[102])
    XCTAssertTrue(candidate.window === window)
    XCTAssertTrue(candidate.superview?.isHidden ?? false)
    XCTAssertEqual(events, [NativelyPublicationEvents.drawable(identity, revision: 1)])

    var malformedPublish = publicationPacket(.publicationPublish(publish))
    malformedPublish.removeLast()
    XCTAssertEqual(apply(malformedPublish), .invalidLength)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(candidate.superview?.isHidden ?? false)

    XCTAssertEqual(apply(publicationPacket(.publicationPublish(publish))), .ok)
    XCTAssertTrue(host.registry[102] === candidate)
    XCTAssertTrue(candidate.superview === boundary)
    XCTAssertNil(host.registry[101])
    XCTAssertEqual(events.last, NativelyPublicationEvents.published(identity, revision: 1))
    XCTAssertEqual(apply(publicationPacket(.publicationPublish(publish))), .ok)
    XCTAssertEqual(apply(publicationPacket(.publicationQueryStatus(identity))), .ok)
    XCTAssertEqual(events.suffix(2).first, NativelyPublicationEvents.status(identity,
      revision: 1, phase: 4))
    XCTAssertEqual(events.last, NativelyPublicationEvents.published(identity, revision: 1))

    let successor = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 1,
      candidateRootId: 103)
    let nextOpen = NativelyPublicationOpen(identity: successor, oldRootId: 102,
      scopeKind: 0)
    XCTAssertEqual(apply(publicationPacket(.publicationOpen(nextOpen))), .ok)
    XCTAssertEqual(apply(publicationPacket(.publicationQueryStatus(successor))), .ok)
    XCTAssertEqual(events.last, NativelyPublicationEvents.status(successor,
      revision: 0, phase: 0))
    XCTAssertTrue(host.registry[102] === candidate)
    XCTAssertTrue(candidate.superview === boundary)

    let abort = NativelyPublicationAbort(identity: successor, reason: 0)
    XCTAssertEqual(apply(publicationPacket(.publicationAbort(abort))), .ok)
    XCTAssertEqual(events.last, NativelyPublicationEvents.aborted(successor,
      revision: 0, superseded: false))
    XCTAssertEqual(apply(publicationPacket(.publicationQueryStatus(successor))), .ok)
    XCTAssertEqual(Array(events.suffix(2)), [
      NativelyPublicationEvents.status(successor, revision: 0, phase: 5),
      NativelyPublicationEvents.aborted(successor, revision: 0, superseded: false),
    ])
    XCTAssertTrue(candidate.superview === boundary)

    let unknown = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 99, expectedPublishedGeneration: 1,
      candidateRootId: 199)
    XCTAssertEqual(apply(publicationPacket(.publicationQueryStatus(unknown))), .ok)
    XCTAssertEqual(events.last, NativelyPublicationEvents.status(unknown,
      revision: 0, phase: 8))

    host.reset()
    XCTAssertEqual(apply(publicationPacket(.publicationOpen(open))),
      .publicationStaleEpoch)
    XCTAssertEqual(apply(publicationPacket(.publicationStage(stage))),
      .publicationStaleEpoch)
    XCTAssertEqual(apply(publicationPacket(.publicationPublish(publish))),
      .publicationStaleEpoch)
    XCTAssertEqual(apply(publicationPacket(.publicationAbort(abort))),
      .publicationStaleEpoch)
    XCTAssertEqual(apply(publicationPacket(.publicationQueryStatus(successor))),
      .publicationStaleEpoch)
  }

  @MainActor
  func testPublicationStagingCompartmentReceivesUIKitAppearanceAtRealBounds() throws {
    let scene = try requireActiveScene()
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let root = UIViewController()
    window.rootViewController = root
    window.makeKeyAndVisible()
    root.loadViewIfNeeded()

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
      window.isHidden = true
      previousKey?.makeKeyAndVisible()
    }

    let boundary = UIView(frame: root.view.bounds)
    root.view.addSubview(boundary)
    let compartment = UIView(frame: root.view.bounds)
    compartment.isHidden = true
    boundary.addSubview(compartment)

    let owner = try NativelyPageNavigation(host: host, container: compartment,
      epoch: host.navigationEpoch, navigator: 999)
    let route = StagedAppearanceProbe()
    owner.controller.setViewControllers([route], animated: false)
    route.loadViewIfNeeded()
    compartment.layoutIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))

    XCTAssertEqual(route.view.safeAreaInsets, root.view.safeAreaInsets)

    XCTAssertTrue(owner.controller.parent === root)
    XCTAssertTrue(route.view.window === window)
    XCTAssertEqual(route.view.bounds.size, compartment.bounds.size)
    XCTAssertTrue(route.appeared,
      "The actual staged navigation owner needs UIKit appearance preparation")
  }

  @MainActor
  func testPublicationNoSlotThenZeroOldInsertionPreservesSiblingInScene() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let containing = UIViewController()
    root.addChild(containing)
    containing.view.frame = root.view.bounds
    root.view.addSubview(containing.view)
    containing.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = containing.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      sRetirementEvent = nil
      host.reset()
      containing.willMove(toParent: nil)
      containing.view.removeFromSuperview()
      containing.removeFromParent()
    }
    func apply(_ commands: [NativelyCommand]) {
      let packet = buildBatchBuffer(commands: commands)
      packet.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    }
    func applyPublication(_ command: NativelyCommand) -> NativelyWireError {
      publicationPacket(command).withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    func publish(_ identity: NativelyPublicationIdentity,
                 _ mutations: [NativelyCommand]) -> NativelyPublicationPublish {
      let packet = buildBatchBuffer(commands: mutations)
      return NativelyPublicationPublish(identity: identity, stageRevision: 1,
        mutationBytes: Data(packet.dropFirst(16)), mutations: mutations)
    }
    var publicationEvents: [Data] = []
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "publication" { publicationEvents.append(bytes) }
    }

    apply([
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 300),
      .setFrame(id: 101, x: 0, y: 0, width: 320, height: 220),
      .setFrame(id: 102, x: 0, y: 250, width: 100, height: 50),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .registerEvent(id: 101, eventType: "onTap"),
      .registerEvent(id: 102, eventType: "onPressed"),
    ])
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let boundary = try XCTUnwrap(host.registry[100])
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[102])

    let removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 0)
    XCTAssertEqual(applyPublication(.publicationOpen(NativelyPublicationOpen(identity: removal,
      oldRootId: 101, scopeKind: 0))), .ok)
    XCTAssertEqual(applyPublication(.publicationStage(NativelyPublicationStage(identity: removal,
      revision: 1, requirements: [], mutations: []))), .ok)
    XCTAssertTrue(host.isPublicationDrawable(removal, revision: 1))
    XCTAssertEqual(publicationEvents.last,
      NativelyPublicationEvents.drawable(removal, revision: 1))
    XCTAssertEqual(boundary.frame.height, 300)
    XCTAssertEqual(sibling.frame.origin.y, 250)
    XCTAssertEqual(applyPublication(.publicationPublish(publish(removal, [
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 50),
      .setFrame(id: 999, x: 0, y: 0, width: 100, height: 50),
      .unregisterEvent(id: 101, eventType: "onTap"),
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ]))), .publicationScopeMismatch)
    XCTAssertEqual(boundary.frame.height, 300)
    XCTAssertEqual(sibling.frame.origin.y, 250)
    XCTAssertTrue(old.superview === boundary)

    XCTAssertEqual(applyPublication(.publicationPublish(publish(removal, [
      .unregisterEvent(id: 101, eventType: "onTap"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 50),
      .setFrame(id: 102, x: 0, y: 0, width: 100, height: 50),
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ]))), .ok)
    XCTAssertEqual(publicationEvents.last,
      NativelyPublicationEvents.published(removal, revision: 1))
    XCTAssertNil(host.registry[101])
    XCTAssertNil(old.superview)
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertTrue(host.registry[100] === boundary)
    XCTAssertTrue(host.registry[102] === sibling)
    XCTAssertEqual(boundary.frame.height, 50)
    XCTAssertEqual(sibling.frame.origin.y, 0)
    XCTAssertEqual(old.gestureRecognizers?.count ?? 0, 0)
    XCTAssertEqual(host.triggerEvent(nodeId: 101, eventType: "onTap"), -1)
    XCTAssertEqual(host.triggerEvent(nodeId: 102, eventType: "onPressed"), 0)

    let insertion = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 1,
      candidateRootId: 103)
    XCTAssertEqual(applyPublication(.publicationOpen(NativelyPublicationOpen(identity: insertion,
      oldRootId: 0, scopeKind: 0))), .ok)
    let staged: [NativelyCommand] = [
      .createNode(id: 103, viewType: "UIView"),
      .setFrame(id: 103, x: 0, y: 0, width: 320, height: 50),
    ]
    XCTAssertEqual(applyPublication(.publicationStage(NativelyPublicationStage(identity: insertion,
      revision: 1, requirements: [], mutations: staged))), .ok)
    XCTAssertTrue(host.isPublicationDrawable(insertion, revision: 1))
    XCTAssertEqual(publicationEvents.last,
      NativelyPublicationEvents.drawable(insertion, revision: 1))
    XCTAssertEqual(applyPublication(.publicationPublish(publish(insertion, staged + [
      .insertChild(parentId: 100, childId: 103, index: 1),
    ]))), .ok)
    XCTAssertEqual(publicationEvents.last,
      NativelyPublicationEvents.published(insertion, revision: 1))
    XCTAssertTrue(host.registry[103]?.superview === boundary)
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertTrue(boundary.subviews.first === sibling)
  }

  @MainActor
  func testPublicationNoSlotScrollRemovalUsesRetainedContentOwnerInScene() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()
    let containing = UIViewController()
    root.addChild(containing)
    containing.view.frame = root.view.bounds
    root.view.addSubview(containing.view)
    containing.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = containing.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
      containing.willMove(toParent: nil)
      containing.view.removeFromSuperview()
      containing.removeFromParent()
    }
    func apply(_ commands: [NativelyCommand]) {
      buildBatchBuffer(commands: commands).withUnsafeBytes {
        XCTAssertEqual(host.applyMutations(buffer: $0), .ok)
      }
    }
    func publication(_ command: NativelyCommand) -> NativelyWireError {
      publicationPacket(command).withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    apply([
      .createNode(id: 100, viewType: "UIScrollView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 100),
      .setProperty(id: 100, name: "contentHeight", value: .doubleValue(200)),
      .setFrame(id: 101, x: 0, y: 0, width: 320, height: 100),
      .setFrame(id: 102, x: 0, y: 100, width: 100, height: 100),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .registerEvent(id: 101, eventType: "onTap"),
      .registerEvent(id: 102, eventType: "onPressed"),
    ])
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let scroll = try XCTUnwrap(host.registry[100] as? NativelyScrollView)
    let content = scroll.contentContainer
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[102])
    let removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 0)
    host.eventDispatcher = retirementEventDispatcher
    XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
      oldRootId: 101, scopeKind: 0))), .ok)
    XCTAssertEqual(publication(.publicationStage(NativelyPublicationStage(identity: removal,
      revision: 1, requirements: [], mutations: []))), .ok)
    XCTAssertTrue(host.isPublicationDrawable(removal, revision: 1))
    XCTAssertTrue(old.superview === content)
    XCTAssertEqual(sibling.frame.origin.y, 100)
    let mutations: [NativelyCommand] = [
      .unregisterEvent(id: 101, eventType: "onTap"),
      .setProperty(id: 100, name: "contentHeight", value: .doubleValue(100)),
      .setFrame(id: 102, x: 0, y: 0, width: 100, height: 100),
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ]
    let packet = buildBatchBuffer(commands: mutations)
    XCTAssertEqual(publication(.publicationPublish(NativelyPublicationPublish(identity: removal,
      stageRevision: 1, mutationBytes: Data(packet.dropFirst(16)), mutations: mutations))), .ok)
    XCTAssertTrue(host.registry[100] === scroll)
    XCTAssertTrue(scroll.contentContainer === content)
    XCTAssertTrue(host.registry[102] === sibling)
    XCTAssertTrue(sibling.superview === content)
    XCTAssertTrue(content.subviews.first === sibling)
    XCTAssertEqual(sibling.frame.origin.y, 0)
    XCTAssertEqual(scroll.contentSize.height, 100)
    XCTAssertNil(old.superview)
    XCTAssertNil(host.registry[101])
    XCTAssertEqual(old.gestureRecognizers?.count ?? 0, 0)
    XCTAssertEqual(host.triggerEvent(nodeId: 101, eventType: "onTap"), -1)
    XCTAssertEqual(host.triggerEvent(nodeId: 102, eventType: "onPressed"), 0)
  }

  // ADR-0026 lazy-viewport entry amendment (accepted 2026-10-18).
  @MainActor
  func testPublicationNoSlotScrollRemovalAdmitsTrailingLazyEntries() throws {
    try runNoSlotEntryScenario(scrollBoundary: true)
  }

  @MainActor
  func testPublicationNoSlotNonScrollRemovalRejectsEntries() throws {
    try runNoSlotEntryScenario(scrollBoundary: false)
  }

  @MainActor
  private func runNoSlotEntryScenario(scrollBoundary: Bool) throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()
    let containing = UIViewController()
    root.addChild(containing)
    containing.view.frame = root.view.bounds
    root.view.addSubview(containing.view)
    containing.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = containing.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
      containing.willMove(toParent: nil)
      containing.view.removeFromSuperview()
      containing.removeFromParent()
    }
    func apply(_ commands: [NativelyCommand]) {
      buildBatchBuffer(commands: commands).withUnsafeBytes {
        XCTAssertEqual(host.applyMutations(buffer: $0), .ok)
      }
    }
    func publication(_ command: NativelyCommand) -> NativelyWireError {
      publicationPacket(command).withUnsafeBytes { host.applyMutations(buffer: $0) }
    }

    apply([
      .createNode(id: 100, viewType: scrollBoundary ? "UIScrollView" : "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 200),
      .setFrame(id: 101, x: 0, y: 0, width: 320, height: 100),
      .setFrame(id: 102, x: 0, y: 100, width: 320, height: 100),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .registerEvent(id: 101, eventType: "onTap"),
      .registerEvent(id: 102, eventType: "onPressed"),
    ] + (scrollBoundary
      ? [.setProperty(id: 100, name: "contentHeight", value: .doubleValue(200))]
      : []))
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let boundary = try XCTUnwrap(host.registry[100])
    let childOwner = (boundary as? NativelyScrollView)?.contentContainer ?? boundary
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[102])
    let removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 0)
    host.eventDispatcher = retirementEventDispatcher
    XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
      oldRootId: 101, scopeKind: 0))), .ok)
    XCTAssertEqual(publication(.publicationStage(NativelyPublicationStage(identity: removal,
      revision: 1, requirements: [], mutations: []))), .ok)
    XCTAssertTrue(host.isPublicationDrawable(removal, revision: 1))

    func publish(_ mutations: [NativelyCommand]) -> NativelyWireError {
      let packet = buildBatchBuffer(commands: mutations)
      return publication(.publicationPublish(NativelyPublicationPublish(identity: removal,
        stageRevision: 1, mutationBytes: Data(packet.dropFirst(16)), mutations: mutations)))
    }
    let removeOld: [NativelyCommand] = [
      .unregisterEvent(id: 101, eventType: "onTap"),
      .setFrame(id: 102, x: 0, y: 0, width: 320, height: 100),
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ]
    let createEntry: [NativelyCommand] = [
      .createNode(id: 103, viewType: "UIView"),
      .createNode(id: 104, viewType: "UIButton"),
      .setFrame(id: 103, x: 0, y: 100, width: 320, height: 100),
      .setFrame(id: 104, x: 0, y: 0, width: 320, height: 100),
      .registerEvent(id: 104, eventType: "onPressed"),
    ]
    let nestEntry: [NativelyCommand] = [.insertChild(parentId: 103, childId: 104, index: 0)]

    func assertUnchanged(_ file: StaticString = #filePath, _ line: UInt = #line) {
      XCTAssertTrue(old.superview === childOwner, file: file, line: line)
      XCTAssertTrue(sibling.superview === childOwner, file: file, line: line)
      XCTAssertEqual(sibling.frame.origin.y, 100, file: file, line: line)
      XCTAssertNil(host.registry[103], file: file, line: line)
      XCTAssertNil(host.registry[104], file: file, line: line)
    }

    if !scrollBoundary {
      XCTAssertEqual(publish(removeOld + createEntry + nestEntry +
        [.insertChild(parentId: 100, childId: 103, index: 1)]), .publicationScopeMismatch)
      assertUnchanged()
      return
    }

    let entryAt1: [NativelyCommand] = [.insertChild(parentId: 100, childId: 103, index: 1)]
    let entryAt0: [NativelyCommand] = [.insertChild(parentId: 100, childId: 103, index: 0)]
    let entryAt2: [NativelyCommand] = [.insertChild(parentId: 100, childId: 103, index: 2)]
    let navigationEvent: [NativelyCommand] = [.registerEvent(id: 103, eventType: "navigation")]
    let retainedExit: [NativelyCommand] = [.removeChild(parentId: 100, childId: 102)]
    let retainedMove: [NativelyCommand] = [.moveChild(parentId: 100, childId: 102, newIndex: 1)]
    let entry: [NativelyCommand] = createEntry + nestEntry

    var negatives: [(String, [NativelyCommand], NativelyWireError)] = []
    negatives.append(("leading entry", removeOld + entry + entryAt0, .publicationScopeMismatch))
    negatives.append(("entry beyond trailing slot", removeOld + entry + entryAt2, .publicationScopeMismatch))
    negatives.append(("unattached entry", removeOld + createEntry + entryAt1, .invalidPublication))
    negatives.append(("navigation event", removeOld + entry + navigationEvent + entryAt1,
                      .publicationScopeMismatch))
    negatives.append(("entry before removal", entry + entryAt2 + removeOld, .publicationScopeMismatch))
    negatives.append(("retained exit", removeOld + retainedExit + entry + entryAt0,
                      .publicationScopeMismatch))
    negatives.append(("retained reorder", removeOld + entry + entryAt1 + retainedMove, .invalidPublication))
    for (name, mutations, expected) in negatives {
      XCTAssertEqual(publish(mutations), expected, name)
      assertUnchanged()
    }

    XCTAssertEqual(publish(removeOld + entry + entryAt1), .ok)
    let entryView = try XCTUnwrap(host.registry[103])
    let entryButton = try XCTUnwrap(host.registry[104])
    // The deleted view may be recycled; only its published slot must be gone.
    XCTAssertNil(host.registry[101])
    XCTAssertTrue(old.superview !== childOwner || old === entryView || old === entryButton)
    XCTAssertEqual(childOwner.subviews.filter { $0 === sibling || $0 === entryView }, [sibling, entryView])
    XCTAssertEqual(sibling.frame.origin.y, 0)
    XCTAssertEqual(entryView.frame.origin.y, 100)
    XCTAssertTrue(entryButton.superview === entryView)
    XCTAssertEqual(host.triggerEvent(nodeId: 101, eventType: "onTap"), -1)
    XCTAssertEqual(host.triggerEvent(nodeId: 102, eventType: "onPressed"), 0)
    XCTAssertEqual(host.triggerEvent(nodeId: 104, eventType: "onPressed"), 0)
  }

  @MainActor
  func testPublicationNestedScrollEntriesPublishAtomically() throws {
    try runNestedScrollEntries(overlap: false)
    try runNestedScrollEntries(overlap: true)
  }

  @MainActor
  func testPublicationDeclaredRetainedExitsRetireBeforeHandoff() throws {
    try runNestedScrollEntries(overlap: false, retainedExit: true)
  }

  @MainActor
  private func runNestedScrollEntries(overlap: Bool, retainedExit: Bool = false) throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()
    let containing = UIViewController()
    root.addChild(containing)
    containing.view.frame = root.view.bounds
    root.view.addSubview(containing.view)
    containing.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = containing.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
      containing.willMove(toParent: nil)
      containing.view.removeFromSuperview()
      containing.removeFromParent()
    }
    func apply(_ commands: [NativelyCommand]) {
      buildBatchBuffer(commands: commands).withUnsafeBytes {
        XCTAssertEqual(host.applyMutations(buffer: $0), .ok)
      }
    }
    func publication(_ command: NativelyCommand) -> NativelyWireError {
      publicationPacket(command).withUnsafeBytes { host.applyMutations(buffer: $0) }
    }

    apply([
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIScrollView"),
      .createNode(id: 105, viewType: "UIButton"),
      .createNode(id: 106, viewType: "UIButton"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 200),
      .setFrame(id: 101, x: 0, y: 0, width: 320, height: 100),
      .setFrame(id: 102, x: 0, y: 100, width: 320, height: 100),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .registerEvent(id: 101, eventType: "onTap"),
      .insertChild(parentId: 102, childId: 105, index: 0),
      .insertChild(parentId: 102, childId: 106, index: 1),
      .setFrame(id: 105, x: 0, y: 0, width: 320, height: 40),
      .setFrame(id: 106, x: 0, y: 40, width: 320, height: 40),
      .registerEvent(id: 105, eventType: "onPressed"),
      .setProperty(id: 102, name: "contentHeight", value: .doubleValue(400)),
    ])
    apply([.createNode(id: 199, viewType: "UIView")])
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let boundary = try XCTUnwrap(host.registry[100])
    let childOwner = (boundary as? NativelyScrollView)?.contentContainer ?? boundary
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[102])
    let scroll = try XCTUnwrap(sibling as? NativelyScrollView)
    let first = try XCTUnwrap(host.registry[105])
    let last = try XCTUnwrap(host.registry[106])
    first.isAccessibilityElement = true
    first.accessibilityLabel = "Retained first result"
    var removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 0)
    host.eventDispatcher = retirementEventDispatcher
    if retainedExit {
      for invalid in [UInt64(999), 199, 100, 101, 102] {
        XCTAssertNotEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
          oldRootId: 101, scopeKind: 0, additionalExitRootIds: [invalid]))), .ok)
        XCTAssertFalse(first.accessibilityElementsHidden)
        XCTAssertTrue(old.superview === childOwner)
        XCTAssertEqual(scroll.contentContainer.subviews, [first, last])
      }
      (first as? UIButton)?.isHighlighted = true
      XCTAssertNotEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
        oldRootId: 101, scopeKind: 0, additionalExitRootIds: [105]))), .ok)
      (first as? UIButton)?.isHighlighted = false
      XCTAssertFalse(first.accessibilityElementsHidden)
    }
    XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
      oldRootId: 101, scopeKind: 0,
      additionalExitRootIds: retainedExit ? [105] : []))), .ok)
    XCTAssertEqual(publication(.publicationStage(NativelyPublicationStage(identity: removal,
      revision: 1, requirements: [], mutations: []))), .ok)
    XCTAssertTrue(host.isPublicationDrawable(removal, revision: 1))
    if retainedExit {
      XCTAssertTrue(first.accessibilityElementsHidden)
      var retirementDeliveredEventCount = 0
      sRetirementEvent = { name, _ in
        if name == "onPressed" { retirementDeliveredEventCount += 1 }
      }
      defer { sRetirementEvent = nil }
      (first as? UIButton)?.sendActions(for: .touchUpInside)
      XCTAssertEqual(retirementDeliveredEventCount, 0)
      let mutations: [NativelyCommand] = [
        .unregisterEvent(id: 101, eventType: "onTap"),
        .unregisterEvent(id: 105, eventType: "onPressed"),
        .removeChild(parentId: 100, childId: 101),
        .removeChild(parentId: 102, childId: 105),
        .deleteNode(id: 101), .deleteNode(id: 105),
        .setFrame(id: 102, x: 0, y: 0, width: 320, height: 200),
        .setFrame(id: 106, x: 0, y: 0, width: 320, height: 40),
        .createNode(id: 103, viewType: "UIButton"),
        .setFrame(id: 103, x: 0, y: 40, width: 320, height: 40),
        .registerEvent(id: 103, eventType: "onPressed"),
        .insertChild(parentId: 102, childId: 103, index: 1),
      ]
      func publish(_ commands: [NativelyCommand]) -> NativelyWireError {
        publication(.publicationPublish(NativelyPublicationPublish(identity: removal,
          stageRevision: 1, mutationBytes: Data(buildBatchBuffer(commands: commands).dropFirst(16)),
          mutations: commands)))
      }
      XCTAssertNotEqual(publish(mutations + [.setFrame(id: 199, x: 0, y: 0, width: 1, height: 1)]), .ok)
      XCTAssertTrue(host.registry[101] === old)
      XCTAssertTrue(host.registry[105] === first)
      XCTAssertNil(host.registry[103])
      XCTAssertEqual(publication(.publicationAbort(NativelyPublicationAbort(identity: removal, reason: 1))), .ok)
      XCTAssertNotEqual(publish(mutations), .ok)
      XCTAssertTrue(first.accessibilityElementsHidden)
      removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
        boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 0, candidateRootId: 0)
      XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
        oldRootId: 101, scopeKind: 0, additionalExitRootIds: [105]))), .ok)
      XCTAssertEqual(publication(.publicationStage(NativelyPublicationStage(identity: removal,
        revision: 1, requirements: [], mutations: []))), .ok)
      XCTAssertEqual(publish(mutations), .ok)
      XCTAssertTrue(host.registry[102] === scroll)
      XCTAssertTrue(scroll.contentContainer.subviews[0] === last)
      XCTAssertTrue(scroll.contentContainer.subviews[1] === host.registry[103])
      XCTAssertNil(host.registry[105])
      XCTAssertNil(host.registry[101])
      (host.registry[103] as? UIButton)?.sendActions(for: .touchUpInside)
      XCTAssertEqual(retirementDeliveredEventCount, 1)
      return
    }
    // ABI 7 identifies only loading (101) at OPEN; it cannot tell the host
    // that result (105), a currently live sibling, has also left Dart truth.
    XCTAssertTrue(host.isPublicationHeldNode(101))
    XCTAssertTrue(old.accessibilityElementsHidden)
    XCTAssertFalse(host.isPublicationHeldNode(105))
    XCTAssertFalse(first.accessibilityElementsHidden)
    XCTAssertTrue(first.isAccessibilityElement)
    XCTAssertEqual(host.triggerEvent(nodeId: 105, eventType: "onPressed"), 0)

    func publish(_ mutations: [NativelyCommand]) -> NativelyWireError {
      let packet = buildBatchBuffer(commands: mutations)
      return publication(.publicationPublish(NativelyPublicationPublish(identity: removal,
        stageRevision: 1, mutationBytes: Data(packet.dropFirst(16)), mutations: mutations)))
    }
    let removeOld: [NativelyCommand] = [
      .unregisterEvent(id: 101, eventType: "onTap"),
      .setFrame(id: 102, x: 0, y: 0, width: 320, height: 200),
      .removeChild(parentId: 100, childId: 101),
      .deleteNode(id: 101),
    ]
    let createEntry: [NativelyCommand] = [
      .createNode(id: 103, viewType: "UIView"),
      .createNode(id: 104, viewType: "UIButton"),
      .setFrame(id: 103, x: 0, y: 100, width: 320, height: 100),
      .setFrame(id: 104, x: 0, y: 0, width: 320, height: 100),
      .registerEvent(id: 104, eventType: "onPressed"),
    ]
    let nestEntry: [NativelyCommand] = [.insertChild(parentId: 103, childId: 104, index: 0)]

    func assertUnchanged(_ file: StaticString = #filePath, _ line: UInt = #line) {
      XCTAssertTrue(old.superview === childOwner, file: file, line: line)
      XCTAssertTrue(sibling.superview === childOwner, file: file, line: line)
      XCTAssertEqual(sibling.frame.origin.y, 100, file: file, line: line)
      XCTAssertEqual(scroll.contentContainer.subviews, [first, last], file: file, line: line)
      XCTAssertEqual(last.frame.origin.y, 40, file: file, line: line)
      XCTAssertFalse(host.isPublicationHeldNode(105), file: file, line: line)
      XCTAssertFalse(first.accessibilityElementsHidden, file: file, line: line)
      XCTAssertEqual(host.triggerEvent(nodeId: 105, eventType: "onPressed"), 0, file: file, line: line)
      XCTAssertNil(host.registry[103], file: file, line: line)
      XCTAssertNil(host.registry[104], file: file, line: line)
    }

    let entryAt1: [NativelyCommand] = [.insertChild(parentId: 102, childId: 103, index: 1)]
    let navigationEvent: [NativelyCommand] = [.registerEvent(id: 103, eventType: "navigation")]
    let entry: [NativelyCommand] = createEntry + nestEntry

    let removeResult: [NativelyCommand] = [
      .unregisterEvent(id: 105, eventType: "onPressed"),
      .removeChild(parentId: 102, childId: 105),
      .deleteNode(id: 105),
      .setFrame(id: 106, x: 0, y: 0, width: 320, height: 40),
    ]
    // Prove exit compatibility separately from fresh-entry compatibility.
    for (name, commands) in [
      ("retained exit only", removeOld + removeResult),
      ("retained exit with fresh entry", removeOld + removeResult + entry +
        [.insertChild(parentId: 102, childId: 103, index: 0)]),
    ] {
      XCTAssertEqual(publish(commands), .publicationScopeMismatch, name)
      assertUnchanged()
      XCTAssertTrue(host.isPublicationDrawable(removal, revision: 1))
      print("RETAINED_EXIT_PRECEDING_VALIDATOR: \(name) rejected before effects; overlap=\(overlap)")
    }

    let negatives: [(String, [NativelyCommand], NativelyWireError)] = [
      ("ordinary parent", removeOld + entry + [.insertChild(parentId: 100, childId: 103, index: 1)], .publicationScopeMismatch),
      ("foreign parent", removeOld + entry + [.insertChild(parentId: 199, childId: 103, index: 0)], .publicationScopeMismatch),
      ("boundary escape", removeOld + entry + entryAt1 + [.setFrame(id: 199, x: 0, y: 0, width: 10, height: 10)], .publicationScopeMismatch),
      ("presentation owner", removeOld + [.createNode(id: 103, viewType: "AppBarSearch"), .insertChild(parentId: 102, childId: 103, index: 1)], .publicationScopeMismatch),
      ("stale ID", removeOld + [.createNode(id: 105, viewType: "UIButton")], .publicationScopeMismatch),
      ("retained reorder", removeOld + entry + entryAt1 + [.moveChild(parentId: 102, childId: 106, newIndex: 0)], .invalidPublication),
      ("retained reparent", removeOld + entry + entryAt1 + [.insertChild(parentId: 100, childId: 105, index: 1)], .publicationScopeMismatch),
      ("navigation entry", removeOld + entry + navigationEvent + entryAt1, .publicationScopeMismatch),
      ("unattached entry", removeOld + createEntry + entryAt1, .invalidPublication),
    ]
    for (name, mutations, expected) in negatives {
      XCTAssertEqual(publish(mutations), expected, name)
      assertUnchanged()
    }

    if overlap {
      let nested = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
        boundaryNodeId: 102, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 0)
      XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: nested,
        oldRootId: 105, scopeKind: 0))), .ok)
      XCTAssertEqual(publish(removeOld + entry + entryAt1), .publicationScopeMismatch)
      XCTAssertEqual(publication(.publicationAbort(NativelyPublicationAbort(identity: nested, reason: 1))), .ok)
      // The terminal nested hold remains protective; it is not a successful handoff.
      XCTAssertTrue(first.superview === scroll.contentContainer)
      XCTAssertTrue(last.superview === scroll.contentContainer)
      XCTAssertEqual(scroll.contentContainer.subviews.filter { $0 === first || $0 === last }, [first, last])
      XCTAssertNil(host.registry[103])
      XCTAssertNil(host.registry[104])
      return
    }


    XCTAssertEqual(publication(.publicationAbort(NativelyPublicationAbort(identity: removal, reason: 1))), .ok)
    XCTAssertEqual(publish(removeOld + entry + entryAt1), .invalidPublication)
    assertUnchanged()
    removal = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 0, candidateRootId: 0)
    XCTAssertEqual(publication(.publicationOpen(NativelyPublicationOpen(identity: removal,
      oldRootId: 101, scopeKind: 0))), .ok)
    XCTAssertEqual(publication(.publicationStage(NativelyPublicationStage(identity: removal,
      revision: 1, requirements: [], mutations: []))), .ok)
    XCTAssertEqual(publish(removeOld + entry + entryAt1 + [
      .setProperty(id: 102, name: "contentHeight", value: .doubleValue(500)),
      .setFrame(id: 106, x: 0, y: 140, width: 320, height: 40),
    ]), .ok)
    let entryView = try XCTUnwrap(host.registry[103])
    let entryButton = try XCTUnwrap(host.registry[104])
    // The deleted view may be recycled; only its published slot must be gone.
    XCTAssertNil(host.registry[101])
    XCTAssertTrue(old.superview !== childOwner || old === entryView || old === entryButton)
    XCTAssertTrue(scroll === host.registry[102])
    XCTAssertEqual(childOwner.subviews.filter { $0 === sibling || $0 === entryView }, [sibling])
    XCTAssertEqual(scroll.contentContainer.subviews, [first, entryView, last])
    XCTAssertEqual(sibling.frame.origin.y, 0)
    XCTAssertEqual(entryView.frame.origin.y, 100)
    XCTAssertTrue(entryButton.superview === entryView)
    XCTAssertEqual(host.triggerEvent(nodeId: 101, eventType: "onTap"), -1)
    XCTAssertEqual(host.triggerEvent(nodeId: 105, eventType: "onPressed"), 0)
    XCTAssertEqual(host.triggerEvent(nodeId: 104, eventType: "onPressed"), 0)
  }

  @MainActor
  func testPublicationStageKeepsRealCandidateUnpublishedThroughContentReady() throws {
    let wasIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
    UIApplication.shared.isIdleTimerDisabled = true
    defer { UIApplication.shared.isIdleTimerDisabled = wasIdleTimerDisabled }

    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let containingController = UIViewController()
    root.addChild(containingController)
    containingController.view.frame = root.view.bounds
    containingController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    containingController.view.semanticContentAttribute = .forceLeftToRight
    root.view.addSubview(containingController.view)
    containingController.didMove(toParent: root)

    let host = NativelyIosHost()
    host.rootView = containingController.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      sRetirementEvent = nil
      host.reset()
      containingController.willMove(toParent: nil)
      containingController.view.removeFromSuperview()
      containingController.removeFromParent()
    }

    func apply(_ commands: [NativelyCommand]) {
      let batch = buildBatchBuffer(commands: commands)
      batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    }

    apply([
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .createNode(id: 103, viewType: "UITextField"),
      .createNode(id: 113, viewType: "UITextField"),
      .setFrame(id: 100, x: 0, y: 0, width: 320, height: 500),
      .setFrame(id: 101, x: 0, y: 0, width: 320, height: 220),
      .setFrame(id: 102, x: 0, y: 250, width: 100, height: 50),
      .setFrame(id: 103, x: 0, y: 320, width: 200, height: 50),
      .setFrame(id: 113, x: 20, y: 20, width: 200, height: 50),
      .insertChild(parentId: 101, childId: 113, index: 0),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .insertChild(parentId: 100, childId: 103, index: 2),
      .registerEvent(id: 102, eventType: "onPressed"),
    ])
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    let boundary = try XCTUnwrap(host.registry[100])
    boundary.clipsToBounds = true
    boundary.semanticContentAttribute = .forceRightToLeft
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[102] as? UIButton)
    let siblingEditor = try XCTUnwrap(host.registry[103] as? NativelyTextField)
    let oldEditor = try XCTUnwrap(host.registry[113] as? NativelyTextField)
    XCTAssertTrue(oldEditor.becomeFirstResponder())
    let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 104)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: identity, oldRootId: 101, scopeKind: 0)), .ok)

    let firstMutations: [NativelyCommand] = [
      .createNode(id: 104, viewType: "UIView"),
      .createNode(id: 105, viewType: "UIView"),
      .createNode(id: 106, viewType: "UIView"),
      .createNode(id: 107, viewType: "UITextField"),
      .createNode(id: 108, viewType: "UIButton"),
      .createNode(id: 112, viewType: "UIScrollView"),
      .setFrame(id: 104, x: 10, y: 15, width: 300, height: 200),
      .setFrame(id: 105, x: 0, y: 0, width: 300, height: 200),
      .setFrame(id: 106, x: 0, y: 0, width: 300, height: 200),
      .setFrame(id: 107, x: 10, y: 10, width: 150, height: 50),
      .setFrame(id: 108, x: 10, y: 80, width: 150, height: 50),
      .setFrame(id: 112, x: 170, y: 80, width: 100, height: 100),
      .insertChild(parentId: 104, childId: 105, index: 0),
      .insertChild(parentId: 106, childId: 107, index: 0),
      .insertChild(parentId: 106, childId: 108, index: 1),
      .insertChild(parentId: 106, childId: 112, index: 2),
      .registerEvent(id: 108, eventType: "onPressed"),
      .setProperty(id: 108, name: "title", value: .stringValue("Candidate")),
    ]
    func stage(_ revision: UInt64, _ mutations: [NativelyCommand],
               requirements: [NativelyPublicationRequirement] = []) -> NativelyPublicationStage {
      NativelyPublicationStage(identity: identity, revision: revision,
        requirements: requirements, mutations: mutations)
    }
    let first = stage(1, firstMutations)
    let originalSubviews = boundary.subviews.count
    XCTAssertEqual(host.stagePublication(stage(1, firstMutations + [
      .insertChild(parentId: 999, childId: 107, index: 0)
    ])), .invalidPublication)
    XCTAssertNil(host.registry[104])
    XCTAssertEqual(boundary.subviews.count, originalSubviews)
    XCTAssertEqual(host.stagePublication(stage(2, firstMutations)), .invalidPublication)
    XCTAssertEqual(boundary.subviews.count, originalSubviews)
    XCTAssertNil(host.registry[104])
    XCTAssertEqual(host.stagePublication(first), .ok)

    let candidate = try XCTUnwrap(host.registry[104])
    let navigatorView = try XCTUnwrap(host.registry[105])
    let content = try XCTUnwrap(host.registry[106])
    let candidateEditor = try XCTUnwrap(host.registry[107] as? NativelyTextField)
    let candidateButton = try XCTUnwrap(host.registry[108] as? UIButton)
    let candidateScroll = try XCTUnwrap(host.registry[112] as? UIScrollView)
    let compartment = try XCTUnwrap(candidate.superview)
    XCTAssertTrue(compartment.superview === boundary)
    XCTAssertTrue(compartment.window === window)
    XCTAssertTrue(compartment.isHidden)
    XCTAssertFalse(compartment.isUserInteractionEnabled)
    XCTAssertTrue(compartment.accessibilityElementsHidden)
    XCTAssertFalse(compartment.accessibilityViewIsModal)
    XCTAssertTrue(navigatorView.superview === candidate)
    XCTAssertEqual(candidate.frame, CGRect(x: 10, y: 15, width: 300, height: 200))
    XCTAssertNotEqual(candidate.frame, old.frame)
    XCTAssertTrue(compartment.clipsToBounds)
    XCTAssertEqual(candidate.effectiveUserInterfaceLayoutDirection, .rightToLeft)

    let wrongEpoch = NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch + 1,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 104)
    let wrongBoundary = NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 102, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 104)
    let wrongPublication = NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 0,
      candidateRootId: 104)
    let wrongBaseline = NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 1,
      candidateRootId: 104)
    let wrongCandidate = NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 100, publicationId: 1, expectedPublishedGeneration: 0,
      candidateRootId: 109)
    let wrongIdentities: [(NativelyPublicationIdentity, NativelyWireError)] = [
      (wrongEpoch, .publicationStaleEpoch),
      (wrongBoundary, .invalidPublication),
      (wrongPublication, .invalidPublication),
      (wrongBaseline, .invalidPublication),
      (wrongCandidate, .invalidPublication),
    ]
    for (wrong, error) in wrongIdentities {
      XCTAssertEqual(host.stagePublication(NativelyPublicationStage(identity: wrong,
        revision: 2, requirements: [], mutations: [])), error)
    }
    XCTAssertEqual(host.stagePublication(stage(3, [])), .invalidPublication)
    XCTAssertEqual(host.stagePublication(stage(2, [
      .setFrame(id: 104, x: 0, y: 0, width: 321, height: 220)
    ])), .publicationGeometryMismatch)
    XCTAssertEqual(host.stagePublication(stage(2, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105, presentationId: 1,
        contentRootId: 106, metricsGeneration: 1)
    ])), .invalidPublication)
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertTrue(candidate.superview === compartment)
    XCTAssertEqual(boundary.subviews.filter { $0 === compartment }.count, 1)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertFalse(old.isHidden)
    XCTAssertTrue(old.accessibilityElementsHidden)
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertFalse(sibling.accessibilityElementsHidden)
    XCTAssertFalse(candidateEditor.becomeFirstResponder())
    XCTAssertTrue(oldEditor.isFirstResponder)

    XCTAssertEqual(host.stagePublication(first), .ok)
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertTrue(candidate.superview === compartment)
    XCTAssertEqual(boundary.subviews.filter { $0 === compartment }.count, 1)
    XCTAssertEqual(host.stagePublication(stage(1, firstMutations + [
      .setFrame(id: 104, x: 1, y: 0, width: 319, height: 220)
    ])), .invalidPublication)
    XCTAssertEqual(candidate.frame, CGRect(x: 10, y: 15, width: 300, height: 200))

    let navIdentity = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 105, transaction: 1, revision: 0)
    let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
      root: 106, presenter: 0, kind: 0)
    let prepare = NativelyNavigationCommand(action: 1, identity: navIdentity,
      edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)])
    let metrics = expectation(description: "staged route actual metrics")
    let updatedMetrics = expectation(description: "staged route updated metrics")
    var measuredGeneration: UInt64 = 0
    var measuredEnvironment: [UInt8] = []
    var awaitingUpdatedMetrics = false
    var metricsFulfilled = false
    var unexpectedNavigationEvents: [UInt8] = []
    var drawableEvents: [Data] = []
    var applicationTapCount = 0
    var runtimeFrameWork: (() -> Void)?
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "__natively_runtime_frame__" {
        // Generation 1 is the provisional pre-push viewport sample; content
        // readiness is admitted only for authoritative route geometry.
        guard measuredGeneration > 1 else { return }
        let work = runtimeFrameWork
        runtimeFrameWork = nil
        work?()
        return
      }
      if name == "onPressed" {
        applicationTapCount += 1
        return
      }
      if name == "publication" {
        drawableEvents.append(bytes)
        return
      }
      guard name == "navigation", bytes.count > 2 else { return }
      if bytes[2] == 2, bytes.count >= 231 {
        measuredGeneration = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
        measuredEnvironment = Array(bytes[55..<231])
        guard measuredGeneration > 1 else { return }
        if awaitingUpdatedMetrics {
          awaitingUpdatedMetrics = false
          updatedMetrics.fulfill()
        } else if !metricsFulfilled {
          metricsFulfilled = true
          metrics.fulfill()
        }
      } else {
        unexpectedNavigationEvents.append(bytes[2])
      }
    }
    runtimeFrameWork = {
      let ready = NativelyNavigationCommand(action: 2, identity: navIdentity,
        presentation: 1, generation: measuredGeneration)
      XCTAssertEqual(host.stagePublication(stage(3, [.navigation(ready)])), .ok)
    }
    XCTAssertEqual(host.stagePublication(stage(2, [.navigation(prepare)])), .ok)
    let owner = try XCTUnwrap(host.pageNavigators[105])
    XCTAssertTrue(owner.controller.parent === containingController)
    XCTAssertTrue(owner.controller.view.superview === navigatorView)
    wait(for: [metrics], timeout: 8)
    XCTAssertTrue(unexpectedNavigationEvents.isEmpty)
    XCTAssertGreaterThan(measuredGeneration, 0)
    let actualRoute = try XCTUnwrap(owner.controller.topViewController)
    func measuredDouble(_ offset: Int) -> Double {
      let bits = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(measuredEnvironment[offset + $1]) << ($1 * 8)
      }
      return Double(bitPattern: bits)
    }
    XCTAssertEqual(actualRoute.view.bounds.size, CGSize(width: 300, height: 200))
    XCTAssertEqual(measuredEnvironment, host.sampleEnvironment(in: actualRoute.view).encode())
    XCTAssertEqual(measuredDouble(8), Double(actualRoute.view.bounds.width))
    XCTAssertEqual(measuredDouble(16), Double(actualRoute.view.bounds.height))
    XCTAssertEqual(measuredDouble(64), Double(actualRoute.view.safeAreaInsets.left))
    XCTAssertEqual(measuredDouble(72), Double(actualRoute.view.safeAreaInsets.top))
    XCTAssertEqual(measuredDouble(80), Double(actualRoute.view.safeAreaInsets.right))
    XCTAssertEqual(measuredDouble(88), Double(actualRoute.view.safeAreaInsets.bottom))
    XCTAssertEqual(measuredEnvironment[132], 1)
    XCTAssertEqual(actualRoute.view.effectiveUserInterfaceLayoutDirection, .rightToLeft)

    // Route/chrome direction is output; environment direction comes from the
    // host root, including when the root itself changes to RTL.
    containingController.view.semanticContentAttribute = .forceRightToLeft
    XCTAssertEqual(host.sampleEnvironment(in: actualRoute.view).encode()[132], 0)
    XCTAssertEqual(actualRoute.view.effectiveUserInterfaceLayoutDirection, .rightToLeft)
    containingController.view.semanticContentAttribute = .forceLeftToRight
    XCTAssertEqual(host.sampleEnvironment(in: actualRoute.view).encode()[132], 1)
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertTrue(host.registry[106] === content)
    XCTAssertTrue(host.pageNavigators[105] === owner)
    XCTAssertTrue(content.superview === owner.controller.topViewController?.view)
    XCTAssertTrue(owner.controller.topViewController?.view.window === window)
    XCTAssertTrue(drawableEvents.isEmpty)
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 3))
    let begin = NativelyNavigationCommand(action: 3, identity: navIdentity)
    let acknowledge = NativelyNavigationCommand(action: 4, identity: navIdentity,
      outcome: 0, actualRevision: 1)
    XCTAssertEqual(host.stagePublication(stage(4, [.navigation(begin)])), .invalidPublication)
    XCTAssertEqual(host.stagePublication(stage(4, [.navigation(acknowledge)])), .invalidPublication)
    XCTAssertFalse(owner.acceptsControl(begin))
    XCTAssertFalse(owner.acceptsControl(acknowledge))
    XCTAssertTrue(unexpectedNavigationEvents.isEmpty)
    XCTAssertEqual(host.stagePublication(stage(4, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: measuredGeneration)
    ])), .ok)
    XCTAssertTrue(host.isPublicationDrawable(identity, revision: 4))
    XCTAssertEqual(drawableEvents, [NativelyPublicationEvents.drawable(identity, revision: 4)])
    XCTAssertTrue(oldEditor.isFirstResponder)
    let focusedCanonical: [NativelyCommand] = [
      .removeChild(parentId: 100, childId: 101),
      .removeChild(parentId: 101, childId: 113),
      .deleteNode(id: 113),
      .deleteNode(id: 101),
    ] + firstMutations + [
      .insertChild(parentId: 100, childId: 104, index: 0),
    ]
    let focusedPacket = buildBatchBuffer(commands: focusedCanonical)
    XCTAssertEqual(host.publishPublication(NativelyPublicationPublish(identity: identity,
      stageRevision: 4, mutationBytes: Data(focusedPacket.dropFirst(16)),
      mutations: focusedCanonical)),
      .publicationPlatformUnavailable)
    XCTAssertTrue(oldEditor.isFirstResponder)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(candidate.superview === compartment)
    XCTAssertTrue(host.isPublicationDrawable(identity, revision: 4))
    oldEditor.resignFirstResponder()
    XCTAssertTrue(siblingEditor.becomeFirstResponder())
    let firstDrawable = try XCTUnwrap(drawableEvents.first,
      "Staged candidate never reported DRAWABLE")
    func eventUInt64(_ bytes: Data, at offset: Int) -> UInt64 {
      (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[offset + $1]) << ($1 * 8) }
    }
    XCTAssertEqual(firstDrawable.count, 60)
    XCTAssertEqual(Array(firstDrawable[0..<7]), [1, 0, 1, 53, 0, 0, 0])
    XCTAssertEqual(eventUInt64(firstDrawable, at: 7), identity.sessionEpoch)
    XCTAssertEqual(eventUInt64(firstDrawable, at: 15), identity.boundaryNodeId)
    XCTAssertEqual(eventUInt64(firstDrawable, at: 23), identity.publicationId)
    XCTAssertEqual(eventUInt64(firstDrawable, at: 31), identity.expectedPublishedGeneration)
    XCTAssertEqual(eventUInt64(firstDrawable, at: 39), identity.candidateRootId)
    XCTAssertEqual(eventUInt64(firstDrawable, at: 47), 4)
    XCTAssertEqual(Array(firstDrawable[55..<60]), [2, 0, 0, 0, 0])
    XCTAssertEqual(host.stagePublication(stage(4, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: measuredGeneration)
    ])), .ok)
    XCTAssertEqual(drawableEvents.count, 1)
    XCTAssertFalse(host.isPublicationDrawable(wrongEpoch, revision: 4))
    for wrongIdentity in [
      NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
        boundaryNodeId: identity.boundaryNodeId + 1,
        publicationId: identity.publicationId,
        expectedPublishedGeneration: identity.expectedPublishedGeneration,
        candidateRootId: identity.candidateRootId),
      NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
        boundaryNodeId: identity.boundaryNodeId,
        publicationId: identity.publicationId + 1,
        expectedPublishedGeneration: identity.expectedPublishedGeneration,
        candidateRootId: identity.candidateRootId),
      NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
        boundaryNodeId: identity.boundaryNodeId,
        publicationId: identity.publicationId,
        expectedPublishedGeneration: identity.expectedPublishedGeneration + 1,
        candidateRootId: identity.candidateRootId),
      NativelyPublicationIdentity(sessionEpoch: identity.sessionEpoch,
        boundaryNodeId: identity.boundaryNodeId,
        publicationId: identity.publicationId,
        expectedPublishedGeneration: identity.expectedPublishedGeneration,
        candidateRootId: identity.candidateRootId + 1),
    ] {
      XCTAssertFalse(host.isPublicationDrawable(wrongIdentity, revision: 4))
    }
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 3))
    let routeController = try XCTUnwrap(owner.controller.topViewController)
    XCTAssertFalse(owner.edgePopGestureRecognizer?.isEnabled ?? true)
    candidateButton.sendActions(for: .touchUpInside)
    XCTAssertEqual(applicationTapCount, 0)
    candidateScroll.contentSize = CGSize(width: 200, height: 300)
    let stagedScrollHit = boundary.hitTest(CGPoint(x: 200, y: 120), with: nil)
    XCTAssertFalse(stagedScrollHit === candidateScroll)
    XCTAssertFalse(stagedScrollHit?.isDescendant(of: compartment) ?? false)
    XCTAssertEqual(candidateScroll.contentOffset, .zero)
    sibling.sendActions(for: .touchUpInside)
    XCTAssertEqual(applicationTapCount, 1)

    let originalGeneration = measuredGeneration
    let originalRoute = routeController
    awaitingUpdatedMetrics = true
    boundary.frame.size.width = 300
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 4))
    XCTAssertEqual(host.stagePublication(stage(5, [
      .setFrame(id: 104, x: 10, y: 15, width: 280, height: 200),
      .setFrame(id: 105, x: 0, y: 0, width: 280, height: 200),
      .setFrame(id: 106, x: 0, y: 0, width: 280, height: 200),
    ])), .ok)
    containingController.view.layoutIfNeeded()
    compartment.layoutIfNeeded()
    owner.controller.view.layoutIfNeeded()
    routeController.view.layoutIfNeeded()
    wait(for: [updatedMetrics], timeout: 8)
    XCTAssertTrue(unexpectedNavigationEvents.isEmpty)
    XCTAssertGreaterThan(measuredGeneration, originalGeneration)
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 5))
    XCTAssertEqual(candidate.frame, CGRect(x: 10, y: 15, width: 280, height: 200))
    XCTAssertEqual(routeController.view.bounds.size, CGSize(width: 280, height: 200))
    XCTAssertEqual(measuredEnvironment, host.sampleEnvironment(in: routeController.view).encode())
    XCTAssertEqual(measuredDouble(8), Double(routeController.view.bounds.width))
    XCTAssertEqual(measuredDouble(16), Double(routeController.view.bounds.height))
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertTrue(host.registry[106] === content)
    XCTAssertTrue(owner.controller.topViewController === originalRoute)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(siblingEditor.isFirstResponder)
    XCTAssertEqual(host.stagePublication(stage(6, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: originalGeneration)
    ])), .invalidPublication)
    XCTAssertEqual(host.stagePublication(stage(6, [.navigation(
      NativelyNavigationCommand(action: 2, identity: navIdentity,
        presentation: 1, generation: measuredGeneration))])), .ok)
    XCTAssertEqual(host.stagePublication(stage(7, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: measuredGeneration)
    ])), .ok)
    XCTAssertTrue(host.isPublicationDrawable(identity, revision: 7))
    XCTAssertEqual(drawableEvents, [
      NativelyPublicationEvents.drawable(identity, revision: 4),
      NativelyPublicationEvents.drawable(identity, revision: 7),
    ])
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 4))
    let drawableFrame = candidate.frame
    candidate.frame.origin.x += 1
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 7))
    XCTAssertEqual(host.publishPublication(NativelyPublicationPublish(identity: identity,
      stageRevision: 7, mutationBytes: Data(), mutations: [])), .publicationNotDrawable)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(candidate.superview === compartment)
    candidate.frame = drawableFrame
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 7))
    XCTAssertEqual(host.stagePublication(stage(8, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 107,
        metricsGeneration: measuredGeneration)
    ])), .invalidPublication)
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 7))
    XCTAssertEqual(host.stagePublication(stage(8, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: measuredGeneration)
    ])), .ok)
    XCTAssertTrue(host.isPublicationDrawable(identity, revision: 8))
    XCTAssertEqual(drawableEvents.last,
      NativelyPublicationEvents.drawable(identity, revision: 8))
    XCTAssertFalse(candidateEditor.becomeFirstResponder())
    XCTAssertTrue(siblingEditor.isFirstResponder)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertTrue(siblingEditor.becomeFirstResponder())

    apply([
      .createNode(id: 109, viewType: "UIView"),
      .createNode(id: 110, viewType: "UIView"),
      .createNode(id: 111, viewType: "UIView"),
      .setFrame(id: 109, x: 200, y: 400, width: 110, height: 90),
      .setFrame(id: 110, x: 0, y: 0, width: 110, height: 90),
      .setFrame(id: 111, x: 0, y: 0, width: 110, height: 90),
      .insertChild(parentId: 100, childId: 109, index: 3),
    ])
    let bContainer = try XCTUnwrap(host.registry[109])
    let bFirstContent = try XCTUnwrap(host.registry[110])
    let bSecondContent = try XCTUnwrap(host.registry[111])
    let bOwner = try NativelyPageNavigation(host: host, container: bContainer,
      epoch: host.navigationEpoch, navigator: 109)
    var bActive: NativelyNavigationIdentity?
    var bPresentation: UInt64 = 0
    var bGeneration: UInt64 = 0
    var bSettlements = 0
    sRetirementEvent = { name, bytes in
      if name == "__natively_runtime_frame__", let id = bActive,
         bGeneration > 0 {
        let generation = bGeneration
        bGeneration = 0
        do {
          XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 2,
            identity: id, presentation: bPresentation, generation: generation)))
          XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 3,
            identity: id)))
        } catch { XCTFail("B preparation failed: \(error)") }
        return
      }
      guard name == "navigation", bytes.count > 23 else { return }
      let navigator = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(bytes[15 + $1]) << ($1 * 8)
      }
      if navigator == 105, bytes[2] == 2, bytes.count >= 231 {
        // The staged route keeps publishing authoritative metrics; Dart
        // observes them regardless of which navigator is driving input.
        let generation = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
        if generation > 1 {
          measuredGeneration = generation
          measuredEnvironment = Array(bytes[55..<231])
        }
        return
      }
      guard navigator == 109 else { return }
      if bytes[2] == 2 {
        let generation = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
        // Generation 1 is the provisional pre-push sample; only
        // authoritative route geometry admits readiness.
        if generation > 1 { bGeneration = generation }
      } else if bytes[2] == 4 {
        bSettlements += 1
      }
    }
    func waitForB(_ expected: Int) {
      let deadline = Date().addingTimeInterval(8)
      while bSettlements < expected && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertEqual(bSettlements, expected)
    }
    let bFirst = NativelyNavigationPresentation(lifetime: 11, presentation: 11,
      root: 110, presenter: 0, kind: 0)
    let bSecond = NativelyNavigationPresentation(lifetime: 12, presentation: 12,
      root: 111, presenter: 0, kind: 0)
    let bInitialId = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 109, transaction: 1, revision: 0)
    bActive = bInitialId
    bPresentation = 11
    try bOwner.prepare(NativelyNavigationCommand(action: 1, identity: bInitialId,
      edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: bFirst)]))
    waitForB(1)
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 4,
      identity: bInitialId, outcome: 0, actualRevision: 1)))
    let bInitialController = try XCTUnwrap(bOwner.controller.topViewController)
    XCTAssertTrue(bFirstContent.superview === bInitialController.view)

    let bPushId = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 109, transaction: 3, revision: 1)
    bActive = bPushId
    bPresentation = 12
    try bOwner.prepare(NativelyNavigationCommand(action: 1, identity: bPushId,
      edits: [NativelyNavigationEdit(kind: 1, index: 1, incoming: bSecond)]))
    waitForB(2)
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 4,
      identity: bPushId, outcome: 0, actualRevision: 2)))
    XCTAssertTrue(bSecondContent.superview === bOwner.controller.topViewController?.view)

    let bPopId = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 109, transaction: 5, revision: 2)
    bActive = bPopId
    try bOwner.prepare(NativelyNavigationCommand(action: 1, identity: bPopId,
      edits: [NativelyNavigationEdit(kind: 0, index: 1, lifetime: 12,
        oldPresentation: 12)]))
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 3,
      identity: bPopId)))
    waitForB(3)
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 4,
      identity: bPopId, outcome: 0, actualRevision: 3)))
    XCTAssertTrue(bOwner.controller.topViewController === bInitialController)
    XCTAssertTrue(bOwner.controller.parent === containingController)
    XCTAssertTrue(bContainer.superview === boundary)
    XCTAssertTrue(host.registry[110] === bFirstContent)
    XCTAssertTrue(host.registry[111] === bSecondContent)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(candidate.superview === compartment)
    XCTAssertTrue(host.pageNavigators[105] === owner)

    let candidateAfterResize = candidate.frame
    boundary.removeFromSuperview()
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 8))
    XCTAssertEqual(host.stagePublication(stage(9, [])), .publicationPlatformUnavailable)
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertEqual(candidate.frame, candidateAfterResize)
    containingController.view.addSubview(boundary)
    XCTAssertEqual(host.stagePublication(stage(9, [], requirements: [
      NativelyPublicationRequirement(navigatorNodeId: 105,
        presentationId: 1, contentRootId: 106,
        metricsGeneration: measuredGeneration)
    ])), .ok)
    XCTAssertTrue(host.isPublicationDrawable(identity, revision: 9))
    XCTAssertFalse(candidateEditor.becomeFirstResponder())
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertTrue(siblingEditor.becomeFirstResponder())

    let canonical: [NativelyCommand] = [
      .removeChild(parentId: 100, childId: 101),
      .removeChild(parentId: 101, childId: 113),
      .deleteNode(id: 113),
      .deleteNode(id: 101),
    ] + firstMutations.prefix(6) + [
      .setFrame(id: 104, x: 10, y: 15, width: 280, height: 200),
      .setFrame(id: 105, x: 0, y: 0, width: 280, height: 200),
      .setFrame(id: 106, x: 0, y: 0, width: 280, height: 200),
    ] + Array(firstMutations[9...]) + [
      .insertChild(parentId: 100, childId: 104, index: 0),
    ]
    func publish(_ revision: UInt64, _ mutations: [NativelyCommand],
                 identity selected: NativelyPublicationIdentity? = nil) -> NativelyPublicationPublish {
      let packet = buildBatchBuffer(commands: mutations)
      return NativelyPublicationPublish(identity: selected ?? identity,
        stageRevision: revision, mutationBytes: Data(packet.dropFirst(16)),
        mutations: mutations)
    }
    let request = publish(9, canonical)
    let originalViews = boundary.subviews
    XCTAssertEqual(host.publishPublication(publish(8, canonical)), .invalidPublication)
    XCTAssertEqual(host.publishPublication(publish(9, canonical.dropLast())), .invalidPublication)
    XCTAssertEqual(host.publishPublication(publish(9, canonical.filter {
      if case .setFrame(let id, _, _, _, _) = $0 { return id != 104 }
      return true
    })), .invalidPublication)
    XCTAssertEqual(host.publishPublication(publish(9, canonical, identity: wrongEpoch)),
      .publicationStaleEpoch)
    XCTAssertTrue(boundary.subviews.elementsEqual(originalViews, by: { $0 === $1 }))
    XCTAssertTrue(host.registry[101] === old)
    XCTAssertTrue(candidate.superview === compartment)
    XCTAssertTrue(siblingEditor.isFirstResponder)

    var orderedEvents: [String] = []
    let frameObserver = NativeSequenceFrameObserver()
    let stagedFrame = expectation(description: "UIKit frame before publication")
    let publishedFrame = expectation(description: "UIKit frame after publication")
    let publishedSettlement = expectation(description: "Published navigation settlement")
    var publicationStarted = false
    var observedPublishedFrame = false
    var eligibleFrames = 0
    var blankFrames = 0
    frameObserver.onFrame = {
      eligibleFrames += 1
      let oldVisible = old.superview === boundary && old.window === window && !old.isHidden
      let candidateVisible = candidate.superview === boundary &&
        candidate.window === window && !candidate.isHidden &&
        host.registry[104] === candidate &&
        owner.controller.topViewController === routeController &&
        content.superview === routeController.view
      if !oldVisible && !candidateVisible { blankFrames += 1 }
      if eligibleFrames == 1 { stagedFrame.fulfill() }
      if publicationStarted && !observedPublishedFrame {
        observedPublishedFrame = true
        publishedFrame.fulfill()
      }
    }
    frameObserver.start()
    defer { frameObserver.stop() }
    // Frame delivery belongs to UIKit, not an 80 ms wall-clock assumption.
    wait(for: [stagedFrame], timeout: 8)
    XCTAssertGreaterThan(eligibleFrames, 0)
    XCTAssertEqual(blankFrames, 0)
    var dropInitialPublished = true
    sRetirementEvent = { name, bytes in
      if name == "publication" && bytes.count > 55 {
        if bytes[2] == 2 && dropInitialPublished {
          dropInitialPublished = false
          return
        }
        orderedEvents.append("publication-\(bytes[2])")
        if bytes[2] == 2 {
          XCTAssertTrue(candidate.superview === boundary)
          XCTAssertNil(old.superview)
          XCTAssertNil(compartment.superview)
          XCTAssertFalse(host.isStagedPublicationNode(104))
          XCTAssertTrue(host.pageNavigators[105] === owner)
          if orderedEvents.filter({ $0 == "publication-2" }).count == 1 {
            let publishedBounds = routeController.view.bounds
            routeController.view.bounds.size.width -= 1
            do {
              XCTAssertFalse(try owner.control(begin),
                "The staging appearance cannot prove a changed published layout")
            } catch {
              XCTFail("Stale-layout BEGIN failed unexpectedly: \(error)")
            }
            routeController.view.bounds = publishedBounds
            apply([.navigation(begin)])
          }
        }
      } else if name == "navigation" && bytes.count > 2 {
        orderedEvents.append("navigation-\(bytes[2])")
        if bytes[2] == 4 { publishedSettlement.fulfill() }
      } else if name == "onPressed" {
        applicationTapCount += 1
      }
    }
    publicationStarted = true
    XCTAssertEqual(host.publishPublication(request), .ok)
    XCTAssertFalse(dropInitialPublished)
    XCTAssertTrue(orderedEvents.isEmpty)
    XCTAssertEqual(host.queryPublicationStatus(identity), .ok)
    wait(for: [publishedFrame, publishedSettlement], timeout: 8)
    XCTAssertGreaterThan(eligibleFrames, 1)
    XCTAssertEqual(blankFrames, 0)
    frameObserver.stop()
    XCTAssertEqual(orderedEvents,
      ["publication-5", "publication-2", "navigation-3", "navigation-4"])
    XCTAssertTrue(host.registry[104] === candidate)
    XCTAssertTrue(host.registry[105] === navigatorView)
    XCTAssertTrue(host.registry[106] === content)
    XCTAssertTrue(host.pageNavigators[105] === owner)
    XCTAssertTrue(owner.controller.topViewController === routeController)
    XCTAssertTrue(owner.controller.parent === containingController)
    XCTAssertTrue(candidate.superview === boundary)
    XCTAssertNil(old.superview)
    XCTAssertNil(compartment.superview)
    XCTAssertFalse(host.isStagedPublicationNode(104))
    XCTAssertFalse(host.isPublicationHeldNode(101))
    XCTAssertTrue(sibling.superview === boundary)
    XCTAssertTrue(siblingEditor.isFirstResponder)
    XCTAssertTrue(candidateButton.isDescendant(of: boundary))
    XCTAssertTrue(candidate.isUserInteractionEnabled)
    XCTAssertFalse(candidate.accessibilityElementsHidden)
    XCTAssertEqual(candidateButton.title(for: .normal), "Candidate")
    XCTAssertTrue(candidateEditor.becomeFirstResponder())
    candidateEditor.resignFirstResponder()
    candidateButton.sendActions(for: .touchUpInside)
    XCTAssertEqual(applicationTapCount, 2)

    XCTAssertEqual(host.publishPublication(request), .ok)
    XCTAssertEqual(orderedEvents,
      ["publication-5", "publication-2", "navigation-3", "navigation-4", "publication-2"])
    XCTAssertTrue(orderedEvents.contains("navigation-4"))
    apply([.navigation(acknowledge)])
    XCTAssertTrue(orderedEvents.contains("navigation-5"))

    apply([
      .createNode(id: 114, viewType: "UIView"),
      .setFrame(id: 114, x: 0, y: 0, width: 280, height: 200),
    ])
    let aDetailContent = try XCTUnwrap(host.registry[114])
    let aDetail = NativelyNavigationPresentation(lifetime: 2, presentation: 2,
      root: 114, presenter: 0, kind: 0)
    var pendingOwner: NativelyPageNavigation?
    var pendingIdentity: NativelyNavigationIdentity?
    var pendingPresentation: UInt64 = 0
    var pendingGeneration: UInt64 = 0
    var postPublicationSettlements = 0
    sRetirementEvent = { name, bytes in
      if name == "__natively_runtime_frame__", let pendingOwner,
         let pendingIdentity, pendingGeneration > 0 {
        let generation = pendingGeneration
        pendingGeneration = 0
        do {
          XCTAssertTrue(try pendingOwner.control(NativelyNavigationCommand(action: 2,
            identity: pendingIdentity, presentation: pendingPresentation,
            generation: generation)))
          XCTAssertTrue(try pendingOwner.control(NativelyNavigationCommand(action: 3,
            identity: pendingIdentity)))
        } catch { XCTFail("Post-publication preparation failed: \(error)") }
        return
      }
      guard name == "navigation", bytes.count > 55, let pendingIdentity else { return }
      let navigator = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(bytes[15 + $1]) << ($1 * 8)
      }
      guard navigator == pendingIdentity.navigator else { return }
      if bytes[2] == 2 {
        let generation = (0..<8).reduce(UInt64(0)) {
          $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
        }
        // Generation 1 is the provisional pre-push sample.
        if generation > 1 { pendingGeneration = generation }
      } else if bytes[2] == 4 {
        postPublicationSettlements += 1
      }
    }
    func waitForPostPublicationSettlement(_ expected: Int) {
      let deadline = Date().addingTimeInterval(8)
      while postPublicationSettlements < expected && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertEqual(postPublicationSettlements, expected)
    }

    let aPush = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 105, transaction: 3, revision: 1)
    pendingOwner = owner
    pendingIdentity = aPush
    pendingPresentation = 2
    try owner.prepare(NativelyNavigationCommand(action: 1, identity: aPush,
      edits: [NativelyNavigationEdit(kind: 1, index: 1, incoming: aDetail)]))
    waitForPostPublicationSettlement(1)
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
      identity: aPush, outcome: 0, actualRevision: 2)))
    XCTAssertTrue(aDetailContent.superview === owner.controller.topViewController?.view)

    let aPop = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 105, transaction: 5, revision: 2)
    pendingIdentity = aPop
    try owner.prepare(NativelyNavigationCommand(action: 1, identity: aPop,
      edits: [NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2,
        oldPresentation: 2)]))
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 3, identity: aPop)))
    waitForPostPublicationSettlement(2)
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
      identity: aPop, outcome: 0, actualRevision: 3)))
    XCTAssertTrue(owner.controller.topViewController === routeController)

    let bSecondPush = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 109, transaction: 7, revision: 3)
    pendingOwner = bOwner
    pendingIdentity = bSecondPush
    pendingPresentation = 12
    try bOwner.prepare(NativelyNavigationCommand(action: 1, identity: bSecondPush,
      edits: [NativelyNavigationEdit(kind: 1, index: 1, incoming: bSecond)]))
    waitForPostPublicationSettlement(3)
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 4,
      identity: bSecondPush, outcome: 0, actualRevision: 4)))
    XCTAssertTrue(bSecondContent.superview === bOwner.controller.topViewController?.view)

    let bSecondPop = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 109, transaction: 9, revision: 4)
    pendingIdentity = bSecondPop
    try bOwner.prepare(NativelyNavigationCommand(action: 1, identity: bSecondPop,
      edits: [NativelyNavigationEdit(kind: 0, index: 1, lifetime: 12,
        oldPresentation: 12)]))
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 3,
      identity: bSecondPop)))
    waitForPostPublicationSettlement(4)
    XCTAssertTrue(try bOwner.control(NativelyNavigationCommand(action: 4,
      identity: bSecondPop, outcome: 0, actualRevision: 5)))
    XCTAssertTrue(bOwner.controller.topViewController === bInitialController)
    XCTAssertTrue(host.pageNavigators[105] === owner)
    XCTAssertTrue(host.pageNavigators[109] === bOwner)

    let retirement = NativelyNavigationCommand(action: 6,
      identity: NativelyNavigationIdentity(epoch: host.navigationEpoch,
        navigator: 105, transaction: 11, revision: 3))
    XCTAssertTrue(try owner.control(retirement))
    XCTAssertNil(host.pageNavigators[105])
    apply([
      .unregisterEvent(id: 108, eventType: "onPressed"),
      .removeChild(parentId: 106, childId: 107),
      .removeChild(parentId: 106, childId: 108),
      .removeChild(parentId: 106, childId: 112),
      .deleteNode(id: 107),
      .deleteNode(id: 108),
      .deleteNode(id: 112),
      .deleteNode(id: 106),
      .deleteNode(id: 114),
      .removeChild(parentId: 104, childId: 105),
      .deleteNode(id: 105),
      .createNode(id: 115, viewType: "UILabel"),
      .setFrame(id: 115, x: 20, y: 20, width: 200, height: 40),
      .setProperty(id: 115, name: "text", value: .stringValue("A retired")),
      .insertChild(parentId: 104, childId: 115, index: 0),
    ])
    XCTAssertTrue(host.registry[115]?.superview === candidate)
    XCTAssertTrue(candidate.superview === boundary)

    let nextIdentity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 1,
      candidateRootId: 120)
    let staleBaseline = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100, publicationId: 2, expectedPublishedGeneration: 0,
      candidateRootId: 120)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: staleBaseline,
      oldRootId: 104, scopeKind: 0)), .publicationBaselineMismatch)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: nextIdentity,
      oldRootId: 104, scopeKind: 0)), .ok)

    let nextMutations: [NativelyCommand] = [
      .createNode(id: 120, viewType: "UIView"),
      .createNode(id: 121, viewType: "UIView"),
      .createNode(id: 122, viewType: "UIView"),
      .setFrame(id: 120, x: 10, y: 15, width: 280, height: 200),
      .setFrame(id: 121, x: 0, y: 0, width: 280, height: 200),
      .setFrame(id: 122, x: 0, y: 0, width: 280, height: 200),
      .insertChild(parentId: 120, childId: 121, index: 0),
    ]
    func nextStage(_ revision: UInt64, _ mutations: [NativelyCommand],
                   requirements: [NativelyPublicationRequirement] = []) -> NativelyPublicationStage {
      NativelyPublicationStage(identity: nextIdentity, revision: revision,
        requirements: requirements, mutations: mutations)
    }
    XCTAssertEqual(host.stagePublication(nextStage(1, nextMutations)), .ok)
    let nextCandidate = try XCTUnwrap(host.registry[120])
    let nextNavigatorView = try XCTUnwrap(host.registry[121])
    let nextContent = try XCTUnwrap(host.registry[122])
    var nextMetricsGeneration: UInt64 = 0
    var nextContentReady = false
    let nextNavIdentity = NativelyNavigationIdentity(epoch: host.navigationEpoch,
      navigator: 121, transaction: 1, revision: 0)
    sRetirementEvent = { name, bytes in
      if name == "__natively_runtime_frame__", nextMetricsGeneration > 0,
         !nextContentReady {
        let ready = NativelyNavigationCommand(action: 2, identity: nextNavIdentity,
          presentation: 1, generation: nextMetricsGeneration)
        XCTAssertEqual(host.stagePublication(nextStage(3, [.navigation(ready)])), .ok)
        nextContentReady = true
        return
      }
      guard name == "navigation", bytes.count >= 231, bytes[2] == 2 else { return }
      let navigator = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(bytes[15 + $1]) << ($1 * 8)
      }
      guard navigator == 121 else { return }
      let generation = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
      }
      // Generation 1 is the provisional pre-push sample.
      if generation > 1 { nextMetricsGeneration = generation }
    }
    let nextRoute = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
      root: 122, presenter: 0, kind: 0)
    let nextPrepare = NativelyNavigationCommand(action: 1, identity: nextNavIdentity,
      edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: nextRoute)])
    XCTAssertEqual(host.stagePublication(nextStage(2, [.navigation(nextPrepare)])), .ok)
    let nextDeadline = Date().addingTimeInterval(8)
    while !nextContentReady && Date() < nextDeadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    XCTAssertGreaterThan(nextMetricsGeneration, 0)
    XCTAssertTrue(nextContentReady)
    let nextOwner = try XCTUnwrap(host.pageNavigators[121])
    while nextOwner.controller.topViewController == nil && Date() < nextDeadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    let nextController = try XCTUnwrap(nextOwner.controller.topViewController)
    XCTAssertTrue(nextContent.superview === nextController.view)
    let nextReady = NativelyNavigationCommand(action: 2, identity: nextNavIdentity,
      presentation: 1, generation: nextMetricsGeneration)
    let nextRequirement = NativelyPublicationRequirement(navigatorNodeId: 121,
      presentationId: 1, contentRootId: 122, metricsGeneration: nextMetricsGeneration)
    XCTAssertEqual(host.stagePublication(nextStage(4, [],
      requirements: [nextRequirement])), .ok)
    XCTAssertTrue(host.isPublicationDrawable(nextIdentity, revision: 4))

    let nextCanonical: [NativelyCommand] = [
      .removeChild(parentId: 100, childId: 104),
      .removeChild(parentId: 104, childId: 115),
      .deleteNode(id: 115),
      .deleteNode(id: 104),
    ] + nextMutations + [
      .navigation(nextPrepare),
      .navigation(nextReady),
      .insertChild(parentId: 100, childId: 120, index: 0),
    ]
    let nextPacket = buildBatchBuffer(commands: nextCanonical)
    let nextPublish = NativelyPublicationPublish(identity: nextIdentity,
      stageRevision: 4, mutationBytes: Data(nextPacket.dropFirst(16)),
      mutations: nextCanonical)
    XCTAssertEqual(host.publishPublication(nextPublish), .ok)
    XCTAssertTrue(host.registry[120] === nextCandidate)
    XCTAssertTrue(host.registry[121] === nextNavigatorView)
    XCTAssertTrue(host.registry[122] === nextContent)
    XCTAssertTrue(host.pageNavigators[121] === nextOwner)
    XCTAssertNil(host.registry[104])
    XCTAssertTrue(nextCandidate.superview === boundary)
    XCTAssertTrue(sibling.superview === boundary)

    apply([.navigation(NativelyNavigationCommand(action: 3,
      identity: nextNavIdentity))])
    XCTAssertTrue(try nextOwner.control(NativelyNavigationCommand(action: 4,
      identity: nextNavIdentity, outcome: 0, actualRevision: 1)))

    host.reset()
    let eventCountAfterReset = orderedEvents.count
    XCTAssertEqual(host.publishPublication(request), .publicationStaleEpoch)
    XCTAssertEqual(orderedEvents.count, eventCountAfterReset)
    XCTAssertFalse(host.isPublicationDrawable(identity, revision: 9))
    XCTAssertNil(compartment.superview)
    XCTAssertNil(owner.controller.parent)
    XCTAssertEqual(host.stagePublication(first), .publicationStaleEpoch)
  }

  @MainActor
  func testPublicationRecoveryStatusAbortReplayAndSuccessorInScene() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer { host.reset() }

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 200, viewType: "UIView"),
      .createNode(id: 201, viewType: "UIView"),
      .setFrame(id: 100, x: 0, y: 0, width: 300, height: 500),
      .setFrame(id: 101, x: 0, y: 0, width: 300, height: 200),
      .setFrame(id: 200, x: 0, y: 200, width: 300, height: 200),
      .setFrame(id: 201, x: 0, y: 0, width: 300, height: 200),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 200, index: 1),
      .insertChild(parentId: 200, childId: 201, index: 0),
    ])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(host.mountContentRoot(100), .ok)
    host.eventDispatcher = publicationRecoveryDispatcher
    publicationRecoveryEvents.removeAll()
    publicationRecoveryErrors.removeAll()
    dropNextPublicationTerminal = false

    let first = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 104
    )
    let open = NativelyPublicationOpen(identity: first, oldRootId: 101, scopeKind: 0)
    XCTAssertEqual(host.openPublication(open), .ok)
    XCTAssertEqual(host.queryPublicationStatus(first), .ok)
    XCTAssertEqual(publicationRecoveryEvents.map { "\($0.0):\($0.1)" }, ["5:0"])

    let abort = NativelyPublicationAbort(identity: first, reason: 1)
    dropNextPublicationTerminal = true
    XCTAssertEqual(host.abortPublication(abort), .ok)
    XCTAssertEqual(publicationRecoveryEvents.map { "\($0.0):\($0.1)" }, ["5:0"])
    XCTAssertEqual(host.queryPublicationStatus(first), .ok)
    XCTAssertEqual(host.abortPublication(abort), .ok)
    XCTAssertEqual(publicationRecoveryEvents.map { "\($0.0):\($0.1)" },
      ["5:0", "5:6", "3:6", "3:6"])
    XCTAssertEqual(host.abortPublication(NativelyPublicationAbort(identity: first, reason: 0)),
      .invalidPublication)
    XCTAssertTrue(host.registry[101]?.superview === host.registry[100])

    let successor = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 2,
      expectedPublishedGeneration: 0,
      candidateRootId: 105
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: successor,
      oldRootId: 101, scopeKind: 0)), .ok)
    XCTAssertEqual(host.abortPublication(NativelyPublicationAbort(identity: successor, reason: 0)), .ok)
    XCTAssertEqual(host.queryPublicationStatus(first), .ok)
    XCTAssertEqual(Array(publicationRecoveryEvents.suffix(2)).map { "\($0.0):\($0.1)" },
      ["5:6", "3:6"])

    let unknown = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 99,
      expectedPublishedGeneration: 0,
      candidateRootId: 199
    )
    XCTAssertEqual(host.queryPublicationStatus(unknown), .ok)
    XCTAssertEqual(publicationRecoveryEvents.last?.0, 5)
    XCTAssertEqual(publicationRecoveryEvents.last?.1, 8)

    let sibling = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 200,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 204
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: sibling,
      oldRootId: 201, scopeKind: 0)), .ok)
    XCTAssertEqual(host.queryPublicationStatus(sibling), .ok)
    XCTAssertEqual(publicationRecoveryEvents.last?.0, 5)
    XCTAssertEqual(publicationRecoveryEvents.last?.1, 0)
    XCTAssertEqual(host.abortPublication(NativelyPublicationAbort(identity: sibling, reason: 2)), .ok)
    XCTAssertTrue(host.registry[201]?.superview === host.registry[200])

    let third = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 3,
      expectedPublishedGeneration: 0,
      candidateRootId: 106
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: third,
      oldRootId: 101, scopeKind: 0)), .ok)
    let stage = NativelyPublicationStage(identity: third, revision: 1,
      requirements: [], mutations: [
        .createNode(id: 106, viewType: "UIView"),
        .createNode(id: 107, viewType: "UIView"),
        .createNode(id: 108, viewType: "UIView"),
        .setFrame(id: 106, x: 0, y: 0, width: 300, height: 200),
        .setFrame(id: 107, x: 0, y: 0, width: 300, height: 200),
        .setFrame(id: 108, x: 0, y: 0, width: 300, height: 200),
        .insertChild(parentId: 106, childId: 107, index: 0),
        .insertChild(parentId: 107, childId: 108, index: 0),
      ])
    XCTAssertEqual(host.stagePublication(stage), .ok)
    let dependent = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 107,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 109
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: dependent,
      oldRootId: 108, scopeKind: 0)), .ok)
    host.registry[106]?.removeFromSuperview()
    XCTAssertEqual(host.queryPublicationStatus(third), .ok)
    XCTAssertEqual(Array(publicationRecoveryEvents.suffix(2)).map { "\($0.0):\($0.1)" },
      ["5:7", "4:7"])
    XCTAssertEqual(publicationRecoveryErrors.last,
      NativelyWireError.publicationStageFailed.rawValue)
    XCTAssertEqual(host.queryPublicationStatus(dependent), .ok)
    XCTAssertEqual(Array(publicationRecoveryEvents.suffix(2)).map { "\($0.0):\($0.1)" },
      ["5:6", "3:6"])
    XCTAssertEqual(host.queryPublicationStatus(third), .ok)
    XCTAssertEqual(Array(publicationRecoveryEvents.suffix(2)).map { "\($0.0):\($0.1)" },
      ["5:7", "4:7"])
    XCTAssertTrue(host.registry[101]?.superview === host.registry[100])

    let fourth = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 4,
      expectedPublishedGeneration: 0,
      candidateRootId: 110
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(identity: fourth,
      oldRootId: 101, scopeKind: 0)), .ok)
    dropNextPublicationTerminal = true
    XCTAssertEqual(host.faultPublication(fourth, error: .publicationStageFailed), .ok)
    XCTAssertFalse(dropNextPublicationTerminal)
    XCTAssertEqual(host.queryPublicationStatus(fourth), .ok)
    XCTAssertEqual(Array(publicationRecoveryEvents.suffix(2)).map { "\($0.0):\($0.1)" },
      ["5:7", "4:7"])
    XCTAssertEqual(publicationRecoveryErrors.last,
      NativelyWireError.publicationStageFailed.rawValue)

    host.reset()
    XCTAssertEqual(host.queryPublicationStatus(first), .publicationStaleEpoch)
  }

  @MainActor
  func testPublicationOpenKeepsRealOldViewInertAndSiblingLiveInScene() throws {
    let wasIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
    UIApplication.shared.isIdleTimerDisabled = true
    defer { UIApplication.shared.isIdleTimerDisabled = wasIdleTimerDisabled }

    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
    }

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .createNode(id: 103, viewType: "UIButton"),
      .createNode(id: 105, viewType: "UITextField"),
      .createNode(id: 106, viewType: "UITextField"),
      .setFrame(id: 100, x: 0, y: 0, width: 300, height: 500),
      .setFrame(id: 101, x: 0, y: 0, width: 300, height: 200),
      .setFrame(id: 102, x: 20, y: 20, width: 180, height: 80),
      .setFrame(id: 103, x: 0, y: 220, width: 300, height: 100),
      .setFrame(id: 105, x: 20, y: 110, width: 180, height: 50),
      .setFrame(id: 106, x: 0, y: 340, width: 300, height: 50),
      .insertChild(parentId: 101, childId: 102, index: 0),
      .insertChild(parentId: 101, childId: 105, index: 1),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 103, index: 1),
      .insertChild(parentId: 100, childId: 106, index: 2),
      .registerEvent(id: 102, eventType: "onPressed"),
      .registerEvent(id: 103, eventType: "onPressed"),
      .registerEvent(id: 105, eventType: "focusChange"),
      .registerEvent(id: 106, eventType: "focusChange"),
    ])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(host.mountContentRoot(100), .ok)

    let boundary = try XCTUnwrap(host.registry[100])
    let old = try XCTUnwrap(host.registry[101])
    let sibling = try XCTUnwrap(host.registry[103])
    let oldEditor = try XCTUnwrap(host.registry[105] as? NativelyTextField)
    let siblingEditor = try XCTUnwrap(host.registry[106] as? NativelyTextField)
    let oldButton = try XCTUnwrap(host.registry[102] as? UIButton)
    oldButton.accessibilityLabel = "Held A action"
    oldButton.isAccessibilityElement = true
    sibling.accessibilityLabel = "Live B action"
    sibling.isAccessibilityElement = true
    old.autoresizingMask = [.flexibleWidth]
    let frame = old.frame
    let index = try XCTUnwrap(boundary.subviews.firstIndex(of: old))
    XCTAssertTrue(oldEditor.becomeFirstResponder())

    sFlexEventCount = 0
    sFlexEventRecords.removeAll()
    host.eventDispatcher = flexEventDispatcher
    XCTAssertEqual(host.triggerEvent(nodeId: 102, eventType: "onPressed"), 0)
    XCTAssertEqual(sFlexEventCount, 1)

    let identity = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 104
    )
    let open = NativelyPublicationOpen(identity: identity, oldRootId: 101, scopeKind: 0)
    let wrongGeneration = NativelyPublicationIdentity(
      sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 100,
      publicationId: 1,
      expectedPublishedGeneration: 1,
      candidateRootId: 104
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: wrongGeneration, oldRootId: 101, scopeKind: 0)), .publicationBaselineMismatch)
    let wrongBoundary = NativelyPublicationIdentity(
      sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 103,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 104
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: wrongBoundary, oldRootId: 101, scopeKind: 0)), .publicationScopeMismatch)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: identity, oldRootId: 999, scopeKind: 0)), .publicationScopeMismatch)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: identity, oldRootId: 101, scopeKind: 1)), .publicationScopeMismatch)
    XCTAssertEqual(boundary.subviews.count, 3)
    XCTAssertFalse(old.accessibilityElementsHidden)
    XCTAssertEqual(host.openPublication(open), .ok)
    let shield = try XCTUnwrap(boundary.subviews.first(where: { $0 !== old && $0 !== sibling && $0 !== siblingEditor }))
    XCTAssertFalse(shield.accessibilityViewIsModal)
    XCTAssertEqual(boundary.subviews.count, 4)
    XCTAssertEqual(host.openPublication(open), .ok, "An exact duplicate must be inert")
    XCTAssertEqual(boundary.subviews.count, 4)
    XCTAssertTrue(shield.superview === boundary)
    XCTAssertTrue(oldEditor.isFirstResponder,
      "OPEN must not cancel an already accepted UIKit editing interaction")

    XCTAssertTrue(host.registry[101] === old)
    XCTAssertTrue(old.superview === boundary)
    XCTAssertEqual(old.frame, frame)
    XCTAssertEqual(boundary.subviews.firstIndex(of: old), index)
    XCTAssertFalse(old.isHidden)
    XCTAssertTrue(old.accessibilityElementsHidden)
    XCTAssertTrue(oldButton.isAccessibilityElement)
    XCTAssertTrue(sibling.isAccessibilityElement)
    XCTAssertFalse(sibling.accessibilityElementsHidden)
    XCTAssertFalse(boundary.accessibilityViewIsModal)
    XCTAssertTrue(host.isPublicationHeldNode(102))
    XCTAssertFalse(host.isPublicationHeldNode(103))
    let oldFocusBeforeResign = sFlexEventRecords.filter {
      $0.0 == 105 && $0.1 == "focusChange"
    }.count
    XCTAssertTrue(oldEditor.resignFirstResponder())
    XCTAssertEqual(sFlexEventRecords.filter {
      $0.0 == 105 && $0.1 == "focusChange"
    }.count, oldFocusBeforeResign,
      "A's native focus terminal event cannot reach old Dart authority")
    XCTAssertFalse(oldEditor.becomeFirstResponder())
    XCTAssertTrue(siblingEditor.becomeFirstResponder(), "B's focus must remain live")
    XCTAssertTrue(sFlexEventRecords.contains { $0.0 == 106 && $0.1 == "focusChange" },
      "B's native focus event must still reach Dart")
    XCTAssertTrue(siblingEditor.resignFirstResponder())

    let oldHit = boundary.hitTest(CGPoint(x: 40, y: 40), with: nil)
    XCTAssertFalse(oldHit === old)
    XCTAssertFalse(oldHit === host.registry[102])
    XCTAssertTrue(boundary.hitTest(CGPoint(x: 40, y: 240), with: nil) === sibling)
    let eventCountBeforeRetiredAction = sFlexEventCount
    XCTAssertEqual(host.triggerEvent(nodeId: 102, eventType: "onPressed"), 0)
    XCTAssertEqual(sFlexEventCount, eventCountBeforeRetiredAction,
      "The retired callback must not regain Dart authority")
    _ = oldButton.accessibilityActivate()
    XCTAssertEqual(sFlexEventCount, eventCountBeforeRetiredAction,
      "A native accessibility action cannot restore old Dart authority")
    XCTAssertEqual(host.triggerEvent(nodeId: 103, eventType: "onPressed"), 0)
    XCTAssertEqual(sFlexEventCount, eventCountBeforeRetiredAction + 1, "B remains live")

    let staleBatches: [[NativelyCommand]] = [
      [.setFrame(id: 102, x: 30, y: 30, width: 180, height: 80)],
      [.setProperty(id: 105, name: "text", value: .stringValue("stale"))],
      [.unregisterEvent(id: 102, eventType: "onPressed")],
      [.removeChild(parentId: 100, childId: 101)],
      [.moveChild(parentId: 100, childId: 101, newIndex: 1)],
    ]
    for commands in staleBatches {
      let stale = buildBatchBuffer(commands: commands)
      stale.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidPublication) }
      XCTAssertTrue(old.superview === boundary)
      XCTAssertEqual(old.frame, frame)
      XCTAssertTrue(shield.superview === boundary)
    }

    let resize = buildBatchBuffer(commands: [
      .setFrame(id: 100, x: 0, y: 0, width: 360, height: 500),
      .setFrame(id: 103, x: 0, y: 220, width: 360, height: 100),
    ])
    resize.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    boundary.layoutIfNeeded()
    XCTAssertTrue(host.registry[101] === old)
    XCTAssertEqual(old.frame.width, 360)
    XCTAssertEqual(shield.frame, boundary.bounds)
    XCTAssertTrue(boundary.hitTest(CGPoint(x: 340, y: 40), with: nil) === shield)
    XCTAssertTrue(boundary.hitTest(CGPoint(x: 340, y: 240), with: nil) === sibling)

    let conflictingCandidate = NativelyPublicationIdentity(
      sessionEpoch: identity.sessionEpoch,
      boundaryNodeId: 100,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 999
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: conflictingCandidate, oldRootId: 101, scopeKind: 0)), .invalidPublication)
    XCTAssertEqual(boundary.subviews.count, 4)
    XCTAssertTrue(shield.superview === boundary)

    let wrongEpoch = NativelyPublicationIdentity(
      sessionEpoch: identity.sessionEpoch + 1,
      boundaryNodeId: 100,
      publicationId: 2,
      expectedPublishedGeneration: 0,
      candidateRootId: 104
    )
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: wrongEpoch, oldRootId: 101, scopeKind: 0)), .publicationStaleEpoch)
    XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
      identity: wrongGeneration, oldRootId: 101, scopeKind: 0)), .invalidPublication)
    host.reset()
    XCTAssertNil(old.superview)
    XCTAssertNil(shield.superview)
    XCTAssertFalse(host.isPublicationHeldNode(102))
    XCTAssertEqual(host.openPublication(open), .publicationStaleEpoch)
  }

  @MainActor
  func testPublicationOpenPreservesAcceptedTouchAndBlocksNewNativeInputInScene() throws {
    guard ProcessInfo.processInfo.environment["NATIVELY_PUBLICATION_TOUCH_TEST"] == "1"
      || UserDefaults.standard.bool(forKey: "NativelyPublicationTouchTest") else {
      throw XCTSkip("Requires automated Simulator touch input")
    }

    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer { host.reset() }

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 200, viewType: "UIView"),
      .createNode(id: 201, viewType: "UIView"),
      .createNode(id: 202, viewType: "UIButton"),
      .createNode(id: 203, viewType: "UIButton"),
      .setFrame(id: 200, x: 0, y: 0, width: 360, height: 760),
      .setFrame(id: 201, x: 0, y: 0, width: 360, height: 350),
      .setFrame(id: 202, x: 20, y: 115, width: 200, height: 60),
      .setFrame(id: 203, x: 20, y: 440, width: 200, height: 60),
      .insertChild(parentId: 201, childId: 202, index: 0),
      .insertChild(parentId: 200, childId: 201, index: 0),
      .insertChild(parentId: 200, childId: 203, index: 1),
      .registerEvent(id: 202, eventType: "onPressed"),
      .registerEvent(id: 203, eventType: "onPressed"),
    ])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(host.mountContentRoot(200), .ok)

    let boundary = try XCTUnwrap(host.registry[200])
    let old = try XCTUnwrap(host.registry[201])
    let oldButton = try XCTUnwrap(host.registry[202] as? UIButton)
    let siblingButton = try XCTUnwrap(host.registry[203] as? UIButton)
    boundary.backgroundColor = .white
    old.backgroundColor = .systemMint
    oldButton.setTitle("Old new tap blocked", for: .normal)
    siblingButton.setTitle("B still live", for: .normal)

    let accepted = UIButton(frame: CGRect(x: 20, y: 20, width: 200, height: 70))
    accepted.setTitle("Drag here to OPEN", for: .normal)
    accepted.backgroundColor = .systemBlue
    old.addSubview(accepted)

    let oldScroll = UIScrollView(frame: CGRect(x: 20, y: 190, width: 220, height: 130))
    oldScroll.backgroundColor = .systemGray4
    oldScroll.contentSize = CGSize(width: 220, height: 600)
    old.addSubview(oldScroll)
    let siblingScroll = UIScrollView(frame: CGRect(x: 20, y: 540, width: 220, height: 130))
    siblingScroll.backgroundColor = .systemYellow
    siblingScroll.contentSize = CGSize(width: 220, height: 600)
    boundary.addSubview(siblingScroll)

    let identity = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 200,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 204
    )
    let open = NativelyPublicationOpen(identity: identity, oldRootId: 201, scopeKind: 0)
    let terminal = expectation(description: "accepted UIKit control touch ended after OPEN")
    let siblingTap = expectation(description: "B button received a real new tap")
    var opened = false
    var nativeTerminalCount = 0

    accepted.addAction(UIAction { _ in
      guard !opened else { return }
      opened = true
      XCTAssertEqual(host.openPublication(open), .ok)
    }, for: .touchDragInside)
    accepted.addAction(UIAction { _ in
      nativeTerminalCount += 1
      XCTAssertEqual(host.triggerEvent(nodeId: 202, eventType: "onPressed"), 0)
      terminal.fulfill()
    }, for: .touchUpInside)
    siblingButton.addAction(UIAction { _ in siblingTap.fulfill() }, for: .touchUpInside)

    sFlexEventCount = 0
    host.eventDispatcher = flexEventDispatcher
    wait(for: [terminal], timeout: 90)
    XCTAssertTrue(opened)
    XCTAssertEqual(nativeTerminalCount, 1)
    XCTAssertEqual(sFlexEventCount, 0, "Native completion cannot restore old Dart authority")
    XCTAssertTrue(old.superview === boundary)
    XCTAssertTrue(old.window === window)

    wait(for: [siblingTap], timeout: 90)
    RunLoop.main.run(until: Date().addingTimeInterval(1))
    XCTAssertEqual(sFlexEventCount, 1, "Only B's real button tap may reach Dart")
    XCTAssertEqual(oldScroll.contentOffset.y, 0, "New old-A drag must be blocked")
    XCTAssertGreaterThan(siblingScroll.contentOffset.y, 0, "B's native scroll remains live")
  }

  @MainActor
  func testPublicationOpenPreservesAcceptedNativeScrollInScene() throws {
    guard UserDefaults.standard.bool(forKey: "NativelyPublicationScrollTest") else {
      throw XCTSkip("Requires automated Simulator native scroll input")
    }

    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()

    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      acceptedScrollTerminal = nil
      sRetirementEvent = nil
      host.reset()
    }

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 300, viewType: "UIView"),
      .createNode(id: 301, viewType: "UIView"),
      .createNode(id: 302, viewType: "UIScrollView"),
      .setFrame(id: 300, x: 0, y: 0, width: 360, height: 760),
      .setFrame(id: 301, x: 0, y: 0, width: 360, height: 420),
      .setFrame(id: 302, x: 20, y: 100, width: 300, height: 240),
      .insertChild(parentId: 301, childId: 302, index: 0),
      .insertChild(parentId: 300, childId: 301, index: 0),
      .registerEvent(id: 302, eventType: "scroll"),
    ])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(host.mountContentRoot(300), .ok)

    let old = try XCTUnwrap(host.registry[301])
    let scroll = try XCTUnwrap(host.registry[302] as? NativelyScrollView)
    old.backgroundColor = .systemMint
    scroll.backgroundColor = .systemGray3
    scroll.contentSize = CGSize(width: 300, height: 1200)

    let identity = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch, boundaryNodeId: 300,
      publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 303)
    let open = NativelyPublicationOpen(identity: identity, oldRootId: 301, scopeKind: 0)
    var opened = false
    sRetirementEvent = { name, _ in
      guard name == "scroll", !opened, scroll.contentOffset.y > 1 else { return }
      opened = true
      XCTAssertEqual(host.openPublication(open), .ok)
    }
    host.eventDispatcher = retirementEventDispatcher

    let terminal = expectation(description: "UIKit scroll pan ended after OPEN")
    acceptedScrollTerminal = terminal
    scroll.panGestureRecognizer.addTarget(self, action: #selector(observePublicationScrollPan(_:)))
    defer { scroll.panGestureRecognizer.removeTarget(self,
      action: #selector(observePublicationScrollPan(_:))) }

    wait(for: [terminal], timeout: 90)
    XCTAssertTrue(opened)
    XCTAssertTrue(host.registry[301] === old)
    XCTAssertGreaterThan(scroll.contentOffset.y, 1,
      "The already accepted native drag must continue after OPEN")
  }

  @objc private func observePublicationScrollPan(_ recognizer: UIPanGestureRecognizer) {
    if recognizer.state == .ended {
      acceptedScrollTerminal?.fulfill()
    }
  }

  func testSceneHasOneVisibleNativelyRootAndOneRuntimeOwner() throws {
    let appDelegate = try XCTUnwrap(UIApplication.shared.delegate as? AppDelegate)
    XCTAssertNotNil(appDelegate.engine, "The application delegate owns the single Dart engine")
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState != .unattached }
    XCTAssertFalse(scenes.isEmpty)
    for scene in scenes {
      let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
      let window = try XCTUnwrap(sceneDelegate.window)
      let visible = scene.windows.filter {
        !$0.isHidden && $0.alpha > 0 && $0.windowLevel == .normal
      }
      XCTAssertEqual(visible.count, 1,
        "Each connected scene must have one visible application window")
      XCTAssertTrue(visible.first === window)
      XCTAssertTrue(scene.windows.first(where: \.isKeyWindow) === window)
      let root = try XCTUnwrap(window.rootViewController as? NativelyViewController)
      XCTAssertTrue(NativelyIosHost.shared.rootView === root.view)
      XCTAssertTrue(NativelyIosHost.shared.presentationController === root)
    }
  }

  func testSceneColdActivitySelectsOnlyOneBrowsingDelivery() {
    let selected = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    selected.webpageURL = URL(string: "https://example.com/app/42")
    let unrelated = NSUserActivity(activityType: "com.natively.unrelated")
    let store = NativelyIngressStore(incarnation: 23)

    SceneDelegate.captureColdActivities([selected, unrelated], into: store)

    var fields = [UInt64](repeating: 0, count: 4)
    var bytes = [UInt8](repeating: 0, count: 128)
    let result = fields.withUnsafeMutableBytes { record in
      bytes.withUnsafeMutableBufferPointer { buffer in
        store.read(initial: true, epoch: 1, record: record.baseAddress,
                   buffer: buffer.baseAddress, capacity: 128)
      }
    }
    XCTAssertEqual(result, 0)
    XCTAssertEqual(fields.prefix(3), [23, 1, 1])
    XCTAssertEqual(String(bytes: bytes.prefix(Int(fields[3])), encoding: .utf8),
                   "https://example.com/app/42")
  }

  func testSceneRejectsUnorderedMultipleColdBrowsingActivities() {
    let first = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    first.webpageURL = URL(string: "https://example.com/a")
    let second = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    second.webpageURL = URL(string: "https://example.com/b")
    let store = NativelyIngressStore(incarnation: 24)

    SceneDelegate.captureColdActivities([first, second], into: store)

    var fields = [UInt64](repeating: 0, count: 4)
    var bytes = [UInt8](repeating: 0, count: 1)
    let result = fields.withUnsafeMutableBytes { record in
      bytes.withUnsafeMutableBufferPointer { buffer in
        store.read(initial: true, epoch: 1, record: record.baseAddress,
                   buffer: buffer.baseAddress, capacity: 1)
      }
    }
    XCTAssertEqual(result, -3)
  }

  @available(iOS 16.0, *)
  func testSheetOwnsChromeDetentsAndReleasesAfterDismissal() throws {
    try verifySheetChrome(programmaticDismissal: false)
  }

  @available(iOS 16.0, *)
  func testSheetChromeProgrammaticDismissal() throws {
    try verifySheetChrome(programmaticDismissal: true)
  }

  @available(iOS 16.0, *)
  func testSheetChromeRestoredAfterPreparationRollback() throws {
    try verifySheetChrome(programmaticDismissal: false, rollback: true)
  }

  @available(iOS 16.0, *)
  private func verifySheetChrome(programmaticDismissal: Bool, rollback: Bool = false) throws {
    func apply(_ bytes: Data, _ host: NativelyIosHost) -> NativelyWireError {
      bytes.withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    func wait(_ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(10)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertTrue(condition())
    }
    let host = NativelyIosHost()
    let parent = UIViewController()
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    window.rootViewController = parent
    window.makeKeyAndVisible()
    host.rootView = parent.view
    XCTAssertEqual(host.setPresentationController(parent), .ok)
    let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
    defer { sRetirementEvent = nil; host.reset(); window.isHidden = true; previousKey?.makeKeyAndVisible() }

    var identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
    var generation: UInt64 = 0
    var tags: [UInt8] = []
    var root: UInt64 = 10
    var presentation: UInt64 = 1
    var installed = false
    var withholdReady = false
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "navigation" {
        tags.append(bytes[2])
        if bytes[2] == 2 {
          generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
        }
      } else if name == "__natively_runtime_frame__" {
        if !installed {
          installed = true
          XCTAssertEqual(apply(self.buildBatchBuffer(commands: [
            .createNode(id: root + 1, viewType: "AppBar"), .insertChild(parentId: root, childId: root + 1, index: 0)
          ]), host), .ok)
        }
        if generation > 1 && !tags.contains(4) && !withholdReady {
          XCTAssertEqual(apply(self.buildBatchBuffer(commands: [
            .navigation(NativelyNavigationCommand(action: 2, identity: identity,
              presentation: presentation, generation: generation)),
            .navigation(NativelyNavigationCommand(action: 3, identity: identity))
          ]), host), .ok)
        }
      }
    }
    for index in 0..<2 {
      root = UInt64((index + 1) * 10)
      presentation = UInt64(index + 1)
      identity = NativelyNavigationIdentity(epoch: 1, navigator: 9,
        transaction: UInt64(index * 2 + 1), revision: UInt64(index))
      tags = []; generation = 0; installed = false
      var route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
        root: root, presenter: index == 0 ? 0 : 1, kind: index == 0 ? 0 : 2)
      if index == 1 {
        // This test exercises expansion. An unconfigured UIKit sheet only offers large.
        var options = Data([1, 0, 2, 6, 0])
        options.append(contentsOf: "medium".utf8)
        options.append(contentsOf: [0, 5, 0])
        options.append(contentsOf: "large".utf8)
        options.append(contentsOf: [1, 0, 0])
        route.sheetOptions = try NativelySheetOptions.decode(options, kind: route.kind)
      }
      XCTAssertEqual(apply(buildBatchBuffer(commands: [.createNode(id: root, viewType: "UIView"), .navigation(NativelyNavigationCommand(action: 1,
        identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
      wait { tags.contains(4) || tags.contains(6) }
      XCTAssertFalse(tags.contains(6))
      XCTAssertEqual(apply(buildBatchBuffer(commands: [.navigation(NativelyNavigationCommand(action: 4,
        identity: identity, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
    }

    let page = try XCTUnwrap(owner.controller.topViewController)
    let sheet = try XCTUnwrap(page.presentedViewController as? UINavigationController)
    let content = try XCTUnwrap(sheet.topViewController)
    let presentationController = try XCTUnwrap(sheet.sheetPresentationController)
    XCTAssertEqual(presentationController.detents.map(\.identifier), [.medium, .large])
    XCTAssertFalse(sheet.isModalInPresentation)
    XCTAssertTrue(presentationController.delegate === owner)
    XCTAssertFalse(sheet.isNavigationBarHidden)
    XCTAssertTrue(host.nativeAppBar(21) === content.navigationItem)
    XCTAssertTrue(host.nativeAppBar(11) === page.navigationItem)
    XCTAssertFalse(content.navigationItem === page.navigationItem)
    XCTAssertGreaterThan(content.view.safeAreaInsets.top, 0)
    XCTAssertEqual(content.view.safeAreaInsets.top,
      sheet.navigationBar.convert(sheet.navigationBar.bounds, to: content.view).maxY,
      accuracy: 0.5)
    XCTAssertTrue(host.registry[20]?.superview === content.view)

    let mediumHeight = content.view.bounds.height
    presentationController.selectedDetentIdentifier = .large
    sheet.view.setNeedsLayout()
    sheet.view.layoutIfNeeded()
    wait { content.view.bounds.height > mediumHeight }
    XCTAssertTrue(host.nativeAppBar(21) === content.navigationItem)
    XCTAssertGreaterThan(content.view.safeAreaInsets.top, 0)
    XCTAssertEqual(content.view.safeAreaInsets.top,
      sheet.navigationBar.convert(sheet.navigationBar.bounds, to: content.view).maxY,
      accuracy: 0.5)

    // Chrome updates use the existing shell, never the presenter's bar.
    owner.configureAppBars([10: 11], directions: [:])
    XCTAssertTrue(sheet.isNavigationBarHidden)
    XCTAssertFalse(owner.controller.isNavigationBarHidden)
    owner.configureAppBars([10: 11, 20: 21], directions: [:])
    XCTAssertFalse(sheet.isNavigationBarHidden)
    XCTAssertTrue(page.presentedViewController === sheet)

    if rollback {
      // Withhold contentReady for the replacement sheet. UIKit's appearance
      // callback must restore the existing presentation, including its bar.
      withholdReady = true
      identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 5, revision: 2)
      root = 30; presentation = 3; installed = false; generation = 0; tags = []
      let incoming = NativelyNavigationPresentation(lifetime: 3, presentation: 3,
        root: 30, presenter: 1, kind: 2)
      XCTAssertEqual(apply(buildBatchBuffer(commands: [
        .createNode(id: 30, viewType: "UIView"),
        .navigation(NativelyNavigationCommand(action: 1, identity: identity, edits: [
          NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2),
          NativelyNavigationEdit(kind: 1, index: 1, incoming: incoming)
        ]))
      ]), host), .ok)
      wait { tags.contains(4) || tags.contains(6) }
      XCTAssertFalse(tags.contains(6))
      XCTAssertEqual(apply(buildBatchBuffer(commands: [
        .navigation(NativelyNavigationCommand(action: 4, identity: identity,
          outcome: 2, actualRevision: 2))
      ]), host), .ok)
      XCTAssertTrue(page.presentedViewController === sheet)
      XCTAssertTrue(host.nativeAppBar(21) === content.navigationItem)
      XCTAssertFalse(sheet.isNavigationBarHidden)
      XCTAssertEqual(owner.ownedRoots, [10, 20])
      XCTAssertNil(host.registry[30]?.window)
      return
    }

    // Check both the Dart-command path and UIKit-owned dismissal callbacks.
    tags = []
    if programmaticDismissal {
      identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 5, revision: 2)
      XCTAssertEqual(apply(buildBatchBuffer(commands: [
        .navigation(NativelyNavigationCommand(action: 1, identity: identity,
          edits: [NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2)]))
      ]), host), .ok)
      XCTAssertEqual(apply(buildBatchBuffer(commands: [
        .navigation(NativelyNavigationCommand(action: 3, identity: identity))
      ]), host), .ok)
      wait { tags.contains(4) }
    } else {
      owner.presentationControllerWillDismiss(presentationController)
      XCTAssertTrue(tags.contains(3))
      var dismissed = false
      sheet.dismiss(animated: false) { dismissed = true }
      wait { dismissed }
      owner.presentationControllerDidDismiss(presentationController)
      identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 2, revision: 2)
    }
    XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
    XCTAssertEqual(apply(buildBatchBuffer(commands: [.navigation(NativelyNavigationCommand(action: 4,
      identity: identity,
      outcome: 0, actualRevision: 3))]), host), .ok)
    XCTAssertNil(page.presentedViewController)
    XCTAssertEqual(owner.ownedRoots, [10])
    XCTAssertFalse(owner.controller.isNavigationBarHidden)
  }

  func testScopedRetirementDismissesCommittedModalInScene() throws {
    try verifyScopedOverlayRetirement(kind: 1)
  }

  func testScopedRetirementDismissesCommittedSheetInScene() throws {
    try verifyScopedOverlayRetirement(kind: 2)
  }

  func testScopedRetirementWaitsForModalDismissalInScene() throws {
    try verifyScopedOverlayRetirement(kind: 1, activeDismissal: true)
  }

  func testScopedRetirementWaitsForSheetDismissalInScene() throws {
    try verifyScopedOverlayRetirement(kind: 2, activeDismissal: true)
  }

  func testScopedRetirementWaitsForProgrammaticPagePushInScene() throws {
    try verifyScopedPageTransitionRetirement(pop: false)
  }

  func testScopedRetirementWaitsForProgrammaticPagePopInScene() throws {
    try verifyScopedPageTransitionRetirement(pop: true)
  }

  func testSessionResetSupersedesActiveScopedPageTransitionInScene() throws {
    try verifyScopedPageTransitionRetirement(pop: true, resetDuringTransition: true)
  }

  func testScopedRetirementWaitsForInteractivePageCancellationInScene() throws {
    guard ProcessInfo.processInfo.environment["NATIVELY_RETIREMENT_SWIPE_TEST"] == "1"
      || UserDefaults.standard.bool(forKey: "NativelyRetirementSwipeTest") else {
      throw XCTSkip("Requires an external Simulator swipe")
    }
    try verifyScopedPageTransitionRetirement(pop: true, interactiveCancellation: true)
  }

  func testScopedRetirementWaitsForInteractivePageCommitInScene() throws {
    guard ProcessInfo.processInfo.environment["NATIVELY_RETIREMENT_SWIPE_TEST"] == "1"
      || UserDefaults.standard.bool(forKey: "NativelyRetirementSwipeTest") else {
      throw XCTSkip("Requires an external Simulator swipe")
    }
    try verifyScopedPageTransitionRetirement(pop: true, interactiveCancellation: false)
  }

  func testPublicationOpenOverlapsInteractivePageBackCancellationInScene() throws {
    guard UserDefaults.standard.bool(forKey: "NativelyPublicationBackTest") else {
      throw XCTSkip("Requires automated Simulator interactive Back input")
    }
    try verifyScopedPageTransitionRetirement(
      pop: true, interactiveCancellation: true, publicationOpenDuringInteraction: true)
  }

  func testPublicationOpenOverlapsInteractivePageBackCommitInScene() throws {
    guard UserDefaults.standard.bool(forKey: "NativelyPublicationBackTest") else {
      throw XCTSkip("Requires automated Simulator interactive Back input")
    }
    try verifyScopedPageTransitionRetirement(
      pop: true, interactiveCancellation: false, publicationOpenDuringInteraction: true)
  }

  func testNestedNavigatorUsesItsRouteAsUIKitContainmentParent() throws {
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let root = UIViewController()
    window.rootViewController = root
    window.makeKeyAndVisible()
    root.loadViewIfNeeded()
    let host = NativelyIosHost()
    host.rootView = root.view
    XCTAssertEqual(host.setPresentationController(root), .ok)
    defer {
      host.reset()
      window.isHidden = true
      previousKey?.makeKeyAndVisible()
    }

    let parent = try NativelyPageNavigation(host: host, container: root.view,
      epoch: 1, navigator: 900)
    let route = UIViewController()
    parent.controller.setViewControllers([route], animated: false)
    route.loadViewIfNeeded()
    let appearanceDeadline = Date().addingTimeInterval(2)
    while (route.view.window == nil || parent.controller.transitionCoordinator != nil) &&
      Date() < appearanceDeadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    XCTAssertNotNil(route.view.window)
    XCTAssertNil(parent.controller.transitionCoordinator)
    let container = UIView(frame: route.view.bounds)
    container.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    route.view.addSubview(container)

    let child = try NativelyPageNavigation(host: host, container: container,
      epoch: 1, navigator: 901)
    XCTAssertTrue(child.controller.parent === route)
    XCTAssertTrue(child.controller.view.superview === container)
    XCTAssertTrue(host.pageNavigators[900] === parent)
    XCTAssertTrue(host.pageNavigators[901] === child)
  }

  @MainActor
  func testMountedNestedParentRetiresChildNativeOwnerFirst() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
    }
    func waitUntil(_ message: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, message)
    }
    waitUntil("Nested runtime mounted both Navigators") {
      host.pageNavigators.count == 2 && button("Push child detail")?.window != nil
    }
    let applicationRoot = try XCTUnwrap(host.rootView)
    let childButton = try XCTUnwrap(button("Push child detail"))
    let owners = host.pageNavigators.values.filter {
      childButton.isDescendant(of: $0.controller.view)
    }
    XCTAssertEqual(owners.count, 2)
    let child = try XCTUnwrap(owners.first {
      candidate in owners.contains { other in
        other !== candidate && candidate.controller.view.isDescendant(of: other.controller.view)
      }
    })
    let parent = try XCTUnwrap(owners.first { $0 !== child })
    let childID = try XCTUnwrap(host.pageNavigators.first { $0.value === child }?.key)
    let parentID = try XCTUnwrap(host.pageNavigators.first { $0.value === parent }?.key)
    var releases: [UInt64] = []
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      if name == "navigation", bytes.count > 2, bytes[2] == 8 { releases.append(node) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }
    childButton.sendActions(for: .touchUpInside)
    waitUntil("Child detail committed") { button("Pop child detail")?.window != nil }
    try XCTUnwrap(button("Push parent detail")).sendActions(for: .touchUpInside)
    waitUntil("Parent detail committed") { button("Pop parent detail")?.window != nil }
    try XCTUnwrap(button("Remove parent")).sendActions(for: .touchUpInside)
    waitUntil("Descendant result order") {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.text == "Settlement order: child:null, parent:null" }
    }
    waitUntil("Both native owners released") {
      releases.count == 2 && host.pageNavigators.isEmpty
    }
    XCTAssertEqual(releases, [childID, parentID])
    XCTAssertNil(child.controller.parent)
    XCTAssertNil(parent.controller.parent)
    XCTAssertTrue(host.rootView === applicationRoot)
    try XCTUnwrap(button("Recreate parent")).sendActions(for: .touchUpInside)
    waitUntil("Fresh nested owners mounted") {
      host.pageNavigators.count == 2 && button("Push child detail")?.window != nil
    }
    XCTAssertTrue(host.rootView === applicationRoot)
    XCTAssertFalse(host.pageNavigators.keys.contains(childID))
    XCTAssertFalse(host.pageNavigators.keys.contains(parentID))
    try XCTUnwrap(button("Push child detail")).sendActions(for: .touchUpInside)
    waitUntil("Recreated child detail committed") { button("Pop child detail")?.window != nil }
    try XCTUnwrap(button("Pop child detail")).sendActions(for: .touchUpInside)
    waitUntil("Recreated child returned home") { button("Push child detail")?.window != nil }
    try XCTUnwrap(button("Push parent detail")).sendActions(for: .touchUpInside)
    waitUntil("Recreated parent detail committed") { button("Pop parent detail")?.window != nil }
    try XCTUnwrap(button("Pop parent detail")).sendActions(for: .touchUpInside)
    waitUntil("Recreated parent returned home") { button("Push parent detail")?.window != nil }
  }

  @MainActor
  func testMountedSiblingRetirementKeepsNativeEditorAndOwner() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
    }
    func waitUntil(_ message: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, message)
    }
    waitUntil("Sibling runtime mounted both Navigators") {
      host.pageNavigators.count == 2 && button("Push B detail")?.window != nil
    }
    let applicationRoot = try XCTUnwrap(host.rootView)
    let bButton = try XCTUnwrap(button("Push B detail"))
    let b = try XCTUnwrap(host.pageNavigators.values.first {
      bButton.isDescendant(of: $0.controller.view)
    })
    let bID = try XCTUnwrap(host.pageNavigators.first { $0.value === b }?.key)
    bButton.sendActions(for: .touchUpInside)
    waitUntil("B detail and editor committed") {
      button("Pop B detail")?.window != nil && host.registry.values
        .compactMap { $0 as? NativelyTextField }
        .contains { $0.text?.hasPrefix("B retained") == true && $0.window != nil }
    }
    let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyTextField }
      .first { $0.text?.hasPrefix("B retained") == true && $0.window != nil })
    XCTAssertTrue(editor.becomeFirstResponder())
    editor.insertText("XYZ")
    XCTAssertEqual(editor.text, "B retainedXYZ")
    let editorID = try XCTUnwrap(host.registry.first { $0.value === editor }?.key)
    var releases: [UInt64] = []
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      if name == "navigation", bytes.count > 2, bytes[2] == 8 { releases.append(node) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }
    try XCTUnwrap(button("Remove A")).sendActions(for: .touchUpInside)
    waitUntil("Only A releases after removal") {
      releases.count == 1 && host.pageNavigators.count == 1
    }
    XCTAssertNotEqual(releases[0], bID)
    XCTAssertTrue(host.pageNavigators[bID] === b)
    XCTAssertTrue(host.registry[editorID] === editor)
    XCTAssertTrue(editor.isFirstResponder)
    XCTAssertEqual(editor.text, "B retainedXYZ")
    XCTAssertTrue(host.rootView === applicationRoot)
    try XCTUnwrap(button("Pop B detail")).sendActions(for: .touchUpInside)
    waitUntil("B result settles after sibling retirement") {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.text?.contains("B result: done") == true }
    }
    XCTAssertTrue(host.pageNavigators[bID] === b)
    XCTAssertTrue(host.rootView === applicationRoot)
  }

  // XCTest can drive controls before their scene becomes active. At that
  // point a real tap is impossible and UIKit publication is unavailable.
  @MainActor
  private func activeRetirementButton(_ title: String) -> UIButton? {
    NativelyIosHost.shared.registry.values.compactMap { $0 as? UIButton }
      .first {
        $0.title(for: .normal) == title &&
          $0.window?.windowScene?.activationState == .foregroundActive
      }
  }

  @MainActor
  func testMountedPublicationRecoversOneWithheldPublishedEvent() throws {
    let wasIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
    UIApplication.shared.isIdleTimerDisabled = true
    defer { UIApplication.shared.isIdleTimerDisabled = wasIdleTimerDisabled }

    let host = NativelyIosHost.shared

    let button = activeRetirementButton

    func label(_ prefix: String) -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }
        .first { $0.text?.hasPrefix(prefix) == true && $0.window != nil }
    }

    func waitUntil(_ message: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, message)
    }

    func publishedIds() -> Set<UInt64>? {
      let prefix = "Gate E published ids: "
      guard let text = label(prefix)?.text else { return nil }
      return Set(text.dropFirst(prefix.count).split(separator: ",").compactMap { UInt64($0) })
    }

    func captureCount() -> Int? {
      let prefix = "Gate E capture count: "
      guard let text = label(prefix)?.text else { return nil }
      return Int(text.dropFirst(prefix.count))
    }

    waitUntil("Matched recovery fixture is mounted") {
      button("Push A detail") != nil && button("Push B detail") != nil &&
        button("Capture published snapshot") != nil
    }
    let bButton = try XCTUnwrap(button("Push B detail"))
    let bOwner = try XCTUnwrap(host.pageNavigators.values.first {
      bButton.isDescendant(of: $0.controller.view)
    })
    let bContainer = bOwner.controller.view

    try XCTUnwrap(button("Remove A")).sendActions(for: .touchUpInside)
    waitUntil("The retired A baseline is published") {
      button("Recreate A") != nil && label("A retired") != nil
    }
    let oldAllocation = textAllocation(try XCTUnwrap(label("A retired")))
    let oldId = try XCTUnwrap(host.registry.first { $0.value === oldAllocation }?.key)

    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sWithheldRuntimePublished = nil
    sWithholdNextRuntimePublished = true
    var publicationTags: [UInt8] = []
    var publicationEvents: [Data] = []
    var navigationTags: [(UInt64, UInt8)] = []
    sRuntimeRetirementEvent = { node, name, bytes in
      guard bytes.count > 2 else { return }
      if name == "publication" {
        publicationTags.append(bytes[2])
        publicationEvents.append(bytes)
      }
      if name == "navigation" { navigationTags.append((node, bytes[2])) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
      sWithholdNextRuntimePublished = false
      sWithheldRuntimePublished = nil
    }

    try XCTUnwrap(button("Recreate A")).sendActions(for: .touchUpInside)
    waitUntil("Native publication succeeded and its first terminal was withheld") {
      sWithheldRuntimePublished != nil && button("Push A detail") != nil
    }
    let candidate = try XCTUnwrap(button("Push A detail"))
    let candidateId = try XCTUnwrap(host.registry.first { $0.value === candidate }?.key)
    let aOwnerEntry = try XCTUnwrap(host.pageNavigators.first {
      candidate.isDescendant(of: $0.value.controller.view)
    })
    let aOwnerId = aOwnerEntry.key
    XCTAssertNil(host.registry[oldId])
    XCTAssertTrue(host.pageNavigators.values.contains { $0 === bOwner })
    XCTAssertTrue(bOwner.controller.view === bContainer)
    XCTAssertEqual(publicationTags.filter { $0 == 2 }.count, 1)
    XCTAssertEqual(navigationTags.filter { $0.0 == aOwnerId && $0.1 == 3 }.count, 0)

    try XCTUnwrap(button("Capture published snapshot")).sendActions(for: .touchUpInside)
    waitUntil("Dart published snapshot is inspectable before recovery") {
      captureCount() == 1 && publishedIds()?.contains(oldId) == true
    }
    let before = try XCTUnwrap(publishedIds())
    XCTAssertTrue(before.contains(oldId))
    XCTAssertFalse(before.contains(candidateId),
                   "Native PUBLISH cannot promote Dart without PUBLISHED")

    try XCTUnwrap(button("Query publication status")).sendActions(for: .touchUpInside)
    waitUntil("One STATUS and exact PUBLISHED replay reach Dart") {
      publicationTags.filter { $0 == 5 }.count == 1 &&
        publicationTags.filter { $0 == 2 }.count == 2 &&
        navigationTags.filter { $0.0 == aOwnerId && $0.1 == 3 }.count == 1 &&
        navigationTags.filter { $0.0 == aOwnerId && $0.1 == 4 }.count == 1
    }
    try XCTUnwrap(button("Capture published snapshot")).sendActions(for: .touchUpInside)
    waitUntil("Dart snapshot promotes the recovered candidate") {
      captureCount() == 2 && publishedIds()?.contains(candidateId) == true
    }
    let after = try XCTUnwrap(publishedIds())
    XCTAssertFalse(after.contains(oldId))
    XCTAssertTrue(after.contains(candidateId))
    XCTAssertTrue(host.registry[candidateId] === candidate)
    XCTAssertTrue(host.pageNavigators.values.contains { $0 === bOwner })

    let withheld = try XCTUnwrap(sWithheldRuntimePublished)
    XCTAssertEqual(publicationEvents.filter { $0.count == 60 && $0[2] == 2 }.last,
                   withheld.1, "Status must replay the exact withheld PUBLISHED identity")
    "publication".withCString { name in
      withheld.1.withUnsafeBytes { bytes in
        priorDispatcher?(withheld.0, name,
                         bytes.bindMemory(to: UInt8.self).baseAddress,
                         UInt64(withheld.1.count))
      }
    }
    try XCTUnwrap(button("Capture published snapshot")).sendActions(for: .touchUpInside)
    waitUntil("Duplicate terminal leaves the recovered snapshot unchanged") {
      captureCount() == 3 && publishedIds() == after
    }
    XCTAssertEqual(publicationTags.filter { $0 == 5 }.count, 1)
    XCTAssertEqual(navigationTags.filter { $0.0 == aOwnerId && $0.1 == 3 }.count, 1)
    XCTAssertEqual(navigationTags.filter { $0.0 == aOwnerId && $0.1 == 4 }.count, 1)
    XCTAssertTrue(host.registry[candidateId] === candidate)

    candidate.sendActions(for: .touchUpInside)
    waitUntil("Recovered A route can push") { button("Pop A detail") != nil }
    try XCTUnwrap(button("Pop A detail")).sendActions(for: .touchUpInside)
    waitUntil("Recovered A route result settles once") {
      label("A result: done") != nil
    }
  }

  func testMountedFocusedRetiredEditorReleasesNativeOwnership() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func waitUntil(_ message: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, message)
    }
    waitUntil("Sibling runtime mounted both Navigators") {
      host.pageNavigators.count == 2 && button("Push A detail")?.window != nil
    }
    let aID: UInt64
    do {
      let aButton = try XCTUnwrap(button("Push A detail"))
      let a = try XCTUnwrap(host.pageNavigators.values.first {
        aButton.isDescendant(of: $0.controller.view)
      })
      aID = try XCTUnwrap(host.pageNavigators.first { $0.value === a }?.key)
      aButton.sendActions(for: .touchUpInside)
    }
    waitUntil("A detail editor committed") {
      button("Pop A detail")?.window != nil && host.registry.values
        .compactMap { $0 as? NativelyTextField }
        .contains { $0.text?.hasPrefix("A retained") == true && $0.window != nil }
    }
    weak var oldEditor: NativelyTextField?
    var oldEditorID: UInt64 = 0
    do {
      let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyTextField }
        .first { $0.text?.hasPrefix("A retained") == true && $0.window != nil })
      XCTAssertTrue(editor.becomeFirstResponder())
      oldEditor = editor
      oldEditorID = try XCTUnwrap(host.registry.first { $0.value === editor }?.key)
    }
    var releases: [UInt64] = []
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      if name == "navigation", bytes.count > 2, bytes[2] == 8 { releases.append(node) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }
    try XCTUnwrap(button("Remove A")).sendActions(for: .touchUpInside)
    waitUntil("A terminal release and owner detachment") {
      releases == [aID] && host.pageNavigators[aID] == nil
    }
    waitUntil("Native A editor leaves the registry after terminal release") {
      host.registry[oldEditorID] == nil
    }
    XCTAssertNil(oldEditor?.superview, "Retired editor must leave the native view tree")
    XCTAssertNil(oldEditor?.window, "Retired editor must leave the application window")
    XCTAssertFalse(oldEditor?.isFirstResponder ?? false,
                   "Retired editor must release native input focus")
    XCTAssertNil(oldEditor?.nodeId, "Retired editor must lose its native node binding")
    XCTAssertNil(oldEditor?.host, "Retired editor must lose its host binding")
    // UIKit may retain a detached field after focus. The same behavior occurs
    // with a plain UITextField, so ARC deallocation is not a release boundary.
    XCTAssertNotNil(button("Push B detail")?.window)
  }

  func testMountedRetirementInitialRouteAcceptsNativeHit() throws {
    let host = NativelyIosHost.shared
    let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
      host.registry.values.contains {
        ($0 as? UIButton)?.title(for: .normal) == "Push A detail" && $0.window != nil
      }
    }, object: nil)
    XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed)

    let button = try XCTUnwrap(host.registry.values.compactMap { $0 as? UIButton }
      .first { $0.title(for: .normal) == "Push A detail" && $0.window != nil })
    let window = try XCTUnwrap(button.window)
    let center = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: window)
    let hit = window.hitTest(center, with: nil)
    print("NATIVELY_A_INITIAL_HIT button=\(button) hit=\(String(describing: hit))")
    XCTAssertTrue(hit === button || hit?.isDescendant(of: button) == true)
  }

  @MainActor
  func testMountedRetiredEditorCanDeliverLateNativeInputAfterA2Mounts() throws {
    let host = NativelyIosHost.shared

    let button = activeRetirementButton

    func label(_ text: String) -> Bool {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.window != nil && $0.text == text }
    }

    func waitUntil(_ description: String, timeout: TimeInterval = 5,
                   _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(timeout)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertTrue(condition(), description)
    }

    waitUntil("A and B mount") {
      button("Push A detail") != nil && button("Push B detail") != nil &&
        host.pageNavigators.count == 2
    }
    try XCTUnwrap(button("Push A detail")).sendActions(for: .touchUpInside)
    waitUntil("A detail and its native editor commit") {
      button("Pop A detail") != nil && host.registry.values
        .compactMap { $0 as? NativelyTextField }
        .contains { $0.text == "A retained" && $0.window != nil } &&
        label("A editor state: A retained; edits=0 submits=0")
    }

    let oldEditor = try XCTUnwrap(host.registry.values
      .compactMap { $0 as? NativelyTextField }
      .first { $0.text == "A retained" && $0.window != nil })
    let oldEditorID = try XCTUnwrap(host.registry.first {
      $0.value === oldEditor
    }?.key)
    let oldOwner = try XCTUnwrap(host.pageNavigators.values.first {
      oldEditor.isDescendant(of: $0.controller.view)
    })
    let oldID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === oldOwner
    }?.key)
    let siblingButton = try XCTUnwrap(button("Push B detail"))
    let sibling = try XCTUnwrap(host.pageNavigators.values.first {
      siblingButton.isDescendant(of: $0.controller.view)
    })
    let siblingID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === sibling
    }?.key)

    waitUntil("A detail push has settled before editing") {
      oldOwner.controller.transitionCoordinator == nil && oldEditor.window != nil
    }
    XCTAssertTrue(oldEditor.becomeFirstResponder())
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    waitUntil("A can start its own pop") {
      oldEditor.isFirstResponder && oldOwner.controller.transitionCoordinator == nil &&
        button("Pop A detail")?.isEnabled == true
    }

    // Hold the real pop until the late edit arrives. Slowing a layer still
    // races UIKit completion against the round trip through Dart.
    let owner = oldOwner.controller
    let delegate = try XCTUnwrap(owner.delegate)
    let pop = HeldEditorPop(delegate)
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      // Install only at began, after preparation has selected page chrome.
      if node == oldID && name == "navigation" && bytes.count > 2 && bytes[2] == 3 {
        owner.delegate = pop
      }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      if owner.delegate === pop { owner.delegate = delegate }
      pop.finish()
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }

    try XCTUnwrap(button("Pop A detail")).sendActions(for: .touchUpInside)
    waitUntil("A starts its programmatic pop before retirement") {
      pop.context != nil && oldOwner.controller.transitionCoordinator != nil && oldEditor.window != nil
    }
    owner.delegate = delegate
    sRuntimeRetirementEvent = nil

    try XCTUnwrap(button("Remove A")).sendActions(for: .touchUpInside)
    waitUntil("Old A retires while UIKit holds its pop") {
      button("Recreate A") != nil && label("A retired") &&
        host.pageNavigators[oldID] === oldOwner &&
        oldOwner.controller.transitionCoordinator != nil
    }
    waitUntil("Neither route disposes while UIKit holds the editor") {
      label("A disposed: root=0 detail=0; during lease=0")
    }
    XCTAssertNotNil(oldEditor.window, "The old editor must remain attached before A2 mounts")

    try XCTUnwrap(button("Recreate A")).sendActions(for: .touchUpInside)
    waitUntil("A2 mounts while the old editor remains attached") {
      host.pageNavigators.count == 3 && oldEditor.window != nil &&
        host.registry[oldEditorID] === oldEditor
    }
    let replacement = try XCTUnwrap(host.pageNavigators.values.first {
      $0 !== oldOwner && $0 !== sibling
    })
    let replacementID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === replacement
    }?.key)
    XCTAssertNotEqual(oldID, replacementID)
    XCTAssertNotEqual(oldID, siblingID)
    XCTAssertNotEqual(replacementID, siblingID)

    var lateInput: [(UInt64, String, Data)] = []
    var releases: [UInt64] = []
    var ownersAtLateInput: (UInt64, UInt64, UInt64)?
    sRuntimeRetirementEvent = { node, name, bytes in
      if node == oldEditorID && ["edit", "focusChange", "submit"].contains(name) {
        lateInput.append((node, name, bytes))
        if host.pageNavigators[oldID] === oldOwner &&
            host.pageNavigators[replacementID] === replacement &&
            host.pageNavigators[siblingID] === sibling {
          ownersAtLateInput = (oldID, replacementID, siblingID)
        }
      }
      if node == oldID && name == "navigation" && bytes.count > 2 && bytes[2] == 8 {
        releases.append(node)
      }
    }

    oldEditor.insertText("x")
    waitUntil("The retained UIKit editor delivers a late native input event") {
      !lateInput.isEmpty
    }
    XCTAssertTrue(host.pageNavigators[oldID] === oldOwner)
    XCTAssertTrue(host.pageNavigators[replacementID] === replacement)
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)
    XCTAssertEqual(lateInput.first?.0, oldEditorID)
    XCTAssertEqual(lateInput.first?.1, "edit")
    XCTAssertEqual(ownersAtLateInput?.0, oldID)
    XCTAssertEqual(ownersAtLateInput?.1, replacementID)
    XCTAssertEqual(ownersAtLateInput?.2, siblingID)
    XCTAssertTrue(label("A editor state: A retained; edits=0 submits=0"),
                  "Old native input must not update its retired Dart controller or callbacks")

    XCTAssertTrue(releases.isEmpty)
    pop.finish()

    waitUntil("Old A releases after its UIKit transition") {
      releases == [oldID] && host.pageNavigators[oldID] == nil
    }
    waitUntil("Old A disposes each route once") {
      label("A disposed: root=1 detail=1; during lease=0") &&
        label("A result: done; B result: pending")
    }
    XCTAssertNil(host.registry[oldEditorID])
    XCTAssertNil(oldEditor.nodeId)
    XCTAssertNil(oldEditor.host)
    XCTAssertFalse(oldEditor.isFirstResponder)

    try XCTUnwrap(button("Push A detail")).sendActions(for: .touchUpInside)
    waitUntil("A2 editor remains independent") {
      button("Pop A detail") != nil &&
        label("A editor state: A retained; edits=0 submits=0") &&
        replacement.controller.viewControllers.count == 2 &&
        replacement.controller.transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop A detail")).sendActions(for: .touchUpInside)
    waitUntil("A2 result settles once") {
      label("A result: done; B result: pending")
    }

    try XCTUnwrap(button("Push B detail")).sendActions(for: .touchUpInside)
    waitUntil("B editor remains independent") {
      button("Pop B detail") != nil &&
        label("B editor state: B retained; edits=0 submits=0") &&
        sibling.controller.viewControllers.count == 2 &&
        sibling.controller.transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop B detail")).sendActions(for: .touchUpInside)
    waitUntil("B result settles once") {
      label("A result: done; B result: done")
    }
    XCTAssertEqual(releases, [oldID])
    XCTAssertTrue(host.pageNavigators[replacementID] === replacement)
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)
  }

  @MainActor
  func testMountedRetiredSheetTerminalAfterA2Mounts() throws {
    let host = NativelyIosHost.shared

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title && $0.window != nil }
    }

    func label(_ text: String) -> Bool {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.window != nil && $0.text == text }
    }

    func waitUntil(_ description: String, timeout: TimeInterval = 5,
                   _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(timeout)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      if !condition() {
        let visibleLabels = host.registry.values.compactMap { paintLabel($0) }
          .filter { $0.window != nil }.compactMap(\.text)
        print("SHEET_OVERLAP_DIAGNOSTIC \(description): \(visibleLabels)")
      }
      XCTAssertTrue(condition(), description)
    }

    waitUntil("A home commits and B mounts") {
      label("Home committed") && button("Open sheet") != nil &&
        button("Push B detail") != nil && host.pageNavigators.count == 2
    }
    let oldButton = try XCTUnwrap(button("Open sheet"))
    let oldOwner = try XCTUnwrap(host.pageNavigators.values.first {
      oldButton.isDescendant(of: $0.controller.view)
    })
    let oldID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === oldOwner
    }?.key)
    let siblingButton = try XCTUnwrap(button("Push B detail"))
    let sibling = try XCTUnwrap(host.pageNavigators.values.first {
      siblingButton.isDescendant(of: $0.controller.view)
    })
    let siblingID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === sibling
    }?.key)

    try XCTUnwrap(button("Open sheet")).sendActions(for: .touchUpInside)
    waitUntil("Old A sheet presents and settles") {
      label("Overlay committed") && button("Sheet content") != nil &&
        oldOwner.ownedRoots.count == 2 &&
        oldOwner.controller.topViewController?.presentedViewController != nil &&
        oldOwner.controller.topViewController?.presentedViewController?
          .transitionCoordinator == nil
    }
    let oldOverlay = try XCTUnwrap(
      oldOwner.controller.topViewController?.presentedViewController)

    var releases: [UInt64] = []
    var nativeEvents: [(UInt64, UInt8)] = []
    var ownersAtTerminal: (UInt64, UInt64, UInt64)?
    var replacementID: UInt64?
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      guard name == "navigation", bytes.count > 2 else { return }
      nativeEvents.append((node, bytes[2]))
      guard node == oldID && bytes[2] == 8 else { return }
      releases.append(node)
      if let replacementID,
         host.pageNavigators[replacementID] != nil,
         host.pageNavigators[siblingID] === sibling {
        ownersAtTerminal = (oldID, replacementID, siblingID)
      }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }

    try XCTUnwrap(button("Remove sheet scope")).sendActions(for: .touchUpInside)
    waitUntil("Old sheet dismissal is active after logical retirement") {
      button("Recreate sheet scope") != nil &&
        host.pageNavigators[oldID] === oldOwner &&
        oldOverlay.transitionCoordinator != nil && releases.isEmpty
    }
    try XCTUnwrap(button("Recreate sheet scope")).sendActions(for: .touchUpInside)
    waitUntil("A2 mounts before old sheet terminal") {
      host.pageNavigators.count == 3 &&
        host.pageNavigators[oldID] === oldOwner &&
        host.pageNavigators[siblingID] === sibling && releases.isEmpty
    }
    let replacement = try XCTUnwrap(host.pageNavigators.values.first {
      $0 !== oldOwner && $0 !== sibling
    })
    replacementID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === replacement
    }?.key)
    XCTAssertNotEqual(oldID, replacementID)
    XCTAssertNotEqual(oldID, siblingID)
    XCTAssertNotEqual(replacementID, siblingID)
    XCTAssertTrue(replacement.ownedRoots.count <= 1)
    XCTAssertEqual(sibling.ownedRoots.count, 1)

    waitUntil("Only old A releases at UIKit sheet terminal") {
      releases == [oldID] && host.pageNavigators[oldID] == nil
    }
    XCTAssertEqual(ownersAtTerminal?.0, oldID)
    XCTAssertEqual(ownersAtTerminal?.1, replacementID)
    XCTAssertEqual(ownersAtTerminal?.2, siblingID)
    waitUntil("Old A result and disposal settle once") {
      label("Sheet result: null") &&
        label("Sheet releases: 1 routes=2") &&
        label("Sheet disposed: home=1 detail=1 during lease=0")
    }
    waitUntil("A2 initial route commits after the old terminal") {
      // ownedRoots includes prepared routes; wait for this owner's acknowledged
      // settlement (released event) before sending input to the initial page.
      replacement.ownedRoots.count == 1 && button("Open sheet") != nil &&
        nativeEvents.contains { $0.0 == replacementID && $0.1 == 5 } &&
        replacement.controller.transitionCoordinator == nil
    }
    XCTAssertTrue(host.pageNavigators[replacementID!] === replacement)
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)
    XCTAssertEqual(replacement.ownedRoots.count, 1)
    XCTAssertEqual(sibling.ownedRoots.count, 1)
    XCTAssertTrue(label("B result: pending"))

    try XCTUnwrap(button("Open sheet")).sendActions(for: .touchUpInside)
    waitUntil("A2 sheet commits") {
      button("Pop sheet") != nil &&
        replacement.controller.topViewController?.presentedViewController != nil &&
        replacement.controller.topViewController?.presentedViewController?
          .transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop sheet")).sendActions(for: .touchUpInside)
    waitUntil("A2 sheet result settles independently") {
      label("Sheet result: done")
    }

    try XCTUnwrap(button("Push B detail")).sendActions(for: .touchUpInside)
    waitUntil("B detail commits") {
      button("Pop B detail") != nil &&
        sibling.controller.viewControllers.count == 2 &&
        sibling.controller.transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop B detail")).sendActions(for: .touchUpInside)
    waitUntil("B result settles independently") {
      label("B result: done")
    }
    XCTAssertEqual(releases, [oldID])
    XCTAssertTrue(host.pageNavigators[replacementID!] === replacement)
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)
  }

  @MainActor
  func testMountedProgrammaticPageRetirementDisposesEachRouteOnce() throws {
    let host = NativelyIosHost.shared
    let button = activeRetirementButton
    func label(_ text: String) -> Bool {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.window != nil && $0.text?.hasPrefix(text) == true }
    }
    func waitUntil(_ message: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, message)
    }

    waitUntil("A and B are mounted") {
      button("Push A then retire") != nil && button("Push B detail") != nil
    }
    button("Push A then retire")?.sendActions(for: .touchUpInside)
    waitUntil("Programmatic push releases A after terminal settlement") {
      button("Recreate A") != nil &&
        label("A result: null; B result: pending") &&
        label("A disposed: root=1 detail=1;")
    }
    XCTAssertNotNil(button("Push B detail"))

    button("Recreate A")?.sendActions(for: .touchUpInside)
    waitUntil("A replacement mounts") { button("Push A detail") != nil }
    button("Push A detail")?.sendActions(for: .touchUpInside)
    waitUntil("A replacement detail commits") {
      button("Pop A then retire") != nil
    }
    button("Pop A then retire")?.sendActions(for: .touchUpInside)
    waitUntil("Programmatic pop releases only the replacement A") {
      button("Recreate A") != nil &&
        label("A result: done; B result: pending") &&
        label("A disposed: root=2 detail=2;")
    }
    XCTAssertNotNil(button("Push B detail"))
  }

  @MainActor
  func testMountedRetirementRecreatesAWhileOldOwnerIsHeld() throws {
    let host = NativelyIosHost.shared

    let button = activeRetirementButton

    func label(_ prefix: String) -> Bool {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.window != nil && $0.text?.hasPrefix(prefix) == true }
    }

    func waitUntil(_ description: String, timeout: TimeInterval = 30,
                   _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(timeout)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      if !condition() {
        let visibleLabels = host.registry.values.compactMap { paintLabel($0) }
          .filter { $0.window != nil }.compactMap(\.text)
        print("RETIREMENT_OVERLAP_DIAGNOSTIC \(description): \(visibleLabels)")
      }
      XCTAssertTrue(condition(), description)
    }

    waitUntil("Both sibling Navigators mount") {
      host.pageNavigators.count == 2 && button("Push A then retire") != nil &&
        button("Push B detail") != nil
    }
    let oldButton = try XCTUnwrap(button("Push A then retire"))
    let oldOwner = try XCTUnwrap(host.pageNavigators.values.first {
      oldButton.isDescendant(of: $0.controller.view)
    })
    let oldID = try XCTUnwrap(host.pageNavigators.first { $0.value === oldOwner }?.key)
    let siblingButton = try XCTUnwrap(button("Push B detail"))
    let sibling = try XCTUnwrap(host.pageNavigators.values.first {
      siblingButton.isDescendant(of: $0.controller.view)
    })
    let siblingID = try XCTUnwrap(host.pageNavigators.first { $0.value === sibling }?.key)

    var releases: [UInt64] = []
    var replacementIDForObservation: UInt64?
    var oldEventsAfterReplacement: [UInt8] = []
    var oldMetricsAfterReplacement: [Data] = []
    var oldMetricsKeptThreeNativeOwners = true
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { node, name, bytes in
      guard name == "navigation", bytes.count > 2, node == oldID else { return }
      if replacementIDForObservation != nil && releases.isEmpty {
        oldEventsAfterReplacement.append(bytes[2])
      }
      if let replacementIDForObservation, releases.isEmpty && bytes[2] == 2 {
        oldMetricsAfterReplacement.append(bytes)
        oldMetricsKeptThreeNativeOwners = oldMetricsKeptThreeNativeOwners &&
          host.pageNavigators[oldID] === oldOwner &&
          host.pageNavigators[replacementIDForObservation] != nil &&
          host.pageNavigators[siblingID] === sibling
      }
      if bytes[2] == 8 { releases.append(node) }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }

    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    try XCTUnwrap(button("Push A then retire")).sendActions(for: .touchUpInside)
    waitUntil("A retirement is scheduled", timeout: 2) {
      button("A retirement scheduled") != nil
    }
    waitUntil("A disappears logically during its push", timeout: 5) {
      button("Recreate A") != nil
    }
    guard button("Recreate A") != nil else { return }
    XCTAssertTrue(releases.isEmpty, "Old A must still await native terminal release")
    XCTAssertTrue(host.pageNavigators[oldID] === oldOwner)
    XCTAssertNotNil(oldOwner.controller.topViewController?.transitionCoordinator)
    guard releases.isEmpty,
          host.pageNavigators[oldID] === oldOwner,
          oldOwner.controller.topViewController?.transitionCoordinator != nil else { return }

    try XCTUnwrap(button("Recreate A")).sendActions(for: .touchUpInside)
    waitUntil("Replacement A mounts before old release", timeout: 5) {
      host.pageNavigators.count == 3 &&
        host.pageNavigators.values.contains { $0 !== oldOwner && $0 !== sibling }
    }
    let replacement = try XCTUnwrap(host.pageNavigators.values.first {
      $0 !== oldOwner && $0 !== sibling
    })
    let replacementID = try XCTUnwrap(host.pageNavigators.first {
      $0.value === replacement
    }?.key)
    XCTAssertNotEqual(replacementID, oldID)
    XCTAssertNotEqual(replacementID, siblingID)
    XCTAssertNotEqual(oldID, siblingID)
    XCTAssertTrue(releases.isEmpty)
    replacementIDForObservation = replacementID
    let replacementBounds = replacement.controller.view.bounds
    let siblingBounds = sibling.controller.view.bounds
    let oldRoute = try XCTUnwrap(oldOwner.controller.topViewController)
    let probedHeight = oldRoute.view.bounds.height - 16
    XCTAssertGreaterThan(probedHeight, 0)
    oldRoute.view.bounds.size.height = probedHeight
    oldRoute.view.setNeedsLayout()
    oldRoute.view.layoutIfNeeded()

    waitUntil("Only the old A owner releases") {
      releases == [oldID] && host.pageNavigators[oldID] == nil &&
        host.pageNavigators[replacementID] === replacement
    }
    XCTAssertTrue(oldMetricsKeptThreeNativeOwners)
    func uint64(_ metrics: Data, _ offset: Int) -> UInt64 {
      (0..<8).reduce(UInt64(0)) { value, index in
        value | UInt64(metrics[offset + index]) << (index * 8)
      }
    }
    // UIKit can report another changed snapshot as the push settles. Identify
    // the test's layout by its route-local height in the metrics payload.
    let oldMetrics = try XCTUnwrap(oldMetricsAfterReplacement.first { metrics in
      metrics.count == 231 && abs(Double(bitPattern: uint64(metrics, 71)) - Double(probedHeight)) < 0.001
    }, "UIKit must report the resized old A route while A2 is mounted")
    XCTAssertEqual(uint64(oldMetrics, 15), oldID)
    XCTAssertGreaterThan(uint64(oldMetrics, 23), 0, "Old metrics must retain its native transaction identity")
    XCTAssertGreaterThan(uint64(oldMetrics, 39), 0, "Old metrics must name its presentation")
    XCTAssertGreaterThan(uint64(oldMetrics, 47), 1, "The layout change must advance old route metrics")
    XCTAssertEqual(Array(oldEventsAfterReplacement.drop(while: { $0 == 2 })), [4, 5, 8],
      "Old push settlement and presentation release must precede exact scoped release after A2 mounts")
    XCTAssertEqual(replacement.controller.view.bounds, replacementBounds)
    XCTAssertEqual(sibling.controller.view.bounds, siblingBounds)
    waitUntil("Old A routes dispose once and return null") {
      label("A disposed: root=1 detail=1;") &&
        label("A result: null; B result: pending")
    }
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)

    try XCTUnwrap(button("Push A detail")).sendActions(for: .touchUpInside)
    waitUntil("Replacement A detail commits") {
      button("Pop A detail") != nil &&
        replacement.controller.viewControllers.count == 2 &&
        replacement.controller.transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop A detail")).sendActions(for: .touchUpInside)
    waitUntil("Replacement A result settles independently", timeout: 5) {
      label("A result: done; B result: pending")
    }

    try XCTUnwrap(button("Push B detail")).sendActions(for: .touchUpInside)
    waitUntil("B detail remains usable") {
      button("Pop B detail") != nil && sibling.controller.viewControllers.count == 2 &&
        sibling.controller.transitionCoordinator == nil
    }
    try XCTUnwrap(button("Pop B detail")).sendActions(for: .touchUpInside)
    waitUntil("B result settles independently", timeout: 5) {
      label("A result: done; B result: done")
    }
    XCTAssertEqual(releases, [oldID])
    XCTAssertTrue(host.pageNavigators[replacementID] === replacement)
    XCTAssertTrue(host.pageNavigators[siblingID] === sibling)
  }

  private func verifyScopedPageTransitionRetirement(
    pop: Bool, resetDuringTransition: Bool = false,
    interactiveCancellation: Bool? = nil,
    publicationOpenDuringInteraction: Bool = false
  ) throws {
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = publicationOpenDuringInteraction
      ? try XCTUnwrap(previousKey) : UIWindow(windowScene: scene)
    let parent = publicationOpenDuringInteraction
      ? try XCTUnwrap(window.rootViewController) : UIViewController()
    if !publicationOpenDuringInteraction {
      window.rootViewController = parent
      window.backgroundColor = .systemBackground
      window.makeKeyAndVisible()
    }
    parent.loadViewIfNeeded()
    parent.view.backgroundColor = .systemBackground
    let host = NativelyIosHost()
    host.rootView = parent.view
    XCTAssertEqual(host.setPresentationController(parent), .ok)
    let owner = try NativelyPageNavigation(host: host, container: parent.view,
      epoch: 1, navigator: 900)
    defer {
      scopedInteractiveBegin = nil
      observedNavigation = nil
      sRetirementEvent = nil
      host.reset()
      if !publicationOpenDuringInteraction {
        window.isHidden = true
        previousKey?.makeKeyAndVisible()
      }
    }

    var tags: [UInt8] = []
    var activeID: NativelyNavigationIdentity?
    var activePresentation: UInt64 = 0
    var measuredGeneration: UInt64?
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "navigation", bytes.count > 2 {
        tags.append(bytes[2])
        if bytes[2] == 2, bytes.count >= 55 {
          let generation = (0..<8).reduce(UInt64(0)) {
            $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
          }
          // Generation 1 is the provisional pre-push sample.
          if generation > 1 { measuredGeneration = generation }
        }
      } else if name == "__natively_runtime_frame__",
                let id = activeID, let generation = measuredGeneration {
        measuredGeneration = nil
        do {
          XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 2,
            identity: id, presentation: activePresentation, generation: generation)))
          XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 3,
            identity: id)))
        } catch { XCTFail("Native preparation failed: \(error)") }
      }
    }
    func waitFor(_ label: String, _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(8)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertTrue(condition(), label)
    }
    func createRoot(_ presentation: NativelyNavigationPresentation) {
      let batch = buildBatchBuffer(commands: [
        .createNode(id: presentation.root, viewType: "UIView")
      ])
      batch.withUnsafeBytes { raw in
        XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
      }
      host.registry[presentation.root]?.backgroundColor =
        presentation.root == 902 ? .systemMint : .systemBackground
    }
    func push(_ presentation: NativelyNavigationPresentation,
              transaction: UInt64, revision: UInt64, index: UInt32) throws {
      let id = NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: transaction, revision: revision)
      activeID = id
      activePresentation = presentation.presentation
      createRoot(presentation)
      try owner.prepare(NativelyNavigationCommand(action: 1, identity: id,
        edits: [NativelyNavigationEdit(kind: 1, index: index,
          incoming: presentation)]))
    }

    let first = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
      root: 901, presenter: 0, kind: 0)
    let second = NativelyNavigationPresentation(lifetime: 2, presentation: 2,
      root: 902, presenter: 0, kind: 0)
    try push(first, transaction: 1, revision: 0, index: 0)
    waitFor("Initial page must settle", { tags.contains(4) || tags.contains(6) })
    XCTAssertFalse(tags.contains(6))
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
      identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: 1, revision: 0), outcome: 0, actualRevision: 1)))

    if pop {
      tags.removeAll()
      try push(second, transaction: 3, revision: 1, index: 1)
      waitFor("Second page must settle", { tags.contains(4) || tags.contains(6) })
      XCTAssertFalse(tags.contains(6))
      XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
        identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
          transaction: 3, revision: 1), outcome: 0, actualRevision: 2)))
      XCTAssertEqual(owner.controller.viewControllers.count, 2)
    }

    var publicationOpen: (() -> Void)?
    if publicationOpenDuringInteraction {
      let heldBranch = buildBatchBuffer(commands: [
        .createNode(id: 910, viewType: "UIView"),
        .createNode(id: 911, viewType: "UIView"),
        .setFrame(id: 910, x: 150, y: 300, width: 120, height: 120),
        .setFrame(id: 911, x: 0, y: 0, width: 120, height: 120),
        .insertChild(parentId: 910, childId: 911, index: 0),
        .insertChild(parentId: 902, childId: 910, index: 0),
      ])
      heldBranch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
      let heldView = try XCTUnwrap(host.registry[911])
      let heldBoundary = try XCTUnwrap(host.registry[910])
      heldView.backgroundColor = .systemMint
      publicationOpen = {
        XCTAssertTrue(heldView.superview === heldBoundary)
        XCTAssertNotNil(owner.controller.transitionCoordinator)
        let identity = NativelyPublicationIdentity(
          sessionEpoch: host.navigationEpoch, boundaryNodeId: 910,
          publicationId: 1, expectedPublishedGeneration: 0,
          candidateRootId: 912)
        XCTAssertEqual(host.openPublication(NativelyPublicationOpen(
          identity: identity, oldRootId: 911, scopeKind: 0)), .ok)
        XCTAssertTrue(host.registry[911] === heldView)
        XCTAssertTrue(host.isPublicationHeldNode(911))
        XCTAssertNotNil(owner.controller.transitionCoordinator,
          "OPEN must leave UIKit's accepted Back interaction active")
      }
    }

    if let interactiveCancellation {
      tags.removeAll()
      try verifyScopedInteractivePageRetirement(
        owner: owner, host: host, tags: { tags },
        cancellation: interactiveCancellation, openDuringInteraction: publicationOpen
      )
      return
    }

    tags.removeAll()
    let transaction: UInt64 = pop ? 5 : 3
    let revision: UInt64 = pop ? 2 : 1
    let id = NativelyNavigationIdentity(epoch: 1, navigator: 900,
      transaction: transaction, revision: revision)
    activeID = id
    if pop {
      try owner.prepare(NativelyNavigationCommand(action: 1, identity: id,
        edits: [NativelyNavigationEdit(kind: 0, index: 1,
          lifetime: 2, oldPresentation: 2)]))
      XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 3,
        identity: id)))
    } else {
      try push(second, transaction: transaction, revision: revision, index: 1)
    }
    waitFor("UIKit must own the page transition", {
      owner.controller.transitionCoordinator != nil || tags.contains(4) || tags.contains(6)
    })
    XCTAssertNotNil(owner.controller.transitionCoordinator,
      "The overlap test must observe an active UIKit transition")
    if resetDuringTransition {
      host.reset()
      XCTAssertNil(host.pageNavigators[900])
      XCTAssertNil(owner.controller.parent)
      XCTAssertNil(host.registry[901])
      XCTAssertNil(host.registry[902])
      RunLoop.main.run(until: Date().addingTimeInterval(0.5))
      XCTAssertFalse(tags.contains(8),
        "Whole-session reset must not emit a stale scoped release")
      return
    }
    let retire = NativelyNavigationCommand(action: 6,
      identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: transaction + 2, revision: revision + 1))
    XCTAssertFalse(owner.acceptsControl(retire),
      "Retirement must wait for the accepted page transaction")
    XCTAssertFalse(tags.contains(8))

    waitFor("UIKit must settle the page transition", {
      tags.contains(4) || tags.contains(6)
    })
    XCTAssertFalse(tags.contains(6))
    XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
      identity: id, outcome: 0, actualRevision: revision + 1)))
    XCTAssertTrue(try owner.control(retire))
    waitFor("Native scope must release after settlement", { tags.contains(8) })
    XCTAssertEqual(tags.filter { $0 == 8 }.count, 1)
    XCTAssertNil(host.pageNavigators[900])
    XCTAssertNil(owner.controller.parent)
    XCTAssertNil(host.registry[901]?.superview)
    XCTAssertNil(host.registry[902]?.superview)
  }

  private func verifyScopedInteractivePageRetirement(
    owner: NativelyPageNavigation, host: NativelyIosHost,
    tags: () -> [UInt8], cancellation: Bool,
    openDuringInteraction: (() -> Void)? = nil
  ) throws {
    let gesture = try XCTUnwrap(owner.controller.view.gestureRecognizers?
      .first { $0.name == "NativelyNoChromeEdgePop" }
      ?? owner.controller.interactivePopGestureRecognizer)
    XCTAssertTrue(gesture.isEnabled)
    observedNavigation = owner.controller
    interactiveOutcomes = []
    var beganDuringInteraction = false
    var checkedActiveRetirement = false
    scopedInteractiveBegin = {
      beganDuringInteraction = true
    }
    gesture.addTarget(self, action: #selector(observeInteractivePop(_:)))
    defer { gesture.removeTarget(self, action: #selector(observeInteractivePop(_:))) }

    print("NATIVELY_RETIREMENT_SWIPE_READY \(cancellation ? "cancel" : "commit")")
    let expected = cancellation ? [1, 2] : [0]
    let deadline = Date().addingTimeInterval(180)
    while (interactiveOutcomes.isEmpty || !tags().contains(4)) && Date() < deadline {
      if !checkedActiveRetirement, beganDuringInteraction, tags().contains(1),
         owner.controller.transitionCoordinator?.isInteractive == true {
        checkedActiveRetirement = true
        openDuringInteraction?()
        XCTAssertFalse(owner.acceptsControl(NativelyNavigationCommand(action: 6,
          identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
            transaction: 5, revision: 2))))
      }
      RunLoop.main.run(until: Date().addingTimeInterval(0.02))
    }
    XCTAssertTrue(beganDuringInteraction, "External swipe must begin under UIKit ownership")
    XCTAssertTrue(checkedActiveRetirement,
      "Retirement must be checked after UIKit has started its interactive transaction")
    XCTAssertEqual(interactiveOutcomes, [cancellation])
    XCTAssertEqual(tags().filter { $0 == 1 }.count, 1)
    XCTAssertEqual(tags().filter { $0 == 3 }.count, 1)
    XCTAssertEqual(tags().filter { $0 == 4 }.count, 1)
    XCTAssertFalse(tags().contains(8))
    XCTAssertEqual(owner.controller.viewControllers.count, expected.count)
    if openDuringInteraction != nil {
      XCTAssertTrue(host.isPublicationHeldNode(911),
        "The local hold must remain valid through UIKit's terminal Back outcome")
    }
    guard beganDuringInteraction, interactiveOutcomes == [cancellation] else { return }

    let nativeTransaction: UInt64 = 2
    let nativeIdentity = NativelyNavigationIdentity(epoch: 1, navigator: 900,
      transaction: nativeTransaction, revision: 2)
    XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
      identity: nativeIdentity, outcome: cancellation ? 1 : 0,
      actualRevision: cancellation ? 2 : 3)))
    let retire = NativelyNavigationCommand(action: 6,
      identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: 5, revision: cancellation ? 2 : 3))
    XCTAssertTrue(try owner.control(retire))
    let releaseDeadline = Date().addingTimeInterval(8)
    while !tags().contains(8) && Date() < releaseDeadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    XCTAssertEqual(tags().filter { $0 == 8 }.count, 1)
    XCTAssertNil(host.pageNavigators[900])
    XCTAssertNil(owner.controller.parent)
    XCTAssertNil(host.registry[901]?.superview)
    XCTAssertNil(host.registry[902]?.superview)
  }

  private func verifyScopedOverlayRetirement(kind: UInt8,
                                             activeDismissal: Bool = false) throws {
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: scene)
    let parent = UIViewController()
    window.rootViewController = parent
    window.makeKeyAndVisible()
    parent.loadViewIfNeeded()
    let host = NativelyIosHost()
    host.rootView = parent.view
    XCTAssertEqual(host.setPresentationController(parent), .ok)
    let owner = try NativelyPageNavigation(host: host, container: parent.view,
      epoch: 1, navigator: 900)
    defer {
      sRetirementEvent = nil
      host.reset()
      window.isHidden = true
      previousKey?.makeKeyAndVisible()
    }

    var tags: [UInt8] = []
    var activeID: NativelyNavigationIdentity?
    var activePresentation: UInt64 = 0
    var measuredGeneration: UInt64?
    host.eventDispatcher = retirementEventDispatcher
    sRetirementEvent = { name, bytes in
      if name == "navigation", bytes.count > 2 {
        tags.append(bytes[2])
        if bytes[2] == 2, bytes.count >= 55 {
          let generation = (0..<8).reduce(UInt64(0)) {
            $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
          }
          // Generation 1 is the provisional pre-push sample.
          if generation > 1 { measuredGeneration = generation }
        }
      } else if name == "__natively_runtime_frame__",
                let id = activeID, let generation = measuredGeneration {
        measuredGeneration = nil
        do {
          XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 2,
            identity: id, presentation: activePresentation, generation: generation)))
          XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 3,
            identity: id)))
        } catch { XCTFail("Native preparation failed: \(error)") }
      }
    }
    func waitFor(_ label: String, _ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(8)
      while !condition() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      XCTAssertTrue(condition(), label)
    }
    func commit(_ presentation: NativelyNavigationPresentation,
                transaction: UInt64, revision: UInt64, index: UInt32) throws {
      let id = NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: transaction, revision: revision)
      activeID = id
      activePresentation = presentation.presentation
      tags.removeAll()
      let create = buildBatchBuffer(commands: [
        .createNode(id: presentation.root, viewType: "UIView")
      ])
      create.withUnsafeBytes { raw in
        XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
      }
      try owner.prepare(NativelyNavigationCommand(action: 1, identity: id,
        edits: [NativelyNavigationEdit(kind: 1, index: index,
          incoming: presentation)]))
      waitFor("UIKit must settle the presentation", { tags.contains(4) || tags.contains(6) })
      XCTAssertFalse(tags.contains(6), "Preparation must not fault")
      XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
        identity: id, outcome: 0, actualRevision: revision + 1)))
    }

    try commit(NativelyNavigationPresentation(lifetime: 1, presentation: 1,
      root: 901, presenter: 0, kind: 0), transaction: 1, revision: 0, index: 0)
    try commit(NativelyNavigationPresentation(lifetime: 2, presentation: 2,
      root: 902, presenter: 1, kind: kind), transaction: 3, revision: 1, index: 1)
    XCTAssertEqual(owner.ownedRoots, [901, 902])
    XCTAssertNotNil(owner.controller.topViewController?.presentedViewController)

    tags.removeAll()
    if activeDismissal {
      let id = NativelyNavigationIdentity(epoch: 1, navigator: 900,
        transaction: 5, revision: 2)
      let overlay = try XCTUnwrap(owner.controller.topViewController?.presentedViewController)
      try owner.prepare(NativelyNavigationCommand(action: 1, identity: id,
        edits: [NativelyNavigationEdit(kind: 0, index: 1,
          lifetime: 2, oldPresentation: 2)]))
      XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 3,
        identity: id)))
      XCTAssertNotNil(overlay.transitionCoordinator,
        "UIKit must own an active dismissal before retirement")
      let premature = NativelyNavigationCommand(action: 6,
        identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
          transaction: 7, revision: 3))
      XCTAssertFalse(owner.acceptsControl(premature))
      XCTAssertFalse(tags.contains(8))
      waitFor("UIKit dismissal must settle", { tags.contains(4) || tags.contains(6) })
      XCTAssertFalse(tags.contains(6))
      XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
      XCTAssertTrue(try owner.control(NativelyNavigationCommand(action: 4,
        identity: id, outcome: 0, actualRevision: 3)))
      XCTAssertNil(owner.controller.topViewController?.presentedViewController)
      XCTAssertTrue(try owner.control(premature))
    } else {
      let retire = NativelyNavigationCommand(action: 6,
        identity: NativelyNavigationIdentity(epoch: 1, navigator: 900,
          transaction: 5, revision: 2))
      XCTAssertTrue(try owner.control(retire))
    }
    waitFor("UIKit dismissal must finish before navigatorReleased", { tags.contains(8) })
    XCTAssertEqual(tags.filter { $0 == 8 }.count, 1)
    XCTAssertNil(host.pageNavigators[900])
    XCTAssertNil(owner.controller.parent)
    XCTAssertNil(host.registry[901]?.superview)
    XCTAssertNil(host.registry[902]?.superview)
  }
  @objc private func observeInteractivePop(_ recognizer: UIGestureRecognizer) {
    guard recognizer.state == .began else { return }
    scopedInteractiveBegin?()
    DispatchQueue.main.async { [weak self] in
      guard let self, let coordinator = self.observedNavigation?.transitionCoordinator,
            coordinator.isInteractive else { return }
      coordinator.animate(alongsideTransition: nil) { context in
        self.interactiveOutcomes.append(context.isCancelled)
        print("NATIVELY_INTERACTIVE_OUTCOME cancelled=\(context.isCancelled)")
      }
    }
  }

  func testNativeOverlayApplicationRuntime() {
    runNativeOverlayApplicationRuntime()
  }

  private func runNativeOverlayApplicationRuntime() {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func homeButton() -> UIButton? {
      let initial = button("Push details")
      let retained = button("Push again (done)")
      return [initial, retained].compactMap { $0 }.first { $0.window != nil }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let nav = controller as? UINavigationController { return nav }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ label: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }
    waitUntil("Initial route committed") {
      homeButton() != nil &&
        navigation(host.rootView?.window?.rootViewController)?.viewControllers.count == 1 &&
        navigation(host.rootView?.window?.rootViewController)?
          .topViewController?.presentedViewController == nil
    }
    guard let home = homeButton(),
          let nav = navigation(host.rootView?.window?.rootViewController) else {
      return XCTFail("Run with navigation_modal_main.dart or navigation_sheet_main.dart")
    }
    let original = nav.viewControllers.first
    home.sendActions(for: .touchUpInside)
    waitUntil("Native overlay presents prepared content") {
      button("Pop details")?.window != nil &&
        nav.topViewController?.presentedViewController != nil
    }
    guard let detail = button("Pop details"),
          let overlay = nav.topViewController?.presentedViewController else {
      return XCTFail("Missing native overlay")
    }
    XCTAssertEqual(nav.viewControllers.count, 1)
    XCTAssertTrue(nav.viewControllers.first === original)
    XCTAssertTrue(detail.isDescendant(of: overlay.view))
    detail.sendActions(for: .touchUpInside)
    waitUntil("Native overlay dismisses and releases content") {
      nav.topViewController?.presentedViewController == nil &&
        button("Push again (done)") === home &&
        !host.registry.values.contains { $0 === detail }
    }
    XCTAssertTrue(nav.viewControllers.first === original)
    XCTAssertNil(detail.window)
  }

  @MainActor
  func testPublicRouterPresentationApplicationRuntime() {
    let host = NativelyIosHost.shared

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }

    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let nav = controller as? UINavigationController { return nav }
      return controller.children.compactMap { navigation($0) }.first
    }

    func waitUntil(_ label: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }

    waitUntil("Public Router home committed") {
      button("Present modal")?.window != nil &&
        button("Present sheet")?.window != nil
    }
    guard let nav = navigation(host.rootView?.window?.rootViewController),
          let modalButton = button("Present modal"),
          let sheetButton = button("Present sheet") else {
      return XCTFail("Run with lib/navigation_router_main.dart")
    }
    XCTAssertEqual(nav.viewControllers.count, 1)
    let home = nav.viewControllers.first

    for (launch, expectedStyle) in [
      (modalButton, UIModalPresentationStyle.fullScreen),
      (sheetButton, UIModalPresentationStyle.pageSheet),
    ] {
      launch.sendActions(for: .touchUpInside)
      // sendActions bypasses UIKit hit testing. Wait for the same interaction
      // window as a real tap, including completion of the presentation.
      waitUntil("Router overlay accepts dismissal") {
        guard let overlay = nav.topViewController?.presentedViewController,
              let dismiss = button("Dismiss with result") else { return false }
        return !overlay.isBeingPresented && overlay.transitionCoordinator == nil &&
          dismiss.isEnabled && dismiss.window != nil && dismiss.isDescendant(of: overlay.view)
      }
      guard let overlay = nav.topViewController?.presentedViewController,
            let dismiss = button("Dismiss with result") else {
        return XCTFail("Missing public Router overlay")
      }
      XCTAssertEqual(overlay.modalPresentationStyle, expectedStyle)
      XCTAssertTrue(dismiss.isDescendant(of: overlay.view))
      XCTAssertTrue(nav.viewControllers.first === home)
      dismiss.sendActions(for: .touchUpInside)
      waitUntil("Router overlay settles once and reveals home") {
        nav.topViewController?.presentedViewController == nil &&
          overlay.viewIfLoaded?.window == nil && launch.window != nil && launch.isEnabled &&
          button("Present modal") === modalButton &&
          host.registry.values.contains {
            paintLabel($0)?.text == "Overlay result: done"
          }
      }
      XCTAssertEqual(nav.viewControllers.count, 1)
    }
  }

  @MainActor
  func testPublicRouterPolicyApplicationRuntime() throws {
    let host = NativelyIosHost.shared

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }

    func visibleLabel(_ title: String) -> Bool {
      host.registry.values.compactMap { paintLabel($0) }
        .contains { $0.text == title && $0.window != nil }
    }

    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let nav = controller as? UINavigationController { return nav }
      return controller.children.compactMap { navigation($0) }.first
    }

    func waitUntil(_ label: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }

    waitUntil("Policy home committed") {
      button("Open protected account")?.window != nil
    }
    guard let nav = navigation(host.rootView?.window?.rootViewController),
          let openAccount = button("Open protected account"),
          let openPremium = button("Open async premium"),
          let approvePremium = button("Approve async premium") else {
      return XCTFail("Run with lib/navigation_policy_main.dart")
    }
    func activate(_ title: String) throws {
      // A sheet's controls can attach before UIKit finishes presenting it.
      waitUntil("UIKit is ready for \(title)") {
        let sheet = nav.topViewController?.presentedViewController
        return nav.transitionCoordinator == nil && sheet?.transitionCoordinator == nil &&
          sheet?.isBeingPresented != true && sheet?.isBeingDismissed != true &&
          button(title)?.window != nil && button(title)?.isEnabled == true
      }
      try XCTUnwrap(button(title)).sendActions(for: .touchUpInside)
    }

    let homeController = nav.topViewController

    openPremium.sendActions(for: .touchUpInside)
    RunLoop.current.run(until: Date().addingTimeInterval(0.25))
    XCTAssertEqual(nav.viewControllers.count, 1)
    XCTAssertTrue(nav.topViewController === homeController)
    XCTAssertFalse(visibleLabel("Policy premium"))

    approvePremium.sendActions(for: .touchUpInside)
    waitUntil("Async guard admits native Premium and Buy sheet") {
      nav.viewControllers.count == 2 &&
        visibleLabel("You Need to Pay for Premium") &&
        nav.topViewController?.presentedViewController?.sheetPresentationController != nil
    }
    let premiumController = nav.topViewController
    try activate("Dismiss buy")
    waitUntil("Buy sheet releases retained Premium") {
      nav.topViewController === premiumController &&
        nav.topViewController?.presentedViewController == nil &&
        button("Open buy from premium")?.window != nil
    }
    try activate("Open buy from premium")
    waitUntil("Retained Premium presents another native Buy sheet") {
      nav.topViewController === premiumController &&
        nav.topViewController?.presentedViewController?.sheetPresentationController != nil
    }
    try activate("Dismiss buy")
    waitUntil("Retained Premium accepts input after second dismissal") {
      nav.topViewController === premiumController &&
        nav.topViewController?.presentedViewController == nil &&
        button("Pop premium")?.window != nil
    }
    try activate("Pop premium")
    waitUntil("Premium releases back to retained Home") {
      nav.transitionCoordinator == nil && nav.viewControllers.count == 1 &&
        nav.topViewController === homeController &&
        openAccount.window != nil
    }

    openAccount.sendActions(for: .touchUpInside)
    waitUntil("Guard redirects to native Login") {
      nav.transitionCoordinator == nil && nav.viewControllers.count == 2 && visibleLabel("Policy login")
    }
    XCTAssertFalse(visibleLabel("Policy account"))
    nav.popViewController(animated: true)
    waitUntil("UIKit Back dismisses redirected Login") {
      nav.transitionCoordinator == nil && nav.viewControllers.count == 1 &&
        nav.topViewController === homeController &&
        openAccount.window != nil &&
        visibleLabel("Account result: none")
    }

    openAccount.sendActions(for: .touchUpInside)
    waitUntil("Second redirect Login committed") {
      nav.transitionCoordinator == nil && nav.viewControllers.count == 2 && visibleLabel("Policy login")
    }
    let loginController = nav.topViewController
    try activate("Sign in")
    waitUntil("Continuation replaces Login with Account") {
      nav.viewControllers.count == 2 &&
        nav.viewControllers.first === homeController &&
        nav.topViewController !== loginController &&
        visibleLabel("Policy account")
    }
    XCTAssertFalse(visibleLabel("Policy login"))

    try activate("Complete account")
    waitUntil("Original typed caller receives Account result") {
      nav.transitionCoordinator == nil && nav.viewControllers.count == 1 &&
        nav.topViewController === homeController &&
        visibleLabel("Account result: approved")
    }

    openAccount.sendActions(for: .touchUpInside)
    waitUntil("Direct Account navigation remains available") {
      nav.viewControllers.count == 2 && visibleLabel("Policy account")
    }
    try activate("Sign out")
    waitUntil("Reactive refresh redirects Account to Login") {
      visibleLabel("Policy login") && !visibleLabel("Policy account")
    }
  }

  func testPublicRouterProductPopRetainsStoreActions() {
    let host = NativelyIosHost.shared

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }

    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let nav = controller as? UINavigationController { return nav }
      return controller.children.compactMap { navigation($0) }.first
    }

    func waitUntil(_ label: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }

    waitUntil("Router Home is ready") { button("Go to product 100")?.window != nil }
    guard let nav = navigation(host.rootView?.window?.rootViewController),
          let go = button("Go to product 100") else {
      return XCTFail("Run with lib/navigation_router_main.dart")
    }

    go.sendActions(for: .touchUpInside)
    waitUntil("Product committed") {
      nav.viewControllers.count == 2 && button("Pop with result")?.window != nil
    }
    guard let store = button("Go home"),
          let storeController = nav.viewControllers.first,
          let pop = button("Pop with result") else {
      return XCTFail("Missing Store or Product content")
    }

    pop.sendActions(for: .touchUpInside)
    waitUntil("Store restored") {
      nav.viewControllers.count == 1 && nav.topViewController === storeController &&
        button("Go home") === store && store.window != nil
    }

    button("Push product 100")?.sendActions(for: .touchUpInside)
    waitUntil("Retained Store action pushes Product") {
      nav.viewControllers.count == 2 && button("Pop with result")?.window != nil
    }
    button("Pop with result")?.sendActions(for: .touchUpInside)
    waitUntil("Retained Store restored again") {
      nav.viewControllers.count == 1 && button("Go home") === store
    }
    store.sendActions(for: .touchUpInside)
    waitUntil("Retained Store action returns Home") {
      nav.viewControllers.count == 1 && button("Go to product 100")?.window != nil
    }
  }

  @MainActor
  func testSheetContentTracksNativeDetentResize() throws {
    try runSheetContentTracksNativeDetentResize()
  }

  @MainActor
  private func runSheetContentTracksNativeDetentResize() throws {
    let wasIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
    UIApplication.shared.isIdleTimerDisabled = true
    defer { UIApplication.shared.isIdleTimerDisabled = wasIdleTimerDisabled }

    let host = NativelyIosHost.shared

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func homeButton() -> UIButton? {
      let initial = button("Push details")
      let retained = button("Push again (done)")
      return [initial, retained].compactMap { $0 }.first { $0.window != nil }
    }

    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let navigation = controller as? UINavigationController { return navigation }
      return controller.children.compactMap { navigation($0) }.first
    }

    func waitUntil(_ label: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil
      )
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }

    waitUntil("Sheet example Home has no active presentation") {
      guard let nav = navigation(host.rootView?.window?.rootViewController) else {
        return false
      }
      return homeButton() != nil && nav.viewControllers.count == 1 &&
        nav.topViewController?.presentedViewController == nil
    }
    let home = try XCTUnwrap(homeButton())
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))
    home.sendActions(for: .touchUpInside)

    waitUntil("Sheet content presented") {
      button("Pop details")?.window != nil &&
        nav.topViewController?.presentedViewController?.sheetPresentationController != nil
    }
    let detail = try XCTUnwrap(button("Pop details"))
    let sheet = try XCTUnwrap(nav.topViewController?.presentedViewController)
    let presentation = try XCTUnwrap(sheet.sheetPresentationController)

    var content = detail as UIView
    while let parent = content.superview, parent !== sheet.view { content = parent }
    XCTAssertTrue(content.superview === sheet.view)

    // Observe live UIKit and canonical content geometry without using pixels as
    // layout authority. The display link is confined to this acceptance test.
    var maxBottomGap: CGFloat = 0
    var maximumRouteHeight: CGFloat = 0
    var samples = 0
    let observer = NativeSequenceFrameObserver()
    observer.onFrame = {
      samples += 1
      let gap = sheet.view.bounds.maxY - content.frame.maxY
      maxBottomGap = max(maxBottomGap, gap)
      maximumRouteHeight = max(maximumRouteHeight, sheet.view.bounds.height)
    }
    observer.start()
    defer { observer.stop() }

    let mediumHeight = sheet.view.bounds.height
    presentation.animateChanges { presentation.selectedDetentIdentifier = .large }
    waitUntil("UIKit expands sheet") {
      sheet.view.bounds.height > mediumHeight + 50 &&
        presentation.selectedDetentIdentifier == .large
    }
    let largeHeight = sheet.view.bounds.height
    presentation.animateChanges { presentation.selectedDetentIdentifier = .medium }
    waitUntil("UIKit contracts sheet") {
      sheet.view.bounds.height < largeHeight - 50 &&
        presentation.selectedDetentIdentifier == .medium
    }

    print("NATIVELY_SHEET_GEOMETRY samples=\(samples) maxBottomGap=\(maxBottomGap) " +
      "maximumRouteHeight=\(maximumRouteHeight) route=\(sheet.view.bounds) content=\(content.frame) " +
      "insets=\(sheet.view.safeAreaInsets)")
    XCTAssertGreaterThan(samples, 0)
    XCTAssertGreaterThan(maximumRouteHeight, mediumHeight + 50)
    XCTAssertLessThanOrEqual(maxBottomGap, 1, "Route content must track UIKit detent changes")

    detail.sendActions(for: .touchUpInside)
    waitUntil("Sheet dismissal settles and retains Home input") {
      nav.topViewController?.presentedViewController == nil &&
        button("Push again (done)") === home &&
        !host.registry.values.contains { $0 === detail }
    }
    XCTAssertNil(detail.window)
  }

  @MainActor
  func testSheetSequenceDetentThenOverlay() throws {
    try runSheetContentTracksNativeDetentResize()
    runNativeOverlayApplicationRuntime()
  }

  @MainActor
  func testSheetSequenceOverlayThenDetent() throws {
    runNativeOverlayApplicationRuntime()
    try runSheetContentTracksNativeDetentResize()
  }

  // Opt-in manual-input acceptance: real simulator/device swipes drive UIKit.
  func testPublicNativeSwipeCommitAndCancellation() throws {
    guard ProcessInfo.processInfo.environment["NATIVELY_MANUAL_SWIPE_TEST"] == "1" else {
      throw XCTSkip("Requires real swipe input during the acceptance run")
    }
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let nav = controller as? UINavigationController { return nav }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ message: String, timeout: TimeInterval = 30, _ condition: @escaping () -> Bool) {
      XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout), .completed, message)
    }
    waitUntil("Initial public route") { button("Push details")?.window != nil }
    let home = try XCTUnwrap(button("Push details"))
    let nav = try XCTUnwrap(navigation(home.window?.rootViewController))
    home.sendActions(for: .touchUpInside)
    waitUntil("Public detail committed") {
      button("Pop details")?.window != nil && nav.transitionCoordinator == nil &&
        (nav.view.gestureRecognizers?.contains { $0.name == "NativelyNoChromeEdgePop" && $0.isEnabled } == true ||
         nav.interactivePopGestureRecognizer?.isEnabled == true)
    }
    let detail = try XCTUnwrap(button("Pop details"))
    let controllers = nav.viewControllers
    let fallbackGesture = nav.view.gestureRecognizers?.first { $0.name == "NativelyNoChromeEdgePop" }
    let gesture = try XCTUnwrap(fallbackGesture ?? nav.interactivePopGestureRecognizer)
    interactiveOutcomes = []; observedNavigation = nav
    var gestures = [gesture]
    if fallbackGesture == nil, #available(iOS 26.0, *), let contentGesture = nav.interactiveContentPopGestureRecognizer {
      gestures.append(contentGesture)
    }
    gestures.forEach { $0.addTarget(self, action: #selector(observeInteractivePop(_:))) }
    defer {
      gestures.forEach { $0.removeTarget(self, action: #selector(observeInteractivePop(_:))) }
      observedNavigation = nil
    }
    print("NATIVELY_SWIPE_READY cancel first, then commit nav=\(nav.view.frame) gesture=\(String(describing: gesture.view?.frame)) window=\(String(describing: home.window?.bounds)) enabled=\(gesture.isEnabled) admitted=\(String(describing: gesture.delegate?.gestureRecognizerShouldBegin?(gesture)))")
    waitUntil("A genuine UIKit cancellation", timeout: 180) { self.interactiveOutcomes.count == 1 }
    guard interactiveOutcomes == [true] else {
      return XCTFail("No verified native cancellation; do not proceed to commit assertions")
    }
    XCTAssertEqual(nav.viewControllers.count, 2)
    XCTAssertTrue(nav.viewControllers.last === controllers.last)
    XCTAssertTrue(button("Pop details") === detail)
    XCTAssertTrue(button("Push details") === home)
    XCTAssertNotNil(detail.window)
    waitUntil("Cancellation acknowledged") { gesture.isEnabled && nav.transitionCoordinator == nil }
    print("NATIVELY_SWIPE_CANCEL_VERIFIED now commit")
    waitUntil("A genuine UIKit commit", timeout: 180) { self.interactiveOutcomes.count == 2 }
    XCTAssertEqual(interactiveOutcomes, [true, false])
    waitUntil("Native result adopted and detail released") {
      nav.viewControllers.count == 1 && button("Push details") === home &&
        !host.registry.values.contains { $0 === detail }
    }
    XCTAssertTrue(nav.viewControllers.first === controllers.first)
    XCTAssertNil(detail.window)
  }


  func testSuffixRemovalApplicationRuntime() {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == title }
    }
    func waitUntil(_ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed)
    }
    waitUntil { button("Push details")?.window != nil }
    guard let home = button("Push details") else { return XCTFail("Missing home") }
    home.sendActions(for: .touchUpInside)
    waitUntil { button("Push third")?.window != nil }
    guard let detail = button("Push third") else { return XCTFail("Missing detail") }
    detail.sendActions(for: .touchUpInside)
    waitUntil { button("Return home")?.window != nil }
    guard let third = button("Return home") else { return XCTFail("Missing third route") }
    third.sendActions(for: .touchUpInside)
    waitUntil {
      button("Push details") === home && home.window != nil &&
        !host.registry.values.contains { $0 === detail || $0 === third }
    }
    XCTAssertNil(detail.window)
    XCTAssertNil(third.window)
  }

  func testPublicNavigationApplicationRuntime() {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      for child in controller.children {
        if let value = navigation(child) { return value }
      }
      return nil
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, description)
    }
    waitUntil("Public initial route becomes visible") {
      guard let home = button("Push details"), home.window != nil,
            let nav = navigation(host.rootView?.window?.rootViewController) else { return false }
      return nav.viewControllers.count == 1 && nav.transitionCoordinator == nil
    }
    guard let home = button("Push details"),
          let nav = navigation(host.rootView?.window?.rootViewController) else {
      return XCTFail("Run with lib/navigation_public_main.dart")
    }
    XCTAssertGreaterThan(home.bounds.width, 0)
    XCTAssertGreaterThan(home.bounds.height, 0)
    let initialController = nav.viewControllers.first
    if let window = home.window {
      let point = home.convert(CGPoint(x: home.bounds.midX, y: home.bounds.midY), to: window)
      XCTAssertTrue(window.hitTest(point, with: nil) === home,
                    "Public route button must receive actual touches: \(String(describing: window.hitTest(point, with: nil)))")
    }
    home.sendActions(for: .touchUpInside)
    waitUntil("Public FormScreen push presents a second native page") {
      button("Submit")?.window != nil && nav.viewControllers.count == 2 &&
        nav.transitionCoordinator == nil
    }
    guard let detail = button("Submit") else { return XCTFail("Missing FormScreen") }
    let fallbackGesture = nav.view.gestureRecognizers?.first { $0.name == "NativelyNoChromeEdgePop" }
    if let fallbackGesture {
      XCTAssertTrue(fallbackGesture.isEnabled, "Committed public page must admit native edge-back")
      XCTAssertEqual(nav.interactivePopGestureRecognizer?.isEnabled, false)
    } else {
      XCTAssertEqual(nav.interactivePopGestureRecognizer?.isEnabled, true)
    }
    if #available(iOS 26.0, *) {
      XCTAssertEqual(nav.interactiveContentPopGestureRecognizer?.isEnabled, fallbackGesture == nil)
    }
    if fallbackGesture == nil, let gesture = nav.interactivePopGestureRecognizer {
      XCTAssertEqual(gesture.delegate?.gestureRecognizerShouldBegin?(gesture), true)
    }
    XCTAssertTrue(host.registry.values.contains { $0 === home })
    XCTAssertTrue(nav.viewControllers.first === initialController)
    // The public example deliberately has no programmatic Pop control.
    // UIKit owns the accepted native pop; the route must release without
    // replacing the retained Home button or its logical Navigator lifetime.
    XCTAssertNotNil(nav.popViewController(animated: true))
    waitUntil("Native pop releases FormScreen and restores Home") {
      button("Push details") === home && nav.viewControllers.count == 1 &&
        nav.transitionCoordinator == nil &&
        !host.registry.values.contains { $0 === detail }
    }
    XCTAssertTrue(nav.viewControllers.first === initialController)
    XCTAssertNotNil(home.window)
    XCTAssertNil(detail.window)

    home.sendActions(for: .touchUpInside)
    waitUntil("Public FormScreen can be pushed again") {
      button("Submit")?.window != nil && nav.viewControllers.count == 2 &&
        nav.transitionCoordinator == nil
    }
  }

  @MainActor
  func testWarmBrowsingActivityRetainsPresenterThroughQueryAndNativeBack() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }
        .first { $0.text == text }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, description)
    }

    waitUntil("Router fixture Home is visible") {
      button("Go to product 100")?.window != nil
    }
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))

    func deliver(_ path: String) {
      let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
      activity.webpageURL = URL(string:
        "https://higher-baptist-returns-calculations.trycloudflare.com/app\(path)")
      sceneDelegate.scene(scene, continue: activity)
    }

    deliver("/store/42?tag=one")
    waitUntil("First browsing activity presents Store 42") {
      label("Tag: one")?.window != nil && button("Go home")?.window != nil &&
        nav.viewControllers.count == 1 && nav.transitionCoordinator == nil
    }
    let storeController = try XCTUnwrap(nav.viewControllers.first)
    let goHome = try XCTUnwrap(button("Go home"))

    deliver("/store/42?tag=two")
    waitUntil("Query-only browsing activity updates the retained Store") {
      label("Tag: two")?.window != nil &&
        label("Tag: one") == nil &&
        nav.viewControllers.first === storeController &&
        button("Go home") === goHome &&
        nav.transitionCoordinator == nil
    }
    XCTAssertEqual(nav.viewControllers.count, 1)
    XCTAssertTrue(goHome.window != nil)

    deliver("/store/42/product/100?tag=two")
    waitUntil("Linked Product presents above the retained Store") {
      label("Product 100")?.window != nil &&
        nav.viewControllers.count == 2 &&
        nav.viewControllers.first === storeController &&
        nav.transitionCoordinator == nil
    }
    XCTAssertNotNil(nav.popViewController(animated: true))
    waitUntil("Native Back reveals the same linked Store and control") {
      nav.viewControllers.count == 1 &&
        nav.viewControllers.first === storeController &&
        button("Go home") === goHome && goHome.window != nil &&
        label("Tag: two")?.window != nil &&
        nav.transitionCoordinator == nil
    }
    goHome.sendActions(for: .touchUpInside)
    waitUntil("The retained Store control remains usable") {
      button("Go to product 100")?.window != nil &&
        nav.viewControllers.count == 1 && nav.transitionCoordinator == nil
    }
  }

  @MainActor
  func testWarmBrowsingActivityRetainsNativeEditorComposition() throws {
    let host = NativelyIosHost.shared
    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }
        .first { $0.text == text }
    }
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, description)
    }

    waitUntil("Router fixture navigation is available") {
      navigation(host.rootView?.window?.rootViewController) != nil
    }
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))
    func deliver(_ path: String) {
      let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
      activity.webpageURL = URL(string:
        "https://higher-baptist-returns-calculations.trycloudflare.com/app\(path)")
      sceneDelegate.scene(scene, continue: activity)
    }

    deliver("/")
    waitUntil("Router Home is visible") {
      button("Go to product 100")?.window != nil
    }
    deliver("/editor?tag=one")
    waitUntil("Linked editor is visible") {
      label("Editor tag: one")?.window != nil &&
        host.registry.values.compactMap { $0 as? NativelyTextField }
          .contains { $0.text == "Link editor" && $0.window != nil }
    }
    let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyTextField }
      .first { $0.text == "Link editor" && $0.window != nil })
    let presenter = try XCTUnwrap(nav.viewControllers.first)
    XCTAssertTrue(editor.becomeFirstResponder())
    let insertion = try XCTUnwrap(editor.position(from: editor.beginningOfDocument, offset: 6))
    editor.selectedTextRange = editor.textRange(from: insertion, to: insertion)
    editor.setMarkedText("test", selectedRange: NSRange(location: 4, length: 0))
    let composedText = editor.text
    let marked = try XCTUnwrap(editor.markedTextRange)
    let markedStart = editor.offset(from: editor.beginningOfDocument, to: marked.start)
    let markedEnd = editor.offset(from: editor.beginningOfDocument, to: marked.end)
    XCTAssertEqual(markedEnd - markedStart, 4)
    let selected = try XCTUnwrap(editor.selectedTextRange)
    let selectionStart = editor.offset(from: editor.beginningOfDocument, to: selected.start)
    let selectionEnd = editor.offset(from: editor.beginningOfDocument, to: selected.end)

    deliver("/editor?tag=two")
    waitUntil("Warm query updates the retained editor") {
      label("Editor tag: two")?.window != nil &&
        nav.viewControllers.first === presenter &&
        host.registry.values.contains { $0 === editor }
    }
    XCTAssertTrue(editor.isFirstResponder)
    XCTAssertEqual(editor.text, composedText)
    let retainedMarked = try XCTUnwrap(editor.markedTextRange)
    XCTAssertEqual(editor.offset(from: editor.beginningOfDocument, to: retainedMarked.start),
                   markedStart)
    XCTAssertEqual(editor.offset(from: editor.beginningOfDocument, to: retainedMarked.end),
                   markedEnd)
    let retainedSelection = try XCTUnwrap(editor.selectedTextRange)
    XCTAssertEqual(editor.offset(from: editor.beginningOfDocument, to: retainedSelection.start),
                   selectionStart)
    XCTAssertEqual(editor.offset(from: editor.beginningOfDocument, to: retainedSelection.end),
                   selectionEnd)

    deliver("/store/42")
    waitUntil("Link away releases the editor") {
      label("Store 42")?.window != nil && editor.window == nil &&
        !editor.isFirstResponder
    }
    deliver("/editor?tag=three")
    waitUntil("Link back mounts a fresh editor") {
      label("Editor tag: three")?.window != nil &&
        host.registry.values.compactMap { $0 as? NativelyTextField }
          .contains { $0 !== editor && $0.text == "Link editor" && $0.window != nil }
    }
    let freshEditor = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyTextField }
      .first { $0 !== editor && $0.text == "Link editor" && $0.window != nil })
    XCTAssertFalse(freshEditor.isFirstResponder)
    XCTAssertNil(freshEditor.markedTextRange)
  }

  @MainActor
  private static func sheetAcceptsInput(_ nav: UINavigationController, _ button: UIButton?) -> Bool {
    // sendActions bypasses UIKit hit testing. A window can attach before the
    // presentation finishes, while dismissal is still unavailable.
    guard let sheet = nav.topViewController?.presentedViewController,
          let button, sheet.sheetPresentationController != nil else { return false }
    return !sheet.isBeingPresented && !sheet.isBeingDismissed &&
      sheet.transitionCoordinator == nil && nav.transitionCoordinator == nil &&
      button.isEnabled && button.window != nil && button.isDescendant(of: sheet.view)
  }

  @MainActor
  func testBrowsingActivityGuardedNestedSheetUsesNativePresenter() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func label(_ text: String) -> UILabel? {
      host.registry.values.compactMap { paintLabel($0) }
        .first { $0.text == text }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, description)
    }

    waitUntil("Policy fixture Home is visible") {
      button("Approve async premium")?.window != nil
    }
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))
    let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
    activity.webpageURL = URL(string:
      "https://higher-baptist-returns-calculations.trycloudflare.com/app/premium/buy")

    sceneDelegate.scene(scene, continue: activity)
    XCTAssertEqual(nav.viewControllers.count, 1)
    XCTAssertNil(button("Dismiss buy"))
    try XCTUnwrap(button("Approve async premium")).sendActions(for: .touchUpInside)

    waitUntil("Guarded linked Premium and native sheet commit") {
      label("You Need to Pay for Premium")?.window != nil &&
        nav.viewControllers.count == 1 &&
        Self.sheetAcceptsInput(nav, button("Dismiss buy"))
    }
    let premiumController = nav.topViewController
    let sheet = try XCTUnwrap(nav.topViewController?.presentedViewController)
    let dismiss = try XCTUnwrap(button("Dismiss buy"))
    XCTAssertEqual(sheet.modalPresentationStyle, .pageSheet)
    XCTAssertTrue(dismiss.isDescendant(of: sheet.view))
    dismiss.sendActions(for: .touchUpInside)
    waitUntil("Linked native sheet dismisses to retained Premium") {
      nav.topViewController === premiumController &&
      nav.topViewController?.presentedViewController == nil &&
        button("Open buy from premium")?.window != nil &&
        nav.viewControllers.count == 1
    }
  }

  @MainActor
  func testBrowsingActivityReplacesCommittedSheetWithPage() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, description)
    }

    waitUntil("Policy fixture navigation is available") {
      navigation(host.rootView?.window?.rootViewController) != nil
    }
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))
    func deliver(_ path: String) {
      let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
      activity.webpageURL = URL(string:
        "https://higher-baptist-returns-calculations.trycloudflare.com/app\(path)")
      sceneDelegate.scene(scene, continue: activity)
    }

    deliver("/")
    waitUntil("Policy fixture Home is visible") {
      button("Approve async premium")?.window != nil &&
        nav.topViewController?.presentedViewController == nil
    }

    deliver("/premium/buy")
    try XCTUnwrap(button("Approve async premium")).sendActions(for: .touchUpInside)
    waitUntil("Linked native sheet commits") {
      Self.sheetAcceptsInput(nav, button("Dismiss buy"))
    }
    let oldSheet = try XCTUnwrap(nav.topViewController?.presentedViewController)

    deliver("/")
    waitUntil("Warm Home replaces the native sheet") {
      nav.topViewController?.presentedViewController == nil &&
        oldSheet.view.window == nil &&
        nav.viewControllers.count == 1 &&
        button("Approve async premium")?.window != nil
    }
  }

  @MainActor
  func testBrowsingActivityWaitsForActiveSheetDismissal() throws {
    let host = NativelyIosHost.shared
    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }
        .first { $0.title(for: .normal) == title }
    }
    func navigation(_ controller: UIViewController?) -> UINavigationController? {
      guard let controller else { return nil }
      if let value = controller as? UINavigationController { return value }
      return controller.children.compactMap { navigation($0) }.first
    }
    func waitUntil(_ description: String, _ condition: @escaping () -> Bool) {
      let ready = XCTNSPredicateExpectation(
        predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed, description)
    }

    waitUntil("Policy fixture navigation is available") {
      navigation(host.rootView?.window?.rootViewController) != nil
    }
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first)
    let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
    let nav = try XCTUnwrap(navigation(host.rootView?.window?.rootViewController))
    func deliver(_ path: String) {
      let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
      activity.webpageURL = URL(string:
        "https://higher-baptist-returns-calculations.trycloudflare.com/app\(path)")
      sceneDelegate.scene(scene, continue: activity)
    }

    deliver("/")
    waitUntil("Policy Home is visible") {
      button("Approve async premium")?.window != nil &&
        nav.topViewController?.presentedViewController == nil
    }
    deliver("/premium/buy")
    try XCTUnwrap(button("Approve async premium")).sendActions(for: .touchUpInside)
    waitUntil("Linked sheet commits") {
      Self.sheetAcceptsInput(nav, button("Dismiss buy"))
    }
    let sheet = try XCTUnwrap(nav.topViewController?.presentedViewController)
    let premium = nav.topViewController

    var events: [UInt8] = []
    var armed = true
    var deliveredDuringDismissal = false
    let priorDispatcher = host.eventDispatcher
    sForwardingRuntimeEvent = priorDispatcher
    sRuntimeRetirementEvent = { _, name, bytes in
      guard name == "navigation", bytes.count > 2 else { return }
      events.append(bytes[2])
      guard armed, bytes[2] == 3 else { return }
      armed = false
      DispatchQueue.main.async {
        deliveredDuringDismissal = sheet.transitionCoordinator != nil &&
          nav.topViewController === premium &&
          nav.topViewController?.presentedViewController === sheet &&
          !events.contains(4)
        if deliveredDuringDismissal { deliver("/") }
      }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = priorDispatcher
      sForwardingRuntimeEvent = nil
      sRuntimeRetirementEvent = nil
    }

    try XCTUnwrap(button("Dismiss buy")).sendActions(for: .touchUpInside)
    waitUntil("UIKit sheet dismissal reaches its terminal event") {
      events.contains(4) && nav.topViewController?.presentedViewController == nil
    }
    guard deliveredDuringDismissal else {
      return XCTFail("Warm callback must run during UIKit dismissal. Navigation events: \(events)")
    }
    waitUntil("Queued warm Home replaces retained Premium") {
      nav.viewControllers.count == 1 &&
        nav.topViewController !== premium &&
        button("Approve async premium")?.window != nil &&
        sheet.view.window == nil
    }
    XCTAssertEqual(events.filter { $0 == 4 }.count, 2)
    XCTAssertEqual(events.filter { $0 == 5 }.count, 2)
    XCTAssertEqual(events.filter { $0 == 3 || $0 == 4 || $0 == 5 },
      [3, 4, 5, 3, 4, 5])
    XCTAssertFalse(events.contains(6))

    try XCTUnwrap(button("Open async premium")).sendActions(for: .touchUpInside)
    waitUntil("Retained Home remains interactive after queued ingress") {
      Self.sheetAcceptsInput(nav, button("Dismiss buy"))
    }
  }

  @MainActor
  func testNavigationSheetSynchronousDartPreparation() {
    guard #available(iOS 16.0, *) else {
      return XCTFail("This rotation capability probe requires iOS 16 or later")
    }
    expectation(for: NSPredicate { _, _ in phase4CommitCount >= 1 }, evaluatedWith: nil)
    waitForExpectations(timeout: 30)
    let host = NativelyIosHost.shared
    guard let originalRoot = host.rootView,
          let root = host.registry[0],
          let paragraph = host.registry[1] as? NativelyParagraph,
          let button = host.registry[2] as? UIButton,
          let dispatcher = host.eventDispatcher,
          let presenter = originalRoot.window?.rootViewController else {
      return XCTFail("Requires the actual running Counter Dart session")
    }
    let label = paragraph.label
    let destination = SheetPreparationProbe()
    destination.modalPresentationStyle = .pageSheet
    destination.sheetPresentationController?.detents = [.medium(), .large()]
    destination.sheetPresentationController?.selectedDetentIdentifier = .large
    destination.loadViewIfNeeded()
    let unattachedBounds = destination.view.bounds
    let initialCommits = phase4CommitCount
    func flushPending() {
      "__natively_runtime_frame__".withCString { dispatcher(0, $0, nil, 0) }
    }
    func checkContent() {
      XCTAssertTrue(root.superview === destination.view)
      XCTAssertEqual(root.bounds.size, destination.view.bounds.size)
      XCTAssertEqual(label.text, "Count: 0")
      XCTAssertEqual(button.frame.width, 200, accuracy: 0.001)
      XCTAssertEqual(button.frame.height, 50, accuracy: 0.001)
      // Independent geometry derived from the Counter fixture's declared layout.
      let expectedTop = (destination.view.bounds.height - (55 + paragraph.frame.height + 10 + 50)) / 2 + 55
      XCTAssertEqual(paragraph.frame.minY, expectedTop, accuracy: 1)
      XCTAssertEqual(button.frame.midX, destination.view.bounds.midX, accuracy: 1)
      XCTAssertTrue(host.registry[1] === paragraph)
      XCTAssertTrue(host.registry[2] === button)
    }
    destination.prepare = {
      XCTAssertNotNil(destination.presentationController?.containerView)
      XCTAssertNotNil(destination.view.window)
      XCTAssertNotEqual(destination.view.bounds.height, unattachedBounds.height)
      // This test lends the single existing application viewport to the sheet.
      // It does not implement route scoping or create a second app/session.
      host.rootView = destination.view
      destination.record("metrics-dispatch-returned")
      XCTAssertEqual(phase4CommitCount, initialCommits,
                     "Environment ingress must not commit inside event dispatch")
      flushPending()
      destination.record("ordinary-flush-returned")
      XCTAssertGreaterThan(phase4CommitCount, initialCommits)
      checkContent()
    }
    destination.inspectFrame = { checkContent() }
    destination.updateMetrics = {
      host.updateEnvironment()
      flushPending()
      checkContent()
    }
    let settled = expectation(description: "Genuine UIKit sheet settled")
    presenter.present(destination, animated: true) { settled.fulfill() }
    wait(for: [settled], timeout: 10)
    XCTAssertTrue(destination.prepared)
    XCTAssertTrue(destination.observedFrame)
    checkContent()
    let initialHeight = destination.view.bounds.height
    let beforeDetent = phase4CommitCount
    destination.sheetPresentationController?.animateChanges {
      destination.sheetPresentationController?.selectedDetentIdentifier = .medium
    }
    expectation(for: NSPredicate { _, _ in
      destination.view.bounds.height < initialHeight &&
      root.bounds.size == destination.view.bounds.size && phase4CommitCount > beforeDetent
    }, evaluatedWith: nil)
    waitForExpectations(timeout: 10)
    destination.record("detent-metrics-relayout-verified")
    let beforeInset = phase4CommitCount
    destination.additionalSafeAreaInsets.top = 12
    destination.view.layoutIfNeeded()
    XCTAssertEqual(host.lastEnvironmentSnapshot?.paddingTop, 12)
    // Counter does not consume safe-area padding, so this environment update
    // must not manufacture native mutations when its desired geometry is unchanged.
    XCTAssertEqual(phase4CommitCount, beforeInset)
    checkContent()
    destination.record("inset-metrics-no-native-diff-verified")
    let scene = destination.view.window!.windowScene!
    let beforeRotation = phase4CommitCount
    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { error in
      XCTFail("Public scene rotation request failed: \(error)")
    }
    expectation(for: NSPredicate { _, _ in
      scene.interfaceOrientation.isLandscape &&
      root.bounds.size == destination.view.bounds.size && phase4CommitCount > beforeRotation
    }, evaluatedWith: nil)
    waitForExpectations(timeout: 10)
    checkContent()
    destination.record("rotation-metrics-relayout-verified")
    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { error in
      XCTFail("Public scene portrait restore failed: \(error)")
    }
    expectation(for: NSPredicate { _, _ in
      scene.interfaceOrientation == .portrait && root.bounds.size == destination.view.bounds.size
    }, evaluatedWith: nil)
    waitForExpectations(timeout: 10)
    print("NAVIGATION_BOUNDARY order=\(destination.events.joined(separator: " -> "))")
    destination.displayLink?.invalidate()
    destination.prepare = nil
    destination.inspectFrame = nil
    destination.updateMetrics = nil
    let dismissed = expectation(description: "Sheet dismissed")
    presenter.dismiss(animated: false) { dismissed.fulfill() }
    wait(for: [dismissed], timeout: 5)
    host.rootView = originalRoot
    flushPending()
  }

  @MainActor
  func testNavigationSheetPreparationCapability() {
    // Capability evidence for ADR-0023, not an implementation of navigation.
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!
    let window = UIWindow(windowScene: scene)
    let presenter = UIViewController()
    window.rootViewController = presenter
    window.makeKeyAndVisible()
    presenter.loadViewIfNeeded()
    window.layoutIfNeeded()
    let destination = UIViewController()
    destination.modalPresentationStyle = .pageSheet
    destination.loadViewIfNeeded()
    let sheet = destination.sheetPresentationController!
    destination.view.layoutIfNeeded()
    print("NAVIGATION_PREPARE before-present container=\(String(describing: sheet.containerView)) destination=\(destination.view.bounds)")
    XCTAssertNil(sheet.containerView,
      "Re-evaluate the capability audit if UIKit exposes a real container before present.")
    XCTAssertNil(destination.view.window)
    let presented = expectation(description: "Native sheet presentation settled")
    presenter.present(destination, animated: true) { presented.fulfill() }
    print("NAVIGATION_PREPARE after-present-call container=\(String(describing: sheet.containerView?.bounds)) destination=\(destination.view.bounds)")
    wait(for: [presented], timeout: 5)
    XCTAssertNotNil(sheet.containerView)
    XCTAssertNotNil(destination.view.window)
    print("NAVIGATION_PREPARE settled container=\(String(describing: sheet.containerView?.bounds)) destination=\(destination.view.bounds)")
    let dismissed = expectation(description: "Probe sheet dismissed")
    presenter.dismiss(animated: false) { dismissed.fulfill() }
    wait(for: [dismissed], timeout: 5)
    window.isHidden = true
  }

  @MainActor
  func testTextOnlyCorrectionRetainsObservedNativeRanges() {
    let host = NativelyIosHost()
    for (id, type) in [(UInt64(5601), "UITextField"), (UInt64(5602), "NativelyTextView")] {
      buildBatchBuffer(commands: [
        .createNode(id: id, viewType: type),
        .setProperty(id: id, name: "text", value: .stringValue("abcd")),
        .setProperty(id: id, name: "selectionBase", value: .intValue(0)),
        .setProperty(id: id, name: "selectionExtent", value: .intValue(0)),
      ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
      let input = host.registry[id] as! UITextInput
      let position = input.position(from: input.beginningOfDocument, offset: 2)!
      input.selectedTextRange = input.textRange(from: position, to: position)
      host.dispatchTextEdit(nodeId: id, text: "abcd", selectionBase: 2,
                            selectionExtent: 2, composingStart: -1, composingEnd: -1)
      buildBatchBuffer(commands: [
        .setProperty(id: id, name: "text", value: .stringValue("ABCD")),
      ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
      XCTAssertEqual(input.offset(from: input.beginningOfDocument,
                                   to: input.selectedTextRange!.start), 2)
    }
  }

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
        append(Int32(-1))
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
  func testFixedMaxLinesUsesUIKitViewportAndNativeScrolling() {
    func measure(_ text: String, maxLines: Int32) -> CGSize {
      var payload = Data()
      func append<T: FixedWidthInteger>(_ value: T) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { payload.append(contentsOf: $0) }
      }
      append(UInt16(text.utf8.count))
      payload.append(contentsOf: text.utf8)
      append(Double(20).bitPattern)
      append(UInt16(400))
      append(UInt8(0))
      append(UInt16(0))
      append(Double(200).bitPattern)
      append(Double(-1).bitPattern)
      append(maxLines)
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
          natively_ios_measure_text(
            bytes.baseAddress!.assumingMemoryBound(to: UInt8.self),
            UInt64(request.count),
            output.baseAddress!,
            UInt64(output.count),
            &length
          )
        }
      }
      XCTAssertEqual(status, 0)
      XCTAssertEqual(length, 44)
      return response.withUnsafeBytes { bytes in
        CGSize(
          width: Double(bitPattern: UInt64(littleEndian: bytes.loadUnaligned(fromByteOffset: 16, as: UInt64.self))),
          height: Double(bitPattern: UInt64(littleEndian: bytes.loadUnaligned(fromByteOffset: 24, as: UInt64.self)))
        )
      }
    }

    let threeLines = "One\nTwo\nThree"
    let fiveLines = "One\nTwo\nThree\nFour\nFive"
    let fixedThree = measure(threeLines, maxLines: 3)
    let cappedFive = measure(fiveLines, maxLines: 3)
    let unboundedFive = measure(fiveLines, maxLines: -1)
    XCTAssertEqual(fixedThree.height, cappedFive.height, accuracy: 0.01)
    XCTAssertLessThan(cappedFive.height, unboundedFive.height)

    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 200, height: cappedFive.height))
    let window = UIWindow(frame: rootView.frame)
    let viewController = UIViewController()
    viewController.view = rootView
    window.rootViewController = viewController
    window.makeKeyAndVisible()
    defer { window.isHidden = true }
    host.rootView = rootView
    let batch = buildBatchBuffer(commands: [
      .createNode(id: 5300, viewType: "NativelyTextView"),
      .setProperty(id: 5300, name: "text", value: .stringValue(fiveLines)),
      .setProperty(id: 5300, name: "fontSize", value: .doubleValue(20)),
      .setProperty(id: 5300, name: "contentPaddingLeft", value: .doubleValue(0)),
      .setProperty(id: 5300, name: "contentPaddingTop", value: .doubleValue(0)),
      .setProperty(id: 5300, name: "contentPaddingRight", value: .doubleValue(0)),
      .setProperty(id: 5300, name: "contentPaddingBottom", value: .doubleValue(0)),
      .setProperty(id: 5300, name: "backgroundColor", value: .colorValue(0xFFF0F1F2)),
      .setProperty(id: 5300, name: "borderWidth", value: .doubleValue(2)),
      .setProperty(id: 5300, name: "borderColor", value: .colorValue(0xFF112233)),
      .setProperty(id: 5300, name: "borderRadius", value: .doubleValue(8)),
      .setFrame(id: 5300, x: 0, y: 0, width: 200, height: cappedFive.height),
    ])
    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(5300), .ok)
    guard let editor = host.registry[5300] as? NativelyTextView else {
      return XCTFail("Fixed multiline TextField must remain a genuine UITextView")
    }
    rootView.layoutIfNeeded()
    editor.layoutManager.ensureLayout(for: editor.textContainer)
    editor.layoutIfNeeded()
    XCTAssertTrue(editor.isScrollEnabled)
    XCTAssertTrue(editor.clipsToBounds,
      "Decoration without an explicit clip must preserve the native scroll viewport")
    let nativeTextHeight = editor.layoutManager.usedRect(for: editor.textContainer).height
      + editor.textContainerInset.top + editor.textContainerInset.bottom
    XCTAssertGreaterThan(nativeTextHeight, editor.bounds.height)
    guard let backgroundPlane = host.getDecorationState(nodeId: 5300)?.backgroundLayer else {
      return XCTFail("Expected the multiline editor to own its decoration plane")
    }
    editor.setContentOffset(CGPoint(x: 0, y: 20), animated: false)
    editor.layoutIfNeeded()
    XCTAssertEqual(editor.bounds.origin.y, 20, accuracy: 0.01)
    XCTAssertEqual(backgroundPlane.frame.origin.y, editor.bounds.origin.y, accuracy: 0.01)
    XCTAssertEqual(backgroundPlane.frame.size, editor.bounds.size)
    XCTAssertTrue(host.registry[5300] === editor)
  }

  @MainActor
  func testMultilinePaddingBeforeScrollingAndPlaceholderIndependence() {
    let host = NativelyIosHost()
    let batch = buildBatchBuffer(commands: [
      .createNode(id: 5310, viewType: "NativelyTextView"),
      .setFrame(id: 5310, x: 0, y: 0, width: 260, height: 160),
      .setProperty(id: 5310, name: "fontSize", value: .doubleValue(20)),
      .setProperty(id: 5310, name: "contentPaddingLeft", value: .doubleValue(24)),
      .setProperty(id: 5310, name: "contentPaddingTop", value: .doubleValue(18)),
      .setProperty(id: 5310, name: "contentPaddingRight", value: .doubleValue(30)),
      .setProperty(id: 5310, name: "contentPaddingBottom", value: .doubleValue(22)),
      .setProperty(id: 5310, name: "placeholder", value: .stringValue("Message")),
      .setProperty(id: 5310, name: "placeholderFontSize", value: .doubleValue(18)),
      .setProperty(id: 5310, name: "placeholderColor", value: .colorValue(0xFF607D8B)),
    ])
    XCTAssertEqual(batch.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
    guard let editor = host.registry[5310] as? NativelyTextView else {
      return XCTFail("Expected native multiline editor")
    }
    editor.layoutIfNeeded()
    XCTAssertEqual(editor.textContainerInset, UIEdgeInsets(top: 18, left: 24, bottom: 22, right: 30))
    XCTAssertEqual(editor.textContainer.lineFragmentPadding, 0)
    guard let hint = editor.subviews.compactMap({ $0 as? UILabel }).first else {
      return XCTFail("Expected owned placeholder label")
    }
    XCTAssertEqual(hint.frame.origin, CGPoint(x: 24, y: 18))
    XCTAssertEqual(hint.frame.width, 206)
    XCTAssertEqual(hint.font.pointSize, 18)
    XCTAssertFalse(hint.isHidden)
    XCTAssertFalse(hint.isUserInteractionEnabled)
    XCTAssertFalse(hint.isAccessibilityElement)
    editor.text = "Short text"
    editor.layoutIfNeeded()
    XCTAssertTrue(hint.isHidden)
    XCTAssertEqual(editor.contentOffset, .zero)
    let caret = editor.caretRect(for: editor.beginningOfDocument)
    XCTAssertEqual(caret.minX, 24, accuracy: 1)
    // UIKit owns caret overhang relative to the text line. Compare the
    // displacement caused by padding rather than imposing a caret shape.
    let reference = UITextView(frame: editor.frame)
    reference.font = editor.font
    reference.textContainerInset = .zero
    reference.textContainer.lineFragmentPadding = 0
    reference.text = "Short text"
    reference.layoutIfNeeded()
    let referenceCaret = reference.caretRect(for: reference.beginningOfDocument)
    XCTAssertEqual(caret.minY - referenceCaret.minY, 18, accuracy: 0.01)
    XCTAssertEqual(editor.font?.pointSize, 20)
    editor.text = ""
    XCTAssertFalse(hint.isHidden)
  }

  @MainActor
  func testSingleAndMultilineMinimumHeightPlacementEvidence() {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
    let controller = UIViewController()
    window.rootViewController = controller
    window.makeKeyAndVisible()
    defer { window.isHidden = true }
    let font = UIFont.systemFont(ofSize: 16)
    let insets = NativelyInsets(left: 16, top: 16, right: 16, bottom: 16)
    let single = NativelyTextField(frame: CGRect(x: 0, y: 0, width: 300, height: 56))
    single.font = font
    single.nativelyContentInsets = insets
    single.text = "Message"
    controller.view.addSubview(single)
    XCTAssertTrue(single.becomeFirstResponder())
    single.layoutIfNeeded()
    let singleCaret = single.caretRect(for: single.beginningOfDocument)
    single.resignFirstResponder()

    let multiline = NativelyTextView(frame: single.frame, textContainer: nil)
    multiline.font = font
    multiline.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
    multiline.textContainer.lineFragmentPadding = 0
    multiline.nativelyPlaceholder = "Message"
    controller.view.addSubview(multiline)
    multiline.layoutIfNeeded()
    guard let hint = multiline.subviews.compactMap({ $0 as? UILabel }).first else {
      return XCTFail("Expected multiline hint label")
    }
    let hintTop = hint.frame.minY
    multiline.text = "Message"
    multiline.layoutIfNeeded()
    let multilineCaret = multiline.caretRect(for: multiline.beginningOfDocument)

    // Diagnostic evidence uses UIKit's own line metrics, not a Dart estimate.
    // Do not assert equal caret shapes: those remain platform control details.
    XCTAssertEqual(hintTop, 16, accuracy: 0.001)
    XCTAssertGreaterThan(singleCaret.height, 0)
    XCTAssertGreaterThan(multilineCaret.height, 0)
    print("NATIVELY_PLACEMENT fontLineHeight=\(font.lineHeight) singleCaret=\(singleCaret) multilineCaret=\(multilineCaret) hintTop=\(hintTop) minimumSurplus=\(56 - 32 - font.lineHeight)")
  }

  @MainActor
  func testSingleLineEditorUsesNativeParagraphNormalization() {
    let host = NativelyIosHost()
    let original = "First paragraph\nSecond paragraph\nThird paragraph"
    let batch = buildBatchBuffer(commands: [
      .createNode(id: 5311, viewType: "UITextField"),
      .setFrame(id: 5311, x: 0, y: 0, width: 260, height: 56),
      .setProperty(id: 5311, name: "text", value: .stringValue(original)),
    ])
    XCTAssertEqual(batch.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
    guard let editor = host.registry[5311] as? NativelyTextField else {
      return XCTFail("Expected native single-line editor")
    }
    // The platform owns single-line normalization, including after replacing
    // a multiline editor. Compare against an independent UIKit control.
    let reference = UITextField(frame: editor.frame)
    reference.text = original
    XCTAssertEqual(editor.text, reference.text)
    XCTAssertEqual(editor.text, "First paragraph Second paragraph Third paragraph")
  }

  @MainActor
  func testUIKitAttributedAssignmentNormalizesParagraphBreaks() {
    let original = "First paragraph\nSecond paragraph\nThird paragraph"
    let editor = UITextField(frame: CGRect(x: 0, y: 0, width: 260, height: 56))
    editor.attributedText = NSAttributedString(string: original)
    XCTAssertEqual(editor.text, "First paragraph Second paragraph Third paragraph")
    XCTAssertEqual(editor.attributedText?.string, "First paragraph Second paragraph Third paragraph")
  }

  @MainActor
  func testUIKitTextInputReplacementNormalizesParagraphBreaks() {
    let original = "First paragraph\nSecond paragraph\nThird paragraph"
    let editor = UITextField(frame: CGRect(x: 0, y: 0, width: 260, height: 56))
    guard let range = editor.textRange(
      from: editor.beginningOfDocument, to: editor.endOfDocument
    ) else { return XCTFail("Expected native text range") }
    editor.replace(range, withText: original)
    XCTAssertEqual(editor.text, "First paragraph Second paragraph Third paragraph")
  }

  @MainActor
  func testCounterUIKitRoundTripRetainsObjects() {
    let ready = NSPredicate { _, _ in phase4CommitCount == 1 }

    expectation(for: ready, evaluatedWith: nil)
    waitForExpectations(timeout: 30)

    let host = NativelyIosHost.shared

    guard
      let paragraph = host.registry[1] as? NativelyParagraph,
      let button = host.registry[2] as? UIButton,
      let root = host.registry[0]
    else {
      return XCTFail(
        "Canonical host must create all three real UIKit objects"
      )
    }

    let label = paragraph.label
    XCTAssertEqual(label.text, "Count: 0")
    XCTAssertEqual(button.title(for: .normal), "Increment")
    XCTAssertEqual(label.numberOfLines, 0)
    XCTAssertEqual(label.lineBreakMode, .byWordWrapping)
    XCTAssertEqual(label.font.pointSize, 14.0, accuracy: 0.01)

    // The current Counter is:
    // Center -> Padding(top: 55, left/right: 16)
    // -> Column(mainAxisSize: .min, spacing: 10)
    // -> Text + SizedBox(200 x 50, Button).
    //
    // Validate the layout semantics rather than stale Phase 4 fixed frames.

    XCTAssertGreaterThan(paragraph.frame.width, 0)
    XCTAssertGreaterThan(paragraph.frame.height, 0)

    XCTAssertEqual(
      button.frame.width,
      200,
      accuracy: 0.5
    )
    XCTAssertEqual(
      button.frame.height,
      50,
      accuracy: 0.5
    )

    // Center keeps the visible Column children horizontally centred.
    XCTAssertEqual(
      paragraph.frame.midX,
      root.bounds.midX,
      accuracy: 1.0
    )
    XCTAssertEqual(
      button.frame.midX,
      root.bounds.midX,
      accuracy: 1.0
    )

    // Column spacing.
    XCTAssertEqual(
      button.frame.minY - paragraph.frame.maxY,
      10,
      accuracy: 1.0
    )

    // Center centres the Padding box. The asymmetric top padding then
    // offsets the visible Column content inside that box.
    let topPadding: CGFloat = 55
    let spacing: CGFloat = 10

    let paddedSubtreeHeight =
      topPadding
      + paragraph.frame.height
      + spacing
      + button.frame.height

    let expectedLabelTop =
      (root.bounds.height - paddedSubtreeHeight) / 2
      + topPadding

    XCTAssertEqual(
      paragraph.frame.minY,
      expectedLabelTop,
      accuracy: 1.0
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

    XCTAssertTrue(host.registry[1] === paragraph)
    XCTAssertTrue(host.registry[2] === button)
    XCTAssertTrue(host.registry[0] === root)

    XCTAssertEqual(phase4MaterializedCount, 1)
    XCTAssertEqual(host.registry.count, 3)

    // Independent wire vector:
    // UNREGISTER_EVENT(2, "onPressed").
    let unregister = Data([
      0x4e, 0x41, 0x54, 0x56,
      9, 0, 0, 0,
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

  @MainActor
  func testFlexNativeLayoutAcceptance() {
    let host = NativelyIosHost()
    host.reset()
    let platformRoot = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
    host.rootView = platformRoot

    // Binary wire batch produced by Dart Flex layout kernel:
    // Column(children: [Text, Row(children: [Text, Expanded]), Flexible, Button])
    let initialBatch = Data([
      0x4e, 0x41, 0x54, 0x56, 0x09, 0x00, 0x00, 0x00, 0x1c, 0x00, 0x00, 0x00, 0x06, 0x03, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x00, 0x55, 0x49, 0x56, 0x69, 0x65, 0x77, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x55, 0x49, 0x42, 0x75, 0x74, 0x74, 0x6f, 0x6e, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x79, 0x40, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x54, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x6f, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x76, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x48, 0x65, 0x61, 0x64, 0x69, 0x6e, 0x67, 0x3a, 0x20, 0x30, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x08, 0x00, 0x50, 0x72, 0x65, 0x66, 0x69, 0x78, 0x3a, 0x20, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x11, 0x00, 0x44, 0x79, 0x6e, 0x61, 0x6d, 0x69, 0x63, 0x20, 0x64, 0x65, 0x74, 0x61, 0x69, 0x6c, 0x73, 0x20, 0x30, 0x07, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05, 0x00, 0x74, 0x69, 0x74, 0x6c, 0x65, 0x04, 0x06, 0x00, 0x41, 0x63, 0x74, 0x69, 0x6f, 0x6e, 0x08, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x6f, 0x6e, 0x50, 0x72, 0x65, 0x73, 0x73, 0x65, 0x64, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00
    ])

    initialBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(0), .ok)

    // Virtualization: exactly 5 native nodes exist (Column, Row, Expanded, Flexible produce NO native views)
    XCTAssertEqual(host.registry.count, 5)
    guard
      let root = host.registry[0],
      let heading = host.registry[1] as? UILabel,
      let prefix = host.registry[2] as? UILabel,
      let details = host.registry[3] as? UILabel,
      let button = host.registry[4] as? UIButton
    else {
      return XCTFail("Host must create real UIKit objects for the 5 native nodes")
    }

    // Verify initial Dart-computed Flex frames
    XCTAssertEqual(heading.frame, CGRect(x: 0, y: 0, width: 80, height: 20))
    XCTAssertEqual(prefix.frame, CGRect(x: 0, y: 20, width: 50, height: 18))
    XCTAssertEqual(details.frame, CGRect(x: 50, y: 20, width: 250, height: 18))
    XCTAssertEqual(button.frame, CGRect(x: 0, y: 356, width: 100, height: 44))

    XCTAssertEqual(heading.text, "Heading: 0")
    XCTAssertEqual(prefix.text, "Prefix: ")
    XCTAssertEqual(details.text, "Dynamic details 0")
    XCTAssertEqual(button.title(for: .normal), "Action")

    // Verify button event firing
    sFlexEventNodeId = 0
    sFlexEventType = ""
    sFlexEventCount = 0
    host.eventDispatcher = flexEventDispatcher
    button.sendActions(for: .touchUpInside)
    XCTAssertEqual(sFlexEventCount, 1)
    XCTAssertEqual(sFlexEventNodeId, 4)
    XCTAssertEqual(sFlexEventType, "onPressed")

    // Apply geometry-changing state update batch
    let updateBatch = Data([
      0x4e, 0x41, 0x54, 0x56, 0x09, 0x00, 0x00, 0x00, 0x05, 0x00, 0x00, 0x00, 0xba, 0x00, 0x00, 0x00, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x6f, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x48, 0x65, 0x61, 0x64, 0x69, 0x6e, 0x67, 0x3a, 0x20, 0x31, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x11, 0x00, 0x44, 0x79, 0x6e, 0x61, 0x6d, 0x69, 0x63, 0x20, 0x64, 0x65, 0x74, 0x61, 0x69, 0x6c, 0x73, 0x20, 0x31
    ])
    updateBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    // Verify views were retained (identical pointer references, 0 recreations)
    XCTAssertTrue(host.registry[0] === root)
    XCTAssertTrue(host.registry[1] === heading)
    XCTAssertTrue(host.registry[2] === prefix)
    XCTAssertTrue(host.registry[3] === details)
    XCTAssertTrue(host.registry[4] === button)
    XCTAssertEqual(host.registry.count, 5)

    // Verify updated frames and text reached the UIKit views
    XCTAssertEqual(heading.frame, CGRect(x: 0, y: 0, width: 100, height: 30))
    XCTAssertEqual(prefix.frame, CGRect(x: 0, y: 30, width: 50, height: 18))
    XCTAssertEqual(details.frame, CGRect(x: 50, y: 30, width: 250, height: 18))
    XCTAssertEqual(heading.text, "Heading: 1")
    XCTAssertEqual(details.text, "Dynamic details 1")

    host.reset()
    print(
      "PHASE7 FLEX UIKIT ACCEPTANCE PASSED: "
        + "Dart Flex -> frames -> binary transport -> real UIKit Views; "
        + "layout virtualization verified (0 nodes for Column/Row/Expanded/Flexible); "
        + "retained instances across geometry-changing update"
    )
  }

  @MainActor
  func testStackNativeLayoutAcceptance() {
    let host = NativelyIosHost()
    host.reset()
    let platformRoot = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
    host.rootView = platformRoot

    // Binary wire batch produced by Dart Stack layout:
    // Stack(alignment: center, children: [
    //   Text('Background: 0'), // non-positioned (50, 100, 200, 100)
    //   Positioned(left: 20, top: 50, width: 80, height: 20, Text('Overlay: 0')),
    //   Positioned(right: 15, bottom: 20, width: 100, height: 44, Button('Action', onPressed)),
    // ])
    let initialBatch = Data([
      0x4e, 0x41, 0x54, 0x56, 0x09, 0x00, 0x00, 0x00, 0x0f, 0x00, 0x00, 0x00, 0x93, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x00, 0x55, 0x49, 0x56, 0x69, 0x65, 0x77, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x55, 0x49, 0x42, 0x75, 0x74, 0x74, 0x6f, 0x6e, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x69, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x54, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x20, 0x67, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, 0x6d, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0d, 0x00, 0x42, 0x61, 0x63, 0x6b, 0x67, 0x72, 0x6f, 0x75, 0x6e, 0x64, 0x3a, 0x20, 0x30, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x4f, 0x76, 0x65, 0x72, 0x6c, 0x61, 0x79, 0x3a, 0x20, 0x30, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05, 0x00, 0x74, 0x69, 0x74, 0x6c, 0x65, 0x04, 0x06, 0x00, 0x41, 0x63, 0x74, 0x69, 0x6f, 0x6e, 0x08, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x6f, 0x6e, 0x50, 0x72, 0x65, 0x73, 0x73, 0x65, 0x64, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00
    ])

    initialBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(0), .ok)

    // Virtualization: exactly 4 native nodes exist (Stack and Positioned produce 0 native views)
    XCTAssertEqual(host.registry.count, 4)
    guard
      let root = host.registry[0],
      let background = host.registry[1] as? UILabel,
      let overlay = host.registry[2] as? UILabel,
      let button = host.registry[3] as? UIButton
    else {
      return XCTFail("Host must create real UIKit objects for the 4 native nodes")
    }

    // Overlapping children order in UIKit subviews: [background, overlay, button]
    XCTAssertEqual(root.subviews.count, 3)
    XCTAssertTrue(root.subviews[0] === background)
    XCTAssertTrue(root.subviews[1] === overlay)
    XCTAssertTrue(root.subviews[2] === button)

    // Verify exact Dart-computed Stack frames:
    XCTAssertEqual(background.frame, CGRect(x: 50, y: 100, width: 200, height: 100))
    XCTAssertEqual(overlay.frame, CGRect(x: 20, y: 50, width: 80, height: 20))
    XCTAssertEqual(button.frame, CGRect(x: 185, y: 236, width: 100, height: 44))

    XCTAssertEqual(background.text, "Background: 0")
    XCTAssertEqual(overlay.text, "Overlay: 0")
    XCTAssertEqual(button.title(for: .normal), "Action")

    // Verify button event firing
    sFlexEventNodeId = 0
    sFlexEventType = ""
    sFlexEventCount = 0
    host.eventDispatcher = flexEventDispatcher
    button.sendActions(for: .touchUpInside)
    XCTAssertEqual(sFlexEventCount, 1)
    XCTAssertEqual(sFlexEventNodeId, 3)
    XCTAssertEqual(sFlexEventType, "onPressed")

    // Apply update batch: move Positioned button and update text
    let updateBatch = Data([
      0x4e, 0x41, 0x54, 0x56, 0x09, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x48, 0x00, 0x00, 0x00, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xa0, 0x64, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6b, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0d, 0x00, 0x42, 0x61, 0x63, 0x6b, 0x67, 0x72, 0x6f, 0x75, 0x6e, 0x64, 0x3a, 0x20, 0x31
    ])
    updateBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    // Verify views were retained (identical pointer references, 0 recreations)
    XCTAssertTrue(host.registry[0] === root)
    XCTAssertTrue(host.registry[1] === background)
    XCTAssertTrue(host.registry[2] === overlay)
    XCTAssertTrue(host.registry[3] === button)
    XCTAssertEqual(host.registry.count, 4)

    // Verify updated frame on moved Positioned button: x = 165, y = 216, width = 100, height = 44
    XCTAssertEqual(button.frame, CGRect(x: 165, y: 216, width: 100, height: 44))
    XCTAssertEqual(background.text, "Background: 1")

    host.reset()
    print(
      "PHASE8 STACK UIKIT ACCEPTANCE PASSED: "
        + "Dart Stack -> frames -> binary transport -> real UIKit Views; "
        + "layout virtualization verified (0 nodes for Stack/Positioned); "
        + "overlapping subview order verified; "
        + "retained instances across Positioned movement"
    )
  }

  @MainActor
  func testVisualBoxDecorationAndTransformAcceptance() {
    let host = NativelyIosHost()
    host.reset()
    let platformRoot = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
    host.rootView = platformRoot

    let matrixString = "0.0,1.0,0.0,0.0,-1.0,0.0,0.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,0.0,1.0"
    let commands: [NativelyCommand] = [
      .createNode(id: 1001, viewType: "UIView"),
      .setFrame(id: 1001, x: 10.0, y: 20.0, width: 100.0, height: 100.0),
      .setProperty(id: 1001, name: "backgroundColor", value: .colorValue(0xFFFF0000)),
      .setProperty(id: 1001, name: "gradientType", value: .stringValue("linear,-1.0,0.0,1.0,0.0,0,1.5707963267948966")),
      .setProperty(id: 1001, name: "gradientColors", value: .stringValue("4294901760,4278190335")),
      .setProperty(id: 1001, name: "gradientStops", value: .stringValue("0.0,1.0")),
      .setProperty(id: 1001, name: "borderRadiusCorners", value: .stringValue("10.0,10.0,20.0,20.0,30.0,30.0,40.0,40.0")),
      .setProperty(id: 1001, name: "borders", value: .stringValue("2.0,4278190080,1;4.0,4278190080,1;2.0,4278190080,1;4.0,4278190080,1")),
      .setProperty(id: 1001, name: "shadows", value: .stringValue("2147483648,0.0,4.0,8.0,2.0,0;2147483648,0.0,8.0,16.0,4.0,0")),
      .setProperty(id: 1001, name: "isForeground", value: .boolValue(true)),
      .setProperty(id: 1001, name: "transform", value: .stringValue(matrixString)),
      .setProperty(id: 1001, name: "transformAlignment", value: .stringValue("0.0,0.0")),
      .setProperty(id: 1001, name: "clipBehavior", value: .intValue(1))
    ]
    let batch = buildBatchBuffer(commands: commands)
    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(1001), .ok)

    guard let view = host.registry[1001] else {
      return XCTFail("Expected UIView in registry")
    }

    guard let state = host.getDecorationState(nodeId: 1001) else {
      return XCTFail("Expected decoration state for node 1001")
    }

    XCTAssertNotNil(state.gradientLayer)
    XCTAssertEqual(state.shadowLayers.count, 2)
    XCTAssertNotNil(state.foregroundLayer)
    XCTAssertEqual(state.foregroundLayer?.zPosition, 1000)
    XCTAssertNotNil(view.layer.mask)

    host.reset()
    print("PHASE9 BOX DECORATION & TRANSFORM UIKIT ACCEPTANCE PASSED")
  }

  @MainActor
  func testBackgroundDecorationPaintsBelowNativeChildContent() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
    host.rootView = rootView

    // Reproduce the real materialisation order that exposed the bug:
    // decoration properties are applied before the native child is inserted.
    let commands: [NativelyCommand] = [
      .createNode(id: 3100, viewType: "UIView"),
      .setFrame(id: 3100, x: 40, y: 100, width: 260, height: 120),
      .setProperty(id: 3100, name: "gradientType", value: .stringValue("linear,-1.0,0.0,1.0,0.0,0,0.0")),
      .setProperty(id: 3100, name: "gradientColors", value: .stringValue("4294901760,4278255360")),
      .setProperty(id: 3100, name: "gradientStops", value: .stringValue("0.0,1.0")),
      .setProperty(id: 3100, name: "borderWidth", value: .doubleValue(4.0)),
      .setProperty(id: 3100, name: "borderColor", value: .colorValue(0xFF0000FF)),
      .setProperty(id: 3100, name: "borderRadius", value: .doubleValue(20.0)),
      .createNode(id: 3101, viewType: "UILabel"),
      .setFrame(id: 3101, x: 16, y: 40, width: 220, height: 24),
      .setProperty(id: 3101, name: "text", value: .stringValue("Phase 9 BoxDecoration Surface")),
      .insertChild(parentId: 3100, childId: 3101, index: 0),
    ]

    let batch = buildBatchBuffer(commands: commands)
    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(3100), .ok)

    guard let parent = host.registry[3100],
          let label = host.registry[3101] as? NativelyLabel,
          let state = host.getDecorationState(nodeId: 3100),
          let backgroundLayer = state.backgroundLayer,
          let gradientLayer = state.gradientLayer,
          let backgroundBorder = state.borderLayers.first else {
      return XCTFail("Expected background decoration plane, gradient, border, and child label")
    }

    XCTAssertEqual(parent.layer.borderWidth, 0)
    XCTAssertTrue(backgroundLayer.superlayer === parent.layer)
    XCTAssertTrue(gradientLayer.superlayer === backgroundLayer)
    XCTAssertTrue(backgroundBorder.superlayer === backgroundLayer)
    XCTAssertTrue(label.layer.superlayer === parent.layer)
    XCTAssertEqual(backgroundLayer.zPosition, -1000)
    XCTAssertEqual(label.layer.zPosition, 0)
    XCTAssertLessThan(
      backgroundLayer.zPosition,
      label.layer.zPosition,
      "Background decoration must paint below native child content regardless of mutation order"
    )

    // Foreground decoration must invert that relationship without recreating
    // either the parent view or child label.
    let foreground = buildBatchBuffer(commands: [
      .setProperty(id: 3100, name: "isForeground", value: .boolValue(true)),
    ])
    foreground.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let foregroundLayer = state.foregroundLayer else {
      return XCTFail("Expected retained foreground decoration plane")
    }
    XCTAssertTrue(gradientLayer.superlayer === foregroundLayer)
    XCTAssertEqual(state.borderLayers.count, 1)
    XCTAssertTrue(state.borderLayers[0].superlayer === foregroundLayer)
    XCTAssertEqual(parent.layer.borderWidth, 0)
    XCTAssertEqual(foregroundLayer.zPosition, 1000)
    XCTAssertGreaterThan(foregroundLayer.zPosition, label.layer.zPosition)
    XCTAssertTrue(host.registry[3100] === parent)
    XCTAssertTrue(host.registry[3101] === label)
  }

  @MainActor
  func testClipNoneAllowsOverflowAndExplicitGeometryClipCanBeRemoved() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
    host.rootView = rootView

    let initial: [NativelyCommand] = [
      .createNode(id: 3200, viewType: "UIView"),
      .setFrame(id: 3200, x: 50, y: 50, width: 100, height: 100),
      .setProperty(id: 3200, name: "borderRadius", value: .doubleValue(20)),
      .createNode(id: 3201, viewType: "UIView"),
      .setFrame(id: 3201, x: -20, y: -20, width: 80, height: 80),
      .setProperty(id: 3201, name: "backgroundColor", value: .colorValue(0xFFFF0000)),
      .insertChild(parentId: 3200, childId: 3201, index: 0),
    ]

    let batch = buildBatchBuffer(commands: initial)
    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(3200), .ok)

    guard let parent = host.registry[3200],
          let child = host.registry[3201] else {
      return XCTFail("Expected clipping acceptance hierarchy")
    }

    XCTAssertFalse(parent.clipsToBounds)
    XCTAssertNil(parent.layer.mask)
    XCTAssertEqual(child.frame.origin, CGPoint(x: -20, y: -20))

    let enableClip = buildBatchBuffer(commands: [
      .setProperty(id: 3200, name: "clipBehavior", value: .intValue(1)),
    ])
    enableClip.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(parent.clipsToBounds)
    XCTAssertNotNil(parent.layer.mask)

    let disableClip = buildBatchBuffer(commands: [
      .setProperty(id: 3200, name: "clipBehavior", value: .intValue(0)),
    ])
    disableClip.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertFalse(parent.clipsToBounds)
    XCTAssertNil(parent.layer.mask)
    XCTAssertEqual(child.frame.origin, CGPoint(x: -20, y: -20))
  }

  @MainActor
  func testMissingDecorationAssetReportsActionableError() {
    let host = NativelyIosHost()
    host.rootView = UIView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 3300, viewType: "UIView"),
      .setFrame(id: 3300, x: 0, y: 0, width: 100, height: 100),
      .setProperty(
        id: 3300,
        name: "imageUri",
        value: .stringValue("asset://definitely_missing_phase9_asset.png")
      ),
    ])

    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let state = host.getDecorationState(nodeId: 3300) else {
      return XCTFail("Expected decoration state")
    }
    XCTAssertNil(state.loadedImage)
    XCTAssertNotNil(state.imageError)
    XCTAssertTrue(state.imageError?.contains("definitely_missing_phase9_asset.png") == true)
    XCTAssertTrue(state.imageError?.contains("natively.assets") == true)
  }

  @MainActor
  func testMissingDecorationFileReportsActionableError() {
    let host = NativelyIosHost()
    host.rootView = UIView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
    let path = "/definitely/missing/natively-phase9-image.png"

    let batch = buildBatchBuffer(commands: [
      .createNode(id: 3301, viewType: "UIView"),
      .setFrame(id: 3301, x: 0, y: 0, width: 100, height: 100),
      .setProperty(
        id: 3301,
        name: "imageUri",
        value: .stringValue("file://\(path)")
      ),
    ])

    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let state = host.getDecorationState(nodeId: 3301) else {
      return XCTFail("Expected decoration state")
    }
    XCTAssertNil(state.loadedImage)
    XCTAssertNotNil(state.imageError)
    XCTAssertTrue(state.imageError?.contains("FileImage") == true)
    XCTAssertTrue(state.imageError?.contains(path) == true)
  }

  @MainActor
  func testContainerPaddingTextNativeFrameAcceptance() {
    // Use an isolated host so this regression test cannot wipe the canonical
    // app-backed singleton state required by testCounterUIKitRoundTripRetainsObjects.
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
    host.rootView = rootView

    // These are the independently asserted Dart layout coordinates for:
    // Container(padding: EdgeInsets.only(left: 16, top: 55, right: 16),
    //           child: Text('Hello World')).
    let commands: [NativelyCommand] = [
      .createNode(id: 3000, viewType: "UIView"),
      .createNode(id: 3001, viewType: "UILabel"),
      .insertChild(parentId: 3000, childId: 3001, index: 0),
      .setFrame(id: 3000, x: 0, y: 0, width: 400, height: 800),
      .setFrame(id: 3001, x: 16, y: 55, width: 100, height: 20),
      .setProperty(id: 3001, name: "text", value: .stringValue("Hello World")),
    ]
    let batch = buildBatchBuffer(commands: commands)
    batch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(3000), .ok)

    guard let label = host.registry[3001] as? NativelyLabel else {
      return XCTFail("Text must materialise as NativelyLabel")
    }
    XCTAssertEqual(label.text, "Hello World")
    XCTAssertEqual(label.frame.origin, CGPoint(x: 16, y: 55))
    XCTAssertEqual(label.frame.size, CGSize(width: 100, height: 20))
    // NativelyLabel's overridden text rect begins at its actual native frame
    // origin instead of UIKit's default vertical centring.
    XCTAssertEqual(label.textRect(forBounds: label.bounds, limitedToNumberOfLines: 0).minY, 0, accuracy: 0.01)
    host.reset()
  }

  /// Runs with `lib/main.dart`; the acceptance runner drives Simulator settings.
  @MainActor
  func testThemeFoundationMountedUIKit() throws {
    let scene = try requireActiveScene()
    let window = try XCTUnwrap(scene.windows.first(where: \.isKeyWindow))
    let root = try XCTUnwrap(window.rootViewController)
    root.loadViewIfNeeded()
    let host = NativelyIosHost()
    host.rootView = root.view
    defer { host.reset() }

    func apply(_ commands: [NativelyCommand]) {
      buildBatchBuffer(commands: commands).withUnsafeBytes {
        XCTAssertEqual(host.applyMutations(buffer: $0), .ok)
      }
    }
    apply([
      .createNode(id: 15000, viewType: "UIView"),
      .createNode(id: 15001, viewType: "UILabel"),
      .insertChild(parentId: 15000, childId: 15001, index: 0),
      .setFrame(id: 15000, x: 0, y: 0, width: 200, height: 100),
      .setFrame(id: 15001, x: 10, y: 10, width: 180, height: 60),
      .setProperty(id: 15001, name: "text", value: .stringValue("Theme foundation")),
      .setProperty(id: 15001, name: "fontSize", value: .doubleValue(16)),
      .setProperty(id: 15001, name: "textColor", value: .colorValue(0xFF123456)),
      .setProperty(id: 15000, name: "backgroundColor", value: .colorValue(0xFFABCDEF)),
    ])
    XCTAssertEqual(host.mountContentRoot(15000), .ok)
    let label = try XCTUnwrap(host.registry[15001] as? UILabel)
    let container = try XCTUnwrap(host.registry[15000])
    let frame = label.frame
    label.tag = 615
    label.isUserInteractionEnabled = true
    apply([
      .setProperty(id: 15001, name: "textColor", value: .colorValue(0xFF654321)),
      .setProperty(id: 15000, name: "backgroundColor", value: .nullValue),
    ])
    XCTAssertTrue(label === host.registry[15001])
    XCTAssertTrue(container === host.registry[15000])
    XCTAssertEqual(label.frame, frame)
    XCTAssertEqual(label.tag, 615)
    XCTAssertTrue(label.isUserInteractionEnabled)
    XCTAssertNil(container.backgroundColor)

    for style in [UIUserInterfaceStyle.light, .dark] {
      container.overrideUserInterfaceStyle = style
      apply([.setProperty(id: 15001, name: "textColor", value: .nullValue)])
      let expected = UILabel().textColor!.resolvedColor(with: label.traitCollection)
      XCTAssertEqual(label.textColor.resolvedColor(with: label.traitCollection), expected)
    }
    container.overrideUserInterfaceStyle = .unspecified

    // Independent UIKit geometry oracle for changed size/family and linear scale.
    for scale in [1.0, 1.25] {
      let family = "HelveticaNeue"
      let size = 24.0 * scale
      apply([
        .setProperty(id: 15001, name: "fontSize", value: .doubleValue(size)),
        .setProperty(id: 15001, name: "fontFamily", value: .stringValue(family)),
      ])
      let oracle = UILabel()
      oracle.text = label.text
      oracle.numberOfLines = 0
      oracle.font = UIFont(name: "HelveticaNeue", size: size)
      XCTAssertEqual(label.font.pointSize, oracle.font.pointSize)
      XCTAssertEqual(label.font.familyName, oracle.font.familyName)
      XCTAssertEqual(label.font.fontName, oracle.font.fontName)
      let expected = oracle.sizeThatFits(CGSize(width: 120, height: CGFloat.greatestFiniteMagnitude))
      var payload = Data()
      func append<T: FixedWidthInteger>(_ value: T) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { payload.append(contentsOf: $0) }
      }
      let text = label.text!
      append(UInt16(text.utf8.count)); payload.append(contentsOf: text.utf8)
      append(Double(24).bitPattern); append(UInt16(400)); append(UInt8(0))
      append(UInt16(family.utf8.count)); payload.append(contentsOf: family.utf8)
      append(Double(120).bitPattern); append(Double(-1).bitPattern)
      append(Int32(-1)); append(scale.bitPattern)
      var request = Data()
      for value in [UInt32(0x4D54414E), 1, 1, UInt32(payload.count)] {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { request.append(contentsOf: $0) }
      }
      request.append(payload)
      var response = [UInt8](repeating: 0, count: 44)
      var length: UInt64 = 0
      request.withUnsafeBytes { bytes in
        response.withUnsafeMutableBufferPointer { output in
          XCTAssertEqual(natively_ios_measure_text(bytes.baseAddress!.assumingMemoryBound(to: UInt8.self),
            UInt64(request.count), output.baseAddress!, 44, &length), 0)
        }
      }
      response.withUnsafeBytes {
        let height = Double(bitPattern: UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: 24, as: UInt64.self)))
        XCTAssertEqual(height, ceil(expected.height), accuracy: 1)
      }
      XCTAssertTrue(label === host.registry[15001])
    }

    func observers() -> Int {
      (Mirror(reflecting: host).children.first { $0.label == "environmentObservers" }?.value as? [NSObjectProtocol])?.count ?? -1
    }
    let registered = observers()
    XCTAssertGreaterThan(registered, 0)
    _ = host.sampleEnvironment()
    XCTAssertEqual(observers(), registered)
    host.reset()
    XCTAssertEqual(observers(), 0)
    _ = host.sampleEnvironment()
    XCTAssertEqual(observers(), registered)

    // Exercise the reattached observers on this same mounted host. The
    // application owns the shared dispatcher throughout its bootstrap.
    XCTAssertNotNil(host.rootView?.window)
    XCTAssertEqual(host.sampleEnvironment().platformBrightness, 1)
    let priorForwarding = sForwardingRuntimeEvent
    sForwardingRuntimeEvent = nil
    let dark = expectation(description: "system dark callback")
    let light = expectation(description: "system light callback")
    let contrast = expectation(description: "system increased-contrast callback")
    let scale = expectation(description: "Dynamic Type callback")
    var sawDark = false, sawLight = false, sawContrast = false, sawScale = false
    sRuntimeRetirementEvent = { _, name, bytes in
      guard name == "__natively_environment__", bytes.count == 192 else { return }
      let brightness = bytes.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 176, as: UInt32.self)) }
      let flags = bytes.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 180, as: UInt32.self)) }
      let scaling = bytes.withUnsafeBytes { Double(bitPattern: UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: 168, as: UInt64.self))) }
      if brightness == 0 && !sawDark {
        sawDark = true
        dark.fulfill()
        print("PHASE15_UIKIT_OBSERVED_DARK")
      }
      if brightness == 1 && sawDark && !sawLight {
        sawLight = true
        light.fulfill()
        print("PHASE15_UIKIT_OBSERVED_LIGHT")
      }
      if flags & 1 != 0 && !sawContrast {
        sawContrast = true
        contrast.fulfill()
        print("PHASE15_UIKIT_OBSERVED_CONTRAST")
      }
      if scaling > 1.1 && !sawScale {
        sawScale = true
        scale.fulfill()
        print("PHASE15_UIKIT_OBSERVED_TEXT_SCALE")
      }
    }
    host.eventDispatcher = forwardingRuntimeRetirementEvent
    defer {
      host.eventDispatcher = nil
      sRuntimeRetirementEvent = nil
      sForwardingRuntimeEvent = priorForwarding
    }
    XCTAssertEqual(host.sampleEnvironment().disableAnimations, UIAccessibility.isReduceMotionEnabled)
    try "ready".write(to: FileManager.default.temporaryDirectory
      .appendingPathComponent("phase15-system-ready"), atomically: true, encoding: .utf8)
    print("PHASE15_UIKIT_READY_FOR_SYSTEM_CHANGES")
    wait(for: [dark, light, contrast, scale], timeout: 75)
    print("PHASE15_UIKIT_THEME_FOUNDATION_CHECKS_FINISHED")
  }

  @MainActor
  func testPhase10EnvironmentSnapshotAndLifecycleAcceptance() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
    host.rootView = rootView

    // 1. Verify environment sampling
    let env = host.sampleEnvironment()
    XCTAssertEqual(env.logicalWidth, 393.0)
    XCTAssertEqual(env.logicalHeight, 852.0)
    XCTAssertEqual(env.orientation, 0) // portrait
    XCTAssertEqual(env.textDirection, 1) // LTR

    let originalSharedRoot = NativelyIosHost.shared.rootView
    NativelyIosHost.shared.rootView = rootView
    defer { NativelyIosHost.shared.rootView = originalSharedRoot }

    // 2. Direct C ABI get_environment call
    var buffer = [UInt8](repeating: 0, count: 192)
    let res = buffer.withUnsafeMutableBufferPointer { ptr in
      natively_ios_get_environment(ptr.baseAddress!, 192)
    }
    XCTAssertEqual(res, 0)
    let magic = buffer.withUnsafeBytes { $0.load(as: UInt32.self) }
    XCTAssertEqual(UInt32(littleEndian: magic), 0x4554414E) // 'NATE'
    let version = buffer.withUnsafeBytes { $0.load(fromByteOffset: 4, as: UInt32.self) }
    XCTAssertEqual(UInt32(littleEndian: version), 3)


    // 3. Mount child and verify native view identity retention across frame updates (rotation/resize)
    let createCmds: [NativelyCommand] = [
      .createNode(id: 4000, viewType: "UIView"),
      .createNode(id: 4001, viewType: "UIView"),
      .insertChild(parentId: 4000, childId: 4001, index: 0),
      .setFrame(id: 4000, x: 0, y: 0, width: 393, height: 852),
      .setFrame(id: 4001, x: 10, y: 20, width: 100, height: 100),
    ]
    let initialBatch = buildBatchBuffer(commands: createCmds)
    initialBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(4000), .ok)

    let childView = host.registry[4001]
    XCTAssertNotNil(childView)

    // Simulate rotation resize: set new frames for landscape
    let resizeCmds: [NativelyCommand] = [
      .setFrame(id: 4000, x: 0, y: 0, width: 852, height: 393),
      .setFrame(id: 4001, x: 20, y: 10, width: 100, height: 100),
    ]
    let resizeBatch = buildBatchBuffer(commands: resizeCmds)
    resizeBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    // Must preserve identical native UIView instance
    let updatedChildView = host.registry[4001]
    XCTAssertTrue(childView === updatedChildView, "Native UIView identity must be preserved across resize/rotation")
    XCTAssertEqual(updatedChildView?.frame.origin, CGPoint(x: 20, y: 10))

    host.reset()
  }

  @MainActor
  func testSelectableTextAndClipboardUseRealUIKit() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
    host.rootView = rootView

    let createCommands: [NativelyCommand] = [
      .createNode(id: 5000, viewType: "UIView"),
      .createNode(id: 5001, viewType: "UITextView"),
      .insertChild(parentId: 5000, childId: 5001, index: 0),
      .setProperty(id: 5001, name: "text", value: .stringValue("Selectable UIKit text")),
      .setProperty(id: 5001, name: "textAlign", value: .intValue(1)),
      .setProperty(id: 5001, name: "textDirection", value: .intValue(0)),
      .setFrame(id: 5000, x: 0, y: 0, width: 320, height: 200),
      .setFrame(id: 5001, x: 10, y: 10, width: 300, height: 80),
    ]
    let createBatch = buildBatchBuffer(commands: createCommands)
    createBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let textView = host.registry[5001] as? UITextView else {
      return XCTFail("SelectableText must materialize as a real UIKit UITextView")
    }
    XCTAssertTrue(textView.isSelectable)
    XCTAssertFalse(textView.isEditable)
    XCTAssertFalse(textView.isScrollEnabled)
    XCTAssertEqual(textView.text, "Selectable UIKit text")
    XCTAssertEqual(textView.textAlignment, .right)
    XCTAssertEqual(textView.semanticContentAttribute, .forceRightToLeft)

    let updateCommands: [NativelyCommand] = [
      .setProperty(id: 5001, name: "text", value: .stringValue("Updated UIKit text")),
      .setProperty(id: 5001, name: "textDirection", value: .intValue(1)),
    ]
    let updateBatch = buildBatchBuffer(commands: updateCommands)
    updateBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(host.registry[5001] === textView)
    XCTAssertEqual(textView.text, "Updated UIKit text")
    XCTAssertEqual(textView.semanticContentAttribute, .forceLeftToRight)

    let pasteboard = UIPasteboard.general
    let oldItems = pasteboard.items
    defer { pasteboard.items = oldItems }

    let clipboardText = "UIKit Clipboard 🚀"
    let bytes = Array(clipboardText.utf8)
    let setResult = bytes.withUnsafeBufferPointer { ptr in
      natively_ios_clipboard_set_text(ptr.baseAddress, UInt64(bytes.count))
    }
    XCTAssertEqual(setResult, 0)
    XCTAssertEqual(pasteboard.string, clipboardText)
    XCTAssertEqual(natively_ios_clipboard_has_text(), 1)

    var requiredLength: UInt64 = 0
    XCTAssertEqual(natively_ios_clipboard_get_text(nil, 0, &requiredLength), 0)
    XCTAssertEqual(requiredLength, UInt64(bytes.count))

    var output = [UInt8](repeating: 0, count: Int(requiredLength))
    let getResult = output.withUnsafeMutableBufferPointer { ptr in
      natively_ios_clipboard_get_text(ptr.baseAddress, UInt64(ptr.count), &requiredLength)
    }
    XCTAssertEqual(getResult, 0)
    XCTAssertEqual(String(bytes: output, encoding: .utf8), clipboardText)

    XCTAssertEqual(natively_ios_clipboard_set_text(nil, 0), 0)
    XCTAssertNil(pasteboard.string)
    XCTAssertEqual(natively_ios_clipboard_has_text(), 0)
  }

  @MainActor
  func testNativeTextInputUsesRealUIKitAndBinaryEvents() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
    host.rootView = rootView
    host.eventDispatcher = textInputEventDispatcher

    let createBatch = buildBatchBuffer(commands: [
      .createNode(id: 5100, viewType: "UIView"),
      .createNode(id: 5101, viewType: "UITextField"),
      .createNode(id: 5102, viewType: "NativelyTextView"),
      .insertChild(parentId: 5100, childId: 5101, index: 0),
      .insertChild(parentId: 5100, childId: 5102, index: 1),
      .setProperty(id: 5101, name: "text", value: .stringValue("start")),
      .setProperty(id: 5101, name: "keyboardType", value: .intValue(2)),
      .setProperty(id: 5101, name: "numberSigned", value: .boolValue(true)),
      .setProperty(id: 5101, name: "obscureText", value: .boolValue(true)),
      .setProperty(id: 5102, name: "textCapitalization", value: .intValue(0)),
      .setProperty(id: 5102, name: "autocorrect", value: .boolValue(true)),
      .setProperty(id: 5102, name: "enableSuggestions", value: .boolValue(false)),
      .setProperty(id: 5102, name: "readOnly", value: .boolValue(true)),
      .registerEvent(id: 5101, eventType: "edit"),
      .registerEvent(id: 5101, eventType: "submit"),
      .registerEvent(id: 5101, eventType: "focusChange"),
    ])
    createBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let field = host.registry[5101] as? NativelyTextField,
          let textView = host.registry[5102] as? NativelyTextView else {
      return XCTFail("Phase 13 must materialize genuine UIKit editors")
    }
    XCTAssertEqual(field.text, "start")
    XCTAssertEqual(field.keyboardType, .numbersAndPunctuation)
    XCTAssertTrue(field.isSecureTextEntry)
    XCTAssertEqual(textView.autocapitalizationType, .words)
    XCTAssertEqual(textView.autocorrectionType, .yes)
    XCTAssertTrue(textView.isReadOnly)
    XCTAssertFalse(textView.delegate!.textView!(textView, shouldChangeTextIn: NSRange(location: 0, length: 0), replacementText: "x"))

    field.text = "A😀"
    let end = field.endOfDocument
    field.selectedTextRange = field.textRange(from: end, to: end)
    sTextInputEventType = ""
    sTextInputPayload = Data()
    field.sendActions(for: .editingChanged)
    XCTAssertEqual(sTextInputEventType, "edit")
    XCTAssertEqual(sTextInputPayload.count, 4 + 5 + 16)
    XCTAssertEqual(sTextInputPayload.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 9, as: Int32.self) }.littleEndian, 3)

    XCTAssertTrue(field.delegate!.textFieldShouldReturn!(field))
    XCTAssertEqual(sTextInputEventType, "submit")
    XCTAssertEqual(Array(sTextInputPayload.prefix(4)), [5, 0, 0, 0])

    let originalField = field
    let updateBatch = buildBatchBuffer(commands: [
      .setProperty(id: 5101, name: "text", value: .stringValue("updated")),
      .setProperty(id: 5101, name: "selectionBase", value: .intValue(2)),
      .setProperty(id: 5101, name: "selectionExtent", value: .intValue(2)),
      .setProperty(id: 5101, name: "composingStart", value: .intValue(0)),
      .setProperty(id: 5101, name: "composingEnd", value: .intValue(3)),
      .setProperty(id: 5101, name: "readOnly", value: .boolValue(true)),
    ])
    updateBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(host.registry[5101] === originalField)
    XCTAssertEqual(field.currentSelectionOffsets().0, 2)
    XCTAssertEqual(field.currentComposingOffsets().0, 0)
    XCTAssertEqual(field.currentComposingOffsets().1, 3)
    XCTAssertFalse(field.delegate!.textField!(field, shouldChangeCharactersIn: NSRange(location: 0, length: 0), replacementString: "x"))

    // Clearing composition must work even when Dart intentionally sends an
    // unset (-1/-1) selection. The native marked range must not survive as
    // stale IME state.
    let clearCompositionBatch = buildBatchBuffer(commands: [
      .setProperty(id: 5101, name: "selectionBase", value: .intValue(-1)),
      .setProperty(id: 5101, name: "selectionExtent", value: .intValue(-1)),
      .setProperty(id: 5101, name: "composingStart", value: .intValue(-1)),
      .setProperty(id: 5101, name: "composingEnd", value: .intValue(-1)),
    ])
    clearCompositionBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertNil(field.markedTextRange)
  }

  @MainActor
  func testNextPreviousKeyboardActionsTransferRetainedUIKitFocus() {
    guard let windowScene = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .first else {
      return XCTFail("UIKit focus traversal test requires a window scene")
    }

    let previousKeyWindow = windowScene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: windowScene)
    let presenter = UIViewController()
    window.rootViewController = presenter
    window.makeKeyAndVisible()
    defer {
      window.isHidden = true
      previousKeyWindow?.makeKeyAndVisible()
    }

    let host = NativelyIosHost()
    host.rootView = presenter.view
    host.eventDispatcher = textInputEventDispatcher
    let createBatch = buildBatchBuffer(commands: [
      .createNode(id: 5150, viewType: "UIView"),
      .createNode(id: 5151, viewType: "UITextField"),
      .createNode(id: 5152, viewType: "UITextField"),
      .insertChild(parentId: 5150, childId: 5151, index: 0),
      .insertChild(parentId: 5150, childId: 5152, index: 1),
      .setFrame(id: 5150, x: 0, y: 0, width: 320, height: 160),
      .setFrame(id: 5151, x: 20, y: 20, width: 280, height: 48),
      .setFrame(id: 5152, x: 20, y: 84, width: 280, height: 48),
      .setProperty(id: 5151, name: "text", value: .stringValue("first")),
      .setProperty(id: 5151, name: "selectionBase", value: .intValue(2)),
      .setProperty(id: 5151, name: "selectionExtent", value: .intValue(2)),
      .setProperty(id: 5151, name: "textInputAction", value: .intValue(6)),
      .setProperty(id: 5152, name: "text", value: .stringValue("second")),
      .setProperty(id: 5152, name: "selectionBase", value: .intValue(1)),
      .setProperty(id: 5152, name: "selectionExtent", value: .intValue(4)),
      .setProperty(id: 5152, name: "textInputAction", value: .intValue(7)),
      .registerEvent(id: 5151, eventType: "submit"),
      .registerEvent(id: 5152, eventType: "submit"),
    ])
    createBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(5150), .ok)

    guard let first = host.registry[5151] as? NativelyTextField,
          let second = host.registry[5152] as? NativelyTextField else {
      return XCTFail("Expected two genuine UIKit text fields")
    }
    XCTAssertEqual(first.returnKeyType, .next)
    XCTAssertEqual(second.returnKeyType, .default)
    let initialFocus = buildBatchBuffer(commands: [
      .setProperty(id: 5151, name: "isFocused", value: .boolValue(true)),
      .setProperty(id: 5151, name: "selectionBase", value: .intValue(2)),
      .setProperty(id: 5151, name: "selectionExtent", value: .intValue(2)),
    ])
    initialFocus.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(first.isFirstResponder)
    XCTAssertEqual(first.currentSelectionOffsets().0, 2)

    XCTAssertTrue(first.delegate!.textFieldShouldReturn!(first))
    XCTAssertEqual(sTextInputNodeId, 5151)
    XCTAssertEqual(sTextInputEventType, "submit")
    let forward = buildBatchBuffer(commands: [
      .setProperty(id: 5152, name: "isFocused", value: .boolValue(true)),
      .setProperty(id: 5151, name: "isFocused", value: .boolValue(false)),
      .setProperty(id: 5152, name: "selectionBase", value: .intValue(1)),
      .setProperty(id: 5152, name: "selectionExtent", value: .intValue(4)),
    ])
    forward.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertFalse(first.isFirstResponder)
    XCTAssertTrue(second.isFirstResponder)
    XCTAssertTrue(host.registry[5151] === first)
    XCTAssertTrue(host.registry[5152] === second)
    XCTAssertEqual(first.currentSelectionOffsets().0, 2)
    XCTAssertEqual(second.currentSelectionOffsets().0, 1)
    XCTAssertEqual(second.currentSelectionOffsets().1, 4)

    XCTAssertTrue(second.delegate!.textFieldShouldReturn!(second))
    XCTAssertEqual(sTextInputNodeId, 5152)
    XCTAssertEqual(sTextInputEventType, "submit")
    let reverse = buildBatchBuffer(commands: [
      .setProperty(id: 5151, name: "isFocused", value: .boolValue(true)),
      .setProperty(id: 5152, name: "isFocused", value: .boolValue(false)),
      .setProperty(id: 5151, name: "selectionBase", value: .intValue(2)),
      .setProperty(id: 5151, name: "selectionExtent", value: .intValue(2)),
    ])
    reverse.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(first.isFirstResponder)
    XCTAssertFalse(second.isFirstResponder)
    XCTAssertEqual(first.currentSelectionOffsets().0, 2)
    XCTAssertEqual(second.currentSelectionOffsets().0, 1)
    XCTAssertEqual(second.currentSelectionOffsets().1, 4)
  }

  @MainActor
  func testNativeTextFieldStylingRetainsRealUIKitEditor() {
    let host = NativelyIosHost()
    let rootView = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
    host.rootView = rootView

    let createBatch = buildBatchBuffer(commands: [
      .createNode(id: 5200, viewType: "UIView"),
      .createNode(id: 5201, viewType: "UITextField"),
      .insertChild(parentId: 5200, childId: 5201, index: 0),
      .setFrame(id: 5200, x: 0, y: 0, width: 320, height: 240),
      .setFrame(id: 5201, x: 20, y: 30, width: 240, height: 60),
      .setProperty(id: 5201, name: "text", value: .stringValue("editing")),
      .setProperty(id: 5201, name: "selectionBase", value: .intValue(2)),
      .setProperty(id: 5201, name: "selectionExtent", value: .intValue(5)),
      .setProperty(id: 5201, name: "composingStart", value: .intValue(1)),
      .setProperty(id: 5201, name: "composingEnd", value: .intValue(6)),
      .setProperty(id: 5201, name: "placeholder", value: .stringValue("Styled hint")),
      .setProperty(id: 5201, name: "placeholderColor", value: .colorValue(0xFF506070)),
      .setProperty(id: 5201, name: "placeholderFontSize", value: .doubleValue(12)),
      .setProperty(id: 5201, name: "placeholderFontWeight", value: .intValue(600)),
      .setProperty(id: 5201, name: "placeholderFontStyle", value: .intValue(1)),
      .setProperty(id: 5201, name: "contentPaddingLeft", value: .doubleValue(11)),
      .setProperty(id: 5201, name: "contentPaddingTop", value: .doubleValue(7)),
      .setProperty(id: 5201, name: "contentPaddingRight", value: .doubleValue(13)),
      .setProperty(id: 5201, name: "contentPaddingBottom", value: .doubleValue(9)),
      .setProperty(id: 5201, name: "backgroundColor", value: .colorValue(0xFFF0F1F2)),
      .setProperty(id: 5201, name: "borderWidth", value: .doubleValue(2)),
      .setProperty(id: 5201, name: "borderColor", value: .colorValue(0xFF112233)),
      .setProperty(id: 5201, name: "borderRadius", value: .doubleValue(8)),
    ])
    createBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(5200), .ok)

    guard let field = host.registry[5201] as? NativelyTextField else {
      return XCTFail("Styled TextField must materialize as a real UITextField")
    }
    let originalField = field
    XCTAssertEqual(field.text, "editing")
    XCTAssertEqual(field.currentSelectionOffsets().0, 2)
    XCTAssertEqual(field.currentSelectionOffsets().1, 5)
    XCTAssertEqual(field.currentComposingOffsets().0, 1)
    XCTAssertEqual(field.currentComposingOffsets().1, 6)
    XCTAssertEqual(field.nativelyContentInsets, NativelyInsets(left: 11, top: 7, right: 13, bottom: 9))
    XCTAssertEqual(field.textRect(forBounds: CGRect(x: 0, y: 0, width: 100, height: 50)),
                   CGRect(x: 11, y: 7, width: 76, height: 34))

    guard let attributed = field.attributedPlaceholder else {
      return XCTFail("Styled placeholder must remain attributed")
    }
    XCTAssertEqual(attributed.string, "Styled hint")
    XCTAssertEqual(
      attributed.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
      NativelyTextStyleResolver.resolveColor(UInt32(0xFF506070))
    )
    guard let font = attributed.attribute(.font, at: 0, effectiveRange: nil) as? UIFont else {
      return XCTFail("Styled placeholder must carry its font")
    }
    XCTAssertEqual(font.pointSize, 12, accuracy: 0.01)
    XCTAssertTrue(font.fontDescriptor.symbolicTraits.contains(.traitBold))
    XCTAssertTrue(font.fontDescriptor.symbolicTraits.contains(.traitItalic))
    let initialDecoration = host.getDecorationState(nodeId: 5201)
    XCTAssertEqual(initialDecoration?.backgroundColor, 0xFFF0F1F2)
    XCTAssertEqual(initialDecoration?.borderWidth, 2)
    XCTAssertEqual(initialDecoration?.borderColor, 0xFF112233)
    XCTAssertEqual(initialDecoration?.borderRadius, 8)

    let updateBatch = buildBatchBuffer(commands: [
      .setProperty(id: 5201, name: "borderColor", value: .colorValue(0xFF445566)),
      .setProperty(id: 5201, name: "contentPaddingLeft", value: .doubleValue(0)),
      .setProperty(id: 5201, name: "contentPaddingTop", value: .doubleValue(0)),
      .setProperty(id: 5201, name: "contentPaddingRight", value: .doubleValue(0)),
      .setProperty(id: 5201, name: "contentPaddingBottom", value: .doubleValue(0)),
    ])
    updateBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    XCTAssertTrue(host.registry[5201] === originalField)
    XCTAssertEqual(field.text, "editing")
    XCTAssertEqual(field.currentSelectionOffsets().0, 2)
    XCTAssertEqual(field.currentSelectionOffsets().1, 5)
    XCTAssertEqual(field.currentComposingOffsets().0, 1)
    XCTAssertEqual(field.currentComposingOffsets().1, 6)
    XCTAssertEqual(field.nativelyContentInsets, NativelyInsets(left: 0, top: 0, right: 0, bottom: 0))
    XCTAssertEqual(field.textRect(forBounds: CGRect(x: 0, y: 0, width: 100, height: 50)),
                   CGRect(x: 0, y: 0, width: 100, height: 50))
    XCTAssertEqual(host.getDecorationState(nodeId: 5201)?.borderColor, 0xFF445566)
  }

  @MainActor
  func testGenericUIKitHierarchyRetainsEditorDuringSiblingChanges() {
    let host = NativelyIosHost()
    host.rootView = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 240))
    host.eventDispatcher = flexEventDispatcher

    let initial = buildBatchBuffer(commands: [
      .createNode(id: 5400, viewType: "UIView"),
      .createNode(id: 5401, viewType: "UILabel"),
      .createNode(id: 5402, viewType: "UILabel"),
      .createNode(id: 5403, viewType: "UITextField"),
      .createNode(id: 5404, viewType: "UIButton"),
      .createNode(id: 5405, viewType: "UILabel"),
      .setFrame(id: 5400, x: 0, y: 0, width: 300, height: 48),
      .setFrame(id: 5401, x: 0, y: 0, width: 48, height: 48),
      .setFrame(id: 5402, x: 52, y: 0, width: 20, height: 48),
      .setFrame(id: 5403, x: 72, y: 0, width: 154, height: 48),
      .setFrame(id: 5404, x: 226, y: 0, width: 26, height: 48),
      .setFrame(id: 5405, x: 252, y: 0, width: 48, height: 48),
      .setProperty(id: 5403, name: "text", value: .stringValue("editing")),
      .setProperty(id: 5403, name: "selectionBase", value: .intValue(1)),
      .setProperty(id: 5403, name: "selectionExtent", value: .intValue(5)),
      .setProperty(id: 5403, name: "composingStart", value: .intValue(0)),
      .setProperty(id: 5403, name: "composingEnd", value: .intValue(7)),
      .registerEvent(id: 5400, eventType: "onTap"),
      .registerEvent(id: 5404, eventType: "onPressed"),
      .insertChild(parentId: 5400, childId: 5401, index: 0),
      .insertChild(parentId: 5400, childId: 5402, index: 1),
      .insertChild(parentId: 5400, childId: 5403, index: 2),
      .insertChild(parentId: 5400, childId: 5404, index: 3),
      .insertChild(parentId: 5400, childId: 5405, index: 4),
    ])
    initial.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(5400), .ok)

    guard let container = host.registry[5400],
          let editor = host.registry[5403] as? NativelyTextField,
          let suffixButton = host.registry[5404] as? UIButton else {
      return XCTFail("Expected real generic UIKit hierarchy")
    }
    XCTAssertEqual(container.subviews.count, 5)
    XCTAssertTrue(container.subviews[2] === editor)
    XCTAssertTrue(container.subviews[3] === suffixButton)
    XCTAssertEqual(editor.text, "editing")
    XCTAssertEqual(editor.desiredSelectionBase, 1)
    XCTAssertEqual(editor.desiredSelectionExtent, 5)
    XCTAssertEqual(editor.desiredComposingStart, 0)
    XCTAssertEqual(editor.desiredComposingEnd, 7)

    sFlexEventCount = 0
    suffixButton.sendActions(for: .touchUpInside)
    XCTAssertEqual(sFlexEventCount, 1)
    XCTAssertEqual(sFlexEventNodeId, 5404)
    XCTAssertEqual(sFlexEventType, "onPressed")
    let containerTap = container.gestureRecognizers?
      .compactMap { $0 as? NativelyTapGestureRecognizer }
      .first
    XCTAssertNotNil(containerTap)
    XCTAssertFalse(containerTap?.cancelsTouchesInView ?? true)

    let replacePrefix = buildBatchBuffer(commands: [
      .removeChild(parentId: 5400, childId: 5402),
      .deleteNode(id: 5402),
      .createNode(id: 5406, viewType: "UILabel"),
      .setFrame(id: 5406, x: 52, y: 0, width: 20, height: 48),
      .insertChild(parentId: 5400, childId: 5406, index: 1),
    ])
    replacePrefix.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertTrue(host.registry[5403] === editor)
    XCTAssertTrue(host.registry[5404] === suffixButton)
    XCTAssertNil(host.registry[5402])
    XCTAssertTrue(container.subviews[1] === host.registry[5406])
    XCTAssertEqual(editor.text, "editing")
    XCTAssertEqual(editor.desiredSelectionBase, 1)
    XCTAssertEqual(editor.desiredSelectionExtent, 5)
    XCTAssertEqual(editor.desiredComposingStart, 0)
    XCTAssertEqual(editor.desiredComposingEnd, 7)

    let removePrefix = buildBatchBuffer(commands: [
      .removeChild(parentId: 5400, childId: 5406),
      .deleteNode(id: 5406),
    ])
    removePrefix.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(container.subviews.count, 4)
    XCTAssertTrue(container.subviews[1] === editor)
    XCTAssertTrue(container.subviews[2] === suffixButton)
    XCTAssertTrue(host.registry[5403] === editor)
  }

  private func publicationPacket(_ command: NativelyCommand) -> Data {
    var body = Data()
    var action: UInt8 = 0

    func append<T: FixedWidthInteger>(_ value: T) {
      var bits = value.littleEndian
      body.append(Data(bytes: &bits, count: MemoryLayout<T>.size))
    }
    func identity(_ value: NativelyPublicationIdentity) {
      for part in [value.sessionEpoch, value.boundaryNodeId, value.publicationId,
                   value.expectedPublishedGeneration, value.candidateRootId] {
        append(part)
      }
    }
    func mutations(_ commands: [NativelyCommand]) {
      let packet = buildBatchBuffer(commands: commands)
      append(UInt32(commands.count))
      append(UInt32(packet.count - 16))
      body.append(packet.dropFirst(16))
    }

    switch command {
    case .publicationOpen(let open):
      action = 1
      identity(open.identity)
      append(open.oldRootId)
      body.append(open.scopeKind)
      append(UInt16(open.additionalExitRootIds.count))
      for root in open.additionalExitRootIds { append(root) }
    case .publicationStage(let stage):
      action = 2
      identity(stage.identity)
      append(stage.revision)
      append(UInt16(stage.requirements.count))
      for requirement in stage.requirements {
        for part in [requirement.navigatorNodeId, requirement.presentationId,
                     requirement.contentRootId, requirement.metricsGeneration] {
          append(part)
        }
      }
      mutations(stage.mutations)
    case .publicationPublish(let publish):
      action = 3
      identity(publish.identity)
      append(publish.stageRevision)
      mutations(publish.mutations)
    case .publicationAbort(let abort):
      action = 4
      identity(abort.identity)
      body.append(abort.reason)
    case .publicationQueryStatus(let value):
      action = 5
      identity(value)
    default:
      fatalError("Expected a publication command")
    }

    var payload = Data([0x0d, action])
    var length = UInt32(body.count).littleEndian
    payload.append(Data(bytes: &length, count: 4))
    payload.append(body)

    var packet = Data()
    let headerValues: [UInt32] = [0x5654414e, NativelyWireDecoder.abiVersion,
                                  1, UInt32(payload.count)]
    for value in headerValues {
      var bits = value.littleEndian
      packet.append(Data(bytes: &bits, count: 4))
    }
    packet.append(payload)
    return packet
  }

  private func buildBatchBuffer(commands: [NativelyCommand]) -> Data {
    var payload = Data()
    for cmd in commands {
      switch cmd {
      case .menuActive(let id, let owner, let active):
        payload.append(0x10)
        for value in [id, owner] {
          var bits = value.littleEndian
          payload.append(Data(bytes: &bits, count: 8))
        }
        payload.append(active ? 1 : 0)
      case .searchActive(let id, let active):
        payload.append(0x0F)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        payload.append(active ? 1 : 0)
      case .publicationOpen, .publicationStage, .publicationPublish,
           .publicationAbort, .publicationQueryStatus:
        fatalError("Use a canonical ABI-v6 publication packet for external host tests")
      case .navigation(let command):
        // Test-only ABI-v4 encoding of the ordinary NAVIGATION record. The
        // production encoder remains Dart's NativeNavigationCodec.
        var body = Data()
        for value in [command.identity.epoch, command.identity.navigator,
                      command.identity.transaction, command.identity.revision] {
          var bits = value.littleEndian
          body.append(Data(bytes: &bits, count: 8))
        }
        switch command.action {
        case 1:
          var count = UInt16(command.edits.count).littleEndian
          body.append(Data(bytes: &count, count: 2))
          for edit in command.edits {
            body.append(edit.kind)
            var index = edit.index.littleEndian
            body.append(Data(bytes: &index, count: 4))
            if edit.kind == 0 {
              for value in [edit.lifetime, edit.oldPresentation] {
                var bits = value.littleEndian
                body.append(Data(bytes: &bits, count: 8))
              }
            } else {
              if edit.kind == 2 {
                var old = edit.oldPresentation.littleEndian
                body.append(Data(bytes: &old, count: 8))
              }
              guard let incoming = edit.incoming else { fatalError("Missing test presentation") }
              for value in [incoming.lifetime, incoming.presentation,
                            incoming.root, incoming.presenter] {
                var bits = value.littleEndian
                body.append(Data(bytes: &bits, count: 8))
              }
              body.append(incoming.kind)
              if command.edits.contains(where: { $0.incoming?.sheetOptions != nil }) {
                let options = incoming.sheetOptions?.bytes ?? Data([0, 0, 0, 0])
                var size = UInt32(options.count).littleEndian
                body.append(Data(bytes: &size, count: 4))
                body.append(options)
              }
            }
          }
        case 2:
          for value in [command.presentation, command.generation] {
            var bits = value.littleEndian
            body.append(Data(bytes: &bits, count: 8))
          }
        case 4:
          body.append(command.outcome)
          var revision = command.actualRevision.littleEndian
          body.append(Data(bytes: &revision, count: 8))
        case 3, 5, 6:
          break
        default:
          fatalError("Unknown test navigation action")
        }
        payload.append(0x0C)
        payload.append(command.edits.contains { $0.incoming?.sheetOptions != nil } ? 8 : command.action)
        var length = UInt32(body.count).littleEndian
        payload.append(Data(bytes: &length, count: 4))
        payload.append(body)
      case .createNode(let id, let viewType):
        payload.append(0x01)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        let strBytes = Array(viewType.utf8)
        var lenLE = UInt16(strBytes.count).littleEndian
        payload.append(Data(bytes: &lenLE, count: 2))
        payload.append(contentsOf: strBytes)

      case .deleteNode(let id):
        payload.append(0x02)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))

      case .insertChild(let parentId, let childId, let index):
        payload.append(0x03)
        var pLE = parentId.littleEndian
        var cLE = childId.littleEndian
        var iLE = UInt32(index).littleEndian
        payload.append(Data(bytes: &pLE, count: 8))
        payload.append(Data(bytes: &cLE, count: 8))
        payload.append(Data(bytes: &iLE, count: 4))

      case .moveChild(let parentId, let childId, let newIndex):
        payload.append(0x04)
        var pLE = parentId.littleEndian
        var cLE = childId.littleEndian
        var iLE = UInt32(newIndex).littleEndian
        payload.append(Data(bytes: &pLE, count: 8))
        payload.append(Data(bytes: &cLE, count: 8))
        payload.append(Data(bytes: &iLE, count: 4))

      case .removeChild(let parentId, let childId):
        payload.append(0x05)
        var pLE = parentId.littleEndian
        var cLE = childId.littleEndian
        payload.append(Data(bytes: &pLE, count: 8))
        payload.append(Data(bytes: &cLE, count: 8))

      case .setFrame(let id, let x, let y, let width, let height):
        payload.append(0x06)
        var idLE = id.littleEndian
        var xLE = x.bitPattern.littleEndian
        var yLE = y.bitPattern.littleEndian
        var wLE = width.bitPattern.littleEndian
        var hLE = height.bitPattern.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        payload.append(Data(bytes: &xLE, count: 8))
        payload.append(Data(bytes: &yLE, count: 8))
        payload.append(Data(bytes: &wLE, count: 8))
        payload.append(Data(bytes: &hLE, count: 8))

      case .setProperty(let id, let name, let value):
        payload.append(0x07)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        let nameBytes = Array(name.utf8)
        var nameLenLE = UInt16(nameBytes.count).littleEndian
        payload.append(Data(bytes: &nameLenLE, count: 2))
        payload.append(contentsOf: nameBytes)
        switch value {
        case .nullValue:
          payload.append(0x00)
        case .boolValue(let b):
          payload.append(0x01)
          payload.append(b ? 0x01 : 0x00)
        case .intValue(let i):
          payload.append(0x02)
          var iLE = UInt64(bitPattern: i).littleEndian
          payload.append(Data(bytes: &iLE, count: 8))
        case .doubleValue(let d):
          payload.append(0x03)
          var dBits = d.bitPattern.littleEndian
          payload.append(Data(bytes: &dBits, count: 8))
        case .stringValue(let s):
          payload.append(0x04)
          let sBytes = Array(s.utf8)
          var sLenLE = UInt16(sBytes.count).littleEndian
          payload.append(Data(bytes: &sLenLE, count: 2))
          payload.append(contentsOf: sBytes)
        case .rectValue(let x, let y, let w, let h):
          payload.append(0x05)
          var xLE = x.bitPattern.littleEndian
          var yLE = y.bitPattern.littleEndian
          var wLE = w.bitPattern.littleEndian
          var hLE = h.bitPattern.littleEndian
          payload.append(Data(bytes: &xLE, count: 8))
          payload.append(Data(bytes: &yLE, count: 8))
          payload.append(Data(bytes: &wLE, count: 8))
          payload.append(Data(bytes: &hLE, count: 8))
        case .sizeValue(let w, let h):
          payload.append(0x06)
          var wLE = w.bitPattern.littleEndian
          var hLE = h.bitPattern.littleEndian
          payload.append(Data(bytes: &wLE, count: 8))
          payload.append(Data(bytes: &hLE, count: 8))
        case .extendedColorValue:
          preconditionFailure("The legacy fixture encoder only accepts packed ARGB colors")
        case .colorValue(let c):
          payload.append(0x07)
          var cLE = c.littleEndian
          payload.append(Data(bytes: &cLE, count: 4))
        case .attributedText(let attr):
          payload.append(0x08)
          let tBytes = Array(attr.text.utf8)
          var tLenLE = UInt16(tBytes.count).littleEndian
          payload.append(Data(bytes: &tLenLE, count: 2))
          payload.append(contentsOf: tBytes)

          var runCountLE = UInt16(attr.runs.count).littleEndian
          payload.append(Data(bytes: &runCountLE, count: 2))

          for run in attr.runs {
            var startLE = run.start.littleEndian
            payload.append(Data(bytes: &startLE, count: 4))
            var endLE = run.end.littleEndian
            payload.append(Data(bytes: &endLE, count: 4))
            var fontBits = run.fontSize.bitPattern.littleEndian
            payload.append(Data(bytes: &fontBits, count: 8))
            var weightLE = run.fontWeight.littleEndian
            payload.append(Data(bytes: &weightLE, count: 2))
            payload.append(run.fontStyle)
            if let color = run.color {
              payload.append(0x01)
              var colorLE = color.littleEndian
              payload.append(Data(bytes: &colorLE, count: 4))
            } else {
              payload.append(0x00)
            }
            if let fam = run.fontFamily, !fam.isEmpty {
              let fBytes = Array(fam.utf8)
              var fLenLE = UInt16(fBytes.count).littleEndian
              payload.append(Data(bytes: &fLenLE, count: 2))
              payload.append(contentsOf: fBytes)
            } else {
              var fLenLE: UInt16 = 0
              payload.append(Data(bytes: &fLenLE, count: 2))
            }
          }
        }

      case .registerEvent(let id, let eventType):
        payload.append(0x08)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        let eBytes = Array(eventType.utf8)
        var eLenLE = UInt16(eBytes.count).littleEndian
        payload.append(Data(bytes: &eLenLE, count: 2))
        payload.append(contentsOf: eBytes)

      case .unregisterEvent(let id, let eventType):
        payload.append(0x09)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        let eBytes = Array(eventType.utf8)
        var eLenLE = UInt16(eBytes.count).littleEndian
        payload.append(Data(bytes: &eLenLE, count: 2))
        payload.append(contentsOf: eBytes)

      case .scrollTo(let id, let offset, let animated, let durationMicros, let curveId):
        payload.append(0x0A)
        var idLE = id.littleEndian
        var offsetLE = offset.bitPattern.littleEndian
        var animByte: UInt8 = animated ? 1 : 0
        payload.append(Data(bytes: &idLE, count: 8))
        payload.append(Data(bytes: &offsetLE, count: 8))
        payload.append(Data(bytes: &animByte, count: 1))
        if animated {
          var durationLE = durationMicros.littleEndian
          var curveByte = curveId
          payload.append(Data(bytes: &durationLE, count: 4))
          payload.append(Data(bytes: &curveByte, count: 1))
        }

      case .correctScrollOffset(let id, let delta):
        payload.append(0x0E)
        var idLE = id.littleEndian
        var deltaLE = delta.bitPattern.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        payload.append(Data(bytes: &deltaLE, count: 8))

      case .ensureVisible(
        let id, let x, let y, let width, let height,
        let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
        let insetLeft, let insetTop, let insetRight, let insetBottom,
        let animated, let durationMicros, let curveId
      ):
        payload.append(0x0B)
        var idLE = id.littleEndian
        payload.append(Data(bytes: &idLE, count: 8))
        for value in [
          x, y, width, height,
          paddingLeft, paddingTop, paddingRight, paddingBottom,
          insetLeft, insetTop, insetRight, insetBottom,
        ] {
          var bits = value.bitPattern.littleEndian
          payload.append(Data(bytes: &bits, count: 8))
        }
        var animByte: UInt8 = animated ? 1 : 0
        payload.append(Data(bytes: &animByte, count: 1))
        if animated {
          var durationLE = durationMicros.littleEndian
          var curveByte = curveId
          payload.append(Data(bytes: &durationLE, count: 4))
          payload.append(Data(bytes: &curveByte, count: 1))
        }
      }
    }

    var header = Data()
    var magic = UInt32(0x5654414E).littleEndian
    var version = NativelyWireDecoder.abiVersion.littleEndian
    var count = UInt32(commands.count).littleEndian
    var payLen = UInt32(payload.count).littleEndian
    header.append(Data(bytes: &magic, count: 4))
    header.append(Data(bytes: &version, count: 4))
    header.append(Data(bytes: &count, count: 4))
    header.append(Data(bytes: &payLen, count: 4))

    return header + payload
  }

  @MainActor
  func testScrollingAcceptance() {
    let host = NativelyIosHost()
    let root = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    host.rootView = root

    let commands: [NativelyCommand] = [
      .createNode(id: 1, viewType: "UIScrollView"),
      .createNode(id: 2, viewType: "UIButton"),
      .insertChild(parentId: 1, childId: 2, index: 0),
      .setFrame(id: 1, x: 0, y: 0, width: 390, height: 844),
      .setFrame(id: 2, x: 20, y: 1000, width: 350, height: 50),
      .setProperty(id: 1, name: "scrollDirection", value: .intValue(0)),
      .setProperty(id: 1, name: "contentWidth", value: .doubleValue(390.0)),
      .setProperty(id: 1, name: "contentHeight", value: .doubleValue(2200.0)),
      .setProperty(id: 2, name: "title", value: .stringValue("Increment")),
      .registerEvent(id: 2, eventType: "onPressed"),
      .registerEvent(id: 1, eventType: "scroll"),
    ]

    let b1 = buildBatchBuffer(commands: commands)
    b1.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertEqual(host.mountContentRoot(1), .ok)

    guard let scrollView = host.registry[1] as? NativelyScrollView,
          let button = host.registry[2] as? UIButton else {
      XCTFail("Views not created properly")
      return
    }

    XCTAssertEqual(scrollView.contentSize, CGSize(width: 390, height: 2200))
    XCTAssertTrue(scrollView.clipsToBounds)
    XCTAssertTrue(scrollView.contentContainer.subviews.contains(button))
    XCTAssertTrue(scrollView.alwaysBounceVertical)
    XCTAssertFalse(scrollView.alwaysBounceHorizontal)

    let horizontalBatch = buildBatchBuffer(commands: [
      .setProperty(id: 1, name: "scrollDirection", value: .intValue(1)),
    ])
    horizontalBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }
    XCTAssertFalse(scrollView.alwaysBounceVertical)
    XCTAssertTrue(scrollView.alwaysBounceHorizontal)

    let verticalBatch = buildBatchBuffer(commands: [
      .setProperty(id: 1, name: "scrollDirection", value: .intValue(0)),
    ])
    verticalBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    // Programmatic jump
    let jumpBatch = buildBatchBuffer(commands: [.scrollTo(id: 1, offset: 500.0, animated: false, durationMicros: 0, curveId: 0)])
    jumpBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    XCTAssertEqual(scrollView.contentOffset.y, 500.0)

    // Identity preservation
    XCTAssertTrue(host.registry[2] === button)
    XCTAssertEqual(button.title(for: .normal), "Increment")

    host.reset()
  }

  @MainActor
  private func makeCorrectionScroll() -> (NativelyIosHost, NativelyScrollView)? {
    let host = NativelyIosHost()
    host.rootView = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
    let setup = buildBatchBuffer(commands: [
      .createNode(id: 1, viewType: "UIScrollView"),
      .createNode(id: 2, viewType: "UIView"),
      .setFrame(id: 1, x: 0, y: 0, width: 390, height: 844),
      .setProperty(id: 1, name: "contentWidth", value: .doubleValue(390.0)),
      .setProperty(id: 1, name: "contentHeight", value: .doubleValue(5000.0)),
      .scrollTo(id: 1, offset: 1000.0, animated: false, durationMicros: 0, curveId: 0),
    ])
    setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(host.mountContentRoot(1), .ok)
    guard let scroll = host.registry[1] as? NativelyScrollView else { return nil }
    XCTAssertEqual(scroll.contentOffset.y, 1000.0)
    return (host, scroll)
  }

  // ADR-0018: CORRECT_SCROLL_OFFSET is relative to the live offset and applies
  // after the batch's geometry. The momentum it preserves was measured by the
  // ADR-0018 probe; XCTest cannot start UIKit deceleration.
  @MainActor
  func testCorrectScrollOffsetIsRelativeAndRejectsInvalidTargets() throws {
    let (host, scroll) = try XCTUnwrap(makeCorrectionScroll())
    // The live offset moved since Dart's last observation: the shift still lands.
    scroll.contentOffset.y = 1040.0
    let batch = buildBatchBuffer(commands: [
      .correctScrollOffset(id: 1, delta: 112.0),
      .setProperty(id: 1, name: "contentHeight", value: .doubleValue(5112.0)),
      .correctScrollOffset(id: 1, delta: -12.0),
    ])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(scroll.contentOffset.y, 1140.0)

    let unknown = buildBatchBuffer(commands: [.correctScrollOffset(id: 99, delta: 1)])
    unknown.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .unknownNodeId) }
    let notScroll = buildBatchBuffer(commands: [.correctScrollOffset(id: 2, delta: 1)])
    notScroll.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .unsupportedViewType) }
    let nonFinite = buildBatchBuffer(commands: [.correctScrollOffset(id: 1, delta: .nan)])
    nonFinite.withUnsafeBytes { XCTAssertNotEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(scroll.contentOffset.y, 1140.0)
    host.reset()
  }

  // During status-bar scroll-to-top UIKit owns the offset: the content change
  // applies, the offset shift does not, so the animation still ends at the top.
  @MainActor
  func testCorrectScrollOffsetLeavesStatusBarScrollToTopOffsetToUIKit() throws {
    let (host, scroll) = try XCTUnwrap(makeCorrectionScroll())
    XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
    let batch = buildBatchBuffer(commands: [.correctScrollOffset(id: 1, delta: 112.0)])
    batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(scroll.contentOffset.y, 1000.0)
    scroll.scrollViewDidScrollToTop(scroll)
    host.reset()
  }

  @MainActor
  func testKeyboardRangeRemainsReachableInsideFullyPreparedLazyContent() throws {
    let scroll = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 200))
    scroll.updateContentSize(width: 100, height: 320)
    scroll.preparedScrollMax = 120
    let request = NativelyEnsureVisibleRequest(
      descendantRect: CGRect(x: 0, y: 280, width: 100, height: 40),
      scrollPadding: NativelyInsets(left: 20, top: 20, right: 20, bottom: 20),
      viewportInsets: NativelyInsets(left: 0, top: 0, right: 0, bottom: 80),
      animated: false, durationMicros: 0, curveId: 0)
    scroll.ensureVisible(request)
    XCTAssertEqual(scroll.contentOffset.y, 220, accuracy: 0.001)
    XCTAssertEqual(scroll.keyboardExtraEndRange, 100, accuracy: 0.001)
    scroll.setContentOffset(.zero, animated: false)
    scroll.scrollViewDidScroll(scroll)
    XCTAssertEqual(scroll.keyboardExtraEndRange, 100, accuracy: 0.001)
    // Simulate the native delegate samples independently from reveal. Genuine
    // input is exercised by the external public-demo sequence.
    scroll.setContentOffset(CGPoint(x: 0, y: 220), animated: false)
    scroll.scrollViewDidScroll(scroll)
    XCTAssertEqual(scroll.contentOffset.y, 220, accuracy: 0.001)
    scroll.clearKeyboardRangeWhenHidden()
    XCTAssertEqual(scroll.keyboardExtraEndRange, 0, accuracy: 0.001)
    XCTAssertEqual(scroll.contentSize.height, 320, accuracy: 0.001)
    XCTAssertLessThanOrEqual(scroll.contentOffset.y, 120)

    // A partially prepared tail must retain its original gate.
    scroll.preparedScrollMax = 80
    scroll.ensureVisible(request)
    scroll.setContentOffset(CGPoint(x: 0, y: 220), animated: false)
    scroll.scrollViewDidScroll(scroll)
    XCTAssertEqual(scroll.contentOffset.y, 80, accuracy: 0.001)
  }

  @MainActor
  func testEnsureVisibleUsesRealUIKitOffsetAndTemporaryRange() async {
    let host = NativelyIosHost()
    host.rootView = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 200))
    let setup = buildBatchBuffer(commands: [
      .createNode(id: 6100, viewType: "UIScrollView"),
      .setFrame(id: 6100, x: 0, y: 0, width: 100, height: 200),
      .setProperty(id: 6100, name: "contentWidth", value: .doubleValue(100)),
      .setProperty(id: 6100, name: "contentHeight", value: .doubleValue(320)),
      .setProperty(id: 6100, name: "keyboardDismissBehavior", value: .intValue(1)),
      .scrollTo(id: 6100, offset: 100, animated: false, durationMicros: 0, curveId: 0),
    ])
    setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    guard let scrollView = host.registry[6100] as? NativelyScrollView else {
      return XCTFail("Expected real NativelyScrollView")
    }
    XCTAssertEqual(scrollView.keyboardDismissMode, .onDrag)

    let interactive = buildBatchBuffer(commands: [
      .setProperty(id: 6100, name: "keyboardDismissBehavior", value: .intValue(2)),
    ])
    interactive.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertTrue(host.registry[6100] === scrollView)
    XCTAssertEqual(scrollView.keyboardDismissMode, .interactive)
    XCTAssertEqual(natively_ios_scroll_keyboard_dismissal_version(), 1)

    let visible = buildBatchBuffer(commands: [
      .ensureVisible(
        id: 6100,
        descendantX: 0, descendantY: 120,
        descendantWidth: 100, descendantHeight: 40,
        paddingLeft: 20, paddingTop: 20, paddingRight: 20, paddingBottom: 20,
        viewportInsetLeft: 0, viewportInsetTop: 0,
        viewportInsetRight: 0, viewportInsetBottom: 80,
        animated: false, durationMicros: 0, curveId: 0
      ),
    ])
    visible.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(scrollView.contentOffset.y, 100, accuracy: 0.001)
    XCTAssertEqual(scrollView.keyboardExtraEndRange, 0, accuracy: 0.001)

    let obscured = buildBatchBuffer(commands: [
      .ensureVisible(
        id: 6100,
        descendantX: 0, descendantY: 280,
        descendantWidth: 100, descendantHeight: 40,
        paddingLeft: 20, paddingTop: 20, paddingRight: 20, paddingBottom: 20,
        viewportInsetLeft: 0, viewportInsetTop: 0,
        viewportInsetRight: 0, viewportInsetBottom: 80,
        animated: false, durationMicros: 0, curveId: 0
      ),
    ])
    obscured.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
    XCTAssertEqual(scrollView.contentOffset.y, 220, accuracy: 0.001)
    XCTAssertEqual(scrollView.keyboardExtraEndRange, 100, accuracy: 0.001)

    scrollView.beginKeyboardRangeCleanup(durationMicros: 100_000, curveId: 4)

    // Cleanup must not collapse the temporary range synchronously. That would
    // produce the visible jump seen when Done dismisses the keyboard on the
    // final field. The offset and range remain intact at animation start.
    XCTAssertEqual(scrollView.contentOffset.y, 220, accuracy: 0.001)
    XCTAssertEqual(scrollView.keyboardExtraEndRange, 100, accuracy: 0.001)

    try? await Task.sleep(nanoseconds: 200_000_000)
    XCTAssertEqual(scrollView.contentOffset.y, 120, accuracy: 0.5)
    XCTAssertEqual(scrollView.keyboardExtraEndRange, 0, accuracy: 0.001)
  }

  @available(iOS 16.0, *)
  @MainActor
  func testSystemTextInteractionPreservesLogicalFocusAndNativeSelection() {
    guard let windowScene = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .first else {
      return XCTFail("UIKit text-interaction test requires a window scene")
    }

    let previousKeyWindow = windowScene.windows.first(where: \.isKeyWindow)
    let window = UIWindow(windowScene: windowScene)
    let presenter = UIViewController()
    window.rootViewController = presenter
    window.makeKeyAndVisible()
    defer {
      window.isHidden = true
      previousKeyWindow?.makeKeyAndVisible()
    }

    let host = NativelyIosHost()
    host.rootView = presenter.view
    host.eventDispatcher = textInputEventDispatcher
    let createBatch = buildBatchBuffer(commands: [
      .createNode(id: 5201, viewType: "UITextField"),
      .createNode(id: 5202, viewType: "NativelyTextView"),
      .setProperty(id: 5201, name: "text", value: .stringValue("native selection")),
      .setProperty(id: 5202, name: "text", value: .stringValue("multiline selection")),
      .registerEvent(id: 5201, eventType: "focusChange"),
      .registerEvent(id: 5202, eventType: "focusChange"),
    ])
    createBatch.withUnsafeBytes { raw in
      XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
    }

    guard let field = host.registry[5201] as? NativelyTextField,
          let textView = host.registry[5202] as? NativelyTextView else {
      return XCTFail("Expected both UIKit editor types")
    }
    presenter.view.addSubview(field)
    presenter.view.addSubview(textView)
    let animator = ImmediateEditMenuAnimator()

    func setFieldSelection(_ start: Int, _ end: Int) {
      let startPosition = field.position(from: field.beginningOfDocument, offset: start)!
      let endPosition = field.position(from: field.beginningOfDocument, offset: end)!
      field.selectedTextRange = field.textRange(from: startPosition, to: endPosition)
    }

    let fieldSystemController = UIViewController()
    fieldSystemController.modalPresentationStyle = .overFullScreen
    setFieldSelection(0, 6)
    field.textField(field, willDismissEditMenuWith: animator)
    // Physical iOS can present the system controller after willDismissEditMenu
    // but before didEndEditing. Preserve that ordering in the regression test.
    presenter.present(fieldSystemController, animated: false)
    sTextInputEventTypes = []
    field.textFieldDidEndEditing(field)
    XCTAssertTrue(
      sTextInputEventTypes.isEmpty,
      "Temporary UIKit ownership must not emit Dart focus loss"
    )
    setFieldSelection(16, 16)
    field.textFieldDidBeginEditing(field)
    XCTAssertEqual(field.currentSelectionOffsets().0, 0)
    XCTAssertEqual(field.currentSelectionOffsets().1, 6)
    XCTAssertTrue(
      sTextInputEventTypes.isEmpty,
      "Returning from UIKit must not emit a duplicate focus gain"
    )

    fieldSystemController.dismiss(animated: false)
    sTextInputEventTypes = []
    field.textFieldDidEndEditing(field)
    XCTAssertEqual(
      sTextInputEventTypes,
      ["focusChange"],
      "A genuine blur must still reach Dart"
    )
    XCTAssertEqual(sTextInputPayload, Data([0]))

    let textViewSystemController = UIViewController()
    textViewSystemController.modalPresentationStyle = .overFullScreen
    textView.selectedRange = NSRange(location: 0, length: 9)
    textView.textView(textView, willDismissEditMenuWith: animator)
    presenter.present(textViewSystemController, animated: false)
    sTextInputEventTypes = []
    textView.textViewDidEndEditing(textView)
    XCTAssertTrue(
      sTextInputEventTypes.isEmpty,
      "Temporary UITextView ownership must not emit Dart focus loss"
    )
    textView.selectedRange = NSRange(location: 19, length: 0)
    textView.textViewDidBeginEditing(textView)
    XCTAssertEqual(textView.selectedRange, NSRange(location: 0, length: 9))
    XCTAssertTrue(
      sTextInputEventTypes.isEmpty,
      "UITextView resume must not emit a duplicate focus gain"
    )

    textViewSystemController.dismiss(animated: false)
    sTextInputEventTypes = []
    textView.textViewDidEndEditing(textView)
    XCTAssertEqual(
      sTextInputEventTypes,
      ["focusChange"],
      "A genuine UITextView blur must still reach Dart"
    )
    XCTAssertEqual(sTextInputPayload, Data([0]))
  }

  @MainActor
  func testSearchCloseReportsNativeQueryOutcomeInScene() throws {
    let scene = try requireActiveScene()
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    defer { previousKey?.makeKeyAndVisible() }
    func spin(_ t: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }

    // UIKit's managed dismissal clears the query between willDismiss and
    // didDismiss without a public text callback (iOS 26.4/27.0 probe). Dart
    // must learn UIKit's actual outcome once, before activity reports closed.
    let managed: [String: NativelyValue] = ["searchEntry": .stringValue("field"), "text": .stringValue("kept")]
    let direct = managed.merging(["searchPlacement": .stringValue("appBar")]) { $1 }
    for (label, mapping) in [("managed", managed), ("direct", direct)] {
      let window = UIWindow(windowScene: scene)
      let page = UIViewController()
      page.view.backgroundColor = .systemBackground
      window.rootViewController = UINavigationController(rootViewController: page)
      window.makeKeyAndVisible()
      spin(0.6)

      let search = NativelyAppBarSearch()
      var events: [(String, [UInt8])] = []
      search.emit = { events.append(($0, $1)) }
      search.apply(mapping)
      search.attach(to: page)
      search.associationIsCurrent = { true }
      search.apply(mapping)
      search.attachResults(UIView())
      spin(0.6)

      search.setActive(true)
      let shown = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        (search.controller.isActive || search.controller.presentingViewController != nil) &&
          search.controller.transitionCoordinator == nil
      }, object: nil)
      wait(for: [shown], timeout: 5)
      XCTAssertEqual(search.controller.searchBar.text, "kept", label)
      events.removeAll()

      search.setActive(false)
      let hidden = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        !search.controller.isActive && search.controller.presentingViewController == nil &&
          search.controller.transitionCoordinator == nil && events.contains { $0.0 == "searchActivity" }
      }, object: nil)
      wait(for: [hidden], timeout: 5)

      let native = search.controller.searchBar.text ?? ""
      let edits = events.filter { $0.0 == "edit" }.map { bytes -> String in
        let count = Int(bytes.1[0]) | Int(bytes.1[1]) << 8 | Int(bytes.1[2]) << 16 | Int(bytes.1[3]) << 24
        return String(decoding: bytes.1[4..<(4 + count)], as: UTF8.self)
      }
      if native == "kept" {
        XCTAssertEqual(edits, [], "\(label): an unchanged query reports no edit")
      } else {
        XCTAssertEqual(edits, [native], "\(label): UIKit's actual query is reported once")
        let editIndex = events.firstIndex { $0.0 == "edit" }!
        let activityIndex = events.firstIndex { $0.0 == "searchActivity" }!
        XCTAssertLessThan(editIndex, activityIndex, "\(label): query outcome precedes closed activity")
      }
      XCTAssertEqual(search.properties["text"], .stringValue(native), "\(label): owner records UIKit's outcome")
      print("CLOSEOUTCOME os=\(UIDevice.current.systemVersion) \(label) native=\(native) edits=\(edits) events=\(events.map(\.0))")

      search.teardown()
      window.isHidden = true
      spin(0.3)
    }
  }

  @MainActor
  func testManagedSearchReopeningKeepsRetainedResultsOffsetAndInsetInScene() throws {
    try managedReopening(entry: "field")
    if #available(iOS 26.0, *) { try managedReopening(entry: "icon") }
  }

  @MainActor
  private func managedReopening(entry: String) throws {
    let scene = try requireActiveScene()
    let previousKey = scene.windows.first(where: \.isKeyWindow)
    defer { previousKey?.makeKeyAndVisible() }
    func spin(_ t: TimeInterval) { RunLoop.main.run(until: Date().addingTimeInterval(t)) }

    // Managed navigation-item search with a retained Dart results root whose
    // NativelyScrollView keeps ADR-0017's .never adjustment: Dart consumes the
    // local safe area, so UIKit must add no inset, and reopening must keep the
    // retained offset. Large-title collapse is compared with an independent
    // UIKit results controller holding an equivalent plain scroll view.
    func page(in window: UIWindow) -> (UIViewController, UINavigationController) {
      let page = UIViewController()
      page.title = "Chats"
      page.view.backgroundColor = .systemBackground
      page.navigationItem.largeTitleDisplayMode = .always
      let nav = UINavigationController(rootViewController: page)
      nav.navigationBar.prefersLargeTitles = true
      window.rootViewController = nav
      window.makeKeyAndVisible()
      spin(0.6)
      return (page, nav)
    }

    let window = UIWindow(windowScene: scene)
    let (owner, nav) = page(in: window)
    let search = NativelyAppBarSearch()
    // Icon uses the appBar placement: UIKit's integrated button with toolbar
    // integration disabled, the configuration in which UIKit collapses.
    var managed: [String: NativelyValue] = ["searchEntry": .stringValue(entry)]
    if entry == "icon" { managed["searchPlacement"] = .stringValue("appBar") }
    search.apply(managed)
    search.attach(to: owner)
    search.associationIsCurrent = { true }
    search.apply(managed)
    defer {
      search.teardown()
      window.isHidden = true
    }
    let root = UIView()
    let scroll = NativelyScrollView(frame: .zero)
    scroll.contentSize = CGSize(width: window.bounds.width, height: 8000)
    root.addSubview(scroll)
    search.attachResults(root)
    spin(0.6)

    func settle(_ active: Bool) {
      let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
        search.controller.isActive == active &&
          (search.results.viewIfLoaded?.window != nil) == active &&
          search.controller.transitionCoordinator == nil
      }, object: nil)
      wait(for: [done], timeout: 5)
    }

    var nativelyCollapse: CGFloat = 0
    for cycle in 0..<3 {
      search.setActive(true)
      settle(true)
      spin(0.3)
      scroll.frame = search.results.view.bounds
      XCTAssertTrue(search.results.contentScrollView(for: .top) === scroll, "\(entry) cycle \(cycle): retained list designated")
      XCTAssertEqual(scroll.contentInset, .zero, "\(entry) cycle \(cycle): no native top inset")
      XCTAssertEqual(scroll.adjustedContentInset, .zero, "\(entry) cycle \(cycle): Dart owns the local inset")
      if cycle == 0 {
        let before = nav.navigationBar.frame.maxY
        scroll.setContentOffset(CGPoint(x: 0, y: 900), animated: false)
        spin(0.6)
        nativelyCollapse = before - nav.navigationBar.frame.maxY
      } else {
        XCTAssertEqual(scroll.contentOffset.y, 900, accuracy: 0.5, "\(entry) cycle \(cycle): retained offset")
      }
      search.setActive(false)
      settle(false)
    }

    // Independent UIKit reference: same navigation and placement, UIKit's own
    // results controller and an equivalent scroll view. `.never` matches
    // Natively's results ownership; `.automatic` records UIKit's default.
    func measureReference(_ adjustment: UIScrollView.ContentInsetAdjustmentBehavior) -> CGFloat {
      let referenceWindow = UIWindow(windowScene: scene)
      let (reference, referenceNav) = page(in: referenceWindow)
      defer { referenceWindow.isHidden = true }
      let results = UIViewController()
      results.view.backgroundColor = .systemBackground
      let plain = UIScrollView()
      plain.contentInsetAdjustmentBehavior = adjustment
      plain.contentSize = scroll.contentSize
      results.view.addSubview(plain)
      let controller = UISearchController(searchResultsController: results)
      controller.showsSearchResultsController = true
      controller.obscuresBackgroundDuringPresentation = false
      reference.navigationItem.searchController = controller
      reference.navigationItem.hidesSearchBarWhenScrolling = false
      if #available(iOS 26.0, *) {
        reference.navigationItem.preferredSearchBarPlacement = entry == "icon" ? .integratedButton : .stacked
        reference.navigationItem.searchBarPlacementAllowsToolbarIntegration = entry != "icon"
      } else if #available(iOS 16.0, *) { reference.navigationItem.preferredSearchBarPlacement = .stacked }
      reference.definesPresentationContext = true
      spin(0.6)
      controller.isActive = true
      spin(1.0)
      plain.frame = results.view.bounds
      let before = referenceNav.navigationBar.frame.maxY
      plain.setContentOffset(CGPoint(x: 0, y: 900), animated: false)
      spin(0.6)
      let collapse = before - referenceNav.navigationBar.frame.maxY
      controller.isActive = false
      spin(0.6)
      return collapse
    }
    let referenceCollapse = measureReference(.never)
    let automaticCollapse = measureReference(.automatic)
    XCTAssertEqual(nativelyCollapse > 1, referenceCollapse > 1,
                   "\(entry) large-title collapse: Natively \(nativelyCollapse) vs UIKit \(referenceCollapse)")
    print("MANAGEDREOPEN os=\(UIDevice.current.systemVersion) \(entry) collapse natively=\(nativelyCollapse) uikit-never=\(referenceCollapse) uikit-automatic=\(automaticCollapse)")
  }
}

@MainActor
final class IndexedStackHostTests: XCTestCase {
  func testRetainedViewsAndKeyboard() throws {
    let host = NativelyIosHost.shared

    func wait(_ label: String, _ condition: () -> Bool) throws {
      let deadline = Date().addingTimeInterval(12)
      while !condition(), Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
      }
      guard condition() else {
        XCTFail(label)
        throw NSError(domain: label, code: 1)
      }
    }

    func visible(_ view: UIView) -> Bool {
      guard view.window != nil else { return false }
      return sequence(first: view, next: { $0.superview }).allSatisfy { !$0.isHidden }
    }

    func editor(_ label: String) -> NativelyTextField? {
      host.registry.values.compactMap { $0 as? NativelyTextField }.first {
        $0.placeholder == label || $0.attributedPlaceholder?.string == label
      }
    }

    func button(_ title: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first {
        $0.currentTitle == title || $0.configuration?.title == title
      }
    }

    func activate(_ title: String, verifyHit: Bool = true) throws {
      let button = try XCTUnwrap(button(title), title)
      XCTAssertTrue(visible(button), title)
      if verifyHit {
        let window = try XCTUnwrap(button.window)
        let point = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: window)
        let hit = try XCTUnwrap(window.hitTest(point, with: nil), title)
        XCTAssertTrue(hit === button || hit.isDescendant(of: button), title)
      }
      button.sendActions(for: .touchUpInside)
    }

    func range(_ field: UITextField) -> [Int] {
      guard let selection = field.selectedTextRange else { return [] }
      return [field.offset(from: field.beginningOfDocument, to: selection.start),
              field.offset(from: field.beginningOfDocument, to: selection.end)]
    }

    try wait("Dart content mounted") {
      guard let field = editor("A draft"), let action = button("A taps: 0") else { return false }
      return visible(field) && visible(action)
    }
    let alpha = try XCTUnwrap(editor("A draft"))
    let beta = try XCTUnwrap(editor("B draft"))
    let outside = try XCTUnwrap(editor("Outside draft"))
    let initialAlphaButton = try XCTUnwrap(button("A taps: 0"))
    let scroll = try XCTUnwrap(sequence(first: alpha.superview, next: { $0?.superview })
      .compactMap { $0 as? NativelyScrollView }.first)
    let alphaID = try XCTUnwrap(host.registry.first { $0.value === alpha }?.key)
    let scrollID = try XCTUnwrap(host.registry.first { $0.value === scroll }?.key)
    XCTAssertFalse(visible(beta))

    try activate("A taps: 0")
    try wait("A State updated") { button("A taps: 1") === initialAlphaButton }
    XCTAssertTrue(alpha.becomeFirstResponder())
    try wait("A software keyboard open") { alpha.isFirstResponder && host.sampleEnvironment().viewInsetsBottom > 0 }
    alpha.insertText("retained draft")
    let lo = try XCTUnwrap(alpha.position(from: alpha.beginningOfDocument, offset: 2))
    let hi = try XCTUnwrap(alpha.position(from: alpha.beginningOfDocument, offset: 7))
    alpha.selectedTextRange = alpha.textRange(from: lo, to: hi)
    try activate("Scroll A")
    try wait("Nonzero scroll with software keyboard") { abs(scroll.contentOffset.y - 95) < 0.5 }
    let previousOffset = scroll.contentOffset.y
    let previousInset = host.sampleEnvironment().viewInsetsBottom
    XCTAssertEqual(range(alpha), [2, 7])

    try activate("Show B")
    try wait("A hidden, B visible and keyboard dismissed") {
      !visible(alpha) && visible(beta) && !alpha.isFirstResponder &&
        host.sampleEnvironment().viewInsetsBottom == 0
    }
    try activate("Request A focus")
    RunLoop.main.run(until: Date().addingTimeInterval(0.4))
    XCTAssertFalse(alpha.isFirstResponder)
    XCTAssertEqual(host.sampleEnvironment().viewInsetsBottom, 0)
    try activate("B taps: 0")
    try wait("Only B accepted the overlapping hit") { button("B taps: 1") != nil }
    XCTAssertTrue(button("A taps: 1") === initialAlphaButton)

    try activate("Show A")
    try wait("A visible again") { visible(alpha) && !visible(beta) }
    XCTAssertTrue(host.registry[alphaID] === alpha)
    XCTAssertTrue(host.registry[scrollID] === scroll)
    XCTAssertTrue(button("A taps: 1") === initialAlphaButton)
    XCTAssertEqual(alpha.text, "retained draft")
    XCTAssertEqual(range(alpha), [2, 7])
    XCTAssertEqual(scroll.contentOffset.y, previousOffset, accuracy: 0.5)
    XCTAssertFalse(alpha.isFirstResponder)
    XCTAssertEqual(host.sampleEnvironment().viewInsetsBottom, 0)
    print("INDEXED_IOS_RETAINED editor=\(alphaID) scroll=\(scrollID) offset=\(previousOffset) keyboardWas=\(previousInset) selection=\(range(alpha))")

    XCTAssertTrue(outside.becomeFirstResponder())
    try wait("Outside editor keyboard visible") { outside.isFirstResponder && host.sampleEnvironment().viewInsetsBottom > 0 }
    let outsideInset = host.sampleEnvironment().viewInsetsBottom
    try activate("Hide all")
    try wait("Both branches hidden") { !visible(alpha) && !visible(beta) }
    try activate("Under taps: 0")
    try wait("Empty IndexedStack passes hits to a sibling behind it") { button("Under taps: 1") != nil }
    XCTAssertTrue(outside.isFirstResponder)
    XCTAssertEqual(host.sampleEnvironment().viewInsetsBottom, outsideInset)
    print("INDEXED_IOS_OUTSIDE stillFocused=\(outside.isFirstResponder) inset=\(outsideInset)")
  }
}

@MainActor
final class SheetOptionsPublicRuntimeTests: XCTestCase {
  func testRoutedAndImperativeDefaultsOptionsAndResults() throws {
    let host = NativelyIosHost.shared
    func wait(_ label: String, _ condition: () -> Bool) throws {
      let deadline = Date().addingTimeInterval(15)
      while !condition(), Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
      }
      guard condition() else { XCTFail(label); throw NSError(domain: label, code: 1) }
    }
    func button(_ label: String) -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first {
        $0.currentTitle == label || $0.configuration?.title == label
      }
    }
    func descendants(_ view: UIView) -> [UIView] {
      [view] + view.subviews.flatMap(descendants)
    }
    func text(_ value: String) -> Bool {
      host.registry.values.flatMap(descendants).compactMap { $0 as? UILabel }.contains { $0.text == value || $0.attributedText?.string == value }
    }
    func activate(_ label: String) throws {
      let action = try XCTUnwrap(button(label), label)
      XCTAssertNotNil(action.window)
      action.sendActions(for: .touchUpInside)
    }
    try wait("fixture home") { button("Routed default")?.window != nil }
    var completions = 0
    for label in ["Routed default", "Imperative default", "Routed configured", "Imperative configured", "Custom detent"] {
      try activate(label)
      try wait("sheet content") { button("Return 42")?.window != nil }
      let owner = try XCTUnwrap(host.pageNavigators.values.first)
      let controller = try XCTUnwrap(owner.controller.presentedViewController)
      try wait("native presentation settled") { !controller.isBeingPresented && controller.transitionCoordinator == nil }
      let sheet = try XCTUnwrap(controller.sheetPresentationController)
      if #available(iOS 16.0, *) {
        if label.hasSuffix("default") {
          let stock = UINavigationController(rootViewController: UIViewController())
          stock.modalPresentationStyle = .pageSheet
          XCTAssertEqual(sheet.detents.map(\.identifier), stock.sheetPresentationController!.detents.map(\.identifier))
          XCTAssertEqual(sheet.prefersGrabberVisible, stock.sheetPresentationController!.prefersGrabberVisible)
          XCTAssertEqual(sheet.prefersScrollingExpandsWhenScrolledToEdge, stock.sheetPresentationController!.prefersScrollingExpandsWhenScrolledToEdge)
          XCTAssertEqual(sheet.prefersEdgeAttachedInCompactHeight, stock.sheetPresentationController!.prefersEdgeAttachedInCompactHeight)
        } else if label == "Custom detent" {
          XCTAssertEqual(sheet.detents.map(\.identifier), [.init("compact"), .large])
          XCTAssertEqual(sheet.selectedDetentIdentifier, .init("compact"))
          XCTAssertTrue(sheet.prefersGrabberVisible)
          XCTAssertLessThan(controller.view.bounds.height, controller.view.window!.bounds.height * 0.6)
        } else {
          XCTAssertEqual(sheet.detents.map(\.identifier), [.medium, .large])
          XCTAssertEqual(sheet.selectedDetentIdentifier, .large)
          XCTAssertTrue(sheet.prefersGrabberVisible)
          XCTAssertEqual(sheet.preferredCornerRadius, 24)
        }
      }
      let editor = try XCTUnwrap(host.registry.values.compactMap { $0 as? NativelyTextField }.first)
      let selected = sheet.selectedDetentIdentifier
      editor.text = "native retained"
      editor.sendActions(for: .editingChanged)
      let position = try XCTUnwrap(editor.position(from: editor.beginningOfDocument, offset: 4))
      editor.selectedTextRange = editor.textRange(from: position, to: position)
      try activate("Rebuild content")
      try wait("rebuild") { text("Sheet content rebuilds: 1") }
      XCTAssertTrue(host.registry.values.contains { $0 === editor })
      XCTAssertEqual(editor.text, "native retained")
      XCTAssertEqual(editor.offset(from: editor.beginningOfDocument, to: try XCTUnwrap(editor.selectedTextRange).start), 4)
      XCTAssertEqual(sheet.selectedDetentIdentifier, selected)
      try activate("Return 42")
      completions += 1
      try wait("typed result") { text("Completed: \(completions) result: 42") && owner.controller.presentedViewController == nil }
    }
    try activate("Ordinary page")
    try wait("page content committed") { button("Return 42")?.window != nil && text("Route active: true") }
    try activate("Return 42")
    try wait("page result") { text("Completed: 6 result: 42") }
  }
}

extension RunnerTests {
  @MainActor
  func testPageViewUIKitAccessibilityActions() throws {
    try XCTSkipUnless(
      ProcessInfo.processInfo.environment["NATIVELY_PAGE_VIEW_ACCEPTANCE"] == "1",
      "Requires page_view_acceptance_main.dart as the Runner entry point."
    )
    let host = NativelyIosHost.shared

    func waitFor(_ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(8)
      while Date() < deadline && !condition() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
    }

    func openButton() -> UIButton? {
      host.registry.values.compactMap { $0 as? UIButton }.first {
        $0.window != nil &&
          ($0.accessibilityLabel == "Open pager" || $0.currentTitle == "Open pager")
      }
    }

    func pager() -> NativelyScrollView? {
      host.registry.values.compactMap { $0 as? NativelyScrollView }.first {
        $0.window != nil && $0.isPagingEnabled && $0.bounds.width > 0
      }
    }

    func hasLabel(_ text: String) -> Bool {
      host.registry.values.contains {
        $0.window != nil &&
          ($0.accessibilityLabel == text || ($0 as? UILabel)?.text == text)
      }
    }

    waitFor { openButton() != nil }
    try XCTUnwrap(openButton()).sendActions(for: .primaryActionTriggered)
    waitFor { pager() != nil }
    let scroll = try XCTUnwrap(pager())
    XCTAssertFalse(scroll.accessibilityScroll(.previous))
    XCTAssertTrue(scroll.accessibilityScroll(.next))
    waitFor { hasLabel("Page 1.000") && hasLabel("Changes 1") }
    XCTAssertEqual(scroll.contentOffset.x, scroll.bounds.width, accuracy: 0.5)
    XCTAssertTrue(hasLabel("Changes 1"))

    XCTAssertTrue(scroll.accessibilityScroll(.right))
    waitFor { hasLabel("Page 0.000") && hasLabel("Changes 1,0") }
    XCTAssertEqual(scroll.contentOffset.x, 0, accuracy: 0.5)
    XCTAssertTrue(hasLabel("Changes 1,0"))
    XCTAssertTrue(pager() === scroll)
  }
}

@MainActor
private final class HeldEditorPop: NSObject, UINavigationControllerDelegate, UIViewControllerAnimatedTransitioning {
  private let delegate: UINavigationControllerDelegate
  private(set) var context: UIViewControllerContextTransitioning?

  init(_ delegate: UINavigationControllerDelegate) {
    self.delegate = delegate
  }

  func navigationController(_ navigationController: UINavigationController,
                            willShow viewController: UIViewController, animated: Bool) {
    delegate.navigationController?(navigationController, willShow: viewController, animated: animated)
    navigationController.delegate = self
  }

  func navigationController(_ navigationController: UINavigationController,
                            animationControllerFor operation: UINavigationController.Operation,
                            from fromVC: UIViewController, to toVC: UIViewController)
    -> UIViewControllerAnimatedTransitioning? {
    operation == .pop ? self : nil
  }

  func transitionDuration(using transitionContext: UIViewControllerContextTransitioning?) -> TimeInterval {
    UINavigationController.hideShowBarDuration
  }

  func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
    if let destination = transitionContext.view(forKey: .to) {
      transitionContext.containerView.insertSubview(destination, at: 0)
    }
    context = transitionContext
  }

  func finish() {
    let transition = context
    context = nil
    transition?.completeTransition(true)
  }
}

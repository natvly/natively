import Flutter
import UIKit
import XCTest
@testable import Runner

private var sFlexEventNodeId: UInt64 = 0
private var sFlexEventType: String = ""
private var sFlexEventCount: Int = 0
private var sTextInputNodeId: UInt64 = 0
private var sTextInputEventType: String = ""
private var sTextInputPayload = Data()
private var sTextInputEventTypes: [String] = []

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
  sFlexEventCount += 1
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

final class RunnerTests: XCTestCase {
  private weak var observedNavigation: UINavigationController?
  private var interactiveOutcomes: [Bool] = []

  func testSceneHasOneVisibleNativelyRootAndOneRuntimeOwner() throws {
    let appDelegate = try XCTUnwrap(UIApplication.shared.delegate as? AppDelegate)
    XCTAssertNotNil(appDelegate.engine, "The application delegate owns the single Dart engine")
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState != .unattached }
    XCTAssertFalse(scenes.isEmpty)
    for scene in scenes {
      let sceneDelegate = try XCTUnwrap(scene.delegate as? SceneDelegate)
      let window = try XCTUnwrap(sceneDelegate.window)
      let visible = scene.windows.filter { !$0.isHidden && $0.alpha > 0 }
      XCTAssertEqual(visible.count, 1, "Each connected scene must have one visible window")
      XCTAssertTrue(visible.first === window)
      XCTAssertTrue(scene.windows.first(where: \.isKeyWindow) === window)
      let root = try XCTUnwrap(window.rootViewController as? NativelyViewController)
      XCTAssertTrue(NativelyIosHost.shared.rootView === root.view)
      XCTAssertTrue(NativelyIosHost.shared.presentationController === root)
    }
  }
  @objc private func observeInteractivePop(_ recognizer: UIGestureRecognizer) {
    print("NATIVELY_GESTURE state=\(recognizer.state.rawValue)")
    guard recognizer.state == .began else { return }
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
      let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
      XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 30), .completed, label)
    }
    waitUntil("Initial route committed") {
      button("Push details")?.window != nil &&
        navigation(host.rootView?.window?.rootViewController)?.viewControllers.count == 1
    }
    guard let home = button("Push details"),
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
    waitUntil("Public push presents a second native page") {
      button("Pop details")?.window != nil && nav.viewControllers.count == 2 &&
        nav.transitionCoordinator == nil
    }
    guard let detail = button("Pop details") else { return XCTFail("Missing detail") }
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
    detail.sendActions(for: .touchUpInside)
    waitUntil("Typed result delivered and detail released") {
      button("Push again (done)") === home && nav.viewControllers.count == 1 &&
        nav.transitionCoordinator == nil &&
        !host.registry.values.contains { $0 === detail }
    }
    XCTAssertTrue(nav.viewControllers.first === initialController)
    XCTAssertNotNil(home.window)
    XCTAssertNil(detail.window)

    // Exercise native-origin settlement through the same public push future.
    // UIKit owns this transition; this is not evidence of gesture cancellation.
    home.sendActions(for: .touchUpInside)
    waitUntil("Second public push completes") {
      button("Pop details")?.window != nil && nav.viewControllers.count == 2 &&
        nav.transitionCoordinator == nil
    }
    guard let nativeDetail = button("Pop details") else { return XCTFail("Missing second detail") }
    XCTAssertNotNil(nav.popViewController(animated: true))
    waitUntil("Native pop returns null and releases exactly the detail") {
      button("Push details") === home && nav.viewControllers.count == 1 &&
        nav.transitionCoordinator == nil &&
        !host.registry.values.contains { $0 === nativeDetail }
    }
    XCTAssertTrue(nav.viewControllers.first === initialController)
    XCTAssertNotNil(home.window)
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
          let label = host.registry[1] as? UILabel,
          let button = host.registry[2] as? UIButton,
          let dispatcher = host.eventDispatcher,
          let presenter = originalRoot.window?.rootViewController else {
      return XCTFail("Requires the actual running Counter Dart session")
    }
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
      XCTAssertEqual(button.frame.size, CGSize(width: 200, height: 50))
      // Independent geometry derived from the Counter fixture's declared layout.
      let expectedTop = (destination.view.bounds.height - (55 + label.frame.height + 10 + 50)) / 2 + 55
      XCTAssertEqual(label.frame.minY, expectedTop, accuracy: 1)
      XCTAssertEqual(button.frame.midX, destination.view.bounds.midX, accuracy: 1)
      XCTAssertTrue(host.registry[1] === label)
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

    // The current Counter is:
    // Center -> Padding(top: 55, left/right: 16)
    // -> Column(mainAxisSize: .min, spacing: 10)
    // -> Text + SizedBox(200 x 50, Button).
    //
    // Validate the layout semantics rather than stale Phase 4 fixed frames.

    XCTAssertGreaterThan(label.frame.width, 0)
    XCTAssertGreaterThan(label.frame.height, 0)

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
      label.frame.midX,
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
      button.frame.minY - label.frame.maxY,
      10,
      accuracy: 1.0
    )

    // Center centres the Padding box. The asymmetric top padding then
    // offsets the visible Column content inside that box.
    let topPadding: CGFloat = 55
    let spacing: CGFloat = 10

    let paddedSubtreeHeight =
      topPadding
      + label.frame.height
      + spacing
      + button.frame.height

    let expectedLabelTop =
      (root.bounds.height - paddedSubtreeHeight) / 2
      + topPadding

    XCTAssertEqual(
      label.frame.minY,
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

    XCTAssertTrue(host.registry[1] === label)
    XCTAssertTrue(host.registry[2] === button)
    XCTAssertTrue(host.registry[0] === root)

    XCTAssertEqual(phase4MaterializedCount, 1)
    XCTAssertEqual(host.registry.count, 3)

    // Independent wire vector:
    // UNREGISTER_EVENT(2, "onPressed").
    let unregister = Data([
      0x4e, 0x41, 0x54, 0x56,
      3, 0, 0, 0,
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
    let host = NativelyIosHost.shared
    host.reset()
    let platformRoot = UIView(frame: CGRect(x: 0, y: 0, width: 300, height: 400))
    host.rootView = platformRoot

    // Binary wire batch produced by Dart Flex layout kernel:
    // Column(children: [Text, Row(children: [Text, Expanded]), Flexible, Button])
    let initialBatch = Data([
      0x4e, 0x41, 0x54, 0x56, 0x03, 0x00, 0x00, 0x00, 0x1c, 0x00, 0x00, 0x00, 0x06, 0x03, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x00, 0x55, 0x49, 0x56, 0x69, 0x65, 0x77, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x55, 0x49, 0x42, 0x75, 0x74, 0x74, 0x6f, 0x6e, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x79, 0x40, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x54, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x6f, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x76, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x48, 0x65, 0x61, 0x64, 0x69, 0x6e, 0x67, 0x3a, 0x20, 0x30, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x08, 0x00, 0x50, 0x72, 0x65, 0x66, 0x69, 0x78, 0x3a, 0x20, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x69, 0x7a, 0x65, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x2c, 0x40, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x53, 0x74, 0x79, 0x6c, 0x65, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a, 0x00, 0x66, 0x6f, 0x6e, 0x74, 0x57, 0x65, 0x69, 0x67, 0x68, 0x74, 0x02, 0x90, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x11, 0x00, 0x44, 0x79, 0x6e, 0x61, 0x6d, 0x69, 0x63, 0x20, 0x64, 0x65, 0x74, 0x61, 0x69, 0x6c, 0x73, 0x20, 0x30, 0x07, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05, 0x00, 0x74, 0x69, 0x74, 0x6c, 0x65, 0x04, 0x06, 0x00, 0x41, 0x63, 0x74, 0x69, 0x6f, 0x6e, 0x08, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x6f, 0x6e, 0x50, 0x72, 0x65, 0x73, 0x73, 0x65, 0x64, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00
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
      0x4e, 0x41, 0x54, 0x56, 0x03, 0x00, 0x00, 0x00, 0x05, 0x00, 0x00, 0x00, 0xba, 0x00, 0x00, 0x00, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3e, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x6f, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x32, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x48, 0x65, 0x61, 0x64, 0x69, 0x6e, 0x67, 0x3a, 0x20, 0x31, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x11, 0x00, 0x44, 0x79, 0x6e, 0x61, 0x6d, 0x69, 0x63, 0x20, 0x64, 0x65, 0x74, 0x61, 0x69, 0x6c, 0x73, 0x20, 0x31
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
    let host = NativelyIosHost.shared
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
      0x4e, 0x41, 0x54, 0x56, 0x03, 0x00, 0x00, 0x00, 0x0f, 0x00, 0x00, 0x00, 0x93, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x00, 0x55, 0x49, 0x56, 0x69, 0x65, 0x77, 0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x07, 0x00, 0x55, 0x49, 0x4c, 0x61, 0x62, 0x65, 0x6c, 0x01, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x08, 0x00, 0x55, 0x49, 0x42, 0x75, 0x74, 0x74, 0x6f, 0x6e, 0x06, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0xc0, 0x72, 0x40, 0x06, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x69, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x06, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x49, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x54, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, 0x40, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x20, 0x67, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, 0x6d, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0d, 0x00, 0x42, 0x61, 0x63, 0x6b, 0x67, 0x72, 0x6f, 0x75, 0x6e, 0x64, 0x3a, 0x20, 0x30, 0x07, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0a, 0x00, 0x4f, 0x76, 0x65, 0x72, 0x6c, 0x61, 0x79, 0x3a, 0x20, 0x30, 0x07, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05, 0x00, 0x74, 0x69, 0x74, 0x6c, 0x65, 0x04, 0x06, 0x00, 0x41, 0x63, 0x74, 0x69, 0x6f, 0x6e, 0x08, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x09, 0x00, 0x6f, 0x6e, 0x50, 0x72, 0x65, 0x73, 0x73, 0x65, 0x64, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00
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
      0x4e, 0x41, 0x54, 0x56, 0x03, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x48, 0x00, 0x00, 0x00, 0x06, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xa0, 0x64, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x6b, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x59, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46, 0x40, 0x07, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00, 0x74, 0x65, 0x78, 0x74, 0x04, 0x0d, 0x00, 0x42, 0x61, 0x63, 0x6b, 0x67, 0x72, 0x6f, 0x75, 0x6e, 0x64, 0x3a, 0x20, 0x31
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
    let host = NativelyIosHost.shared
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
    var buffer = [UInt8](repeating: 0, count: 176)
    let res = buffer.withUnsafeMutableBufferPointer { ptr in
      natively_ios_get_environment(ptr.baseAddress!, 176)
    }
    XCTAssertEqual(res, 0)
    let magic = buffer.withUnsafeBytes { $0.load(as: UInt32.self) }
    XCTAssertEqual(UInt32(littleEndian: magic), 0x4554414E) // 'NATE'
    let version = buffer.withUnsafeBytes { $0.load(fromByteOffset: 4, as: UInt32.self) }
    XCTAssertEqual(UInt32(littleEndian: version), 2)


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
      NativelyTextStyleResolver.resolveColor(0xFF506070)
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

  private func buildBatchBuffer(commands: [NativelyCommand]) -> Data {
    var payload = Data()
    for cmd in commands {
      switch cmd {
      case .navigation:
        fatalError("This legacy fixture encoder does not encode navigation; runtime tests use Dart wire encoding")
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
    NativelyIosHost.shared.reset()
    let host = NativelyIosHost.shared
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
  func testEnsureVisibleUsesRealUIKitOffsetAndTemporaryRange() async {
    NativelyIosHost.shared.reset()
    let host = NativelyIosHost.shared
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
    XCTAssertEqual(scrollView.keyboardDismissMode, .interactive)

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
}

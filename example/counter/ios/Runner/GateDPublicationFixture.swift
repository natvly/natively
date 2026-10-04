import UIKit

// App-hosted acceptance fixture. It uses the production NativelyIosHost, but
// deliberately never starts Dart or enables the external publication ABI.
private weak var activeGateDFixture: GateDPublicationFixture?

private func gateDFixtureEvent(
  nodeId: UInt64,
  eventType: UnsafePointer<CChar>?,
  payload: UnsafePointer<UInt8>?,
  payloadLength: UInt64
) {
  activeGateDFixture?.receiveEvent(
    nodeId: nodeId,
    name: eventType.map(String.init(cString:)) ?? "",
    data: payload.map { Data(bytes: $0, count: Int(payloadLength)) } ?? Data()
  )
}

final class GateDLaunchController: UIViewController {
  var onDidAppear: (() -> Void)?
  private(set) var hasAppeared = false

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    hasAppeared = true
    onDidAppear?()
    onDidAppear = nil
  }
}

final class GateDPublicationFixture: NSObject, UIScrollViewDelegate {
  private enum Mode: String {
    case button
    case recognizer
    case drag
    case deceleration
    case back
  }

  private let controller: UIViewController
  private let host = NativelyIosHost()
  private let mode: Mode
  private let status = UILabel()
  private var identity: NativelyPublicationIdentity!
  private var candidateMutations: [NativelyCommand] = []
  private var generation: UInt64 = 0
  private var opened = false
  private var drawable = false
  private var published = false
  private var candidateRetained = false
  private var navigationBegan = false
  private var navigationAcknowledged = false
  private var oldActionCount = 0
  private var siblingActionCount = 0
  private var candidateActionCount = 0
  private var nativeTerminal = "none"
  private var eventOrder: [String] = []
  private var backOwner: NativelyPageNavigation?
  private var backPreparing: NativelyNavigationIdentity?
  private var backPresentation: UInt64 = 0
  private var backMetrics: UInt64 = 0
  private var backSettlements = 0
  private var backOutcome = "none"
  private var backRejected = false
  private var backInteractiveAtPublish = false
  private var backOwnerRetainedAtPublish = false
  private weak var oldButton: UIButton?
  private weak var siblingButton: UIButton?
  private weak var candidateButton: UIButton?
  private weak var oldPan: UIPanGestureRecognizer?
  private weak var oldScroll: UIScrollView?
  private var retainedOldButton: UIButton?
  private var retainedOldPan: UIPanGestureRecognizer?
  private var retainedOldScroll: UIScrollView?

  init(controller: UIViewController) {
    self.controller = controller
    let argument = ProcessInfo.processInfo.arguments.first { $0.hasPrefix("--gate-d-mode=") }
    mode = Mode(rawValue: argument?.replacingOccurrences(of: "--gate-d-mode=", with: "") ?? "button") ?? .button
    super.init()
    UIApplication.shared.isIdleTimerDisabled = true
    activeGateDFixture = self
    install()
  }

  deinit {
    if activeGateDFixture === self { activeGateDFixture = nil }
    host.reset()
  }

  private func report(_ message: String) {
    let buttonTracking = retainedOldButton?.isTracking ?? false
    let panState = retainedOldPan?.state.rawValue ?? -1
    let dragging = retainedOldScroll?.isDragging ?? false
    let decelerating = retainedOldScroll?.isDecelerating ?? false
    let value = "GATE_D \(mode.rawValue) \(message) terminal=\(nativeTerminal) " +
      "tracking=\(buttonTracking) pan=\(panState) dragging=\(dragging) " +
      "decelerating=\(decelerating) old=\(oldActionCount) B=\(siblingActionCount) " +
      "candidate=\(candidateActionCount) published=\(published) " +
      "candidateRetained=\(candidateRetained) " +
      "order=\(eventOrder.joined(separator: ",")) " +
      "backRejected=\(backRejected) backInteractive=\(backInteractiveAtPublish) " +
      "backOwnerRetained=\(backOwnerRetainedAtPublish) " +
      "backPages=\(backOwner?.controller.viewControllers.count ?? -1) " +
      "backOutcome=\(backOutcome) backSettlements=\(backSettlements)"
    status.text = value
    status.accessibilityLabel = value
    print(value)
  }

  private func apply(_ commands: [NativelyCommand]) -> Bool {
    let bytes = GateDWireBuffer.encode(commands)
    return bytes.withUnsafeBytes { host.applyMutations(buffer: $0) == .ok }
  }

  private func install() {
    controller.view.backgroundColor = .white
    host.rootView = controller.view
    guard host.setPresentationController(controller) == .ok else {
      report("SETUP_FAILED presentation")
      return
    }
    host.eventDispatcher = gateDFixtureEvent

    let width = Double(controller.view.bounds.width)
    let height = Double(controller.view.bounds.height)
    let initial: [NativelyCommand] = [
      .createNode(id: 100, viewType: "UIView"),
      .createNode(id: 101, viewType: "UIView"),
      .createNode(id: 102, viewType: "UIButton"),
      .createNode(id: 110, viewType: "UIButton"),
      .createNode(id: 111, viewType: "UIView"),
      .createNode(id: 112, viewType: "UIScrollView"),
      .setFrame(id: 100, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 101, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 102, x: width - 155, y: 130, width: 130, height: 60),
      .setFrame(id: 110, x: 25, y: 225, width: 150, height: 70),
      .setFrame(id: 111, x: 25, y: 325, width: 180, height: 120),
      .setFrame(id: 112, x: 25, y: 480, width: width - 50, height: 220),
      .insertChild(parentId: 101, childId: 110, index: 0),
      .insertChild(parentId: 101, childId: 111, index: 1),
      .insertChild(parentId: 101, childId: 112, index: 2),
      .insertChild(parentId: 100, childId: 101, index: 0),
      .insertChild(parentId: 100, childId: 102, index: 1),
      .registerEvent(id: 110, eventType: "onPressed"),
      .registerEvent(id: 102, eventType: "onPressed"),
    ]
    guard apply(initial), host.mountContentRoot(100) == .ok,
          let button = host.registry[110] as? UIButton,
          let sibling = host.registry[102] as? UIButton,
          let panView = host.registry[111],
          let scroll = host.registry[112] as? UIScrollView else {
      report("SETUP_FAILED initial")
      return
    }

    oldButton = button
    retainedOldButton = button
    siblingButton = sibling
    oldScroll = scroll
    button.setTitle("Old A touch", for: .normal)
    button.accessibilityIdentifier = "gate-d-old-button"
    button.addTarget(self, action: #selector(oldTouchDown), for: .touchDown)
    button.addTarget(self, action: #selector(oldTouchCancelled), for: .touchCancel)
    button.addTarget(self, action: #selector(oldTouchUp), for: [.touchUpInside, .touchUpOutside])
    sibling.setTitle("Live B action", for: .normal)
    sibling.accessibilityIdentifier = "gate-d-b-button"
    panView.backgroundColor = .systemMint
    panView.accessibilityLabel = "Old A pan target"
    panView.accessibilityIdentifier = "gate-d-pan-target"
    let pan = UIPanGestureRecognizer(target: self, action: #selector(oldPanChanged(_:)))
    panView.addGestureRecognizer(pan)
    oldPan = pan
    retainedOldPan = pan
    scroll.backgroundColor = .systemYellow
    scroll.contentSize = CGSize(width: scroll.bounds.width, height: 2000)
    scroll.delegate = self
    retainedOldScroll = scroll
    scroll.accessibilityIdentifier = "gate-d-scroll"

    status.frame = CGRect(x: 12, y: 55, width: controller.view.bounds.width - 24, height: 54)
    status.numberOfLines = 2
    status.font = .systemFont(ofSize: 14)
    status.accessibilityIdentifier = "gate-d-status"
    controller.view.addSubview(status)
    if mode == .back {
      if let launch = controller as? GateDLaunchController, !launch.hasAppeared {
        launch.onDidAppear = { [weak self] in self?.installBackOwner() }
      } else {
        installBackOwner()
      }
    } else {
      report("READY")
    }
  }

  private func installBackOwner() {
    let width = Double(controller.view.bounds.width)
    let height = Double(controller.view.bounds.height)
    let roots: [NativelyCommand] = [
      .createNode(id: 113, viewType: "UIView"),
      .createNode(id: 114, viewType: "UIView"),
      .createNode(id: 115, viewType: "UIView"),
      .setFrame(id: 113, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 114, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 115, x: 0, y: 0, width: width, height: height),
      .insertChild(parentId: 101, childId: 113, index: 3),
    ]
    guard apply(roots), let container = host.registry[113] else {
      report("BACK_SETUP_FAILED roots")
      return
    }
    do {
      backOwner = try NativelyPageNavigation(
        host: host, container: container, epoch: host.navigationEpoch, navigator: 113
      )
      try prepareBackPage(root: 114, presentation: 11, transaction: 1, revision: 0)
      report("BACK_PREPARING")
    } catch {
      report("BACK_SETUP_FAILED owner=\(error)")
    }
  }

  private func prepareBackPage(
    root: UInt64, presentation: UInt64, transaction: UInt64, revision: UInt64
  ) throws {
    let id = NativelyNavigationIdentity(
      epoch: host.navigationEpoch, navigator: 113, transaction: transaction, revision: revision
    )
    let route = NativelyNavigationPresentation(
      lifetime: presentation, presentation: presentation, root: root, presenter: 0, kind: 0
    )
    backPreparing = id
    backPresentation = presentation
    backMetrics = 0
    try backOwner?.prepare(NativelyNavigationCommand(
      action: 1, identity: id,
      edits: [NativelyNavigationEdit(kind: 1, index: revision == 0 ? 0 : 1, incoming: route)]
    ))
  }

  @objc private func oldTouchDown() {
    guard mode == .button, let button = oldButton else { return }
    report("BUTTON_ACCEPTED tracking=\(button.isTracking)")
    beginPublication()
  }

  @objc private func oldTouchCancelled() {
    nativeTerminal = "button-cancelled"
    eventOrder.append("UIKit-cancel")
    report("BUTTON_NATIVE_CANCEL oldActions=\(oldActionCount)")
  }

  @objc private func oldTouchUp() {
    nativeTerminal = "button-ended"
    eventOrder.append("UIKit-end")
    report("BUTTON_NATIVE_END oldActions=\(oldActionCount)")
  }

  @objc private func oldPanChanged(_ recognizer: UIPanGestureRecognizer) {
    if mode == .recognizer && recognizer.state == .began {
      report("PAN_ACCEPTED state=began")
      beginPublication()
    } else if mode == .recognizer &&
                (recognizer.state == .cancelled || recognizer.state == .ended) {
      nativeTerminal = recognizer.state == .cancelled ? "pan-cancelled" : "pan-ended"
      report("PAN_NATIVE_TERMINAL state=\(recognizer.state.rawValue)")
    }
  }

  func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
    guard mode == .drag || mode == .deceleration else { return }
    report("SCROLL_ACCEPTED dragging=\(scrollView.isDragging) pan=\(scrollView.panGestureRecognizer.state.rawValue)")
    beginPublication()
  }

  func scrollViewWillEndDragging(
    _ scrollView: UIScrollView,
    withVelocity velocity: CGPoint,
    targetContentOffset: UnsafeMutablePointer<CGPoint>
  ) {
    guard mode == .deceleration else { return }
    report("SCROLL_RELEASE velocity=\(velocity.y)")
  }

  func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
    guard mode == .drag || mode == .deceleration else { return }
    nativeTerminal = decelerate ? "scroll-decelerating" : "scroll-drag-ended"
    report("SCROLL_DRAG_TERMINAL decelerate=\(decelerate)")
  }

  func scrollViewWillBeginDecelerating(_ scrollView: UIScrollView) {
    guard mode == .deceleration else { return }
    report("SCROLL_DECELERATING native=\(scrollView.isDecelerating)")
    attemptPublish()
  }

  func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
    guard mode == .deceleration else { return }
    nativeTerminal = "scroll-deceleration-ended"
    report("SCROLL_NATIVE_DECEL_END")
  }

  private func beginPublication() {
    guard !opened else { return }
    opened = true
    identity = NativelyPublicationIdentity(
      sessionEpoch: host.navigationEpoch,
      boundaryNodeId: 100,
      publicationId: 1,
      expectedPublishedGeneration: 0,
      candidateRootId: 104
    )
    let open = NativelyPublicationOpen(identity: identity, oldRootId: 101, scopeKind: 0)
    guard host.openPublication(open) == .ok else {
      report("OPEN_FAILED")
      return
    }

    let width = Double(controller.view.bounds.width)
    let height = Double(controller.view.bounds.height)
    candidateMutations = [
      .createNode(id: 104, viewType: "UIView"),
      .createNode(id: 105, viewType: "UIView"),
      .createNode(id: 106, viewType: "UIView"),
      .createNode(id: 108, viewType: "UIButton"),
      .setFrame(id: 104, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 105, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 106, x: 0, y: 0, width: width, height: height),
      .setFrame(id: 108, x: 25, y: 225, width: 180, height: 70),
      .insertChild(parentId: 104, childId: 105, index: 0),
      .insertChild(parentId: 106, childId: 108, index: 0),
      .registerEvent(id: 108, eventType: "onPressed"),
    ]
    guard host.stagePublication(stage(1, candidateMutations)) == .ok else {
      report("STAGE_FAILED candidate")
      return
    }
    candidateButton = host.registry[108] as? UIButton
    candidateButton?.setTitle("Candidate A action", for: .normal)
    candidateButton?.accessibilityIdentifier = "gate-d-candidate-button"
    let navIdentity = NativelyNavigationIdentity(
      epoch: host.navigationEpoch, navigator: 105, transaction: 1, revision: 0
    )
    let route = NativelyNavigationPresentation(
      lifetime: 1, presentation: 1, root: 106, presenter: 0, kind: 0
    )
    let prepare = NativelyNavigationCommand(
      action: 1, identity: navIdentity,
      edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)]
    )
    guard host.stagePublication(stage(2, [.navigation(prepare)])) == .ok else {
      report("STAGE_FAILED prepare")
      return
    }
    report("OPEN_STAGE_READY")
  }

  private func stage(_ revision: UInt64, _ mutations: [NativelyCommand],
                     requirements: [NativelyPublicationRequirement] = []) -> NativelyPublicationStage {
    NativelyPublicationStage(identity: identity, revision: revision,
                             requirements: requirements, mutations: mutations)
  }

  func receiveEvent(nodeId: UInt64, name: String, data: Data) {
    if mode == .back, name == "navigation", nodeId == 113, data.count > 2 {
      receiveBackEvent(data)
      return
    }
    if mode == .back, name == "__natively_runtime_frame__", backMetrics > 0 {
      completeBackPreparation()
      return
    }
    if name == "navigation", data.count > 55, data[2] == 2 {
      generation = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(data[47 + $1]) << ($1 * 8)
      }
      report("METRICS generation=\(generation)")
      return
    }
    if name == "__natively_runtime_frame__", generation > 0, !drawable {
      let navIdentity = NativelyNavigationIdentity(
        epoch: host.navigationEpoch, navigator: 105, transaction: 1, revision: 0
      )
      let ready = NativelyNavigationCommand(
        action: 2, identity: navIdentity, presentation: 1, generation: generation
      )
      guard host.stagePublication(stage(3, [.navigation(ready)])) == .ok else {
        report("STAGE_FAILED contentReady")
        return
      }
      let requirement = NativelyPublicationRequirement(
        navigatorNodeId: 105, presentationId: 1,
        contentRootId: 106, metricsGeneration: generation
      )
      guard host.stagePublication(stage(4, [], requirements: [requirement])) == .ok else {
        report("STAGE_FAILED drawable")
        return
      }
      drawable = host.isPublicationDrawable(identity, revision: 4)
      report("DRAWABLE=\(drawable)")
      if mode != .deceleration { attemptPublish() }
      return
    }
    if name == "publication", data.count > 2, data[2] == 2 {
      eventOrder.append("PUBLISHED")
      published = true
      let navIdentity = NativelyNavigationIdentity(
        epoch: host.navigationEpoch, navigator: 105, transaction: 1, revision: 0
      )
      navigationBegan = true
      guard apply([.navigation(NativelyNavigationCommand(
        action: 3, identity: navIdentity
      ))]) else {
        navigationBegan = false
        report("PUBLISHED_BEGIN_FAILED")
        return
      }
      report("PUBLISHED navigationBegan=\(navigationBegan) oldActions=\(oldActionCount)")
      return
    }
    if name == "navigation", data.count > 2, data[2] == 4,
       navigationBegan, !navigationAcknowledged {
      let navIdentity = NativelyNavigationIdentity(
        epoch: host.navigationEpoch, navigator: 105, transaction: 1, revision: 0
      )
      navigationAcknowledged = true
      guard apply([.navigation(NativelyNavigationCommand(
        action: 4, identity: navIdentity, outcome: 0, actualRevision: 1
      ))]) else {
        navigationAcknowledged = false
        report("NAV_ACK_FAILED")
        return
      }
      report("NAV_SETTLED acknowledged=\(navigationAcknowledged)")
      return
    }
    if name == "onPressed" {
      if nodeId == 110 {
        eventOrder.append("old-action")
        oldActionCount += 1
      }
      if nodeId == 102 { siblingActionCount += 1 }
      if nodeId == 108 { candidateActionCount += 1 }
      report("ACTION node=\(nodeId) old=\(oldActionCount) B=\(siblingActionCount) candidate=\(candidateActionCount)")
    }
  }

  private func receiveBackEvent(_ data: Data) {
    switch data[2] {
    case 1:
      DispatchQueue.main.async { [weak self] in
        guard let self, self.backOwner?.controller.transitionCoordinator?.isInteractive == true else {
          self?.report("BACK_INTERACTIVE_PRECONDITION_FAILED")
          return
        }
        self.report("BACK_INTERACTIVE_ACCEPTED")
        self.beginPublication()
      }
    case 2 where data.count > 55:
      backMetrics = (0..<8).reduce(UInt64(0)) {
        $0 | UInt64(data[47 + $1]) << ($1 * 8)
      }
      report("BACK_METRICS generation=\(backMetrics)")
    case 4 where data.count > 39:
      let outcome = data[39]
      if let prepared = backPreparing {
        guard outcome == 0 else {
          report("BACK_INITIAL_SETTLEMENT_FAILED outcome=\(outcome)")
          return
        }
        do {
          guard try backOwner?.control(NativelyNavigationCommand(
            action: 4, identity: prepared, outcome: 0,
            actualRevision: prepared.revision + 1
          )) == true else {
            report("BACK_INITIAL_ACK_FAILED")
            return
          }
          backPreparing = nil
          if prepared.transaction == 1 {
            DispatchQueue.main.async { [weak self] in
              do {
                try self?.prepareBackPage(root: 115, presentation: 12,
                                          transaction: 3, revision: 1)
              } catch {
                self?.report("BACK_SECOND_PREPARE_FAILED error=\(error)")
              }
            }
          } else {
            report("BACK_READY pages=\(backOwner?.controller.viewControllers.count ?? -1)")
          }
        } catch {
          report("BACK_INITIAL_ACK_FAILED error=\(error)")
        }
        return
      }
      backOutcome = outcome == 0 ? "committed" : outcome == 1 ? "cancelled" : "failed"
      backSettlements += 1
      let id = NativelyNavigationIdentity(
        epoch: host.navigationEpoch, navigator: 113, transaction: 2, revision: 2
      )
      do {
        guard try backOwner?.control(NativelyNavigationCommand(
          action: 4, identity: id, outcome: outcome,
          actualRevision: outcome == 0 ? 3 : 2
        )) == true else {
          report("BACK_ACK_FAILED")
          return
        }
      } catch {
        report("BACK_ACK_FAILED error=\(error)")
        return
      }
      report("BACK_TERMINAL")
    default:
      break
    }
  }

  private func completeBackPreparation() {
    guard let id = backPreparing, backMetrics > 0 else { return }
    let presentation = backPresentation
    let generation = backMetrics
    backMetrics = 0
    do {
      guard try backOwner?.control(NativelyNavigationCommand(
        action: 2, identity: id, presentation: presentation, generation: generation
      )) == true,
      try backOwner?.control(NativelyNavigationCommand(action: 3, identity: id)) == true else {
        report("BACK_PREPARE_CONTROL_FAILED")
        return
      }
    } catch {
      report("BACK_PREPARE_CONTROL_FAILED error=\(error)")
    }
  }

  private func attemptPublish() {
    guard drawable, !published else { return }
    let active: Bool
    switch mode {
    case .button: active = oldButton?.isTracking == true
    case .recognizer:
      active = oldPan?.state == .began || oldPan?.state == .changed
    case .drag: active = oldScroll?.isDragging == true
    case .deceleration: active = oldScroll?.isDecelerating == true
    case .back: active = backOwner?.controller.transitionCoordinator?.isInteractive == true
    }
    guard active else {
      report("INPUT_PRECONDITION_FAILED")
      return
    }
    var canonical: [NativelyCommand] = [
      .removeChild(parentId: 100, childId: 101),
      .removeChild(parentId: 101, childId: 110),
      .removeChild(parentId: 101, childId: 111),
      .removeChild(parentId: 101, childId: 112),
      .unregisterEvent(id: 110, eventType: "onPressed"),
      .deleteNode(id: 110),
      .deleteNode(id: 111),
      .deleteNode(id: 112),
      .deleteNode(id: 101),
    ] + candidateMutations + [
      .insertChild(parentId: 100, childId: 104, index: 0),
    ]
    if mode == .back {
      canonical.insert(.removeChild(parentId: 101, childId: 113), at: 4)
      canonical.insert(.deleteNode(id: 113), at: 9)
    }
    let bytes = GateDWireBuffer.encode(canonical)
    let request = NativelyPublicationPublish(
      identity: identity, stageRevision: 4,
      mutationBytes: Data(bytes.dropFirst(16)), mutations: canonical
    )
    eventOrder.append("PUBLISH-start")
    let outcome = host.publishPublication(request)
    eventOrder.append("PUBLISH-return")
    if mode == .back {
      backRejected = outcome == .publicationPlatformUnavailable
      backInteractiveAtPublish = active
      backOwnerRetainedAtPublish = host.pageNavigators[113] === backOwner
      report("PUBLISH_BACK outcome=\(outcome) interactive=\(active) " +
             "ownerRetained=\(backOwnerRetainedAtPublish) candidateUnpublished=\(!published)")
      return
    }
    guard outcome == .ok else {
      report("PUBLISH_FAILED code=\(outcome)")
      return
    }
    let oldGone = host.registry[101] == nil
    candidateRetained = host.registry[104] != nil && host.registry[108] === candidateButton
    report("PUBLISH_OK oldGone=\(oldGone) sameCandidate=\(candidateRetained) published=\(published) oldActions=\(oldActionCount)")
  }
}

// Minimal test-only ordinary batch encoder; production wire encoding remains in Dart.
private enum GateDWireBuffer {
  static func encode(_ commands: [NativelyCommand]) -> Data {
    var payload = Data()
    for command in commands {
      switch command {
      case .navigation(let command):
        var body = Data()
        for value in [command.identity.epoch, command.identity.navigator,
                      command.identity.transaction, command.identity.revision] {
          append(value, to: &body)
        }
        if command.action == 4 {
          body.append(command.outcome)
          append(command.actualRevision, to: &body)
        }
        payload.append(12)
        payload.append(command.action)
        append(UInt32(body.count), to: &payload)
        payload.append(body)
      case .createNode(let id, let type):
        payload.append(1)
        append(id, to: &payload)
        append(type, to: &payload)
      case .deleteNode(let id):
        payload.append(2)
        append(id, to: &payload)
      case .insertChild(let parent, let child, let index):
        payload.append(3)
        append(parent, to: &payload)
        append(child, to: &payload)
        append(UInt32(index), to: &payload)
      case .removeChild(let parent, let child):
        payload.append(5)
        append(parent, to: &payload)
        append(child, to: &payload)
      case .setFrame(let id, let x, let y, let width, let height):
        payload.append(6)
        append(id, to: &payload)
        for value in [x, y, width, height] { append(value.bitPattern, to: &payload) }
      case .registerEvent(let id, let event):
        payload.append(8)
        append(id, to: &payload)
        append(event, to: &payload)
      case .unregisterEvent(let id, let event):
        payload.append(9)
        append(id, to: &payload)
        append(event, to: &payload)
      default:
        preconditionFailure("Unsupported Gate D fixture command")
      }
    }
    var result = Data()
    append(UInt32(0x5654414E), to: &result)
    append(NativelyWireDecoder.abiVersion, to: &result)
    append(UInt32(commands.count), to: &result)
    append(UInt32(payload.count), to: &result)
    result.append(payload)
    return result
  }

  private static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
    var littleEndian = value.littleEndian
    withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
  }

  private static func append(_ value: String, to data: inout Data) {
    let bytes = Array(value.utf8)
    append(UInt16(bytes.count), to: &data)
    data.append(contentsOf: bytes)
  }
}

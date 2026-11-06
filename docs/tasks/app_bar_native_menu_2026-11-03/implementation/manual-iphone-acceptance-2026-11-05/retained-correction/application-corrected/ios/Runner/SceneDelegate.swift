import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var gateDFixture: GateDPublicationFixture?

  static func captureColdActivities(
    _ activities: Set<NSUserActivity>,
    into store: NativelyIngressStore
  ) {
    let browsing = activities.filter { $0.activityType == NSUserActivityTypeBrowsingWeb }
    guard !browsing.isEmpty else { return }

    // Connection options are unordered. A multi-link cold activation is
    // rejected rather than assigning an invented delivery order.
    guard browsing.count == 1 else {
      store.rejectAmbiguousInitial()
      return
    }
    guard let url = browsing.first?.webpageURL,
      store.capture(url.absoluteString, cold: true) != nil
    else {
      store.rejectMalformedInitial()
      return
    }
  }

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    Self.captureColdActivities(
      connectionOptions.userActivities,
      into: NativelyIngressStore.shared
    )
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let windowScene = scene as? UIWindowScene else { return }

    let win = AcceptanceWindow(windowScene: windowScene)
    win.enableMenuDiagnostics()
    // Task fixture environment only; production native hosts remain unchanged.
    if ProcessInfo.processInfo.arguments.contains("-menu-dark") { win.overrideUserInterfaceStyle = .dark }
    if ProcessInfo.processInfo.arguments.contains("-menu-light") { win.overrideUserInterfaceStyle = .light }
    if ProcessInfo.processInfo.arguments.contains("--natively-gate-d-publication") {
      let controller = GateDLaunchController()
      win.rootViewController = controller
      self.window = win
      win.makeKeyAndVisible()
      controller.loadViewIfNeeded()
      gateDFixture = GateDPublicationFixture(controller: controller)
      return
    }
    if ProcessInfo.processInfo.arguments.contains("-native-moving-menu") {
      win.rootViewController = MovingMenuReferenceController()
      self.window = win
      win.makeKeyAndVisible()
      return
    }
    if #available(iOS 17.4, *), ProcessInfo.processInfo.arguments.contains("-keyboard-reference") {
      win.rootViewController = UINavigationController(rootViewController: KeyboardReferenceController())
      self.window = win
      win.makeKeyAndVisible()
      win.addKeySentinel()
      return
    }
    let vc = NativelyViewController()

    win.rootViewController = vc
    self.window = win
    win.makeKeyAndVisible()
    vc.loadViewIfNeeded()
    if ProcessInfo.processInfo.arguments.contains("-key-diagnostics") { win.addKeySentinel() }
    (UIApplication.shared.delegate as? AppDelegate)?.startEngineIfNeeded()

    if ProcessInfo.processInfo.arguments.contains("--natively-acceptance-keep-awake") {
      UIApplication.shared.isIdleTimerDisabled = true
    }
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    guard userActivity.activityType == NSUserActivityTypeBrowsingWeb else {
      super.scene(scene, continue: userActivity)
      return
    }
    guard let url = userActivity.webpageURL,
      NativelyIngressStore.shared.capture(url.absoluteString, cold: false) != nil
    else {
      NSLog("Natively rejected a malformed warm browsing activity")
      return
    }
  }
}


// Independent task probe: public UIButton menu owns preview and placement.
final class MovingMenuReferenceButton: UIButton {
  var onDisplay: (() -> Void)?
  override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
    willDisplayMenuFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?) {
    super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
    onDisplay?()
  }
}
final class MovingMenuReferenceController: UIViewController {
  private var movingButton: MovingMenuReferenceButton?
  private var needsMove = false
  private var moved = false

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    if needsMove && !moved {
      moved = true
      movingButton?.frame.origin.y += 120
    }
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    let configuration: UIButton.Configuration
    if #available(iOS 26.0, *) { configuration = .glass() }
    else { configuration = .plain() }
    let button = MovingMenuReferenceButton(configuration: configuration)
    button.setImage(UIImage(systemName: "ellipsis"), for: .normal)
    button.accessibilityLabel = "Native moving icon"
    button.frame = CGRect(x: 0, y: 269, width: 48, height: 48)
    button.menu = UIMenu(children: [UIAction(title: "Current action") { _ in }, UIAction(title: "Stable action") { _ in }])
    button.showsMenuAsPrimaryAction = true
    movingButton = button
    button.onDisplay = { [weak self] in
      self?.needsMove = true
      self?.view.setNeedsLayout()
    }
    view.addSubview(button)
    let marker = UILabel(frame: CGRect(x: 100, y: 269, width: 300, height: 48))
    marker.text = "Original native frame"
    view.addSubview(marker)
  }
}

// Disposable fixture diagnostics: observes public events without handling them.
final class AcceptanceWindow: UIWindow, UITextFieldDelegate {
  private var sentinel: UITextField?
  private var focusObserver: NSObjectProtocol?
  private var lastMenuSnapshot = ""
  private let observedButtons = NSHashTable<UIButton>.weakObjects()

  @objc private func observedPrimaryAction(_ sender: UIButton) {
    diagnosticTrace("observed-primary button=\(ObjectIdentifier(sender)) label=\(sender.accessibilityLabel ?? "nil")")
  }

  @objc private func observedTouchUp(_ sender: UIButton) {
    diagnosticTrace("observed-touch-up button=\(ObjectIdentifier(sender)) label=\(sender.accessibilityLabel ?? "nil")")
  }

  func enableMenuDiagnostics() {
    diagnosticTrace("diagnostic-build=4 voiceOver=\(UIAccessibility.isVoiceOverRunning)")
    focusObserver = NotificationCenter.default.addObserver(
      forName: UIAccessibility.elementFocusedNotification, object: nil, queue: .main
    ) { [weak self] notification in
      let focused = notification.userInfo?[UIAccessibility.focusedElementUserInfoKey]
      let label: String?
      if let view = focused as? UIView { label = view.accessibilityLabel }
      else if let element = focused as? UIAccessibilityElement { label = element.accessibilityLabel }
      else if let item = focused as? UIBarButtonItem { label = item.accessibilityLabel }
      else { label = nil }
      diagnosticTrace("focus type=\(focused.map { String(describing: type(of: $0)) } ?? "nil") label=\(label ?? "nil")")
      self?.captureMenuSnapshot(reason: "focus")
    }
    if #available(iOS 16.0, *) { inspectPublicItemProjection() }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    captureMenuSnapshot(reason: "layout")
  }

  private func captureMenuSnapshot(reason: String) {
    var rows: [String] = []
    func buttonRow(_ button: UIButton) -> String {
      if !observedButtons.contains(button) {
        observedButtons.add(button)
        button.addTarget(self, action: #selector(observedPrimaryAction(_:)), for: .primaryActionTriggered)
        button.addTarget(self, action: #selector(observedTouchUp(_:)), for: .touchUpInside)
      }
      let screenPoint = button.accessibilityActivationPoint
      let point = self.convert(screenPoint, from: self.screen.coordinateSpace)
      let hit = self.hitTest(point, with: nil)
      let hitDescription = hit.map { "\(type(of: $0)):\(ObjectIdentifier($0)):\($0.accessibilityLabel ?? "nil")" } ?? "nil"
      var ancestor: UIView? = button
      var path: [String] = []
      while let view = ancestor {
        path.append("\(type(of: view)):\(ObjectIdentifier(view)):interactive=\(view.isUserInteractionEnabled):hidden=\(view.isHidden):alpha=\(view.alpha)")
        ancestor = view.superview
      }
      rows.append("activation button=\(ObjectIdentifier(button)) point=\(point) accessibilityFrame=\(button.accessibilityFrame) hit=\(hitDescription) path=\(path)")
      let actions = button.allTargets.flatMap { target in
        button.actions(forTarget: target, forControlEvent: .primaryActionTriggered) ?? []
      }.sorted()
      return "button=\(ObjectIdentifier(button)) label=\(button.accessibilityLabel ?? "nil") enabled=\(button.isEnabled) hidden=\(button.isHidden) window=\(button.window != nil) frame=\(button.convert(button.bounds, to: self)) menu=\(button.menu?.children.count ?? -1) primaryMenu=\(button.showsMenuAsPrimaryAction) events=\(button.allControlEvents.rawValue) selectors=\(actions) a11y=\(button.isAccessibilityElement)"
    }
    func itemRow(_ item: UIBarButtonItem) -> String {
      let custom = item.customView.map { "\(type(of: $0)):\(ObjectIdentifier($0))" } ?? "nil"
      return "item=\(ObjectIdentifier(item)) label=\(item.accessibilityLabel ?? item.title ?? "nil") enabled=\(item.isEnabled) custom=\(custom)"
    }
    func visitController(_ controller: UIViewController) {
      let item = controller.navigationItem
      if #available(iOS 16.0, *), item.title != nil || !(item.leftBarButtonItems ?? []).isEmpty || !(item.rightBarButtonItems ?? []).isEmpty || !item.trailingItemGroups.isEmpty {
        rows.append("navigation type=\(type(of: controller)) title=\(item.title ?? "nil") left=\((item.leftBarButtonItems ?? []).map(itemRow)) right=\((item.rightBarButtonItems ?? []).map(itemRow)) leadingGroups=\(item.leadingItemGroups.map { $0.barButtonItems.map(itemRow) }) trailingGroups=\(item.trailingItemGroups.map { $0.barButtonItems.map(itemRow) })")
      }
      controller.children.forEach(visitController)
      if let presented = controller.presentedViewController { visitController(presented) }
    }
    func visitView(_ view: UIView) {
      if let button = view as? UIButton { rows.append(buttonRow(button)) }
      view.subviews.forEach(visitView)
    }
    if let rootViewController { visitController(rootViewController) }
    visitView(self)
    let snapshot = rows.joined(separator: "\n")
    guard snapshot != lastMenuSnapshot else { return }
    lastMenuSnapshot = snapshot
    diagnosticTrace("snapshot reason=\(reason) voiceOver=\(UIAccessibility.isVoiceOverRunning)\n\(snapshot)")
  }

  // Independent public-property probe. Detached items never present or handle input.
  @available(iOS 16.0, *)
  private func inspectPublicItemProjection() {
    let item = UINavigationItem(title: "Detached projection probe")
    let action = UIBarButtonItem(customView: UIButton(configuration: .plain()))
    action.accessibilityLabel = "Detached action"
    let group = UIBarButtonItemGroup(barButtonItems: [action], representativeItem: nil)
    group.menuRepresentation = UIAction(title: "Detached action") { _ in }
    item.trailingItemGroups = [group]
    diagnosticTrace("projection grouped rightCount=\(item.rightBarButtonItems?.count ?? -1) groupCount=\(item.trailingItemGroups.count)")
    let search = UIBarButtonItem(image: UIImage(systemName: "magnifyingglass"), style: .plain, target: nil, action: nil)
    var projected = item.rightBarButtonItems ?? []
    projected.append(search)
    item.rightBarButtonItems = projected
    diagnosticTrace("projection appended actionRetained=\(item.rightBarButtonItems?.contains(where: { $0 === action }) ?? false) rightCount=\(item.rightBarButtonItems?.count ?? -1) groupCount=\(item.trailingItemGroups.count)")
  }

  override func sendEvent(_ event: UIEvent) {
    if let presses = event as? UIPressesEvent {
      for press in presses.allPresses {
        diagnosticTrace("key phase=\(press.phase.rawValue) code=\(press.key?.keyCode.rawValue ?? 0) chars=\(press.key?.characters.debugDescription ?? "nil") focus=\(String(describing: UIFocusSystem(for: self)?.focusedItem))")
      }
    }
    if event.type == .touches {
      for touch in event.allTouches ?? [] where touch.phase == .began || touch.phase == .ended {
        diagnosticTrace("touch phase=\(touch.phase.rawValue) xy=\(touch.location(in: self)) target=\(String(describing: touch.view?.accessibilityLabel))")
      }
    }
    captureMenuSnapshot(reason: "before-event")
    super.sendEvent(event)
    captureMenuSnapshot(reason: "after-event")
  }

  func addKeySentinel() {
    let field = UITextField(frame: CGRect(x: 20, y: 650, width: 260, height: 44))
    field.borderStyle = .roundedRect
    field.placeholder = "Key delivery sentinel"
    field.accessibilityLabel = "Key delivery sentinel"
    field.autocorrectionType = .no
    field.autocapitalizationType = .none
    field.returnKeyType = .done
    field.delegate = self
    addSubview(field)
    sentinel = field
  }

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    diagnosticTrace("sentinel return text=\(textField.text ?? "")")
    textField.resignFirstResponder()
    return true
  }
}

final class KeyboardReferenceButton: UIButton {
  override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
    willDisplayMenuFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?) {
    super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
    diagnosticTrace("reference display label=\(accessibilityLabel ?? "") config=\(ObjectIdentifier(configuration))")
  }

  override func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
    willEndFor configuration: UIContextMenuConfiguration,
    animator: (any UIContextMenuInteractionAnimating)?) {
    super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
    diagnosticTrace("reference willEnd config=\(ObjectIdentifier(configuration))")
    animator?.addCompletion { diagnosticTrace("reference complete config=\(ObjectIdentifier(configuration))") }
  }
}

// Independent UIKit menus. No framework menu, event or lifecycle code is used.
@available(iOS 17.4, *)
final class KeyboardReferenceController: UIViewController {
  private let status = UILabel()
  private var selected = 0

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Keyboard reference"
    view.backgroundColor = .systemBackground
    status.frame = CGRect(x: 20, y: 280, width: 360, height: 44)
    status.text = "Reference selected 0"
    view.addSubview(status)

    for controlled in [true, false] {
      var config = UIButton.Configuration.plain()
      config.image = UIImage(systemName: "ellipsis", withConfiguration: UIImage.SymbolConfiguration(pointSize: 24))
      let button = KeyboardReferenceButton(configuration: config)
      button.accessibilityLabel = controlled ? "Reference controlled" : "Reference automatic"
      button.frame = CGRect(x: controlled ? 0 : 180, y: 201, width: 48, height: 48)
      let select: UIActionHandler = { [weak self] _ in
        guard let self else { return }
        selected += 1
        status.text = "Reference selected \(selected)"
        diagnosticTrace("reference selected \(selected)")
      }
      button.menu = UIMenu(children: [
        UIAction(title: "Top icon select", handler: select),
        UIAction(title: "Checked action", state: .off, handler: select),
        UIAction(title: "Disabled export", attributes: .disabled, handler: select),
        UIMenu(title: "More", children: [UIAction(title: "Top icon nested select", handler: select)])
      ])
      button.showsMenuAsPrimaryAction = !controlled
      if controlled {
        button.addAction(UIAction { [weak button] _ in
          guard let button else { return }
          diagnosticTrace("reference explicit open")
          button.showsMenuAsPrimaryAction = true
          button.performPrimaryAction()
          button.showsMenuAsPrimaryAction = false
        }, for: .primaryActionTriggered)
      }
      view.addSubview(button)
    }
  }
}

// This independent fixture previously imported its logger from an instrumented
// host copy. Current production hosts stay byte-identical; keep diagnostics here.
func diagnosticTrace(_ message: String) {
  NSLog("MENU_FIXTURE %@", message)
  let line = "\(Date().timeIntervalSince1970) \(message)\n"
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("menu-diagnostics.log")
  guard let data = line.data(using: .utf8) else { return }
  if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
  do {
    let file = try FileHandle(forWritingTo: url)
    defer { try? file.close() }
    try file.seekToEnd()
    try file.write(contentsOf: data)
  } catch { NSLog("MENU_FIXTURE log write failed: %@", String(describing: error)) }
}

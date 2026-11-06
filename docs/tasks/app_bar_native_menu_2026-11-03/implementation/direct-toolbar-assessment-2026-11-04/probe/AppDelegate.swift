import UIKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
  func application(
    _ application: UIApplication, configurationForConnecting session: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(
      name: "Direct toolbar probe", sessionRole: session.role)
    configuration.delegateClass = ProbeScene.self
    return configuration
  }
}

final class ProbeScene: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions
  ) {
    guard let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    window.overrideUserInterfaceStyle =
      ProcessInfo.processInfo.arguments.contains("dark") ? .dark : .light
    window.rootViewController = UINavigationController(rootViewController: Probe())
    self.window = window
    window.makeKeyAndVisible()
  }
}

final class Probe: UIViewController {
  let status = UILabel()
  var ordinary: UIBarButtonItem!
  var direct: UIBarButtonItem!

  var phase = 0
  var generation = 1
  var calls = 0
  var selectedGeneration = 0
  var membership = true
  var primaryCalls = 0
  var notifications = 0
  var checked = true

  var observers: [NSObjectProtocol] = []
  var source: UIImage!
  var alternate: UIImage!

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Chats"
    view.backgroundColor = .systemBackground
    source = UIImage(contentsOfFile: Bundle.main.bundlePath + "/avatar.jpg")
    alternate = UIImage(systemName: "person.crop.circle.fill")!.withTintColor(
      .systemGreen, renderingMode: .alwaysOriginal)
    navigationController?.navigationBar.prefersLargeTitles = true
    ordinary = UIBarButtonItem(
      image: UIImage(systemName: "ellipsis"), style: .plain, target: self,
      action: #selector(ordinaryTap))
    direct = UIBarButtonItem(
      image: UIImage(systemName: "ellipsis"), style: .plain, target: nil, action: nil)
    ordinary.accessibilityLabel = "Ordinary"
    direct.accessibilityLabel = "Direct menu"
    ordinary.tintColor = .label
    direct.tintColor = .label
    rebuildMenu()
    for name in [
      UIMenuController.willShowMenuNotification, UIMenuController.didShowMenuNotification,
      UIMenuController.willHideMenuNotification, UIMenuController.didHideMenuNotification,
    ] {
      observers.append(
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] _ in
          self?.notifications += 1
          self?.refresh()
        })
    }
    let stack = UIStackView()
    stack.axis = .vertical
    stack.spacing = 12
    status.numberOfLines = 0
    status.textAlignment = .center
    status.accessibilityIdentifier = "Status"
    stack.addArrangedSubview(status)
    for (label, action) in [
      ("Next pair", #selector(nextPair)), ("Replace callbacks", #selector(replace)),
      ("Toggle enabled", #selector(toggle)), ("Replace image", #selector(replaceImage)),
      ("Clear image", #selector(clearImage)), ("Primary action mode", #selector(primaryMode)),
      ("Direct mode", #selector(directMode)), ("Overflow mode", #selector(overflow)),
    ] {
      let button = UIButton(type: .system)
      button.setTitle(label, for: .normal)
      button.addTarget(self, action: action, for: .touchUpInside)
      stack.addArrangedSubview(button)
    }
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
      stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      stack.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -32),
    ])
    place()
    refresh()
  }

  func avatar(_ image: UIImage) -> UIImage {
    let size = CGSize(width: 28, height: 28)
    let scale = min(size.width / image.size.width, size.height / image.size.height)
    let scaled = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    return UIGraphicsImageRenderer(size: size).image { _ in
      image.draw(
        in: CGRect(
          x: (size.width - scaled.width) / 2, y: (size.height - scaled.height) / 2,
          width: scaled.width, height: scaled.height))
    }.withRenderingMode(.alwaysOriginal)
  }

  func refresh() {
    status.text =
      "phase \(phase) calls \(calls) generation \(generation) primary \(primaryCalls) notifications \(notifications) selected \(selectedGeneration) checked \(checked) same \(direct === navigationItem.leftBarButtonItems?.last || direct === navigationItem.rightBarButtonItems?.first)"
  }

  func rebuildMenu() {
    let check = UIAction(
      title: "Show Completed", image: UIImage(systemName: "checkmark.circle"),
      state: checked ? .on : .off
    ) { [weak self] _ in
      guard let self = self, self.direct.isEnabled else { return }
      self.checked.toggle()
      self.calls += 1
      self.rebuildMenu()
      self.refresh()
    }
    let capturedGeneration = generation
    let current = UIAction(title: "Current action") { [weak self] _ in
      guard let self = self, self.direct.isEnabled else { return }
      guard self.membership else {
        self.refresh()
        return
      }
      self.calls += 1
      self.selectedGeneration = capturedGeneration
      self.refresh()
    }
    let disabled = UIAction(title: "Export…", attributes: .disabled) { _ in
      fatalError("Disabled row invoked")
    }
    var rows: [UIMenuElement] = [check, current, disabled]
    if ProcessInfo.processInfo.arguments.contains("lifecycle") {
      rows.append(
        UIAction(title: "Retire current", attributes: .keepsMenuPresented) { [weak self] _ in
          self?.membership = false
          self?.generation += 1
          self?.rebuildMenu()
          self?.refresh()
        })
      rows.append(
        UIAction(title: "Disable owner", attributes: .keepsMenuPresented) { [weak self] _ in
          self?.direct.isEnabled = false
          self?.refresh()
        })
      rows.append(
        UIAction(title: "Remove owner", attributes: .keepsMenuPresented) { [weak self] _ in
          self?.navigationItem.leftBarButtonItems = nil
          self?.navigationItem.rightBarButtonItems = nil
          self?.refresh()
        })
    }
    direct.menu = UIMenu(children: rows)
    print(
      "RETAINED_ITEM \(ObjectIdentifier(direct)) generation=\(generation) enabled=\(direct.isEnabled)"
    )
  }

  func place() {
    let image = phase < 2 ? UIImage(systemName: "ellipsis")! : avatar(source)
    ordinary.image = image
    direct.image = image
    navigationItem.leftBarButtonItems = phase % 2 == 0 ? [ordinary, direct] : nil
    navigationItem.rightBarButtonItems = phase % 2 == 1 ? [direct, ordinary] : nil
  }
  @objc func ordinaryTap() {
    primaryCalls += 1
    refresh()
  }
  @objc func nextPair() {
    phase = (phase + 1) % 4
    place()
    refresh()
  }
  @objc func replace() {
    generation += 1
    rebuildMenu()
    refresh()
  }
  @objc func toggle() {
    direct.isEnabled.toggle()
    ordinary.isEnabled = direct.isEnabled
    refresh()
  }
  @objc func replaceImage() {
    source = alternate
    place()
    refresh()
  }
  @objc func clearImage() {
    ordinary.image = nil
    direct.image = nil
    refresh()
  }
  @objc func primaryMode() {
    direct.primaryAction = UIAction { [weak self] _ in
      self?.primaryCalls += 1
      self?.refresh()
    }
    direct.image = UIImage(systemName: "ellipsis")
    refresh()
  }
  @objc func directMode() {
    direct.primaryAction = nil
    direct.target = nil
    direct.action = nil
    place()
    refresh()
  }
  @objc func overflow() {
    navigationItem.leftBarButtonItems = nil
    if #available(iOS 16, *) {
      direct.menuRepresentation = UIMenu(title: "Direct menu", children: direct.menu!.children)
      var groups: [UIBarButtonItemGroup] = []
      for n in 0..<12 {
        let item =
          n == 11
          ? direct!
          : UIBarButtonItem(
            title: "Neighbor \(n)", image: UIImage(systemName: "star"),
            primaryAction: UIAction { _ in })
        groups.append(UIBarButtonItemGroup(barButtonItems: [item], representativeItem: nil))
      }
      navigationItem.trailingItemGroups = groups
    }
    refresh()
  }
}

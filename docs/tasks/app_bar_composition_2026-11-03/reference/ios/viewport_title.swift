import UIKit

// Disposable independent UIKit reference; no Natively imports or title styling.
final class Probe: UIViewController {
  let scroll = UIScrollView()
  let heading = UILabel()
  let search = UISearchController(searchResultsController: UIViewController())
  let safeViewport = CommandLine.arguments.contains("--safe-viewport")

  var titleIndex = 0
  var rows: [[String: Any]] = []
  var display: CADisplayLink?
  var lastSignature = ""

  var output: URL {
    URL(fileURLWithPath: "/tmp/composition-title-probe/\(safeViewport ? "safe-viewport" : "under-bar")")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    scroll.frame = view.bounds
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    // Same ordinary-title reproduction extent as the Natively fixture.
    scroll.contentSize = CGSize(width: view.bounds.width, height: 1052)
    view.addSubview(scroll)
    setContentScrollView(scroll, for: .top)

    let stack = UIStackView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 1052))
    stack.axis = .vertical
    stack.distribution = .fillEqually
    for text in ["Next title", "Toggle large ordinary bar"] {
      let button = UIButton(type: .system)
      button.setTitle(text, for: .normal)
      button.addTarget(self, action: text == "Next title" ? #selector(nextTitle) : #selector(large), for: .touchUpInside)
      stack.addArrangedSubview(button)
    }
    for index in 0..<36 {
      let label = UILabel()
      label.text = "Message \(index)"
      label.textAlignment = .center
      stack.addArrangedSubview(label)
    }
    scroll.addSubview(stack)

    heading.text = "Composed heading"
    heading.sizeToFit()
    navigationItem.titleView = heading
    for leading in [true, false] {
      let button = UIButton(type: .system)
      var configuration = UIButton.Configuration.filled()
      configuration.title = leading ? "AB" : "Inbox 9"
      button.configuration = configuration
      let item = UIBarButtonItem(customView: button)
      if leading { navigationItem.leftBarButtonItem = item }
      else { navigationItem.rightBarButtonItem = item }
    }
    navigationItem.searchController = search
    navigationItem.preferredSearchBarPlacement = .integratedButton
    navigationItem.searchBarPlacementAllowsToolbarIntegration = true
    navigationItem.largeTitleDisplayMode = .never
    navigationController!.navigationBar.prefersLargeTitles = false

    display = CADisplayLink(target: self, selector: #selector(frame))
    display!.add(to: .main, forMode: .common)
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    // A/B boundary: outer SafeArea constrains the viewport itself. The accepted
    // managed mapping leaves it under native chrome and lets UIKit own insets.
    scroll.frame = safeViewport ? view.safeAreaLayoutGuide.layoutFrame : view.bounds
  }

  @objc func nextTitle() {
    titleIndex += 1
    if titleIndex == 1 {
      heading.text = "Inbox · Available 9"
      heading.sizeToFit()
    } else {
      navigationItem.titleView = nil
      navigationItem.title = "Workspace"
    }
  }

  @objc func large() {
    navigationItem.largeTitleDisplayMode = .always
    navigationController!.navigationBar.prefersLargeTitles = true
    navigationController!.view.semanticContentAttribute = .forceLeftToRight
    navigationController!.navigationBar.semanticContentAttribute = .forceLeftToRight
    navigationController!.traitOverrides.layoutDirection = .leftToRight
  }

  @objc func frame() {
    let bar = navigationController!.navigationBar
    var labels: [[String: Any]] = []
    func inspect(_ view: UIView, _ visible: Bool) {
      let visible = visible && !view.isHidden && view.alpha > 0.01
      if let label = view as? UILabel, label.text == "Workspace" {
        labels.append(["frame": NSCoder.string(for: label.convert(label.bounds, to: bar)), "modelVisible": visible])
      }
      view.subviews.forEach { inspect($0, visible) }
    }
    inspect(bar, true)
    let row: [String: Any] = [
      "barHeight": bar.bounds.height, "labels": labels,
      "offset": scroll.contentOffset.y, "inset": scroll.adjustedContentInset.top,
      "scrollFrame": NSCoder.string(for: scroll.convert(scroll.bounds, to: view)),
      "contentSize": NSCoder.string(for: scroll.contentSize),
      "mode": navigationItem.largeTitleDisplayMode.rawValue,
      "safeViewport": safeViewport,
    ]
    let data = try! JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
    let signature = String(data: data, encoding: .utf8)!
    if signature == lastSignature { return }
    lastSignature = signature
    rows.append(row)
    try! FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
      .write(to: output.appendingPathComponent("geometry.json"))
    if rows.count < 200, let window = view.window {
      let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
      }
      try? image.pngData()?.write(to: output.appendingPathComponent("frame-\(rows.count).png"))
    }
  }
}

final class Delegate: UIResponder, UIApplicationDelegate {}

final class Scene: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    let window = UIWindow(windowScene: scene as! UIWindowScene)
    window.rootViewController = UINavigationController(rootViewController: Probe())
    window.makeKeyAndVisible()
    self.window = window
  }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(Delegate.self))

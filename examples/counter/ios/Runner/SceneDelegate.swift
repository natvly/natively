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

    let win = UIWindow(windowScene: windowScene)
    if ProcessInfo.processInfo.arguments.contains("--natively-gate-d-publication") {
      let controller = GateDLaunchController()
      win.rootViewController = controller
      self.window = win
      win.makeKeyAndVisible()
      controller.loadViewIfNeeded()
      gateDFixture = GateDPublicationFixture(controller: controller)
      return
    }
    if ProcessInfo.processInfo.arguments.contains("--native-reference") {
      // DISPOSABLE (2026-11-10): pure-UIKit copy of icon_button.dart's list,
      // the native performance reference. Remove after measurement.
      let nav = UINavigationController(rootViewController: NativeReferenceListController())
      nav.navigationBar.prefersLargeTitles = true
      win.rootViewController = nav
      self.window = win
      win.makeKeyAndVisible()
      ScrollScriptDriver.startIfRequested(in: win)
      return
    }
    let vc = NativelyViewController()
    ScrollScriptDriver.startIfRequested(in: win)
    win.rootViewController = vc
    self.window = win
    win.makeKeyAndVisible()
    vc.loadViewIfNeeded()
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

// DISPOSABLE (2026-11-10): native performance reference for icon_button.dart.
private final class NativeReferenceCell: UITableViewCell {
  static let avatar = UIImage(contentsOfFile: Bundle.main.bundlePath + "/NativelyAssets/assets/sitting 1.png")

  let avatarView = UIImageView()
  let titleLabel = UILabel()
  let bodyLabel = UILabel()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    selectionStyle = .none

    avatarView.image = Self.avatar
    avatarView.contentMode = .scaleAspectFill
    avatarView.layer.cornerRadius = 20
    avatarView.clipsToBounds = true
    avatarView.translatesAutoresizingMaskIntoConstraints = false

    titleLabel.font = .systemFont(ofSize: 30)
    titleLabel.textColor = .black
    bodyLabel.font = .systemFont(ofSize: 14)
    bodyLabel.textColor = .black
    bodyLabel.numberOfLines = 0
    bodyLabel.text = "The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications."

    let texts = UIStackView(arrangedSubviews: [titleLabel, bodyLabel])
    texts.axis = .vertical
    texts.alignment = .leading

    let row = UIStackView(arrangedSubviews: [avatarView, texts])
    row.axis = .horizontal
    row.spacing = 20
    row.alignment = .center
    row.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(row)

    NSLayoutConstraint.activate([
      avatarView.widthAnchor.constraint(equalToConstant: 120),
      avatarView.heightAnchor.constraint(equalToConstant: 120),
      row.leadingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.leadingAnchor, constant: 20),
      row.trailingAnchor.constraint(equalTo: contentView.safeAreaLayoutGuide.trailingAnchor, constant: -20),
      row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
      row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20),
    ])
  }

  required init?(coder: NSCoder) { fatalError() }
}

private final class NativeReferenceListController: UITableViewController {
  static let colors: [UInt32] = [
    0xCC3D3D, 0xCC683D, 0xCC933D, 0xCCBE3D, 0xAFCC3D, 0x85CC3D, 0x5ACC3D, 0x3DCC4B, 0x3DCC76, 0x3DCCA1,
    0x3DCCCC, 0x3DA1CC, 0x3D76CC, 0x3D4BCC, 0x5A3DCC, 0x853DCC, 0xAF3DCC, 0xCC3DBE, 0xCC3D93, 0xCC3D68,
  ]

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Chats"
    tableView.separatorStyle = .none
    // One accessibility element: XCUITest snapshots before every touch, and
    // walking 100 000 rows times out. Drawing and scrolling are unaffected.
    tableView.isAccessibilityElement = true
    tableView.estimatedRowHeight = 160
    tableView.rowHeight = UITableView.automaticDimension
    tableView.register(NativeReferenceCell.self, forCellReuseIdentifier: "row")
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 100_000 }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "row", for: indexPath) as! NativeReferenceCell
    let rgb = Self.colors[indexPath.row % Self.colors.count]
    cell.contentView.backgroundColor = UIColor(
      red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255,
      blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    cell.titleLabel.text = "Item \(indexPath.row)"
    // Unique body per row, as in a real feed: UILabel skips equal-text redraws.
    cell.bodyLabel.text = "Row \(indexPath.row). The information and actions in the app bar should be contextual and specific to a page, but can also include global product controls, such as search or notifications."
    return cell
  }
}

// DISPOSABLE (2026-11-10): replays the owner's scroll scenario so measurements
// need no manual scrolling. Remove after measurement.
private final class ScrollScriptDriver: NSObject {
  private static var active: ScrollScriptDriver?
  private weak var window: UIWindow?
  private var scroll: UIScrollView?
  private var link: CADisplayLink?
  private var tick = 0

  static func startIfRequested(in window: UIWindow) {
    guard ProcessInfo.processInfo.arguments.contains("--scroll-script") else { return }
    let driver = ScrollScriptDriver()
    driver.window = window
    active = driver
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { driver.begin() }
  }

  private func begin() {
    func all(_ view: UIView) -> [UIScrollView] {
      ((view as? UIScrollView).map { [$0] } ?? []) + view.subviews.flatMap(all)
    }
    scroll = window.flatMap { all($0) }?.max { $0.contentSize.height < $1.contentSize.height }
    let link = CADisplayLink(target: self, selector: #selector(step))
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 120, maximum: 120, preferred: 120)
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  @objc private func step() {
    guard let scroll else { return }
    let top = -scroll.adjustedContentInset.top
    let bottom = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
    let t = tick
    tick += 1
    if ProcessInfo.processInfo.arguments.contains("--slow-scroll") {
      // Finger-speed scrolling: 8 s at 240 pt/s, then 8 s at 720 pt/s.
      switch t {
      case 0..<960: scroll.contentOffset.y += 2
      case 960..<1920: scroll.contentOffset.y += 6
      default:
        link?.invalidate()
        link = nil
        Self.active = nil
      }
      return
    }
    let run = 180  // 1.5 s each way at 120 Hz
    switch t {
    case 0..<(6 * run):
      // Three thumb-like runs: top to bottom, then back.
      let cycle = t % (2 * run)
      let f = cycle < run ? Double(cycle) / Double(run) : 1 - Double(cycle - run) / Double(run)
      scroll.contentOffset = CGPoint(x: 0, y: top + CGFloat(f) * (bottom - top))
    case 6 * run:
      // Status-bar scroll-to-top through UIKit's own animation.
      scroll.contentOffset = CGPoint(x: 0, y: bottom * 0.4)
      if scroll.delegate?.scrollViewShouldScrollToTop?(scroll) ?? true {
        scroll.setContentOffset(CGPoint(x: 0, y: top), animated: true)
      }
    case (6 * run + 180):
      scroll.delegate?.scrollViewDidScrollToTop?(scroll)
    case (6 * run + 240)..<(6 * run + 600):
      // Three seconds of steady fling-speed scrolling.
      scroll.contentOffset.y += 40
    case (6 * run + 840):
      link?.invalidate()
      link = nil
      Self.active = nil
    default:
      break
    }
  }
}

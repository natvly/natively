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
    let vc = NativelyViewController()
    if #available(iOS 17.0, *), ProcessInfo.processInfo.arguments.contains("-menu-large") {
      vc.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
    }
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

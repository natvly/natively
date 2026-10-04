import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var gateDFixture: GateDPublicationFixture?

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let windowScene = scene as? UIWindowScene else { return }

    print("[iOS Host] SceneDelegate willConnectTo windowScene, setting up NativelyViewController")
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
    let vc = NativelyViewController()
    win.rootViewController = vc
    self.window = win
    win.makeKeyAndVisible()
    vc.loadViewIfNeeded()

    if ProcessInfo.processInfo.arguments.contains("--natively-acceptance-keep-awake") {
      UIApplication.shared.isIdleTimerDisabled = true
    }
  }
}

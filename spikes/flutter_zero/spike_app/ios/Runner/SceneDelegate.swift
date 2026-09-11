import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let windowScene = scene as? UIWindowScene else { return }

    print("[iOS Host] SceneDelegate willConnectTo windowScene, setting up SpikeViewController")
    let win = UIWindow(windowScene: windowScene)
    let vc = SpikeViewController()
    SpikeHost.shared.viewController = vc
    win.rootViewController = vc
    self.window = win
    win.makeKeyAndVisible()
  }
}

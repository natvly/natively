import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = ControlSceneDelegate.self
        return configuration
    }
}

final class ControlSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let root = UIViewController()
        root.title = "UIKit probe"
        root.view.backgroundColor = .systemBackground
        let blue = ProcessInfo.processInfo.arguments.contains("-blue")
        let prominent = UIBarButtonItem(image: UIImage(systemName: "plus"),
                                      style: .prominent, target: nil, action: nil)
        prominent.tintColor = blue ? .systemBlue : .systemRed
        prominent.sharesBackground = true
        let plain = UIBarButtonItem(image: UIImage(systemName: "checkmark"),
                                   style: .plain, target: nil, action: nil)
        plain.tintColor = .systemGreen
        root.navigationItem.rightBarButtonItems = [plain, prominent]
        let navigation = UINavigationController(rootViewController: root)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
    }
}

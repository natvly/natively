import UIKit

@available(iOS 26.0, *)
@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Variant reference", sessionRole: session.role)
        configuration.delegateClass = ReferenceScene.self
        return configuration
    }
}

@available(iOS 26.0, *)
final class ReferenceScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = ReferenceController()
        window.overrideUserInterfaceStyle = ProcessInfo.processInfo.arguments.contains("-menu-dark") ? .dark : .light
        self.window = window
        window.makeKeyAndVisible()
    }
}

@available(iOS 26.0, *)
final class ReferenceController: UIViewController {
    private var profile = 1
    private var mode = 0
    private var calls = 0
    private let count = UILabel()
    private let ordinary = UIButton(type: .system)
    private let menu = UIButton(type: .system)
    private let nextVariant = UIButton(type: .system)
    private let nextStyle = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        for (button, name) in [(ordinary, "Body ordinary"), (menu, "Body menu"), (nextVariant, "Next variant"), (nextStyle, "Next style")] {
            button.accessibilityLabel = name
            view.addSubview(button)
        }
        view.addSubview(count)
        ordinary.addAction(UIAction { [weak self] _ in self?.calls += 1; self?.configure() }, for: .touchUpInside)
        menu.menu = UIMenu(children: [UIAction(title: "Body menu select") { [weak self] _ in self?.calls += 1; self?.configure() }, UIAction(title: "Disabled export", attributes: .disabled) { _ in preconditionFailure() }])
        menu.showsMenuAsPrimaryAction = true
        nextVariant.setTitle("Next variant", for: .normal)
        nextStyle.setTitle("Next style", for: .normal)
        nextVariant.addAction(UIAction { [weak self] _ in guard let self else { return }; profile = profile % 4 + 1; configure() }, for: .touchUpInside)
        nextStyle.addAction(UIAction { [weak self] _ in guard let self else { return }; mode = (mode + 1) % 6; configure() }, for: .touchUpInside)
        configure()
    }

    private func configure() {
        count.text = "Calls \(calls); profile \(profile); mode \(mode)"
        for button in [ordinary, menu] {
            // The accepted body mapping uses the native glass factory; only
            // filled uses prominent glass. No Natively construction is called.
            var config: UIButton.Configuration = profile == 2 ? .prominentGlass() : .glass()
            var image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(weight: .regular))!
            if mode == 3 { image = image.applyingSymbolConfiguration(.init(pointSize: 30))! }
            let color: UIColor? = mode == 1 ? .green : mode == 2 ? .red : mode == 3 ? .blue : mode == 4 ? UIColor(red: 239/255, green: 154/255, blue: 154/255, alpha: 1) : nil
            config.image = color.map { image.withTintColor($0, renderingMode: .alwaysOriginal) } ?? image
            config.baseForegroundColor = mode == 2 ? .red : mode == 4 ? color : nil
            if mode == 3 {
                config.contentInsets = .init(top: 10, leading: 10, bottom: 10, trailing: 10)
                config.background.strokeColor = .green
                config.background.strokeWidth = 2
            }
            button.configuration = config
            button.isEnabled = mode != 4
        }
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        count.frame = CGRect(x: 12, y: view.safeAreaInsets.top + 16, width: view.bounds.width - 24, height: 24)
        var x: CGFloat = 0
        for button in [ordinary, menu] {
            let size = button.intrinsicContentSize
            button.frame = CGRect(x: x, y: count.frame.maxY + 20, width: size.width, height: size.height)
            print("REFERENCE FRAME profile=\(profile) mode=\(mode) \(button.accessibilityLabel!): \(button.frame)")
            x += size.width
        }
        nextVariant.frame = CGRect(x: 0, y: 300, width: 150, height: 44)
        nextStyle.frame = CGRect(x: 0, y: 350, width: 150, height: 44)
    }
}

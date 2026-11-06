import UIKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Destructive reference", sessionRole: session.role)
        config.delegateClass = ReferenceScene.self
        return config
    }
}

final class ReferenceScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = ProcessInfo.processInfo.arguments.contains("-menu-dark") ? .dark : .light
        window.rootViewController = UINavigationController(rootViewController: ReferenceController())
        self.window = window
        window.makeKeyAndVisible()
    }
}

final class ReferenceController: UIViewController {
    private var mode = 0
    private var calls = 0
    private let status = UILabel()
    private var triggers: [UIButton] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Destructive actions"
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: trigger("Leading menu", avatar: false))
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: trigger("Action avatar", avatar: true))
        let next = UIButton(type: .system)
        next.setTitle("Next mode", for: .normal)
        next.addAction(UIAction { [weak self] _ in guard let self else { return }; self.mode = (self.mode + 1) % 4; self.update() }, for: .primaryActionTriggered)
        let stack = UIStackView(arrangedSubviews: [status, trigger("Body menu", avatar: false), trigger("Body avatar", avatar: true), next])
        stack.axis = .vertical; stack.alignment = .center; stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: view.centerXAnchor), stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor)])
        update()
    }

    private func trigger(_ label: String, avatar: Bool) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: avatar ? "person.crop.circle.fill" : "ellipsis")
        button.configuration = config
        button.accessibilityLabel = label
        button.addAction(UIAction { [weak button] _ in
            guard let button else { return }
            button.showsMenuAsPrimaryAction = true
            button.performPrimaryAction()
            button.showsMenuAsPrimaryAction = false
        }, for: .primaryActionTriggered)
        triggers.append(button)
        return button
    }

    private func action(_ title: String, disabled: Bool = false, tint: UIColor? = nil) -> UIAction {
        var attributes: UIMenuElement.Attributes = disabled ? .disabled : []
        if mode == 1 || mode == 2 { attributes.insert(.destructive) }
        var image = UIImage(systemName: "trash")
        if let tint { image = image?.withTintColor(tint, renderingMode: .alwaysOriginal) }
        return UIAction(title: title, image: image, attributes: attributes) { [weak self] _ in
            precondition(!disabled)
            guard let self else { return }
            self.calls += 1
            self.update()
        }
    }

    private func update() {
        status.text = "Selections \(calls); mode \(mode); tick 0"
        for button in triggers {
            button.menu = UIMenu(children: [
                action("Delete"), action("Disabled delete", disabled: true),
                action("Styled delete", tint: mode == 2 ? UIColor(red: 36/255, green: 87/255, blue: 166/255, alpha: 1) : nil),
                action("Disabled styled", disabled: true, tint: mode == 2 ? UIColor(red: 129/255, green: 199/255, blue: 132/255, alpha: 1) : nil),
                action("Explicit icon", tint: mode == 2 ? UIColor(red: 156/255, green: 39/255, blue: 176/255, alpha: 1) : nil),
                UIMenu(title: "More", children: [action("Nested delete")])
            ])
        }
    }
}

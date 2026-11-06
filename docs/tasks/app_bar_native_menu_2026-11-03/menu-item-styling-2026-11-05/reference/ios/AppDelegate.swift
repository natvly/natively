// Independent public UIKit reference. Does not import Natively.
import UIKit

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Styling reference", sessionRole: session.role)
        configuration.delegateClass = ReferenceScene.self
        return configuration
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
    private var styled = true
    private var checked = false
    private var selections = 0
    private let status = UILabel()
    private var triggers: [UIButton] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Menu styling"
        view.backgroundColor = .systemBackground
        let leading = makeTrigger("Leading menu", avatar: false)
        let action = makeTrigger("Action avatar", avatar: true)
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: leading)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: action)
        let body = makeTrigger("Body menu", avatar: false)
        let avatar = makeTrigger("Body avatar", avatar: true)
        let toggle = UIButton(type: .system)
        toggle.setTitle("Toggle styling", for: .normal)
        toggle.addAction(UIAction { [weak self] _ in self?.styled.toggle(); self?.update() }, for: .primaryActionTriggered)
        let direction = UIButton(type: .system)
        direction.setTitle("Toggle direction", for: .normal)
        direction.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let rtl = self.view.semanticContentAttribute != .forceRightToLeft
            self.view.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
            self.triggers.forEach { $0.semanticContentAttribute = self.view.semanticContentAttribute }
        }, for: .primaryActionTriggered)
        let stack = UIStackView(arrangedSubviews: [status, body, avatar, toggle, direction])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), stack.centerXAnchor.constraint(equalTo: view.centerXAnchor)])
        if ProcessInfo.processInfo.arguments.contains("-menu-large") {
            traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        }
        update()
    }

    private func makeTrigger(_ label: String, avatar: Bool) -> UIButton {
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: avatar ? "person.crop.circle.fill" : "ellipsis")
        button.configuration = configuration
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

    private func selected() { selections += 1; update() }

    private func update() {
        status.text = "Selections \(selections); styled \(styled)"
        for button in triggers {
            var image = UIImage(systemName: "person")
            if styled { image = image?.withTintColor(UIColor(red: 36/255, green: 87/255, blue: 166/255, alpha: 1), renderingMode: .alwaysOriginal) }
            let profile = UIAction(title: "Profile", image: image) { [weak self] _ in self?.selected() }
            let disabled = UIAction(title: "Disabled export", attributes: .disabled) { _ in fatalError("Disabled native action invoked") }
            let check = UIAction(title: "Show completed", state: checked ? .on : .off) { [weak self] _ in self?.checked.toggle(); self?.update() }
            let nested = UIMenu(title: "More", children: [UIAction(title: "Nested profile") { [weak self] _ in self?.selected() }])
            button.menu = UIMenu(children: [profile, disabled, check, nested])
        }
    }
}

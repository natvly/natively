import UIKit

@available(iOS 26.0, *)
@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Button reference", sessionRole: session.role)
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
        let controller = ReferenceController()
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.overrideUserInterfaceStyle = ProcessInfo.processInfo.arguments.contains("-menu-dark") ? .dark : .light
        if ProcessInfo.processInfo.arguments.contains("-menu-large") {
            controller.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        }
        self.window = window
        window.makeKeyAndVisible()
    }
}

@available(iOS 26.0, *)
final class ReferenceController: UIViewController {
    private var mode = 0
    private var calls = 0
    private var rtl = false
    private let count = UILabel()
    private var controls: [UIButton] = []
    private var y: CGFloat = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Content styling"
        count.text = "Calls 0; mode 0"
        view.addSubview(count)
        for name in ["Font20", "Plus20", "Red plus", "Override", "Children"] {
            let button = UIButton(type: .system)
            button.accessibilityIdentifier = name
            button.addAction(UIAction { [weak self] _ in self?.select() }, for: .touchUpInside)
            controls.append(button)
            view.addSubview(button)
        }
        for name in ["Next style", "Toggle direction"] {
            let button = UIButton(type: .system)
            button.setTitle(name, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 14)
            button.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if name == "Next style" { self.mode = (self.mode + 1) % 4 }
                else { self.rtl.toggle() }
                self.configure()
            }, for: .touchUpInside)
            controls.append(button)
            view.addSubview(button)
        }
        configure()
    }

    private func select() { calls += 1; count.text = "Calls \(calls); mode \(mode)" }

    private func configure() {
        view.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        count.text = "Calls \(calls); mode \(mode)"
        let scale = UIFontMetrics.default.scaledValue(for: 14, compatibleWith: traitCollection) / 14
        for button in controls.prefix(5) {
            let name = button.accessibilityIdentifier!
            let size = CGFloat(mode == 2 ? 14 : name == "Children" ? 26 : 20) * scale
            let color: UIColor? = mode == 2 ? nil : name == "Children" ? .init(red: 0.612, green: 0.153, blue: 0.69, alpha: 1) : mode == 3 ? .init(white: 0.5333, alpha: 1) : mode == 1 ? .green : .red
            let iconColor = mode == 2 ? nil : name == "Children" ? UIColor(red: 1, green: 152.0/255, blue: 0, alpha: 1) : name == "Override" ? .green : color
            let font = UIFont.systemFont(ofSize: size)
            button.isEnabled = mode != 3
            if name == "Red plus" {
                button.configuration = nil
                button.setTitle(name, for: .normal)
                button.titleLabel?.font = font
                button.setTitleColor(color, for: .normal)
                button.setTitleColor(mode == 3 ? color : nil, for: .disabled)
                button.setImage(UIImage(systemName: "plus"), for: .normal)
                button.tintColor = iconColor
                let halfGap = (8 - 4 * (min(max(size / 14, 1), 2) - 1)) / 2
                button.contentEdgeInsets = .init(top: 0, left: halfGap, bottom: 0, right: halfGap)
                button.imageEdgeInsets = .init(top: 0, left: -halfGap, bottom: 0, right: halfGap)
                button.titleEdgeInsets = .init(top: 0, left: halfGap, bottom: 0, right: -halfGap)
            } else {
                var configuration = UIButton.Configuration.glass()
                configuration.buttonSize = .large
                // Omitted insets preserve the large glass factory defaults.
                configuration.title = name
                configuration.titleTextAttributesTransformer = .init { attributes in
                    var attributes = attributes
                    attributes.font = font
                    return attributes
                }
                configuration.baseForegroundColor = color
                if name != "Font20" {
                    let image = UIImage(systemName: "plus")
                    configuration.image = iconColor.map { image?.withTintColor($0, renderingMode: .alwaysOriginal) } ?? image
                    configuration.imagePadding = 8 - 4 * (min(max(size / 14, 1), 2) - 1)
                }
                button.configuration = configuration
            }
        }
        for (name, leading) in [("L", true), ("A", false)] {
            var configuration = UIButton.Configuration.glass()
            configuration.buttonSize = .large
            // Omitted insets preserve the large glass factory defaults.
            configuration.title = name
            configuration.baseForegroundColor = mode == 2 ? nil : mode == 1 ? .green : .red
            configuration.titleTextAttributesTransformer = .init { attributes in
                var attributes = attributes
                attributes.font = .systemFont(ofSize: CGFloat(self.mode == 2 ? 14 : 20) * scale)
                return attributes
            }
            let image = UIImage(systemName: "plus")
            configuration.image = configuration.baseForegroundColor.map { image?.withTintColor($0, renderingMode: .alwaysOriginal) } ?? image
            configuration.imagePadding = 8 - 4 * (min(max(CGFloat(mode == 2 ? 14 : 20) * scale / 14, 1), 2) - 1)
            let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.select() })
            button.isEnabled = mode != 3
            button.sizeToFit()
            let item = UIBarButtonItem(customView: button)
            item.isEnabled = mode != 3
            // Plain glass shares the toolbar background exactly like the admitted host.
            if leading { navigationItem.leftBarButtonItem = item } else { navigationItem.rightBarButtonItem = item }
        }
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        y = view.safeAreaInsets.top
        count.frame = CGRect(x: 0, y: y, width: 400, height: 20)
        y += 20
        for button in controls {
            let fit = button.sizeThatFits(.init(width: view.bounds.width, height: .greatestFiniteMagnitude))
            button.frame = .init(x: rtl ? view.bounds.width - fit.width : 0, y: y, width: fit.width, height: fit.height)
            y += button.frame.height
        }
    }
}

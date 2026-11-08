import UIKit

// Disposable public-UIKit evidence. No Natively production imports or frame overrides.
private let output = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

private func rect(_ value: CGRect) -> [CGFloat] {
    [value.minX, value.minY, value.width, value.height]
}

private final class ContactTitle: UIView {
    let avatar = UIImageView(image: UIImage(systemName: "person.crop.circle.fill"))
    let name = UILabel()
    let status = UILabel()
    var scale: CGFloat = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        name.text = "Robin Oak"
        status.text = "Online"
        avatar.tintColor = .systemGreen
        for child in [avatar, name, status] { addSubview(child) }
        accessibilityIdentifier = "contact-title"
        updateFonts()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updateFonts() {
        name.font = .systemFont(ofSize: 16 * scale, weight: .semibold)
        status.font = .systemFont(ofSize: 12 * scale)
        status.textColor = .secondaryLabel
        invalidateIntrinsicContentSize()
        bounds.size = intrinsicContentSize
        setNeedsLayout()
    }

    override var intrinsicContentSize: CGSize {
        let textWidth = max(name.intrinsicContentSize.width, status.intrinsicContentSize.width)
        return CGSize(width: 48 + textWidth, height: max(40, name.intrinsicContentSize.height + status.intrinsicContentSize.height))
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let natural = intrinsicContentSize
        return CGSize(
            width: size.width > 0 ? min(size.width, natural.width) : natural.width,
            height: size.height > 0 ? min(size.height, natural.height) : natural.height
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let textWidth = max(0, bounds.width - 48)
        let height = name.intrinsicContentSize.height + status.intrinsicContentSize.height
        avatar.frame = CGRect(x: rtl ? bounds.width - 40 : 0, y: (bounds.height - 40) / 2, width: 40, height: 40)
        name.frame = CGRect(x: rtl ? 0 : 48, y: (bounds.height - height) / 2, width: textWidth, height: name.intrinsicContentSize.height)
        status.frame = CGRect(x: rtl ? 0 : 48, y: name.frame.maxY, width: textWidth, height: status.intrinsicContentSize.height)
    }
}

private final class Detail: UIViewController {
    let contact = ContactTitle()
    var composed = true
    var browser = ProcessInfo.processInfo.arguments.contains("--browser")
    var rows: [[String: Any]] = []
    var displayLink: CADisplayLink?
    var began = CACurrentMediaTime()
    var capturedHistory = false
    let report = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.title = "Robin Oak"
        navigationItem.titleView = contact
        navigationItem.style = browser ? .browser : .navigator
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "phone"), primaryAction: UIAction(title: "Call") { [weak self] _ in
            self?.report.text = "Call callback"
        }, menu: UIMenu(children: [UIAction(title: "Menu callback") { [weak self] _ in self?.report.text = "Menu callback" }]))
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Call menu"

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
        ])

        for (label, action) in [
            ("Browser", #selector(toggleStyle)), ("Plain", #selector(toggleTitle)),
            ("Large", #selector(toggleScale)), ("RTL", #selector(toggleDirection)),
            ("Narrow", #selector(toggleWidth)),
            ("Back item title", #selector(toggleBackItemTitle)), ("Count update", #selector(updateCount)),
            ("No back count", #selector(toggleCount)), ("Clear title", #selector(clearTitle)),
            ("Record", #selector(record)),
        ] {
            let button = UIButton(type: .system)
            button.setTitle(label, for: .normal)
            button.addTarget(self, action: action, for: .touchUpInside)
            stack.addArrangedSubview(button)
        }
        stack.addArrangedSubview(report)
        displayLink = CADisplayLink(target: self, selector: #selector(sample))
        displayLink?.add(to: .main, forMode: .common)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        record()
        if navigationController == nil { displayLink?.invalidate() }
    }

    @objc func toggleStyle() {
        browser.toggle()
        navigationItem.style = browser ? .browser : .navigator
        report.text = browser ? "Browser enabled" : "Navigator enabled"
    }

    @objc func toggleTitle() {
        composed.toggle()
        navigationItem.titleView = composed ? contact : nil
        report.text = composed ? "Composed title" : "Plain title"
    }

    @objc func toggleScale() {
        contact.scale = contact.scale == 1 ? 1.6 : 1
        contact.updateFonts()
        report.text = "Text scale \(contact.scale)"
    }

    @objc func toggleDirection() {
        let rtl = view.semanticContentAttribute != .forceRightToLeft
        if #available(iOS 17.0, *) {
            navigationController?.traitOverrides.layoutDirection = rtl ? .rightToLeft : .leftToRight
        }
        navigationController?.view.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        navigationController?.navigationBar.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        view.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        contact.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight
        report.text = rtl ? "RTL enabled" : "LTR enabled"
    }

    @objc func toggleWidth() {
        (navigationController?.parent as? ProbeContainer)?.toggleWidth()
    }

    @objc func toggleCount() {
        guard let predecessor = navigationController?.viewControllers.first else { return }
        predecessor.navigationItem.backButtonDisplayMode = predecessor.navigationItem.backButtonDisplayMode == .minimal ? .default : .minimal
    }

    @objc func toggleBackItemTitle() {
        guard let predecessor = navigationController?.viewControllers.first else { return }
        predecessor.navigationItem.backBarButtonItem = predecessor.navigationItem.backBarButtonItem == nil
            ? UIBarButtonItem(title: "3", style: .plain, target: nil, action: nil) : nil
    }

    @objc func updateCount() {
        guard let predecessor = navigationController?.viewControllers.first else { return }
        if let item = predecessor.navigationItem.backBarButtonItem {
            item.title = item.title == "3" ? "4" : "3"
        } else {
            predecessor.navigationItem.backButtonTitle = predecessor.navigationItem.backButtonTitle == "3" ? "4" : "3"
        }
    }

    @objc func clearTitle() {

        navigationItem.style = .navigator
        browser = false
        navigationItem.titleView = nil
        navigationItem.title = nil
        report.text = "Cleared"
    }

    @objc func record() {
        sample()
        let data = try! JSONSerialization.data(withJSONObject: rows, options: [.sortedKeys])
        try! data.write(to: output.appendingPathComponent("title-motion.json"))
        try! data.write(to: output.appendingPathComponent("title-motion-\(began).json"))
        report.text = "Recorded \(rows.count)"
    }

    @objc func sample() {
        guard let bar = navigationController?.navigationBar else { return }
        var labels: [[String: Any]] = []
        var buttons: [[String: Any]] = []
        func visit(_ parent: UIView) {
            if let label = parent as? UILabel, let text = label.text, !text.isEmpty {
                let layer = label.layer.presentation() ?? label.layer
                let root = view.window?.layer.presentation() ?? view.window?.layer
                labels.append(["text": text, "frame": rect(layer.convert(layer.bounds, to: root)), "alpha": layer.opacity])
            }
            if let button = parent as? UIButton {
                let layer = button.layer.presentation() ?? button.layer
                let root = view.window?.layer.presentation() ?? view.window?.layer
                buttons.append([
                    "label": button.accessibilityLabel ?? "", "frame": rect(layer.convert(layer.bounds, to: root)),
                    "highlighted": button.isHighlighted, "enabled": button.isEnabled,
                    "imageFrame": rect(button.imageView?.frame ?? .zero),
                    "titleFrame": rect(button.titleLabel?.frame ?? .zero),
                ])
            }
            for child in parent.subviews { visit(child) }
        }
        visit(bar)
        var windowLabels: [[String: Any]] = []
        func visitWindow(_ parent: UIView) {
            if let label = parent as? UILabel, let text = label.text, !text.isEmpty {
                let layer = label.layer.presentation() ?? label.layer
                let root = parent.window?.layer.presentation() ?? parent.window?.layer
                windowLabels.append(["text": text, "frame": rect(layer.convert(layer.bounds, to: root)), "alpha": layer.opacity])
            }
            for child in parent.subviews { visitWindow(child) }
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let scene = scene as? UIWindowScene else { continue }
            for window in scene.windows { visitWindow(window) }
        }

        if !capturedHistory && windowLabels.contains(where: {
            guard let text = $0["text"] as? String, let frame = $0["frame"] as? [CGFloat] else { return false }
            return (text == "3" || text == "Local chat lab") && frame[2] > 150 && frame[1] > 75 && frame[1] < 150
        }), let window = view.window {
            capturedHistory = true
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                for scene in UIApplication.shared.connectedScenes {
                    guard let scene = scene as? UIWindowScene else { continue }
                    for candidate in scene.windows.sorted(by: { $0.windowLevel < $1.windowLevel }) {
                        candidate.drawHierarchy(in: candidate.bounds, afterScreenUpdates: false)
                    }
                }
            }
            try? image.pngData()?.write(to: output.appendingPathComponent("history-\(began).png"))
        }

        let layer = contact.layer.presentation() ?? contact.layer
        let root = view.window?.layer.presentation() ?? view.window?.layer
        rows.append([
            "t": CACurrentMediaTime() - began, "browser": browser, "composed": composed,
            "attached": contact.window != nil, "identity": String(describing: Unmanaged.passUnretained(contact).toOpaque()),
            "contact": rect(layer.convert(layer.bounds, to: root)), "labels": labels, "windowLabels": windowLabels,
            "buttons": buttons,
            "bar": rect(bar.convert(bar.bounds, to: nil)), "style": navigationItem.style.rawValue,
            "destination": navigationController?.viewControllers.first?.navigationItem.title ?? "",
            "backTitle": navigationController?.viewControllers.first?.navigationItem.backButtonTitle ?? "",
            "backItemTitle": navigationController?.viewControllers.first?.navigationItem.backBarButtonItem?.title ?? "",
        ])
    }
}

private final class Root: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Local chat lab"
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--back-representation") {
            let item = UIBarButtonItem(title: "3", style: .plain, target: nil, action: nil)
            item.menuRepresentation = UIAction(title: title ?? "") { _ in
                try? Data("representation action invoked".utf8)
                    .write(to: output.appendingPathComponent("representation-action.txt"))
            }
            navigationItem.backBarButtonItem = item
        } else if arguments.contains("--back-image") {
            navigationItem.backBarButtonItem = UIBarButtonItem(
                image: UIImage(systemName: "3"), style: .plain, target: nil, action: nil
            )
        } else if arguments.contains("--back-item") {
            navigationItem.backBarButtonItem = UIBarButtonItem(title: "3", style: .plain, target: nil, action: nil)
        } else if !arguments.contains("--native-back") {
            navigationItem.backButtonTitle = "3"
        }
        let button = UIButton(type: .system)
        button.setTitle("Open title probe", for: .normal)
        button.addTarget(self, action: #selector(open), for: .touchUpInside)
        button.frame = CGRect(x: 50, y: 200, width: 220, height: 48)
        view.addSubview(button)
    }

    @objc func open() {
        if ProcessInfo.processInfo.arguments.contains("--depth-three") {
            let prior = UIViewController()
            prior.title = "Archive"
            prior.view.backgroundColor = .systemBackground
            prior.navigationItem.backButtonTitle = "3"
            navigationController?.setViewControllers([self, prior], animated: false)
        }
        navigationController?.pushViewController(Detail(), animated: true)
    }
}

@main
private final class App: UIResponder, UIApplicationDelegate {
}

private final class ProbeContainer: UIViewController {
    let navigation = UINavigationController(rootViewController: Root())
    var wide: NSLayoutConstraint!
    var narrow: NSLayoutConstraint!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground
        addChild(navigation)
        view.addSubview(navigation.view)
        navigation.view.translatesAutoresizingMaskIntoConstraints = false
        wide = navigation.view.widthAnchor.constraint(equalTo: view.widthAnchor)
        narrow = navigation.view.widthAnchor.constraint(equalToConstant: 280)
        NSLayoutConstraint.activate([
            navigation.view.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            navigation.view.topAnchor.constraint(equalTo: view.topAnchor),
            navigation.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wide,
        ])
        navigation.didMove(toParent: self)
    }

    func toggleWidth() {
        let wasNarrow = narrow.isActive
        NSLayoutConstraint.deactivate([wasNarrow ? narrow! : wide!])
        NSLayoutConstraint.activate([wasNarrow ? wide! : narrow!])
    }
}

final class TitleScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = ProbeContainer()
        self.window = window
        window.makeKeyAndVisible()
    }
}

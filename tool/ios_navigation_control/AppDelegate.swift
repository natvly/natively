import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UINavigationControllerDelegate, UIGestureRecognizerDelegate {
    var window: UIWindow?
    // iOS 27 requires the scene lifecycle; the scene delegate installs these.
    var pendingRoot: UIViewController?
    var afterWindow: (() -> Void)?
    private var mode = "visible"
    private var customEdge: UIScreenEdgePanGestureRecognizer?
    private var capturedReference = false

    private func contentPopGesture(in navigationController: UINavigationController) -> UIGestureRecognizer? {
        if #available(iOS 26.0, *) {
            return navigationController.interactiveContentPopGestureRecognizer
        }
        return nil
    }

    private func beginInteractiveReferenceCapture(in navigationController: UINavigationController) {
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self, weak navigationController] timer in
            guard let self, let navigationController, let window = self.window else {
                timer.invalidate()
                return
            }
            guard !self.capturedReference,
                  let transition = navigationController.transitionCoordinator,
                  transition.isInteractive,
                  transition.percentComplete >= 0.25 else { return }

            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
            }
            let documents = FileManager.default.urls(for: .documentDirectory,
                                                     in: .userDomainMask)[0]
            let imageURL = documents.appendingPathComponent("uikit18-held-pop.png")
            let metadataURL = documents.appendingPathComponent("uikit18-held-pop.txt")
            do {
                try image.pngData()?.write(to: imageURL)
                try "progress=\(transition.percentComplete)\n".write(
                    to: metadataURL, atomically: true, encoding: .utf8)
                self.capturedReference = true
                timer.invalidate()
            } catch {
                NSLog("CONTROL_VISUAL_CAPTURE_FAILED %@", String(describing: error))
            }
        }
    }
    @objc private func customPanChanged(_ recognizer: UIPanGestureRecognizer) {
        NSLog("CONTROL_PAN state=%ld x=%f", recognizer.state.rawValue, Double(recognizer.translation(in: recognizer.view).x))
    }
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        NSLog("CONTROL_SHOULD_BEGIN class=%@", NSStringFromClass(type(of: gestureRecognizer)))
        return true
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        NSLog("CONTROL_RECEIVE class=%@ x=%f", NSStringFromClass(type(of: gestureRecognizer)), Double(touch.location(in: gestureRecognizer.view).x))
        return true
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        NSLog("CONTROL_SIMULTANEOUS %@ %@", NSStringFromClass(type(of: gestureRecognizer)), NSStringFromClass(type(of: otherGestureRecognizer)))
        return true
    }
    @objc private func customEdgeChanged(_ recognizer: UIScreenEdgePanGestureRecognizer) {
        NSLog("CONTROL_CUSTOM_EDGE state=%ld x=%f", recognizer.state.rawValue, Double(recognizer.translation(in: recognizer.view).x))
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-managed-appbar-reference") {
            let reference = ManagedAppBarReferenceController()
            pendingRoot = UINavigationController(rootViewController: reference)
            return true
        }
        let captureReference = ProcessInfo.processInfo.arguments.contains("-capture-interactive-reference")
        if captureReference { application.isIdleTimerDisabled = true }
        let root = UIViewController()
        root.title = "root"
        root.view.backgroundColor = .white
        let rootButton = UIButton(type: .system)
        rootButton.setTitle("UIKit Control Root", for: .normal)
        rootButton.frame = CGRect(x: 80, y: 350, width: 260, height: 80)
        root.view.addSubview(rootButton)
        let pagingReference = ProcessInfo.processInfo.arguments.contains("-paging-reference")
        let detail: UIViewController = pagingReference ? PagingReferenceController() : UIViewController()
        detail.title = "detail"
        detail.view.backgroundColor = .white
        let detailButton = UIButton(type: .system)
        detailButton.setTitle("UIKit Control Detail", for: .normal)
        detailButton.frame = CGRect(x: 80, y: 350, width: 260, height: 80)
        if !pagingReference { detail.view.addSubview(detailButton) }
        let nav = UINavigationController(rootViewController: root)
        nav.delegate = self
        let hidden = ProcessInfo.processInfo.arguments.contains("-hidden")
        let chromeless = ProcessInfo.processInfo.arguments.contains("-chromeless")
        let extended = ProcessInfo.processInfo.arguments.contains("-extended")
        mode = hidden ? "hidden" : extended ? "extended" : chromeless ? "chromeless" : "visible"
        if chromeless || extended {
            root.title = nil
            detail.title = nil
            root.navigationItem.hidesBackButton = true
            detail.navigationItem.hidesBackButton = true
            let appearance = UINavigationBarAppearance()
            appearance.configureWithTransparentBackground()
            nav.navigationBar.standardAppearance = appearance
            nav.navigationBar.scrollEdgeAppearance = appearance
            nav.navigationBar.compactAppearance = appearance
            nav.navigationBar.compactScrollEdgeAppearance = appearance
            nav.navigationBar.isTranslucent = true
        }
        if extended {
            root.edgesForExtendedLayout = .all
            detail.edgesForExtendedLayout = .all
            root.extendedLayoutIncludesOpaqueBars = true
            detail.extendedLayoutIncludesOpaqueBars = true
        }
        nav.setNavigationBarHidden(hidden, animated: false)
        if ProcessInfo.processInfo.arguments.contains("-custom") {
            nav.setNavigationBarHidden(true, animated: false)
            let edge = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(customEdgeChanged(_:)))
            edge.edges = .left
            edge.delegate = self
            let pan = UIPanGestureRecognizer(target: self, action: #selector(customPanChanged(_:)))
            pan.delegate = self
            nav.view.addGestureRecognizer(pan)
            nav.view.addGestureRecognizer(edge)
            NSLog("CONTROL_CUSTOM_INSTALLED enabled=%@ edges=%lu", String(edge.isEnabled), UInt(edge.edges.rawValue))
            customEdge = edge
            nav.interactivePopGestureRecognizer?.isEnabled = false
            contentPopGesture(in: nav)?.isEnabled = false
        }
        rootButton.addAction(UIAction { [weak self, weak nav] _ in
            guard let nav else { return }
            if ProcessInfo.processInfo.arguments.contains("-ControlNavigationBench") {
                NSLog("CONTROL_BENCH_CALLBACK_US %lld", Int64(Date().timeIntervalSince1970 * 1_000_000))
            }
            nav.pushViewController(detail, animated: true)
            self?.report("afterPush", nav)
        }, for: .touchUpInside)
        pendingRoot = nav
        if captureReference {
            afterWindow = { [weak self] in
                nav.pushViewController(detail, animated: false)
                self?.beginInteractiveReferenceCapture(in: nav)
            }
        }
        NSLog("CONTROL mode=%@ hidden=%@ count=%d bar=%@ edge=%@ content=%@", mode, String(hidden), nav.viewControllers.count,
              String(nav.isNavigationBarHidden), String(describing: nav.interactivePopGestureRecognizer?.isEnabled),
              String(describing: contentPopGesture(in: nav)?.isEnabled))
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = ControlSceneDelegate.self
        return configuration
    }

    private func report(_ phase: String, _ nav: UINavigationController) {
        let edge = nav.interactivePopGestureRecognizer
        let content = contentPopGesture(in: nav)
        NSLog("CONTROL_STATE mode=%@ phase=%@ hidden=%@ barHidden=%@ count=%d topDetail=%@ interactive=%@ edgeExists=%@ edgeEnabled=%@ edgeAttached=%@ edgeDelegate=%@ edgeState=%d contentExists=%@ contentEnabled=%@ contentAttached=%@ contentDelegate=%@ contentState=%d",
              mode, phase, String(nav.isNavigationBarHidden), String(nav.navigationBar.isHidden), nav.viewControllers.count,
              String(nav.topViewController === nav.viewControllers.last && nav.viewControllers.count == 2), String(describing: nav.transitionCoordinator?.isInteractive),
              String(edge != nil), String(describing: edge?.isEnabled), String(edge?.view === nav.view), String(edge?.delegate != nil), edge?.state.rawValue ?? -1,
              String(content != nil), String(describing: content?.isEnabled), String(content?.view === nav.view), String(content?.delegate != nil), content?.state.rawValue ?? -1)
        if let top = nav.topViewController, let window = window {
            nav.view.layoutIfNeeded()
            top.view.layoutIfNeeded()
            let button = top.view.subviews.compactMap { $0 as? UIButton }.first
            let contentFrame = button.map { top.view.convert($0.frame, to: window) } ?? .null
            NSLog("CONTROL_GEOMETRY mode=%@ phase=%@ navBounds=%@ barFrame=%@ topFrame=%@ topBounds=%@ safeArea=%@ additionalSafeArea=%@ contentFrame=%@",
                  mode, phase, String(describing: nav.view.bounds), String(describing: nav.navigationBar.frame),
                  String(describing: top.view.frame), String(describing: top.view.bounds),
                  String(describing: top.view.safeAreaInsets), String(describing: top.additionalSafeAreaInsets),
                  String(describing: contentFrame))
        }
    }

    func navigationController(_ navigationController: UINavigationController,
                              willShow viewController: UIViewController, animated: Bool) {
        report("willShow", navigationController)
    }

    func navigationController(_ navigationController: UINavigationController,
                              didShow viewController: UIViewController, animated: Bool) {
        report("didShow", navigationController)
    }
}


/// Independent controller-managed UIKit reference; no Natively layout or host.
private final class ManagedAppBarReferenceController: UIViewController {
    private let scroll = UIScrollView()
    private let content = UIStackView()
    private var activations = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.title = "Native actions"
        navigationItem.rightBarButtonItems = [
            makeItem("arrow.left", label: "Back action", enabled: true),
            makeItem("checkmark", label: "Check action", enabled: false),
            makeItem("square.and.arrow.down", label: "Save action", enabled: true)
        ]
        if ProcessInfo.processInfo.arguments.contains("-resolved-title-appearance") {
            let appearance = UINavigationBarAppearance()
            appearance.titleTextAttributes = [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label]
            navigationItem.standardAppearance = appearance
            navigationItem.scrollEdgeAppearance = appearance.copy() as? UINavigationBarAppearance
        }
        if ProcessInfo.processInfo.arguments.contains("-title-attributes-only") {
            navigationController?.navigationBar.titleTextAttributes = [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label]
        }
        if ProcessInfo.processInfo.arguments.contains("-rtl-container") {
            navigationController?.view.semanticContentAttribute = .forceRightToLeft
        }
        if ProcessInfo.processInfo.arguments.contains("-rtl-bar") {
            navigationController?.navigationBar.semanticContentAttribute = .forceRightToLeft
        }

        content.axis = .vertical
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -16),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -32)
        ])
        for title in ["IconButton and AppBar", "Taps: 0 / long: 0 / callback: 0", "Rebuilds: 0"] {
            let label = UILabel()
            label.text = title
            content.addArrangedSubview(label)
        }
        for title in ["Reorder actions", "Replace callback", "Rebuild parent", "Toggle selection", "Toggle enabled", "Change tint", "Change direction"] {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            content.addArrangedSubview(button)
        }
        let push = UIButton(type: .system)
        push.setTitle("Push reference page", for: .normal)
        push.addTarget(self, action: #selector(pushReference), for: .touchUpInside)
        content.insertArrangedSubview(push, at: 0)

        let spacer = UIView()
        spacer.heightAnchor.constraint(equalToConstant: 700).isActive = true
        content.addArrangedSubview(spacer)
        setContentScrollView(scroll, for: .top)
    }

    @objc private func pushReference() {
        let detail = ManagedAppBarReferenceController()
        detail.loadViewIfNeeded()
        detail.navigationItem.title = "Reference detail"
        navigationController?.pushViewController(detail, animated: true)
    }

    private func makeItem(_ symbol: String, label: String, enabled: Bool) -> UIBarButtonItem {
        let item = UIBarButtonItem(image: UIImage(systemName: symbol), style: .plain,
                                  target: self, action: #selector(activate))
        item.accessibilityLabel = label
        item.isEnabled = enabled
        return item
    }

    @objc private func activate() {
        activations += 1
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if ProcessInfo.processInfo.arguments.contains("-allocated-safe-viewport") {
            scroll.contentInsetAdjustmentBehavior = .never
            scroll.frame = view.bounds.inset(by: view.safeAreaInsets)
        } else {
            scroll.frame = view.bounds
        }
        NSLog("MANAGED_REFERENCE safe=%@ bar=%@ scroll=%@ observed=%@ adjusted=%@ offset=%@ behavior=%ld items=%ld",
              String(describing: view.safeAreaInsets),
              String(describing: navigationController?.navigationBar.frame), String(describing: scroll.frame),
              String(describing: contentScrollView(for: .top)), String(describing: scroll.adjustedContentInset),
              String(describing: scroll.contentOffset), scroll.contentInsetAdjustmentBehavior.rawValue,
              navigationItem.rightBarButtonItems?.count ?? 0)
    }
}

/// Creates the window for the root the app delegate prepared at launch.
final class ControlSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene,
              let app = UIApplication.shared.delegate as? AppDelegate else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = app.pendingRoot
        self.window = window
        app.window = window
        window.makeKeyAndVisible()
        app.afterWindow?()
        app.afterWindow = nil
    }
}

private final class PagingReferenceController: UIViewController, UIScrollViewDelegate {
    private let pager = UIScrollView()
    private let pageLabel = UILabel()
    private let accessibilityNext = UIButton(type: .system)
    private let pages = (0..<4).map { _ in UIScrollView() }
    private var positioned = false

    override func viewDidLoad() {
        super.viewDidLoad()
        pager.isPagingEnabled = true
        pager.contentInsetAdjustmentBehavior = .never
        pager.delegate = self
        view.addSubview(pager)
        view.addSubview(pageLabel)
        accessibilityNext.setTitle("Accessibility next page", for: .normal)
        accessibilityNext.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let accepted = self.pager.accessibilityScroll(.left)
            self.accessibilityNext.accessibilityValue = accepted ? "Handled" : "Unhandled"
        }, for: .touchUpInside)
        view.addSubview(accessibilityNext)
        for (index, page) in pages.enumerated() {
            page.backgroundColor = index.isMultiple(of: 2) ? .systemGreen : .systemCyan
            page.contentInsetAdjustmentBehavior = .never
            pager.addSubview(page)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let top = view.safeAreaInsets.top
        pageLabel.frame = CGRect(x: 16, y: top, width: 160, height: 32)
        accessibilityNext.frame = CGRect(x: 160, y: top, width: 250, height: 44)
        pager.frame = CGRect(x: 0, y: top + 82, width: view.bounds.width,
                             height: view.bounds.height - top - 116)
        let size = pager.bounds.size
        pager.contentSize = CGSize(width: size.width * CGFloat(pages.count), height: size.height)
        for (index, page) in pages.enumerated() {
            page.frame = CGRect(x: CGFloat(index) * size.width, y: 0,
                                width: size.width, height: size.height)
            page.contentSize = CGSize(width: size.width, height: size.height + 400)
        }
        if !positioned, size.width > 0 {
            positioned = true
            pager.contentOffset.x = 2 * size.width
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView.bounds.width > 0 else { return }
        pageLabel.text = String(format: "UIKit page %.3f", scrollView.contentOffset.x / scrollView.bounds.width)
    }
}

import UIKit

final class Probe: UIViewController {
    let scroll = UIScrollView()
    let heading = UILabel()
    let search = UISearchController(searchResultsController: UIViewController())
    let output = URL(fileURLWithPath: "/tmp/composition-title-probe/output")
    var rows: [[String: Any]] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        scroll.frame = view.bounds
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.contentSize = CGSize(width: view.bounds.width, height: 2400)
        let body = UILabel(frame: CGRect(x: 20, y: 0, width: 300, height: 2400))
        body.numberOfLines = 0
        body.text = (0..<100).map { "Message \($0)" }.joined(separator: "\n")
        scroll.addSubview(body)
        view.addSubview(scroll)
        setContentScrollView(scroll, for: .top)
        heading.text = "Composed heading"
        heading.sizeToFit()
        navigationItem.titleView = heading
        for side in [true, false] {
            let b = UIButton(type: .system)
            var c = UIButton.Configuration.filled()
            c.title = side ? "AB" : "Inbox 100"
            b.configuration = c
            let item = UIBarButtonItem(customView: b)
            if side { navigationItem.leftBarButtonItem = item }
            else { navigationItem.rightBarButtonItem = item }
        }
        navigationItem.searchController = search
        navigationItem.preferredSearchBarPlacement = .integratedButton
        navigationItem.searchBarPlacementAllowsToolbarIntegration = true
        navigationItem.largeTitleDisplayMode = .always
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.search.isActive = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.search.isActive = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { self.step(0) }
    }

    func capture(_ phase: String) {
        let bar = navigationController!.navigationBar
        try! FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let image = UIGraphicsImageRenderer(bounds: view.window!.bounds).image { _ in
            view.window!.drawHierarchy(in: view.window!.bounds, afterScreenUpdates: true)
        }
        try! image.pngData()!.write(to: output.appendingPathComponent(phase + ".png"))
        var labels: [[String: Any]] = []
        func walk(_ v: UIView) {
            if let l = v as? UILabel, l.text == "Workspace" {
                labels.append(["text": l.text!, "frame": NSCoder.string(for: l.frame), "alpha": l.alpha, "hidden": l.isHidden])
            }
            v.subviews.forEach(walk)
        }
        walk(bar)
        rows.append(["phase": phase, "barHeight": bar.bounds.height, "labels": labels])
        try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys]).write(to: output.appendingPathComponent("geometry.json"))
    }

    func step(_ n: Int) {
        switch n {
        case 0:
            navigationItem.titleView = nil
            navigationItem.largeTitleDisplayMode = .always
            navigationItem.title = "Workspace"
            navigationController!.navigationBar.prefersLargeTitles = true
        case 1:
            scroll.setContentOffset(CGPoint(x: 0, y: -scroll.adjustedContentInset.top), animated: false)
        case 2:
            capture("expanded")
            scroll.setContentOffset(CGPoint(x: 0, y: 400), animated: true)
        case 3:
            capture("collapsed")
            navigationItem.titleView = nil
            navigationItem.largeTitleDisplayMode = .always
            navigationItem.title = "Workspace"
            navigationItem.__attributedSubtitle = nil
            navigationItem.__largeAttributedSubtitle = nil
            navigationItem.subtitle = nil
            navigationItem.largeSubtitle = nil
        case 4:
            capture("collapsed-reapplied")
            return
        default: return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.step(n + 1) }
    }
}

final class Delegate: UIResponder, UIApplicationDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
}
final class Scene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        let window = UIWindow(windowScene: scene as! UIWindowScene)
        let navigation = UINavigationController(rootViewController: Probe())
        navigation.navigationBar.prefersLargeTitles = true
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        self.window = window
    }
}
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(Delegate.self))

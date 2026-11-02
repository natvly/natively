import UIKit

func trace(_ text: String) {
    print(text)
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("review.log")
    let previous = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    try? (previous + "\n" + text).write(to: url, atomically: true, encoding: .utf8)
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = ControlSceneDelegate.self
        return configuration
    }
}

final class ControlSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let navigation = UINavigationController(rootViewController: CorrectionNativePage())
        navigation.overrideUserInterfaceStyle = .unspecified
        if UserDefaults.standard.string(forKey: "mode")?.contains("rtl") == true { navigation.view.semanticContentAttribute = .forceRightToLeft }
        navigation.navigationBar.prefersLargeTitles = true
        if UserDefaults.standard.string(forKey: "mode")?.contains("large") == true { navigation.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge }
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
    }
}

final class CorrectionNativePage: UIViewController, UISearchControllerDelegate, UISearchBarDelegate {
    let origin = UIScrollView()
    let results = CorrectionNativeResults()
    lazy var search = UISearchController(searchResultsController: results)
    var dark = false
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        view.addSubview(origin)
        origin.contentInsetAdjustmentBehavior = .automatic
        setContentScrollView(origin, for: .top)
        for i in 0..<40 {
            let row = UILabel(); row.text = "Page \(i)"; row.textAlignment = .center
            row.frame = CGRect(x:0,y:CGFloat(i)*120,width:440,height:120)
            row.backgroundColor = UIColor(red:CGFloat(0x30+i*23%200)/255,green:CGFloat(0x60+i*13%150)/255,blue:CGFloat(0x90)/255,alpha:1)
            origin.addSubview(row)
        }
        title = "Chats"
        if #available(iOS 26.0, *) { navigationItem.subtitle = "3 unread chats" }
        navigationItem.largeTitleDisplayMode = .always
        definesPresentationContext = true
        search.delegate = self
        search.searchBar.delegate = self
        search.searchBar.placeholder = "Search for anything"
        search.showsSearchResultsController = true
        search.obscuresBackgroundDuringPresentation = false
        navigationItem.searchController = search
        if #available(iOS 26.0, *) {
            navigationItem.preferredSearchBarPlacement = .integratedButton
            navigationItem.searchBarPlacementAllowsToolbarIntegration = UserDefaults.standard.string(forKey: "mode")?.contains("automatic") ?? false
        }
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Open search", primaryAction: UIAction { [weak self] _ in self?.search.isActive = true })
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Theme", primaryAction: UIAction { [weak self] _ in
            guard let self else { return }; self.dark.toggle(); self.navigationController?.overrideUserInterfaceStyle = self.dark ? .dark : .light
        })
        let reverse = UIButton(type: .system)
        reverse.setTitle("Reverse opening", for: .normal)
        reverse.frame = CGRect(x: 0, y: 0, width: 440, height: 44)
        reverse.addAction(UIAction { [weak self] _ in
            self?.search.isActive = true
            // Test input only, matched to the existing lifecycle fixture's interruption.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in self?.search.isActive = false }
        }, for: .touchUpInside)
        origin.addSubview(reverse)
        results.close = { [weak self] in self?.search.isActive = false }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        origin.frame = view.bounds
        origin.contentSize = CGSize(width:view.bounds.width,height:4800)
        for child in origin.subviews { child.frame.size.width = view.bounds.width }
    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) { searchBar.resignFirstResponder(); trace("REFERENCE submit=\(searchBar.text ?? "")") }
    func didPresentSearchController(_ searchController: UISearchController) { trace("REFERENCE active=true") }
    func didDismissSearchController(_ searchController: UISearchController) { trace("REFERENCE active=false") }
}
final class CorrectionNativeResults: UIViewController {
    let scroll = UIScrollView()
    let closeButton = UIButton(type:.system)
    var close: (() -> Void)?
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.keyboardDismissMode = .onDrag
        view.addSubview(scroll)
        closeButton.setTitle("Close search", for:.normal)
        closeButton.addAction(UIAction { [weak self] _ in self?.close?() }, for:.touchUpInside)
        scroll.addSubview(closeButton)
        for i in 0..<40 {
            let row = UILabel()
            row.text = "Result \(i)"; row.textAlignment = .center
            row.backgroundColor = UIColor(red:CGFloat(0x30+i*23%200)/255, green:CGFloat(0x60+i*13%150)/255, blue:CGFloat(0x90)/255, alpha:1)
            row.tag = 100+i; scroll.addSubview(row)
        }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        scroll.frame = view.bounds
        let top = view.safeAreaInsets.top
        closeButton.frame = CGRect(x:0,y:top,width:view.bounds.width,height:27)
        for i in 0..<40 { scroll.viewWithTag(100+i)?.frame = CGRect(x:0,y:top+27+CGFloat(i)*120,width:view.bounds.width,height:120) }
        scroll.contentSize = CGSize(width:view.bounds.width,height:top+27+40*120+view.safeAreaInsets.bottom)
        trace("REFERENCE bounds=\(view.bounds) safe=\(view.safeAreaInsets) scroll=\(scroll.frame) offset=\(scroll.contentOffset) adjusted=\(scroll.adjustedContentInset)")
    }
}

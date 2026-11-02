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
        let navigation = UINavigationController(rootViewController: UserDefaults.standard.string(forKey: "mode")?.hasPrefix("correction") == true ? CorrectionNativePage() : DocumentsController())
        navigation.overrideUserInterfaceStyle = UserDefaults.standard.string(forKey: "mode")?.hasPrefix("correction") == true ? .unspecified : (UserDefaults.standard.string(forKey: "mode")?.contains("dark") == true ? .dark : .light)
        if UserDefaults.standard.string(forKey: "mode")?.contains("rtl") == true { navigation.view.semanticContentAttribute = .forceRightToLeft }
        navigation.navigationBar.prefersLargeTitles = !(UserDefaults.standard.string(forKey: "mode")?.hasPrefix("titlefield") == true)
        if UserDefaults.standard.string(forKey: "mode")?.contains("large") == true { navigation.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge }
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
    }
}

private let documents = [("Annual report", "Finance · Updated today"), ("Product roadmap", "Planning · Updated yesterday"), ("Travel itinerary", "Personal · Updated Monday"), ("Team handbook", "People · Updated last week"), ("Research notes", "Research · Updated last week"), ("Meeting summary", "Planning · Updated last month")]

final class DocumentsController: UITableViewController, UISearchResultsUpdating, UISearchControllerDelegate, UISearchBarDelegate {
    let results = ResultsController()
    lazy var search = UISearchController(searchResultsController: results)
    let entryBar = UISearchBar()
    var status = "Your workspace"
    var activations = 0
    var submissions = 0
    var mode: String { UserDefaults.standard.string(forKey: "mode") ?? "integrated" }

    func position(for bar: UIBarPositioning) -> UIBarPosition {
        if mode.contains("position-any") { return .any }
        if mode.contains("position-attached") { return .topAttached }
        return .top
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Documents"
        if #available(iOS 26.0, *) { navigationItem.subtitle = "Personal workspace" }
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "house"), primaryAction: UIAction { [weak self] _ in self?.status = "Home selected"; self?.tableView.reloadData() })
        navigationItem.leftBarButtonItem?.accessibilityLabel = "Home"
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "plus"), primaryAction: UIAction { [weak self] _ in self?.status = "New selected"; self?.tableView.reloadData() })
        navigationItem.rightBarButtonItem?.accessibilityLabel = "New"
        definesPresentationContext = true
        search.delegate = self
        search.searchBar.delegate = self
        search.searchResultsUpdater = self
        search.searchBar.placeholder = "Search documents"
        search.showsSearchResultsController = true
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.searchTextField.accessibilityIdentifier = "Query"
        if mode.hasPrefix("titlefield") {
            title = nil
            if #available(iOS 26.0, *) { navigationItem.subtitle = nil }
            navigationItem.largeTitleDisplayMode = .never
            if mode.hasPrefix("titlefield-entry") {
                entryBar.placeholder = "Search documents"
                entryBar.delegate = self
                if mode.contains("minimal") { entryBar.searchBarStyle = .minimal }
                if mode.contains("fit") { entryBar.sizeToFit() }
                if mode.contains("autolayout") { entryBar.translatesAutoresizingMaskIntoConstraints = false }
                entryBar.searchTextField.accessibilityIdentifier = "Entry query"
                navigationItem.titleView = entryBar
            } else { navigationItem.titleView = search.searchBar }
        } else {
            if !mode.hasPrefix("custom") { navigationItem.searchController = search }
            if #available(iOS 26.0, *) {
                navigationItem.searchBarPlacementAllowsToolbarIntegration = false
                navigationItem.preferredSearchBarPlacement = mode.hasPrefix("icon") || mode == "ordered" ? .integratedButton : (mode.hasPrefix("stacked") ? .stacked : .integrated)
                if mode == "ordered" {
                    let item = navigationItem.searchBarPlacementBarButtonItem
                    navigationItem.rightBarButtonItems = [navigationItem.rightBarButtonItem!, item, UIBarButtonItem(image: UIImage(systemName: "star"), primaryAction: UIAction { _ in })]
                }
            }
            if mode.hasPrefix("stacked-first") {
                title = nil
                if #available(iOS 26.0, *) { navigationItem.subtitle = nil }
                navigationItem.largeTitleDisplayMode = .never
            }
            if mode == "centered" {
                if #available(iOS 26.0, *) {
                    navigationItem.style = .browser
                    navigationItem.preferredSearchBarPlacement = .integratedCentered
                }
            }
            navigationItem.hidesSearchBarWhenScrolling = false
        }
        if mode.hasPrefix("custom") {
            // No managed-item configuration for the independent direct reference.
            navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "magnifyingglass"), primaryAction: UIAction { [weak self] _ in self?.presentSearch() })
            navigationItem.leftBarButtonItem?.accessibilityLabel = "Open search"
        }
        results.selected = { [weak self] title in
            self?.activations += 1
            self?.status = "Opened \(title)"
            trace("REVIEW activation count=\(self?.activations ?? -1) query=\(self?.search.searchBar.text ?? "")")
            self?.tableView.reloadData()
            self?.search.isActive = false
        }
    }
    func searchBarShouldBeginEditing(_ searchBar: UISearchBar) -> Bool {
        trace("REVIEW shouldBegin mode=\(mode) active=\(search.isActive) responder=\(searchBar.searchTextField.isFirstResponder)")
        if searchBar === entryBar {
            (navigationController ?? self).present(search, animated: true)
            return false
        }
        if mode == "titlefield-activate" { search.isActive = true }
        return true
    }
    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        trace("REVIEW didBegin mode=\(mode) active=\(search.isActive) presenter=\(String(describing: search.presentingViewController))")
    }
    func presentSearchController(_ searchController: UISearchController) {
        trace("OPTIONS delegate present mode=\(mode)")
        if mode.hasPrefix("titlefield") { present(searchController, animated: true) }

    }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        submissions += 1
        if mode.contains("fonttrace") {
            let editor = search.searchBar.searchTextField
            trace("FONT category=\(editor.traitCollection.preferredContentSizeCategory.rawValue) app=\(UIApplication.shared.preferredContentSizeCategory.rawValue)")
            trace("FONT native=\(String(describing: editor.font)) attributes=\(editor.defaultTextAttributes)")
        }
        trace("REVIEW submission count=\(submissions) query=\(searchBar.text ?? "")")
        searchBar.resignFirstResponder()
    }
    func didPresentSearchController(_ searchController: UISearchController) { trace("OPTIONS didPresent mode=\(mode)") }
    func didDismissSearchController(_ searchController: UISearchController) {
        trace("REVIEW completedDismiss mode=\(mode) active=\(searchController.isActive) presenter=\(String(describing: searchController.presentingViewController)) count=\(activations)")
    }
    func presentSearch() {
        if mode.hasPrefix("custom") { navigationController!.present(search, animated: true) }
        else { search.isActive = true }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if #available(iOS 26.0, *) {
            trace("REVIEW title=\(title ?? "nil") titleView=\(String(describing: navigationItem.titleView?.bounds)) leading=\(String(describing: navigationItem.leftBarButtonItem?.title)) mode=\(mode) placement=\(navigationItem.searchBarPlacement.rawValue) nav=\(navigationController!.navigationBar.bounds) field=\(search.searchBar.frame) entry=\(entryBar.convert(entryBar.bounds, to: nil)) visible=\(entryBar.searchTextField.convert(entryBar.searchTextField.bounds, to: nil)) active=\(search.isActive) trait=\(traitCollection.preferredContentSizeCategory.rawValue)")
        }
    }
    func updateSearchResults(for searchController: UISearchController) {
        entryBar.text = searchController.searchBar.text
        results.query = searchController.searchBar.text ?? ""
        results.tableView.reloadData()
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { documents.count + 1 }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        if indexPath.row == 0 { cell.textLabel?.text = status }
        else { let document = documents[indexPath.row - 1]; cell.textLabel?.text = document.0; cell.detailTextLabel?.text = document.1 }
        return cell
    }
}

final class ResultsController: UITableViewController {
    var query = ""
    var selected: ((String) -> Void)?
    var filtered: [(String, String)] { documents.filter { query.isEmpty || $0.0.localizedCaseInsensitiveContains(query) } }
    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.accessibilityIdentifier = "Search results"
        tableView.keyboardDismissMode = .onDrag
        view.backgroundColor = .systemBackground
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { filtered.count }
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let document = filtered[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.textLabel?.text = document.0
        cell.detailTextLabel?.text = document.1
        cell.accessibilityLabel = document.0
        cell.accessibilityTraits = .button
        return cell
    }
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) { selected?(filtered[indexPath.row].0) }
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
        if UserDefaults.standard.string(forKey: "mode") == "correction-direct" {
            title = nil
            if #available(iOS 26.0, *) { navigationItem.subtitle = nil }
            navigationItem.largeTitleDisplayMode = .never
            navigationController?.navigationBar.prefersLargeTitles = false
            let entry = UISearchBar()
            entry.delegate = self
            entry.placeholder = "Search for anything"
            navigationItem.titleView = entry
        } else { navigationItem.searchController = search }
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
    func position(for bar: UIBarPositioning) -> UIBarPosition { .topAttached }
    func searchBarShouldBeginEditing(_ searchBar: UISearchBar) -> Bool {
        if searchBar !== search.searchBar {
            navigationController!.present(search, animated: true)
            return false
        }
        return true
    }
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
        scroll.keyboardDismissMode = UserDefaults.standard.string(forKey:"keyboardPolicy") == "interactive" ? .interactive : UserDefaults.standard.string(forKey:"keyboardPolicy") == "manual" ? .none : .onDrag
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

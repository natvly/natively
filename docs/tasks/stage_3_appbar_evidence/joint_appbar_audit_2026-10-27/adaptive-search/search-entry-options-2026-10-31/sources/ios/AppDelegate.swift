import UIKit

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
        let navigation = UINavigationController(rootViewController: DocumentsController())
        navigation.overrideUserInterfaceStyle = UserDefaults.standard.string(forKey: "mode")?.contains("dark") == true ? .dark : .light
        navigation.navigationBar.prefersLargeTitles = true
        if UserDefaults.standard.string(forKey: "mode")?.contains("large") == true { navigation.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge }
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
    }
}

private let documents = [("Annual report", "Finance · Updated today"), ("Product roadmap", "Planning · Updated yesterday"), ("Travel itinerary", "Personal · Updated Monday"), ("Team handbook", "People · Updated last week"), ("Research notes", "Research · Updated last week"), ("Meeting summary", "Planning · Updated last month")]

final class DocumentsController: UITableViewController, UISearchResultsUpdating, UISearchControllerDelegate {
    let results = ResultsController()
    lazy var search = UISearchController(searchResultsController: results)
    var status = "Your workspace"
    var mode: String { UserDefaults.standard.string(forKey: "mode") ?? "integrated" }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Documents"
        if #available(iOS 26.0, *) { navigationItem.subtitle = "Personal workspace" }
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.leftBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "house"), primaryAction: UIAction { [weak self] _ in self?.status = "Home selected"; self?.tableView.reloadData() })
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "New", primaryAction: UIAction { _ in })
        definesPresentationContext = true
        search.delegate = self
        search.searchResultsUpdater = self
        search.searchBar.placeholder = "Search documents"
        search.showsSearchResultsController = true
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.searchTextField.accessibilityIdentifier = "Query"
        if mode == "titlefield" {
            navigationItem.titleView = search.searchBar
        } else {
            navigationItem.searchController = search
            if #available(iOS 26.0, *) {
                navigationItem.searchBarPlacementAllowsToolbarIntegration = false
                navigationItem.preferredSearchBarPlacement = mode.hasPrefix("icon") || mode == "ordered" ? .integratedButton : (mode.hasPrefix("stacked") ? .stacked : .integrated)
                if mode == "ordered" {
                    let item = navigationItem.searchBarPlacementBarButtonItem
                    navigationItem.rightBarButtonItems = [navigationItem.rightBarButtonItem!, item, UIBarButtonItem(image: UIImage(systemName: "star"), primaryAction: UIAction { _ in })]
                }
            }
            if mode == "centered" {
                if #available(iOS 26.0, *) {
                    navigationItem.style = .browser
                    navigationItem.preferredSearchBarPlacement = .integratedCentered
                }
            }
            navigationItem.hidesSearchBarWhenScrolling = false
        }
        if mode == "custom" {
            if #available(iOS 26.0, *) {
                navigationItem.preferredSearchBarPlacement = .integratedButton
                navigationItem.searchBarPlacementBarButtonItem.isHidden = true
                navigationItem.searchController = nil
            }
            navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Open search", primaryAction: UIAction { [weak self] _ in self?.presentSearch() })
        }
        results.selected = { [weak self] title in
            self?.status = "Opened \(title)"
            self?.tableView.reloadData()
            self?.search.isActive = false
        }
    }
    func presentSearchController(_ searchController: UISearchController) {
        print("OPTIONS delegate present mode=\(mode)")

    }
    func didPresentSearchController(_ searchController: UISearchController) { print("OPTIONS didPresent mode=\(mode)") }
    func didDismissSearchController(_ searchController: UISearchController) { print("OPTIONS didDismiss mode=\(mode)") }
    func presentSearch() {
        if mode == "custom" { present(search, animated: true) }
        else { search.isActive = true }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if #available(iOS 26.0, *) {
            print("OPTIONS mode=\(mode) placement=\(navigationItem.searchBarPlacement.rawValue) nav=\(navigationController!.navigationBar.bounds) field=\(search.searchBar.frame) active=\(search.isActive) trait=\(traitCollection.preferredContentSizeCategory.rawValue)")
        }
    }
    func updateSearchResults(for searchController: UISearchController) {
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

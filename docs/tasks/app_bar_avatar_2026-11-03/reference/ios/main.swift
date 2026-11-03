import UIKit

// Independent UIKit sizing probe. No Natively factories, host or fitter.
final class Reservation: UIView {
    var preferred = CGSize.zero {
        didSet {
            frame.size = preferred
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var intrinsicContentSize: CGSize { preferred }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        CGSize(width: min(size.width, preferred.width), height: min(size.height, preferred.height))
    }
}

final class ReferenceController: UIViewController {
    let leading = Reservation()
    let heading = Reservation()
    let action = UIButton(type: .system)
    var rows: [[String: Any]] = []
    var step = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        leading.backgroundColor = .systemTeal
        heading.backgroundColor = .systemOrange
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: leading)
        navigationItem.titleView = heading
        var config: UIButton.Configuration = .filled()
        config.title = nil
        action.configuration = config
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: action)
    }

    func sample() {
        guard let bar = navigationController?.navigationBar else { return }
        bar.layoutIfNeeded()
        let config = action.configuration!.updated(for: action)
        let size = CGSize(width: 32, height: 32)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let record: [String: Any] = [
            "step": step, "bar": NSCoder.string(for: bar.bounds),
            "leading": NSCoder.string(for: leading.frame),
            "title": NSCoder.string(for: heading.frame),
            "button": NSCoder.string(for: action.frame),
            "buttonNatural": NSCoder.string(for: action.intrinsicContentSize),
            "contentRect": NSCoder.string(for: action.contentRect(forBounds: action.bounds)),
            "imageFrame": NSCoder.string(for: action.imageView?.frame ?? .zero),
            "configurationInsets": [config.contentInsets.top, config.contentInsets.leading,
                config.contentInsets.bottom, config.contentInsets.trailing]
        ]
        rows.append(record)
        print(record)
        step += 1
        switch step {
        case 1:
            leading.preferred = size
            heading.preferred = CGSize(width: 320, height: 40)
            action.configuration?.image = image
            action.sizeToFit()
        case 2:
            // Repeat unchanged fitting before a narrow containing navigation bar.
            break
        case 3:
            navigationController!.view.frame.size.width = 260
        case 4:
            navigationItem.searchController = UISearchController(searchResultsController: nil)
            navigationItem.hidesSearchBarWhenScrolling = false
        case 5:
            navigationItem.searchController = nil
            leading.preferred = CGSize(width: 40, height: 40)
            heading.preferred = CGSize(width: 100, height: 40)
        case 6:
            navigationItem.leftBarButtonItem = nil
            navigationItem.titleView = nil
            navigationItem.title = "Restored"
        default:
            let data = try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            try! data.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("geometry.json"))
            return
        }
        navigationController!.view.setNeedsLayout()
        bar.setNeedsLayout()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.sample() }
    }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let controller = ReferenceController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        self.window = window
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { controller.sample() }
        return true
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))

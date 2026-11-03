import UIKit

// Independent UIKit overflow snapshot reference. No Natively imports or helpers.
final class OverflowController: UIViewController {
    var generation = 0
    var activations = 0
    var items: [UIBarButtonItem] = []
    let count = UILabel()
    var timers: [Timer] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.title = "Native overflow"
        let toggle = UIButton(type: .system)
        toggle.setTitle("Toggle overflow", for: .normal)
        toggle.addAction(UIAction { [weak self] _ in self?.updateItems() }, for: .touchUpInside)
        let arm = UIButton(type: .system)
        arm.setTitle("Arm overflow changes", for: .normal)
        arm.addAction(UIAction { [weak self] _ in self?.arm() }, for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [count, toggle, arm])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 30),
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
        updateCount()
    }

    func updateCount() { count.text = "Activations \(activations) · generation \(generation)" }

    func updateItems() {
        if items.isEmpty && generation < 3 {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { c in
                UIColor.systemIndigo.setFill()
                c.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: 32, height: 32))
            }.withRenderingMode(.alwaysOriginal)
            items = (0..<8).map { _ in
                let button = UIButton(type: .system)
                var config = UIButton.Configuration.filled()
                config.image = image
                button.configuration = config
                return UIBarButtonItem(customView: button)
            }
        }
        if generation == 3 { items = [] }
        for (index, item) in items.enumerated() {
            item.accessibilityLabel = "Person \(index) generation \(generation)"
            item.isEnabled = generation != 1
            item.isSelected = generation == 2
            (item.customView as? UIButton)?.isEnabled = item.isEnabled
        }
        navigationItem.rightBarButtonItems = items.reversed()
        navigationItem.trailingItemGroups = items.map { item in
            let group = UIBarButtonItemGroup(barButtonItems: [item], representativeItem: nil)
            group.menuRepresentation = UIAction(title: item.accessibilityLabel!,
                attributes: item.isEnabled ? [] : .disabled, state: item.isSelected ? .on : .off) { [weak self, weak item] _ in
                guard let self, item?.isEnabled == true, self.items.contains(where: { $0 === item }) else { return }
                self.activations += self.generation.isMultiple(of: 2) ? 1 : 10
                self.updateCount()
            }
            return group
        }
    }

    func arm() {
        timers.forEach { $0.invalidate() }
        timers = (1...3).map { phase in
            Timer.scheduledTimer(withTimeInterval: Double(phase * 12), repeats: false) { [weak self] _ in
                guard let self else { return }
                self.generation = phase
                self.updateItems()
                self.updateCount()
                print("NATIVE_OVERFLOW phase=\(phase)")
            }
        }
    }
}

final class OverflowAppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UINavigationController(rootViewController: OverflowController())
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(OverflowAppDelegate.self))

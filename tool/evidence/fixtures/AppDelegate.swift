import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = InputController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}

final class InputController: UIViewController {
    private let button = UIButton(type: .system)
    private var count = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        button.setTitle("Count 0", for: .normal)
        button.accessibilityIdentifier = "Increment"
        button.addTarget(self, action: #selector(increment), for: .touchUpInside)
        let field = UITextField()
        field.borderStyle = .roundedRect
        field.placeholder = "Tooling input"
        field.accessibilityIdentifier = "Tooling input"
        let stack = UIStackView(arrangedSubviews: [button, field])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 60)
        ])
    }

    @objc private func increment() {
        count += 1
        button.setTitle("Count \(count)", for: .normal)
        let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("tooling-input.txt")
        try! "count=\(count)\n".write(to: file, atomically: true, encoding: .utf8)
    }
}

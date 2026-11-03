import UIKit

// Independent UIKit content fitting: no Natively imports or geometry helpers.
final class FittingController: UIViewController {
    let imageButton = UIButton(type: .system)
    let reservationButton = UIButton(type: .system)
    let content = UIView()
    let heading = UIStackView()
    let labels = UIStackView()
    let name = UILabel()
    let status = UILabel()
    var step = 0
    var rows: [[String: Any]] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let size = CGSize(width: 32, height: 32)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemIndigo.setFill()
            context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size))
        }.withRenderingMode(.alwaysOriginal)
        let reservation = UIGraphicsImageRenderer(size: size).image { _ in }.withRenderingMode(.alwaysOriginal)
        for (button, pixels) in [(imageButton, image), (reservationButton, reservation)] {
            var configuration = UIButton.Configuration.filled()
            configuration.image = pixels
            button.configuration = configuration
        }
        content.backgroundColor = .systemIndigo
        content.layer.cornerRadius = 16
        content.isUserInteractionEnabled = false
        reservationButton.addSubview(content)
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: imageButton)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: reservationButton)
        name.text = "Alex Brown"
        name.font = .systemFont(ofSize: 16)
        status.text = "Available"
        status.font = .systemFont(ofSize: 11)
        labels.axis = .vertical
        labels.addArrangedSubview(name)
        labels.addArrangedSubview(status)
        let avatar = UIImageView(image: image)
        avatar.widthAnchor.constraint(equalToConstant: 32).isActive = true
        avatar.heightAnchor.constraint(equalToConstant: 32).isActive = true
        heading.axis = .horizontal
        heading.alignment = .center
        heading.spacing = 8
        heading.addArrangedSubview(avatar)
        heading.addArrangedSubview(labels)
        navigationItem.titleView = heading
    }

    func sample() {
        guard let navigation = navigationController else { return }
        navigation.view.layoutIfNeeded()
        let bar = navigation.navigationBar
        for button in [imageButton, reservationButton] { button.layoutIfNeeded() }
        content.frame = reservationButton.imageView!.frame
        let insets = reservationButton.configuration!.contentInsets
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let window = view.window {
            let screenshot = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            try! screenshot.pngData()!.write(to: directory.appendingPathComponent("fitting-\(step).png"))
        }
        rows.append([
            "step": step, "bar": NSCoder.string(for: bar.bounds),
            "imageButton": NSCoder.string(for: imageButton.bounds),
            "imageFrame": NSCoder.string(for: imageButton.imageView!.frame),
            "reservationButton": NSCoder.string(for: reservationButton.bounds),
            "reservationFrame": NSCoder.string(for: content.frame),
            "natural": NSCoder.string(for: reservationButton.intrinsicContentSize),
            "insets": [insets.top, insets.leading, insets.bottom, insets.trailing],
            "title": NSCoder.string(for: heading.bounds),
            "name": NSCoder.string(for: name.bounds), "status": NSCoder.string(for: status.bounds)
        ])
        step += 1
        switch step {
        case 1: break // Unchanged repeated fitting.
        case 2:
            for button in [imageButton, reservationButton] {
                button.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 7, bottom: 5, trailing: 11)
            }
        case 3:
            for button in [imageButton, reservationButton] { button.contentHorizontalAlignment = .right }
        case 4:
            for button in [imageButton, reservationButton] {
                button.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 20, leading: 25, bottom: 15, trailing: 18)
            }
        case 5:
            for button in [imageButton, reservationButton] {
                var configuration = UIButton.Configuration.filled()
                configuration.image = button.configuration!.image
                button.configuration = configuration
                button.contentHorizontalAlignment = .center
            }
            navigation.view.frame.size.width = 260
            name.text = "Alexandria Montgomery with a very long name"
        case 6:
            name.font = .systemFont(ofSize: 32)
            status.isHidden = true
            name.text = "Alex"
        case 7:
            navigation.overrideUserInterfaceStyle = .dark
            navigation.view.semanticContentAttribute = .forceRightToLeft
        case 8:
            // Explicitly insufficient local allocation, separate from toolbar fitting.
            for button in [imageButton, reservationButton] { button.frame.size = CGSize(width: 20, height: 24); button.layoutIfNeeded() }
            content.frame = reservationButton.imageView!.frame
            rows.append(["step": "insufficient", "button": NSCoder.string(for: reservationButton.bounds),
                "imageFrame": NSCoder.string(for: imageButton.imageView!.frame),
                "reservationFrame": NSCoder.string(for: content.frame)])
            let data = try! JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            try! data.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("fitting.json"))
            return
        default: return
        }
        for button in [imageButton, reservationButton] { button.invalidateIntrinsicContentSize(); button.sizeToFit() }
        navigation.view.setNeedsLayout()
        bar.setNeedsLayout()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.sample() }
    }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let controller = FittingController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UINavigationController(rootViewController: controller)
        window.makeKeyAndVisible()
        self.window = window
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { controller.sample() }
        return true
    }
}
UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))

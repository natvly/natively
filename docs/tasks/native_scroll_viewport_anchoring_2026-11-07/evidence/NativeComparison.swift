import UIKit

// Disposable native comparison. Display-link sampling is evidence only and is
// deliberately not a candidate production keyboard delivery mechanism.
final class GuideMarker: UIView {
    var changed: (() -> Void)?

    override var center: CGPoint {
        didSet { changed?() }
    }

    override var bounds: CGRect {
        didSet { changed?() }
    }
}

final class ProbeRoot: UIView {
    var changed: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        changed?()
    }
}

final class ProbeController: UIViewController, UITextViewDelegate {
    let editor = UITextView()
    let scroll = UIScrollView()
    let marker = GuideMarker()
    var initialOffsetApplied = false
    var link: CADisplayLink?
    var file: FileHandle?
    let started = CACurrentMediaTime()

    override func loadView() {
        view = ProbeRoot()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("geometry.jsonl")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        file = try! FileHandle(forWritingTo: url)

        editor.translatesAutoresizingMaskIntoConstraints = false
        editor.backgroundColor = .secondarySystemBackground
        editor.font = .systemFont(ofSize: 18)
        editor.layer.cornerRadius = 18
        editor.accessibilityIdentifier = "probe-editor"
        editor.delegate = self

        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.keyboardDismissMode = .interactive
        scroll.alwaysBounceVertical = true
        let args = ProcessInfo.processInfo.arguments
        let long = args.contains("--long")
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.contentSize = CGSize(width: 440, height: long ? 1062 : 643.6666666667)

        for index in 0..<(long ? 10 : 6) {
            let label = UILabel(frame: CGRect(x: 20, y: index * 100, width: 380, height: 80))
            label.text = "Native comparison row \(index)"
            label.backgroundColor = .tertiarySystemFill
            scroll.addSubview(label)
        }

        marker.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        view.addSubview(editor)
        view.addSubview(marker)
        NSLayoutConstraint.activate([
            editor.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            editor.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            editor.heightAnchor.constraint(equalToConstant: 49),
            editor.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -2),
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: editor.topAnchor, constant: -2),
            marker.topAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            marker.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            marker.widthAnchor.constraint(equalToConstant: 1),
            marker.heightAnchor.constraint(equalToConstant: 1),
        ])

        (view as! ProbeRoot).changed = { [weak self] in self?.sample("layout") }
        marker.changed = { [weak self] in self?.sample("marker") }
        for name in [UIResponder.keyboardWillChangeFrameNotification,
                     UIResponder.keyboardDidChangeFrameNotification,
                     UIResponder.keyboardDidHideNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                self?.sample(note.name.rawValue)
            }
        }

        NotificationCenter.default.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, !self.initialOffsetApplied else { return }
            self.initialOffsetApplied = true
            let end = max(0, self.scroll.contentSize.height - self.scroll.bounds.height)
            self.scroll.contentOffset.y = args.contains("--history") ? max(0, end - 500) : end
        }

        link = CADisplayLink(target: self, selector: #selector(frame))
        link?.add(to: .main, forMode: .common)
    }

    @objc func frame() { sample("display") }

    func sample(_ kind: String) {
        let record: [String: Any] = [
            "t": CACurrentMediaTime() - started,
            "kind": kind,
            "guideY": view.keyboardLayoutGuide.layoutFrame.minY,
            "modelBottom": editor.frame.maxY,
            "presentationBottom": editor.layer.presentation()?.frame.maxY ?? editor.frame.maxY,
            "viewportBottom": scroll.layer.presentation()?.frame.maxY ?? scroll.frame.maxY,
            "focused": editor.isFirstResponder,
            "contentHeight": scroll.contentSize.height,
            "viewportHeight": scroll.bounds.height,
            "physical": scroll.contentOffset.y,
            "paintOffset": scroll.layer.presentation()?.bounds.minY ?? scroll.bounds.minY,
            "tracking": scroll.isTracking,
            "dragging": scroll.isDragging,
            "decelerating": scroll.isDecelerating,

            "input": String(describing: Unmanaged.passUnretained(editor).toOpaque()),
        ]
        let data = try! JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
        file?.write(data)
        file?.write(Data([10]))
    }
}

@main
final class ProbeApp: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = ProbeController()
        window?.makeKeyAndVisible()
        return true
    }
}

final class ProbeScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = ProbeController()
        window?.makeKeyAndVisible()
    }
}

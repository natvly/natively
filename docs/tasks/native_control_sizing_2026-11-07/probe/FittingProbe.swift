import UIKit

@main
final class ProbeApp: UIResponder, UIApplicationDelegate {}

final class FittingScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        let window = UIWindow(windowScene: scene as! UIWindowScene)
        let controller = UIViewController()
        controller.view.backgroundColor = .white
        window.rootViewController = controller
        self.window = window
        window.makeKeyAndVisible()

        let button = UIButton(type: .system)
        button.frame = CGRect(x: 24, y: 160, width: 48, height: 48)
        var configuration = UIButton.Configuration.filled()
        configuration.buttonSize = .mini
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = .green
        configuration.image = UIImage(systemName: "mic.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18))
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6)
        configuration.background.backgroundInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        button.configuration = configuration
        controller.view.addSubview(button)

        let field = UITextField(frame: CGRect(x: 72, y: 160, width: 200, height: 48))
        field.font = .systemFont(ofSize: 16)
        controller.view.addSubview(field)
        button.layoutIfNeeded()
        let image = UIGraphicsImageRenderer(size: button.bounds.size).image { context in
            button.layer.render(in: context.cgContext)
        }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try! image.pngData()!.write(to: documents.appendingPathComponent("button.png"))

        let original = ObjectIdentifier(button)
        button.isHighlighted = true
        button.updateConfiguration()
        let highlightedInsets = button.configuration!.background.backgroundInsets
        button.isHighlighted = false
        configuration.background.backgroundInsets = .zero
        button.configuration = configuration
        button.layoutIfNeeded()
        let result: [String: Any] = [
            "platform": UIDevice.current.systemVersion,
            "interaction": [button.bounds.width, button.bounds.height],
            "visibleRequested": [32, 32],
            "nativeFit": [button.sizeThatFits(CGSize(width: 32, height: 32)).width, button.sizeThatFits(CGSize(width: 32, height: 32)).height],
            "nativeLineHeight16": field.font!.lineHeight,
            "highlightPreservesInsets": highlightedInsets.top == 8,
            "clearInsets": button.configuration!.background.backgroundInsets == .zero,
            "retainedIdentity": ObjectIdentifier(button) == original,
            "leftEdgeTargetsButton": controller.view.hitTest(CGPoint(x: 25, y: 184), with: nil) === button,
            "rightEdgeTargetsEditor": controller.view.hitTest(CGPoint(x: 73, y: 184), with: nil) === field,
            "disjointFrames": !button.frame.intersects(field.frame),
        ]
        try! JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]).write(to: documents.appendingPathComponent("fit.json"))
    }
}

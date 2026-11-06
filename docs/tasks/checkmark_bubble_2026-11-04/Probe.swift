import CryptoKit
import UIKit

let names = [
  "checkmark.bubble", "checkmark.bubble.fill", "checkmark.bubble.rtl", "checkmark.bubble.fill.rtl",
]

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class Probe: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  var samples: [(String, UIView)] = []
  var records: [[String: Any]] = []

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions
  ) {
    guard let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    let root = UIViewController()
    root.view.backgroundColor = .white
    window.rootViewController = root
    window.overrideUserInterfaceStyle = .light
    self.window = window
    window.makeKeyAndVisible()
    let width = root.view.bounds.width
    let heading = UILabel(frame: CGRect(x: 12, y: 65, width: width - 24, height: 60))
    heading.numberOfLines = 2
    heading.font = .systemFont(ofSize: 16)
    heading.text =
      "UIKit checkmark bubble probe\nLeft: LTR trait | Right: RTL trait; label + button"
    root.view.addSubview(heading)
    for (row, name) in names.enumerated() {
      let y = CGFloat(135 + row * 105)
      let title = UILabel(frame: CGRect(x: 12, y: y, width: width - 24, height: 22))
      title.font = .systemFont(ofSize: 14)
      title.text = name
      root.view.addSubview(title)
      for direction in [UITraitEnvironmentLayoutDirection.leftToRight, .rightToLeft] {
        let d = direction == .leftToRight ? "ltr" : "rtl"
        let x = direction == .leftToRight ? CGFloat(14) : width / 2 + 10
        let trait = UITraitCollection(layoutDirection: direction)
        let image = UIImage(
          systemName: name,
          withConfiguration: UIImage.SymbolConfiguration(
            pointSize: 32, weight: .regular, scale: .medium))!.withRenderingMode(.alwaysTemplate)
        records.append([
          "name": name, "direction": d, "available": true, "symbol": image.isSymbolImage,
          "flips": image.flipsForRightToLeftLayoutDirection, "width": image.size.width,
          "height": image.size.height,
        ])
        for semantic in [UISemanticContentAttribute.forceLeftToRight, .forceRightToLeft] {
          let s = semantic == .forceLeftToRight ? "ltr" : "rtl"
          for kind in ["label", "button"] {
            let view: UIView
            if kind == "label" {
              let label = UILabel()
              let attachment = NSTextAttachment()
              attachment.image = image
              attachment.bounds = CGRect(origin: .zero, size: image.size)
              let text = NSMutableAttributedString(attachment: attachment)
              text.addAttribute(
                .font, value: UIFont.systemFont(ofSize: 0),
                range: NSRange(location: 0, length: text.length))
              label.attributedText = text
              label.textAlignment = .center
              view = label
            } else {
              var config = UIButton.Configuration.plain()
              config.image = image
              config.baseForegroundColor = .black
              config.contentInsets = .zero
              view = UIButton(configuration: config)
            }
            view.traitOverrides.layoutDirection = trait.layoutDirection
            view.semanticContentAttribute = semantic
            view.tintColor = .black
            view.frame = CGRect(
              x: x + (kind == "button" ? 85 : 0), y: y + 25, width: 80, height: 64)
            if semantic == .forceRightToLeft { view.isHidden = true }
            root.view.addSubview(view)
            samples.append(("\(name)-trait-\(d)-semantic-\(s)-\(kind)", view))
          }
        }
      }
    }
    for (index, direction) in [UITraitEnvironmentLayoutDirection.leftToRight, .rightToLeft]
      .enumerated()
    {
      let controller = UIViewController()
      controller.title = direction == .leftToRight ? "LTR bar" : "RTL bar"
      controller.navigationItem.rightBarButtonItems = names.map { name in
        let image = UIImage(
          systemName: name,
          withConfiguration: UIImage.SymbolConfiguration(
            pointSize: 26, weight: .regular, scale: .medium))!.withRenderingMode(.alwaysTemplate)
        return UIBarButtonItem(image: image, style: .plain, target: nil, action: nil)
      }
      let nav = UINavigationController(rootViewController: controller)
      root.addChild(nav)
      nav.view.frame = CGRect(x: 0, y: CGFloat(590 + index * 105), width: width, height: 100)
      nav.navigationBar.traitOverrides.layoutDirection = direction
      nav.navigationBar.semanticContentAttribute =
        direction == .leftToRight ? .forceLeftToRight : .forceRightToLeft
      nav.navigationBar.tintColor = .black
      root.view.addSubview(nav.view)
      nav.didMove(toParent: root)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
      let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      for (key, view) in self.samples {
        view.isHidden = false
        view.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let rendered = UIGraphicsImageRenderer(size: view.bounds.size, format: format).image {
          context in
          view.layer.render(in: context.cgContext)
        }
        let data = rendered.pngData()!
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        self.records.append([
          "sample": key, "sha256": hash, "trait": view.traitCollection.layoutDirection.rawValue,
          "semantic": view.semanticContentAttribute.rawValue,
        ])
        view.isHidden = key.contains("semantic-rtl")
      }
      let report: [String: Any] = [
        "os": ProcessInfo.processInfo.operatingSystemVersionString,
        "windowTrait": window.traitCollection.layoutDirection.rawValue, "records": self.records,
      ]
      try! JSONSerialization.data(withJSONObject: report, options: [.sortedKeys, .prettyPrinted])
        .write(to: folder.appendingPathComponent("probe.json"))
    }
  }
}

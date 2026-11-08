import UIKit
import CoreText

// Disposable public-UIKit comparisons. This is not Natively production layout.
private let output = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

private func save(_ value: Any, _ name: String) {
    let data = try! JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
    try! data.write(to: output.appendingPathComponent(name))
}

private func rect(_ value: CGRect) -> [CGFloat] {
    [value.minX, value.minY, value.width, value.height]
}

// Same top-alignment override as the current public NativelyLabel implementation.
private final class TopLabel: UILabel {
    override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines count: Int) -> CGRect {
        var value = super.textRect(forBounds: bounds, limitedToNumberOfLines: count)
        value.origin.y = bounds.origin.y
        return value
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: textRect(forBounds: rect, limitedToNumberOfLines: numberOfLines))
    }
}

private func painted(_ view: UIView, size: CGSize) -> UIImage {
    view.frame = CGRect(origin: .zero, size: size)
    view.backgroundColor = .white
    view.setNeedsLayout()
    view.layoutIfNeeded()

    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    return UIGraphicsImageRenderer(size: size, format: format).image { context in
        UIColor.white.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        view.layer.render(in: context.cgContext)
    }
}

private func pixels(_ image: UIImage) -> [UInt8] {
    let cg = image.cgImage!
    var bytes = Array(repeating: UInt8(0), count: cg.width * cg.height * 4)
    bytes.withUnsafeMutableBytes { buffer in
        let context = CGContext(data: buffer.baseAddress, width: cg.width, height: cg.height,
                                bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
    }
    return bytes
}

private func textComparison() {
    var results: [[String: Any]] = []
    for text in ["Yes", "A longer first line\nYes", "مرحبا بكم", "Hello مرحبا 123", "Garden 🌱", "Yes\n"] {
        for width in [CGFloat(120), 240] {
            for scale in [CGFloat(1), 1.6] {
                let font = UIFont.systemFont(ofSize: 16 * scale)
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byWordWrapping
                let attributed = NSAttributedString(string: text, attributes: [
                    .font: font, .paragraphStyle: paragraph,
                ])
                let storage = NSTextStorage(attributedString: attributed)
                let manager = NSLayoutManager()
                let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
                container.lineFragmentPadding = 0
                manager.addTextContainer(container)
                storage.addLayoutManager(manager)
                manager.ensureLayout(for: container)

                var lines: [[String: Any]] = []
                manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) {
                    fragment, used, _, range, _ in
                    let location = manager.location(forGlyphAt: range.location)
                    lines.append([
                        "fragment": rect(fragment), "used": rect(used),
                        "baseline": fragment.minY + location.y,
                        "glyphStart": range.location, "glyphLength": range.length,
                    ])
                }

                let label = TopLabel()
                label.numberOfLines = 0
                label.lineBreakMode = .byWordWrapping
                label.font = font
                label.attributedText = attributed
                let fitted = label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
                let bounding = attributed.boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin], context: nil
                )
                let setter = CTFramesetterCreateWithAttributedString(attributed)
                let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 10000), transform: nil)
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), path, nil)
                let nativeLines = CTFrameGetLines(frame) as! [CTLine]
                var origins = Array(repeating: CGPoint.zero, count: nativeLines.count)
                CTFrameGetLineOrigins(frame, CFRange(location: 0, length: 0), &origins)
                let coreLines = nativeLines.enumerated().map { index, line -> [String: Any] in
                    var ascent: CGFloat = 0
                    var descent: CGFloat = 0
                    var leading: CGFloat = 0
                    let advance = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
                    let range = CTLineGetStringRange(line)
                    return ["x": origins[index].x, "baseline": 10000 - origins[index].y,
                            "advance": advance, "ascent": ascent, "descent": descent,
                            "leading": leading, "start": range.location, "length": range.length]
                }
                // A separate native display-only text view owns the same TextKit
                // layout from which its final-line geometry can be queried.
                let display = UITextView(frame: CGRect(x: 0, y: 0, width: width, height: 10000), textContainer: nil)
                display.isEditable = false
                display.isSelectable = false
                display.isScrollEnabled = false
                display.textContainerInset = .zero
                display.textContainer.lineFragmentPadding = 0
                display.attributedText = attributed
                let displayFit = display.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
                display.frame.size = CGSize(width: width, height: displayFit.height)
                display.layoutManager.ensureLayout(for: display.textContainer)
                let displayUsed = display.layoutManager.usedRect(for: display.textContainer)
                manager.usesFontLeading = display.layoutManager.usesFontLeading
                manager.invalidateLayout(forCharacterRange: NSRange(location: 0, length: attributed.length), actualCharacterRange: nil)
                manager.ensureLayout(for: container)
                let canvas = CGSize(width: width, height: ceil(max(fitted.height, displayFit.height)) + 8)
                let labelImage = painted(label, size: canvas)
                let viewImage = painted(display, size: canvas)
                let labelPixels = pixels(labelImage)
                let viewPixels = pixels(viewImage)
                let differingPixels = stride(from: 0, to: labelPixels.count, by: 4).filter { offset in
                    (0..<3).contains { abs(Int(labelPixels[offset + $0]) - Int(viewPixels[offset + $0])) > 8 }
                }.count
                let prefix = "paint-\(results.count)"
                if width == 120 && scale == 1.6 {
                    try! labelImage.pngData()!.write(to: output.appendingPathComponent("\(prefix)-label.png"))
                    try! viewImage.pngData()!.write(to: output.appendingPathComponent("\(prefix)-textview.png"))
                }
                var displayLines: [[String: Any]] = []
                display.layoutManager.enumerateLineFragments(forGlyphRange: display.layoutManager.glyphRange(for: display.textContainer)) {
                    fragment, used, _, range, _ in
                    displayLines.append([
                        "fragment": rect(fragment), "used": rect(used),
                        "baseline": fragment.minY + display.layoutManager.location(forGlyphAt: range.location).y,
                    ])
                }
                results.append([
                    "text": text, "width": width, "scale": scale,
                    "label": [fitted.width, fitted.height], "bounding": rect(bounding),
                    "textKit": rect(manager.usedRect(for: container)), "lines": lines,
                    "extraLine": rect(manager.extraLineFragmentUsedRect), "coreTextLines": coreLines,
                    "displayTextViewFit": [displayFit.width, displayFit.height],
                    "displayTextViewUsed": rect(displayUsed),
                    "nativeUsesFontLeading": display.layoutManager.usesFontLeading,
                    "matchingLeadingTextKit": rect(manager.usedRect(for: container)),
                    "displayLines": displayLines, "paintDifferingPixels": differingPixels,
                    "paintPixelCount": labelPixels.count / 4,
                    "paintComparison": prefix, "paintCanvas": [canvas.width, canvas.height],
                ])
            }
        }
    }
    save(results, "text.json")
}

private func stretchComparison() {
    var results: [[String: Any]] = []
    for density in [CGFloat(1), 2, 3] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = density
        let source = UIGraphicsImageRenderer(size: CGSize(width: 26, height: 26), format: format).image { _ in
            UIColor.green.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 26, height: 26))
            UIColor.red.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 10, height: 10))
            UIColor.blue.setFill()
            UIRectFill(CGRect(x: 0, y: 16, width: 10, height: 10))
        }
        let stretch = source.resizableImage(withCapInsets: UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10), resizingMode: .stretch)
        for size in [CGSize(width: 96, height: 40), CGSize(width: 240, height: 90), CGSize(width: 16, height: 16)] {
            let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                stretch.draw(in: CGRect(origin: .zero, size: size))
            }
            let name = "stretch-\(Int(density))-\(Int(size.width)).png"
            try! image.pngData()!.write(to: output.appendingPathComponent(name))
            results.append(["density": density, "sourceLogical": [26, 26], "destination": [size.width, size.height], "file": name])
        }
    }
    save(results, "stretch.json")
}

private final class ContactView: UIView {
    let avatar = UIView()
    let name = UILabel()
    let status = UILabel()
    var scale: CGFloat = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        avatar.backgroundColor = .systemGreen
        avatar.layer.cornerRadius = 20
        name.text = "Robin Oak"
        status.text = "Online"
        status.textColor = .secondaryLabel
        addSubview(avatar)
        addSubview(name)
        addSubview(status)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 180, height: max(40, name.font.lineHeight + status.font.lineHeight))
    }

    func configure(_ factor: CGFloat) {
        scale = factor
        name.font = .systemFont(ofSize: 16 * factor, weight: .semibold)
        status.font = .systemFont(ofSize: 12 * factor)
        invalidateIntrinsicContentSize()
        frame.size = intrinsicContentSize
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        avatar.frame = CGRect(x: 0, y: (bounds.height - 40) / 2, width: 40, height: 40)
        name.frame = CGRect(x: 48, y: 0, width: bounds.width - 48, height: name.font.lineHeight)
        status.frame = CGRect(x: 48, y: name.frame.maxY, width: bounds.width - 48, height: status.font.lineHeight)
    }
}

private final class Conversation: UIViewController {
    let contact = ContactView()
    let slot = NativelySubtreeSlot()
    let existingSlot = ProcessInfo.processInfo.arguments.contains("--existing-slot")
    var allocations: [[String: Any]] = []
    var mode = "default"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        contact.configure(1)
        navigationItem.leftItemsSupplementBackButton = true
        if existingSlot {
            slot.containingBar = { [weak self] in self?.navigationController?.navigationBar }
            slot.boundsChanged = { [weak self] offer, allocation, visible in
                self?.allocations.append([
                    "offer": [offer.width, offer.height],
                    "allocation": [allocation.width, allocation.height], "visible": visible,
                ])
            }
            slot.preferred = contact.intrinsicContentSize
            slot.attach(contact, decorative: false)
        }
        let item = UIBarButtonItem(customView: existingSlot ? slot : contact)
        item.isEnabled = false
        if #available(iOS 26.0, *) { item.hidesSharedBackground = true }
        navigationItem.leftBarButtonItem = item
        navigationItem.rightBarButtonItem = UIBarButtonItem(image: UIImage(systemName: "phone"), style: .plain, target: nil, action: nil)

        for (index, title) in ["Large", "Narrow", "RTL", "Clear", "Record", "Bounded"].enumerated() {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.frame = CGRect(x: 20, y: 180 + index * 60, width: 160, height: 48)
            button.addAction(UIAction { [weak self] _ in self?.change(title) }, for: .touchUpInside)
            view.addSubview(button)
        }
    }

    func change(_ title: String) {
        if title == "Record" {
            record()
            return
        }
        mode = title
        if title == "Large" {
            contact.configure(1.6)
            if existingSlot { slot.preferred = contact.intrinsicContentSize }
        }
        if title == "Bounded" && existingSlot {
            slot.heightAnchor.constraint(equalToConstant: contact.intrinsicContentSize.height).isActive = true
            slot.widthAnchor.constraint(lessThanOrEqualToConstant: 120).isActive = true
            slot.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            slot.preferred = CGSize(width: 120, height: contact.intrinsicContentSize.height)
        }
        if title == "Narrow", let host = navigationController?.parent as? ComparisonHost {
            host.narrow = true
            host.view.setNeedsLayout()
        }
        if title == "RTL" {
            navigationController?.view.semanticContentAttribute = .forceRightToLeft
            navigationController?.navigationBar.semanticContentAttribute = .forceRightToLeft
        }
        if title == "Clear" {
            navigationItem.leftBarButtonItem = nil
            navigationItem.leftItemsSupplementBackButton = false
            navigationController?.viewControllers.first?.navigationItem.backButtonTitle = nil
        }
        view.setNeedsLayout()
    }

    func record() {
        guard let bar = navigationController?.navigationBar else { return }
        save([
            "mode": mode, "bar": rect(bar.convert(bar.bounds, to: view.window)),
            "contact": rect(contact.convert(contact.bounds, to: view.window)),
            "name": rect(contact.name.convert(contact.name.bounds, to: view.window)),
            "status": rect(contact.status.convert(contact.status.bounds, to: view.window)),
            "supplement": navigationItem.leftItemsSupplementBackButton,
            "attached": contact.window != nil,
            "stackDepth": navigationController!.viewControllers.count,
            "existingSlot": existingSlot, "slot": rect(slot.bounds),
            "allocations": allocations,
        ], "header-\(mode).json")
    }
}

private final class Root: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Conversations"
        navigationItem.backButtonTitle = "7"
        let button = UIButton(type: .system)
        button.setTitle("Open comparison", for: .normal)
        button.frame = CGRect(x: 20, y: 200, width: 200, height: 48)
        button.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(Conversation(), animated: true)
        }, for: .touchUpInside)
        view.addSubview(button)
    }
}

private final class ComparisonHost: UIViewController {
    let navigation = UINavigationController(rootViewController: Root())
    var narrow = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .secondarySystemBackground
        addChild(navigation)
        view.addSubview(navigation.view)
        navigation.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        navigation.view.frame = CGRect(x: 0, y: 0, width: narrow ? 280 : view.bounds.width, height: view.bounds.height)
    }
}

@main
final class ContractsProbe: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        textComparison()
        stretchComparison()
        return true
    }
}

final class ContractsScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = ComparisonHost()
        window?.makeKeyAndVisible()
    }
}

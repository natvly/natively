import Foundation
import CoreFoundation
#if canImport(UIKit)
import UIKit

struct NativelyAppBarPaint: Equatable {
    let background: UInt32?
    let foreground: UInt32?
    let shadow: UInt32?

    static func from(_ properties: [String: NativelyValue]) -> Self? {
        guard case .stringValue(let encoded)? = properties["appBarPaint"] else { return nil }
        return decode(encoded)
    }

    static func decode(_ encoded: String) -> Self? {
        func color(_ value: Any) -> UInt32? {
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  let result = UInt32(exactly: number.doubleValue) else { return nil }
            return result
        }

        guard let values = (try? JSONSerialization.jsonObject(with: Data(encoded.utf8))) as? [Any],
              values.count == 4, color(values[0]) == 1 else { return nil }
        let colors = values.dropFirst().map(color)
        guard zip(values.dropFirst(), colors).allSatisfy({ value, paint in
            value is NSNull || paint != nil
        }), colors.contains(where: { $0 != nil }) else { return nil }
        return Self(background: colors[0], foreground: colors[1], shadow: colors[2])
    }
}

extension NativelyIosHost {

    // The OS gate is distinct from the host's projection capability. The major
    // parameter also makes the intentional legacy no-op independently testable.
    static func applyAppBarSubtitle(_ item: UINavigationItem, properties: [String: NativelyValue],
        operatingSystemMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) {
        guard operatingSystemMajor >= 26 else { return }
        if #available(iOS 26.0, *) {
            guard case .stringValue(let text)? = properties["appBarSubtitle.text"] else {
                item.__attributedSubtitle = nil
                item.__largeAttributedSubtitle = nil
                item.subtitle = nil
                item.largeSubtitle = nil
                return
            }
            let appearance = UINavigationBarAppearance()
            item.__attributedSubtitle = NSAttributedString(string: text,
                attributes: appBarLabelAttributes(properties, prefix: "appBarSubtitle.", defaults: appearance.subtitleTextAttributes))
            item.__largeAttributedSubtitle = NSAttributedString(string: text,
                attributes: appBarLabelAttributes(properties, prefix: "appBarSubtitle.", defaults: appearance.largeSubtitleTextAttributes))
        }
    }

    static func appBarLabelAttributes(_ properties: [String: NativelyValue], prefix: String,
        defaults: [NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [:]
        if case .colorValue(let color)? = properties[prefix + "textColor"] {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        if case .intValue(let direction)? = properties[prefix + "textDirection"] {
            let paragraph = NSMutableParagraphStyle()
            paragraph.baseWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
            attributes[.paragraphStyle] = paragraph
        }
        let fontKeys = ["fontFamily", "fontSize", "fontWeight", "fontStyle"]
        if fontKeys.contains(where: { properties[prefix + $0] != nil }),
           let nativeFont = defaults[.font] as? UIFont {
            // Named dynamic-type descriptors can retain their original face despite
            // added weight traits. Resolve explicit font fields from the public
            // native family/traits while preserving every omitted field.
            var descriptor = UIFontDescriptor(fontAttributes: [
                .family: nativeFont.familyName,
                .traits: nativeFont.fontDescriptor.object(forKey: .traits) ?? [:],
            ])
            var size = nativeFont.pointSize
            if case .stringValue(let family)? = properties[prefix + "fontFamily"] {
                descriptor = descriptor.withFamily(family)
            }
            if case .doubleValue(let explicitSize)? = properties[prefix + "fontSize"] { size = explicitSize }
            if case .intValue(let weight)? = properties[prefix + "fontWeight"] {
                let weights: [Int64: UIFont.Weight] = [100: .ultraLight, 200: .thin, 300: .light,
                    400: .regular, 500: .medium, 600: .semibold, 700: .bold, 800: .heavy, 900: .black]
                var traits = descriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any] ?? [:]
                traits[.weight] = (weights[weight] ?? .regular).rawValue
                descriptor = descriptor.addingAttributes([.traits: traits])
            }
            if case .intValue(let style)? = properties[prefix + "fontStyle"] {
                var traits = descriptor.symbolicTraits
                if style == 1 { traits.insert(.traitItalic) } else { traits.remove(.traitItalic) }
                descriptor = descriptor.withSymbolicTraits(traits) ?? descriptor
            }
            attributes[.font] = UIFont(descriptor: descriptor, size: size)
        }
        return attributes
    }

    func applyAppBarTitle(_ item: UINavigationItem, properties: [String: NativelyValue]) -> [String: NativelyValue] {
        // UIKit places the title region, rather than merely aligning content
        // inside a centered titleView. Removing the intent restores its default.
        if #available(iOS 16.0, *) {
            item.style = properties["appBarTitleAlignment"] == .intValue(1) ? .browser : .navigator
        }

        let prefix = "appBarTitle."
        if case .stringValue(let title)? = properties[prefix + "text"] {
            // An explicit title direction applies only to the title text, as an
            // isolate inside the bar's own direction (appBarDirection).
            if case .intValue(let direction)? = properties[prefix + "textDirection"] {
                item.title = (direction == 0 ? "\u{2067}" : "\u{2066}") + title + "\u{2069}"
            } else { item.title = title }
        } else { item.title = nil }
        return properties.filter { key, _ in
            key.hasPrefix(prefix) && key != prefix + "text" && key != prefix + "textDirection"
        }
    }

}
/// Native placement and clipping only. Dart owns every descendant frame.
final class NativelySubtreeSlot: UIView {
    let button: UIButton?
    let body: Bool
    private(set) weak var content: UIView?
    var preferred = CGSize.zero {
        didSet {
            guard oldValue != preferred else { return }
            if !body { frame.size = intrinsicContentSize }
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        }
    }
    var properties: [String: NativelyValue] = [:]
    var containingBar: (() -> UINavigationBar?)?
    var boundsChanged: ((CGSize, CGSize, Bool) -> Void)?
    var lastPayload: [UInt8]?
    private(set) var glyphContentSizeCategory: UIContentSizeCategory?

    init(button: UIButton? = nil, body: Bool = false) {
        self.button = button
        self.body = body
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        clipsToBounds = true
        isAccessibilityElement = false
        if let button {
            // Empty configured buttons have no intrinsic accessible content.
            // The host supplies the action's name; descendants stay passive.
            button.isAccessibilityElement = true
            if !body {
                addSubview(button)
                accessibilityElements = [button]
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var nativeInsets: UIEdgeInsets {
        guard let button else { return .zero }
        if let configuration = button.configuration {
            let inset = configuration.contentInsets
            let rtl = button.effectiveUserInterfaceLayoutDirection == .rightToLeft
            return UIEdgeInsets(top: inset.top, left: rtl ? inset.trailing : inset.leading,
                bottom: inset.bottom, right: rtl ? inset.leading : inset.trailing)
        }
        return button.contentEdgeInsets
    }

    override var intrinsicContentSize: CGSize {
        let native = button?.intrinsicContentSize ?? .zero
        let inset = nativeInsets
        func dimension(_ axis: String, _ natural: CGFloat) -> CGFloat {
            func value(_ key: String) -> CGFloat? {
                if case .doubleValue(let number)? = properties["buttonHosted" + key + axis] { return number }
                return nil
            }
            return min(max(value("Fixed") ?? natural, value("Min") ?? 0), value("Max") ?? .greatestFiniteMagnitude)
        }
        return CGSize(width: dimension("Width", max(native.width, preferred.width + inset.left + inset.right)),
            height: dimension("Height", max(native.height, preferred.height + inset.top + inset.bottom)))
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let natural = intrinsicContentSize
        return CGSize(width: min(natural.width, size.width), height: min(natural.height, size.height))
    }

    func attach(_ root: UIView, decorative: Bool) {
        // Replacing UIBarButtonItem.customView detaches its previous view even
        // after that view has been reparented. Attach after the item switch.
        if !body, let button, button.superview !== self { insertSubview(button, at: 0) }
        if content !== root || root.superview !== self {
            // Bounds deduplication belongs to this attachment, not to a prior
            // root that happened to have the same allocation.
            lastPayload = nil
            content?.removeFromSuperview()
            root.removeFromSuperview()
            content = root
            addSubview(root)
        }
        (button as? NativelyConfiguredButton)?.composedGlyphOwner = self
        root.isUserInteractionEnabled = false
        root.accessibilityElementsHidden = decorative || button != nil
    }

    func refreshGlyphs() {
        guard let button = button as? NativelyConfiguredButton, let content else { return }
        func refresh(_ view: UIView) {
            if let label = view as? NativelyLabel {
                label.refreshHostedGlyph(button)
            } else if !(view is NativelySubtreeSlot) {
                view.subviews.forEach(refresh)
            }
        }
        refresh(content)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if body { return nil }
        guard !isHidden, alpha > 0, bounds.contains(point), let button, button.isEnabled else { return nil }
        return button.hitTest(convert(point, to: button), with: event)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if !body { button?.frame = bounds }
        if let button {
            if !body { button.layoutIfNeeded() }
            // The configured control owns fitting, alignment and native state
            // changes. Only its empty image's public frame is used; composed
            // descendants remain ordinary views laid out by Dart.
            let allocation = (button.imageView?.frame ?? .zero).intersection(bounds)
            content?.frame = allocation.isNull ? .zero : allocation
        } else {
            content?.frame = CGRect(origin: .zero, size: CGSize(
                width: min(preferred.width, bounds.width), height: min(preferred.height, bounds.height)))
        }
        refreshGlyphs()
        publishBounds()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        publishBounds()
    }

    func publishBounds() {
        if body {
            let offer = bounds.size
            guard offer.width > 0, offer.height > 0 else { return }
            let allocation = CGSize(width: min(content?.bounds.width ?? 0, offer.width),
                height: min(content?.bounds.height ?? 0, offer.height))
            boundsChanged?(offer, allocation, window != nil && !isHidden && allocation.width > 0 && allocation.height > 0)
            return
        }
        guard let bar = containingBar?(), bar.bounds.width > 0 else { return }
        let row = bar.sizeThatFits(CGSize(width: bar.bounds.width, height: 0))
        // Insets influence the button's preferred fitting size. UIKit can
        // compress those insets before compressing its image, so subtracting
        // them here would prematurely constrain Dart's preferred content.
        let offer = CGSize(width: bar.bounds.width, height: row.height)
        guard offer.width > 0, offer.height > 0 else { return }
        if #available(iOS 17.0, *), let button {
            // UIKit can limit the button's Dynamic Type category inside a bar.
            // Pair the offer with the button's traits once UIKit mounts it.
            if button.window != nil {
                button.updateTraitsIfNeeded()
                glyphContentSizeCategory = button.traitCollection.preferredContentSizeCategory
            }
            guard glyphContentSizeCategory != nil else { return }
        }
        let allocation = CGSize(width: min(content?.bounds.width ?? 0, offer.width),
            height: min(content?.bounds.height ?? 0, offer.height))
        var visible = window != nil && allocation.width > 0 && allocation.height > 0
        // Concealment is structural (`isHidden`). Opacity belongs to UIKit's own
        // item presentation: an incoming bar item starts fully transparent and
        // fades in without laying this slot out again, so treating alpha 0 as
        // concealment could withhold Dart's first allocation indefinitely.
        var ancestor: UIView? = self
        while let view = ancestor {
            if view.isHidden { visible = false }
            ancestor = view.superview
        }
        boundsChanged?(offer, allocation, visible)
    }
}

// The popover is the only presentation. Its rows are ordinary UIKit list cells,
// and submenu navigation stays inside this popover's UINavigationController.
final class NativelyToolbarMenuRows: UITableViewController {
    private let rows: [NativelyNativeMenu.Row]
    private let select: (UInt64) -> Void
    private let cancel: () -> Void
    private let root: Bool

    init(rows: [NativelyNativeMenu.Row], title: String? = nil,
         select: @escaping (UInt64) -> Void, cancel: @escaping () -> Void) {
        self.rows = rows
        self.select = select
        self.cancel = cancel
        root = title == nil
        super.init(style: .plain)
        self.title = title
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "menu command")
        tableView.backgroundColor = .clear
        tableView.estimatedRowHeight = 44
        tableView.allowsFocus = true
        tableView.remembersLastFocusedIndexPath = true
        updatePreferredSize()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        clearsSelectionOnViewWillAppear = true
        navigationController?.setNavigationBarHidden(root, animated: animated)
        navigationController?.preferredContentSize = preferredContentSize
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if isViewLoaded,
           previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            updatePreferredSize()
            tableView.reloadData()
            navigationController?.preferredContentSize = preferredContentSize
        }
    }

    private func updatePreferredSize() {
        let font = rowFont
        let labels = rows.map { ($0.label as NSString).size(withAttributes: [.font: font]).width }
        // Leave space for the leading image, trailing check/disclosure and list
        // margins. UIKit fits this preferred size to the visible presentation.
        let width = min(max(ceil((labels.max() ?? 0) + 100), 240), 360)
        let height = rows.reduce(CGFloat(root ? 0 : 44)) { total, row in
            total + rowHeight(row, width: width)
        }
        preferredContentSize = CGSize(width: width, height: height)
    }

    private var rowFont: UIFont {
        UIFont.preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
    }

    private func rowHeight(_ row: NativelyNativeMenu.Row, width: CGFloat) -> CGFloat {
        let bounds = (row.label as NSString).boundingRect(
            with: CGSize(width: max(1, width - 92), height: .greatestFiniteMagnitude),
            options: .usesLineFragmentOrigin, attributes: [.font: rowFont], context: nil)
        return max(44, ceil(bounds.height) + 22)
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        let width = tableView.bounds.width > 0 ? tableView.bounds.width : preferredContentSize.width
        return rowHeight(rows[indexPath.row], width: width)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = rows[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "menu command", for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.text = row.label
        content.textProperties.numberOfLines = 0
        content.textProperties.font = rowFont
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        content.image = row.image
        content.textProperties.color = row.enabled ? (row.destructive ? .systemRed : .label) : .secondaryLabel
        content.imageProperties.tintColor = row.enabled ? (row.destructive ? .systemRed : .label) : .secondaryLabel

        cell.contentConfiguration = content
        cell.backgroundColor = .clear
        cell.selectionStyle = row.enabled ? .default : .none
        cell.accessoryType = row.children != nil ? .disclosureIndicator : row.checked == true ? .checkmark : .none
        cell.isAccessibilityElement = true
        cell.accessibilityLabel = row.label
        cell.accessibilityTraits = .button
        if !row.enabled { cell.accessibilityTraits.insert(.notEnabled) }
        if row.checked == true { cell.accessibilityTraits.insert(.selected) }
        return cell
    }

    override func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        rows[indexPath.row].enabled ? indexPath : nil
    }

    override func tableView(_ tableView: UITableView, canFocusRowAt indexPath: IndexPath) -> Bool {
        rows[indexPath.row].enabled
    }

    override func tableView(_ tableView: UITableView, canPerformPrimaryActionForRowAt indexPath: IndexPath) -> Bool {
        rows[indexPath.row].enabled
    }

    override func tableView(_ tableView: UITableView, performPrimaryActionForRowAt indexPath: IndexPath) {
        let row = rows[indexPath.row]
        guard row.enabled else { return }
        if let children = row.children {
            let submenu = NativelyToolbarMenuRows(rows: children, title: row.label, select: select, cancel: cancel)
            navigationController?.pushViewController(submenu, animated: true)
        } else {
            select(row.token)
        }
    }

    override var keyCommands: [UIKeyCommand]? {
        [UIKeyCommand(input: UIKeyCommand.inputEscape, modifierFlags: [], action: #selector(escape))]
    }

    override func accessibilityPerformEscape() -> Bool {
        escape()
        return true
    }

    @objc private func escape() {
        if root { cancel() }
        else { navigationController?.popViewController(animated: true) }
    }
}
#endif

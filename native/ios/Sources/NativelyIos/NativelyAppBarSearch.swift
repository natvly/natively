#if canImport(UIKit)
import UIKit

/// A registry marker. UIKit owns the editor and presentation; its retained
/// results controller contains the ordinary Dart presentation root.
final class NativelyAppBarSearch: UIView, UISearchControllerDelegate, UISearchBarDelegate, UITextFieldDelegate,
                                UISearchResultsUpdating {
    let results = NativelySearchResultsController()
    lazy var controller: UISearchController = makeController()

    private func makeController() -> UISearchController {
        let value = UISearchController(searchResultsController: results)
        value.delegate = self
        value.searchBar.delegate = self
        value.searchBar.searchTextField.delegate = self
        value.searchBar.searchTextField.addTarget(self, action: #selector(edited), for: .editingChanged)
        value.showsSearchResultsController = true
        value.obscuresBackgroundDuringPresentation = false
        return value
    }

    // Host registry/route/root validation remains authoritative after a direct
    // presentation has dismissed and UIKit's presenter relationship is nil.
    var associationIsCurrent: (() -> Bool)?
    var openDetachedTab: (() -> Void)?
    private lazy var entryItem = UIBarButtonItem(systemItem: .search,
        primaryAction: UIAction { [weak self] _ in self?.setActive(true) })
    private lazy var entryGroup = UIBarButtonItemGroup(barButtonItems: [entryItem], representativeItem: nil)
    private var savedHidesSearchBar: Bool?
    // UIKit has no supported inline field beside a navigation item's title and
    // items (ADR-0044 amendment 2026-11-01): an explicit field always uses the
    // managed separate row, whatever placement Dart requested.
    private var usesDirectPresentation: Bool {
        if properties["searchEntry"] == .stringValue("none") { return true }
        if #available(iOS 26.0, *) { return false }
        return properties["searchEntry"] == .stringValue("icon")
    }
    private var isAssociated: Bool {
        guard let page, associationIsCurrent?() != false else { return false }
        if usesDirectPresentation {
            guard associationIsCurrent?() == true, resultsRoot != nil,
                  page.navigationItem.searchController == nil else { return false }
            if let presenter = controller.presentingViewController,
               presenter !== page && presenter !== page.navigationController { return false }
            return true
        }
        return page.navigationItem.searchController === controller
    }

    var properties: [String: NativelyValue] = [:]
    var emit: ((String, [UInt8]) -> Void)?
    var environment: ((UIView) -> [UInt8])?
    weak var page: UIViewController?
    private var applying = false
    private var reportedActive = false
    private var reportedResultsRequired = false
    var isBranchAppBarSearch = false
    private(set) var isDismissingBranch = false
    // A completed dismissal authorizes retirement of these exact child views,
    // independently of later presentations using the same retained root.
    final class ResultsRelease {
        weak var root: UIView?
        private let capturedChildren = NSHashTable<UIView>.weakObjects()
        let association: NSObject

        var children: [UIView] { capturedChildren.allObjects }

        var consumed = false {
            didSet {
                if consumed { capturedChildren.removeAllObjects() }
            }
        }

        init(root: UIView, association: NSObject) {
            self.association = association
            self.root = root
            // The registry and publication hold own lifetime retention. A later
            // dismissal proof must not keep an already-deleted lifetime alive.
            root.subviews.forEach { capturedChildren.add($0) }
        }
    }

    private(set) weak var resultsRoot: UIView?
    private var resultsRelease: ResultsRelease?
    private var releaseAssociation = NSObject()

    func releaseFor(_ root: UIView, old: UIView) -> ResultsRelease? {
        guard resultsRoot === root, isAssociated || isBranchAppBarSearch,
              let release = resultsRelease, !release.consumed, release.association === releaseAssociation,
              release.root === root, release.children.contains(where: { $0 === old }) else { return nil }
        return release
    }

    func ownsRelease(_ release: ResultsRelease, root: UIView, old: UIView) -> Bool {
        !release.consumed && release.association === releaseAssociation && release.root === root && resultsRoot === root &&
            (isAssociated || isBranchAppBarSearch) &&
            release.children.contains(where: { $0 === old })
    }

    private var lastEnvironment: [UInt8]?
    private var removalCompletion: ((Bool) -> Void)?
    private var onTabEditorDismissed: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
        // Direct presentation does not send the managed search presentation
        // delegate callbacks. The same retained results controller supplies
        // UIKit's actual appearance boundary without inventing an activity event.
        results.appearing = { [weak self] in
            guard let self, self.usesDirectPresentation, self.owns(self.controller) else { return }
            self.reportResultsRequired(true)
        }
        results.appeared = { [weak self] in
            guard let self, self.usesDirectPresentation, self.owns(self.controller) else { return }
            self.reportActivity()
        }
        results.disappeared = { [weak self] in
            self?.reportCompletedDismissal()
            self?.reportActivity()
        }
        results.changed = { [weak self] _ in self?.refreshEnvironment() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func refreshEnvironment() {
        guard isAssociated, let view = results.viewIfLoaded,
              view.window != nil, view.bounds.width > 0, view.bounds.height > 0,
              let bytes = environment?(view), bytes != lastEnvironment else { return }
        lastEnvironment = bytes
        emit?("searchEnvironment", bytes)
    }

    static func valid(_ name: String, _ value: NativelyValue) -> Bool {
        if value == .nullValue { return names.contains(name) }
        switch (name, value) {
        case ("text", .stringValue), ("hintText", .stringValue), ("queryFontFamily", .stringValue): return true
        case ("hidesSearchBarWhenScrolling", .boolValue): return true
        case ("searchPlacement", .stringValue(let value)): return value == "appBar"
        case ("searchEntry", .stringValue(let value)): return ["icon", "field", "none"].contains(value)
        case ("queryColor", .colorValue), ("queryColor", .extendedColorValue): return true
        case ("resultsRoot", .intValue(let id)): return id > 0
        case ("selectionBase", .intValue(let n)), ("selectionExtent", .intValue(let n)),
             ("composingStart", .intValue(let n)), ("composingEnd", .intValue(let n)): return n >= -1 && n <= Int32.max
        case ("queryFontSize", .doubleValue(let n)): return n.isFinite && n > 0 && n <= 4096
        case ("queryFontWeight", .intValue(let n)): return (100...900).contains(n) && n % 100 == 0
        case ("queryFontStyle", .intValue(let n)): return n == 0 || n == 1
        default: return false
        }
    }

    static let names: Set<String> = ["text", "hintText", "queryFontFamily", "queryColor", "resultsRoot",
        "selectionBase", "selectionExtent", "composingStart", "composingEnd", "queryFontSize", "queryFontWeight", "queryFontStyle", "searchPlacement", "searchEntry", "hidesSearchBarWhenScrolling"]

    static func validEditing(_ p: [String: NativelyValue]) -> Bool {
        let text: String
        if case .stringValue(let value)? = p["text"] { text = value } else { text = "" }
        func index(_ key: String) -> Int64 { if case .intValue(let v)? = p[key] { return v }; return -1 }
        let a = index("selectionBase"), b = index("selectionExtent")
        let c = index("composingStart"), d = index("composingEnd"), count = Int64(text.utf16.count)
        return ((a == -1 && b == -1) || (a >= 0 && b >= 0 && a <= count && b <= count)) &&
            ((c == -1 && d == -1) || (c >= 0 && d >= c && d <= count))
    }

    func attach(to owner: UIViewController) {
        if page === owner { return }
        finishOwnerRemoval(false)
        onTabEditorDismissed = nil
        if !isBranchAppBarSearch {
            releaseAssociation = NSObject()
            resultsRelease?.consumed = true
            resultsRelease = nil
        }
        removeEntry(from: page?.navigationItem)
        if isBranchAppBarSearch, case .stringValue(let text)? = properties["text"] {
            controller.searchBar.searchTextField.text = text
        }
        page = owner
        savedHidesSearchBar = owner.navigationItem.hidesSearchBarWhenScrolling
        owner.definesPresentationContext = true
        // Configuration is resolved before attachment. A direct controller
        // must never briefly enter navigation-item-managed presentation: UIKit
        // retains that setup even after searchController is cleared.
        applyPlacement()
    }

    func attachToSearchTab(_ owner: UIViewController) {
        if page !== owner { controller.searchResultsUpdater = self }
        attach(to: owner)
    }

    func updateSearchResults(for searchController: UISearchController) {
        // UISearchTab may edit through a system field outside our search bar.
        guard owns(searchController),
              properties["text"] != .stringValue(searchController.searchBar.text ?? "") else { return }
        edited()
    }

    private func removeEntry(from item: UINavigationItem?) {
        guard let item else { return }
        if item.searchController === controller { item.searchController = nil }
        updateEntry(in: item, visible: false)
        if let savedHidesSearchBar { item.hidesSearchBarWhenScrolling = savedHidesSearchBar }
    }

    // The search entry participates in the AppBar's existing native projection.
    // Writing the legacy item list while groups are installed clears those groups.
    func updateEntry(in item: UINavigationItem, visible: Bool) {
        if #available(iOS 16.0, *), !item.trailingItemGroups.isEmpty {
            let groups = item.trailingItemGroups
            if visible {
                if !groups.contains(where: { $0 === entryGroup }) {
                    item.trailingItemGroups = groups + [entryGroup]
                }
            } else if groups.contains(where: { $0 === entryGroup }) {
                item.trailingItemGroups = groups.filter { $0 !== entryGroup }
            }
            return
        }

        let items = item.rightBarButtonItems ?? []
        if visible {
            if !items.contains(where: { $0 === entryItem }) {
                item.rightBarButtonItems = items + [entryItem]
            }
        } else if items.contains(where: { $0 === entryItem }) {
            item.rightBarButtonItems = items.filter { $0 !== entryItem }
        }
    }

    private func applyPlacement() {
        results.declaresNoContentScrollView = usesDirectPresentation
        guard !isDismissingBranch, let item = page?.navigationItem else { return }
        let field = properties["searchEntry"] == .stringValue("field")
        let integrated = !field && properties["searchPlacement"] == .stringValue("appBar")
        let icon = properties["searchEntry"] == .stringValue("icon")
        if usesDirectPresentation {
            if item.searchController === controller { item.searchController = nil }
            if icon { updateEntry(in: item, visible: true) }
        } else {
            item.searchController = controller
            if #available(iOS 26.0, *) {
                item.preferredSearchBarPlacement = icon ? .integratedButton : (field ? .stacked : (integrated ? .integrated : .automatic))
                item.searchBarPlacementAllowsToolbarIntegration = !integrated
            } else if #available(iOS 16.0, *) {
                item.preferredSearchBarPlacement = field || integrated ? .stacked : .automatic
            }
        }
        if !icon { updateEntry(in: item, visible: false) }
        item.hidesSearchBarWhenScrolling = field
            ? properties["hidesSearchBarWhenScrolling"] == .boolValue(true)
            : (savedHidesSearchBar ?? item.hidesSearchBarWhenScrolling)
    }

    func attachResults(_ root: UIView) {
        if resultsRoot !== root {
            releaseAssociation = NSObject()
            resultsRelease?.consumed = true
            resultsRelease = nil
            resultsRoot = root
        }
        guard root.superview !== results.view else { return }
        results.view.subviews.forEach { $0.removeFromSuperview() }
        root.removeFromSuperview()
        results.view.addSubview(root)
        results.view.setNeedsLayout()
    }

    func apply(_ next: [String: NativelyValue]) {
        let previous = properties
        properties = next
        applyPlacement()
        let editor = controller.searchBar.searchTextField
        applying = true
        defer { applying = false }
        if previous["text"] != next["text"] {
            if case .stringValue(let text)? = next["text"] { editor.text = text } else { editor.text = "" }
        }
        if case .stringValue(let hint)? = next["hintText"] { controller.searchBar.placeholder = hint }
        else { controller.searchBar.placeholder = nil }
        if let color = next["queryColor"]?.uiColor { editor.textColor = color }
        else { editor.textColor = nil }

        entryItem.accessibilityLabel = controller.searchBar.placeholder

        // UIKit can bound the presented editor's Dynamic Type category below
        // the application category. Resolve the native font in its own traits;
        // a global reference would override that native accessibility policy.
        do {
            let field = editor
            let reference = UISearchBar().searchTextField.font ?? field.font!
            var font = reference
            if let style = reference.fontDescriptor.object(forKey: .textStyle) as? String {
                font = UIFont.preferredFont(forTextStyle: UIFont.TextStyle(rawValue: style),
                    compatibleWith: field.traitCollection)
            }
            if case .stringValue(let family)? = next["queryFontFamily"] {
                font = UIFont(name: family, size: font.pointSize) ?? font
            }
            if case .doubleValue(let size)? = next["queryFontSize"] { font = font.withSize(size) }
            if case .intValue(let weight)? = next["queryFontWeight"] {
                let weights: [Int64: UIFont.Weight] = [100: .ultraLight, 200: .thin, 300: .light, 400: .regular,
                    500: .medium, 600: .semibold, 700: .bold, 800: .heavy, 900: .black]
                let descriptor = font.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weights[weight]!.rawValue]])
                font = UIFont(descriptor: descriptor, size: font.pointSize)
            }
            if case .intValue(let style)? = next["queryFontStyle"] {
                var traits = font.fontDescriptor.symbolicTraits
                if style == 1 { traits.insert(.traitItalic) } else { traits.remove(.traitItalic) }
                if let descriptor = font.fontDescriptor.withSymbolicTraits(traits) {
                    font = UIFont(descriptor: descriptor, size: font.pointSize)
                }
            }
            field.font = font
        }

        if ["text", "selectionBase", "selectionExtent", "composingStart", "composingEnd"].contains(where: { previous[$0] != next[$0] }) {
            func offset(_ key: String) -> Int { if case .intValue(let v)? = next[key] { return Int(v) }; return -1 }
            let start = offset("composingStart"), end = offset("composingEnd")
            if start >= 0 && end > start, let text = editor.text {
                let prefix = editor.position(from: editor.beginningOfDocument, offset: start)!
                let suffix = editor.position(from: editor.beginningOfDocument, offset: end)!
                editor.selectedTextRange = editor.textRange(from: prefix, to: suffix)
                editor.setMarkedText((text as NSString).substring(with: NSRange(location: start, length: end - start)), selectedRange: NSRange(location: end - start, length: 0))
            } else { editor.unmarkText() }
            let a = offset("selectionBase"), b = offset("selectionExtent")
            if a >= 0 && b >= 0,
               let first = editor.position(from: editor.beginningOfDocument, offset: min(a, b)),
               let last = editor.position(from: editor.beginningOfDocument, offset: max(a, b)) {
                editor.selectedTextRange = editor.textRange(from: first, to: last)
            }
        }
    }

    func setActive(_ active: Bool) {
        guard isAssociated, !active || !isDismissingBranch else { return }
        if active, let openDetachedTab {
            openDetachedTab()
            return
        }
        if active && usesDirectPresentation {
            guard !controller.isActive, controller.presentingViewController == nil,
                  let page, page.presentedViewController == nil else { return }
            // Present above the containing navigation chrome. Presenting from
            // its child leaves the direct editor beneath that chrome on iPad.
            let presenter = page.navigationController ?? page
            guard presenter.presentedViewController == nil else { return }
            presenter.present(controller, animated: true)
        } else { controller.isActive = active }
    }

    func applyDetachedTheme(tint: UIColor?, style: UIUserInterfaceStyle) {
        controller.overrideUserInterfaceStyle = style
        controller.searchBar.tintColor = tint
        results.overrideUserInterfaceStyle = style
    }

    /// Only this route's managed search transition may precede its removal.
    func ownsTransition(_ transition: UIViewControllerTransitionCoordinator) -> Bool {
        guard let page else { return false }
        let from = transition.viewController(forKey: .from)
        let to = transition.viewController(forKey: .to)
        return (from === page || from === page.navigationController) && to === controller ||
            from === controller && (to === page || to === page.navigationController)
    }

    var needsOwnerRemovalDismissal: Bool {
        controller.isActive || controller.presentingViewController != nil || removalCompletion != nil ||
            controller.transitionCoordinator.map { ownsTransition($0) } == true
    }

    var hasPendingOwnerRemovalDismissal: Bool { removalCompletion != nil }

    func dismissForInactiveBranch(completion: @escaping (UIViewController) -> Void) {
        guard let owner = page, !isDismissingBranch, !hasPendingOwnerRemovalDismissal else { return }
        isDismissingBranch = true
        let finish: (Bool) -> Void = { [weak self, weak owner] succeeded in
            guard let self, let owner, self.page === owner else { return }
            self.isDismissingBranch = false
            guard succeeded else { return }
            self.removeEntry(from: owner.navigationItem)
            self.associationIsCurrent = nil
            self.page = nil
            completion(owner)
        }
        if needsOwnerRemovalDismissal { dismissBeforeOwnerRemoval(completion: finish) }
        else { finish(true) }
    }

    var awaitsTabEditorDismissal: Bool { onTabEditorDismissed != nil }

    func prepareTabEditorActivation(onDismissed: @escaping () -> Void) {
        onTabEditorDismissed = onDismissed
    }

    func dismissBeforeOwnerRemoval(completion: @escaping (Bool) -> Void) {
        guard removalCompletion == nil, let owner = page,
              isAssociated else { completion(false); return }
        // Capture completion ownership so a retired UIKit callback cannot
        // finish a later handoff on the same search owner.
        var completed = false
        let finish: (Bool) -> Void = { [weak self] succeeded in
            guard !completed else { return }
            completed = true
            self?.removalCompletion = nil
            completion(succeeded)
        }
        removalCompletion = finish
        // An opening/closing transition must reach its own UIKit completion
        // before explicit dismissal. Cancellation retains the removal intent.
        if let transition = controller.transitionCoordinator, ownsTransition(transition) {
            let registered = transition.animate(alongsideTransition: nil) { [weak self, weak owner] _ in
                guard !completed else { return }
                guard let self else { finish(false); return }
                guard let owner, self.page === owner else { finish(false); return }
                self.dismissOwnedSurface(from: owner, isCurrent: { !completed }, completion: finish)
            }
            if registered { return }
            // UIKit declined registration: only a settled surface is safe.
            guard controller.transitionCoordinator == nil else { finish(false); return }
        }
        dismissOwnedSurface(from: owner, isCurrent: { !completed }, completion: finish)
    }

    private func dismissOwnedSurface(from owner: UIViewController, isCurrent: @escaping () -> Bool,
                                     completion: @escaping (Bool) -> Void) {
        guard removalCompletion != nil, page === owner,
              isAssociated else { completion(false); return }
        if controller.presentingViewController != nil {
            controller.dismiss(animated: true) { [weak self, weak owner] in
                guard isCurrent() else { return }
                guard let self else { completion(false); return }
                guard let owner, self.page === owner else { completion(false); return }
                self.reportCompletedDismissal()
                self.reportActivity()
                completion(self.controller.presentingViewController == nil)
            }
        } else {
            controller.isActive = false
            reportCompletedDismissal()
            reportActivity()
            completion(true)
        }
    }

    private func finishOwnerRemoval(_ succeeded: Bool) {
        removalCompletion?(succeeded)
    }

    func teardown() {
        releaseAssociation = NSObject()
        resultsRelease?.consumed = true
        resultsRelease = nil
        resultsRoot = nil
        finishOwnerRemoval(false)
        onTabEditorDismissed = nil
        openDetachedTab = nil
        emit = nil
        results.changed = nil
        results.appearing = nil
        results.appeared = nil
        results.disappeared = nil
        controller.isActive = false
        removeEntry(from: page?.navigationItem)
        associationIsCurrent = nil
        page = nil
    }

    private func owns(_ searchController: UISearchController) -> Bool {
        searchController === controller && isAssociated
    }

    func willPresentSearchController(_ searchController: UISearchController) {
        guard owns(searchController) else { return }
        reportResultsRequired(true)
    }

    func didPresentSearchController(_ searchController: UISearchController) {
        guard owns(searchController) else { return }
        if searchController.isActive { reportResultsRequired(true) }
        reportActivity()
    }

    func willDismissSearchController(_ searchController: UISearchController) {
        guard owns(searchController) else { return }
        // An opening reversed before didPresent can finish through the public
        // transition completion rather than the dismissal delegate. Observe
        // that completion; the hidden-outcome check still owns release.
        searchController.transitionCoordinator?.animate(alongsideTransition: nil) { [weak self, weak searchController] _ in
            guard let self, let searchController, self.owns(searchController) else { return }
            self.reportCompletedDismissal()
        }
    }

    func didDismissSearchController(_ searchController: UISearchController) {
        guard owns(searchController) else { return }
        // A compact bar can retain its search-time material until its next
        // container layout (also reproduced with plain UIKit). Invalidate only
        // after completed dismissal, without changing visibility or appearance.
        if !searchController.isActive, searchController.presentingViewController == nil,
           let page, let navigation = page.navigationController,
           navigation.topViewController === page {
            navigation.navigationBar.setNeedsLayout()
            navigation.view.setNeedsLayout()
            navigation.view.layoutIfNeeded()
        }
        reportCompletedDismissal()
        reportActivity()
    }

    private func reportResultsRequired(_ required: Bool) {
        if required && isDismissingBranch { return }
        guard required != reportedResultsRequired else { return }
        if !required, let root = resultsRoot {
            resultsRelease = ResultsRelease(root: root, association: releaseAssociation)
        }
        reportedResultsRequired = required
        emit?("searchResultsRequired", [required ? 1 : 0])
    }

    private func reportCompletedDismissal() {
        // A results-controller disappearance is a public completed-appearance
        // callback, including an opening reversed before didPresent. It is not
        // sufficient when a covering surface leaves search active/presented.
        guard owns(controller), !controller.isActive,
              controller.presentingViewController == nil else { return }
        // UIKit's dismissal policy may clear the query between willDismiss and
        // didDismiss without any public text callback. Report that native
        // outcome once; replaying the previous query would override UIKit.
        let recorded: String
        if case .stringValue(let text)? = properties["text"] { recorded = text } else { recorded = "" }
        if (controller.searchBar.searchTextField.text ?? "") != recorded { edited() }
        reportResultsRequired(false)
        let onDismissed = onTabEditorDismissed
        onTabEditorDismissed = nil
        onDismissed?()
    }

    private func reportActivity() {
        let active = controller.isActive
        if active && isDismissingBranch { return }
        if active != reportedActive {
            reportedActive = active
            emit?("searchActivity", [active ? 1 : 0])
        }
    }

    @objc private func edited() {
        guard !applying, !isBranchAppBarSearch || (isAssociated && !isDismissingBranch) else { return }
        let field = controller.searchBar.searchTextField
        let text = field.text ?? ""
        func offset(_ value: UITextPosition?) -> Int32 { value.map { Int32(field.offset(from: field.beginningOfDocument, to: $0)) } ?? -1 }
        let ranges = [offset(field.selectedTextRange?.start), offset(field.selectedTextRange?.end),
                      offset(field.markedTextRange?.start), offset(field.markedTextRange?.end)]
        properties["text"] = .stringValue(text)
        for (key, value) in zip(["selectionBase", "selectionExtent", "composingStart", "composingEnd"], ranges) {
            properties[key] = .intValue(Int64(value))
        }
        var bytes: [UInt8] = []
        func append<T>(_ value: T) { withUnsafeBytes(of: value) { bytes.append(contentsOf: $0) } }
        append(UInt32(text.utf8.count).littleEndian)
        bytes.append(contentsOf: text.utf8)
        for value in ranges { append(value.littleEndian) }
        emit?("edit", bytes)
    }

    func textFieldDidChangeSelection(_ textField: UITextField) { edited() }
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        guard !isBranchAppBarSearch || (isAssociated && !isDismissingBranch) else { return }
        let text = searchBar.text ?? ""
        var size = UInt32(text.utf8.count).littleEndian
        var bytes = withUnsafeBytes(of: &size) { Array($0) }
        bytes.append(contentsOf: text.utf8)
        emit?("submit", bytes)
    }
}

final class NativelySearchResultsController: UIViewController {
    private var ownsDetachedScrollEdges = false
    private weak var detachedScroll: UIScrollView?

    var changed: ((UIView) -> Void)?
    var appearing: (() -> Void)?
    var appeared: (() -> Void)?
    var disappeared: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
    }

    // Dart consumes this container's safe area once through the results
    // root's MediaQuery. A directly presented search controller otherwise
    // adjusts a retained results scroll view as its own content scroll view,
    // adding a second native inset and moving its offset on reopening.
    // Managed navigation-item search keeps that scroll view designated: UIKit
    // drives native large-title collapse from its position, and an override
    // returning nil (or UIKit's nil default) would disable that observation.
    var declaresNoContentScrollView = false

    func configureDetachedScroll(_ next: UIScrollView?) {
        ownsDetachedScrollEdges = true
        guard detachedScroll !== next else { return }
        detachedScroll?.contentInsetAdjustmentBehavior = .never
        detachedScroll = next
        next?.contentInsetAdjustmentBehavior = .automatic
        setContentScrollView(next, for: .top)
        setContentScrollView(next, for: .bottom)
    }

    override func contentScrollView(for edge: NSDirectionalRectEdge) -> UIScrollView? {
        guard !declaresNoContentScrollView else { return nil }
        if ownsDetachedScrollEdges { return detachedScroll }
        return super.contentScrollView(for: edge) ?? Self.firstScrollView(in: view)
    }

    private static func firstScrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        for child in view.subviews {
            if let scroll = firstScrollView(in: child) { return scroll }
        }
        return nil
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        appearing?()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appeared?()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        disappeared?()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.window != nil, view.bounds.width > 0, view.bounds.height > 0 else { return }
        // The root fills this local container; Dart consumes its local safe and
        // keyboard insets through the ordinary inherited environment.
        for child in view.subviews { child.frame = view.bounds }
        changed?(view)
    }
}
#endif

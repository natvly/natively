#if canImport(UIKit)
import UIKit
import CoreFoundation

enum NativelyTabArtwork {
    static func decode(_ value: NativelyValue) -> [Int: UInt64]? {
        if value == .nullValue { return [:] }
        guard case .stringValue(let encoded) = value,
              let descriptor = (try? JSONSerialization.jsonObject(with: Data(encoded.utf8))) as? [Any],
              descriptor.count == 2, integer(descriptor[0]) == 1,
              let pairs = descriptor[1] as? [[Any]], (1...5).contains(pairs.count) else { return nil }

        var previous: Int64 = -1
        var roots = Set<UInt64>()
        var result: [Int: UInt64] = [:]
        for pair in pairs {
            guard pair.count == 2, let index = integer(pair[0]), index > previous, index < 5,
                  let source = integer(pair[1]), source > 0,
                  roots.insert(UInt64(source)).inserted else { return nil }
            previous = index
            result[Int(index)] = UInt64(source)
        }
        return result
    }

    private static func integer(_ value: Any) -> Int64? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID()
            else { return nil }
        return number as? Int64
    }

    static func capture(_ root: UIView, scale: CGFloat) -> UIImage? {
        let extent = root.bounds.size
        guard extent.width > 0, extent.height > 0, extent.width <= 24.01, extent.height <= 24.01
            else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        root.layoutIfNeeded()
        return UIGraphicsImageRenderer(size: extent, format: format).image {
            root.layer.render(in: $0.cgContext)
        }.withRenderingMode(.alwaysOriginal)
    }
}

private let legacyAccessoryHeight: CGFloat = 52
private let overlappingLegacyAccessoryHeight: CGFloat = 64

func supportsLegacyStandaloneAccessoryUnderlap(majorVersion: Int) -> Bool {
    majorVersion == 18
}

private func accessoryOptionsVersion(
    modern: Int,
    osMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
) -> Int {
    osMajorVersion >= 26 ? modern : 12
}

private func decodeNavigationBadgeStrings(_ value: Any, count: Int) -> [String?]? {
    guard let items = value as? [Any], items.count == count else { return nil }
    var badges: [String?] = []
    for item in items {
        if item is NSNull { badges.append(nil) }
        else if let text = item as? String { badges.append(text) }
        else { return nil }
    }
    return badges
}

private func validNavigationOptionsVersion(_ value: Any?, expected: Int = 1) -> Bool {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return false }
    return number == NSNumber(value: expected)
}

private func decodeProminentDestinationIndex(_ value: Any, count: Int) -> Int? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
          let index = number as? Int, (0..<count).contains(index) else { return nil }
    return index
}

struct NativelyTabCustomization: Equatable {
    enum Placement: String {
        case automatic, fixed, movable, optional, pinned, sidebarOnly

        var requiresExtendedOptions: Bool { self == .pinned || self == .sidebarOnly }
        var allowsVisibilityCustomization: Bool { self != .fixed && self != .pinned }

        @available(iOS 18.0, *)
        var native: UITab.Placement {
            switch self {
            case .automatic: return .automatic
            case .fixed: return .fixed
            case .movable: return .movable
            case .optional: return .optional
            case .pinned: return .pinned
            case .sidebarOnly: return .sidebarOnly
            }
        }
    }

    struct Entry: Equatable {
        let id: String
        let placement: Placement
        let allowsHiding: Bool
        let hiddenByDefault: Bool

        @available(iOS 18.0, *)
        func apply(to tab: UITab) {
            tab.preferredPlacement = placement.native
            tab.allowsHiding = allowsHiding
            tab.isHiddenByDefault = hiddenByDefault
            if placement == .sidebarOnly, hiddenByDefault { tab.isHidden = true }
        }
    }

    struct SectionVisibility: Equatable {
        let allowsHiding: Bool
        let hiddenByDefault: Bool

        @available(iOS 18.0, *)
        func apply(to tab: UITab) {
            tab.allowsHiding = allowsHiding
            tab.isHiddenByDefault = hiddenByDefault
            if hiddenByDefault { tab.isHidden = true }
        }
    }

    let id: String
    let entries: [Entry]
    let reorderGroup: Bool
    let sectionVisibility: [SectionVisibility]?

    var requiresExtendedOptions: Bool {
        sectionVisibility != nil || entries.contains { $0.placement.requiresExtendedOptions }
    }

    @available(iOS 27.0, *)
    static func decode(_ raw: Any, counts: ClosedRange<Int>, enabled: [Bool],
                       sectionCount: Int? = nil) -> Self? {
        guard let object = raw as? [String: Any],
              Set(object.keys).isSubset(of: ["id", "destinations", "reorderGroup", "sectionVisibility"]),
              let id = object["id"] as? String,
              !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let tuples = object["destinations"] as? [[Any]], counts.contains(tuples.count)
        else { return nil }
        var reorderGroup = false
        if let flag = object["reorderGroup"] as? NSNumber {
            guard sectionCount != nil, CFGetTypeID(flag) == CFBooleanGetTypeID(), flag.boolValue else { return nil }
            reorderGroup = true
        } else if object["reorderGroup"] != nil {
            return nil
        }
        var ids = Set<String>()
        var entries: [Entry] = []
        for tuple in tuples {
            guard tuple.count == 4, let id = tuple[0] as? String,
                  !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  id != UISearchTab.identifier, ids.insert(id).inserted,
                  let name = tuple[1] as? String, let placement = Placement(rawValue: name),
                  let hides = tuple[2] as? NSNumber, CFGetTypeID(hides) == CFBooleanGetTypeID(),
                  let hidden = tuple[3] as? NSNumber, CFGetTypeID(hidden) == CFBooleanGetTypeID(),
                  !hidden.boolValue || hides.boolValue,
                  placement.allowsVisibilityCustomization || !hides.boolValue else { return nil }
            entries.append(Entry(id: id, placement: placement,
                                 allowsHiding: hides.boolValue, hiddenByDefault: hidden.boolValue))
        }
        guard zip(entries, enabled).contains(where: { $0.0.placement == .fixed && $0.1 }) else { return nil }
        var sectionVisibility: [SectionVisibility]?
        if let raw = object["sectionVisibility"] {
            guard let sectionCount, let tuples = raw as? [[NSNumber]], tuples.count == sectionCount else { return nil }
            var policies: [SectionVisibility] = []
            for (index, tuple) in tuples.enumerated() {
                guard tuple.count == 2, tuple.allSatisfy({ CFGetTypeID($0) == CFBooleanGetTypeID() }),
                      index != 0 || !tuple[0].boolValue,
                      !tuple[1].boolValue || tuple[0].boolValue else { return nil }
                policies.append(SectionVisibility(allowsHiding: tuple[0].boolValue, hiddenByDefault: tuple[1].boolValue))
            }
            guard policies.contains(where: \.allowsHiding) else { return nil }
            sectionVisibility = policies
        }
        return Self(id: id, entries: entries, reorderGroup: reorderGroup, sectionVisibility: sectionVisibility)
    }
}

/// An independent UIKit selector. The app owns the sibling body.
final class NativelyNavigationBarView: UITabBar, UITabBarDelegate {
    struct Configuration {
        struct Destination {
            let title: String
            let image: UIImage
            let enabled: Bool
            var selectedImage: UIImage? = nil
            var badgeValue: String? = nil
        }

        let selected: Int
        let acceptsIntents: Bool
        let rightToLeft: Bool
        let destinations: [Destination]
        let minimize: NativelyTabShellView.Configuration.MinimizeBehavior?
        let mode: NativelyTabShellView.Configuration.Mode?
        let primaryScroll: UInt64?
        let prominentDestinationIndex: Int?
        let accessoryRoot: UInt64?
        var hostsPrimaryScroll = false
        var overlapsLegacyAccessory = false
        var customization: NativelyTabCustomization? = nil
        var badgeAppearance: NativelyTabBadgeAppearance? = nil
        var barAppearance: NativelyTabBarAppearance? = nil
        var persistentSearch = false

        private static func flag(_ value: Any) -> Bool? {
            guard let raw = value as? NSNumber, CFGetTypeID(raw) == CFBooleanGetTypeID() else {
                return nil
            }
            return raw.boolValue
        }

        static func decode(
            _ value: String,
            osMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        ) -> Configuration? {
            guard let array = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [Any],
                  (4...5).contains(array.count), let number = array[0] as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(), let selected = number as? Int,
                  let acceptsIntents = flag(array[1]), let rightToLeft = flag(array[2]),
                  let items = array[3] as? [[Any]], (2...5).contains(items.count),
                  items.indices.contains(selected) else { return nil }
            var badges = Array<String?>(repeating: nil, count: items.count)
            var minimize: NativelyTabShellView.Configuration.MinimizeBehavior?
            var mode: NativelyTabShellView.Configuration.Mode?
            var primaryScroll: UInt64?
            var prominentDestinationIndex: Int?
            var accessoryRoot: UInt64?
            var hostsPrimaryScroll = false
            var overlapsLegacyAccessory = false
            var customization: NativelyTabCustomization?
            var badgeAppearance: NativelyTabBadgeAppearance?
            var barAppearance: NativelyTabBarAppearance?
            var persistentSearch = false
            if array.count == 5 {
                guard let options = array[4] as? [String: Any], options.count > 1,
                      Set(options.keys).isSubset(of: ["version", "badges", "iosMinimizeBehavior",
                                                      "iosPrimaryScroll", "iosMode", "iosProminentDestinationIndex",
                                                      "iosBottomAccessoryRoot", "iosHostedPrimaryScroll",
                                                      "iosCustomization", "iosBadgeAppearance", "iosBarAppearance", "iosAutomaticallyActivatesSearch"])
                else { return nil }
                if let raw = options["iosBarAppearance"] {
                    guard osMajorVersion == 18,
                          let decoded = NativelyTabBarAppearance.decode(raw, allowsScrollEdge: false) else { return nil }
                    barAppearance = decoded
                }
                if let raw = options["iosBadgeAppearance"] {
                    guard let decoded = NativelyTabBadgeAppearance.decode(raw) else { return nil }
                    badgeAppearance = decoded
                }
                var version = 1
                if options["iosMinimizeBehavior"] != nil || options["iosMode"] != nil ||
                    options["iosProminentDestinationIndex"] != nil {
                    guard #available(iOS 26.0, *) else { return nil }
                    if let value = options["iosMinimizeBehavior"] {
                        guard let name = value as? String,
                              let policy = NativelyTabShellView.Configuration.MinimizeBehavior(rawValue: name)
                        else { return nil }
                        minimize = policy
                        version = 3
                    }
                    if let value = options["iosMode"] {
                        guard let name = value as? String,
                              let policy = NativelyTabShellView.Configuration.Mode(rawValue: name)
                        else { return nil }
                        mode = policy
                        version = 4
                    }
                    if let value = options["iosProminentDestinationIndex"] {
                        guard #available(iOS 27.0, *),
                              let index = decodeProminentDestinationIndex(value, count: items.count)
                        else { return nil }
                        prominentDestinationIndex = index
                        version = 6
                    }
                }
                if let value = options["iosBottomAccessoryRoot"] {
                    guard let number = value as? NSNumber,
                          CFGetTypeID(number) != CFBooleanGetTypeID(),
                          let id = number as? UInt64, id > 0 else { return nil }
                    accessoryRoot = id
                    version = accessoryOptionsVersion(modern: 10, osMajorVersion: osMajorVersion)
                    if supportsLegacyStandaloneAccessoryUnderlap(majorVersion: osMajorVersion),
                       badgeAppearance != nil || barAppearance != nil ||
                       validNavigationOptionsVersion(options["version"], expected: 13) {
                        version = 13
                        overlapsLegacyAccessory = true
                    }
                }
                if let value = options["iosPrimaryScroll"] {
                    guard minimize != nil, let number = value as? NSNumber,
                          CFGetTypeID(number) != CFBooleanGetTypeID(),
                          let id = number as? UInt64, id > 0 else { return nil }
                    primaryScroll = id
                }
                if let value = options["iosHostedPrimaryScroll"] {
                    guard #available(iOS 27.0, *), flag(value) == true,
                          minimize == .onScrollDown, mode == nil, primaryScroll != nil else { return nil }
                    hostsPrimaryScroll = true
                    version = 11
                }
                if let raw = options["iosCustomization"] {
                    guard #available(iOS 27.0, *), osMajorVersion >= 27,
                          UIDevice.current.userInterfaceIdiom == .pad, mode == .tabSidebar,
                          let value = NativelyTabCustomization.decode(
                            raw, counts: (items.count - 1)...items.count,
                            enabled: items.map { $0.count >= 4 && flag($0[3]) == true })
                    else { return nil }
                    customization = value
                    version = value.requiresExtendedOptions ? 16 : 14
                }
                if let raw = options["iosAutomaticallyActivatesSearch"] {
                    guard #available(iOS 26.0, *), osMajorVersion >= 26, flag(raw) == false else { return nil }
                    persistentSearch = true
                }
                let envelope = persistentSearch ? 18 :
                    (barAppearance != nil ? 17 : (badgeAppearance != nil && version < 16 ? 15 : version))
                guard validNavigationOptionsVersion(options["version"], expected: envelope)
                else { return nil }
                if let value = options["badges"] {
                    guard let decoded = decodeNavigationBadgeStrings(value, count: items.count)
                    else { return nil }
                    badges = decoded
                }
            }
            var destinations: [Destination] = []
            for (index, item) in items.enumerated() {
                guard (item.count == 4 || item.count == 6), let title = item[0] as? String, !title.isEmpty,
                      let symbol = item[1] as? String, let image = UIImage(systemName: symbol),
                      item[2] is NSNull, let enabled = flag(item[3]) else { return nil }
                var selectedImage: UIImage?
                if item.count == 6 {
                    guard let selectedSymbol = item[4] as? String,
                          let selected = UIImage(systemName: selectedSymbol), item[5] is NSNull else { return nil }
                    selectedImage = selected
                }
                destinations.append(Destination(title: title, image: image, enabled: enabled,
                                                selectedImage: selectedImage, badgeValue: badges[index]))
            }
            return Configuration(selected: selected, acceptsIntents: acceptsIntents,
                                 rightToLeft: rightToLeft, destinations: destinations,
                                 minimize: minimize, mode: mode, primaryScroll: primaryScroll,
                                 prominentDestinationIndex: prominentDestinationIndex, accessoryRoot: accessoryRoot,
                                 hostsPrimaryScroll: hostsPrimaryScroll,
                                 overlapsLegacyAccessory: overlapsLegacyAccessory,
                                 customization: customization, badgeAppearance: badgeAppearance,
                                 barAppearance: barAppearance, persistentSearch: persistentSearch)
        }
    }

    private var declaredIndex: Int?
    private(set) var configuration: Configuration?
    private var palette: NativelyThemePalette?
    private let badgeStyling = NativelyTabBadgeStyling()
    private let barStyling = NativelyTabBarStyling()
    private var overlay: NativelyStandaloneTabController?
    var publicationAllowsAttachment: (() -> Bool)?
    var hostedScrollAllowsAttachment: ((UInt64) -> Bool)?
    var onIntent: ((UInt8) -> Void)?
    var onChrome: ((Double) -> Void)?
    var onObstruction: (([UInt8]) -> Void)?
    var onAccessoryViewport: (([UInt8]) -> Void)?
    var onAccessoryAllocation: ((UInt64, UIView, [UInt8]) -> Void)?
    var onHostedScroll: ((UInt64) -> Bool)?
    var environment: ((UIView) -> [UInt8])?
    var onSearchChrome: ((UIViewController, Bool) -> Void)?
    private var reportedHostedScroll: UInt64 = 0
    private var hostedScrollReportPending = false
    private var legacyAccessory: NativelyTabShellView.AccessoryContentView?
    private var legacyAccessoryReportPending = false
    private var lastLegacyAccessoryViewport: [UInt8]?

    var hostedPrimaryScroll: UInt64? { overlay?.hostedPrimaryScroll?.id }

    func hostsCanonicalScroll(_ id: UInt64, in parent: UIView, at index: Int) -> Bool {
        guard let placement = overlay?.hostedPrimaryScroll, placement.id == id,
              placement.parent === parent, placement.siblingIndex == index,
              let pane = placement.pane, let scroll = placement.scroll else { return false }
        return scroll.superview === pane.view
    }

    func restoreHostedPrimaryScroll() {
        overlay?.restoreHostedPrimaryScroll()
    }

    func retireHostedScrollReporting() {
        restoreHostedPrimaryScroll()
        reportedHostedScroll = 0
    }

    func setHostedScrollFrame(_ frame: CGRect) -> Bool {
        overlay?.setHostedScrollFrame(frame) ?? false
    }

    @available(iOS 26.0, *)
    func reconcileHostedPrimaryScroll() {
        updateSearchContainment()
        overlay?.associatePrimaryScroll()
        scheduleHostedScrollReport()
    }

    fileprivate func scheduleHostedScrollReport() {
        guard !hostedScrollReportPending, (hostedPrimaryScroll ?? 0) != reportedHostedScroll else { return }
        hostedScrollReportPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.hostedScrollReportPending = false
            guard self.publicationAllowsAttachment?() == true else { return }
            // Sample current ownership at delivery. A queued release cannot
            // clear a replacement that has already attached to this same bar.
            let current = self.hostedPrimaryScroll ?? 0
            guard current != self.reportedHostedScroll else { return }
            if self.onHostedScroll?(current) == true { self.reportedHostedScroll = current }
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
    }

    required init?(coder: NSCoder) { return nil }

    func setLegacyAccessory(_ root: UIView?) {
        let overlaps = configuration?.overlapsLegacyAccessory == true
        if legacyAccessory?.root !== root ||
            (root != nil && legacyAccessory?.overlapsLegacyBody != overlaps) {
            legacyAccessory?.onAllocationChanged = nil
            legacyAccessory?.root.removeFromSuperview()
            legacyAccessory?.removeFromSuperview()
            lastLegacyAccessoryViewport = nil
            legacyAccessory = root.map {
                NativelyTabShellView.AccessoryContentView(root: $0, legacy: true, overlapsLegacyBody: overlaps)
            }
            legacyAccessory?.onAllocationChanged = { [weak self] in self?.scheduleLegacyAccessoryReport() }
        }
        placeLegacyAccessory()
    }

    private func placeLegacyAccessory() {
        guard let content = legacyAccessory else { return }
        guard let parent = superview, publicationAllowsAttachment?() == true else {
            content.removeFromSuperview()
            return
        }
        if content.superview !== parent { parent.addSubview(content) }
        content.placeAbove(frame)
        // An empty presentation can report its first size before Scaffold
        // adds the corresponding space. That provisional strip takes no hits.
        let hidden = isHidden || frame.minY < parent.bounds.minY + content.legacyHeight - 0.5
        if content.isHidden != hidden {
            content.isHidden = hidden
            scheduleLegacyAccessoryReport()
        }
    }

    private func scheduleLegacyAccessoryReport() {
        guard legacyAccessory != nil, !legacyAccessoryReportPending, window != nil else { return }
        legacyAccessoryReportPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.legacyAccessoryReportPending = false
            guard let content = self.legacyAccessory, let rootId = self.configuration?.accessoryRoot,
                  !self.isHidden, content.superview === self.superview,
                  content.window?.windowScene?.activationState == .foregroundActive,
                  self.publicationAllowsAttachment?() == true,
                  !content.root.bounds.isEmpty,
                  let bytes = self.environment?(content.root), !bytes.isEmpty else { return }
            var id = rootId.littleEndian
            var clearance = Double(content.bounds.height).bitPattern.littleEndian
            let payload: [UInt8] = [0x81] + withUnsafeBytes(of: &id) { Array($0) }
                + withUnsafeBytes(of: &clearance) { Array($0) } + bytes
            guard self.lastLegacyAccessoryViewport != payload else { return }
            self.lastLegacyAccessoryViewport = payload
            self.onAccessoryViewport?(payload)
        }
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        placeLegacyAccessory()
    }

    func applyTheme(_ theme: NativelyThemePalette?) {
        palette = theme
        tintColor = (theme?.accent ?? theme?.roles?["primary"]).map(NativelyTextStyleResolver.resolveColor)
        unselectedItemTintColor = theme?.roles?["onSurfaceVariant"].map(NativelyTextStyleResolver.resolveColor)
        overrideUserInterfaceStyle = theme.map { $0.brightness == 0 ? .dark : .light } ?? .unspecified
        overlay?.applyTheme(tint: tintColor, unselected: unselectedItemTintColor,
                           style: overrideUserInterfaceStyle)
    }

    private var artworkImages: [Int: UIImage] = [:]

    func projectArtwork(_ images: [Int: UIImage]) {
        let affected = Set(artworkImages.keys).union(images.keys)
        artworkImages = images
        if #available(iOS 26.0, *) { overlay?.projectArtwork(images) }
        guard let items, let configuration else { return }
        for index in affected where items.indices.contains(index) && configuration.destinations.indices.contains(index) {
            let base = configuration.destinations[index]
            let item = items[index]
            let image = images[index] ?? base.image
            let selected = images[index] ?? base.selectedImage
            if item.image != image { item.image = image }
            if item.selectedImage != selected { item.selectedImage = selected }
        }
    }

    func configure(_ model: Configuration) {
        configuration = model
        if #available(iOS 26.0, *), let overlay {
            overlay.configure(model)
            overlay.projectArtwork(artworkImages)
        }
        var destinations = items ?? []
        let nativeIndex = selectedItem?.tag
        let itemCountChanged = destinations.count != model.destinations.count
        if destinations.count > model.destinations.count {
            destinations.removeLast(destinations.count - model.destinations.count)
        }
        while destinations.count < model.destinations.count {
            destinations.append(UITabBarItem(title: nil, image: nil, tag: destinations.count))
        }
        semanticContentAttribute = model.rightToLeft ? .forceRightToLeft : .forceLeftToRight
        for (item, destination) in zip(destinations, model.destinations) {
            item.title = destination.title
            item.image = destination.image
            item.selectedImage = destination.selectedImage
            item.isEnabled = destination.enabled && model.acceptsIntents
            if item.badgeValue != destination.badgeValue { item.badgeValue = destination.badgeValue }
        }
        if itemCountChanged { setItems(destinations, animated: false) }
        badgeStyling.apply(alpha != 0 ? model.badgeAppearance : nil, to: destinations)
        updateIndependentBarAppearance()
        if declaredIndex != model.selected {
            selectedItem = destinations[model.selected]
        } else if itemCountChanged {
            selectedItem = destinations[nativeIndex.flatMap {
                destinations.indices.contains($0) ? $0 : nil
            } ?? model.selected]
        }
        declaredIndex = model.selected
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        if item.isEnabled { onIntent?(UInt8(item.tag)) }
    }

    @available(iOS 26.0, *)
    func attachSearch(_ search: NativelyAppBarSearch) -> UIViewController {
        if let overlay, overlay.search === search { return overlay.searchPage }
        detachSearch()
        let controller = NativelyStandaloneTabController(bar: self, search: search)
        overlay = controller
        search.openDetachedTab = { [weak controller] in controller?.open() }
        if let configuration {
            controller.configure(configuration, nativeSelection: selectedItem?.tag)
        }
        applyTheme(palette)
        return controller.searchPage
    }

    @available(iOS 26.0, *)
    func updateController(scroll: NativelyScrollView?, hasSearch: Bool, accessory: UIView? = nil,
                          hostedScrollId: UInt64? = nil, hostedRouteRoot: UIView? = nil) {
        guard let configuration else { return }
        if !hasSearch && configuration.minimize == nil && configuration.mode == nil &&
            configuration.prominentDestinationIndex == nil && accessory == nil {
            detachSearch()
            return
        }
        if !hasSearch && (overlay == nil || overlay?.search != nil) {
            detachSearch()
            let controller = NativelyStandaloneTabController(bar: self, search: nil)
            overlay = controller
            controller.configure(configuration, nativeSelection: selectedItem?.tag)
            applyTheme(palette)
        }
        overlay?.primaryScroll = scroll
        overlay?.hostedScrollId = hostedScrollId
        overlay?.hostedRouteRoot = hostedRouteRoot
        overlay?.setAccessory(accessory)
        reconcileHostedPrimaryScroll()
    }

    func ownsSearch(_ search: NativelyAppBarSearch, page: UIViewController) -> Bool {
        overlay?.search === search && overlay?.searchPage === page
    }

    func rememberNativeSelection(_ index: Int) {
        selectedItem = items?.first { $0.tag == index }
    }

    func activeSearch(in route: UIViewController) -> NativelyAppBarSearch? {
        overlay?.activeSearch(in: route)
    }

    func detachSearch() {
        overlay?.search?.openDetachedTab = nil
        if #available(iOS 26.0, *) { overlay?.setAccessory(nil) }
        overlay?.detach()
        overlay = nil
        setIndependentBarVisible(true)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateSearchContainment()
        placeLegacyAccessory()
        updateIndependentBarAppearance()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateSearchContainment()
        placeLegacyAccessory()
        updateIndependentBarAppearance()
    }

    func updateSearchContainment() {
        guard let overlay else { return }
        var view: UIView? = self
        while let current = view, !current.isHidden { view = current.superview }
        // UIKit takes a covered route out of the window during a push. Keep
        // its child and adjusted insets while that same route owns the pane.
        if window == nil, view == nil, overlay.retainsCoveredOrdinaryPane { return }
        if window == nil || view != nil {
            overlay.detach()
            setIndependentBarVisible(true)
        } else if publicationAllowsAttachment?() == true {
            setIndependentBarVisible(!overlay.attachToRoute())
        }
    }

    private func updateIndependentBarAppearance() {
        let visible = window != nil && !isHidden && alpha > 0
        barStyling.apply(visible ? configuration?.barAppearance : nil, to: self)
    }

    private func setIndependentBarVisible(_ visible: Bool) {
        let newAlpha: CGFloat = visible ? 1 : 0
        guard alpha != newAlpha else { return }
        badgeStyling.apply(visible ? configuration?.badgeAppearance : nil, to: items ?? [])
        alpha = newAlpha
        updateIndependentBarAppearance()
    }
}

/// A locally contained UIKit tab controller above a Dart-owned route body.
/// The managed bar stays inside its controller in both size classes.
private final class NativelyStandaloneTabController: UIView, UITabBarControllerDelegate {
    private final class Controller: UITabBarController {
        var didLayoutChrome: (() -> Void)?

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            didLayoutChrome?()
        }
    }

    private weak var bar: NativelyNavigationBarView?
    weak var search: NativelyAppBarSearch?
    let searchPage = UIViewController()
    private let tabs = Controller()
    private let badgeStyling = NativelyTabBadgeStyling()
    private var tabObjects: [AnyObject] = []
    @available(iOS 18.0, *)
    private var authoredTabs: [UITab] { tabObjects.compactMap { $0 as? UITab } }
    private lazy var searchNavigation = UINavigationController(rootViewController: searchPage)
    private lazy var closeItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
        guard let self, let search = self.search else { return }
        if search.controller.isActive {
            search.setActive(false)
        } else if let index = self.declaredIndex {
            self.restorePadOrigin(index)
        }
    })
    private var persistentSearch: Bool { bar?.configuration?.persistentSearch == true }
    private var searchOwnsChrome: Bool {
        guard #available(iOS 26.0, *), tabs.selectedTab is UISearchTab else { return false }
        return !persistentSearch || search?.awaitsTabEditorDismissal == true ||
            search?.controller.isActive == true
    }

    private var declaredIndex: Int?
    private var destinations: [NativelyNavigationBarView.Configuration.Destination] = []
    private var reportedTop: CGFloat?
    private var reportedObstruction: (viewport: CGRect, guide: CGRect, regular: Bool)?
    private var chromeUpdateScheduled = false
    private var lastAccessoryViewport: [UInt8]?
    private var restingAccessoryClearance = 0.0

    weak var primaryScroll: NativelyScrollView?
    private weak var scrollPane: UIViewController?
    private weak var observedScroll: NativelyScrollView?
    private var hasMode = false
    weak var hostedRouteRoot: UIView?
    var hostedScrollId: UInt64?
    private(set) var hostedPrimaryScroll: HostedPrimaryScroll?

    var retainsCoveredOrdinaryPane: Bool {
        guard #available(iOS 27.0, *), let bar, let route = tabs.parent,
              let hostedRouteRoot, hostedRouteRoot.superview === route.view,
              bar.isDescendant(of: hostedRouteRoot),
              let placement = hostedPrimaryScroll, let pane = placement.pane,
              pane === tabs.selectedViewController,
              bar.configuration?.hostsPrimaryScroll == true,
              bar.configuration?.primaryScroll == placement.id else { return false }
        return true
    }

    /// Physical placement only. The registry continues to own the canonical
    /// node, parent, and order. The host retires placement before editing that
    /// parent or releasing an ancestor.
    final class HostedPrimaryScroll {
        let id: UInt64
        weak var scroll: NativelyScrollView?
        weak var pane: UIViewController?
        weak var parent: UIView?
        let siblingIndex: Int
        let autoresizing: UIView.AutoresizingMask
        var frame: CGRect

        init(id: UInt64, scroll: NativelyScrollView, pane: UIViewController, parent: UIView, index: Int) {
            self.id = id
            self.scroll = scroll
            self.pane = pane
            self.parent = parent
            siblingIndex = index
            autoresizing = scroll.autoresizingMask
            frame = scroll.frame
        }
    }

    func restoreHostedPrimaryScroll() {
        guard let placement = hostedPrimaryScroll else { return }
        hostedPrimaryScroll = nil
        if let scroll = placement.scroll, let pane = placement.pane, scroll.superview === pane.view {
            if let parent = placement.parent {
                parent.insertSubview(scroll, at: min(placement.siblingIndex, parent.subviews.count))
                scroll.frame = placement.frame
            } else {
                scroll.removeFromSuperview()
            }
            scroll.autoresizingMask = placement.autoresizing
            pane.view.accessibilityElementsHidden = true
        }
        bar?.scheduleHostedScrollReport()
    }

    func setHostedScrollFrame(_ frame: CGRect) -> Bool {
        guard let placement = hostedPrimaryScroll, let scroll = placement.scroll,
              let parent = placement.parent, let pane = placement.pane else { return false }
        placement.frame = frame
        let local = pane.view.convert(frame, from: parent)
        guard Self.matchesViewport(local, pane.view) else {
            restoreHostedPrimaryScroll()
            return false
        }
        scroll.frame = local
        return true
    }

    private static func matchesViewport(_ frame: CGRect, _ pane: UIView) -> Bool {
        let bounds = pane.bounds
        let pixel = 1 / pane.traitCollection.displayScale
        return !bounds.isEmpty && abs(frame.minX - bounds.minX) <= pixel &&
            abs(frame.minY - bounds.minY) <= pixel && abs(frame.maxX - bounds.maxX) <= pixel &&
            abs(frame.maxY - bounds.maxY) <= pixel
    }

    @available(iOS 26.0, *)
    private func reconcileHostedScroll(_ scroll: NativelyScrollView?, pane: UIViewController?) {
        guard #available(iOS 27.0, *), let bar, bar.configuration?.hostsPrimaryScroll == true,
              let id = hostedScrollId, bar.configuration?.primaryScroll == id, let hostedRouteRoot,
              let route = tabs.parent, hostedRouteRoot.superview === route.view,
              bar.publicationAllowsAttachment?() == true,
              tabs.traitCollection.userInterfaceIdiom == .phone,
              tabs.traitCollection.horizontalSizeClass == .compact else {
            restoreHostedPrimaryScroll()
            return
        }
        if !persistentSearch, tabs.selectedTab is UISearchTab, hostedPrimaryScroll?.scroll === primaryScroll,
           hostedPrimaryScroll?.id == id { return }
        guard !(tabs.selectedTab is UISearchTab), let pane, let scroll, let index = declaredIndex,
              authoredTabs.indices.contains(index), tabs.selectedTab === authoredTabs[index],
              scroll.contentInsetAdjustmentBehavior == .automatic else {
            restoreHostedPrimaryScroll()
            return
        }
        if hostedPrimaryScroll?.scroll === scroll, hostedPrimaryScroll?.pane === pane { return }
        restoreHostedPrimaryScroll()
        guard bar.window != nil, bar.hostedScrollAllowsAttachment?(id) == true,
              let parent = scroll.superview, parent === hostedRouteRoot || parent.isDescendant(of: hostedRouteRoot),
              let index = parent.subviews.firstIndex(of: scroll) else { return }
        let local = pane.view.convert(scroll.frame, from: parent)
        guard Self.matchesViewport(local, pane.view) else { return }
        hostedPrimaryScroll = HostedPrimaryScroll(id: id, scroll: scroll, pane: pane, parent: parent, index: index)
        pane.view.accessibilityElementsHidden = false
        pane.view.addSubview(scroll)
        scroll.frame = local
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        bar.scheduleHostedScrollReport()
    }

    @available(iOS 26.0, *)
    func setAccessory(_ root: UIView?) {
        let previous = tabs.bottomAccessory?.contentView as? NativelyTabShellView.AccessoryContentView
        if previous?.root === root { return }
        if let previous {
            previous.onAllocationChanged = nil
            previous.onRegularWidthChanged = nil
            tabs.bottomAccessory = nil
            previous.root.removeFromSuperview()
        }
        lastAccessoryViewport = nil
        restingAccessoryClearance = 0
        guard let root else { return }
        let content = NativelyTabShellView.AccessoryContentView(root: root)
        content.onAllocationChanged = { [weak self] in self?.scheduleChromeUpdate() }
        if #available(iOS 27.0, *) {
            content.onRegularWidthChanged = { [weak self, weak content] in
                guard let self, let content else { return }
                self.prepareAccessoryAllocation(content)
            }
        }
        tabs.bottomAccessory = UITabAccessory(contentView: content)
        scheduleChromeUpdate()
    }

    @available(iOS 27.0, *)
    private func prepareAccessoryAllocation(_ content: NativelyTabShellView.AccessoryContentView) {
        guard let bar, let prepare = bar.onAccessoryAllocation,
              let rootId = bar.configuration?.accessoryRoot,
              search != nil, tabs.parent != nil,
              tabs.traitCollection.userInterfaceIdiom == .phone,
              tabs.traitCollection.horizontalSizeClass == .compact,
              tabs.bottomAccessory?.contentView === content,
              let window, content.window === window, bar.window === window,
              window.windowScene?.activationState == .foregroundActive,
              content.root.superview === content, content.placement == 1
        else { return }
        var ancestor: UIView? = content.root
        while let view = ancestor {
            if view.isHidden || view.alpha <= 0.01 { return }
            ancestor = view.superview
        }
        guard let bytes = bar.environment?(content.root), !bytes.isEmpty else { return }
        prepare(rootId, content.root, bytes)
    }

    @available(iOS 26.0, *)
    private func publishAccessoryViewport(searchSelected: Bool) {
        guard let bar, bar.publicationAllowsAttachment?() == true,
              let rootId = bar.configuration?.accessoryRoot,
              let content = tabs.bottomAccessory?.contentView as? NativelyTabShellView.AccessoryContentView,
              let placement = content.placement,
              content.window?.windowScene?.activationState == .foregroundActive,
              !content.isHidden,
              content.bounds.width > 0, content.bounds.height > 0,
              let bytes = bar.environment?(content.root), !bytes.isEmpty,
              let scope = bar.superview, scope.window === window else { return }

        let viewport = convert(scope.bounds, from: scope)
        let frame = convert(content.bounds, from: content)
        guard viewport.intersects(frame), searchSelected || frame.midY >= viewport.midY else { return }
        if placement == 1 && !searchSelected {
            // Search can move and resize the accessory while the origin route
            // keeps its last ordinary bottom clearance.
            let guide = usesRegularChrome && hasMode
                ? convert(tabs.contentLayoutGuide.layoutFrame, from: tabs.view)
                : viewport
            restingAccessoryClearance = Double(max(0, min(viewport.maxY, guide.maxY) - frame.minY))
        }
        var id = rootId.littleEndian
        var clearance = (placement == 1 ? restingAccessoryClearance : 0).bitPattern.littleEndian
        let payload = [placement | 0x80]
            + withUnsafeBytes(of: &id) { Array($0) }
            + withUnsafeBytes(of: &clearance) { Array($0) }
            + bytes
        if lastAccessoryViewport == payload { return }
        lastAccessoryViewport = payload
        bar.onAccessoryViewport?(payload)
    }

    @available(iOS 26.0, *)
    func associatePrimaryScroll() {
        let pane = tabs.parent == nil || searchOwnsChrome
            ? nil : tabs.selectedViewController
        let scroll: NativelyScrollView?
        if let route = tabs.parent, let primaryScroll,
           primaryScroll.isDescendant(of: route.view), primaryScroll.window === route.view.window {
            scroll = primaryScroll
        } else {
            scroll = nil
        }
        reconcileHostedScroll(scroll, pane: pane)
        // Reassigning the same observation during scrolling can reset UIKit's
        // minimization tracking.
        guard scrollPane !== pane || observedScroll !== scroll else { return }
        if scrollPane !== pane {
            scrollPane?.setContentScrollView(nil, for: .bottom)
        }
        scrollPane = pane
        observedScroll = scroll
        pane?.setContentScrollView(scroll, for: .bottom)
    }

    init(bar: NativelyNavigationBarView, search: NativelyAppBarSearch?) {
        self.bar = bar
        self.search = search
        super.init(frame: .zero)
        tabs.delegate = self
        tabs.didLayoutChrome = { [weak self] in
            guard let self else { return }
            if #available(iOS 26.0, *) { self.associatePrimaryScroll() }
            self.scheduleChromeUpdate()
        }
        searchPage.view.backgroundColor = .systemBackground
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { return nil }

    @available(iOS 26.0, *)
    func configure(
        _ value: NativelyNavigationBarView.Configuration,
        nativeSelection: Int? = nil
    ) {
        let ordinaryCount = value.destinations.count - (search == nil ? 0 : 1)
        let isInitialConfiguration = destinations.isEmpty
        if let customization = value.customization,
           customization.entries.count != ordinaryCount { return }

        if destinations.count != value.destinations.count {
            let items = value.destinations.prefix(ordinaryCount).enumerated().map { index, item in
                let pane = UIViewController()
                pane.view.backgroundColor = .clear
                pane.view.accessibilityElementsHidden = true
                let entry = value.customization?.entries[index]
                let identifier = entry.map { "natively.root.\($0.id)" } ?? String(index)
                let tab = UITab(title: item.title, image: item.image, identifier: identifier) { _ in pane }
                entry?.apply(to: tab)
                return tab
            }
            if let customization = value.customization {
                tabs.mode = .tabSidebar
                tabs.customizationIdentifier = customization.id
            }
            if search != nil {
                let navigation = searchNavigation
                let searchTab = UISearchTab { _ in navigation }
                searchTab.automaticallyActivatesSearch = !persistentSearch
                if persistentSearch { configureSearchBrowseAppearance() }
                tabObjects = items + [searchTab]
            } else {
                tabObjects = items
            }
            tabs.tabs = authoredTabs
            if value.customization != nil {
                tabs.compactTabIdentifiers = authoredTabs.map(\.identifier)
            }
            declaredIndex = nil
            if isInitialConfiguration {
                // UIKit selects the first tab when the list is installed. Seed
                // the final selection before configuring the chrome so its
                // first presentation does not animate from that default.
                applySelection(value.selected, nativeSelection: nativeSelection, ordinaryCount: ordinaryCount)
            }
        }
        if let searchTab = authoredTabs.last as? UISearchTab,
           searchTab.automaticallyActivatesSearch == persistentSearch {
            search?.setActive(false)
            searchTab.automaticallyActivatesSearch = !persistentSearch
            configureSearchBrowseAppearance()
            declaredIndex = nil
        }
        if tabs.tabBarMinimizeBehavior != (value.minimize?.native ?? .never) {
            tabs.tabBarMinimizeBehavior = value.minimize?.native ?? .never
        }
        if tabs.mode != (value.mode?.native ?? .automatic) {
            tabs.mode = value.mode?.native ?? .automatic
        }
        if hasMode != (value.mode != nil) {
            hasMode = value.mode != nil
            reportedTop = nil
            reportedObstruction = nil
            scheduleChromeUpdate()
        }
        destinations = value.destinations
        let direction: UISemanticContentAttribute = value.rightToLeft
            ? .forceRightToLeft : .forceLeftToRight
        tabs.tabBar.semanticContentAttribute = direction
        tabs.view.semanticContentAttribute = hasMode ? direction : .unspecified
        for (index, item) in destinations.enumerated() {
            let tab = authoredTabs[index]
            let launcher = !persistentSearch && search != nil && index == ordinaryCount
            tab.isEnabled = item.enabled && (launcher || value.acceptsIntents)
            if tab.badgeValue != item.badgeValue { tab.badgeValue = item.badgeValue }
            if index < ordinaryCount {
                if tab.title != item.title { tab.title = item.title }
                if #available(iOS 26.1, *) {
                    if tab.image != item.image { tab.image = item.image }
                    if tab.selectedImage != item.selectedImage { tab.selectedImage = item.selectedImage }
                } else if index == value.selected {
                    tab.image = item.selectedImage ?? item.image
                } else {
                    tab.image = item.image
                }
            }
        }
        if #available(iOS 27.0, *) {
            // Search attachment can change later in the same mutation batch.
            let identifier = value.prominentDestinationIndex.flatMap { index in
                index < ordinaryCount ? authoredTabs[index].identifier : nil
            }
            if tabs.prominentTabIdentifier != identifier {
                tabs.prominentTabIdentifier = identifier
            }
        }
        if !isInitialConfiguration {
            applySelection(value.selected, nativeSelection: nativeSelection, ordinaryCount: ordinaryCount)
        }
        updateBadgeAppearance()
    }

    @available(iOS 26.0, *)
    private func updateBadgeAppearance() {
        guard #available(iOS 27.0, *), tabs.parent != nil,
              tabs.traitCollection.userInterfaceIdiom == .phone, search == nil,
              let configuration = bar?.configuration, configuration.mode == nil,
              configuration.customization == nil, configuration.prominentDestinationIndex == nil,
              let appearance = configuration.badgeAppearance,
              let items = tabs.tabBar.items, items.count == authoredTabs.count,
              zip(items, authoredTabs).allSatisfy({ item, tab in item === tab.viewController?.tabBarItem })
        else {
            badgeStyling.apply(nil, to: [])
            return
        }

        badgeStyling.apply(appearance, to: items)
    }

    private var artworkIndices = Set<Int>()

    @available(iOS 26.0, *)
    func projectArtwork(_ images: [Int: UIImage]) {
        let affected = artworkIndices.union(images.keys)
        artworkIndices = Set(images.keys)
        for index in affected where authoredTabs.indices.contains(index) && destinations.indices.contains(index) {
            let tab = authoredTabs[index]
            guard !(tab is UISearchTab) else { continue }
            let base = destinations[index]
            let image = images[index] ?? (index == declaredIndex ? base.selectedImage ?? base.image : base.image)
            if #available(iOS 26.1, *) {
                let ordinary = images[index] ?? base.image
                let selected = images[index] ?? base.selectedImage
                if tab.image != ordinary { tab.image = ordinary }
                if tab.selectedImage != selected { tab.selectedImage = selected }
            } else if tab.image != image {
                tab.image = image
            }
        }
    }

    @available(iOS 26.0, *)
    private func applySelection(_ index: Int, nativeSelection: Int?, ordinaryCount: Int) {
        let count = persistentSearch ? authoredTabs.count : ordinaryCount
        guard index < count, declaredIndex != index else { return }
        let selected = declaredIndex == nil
            ? nativeSelection.flatMap { (0..<count).contains($0) ? $0 : nil } ?? index
            : index
        declaredIndex = index
        let tab = authoredTabs[selected]
        if persistentSearch, tabs.selectedTab is UISearchTab, !(tab is UISearchTab),
           let search, search.awaitsTabEditorDismissal {
            // UIKit owns the active editor. On iPad changing the tab before
            // dismissal completes can strand the native tab bar hidden.
            if search.controller.isActive { search.setActive(false) }
            return
        }
        tabs.selectedTab = tab
        if persistentSearch { refreshPersistentSearchChrome() }
    }

    @available(iOS 26.0, *)
    private func configureSearchBrowseAppearance() {
        searchPage.view.backgroundColor = persistentSearch ? .clear : .systemBackground
        searchNavigation.view.backgroundColor = persistentSearch ? .clear : nil
        searchNavigation.setNavigationBarHidden(persistentSearch && !searchOwnsChrome, animated: false)
    }

    @available(iOS 26.0, *)
    private func refreshPersistentSearchChrome() {
        guard persistentSearch else { return }
        let ownsChrome = searchOwnsChrome
        searchNavigation.setNavigationBarHidden(!ownsChrome, animated: false)
        if let route = tabs.parent { bar?.onSearchChrome?(route, ownsChrome) }
        associatePrimaryScroll()
        scheduleChromeUpdate()
    }

    @available(iOS 26.0, *)
    private func persistentSearchDidDismiss() {
        guard persistentSearch, tabs.parent != nil else { return }
        if tabs.selectedTab is UISearchTab, let index = declaredIndex,
           authoredTabs.indices.contains(index) {
            let tab = authoredTabs[index]
            if tabs.selectedTab !== tab { tabs.selectedTab = tab }
        }
        refreshPersistentSearchChrome()
    }

    func applyTheme(tint: UIColor?, unselected: UIColor?, style: UIUserInterfaceStyle) {
        tabs.view.tintColor = tint
        tabs.tabBar.tintColor = tint
        tabs.tabBar.unselectedItemTintColor = unselected
        tabs.overrideUserInterfaceStyle = style
        guard search != nil else { return }
        searchNavigation.overrideUserInterfaceStyle = style
        searchNavigation.view.tintColor = tint
        search?.applyDetachedTheme(tint: tint, style: style)
    }

    func attachToRoute() -> Bool {
        var responder: UIResponder? = bar?.next
        while let candidate = responder, !(candidate is UIViewController) {
            responder = candidate.next
        }
        guard let route = responder as? UIViewController else { return false }
        if tabs.parent === route { return true }
        detach()
        route.addChild(tabs)
        frame = route.view.bounds
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tabs.view.frame = bounds
        tabs.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tabs.view.backgroundColor = .clear
        addSubview(tabs.view)
        route.view.addSubview(self)
        tabs.didMove(toParent: route)
        if #available(iOS 27.0, *) { updateBadgeAppearance() }
        scheduleChromeUpdate()
        return true
    }

    func activeSearch(in route: UIViewController) -> NativelyAppBarSearch? {
        guard tabs.parent === route, search?.needsOwnerRemovalDismissal == true else { return nil }
        return search
    }

    func detach() {
        guard let route = tabs.parent else { return }
        badgeStyling.apply(nil, to: [])
        restoreHostedPrimaryScroll()
        search?.controller.isActive = false
        if search != nil { bar?.onSearchChrome?(route, false) }
        reportedTop = nil
        reportedObstruction = nil
        lastAccessoryViewport = nil
        restingAccessoryClearance = 0
        if #available(iOS 26.0, *) { scrollPane?.setContentScrollView(nil, for: .bottom) }
        scrollPane = nil
        observedScroll = nil
        tabs.willMove(toParent: nil)
        tabs.view.removeFromSuperview()
        removeFromSuperview()
        tabs.removeFromParent()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: UIScene.didActivateNotification, object: nil)
        if let scene = window?.windowScene {
            center.addObserver(self, selector: #selector(sceneDidActivate(_:)),
                               name: UIScene.didActivateNotification, object: scene)
        }
    }

    @objc private func sceneDidActivate(_ notification: Notification) {
        // UIKit can complete the first allocation while the scene is inactive.
        // Activation need not trigger another layout or accessory trait change.
        scheduleChromeUpdate()
    }

    deinit {
        NotificationCenter.default.removeObserver(self, name: UIScene.didActivateNotification, object: nil)
    }

    private func scheduleChromeUpdate() {
        guard !chromeUpdateScheduled else { return }
        chromeUpdateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.chromeUpdateScheduled = false
            self.publishChrome()
        }
    }

    private func publishChrome() {
        guard #available(iOS 26.0, *), window != nil, tabs.parent != nil, bounds.height > 0 else { return }
        if #available(iOS 27.0, *) { updateBadgeAppearance() }
        let regular = usesRegularChrome
        updateSearchCloseItem(onPad: tabs.traitCollection.userInterfaceIdiom == .pad)
        let searchSelected = searchOwnsChrome
        accessibilityViewIsModal = searchSelected
        publishAccessoryViewport(searchSelected: searchSelected)
        guard !searchSelected else { return }
        if hasMode {
            publishObstruction(regular: regular)
            return
        }
        let top: CGFloat
        if regular {
            let frame = tabs.view.convert(tabs.contentLayoutGuide.layoutFrame, to: self)
            guard !frame.isEmpty, frame.minY >= 0, frame.minY <= bounds.height else { return }
            top = frame.minY
        } else {
            top = -1
        }
        guard reportedTop != top else { return }
        reportedTop = top
        bar?.onChrome?(Double(top))
    }

    @available(iOS 26.0, *)
    private func publishObstruction(regular: Bool) {
        guard let scope = bar?.superview, scope.window === window else { return }
        let viewport = convert(scope.bounds, from: scope)
        let frame = regular
            ? viewport.intersection(tabs.view.convert(tabs.contentLayoutGuide.layoutFrame, to: self))
            : viewport
        guard viewport.width > 0, viewport.height > 0, !frame.isEmpty else {
            reportedObstruction = nil
            return
        }
        if let reportedObstruction, reportedObstruction.viewport == viewport,
           reportedObstruction.guide == frame, reportedObstruction.regular == regular { return }
        reportedObstruction = (viewport, frame, regular)
        var payload: [UInt8] = [1, regular ? 1 : 0, 0, 0]
        for distance in [frame.minX - viewport.minX, frame.minY - viewport.minY,
                         viewport.maxX - frame.maxX, viewport.maxY - frame.maxY] {
            var value = Double(distance).bitPattern.littleEndian
            withUnsafeBytes(of: &value) { payload.append(contentsOf: $0) }
        }
        bar?.onObstruction?(payload)
    }

    private var usesRegularChrome: Bool {
        let traits = tabs.traitCollection
        return traits.userInterfaceIdiom == .pad && traits.horizontalSizeClass == .regular
    }

    private func updateSearchCloseItem(onPad: Bool) {
        let item = searchPage.navigationItem
        if onPad {
            // iPad can keep the editor in its navigation bar at both widths.
            // Supply a native Close action alongside that editor.
            guard item.leftBarButtonItem !== closeItem else { return }
            search?.controller.hidesNavigationBarDuringPresentation = false
            item.leftBarButtonItem = closeItem
        } else if item.leftBarButtonItem != nil {
            item.leftBarButtonItem = nil
            search?.controller.hidesNavigationBarDuringPresentation = true
        }
    }

    private func restorePadOrigin(_ index: Int) {
        guard #available(iOS 26.0, *), tabs.selectedTab is UISearchTab,
              authoredTabs.indices.contains(index), !(authoredTabs[index] is UISearchTab) else { return }
        tabs.selectedTab = authoredTabs[index]
    }

    @available(iOS 26.0, *)
    func open() {
        guard tabs.parent != nil, let tab = authoredTabs.last, let search else { return }
        if persistentSearch {
            guard tabs.selectedTab === tab, !search.awaitsTabEditorDismissal,
                  !search.needsOwnerRemovalDismissal else { return }
            search.prepareTabEditorActivation { [weak self] in self?.persistentSearchDidDismiss() }
            refreshPersistentSearchChrome()
            search.controller.isActive = true
            search.controller.searchBar.becomeFirstResponder()
            return
        }
        if tabs.selectedTab !== tab { tabs.selectedTab = tab }
        if tabs.selectedTab === tab { search.controller.isActive = true }
    }

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard #available(iOS 26.0, *), tab.isEnabled,
              let index = authoredTabs.firstIndex(where: { $0 === tab }) else { return false }
        if persistentSearch {
            guard tabs.selectedTab !== tab else { return true }
            bar?.onIntent?(UInt8(index))
            return false
        }
        if !(tab is UISearchTab),
           !(tabs.selectedTab is UISearchTab) || index != declaredIndex {
            bar?.onIntent?(UInt8(index))
        }
        return true
    }

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, didSelectTab tab: UITab, previousTab: UITab?) {
        guard #available(iOS 26.0, *) else { return }
        if persistentSearch || !(tab is UISearchTab), let index = authoredTabs.firstIndex(where: { $0 === tab }) {
            bar?.rememberNativeSelection(index)
        }
        if persistentSearch {
            if previousTab is UISearchTab, !(tab is UISearchTab) { search?.setActive(false) }
            refreshPersistentSearchChrome()
            return
        }
        associatePrimaryScroll()
        if search != nil, let route = tabs.parent {
            bar?.onSearchChrome?(route, tab is UISearchTab)
        }
        if tab is UISearchTab, tabs.traitCollection.userInterfaceIdiom == .pad,
           let index = authoredTabs.firstIndex(where: { $0 === previousTab }) ?? declaredIndex {
            // iPad's navigation-bar Close can dismiss the editor and leave
            // its launcher selected. Restore the origin at completed dismissal.
            search?.prepareTabEditorActivation { [weak self] in self?.restorePadOrigin(index) }
        }
        guard previousTab is UISearchTab, !(tab is UISearchTab), tabs.selectedTab === tab,
              let search, search.controller.isActive,
              search.controller.viewIfLoaded?.window == nil,
              search.controller.transitionCoordinator == nil else { return }
        // A collapsed origin tap can take the editor offscreen without
        // completing UISearchController dismissal. The destination selected
        // by UIKit already owns the screen.
        search.setActive(false)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        if #available(iOS 26.0, *),
           let content = tabs.bottomAccessory?.contentView as? NativelyTabShellView.AccessoryContentView,
           hit.isDescendant(of: content) {
            // Search can keep the accessory visible after the keyboard closes.
            if hit !== content.root, hit.isDescendant(of: content.root) { return hit }
            return searchOwnsChrome ? hit : nil
        }
        if hit.isDescendant(of: tabs.tabBar) {
            return hit
        }
        if let scroll = hostedPrimaryScroll?.scroll, hit.isDescendant(of: scroll) {
            return hit
        }
        if searchOwnsChrome {
            return hit
        }
        // On regular iPad, UIKit can place its chrome outside the pane's
        // content guide without using the compact bottom tab-bar subtree.
        if #available(iOS 26.0, *), usesRegularChrome {
            let frame = tabs.view.convert(tabs.contentLayoutGuide.layoutFrame, to: self)
            if !frame.isEmpty,
               hasMode ? !frame.contains(point) : point.y < frame.minY { return hit }
        }
        return nil
    }
}

/// Canonical pane roots stay registered while UIKit owns tab presentation.
final class NativelyTabShellView: UIView, UITabBarControllerDelegate {
    struct Destination: Equatable {
        let root: UInt64
        let title: String
        let symbol: String
        var selectedSymbol: String? = nil
        var enabled: Bool = true
        var badgeValue: String? = nil
    }

    struct Configuration {
        struct SidebarGroup: Equatable {
            struct Section: Equatable {
                let id: String
                let title: String
                let symbol: String
            }

            let destinationIndex: Int
            let sections: [Section]
            let selectedSection: Int?

            var identity: [String] { [String(destinationIndex)] + sections.map(\.id) }

            static func decode(_ value: Any, count: Int, hasSearch: Bool) -> Self? {
                guard let object = value as? [String: Any],
                      Set(object.keys) == ["destinationIndex", "sections", "selectedSection"],
                      let index = decodeProminentDestinationIndex(object["destinationIndex"] as Any, count: count),
                      !(hasSearch && index == count - 1),
                      let rows = object["sections"] as? [[String]], (2...256).contains(rows.count),
                      rows.allSatisfy({ $0.count == 3 && $0[0].hasPrefix("/") &&
                          !$0[0].hasPrefix("//") && !$0[0].contains("?") && !$0[0].contains("#") &&
                          !$0[1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                          UIImage(systemName: $0[2]) != nil }),
                      Set(rows.map({ $0[0] })).count == rows.count
                else { return nil }
                let selected: Int?
                if object["selectedSection"] is NSNull {
                    selected = nil
                } else {
                    guard let section = decodeProminentDestinationIndex(object["selectedSection"] as Any, count: rows.count)
                    else { return nil }
                    selected = section
                }
                let sections = rows.map { Section(id: $0[0], title: $0[1], symbol: $0[2]) }
                return Self(destinationIndex: index, sections: sections, selectedSection: selected)
            }
        }

        enum Mode: String {
            case automatic, tabBar, tabSidebar

            @available(iOS 18.0, *)
            var native: UITabBarController.Mode {
                switch self {
                case .automatic: return .automatic
                case .tabBar: return .tabBar
                case .tabSidebar: return .tabSidebar
                }
            }
        }

        enum MinimizeBehavior: String {
            case automatic, never, onScrollDown, onScrollUp

            @available(iOS 26.0, *)
            var native: UITabBarController.MinimizeBehavior {
                switch self {
                case .automatic: return .automatic
                case .never: return .never
                case .onScrollDown: return .onScrollDown
                case .onScrollUp: return .onScrollUp
                }
            }
        }

        let selected: Int
        let destinations: [Destination]
        let search: UInt64?
        var rightToLeft: Bool? = nil
        var mode: Mode? = nil
        var minimizeBehavior: MinimizeBehavior? = nil
        var prominentDestinationIndex: Int? = nil
        var automaticallyActivatesSearch = true
        var accessoryRoot: UInt64? = nil
        var sidebarGroup: SidebarGroup? = nil
        var overlapsLegacyAccessory = false
        var customization: NativelyTabCustomization? = nil
        var badgeAppearance: NativelyTabBadgeAppearance? = nil
        var barAppearance: NativelyTabBarAppearance? = nil

        static func decode(
            _ value: String,
            osMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        ) -> Configuration? {
            guard let array = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [Any],
                  (2...4).contains(array.count),
                  let number = array[0] as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(),
                  let selected = number as? Int,
                  let items = array[1] as? [[Any]], (2...5).contains(items.count),
                  items.indices.contains(selected) else { return nil }
            let options = array.last as? [String: Any]
            let baseCount = array.count - (options == nil ? 0 : 1)
            guard (2...3).contains(baseCount) else { return nil }
            var enabled = Array(repeating: true, count: items.count)
            var rightToLeft: Bool?
            var badges = Array<String?>(repeating: nil, count: items.count)
            var mode: Mode?
            var minimizeBehavior: MinimizeBehavior?
            var prominentDestinationIndex: Int?
            var automaticallyActivatesSearch = true
            var accessoryRoot: UInt64?
            var sidebarGroup: SidebarGroup?
            var overlapsLegacyAccessory = false
            var customization: NativelyTabCustomization?
            var badgeAppearance: NativelyTabBadgeAppearance?
            var barAppearance: NativelyTabBarAppearance?
            if let options {
                let hasPolicies = options["iosMode"] != nil || options["iosMinimizeBehavior"] != nil
                var version = hasPolicies ? 2 : 1
                if let raw = options["iosBarAppearance"] {
                    guard osMajorVersion == 18,
                          let decoded = NativelyTabBarAppearance.decode(raw, allowsScrollEdge: true) else { return nil }
                    barAppearance = decoded
                }
                if let raw = options["iosBadgeAppearance"] {
                    guard let decoded = NativelyTabBadgeAppearance.decode(raw) else { return nil }
                    badgeAppearance = decoded
                }
                if let value = options["iosProminentDestinationIndex"] {
                    guard #available(iOS 27.0, *),
                          let index = decodeProminentDestinationIndex(value, count: items.count)
                    else { return nil }
                    prominentDestinationIndex = index
                    version = 5
                }
                if let value = options["iosAutomaticallyActivatesSearch"] {
                    guard #available(iOS 26.0, *), baseCount == 3,
                          let flag = value as? NSNumber,
                          CFGetTypeID(flag) == CFBooleanGetTypeID(), !flag.boolValue
                    else { return nil }
                    automaticallyActivatesSearch = false
                    version = 7
                }
                if let value = options["iosBottomAccessoryRoot"] {
                    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                          let id = number as? UInt64, id > 0 else { return nil }
                    accessoryRoot = id
                    version = accessoryOptionsVersion(modern: 8, osMajorVersion: osMajorVersion)
                    if supportsLegacyStandaloneAccessoryUnderlap(majorVersion: osMajorVersion),
                       badgeAppearance != nil || barAppearance != nil ||
                       validNavigationOptionsVersion(options["version"], expected: 13) {
                        version = 13
                        overlapsLegacyAccessory = true
                    }
                }
                if let value = options["iosSidebarGroup"] {
                    guard #available(iOS 27.0, *), options["iosMode"] as? String == "tabSidebar",
                          let group = SidebarGroup.decode(value, count: items.count, hasSearch: baseCount == 3)
                    else { return nil }
                    sidebarGroup = group
                    version = 9
                }
                guard options.count > 1,
                      Set(options.keys).isSubset(of: ["version", "enabled", "rtl", "badges",
                                                     "iosMode", "iosMinimizeBehavior", "iosProminentDestinationIndex",
                                                     "iosAutomaticallyActivatesSearch", "iosBottomAccessoryRoot",
                                                     "iosSidebarGroup", "iosCustomization", "iosBadgeAppearance", "iosBarAppearance"])
                else { return nil }
                if let value = options["iosMode"] {
                    guard let name = value as? String, let decoded = Mode(rawValue: name) else { return nil }
                    mode = decoded
                }
                if let value = options["iosMinimizeBehavior"] {
                    guard let name = value as? String,
                          let decoded = MinimizeBehavior(rawValue: name) else { return nil }
                    minimizeBehavior = decoded
                }
                if let value = options["enabled"] {
                    guard let flags = value as? [NSNumber], flags.count == items.count,
                          flags.allSatisfy({ CFGetTypeID($0) == CFBooleanGetTypeID() }) else { return nil }
                    enabled = flags.map(\.boolValue)
                }
                if let raw = options["iosCustomization"] {
                    let ordinaryCount = items.count - (baseCount == 3 ? 1 : 0)
                    guard #available(iOS 27.0, *), osMajorVersion >= 27,
                          UIDevice.current.userInterfaceIdiom == .pad, mode == .tabSidebar,
                          let value = NativelyTabCustomization.decode(
                            raw, counts: ordinaryCount...ordinaryCount,
                            enabled: enabled, sectionCount: sidebarGroup?.sections.count)
                    else { return nil }
                    customization = value
                    version = value.requiresExtendedOptions ? 16 : 14
                }
                let envelope = barAppearance != nil ? 17 : (badgeAppearance != nil && version < 16 ? 15 : version)
                guard validNavigationOptionsVersion(options["version"], expected: envelope) else { return nil }
                if let value = options["rtl"] {
                    guard let flag = value as? NSNumber,
                          CFGetTypeID(flag) == CFBooleanGetTypeID() else { return nil }
                    rightToLeft = flag.boolValue
                }
                if let value = options["badges"] {
                    guard let decoded = decodeNavigationBadgeStrings(value, count: items.count) else { return nil }
                    badges = decoded
                }
            }
            var search: UInt64?
            if baseCount == 3 {
                guard #available(iOS 26.0, *), let node = array[2] as? NSNumber,
                      CFGetTypeID(node) != CFBooleanGetTypeID(),
                      let id = node as? UInt64, id != 0,
                      prominentDestinationIndex != items.count - 1 else { return nil }
                search = id
            }
            var destinations: [Destination] = []
            for (index, item) in items.enumerated() {
                guard (item.count == 4 || item.count == 6), let root = item[0] as? UInt64, root != 0,
                      let title = item[1] as? String, !title.isEmpty,
                      let symbol = item[2] as? String, UIImage(systemName: symbol) != nil,
                      item[3] is NSNull else { return nil }
                var selectedSymbol: String?
                if item.count == 6 {
                    guard let selected = item[4] as? String,
                          UIImage(systemName: selected) != nil, item[5] is NSNull else { return nil }
                    selectedSymbol = selected
                }
                destinations.append(Destination(root: root, title: title, symbol: symbol,
                                                selectedSymbol: selectedSymbol, enabled: enabled[index],
                                                badgeValue: badges[index]))
            }
            guard Set(destinations.map(\.root)).count == destinations.count else { return nil }
            return Configuration(selected: selected, destinations: destinations, search: search,
                                 rightToLeft: rightToLeft, mode: mode, minimizeBehavior: minimizeBehavior,
                                 prominentDestinationIndex: prominentDestinationIndex,
                                 automaticallyActivatesSearch: automaticallyActivatesSearch,
                                 accessoryRoot: accessoryRoot, sidebarGroup: sidebarGroup,
                                 overlapsLegacyAccessory: overlapsLegacyAccessory,
                                 customization: customization, badgeAppearance: badgeAppearance, barAppearance: barAppearance)
        }
    }

    private class Pane: UIViewController {
        var onViewportChange: (() -> Void)?
        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            onViewportChange?()
        }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            onViewportChange?()
        }
        override func viewSafeAreaInsetsDidChange() {
            super.viewSafeAreaInsetsDidChange()
            onViewportChange?()
        }
    }

    fileprivate final class AccessoryContentView: UIView {
        let root: UIView
        private let legacy: Bool
        let overlapsLegacyBody: Bool
        var legacyHeight: CGFloat {
            overlapsLegacyBody ? overlappingLegacyAccessoryHeight : legacyAccessoryHeight
        }
        var onAllocationChanged: (() -> Void)?
        var onRegularWidthChanged: (() -> Void)?
        private var previousRegularSize: CGSize?

        var placement: UInt8? {
            if legacy { return 1 }
            guard #available(iOS 26.0, *) else { return nil }
            switch traitCollection.tabAccessoryEnvironment {
            case .regular: return 1
            case .inline: return 2
            default: return nil
            }
        }

        init(root: UIView, legacy: Bool = false, overlapsLegacyBody: Bool = false) {
            self.root = root
            self.legacy = legacy
            self.overlapsLegacyBody = overlapsLegacyBody
            super.init(frame: .zero)
            clipsToBounds = !overlapsLegacyBody
            if legacy && !overlapsLegacyBody {
                let background = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
                background.frame = bounds
                background.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                background.isUserInteractionEnabled = false
                addSubview(background)
            }
            addSubview(root)
            if !legacy, #available(iOS 26.0, *) {
                registerForTraitChanges([UITraitTabAccessoryEnvironment.self]) {
                    (view: AccessoryContentView, _) in
                    view.onAllocationChanged?()
                }
            }
        }

        required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            let hit = super.hitTest(point, with: event)
            if overlapsLegacyBody && (hit === self || hit === root) { return nil }
            return hit
        }

        func placeAbove(_ bar: CGRect) {
            let allocation = CGRect(x: bar.minX, y: bar.minY - legacyHeight,
                                    width: bar.width, height: legacyHeight)
            guard frame != allocation else { return }
            frame = allocation
            root.frame = bounds
            onAllocationChanged?()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            let prior = previousRegularSize
            let size = bounds.size
            previousRegularSize = !legacy && placement == 1 && size.width > 0 && size.height > 0
                ? size : nil
            if root.frame != bounds { root.frame = bounds }
            if let prior, previousRegularSize != nil,
               prior.height == size.height, prior.width != size.width {
                onRegularWidthChanged?()
            }
            onAllocationChanged?()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if legacy {
                let center = NotificationCenter.default
                center.removeObserver(self, name: UIScene.didActivateNotification, object: nil)
                if let scene = window?.windowScene {
                    center.addObserver(self, selector: #selector(sceneDidActivate(_:)),
                                       name: UIScene.didActivateNotification, object: scene)
                }
            }
            onAllocationChanged?()
        }

        @objc private func sceneDidActivate(_ notification: Notification) {
            onAllocationChanged?()
        }
    }

    private let tabs = UITabBarController()
    private var tabObjects: [AnyObject] = []
    @available(iOS 18.0, *)
    private var authoredTabs: [UITab] { tabObjects.compactMap { $0 as? UITab } }
    private var panes: [Pane] = []
    private var roots: [UIView] = []
    private var configuration: Configuration?
    private let badgeStyling = NativelyTabBadgeStyling()
    private let barStyling = NativelyTabBarStyling()
    private var appliedSelection: Int?
    private var appliedSidebarSection: Int?
    private var lastViewport: [UInt8]?
    private var lastAccessoryViewport: [UInt8]?
    private var legacyAccessory: AccessoryContentView?
    private var viewportScheduled = false

    var emit: ((String, [UInt8]) -> Void)?
    var environment: ((UIView) -> [UInt8])?
    var publicationAllowsAttachment: (() -> Bool)?
    var paneRoots: [UInt64] { configuration?.destinations.map(\.root) ?? [] }
    var searchNode: UInt64? { configuration?.search }
    var accessoryRoot: UInt64? { configuration?.accessoryRoot }
    var sidebarIdentity: [String]? { configuration?.sidebarGroup?.identity }
    var customization: NativelyTabCustomization? { configuration?.customization }
    var searchOwner: UIViewController? { searchNode == nil ? nil : panes.last }
    private var pairedSearch: NativelyAppBarSearch? {
        searchOwner?.navigationItem.searchController?.delegate as? NativelyAppBarSearch
    }

    /// The selected ordinary pane's attached Navigator, through native containment.
    static func selectedBranchNavigator(in route: UIViewController) -> UINavigationController? {
        for case let controller as UITabBarController in route.children {
            guard let shell = controller.viewIfLoaded?.superview as? NativelyTabShellView,
                  shell.tabs === controller,
                  let pane = controller.selectedViewController as? Pane,
                  pane !== shell.searchOwner else { continue }
            return pane.children.compactMap { $0 as? UINavigationController }.first
        }
        return nil
    }

    static func ownsSearchEditor(_ editor: UISearchController, in owner: UIViewController) -> Bool {
        owner is Pane && owner.navigationItem.searchController === editor
    }

    func applyTheme(_ theme: NativelyThemePalette?) {
        tabs.tabBar.tintColor = (theme?.accent ?? theme?.roles?["primary"]).map(NativelyTextStyleResolver.resolveColor)
        tabs.tabBar.unselectedItemTintColor = theme?.roles?["onSurfaceVariant"].map(NativelyTextStyleResolver.resolveColor)
        tabs.overrideUserInterfaceStyle = theme.map { $0.brightness == 0 ? .dark : .light } ?? .unspecified
    }

    var destinationCount: Int { configuration?.destinations.count ?? 0 }
    private var artworkIndices = Set<Int>()

    func projectArtwork(_ images: [Int: UIImage]) {
        let affected = artworkIndices.union(images.keys)
        artworkIndices = Set(images.keys)
        guard let configuration else { return }
        for index in affected where configuration.destinations.indices.contains(index) {
            let base = configuration.destinations[index]
            if #available(iOS 26.0, *), authoredTabs.indices.contains(index) {
                let tab = authoredTabs[index]
                guard !(tab is UISearchTab) else { continue }
                let ordinary = images[index] ?? UIImage(systemName: base.symbol)
                let selected = images[index] ?? base.selectedSymbol.flatMap { UIImage(systemName: $0) }
                if #available(iOS 26.1, *) {
                    if tab.image != ordinary { tab.image = ordinary }
                    if tab.selectedImage != selected { tab.selectedImage = selected }
                } else {
                    let image = index == configuration.selected ? selected ?? ordinary : ordinary
                    if tab.image != image { tab.image = image }
                }
            } else if panes.indices.contains(index), let item = panes[index].tabBarItem {
                let ordinary = images[index] ?? UIImage(systemName: base.symbol)
                let selected = images[index] ?? base.selectedSymbol.flatMap { UIImage(systemName: $0) }
                if item.image != ordinary { item.image = ordinary }
                if item.selectedImage != selected { item.selectedImage = selected }
            }
        }
    }

    func configure(_ value: Configuration, roots: [UIView], accessory: UIView? = nil) {
        if let configuration {
            precondition(configuration.destinations.map(\.root) == value.destinations.map(\.root))
            precondition(configuration.search == value.search)
            precondition(configuration.sidebarGroup?.identity == value.sidebarGroup?.identity)
            precondition(configuration.customization == value.customization)
        }
        if panes.isEmpty {
            panes = roots.indices.map { index in
                let pane = Pane()
                // Before a branch route paints, expose the enclosing Scaffold.
                // The dedicated UIKit Search pane retains its own backing.
                let isSearchPane = value.search != nil && index == roots.count - 1
                pane.view.backgroundColor = isSearchPane ? .systemBackground : .clear
                pane.onViewportChange = { [weak self] in self?.scheduleViewport() }
                return pane
            }
            tabs.delegate = self
            if #available(iOS 27.0, *) {
                configureModernTabs(value)
            } else if #available(iOS 26.0, *), value.search != nil {
                configureModernTabs(value)
            } else {
                tabs.setViewControllers(panes, animated: false)
            }
            for (root, pane) in zip(roots, panes) {
                precondition(root.superview == nil)
                pane.view.addSubview(root)
            }
            self.roots = roots
        }
        if #available(iOS 18.0, *), configuration?.mode != value.mode {
            tabs.mode = value.mode?.native ?? .automatic
        }
        if #available(iOS 26.0, *), configuration?.minimizeBehavior != value.minimizeBehavior {
            tabs.tabBarMinimizeBehavior = value.minimizeBehavior?.native ?? .automatic
        }
        tabs.tabBar.semanticContentAttribute = value.rightToLeft.map {
            $0 ? .forceRightToLeft : .forceLeftToRight
        } ?? .unspecified
        for (index, destination) in value.destinations.enumerated() {
            if configuration?.destinations[index] != destination {
                if #available(iOS 26.0, *), !authoredTabs.isEmpty {
                    let tab = authoredTabs[index]
                    tab.isEnabled = destination.enabled
                    tab.badgeValue = destination.badgeValue
                    if !(tab is UISearchTab) {
                        tab.title = destination.title
                        tab.image = UIImage(systemName: destination.symbol)
                        if #available(iOS 26.1, *) {
                            tab.selectedImage = destination.selectedSymbol.flatMap { UIImage(systemName: $0) }
                        }
                    }
                } else {
                    let item = panes[index].tabBarItem!
                    item.title = destination.title
                    item.image = UIImage(systemName: destination.symbol)
                    item.selectedImage = destination.selectedSymbol.flatMap { UIImage(systemName: $0) }
                    item.isEnabled = destination.enabled
                    item.badgeValue = destination.badgeValue
                    item.tag = index
                }
            }
        }
        if #available(iOS 26.0, *), !authoredTabs.isEmpty {
            badgeStyling.apply(nil, to: [])
        } else {
            badgeStyling.apply(value.badgeAppearance, to: panes.compactMap(\.tabBarItem))
        }
        if #available(iOS 27.0, *), configuration?.prominentDestinationIndex != value.prominentDestinationIndex {
            tabs.prominentTabIdentifier = value.prominentDestinationIndex.map { authoredTabs[$0].identifier }
        }
        if #available(iOS 26.0, *), let search = authoredTabs.last as? UISearchTab,
           search.automaticallyActivatesSearch != value.automaticallyActivatesSearch {
            search.automaticallyActivatesSearch = value.automaticallyActivatesSearch
        }
        if configuration?.accessoryRoot != value.accessoryRoot ||
            (value.accessoryRoot != nil && configuration?.overlapsLegacyAccessory != value.overlapsLegacyAccessory) {
            if #available(iOS 26.0, *) {
                configureAccessory(accessory)
            } else {
                setLegacyAccessory(accessory, overlapsBody: value.overlapsLegacyAccessory)
            }
        }
        if #available(iOS 27.0, *), let group = value.sidebarGroup,
           configuration?.sidebarGroup?.sections != group.sections,
           let native = authoredTabs[group.destinationIndex] as? UITabGroup {
            for (section, tab) in zip(group.sections, native.children) {
                tab.title = section.title
                tab.image = UIImage(systemName: section.symbol)
            }
        }
        if #available(iOS 26.0, *), value.search != nil {
            if #available(iOS 26.1, *) {
                // The native selected-image property owns appearance on current UIKit.
            } else {
                // The paired controller only changes selection after app commitment.
                // iOS 26.0 has UITab.image but not UITab.selectedImage; no gesture state is replayed.
                for (index, destination) in value.destinations.dropLast().enumerated() {
                    let symbol = index == value.selected ? destination.selectedSymbol ?? destination.symbol : destination.symbol
                    authoredTabs[index].image = UIImage(systemName: symbol)
                }
            }
        }
        configuration = value
        mountControllerIfReady()
        setNeedsLayout()
        scheduleViewport()
    }

    @available(iOS 26.0, *)
    private func configureAccessory(_ root: UIView?) {
        if let previous = tabs.bottomAccessory?.contentView as? AccessoryContentView {
            previous.onAllocationChanged = nil
            tabs.bottomAccessory = nil
            previous.root.removeFromSuperview()
        }
        lastAccessoryViewport = nil
        guard let root else { return }
        let content = AccessoryContentView(root: root)
        content.onAllocationChanged = { [weak self] in self?.scheduleViewport() }
        tabs.bottomAccessory = UITabAccessory(contentView: content)
    }

    func setLegacyAccessory(_ root: UIView?, overlapsBody: Bool = false) {
        guard legacyAccessory?.root !== root ||
              (root != nil && legacyAccessory?.overlapsLegacyBody != overlapsBody) else { return }
        legacyAccessory?.onAllocationChanged = nil
        legacyAccessory?.root.removeFromSuperview()
        legacyAccessory?.removeFromSuperview()
        lastAccessoryViewport = nil
        legacyAccessory = root.map { AccessoryContentView(root: $0, legacy: true, overlapsLegacyBody: overlapsBody) }
        legacyAccessory?.onAllocationChanged = { [weak self] in self?.scheduleViewport() }
    }

    private func visibleBottomTabBarFrame() -> CGRect? {
        let tabBar = tabs.tabBar
        guard tabs.parent != nil, let window = tabs.view.window,
              tabBar.window === window, !tabBar.isHidden, tabBar.alpha > 0,
              publicationAllowsAttachment?() == true else { return nil }
        let bar = tabs.view.convert(tabBar.bounds, from: tabBar)
        let bounds = tabs.view.bounds
        guard bar.width > 0, bar.height > 0, bar.minY < bounds.maxY,
              abs(bar.maxY - bounds.maxY) < 1 else { return nil }
        return bar
    }

    private func updateBottomTabBarAppearance() {
        let requested = configuration?.barAppearance
        let appearance = requested != nil && visibleBottomTabBarFrame() != nil ? requested : nil
        barStyling.apply(appearance, to: tabs.tabBar)
    }

    private func placeLegacyAccessory() {
        guard let content = legacyAccessory else { return }
        guard let bar = visibleBottomTabBarFrame(),
              bar.minY >= tabs.view.bounds.minY + content.legacyHeight else {
            content.removeFromSuperview()
            return
        }
        content.placeAbove(bar)
        if content.superview !== tabs.view { tabs.view.addSubview(content) }
    }

    @available(iOS 26.0, *)
    private func configureModernTabs(_ value: Configuration) {
        let ordinaryCount = value.search == nil ? panes.count : panes.count - 1
        let sidebar = UIDevice.current.userInterfaceIdiom == .pad ? value.sidebarGroup : nil
        var configuredTabs = (0..<ordinaryCount).map { index -> UITab in
            let destination = value.destinations[index]
            let pane = panes[index]
            let entry = value.customization?.entries[index]
            let identifier = entry.map { "natively.root.\($0.id)" } ?? String(destination.root)
            let image = UIImage(systemName: destination.symbol)
            if let sidebar, index == sidebar.destinationIndex {
                let childPrefix = entry.map { "natively.section.\($0.id)" } ?? identifier
                let leaves = sidebar.sections.map { section in
                    UITab(title: section.title, image: UIImage(systemName: section.symbol),
                          identifier: childPrefix + ":" + section.id) { _ in UIViewController() }
                }
                let group = UITabGroup(title: destination.title, image: image, identifier: identifier,
                                       children: leaves) { _ in pane }
                group.defaultChildIdentifier = leaves.first?.identifier
                entry?.apply(to: group)
                if value.customization?.reorderGroup == true { group.allowsReordering = true }
                if let visibility = value.customization?.sectionVisibility {
                    for (leaf, policy) in zip(leaves, visibility) { policy.apply(to: leaf) }
                }
                return group
            }
            let tab = UITab(title: destination.title, image: image, identifier: identifier) { _ in pane }
            entry?.apply(to: tab)
            return tab
        }
        if value.search != nil, let searchPane = panes.last {
            let searchNavigation = UINavigationController(rootViewController: searchPane)
            let search = UISearchTab { _ in searchNavigation }
            search.automaticallyActivatesSearch = value.automaticallyActivatesSearch
            configuredTabs.append(search)
        }
        if sidebar != nil || value.customization != nil {
            tabs.mode = .tabSidebar
        }
        if sidebar != nil {
            tabs.sidebar.preferredLayout = .tile
        }
        if let customization = value.customization { tabs.customizationIdentifier = customization.id }
        tabObjects = configuredTabs
        tabs.tabs = configuredTabs
        if sidebar != nil || value.customization != nil {
            tabs.compactTabIdentifiers = configuredTabs.map(\.identifier)
        }
    }

    /// Apply selection only after the host has published the real Search owner.
    func commitSelection() {
        guard let value = configuration else { return }
        let section = (UIDevice.current.userInterfaceIdiom == .pad ? value.sidebarGroup : nil).flatMap {
            $0.destinationIndex == value.selected ? $0.selectedSection : nil
        }
        guard appliedSelection != value.selected || appliedSidebarSection != section else { return }
        appliedSelection = value.selected
        appliedSidebarSection = section
        lastViewport = nil
        if #available(iOS 26.0, *), !authoredTabs.isEmpty {
            let destination = authoredTabs[value.selected]
            let tab: UITab
            if let group = destination as? UITabGroup, let section {
                tab = group.children[section]
            } else {
                tab = destination
            }
            if tabs.selectedTab !== tab {
                if tab is UISearchTab && value.automaticallyActivatesSearch {
                    pairedSearch?.prepareTabEditorActivation { [weak self] in self?.scheduleViewport() }
                }
                tabs.selectedTab = tab
            }
        } else if tabs.selectedIndex != value.selected {
            tabs.selectedIndex = value.selected
        }
        scheduleViewport()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { barStyling.apply(nil, to: tabs.tabBar) }
        let center = NotificationCenter.default
        center.removeObserver(self, name: UIScene.didActivateNotification, object: nil)
        if let scene = window?.windowScene {
            center.addObserver(self, selector: #selector(sceneDidActivate(_:)),
                               name: UIScene.didActivateNotification, object: scene)
        }
        mountControllerIfReady()
        scheduleViewport()
    }

    @objc private func sceneDidActivate(_ notification: Notification) {
        scheduleViewport()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        mountControllerIfReady()
        if tabs.parent != nil { tabs.view.frame = bounds }
        scheduleViewport()
    }

    private func mountControllerIfReady() {
        guard !panes.isEmpty, tabs.parent == nil, window != nil,
              publicationAllowsAttachment?() == true else { return }
        var responder: UIResponder? = next
        while let candidate = responder, !(candidate is UIViewController) {
            responder = candidate.next
        }
        guard let presenter = responder as? UIViewController else { return }
        presenter.addChild(tabs)
        tabs.view.frame = bounds
        tabs.view.backgroundColor = .clear
        addSubview(tabs.view)
        tabs.didMove(toParent: presenter)
    }

    private func scheduleViewport() {
        guard !viewportScheduled, window != nil else { return }
        viewportScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.viewportScheduled = false
            self.updateBottomTabBarAppearance()
            self.placeLegacyAccessory()
            self.publishViewport()
            self.publishAccessoryViewport()
        }
    }

    private func publishAccessoryViewport() {
        let accessory: AccessoryContentView?
        if #available(iOS 26.0, *) {
            accessory = tabs.bottomAccessory?.contentView as? AccessoryContentView
        } else {
            accessory = legacyAccessory
        }
        guard let rootId = accessoryRoot, publicationAllowsAttachment?() == true,
              let content = accessory,
              content.window?.windowScene?.activationState == .foregroundActive,
              content.root.bounds.width > 0, content.root.bounds.height > 0,
              let bytes = environment?(content.root), !bytes.isEmpty else { return }
        guard let placement = content.placement else { return }
        var id = rootId.littleEndian
        let payload = [placement] + withUnsafeBytes(of: &id) { Array($0) } + bytes
        if lastAccessoryViewport == payload { return }
        lastAccessoryViewport = payload
        emit?("tabAccessoryViewport", payload)
    }

    func publishInitialViewport() -> UInt64? {
        guard lastViewport == nil, let state = configuration,
              searchOwner !== panes[state.selected] else { return nil }

        mountControllerIfReady()
        tabs.view.layoutIfNeeded()
        panes[state.selected].view.layoutIfNeeded()
        updateBottomTabBarAppearance()
        placeLegacyAccessory()
        publishViewport()
        return lastViewport == nil ? nil : state.destinations[state.selected].root
    }

    private func publishViewport() {
        mountControllerIfReady()
        guard let state = configuration, publicationAllowsAttachment?() == true else { return }
        let pane = panes[state.selected]
        let root = roots[state.selected]
        // The editor's separate results viewport is already live. Delay the
        // branch viewport until UIKit can display the underlying page.
        if pane === searchOwner, pairedSearch?.awaitsTabEditorDismissal == true { return }
        guard root.window?.windowScene?.activationState == .foregroundActive,
              tabs.selectedViewController === pane || tabs.selectedViewController === pane.navigationController,
              let environment else { return }
        let viewport: CGRect
        var legacyClearance: CGFloat = 0
        if #available(iOS 26.0, *) {
            // UIKit uses safe-area insets to keep resting content clear of
            // chrome. Its content guide is not the scroll's drawable bounds.
            viewport = pane.view.bounds
        } else {
            // On older compact iOS, reserve only the part of the real bottom
            // tab bar that actually overlaps the selected child's viewport.
            let bar = pane.view.convert(tabs.tabBar.bounds, from: tabs.tabBar)
            let content = pane.view.bounds
            var lower = bar.intersects(content) ? max(content.minY, bar.minY) : content.maxY
            if let accessory = legacyAccessory, accessory.superview != nil {
                let strip = pane.view.convert(accessory.bounds, from: accessory)
                if strip.intersects(content) {
                    let unobscured = min(lower, max(content.minY, strip.minY))
                    if state.overlapsLegacyAccessory {
                        legacyClearance = lower - unobscured
                    } else {
                        lower = unobscured
                    }
                }
            }
            viewport = CGRect(x: content.minX, y: content.minY, width: content.width, height: lower - content.minY)
        }
        guard !viewport.isNull, viewport.width > 0, viewport.height > 0 else { return }
        root.frame = viewport
        let bytes = environment(root)
        guard !bytes.isEmpty else { return }
        let index = UInt8(state.selected)
        let payload: [UInt8]
        if state.overlapsLegacyAccessory, let rootId = state.accessoryRoot {
            var id = rootId.littleEndian
            var clearance = Double(legacyClearance).bitPattern.littleEndian
            payload = [0x80 | index] + withUnsafeBytes(of: &id) { Array($0) }
                + withUnsafeBytes(of: &clearance) { Array($0) } + bytes
        } else {
            payload = [index] + bytes
        }
        if lastViewport == payload { return }
        lastViewport = payload
        emit?("tabViewport", payload)
    }

    func tabBarController(_ tabBarController: UITabBarController,
                          shouldSelect viewController: UIViewController) -> Bool {
        guard let index = panes.firstIndex(where: { $0 === viewController }),
              configuration?.destinations[index].enabled == true,
              window != nil, publicationAllowsAttachment?() == true else { return false }
        emit?("tabIntent", [UInt8(index)])
        return false
    }

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard let state = configuration, window != nil,
              publicationAllowsAttachment?() == true else { return false }
        let index: Int
        let event: String
        let data: [UInt8]
        if let sidebar = state.sidebarGroup,
           let group = authoredTabs[sidebar.destinationIndex] as? UITabGroup,
           let section = group.children.firstIndex(where: { $0 === tab }) {
            index = sidebar.destinationIndex
            event = "tabSectionIntent"
            data = [UInt8(index), UInt8(section)]
        } else if let root = authoredTabs.firstIndex(where: { $0 === tab }) {
            index = root
            event = "tabIntent"
            data = [UInt8(index)]
        } else {
            return false
        }
        let exitingSearch = tabBarController.selectedTab is UISearchTab && !(tab is UISearchTab)
        if state.destinations[index].enabled {
            emit?(event, data)
        }
        if exitingSearch, state.automaticallyActivatesSearch, let search = pairedSearch {
            // A collapsed prior-tab tap may remove the field without dismissing
            // the results controller when the app keeps Search selected.
            DispatchQueue.main.async { [weak self, weak search] in
                guard let self, let search, self.pairedSearch === search,
                      self.tabs.selectedTab is UISearchTab, search.controller.isActive,
                      search.controller.transitionCoordinator == nil else { return }
                search.setActive(false)
            }
        }
        return false
    }

    func detach() {
        NotificationCenter.default.removeObserver(self, name: UIScene.didActivateNotification, object: nil)
        barStyling.apply(nil, to: tabs.tabBar)
        configuration = nil
        appliedSelection = nil
        appliedSidebarSection = nil
        tabs.delegate = nil
        tabObjects.removeAll()
        if #available(iOS 26.0, *) { configureAccessory(nil) }
        else { setLegacyAccessory(nil) }
        for root in roots { root.removeFromSuperview() }
        roots.removeAll()
        if tabs.parent != nil {
            tabs.willMove(toParent: nil)
            tabs.view.removeFromSuperview()
            tabs.removeFromParent()
        }
        panes.removeAll()
    }
}

private func decodeTabPaintColor(_ raw: Any) -> UInt32? {
    guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
    return UInt32(exactly: number.doubleValue)
}

struct NativelyTabBarAppearance: Equatable {
    struct Paint: Equatable {
        let backgroundColor: UInt32?
        let separatorColor: UInt32?

        static func decode(_ raw: Any) -> Self? {
            guard let colors = raw as? [String: Any], !colors.isEmpty,
                  Set(colors.keys).isSubset(of: ["backgroundColor", "separatorColor"])
            else { return nil }
            let background = colors["backgroundColor"].flatMap(decodeTabPaintColor)
            let separator = colors["separatorColor"].flatMap(decodeTabPaintColor)
            guard (colors["backgroundColor"] == nil) == (background == nil),
                  (colors["separatorColor"] == nil) == (separator == nil) else { return nil }
            return Self(backgroundColor: background, separatorColor: separator)
        }

        @MainActor
        func apply(to appearance: UITabBarAppearance) {
            if let backgroundColor {
                appearance.backgroundColor = NativelyTextStyleResolver.resolveColor(backgroundColor)
            }
            if let separatorColor {
                appearance.shadowColor = NativelyTextStyleResolver.resolveColor(separatorColor)
            }
        }
    }

    let standard: Paint?
    let scrollEdge: Paint?

    static func decode(_ raw: Any, allowsScrollEdge: Bool) -> Self? {
        let allowed = allowsScrollEdge ? ["standard", "scrollEdge"] : ["standard"]
        guard let slots = raw as? [String: Any], !slots.isEmpty,
              Set(slots.keys).isSubset(of: allowed) else { return nil }
        let standard = slots["standard"].flatMap(Paint.decode)
        let edge = slots["scrollEdge"].flatMap(Paint.decode)
        guard (slots["standard"] == nil) == (standard == nil),
              (slots["scrollEdge"] == nil) == (edge == nil) else { return nil }
        return Self(standard: standard, scrollEdge: edge)
    }
}

/// Owns only temporary overrides on the retained native tab bar.
@MainActor
final class NativelyTabBarStyling {
    private weak var target: UITabBar?
    private var baseline: (standard: UITabBarAppearance, scrollEdge: UITabBarAppearance?)?
    private var applied: NativelyTabBarAppearance?

    func apply(_ appearance: NativelyTabBarAppearance?, to bar: UITabBar) {
        if target !== bar { restore() }
        guard applied != appearance else { return }
        if baseline == nil {
            target = bar
            baseline = (bar.standardAppearance, bar.scrollEdgeAppearance)
        }
        guard let baseline else { return }

        if let appearance {
            let standard = baseline.standard.copy() as! UITabBarAppearance
            appearance.standard?.apply(to: standard)
            bar.standardAppearance = standard

            if let edge = appearance.scrollEdge {
                let source = baseline.scrollEdge ?? standard
                let scrollEdge = source.copy() as! UITabBarAppearance
                if baseline.scrollEdge == nil {
                    // UIKit derives a transparent background from the effective
                    // standard appearance while the edge property is nil.
                    scrollEdge.backgroundEffect = nil
                    scrollEdge.backgroundImage = nil
                    scrollEdge.backgroundColor = .clear
                }
                edge.apply(to: scrollEdge)
                bar.scrollEdgeAppearance = scrollEdge
            } else {
                bar.scrollEdgeAppearance = baseline.scrollEdge
            }
        } else {
            restore()
        }
        applied = appearance
    }

    private func restore() {
        if let target, let baseline {
            target.standardAppearance = baseline.standard
            target.scrollEdgeAppearance = baseline.scrollEdge
        }
        baseline = nil
        target = nil
        applied = nil
    }
}

struct NativelyTabBadgeAppearance: Equatable {
    let backgroundColor: UInt32?
    let foregroundColor: UInt32?

    static func decode(_ raw: Any) -> Self? {
        guard let colors = raw as? [String: Any], !colors.isEmpty,
              Set(colors.keys).isSubset(of: ["backgroundColor", "foregroundColor"])
        else { return nil }
        let background = colors["backgroundColor"].flatMap(decodeTabPaintColor)
        let foreground = colors["foregroundColor"].flatMap(decodeTabPaintColor)
        guard (colors["backgroundColor"] == nil) == (background == nil),
              (colors["foregroundColor"] == nil) == (foreground == nil)
        else { return nil }
        return Self(backgroundColor: background, foregroundColor: foreground)
    }
}

/// Retains the defaults of the items this bar actually styled.
@MainActor
private final class NativelyTabBadgeStyling {
    @MainActor
    private struct ItemStyle {
        static let states: [UIControl.State] = [.normal, .selected, .disabled]

        weak var item: UITabBarItem?
        let background: UIColor?
        let text: [[NSAttributedString.Key: Any]?]
        var applied: NativelyTabBadgeAppearance?

        init(_ item: UITabBarItem) {
            self.item = item
            background = item.badgeColor
            text = Self.states.map { item.badgeTextAttributes(for: $0) }
        }

        mutating func apply(_ appearance: NativelyTabBadgeAppearance?) {
            guard let item else { return }
            if applied?.backgroundColor != appearance?.backgroundColor {
                item.badgeColor = appearance?.backgroundColor.map(NativelyTextStyleResolver.resolveColor) ?? background
            }
            if applied?.foregroundColor != appearance?.foregroundColor {
                let color = appearance?.foregroundColor.map(NativelyTextStyleResolver.resolveColor)
                for (state, defaults) in zip(Self.states, text) {
                    var attributes = defaults
                    if let color {
                        attributes = attributes ?? [:]
                        attributes?[.foregroundColor] = color
                    }
                    item.setBadgeTextAttributes(attributes, for: state)
                }
            }
            applied = appearance
        }
    }

    private var current: [ObjectIdentifier: ItemStyle] = [:]

    func apply(_ appearance: NativelyTabBadgeAppearance?, to items: [UITabBarItem]) {
        var next: [ObjectIdentifier: ItemStyle] = [:]
        if let appearance {
            for item in items {
                let id = ObjectIdentifier(item)
                var style = current.removeValue(forKey: id) ?? ItemStyle(item)
                if style.item == nil { style = ItemStyle(item) }
                style.apply(appearance)
                next[id] = style
            }
        }
        for var removed in current.values { removed.apply(nil) }
        current = next
    }
}
#endif

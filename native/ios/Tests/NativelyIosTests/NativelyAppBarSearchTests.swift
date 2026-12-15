import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class NativelyAppBarSearchTests: XCTestCase {
    @MainActor
    func testDirectEntryPreservesGroupedActionsAndTheirIdentity() throws {
        let search = NativelyAppBarSearch()
        let item = UINavigationItem(title: "Page")
        let button = UIButton(configuration: .filled())
        let action = UIBarButtonItem(customView: button)
        let group = UIBarButtonItemGroup(barButtonItems: [action], representativeItem: nil)
        let overflow = UIAction(title: "Account") { _ in }
        group.menuRepresentation = overflow
        let retainedOverflow = group.menuRepresentation
        item.trailingItemGroups = [group]

        search.updateEntry(in: item, visible: true)
        XCTAssertEqual(item.trailingItemGroups.count, 2)
        XCTAssertTrue(item.trailingItemGroups.first === group)
        XCTAssertTrue(group.barButtonItems.first === action)
        XCTAssertTrue(action.customView === button)
        XCTAssertTrue(group.menuRepresentation === retainedOverflow)
        let entry = item.trailingItemGroups.last
        search.updateEntry(in: item, visible: true)
        XCTAssertEqual(item.trailingItemGroups.count, 2)
        XCTAssertTrue(item.trailingItemGroups.last === entry)

        search.updateEntry(in: item, visible: false)
        XCTAssertEqual(item.trailingItemGroups.count, 1)
        XCTAssertTrue(item.trailingItemGroups.first === group)
        XCTAssertTrue(group.menuRepresentation === retainedOverflow)
    }

    @MainActor
    func testDirectEntryPreservesLegacyActionsAndClearsOnlyItsOwnEntry() {
        let search = NativelyAppBarSearch()
        let item = UINavigationItem()
        let action = UIBarButtonItem(systemItem: .add)
        item.rightBarButtonItems = [action]
        search.updateEntry(in: item, visible: true)
        XCTAssertTrue(item.rightBarButtonItems?.first === action)
        XCTAssertEqual(item.rightBarButtonItems?.count, 2)
        search.updateEntry(in: item, visible: true)
        XCTAssertEqual(item.rightBarButtonItems?.count, 2)
        search.updateEntry(in: item, visible: false)
        XCTAssertEqual(item.rightBarButtonItems?.count, 1)
        XCTAssertTrue(item.rightBarButtonItems?.first === action)
    }


    @MainActor
    func testCompletedDismissalRefreshesOnlyTheOwnedInactiveTopBar() {
        let page = UIViewController()
        let navigation = UINavigationController(rootViewController: page)
        let container = SearchDismissalLayoutView()
        navigation.view = container
        let native = SearchRemovalController()
        let search = NativelyAppBarSearch()
        search.controller = native
        search.attach(to: page)
        container.layoutIfNeeded()
        var baseline = container.layoutCount

        native.isActive = true
        search.didDismissSearchController(native)
        XCTAssertEqual(container.layoutCount, baseline)
        native.isActive = false
        native.currentPresenter = page
        search.didDismissSearchController(native)
        XCTAssertEqual(container.layoutCount, baseline)

        native.currentPresenter = nil
        search.didDismissSearchController(native)
        XCTAssertGreaterThan(container.layoutCount, baseline)
        XCTAssertFalse(navigation.isNavigationBarHidden)
        XCTAssertTrue(page.navigationItem.searchController === native)

        navigation.setViewControllers([page, UIViewController()], animated: false)
        container.layoutIfNeeded()
        baseline = container.layoutCount
        search.didDismissSearchController(native)
        XCTAssertEqual(container.layoutCount, baseline)
        search.teardown()
        container.layoutIfNeeded()
        baseline = container.layoutCount
        search.didDismissSearchController(native)
        XCTAssertEqual(container.layoutCount, baseline)
    }

    @MainActor
    func testFieldWithAppBarPlacementUsesTheSeparateRowMapping() throws {
        // ADR-0044 amendment 2026-11-01: UIKit's inline field is not admitted.
        // An explicit field keeps the managed separate row for either placement.
        let separate = UINavigationItem()
        let requested = UINavigationItem()
        for (item, placement) in [(separate, nil), (requested, "appBar")] as [(UINavigationItem, String?)] {
            let search = NativelyAppBarSearch()
            let page = SearchItemPage(item: item)
            var properties: [String: NativelyValue] = ["searchEntry": .stringValue("field")]
            if let placement { properties["searchPlacement"] = .stringValue(placement) }
            search.apply(properties)
            search.attach(to: page)
            search.apply(properties)
            XCTAssertTrue(item.searchController === search.controller)
            XCTAssertNil(item.titleView)
            XCTAssertFalse(item.hidesSearchBarWhenScrolling)
            properties["hidesSearchBarWhenScrolling"] = .boolValue(true)
            search.apply(properties)
            XCTAssertTrue(item.hidesSearchBarWhenScrolling)
            XCTAssertTrue(item.searchController === search.controller)
            properties.removeValue(forKey: "hidesSearchBarWhenScrolling")
            search.apply(properties)
            XCTAssertFalse(item.hidesSearchBarWhenScrolling)
            search.teardown()
        }
        if #available(iOS 26.0, *) {
            XCTAssertEqual(requested.preferredSearchBarPlacement, separate.preferredSearchBarPlacement)
            XCTAssertEqual(requested.preferredSearchBarPlacement, .stacked)
            XCTAssertEqual(requested.searchBarPlacementAllowsToolbarIntegration,
                           separate.searchBarPlacementAllowsToolbarIntegration)
        } else if #available(iOS 16.0, *) {
            XCTAssertEqual(requested.preferredSearchBarPlacement, .stacked)
        }
    }

    @MainActor
    func testDirectPresentationUsesContainingNavigationController() {
        let search = NativelyAppBarSearch()
        let page = UIViewController()
        let navigation = SearchEntryPresentationController(rootViewController: page)
        search.apply(["searchEntry": .stringValue("none")])
        search.attach(to: page)
        let root = UIView()
        search.attachResults(root)
        search.associationIsCurrent = { true }
        search.setActive(true)
        XCTAssertTrue(navigation.requestedController === search.controller,
                      "Direct search must present above the route's navigation chrome")
        search.teardown()
    }

    @MainActor
    func testResultsContentScrollDesignationFollowsPresentationOwner() {
        let search = NativelyAppBarSearch()
        let page = UIViewController()
        _ = UINavigationController(rootViewController: page)
        let managed: [String: NativelyValue] = ["searchEntry": .stringValue("field")]
        search.apply(managed)
        search.attach(to: page)
        search.apply(managed)
        let root = UIView()
        let scroll = NativelyScrollView(frame: .zero)
        root.addSubview(scroll)
        search.attachResults(root)
        XCTAssertTrue(search.results.contentScrollView(for: .top) === scroll,
                      "Managed search keeps UIKit's results-driven large-title collapse")

        // A placement-only update keeps an explicit field managed.
        search.apply(["searchEntry": .stringValue("field"), "searchPlacement": .stringValue("appBar")])
        XCTAssertTrue(search.results.contentScrollView(for: .top) === scroll)
        search.teardown()

        let direct = NativelyAppBarSearch()
        direct.apply(["searchEntry": .stringValue("none")])
        direct.attach(to: UIViewController())
        let directRoot = UIView()
        directRoot.addSubview(NativelyScrollView(frame: .zero))
        direct.attachResults(directRoot)
        XCTAssertNil(direct.results.contentScrollView(for: .top),
                     "Direct results expose no UIKit-adjusted content scroll view")
        direct.teardown()
    }

    @MainActor
    func testDirectEntriesNeverEnterManagedNavigationItemHosting() {
        let configurations: [[String: NativelyValue]] = [
            ["searchEntry": .stringValue("none")],
            ["searchEntry": .stringValue("none"), "searchPlacement": .stringValue("appBar")]
        ]
        for properties in configurations {
            let search = NativelyAppBarSearch()
            let page = SearchEntryPage()
            search.apply(properties)
            search.attach(to: page)
            search.apply(properties)
            XCTAssertEqual(page.item.nonNilSearchAssignments, 0,
                           "Direct entries must never enter managed navigation-item hosting")
            XCTAssertNil(page.navigationItem.searchController)
            search.teardown()
        }
    }

    @MainActor
    func testDirectPresentationUsesResultsAppearanceWithoutManagedSearchDelegate() {
        let search = NativelyAppBarSearch()
        let native = SearchRemovalController()
        search.controller = native
        let page = UIViewController()
        search.attach(to: page)
        let root = UIView()
        let old = UIView()
        root.addSubview(old)
        search.attachResults(root)
        var current = true
        search.associationIsCurrent = { current }
        search.apply(["searchEntry": .stringValue("none")])
        var events = [String]()
        search.emit = { name, bytes in events.append("\(name):\(bytes[0])") }

        // Direct UIViewController presentation does not send the managed
        // UISearchController willPresent/didPresent delegate callbacks.
        native.isActive = true
        native.currentPresenter = page
        search.results.viewWillAppear(false)
        search.results.viewDidAppear(false)
        XCTAssertEqual(events, ["searchResultsRequired:1", "searchActivity:1"])
        search.results.viewWillAppear(false)
        search.results.viewDidAppear(false)
        XCTAssertEqual(events.count, 2)

        search.results.viewDidDisappear(false)
        XCTAssertEqual(events.count, 2, "Covered or cancelled live search cannot release results")
        native.isActive = false
        native.currentPresenter = nil
        search.results.viewDidDisappear(false)
        search.didDismissSearchController(native)
        XCTAssertEqual(events, ["searchResultsRequired:1", "searchActivity:1",
                                "searchResultsRequired:0", "searchActivity:0"])
        XCTAssertNotNil(search.releaseFor(root, old: old))

        current = false
        search.results.viewWillAppear(false)
        search.results.viewDidAppear(false)
        XCTAssertEqual(events.count, 4, "Retired association cannot reopen results")
    }

    @MainActor
    func testEntryMatrixAndDirectDismissalRetainExactReleaseAuthority() {
        for entry in ["adaptive", "icon", "field", "none"] {
            for integrated in [false, true] {
                let search = NativelyAppBarSearch()
                let native = SearchRemovalController()
                search.controller = native
                let page = UIViewController()
                search.attach(to: page)
                let root = UIView()
                let child = UIView()
                root.addSubview(child)
                search.attachResults(root)
                var associated = true
                search.associationIsCurrent = { associated }
                var properties: [String: NativelyValue] = [:]
                if entry != "adaptive" { properties["searchEntry"] = .stringValue(entry) }
                if integrated { properties["searchPlacement"] = .stringValue("appBar") }
                search.apply(properties)
                var direct = entry == "none"
                if #unavailable(iOS 26.0), entry == "icon" { direct = true }
                XCTAssertEqual(page.navigationItem.searchController == nil, direct)
                XCTAssertNil(page.navigationItem.titleView)
                if #available(iOS 26.0, *), entry == "icon" {
                    XCTAssertEqual(page.navigationItem.preferredSearchBarPlacement, .integratedButton)
                    XCTAssertEqual(page.navigationItem.searchBarPlacementAllowsToolbarIntegration, !integrated)
                }
                if entry == "field" {
                    XCTAssertFalse(page.navigationItem.hidesSearchBarWhenScrolling)
                }
                var events = [String]()
                search.emit = { name, bytes in events.append("\(name):\(bytes[0])") }
                native.isActive = true
                native.currentPresenter = page
                search.willPresentSearchController(native)
                native.isActive = false
                native.currentPresenter = nil
                search.didDismissSearchController(native)
                let release = search.releaseFor(root, old: child)
                XCTAssertNotNil(release, "Nil presenter after legitimate dismissal preserves exact ownership")
                XCTAssertEqual(events, ["searchResultsRequired:1", "searchResultsRequired:0"])
                search.apply(properties)
                XCTAssertTrue(search.releaseFor(root, old: child) === release)
                associated = false
                XCTAssertNil(search.releaseFor(root, old: child), "Foreign/retired owner cannot clean up")
                search.didDismissSearchController(native)
                XCTAssertEqual(events.count, 2)
                search.teardown()
                XCTAssertNil(page.navigationItem.searchController)
                XCTAssertNil(page.navigationItem.titleView)
            }
        }
    }

    @MainActor
    func testPlacementAndClearingUseRetainedNativeNavigationItemPreferences() throws {
        let search = NativelyAppBarSearch()
        let page = UIViewController()
        search.attach(to: page)
        let controller = search.controller
        let editor = controller.searchBar.searchTextField
        let root = search.results.view
        for integrated in [true, false, true, false] {
            search.apply(integrated ? ["searchPlacement": .stringValue("appBar")] : [:])
            XCTAssertTrue(search.controller === controller)
            XCTAssertTrue(search.controller.searchBar.searchTextField === editor)
            XCTAssertTrue(search.results.view === root)
            XCTAssertTrue(page.navigationItem.searchController === controller)
            if #available(iOS 26.0, *) {
                XCTAssertEqual(page.navigationItem.preferredSearchBarPlacement, integrated ? .integrated : .automatic)
                XCTAssertEqual(page.navigationItem.searchBarPlacementAllowsToolbarIntegration, !integrated)
            } else if #available(iOS 16.0, *) {
                XCTAssertEqual(page.navigationItem.preferredSearchBarPlacement, integrated ? .stacked : .automatic)
            }
        }
        search.teardown()
    }

    @MainActor
    func testReleaseProofDoesNotOwnDetachedDescendants() {
        let root = UIView()
        weak var retired: UIView?
        var release: NativelyAppBarSearch.ResultsRelease!
        autoreleasepool {
            let child = UIView()
            retired = child
            root.addSubview(child)
            release = NativelyAppBarSearch.ResultsRelease(root: root, association: NSObject())
            XCTAssertTrue(release.children.first === child)
            child.removeFromSuperview()
        }

        XCTAssertNil(retired, "Only the registry/publication hold may retain retired descendants")
        XCTAssertTrue(release.children.isEmpty)
    }

    @MainActor
    func testResultsLifetimeIsSeparateFromPublicActivityAndRetiredCompletions() {
        let search = NativelyAppBarSearch()
        let native = SearchRemovalController()
        search.controller = native
        let page = UIViewController()
        search.attach(to: page)
        var events = [String]()
        search.emit = { name, bytes in events.append("\(name):\(bytes[0])") }
        native.isActive = true
        search.willPresentSearchController(native)
        search.willPresentSearchController(native)
        XCTAssertEqual(events, ["searchResultsRequired:1"])
        native.currentPresenter = page
        search.results.viewDidDisappear(true)
        search.didDismissSearchController(native)
        XCTAssertEqual(events, ["searchResultsRequired:1", "searchActivity:1"])
        events.removeAll()
        native.isActive = false
        native.currentPresenter = nil
        search.results.viewDidDisappear(true)
        search.didDismissSearchController(native)
        search.didDismissSearchController(native)
        XCTAssertEqual(events, ["searchResultsRequired:0", "searchActivity:0"])
        events.removeAll()
        native.isActive = true
        search.willPresentSearchController(native)
        native.isActive = false
        search.results.viewDidDisappear(true)
        XCTAssertEqual(events, ["searchResultsRequired:1", "searchResultsRequired:0"],
                       "Reversed opening must release even without active=true")
        events.removeAll()
        page.navigationItem.searchController = UISearchController()
        search.willPresentSearchController(native)
        search.didDismissSearchController(native)
        XCTAssertTrue(events.isEmpty)
        search.teardown()
    }

    @MainActor
    func testResultsDismissalCompletionRequiresHiddenOwnedControllerAndDeduplicates() {
        let search = NativelyAppBarSearch()
        let native = SearchRemovalController()
        search.controller = native
        let page = UIViewController()
        search.attach(to: page)
        var events = [String]()
        search.emit = { name, bytes in events.append("\(name):\(bytes[0])") }
        native.isActive = true
        native.currentPresenter = page
        search.willPresentSearchController(native)
        let cancelled = SearchRemovalTransition(from: native, to: page)
        native.pendingTransition = cancelled
        search.willDismissSearchController(native)
        cancelled.finish(cancelled: true)
        XCTAssertEqual(events, ["searchResultsRequired:1"], "A cancelled dismissal cannot release live results")

        let hidden = SearchRemovalTransition(from: native, to: page)
        native.pendingTransition = hidden
        search.willDismissSearchController(native)
        native.isActive = false
        native.currentPresenter = nil
        hidden.finish(cancelled: false)
        hidden.finish(cancelled: false)
        search.didDismissSearchController(native)
        XCTAssertEqual(events, ["searchResultsRequired:1", "searchResultsRequired:0"])

        native.isActive = true
        search.willPresentSearchController(native)
        let retired = SearchRemovalTransition(from: native, to: page)
        native.pendingTransition = retired
        search.willDismissSearchController(native)
        page.navigationItem.searchController = UISearchController()
        native.isActive = false
        retired.finish(cancelled: false)
        XCTAssertEqual(events.last, "searchResultsRequired:1", "A retired association cannot close its replacement")
        search.teardown()
        retired.finish(cancelled: false)
        XCTAssertEqual(events.count, 3)
    }

    @MainActor
    func testFontResolutionUsesEachEditorsNativeTraitContext() {
        UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge).performAsCurrent {
            let search = NativelyAppBarSearch()
            let editor = search.controller.searchBar.searchTextField
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
            let page = UIViewController()
            window.rootViewController = page
            page.view.addSubview(search.controller.searchBar)
            window.isHidden = false
            defer { window.isHidden = true }
            search.controller.searchBar.traitOverrides.preferredContentSizeCategory = .extraExtraLarge
            page.view.layoutIfNeeded()
            XCTAssertEqual(editor.traitCollection.preferredContentSizeCategory, .extraExtraLarge)
            // Independent scene-backed UIKit reference: the active editor is
            // capped at XXL (21 pt). See search-entry implementation evidence,
            // native font trace.
            let nativeEditorSize: CGFloat = 21
            search.apply(["text": .stringValue("report")])
            XCTAssertEqual(editor.font?.pointSize, nativeEditorSize)

            search.apply(["queryFontSize": .doubleValue(25)])
            XCTAssertEqual(editor.font?.pointSize, 25)
            search.apply([:])
            XCTAssertEqual(editor.font?.pointSize, nativeEditorSize, "Clearing uses the current local native traits")
            XCTAssertTrue(search.controller.searchBar.searchTextField === editor)
        }
    }

    @MainActor
    func testOmittedFontPreservesEachNativeEditorAndClearingUsesItsOwnDefault() {
        for category in [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge] {
            UITraitCollection(preferredContentSizeCategory: category).performAsCurrent {
                let search = NativelyAppBarSearch()
                let editor = search.controller.searchBar.searchTextField
                editor.traitOverrides.preferredContentSizeCategory = category
                let reference = UISearchController(searchResultsController: UIViewController())
                let native = reference.searchBar.searchTextField.font!
                search.apply(["text": .stringValue("report")])
                XCTAssertEqual(editor.font?.pointSize, native.pointSize, "Omitted active-editor typography remains UIKit-owned")

                search.apply(["queryFontWeight": .intValue(700)])
                let requested = UIFont(descriptor: native.fontDescriptor.addingAttributes([
                    .traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.bold.rawValue]
                ]), size: native.pointSize)
                XCTAssertEqual(editor.font, requested)
                search.apply(["queryFontWeight": .intValue(700), "queryFontStyle": .intValue(1)])
                XCTAssertTrue(editor.font!.fontDescriptor.symbolicTraits.contains(.traitBold))
                XCTAssertTrue(editor.font!.fontDescriptor.symbolicTraits.contains(.traitItalic))
                search.apply([:])
                XCTAssertEqual(editor.font?.pointSize, native.pointSize)
                XCTAssertTrue(search.controller.searchBar.searchTextField === editor)
            }
        }
    }

    @MainActor
    func testOwnerRemovalSettledCompletionIsOnceAndDoesNotReplaceResultsOrEditor() {
        let search = NativelyAppBarSearch()
        let page = UIViewController()
        search.attach(to: page)
        let editor = search.controller.searchBar.searchTextField
        let root = UIView()
        search.attachResults(root)
        var completions = [Bool]()
        var events = [String]()
        search.emit = { name, _ in events.append(name) }

        search.dismissBeforeOwnerRemoval { completions.append($0) }
        XCTAssertEqual(completions, [true])
        XCTAssertTrue(root.superview === search.results.view)
        XCTAssertTrue(editor === search.controller.searchBar.searchTextField)
        search.teardown()
        search.didDismissSearchController(search.controller)
        XCTAssertEqual(completions, [true], "Teardown and delegate completion cannot release twice")
        XCTAssertTrue(events.isEmpty, "An inactive search must not fabricate activity or editing")
    }

    @MainActor
    func testOwnerRemovalRejectsRetiredOrForeignAssociation() {
        let search = NativelyAppBarSearch()
        let page = UIViewController()
        search.attach(to: page)
        page.navigationItem.searchController = UISearchController()
        var results = [Bool]()
        search.dismissBeforeOwnerRemoval { results.append($0) }
        XCTAssertEqual(results, [false])
        search.teardown()
        search.dismissBeforeOwnerRemoval { results.append($0) }
        XCTAssertEqual(results, [false, false])
    }

    @MainActor
    func testOwnerRemovalCancellationDismissesOnceAndTeardownRetiresOldCompletion() {
        let search = NativelyAppBarSearch()
        let native = SearchRemovalController()
        search.controller = native
        let page = UIViewController()
        search.attach(to: page)
        native.isActive = true
        native.currentPresenter = page
        let transition = SearchRemovalTransition(from: page, to: native)
        native.pendingTransition = transition
        var first = [Bool]()
        search.dismissBeforeOwnerRemoval { first.append($0) }
        XCTAssertTrue(first.isEmpty)
        XCTAssertTrue(native.dismissals.isEmpty)

        native.pendingTransition = nil
        transition.finish(cancelled: true)
        XCTAssertEqual(native.dismissals.count, 1, "Cancelled opening preserves authorized removal intent")
        XCTAssertTrue(first.isEmpty)
        let retiredDismissal = native.dismissals[0]
        search.teardown()
        XCTAssertEqual(first, [false], "Teardown must terminate a pending handoff")

        search.attach(to: page)
        native.isActive = true
        var second = [Bool]()
        search.dismissBeforeOwnerRemoval { second.append($0) }
        XCTAssertEqual(native.dismissals.count, 2)
        retiredDismissal()
        XCTAssertTrue(second.isEmpty, "Retired completion cannot finish the replacement handoff")
        native.currentPresenter = nil
        native.isActive = false
        native.dismissals[1]()
        native.dismissals[1]()
        XCTAssertEqual(first, [false])
        XCTAssertEqual(second, [true], "Each handoff completes exactly once")
    }

    @MainActor
    func testOwnerRemovalUnavailableCompletionFailsInsteadOfRemainingPending() {
        let search = NativelyAppBarSearch()
        let native = SearchRemovalController()
        search.controller = native
        let page = UIViewController()
        search.attach(to: page)
        let transition = SearchRemovalTransition(from: page, to: native)
        transition.acceptsCompletion = false
        native.pendingTransition = transition
        var results = [Bool]()
        search.dismissBeforeOwnerRemoval { results.append($0) }
        XCTAssertEqual(results, [false])
        native.pendingTransition = nil
        search.dismissBeforeOwnerRemoval { results.append($0) }
        XCTAssertEqual(results, [false, true], "Failed registration leaves no stranded request")
    }

    func testEditingRangesUseUTF16AndRejectPartialOrOutOfBoundsRanges() {
        XCTAssertTrue(NativelyAppBarSearch.valid("queryFontSize", .doubleValue(4096)))
        XCTAssertFalse(NativelyAppBarSearch.valid("queryFontSize", .doubleValue(4097)))
        XCTAssertFalse(NativelyAppBarSearch.valid("queryFontSize", .doubleValue(.infinity)))
        XCTAssertTrue(NativelyAppBarSearch.validEditing([
            "text": .stringValue("🐦"), "selectionBase": .intValue(2), "selectionExtent": .intValue(2)
        ]))
        XCTAssertFalse(NativelyAppBarSearch.validEditing([
            "text": .stringValue("🐦"), "selectionBase": .intValue(3), "selectionExtent": .intValue(3)
        ]))
        XCTAssertFalse(NativelyAppBarSearch.validEditing([
            "text": .stringValue("abc"), "composingStart": .intValue(0)
        ]))
    }
}
private final class SearchEntryPresentationController: UINavigationController {
    var requestedController: UIViewController?
    override func present(_ viewControllerToPresent: UIViewController, animated: Bool,
                          completion: (() -> Void)? = nil) {
        requestedController = viewControllerToPresent
    }
}

private final class SearchEntryPage: UIViewController {
    let item = SearchEntryNavigationItem()
    override var navigationItem: UINavigationItem { item }
}

private final class SearchItemPage: UIViewController {
    let item: UINavigationItem
    init(item: UINavigationItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var navigationItem: UINavigationItem { item }
}

private final class SearchEntryNavigationItem: UINavigationItem {
    var nonNilSearchAssignments = 0
    override var searchController: UISearchController? {
        get { super.searchController }
        set {
            if newValue != nil { nonNilSearchAssignments += 1 }
            super.searchController = newValue
        }
    }
}

/// A controllable public UIKit completion boundary, not a rendering oracle.
final class SearchDismissalLayoutView: UIView {
    var layoutCount = 0

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutCount += 1
    }
}

final class SearchRemovalController: UISearchController {
    var pendingTransition: UIViewControllerTransitionCoordinator?
    var currentPresenter: UIViewController?
    var dismissals: [() -> Void] = []
    private var simulatedActive = false

    override var isActive: Bool {
        get { simulatedActive }
        set { simulatedActive = newValue }
    }
    override var transitionCoordinator: UIViewControllerTransitionCoordinator? { pendingTransition }
    override var presentingViewController: UIViewController? { currentPresenter }
    override func dismiss(animated: Bool, completion: (() -> Void)? = nil) {
        if let completion { dismissals.append(completion) }
    }
}

final class SearchRemovalTransition: NSObject, UIViewControllerTransitionCoordinator {
    let from: UIViewController
    let to: UIViewController
    var completions: [(UIViewControllerTransitionCoordinatorContext) -> Void] = []
    var acceptsCompletion = true
    var isCancelled = false
    let isAnimated = true
    let presentationStyle = UIModalPresentationStyle.custom
    let initiallyInteractive = false
    let isInterruptible = true
    let isInteractive = false
    let transitionDuration: TimeInterval = 0.3
    let percentComplete: CGFloat = 0.5
    let completionVelocity: CGFloat = 0
    let completionCurve = UIView.AnimationCurve.easeInOut
    let containerView = UIView()
    let targetTransform = CGAffineTransform.identity

    init(from: UIViewController, to: UIViewController) {
        self.from = from
        self.to = to
    }

    func viewController(forKey key: UITransitionContextViewControllerKey) -> UIViewController? {
        key == .from ? from : to
    }
    func view(forKey key: UITransitionContextViewKey) -> UIView? { nil }
    func animate(alongsideTransition animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
                 completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?) -> Bool {
        if acceptsCompletion, let completion { completions.append(completion) }
        return acceptsCompletion
    }
    func animateAlongsideTransition(in view: UIView?, animation: ((UIViewControllerTransitionCoordinatorContext) -> Void)?,
                                    completion: ((UIViewControllerTransitionCoordinatorContext) -> Void)?) -> Bool {
        animate(alongsideTransition: animation, completion: completion)
    }
    func notifyWhenInteractionEnds(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func notifyWhenInteractionChanges(_ handler: @escaping (UIViewControllerTransitionCoordinatorContext) -> Void) {}
    func finish(cancelled: Bool) {
        isCancelled = cancelled
        completions.forEach { $0(self) }
    }
}

#endif

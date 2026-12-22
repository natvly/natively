#if canImport(UIKit)
import UIKit

/// UIKit owns controller transitions and lifecycle. The no-chrome edge-pop
/// fallback supplies only native interaction input and its interactive visual.
/// Logical routing and committed state remain in Dart.
final class NativelyPageNavigation: NSObject, UIViewControllerTransitioningDelegate, UINavigationControllerDelegate, UIAdaptivePresentationControllerDelegate, UIGestureRecognizerDelegate {
    private let host: NativelyIosHost
    private let epoch: UInt64
    private let navigator: UInt64
    private weak var container: UIView?
    private weak var containerController: UIViewController?
    private let primesInitialTabPage: Bool
    let controller = UINavigationController()
    private lazy var noChromeDelegate = NoChromeDelegate(owner: self)
    private var routes: [UInt64: NativelyRouteViewController] = [:]
    private var sheetControllers: [UInt64: UINavigationController] = [:]
    private var stockAlerts: [UInt64: UIAlertController] = [:]
    private var committed: [NativelyNavigationPresentation] = []
    private var revision: UInt64 = 0
    private var active: NativelyNavigationTransaction?
    /// Settled transactions awaiting Dart's acknowledgement and release proof,
    /// by transaction ID. Settlement ends a transaction's ownership of the
    /// slot (ADR-0023, 2026-11-17): a Back UIKit accepts meanwhile is reported.
    private var releasing: [UInt64: NativelyNavigationTransaction] = [:]
    private var accepted: [UInt64: NativelyNavigationCommand] = [:]
    private var completed: [UInt64: NativelyNavigationCommand] = [:]
    private var completedTransactions: [UInt64: NativelyNavigationTransaction] = [:]
    private var nextNativeTransaction: UInt64 = 2
    private var preparationRollback = false
    private var restoringPreparation = false
    private var initialPageShownBeforeBegin: UInt64?
    private var pendingPreparation: ((Bool) -> Void)?
    private var preparationPages: [NativelyRouteViewController] = []
    private var preparedPages: Set<UInt64> = []
    private var shownPages: Set<UInt64> = []
    private var dismissingCommittedOverlayForPreparation: UInt64?
    private var faulted = false
    private var closed = false
    private var retirement: NativelyNavigationCommand?
    // The supported no-chrome container uses the native interactive fallback.
    // UIKit's built-in recognizers have not admitted this hidden-bar setup on
    // the tested runtimes; an unlisted OS or model must not silently disable Back.
    private var usesNoChromeEdgeFallback: Bool { controller.isNavigationBarHidden }
    private var admitsContentAreaBack: Bool {
        if #available(iOS 26.0, *) {
            return controller.interactiveContentPopGestureRecognizer != nil
        }
        return false
    }
    private(set) var edgePopGestureRecognizer: UIPanGestureRecognizer?
    private var edgeInteraction: UIPercentDrivenInteractiveTransition?
    private var edgeAnimator: NativelyInteractivePagePopAnimator?
    private weak var edgeFrom: NativelyRouteViewController?
    private weak var edgeTo: NativelyRouteViewController?
    private var edgeWidth: CGFloat = 0
    private var edgeDirection: CGFloat = 1
    private var edgeInputEnded = false
    private var edgeTraceLink: CADisplayLink?
    private var edgeTraceTicks = 0
    private var edgeTraceProgress: CGFloat = 0
    private var gestureTraceEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-NativelyGestureTrace")
    }

    private func gestureTrace(_ message: String) {
        guard gestureTraceEnabled else { return }
        NSLog("NAV_GESTURE \(ProcessInfo.processInfo.systemUptime) \(message)")
    }

    @objc private func sampleEdgeTrace() {
        guard gestureTraceEnabled, let from = edgeFrom else { return }
        edgeTraceTicks += 1
        guard edgeTraceTicks % 6 == 0 else { return }
        let visualX = from.view.layer.presentation()?.frame.minX ?? .nan
        let coordinator = controller.transitionCoordinator
        gestureTrace("sample inputEnded=\(edgeInputEnded) progress=\(edgeTraceProgress) visualX=\(visualX) width=\(edgeWidth) coordinatorInteractive=\(coordinator?.isInteractive.description ?? "nil") coordinatorPercent=\(coordinator?.percentComplete.description ?? "nil")")
    }

    init(host: NativelyIosHost, container: UIView,
         epoch: UInt64, navigator: UInt64, primesInitialTabPage: Bool = false) throws {
        guard Thread.isMainThread else { throw NativelyWireError.threadViolation }
        guard let root = host.presentationController, let rootView = root.viewIfLoaded,
              container === rootView || container.isDescendant(of: rootView) else {
            throw NativelyWireError.navigationUnavailable
        }
        // UIKit containment must follow the view hierarchy: a Navigator inside
        // a route belongs to that route controller, not the application root.
        var responder: UIResponder? = container
        var parent: UIViewController?
        while let current = responder {
            if let controller = current as? UIViewController {
                parent = controller
                break
            }
            responder = current.next
        }
        guard let parent else { throw NativelyWireError.navigationUnavailable }
        guard host.pageNavigators[navigator] == nil else { throw NativelyWireError.invalidNavigation }
        self.host = host; self.epoch = epoch; self.navigator = navigator
        self.container = container
        self.containerController = parent
        self.primesInitialTabPage = primesInitialTabPage
        super.init()
        host.pageNavigators[navigator] = self
        controller.delegate = self
        controller.setNavigationBarHidden(true, animated: false)
        if !primesInitialTabPage { parent.addChild(controller) }
        controller.view.frame = container.bounds
        controller.view.semanticContentAttribute = container.effectiveUserInterfaceLayoutDirection == .rightToLeft
            ? .forceRightToLeft : .forceLeftToRight
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        if !primesInitialTabPage {
            container.addSubview(controller.view)
            controller.didMove(toParent: parent)
        }
        setInteractiveBackEnabled(false)
        if usesNoChromeEdgeFallback {
            // The public screen-edge pan does not recognize a simulator edge
            // drag in the isolated UIKit control, although it receives the
            // touch. Admit this pan from the leading edge or eligible blank
            // content without taking touches from native controls and scrolls.
            let gesture = UIPanGestureRecognizer(target: self, action: #selector(handleEdgePop(_:)))
            gesture.name = "NativelyNoChromeEdgePop"
            gesture.delegate = self
            gesture.isEnabled = false
            controller.view.addGestureRecognizer(gesture)
            edgePopGestureRecognizer = gesture
        }
    }

    @discardableResult
    private func attachController() -> Bool {
        guard let container, let parent = containerController else { return false }
        if controller.view.superview === container { return true }
        let needsContainment = controller.parent == nil
        if needsContainment { parent.addChild(controller) }
        controller.view.frame = container.bounds
        container.addSubview(controller.view)
        if needsContainment { controller.didMove(toParent: parent) }
        return true
    }

    func installInitialTabPage() -> Bool {
        guard primesInitialTabPage, controller.parent == nil,
              let pendingPreparation else { return false }
        pendingPreparation(true)
        return controller.parent != nil
    }

    var ownedRoots: Set<UInt64> {
        var presentations = active.map { $0.before + $0.desired } ?? committed
        for tx in releasing.values { presentations += tx.before + tx.desired }
        return Set(presentations.map(\.root))
    }

    private func presentedController(for route: NativelyRouteViewController) -> UIViewController {
        sheetControllers[route.presentation.presentation] ?? route
    }

    static func sheetSurfaceChanged(_ content: UIView) {
        (content.superview?.next as? NativelyRouteViewController)?.updateSheetSurface(content)
    }

    static func sheetContentFrameChanged(_ content: UIView) {
        guard let route = content.superview?.next as? NativelyRouteViewController else { return }
        route.updateSheetSurface(content)
        route.recordSheetContentExtent(content)
    }

    private func presentedController(for identity: UInt64) -> UIViewController? {
        if let alert = stockAlerts[identity] { return alert }
        return routes[identity].map { presentedController(for: $0) }
    }

    private func isDetached(_ identity: UInt64) -> Bool {
        guard let presented = presentedController(for: identity) else { return true }
        return presented.parent == nil && presented.presentingViewController == nil &&
            presented.viewIfLoaded?.window == nil && routes[identity]?.viewIfLoaded?.window == nil
    }

    /// Page and sheet chrome belongs to the route's own navigation item.
    /// Full-screen overlays have no managed navigation controller.
    func visibleNavigationController(for item: UINavigationItem) -> UINavigationController? {
        func presentsItem(_ candidate: UINavigationController) -> Bool {
            let bar = candidate.navigationBar
            return bar.topItem === item && bar.window != nil && !candidate.isNavigationBarHidden
        }
        if presentsItem(controller) { return controller }
        return sheetControllers.values.first(where: presentsItem)
    }

    func navigationItem(forRoot root: UInt64) -> UINavigationItem? {
        guard ownedRoots.contains(root),
              let route = routes.values.first(where: { $0.presentation.root == root }),
              route.presentation.kind == 0 || route.presentation.kind == 2 else { return nil }
        return route.navigationItem
    }

    func viewController(forRoot root: UInt64) -> UIViewController? {
        guard navigationItem(forRoot: root) != nil else { return nil }
        return routes.values.first { $0.presentation.root == root }
    }

    func ownsPageRoot(_ root: UInt64) -> Bool {
        routes.values.contains { $0.presentation.root == root && $0.presentation.kind == 0 }
    }

    func ownsSettledDetachedPage(_ root: UInt64) -> Bool {
        guard !closed, !faulted, retirement == nil,
              active == nil, edgeInteraction == nil,
              controller.transitionCoordinator == nil,
              controller.presentedViewController == nil,
              let top = controller.topViewController as? NativelyRouteViewController,
              top.presentedViewController == nil,
              top.viewIfLoaded?.window?.windowScene?.activationState == .foregroundActive,
              committed.last == top.presentation,
              let covered = committed.dropLast().first(where: { $0.root == root && $0.kind == 0 }),
              let route = routes[covered.presentation],
              let view = route.viewIfLoaded,
              view.window == nil,
              host.nativeView(root)?.superview === view,
              controller.viewControllers.compactMap({ ($0 as? NativelyRouteViewController)?.presentation }) == committed
        else { return false }

        let back = controller.interactivePopGestureRecognizer?.state
        if back == .began || back == .changed { return false }
        if #available(iOS 26.0, *) {
            let contentBack = controller.interactiveContentPopGestureRecognizer?.state
            if contentBack == .began || contentBack == .changed { return false }
        }
        return true
    }

    func setDetachedSearchChrome(_ ownsChrome: Bool, on page: UIViewController) {
        guard let route = page as? NativelyRouteViewController,
              routes[route.presentation.presentation] === route,
              route.detachedSearchOwnsChrome != ownsChrome else { return }
        route.detachedSearchOwnsChrome = ownsChrome
        if route.navigationController?.topViewController === route {
            applyChrome(for: route, animated: false)
        }
    }

    func configureAppBars(_ bars: [UInt64: UInt64], directions: [UInt64: Int64],
                          backIndicatorTexts: [UInt64: String] = [:]) {
        var visibilityChanges = Set<UInt64>()
        for route in routes.values {
            let id = bars[route.presentation.root]
            if (route.appBarNode == nil) != (id == nil) {
                visibilityChanges.insert(route.presentation.root)
            }
            route.appBarNode = id
            route.appBarDirection = directions[route.presentation.root]
            route.backIndicatorText = backIndicatorTexts[route.presentation.root]
            if id == nil {
                route.restoreAppBarAppearances()
                route.appBarTitleStyle = [:]
                route.appBarPaint = nil
                route.appBarTint = nil
                route.appBarInterfaceStyle = .unspecified
                route.navigationItem.largeTitleDisplayMode = .never
                route.navigationItem.title = nil
                route.navigationItem.titleView = nil
                NativelyIosHost.applyAppBarSubtitle(route.navigationItem, properties: [:])
                if #available(iOS 16.0, *) { route.navigationItem.style = .navigator }
                route.navigationItem.rightBarButtonItems = nil
                route.navigationItem.leftBarButtonItems = nil
                route.navigationItem.leftItemsSupplementBackButton = false
                route.navigationItem.backButtonTitle = nil
                route.navigationItem.setHidesBackButton(false, animated: false)
                route.navigationItem.standardAppearance = nil
                route.navigationItem.scrollEdgeAppearance = nil
            } else if let native = route.navigationController {
                route.applyAppBarAppearances(in: native)
            }
        }
        if let route = controller.topViewController as? NativelyRouteViewController {
            applyChrome(for: route, animated: false,
                        updateVisibility: visibilityChanges.contains(route.presentation.root))
            if active == nil, controller.transitionCoordinator == nil,
               route.measuredBelowBarPrimaryScroll != belowBarPrimaryScroll(for: route) {
                route.refreshEnvironment()
            }
        }
        for sheet in sheetControllers.values {
            if let route = sheet.topViewController as? NativelyRouteViewController {
                applyChrome(for: route, animated: false,
                        updateVisibility: visibilityChanges.contains(route.presentation.root))
            }
        }
    }

    func configureContentScrollViews(_ scrolls: [UInt64: UIScrollView], ownsTabEdge: Bool) {
        for route in routes.values {
            let tabPage = ownsTabEdge && route.presentation.kind == 0
            let next = (route.appBarNode != nil || tabPage) ? scrolls[route.presentation.root] : nil
            let previous = route.contentScrollView(for: .top)
            if previous !== next {
                if let table = previous as? NativelyGroupedList {
                    table.setAutomaticSystemInsets(table.usesAutomaticSystemInsets)
                } else {
                    previous?.applyDefaultAdjustment(.never)
                }
                (previous as? NativelyTextView)?.alwaysBounceVertical = false
                route.setContentScrollView(next, for: .top)
            }
            if let editor = next as? NativelyTextView, !editor.alwaysBounceVertical {
                // The editor's vertical scroll axis must be active even when
                // empty or short, so UIKit adjusts the resting content inset.
                editor.alwaysBounceVertical = true
            }
            route.updateTransparentEdge(next)
            next?.applyDefaultAdjustment(.automatic)
            let bottom = next as? NativelyScrollView
            if tabPage && route.contentScrollView(for: .bottom) !== bottom {
                route.setContentScrollView(bottom, for: .bottom)
            }
        }
    }

    func configureAppBarTitle(_ style: [String: NativelyValue], forRoot root: UInt64, tint: UIColor?,
                              interfaceStyle: UIUserInterfaceStyle, paint: NativelyAppBarPaint?) {
        let route = routes.values.first(where: { $0.presentation.root == root })
        route?.appBarTitleStyle = style
        route?.appBarPaint = paint
        route?.appBarTint = tint
        route?.appBarInterfaceStyle = interfaceStyle
    }

    static func supportsBelowBarPrimaryScroll(on version: OperatingSystemVersion) -> Bool {
        guard version.majorVersion == 27 else { return false }
        return version.minorVersion == 0 || (version.minorVersion == 2 && version.patchVersion == 1)
    }

    fileprivate func belowBarPrimaryScroll(for route: NativelyRouteViewController) -> Bool {
        guard host.acceptsBelowBarPrimaryScrollMetrics,
              Self.supportsBelowBarPrimaryScroll(on: ProcessInfo.processInfo.operatingSystemVersion) else { return false }

        // Keep the departing viewport through the transition. UIKit can
        // remove that page from the stack before animation or cancellation ends.
        if let transition = controller.transitionCoordinator,
           transition.initiallyInteractive || transition.viewController(forKey: .from) === route {
            return route.measuredBelowBarPrimaryScroll
        }
        guard route.presentation.kind == 0, route.appBarNode != nil,
              route.navigationItem.title?.isEmpty == false,
              route.navigationItem.largeTitleDisplayMode == .always else { return false }

        let projection = active?.desired ?? committed
        guard let index = projection.firstIndex(of: route.presentation), index > 0 else { return false }
        let predecessor = projection[index - 1]
        guard predecessor.kind == 0, let previous = routes[predecessor.presentation] else { return false }
        return previous.appBarNode == nil
    }

    private func applyChrome(for route: NativelyRouteViewController, animated: Bool,
                             updateVisibility: Bool = true) {
        let controller = sheetControllers[route.presentation.presentation] ?? self.controller
        controller.navigationBar.tintColor = route.appBarTint
        // Scope palette brightness to native chrome. UIKit still resolves its
        // title, materials and controls; page and presentation traits are separate.
        controller.navigationBar.overrideUserInterfaceStyle = route.appBarInterfaceStyle
        if route.navigationItem.largeTitleDisplayMode == .always {
            controller.navigationBar.prefersLargeTitles = true
        }
        let semantic: UISemanticContentAttribute = route.appBarDirection.map {
            $0 == 0 ? .forceRightToLeft : .forceLeftToRight
        } ?? .unspecified
        if controller.view.semanticContentAttribute != semantic {
            controller.view.semanticContentAttribute = semantic
        }
        if controller.navigationBar.semanticContentAttribute != semantic {
            controller.navigationBar.semanticContentAttribute = semantic
        }
        // UIKit title layout and toolbar hit regions also read traits. Keep
        // those consistent with semantic placement for compact and expanded
        // bars at the existing navigation-container direction boundary.
        if #available(iOS 17.0, *) {
            if let direction = route.appBarDirection {
                controller.traitOverrides.layoutDirection = direction == 0 ? .rightToLeft : .leftToRight
            } else {
                controller.traitOverrides.remove(UITraitLayoutDirection.self)
            }
        }
        route.applyAppBarAppearances(in: controller)

        let hidden = route.appBarNode == nil || route.detachedSearchOwnsChrome
        let delegate: UINavigationControllerDelegate = hidden ? noChromeDelegate : self
        if controller === self.controller && controller.delegate !== delegate {
            controller.delegate = delegate
        }
        // Publication of unchanged chrome must not override visibility owned
        // by UIKit search. Route transitions and attachment changes still set it.
        if updateVisibility && controller.isNavigationBarHidden != hidden {
            controller.setNavigationBarHidden(hidden, animated: animated)
        }
        // Changing destination chrome must not disable UIKit's active pop.
        // The existing terminal acknowledgement restores gesture eligibility.
        if controller === self.controller && active == nil && controller.transitionCoordinator == nil {
            setInteractiveBackEnabled(committed.count > 1 && committed.last?.kind == 0)
        }
    }

    /// Keyboard geometry can change while UIKit's route bounds stay fixed.
    /// Reuse each attached route's complete measured snapshot and deduplication.
    func refreshEnvironment() {
        guard !closed, retirement == nil, epoch == host.navigationEpoch,
              host.pageNavigators[navigator] === self else { return }
        for route in Array(routes.values) { route.refreshEnvironment() }
    }

    func blocksPublicationRemoval(of oldIds: Set<UInt64>, oldView: UIView) -> Bool {
        let affectsOwner = oldIds.contains(navigator) ||
            !ownedRoots.isDisjoint(with: oldIds) ||
            controller.view === oldView || controller.view.isDescendant(of: oldView)
        guard affectsOwner else { return false }

        let blocked = active != nil || edgeInteraction != nil ||
            controller.transitionCoordinator != nil ||
            controller.presentedViewController != nil ||
            controller.topViewController?.presentedViewController != nil
        return blocked
    }

    // A superseded stage owns this placeholder. UIKit has never adopted its
    // content, so closing the stage need not wait for navigation settlement.
    func canDiscardStagedInitialPage(in stageIds: Set<UInt64>) -> Bool {
        guard stageIds.contains(navigator), host.isStagedPublicationNode(navigator),
              !closed, !faulted, retirement == nil,
              committed.isEmpty, releasing.isEmpty,
              let tx = active, tx.acceptsBegin(tx.identity),
              tx.before.isEmpty, tx.desired.count == 1,
              let page = tx.desired.first, page.kind == 0,
              stageIds.contains(page.root), ownedRoots.isSubset(of: stageIds),
              let content = host.nativeView(page.root), content.superview == nil,
              edgeInteraction == nil,
              controller.topViewController?.presentedViewController == nil else { return false }
        return (controller.transitionCoordinator == nil && controller.presentedViewController == nil) ||
            hasAncestorSearchPresentation
    }

    private var hasAncestorSearchPresentation: Bool {
        // UIKit also returns an ancestor's presentation and coordinator here.
        guard let owner = controller.parent,
              let editor = controller.presentedViewController as? UISearchController,
              NativelyTabShellView.ownsSearchEditor(editor, in: owner) else { return false }
        guard let transition = controller.transitionCoordinator else { return true }
        let from = transition.viewController(forKey: .from)
        let to = transition.viewController(forKey: .to)
        return (from === owner && to === editor) || (from === editor && to === owner)
    }

    func alignStagedDirection(_ direction: UIUserInterfaceLayoutDirection) {
        let semantic: UISemanticContentAttribute = direction == .rightToLeft
            ? .forceRightToLeft : .forceLeftToRight
        controller.view.semanticContentAttribute = semantic
        for route in routes.values { route.view.semanticContentAttribute = semantic }
    }

    private func setInteractiveBackEnabled(_ enabled: Bool) {
        edgePopGestureRecognizer?.isEnabled = enabled && usesNoChromeEdgeFallback
        controller.interactivePopGestureRecognizer?.isEnabled = enabled && !usesNoChromeEdgeFallback
        if #available(iOS 26.0, *) {
            controller.interactiveContentPopGestureRecognizer?.isEnabled = enabled && !usesNoChromeEdgeFallback
        }
    }

    private func eligiblePagePop() -> (NativelyRouteViewController, NativelyRouteViewController)? {
        guard !closed, !faulted, active == nil,
              !host.isPublicationHeldNode(navigator),
              !host.isStagedPublicationNode(navigator),
              committed.count > 1, committed.last?.kind == 0,
              controller.transitionCoordinator == nil, controller.presentedViewController == nil,
              controller.topViewController?.presentedViewController == nil,
              controller.view.window != nil,
              controller.viewControllers.count == committed.count,
              let from = controller.topViewController as? NativelyRouteViewController,
              let to = controller.viewControllers.dropLast().last as? NativelyRouteViewController,
              from.presentation == committed.last,
              to.presentation == committed[committed.count - 2],
              routes[from.presentation.presentation] === from,
              routes[to.presentation.presentation] === to else { return nil }
        return (from, to)
    }

    private func eligibleEdgePop() -> (NativelyRouteViewController, NativelyRouteViewController)? {
        guard usesNoChromeEdgeFallback else { return nil }
        return eligiblePagePop()
    }

    private func accessibilityPageBack(from route: NativelyRouteViewController) -> Bool {
        guard let (from, _) = eligiblePagePop(), from === route else { return false }
        // VoiceOver Escape is a discrete Back action. UIKit performs its
        // standard non-interactive pop, observed by the existing terminal path.
        guard controller.popViewController(animated: true) === from else {
            fault()
            return false
        }
        return true
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === edgePopGestureRecognizer,
              let (from, _) = eligibleEdgePop(),
              let gesture = gestureRecognizer as? UIPanGestureRecognizer else { return false }
        let width = controller.view.bounds.width
        guard width > 0 else { return false }
        let rtl = from.view.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let translation = gesture.translation(in: controller.view)
        let forward = translation.x * (rtl ? -1 : 1)
        return forward > abs(translation.y)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === edgePopGestureRecognizer,
              let (from, _) = eligibleEdgePop() else { return false }
        let width = controller.view.bounds.width
        guard width > 0 else { return false }
        let x = touch.location(in: controller.view).x
        let edgeWidth = min(32, width / 10)
        let isLeadingEdge = from.view.effectiveUserInterfaceLayoutDirection == .rightToLeft
            ? x >= width - edgeWidth : x <= edgeWidth
        // A vertical scroll view fills routes such as FormScreen. Its pan must
        // not suppress an eligible horizontal back gesture; directional intent
        // is checked in gestureRecognizerShouldBegin. Horizontal scrolling owns
        // content-area pans, while an edge-originated back retains priority.
        var touchedView: UIView? = touch.view
        var belongsToRoute = false
        while let view = touchedView {
            if view === from.view { belongsToRoute = true; break }
            if view is UIControl || view is UITextView { return false }
            if let scroll = view as? UIScrollView {
                let scrollsHorizontally: Bool
                if let nativelyScroll = scroll as? NativelyScrollView {
                    scrollsHorizontally = nativelyScroll.scrollDirection == 1
                } else {
                    scrollsHorizontally = scroll.alwaysBounceHorizontal ||
                        scroll.contentSize.width > scroll.bounds.width + 1
                }
                if !isLeadingEdge && scroll.isScrollEnabled && scrollsHorizontally {
                    return false
                }
            } else if let recognizers = view.gestureRecognizers {
                // A branch root's Back recognizers are disabled. The tab
                // controller's container tap recognizers can coexist with a pan.
                let tabContainer = view.next is UITabBarController
                if recognizers.contains(where: {
                    $0.isEnabled && !(tabContainer && $0 is UITapGestureRecognizer)
                }) { return false }
            }
            touchedView = view.superview
        }
        guard belongsToRoute else { return false }
        // Older UIKit exposes only edge-pop admission. The native content-pop
        // capability is present on the tested newer configurations.
        return isLeadingEdge || (admitsContentAreaBack && x > edgeWidth && x < width - edgeWidth)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === edgePopGestureRecognizer,
              let scroll = otherGestureRecognizer.view as? UIScrollView,
              otherGestureRecognizer === scroll.panGestureRecognizer,
              let from = edgeFrom ?? (eligibleEdgePop()?.0),
              scroll.isDescendant(of: from.view) else { return false }
        // Once the back pan has received this touch, the scroll pan waits for
        // its horizontal-intent decision. Vertical drags fail the back pan and
        // remain native UIScrollView interactions.
        return true
    }

    @objc private func handleEdgePop(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            guard edgeInteraction == nil, let (from, to) = eligibleEdgePop() else { return }
            let width = controller.view.bounds.width
            guard width > 0 else { return }
            edgeFrom = from; edgeTo = to; edgeWidth = width
            edgeDirection = from.view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? -1 : 1
            edgeInputEnded = false
            edgeInteraction = UIPercentDrivenInteractiveTransition()
            edgeTraceProgress = 0
            edgeTraceTicks = 0
            if gestureTraceEnabled {
                edgeTraceLink = CADisplayLink(target: self, selector: #selector(sampleEdgeTrace))
                edgeTraceLink?.add(to: .main, forMode: .common)
            }
            gestureTrace("began translation=\(gesture.translation(in: controller.view).x)")
            edgeAnimator = NativelyInteractivePagePopAnimator(direction: edgeDirection,
                reduceMotion: UIAccessibility.isReduceMotionEnabled,
                pageBackground: host.nativeView(from.presentation.root)?.backgroundColor ??
                    from.view.backgroundColor ?? .systemBackground)
            guard controller.popViewController(animated: true) === from else {
                edgeInteraction = nil; edgeAnimator = nil; edgeFrom = nil; edgeTo = nil
                fault(); return
            }
        case .changed:
            guard let interaction = edgeInteraction, !edgeInputEnded else { return }
            let rawProgress = gesture.translation(in: controller.view).x * edgeDirection / edgeWidth
            let progress = edgeProgress(gesture)
            edgeTraceProgress = progress
            gestureTrace("changed translation=\(gesture.translation(in: controller.view).x) velocity=\(gesture.velocity(in: controller.view).x) progress=\(progress) coordinatorInteractive=\(controller.transitionCoordinator?.isInteractive.description ?? "nil")")
            interaction.update(progress)
            edgeAnimator?.updateOverswipe(rawProgress: rawProgress, width: edgeWidth)
        case .ended, .cancelled, .failed:
            guard let interaction = edgeInteraction, !edgeInputEnded else { return }
            edgeInputEnded = true
            let progress = edgeProgress(gesture)
            let velocity = gesture.velocity(in: controller.view).x * edgeDirection
            // A half-width drag commits; a deliberate fast leading-to-trailing
            // flick can commit earlier. Reverse motion always cancels.
            let finishes = gesture.state == .ended && velocity >= 0 &&
                (progress >= 0.5 || (progress >= 0.1 && velocity >= 700))
            gestureTrace("terminal state=\(gesture.state.rawValue) translation=\(gesture.translation(in: controller.view).x) velocity=\(velocity) progress=\(progress) action=\(finishes ? "finish" : "cancel")")
            if finishes {
                interaction.finish()
            } else {
                if let edgeAnimator {
                    edgeAnimator.settleOverswipe { interaction.cancel() }
                } else {
                    interaction.cancel()
                }
            }
        default: break
        }
    }

    private func edgeProgress(_ gesture: UIPanGestureRecognizer) -> CGFloat {
        guard edgeWidth > 0 else { return 0 }
        return min(1, max(0, gesture.translation(in: controller.view).x * edgeDirection / edgeWidth))
    }

    private func clearEdgeInteraction() {
        gestureTrace("clear interaction inputEnded=\(edgeInputEnded)")
        edgeTraceLink?.invalidate()
        edgeTraceLink = nil
        edgeInteraction = nil; edgeAnimator = nil; edgeFrom = nil; edgeTo = nil
        edgeWidth = 0; edgeInputEnded = false
    }

    // UIKit's visible-bar delegate must not advertise custom animation hooks,
    // even hooks returning nil. Only the ADR-0024 hidden-bar path exposes them.
    private final class NoChromeDelegate: NSObject, UINavigationControllerDelegate {
        private weak var owner: NativelyPageNavigation?

        init(owner: NativelyPageNavigation) {
            self.owner = owner
        }

        func navigationController(_ navigationController: UINavigationController,
                                  willShow viewController: UIViewController, animated: Bool) {
            owner?.navigationController(navigationController, willShow: viewController, animated: animated)
        }

        func navigationController(_ navigationController: UINavigationController,
                                  didShow viewController: UIViewController, animated: Bool) {
            owner?.navigationController(navigationController, didShow: viewController, animated: animated)
        }

        func navigationController(_ navigationController: UINavigationController,
                                  animationControllerFor operation: UINavigationController.Operation,
                                  from fromVC: UIViewController, to toVC: UIViewController) -> UIViewControllerAnimatedTransitioning? {
            guard let owner, operation == .pop, owner.edgeInteraction != nil,
                  fromVC === owner.edgeFrom, toVC === owner.edgeTo else { return nil }
            return owner.edgeAnimator
        }

        func navigationController(_ navigationController: UINavigationController,
                                  interactionControllerFor animationController: UIViewControllerAnimatedTransitioning) -> UIViewControllerInteractiveTransitioning? {
            guard let owner, animationController === owner.edgeAnimator else { return nil }
            return owner.edgeInteraction
        }
    }

    func projectPreparation(_ command: NativelyNavigationCommand,
                            rootAvailable: (UInt64) -> Bool, rootUnowned: (UInt64) -> Bool) throws -> [NativelyNavigationPresentation]? {
        guard !closed, !faulted, command.action == 1,
              command.identity.epoch == epoch, command.identity.navigator == navigator,
              command.identity.transaction % 2 == 1 else { throw NativelyWireError.invalidNavigation }
        if let previous = accepted[command.identity.transaction] {
            guard previous == command else { throw NativelyWireError.invalidNavigation }
            return nil
        }
        // A newly contained controller may inherit an unrelated ancestor's
        // sheet-dismissal coordinator before its first route is prepared.
        // Only an already published stack can own a conflicting transition.
        guard active == nil else {
            throw NativelyWireError.invalidNavigation
        }
        let desired = try command.project(committed: committed, revision: revision, rootAvailable: rootAvailable)
        let prefix = zip(committed, desired).prefix { $0 == $1 }.count
        let incoming = Array(desired.dropFirst(prefix))
        let removed = Array(committed.dropFirst(prefix))
        let configurationOnly = command.edits.isEmpty && !committed.isEmpty && desired == committed
        guard (!incoming.isEmpty || !removed.isEmpty || configurationOnly),
              incoming.allSatisfy({ next in !committed.contains { $0.presentation == next.presentation } }),
              desired.dropLast().allSatisfy({ $0.kind == 0 }),
              (desired.last?.kind ?? 3) <= 2,
              incoming.isEmpty || committed.isEmpty || committed.last?.kind == 0 ||
                  removed.last?.presentation == committed.last?.presentation,
              // The final incoming presentation may be a native overlay whose
              // presenter is the preceding incoming page in this transaction.
              incoming.dropLast().allSatisfy({ $0.kind == 0 }),
              incoming.allSatisfy({ rootUnowned($0.root) }) else { throw NativelyWireError.invalidNavigation }
        if incoming.contains(where: { $0.sheetOptions?.stockDialog != nil }) {
            guard incoming.count == 1, removed.isEmpty, !committed.isEmpty else {
                throw NativelyWireError.invalidNavigation
            }
        }
        if !committed.isEmpty, let transition = controller.transitionCoordinator {
            guard let search = removalSearch(before: committed, desired: desired),
                  search.ownsTransition(transition) else { throw NativelyWireError.invalidNavigation }
        }
        return desired
    }

    private func removalSearch(before: [NativelyNavigationPresentation],
                               desired: [NativelyNavigationPresentation]) -> NativelyAppBarSearch? {
        guard !desired.isEmpty, desired.count < before.count,
              Array(before.prefix(desired.count)) == desired,
              let departing = before.last, let route = routes[departing.presentation] else { return nil }
        if let search = route.navigationItem.searchController?.delegate as? NativelyAppBarSearch,
           search.page === route { return search }
        return host.activeDetachedSearch(in: route)
    }

    func prepare(_ command: NativelyNavigationCommand) throws {
        guard let desired = try projectPreparation(command, rootAvailable: { host.nativeView($0) != nil },
                                                    rootUnowned: { host.nativeView($0)?.superview == nil }) else { return }
        let tx = NativelyNavigationTransaction(identity: command.identity, before: committed, desired: desired)
        active = tx
        accepted[command.identity.transaction] = command
        let retainedCount = zip(committed, desired).prefix { $0 == $1 }.count
        let incoming = Array(desired.dropFirst(retainedCount))
        if let route = incoming.first, let options = route.sheetOptions?.stockDialog {
            stockAlerts[route.presentation] = makeStockAlert(route, options: options)
            return
        }
        preparationPages = []
        preparedPages = []
        shownPages = []
        for (index, presentation) in incoming.enumerated() {
            let route = NativelyRouteViewController(host: host, transaction: tx, presentation: presentation)
            route.pageNavigation = self
            route.waitsForNextPresentation = index < incoming.count - 1
            route.prepared = { [weak self, weak route] in
                guard let self, let route else { return }
                self.preparedPages.insert(route.presentation.presentation)
                self.advancePreparation()
            }
            route.view.semanticContentAttribute = controller.view.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? .forceRightToLeft : .forceLeftToRight
            if route.presentation.kind == 0 {
                route.onAccessibilityEscape = { [weak self, weak route] in
                    guard let self, let route else { return false }
                    return self.accessibilityPageBack(from: route)
                }
            }
            route.emit = { [weak self, weak route] data in
                guard let self else { return }
                self.emit(data)
                if self.initialPageShownBeforeBegin == tx.identity.transaction,
                   tx.phase == 1, let route {
                    self.initialPageShownBeforeBegin = nil
                    self.settlePageShow(route)
                }
            }
            route.failed = { [weak self, weak route] reason in
                self?.rollbackPreparation("presentation \(route?.presentation.presentation ?? 0): \(reason)")
            }
            route.disappeared = { [weak self] in self?.observePreparationRollback() }
            routes[route.presentation.presentation] = route
            preparationPages.append(route)
            if route.presentation.kind == 1 { route.modalPresentationStyle = .fullScreen }
            if let dismissible = presentation.sheetOptions?.dialogDismissible {
                route.modalPresentationStyle = .custom
                route.modalTransitionStyle = .crossDissolve
                route.transitioningDelegate = self
                route.isModalInPresentation = !dismissible
                route.view.accessibilityViewIsModal = true
                route.view.backgroundColor = .secondarySystemBackground
                route.view.layer.cornerCurve = .continuous
                route.view.layer.cornerRadius = 16
                route.view.clipsToBounds = true
                route.onAccessibilityEscape = { [weak self, weak route] in
                    guard dismissible, let self, let route, let panel = route.presentationController,
                          self.active == nil, self.committed.last == presentation else { return false }
                    self.presentationControllerWillDismiss(panel)
                    guard self.active?.before.last == presentation else { return false }
                    route.dismiss(animated: true) { [weak self] in
                        self?.presentationControllerDidDismiss(panel)
                    }
                    return true
                }
            } else if route.presentation.kind == 2 {
                let sheet = UINavigationController(rootViewController: route)
                sheet.setNavigationBarHidden(true, animated: false)
                sheet.modalPresentationStyle = .pageSheet
                presentation.sheetOptions?.apply(to: sheet) { [weak route] maximum in
                    route?.observeSheetMaximum(maximum)
                }
                sheetControllers[presentation.presentation] = sheet
            }
        }
        if let search = removalSearch(before: tx.before, desired: tx.desired),
           search.needsOwnerRemovalDismissal {
            dismissSearchBeforeRemoval(search, transaction: tx)
        }
        if let route = preparationPages.first {
            // Preparation is admitted during a mutation commit. Consume the
            // provisional frame only after that commit and Dart flush unwind.
            let install: (Bool) -> Void = { [weak self, weak route] primeBeforeContainment in
                guard let self, let route, !self.closed, !self.faulted,
                      !self.preparationRollback, self.active === tx,
                      self.pendingPreparation != nil else { return }
                self.pendingPreparation = nil
                let stage: () -> Void = { [weak self, weak route] in
                    guard let self, let route, !self.closed, !self.faulted,
                          !self.preparationRollback, self.active === tx else { return }
                    if !primeBeforeContainment, !self.attachController() {
                        self.fault()
                        return
                    }
                    if route.presentation.kind == 0 {
                        guard route.preparePageChrome(in: self.controller.view),
                              self.active === tx, !self.preparationRollback, !self.faulted else { return }
                        let retained = Array(self.controller.viewControllers.prefix(retainedCount))
                        let isPlainPush = retainedCount == self.committed.count && incoming.count == 1
                        // A plain push always has one incoming page, so this matches both calls.
                        let animated = !self.committed.isEmpty && incoming.count == 1
                        if isPlainPush {
                            self.controller.pushViewController(route, animated: animated)
                        } else {
                            self.controller.setViewControllers(retained + [route], animated: animated)
                        }

                        if primeBeforeContainment {
                            // UIKit delays a first route set on an already contained
                            // empty navigation controller during the outer transition.
                            guard self.attachController() else { self.fault(); return }
                            self.controller.view.layoutIfNeeded()
                        }

                        // UIKit starts an animated push at the navigation controller's next
                        // layout pass. If an interface rotation is handled before that pass,
                        // UIKit starts the push inside the rotation and cancels it, leaving its
                        // bar holding the cancelled item (reproduced without Natively on iOS 27).
                        // This stage runs after synchronous Dart work, which widens that gap.
                        // Let UIKit start its own transition now; a later rotation then finishes
                        // the in-flight push, as UIKit does for any running push.
                        if animated, self.active === tx, !self.preparationRollback, !self.faulted {
                            self.controller.view.layoutIfNeeded()
                        }
                    } else {
                        guard let presenter = self.controller.topViewController,
                              presenter.presentedViewController == nil else { self.fault(); return }
                        let presented = self.presentedController(for: route)
                        #if NATIVELY_SCROLL_DIAGNOSTICS
                        NativelyScrollDiagnostics.shared.record(.presentationWillShow, values: [Double(route.presentation.kind)])
                        #endif
                        presenter.present(presented, animated: true) { [weak self] in
                            presented.presentationController?.delegate = self
                            self?.settleOverlay(tx, outcome: 0)
                        }
                    }
                }
                if tx.before.last?.kind != 0,
                   let old = tx.before.last.flatMap({ self.presentedController(for: $0.presentation) }) {
                    guard self.controller.topViewController?.presentedViewController === old else {
                        self.fault(); return
                    }
                    self.dismissingCommittedOverlayForPreparation = tx.identity.transaction
                    #if NATIVELY_SCROLL_DIAGNOSTICS
                    NativelyScrollDiagnostics.shared.record(.presentationWillDismiss,
                        values: [Double(tx.before.last?.kind ?? 0), 0])
                    #endif
                    old.dismiss(animated: false) { [weak self] in
                        guard let self, self.active === tx else { return }
                        self.dismissingCommittedOverlayForPreparation = nil
                        if self.preparationRollback {
                            self.restorePreparationProjection()
                        } else {
                            stage()
                        }
                    }
                } else {
                    stage()
                }
            }
            pendingPreparation = install
            DispatchQueue.main.async { install(false) }
        }
    }

    private func makeStockAlert(_ route: NativelyNavigationPresentation,
                                options: NativelyStockDialogOptions) -> UIAlertController {
        let alert = UIAlertController(title: options.title, message: options.message, preferredStyle: .alert)
        alert.overrideUserInterfaceStyle = host.nativeView(route.root)?.overrideUserInterfaceStyle ?? .unspecified
        for field in options.input?.fields ?? [] {
            alert.addTextField { editor in
                editor.accessibilityLabel = field.label
                editor.placeholder = field.hint
                editor.isSecureTextEntry = field.secure
                let keyboards: [UIKeyboardType] = [
                    .default, .default, field.signed ? .numbersAndPunctuation : field.decimal ? .decimalPad : .numberPad,
                    .phonePad, .numbersAndPunctuation, .emailAddress, .URL, .asciiCapable,
                    .namePhonePad, .default, .default, .webSearch, .twitter
                ]
                let returns: [UIReturnKeyType] = [
                    .default, .default, .done, .go, .search, .send, .next, .default,
                    .continue, .join, .route, .emergencyCall
                ]
                let caps: [UITextAutocapitalizationType] = [.words, .sentences, .allCharacters, .none]
                editor.keyboardType = keyboards[field.keyboard]
                if field.keyboard == 10 { editor.inputView = UIView() }
                editor.returnKeyType = returns[field.action]
                editor.autocapitalizationType = caps[field.capitalization]
                editor.text = field.value
            }
        }
        for (index, item) in options.actions.enumerated() {
            let style: UIAlertAction.Style = item.style == 1 ? .cancel : item.style == 2 ? .destructive : .default
            let action = UIAlertAction(title: item.label, style: style) { [weak self, weak alert] _ in
                guard let self, let alert else { return }
                var input: Data?
                if options.input?.capture.contains(index) == true {
                    let values = (alert.textFields ?? []).map { $0.text ?? "" }
                    input = try? JSONEncoder().encode(values)
                }
                self.stockAlertSelected(alert, presentation: route.presentation, action: UInt16(index), input: input)
            }
            action.isEnabled = item.enabled
            alert.addAction(action)
            if item.preferred { alert.preferredAction = action }
        }
        return alert
    }

    func updateStockAlert(root: UInt64, update: NativelyAlertUpdate) {
        let presentations = active.map { $0.before + $0.desired } ?? committed
        guard let route = presentations.first(where: { $0.root == root }),
              let alert = stockAlerts[route.presentation] else { return }
        if let title = update.title, alert.title != nil { alert.title = title }
        if let message = update.message, alert.message != nil { alert.message = message }
        for (key, enabled) in update.enabled {
            if let index = Int(key), alert.actions.indices.contains(index) {
                alert.actions[index].isEnabled = enabled
            }
        }
        if let preferred = update.preferred {
            if preferred == -1 { alert.preferredAction = nil }
            else if alert.actions.indices.contains(preferred) { alert.preferredAction = alert.actions[preferred] }
        }
    }

    func updateStockAlertAppearance(root: UInt64, style: UIUserInterfaceStyle) {
        let presentations = active.map { $0.before + $0.desired } ?? committed
        guard let route = presentations.first(where: { $0.root == root }),
              let alert = stockAlerts[route.presentation] else { return }
        alert.overrideUserInterfaceStyle = style
    }

    private func presentStockAlert(_ alert: UIAlertController, transaction tx: NativelyNavigationTransaction) {
        DispatchQueue.main.async { [weak self, weak alert] in
            guard let self, let alert, !self.closed, !self.faulted, self.active === tx else { return }
            guard let presenter = self.controller.topViewController,
                  presenter.viewIfLoaded?.window != nil, presenter.presentedViewController == nil else {
                self.rollbackPreparation("stock alert presenter cannot present")
                return
            }
            presenter.present(alert, animated: true) { [weak self, weak alert] in
                guard let self, let alert, !self.closed, self.active === tx else { return }
                guard presenter.presentedViewController === alert, alert.viewIfLoaded?.window != nil else {
                    self.rollbackPreparation("UIKit did not show the prepared stock alert")
                    return
                }
                do {
                    guard let event = try tx.begin(tx.identity) else { self.fault(); return }
                    self.emit(event)
                    self.settleOverlay(tx, outcome: 0)
                } catch { self.fault() }
            }
        }
    }

    private func stockAlertSelected(_ alert: UIAlertController, presentation: UInt64, action: UInt16, input: Data?) {
        guard !closed, !faulted, retirement == nil, active == nil, committed.last?.presentation == presentation,
              stockAlerts[presentation] === alert, let outgoing = committed.last,
              nextNativeTransaction <= UInt64(Int64.max) - 2 else { return }
        if !isDetached(presentation), let transition = alert.transitionCoordinator {
            transition.animate(alongsideTransition: nil) { [weak self, weak alert] context in
                guard !context.isCancelled, let alert else { return }
                self?.stockAlertSelected(alert, presentation: presentation, action: action, input: input)
            }
            return
        }
        guard isDetached(presentation) else { fault(); return }

        let id = NativelyNavigationIdentity(epoch: epoch, navigator: navigator,
                                            transaction: nextNativeTransaction, revision: revision)
        nextNativeTransaction += 2
        let tx = NativelyNavigationTransaction(identity: id, before: committed, desired: Array(committed.dropLast()))
        active = tx
        do {
            emit(try NativelyNavigationEvents.start(id, lifetime: outgoing.lifetime, presentation: presentation))
            guard tx.requestBegin(id), let event = try tx.begin(id) else { fault(); return }
            emit(event)
            settleOverlay(tx, outcome: 0, stockResult: .init(presentation: presentation, action: action, input: input))
        } catch { fault() }
    }

    private func advancePreparation() {
        guard !closed, !faulted, let tx = active, tx.phase == 0,
              preparationPages.count > 1 else { return }
        for index in 0..<(preparationPages.count - 1) {
            let route = preparationPages[index]
            guard preparedPages.contains(route.presentation.presentation),
                  shownPages.contains(route.presentation.presentation) else { return }
            let next = preparationPages[index + 1]
            if controller.viewControllers.contains(where: { $0 === next }) { continue }
            guard controller.topViewController === route else { return }
            if next.presentation.kind == 0 {
                guard next.preparePageChrome(in: controller.view),
                      active === tx, !preparationRollback, !faulted else { return }
                controller.pushViewController(next, animated: index == preparationPages.count - 2)
            } else {
                guard route.presentedViewController == nil,
                      next.presentation.presenter == route.presentation.presentation else { fault(); return }
                let presented = presentedController(for: next)
                #if NATIVELY_SCROLL_DIAGNOSTICS
                NativelyScrollDiagnostics.shared.record(.presentationWillShow, values: [Double(next.presentation.kind)])
                #endif
                route.present(presented, animated: true) { [weak self] in
                    presented.presentationController?.delegate = self
                    self?.settleOverlay(tx, outcome: 0)
                }
            }
            return
        }
    }

    func acceptsControl(_ command: NativelyNavigationCommand, readyInBatch: Set<UInt64> = []) -> Bool {
        guard !closed, command.identity.epoch == epoch, command.identity.navigator == navigator else { return false }
        if command.action == 5 { return true }
        if command.action == 6 {
            if let retirement { return retirement == command }
            return !faulted && active == nil && releasing.isEmpty && command.identity.transaction > 0 &&
                command.identity.transaction % 2 == 1 && command.identity.revision == revision &&
                accepted[command.identity.transaction] == nil
        }
        if retirement != nil { return false }
        guard !faulted else { return false }
        if command.action == 4 {
            if let previous = completed[command.identity.transaction] { return previous == command }
            guard let exits = acknowledging(command)?.acknowledge(command) else { return false }
            return exits.allSatisfy { isDetached($0) }
        }
        guard let tx = active, tx.identity == command.identity else { return false }
        switch command.action {
        case 2:
            guard let route = routes[command.presentation] else { return false }
            if let refusal = route.readinessRefusal(command.identity, generation: command.generation) {
                host.emitDiagnostic("Natively navigation: content readiness refused for navigator \(navigator) " +
                    "transaction \(command.identity.transaction) presentation \(command.presentation): \(refusal).",
                    nodeId: navigator)
                return false
            }
            return true
        case 3:
            return !host.isStagedPublicationNode(navigator) &&
                tx.acceptsBegin(command.identity) && tx.desired.filter { next in !tx.before.contains { $0.presentation == next.presentation } }
                .allSatisfy { item in
                    stockAlerts[item.presentation] != nil ||
                        routes[item.presentation]?.canBegin(readyInBatch: readyInBatch.contains(item.presentation)) == true
                }
        default: return false
        }
    }

    /// The transaction an acknowledgement names: a settled one awaiting release,
    /// or the active one (a rolled-back preparation keeps the slot until release).
    private func acknowledging(_ command: NativelyNavigationCommand) -> NativelyNavigationTransaction? {
        if let tx = releasing[command.identity.transaction], tx.identity == command.identity { return tx }
        if let tx = active, tx.identity == command.identity { return tx }
        return nil
    }

    /// Settlement ends this transaction's ownership of the slot (ADR-0023,
    /// 2026-11-17). Its committed stack is final; only release remains, so the
    /// next Back UIKit accepts, or the next Dart transaction, may start now.
    private func releaseSlot(_ tx: NativelyNavigationTransaction) {
        releasing[tx.identity.transaction] = tx
        guard active === tx else { return }
        active = nil
        preparationPages = []
        preparedPages = []
        shownPages = []
        setInteractiveBackEnabled(committed.count > 1 && committed.last?.kind == 0)
    }

    func rootForPresentation(_ presentation: UInt64) -> UInt64? {
        active?.desired.first { $0.presentation == presentation }?.root
    }

    func matchesStagedRequirement(
        _ requirement: NativelyPublicationRequirement,
        host: NativelyIosHost,
        requireReadyContent: Bool = true
    ) -> Bool {
        guard let route = routes[requirement.presentationId],
              route.presentation.root == requirement.contentRootId,
              route.currentMetricsGeneration == requirement.metricsGeneration else { return false }
        if !requireReadyContent { return true }
        guard let content = host.nativeView(requirement.contentRootId),
              content.superview === route.view,
              route.view.window === host.presentationController?.view.window else { return false }
        return true
    }

    func stagedDrawableTraits(
        _ requirement: NativelyPublicationRequirement,
        host: NativelyIosHost
    ) -> UITraitCollection? {
        guard host.isStagedPublicationNode(navigator),
              let container,
              let route = routes[requirement.presentationId],
              controller.parent != nil,
              controller.view.superview === container,
              controller.view.window === container.window,
              controller.viewControllers.contains(where: { $0 === route }),
              route.parent === controller,
              route.view.isDescendant(of: controller.view),
              route.view.window === container.window,
              route.isStagedContentDrawable(requirement.metricsGeneration),
              matchesStagedRequirement(requirement, host: host),
              let content = host.nativeView(requirement.contentRootId),
              content.bounds.width > 0, content.bounds.height > 0,
              !route.view.layer.needsLayout(), !content.layer.needsLayout() else {
            return nil
        }
        return route.traitCollection
    }

    func releasableRoots(_ command: NativelyNavigationCommand) -> Set<UInt64>? {
        guard acceptsControl(command), command.action == 4 else { return nil }
        if completed[command.identity.transaction] != nil { return [] }
        guard let tx = acknowledging(command), let exits = tx.acknowledge(command) else { return nil }
        return Set((tx.before + tx.desired).filter { exits.contains($0.presentation) }.map(\.root)).subtracting(committed.map(\.root))
    }

    func control(_ command: NativelyNavigationCommand) throws -> Bool {
        guard acceptsControl(command) else { return false }
        if command.action == 5 {
            if faulted { emit(try NativelyNavigationEvents.fault(command.identity, error: NativelyWireError.navigationFailed.rawValue)) }
            else {
                let transaction = active?.identity == command.identity ? active :
                    releasing[command.identity.transaction]?.identity == command.identity
                        ? releasing[command.identity.transaction] :
                    completed[command.identity.transaction]?.identity == command.identity
                        ? completedTransactions[command.identity.transaction] : nil
                emit(try NativelyNavigationEvents.status(command.identity, phase:
                    retirement?.identity == command.identity ? 5 : transaction?.phase ?? 4))
                if let evidence = transaction?.terminalEvidence { emit(evidence) }
                if let evidence = transaction?.releaseEvidence { emit(evidence) }
            }
            return true
        }
        if command.action == 6 { return retire(command) }
        if command.action == 4 {
            if completed[command.identity.transaction] != nil { return true }
            guard let tx = acknowledging(command), let exits = tx.acknowledge(command),
                  let event = try tx.released(command, actualReleased: exits) else { return false }
            exits.forEach {
                routes.removeValue(forKey: $0)?.close()
                sheetControllers.removeValue(forKey: $0)
                stockAlerts.removeValue(forKey: $0)
            }
            completed[command.identity.transaction] = command
            completedTransactions[command.identity.transaction] = tx
            releasing.removeValue(forKey: command.identity.transaction)
            if active === tx {
                // A rolled-back preparation held the slot until its release.
                active = nil
                preparationPages = []
                preparedPages = []
                shownPages = []
                preparationRollback = false
                setInteractiveBackEnabled(committed.count > 1 && committed.last?.kind == 0)
            }
            emit(event)
            return true
        }
        guard let tx = active else { return false }
        switch command.action {
        case 2: return routes[command.presentation]?.contentReady(command.identity, generation: command.generation) == true
        case 3:
            if tx.before.isEmpty,
               let route = routes[tx.desired.last?.presentation ?? 0],
               route.presentation.kind == 0,
               route.appearedDuringPublicationStaging,
               !route.confirmPublishedContentLayout() {
                return false
            }
            guard tx.requestBegin(command.identity) else { return false }
            if let next = tx.desired.last, !tx.before.contains(next),
               let alert = stockAlerts[next.presentation] {
                presentStockAlert(alert, transaction: tx)
                return true
            }
            if tx.before == tx.desired {
                guard let began = try tx.begin(command.identity) else { return false }
                let settled = try tx.settle(outcome: 0, actual: committed)
                revision = command.identity.revision + 1
                releaseSlot(tx)
                emit(began)
                emit(settled)
                return true
            }
            if tx.before.isEmpty,
               initialPageShownBeforeBegin == tx.identity.transaction,
               let route = routes[tx.desired.last?.presentation ?? 0],
               route.presentation.kind == 0 {
                if let event = try tx.begin(command.identity) {
                    initialPageShownBeforeBegin = nil
                    emit(event)
                    settlePageShow(route)
                }
                return true
            }
            let hasIncoming = tx.desired.contains { desired in
                !tx.before.contains { $0.presentation == desired.presentation }
            }
            if !hasIncoming && tx.desired.count < tx.before.count {
                if let search = removalSearch(before: tx.before, desired: tx.desired),
                   search.needsOwnerRemovalDismissal {
                    dismissSearchBeforeRemoval(search, transaction: tx)
                } else {
                    beginRemoval(tx)
                }
            }
            return true
        default: return false
        }
    }

    private func dismissSearchBeforeRemoval(_ search: NativelyAppBarSearch,
                                            transaction tx: NativelyNavigationTransaction) {
        // Both PREPARE and BEGIN may discover owned search presentation. Leave
        // the mutation commit before asking UIKit to relinquish it, and reuse
        // the completion already owned by this transaction when one is pending.
        DispatchQueue.main.async { [weak self, weak search] in
            guard let self, !self.closed, !self.faulted, !self.preparationRollback,
                  self.active === tx, tx.phase == 0 else { return }
            guard let search,
                  self.removalSearch(before: tx.before, desired: tx.desired) === search else {
                self.rollbackPreparation("search owner changed before its removal dismissal"); return
            }
            guard !search.hasPendingOwnerRemovalDismissal else { return }

            search.dismissBeforeOwnerRemoval { [weak self, weak search] succeeded in
                guard let self, !self.closed, !self.faulted, self.active === tx, tx.phase == 0 else { return }
                guard succeeded, let search,
                      self.removalSearch(before: tx.before, desired: tx.desired) === search else {
                    self.rollbackPreparation(succeeded
                        ? "search owner changed during its removal dismissal"
                        : "search dismissal before route removal did not complete"); return
                }
                if tx.hasRequestedBegin { self.beginRemoval(tx) }
            }
        }
    }

    private func beginRemoval(_ tx: NativelyNavigationTransaction) {
        guard !closed, !faulted, active === tx, tx.phase == 0, tx.hasRequestedBegin else { return }
        guard controller.transitionCoordinator == nil,
              removalSearch(before: tx.before, desired: tx.desired)?.needsOwnerRemovalDismissal != true else {
            rollbackPreparation(controller.transitionCoordinator != nil
                ? "removal begin found a UIKit transition in progress"
                : "removal begin found search still presented"); return
        }
        do {
            guard let event = try tx.begin(tx.identity) else { fault(); return }
            emit(event)
            if tx.before.last?.kind == 0 {
                guard let destination = tx.desired.last.flatMap({ routes[$0.presentation] }) else { fault(); return }
                controller.popToViewController(destination, animated: true)
            } else {
                guard let departing = tx.before.last.flatMap({ presentedController(for: $0.presentation) }) else { fault(); return }
                #if NATIVELY_SCROLL_DIAGNOSTICS
                NativelyScrollDiagnostics.shared.record(.presentationWillDismiss,
                    values: [Double(tx.before.last?.kind ?? 0), 0])
                #endif
                departing.dismiss(animated: true) { [weak self] in
                    guard let self, !self.closed, self.active === tx, tx.phase == 1 else { return }
                    self.settleOverlay(tx, outcome: 0)
                }
            }
        } catch { fault() }
    }

    private func retire(_ command: NativelyNavigationCommand) -> Bool {
        guard retirement == nil || retirement == command else { return false }
        if retirement != nil { return true }
        retirement = command
        gestureTrace("retire navigator=\(navigator) owners=\(host.pageNavigators.keys.sorted()) active=\(active != nil)")
        let released = committed.map(\.presentation).sorted()
        let finish: () -> Void = { [weak self] in
            guard let self, !self.closed, self.retirement == command,
                  self.active == nil, self.controller.topViewController?.presentedViewController == nil else { return }
            self.close()
            self.host.rememberNavigatorRetirement(command, released: released)
            self.host.emitNavigatorReleased(command.identity, released: released)
        }
        if let overlay = controller.topViewController?.presentedViewController {
            overlay.dismiss(animated: true, completion: finish)
        } else {
            finish()
        }
        return true
    }

    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.pageWillShow, values: [
            Double(navigationController.viewControllers.count), animated ? 1 : 0,
            navigationController.transitionCoordinator?.isInteractive == true ? 1 : 0,
        ])
        #endif
        if let route = viewController as? NativelyRouteViewController {
            applyChrome(for: route, animated: animated)
        }
        guard !closed, !faulted, active == nil, committed.count > 1,
              committed.last?.kind == 0 else { return }
        let actual = navigationController.viewControllers.compactMap { ($0 as? NativelyRouteViewController)?.presentation }
        // UIKit also calls willShow when an unchanged contained navigation
        // controller reappears after a sibling presentation is removed.
        // Only a stack that lost its top route represents an accepted Back.
        if actual == committed { return }
        guard actual == Array(committed.dropLast()), nextNativeTransaction <= UInt64(Int64.max) - 2 else { fault(); return }
        let id = NativelyNavigationIdentity(epoch: epoch, navigator: navigator, transaction: nextNativeTransaction, revision: revision)
        nextNativeTransaction += 2
        let tx = NativelyNavigationTransaction(identity: id, before: committed, desired: actual)
        active = tx
        gestureTrace("acceptedBack navigator=\(navigator) transaction=\(id.transaction) owners=\(host.pageNavigators.keys.sorted())")
        do {
            emit(try NativelyNavigationEvents.start(id, lifetime: committed.last!.lifetime, presentation: committed.last!.presentation))
            guard tx.requestBegin(id), let event = try tx.begin(id) else { fault(); return }
            emit(event)
        } catch { fault() }
    }

    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.pageDidShow, values: [
            Double(navigationController.viewControllers.count), animated ? 1 : 0,
        ])
        #endif
        if let route = viewController as? NativelyRouteViewController {
            applyChrome(for: route, animated: false)
            // A retained page can move back into the window without laying
            // out again. Recheck its overlap after UIKit finishes the move.
            route.refreshEnvironment()
        }
        if preparationRollback { observePreparationRollback(); return }
        if let tx = active, tx.phase == 0,
           let route = viewController as? NativelyRouteViewController,
           preparationPages.contains(where: { $0 === route }) {
            shownPages.insert(route.presentation.presentation)
            advancePreparation()
        }
        if let tx = active, tx.phase == 0, tx.before.isEmpty,
           tx.desired.last?.kind == 0,
           (viewController as? NativelyRouteViewController)?.presentation == tx.desired.last {
            // UIKit may finish the initial nonanimated push before
            // viewIsAppearing completes the route metrics/content handshake.
            initialPageShownBeforeBegin = tx.identity.transaction
            return
        }
        settlePageShow(viewController)
    }

    private func settlePageShow(_ viewController: UIViewController) {
        guard !closed, !faulted, let tx = active, tx.phase == 1,
              tx.desired.last?.kind == 0 else { return }
        let replacingOverlay = tx.identity.transaction % 2 == 1 &&
            tx.before.last?.kind != 0 &&
            tx.desired.contains { desired in
                !tx.before.contains { $0.presentation == desired.presentation }
            }
        guard tx.before.isEmpty || tx.before.last?.kind == 0 || replacingOverlay else { return }
        let actual = controller.viewControllers.compactMap { ($0 as? NativelyRouteViewController)?.presentation }
        // UIKit's lookup may return an ancestor's presentation, including a
        // retiring sibling's sheet. Only this owner's overlay blocks its page
        // settlement. Controller identity keeps the check scoped to its routes.
        let presented = controller.topViewController?.presentedViewController
        guard !routes.values.contains(where: { presentedController(for: $0) === presented }) else { fault(); return }
        let outcome: UInt8 = actual == tx.desired ? 0 : 1
        gestureTrace("didShow navigator=\(navigator) transaction=\(tx.identity.transaction) outcome=\(outcome) inputEnded=\(edgeInputEnded) retiring=\(retirement != nil) owners=\(host.pageNavigators.keys.sorted()) coordinatorInteractive=\(controller.transitionCoordinator?.isInteractive.description ?? "nil")")
        do {
            let event = try tx.settle(outcome: outcome, actual: actual)
            #if NATIVELY_SCROLL_DIAGNOSTICS
            NativelyScrollDiagnostics.shared.record(.navigationSettled, values: [
                Double(outcome), Double(tx.before.count), Double(actual.count), 0,
            ])
            #endif
            committed = actual
            revision = tx.identity.revision + (outcome == 0 ? 1 : 0)
            // UIKit's accepted transition has ended and the stack is final: the
            // next Back UIKit accepts is reported now (ADR-0023, 2026-11-17).
            clearEdgeInteraction()
            releaseSlot(tx)
            emit(event)
        } catch { fault() }
    }

    func presentationController(forPresented presented: UIViewController,
                                presenting: UIViewController?,
                                source: UIViewController) -> UIPresentationController? {
        guard let route = presented as? NativelyRouteViewController,
              route.presentation.sheetOptions?.dialogDismissible != nil else { return nil }
        let panel = NativelyDialogPresentation(presentedViewController: route, presenting: presenting)
        panel.host = host
        return panel
    }

    func presentationControllerWillDismiss(_ presentationController: UIPresentationController) {
        guard !closed, !faulted, retirement == nil, active == nil, committed.count > 1,
              let outgoing = committed.last, outgoing.kind != 0,
              presentationController.presentedViewController === presentedController(for: outgoing.presentation),
              nextNativeTransaction <= UInt64(Int64.max) - 2 else { return }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.presentationWillDismiss, values: [Double(outgoing.kind), 1])
        #endif
        let id = NativelyNavigationIdentity(epoch: epoch, navigator: navigator,
                                            transaction: nextNativeTransaction, revision: revision)
        nextNativeTransaction += 2
        let tx = NativelyNavigationTransaction(identity: id, before: committed,
                                               desired: Array(committed.dropLast()))
        active = tx
        do {
            emit(try NativelyNavigationEvents.start(id, lifetime: outgoing.lifetime, presentation: outgoing.presentation))
            guard tx.requestBegin(id), let event = try tx.begin(id) else { fault(); return }
            emit(event)
        } catch { fault(); return }
        presentationController.presentedViewController.transitionCoordinator?.animate(alongsideTransition: nil) { [weak self] context in
            if context.isCancelled { self?.settleOverlay(tx, outcome: 1) }
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard let tx = active, tx.identity.transaction % 2 == 0,
              let outgoing = tx.before.last,
              presentationController.presentedViewController === presentedController(for: outgoing.presentation) else { return }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.presentationDidDismiss, values: [Double(outgoing.kind)])
        #endif
        settleOverlay(tx, outcome: 0)
    }

    private func settleOverlay(_ tx: NativelyNavigationTransaction, outcome: UInt8,
                               stockResult: NativelyStockDialogResult? = nil) {
        guard !closed, !faulted, active === tx, tx.phase == 1,
              let overlay = (outcome == 0 ? tx.desired : tx.before).last else { return }
        let actual = outcome == 0 ? tx.desired : tx.before
        let presented = controller.topViewController?.presentedViewController
        let overlayIsVisible = presented === presentedController(for: overlay.presentation)
        guard overlay.kind == 0 ? presented == nil : overlayIsVisible else { fault(); return }
        do {
            let event = try tx.settle(outcome: outcome, actual: actual, stockResult: stockResult)
            #if NATIVELY_SCROLL_DIAGNOSTICS
            NativelyScrollDiagnostics.shared.record(.navigationSettled, values: [
                Double(outcome), Double(tx.before.count), Double(actual.count), 1,
            ])
            #endif
            committed = actual
            revision = tx.identity.revision + (outcome == 0 ? 1 : 0)
            releaseSlot(tx)
            emit(event)
        } catch { fault() }
    }

    private func rollbackPreparation(_ reason: String) {
        guard !closed, !faulted, let tx = active, tx.phase == 0,
              tx.identity.transaction % 2 == 1 else { fault(); return }
        guard !preparationRollback else { return }
        preparationRollback = true
        // The first cause is the actionable one; restoration that follows is
        // reported by the settlement itself.
        host.emitDiagnostic("Natively navigation: preparation failed for navigator \(navigator) " +
            "transaction \(tx.identity.transaction) at revision \(tx.identity.revision): \(reason). " +
            "Restoring the previous navigation state.", nodeId: navigator)
        preparationPages = []
        preparedPages = []
        shownPages = []
        if dismissingCommittedOverlayForPreparation == tx.identity.transaction { return }
        restorePreparationProjection()
    }

    private func restorePreparationProjection() {
        guard preparationRollback, let tx = active, tx.phase == 0 else { return }
        let previous = tx.before.compactMap { routes[$0.presentation] }
        guard previous.count == tx.before.count else { fault(); return }
        let previousPages = previous.filter { $0.presentation.kind == 0 }
        let previousOverlay = previous.last.flatMap { $0.presentation.kind == 0 ? nil : presentedController(for: $0) }
        if let presented = controller.topViewController?.presentedViewController,
           presented !== previousOverlay {
            // Child disappearance precedes UIKit's presentation completion.
            // Observe the restored projection only after that boundary.
            restoringPreparation = true
            presented.dismiss(animated: false) { [weak self] in
                self?.restoringPreparation = false
                self?.restorePreparationProjection()
            }
            return
        }
        // No accepted native gesture is in flight: this is an incoming Dart
        // preparation that failed before begin. UIKit restores its own stack.
        restoringPreparation = true
        controller.setViewControllers(previousPages, animated: false)
        restoringPreparation = false
        if let previousOverlay {
            guard let presenter = controller.topViewController else { fault(); return }
            if presenter.presentedViewController === previousOverlay {
                observePreparationRollback()
            } else {
                guard presenter.presentedViewController == nil else { fault(); return }
                restoringPreparation = true
                presenter.present(previousOverlay, animated: false) { [weak self] in
                    previousOverlay.presentationController?.delegate = self
                    self?.restoringPreparation = false
                    self?.observePreparationRollback()
                }
            }
            return
        }
        // An empty UINavigationController may retain its last visible view even
        // after its stack becomes empty. The host owns this outer container;
        // detach it when restoring the pre-initial empty presentation.
        if previousPages.isEmpty { controller.view.removeFromSuperview() }
        observePreparationRollback()
        DispatchQueue.main.async { [weak self] in self?.observePreparationRollback() }
    }

    private func observePreparationRollback() {
        guard preparationRollback, !restoringPreparation, !closed, !faulted, let tx = active, tx.phase == 0 else { return }
        var actual = controller.viewControllers.compactMap { ($0 as? NativelyRouteViewController)?.presentation }
        if let presented = controller.topViewController?.presentedViewController,
           let route = routes.values.first(where: { presentedController(for: $0) === presented }) {
            actual.append(route.presentation)
        }
        guard actual == tx.before else {
            // UIKit can defer setViewControllers until its current push ends.
            // Disappearance/didShow will observe that restoration; an interim
            // stack is not evidence that the requested rollback failed.
            if controller.transitionCoordinator != nil { return }
            fault()
            return
        }
        let retained = Set(tx.before.map(\.presentation))
        let exits = tx.desired.filter { !retained.contains($0.presentation) }
        guard exits.allSatisfy({ isDetached($0.presentation) }) else { return }
        do {
            let event = try tx.settle(outcome: 2, actual: actual, error: NativelyWireError.navigationFailed.rawValue)
            setInteractiveBackEnabled(false)
            emit(event)
        } catch { fault() }
    }

    private func fault() {
        guard !closed, !faulted else { return }
        faulted = true
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.navigationFault)
        #endif
        setInteractiveBackEnabled(false)
        if edgeInteraction != nil && !edgeInputEnded { edgeInteraction?.cancel() }
        if let id = active?.identity, let event = try? NativelyNavigationEvents.fault(id, error: NativelyWireError.navigationFailed.rawValue) { emit(event) }
    }

    private func emit(_ data: Data) {
        guard !closed else { return }
        "navigation".withCString { name in data.withUnsafeBytes { bytes in
            host.eventDispatcher?(navigator, name, bytes.bindMemory(to: UInt8.self).baseAddress, UInt64(bytes.count))
        } }
    }

    func close() {
        guard !closed else { return }
        closed = true
        pendingPreparation = nil
        initialPageShownBeforeBegin = nil
        preparationPages = []
        preparedPages = []
        shownPages = []
        edgePopGestureRecognizer?.isEnabled = false
        if let gesture = edgePopGestureRecognizer { controller.view.removeGestureRecognizer(gesture) }
        edgePopGestureRecognizer = nil
        if edgeInteraction != nil && !edgeInputEnded { edgeInteraction?.cancel() }
        clearEdgeInteraction()
        controller.delegate = nil
        controller.topViewController?.presentedViewController?.dismiss(animated: false)
        routes.values.forEach { $0.close() }
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
        routes.removeAll(); sheetControllers.removeAll(); stockAlerts.removeAll(); active = nil; releasing.removeAll()
        completedTransactions.removeAll()
        host.pageNavigators.removeValue(forKey: navigator)
    }
}

/// The visual definition is native and exists only for the interactive-pop fallback.
/// UIKit still supplies the transition context, timing execution and lifecycle.
private final class NativelyInteractivePagePopAnimator: NSObject, UIViewControllerAnimatedTransitioning {
    private let direction: CGFloat
    private let reduceMotion: Bool
    private let pageBackground: UIColor
    private let usesModernPageTreatment: Bool
    private weak var outgoingView: UIView?
    private weak var shadowView: UIView?
    private weak var overswipeBacking: UIView?
    private var outgoingCenter: CGPoint = .zero
    private var shadowCenter: CGPoint = .zero
    private var overswipeOffset: CGFloat = 0

    init(direction: CGFloat, reduceMotion: Bool, pageBackground: UIColor) {
        self.direction = direction
        self.reduceMotion = reduceMotion
        self.pageBackground = pageBackground
        // UIKit's held page edge is square on the observed iOS 18 runtime and
        // continuously rounded on the observed iOS 26 runtime. This selects
        // appearance only; gesture admission remains based on navigation state.
        if #available(iOS 26.0, *) {
            usesModernPageTreatment = true
        } else {
            usesModernPageTreatment = false
        }
    }

    private var normalShadowOpacity: Float { usesModernPageTreatment ? 0.04 : 0 }

    func updateOverswipe(rawProgress: CGFloat, width: CGFloat) {
        guard usesModernPageTreatment else { return }
        guard let outgoingView, let shadowView, let overswipeBacking else { return }
        let reversedDistance = max(0, -rawProgress * width)
        // Let a held reverse drag travel farther while retaining resistance.
        // The earlier narrow limit visibly stopped well short of UIKit's
        // observed reverse stretch in the Settings recording.
        let limit = width * 0.5
        let weightedDistance = reversedDistance * 0.55
        let offset = reversedDistance > 0
            ? limit * weightedDistance / (weightedDistance + limit) : 0
        overswipeOffset = offset
        outgoingView.center = CGPoint(x: outgoingCenter.x - direction * offset, y: outgoingCenter.y)
        shadowView.center = CGPoint(x: shadowCenter.x - direction * offset, y: shadowCenter.y)
        // The reversed page edge is exposed against the outgoing route's own
        // background, which can be white. Strengthen only that exposed edge;
        // normal back motion retains the lighter leading-edge treatment.
        let reverseExtent = min(1, offset / 24)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shadowView.layer.shadowOpacity = usesModernPageTreatment
            ? Float(0.04 + 0.08 * reverseExtent) : 0
        shadowView.layer.shadowOffset = usesModernPageTreatment
            ? CGSize(width: direction * 8 * reverseExtent, height: 0) : .zero
        CATransaction.commit()
        // Continue the outgoing route's surface into the exposed trailing area.
        // The previous route has no content in this reverse direction.
        overswipeBacking.isHidden = offset == 0
    }

    func settleOverswipe(completion: @escaping () -> Void) {
        guard overswipeOffset > 0, let outgoingView, let shadowView,
              let overswipeBacking else { completion(); return }
        UIView.animate(withDuration: 0.18, delay: 0,
                       options: [.curveEaseOut, .allowUserInteraction]) {
            outgoingView.center = self.outgoingCenter
            shadowView.center = self.shadowCenter
            shadowView.layer.shadowOpacity = self.normalShadowOpacity
            shadowView.layer.shadowOffset = .zero
        } completion: { _ in
            self.overswipeOffset = 0
            overswipeBacking.isHidden = true
            completion()
        }
    }

    func transitionDuration(using transitionContext: UIViewControllerContextTransitioning?) -> TimeInterval { 0.35 }

    func animateTransition(using context: UIViewControllerContextTransitioning) {
        guard let from = context.view(forKey: .from), let to = context.view(forKey: .to),
              let destination = context.viewController(forKey: .to) else {
            context.completeTransition(false); return
        }
        let container = context.containerView
        let fromTransform = from.transform
        let toTransform = to.transform
        let fromAlpha = from.alpha
        let toAlpha = to.alpha
        let fromCornerRadius = from.layer.cornerRadius
        let fromCornerCurve = from.layer.cornerCurve
        let fromMasksToBounds = from.layer.masksToBounds
        to.frame = context.finalFrame(for: destination)
        container.insertSubview(to, belowSubview: from)
        let backing = UIView(frame: container.bounds)
        backing.backgroundColor = pageBackground
        backing.isUserInteractionEnabled = false
        backing.isAccessibilityElement = false
        backing.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backing.isHidden = true
        container.insertSubview(backing, belowSubview: from)
        outgoingView = from
        outgoingCenter = from.center
        overswipeBacking = backing
        // Keep the clipped page corners and its shadow on separate sibling
        // layers. A shadow on `from` would be clipped by masksToBounds.
        let shadow = UIView(frame: from.frame)
        shadow.isUserInteractionEnabled = false
        shadow.isAccessibilityElement = false
        shadow.layer.backgroundColor = UIColor.white.cgColor
        let pageCornerRadius: CGFloat = usesModernPageTreatment ? 66 : 0
        shadow.layer.cornerRadius = pageCornerRadius
        if usesModernPageTreatment { shadow.layer.cornerCurve = .continuous }
        shadow.layer.shadowColor = UIColor.black.cgColor
        shadow.layer.shadowOpacity = normalShadowOpacity
        shadow.layer.shadowRadius = 18
        shadow.layer.shadowOffset = .zero
        container.insertSubview(shadow, belowSubview: from)
        shadowView = shadow
        shadowCenter = shadow.center
        let width = container.bounds.width
        from.layer.cornerRadius = pageCornerRadius
        if usesModernPageTreatment { from.layer.cornerCurve = .continuous }
        from.layer.masksToBounds = true
        let shade = UIView(frame: to.bounds)
        shade.isUserInteractionEnabled = false
        shade.isAccessibilityElement = false
        shade.backgroundColor = UIColor.black.withAlphaComponent(
            usesModernPageTreatment ? 0.10 : 0.08)
        shade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        to.addSubview(shade)
        if reduceMotion {
            to.alpha = 0.65
        } else {
            to.transform = toTransform.translatedBy(x: -direction * width * 0.25, y: 0)
        }
        // UIKit's percent-driven controller scrubs this animator. A nonlinear
        // timing curve makes the page position diverge from finger progress.
        UIView.animate(withDuration: transitionDuration(using: context), delay: 0,
                       options: [.curveLinear, .allowUserInteraction]) {
            from.transform = fromTransform.translatedBy(x: self.direction * width, y: 0)
            shadow.transform = from.transform
            to.transform = toTransform
            to.alpha = toAlpha
            shade.alpha = 0
        } completion: { _ in
            let completed = !context.transitionWasCancelled
            // Let UIKit settle/remove the interactive context before restoring
            // route-owned view state. Resetting a completed outgoing view while
            // it is still visible produces a terminal flash or late fade.
            context.completeTransition(completed)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            from.transform = fromTransform
            shadow.removeFromSuperview()
            backing.removeFromSuperview()
            from.alpha = fromAlpha
            from.layer.cornerRadius = fromCornerRadius
            from.layer.cornerCurve = fromCornerCurve
            from.layer.masksToBounds = fromMasksToBounds
            to.transform = toTransform
            to.alpha = toAlpha
            shade.removeFromSuperview()
            CATransaction.commit()
        }
    }
}

private final class NativelyDialogPresentation: UIPresentationController {
    weak var host: NativelyIosHost?

    private let backdrop = UIControl()

    override var shouldRemovePresentersView: Bool { false }

    private var available: CGRect {
        guard let containerView else { return .zero }
        var area = containerView.safeAreaLayoutGuide.layoutFrame
            .intersection(containerView.layoutMarginsGuide.layoutFrame)
        // The transition container can keep a parked keyboard guide after rotation.
        // Use the same observed docked inset as the route environment.
        let inset = CGFloat(host?.sampleEnvironment(in: containerView).viewInsetsBottom ?? 0)
        let bottom = min(area.maxY, containerView.bounds.maxY - inset)
        area.size.height = max(0, bottom - area.minY)
        return area
    }

    var layoutOffer: CGSize? {
        let region = available
        return region.isEmpty ? nil : region.size
    }

    override var frameOfPresentedViewInContainerView: CGRect {
        let area = available
        guard !area.isEmpty else { return .zero }
        let desired = presentedViewController.preferredContentSize
        let width = desired.width > 0 ? min(area.width, desired.width) : area.width
        let height = desired.height > 0 ? min(area.height, desired.height) : area.height
        return CGRect(x: area.midX - width / 2, y: area.midY - height / 2,
                      width: width, height: height)
    }

    override func presentationTransitionWillBegin() {
        guard let containerView else { return }
        backdrop.frame = containerView.bounds
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.32)
        backdrop.accessibilityElementsHidden = true
        backdrop.addAction(UIAction { [weak self] _ in
            _ = (self?.presentedViewController as? NativelyRouteViewController)?.onAccessibilityEscape?()
        }, for: .touchUpInside)
        if let presentedView, presentedView.superview === containerView {
            containerView.insertSubview(backdrop, belowSubview: presentedView)
        } else {
            containerView.addSubview(backdrop)
        }
        backdrop.alpha = 0
        animateBackdrop(to: 1)
    }

    override func presentationTransitionDidEnd(_ completed: Bool) {
        if !completed { backdrop.removeFromSuperview() }
    }

    override func dismissalTransitionWillBegin() { animateBackdrop(to: 0) }

    override func dismissalTransitionDidEnd(_ completed: Bool) {
        if completed { backdrop.removeFromSuperview() }
        else { backdrop.alpha = 1 }
    }

    private func animateBackdrop(to alpha: CGFloat) {
        if presentedViewController.transitionCoordinator?.animate(alongsideTransition: { _ in
            self.backdrop.alpha = alpha
        }) != true { backdrop.alpha = alpha }
    }

    override func containerViewWillLayoutSubviews() {
        super.containerViewWillLayoutSubviews()
        guard let containerView else { return }
        backdrop.frame = containerView.bounds
        presentedView?.frame = frameOfPresentedViewInContainerView
    }

    override func preferredContentSizeDidChange(forChildContentContainer container: UIContentContainer) {
        super.preferredContentSizeDidChange(forChildContentContainer: container)
        containerView?.setNeedsLayout()
    }
}

private final class NativelyRouteViewController: UIViewController {
    let presentation: NativelyNavigationPresentation
    private let host: NativelyIosHost
    private let transaction: NativelyNavigationTransaction
    private var measured: NativelyEnvironmentSnapshot?
    private var measuredSheetOffer: CGSize?
    private(set) var measuredBelowBarPrimaryScroll = false
    weak var pageNavigation: NativelyPageNavigation?
    private var sheetMaximum: CGFloat?
    private var sheetContentHeight: CGFloat?
    private var generation: UInt64 = 0
    var currentMetricsGeneration: UInt64 { generation }
    private var readyGeneration: UInt64 = 0
    private var authoritativeGeometry = false
    var appBarNode: UInt64?
    var detachedSearchOwnsChrome = false
    var appBarDirection: Int64?
    var appBarTitleStyle: [String: NativelyValue] = [:]
    var appBarPaint: NativelyAppBarPaint?
    var appBarInterfaceStyle: UIUserInterfaceStyle = .unspecified
    var appBarTint: UIColor?
    var backIndicatorText: String?

    private weak var indicatorPredecessor: UINavigationItem?
    private var predecessorDisplayMode: UINavigationItem.BackButtonDisplayMode?
    private var indicatorAppearances: (standard: UINavigationBarAppearance?, compact: UINavigationBarAppearance?,
                                       scrollEdge: UINavigationBarAppearance?, compactScrollEdge: UINavigationBarAppearance?)?
    private var renderedAppBarTitleStyle: [String: NativelyValue] = [:]
    private var renderedAppBarPaint: NativelyAppBarPaint?
    private var renderedTransparentBackground = false
    private weak var suppressedTopEdge: UIScrollView?

    // UIKit composites the scroll edge independently of the bar appearance.
    // Restore only an effect this route actually hid.
    func updateTransparentEdge(_ scroll: UIScrollView?) {
        guard #available(iOS 26, *) else { return }
        let target = renderedTransparentBackground ? scroll : nil
        guard suppressedTopEdge !== target else { return }

        suppressedTopEdge?.topEdgeEffect.isHidden = false
        suppressedTopEdge = nil
        if let target, !target.topEdgeEffect.isHidden {
            target.topEdgeEffect.isHidden = true
            suppressedTopEdge = target
        }
    }
    private var renderedProtectsExpandedEdge = false
    private var renderedIndicatorText: String?
    private var renderedIndicatorFont: UIFont?
    private var renderedIndicatorDirection: UITraitEnvironmentLayoutDirection?
    private var renderedIndicatorScale: CGFloat?
    private(set) var appearedDuringPublicationStaging = false
    private var closed = false
    var emit: ((Data) -> Void)?
    /// Reports the preparation stage that failed and why.
    var failed: ((String) -> Void)?
    var disappeared: (() -> Void)?
    var onAccessibilityEscape: (() -> Bool)?
    var waitsForNextPresentation = false
    var prepared: (() -> Void)?

    init(host: NativelyIosHost, transaction: NativelyNavigationTransaction, presentation: NativelyNavigationPresentation) {
        self.host = host; self.transaction = transaction; self.presentation = presentation
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("Route restoration requires a fresh Dart projection") }

    override func viewDidLoad() {
        super.viewDidLoad()

        // Sheets retain UIKit's presentation material. Pages and full-screen
        // modals need their own opaque backing behind optional Dart decoration.
        if presentation.kind != 2, view.backgroundColor == nil {
            view.backgroundColor = .systemBackground
        }
    }

    func restoreAppBarAppearances() {
        renderedTransparentBackground = false
        updateTransparentEdge(nil)
        guard let appearances = indicatorAppearances else { return }

        navigationItem.standardAppearance = appearances.standard
        navigationItem.compactAppearance = appearances.compact
        navigationItem.scrollEdgeAppearance = appearances.scrollEdge
        navigationItem.compactScrollEdgeAppearance = appearances.compactScrollEdge
        if let mode = predecessorDisplayMode {
            indicatorPredecessor?.backButtonDisplayMode = mode
        }

        indicatorAppearances = nil
        indicatorPredecessor = nil
        predecessorDisplayMode = nil
        renderedAppBarTitleStyle = [:]
        renderedAppBarPaint = nil
        renderedProtectsExpandedEdge = false
        renderedIndicatorText = nil
        renderedIndicatorFont = nil
        renderedIndicatorDirection = nil
        renderedIndicatorScale = nil
    }

    func applyAppBarAppearances(in controller: UINavigationController) {
        let predecessor: UINavigationItem?
        if backIndicatorText != nil,
           let index = controller.viewControllers.firstIndex(where: { $0 === self }), index > 0 {
            predecessor = controller.viewControllers[index - 1].navigationItem
        } else {
            predecessor = nil
        }

        let text = predecessor == nil ? nil : backIndicatorText
        let style = appBarTitleStyle
        let paint = appBarPaint
        let protectsExpandedEdge: Bool
        if #available(iOS 26.0, *) {
            protectsExpandedEdge = navigationItem.largeTitleDisplayMode == .always
        } else {
            protectsExpandedEdge = false
        }
        let overridesAppearance = !style.isEmpty || paint?.background != nil || paint?.shadow != nil
        guard text != nil || overridesAppearance else {
            restoreAppBarAppearances()
            return
        }

        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
        let direction: UITraitEnvironmentLayoutDirection = appBarDirection.map {
            $0 == 0 ? .rightToLeft : .leftToRight
        } ?? traitCollection.layoutDirection
        let scale = traitCollection.displayScale
        let backChanged = indicatorPredecessor !== predecessor || renderedIndicatorText != text ||
            renderedIndicatorFont != font || renderedIndicatorDirection != direction || renderedIndicatorScale != scale
        let transparent = paint?.background?.snapshot(in: traitCollection).a == 0
        if !backChanged, renderedTransparentBackground == transparent,
           renderedAppBarTitleStyle == style, renderedAppBarPaint == paint,
           renderedProtectsExpandedEdge == protectsExpandedEdge { return }

        if indicatorPredecessor !== predecessor { restoreAppBarAppearances() }
        if indicatorAppearances == nil {
            indicatorAppearances = (navigationItem.standardAppearance, navigationItem.compactAppearance,
                                    navigationItem.scrollEdgeAppearance, navigationItem.compactScrollEdgeAppearance)
            indicatorPredecessor = predecessor
            predecessorDisplayMode = predecessor?.backButtonDisplayMode
        }

        let rtl = direction == .rightToLeft
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
        // UIKit's ordinary Back uses an emphasized-body, semibold, large
        // symbol with a standard body size minimum. The count still follows
        // Dynamic Type at smaller text sizes.
        // Preserve the appearance's existing indicator, including custom images.
        let standardTraits = UITraitCollection(traitsFrom: [
            traitCollection, UITraitCollection(preferredContentSizeCategory: .large),
        ])
        let standardBody = UIFont.preferredFont(forTextStyle: .body, compatibleWith: standardTraits)
        let arrowFont = font.pointSize < standardBody.pointSize ? standardBody : font
        let symbolConfiguration = UIImage.SymbolConfiguration(font: arrowFont, scale: .large)
            .applying(UIImage.SymbolConfiguration(weight: .semibold))

        guard let appearances = indicatorAppearances else { return }
        let bar = controller.navigationBar
        func appearance(_ original: UINavigationBarAppearance?, fallback: UINavigationBarAppearance,
                        scrollEdge: Bool = false) -> UINavigationBarAppearance {
            let sourceAppearance = original ?? fallback
            let copy = sourceAppearance.copy() as! UINavigationBarAppearance
            if transparent {
                copy.configureWithTransparentBackground()
            } else if overridesAppearance && original == nil && scrollEdge {
                // UIKit derives an unconfigured edge appearance from standard with
                // a transparent background. Retain that baseline for partial paint.
                copy.configureWithTransparentBackground()
            }
            // Opaque edge paint on modern large-title bars can cover the
            // title UIKit draws behind the bar. Preserve UIKit's edge fill.
            if let background = paint?.background, !(scrollEdge && protectsExpandedEdge) {
                copy.backgroundColor = NativelyTextStyleResolver.resolveColor(background)
            }
            if let shadow = paint?.shadow {
                copy.shadowColor = NativelyTextStyleResolver.resolveColor(shadow)
            }
            if !style.isEmpty {
                let compact = NativelyIosHost.appBarLabelAttributes(style, prefix: "appBarTitle.",
                                                                   defaults: copy.titleTextAttributes)
                let large = NativelyIosHost.appBarLabelAttributes(style, prefix: "appBarTitle.",
                                                                 defaults: copy.largeTitleTextAttributes)
                copy.titleTextAttributes.merge(compact) { _, requested in requested }
                copy.largeTitleTextAttributes.merge(large) { _, requested in requested }
            }

            guard let text else { return copy }
            let label = text as NSString
            let labelSize = text.isEmpty ? .zero : label.size(withAttributes: attributes)
            let gap = text.isEmpty ? 0 : (" " as NSString).size(withAttributes: attributes).width
            let source = copy.backIndicatorImage
            let resolved = source.applyingSymbolConfiguration(symbolConfiguration) ?? source
            let arrow = rtl ? resolved.withHorizontallyFlippedOrientation() : resolved
            let size = CGSize(width: arrow.size.width + gap + labelSize.width,
                              height: max(arrow.size.height, labelSize.height))
            let format = UIGraphicsImageRendererFormat(for: traitCollection)
            let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                arrow.draw(at: CGPoint(x: rtl ? size.width - arrow.size.width : 0,
                                      y: (size.height - arrow.size.height) / 2))
                label.draw(at: CGPoint(x: rtl ? 0 : arrow.size.width + gap,
                                      y: (size.height - labelSize.height) / 2), withAttributes: attributes)
            }.withRenderingMode(.alwaysTemplate)

            copy.setBackIndicatorImage(image, transitionMaskImage: image)
            return copy
        }

        navigationItem.standardAppearance = appearance(appearances.standard, fallback: bar.standardAppearance)
        navigationItem.compactAppearance = appearance(appearances.compact, fallback: bar.compactAppearance ?? bar.standardAppearance)
        navigationItem.scrollEdgeAppearance = appearance(appearances.scrollEdge ?? bar.scrollEdgeAppearance,
                                                        fallback: bar.standardAppearance, scrollEdge: true)
        navigationItem.compactScrollEdgeAppearance = appearance(appearances.compactScrollEdge ?? bar.compactScrollEdgeAppearance,
                                                               fallback: bar.compactAppearance ?? bar.standardAppearance, scrollEdge: true)

        // UIKit retains the Back image separately from item appearance.
        if backChanged, let predecessor {
            predecessor.backButtonDisplayMode = .default
            predecessor.backButtonDisplayMode = .minimal
        }
        renderedAppBarTitleStyle = style
        renderedAppBarPaint = paint
        renderedTransparentBackground = transparent
        renderedProtectsExpandedEdge = protectsExpandedEdge
        renderedIndicatorText = text
        renderedIndicatorFont = font
        renderedIndicatorDirection = direction
        renderedIndicatorScale = scale
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard !closed, indicatorAppearances != nil, let navigationController else { return }
        applyAppBarAppearances(in: navigationController)
        updateTransparentEdge(contentScrollView(for: .top))
    }

    override func accessibilityPerformEscape() -> Bool {
        onAccessibilityEscape?() ?? super.accessibilityPerformEscape()
    }

    func preparePageChrome(in viewport: UIView) -> Bool {
        guard !closed, transaction.phase == 0, generation == 0,
              viewport.bounds.width > 0, viewport.bounds.height > 0 else {
            failed?("page chrome preparation requires an unmeasured route and a positive viewport " +
                "(phase \(transaction.phase), generation \(generation), viewport \(viewport.bounds.size))")
            return false
        }

        // Discover the real destination subtree before UIKit chooses its bar
        // transition. This viewport is provisional; no content attaches here.
        publishMetrics(sampleRouteEnvironment(in: viewport))
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        return !closed && transaction.phase == 0 && generation == 1
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        guard !closed else { return }
        guard transaction.phase == 0 else {
            publishMetrics()
            return
        }
        if !authoritativeGeometry, #available(iOS 16.0, *),
           let options = presentation.sheetOptions, options.offersContentExtent,
           let sheetMaximum, let sheet = navigationController?.sheetPresentationController {
            options.applyInitialContentSelection(to: sheet, maximum: sheetMaximum,
                                                content: sheetContentHeight, scale: traitCollection.displayScale)
        }

        // Pages already configured their navigation item before the push.
        // Sheets and modals obtain their provisional viewport here.
        if generation == 0 {
            publishMetrics()
            "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        }
        navigationController?.view.layoutIfNeeded()
        view.layoutIfNeeded()
        // The first appearance must supersede the provisional pre-push sample
        // even when the environments are equal. A later re-appearance (for
        // example re-attachment to the window) only republishes real changes.
        let firstAuthoritative = !authoritativeGeometry
        authoritativeGeometry = true
        publishMetrics(force: firstAuthoritative)
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        view.layoutIfNeeded()
        // A staged route needs UIKit containment and real metrics, but it has
        // no published navigation authority until the later handoff. Its
        // contentReady may arrive in a subsequent staging revision.
        if host.isStagedPublicationNode(transaction.identity.navigator) {
            appearedDuringPublicationStaging = true
            return
        }
        guard readyGeneration == generation, generation > 0 else {
            failed?("content was not ready when UIKit made the route appear " +
                "(metrics generation \(generation), content ready for generation \(readyGeneration))")
            return
        }
        if firstAuthoritative, presentation.kind == 0,
           transaction.before.last?.kind == 0,
           transaction.desired.last == presentation,
           let content = host.nativeView(presentation.root) {
            host.prepareInitialTabShells(in: content)
        }
        transaction.contentLaidOut(presentation.presentation, generation: generation)
        if waitsForNextPresentation {
            prepared?()
            return
        }
        do {
            guard let event = try transaction.begin(transaction.identity) else {
                failed?("transaction refused begin after appearance")
                return
            }
            emit?(event)
        } catch { failed?("begin after appearance failed: \(error)") }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        disappeared?()
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        // A route-local AppBar switch can change the safe area without
        // resizing the full-bleed route view.
        refreshEnvironment()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        host.refreshHostedSubtreeGeometry()
        let previousGeneration = generation
        if authoritativeGeometry && (transaction.phase > 0 || host.isStagedPublicationNode(transaction.identity.navigator)) {
            publishMetrics()
        }
        if presentation.kind == 2, generation != previousGeneration {
            // UIKit can resize a live sheet during the current layout pass.
            // Consume the ordinary Dart relayout triggered by its new metrics
            // before that pass returns, so the route root covers the viewport.
            "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        }
    }

    private var hasFocusedEditor: Bool {
        func containsFocusedEditor(_ view: UIView) -> Bool {
            if view.isFirstResponder && (view is UITextField || view is UITextView) {
                return true
            }
            return view.subviews.contains(where: containsFocusedEditor)
        }
        return viewIfLoaded.map(containsFocusedEditor) ?? false
    }

    private func sampleRouteEnvironment(in viewport: UIView) -> NativelyEnvironmentSnapshot {
        host.sampleEnvironment(in: viewport) {
            // The detached editor has its own measured results viewport.
            // Keep its keyboard out of the retained origin even while UIKit
            // is handing the selected tab back during dismissal.
            guard !detachedSearchOwnsChrome, host.activeDetachedSearch(in: self) == nil else {
                return false
            }
            guard presentation.kind == 0 else { return true }

            let transition = transitionCoordinator ?? navigationController?.transitionCoordinator
            if let transition,
               let departing = transition.viewController(forKey: .from) as? NativelyRouteViewController,
               let revealed = transition.viewController(forKey: .to) as? NativelyRouteViewController {
                // The preview follows the route with the active editor.
                // UIKit can lay out both pages before moving its guide.
                if transition.initiallyInteractive {
                    if departing === self { return !revealed.hasFocusedEditor }
                    if revealed === self {
                        if departing.hasFocusedEditor { return false }
                        if hasFocusedEditor { return true }
                    }
                } else if revealed === self, let stack = navigationController?.viewControllers,
                   !stack.contains(where: { $0 === departing }), !hasFocusedEditor {
                    // Back can resign the outgoing editor before its keyboard
                    // leaves the window. That inset belongs to the outgoing page.
                    return false
                }
            }
            return !host.dockedKeyboardGuideIsOutsideWindow(of: viewport) || hasFocusedEditor
        }
    }

    private func publishMetrics(force: Bool = false) {
        guard !closed, view.bounds.width > 0, view.bounds.height > 0 else { return }
        publishMetrics(sampleRouteEnvironment(in: view), force: force)
    }

    private func publishMetrics(_ next: NativelyEnvironmentSnapshot, force: Bool = false) {
        let offer = sheetLayoutOffer
        let belowBar = pageNavigation?.belowBarPrimaryScroll(for: self) ?? false
        guard !closed, force || next != measured || offer != measuredSheetOffer
            || belowBar != measuredBelowBarPrimaryScroll else { return }
        measuredSheetOffer = offer
        measuredBelowBarPrimaryScroll = belowBar
        measured = next; generation += 1; readyGeneration = 0
        do {
            if transaction.phase == 0 { try transaction.measured(presentation.presentation, generation: generation) }
            emit?(try NativelyNavigationEvents.metrics(transaction.identity, presentation: presentation.presentation,
                generation: generation, environment: next,
                layoutOffer: offer.map { (Double($0.width), Double($0.height)) },
                belowBarPrimaryScroll: belowBar))
        } catch { failed?("metrics generation \(generation) could not be published: \(error)") }
    }

    private var sheetLayoutOffer: CGSize? {
        if presentation.sheetOptions?.dialogDismissible != nil,
           let panel = presentationController as? NativelyDialogPresentation {
            return panel.layoutOffer
        }
        guard #available(iOS 16.0, *), presentation.sheetOptions?.offersContentExtent == true,
              let sheetMaximum, sheetMaximum > 0, view.bounds.width > 0 else { return nil }
        return CGSize(width: view.bounds.width, height: sheetMaximum + view.safeAreaInsets.bottom)
    }

    func observeSheetMaximum(_ maximum: CGFloat) -> CGFloat? {
        if maximum != sheetMaximum {
            sheetMaximum = maximum
            if authoritativeGeometry, presentation.sheetOptions?.offersContentExtent == true {
                // The resolver can report a new offer but cannot mutate UIKit
                // or service framework layout while UIKit is evaluating it.
                DispatchQueue.main.async { [weak self] in self?.viewIfLoaded?.setNeedsLayout() }
            }
        }
        return sheetContentHeight
    }

    private var sheetSurfaceDefaults: (route: UIColor?, navigation: UIColor?)?

    func updateSheetSurface(_ content: UIView) {
        guard presentation.kind == 2, host.nativeView(presentation.root) === content,
              let navigation = navigationController else { return }
        if sheetSurfaceDefaults == nil {
            sheetSurfaceDefaults = (view.backgroundColor, navigation.view.backgroundColor)
        }
        let color = host.getDecorationState(nodeId: presentation.root)?.backgroundColor.map(NativelyTextStyleResolver.resolveColor)
        // Paint once at the outer controller, whose bounds UIKit stretches.
        // The Scaffold and presentation root retain transparent content planes.
        content.backgroundColor = .clear
        view.backgroundColor = color == nil ? sheetSurfaceDefaults?.route : .clear
        navigation.view.backgroundColor = color ?? sheetSurfaceDefaults?.navigation
    }

    func recordSheetContentExtent(_ content: UIView) {
        if presentation.sheetOptions?.dialogDismissible != nil,
           host.nativeView(presentation.root) === content {
            if preferredContentSize != content.bounds.size {
                preferredContentSize = content.bounds.size
            }
            return
        }
        guard #available(iOS 16.0, *), !closed,
              presentation.sheetOptions?.offersContentExtent == true,
              host.nativeView(presentation.root) === content,
              let sheet = navigationController?.sheetPresentationController else { return }
        let desired = max(0, content.bounds.height - view.safeAreaInsets.bottom)
        guard sheetContentHeight != desired else { return }
        sheetContentHeight = desired
        sheet.invalidateDetents()
    }

    func refreshEnvironment() {
        guard !closed, authoritativeGeometry, let routeView = viewIfLoaded,
              let window = host.rootView?.window,
              routeView.window === window,
              transaction.phase > 0 || host.isStagedPublicationNode(transaction.identity.navigator)
        else { return }
        if let panel = presentationController as? NativelyDialogPresentation,
           panel.layoutOffer != measuredSheetOffer {
            panel.containerView?.setNeedsLayout()
        }
        publishMetrics()
    }

    func acceptsReady(_ id: NativelyNavigationIdentity, generation: UInt64) -> Bool {
        readinessRefusal(id, generation: generation) == nil
    }

    /// Why content readiness for `generation` cannot be accepted, or nil.
    func readinessRefusal(_ id: NativelyNavigationIdentity, generation: UInt64) -> String? {
        if closed { return "route is closed" }
        if id != transaction.identity { return "readiness names transaction \(id.transaction), route belongs to \(transaction.identity.transaction)" }
        if transaction.phase != 0 { return "transaction already left preparation (phase \(transaction.phase))" }
        if !authoritativeGeometry { return "route has no authoritative geometry yet" }
        if generation <= 1 || generation != self.generation {
            return "readiness is for metrics generation \(generation), route expects \(self.generation)"
        }
        let current = sampleRouteEnvironment(in: view)
        if measured != current || measuredSheetOffer != sheetLayoutOffer {
            func describe(_ e: NativelyEnvironmentSnapshot?) -> String {
                guard let e else { return "none" }
                return "\(e.logicalWidth)x\(e.logicalHeight) padding \(e.paddingTop)/\(e.paddingBottom) " +
                    "viewPadding \(e.viewPaddingTop)/\(e.viewPaddingBottom) insets \(e.viewInsetsBottom) " +
                    "direction \(e.textDirection)"
            }
            return "route environment changed after generation \(generation) was published " +
                "(published \(describe(measured)), current \(describe(current)))"
        }
        return nil
    }
    func isStagedContentDrawable(_ expectedGeneration: UInt64) -> Bool {
        !closed && authoritativeGeometry && transaction.phase == 0 && generation == expectedGeneration &&
            readyGeneration == generation && measured == sampleRouteEnvironment(in: view) &&
            view.bounds.width > 0 && view.bounds.height > 0
    }
    func canBegin(readyInBatch: Bool) -> Bool {
        acceptsReady(transaction.identity, generation: generation) && (readyInBatch || readyGeneration == generation)
    }

    func confirmPublishedContentLayout() -> Bool {
        guard !closed,
              !host.isStagedPublicationNode(transaction.identity.navigator),
              readyGeneration == generation,
              generation > 0,
              view.window != nil else { return false }

        // A staged route has already passed viewIsAppearing before PUBLISHED.
        // Confirm its current UIKit layout when its navigation transaction is
        // admitted, rather than requiring a second appearance callback.
        view.layoutIfNeeded()
        guard measured == sampleRouteEnvironment(in: view) else { return false }
        transaction.contentLaidOut(presentation.presentation, generation: generation)
        return true
    }

    func contentReady(_ id: NativelyNavigationIdentity, generation: UInt64) -> Bool {
        guard acceptsReady(id, generation: generation), let content = host.nativeView(presentation.root),
              content.superview == nil || content.superview === view,
              transaction.contentReady(id, presentation: presentation.presentation, generation: generation) else { return false }
        if content.superview == nil { view.addSubview(content) }
        recordSheetContentExtent(content)
        NativelyPageNavigation.sheetSurfaceChanged(content)
        readyGeneration = generation
        return true
    }
    func close() {
        guard !closed else { return }
        closed = true
        restoreAppBarAppearances()
        if let content = host.nativeView(presentation.root), content.superview === viewIfLoaded {
            content.removeFromSuperview()
        }
        emit = nil; failed = nil; disappeared = nil
        prepared = nil
        onAccessibilityEscape = nil
    }
}
#endif

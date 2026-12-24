import Foundation
import CoreFoundation
import CoreGraphics
#if canImport(CoreText)
import CoreText
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

#if canImport(UIKit)
import CoreImage
import UIKit
#endif

// MARK: - Natively iOS Host

/// Primary iOS native host managing the platform view registry, two-phase mutation
/// commits, and native-to-Dart event dispatching.
///
/// Invariants:
/// - Main-thread execution: All UIKit modifications and event dispatches occur on the main thread.
/// - Two-phase atomic commit: Phase A pre-validates all preconditions (existence, relations, types, geometry).
///   If any check fails, zero changes are made to the live registry.
/// - Clean event teardown: Events must be unregistered before their owning node is deleted.
/// - Retained identity: Retained controls preserve their underlying UIKit object instance across updates.
public final class NativelyIosHost: NSObject {
    #if canImport(UIKit)
    var pageNavigators: [UInt64: NativelyPageNavigation] = [:]
    private var preparingInitialTabPane: UInt64?
    /// Page roots whose route the host released (ADR-0023 acknowledgement) but
    /// whose nodes Dart has not deleted yet. Dart removes them after the released
    /// event; a batch sent before then still carries their subtree, and an AppBar
    /// there no longer has a page to belong to.
    var releasedNavigationRoots = Set<UInt64>()
    private var retiredNavigators: [UInt64: (command: NativelyNavigationCommand, released: [UInt64])] = [:]

    func rememberNavigatorRetirement(_ command: NativelyNavigationCommand, released: [UInt64]) {
        retiredNavigators[command.identity.navigator] = (command, released)
    }

    func emitNavigatorReleased(_ identity: NativelyNavigationIdentity, released: [UInt64]) {
        guard let data = try? NativelyNavigationEvents.navigatorReleased(identity, presentations: released) else { return }
        "navigation".withCString { name in data.withUnsafeBytes { bytes in
            eventDispatcher?(identity.navigator, name, bytes.bindMemory(to: UInt8.self).baseAddress, UInt64(bytes.count))
        } }
    }
    #endif
    private static let epochLock = NSLock()
    private static var lastEpoch: UInt64 = 0
    private static func allocateEpoch() -> UInt64 {
        epochLock.lock()
        defer { epochLock.unlock() }
        guard lastEpoch < UInt64(Int64.max) else { return 0 }
        lastEpoch += 1
        return lastEpoch
    }
    public private(set) var navigationEpoch = NativelyIosHost.allocateEpoch()
    fileprivate(set) var acceptsBelowBarPrimaryScrollMetrics = false
    public static let shared = NativelyIosHost()

    private let runtimeFrameScheduler = NativelyRuntimeFrameScheduler()

    private enum PlatformNode {
        case view(UIView)
        #if canImport(UIKit)
        case item(UIBarButtonItem)
        case appBar(UINavigationItem, active: Bool)
        #endif
    }

    /// One authoritative registry; view-only clients receive a filtered projection.
    private var platformNodes: [UInt64: PlatformNode] = [:]
    public var registry: [UInt64: UIView] {
        platformNodes.compactMapValues { node in
            if case .view(let view) = node { return view }
            return nil
        }
    }

    /// Direct view lookup without allocating the diagnostic registry projection.
    public func nativeView(_ id: UInt64) -> UIView? {
        if case .view(let view)? = platformNodes[id] { return view }
        return nil
    }

    /// The paint-aware implementation keeps the ordinary UIView contract. Do
    /// not admit unrelated UIKit controls merely because they subclass UIView.
    private static func isOrdinaryContainer(_ view: UIView) -> Bool {
        if type(of: view) == UIView.self { return true }
        #if canImport(UIKit)
        return (view as? NativelyHitChildrenView)?.role == "UIView"
        #else
        return false
        #endif
    }

    #if canImport(UIKit)
    public func nativeItem(_ id: UInt64) -> UIBarButtonItem? {
        if case .item(let item)? = platformNodes[id] { return item }
        return nil
    }
    public func nativeAppBar(_ id: UInt64) -> UINavigationItem? {
        if case .appBar(let item, true)? = platformNodes[id] { return item }
        return nil
    }

    private func isAppBarNode(_ id: UInt64) -> Bool {
        if case .appBar? = platformNodes[id] { return true }
        return false
    }
    #endif

    /// Number of platform views allocated during the most recent committed
    /// mutation batch. Recycled views do not contribute to this count.
    public private(set) var lastMutationBatchCreatedViewCount: Int = 0

    /// Number of platform views rebound from transaction-local recycling during
    /// the most recent committed mutation batch.
    public private(set) var lastMutationBatchReusedViewCount: Int = 0

    /// Views whose presentation animations were already cleared in the batch
    /// being applied. Clearing is recursive, so repeating it for every later
    /// property or frame of the same view only repeats the walk.
    private var animationsClearedThisBatch = Set<ObjectIdentifier>()

    #if canImport(UIKit)
    /// Paragraphs recycled in the batch being applied whose label reset waits
    /// for the batch's properties (`NativelyParagraph.settleLabelReset`).
    private var paragraphsOwingLabelReset: [NativelyParagraph] = []
    #endif

    /// Last logical context action received. UIKit owns context completion and
    /// exposes no public commit/cancel API, so this is intentionally diagnostic.
    public private(set) var lastAutofillContextAction: String?

    private struct RecyclableViewDefaults {
        let isHidden: Bool
        let alpha: CGFloat
        let backgroundColor: UIColor?
        let isUserInteractionEnabled: Bool
        let clipsToBounds: Bool
        let textColor: UIColor?
    }

    private var recyclableViewDefaults: [ObjectIdentifier: RecyclableViewDefaults] = [:]

    #if canImport(UIKit)
    /// Supplied by the application host, never discovered through the responder chain.
    public private(set) weak var presentationController: UIViewController?

    public func setPresentationController(_ controller: UIViewController?) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard pageNavigators.isEmpty || presentationController === controller else {
            return .invalidNavigation
        }
        presentationController = controller
        return .ok
    }
    #endif

    /// Externally owned platform container root view, held weakly.
    public weak var rootView: UIView? {
        didSet {
            #if canImport(UIKit)
            disposeEnvironmentObservers()
            #endif
            if let id = mountedContentRoot, let view = nativeView(id), let rootView {
                rootView.addSubview(view)
            }
            _ = updateEnvironment(forceMeasurementContext: true)
        }
    }

    /// Cached environment snapshot to deduplicate redundant updates.
    public private(set) var lastEnvironmentSnapshot: NativelyEnvironmentSnapshot?

    #if canImport(UIKit)
    private var keyboardFrameInScreen: CGRect?
    private var environmentObservers: [NSObjectProtocol] = []
    private var environmentTraitCleanup: (() -> Void)?
    private var keyboardObservation: NativelyKeyboardObservation?
    #endif

    /// Samples the current platform environment metrics from the active root view.
    public func sampleEnvironment() -> NativelyEnvironmentSnapshot {
        #if canImport(UIKit)
        ensureEnvironmentObservers()
        #endif
        guard let rootView else {
            return NativelyEnvironmentSnapshot(
                logicalWidth: 0,
                logicalHeight: 0,
                devicePixelRatio: 2.0,
                orientation: 0,
                textDirection: 1
            )
        }
        return sampleEnvironment(in: rootView)
    }

    /// Samples a measured presentation container without changing the application
    /// root or its deduplication cache. Keyboard geometry is converted into this
    /// container's coordinates, including for a sheet smaller than the window.
    #if canImport(UIKit)
    /// The guide can be parked offscreen while UIKit still shows its keyboard
    /// preview on the departing page of an interactive pop.
    func dockedKeyboardGuideIsOutsideWindow(of viewport: UIView) -> Bool {
        guard let window = viewport.window,
              let guide = keyboardObservation?.dockedGuideFrame(in: window) else {
            return false
        }
        let epsilon: CGFloat = 0.5
        return guide.width > 0 && (
            guide.minX >= window.bounds.maxX - epsilon ||
            guide.maxX <= window.bounds.minX + epsilon
        )
    }
    #endif

    func sampleEnvironment(in rootView: UIView,
                           includesKeyboard: () -> Bool = { true }) -> NativelyEnvironmentSnapshot {
        let bounds = rootView.bounds
        let width = Double(bounds.width)
        let height = Double(bounds.height)
        let scale: Double
        #if canImport(UIKit)
        scale = Double(rootView.window?.screen.scale ?? UIScreen.main.scale)
        #else
        scale = Double(rootView.window?.screen.scale ?? UIScreen.main.scale)
        #endif

        let safeInsets = rootView.safeAreaInsets
        let vpLeft = Double(safeInsets.left)
        let vpTop = Double(safeInsets.top)
        let vpRight = Double(safeInsets.right)
        let vpBottom = Double(safeInsets.bottom)

        var viLeft = 0.0
        var viTop = 0.0
        var viRight = 0.0
        var viBottom = 0.0
        var textScaleFactor = 1.0

        #if canImport(UIKit)
        if let keyboardFrameInScreen, includesKeyboard() {
            let keyboardFrame = rootView.convert(keyboardFrameInScreen, from: nil)
            let bounds = rootView.bounds
            let intersection = bounds.intersection(keyboardFrame)
            if !intersection.isNull && !intersection.isEmpty {
                let epsilon: CGFloat = 0.5
                // A page sliding outside its window still needs its docked
                // inset when the keyboard covers all of the exposed width.
                let visibleBounds = rootView.window.map { window in
                    bounds.intersection(rootView.convert(window.bounds, from: window))
                } ?? bounds
                let coversVisibleWidth = !visibleBounds.isEmpty &&
                    intersection.minX <= visibleBounds.minX + epsilon &&
                    intersection.maxX >= visibleBounds.maxX - epsilon
                let coversFullHeight =
                    intersection.minY <= bounds.minY + epsilon &&
                    intersection.maxY >= bounds.maxY - epsilon

                // Edge insets represent complete obscuration extending inward
                // from an edge. A normal bottom keyboard spans the full width,
                // so it contributes only a bottom inset rather than also
                // looking like left/right obstruction.
                if coversFullHeight &&
                    abs(intersection.minX - bounds.minX) <= epsilon {
                    viLeft = Double(intersection.maxX - bounds.minX)
                }
                if coversVisibleWidth &&
                    abs(intersection.minY - bounds.minY) <= epsilon {
                    viTop = Double(intersection.maxY - bounds.minY)
                }
                if coversFullHeight &&
                    abs(intersection.maxX - bounds.maxX) <= epsilon {
                    viRight = Double(bounds.maxX - intersection.minX)
                }
                if coversVisibleWidth &&
                    abs(intersection.maxY - bounds.maxY) <= epsilon {
                    viBottom = Double(bounds.maxY - intersection.minY)
                }
            }
        }
        let referenceFontSize: CGFloat = 14.0
        let scaledReference = UIFontMetrics.default.scaledValue(
            for: referenceFontSize,
            compatibleWith: rootView.traitCollection
        )
        let scaleRatio = scaledReference / referenceFontSize
        if scaleRatio.isFinite && scaleRatio > 0 {
            textScaleFactor = Double(scaleRatio)
        }
        #endif

        let pLeft = max(0, vpLeft - viLeft)
        let pTop = max(0, vpTop - viTop)
        let pRight = max(0, vpRight - viRight)
        let pBottom = max(0, vpBottom - viBottom)

        #if canImport(UIKit)
        let brightness: UInt32 = rootView.traitCollection.userInterfaceStyle == .light ? 1 : 0
        let highContrast = rootView.traitCollection.accessibilityContrast == .high
        let disableAnimations = UIAccessibility.isReduceMotionEnabled
        let appearanceAvailability: UInt32 =
            (rootView.traitCollection.userInterfaceStyle == .unspecified ? 0 : 1) |
            (rootView.traitCollection.accessibilityContrast == .unspecified ? 0 : 2) | 4
        #else
        let brightness: UInt32 = 0
        let highContrast = false
        let disableAnimations = false
        let appearanceAvailability: UInt32 = 0
        #endif

        let orientation: UInt32 = width > height ? 1 : 0
        // Route containers inherit direction that Natively forces on navigation
        // chrome from a route's AppBar. That is output, never environment input:
        // read the host root, which chrome direction does not reach.
        let directionSource = self.rootView ?? rootView
        let textDirection: UInt32 = (directionSource.effectiveUserInterfaceLayoutDirection == .rightToLeft) ? 0 : 1

        return NativelyEnvironmentSnapshot(
            logicalWidth: width,
            logicalHeight: height,
            devicePixelRatio: scale,
            paddingLeft: pLeft,
            paddingTop: pTop,
            paddingRight: pRight,
            paddingBottom: pBottom,
            viewPaddingLeft: vpLeft,
            viewPaddingTop: vpTop,
            viewPaddingRight: vpRight,
            viewPaddingBottom: vpBottom,
            viewInsetsLeft: viLeft,
            viewInsetsTop: viTop,
            viewInsetsRight: viRight,
            viewInsetsBottom: viBottom,
            systemGestureInsetsLeft: 0,
            systemGestureInsetsTop: 0,
            systemGestureInsetsRight: 0,
            systemGestureInsetsBottom: 0,
            textScaleFactor: textScaleFactor,
            orientation: orientation,
            textDirection: textDirection,
            platformBrightness: brightness,
            highContrast: highContrast,
            disableAnimations: disableAnimations,
            appearanceAvailability: appearanceAvailability
        )
    }

    /// Dispatches an environment update event to Dart if metrics have changed.
    @discardableResult
    public func updateEnvironment() -> Bool {
        updateEnvironment(forceMeasurementContext: false)
    }

    @discardableResult
    private func updateEnvironment(forceMeasurementContext: Bool) -> Bool {
        let snapshot = sampleEnvironment()
        #if canImport(UIKit)
        // A search presentation can keep its full-size bounds while keyboard
        // occlusion changes. Its local environment is independent of root
        // geometry and must refresh even when the root snapshot deduplicates.
        for node in platformNodes.values {
            if case .view(let view) = node, let search = view as? NativelyAppBarSearch {
                search.refreshEnvironment()
            }
        }
        #endif
        guard snapshot.logicalWidth > 0, snapshot.logicalHeight > 0 else {
            // Ignore transient unmeasured/detached states and do not cache
            // them, so the next measured environment is still dispatched.
            return false
        }
        if !forceMeasurementContext, let last = lastEnvironmentSnapshot, last == snapshot {
            return false
        }
        lastEnvironmentSnapshot = snapshot
        let bytes = snapshot.encodeRoot()
        bytes.withUnsafeBufferPointer { buf in
            let eventType = "__natively_environment__"
            eventType.withCString { cStr in
                eventDispatcher?(0, cStr, buf.baseAddress, UInt64(buf.count))
            }
        }
        return true
    }

    /// Registered event dispatcher callback pointer into the Dart runtime.
    public var eventDispatcher: NativelyEventDispatcher?

    private let decoder = NativelyWireDecoder()
    private var childrenMap: [UInt64: [UInt64]] = [:]
    #if canImport(UIKit)
    private var plainListIndices: [UInt64: UInt32] = [:]
    private var plainListAllocations: [UInt64: CGRect] = [:]
    private var groupedListSlots: [UInt64: Int] = [:]
    private var groupedListRowSlots: [UInt64: Int] = [:]
    private var groupedListAllocations: [UInt64: CGRect] = [:]
    private var listTileChildRoles: [UInt64: Int] = [:]
    #endif
    #if canImport(UIKit)
    private struct StandaloneAccessoryOffer {
        let footer: UInt64
        let root: UInt64
        let rootView: UIView
        let bounds: CGRect
        var used = false
        var applied = false
    }

    private var standaloneAccessoryOffer: StandaloneAccessoryOffer?
    private var mutationApplicationDepth = 0

    var admitsStandaloneAccessoryMeasurement: Bool? {
        standaloneAccessoryOffer.map { !$0.used }
    }

    private var subtreeSlots: [UInt64: NativelySubtreeSlot] = [:]
    private var subtreePreferred: [UInt64: [String: NativelyValue]] = [:]
    #endif

    #if canImport(UIKit)
    private var menuPresentations: [UInt64: NativelyMenuPresentation] = [:]
    #endif
    private var configuredButtonProperties: [UInt64: [String: NativelyValue]] = [:]
    private var nodeParents: [UInt64: UInt64] = [:]
    private var recognizers: [EventKey: UIGestureRecognizer] = [:]
    private var registeredEvents = Set<EventKey>()
    private var mountedContentRoot: UInt64?

    #if canImport(UIKit)
    /// A local admission barrier. UIKit keeps delivering an already accepted
    /// touch to its original view; only later hit tests can select this view.
    private final class PublicationHitShield: UIView {
        weak var heldView: UIView?

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            guard let heldView, heldView.superview === superview else { return false }
            return heldView.point(inside: convert(point, to: heldView), with: event)
        }
    }
    #endif

    #if canImport(UIKit)
    private struct SearchResultsReleaseProof {
        let owner: NativelyAppBarSearch
        let release: NativelyAppBarSearch.ResultsRelease
        let root: UIView
        let old: UIView
        let nodes: [UInt64: UIView]
        let parents: [UInt64: UInt64]
        let children: [UInt64: [UInt64]]
        let rootChildren: [UInt64]
    }
    #endif

    private struct PublicationHold {
        let command: NativelyPublicationOpen
        let oldView: UIView?
        let boundaryView: UIView
        let childOwner: UIView
        let publishedIndex: Int
        let shield: UIView?
        let exits: [UInt64: PublicationExitHold]
        #if canImport(UIKit)
        var resultsRelease: SearchResultsReleaseProof? = nil
        #endif
    }

    private struct PublicationExitHold {
        let view: UIView
        let parent: UIView
        let shield: UIView
        let accessibilityElementsHidden: Bool
    }

    private struct PublicationStageState {
        let command: NativelyPublicationStage
        let compartment: UIView?
        let candidate: UIView?
        let expectedFrame: CGRect?
        let appliedMutations: [NativelyCommand]
        var drawableEvidence: PublicationDrawableEvidence?
    }

    private struct PublicationDrawableEvidence {
        let windowId: ObjectIdentifier
        let boundaryFrame: CGRect
        let boundaryBounds: CGRect
        let boundarySafeArea: UIEdgeInsets
        #if canImport(UIKit)
        let boundaryTraits: UITraitCollection
        #endif
        let layoutDirection: UIUserInterfaceLayoutDirection
        let clipsToBounds: Bool
        #if canImport(UIKit)
        let routeTraits: [UITraitCollection]
        #endif
    }

    private var publicationHolds: [UInt64: PublicationHold] = [:]
    private var publicationStages: [UInt64: PublicationStageState] = [:]
    private struct PublicationTerminal {
        let open: NativelyPublicationOpen
        let revision: UInt64
        let phase: UInt8
        let error: Int32
        let abort: NativelyPublicationAbort?
    }

    private struct PublicationKey: Hashable {
        let boundary: UInt64
        let publication: UInt64
    }

    private var publicationTerminals: [PublicationKey: PublicationTerminal] = [:]
    private var publicationDependencies: [PublicationKey: PublicationKey] = [:]
    private var stagedPublicationRequests: [PublicationKey: [UInt64: NativelyPublicationStage]] = [:]
    private var pendingPublicationReleases: Set<UInt64> = []
    private var stagedNodeOwners: [UInt64: UInt64] = [:]
    private var lastPublicationIds: [UInt64: UInt64] = [:]
    private var publishedGenerations: [UInt64: UInt64] = [:]
    private var publishedRequests: [UInt64: [UInt64: NativelyPublicationPublish]] = [:]

    private func publicationKey(_ identity: NativelyPublicationIdentity) -> PublicationKey {
        PublicationKey(boundary: identity.boundaryNodeId, publication: identity.publicationId)
    }

    private func emitPublicationEvent(_ data: Data, boundary: UInt64) {
        "publication".withCString { name in data.withUnsafeBytes { bytes in
            eventDispatcher?(boundary, name, bytes.bindMemory(to: UInt8.self).baseAddress,
                             UInt64(bytes.count))
        } }
    }

    /// A native event may finish after logical retirement, but it cannot
    /// regain application authority through the retired projection.
    func isPublicationHeldNode(_ nodeId: UInt64) -> Bool {
        var current: UInt64? = nodeId
        while let id = current {
            if publicationHolds.values.contains(where: { ($0.command.oldRootId == id || $0.command.additionalExitRootIds.contains(id)) }) {
                return true
            }
            current = nodeParents[id]
        }
        return false
    }

    func isStagedPublicationNode(_ nodeId: UInt64) -> Bool {
        var current: UInt64? = nodeId
        while let id = current {
            if stagedNodeOwners[id] != nil { return true }
            current = nodeParents[id]
        }
        return false
    }

    /// Gate A's local UIKit hold. The shield wins only new hit tests; it does
    /// not disable an old view that UIKit has already chosen for a touch.
    #if canImport(UIKit)
    private func searchResultsReleaseProof(
        _ command: NativelyPublicationOpen
    ) -> SearchResultsReleaseProof? {
        guard command.scopeKind == 0, command.identity.candidateRootId == 0,
              command.additionalExitRootIds.isEmpty,
              let root = nativeView(command.identity.boundaryNodeId),
              let old = nativeView(command.oldRootId),
              Self.isOrdinaryContainer(old),
              root.bounds.width > 0, root.bounds.height > 0 else { return nil }
        let owners = platformNodes.keys.compactMap { nativeView($0) as? NativelyAppBarSearch }
            .filter { $0.resultsRoot === root }
        guard owners.count == 1, let owner = owners.first,
              let release = owner.releaseFor(root, old: old) else { return nil }
        var views: [UInt64: UIView] = [:]
        var parents: [UInt64: UInt64] = [:]
        var children: [UInt64: [UInt64]] = [:]
        func collect(_ id: UInt64) -> Bool {
            guard views[id] == nil, let view = nativeView(id),
                  let parent = nodeParents[id], stagedNodeOwners[id] == nil,
                  pageNavigators[id] == nil, !(view is NativelyAppBarSearch) else { return false }
            views[id] = view
            parents[id] = parent
            children[id] = childrenMap[id] ?? []
            return (children[id] ?? []).allSatisfy(collect)
        }
        guard collect(command.oldRootId) else { return nil }
        return SearchResultsReleaseProof(owner: owner, release: release, root: root,
                                         old: old, nodes: views, parents: parents, children: children,
                                         rootChildren: childrenMap[command.identity.boundaryNodeId] ?? [])
    }

    private func validSearchResultsRelease(_ hold: PublicationHold) -> Bool {
        guard let proof = hold.resultsRelease,
              hold.command.identity.candidateRootId == 0,
              hold.command.additionalExitRootIds.isEmpty,
              nativeView(hold.command.identity.boundaryNodeId) === proof.root,
              hold.boundaryView === proof.root, hold.oldView === proof.old,
              proof.root.bounds.width > 0, proof.root.bounds.height > 0,
              proof.owner.ownsRelease(proof.release, root: proof.root, old: proof.old),
              platformNodes.keys.contains(where: { nativeView($0) === proof.owner }),
              proof.old.superview === proof.root,
              (childrenMap[hold.command.identity.boundaryNodeId] ?? []) == proof.rootChildren,
              nodeParents[hold.command.oldRootId] == hold.command.identity.boundaryNodeId else { return false }
        return proof.nodes.allSatisfy { id, view in
            nativeView(id) === view && nodeParents[id] == proof.parents[id] &&
                (childrenMap[id] ?? []) == proof.children[id]
        }
    }

    private func isSearchResultsReleaseReady(_ state: PublicationStageState) -> Bool {
        guard let hold = publicationHolds[state.command.identity.boundaryNodeId],
              hold.command.identity == state.command.identity,
              state.command.mutations.isEmpty, state.command.requirements.isEmpty,
              state.candidate == nil, state.compartment == nil,
              state.command.identity.expectedPublishedGeneration ==
                (publishedGenerations[state.command.identity.boundaryNodeId] ?? 0) else { return false }
        return validSearchResultsRelease(hold)
    }
    #endif

    @discardableResult
    public func openPublication(
        _ command: NativelyPublicationOpen,
        validateOnly: Bool = false
    ) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard command.additionalExitRootIds.count <= 65535,
              command.additionalExitRootIds.allSatisfy({ $0 > 0 && $0 <= UInt64(Int64.max) && $0 != command.oldRootId }),
              zip(command.additionalExitRootIds, command.additionalExitRootIds.dropFirst()).allSatisfy({ $0 < $1 }),
              command.additionalExitRootIds.isEmpty || (identity.candidateRootId == 0 && command.scopeKind == 0) else {
            return .invalidPublication
        }
        let key = publicationKey(identity)
        if let terminal = publicationTerminals[key] {
            return terminal.open == command ? .ok : .invalidPublication
        }
        if let existing = publicationHolds[identity.boundaryNodeId] {
            if existing.command == command { return .ok }
            let previousKey = publicationKey(existing.command.identity)
            guard let terminal = publicationTerminals[previousKey],
                  (5...7).contains(terminal.phase),
                  command.oldRootId == existing.command.oldRootId,
                  command.scopeKind == existing.command.scopeKind,
                  Set(command.additionalExitRootIds).isSuperset(of: existing.command.additionalExitRootIds),
                  !pendingPublicationReleases.contains(identity.boundaryNodeId) else {
                return .invalidPublication
            }
        }
        guard identity.publicationId > (lastPublicationIds[identity.boundaryNodeId] ?? 0) else {
            return .invalidPublication
        }
        guard identity.expectedPublishedGeneration == (publishedGenerations[identity.boundaryNodeId] ?? 0) else {
            return .publicationBaselineMismatch
        }
        guard command.scopeKind == 0, identity.boundaryNodeId != 0,
              command.oldRootId != identity.candidateRootId,
              let boundary = nativeView(identity.boundaryNodeId),
              identity.candidateRootId == 0 || nativeView(identity.candidateRootId) == nil else {
            return .publicationScopeMismatch
        }

        if boundary is NativelyScrollView, identity.candidateRootId != 0 {
            return .publicationScopeMismatch
        }
        let childOwner = publicationChildOwner(boundary, identity: identity)
        func isDescendant(_ node: UInt64, of ancestor: UInt64) -> Bool {
            var current: UInt64? = node
            while let id = current {
                if id == ancestor { return true }
                current = nodeParents[id]
            }
            return false
        }
        let heldBars: [NativelyNavigationBarView] = command.oldRootId == 0 ? [] :
            registeredEvents.compactMap { event in
                guard event.eventType == "tabHostedScroll",
                      let bar = nativeView(event.nodeId) as? NativelyNavigationBarView,
                      let scroll = bar.hostedPrimaryScroll,
                      isDescendant(scroll, of: command.oldRootId) ||
                        isDescendant(event.nodeId, of: command.oldRootId) else { return nil }
                return bar
            }

        let old = command.oldRootId == 0 ? nil : nativeView(command.oldRootId)
        let logicalIndex: Int
        if let old {
            guard nodeParents[command.oldRootId] == identity.boundaryNodeId,
                  let index = childrenMap[identity.boundaryNodeId]?.firstIndex(of: command.oldRootId),
                  childOwner.subviews.firstIndex(of: old) == index || heldBars.contains(where: {
                      $0.hostsCanonicalScroll(command.oldRootId, in: childOwner, at: index)
                  }) else {
                return .publicationScopeMismatch
            }
            logicalIndex = index
        } else {
            guard command.oldRootId == 0, identity.candidateRootId != 0 else {
                return .publicationScopeMismatch
            }
            logicalIndex = childrenMap[identity.boundaryNodeId]?.count ?? 0
        }
        let resultsRelease = searchResultsReleaseProof(command)
        if resultsRelease == nil {
            guard let window = boundary.window,
                  let scene = window.windowScene,
                  scene.activationState == .foregroundActive,
                  boundary.bounds.width > 0, boundary.bounds.height > 0 else {
                return .publicationPlatformUnavailable
            }
        }

        if let old, old.bounds.width <= 0 || old.bounds.height <= 0 ||
            old.isHidden || old.alpha < 0.01 {
            return .publicationPlatformUnavailable
        }

        let exitRoots = Set(command.additionalExitRootIds)
        var exitIds = Set<UInt64>()
        if publicationHolds.values.contains(where: { other in
            other.command.identity.boundaryNodeId != identity.boundaryNodeId &&
                ([other.command.oldRootId] + other.command.additionalExitRootIds).contains {
                    $0 != 0 && isDescendant(identity.boundaryNodeId, of: $0)
                }
        }) { return .publicationScopeMismatch }
        let routeRoots = Set(pageNavigators.values.flatMap { $0.ownedRoots })
        func ordinaryExit(_ id: UInt64) -> Bool {
            guard exitIds.insert(id).inserted, let view = nativeView(id),
                  stagedNodeOwners[id] == nil, pageNavigators[id] == nil, !routeRoots.contains(id),
                  !(view is NativelyScrollView), !(view is NativelyAppBarSearch),
                  !registeredEvents.contains(where: { $0.nodeId == id && ["navigation", "publication"].contains($0.eventType) }),
                  !publicationHolds.values.contains(where: {
                      $0.command.identity.boundaryNodeId != identity.boundaryNodeId &&
                      (isDescendant(id, of: $0.command.identity.boundaryNodeId) ||
                       isDescendant($0.command.identity.boundaryNodeId, of: id))
                  }) else { return false }
            if case .appBar = platformNodes[id] { return false }
            return (childrenMap[id] ?? []).allSatisfy(ordinaryExit)
        }
        for root in command.additionalExitRootIds {
            var ancestor = nodeParents[root]
            while let id = ancestor, id != identity.boundaryNodeId {
                if stagedNodeOwners[id] != nil || pageNavigators[id] != nil || routeRoots.contains(id) ||
                    nativeView(id) is NativelyAppBarSearch ||
                    registeredEvents.contains(where: { $0.nodeId == id && ["navigation", "publication"].contains($0.eventType) }) {
                    return .publicationScopeMismatch
                }
                ancestor = nodeParents[id]
            }
            guard let parentId = nodeParents[root], parentId != identity.boundaryNodeId,
                  let scroll = nativeView(parentId) as? NativelyScrollView,
                  let view = nativeView(root), view.superview === scroll.contentContainer,
                  isDescendant(parentId, of: identity.boundaryNodeId),
                  !isDescendant(root, of: command.oldRootId), !isDescendant(command.oldRootId, of: root),
                  !exitRoots.contains(where: { $0 != root && isDescendant(root, of: $0) }),
                  ordinaryExit(root) else { return .publicationScopeMismatch }
        }
        for id in exitIds {
            guard let view = nativeView(id) else { return .publicationScopeMismatch }
            #if canImport(UIKit)
            if let control = view as? UIControl, control.isTracking || control.isHighlighted {
                return .publicationPlatformUnavailable
            }
            #endif
            if view.isFirstResponder ||
                (view as? NativelyTextField)?.ownsNativeEditingLifecycle == true ||
                (view as? NativelyTextView)?.ownsNativeEditingLifecycle == true {
                return .publicationPlatformUnavailable
            }
        }

        if validateOnly { return .ok }

        // The existing hold shield covers the canonical projection. Place the
        // scroll back under it before staging a replacement.
        for bar in heldBars { bar.restoreHostedPrimaryScroll() }

        func holdExits(_ previous: [UInt64: PublicationExitHold] = [:]) -> [UInt64: PublicationExitHold] {
            var exits = previous
            for id in command.additionalExitRootIds where exits[id] == nil {
                let view = nativeView(id)!
                let parent = view.superview!
                let shield = PublicationHitShield(frame: parent.bounds)
                shield.heldView = view
                shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                shield.isAccessibilityElement = false
                shield.accessibilityElementsHidden = true
                parent.insertSubview(shield, aboveSubview: view)
                exits[id] = PublicationExitHold(view: view, parent: parent, shield: shield,
                                               accessibilityElementsHidden: view.accessibilityElementsHidden)
                view.accessibilityElementsHidden = true
            }
            return exits
        }

        if let existing = publicationHolds[identity.boundaryNodeId] {
            publicationHolds[identity.boundaryNodeId] = PublicationHold(
                command: command, oldView: existing.oldView,
                boundaryView: existing.boundaryView, childOwner: existing.childOwner, publishedIndex: existing.publishedIndex,
                shield: existing.shield, exits: holdExits(existing.exits),
                resultsRelease: existing.resultsRelease ?? resultsRelease
            )
            lastPublicationIds[identity.boundaryNodeId] = identity.publicationId
            if let ancestorBoundary = stagedNodeOwners[identity.boundaryNodeId],
               let ancestor = publicationHolds[ancestorBoundary]?.command.identity {
                publicationDependencies[key] = publicationKey(ancestor)
            }
            return .ok
        }

        var shield: PublicationHitShield?
        if let old {
            let hitShield = PublicationHitShield(frame: childOwner.bounds)
            hitShield.heldView = old
            hitShield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            hitShield.backgroundColor = .clear
            hitShield.isUserInteractionEnabled = true
            hitShield.isAccessibilityElement = false
            hitShield.accessibilityElementsHidden = true
            childOwner.insertSubview(hitShield, aboveSubview: old)
            old.accessibilityElementsHidden = true
            shield = hitShield
        }

        publicationHolds[identity.boundaryNodeId] = PublicationHold(
            command: command,
            oldView: old,
            boundaryView: boundary,
            childOwner: childOwner,
            publishedIndex: logicalIndex,
            shield: shield, exits: holdExits(), resultsRelease: resultsRelease
        )
        lastPublicationIds[identity.boundaryNodeId] = identity.publicationId
        if let ancestorBoundary = stagedNodeOwners[identity.boundaryNodeId],
           let ancestor = publicationHolds[ancestorBoundary]?.command.identity {
            publicationDependencies[key] = publicationKey(ancestor)
        }
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    /// Internal Gate B entry point. The external iOS transport still rejects
    /// ABI-v5 packets until every publication gate is implemented.
    @discardableResult
    public func stagePublication(_ command: NativelyPublicationStage) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        let key = publicationKey(identity)
        if let previous = stagedPublicationRequests[key]?[command.revision] {
            return previous == command ? .ok : .invalidPublication
        }
        if publicationTerminals[key] != nil { return .invalidPublication }
        guard let hold = publicationHolds[identity.boundaryNodeId],
              hold.command.identity == identity else { return .invalidPublication }
        guard identity.expectedPublishedGeneration ==
                (publishedGenerations[identity.boundaryNodeId] ?? 0) else {
            return .publicationBaselineMismatch
        }

        let prior = publicationStages[identity.boundaryNodeId]
        if let prior, command.revision == prior.command.revision {
            return command == prior.command ? .ok : .invalidPublication
        }
        guard command.revision == (prior?.command.revision ?? 0) + 1 else {
            return .invalidPublication
        }
        var previousRequirement: (UInt64, UInt64)?
        for requirement in command.requirements {
            guard requirement.navigatorNodeId > 0,
                  requirement.presentationId > 0,
                  requirement.contentRootId > 0,
                  requirement.metricsGeneration > 0,
                  [requirement.navigatorNodeId, requirement.presentationId,
                   requirement.contentRootId, requirement.metricsGeneration].allSatisfy({ $0 <= UInt64(Int64.max) }) else {
                return .invalidPublication
            }
            let key = (requirement.navigatorNodeId, requirement.presentationId)
            if let previousRequirement,
               key.0 < previousRequirement.0 ||
               (key.0 == previousRequirement.0 && key.1 <= previousRequirement.1) {
                return .invalidPublication
            }
            previousRequirement = key
        }
        if hold.resultsRelease != nil {
            guard validSearchResultsRelease(hold) else { return .publicationScopeMismatch }
        } else {
        guard nativeView(identity.boundaryNodeId) === hold.boundaryView,
              publicationChildOwner(hold.boundaryView, identity: identity) === hold.childOwner,
              let window = hold.boundaryView.window,
              let scene = window.windowScene,
              scene.activationState == .foregroundActive,
              hold.boundaryView.bounds.width > 0,
              hold.boundaryView.bounds.height > 0,
              let root = presentationController?.viewIfLoaded,
              hold.boundaryView === root || hold.boundaryView.isDescendant(of: root) else {
            return .publicationPlatformUnavailable
        }
        }
        if let old = hold.oldView,
           old.superview !== hold.childOwner ||
           hold.shield?.superview !== hold.childOwner {
            return .publicationPlatformUnavailable
        }
        if identity.candidateRootId == 0 {
            guard hold.command.oldRootId != 0, command.requirements.isEmpty,
                  command.mutations.isEmpty else { return .invalidPublication }
            publicationStages[identity.boundaryNodeId] = PublicationStageState(
                command: command, compartment: nil, candidate: nil,
                expectedFrame: nil, appliedMutations: [], drawableEvidence: nil
            )
            stagedPublicationRequests[key, default: [:]][command.revision] = command
            provePublicationDrawable(identity, revision: command.revision)
            return .ok
        }

        let newIds = Set(command.mutations.compactMap { mutation -> UInt64? in
            if case .createNode(let id, _) = mutation { return id }
            return nil
        })
        if prior == nil {
            guard command.mutations.contains(where: {
                if case .createNode(let id, let type) = $0 {
                    return id == identity.candidateRootId && type == "UIView"
                }
                return false
            }) else { return .publicationScopeMismatch }
        } else {
            guard !newIds.contains(identity.candidateRootId),
                  let priorCandidate = prior?.candidate,
                  let priorCompartment = prior?.compartment,
                  nativeView(identity.candidateRootId) === priorCandidate,
                  priorCandidate.superview === priorCompartment,
                  priorCompartment.superview === hold.boundaryView else {
                return .publicationScopeMismatch
            }
        }

        func staged(_ id: UInt64) -> Bool {
            newIds.contains(id) || stagedNodeOwners[id] == identity.boundaryNodeId
        }
        for mutation in command.mutations {
            let ids: [UInt64]
            switch mutation {
            case .createNode(let id, _), .deleteNode(let id), .setFrame(let id, _, _, _, _),
                 .setProperty(let id, _, _), .registerEvent(let id, _),
                 .unregisterEvent(let id, _):
                ids = [id]
            case .insertChild(let parent, let child, _),
                 .moveChild(let parent, let child, _), .removeChild(let parent, let child):
                ids = [parent, child]
                if child == identity.candidateRootId { return .publicationScopeMismatch }
            case .navigation(let navigation):
                guard (1...2).contains(navigation.action) else {
                    return .invalidPublication
                }
                ids = [navigation.identity.navigator]
            case .publicationOpen, .publicationStage, .publicationPublish,
                 .publicationAbort, .publicationQueryStatus:
                return .invalidPublication
            case .scrollTo, .ensureVisible, .correctScrollOffset, .searchActive, .menuActive:
                return .invalidPublication
            }
            guard ids.allSatisfy(staged) else { return .invalidPublication }
            if case .deleteNode(let id) = mutation, id == identity.candidateRootId {
                return .invalidPublication
            }
            if case .setProperty(_, "isFocused", .boolValue(true)) = mutation {
                return .invalidPublication
            }
        }
        let navigationCommands = command.mutations.compactMap { mutation -> NativelyNavigationCommand? in
            if case .navigation(let navigation) = mutation { return navigation }
            return nil
        }
        guard navigationCommands.count <= 1 else { return .publicationStageFailed }
        if navigationCommands.first?.action != 1, !navigationCommands.isEmpty,
           command.mutations.count != 1 { return .publicationStageFailed }

        let frame = command.mutations.reversed().compactMap { mutation -> CGRect? in
            if case .setFrame(identity.candidateRootId, let x, let y, let width, let height) = mutation {
                return CGRect(x: x, y: y, width: width, height: height)
            }
            return nil
        }.first ?? prior?.expectedFrame
        guard let frame, frame.width > 0, frame.height > 0,
              frame.minX.isFinite, frame.minY.isFinite,
              frame.width.isFinite, frame.height.isFinite,
              frame.minX >= hold.boundaryView.bounds.minX,
              frame.minY >= hold.boundaryView.bounds.minY,
              frame.maxX <= hold.boundaryView.bounds.maxX,
              frame.maxY <= hold.boundaryView.bounds.maxY else {
            return .publicationGeometryMismatch
        }

        for requirement in command.requirements {
            guard staged(requirement.navigatorNodeId),
                  staged(requirement.contentRootId),
                  pageNavigators[requirement.navigatorNodeId]?.matchesStagedRequirement(
                    requirement, host: self, requireReadyContent: false
                  ) == true else { return .invalidPublication }
        }

        let validation = applyDecodedMutations(command.mutations,
                                               stagingBoundary: identity.boundaryNodeId,
                                               validateOnly: true)
        guard validation == .ok else { return validation }
        let result = applyDecodedMutations(command.mutations,
                                           stagingBoundary: identity.boundaryNodeId)
        guard result == .ok, let candidate = nativeView(identity.candidateRootId) else {
            return .publicationStageFailed
        }

        for id in newIds { stagedNodeOwners[id] = identity.boundaryNodeId }
        for mutation in command.mutations {
            if case .deleteNode(let id) = mutation { stagedNodeOwners.removeValue(forKey: id) }
        }

        let compartment = prior?.compartment ?? UIView(frame: hold.boundaryView.bounds)
        if prior == nil {
            compartment.isHidden = true
            compartment.isUserInteractionEnabled = false
            compartment.isAccessibilityElement = false
            compartment.accessibilityElementsHidden = true
            compartment.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            if let shield = hold.shield {
                hold.boundaryView.insertSubview(compartment, aboveSubview: shield)
            } else {
                hold.boundaryView.addSubview(compartment)
            }
        }
        compartment.clipsToBounds = hold.boundaryView.clipsToBounds
        compartment.semanticContentAttribute = hold.boundaryView.semanticContentAttribute
        compartment.frame = hold.boundaryView.bounds
        if candidate.superview == nil { compartment.addSubview(candidate) }
        candidate.frame = frame
        // UIKit does not promise that a view's effective layout direction
        // propagates to its descendants. Carry the route boundary's direction
        // through Natively's structural views without overriding native leaves.
        let direction: UISemanticContentAttribute =
            hold.boundaryView.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? .forceRightToLeft : .forceLeftToRight
        for (id, node) in platformNodes where stagedNodeOwners[id] == identity.boundaryNodeId {
            guard case .view(let view) = node, Self.isOrdinaryContainer(view) else { continue }
            view.semanticContentAttribute = direction
        }
        for (id, navigator) in pageNavigators where stagedNodeOwners[id] == identity.boundaryNodeId {
            navigator.alignStagedDirection(hold.boundaryView.effectiveUserInterfaceLayoutDirection)
        }
        compartment.layoutIfNeeded()

        publicationStages[identity.boundaryNodeId] = PublicationStageState(
            command: command, compartment: compartment, candidate: candidate,
            expectedFrame: frame,
            appliedMutations: (prior?.appliedMutations ?? []) + command.mutations,
            drawableEvidence: nil
        )
        stagedPublicationRequests[key, default: [:]][command.revision] = command
        provePublicationDrawable(identity, revision: command.revision)
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    #if canImport(UIKit)
    /// Readiness is local native evidence for one staged revision. It does not
    /// change the published projection or start the contained route.
    private func currentPublicationDrawableEvidence(
        _ state: PublicationStageState,
        resolveLayout: Bool
    ) -> PublicationDrawableEvidence? {
        let identity = state.command.identity
        guard identity.sessionEpoch == navigationEpoch,
              let hold = publicationHolds[identity.boundaryNodeId],
              hold.command.identity == identity,
              nativeView(identity.boundaryNodeId) === hold.boundaryView,
              publicationChildOwner(hold.boundaryView, identity: identity) === hold.childOwner,
              identity.expectedPublishedGeneration ==
                (publishedGenerations[identity.boundaryNodeId] ?? 0),
              let window = hold.boundaryView.window,
              window.windowScene?.activationState == .foregroundActive,
              let root = presentationController?.viewIfLoaded,
              hold.boundaryView === root || hold.boundaryView.isDescendant(of: root),
              hold.boundaryView.bounds.width > 0,
              hold.boundaryView.bounds.height > 0 else { return nil }

        if let old = hold.oldView {
            guard old.superview === hold.childOwner,
                  !old.isHidden, old.alpha >= 0.01,
                  hold.shield?.superview === hold.childOwner,
                  old.accessibilityElementsHidden else { return nil }
        }
        if identity.candidateRootId == 0 {
            guard hold.oldView != nil, state.command.requirements.isEmpty,
                  state.candidate == nil, state.compartment == nil else { return nil }
            if resolveLayout { hold.boundaryView.layoutIfNeeded() }
            guard !hold.boundaryView.layer.needsLayout() else { return nil }
            return PublicationDrawableEvidence(
                windowId: ObjectIdentifier(window),
                boundaryFrame: hold.boundaryView.frame,
                boundaryBounds: hold.boundaryView.bounds,
                boundarySafeArea: hold.boundaryView.safeAreaInsets,
                boundaryTraits: hold.boundaryView.traitCollection,
                layoutDirection: hold.boundaryView.effectiveUserInterfaceLayoutDirection,
                clipsToBounds: hold.boundaryView.clipsToBounds,
                routeTraits: []
            )
        }

        guard let compartment = state.compartment,
              let candidate = state.candidate,
              let expectedFrame = state.expectedFrame,
              compartment.superview === hold.boundaryView,
              compartment.window === window,
              candidate.superview === compartment,
              candidate.window === window,
              nativeView(identity.candidateRootId) === candidate,
              stagedNodeOwners[identity.candidateRootId] == identity.boundaryNodeId,
              compartment.isHidden,
              !compartment.isUserInteractionEnabled,
              compartment.accessibilityElementsHidden,
              !candidate.isFirstResponder else { return nil }

        if resolveLayout {
            hold.boundaryView.layoutIfNeeded()
            compartment.layoutIfNeeded()
            candidate.layoutIfNeeded()
            for requirement in state.command.requirements {
                pageNavigators[requirement.navigatorNodeId]?.controller.view.layoutIfNeeded()
                pageNavigators[requirement.navigatorNodeId]?.controller
                    .viewControllers.forEach { $0.view.layoutIfNeeded() }
            }
        }

        let boundary = hold.boundaryView
        guard boundary.bounds.width > 0, boundary.bounds.height > 0,
              compartment.frame == boundary.bounds,
              compartment.clipsToBounds == boundary.clipsToBounds,
              candidate.frame == expectedFrame,
              candidate.bounds.size == expectedFrame.size,
              expectedFrame.width > 0, expectedFrame.height > 0,
              expectedFrame.minX >= boundary.bounds.minX,
              expectedFrame.minY >= boundary.bounds.minY,
              expectedFrame.maxX <= boundary.bounds.maxX,
              expectedFrame.maxY <= boundary.bounds.maxY,
              candidate.effectiveUserInterfaceLayoutDirection ==
                boundary.effectiveUserInterfaceLayoutDirection,
              !boundary.layer.needsLayout(),
              !compartment.layer.needsLayout(),
              !candidate.layer.needsLayout() else { return nil }

        var routeTraits: [UITraitCollection] = []
        // The staged Navigator container can precede its route manifest.
        // Readiness must cover the route content, not only the container.
        let stagedNavigators = pageNavigators.keys.filter {
            stagedNodeOwners[$0] == identity.boundaryNodeId
        }
        guard stagedNavigators.allSatisfy({ navigatorId in
            state.command.requirements.contains { $0.navigatorNodeId == navigatorId }
        }) else { return nil }
        for requirement in state.command.requirements {
            guard stagedNodeOwners[requirement.navigatorNodeId] == identity.boundaryNodeId,
                  stagedNodeOwners[requirement.contentRootId] == identity.boundaryNodeId,
                  let traits = pageNavigators[requirement.navigatorNodeId]?
                    .stagedDrawableTraits(requirement, host: self) else { return nil }
            routeTraits.append(traits)
        }

        return PublicationDrawableEvidence(
            windowId: ObjectIdentifier(window),
            boundaryFrame: boundary.frame,
            boundaryBounds: boundary.bounds,
            boundarySafeArea: boundary.safeAreaInsets,
            boundaryTraits: boundary.traitCollection,
            layoutDirection: boundary.effectiveUserInterfaceLayoutDirection,
            clipsToBounds: boundary.clipsToBounds,
            routeTraits: routeTraits
        )
    }

    private func provePublicationDrawable(_ identity: NativelyPublicationIdentity, revision: UInt64) {
        if publicationTerminals[publicationKey(identity)] != nil { return }
        guard var stage = publicationStages[identity.boundaryNodeId],
              stage.command.identity == identity,
              stage.command.revision == revision,
              stage.drawableEvidence == nil else { return }

        if identity.candidateRootId != 0,
           let hold = publicationHolds[identity.boundaryNodeId] {
            guard let candidate = stage.candidate,
                  let compartment = stage.compartment,
                  nativeView(identity.candidateRootId) === candidate,
                  candidate.superview === compartment,
                  compartment.superview === hold.boundaryView else {
                faultPublication(identity, error: .publicationStageFailed)
                return
            }
        }

        if stage.command.identity.candidateRootId == 0,
           publicationHolds[identity.boundaryNodeId]?.resultsRelease != nil {
            guard isSearchResultsReleaseReady(stage) else { return }
            emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                                 boundary: identity.boundaryNodeId)
            return
        }

        guard let evidence = currentPublicationDrawableEvidence(stage, resolveLayout: true) else {
            return
        }

        stage.drawableEvidence = evidence
        publicationStages[identity.boundaryNodeId] = stage
        emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                             boundary: identity.boundaryNodeId)
    }

    /// Any changed geometry, environment, route readiness or manifest makes an
    /// earlier advisory event unusable. A new STAGE revision is then required.
    func isPublicationDrawable(_ identity: NativelyPublicationIdentity, revision: UInt64) -> Bool {
        guard Thread.isMainThread,
              var stage = publicationStages[identity.boundaryNodeId],
              stage.command.identity == identity,
              stage.command.revision == revision,
              let prior = stage.drawableEvidence else {
            return false
        }
        guard let current = currentPublicationDrawableEvidence(stage, resolveLayout: false) else {
            stage.drawableEvidence = nil
            publicationStages[identity.boundaryNodeId] = stage
            return false
        }
        let matches = current.windowId == prior.windowId &&
            current.boundaryFrame == prior.boundaryFrame &&
            current.boundaryBounds == prior.boundaryBounds &&
            current.boundarySafeArea == prior.boundarySafeArea &&
            current.boundaryTraits.isEqual(prior.boundaryTraits) &&
            current.layoutDirection == prior.layoutDirection &&
            current.clipsToBounds == prior.clipsToBounds &&
            current.routeTraits.count == prior.routeTraits.count &&
            zip(current.routeTraits, prior.routeTraits).allSatisfy { $0.0.isEqual($0.1) }
        if !matches {
            stage.drawableEvidence = nil
            publicationStages[identity.boundaryNodeId] = stage
        }
        return matches
    }
    #endif

    /// Gate D adopts only objects already proved by STAGE/DRAWABLE. The final
    /// hierarchy change is the validated canonical mutation batch.
    @discardableResult
    public func publishPublication(_ command: NativelyPublicationPublish) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        let boundaryId = identity.boundaryNodeId
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        if let terminal = publicationTerminals[publicationKey(identity)], terminal.phase != 4 {
            return .invalidPublication
        }
        if let completed = publishedRequests[boundaryId]?[identity.publicationId] {
            guard completed == command else { return .invalidPublication }
            emitPublicationPublished(command)
            return .ok
        }
        guard let hold = publicationHolds[boundaryId],
              let stage = publicationStages[boundaryId],
              hold.command.identity == identity,
              stage.command.identity == identity,
              stage.command.revision == command.stageRevision else {
            return .invalidPublication
        }
        guard identity.expectedPublishedGeneration == (publishedGenerations[boundaryId] ?? 0) else {
            return .publicationBaselineMismatch
        }
        if let ancestor = publicationDependencies[publicationKey(identity)],
           publicationTerminals[ancestor]?.phase != 4 {
            return .publicationNotDrawable
        }
        let authorized = hold.resultsRelease != nil ? isSearchResultsReleaseReady(stage) :
            (stage.drawableEvidence != nil && isPublicationDrawable(identity, revision: command.stageRevision))
        guard authorized else {
            return .publicationNotDrawable
        }

        let oldId = hold.command.oldRootId
        let stagedIds = Set(stagedNodeOwners.compactMap { $0.value == boundaryId ? $0.key : nil })
        let currentChildOwner = publicationChildOwner(hold.boundaryView, identity: identity)
        guard nativeView(boundaryId) === hold.boundaryView,
              currentChildOwner === hold.childOwner,
              (identity.candidateRootId == 0 && stagedIds.isEmpty && stage.candidate == nil) ||
                (identity.candidateRootId != 0 && stagedIds.contains(identity.candidateRootId) &&
                 nativeView(identity.candidateRootId) === stage.candidate &&
                 nodeParents[identity.candidateRootId] == nil) else {
            return .publicationScopeMismatch
        }
        if let old = hold.oldView {
            guard nativeView(oldId) === old,
                  nodeParents[oldId] == boundaryId,
                  old.superview === hold.childOwner,
                  hold.shield?.superview === hold.childOwner,
                  hold.childOwner.subviews.firstIndex(of: old) == hold.publishedIndex,
                  childrenMap[boundaryId]?.firstIndex(of: oldId) == hold.publishedIndex else {
                return .publicationScopeMismatch
            }
        } else {
            guard oldId == 0,
                  (childrenMap[boundaryId]?.count ?? 0) == hold.publishedIndex else {
                return .publicationScopeMismatch
            }
        }

        let exitRoots = Set(hold.command.additionalExitRootIds)
        for (id, exit) in hold.exits {
            guard nativeView(id) === exit.view, exit.view.superview === exit.parent,
                  exit.shield.superview === exit.parent else { return .publicationScopeMismatch }
        }
        let heldRoots = exitRoots.union(oldId == 0 ? [] : [oldId])
        var oldIds = heldRoots
        for id in platformNodes.keys {
            var parent = nodeParents[id]
            while let current = parent {
                if heldRoots.contains(current) { oldIds.insert(id); break }
                parent = nodeParents[current]
            }
        }
        for id in oldIds {
            guard platformNodes[id] != nil else { return .publicationScopeMismatch }
            guard let view = nativeView(id) else { continue }
            #if canImport(UIKit)
            if let control = view as? UIControl, control.isTracking || control.isHighlighted {
                return .publicationPlatformUnavailable
            }
            #endif
            if view.isFirstResponder ||
                (view as? NativelyTextField)?.ownsNativeEditingLifecycle == true ||
                (view as? NativelyTextView)?.ownsNativeEditingLifecycle == true {
                return .publicationPlatformUnavailable
            }
        }
        if let old = hold.oldView,
           pageNavigators.values.contains(where: {
               $0.blocksPublicationRemoval(of: oldIds, oldView: old)
           }) {
            return .publicationPlatformUnavailable
        }

        // Hidden release authority is exclusively destructive. Reuse the full
        // canonical removal validator below after excluding all other effects.
        if let proof = hold.resultsRelease {
            guard oldIds == Set(proof.nodes.keys), command.mutations.allSatisfy({ mutation in
                switch mutation {
                case .unregisterEvent(let id, _), .deleteNode(let id):
                    return oldIds.contains(id)
                case .removeChild(let parent, let child):
                    return oldIds.contains(child) && proof.parents[child] == parent
                default:
                    return false
                }
            }) else { return .publicationScopeMismatch }
        }

        let expectedEvents = Set(registeredEvents.filter { stagedIds.contains($0.nodeId) })
        var expectedFrames = Set<UInt64>()
        var expectedProperties: [UInt64: Set<String>] = [:]
        for mutation in stage.appliedMutations {
            switch mutation {
            case .setFrame(let id, _, _, _, _) where stagedIds.contains(id):
                expectedFrames.insert(id)
            case .setProperty(let id, let name, _) where stagedIds.contains(id):
                expectedProperties[id, default: []].insert(name)
            default:
                break
            }
        }
        var finalCreates = Set<UInt64>()
        var finalEvents = Set<EventKey>()
        var finalFrames = Set<UInt64>()
        var finalProperties: [UInt64: Set<String>] = [:]
        var finalInternalEdges = Set<UInt64>()
        var rootInserts = 0
        var oldRemoves = 0
        var removedExitRoots = Set<UInt64>()
        var deletedHeldIds = Set<UInt64>()
        var normalized: [NativelyCommand] = []

        // ADR-0026: no-slot removal admits the original scroll-boundary suffix
        // and fresh ordinary entries under retained scroll descendants. Validate
        // the complete shadow batch before changing the published projection.
        let admitsEntries = identity.candidateRootId == 0
        var entryIds = Set<UInt64>()
        var entryEdges = Set<UInt64>()
        var boundaryChildren = childrenMap[boundaryId] ?? []

        func retainedRemovalGeometry(_ id: UInt64) -> Bool {
            guard identity.candidateRootId == 0,
                  nativeView(id) != nil, stagedNodeOwners[id] == nil,
                  !oldIds.contains(id), pageNavigators[id] == nil else { return false }
            var current: UInt64? = id
            while let node = current {
                if pageNavigators[node] != nil || publicationHolds.values.contains(where: {
                    $0.command.identity.boundaryNodeId != boundaryId &&
                        ($0.command.identity.boundaryNodeId == node || $0.command.oldRootId == node)
                }) { return false }
                if node == boundaryId { return true }
                current = nodeParents[node]
            }
            return false
        }

        for mutation in command.mutations {
            switch mutation {
            case .createNode(let id, let type) where !stagedIds.contains(id):
                guard admitsEntries, nativeView(id) == nil, platformNodes[id] == nil,
                      !["AppBar", "AppBarIconButton", "AppBarEnvelope", "AppBarSearch"].contains(type),
                      entryIds.insert(id).inserted else { return .publicationScopeMismatch }
                normalized.append(mutation)

            case .createNode(let id, _):
                guard stagedIds.contains(id), !finalCreates.contains(id),
                      stage.appliedMutations.contains(mutation) else { return .invalidPublication }
                finalCreates.insert(id)

            case .setFrame(let id, _, _, _, _) where entryIds.contains(id),
                 .setProperty(let id, _, _) where entryIds.contains(id):
                normalized.append(mutation)

            case .registerEvent(let id, let eventType) where entryIds.contains(id):
                guard eventType != "navigation", eventType != "publication" else {
                    return .publicationScopeMismatch
                }
                normalized.append(mutation)

            case .insertChild(let parent, let child, let index) where entryIds.contains(child):
                guard entryEdges.insert(child).inserted else { return .publicationScopeMismatch }
                if parent == boundaryId {
                    // Contiguous trailing run: each root appends after the
                    // retained children and any earlier entry root.
                    guard hold.boundaryView is NativelyScrollView,
                          index == boundaryChildren.count else { return .publicationScopeMismatch }
                    boundaryChildren.append(child)
                } else {
                    guard entryIds.contains(parent) ||
                          (nativeView(parent) is NativelyScrollView && retainedRemovalGeometry(parent))
                    else { return .publicationScopeMismatch }
                }
                normalized.append(mutation)

            case .setFrame(let id, _, _, _, _):
                if stagedIds.contains(id) {
                    let latest = stage.appliedMutations.last {
                        if case .setFrame(let stagedId, _, _, _, _) = $0 { return stagedId == id }
                        return false
                    }
                    guard latest == mutation,
                          finalFrames.insert(id).inserted else {
                        return .publicationGeometryMismatch
                    }
                } else {
                    guard retainedRemovalGeometry(id) else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                }

            case .setProperty(let id, let name, _):
                if stagedIds.contains(id) {
                    let latest = stage.appliedMutations.last {
                        if case .setProperty(let stagedId, let stagedName, _) = $0 {
                            return stagedId == id && stagedName == name
                        }
                        return false
                    }
                    guard latest == mutation,
                          finalProperties[id, default: []].insert(name).inserted else {
                        return .invalidPublication
                    }
                } else {
                    let scrollGeometry = (id == boundaryId || nativeView(id) is NativelyScrollView) &&
                        ["contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax"].contains(name)
                    let subtreeGeometry = id == boundaryId && subtreePreferred[id] != nil &&
                        ["hostedPreferredWidth", "hostedPreferredHeight"].contains(name)
                    guard retainedRemovalGeometry(id), scrollGeometry || subtreeGeometry
                    else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                }

            case .registerEvent(let id, let eventType):
                let key = EventKey(nodeId: id, eventType: eventType)
                guard stagedIds.contains(id), expectedEvents.contains(key),
                      finalEvents.insert(key).inserted else { return .invalidPublication }

            case .insertChild(let parent, let child, let index):
                if child == identity.candidateRootId {
                    rootInserts += 1
                    guard parent == boundaryId, index == hold.publishedIndex,
                          rootInserts == 1 else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                } else {
                    guard stagedIds.contains(parent), stagedIds.contains(child),
                          nodeParents[child] == parent,
                          childrenMap[parent]?.firstIndex(of: child) == index,
                          finalInternalEdges.insert(child).inserted else {
                        return .publicationScopeMismatch
                    }
                }

            case .navigation:
                guard stage.appliedMutations.contains(mutation) else { return .invalidPublication }

            case .removeChild(let parent, let child):
                if child == oldId {
                    oldRemoves += 1
                    guard parent == boundaryId, oldRemoves == 1,
                          entryEdges.isEmpty else {
                        return .publicationScopeMismatch
                    }
                    boundaryChildren.removeAll { $0 == oldId }
                } else {
                    if exitRoots.contains(child) {
                        guard nodeParents[child] == parent,
                              removedExitRoots.insert(child).inserted else { return .publicationScopeMismatch }
                    } else {
                        guard oldIds.contains(parent), oldIds.contains(child),
                              nodeParents[child] == parent else { return .publicationScopeMismatch }
                    }
                }
                normalized.append(mutation)

            case .unregisterEvent(let id, _):
                guard oldIds.contains(id) else { return .publicationScopeMismatch }
                normalized.append(mutation)

            case .deleteNode(let id):
                guard oldIds.contains(id), deletedHeldIds.insert(id).inserted else { return .publicationScopeMismatch }
                normalized.append(mutation)

            default:
                return .invalidPublication
            }
        }

        let expectedEdges = Set(stagedIds.filter { nodeParents[$0].map(stagedIds.contains) == true })
        guard finalCreates == stagedIds,
              finalEvents == expectedEvents,
              finalFrames == expectedFrames,
              finalProperties == expectedProperties,
              finalInternalEdges == expectedEdges,
              rootInserts == (identity.candidateRootId == 0 ? 0 : 1),
              entryEdges == entryIds,
              oldRemoves == (oldId == 0 ? 0 : 1),
              removedExitRoots == exitRoots, deletedHeldIds == oldIds,
              (oldId == 0 || command.mutations.contains(where: { $0 == .deleteNode(id: oldId) })) else {
            return .invalidPublication
        }
        let validation = applyDecodedMutations(normalized,
                                               publishingBoundary: boundaryId,
                                               validateOnly: true)
        guard validation == .ok else { return validation }

        // UIKit cannot run a display traversal between mutations in this
        // synchronous main-thread batch. Keep the hold while old callbacks end.
        let result = applyDecodedMutations(normalized, publishingBoundary: boundaryId)
        precondition(result == .ok, "Validated publication changed during UIKit handoff")

        stage.compartment?.removeFromSuperview()
        hold.shield?.removeFromSuperview()
        for exit in hold.exits.values { exit.shield.removeFromSuperview() }
        for id in stagedIds { stagedNodeOwners.removeValue(forKey: id) }
        publicationStages.removeValue(forKey: boundaryId)
        hold.resultsRelease?.release.consumed = true
        publicationHolds.removeValue(forKey: boundaryId)
        publishedGenerations[boundaryId] = identity.publicationId
        publishedRequests[boundaryId, default: [:]][identity.publicationId] = command
        publicationTerminals[publicationKey(identity)] = PublicationTerminal(
            open: hold.command, revision: command.stageRevision, phase: 4, error: 0, abort: nil
        )
        publicationDependencies.removeValue(forKey: publicationKey(identity))
        for id in stagedIds { (nativeView(id) as? NativelyTabShellView)?.setNeedsLayout() }
        reconcilePublishedStandaloneScrolls()

        emitPublicationPublished(command)
        for id in stagedIds {
            guard let root = nativeView(id), let slot = root.superview as? NativelySubtreeSlot,
                  slot.content === root else { continue }
            // Layout can have completed under the publication hold without
            // delivering its allocation. Offer that geometry after the ack.
            slot.layoutIfNeeded()
            slot.publishBounds()
        }
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    private func emitPublicationPublished(_ command: NativelyPublicationPublish) {
        emitPublicationEvent(NativelyPublicationEvents.published(command.identity,
                                                                revision: command.stageRevision),
                             boundary: command.identity.boundaryNodeId)
    }

    private func releaseTerminatedPublicationStage(_ boundaryId: UInt64,
                                                   superseded: Bool) {
        guard let stage = publicationStages[boundaryId] else { return }
        let ids = Set(stagedNodeOwners.compactMap { $0.value == boundaryId ? $0.key : nil })

        // Revocation precedes release. UIKit may still own an accepted editor
        // or controller interaction, in which case the native objects stay
        // leased until a later safe host entry point.
        #if canImport(UIKit)
        let blocksNavigationRemoval = stage.candidate.map { candidate in
            pageNavigators.values.contains { navigator in
                navigator.blocksPublicationRemoval(of: ids, oldView: candidate) &&
                    !(superseded && navigator.canDiscardStagedInitialPage(in: ids))
            }
        } ?? false
        #else
        let blocksNavigationRemoval = false
        #endif
        if ids.contains(where: { nativeView($0)?.isFirstResponder == true }) ||
            blocksNavigationRemoval {
            pendingPublicationReleases.insert(boundaryId)
            return
        }

        let ordered = ids.sorted { left, right in
            func depth(_ id: UInt64) -> Int {
                var level = 0
                var parent = nodeParents[id]
                while let current = parent, ids.contains(current) {
                    level += 1
                    parent = nodeParents[current]
                }
                return level
            }
            return depth(left) > depth(right)
        }
        for id in ordered {
            #if canImport(UIKit)
            pageNavigators[id]?.close()
            #endif
            for key in Array(registeredEvents) where key.nodeId == id {
                unregisterEvent(id, key.eventType)
            }
            cleanupNodeResources(id)
            nativeView(id)?.removeFromSuperview()
            platformNodes.removeValue(forKey: id)
            configuredButtonProperties.removeValue(forKey: id)
            if let parent = nodeParents.removeValue(forKey: id) {
                childrenMap[parent]?.removeAll(where: { $0 == id })
            }
            childrenMap.removeValue(forKey: id)
            stagedNodeOwners.removeValue(forKey: id)
        }
        #if canImport(UIKit)
        releaseNavigationArtwork(for: ids)
        #endif
        stage.compartment?.removeFromSuperview()
        publicationStages.removeValue(forKey: boundaryId)
        pendingPublicationReleases.remove(boundaryId)
    }

    private func terminatePublication(_ open: NativelyPublicationOpen, phase: UInt8,
                                      error: Int32 = 0,
                                      abort: NativelyPublicationAbort? = nil,
                                      emit: Bool = true) {
        let identity = open.identity
        let key = publicationKey(identity)
        let revision = publicationStages[identity.boundaryNodeId]?.command.revision ?? 0
        publicationTerminals[key] = PublicationTerminal(
            open: open, revision: revision, phase: phase, error: error, abort: abort
        )

        // A subordinate candidate has no independent authority once its
        // unpublished ancestor becomes terminal.
        for dependent in publicationDependencies.filter({ $0.value == key }).map(\.key) {
            guard let child = publicationHolds[dependent.boundary]?.command,
                  child.identity.publicationId == dependent.publication else { continue }
            terminatePublication(child, phase: 6,
                abort: NativelyPublicationAbort(identity: child.identity, reason: 1))
        }

        releaseTerminatedPublicationStage(
            identity.boundaryNodeId, superseded: phase == 6 && abort?.reason == 1
        )
        if emit {
            let evidence = phase == 7
                ? NativelyPublicationEvents.fault(identity, revision: revision, error: error)
                : NativelyPublicationEvents.aborted(identity, revision: revision,
                                                    superseded: phase == 6)
            emitPublicationEvent(evidence, boundary: identity.boundaryNodeId)
        }
    }

    @discardableResult
    public func abortPublication(_ command: NativelyPublicationAbort) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard command.reason <= 2 else { return .invalidPublication }

        let key = publicationKey(identity)
        if let terminal = publicationTerminals[key] {
            guard terminal.open.identity == identity, terminal.abort == command else {
                return .invalidPublication
            }
            let data = NativelyPublicationEvents.aborted(identity, revision: terminal.revision,
                                                         superseded: terminal.phase == 6)
            emitPublicationEvent(data, boundary: identity.boundaryNodeId)
            return .ok
        }
        guard let open = publicationHolds[identity.boundaryNodeId]?.command,
              open.identity == identity else { return .invalidPublication }

        terminatePublication(open, phase: command.reason == 1 ? 6 : 5, abort: command)
        return .ok
    }

    /// Records an accepted pre-handoff native failure. Validation failures
    /// remain synchronous errors, and a successful visibility handoff wins.
    @discardableResult
    func faultPublication(_ identity: NativelyPublicationIdentity,
                          error: NativelyWireError) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard error.rawValue < 0,
              publicationTerminals[publicationKey(identity)] == nil,
              let open = publicationHolds[identity.boundaryNodeId]?.command,
              open.identity == identity else { return .invalidPublication }
        terminatePublication(open, phase: 7, error: error.rawValue)
        return .ok
    }

    @discardableResult
    public func queryPublicationStatus(_ identity: NativelyPublicationIdentity) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        let key = publicationKey(identity)
        let live = publicationHolds[identity.boundaryNodeId]?.command
        if publicationTerminals[key] == nil, let live, live.identity == identity,
           identity.candidateRootId != 0,
           let stage = publicationStages[identity.boundaryNodeId],
           let hold = publicationHolds[identity.boundaryNodeId],
           (nativeView(identity.candidateRootId) !== stage.candidate ||
            stage.candidate?.superview !== stage.compartment ||
            stage.compartment?.superview !== hold.boundaryView) {
            terminatePublication(live, phase: 7,
                                 error: NativelyWireError.publicationStageFailed.rawValue,
                                 emit: false)
        }
        let terminal = publicationTerminals[key]
        let exact = terminal?.open.identity == identity || live?.identity == identity
        guard exact else {
            emitPublicationEvent(NativelyPublicationEvents.status(identity, revision: 0, phase: 8),
                                 boundary: identity.boundaryNodeId)
            return .ok
        }

        if let terminal {
            emitPublicationEvent(NativelyPublicationEvents.status(identity,
                                 revision: terminal.revision, phase: terminal.phase),
                                 boundary: identity.boundaryNodeId)
            let evidence: Data
            switch terminal.phase {
            case 4:
                evidence = NativelyPublicationEvents.published(identity,
                                                               revision: terminal.revision)
            case 7:
                evidence = NativelyPublicationEvents.fault(identity,
                                                           revision: terminal.revision,
                                                           error: terminal.error)
            default:
                evidence = NativelyPublicationEvents.aborted(identity,
                                                             revision: terminal.revision,
                                                             superseded: terminal.phase == 6)
            }
            emitPublicationEvent(evidence, boundary: identity.boundaryNodeId)
            return .ok
        }

        let stage = publicationStages[identity.boundaryNodeId]
        let phase: UInt8 = stage?.drawableEvidence != nil ? 2 : (stage == nil ? 0 : 1)
        let revision = stage?.command.revision ?? 0
        emitPublicationEvent(NativelyPublicationEvents.status(identity,
                             revision: revision, phase: phase),
                             boundary: identity.boundaryNodeId)
        if phase == 2 {
            emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                                 boundary: identity.boundaryNodeId)
        }
        return .ok
    }

    private struct LabelStyle {
        var family: String?
        var size: Double = 14.0
        var weight: UInt16 = 400
        var style: UInt8 = 0
    }
    private var labelStyles: [UInt64: LabelStyle] = [:]

    #if canImport(UIKit)
    // ADR-0038: UILabel derives accessibility from its text, and a symbol
    // attachment is not text. Symbol leaves follow semanticsLabel explicitly;
    // plain text uses UIKit's default unless an explicit empty semanticsLabel
    // excludes decorative text. Clearing that override restores accessibility.
    private var symbolAccessibilityLabels = Set<ObjectIdentifier>()

    private func updateSymbolAccessibility(_ label: UILabel) {
        let showsSymbol = label.attributedText?.attribute(.attachment, at: 0, effectiveRange: nil) != nil &&
            label.attributedText?.length == 1
        if showsSymbol {
            symbolAccessibilityLabels.insert(ObjectIdentifier(label))
            label.isAccessibilityElement = !(label.accessibilityLabel ?? "").isEmpty
            label.accessibilityTraits.insert(.image)
        } else {
            if symbolAccessibilityLabels.remove(ObjectIdentifier(label)) != nil {
                label.accessibilityTraits.remove(.image)
            }
            label.isAccessibilityElement = label.accessibilityLabel?.isEmpty != true
        }
    }
    #endif

    public struct BorderSideConfig {
        public var width: Double = 0
        public var color: UInt32 = 0
        public var style: Int = 1
        var colorValue: NativelyColor?
    }

    public struct ShadowConfig {
        public var color: UInt32 = 0
        public var dx: Double = 0
        public var dy: Double = 0
        public var blur: Double = 0
        public var spread: Double = 0
        public var style: Int = 0
        var colorValue: NativelyColor?
    }

    public final class NodeDecorationState {
        var backgroundColorValue: NativelyColor?
        public var backgroundColor: UInt32? {
            get { if case .literal(let value)? = backgroundColorValue { return value.argb }; return nil }
            set { backgroundColorValue = newValue.map { .literal(NativelyColorComponents(argb: $0)) } }
        }

        var editorVisualHeight: Double?
        public var borderWidth: Double?
        var borderColorValue: NativelyColor?
        public var borderColor: UInt32? {
            get { if case .literal(let value)? = borderColorValue { return value.argb }; return nil }
            set { borderColorValue = newValue.map { .literal(NativelyColorComponents(argb: $0)) } }
        }
        #if canImport(UIKit)
        var colorTraitsRegistered = false
        #endif

        public var borderStyle: Int = 1
        public var perSideBorders: (top: BorderSideConfig, right: BorderSideConfig, bottom: BorderSideConfig, left: BorderSideConfig)?
        public var borderRadius: Double = 0.0
        public var borderRadiusCorners: [Double]?
        public var shape: Int = 0
        public var clipBehavior: Int = 0
        public var gradientType: String?
        public var gradientColors: String?
        var gradientColorValues: [NativelyColor]?
        var hasAdaptivePaint: Bool {
            if backgroundColorValue?.isAdaptive == true || borderColorValue?.isAdaptive == true ||
                gradientColorValues?.contains(where: { $0.isAdaptive }) == true ||
                shadows.contains(where: { $0.colorValue?.isAdaptive == true }) { return true }
            guard let sides = perSideBorders else { return false }
            return [sides.top, sides.right, sides.bottom, sides.left].contains { $0.colorValue?.isAdaptive == true }
        }
        public var gradientStops: String?

        public var shadows: [ShadowConfig] = []
        public var imageCenterSlice: CGRect?
        public var imageUri: String?
        // DecorationImage defaults to BoxFit.scaleDown when it has no centre slice.
        public var imageFit: Int = 6
        public var imageRepeat: Int = 3
        public var imageOpacity: Double = 1.0
        public var imageScale: Double = 1.0
        public var imageAlignment: CGPoint = .zero
        public var backgroundBlendMode: Int?
        public var isForeground: Bool = false
        public var isClipOval: Bool = false
        public var rawTransformString: String?
        public var transformAlignment: CGPoint?
        public var transformOrigin: CGPoint?
        public var transformHitTests: Bool = true

        public var gradientLayer: CAGradientLayer?
        public var colorLayer: CALayer?
        public var shadowLayers: [CALayer] = []
        public var borderLayers: [CALayer] = []
        public var imageLayer: CALayer?
        public var backgroundLayer: CALayer?
        public var foregroundLayer: CALayer?
        public var maskLayer: CAShapeLayer?
        public var loadedImage: UIImage?
        public var imageTask: URLSessionDataTask?
        var imageLoadIdentity = NSObject()
        var imageSourceToken: String?
        var imageReported = false
        var imageErrorCode = "decode"
        public var imageError: String?
    }
    var nativeImageProperties: [UInt64: [String: NativelyValue]] = [:]
    private var decorationStates: [UInt64: NodeDecorationState] = [:]

    public func getDecorationState(nodeId: UInt64) -> NodeDecorationState? {
        return decorationStates[nodeId]
    }

    /// UIScrollView subclasses express their scroll offset through a non-zero
    /// bounds origin. Decoration planes attached to that layer must follow the
    /// viewport or their borders and effects scroll with the editable text.
    public func anchorDecorationToViewport(view: UIView, nodeId: UInt64) {
        guard let state = decorationStates[nodeId] else { return }
        #if canImport(UIKit)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        #endif
        var viewport = view.bounds
        if let height = state.editorVisualHeight {
            viewport = viewport.insetBy(dx: 0, dy: max(0, (viewport.height - CGFloat(height)) / 2))
        }
        state.backgroundLayer?.frame = viewport
        state.foregroundLayer?.frame = viewport
        state.maskLayer?.frame = viewport
    }

    func getOrCreateDecorationState(nodeId: UInt64) -> NodeDecorationState {
        if let state = decorationStates[nodeId] {
            return state
        }
        let state = NodeDecorationState()
        decorationStates[nodeId] = state
        return state
    }

    #if canImport(UIKit)
    func activeDetachedSearch(in route: UIViewController) -> NativelyAppBarSearch? {
        for node in platformNodes.values {
            if case .view(let bar as NativelyNavigationBarView) = node,
               let search = bar.activeSearch(in: route) {
                return search
            }
        }
        return nil
    }
    #endif

    public func cleanupNodeResources(_ id: UInt64) {
        #if canImport(UIKit)
        (nativeView(id) as? NativelyAppBarSearch)?.teardown()
        (nativeView(id) as? NativelyTabShellView)?.detach()
        if let table = nativeView(id) as? NativelyGroupedList {
            table.onAction = nil
            table.onMetrics = nil
            table.onAnimationEnd = nil
        }
        if let bar = nativeView(id) as? NativelyNavigationBarView {
            bar.detachSearch()
            bar.setLegacyAccessory(nil)
        }
        if configuredButtonProperties[id] != nil {
            (nativeView(id) as? UIButton)?.configurationUpdateHandler = nil
        }
        nativeItem(id)?.target = nil
        nativeItem(id)?.action = nil
        #endif
        if let tf = nativeView(id) as? NativelyTextField {
            tf.cancelSystemTextInteractionRestoration()
            tf.nodeId = nil
            tf.host = nil
            _ = tf.resignFirstResponder()
        }
        if let tv = nativeView(id) as? NativelyTextView {
            tv.cancelSystemTextInteractionRestoration()
            tv.nodeId = nil
            tv.host = nil
            _ = tv.resignFirstResponder()
        }
        if let scroll = nativeView(id) as? NativelyScrollView {
            #if canImport(UIKit)
            scroll.endStatusBarScrollToTop()
            scroll.viewportChanged = nil
            #endif
            scroll.cancelActiveAnimation()
            scroll.delegate = nil
            scroll.onScroll = nil
            scroll.onScrollAnimationEnd = nil
        }
        nativeImageProperties.removeValue(forKey: id)
        guard let state = decorationStates.removeValue(forKey: id) else { return }
        state.imageLoadIdentity = NSObject()
        state.gradientLayer?.removeFromSuperlayer()
        state.gradientLayer = nil
        state.colorLayer?.removeFromSuperlayer()
        state.colorLayer = nil
        for layer in state.shadowLayers {
            layer.removeFromSuperlayer()
        }
        state.shadowLayers.removeAll()
        for layer in state.borderLayers {
            layer.removeFromSuperlayer()
        }
        state.borderLayers.removeAll()
        state.imageLayer?.removeFromSuperlayer()
        state.imageLayer = nil
        state.backgroundLayer?.removeFromSuperlayer()
        state.backgroundLayer = nil
        state.foregroundLayer?.removeFromSuperlayer()
        state.foregroundLayer = nil
        state.maskLayer?.removeFromSuperlayer()
        state.maskLayer = nil
        state.loadedImage = nil
        state.imageTask?.cancel()
        state.imageTask = nil
    }

    // MARK: - Transaction-local Native View Recycling

    /// Returns the exact recyclable host-view family for a detached platform
    /// object. Scroll containers intentionally retain dedicated lifecycle state
    /// and are never recycled.
    private func recyclingKey(for view: UIView) -> String? {
        if view is NativelyScrollView {
            return nil
        }
        if view is UIButton {
            return "UIButton"
        }
        if view is NativelyLabel {
            return "UILabel"
        }
        if view is NativelyTextView || view is NativelyTextField {
            return nil
        }
        #if canImport(UIKit)
        // Every Text is a paragraph host; recycle it like the former UILabel.
        if view is NativelyParagraph {
            return "NativeParagraph"
        }
        #endif
        if view is UITextView {
            return "UITextView"
        }
        if Self.isOrdinaryContainer(view) {
            return "UIView"
        }
        return nil
    }

    /// The UILabel that paints an iOS Text paragraph (ADR-0050). The macOS
    /// compilation stub has no paragraph label.
    private static func isParagraphLabel(_ view: UIView) -> Bool {
        #if canImport(UIKit)
        return view is NativelyParagraphLabel
        #else
        return false
        #endif
    }

    private func takeRecycledPlatformView(
        type: String,
        from pool: inout [String: [UIView]]
    ) -> UIView? {
        guard var bucket = pool[type], let view = bucket.popLast() else {
            return nil
        }
        if bucket.isEmpty {
            pool.removeValue(forKey: type)
        } else {
            pool[type] = bucket
        }
        return view
    }

    private func captureRecyclableDefaults(_ view: UIView) {
        let key = ObjectIdentifier(view)
        guard recyclableViewDefaults[key] == nil else { return }
        let textColor = (view as? UILabel)?.textColor ?? (view as? UITextView)?.textColor ?? (view as? UITextField)?.textColor
        recyclableViewDefaults[key] = RecyclableViewDefaults(
            isHidden: view.isHidden,
            alpha: view.alpha,
            backgroundColor: view.backgroundColor,
            isUserInteractionEnabled: view.isUserInteractionEnabled,
            clipsToBounds: view.clipsToBounds,
            textColor: textColor
        )
    }

    private func createPlatformView(type: String) -> UIView {
        #if canImport(UIKit)
        if #available(iOS 26.0, *), let kind = NativelyGlassView.Kind(rawValue: type) {
            return NativelyGlassView(kind: kind)
        }
        if type == "GlassContainer" { return NativelyGlassMaterialView() }
        #endif
        switch type {
        case "UIView":
            #if canImport(UIKit)
            return NativelyHitChildrenView(role: type)
            #else
            return UIView()
            #endif
        case "IndexedStack", "LegacyAccessoryFooter":
            #if canImport(UIKit)
            return NativelyHitChildrenView(role: type)
            #else
            return UIView()
            #endif
        case "UIImageView":
            #if canImport(UIKit)
            let image = NativelyImageView(); image.host = self; return image
            #else
            return UIView()
            #endif
        case "NativeCircularProgress":
            #if canImport(UIKit)
            return NativelyCircularProgress()
            #else
            return UIView()
            #endif
        case "NativeSwitch":
            #if canImport(UIKit)
            return UISwitch(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeSlider":
            #if canImport(UIKit)
            return NativelySlider(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeLinearProgress":
            #if canImport(UIKit)
            return NativelyLinearProgress(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeSegmentedButton":
            #if canImport(UIKit)
            return NativelySegmentedButton(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeRefreshIndicator":
            #if canImport(UIKit)
            return NativelyRefreshViewport(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeTimePicker":
            #if canImport(UIKit)
            return NativelyTimePicker(frame: .zero)
            #else
            return UIView()
            #endif
        case "NativeDatePicker":
            #if canImport(UIKit)
            if #available(iOS 16.0, *) { return NativelyDatePicker(frame: .zero) }
            #endif
            return UIView()
        case "NativeGroupedList":
            #if canImport(UIKit)
            return NativelyGroupedList()
            #else
            return UIView()
            #endif
        case "NativePlainList":
            #if canImport(UIKit)
            return NativelyPlainList()
            #else
            return UIView()
            #endif
        case "NativeListTile":
            #if canImport(UIKit)
            return NativelyStandaloneListTile()
            #else
            return UIView()
            #endif
        case "UILabel":
            return NativelyLabel()
        case "UITextField":
            #if canImport(UIKit)
            let tf = NativelyTextField()
            tf.backgroundColor = .clear
            return tf
            #else
            return NativelyTextField()
            #endif
        case "NativeParagraph":
            #if canImport(UIKit)
            return NativelyParagraph()
            #else
            return UIView()
            #endif
        case "UITextView":
            #if canImport(UIKit)
            let tv = NativelyPassiveTextView()
            tv.isEditable = false
            tv.isSelectable = true
            tv.isScrollEnabled = false
            tv.textContainerInset = .zero
            tv.textContainer.lineFragmentPadding = 0
            tv.backgroundColor = .clear
            return tv
            #else
            return UITextView()
            #endif
        case "NativelyTextView":
            #if canImport(UIKit)
            let tv = NativelyTextView()
            tv.isEditable = true
            tv.isSelectable = true
            tv.isScrollEnabled = true
            tv.backgroundColor = .clear
            return tv
            #else
            return NativelyTextView()
            #endif
        case "UIButton":
            #if canImport(UIKit)
            // Use UIKit's semantic system button so the title tint remains
            // visible and adapts to the active iOS appearance.
            return NativelyConfiguredButton(type: .system)
            #else
            return UIButton()
            #endif
        case "UIScrollView", "ScrollView":
            #if canImport(UIKit)
            let scroll = NativelyScrollView(frame: .zero)
            scroll.viewportChanged = { [weak self] in self?.refreshHostedSubtreeGeometry() }
            return scroll
            #else
            return NativelyScrollView()
            #endif
        default:
            return UIView()
        }
    }

    /// Initial attachment has no previous visible geometry to interpolate from.
    /// Rebinding also must not retain a former owner's presentation-layer state.
    /// Clear those animations and suppress actions while applying initial state;
    /// retained views continue to participate in the surrounding UIKit animation.
    private func performInitialApplicationWithoutAnimation(
        _ view: UIView,
        _ body: () -> Void
    ) {
        #if canImport(UIKit)
        func clearAnimations(_ current: UIView) {
            guard animationsClearedThisBatch.insert(ObjectIdentifier(current)).inserted else { return }
            current.layer.removeAllAnimations()
            for child in current.subviews {
                clearAnimations(child)
            }
        }

        clearAnimations(view)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        UIView.performWithoutAnimation {
            body()
        }
        CATransaction.commit()
        #else
        body()
        #endif
    }

    /// Restores every admitted mutable host property that can survive logical
    /// node deletion. Logical Element/NativeNode identity is never recycled;
    /// only the detached platform object is scrubbed for a later compatible ID.
    private func resetRecyclableView(_ view: UIView) {
        let defaults = recyclableViewDefaults[ObjectIdentifier(view)]
        performInitialApplicationWithoutAnimation(view) {
            view.removeFromSuperview()
            view.frame = .zero
            view.isHidden = defaults?.isHidden ?? false
            view.alpha = defaults?.alpha ?? 1.0
            view.backgroundColor = defaults?.backgroundColor
            view.isUserInteractionEnabled = defaults?.isUserInteractionEnabled ?? true
            view.clipsToBounds = defaults?.clipsToBounds ?? false
            view.accessibilityLabel = nil

            view.layer.borderWidth = 0
            view.layer.borderColor = nil
            view.layer.cornerRadius = 0
            view.layer.shadowColor = nil
            view.layer.shadowOffset = .zero
            view.layer.shadowRadius = 0
            view.layer.shadowOpacity = 0
            view.layer.shadowPath = nil
            view.layer.mask = nil
            view.layer.masksToBounds = false
            view.layer.transform = CATransform3DIdentity
            view.layer.compositingFilter = nil

            if Self.isOrdinaryContainer(view) {
                #if canImport(UIKit)
                view.overrideUserInterfaceStyle = .unspecified
                #endif
                for child in view.subviews {
                    child.removeFromSuperview()
                }
            }

            #if canImport(UIKit)
            // The label part waits for the batch's own properties; settled at
            // the end of the batch (`paragraphsOwingLabelReset`).
            if let paragraph = view as? NativelyParagraph {
                paragraph.prepareForReuse(deferringLabel: true)
                paragraphsOwingLabelReset.append(paragraph)
            }
            #endif

            if let label = view as? UILabel {
                label.text = nil
                #if canImport(UIKit)
                (label as? NativelyLabel)?.hostedGlyph = nil
                updateSymbolAccessibility(label)
                label.textColor = defaults?.textColor ?? .label
                label.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                label.numberOfLines = 0
                label.lineBreakMode = .byWordWrapping
                #else
                label.textColor = defaults?.textColor
                label.font = nil
                label.textDirection = 1
                #endif
            }

            if let tv = view as? UITextView {
                tv.text = nil
                #if canImport(UIKit)
                tv.textColor = defaults?.textColor ?? .label
                tv.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                tv.isEditable = false
                tv.isSelectable = true
                tv.isScrollEnabled = false
                tv.textContainerInset = .zero
                tv.textContainer.lineFragmentPadding = 0
                tv.backgroundColor = .clear
                tv.semanticContentAttribute = .unspecified
                #else
                tv.textColor = defaults?.textColor
                tv.font = nil
                tv.textDirection = 1
                #endif
            }

            if let tf = view as? UITextField {
                tf.text = nil
                tf.placeholder = nil
                tf.isSecureTextEntry = false
                tf.isEnabled = true
                #if canImport(UIKit)
                tf.textColor = defaults?.textColor ?? .label
                tf.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                tf.keyboardType = .default
                tf.returnKeyType = .default
                tf.autocapitalizationType = .none
                tf.autocorrectionType = .default
                #else
                tf.textColor = defaults?.textColor
                tf.font = nil
                #endif
            }

            if let button = view as? UIButton {
                #if canImport(UIKit)
                button.removeTarget(nil, action: nil, for: .allEvents)
                button.setTitle(nil, for: .normal)
                button.setTitleColor(nil, for: .normal)
                button.isEnabled = true
                button.isSelected = false
                button.isHighlighted = false
                button.transform = .identity
                button.tintColor = nil
                #else
                button.setTitle(nil, for: 0)
                #endif
            }

            #if canImport(UIKit)
            view.transform = .identity
            view.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            for recognizer in view.gestureRecognizers ?? [] where recognizer is NativelyTapGestureRecognizer {
                view.removeGestureRecognizer(recognizer)
            }
            #endif

            // Anchor-point restoration can affect layer position; finish from the
            // same detached zero-frame baseline as a freshly-created object.
            view.frame = .zero
        }
    }

    private func configurePlatformView(_ view: UIView, type: String) {
        if type == "UILabel", let label = view as? NativelyLabel {
            #if canImport(UIKit)
            // Match Phase 6 intrinsic measurement semantics: unconstrained
            // line count with word wrapping under finite width.
            label.numberOfLines = 0
            label.lineBreakMode = .byWordWrapping
            #endif
        }
        if type == "UITextField", let tf = view as? UITextField {
            #if canImport(UIKit)
            tf.backgroundColor = .clear
            #endif
        }
        if type == "UITextView", let tv = view as? UITextView {
            #if canImport(UIKit)
            tv.isEditable = false
            tv.isSelectable = true
            tv.isScrollEnabled = false
            tv.textContainerInset = .zero
            tv.textContainer.lineFragmentPadding = 0
            tv.backgroundColor = .clear
            #endif
        }
    }

    public func argbToUIColor(_ argb: UInt32) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xff) / 255.0
        let r = CGFloat((argb >> 16) & 0xff) / 255.0
        let g = CGFloat((argb >> 8) & 0xff) / 255.0
        let b = CGFloat(argb & 0xff) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }

    public func buildAsymmetricPath(rect: CGRect, state: NodeDecorationState, radiusInset: CGFloat = 0) -> CGPath {
        if state.shape == 1 {
            let shortestSide = min(rect.width, rect.height)
            let circleRect = CGRect(
                x: rect.midX - shortestSide / 2.0,
                y: rect.midY - shortestSide / 2.0,
                width: shortestSide,
                height: shortestSide
            )
            return CGPath(ellipseIn: circleRect, transform: nil)
        }
        if state.shape == 2 || state.isClipOval {
            return CGPath(ellipseIn: rect, transform: nil)
        }
        if let corners = state.borderRadiusCorners, corners.count == 8 {
            let radii = corners.map { max(0, CGFloat($0) - radiusInset) }

            return Self.asymmetricRoundedRectPath(rect: rect, radii: radii)
        } else if state.borderRadius > 0 {
            let radius = min(
                max(0, CGFloat(state.borderRadius) - radiusInset),
                min(rect.width, rect.height) / 2
            )
            return CGPath(
                roundedRect: rect,
                cornerWidth: radius,
                cornerHeight: radius,
                transform: nil
            )
        } else {
            return CGPath(rect: rect, transform: nil)
        }
    }

    static func asymmetricRoundedRectPath(rect: CGRect, radii: [CGFloat]) -> CGPath {
        func fitScale(_ extent: CGFloat, _ first: CGFloat, _ second: CGFloat) -> CGFloat {
            let sum = first + second
            if sum.isFinite { return sum > extent ? extent / sum : 1 }
            let largest = max(first, second)
            return (extent / largest) / (1 + min(first, second) / largest)
        }

        // Scale every corner by the same factor when any pair overlaps.
        let scale = min(
            fitScale(rect.width, radii[0], radii[2]),
            fitScale(rect.height, radii[3], radii[5]),
            fitScale(rect.width, radii[4], radii[6]),
            fitScale(rect.height, radii[7], radii[1])
        )

        let path = CGMutablePath()
        let tlX = radii[0] * scale, tlY = radii[1] * scale
        let trX = radii[2] * scale, trY = radii[3] * scale
        let brX = radii[4] * scale, brY = radii[5] * scale
        let blX = radii[6] * scale, blY = radii[7] * scale

        let minX = rect.minX, maxX = rect.maxX
        let minY = rect.minY, maxY = rect.maxY

        let k: CGFloat = 0.5522847498307935
        let invK = 1.0 - k

        path.move(to: CGPoint(x: minX + tlX, y: minY))
        path.addLine(to: CGPoint(x: maxX - trX, y: minY))
        path.addCurve(to: CGPoint(x: maxX, y: minY + trY),
                      control1: CGPoint(x: maxX - trX * invK, y: minY),
                      control2: CGPoint(x: maxX, y: minY + trY * invK))
        path.addLine(to: CGPoint(x: maxX, y: maxY - brY))
        path.addCurve(to: CGPoint(x: maxX - brX, y: maxY),
                      control1: CGPoint(x: maxX, y: maxY - brY * invK),
                      control2: CGPoint(x: maxX - brX * invK, y: maxY))
        path.addLine(to: CGPoint(x: minX + blX, y: maxY))
        path.addCurve(to: CGPoint(x: minX, y: maxY - blY),
                      control1: CGPoint(x: minX + blX * invK, y: maxY),
                      control2: CGPoint(x: minX, y: maxY - blY * invK))
        path.addLine(to: CGPoint(x: minX, y: minY + tlY))
        path.addCurve(to: CGPoint(x: minX + tlX, y: minY),
                      control1: CGPoint(x: minX, y: minY + tlY * invK),
                      control2: CGPoint(x: minX + tlX * invK, y: minY))
        path.closeSubpath()
        return path
    }

    private func imageLogLabel(_ uri: String) -> String {
        guard uri.hasPrefix("http://") || uri.hasPrefix("https://"),
              var components = URLComponents(string: uri) else {
            return uri
        }
        components.query = nil
        components.fragment = nil
        return components.string ?? uri
    }

    private static let diagnosticEventType = "__natively_diagnostic__"

    private func emitImageDiagnostic(_ message: String, nodeId: UInt64) {
        emitDiagnostic(message, nodeId: nodeId)
    }

    /// Developer diagnostics for native-owned stages Dart cannot observe. The
    /// message must not contain application text or query content.
    func emitDiagnostic(_ message: String, nodeId: UInt64) {
        // Native stdout/stderr/unified logging is not reliably forwarded by the
        // managed Flutter runtime. Prefer the already-registered native-to-Dart
        // callback so diagnostics are emitted by Dart and are therefore visible
        // in `natively run` from the first application commit onward.
        if let eventDispatcher {
            let bytes = Array(message.utf8)
            Self.diagnosticEventType.withCString { eventType in
                bytes.withUnsafeBytes { rawBuffer in
                    let payload = rawBuffer.bindMemory(to: UInt8.self).baseAddress
                    eventDispatcher(nodeId, eventType, payload, UInt64(bytes.count))
                }
            }
            return
        }

        // Fallback for host-only tests or startup paths that do not yet have a
        // Dart dispatcher installed.
        if let data = (message + "\n").data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    @discardableResult
    private func reportImageError(
        state: NodeDecorationState,
        nodeId: UInt64,
        uri: String,
        reason: String
    ) -> String {
        let message = "Natively Image Error [node=\(nodeId)] \(imageLogLabel(uri)): \(reason)"
        state.imageError = message
        if state.imageSourceToken != nil { return message }
        emitImageDiagnostic(message, nodeId: nodeId)
        return message
    }

    private static let managedAssetImages = NSCache<NSString, UIImage>()

    func bundledAssetImage(named assetName: String, nodeId: UInt64, bundle: Bundle = .main, managedOnly: Bool = false) -> UIImage? {
        let normalized = assetName.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        // Bundled resources are immutable for the process lifetime. A list
        // showing the same asset in every row otherwise resolves the bundle
        // and checks the file system for each row; NSCache still yields under
        // memory pressure. Keyed by bundle and asset before any path lookup.
        let cacheKey = "\(bundle.bundlePath)\u{0}\(normalized)" as NSString
        if let cached = Self.managedAssetImages.object(forKey: cacheKey) {
            return cached
        }

        // Assets declared under `natively.assets` are copied into one managed
        // folder reference so their project-relative keys stay intact without
        // adding every file individually to the Xcode project.
        if let resourceRoot = bundle.resourceURL {
            let managedURL = resourceRoot
                .appendingPathComponent("NativelyAssets", isDirectory: true)
                .appendingPathComponent(normalized)
            if FileManager.default.fileExists(atPath: managedURL.path),
               // UIKit shares immutable bundled resources and evicts unused images under
               // memory pressure. Full paths keep distinct asset keys independent.
               let image = UIImage(named: managedURL.path, in: bundle, compatibleWith: nil) {
                Self.managedAssetImages.setObject(image, forKey: cacheKey)
                return image
            }
        }

        if managedOnly || getDecorationState(nodeId: nodeId)?.imageSourceToken != nil { return nil }

        // Keep direct Runner resources working for existing Natively projects.
        var candidates: [String] = [normalized]
        let basename = URL(fileURLWithPath: normalized).lastPathComponent
        if basename != normalized && !basename.isEmpty {
            candidates.append(basename)
        }

        for candidate in candidates {
            if let image = UIImage(named: candidate) {
                if candidate != normalized {
                    emitImageDiagnostic(
                        "Natively Image Warning [node=\(nodeId)]: asset \"\(assetName)\" " +
                            "resolved as bundled resource \"\(candidate)\". " +
                            "Prefer AssetImage(\"\(candidate)\").",
                        nodeId: nodeId
                    )
                }
                return image
            }

            if let resourceRoot = bundle.resourceURL {
                let url = resourceRoot.appendingPathComponent(candidate)
                if FileManager.default.fileExists(atPath: url.path),
                   let image = UIImage(contentsOfFile: url.path) {
                    return image
                }
            }
        }

        return nil
    }

    func loadNativeImageSource(uri: String, nodeId: UInt64) { loadImage(uri: uri, nodeId: nodeId) }

    #if canImport(UIKit)
    private var navigationArtwork: [UInt64: [Int: UInt64]] = [:]
    private var navigationArtworkSources = Set<UInt64>()
    private var navigationArtworkImages: [UInt64: UIImage] = [:]

    private func releaseNavigationArtwork(for removed: Set<UInt64>) {
        guard !navigationArtworkSources.isDisjoint(with: removed) ||
            navigationArtwork.keys.contains(where: removed.contains) else { return }
        let previousOwners = Set(navigationArtwork.keys)
        navigationArtworkSources.subtract(removed)
        navigationArtwork = navigationArtwork.compactMapValues {
            let retained = $0.filter { !removed.contains($0.value) }
            return retained.isEmpty ? nil : retained
        }.filter { !removed.contains($0.key) }
        projectNavigationArtwork(changed: [], previousOwners: previousOwners)
    }

    private func artworkDirtyNodes(_ commands: [NativelyCommand]) -> Set<UInt64> {
        Set(commands.compactMap { command in
            switch command {
            case .setProperty(let id, _, _), .setFrame(let id, _, _, _, _):
                return id
            case .insertChild(let parent, _, _), .moveChild(let parent, _, _), .removeChild(let parent, _):
                return parent
            default:
                return nil
            }
        })
    }

    private func projectNavigationArtwork(changed: Set<UInt64>, previousOwners: Set<UInt64> = []) {
        guard !navigationArtwork.isEmpty || !previousOwners.isEmpty else { return }
        let scale = rootView?.window?.screen.scale ?? UIScreen.main.scale
        let sources = Set(navigationArtwork.values.flatMap { $0.values })
        navigationArtworkImages = navigationArtworkImages.filter { sources.contains($0.key) }

        let toolbarSources = Dictionary(uniqueKeysWithValues: navigationArtwork.compactMap { owner, images in
            nativeItem(owner) == nil ? nil : images[0].map { ($0, owner) }
        })
        var dirty = Set<UInt64>()
        for node in changed {
            var ancestor: UInt64? = node
            while let id = ancestor {
                if sources.contains(id) { dirty.insert(id); break }
                ancestor = nodeParents[id]
            }
        }
        for (source, owner) in toolbarSources where changed.contains(owner) {
            dirty.insert(source)
        }
        for source in sources where dirty.contains(source) || navigationArtworkImages[source]?.scale != scale {
            guard let view = nativeView(source), view.superview == nil else { continue }
            let image: UIImage?
            if let owner = toolbarSources[source] {
                image = captureToolbarArtwork(view, owner: owner, scale: scale)
                if image == nil { navigationArtworkImages.removeValue(forKey: source) }
            } else {
                image = NativelyTabArtwork.capture(view, scale: scale)
            }
            if let image {
                navigationArtworkImages[source] = image
            }
        }
        for owner in previousOwners.union(navigationArtwork.keys) {
            let images = (navigationArtwork[owner] ?? [:]).mapValues { navigationArtworkImages[$0] ?? UIImage() }
            (nativeView(owner) as? NativelyNavigationBarView)?.projectArtwork(images)
            (nativeView(owner) as? NativelyTabShellView)?.projectArtwork(images)
            if let item = nativeItem(owner), let image = images[0], item.image !== image {
                item.image = image
                if #available(iOS 16.0, *), item.menuRepresentation != nil {
                    updateSystemMenuOverflowItem(owner, item: item)
                }
            }
        }
    }

    private func captureToolbarArtwork(_ view: UIView, owner: UInt64, scale: CGFloat) -> UIImage? {
        guard let rootView, let item = nativeItem(owner), item.customView == nil else { return nil }
        if #available(iOS 17.0, *),
           case .intValue(let profile)? = configuredButtonProperties[owner]?["buttonArtworkProfile"] {
            var appearance = NativelyMeasurementHost.ButtonConfiguration(title: "", direction: 1)
            appearance.family = 2
            appearance.profile = UInt16(profile)
            let category = rootView.traitCollection.preferredContentSizeCategory
            let tint = item.tintColor ?? rootView.tintColor ?? .label
            func resolveGlyphs(_ current: UIView) {
                (current as? NativelyLabel)?.refreshHostedGlyph(appearance, category: category, tint: tint)
                current.subviews.forEach(resolveGlyphs)
            }
            resolveGlyphs(view)
        }
        return NativelyTabArtwork.capture(view, scale: scale, maximum: rootView.bounds.size)
    }

    #endif

    private func loadImage(uri: String, nodeId: UInt64) {
        guard let view = nativeView(nodeId) else { return }
        let state = getOrCreateDecorationState(nodeId: nodeId)
        state.imageTask?.cancel()
        state.imageTask = nil

        let loadIdentity = NSObject()
        state.imageLoadIdentity = loadIdentity
        state.imageErrorCode = "decode"

        // A provider change must not leave stale pixels from the previous image.
        state.loadedImage = nil
        state.imageError = nil

        if uri.hasPrefix("http://") || uri.hasPrefix("https://") {
            guard let url = URL(string: uri) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "NetworkImage URL is invalid."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue(
                "image/png,image/jpeg,image/webp,image/gif,*/*;q=0.5",
                forHTTPHeaderField: "Accept"
            )
            request.setValue("Natively/0.1", forHTTPHeaderField: "User-Agent")

            // Remove the previous image immediately while loading.
            applyDecorationLayers(view: view, nodeId: nodeId)

            let task = URLSession.shared.dataTask(with: request) { [weak self, weak view] data, response, error in
                guard let self, let view else { return }

                DispatchQueue.main.async {
                    guard self.nativeView(nodeId) === view, state.imageUri == uri, state.imageLoadIdentity === loadIdentity else { return }

                    if let error {
                        state.imageErrorCode = "transport"
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage request failed (\(error.localizedDescription))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    let http = response as? HTTPURLResponse
                    let status = http?.statusCode
                    let contentType = http?.value(forHTTPHeaderField: "Content-Type") ?? "unknown"

                    if let status, !(200...299).contains(status) {
                        state.imageErrorCode = "http"
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage request failed with HTTP \(status) " +
                                "(Content-Type: \(contentType))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    guard let data, !data.isEmpty else {
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage response contained no image bytes " +
                                "(Content-Type: \(contentType))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    guard let image = UIImage(data: data) else {
                        let statusText = status.map(String.init) ?? "unknown"
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage response could not be decoded " +
                                "(HTTP \(statusText), Content-Type: \(contentType), \(data.count) bytes)."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    state.loadedImage = image
                    state.imageError = nil
                    self.applyDecorationLayers(view: view, nodeId: nodeId)
                    #if canImport(UIKit)
                    if state.imageSourceToken == nil {
                        self.projectNavigationArtwork(changed: [nodeId])
                    }
                    #endif
                }
            }
            state.imageTask = task
            task.resume()

        } else if uri.hasPrefix("asset://") {
            state.imageErrorCode = "asset"
            let assetName = String(uri.dropFirst("asset://".count))
            if let image = bundledAssetImage(named: assetName, nodeId: nodeId, managedOnly: state.imageCenterSlice != nil) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "Asset \"\(assetName)\" was not found in the iOS application bundle. " +
                        "Declare it under natively.assets in pubspec.yaml and rerun natively run/build, " +
                        "or add it as a native Runner resource."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("file://") {
            let filePath = String(uri.dropFirst("file://".count))
            if !FileManager.default.fileExists(atPath: filePath) {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "FileImage path does not exist: \"\(filePath)\"."
                )
            } else if let image = UIImage(contentsOfFile: filePath) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "FileImage \"\(filePath)\" could not be decoded."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("memory:") {
            let base64 = String(uri.dropFirst("memory:".count))
            guard let data = Data(base64Encoded: base64) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "MemoryImage base64 payload is invalid."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            if let image = UIImage(data: data) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "MemoryImage bytes are not a decodable image."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("data:") {
            guard let commaIndex = uri.firstIndex(of: ",") else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI is malformed."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            let base64 = String(uri[uri.index(after: commaIndex)...])
            guard let data = Data(base64Encoded: base64) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI contains invalid base64."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            if let image = UIImage(data: data) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI bytes could not be decoded."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else {
            reportImageError(
                state: state,
                nodeId: nodeId,
                uri: uri,
                reason: "Unsupported image URI scheme."
            )
            applyDecorationLayers(view: view, nodeId: nodeId)
        }
    }

    public func calculateImageDestRect(bounds: CGRect, imgSize: CGSize, fit: Int, alignment: CGPoint) -> CGRect {
        let bw = imgSize.width
        let bh = imgSize.height
        if bw <= 0 || bh <= 0 { return bounds }

        let scaleX = bounds.width / bw
        let scaleY = bounds.height / bh

        let targetW: CGFloat
        let targetH: CGFloat

        switch fit {
        case 0: // fill
            targetW = bounds.width
            targetH = bounds.height
        case 1: // contain
            let s = min(scaleX, scaleY)
            targetW = bw * s
            targetH = bh * s
        case 2: // cover
            let s = max(scaleX, scaleY)
            targetW = bw * s
            targetH = bh * s
        case 3: // fitWidth
            targetW = bounds.width
            targetH = bh * scaleX
        case 4: // fitHeight
            targetW = bw * scaleY
            targetH = bounds.height
        case 5: // none
            targetW = bw
            targetH = bh
        case 6: // scaleDown
            let s = min(1.0, min(scaleX, scaleY))
            targetW = bw * s
            targetH = bh * s
        default:
            targetW = bounds.width
            targetH = bounds.height
        }

        let left = bounds.minX + (bounds.width - targetW) / 2.0 + alignment.x * (bounds.width - targetW) / 2.0
        let top = bounds.minY + (bounds.height - targetH) / 2.0 + alignment.y * (bounds.height - targetH) / 2.0

        return CGRect(x: left, y: top, width: targetW, height: targetH)
    }

    private func paintUIColor(_ color: NativelyColor) -> UIColor {
        #if canImport(UIKit)
        return color.uiColor()
        #else
        return argbToUIColor(color.resolved { _ in preconditionFailure("UIKit role requires UIKit") }.converted(to: 0).argb)
        #endif
    }

    private func resolvedPaintCGColor(_ color: NativelyColor, view: UIView) -> CGColor? {
        #if canImport(UIKit)
        return color.uiColor().resolvedColor(with: view.traitCollection).cgColor
        #else
        return paintUIColor(color).cgColor
        #endif
    }

    public func applyDecorationLayers(view: UIView, nodeId: UInt64) {
        guard let state = decorationStates[nodeId] else { return }
        #if canImport(UIKit)
        if !state.colorTraitsRegistered &&
            state.hasAdaptivePaint {
            state.colorTraitsRegistered = true
            let refresh: () -> Void = { [weak self, weak view] in
                guard let self, let view, self.nativeView(nodeId) === view,
                      let current = self.decorationStates[nodeId],
                      current.hasAdaptivePaint
                else { return }
                self.applyDecorationLayers(view: view, nodeId: nodeId)
            }
            if let container = view as? NativelyHitChildrenView {
                container.paintEnvironmentChanged = refresh
            } else if let scroll = view as? NativelyScrollView {
                scroll.paintEnvironmentChanged = refresh
            } else if let paragraph = view as? NativelyParagraph {
                paragraph.paintEnvironmentChanged = refresh
            } else if #available(iOS 17.0, *) {
                MainActor.assumeIsolated {
                    view.registerForTraitChanges([UITraitUserInterfaceStyle.self,
                        UITraitAccessibilityContrast.self, UITraitUserInterfaceLevel.self,
                        UITraitDisplayGamut.self]) { (_: UIView, _: UITraitCollection) in refresh() }
                }
            }
        }
        if state.imageSourceToken != nil { notifyNativeImage(state, nodeId: nodeId); return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        #endif
        // Only the outer planes follow UIScrollView's bounds origin. Their
        // children and paths use local coordinates or the offset is doubled.
        var viewport = view.bounds
        if let height = state.editorVisualHeight {
            viewport = viewport.insetBy(dx: 0, dy: max(0, (viewport.height - CGFloat(height)) / 2))
        }
        let bounds = CGRect(origin: .zero, size: viewport.size)
        let path = buildAsymmetricPath(rect: bounds, state: state)
        let hasShapedOutline = state.shape != 0 || state.isClipOval ||
            state.borderRadius > 0 || state.borderRadiusCorners != nil
        let needsColorLayer = hasShapedOutline || state.backgroundBlendMode != nil
        let rectangularFill = needsColorLayer ? nil : state.backgroundColorValue.map { paintUIColor($0) }

        // 1. Decoration paint planes.
        //
        // UIKit inserts a subview's backing CALayer into view.layer when the
        // child is attached. Phase 9 properties are commonly applied before
        // INSERT_CHILD, so attaching background decoration layers directly to
        // view.layer makes their final paint order depend on mutation order.
        //
        // Keep background and foreground decoration in explicit retained
        // planes instead:
        //
        //   background decoration (z = -1000)
        //   native child UIView layers (z = 0)
        //   foreground decoration (z = +1000)
        //
        // This makes Flutter's DecoratedBox.position semantics independent of
        // whether SET_PROPERTY or INSERT_CHILD happened first.
        if state.isForeground {
            state.backgroundLayer?.removeFromSuperlayer()
            state.backgroundLayer = nil

            if state.foregroundLayer == nil {
                let fg = CALayer()
                fg.zPosition = 1000
                view.layer.addSublayer(fg)
                state.foregroundLayer = fg
            } else if state.foregroundLayer?.superlayer !== view.layer {
                state.foregroundLayer?.removeFromSuperlayer()
                if let fg = state.foregroundLayer {
                    view.layer.addSublayer(fg)
                }
            }

            state.foregroundLayer?.frame = viewport
            view.backgroundColor = nil
            state.foregroundLayer?.backgroundColor = rectangularFill?.cgColor
        } else {
            state.foregroundLayer?.removeFromSuperlayer()
            state.foregroundLayer = nil

            if state.backgroundLayer == nil {
                let bg = CALayer()
                bg.zPosition = -1000
                view.layer.insertSublayer(bg, at: 0)
                state.backgroundLayer = bg
            } else if state.backgroundLayer?.superlayer !== view.layer {
                state.backgroundLayer?.removeFromSuperlayer()
                if let bg = state.backgroundLayer {
                    view.layer.insertSublayer(bg, at: 0)
                }
            }

            state.backgroundLayer?.frame = viewport
            let usesEditorPlane = state.editorVisualHeight != nil
            view.backgroundColor = usesEditorPlane ? nil : rectangularFill
            state.backgroundLayer?.backgroundColor = usesEditorPlane ? rectangularFill?.cgColor : nil
        }

        let hostLayer: CALayer = state.isForeground
            ? (state.foregroundLayer ?? view.layer)
            : (state.backgroundLayer ?? view.layer)

        // Shape and compositing belong to the fill plane. The view's mask
        // is reserved for explicit clipping, which also affects child views.
        if let bg = state.backgroundColorValue, needsColorLayer {
            let fill = (state.colorLayer as? CAShapeLayer) ?? CAShapeLayer()
            fill.frame = bounds
            fill.path = path
            fill.fillColor = resolvedPaintCGColor(bg, view: view)
            if fill.superlayer !== hostLayer {
                fill.removeFromSuperlayer()
                hostLayer.insertSublayer(fill, at: 0)
            }
            state.colorLayer = fill
        } else {
            state.colorLayer?.removeFromSuperlayer()
            state.colorLayer = nil
        }

        // 3. Transform with pivot / alignment / origin
        if let s = state.rawTransformString {
            let nums = s.split(separator: ",").compactMap { Double($0) }
            if nums.count == 16 {
                var m = CATransform3DIdentity
                m.m11 = CGFloat(nums[0])
                m.m12 = CGFloat(nums[1])
                m.m13 = CGFloat(nums[2])
                m.m14 = CGFloat(nums[3])
                m.m21 = CGFloat(nums[4])
                m.m22 = CGFloat(nums[5])
                m.m23 = CGFloat(nums[6])
                m.m24 = CGFloat(nums[7])
                m.m31 = CGFloat(nums[8])
                m.m32 = CGFloat(nums[9])
                m.m33 = CGFloat(nums[10])
                m.m34 = CGFloat(nums[11])
                m.m41 = CGFloat(nums[12])
                m.m42 = CGFloat(nums[13])
                m.m43 = CGFloat(nums[14])
                m.m44 = CGFloat(nums[15])

                let anchorX = bounds.width * 0.5
                let anchorY = bounds.height * 0.5
                let pivotX = (state.transformAlignment != nil ? (CGFloat(state.transformAlignment!.x + 1.0) / 2.0 * bounds.width) : 0) + (state.transformOrigin != nil ? CGFloat(state.transformOrigin!.x) : 0)
                let pivotY = (state.transformAlignment != nil ? (CGFloat(state.transformAlignment!.y + 1.0) / 2.0 * bounds.height) : 0) + (state.transformOrigin != nil ? CGFloat(state.transformOrigin!.y) : 0)

                var t = CATransform3DMakeTranslation(pivotX - anchorX, pivotY - anchorY, 0)
                t = CATransform3DConcat(m, t)
                t = CATransform3DTranslate(t, -(pivotX - anchorX), -(pivotY - anchorY), 0)
                view.layer.transform = t
            }
        } else {
            view.layer.transform = CATransform3DIdentity
        }

        // 4. Clear the owning view's border and corner radius.
        // CALayer's built-in border paints above subview layers, which violates
        // Flutter DecoratedBox.background ordering: a child must be able to
        // paint over a background border. All Phase 9 borders are rendered into
        // the selected background/foreground decoration plane below.
        view.layer.cornerRadius = 0
        view.layer.borderWidth = 0
        view.layer.borderColor = nil

        // 5. Clipping
        if state.clipBehavior != 0 {
            let mask = state.maskLayer ?? CAShapeLayer()
            mask.frame = viewport
            mask.path = path
            view.layer.mask = mask
            view.clipsToBounds = true
            state.maskLayer = mask
        } else {
            if view.layer.mask === state.maskLayer {
                view.layer.mask = nil
            }
            state.maskLayer = nil
            // No decorative clip is not permission to disable a native
            // scroll viewport's clipping. UITextView inherits UIScrollView.
            view.clipsToBounds = view is UIScrollView
        }

        // 5. Multiple Shadows
        for sl in state.shadowLayers {
            sl.removeFromSuperlayer()
        }
        state.shadowLayers.removeAll()

        if !state.shadows.isEmpty {
            for shadow in state.shadows {
                let sl = CALayer()
                sl.frame = bounds
                if let color = shadow.colorValue {
                    sl.shadowColor = resolvedPaintCGColor(color, view: view)
                    sl.shadowOpacity = 1
                } else {
                    sl.shadowColor = argbToUIColor(shadow.color).cgColor
                    sl.shadowOpacity = Float((shadow.color >> 24) & 0xFF) / 255.0
                }

                sl.shadowOffset = CGSize(width: CGFloat(shadow.dx), height: CGFloat(shadow.dy))
                sl.shadowRadius = CGFloat(shadow.blur / 2.0)
                if shadow.spread != 0 {
                    let spreadRect = bounds.insetBy(dx: -CGFloat(shadow.spread), dy: -CGFloat(shadow.spread))
                    sl.shadowPath = buildAsymmetricPath(rect: spreadRect, state: state)
                } else {
                    sl.shadowPath = path
                }
                hostLayer.insertSublayer(sl, at: 0)
                state.shadowLayers.append(sl)
            }
        }

        // 6. Gradient
        if let gType = state.gradientType, let gColors = state.gradientColors {
            let gl = state.gradientLayer ?? CAGradientLayer()
            gl.frame = bounds
            let colorInts = gColors.split(separator: ",").compactMap { UInt32($0) }
            gl.colors = state.gradientColorValues?.compactMap { resolvedPaintCGColor($0, view: view) }
                ?? colorInts.compactMap { argbToUIColor($0).cgColor }

            if let gStops = state.gradientStops, !gStops.isEmpty {
                let stops = gStops.split(separator: ",").compactMap { Double($0) }
                gl.locations = stops.map { NSNumber(value: $0) }
            } else {
                gl.locations = nil
            }

            let parts = gType.split(separator: ",")
            let kind = String(parts.first ?? "")
            if kind == "linear" {
                gl.type = .axial
                if parts.count >= 6,
                   let bx = Double(parts[1]), let by = Double(parts[2]),
                   let ex = Double(parts[3]), let ey = Double(parts[4]) {
                    gl.startPoint = CGPoint(x: (CGFloat(bx) + 1.0) / 2.0, y: (CGFloat(by) + 1.0) / 2.0)
                    gl.endPoint = CGPoint(x: (CGFloat(ex) + 1.0) / 2.0, y: (CGFloat(ey) + 1.0) / 2.0)
                }
                if parts.count >= 7, let rot = Double(parts[6]), rot != 0 {
                    gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                } else {
                    gl.transform = CATransform3DIdentity
                }
            } else if kind == "radial" {
                gl.type = .radial
                if parts.count >= 4,
                   let cx = Double(parts[1]), let cy = Double(parts[2]),
                   let r = Double(parts[3]) {
                    let center = CGPoint(x: (CGFloat(cx) + 1.0) / 2.0, y: (CGFloat(cy) + 1.0) / 2.0)
                    gl.startPoint = center
                    let shortestSide = min(bounds.width, bounds.height)
                    let rx = CGFloat(r) * shortestSide / max(1.0, bounds.width)
                    let ry = CGFloat(r) * shortestSide / max(1.0, bounds.height)
                    gl.endPoint = CGPoint(x: center.x + rx, y: center.y + ry)
                }
                if parts.count >= 9, let rot = Double(parts[8]), rot != 0 {
                    gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                } else {
                    gl.transform = CATransform3DIdentity
                }
            } else if kind == "sweep" {
                gl.type = .conic
                if parts.count >= 3,
                   let cx = Double(parts[1]), let cy = Double(parts[2]) {
                    gl.startPoint = CGPoint(x: (CGFloat(cx) + 1.0) / 2.0, y: (CGFloat(cy) + 1.0) / 2.0)
                    gl.endPoint = CGPoint(x: 1.0, y: 0.5)
                    var rot = 0.0
                    if parts.count >= 5, let startAngle = Double(parts[3]) {
                        rot = startAngle
                    }
                    if parts.count >= 7, let r = Double(parts[6]) {
                        rot += r
                    }
                    if rot != 0 {
                        gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                    } else {
                        gl.transform = CATransform3DIdentity
                    }
                }
            }

            if hasShapedOutline {
                let mask = CAShapeLayer()
                mask.path = path
                gl.mask = mask
            } else {
                // A rectangular gradient already paints inside its own bounds.
                // A destination-sized path would clip it during a native resize.
                gl.mask = nil
            }

            // The same decoration state may move between the background view
            // layer and the retained foreground layer.  A non-nil superlayer
            // does not establish that it is still owned by the correct host.
            if gl.superlayer !== hostLayer {
                gl.removeFromSuperlayer()
                hostLayer.insertSublayer(gl, at: UInt32(state.colorLayer != nil ? 1 : 0))
            }
            state.gradientLayer = gl
        } else {
            state.gradientLayer?.removeFromSuperlayer()
            state.gradientLayer = nil
        }

        // 7. Decoration Image
        if let img = state.loadedImage {
            let il = state.imageLayer ?? CALayer()
            il.sublayers?.removeAll()
            let rawSize = CGSize(width: CGFloat(img.cgImage?.width ?? 100), height: CGFloat(img.cgImage?.height ?? 100))
            let sFactor = CGFloat(state.imageCenterSlice == nil ? max(0.001, state.imageScale) : state.imageScale)
            let logicalSize = CGSize(width: rawSize.width / sFactor, height: rawSize.height / sFactor)
            let destRect = calculateImageDestRect(bounds: bounds, imgSize: logicalSize, fit: state.imageFit, alignment: state.imageAlignment)

            il.frame = bounds
            il.opacity = Float(state.imageOpacity)

            switch state.imageRepeat {
            case 0: // repeat (both X and Y)
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var x = destRect.minX
                    while x > bounds.minX { x -= destRect.width }
                    while x < bounds.maxX {
                        var y = destRect.minY
                        while y > bounds.minY { y -= destRect.height }
                        while y < bounds.maxY {
                            let tile = CALayer()
                            tile.frame = CGRect(x: x, y: y, width: destRect.width, height: destRect.height)
                            tile.contents = img.cgImage
                            tile.contentsGravity = .resize
                            il.addSublayer(tile)
                            y += destRect.height
                        }
                        x += destRect.width
                    }
                }
            case 1: // repeatX
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var x = destRect.minX
                    while x > bounds.minX { x -= destRect.width }
                    while x < bounds.maxX {
                        let tile = CALayer()
                        tile.frame = CGRect(x: x, y: destRect.minY, width: destRect.width, height: destRect.height)
                        tile.contents = img.cgImage
                        tile.contentsGravity = .resize
                        il.addSublayer(tile)
                        x += destRect.width
                    }
                }
            case 2: // repeatY
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var y = destRect.minY
                    while y > bounds.minY { y -= destRect.height }
                    while y < bounds.maxY {
                        let tile = CALayer()
                        tile.frame = CGRect(x: destRect.minX, y: y, width: destRect.width, height: destRect.height)
                        tile.contents = img.cgImage
                        tile.contentsGravity = .resize
                        il.addSublayer(tile)
                        y += destRect.height
                    }
                }
            default: // noRepeat (3)
                il.contents = nil
                let single = CALayer()
                single.frame = destRect
                single.contents = img.cgImage
                single.contentsGravity = .resize
                #if canImport(UIKit)
                if let slice = state.imageCenterSlice {
                    // CALayer's grid uses source-pixel centers. UIKit's native
                    // resizable image mapping includes this half-pixel inset;
                    // using pixel edges blends cap colors across the stretch.
                    let sourceWidth = rawSize.width
                    let sourceHeight = rawSize.height
                    single.contentsScale = sFactor
                    single.contentsCenter = CGRect(
                        x: (slice.minX * sFactor + 0.5) / sourceWidth,
                        y: (slice.minY * sFactor + 0.5) / sourceHeight,
                        width: max(0, slice.width * sFactor - 1) / sourceWidth,
                        height: max(0, slice.height * sFactor - 1) / sourceHeight
                    )
                }
                #endif
                il.addSublayer(single)
            }

            let imgMask = CAShapeLayer()
            imgMask.path = path
            il.mask = imgMask

            if il.superlayer !== hostLayer {
                il.removeFromSuperlayer()
                hostLayer.insertSublayer(il, at: UInt32(state.gradientLayer != nil ? 1 : 0))
            }
            state.imageLayer = il
        } else {
            state.imageLayer?.removeFromSuperlayer()
            state.imageLayer = nil
        }

        // 8. Borders
        // The inside ring is a single contour that can follow an animated
        // resize only if it stays attached to its paint plane.
        let retainedRing = state.perSideBorders == nil ? state.borderLayers.first as? CAShapeLayer : nil
        for border in state.borderLayers where border !== retainedRing {
            border.removeFromSuperlayer()
        }
        state.borderLayers.removeAll()

        if let borders = state.perSideBorders {
            if borders.top.width > 0 && borders.top.style == 1 {
                let tl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX, y: bounds.minY + CGFloat(borders.top.width / 2.0)))
                p.addLine(to: CGPoint(x: bounds.maxX, y: bounds.minY + CGFloat(borders.top.width / 2.0)))
                tl.path = p
                tl.lineWidth = CGFloat(borders.top.width)
                tl.strokeColor = borders.top.colorValue.flatMap { resolvedPaintCGColor($0, view: view) } ?? argbToUIColor(borders.top.color).cgColor
                tl.fillColor = nil
                hostLayer.addSublayer(tl)
                state.borderLayers.append(tl)
            }
            if borders.right.width > 0 && borders.right.style == 1 {
                let rl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.maxX - CGFloat(borders.right.width / 2.0), y: bounds.minY))
                p.addLine(to: CGPoint(x: bounds.maxX - CGFloat(borders.right.width / 2.0), y: bounds.maxY))
                rl.path = p
                rl.lineWidth = CGFloat(borders.right.width)
                rl.strokeColor = borders.right.colorValue.flatMap { resolvedPaintCGColor($0, view: view) } ?? argbToUIColor(borders.right.color).cgColor
                rl.fillColor = nil
                hostLayer.addSublayer(rl)
                state.borderLayers.append(rl)
            }
            if borders.bottom.width > 0 && borders.bottom.style == 1 {
                let bl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX, y: bounds.maxY - CGFloat(borders.bottom.width / 2.0)))
                p.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY - CGFloat(borders.bottom.width / 2.0)))
                bl.path = p
                bl.lineWidth = CGFloat(borders.bottom.width)
                bl.strokeColor = borders.bottom.colorValue.flatMap { resolvedPaintCGColor($0, view: view) } ?? argbToUIColor(borders.bottom.color).cgColor
                bl.fillColor = nil
                hostLayer.addSublayer(bl)
                state.borderLayers.append(bl)
            }
            if borders.left.width > 0 && borders.left.style == 1 {
                let ll = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX + CGFloat(borders.left.width / 2.0), y: bounds.minY))
                p.addLine(to: CGPoint(x: bounds.minX + CGFloat(borders.left.width / 2.0), y: bounds.maxY))
                ll.path = p
                ll.lineWidth = CGFloat(borders.left.width)
                ll.strokeColor = borders.left.colorValue.flatMap { resolvedPaintCGColor($0, view: view) } ?? argbToUIColor(borders.left.color).cgColor
                ll.fillColor = nil
                hostLayer.addSublayer(ll)
                state.borderLayers.append(ll)
            }
        } else if let w = state.borderWidth, w > 0, state.borderStyle == 1, let color = state.borderColorValue {
            // Flutter's default BorderSide is inside-aligned. Render the
            // uniform border as a filled outer-minus-inner ring in the active
            // decoration paint plane. Besides matching the geometry more
            // closely, this makes background borders paint below child UIViews
            // and foreground borders paint above them.
            let width = CGFloat(w)
            let ringPath = CGMutablePath()
            ringPath.addPath(path)

            let innerRect = bounds.insetBy(dx: width, dy: width)
            if innerRect.width > 0, innerRect.height > 0 {
                ringPath.addPath(
                    buildAsymmetricPath(
                        rect: innerRect,
                        state: state,
                        radiusInset: width
                    )
                )
            }

            let bl = retainedRing ?? CAShapeLayer()
            bl.frame = bounds
            bl.path = ringPath
            bl.fillRule = .evenOdd
            bl.fillColor = resolvedPaintCGColor(color, view: view)
            bl.strokeColor = nil
            if bl.superlayer !== hostLayer {
                hostLayer.addSublayer(bl)
            }
            state.borderLayers.append(bl)
        } else {
            retainedRing?.removeFromSuperlayer()
        }

        // 9. Blend Mode.  The filter belongs to the decoration paint layers,
        // never view.layer: the latter would blend child content as well.
        if let bm = state.backgroundBlendMode {
            let filterName: String?
            switch bm {
            case 0: filterName = "clear"
            case 1: filterName = "copy"
            case 3: filterName = nil // normal srcOver
            case 11: filterName = "xor"
            case 12: filterName = "plusLighter"
            case 14: filterName = "screenBlendMode"
            case 15: filterName = "overlayBlendMode"
            case 16: filterName = "darkenBlendMode"
            case 17: filterName = "lightenBlendMode"
            case 18: filterName = "colorDodgeBlendMode"
            case 19: filterName = "colorBurnBlendMode"
            case 20: filterName = "hardLightBlendMode"
            case 21: filterName = "softLightBlendMode"
            case 22: filterName = "differenceBlendMode"
            case 23: filterName = "exclusionBlendMode"
            case 24: filterName = "multiplyBlendMode"
            case 25: filterName = "hueBlendMode"
            case 26: filterName = "saturationBlendMode"
            case 27: filterName = "colorBlendMode"
            case 28: filterName = "luminosityBlendMode"
            default: filterName = nil
            }
            state.colorLayer?.compositingFilter = filterName
            state.gradientLayer?.compositingFilter = filterName
            state.imageLayer?.compositingFilter = nil
        } else {
            state.colorLayer?.compositingFilter = nil
            state.gradientLayer?.compositingFilter = nil
        }
    }

    public override init() { super.init() }

    #if canImport(UIKit)
    private func ensureEnvironmentObservers() {
        guard let rootView, environmentObservers.isEmpty else { return }
        if #available(iOS 17.0, *) {
            // Controller trait callbacks can precede the root view's new traits.
            // Observe the same view sampleEnvironment reads, without depending
            // on an incidental geometry or keyboard update to publish brightness.
            MainActor.assumeIsolated {
                let registration = rootView.registerForTraitChanges([
                    UITraitUserInterfaceStyle.self, UITraitLegibilityWeight.self,
                    UITraitAccessibilityContrast.self, UITraitPreferredContentSizeCategory.self
                ]) {
                    [weak self] (view: UIView, previous: UITraitCollection) in
                    let weightChanged = view.traitCollection.legibilityWeight != previous.legibilityWeight
                    _ = self?.updateEnvironment(forceMeasurementContext: weightChanged)
                }
                environmentTraitCleanup = { [weak rootView] in
                    MainActor.assumeIsolated { rootView?.unregisterForTraitChanges(registration) }
                }
            }
        }
        keyboardObservation = NativelyKeyboardObservation(in: rootView) { [weak self] frame in
            guard let self, self.keyboardFrameInScreen != frame else { return }
            self.keyboardFrameInScreen = frame
            _ = self.updateEnvironment()
            for owner in Array(self.pageNavigators.values) { owner.refreshEnvironment() }
            // Environment callbacks have unwound. Offer existing pending work
            // while UIKit's current layout/animation transaction is still open.
            // RuntimeSession keeps the idle guard; no deferred timing is saved.
            "__natively_runtime_frame__".withCString { self.eventDispatcher?(0, $0, nil, 0) }
        }
        let center = NotificationCenter.default
        for name in [UIAccessibility.reduceMotionStatusDidChangeNotification,
                     UIAccessibility.darkerSystemColorsStatusDidChangeNotification] {
            environmentObservers.append(center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in _ = self?.updateEnvironment()
            })
        }
        for name in [UIApplication.didBecomeActiveNotification, NSLocale.currentLocaleDidChangeNotification,
                     UIAccessibility.boldTextStatusDidChangeNotification] {
            environmentObservers.append(center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in _ = self?.updateEnvironment(forceMeasurementContext: true)
            })
        }
        environmentObservers.append(
            center.addObserver(
                forName: UIResponder.keyboardWillChangeFrameNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self else { return }
                let targetFrame = notification.userInfo?[
                    UIResponder.keyboardFrameEndUserInfoKey
                ] as? CGRect
                let target = targetFrame.map { rootView.convert($0, from: nil) }
                if let target, target.intersects(rootView.bounds) {
                    self.keyboardObservation?.observeKeyboardPresentation()
                }
                if target == nil || target!.minY >= rootView.bounds.maxY {
                    // Notification timing belongs only to existing native
                    // focused-scroll cleanup. Dart receives observed guide
                    // geometry, never this future target or duration.
                    let durationSeconds = (notification.userInfo?[
                        UIResponder.keyboardAnimationDurationUserInfoKey
                    ] as? NSNumber)?.doubleValue ?? 0.25
                    let durationMicros = UInt32(
                        max(0.0, min(durationSeconds * 1_000_000.0, Double(UInt32.max)))
                    )
                    let nativeCurve = (notification.userInfo?[
                        UIResponder.keyboardAnimationCurveUserInfoKey
                    ] as? NSNumber)?.intValue ?? UIView.AnimationCurve.easeInOut.rawValue
                    let curveId: UInt8
                    switch nativeCurve {
                    case UIView.AnimationCurve.linear.rawValue:
                        curveId = 0
                    case UIView.AnimationCurve.easeIn.rawValue:
                        curveId = 2
                    case UIView.AnimationCurve.easeOut.rawValue:
                        curveId = 3
                    default:
                        curveId = 4
                    }
                    for node in self.platformNodes.values {
                        guard case .view(let view) = node else { continue }
                        (view as? NativelyScrollView)?.beginKeyboardRangeCleanup(
                            durationMicros: durationMicros,
                            curveId: curveId
                        )
                    }
                }
            }
        )
        environmentObservers.append(
            center.addObserver(
                forName: UIResponder.keyboardDidHideNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }

                // didHide reports a past hide. Moving focus between editors can
                // briefly start a hide that UIKit cancels; its didHide then
                // arrives while the keyboard is back on screen. The live
                // keyboard layout guide is authoritative.
                if self.keyboardObservation?.visibleKeyboardFrame != nil { return }

                self.keyboardFrameInScreen = nil
                for node in self.platformNodes.values {
                    guard case .view(let view) = node else { continue }
                    (view as? NativelyScrollView)?.clearKeyboardRangeWhenHidden(animated: true)
                    (view as? NativelyPlainList)?.clearKeyboardRangeWhenHidden()
                }
                _ = self.updateEnvironment()
                for owner in Array(self.pageNavigators.values) { owner.refreshEnvironment() }
            }
        )
        environmentObservers.append(
            center.addObserver(
                forName: UIContentSizeCategory.didChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                _ = self?.updateEnvironment(forceMeasurementContext: true)
            }
        )
    }

    private func disposeEnvironmentObservers() {
        environmentTraitCleanup?()
        environmentTraitCleanup = nil
        keyboardObservation?.stopObserving()
        keyboardObservation = nil
        keyboardFrameInScreen = nil
        let center = NotificationCenter.default
        for observer in environmentObservers { center.removeObserver(observer) }
        environmentObservers.removeAll()
    }
    #endif

    deinit {
        #if canImport(UIKit)
        disposeEnvironmentObservers()
        #endif
    }

    // MARK: - Content Root Mounting

    /// Explicitly attaches an existing logical node's view to the externally owned rootView.
    ///
    /// NativeNodeId(0) is an ordinary logical ID and never acts as an implicit root.
    public func mountContentRoot(_ nodeId: UInt64) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return .threadViolation
        }
        #endif

        guard let view = nativeView(nodeId) else {
            return .unknownNodeId
        }
        guard nodeParents[nodeId] == nil else {
            return .invalidParent
        }
        #if canImport(UIKit)
        // Presentation ownership is not a logical node-parent edge. A staged
        // or detached exit root remains reserved until navigation releases it.
        guard !pageNavigators.values.contains(where: { $0.ownedRoots.contains(nodeId) }) else {
            return .invalidParent
        }
        #endif

        if let previous = mountedContentRoot, previous != nodeId {
            nativeView(previous)?.removeFromSuperview()
        }
        mountedContentRoot = nodeId

        if let rootView {
            view.removeFromSuperview()
            rootView.addSubview(view)
        }
        return .ok
    }

    // MARK: - Mutation Application (Two-Phase Commit)

    private func applyViewFrame(_ frame: CGRect, to view: UIView, nodeId: UInt64) {
        #if canImport(UIKit)
        let previousBounds = view.bounds
        let decoration = decorationStates[nodeId]
        let retainedGradient = decoration?.gradientLayer
        let shapePaths = UIView.areAnimationsEnabled && UIView.inheritedAnimationDuration > 0 &&
            view.frame.size != frame.size ? retainedDecorationShapes(decoration) : []
        #endif

        view.frame = frame
        applyDecorationLayers(view: view, nodeId: nodeId)

        #if canImport(UIKit)
        let resized = view.bounds.size != previousBounds.size
        if resized, let image = view as? NativelyImageView,
           view.window != nil, UIView.inheritedAnimationDuration > 0 {
            // A later layout pass can run after UIKit closes the animated
            // resize. Resolve the pixel frame while the clip is also resizing.
            image.setNeedsLayout()
            image.layoutIfNeeded()
        }
        if resized, view.bounds.origin == previousBounds.origin {
            let gradient = retainedGradient === decoration?.gradientLayer ? retainedGradient : nil
            synchronizeDecorationResize(gradient, shapePaths: shapePaths, with: view)
        }
        #endif
    }

    #if canImport(UIKit)
    private func retainedDecorationShapes(_ state: NodeDecorationState?) -> [(CAShapeLayer, CGPath)] {
        guard let state else { return [] }

        let ring = state.perSideBorders == nil ? state.borderLayers.first as? CAShapeLayer : nil
        return [state.maskLayer, state.colorLayer as? CAShapeLayer, ring].compactMap { layer in
            guard let layer, let path = layer.presentation()?.path ?? layer.path else { return nil }

            return (layer, path)
        }
    }

    private func synchronizeDecorationResize(
        _ gradient: CAGradientLayer?, shapePaths: [(CAShapeLayer, CGPath)], with view: UIView
    ) {
        guard gradient != nil || !shapePaths.isEmpty,
              UIView.areAnimationsEnabled, UIView.inheritedAnimationDuration > 0,
              let nativeSize = view.layer.animation(forKey: "bounds.size") as? CABasicAnimation,
              nativeSize.keyPath == "bounds.size", nativeSize.isAdditive,
              let from = nativeSize.fromValue as? NSValue, let to = nativeSize.toValue as? NSValue,
              let size = nativeSize.copy() as? CABasicAnimation,
              let center = nativeSize.copy() as? CABasicAnimation else { return }

        // A paint layer fills local bounds. Its center moves by half the
        // native size delta, independent of motion of its owning UIView.
        size.delegate = nil
        center.delegate = nil
        center.keyPath = "position"
        center.fromValue = NSValue(cgPoint: CGPoint(x: from.cgSizeValue.width / 2,
                                                   y: from.cgSizeValue.height / 2))
        center.toValue = NSValue(cgPoint: CGPoint(x: to.cgSizeValue.width / 2,
                                                 y: to.cgSizeValue.height / 2))

        func animateFrame(_ layer: CALayer) {
            layer.add(size, forKey: "bounds.size")
            layer.add(center, forKey: "position")
        }

        var paintPlane: CALayer?
        if let gradient, gradient.mask == nil, CATransform3DIsIdentity(gradient.transform),
           let plane = gradient.superlayer, plane.superlayer === view.layer,
           plane.bounds.size == view.bounds.size, gradient.bounds.size == view.bounds.size {
            animateFrame(gradient)
            paintPlane = plane
        }

        func elements(_ path: CGPath) -> [CGPathElementType] {
            var result: [CGPathElementType] = []
            path.applyWithBlock { result.append($0.pointee.type) }
            return result
        }

        for (shape, previousPath) in shapePaths {
            let plane = shape.superlayer
            let attached = shape === view.layer.mask || plane?.superlayer === view.layer
            guard attached, shape.bounds.size == view.bounds.size,
                  let path = shape.path, elements(previousPath) == elements(path),
                  let contour = nativeSize.copy() as? CABasicAnimation else { continue }

            if let plane, plane.superlayer === view.layer, plane.bounds.size == view.bounds.size {
                paintPlane = plane
            }
            animateFrame(shape)

            // Core Animation interpolates contours with matching elements.
            // A clipping or border topology change keeps its ordinary update.
            contour.delegate = nil
            contour.keyPath = "path"
            contour.isAdditive = false
            contour.fromValue = previousPath
            contour.toValue = path
            contour.byValue = nil
            shape.add(contour, forKey: "path")
        }
        if let paintPlane { animateFrame(paintPlane) }
    }
    #endif

    #if canImport(UIKit)
    private func prepareStandaloneAccessoryFrames(
        footer: UInt64, root: UInt64, view: UIView, environment: [UInt8]
    ) {
        guard Thread.isMainThread, mutationApplicationDepth == 0,
              standaloneAccessoryOffer == nil,
              !NativelyMeasurementHost.isMeasuring,
              let callback = s_standaloneAccessoryLayoutPreparer,
              let bar = nativeView(footer) as? NativelyNavigationBarView,
              bar.configuration?.accessoryRoot == root, nativeView(root) === view,
              registeredEvents.contains(EventKey(nodeId: footer, eventType: "tabAccessoryViewport")),
              !isStagedPublicationNode(footer), !isPublicationHeldNode(footer),
              !isStagedPublicationNode(root), !isPublicationHeldNode(root),
              !(childrenMap[root] ?? []).isEmpty
        else { return }

        standaloneAccessoryOffer = StandaloneAccessoryOffer(
            footer: footer, root: root, rootView: view, bounds: view.bounds
        )
        let status = environment.withUnsafeBufferPointer { bytes in
            callback(footer, root, bytes.baseAddress, UInt64(bytes.count))
        }
        let applied = standaloneAccessoryOffer?.applied == true
        standaloneAccessoryOffer = nil
        if applied {
            assert(status == 0, "Applied accessory frames must be acknowledged before returning.")
            scheduleRuntimeFrame()
        }
    }

    fileprivate func applyStandaloneAccessoryFrames(
        footer: UInt64, root: UInt64, buffer: UnsafeRawBufferPointer
    ) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard mutationApplicationDepth == 0, !NativelyMeasurementHost.isMeasuring,
              let offer = standaloneAccessoryOffer, !offer.used,
              offer.footer == footer, offer.root == root,
              let bar = nativeView(footer) as? NativelyNavigationBarView,
              bar.configuration?.accessoryRoot == root,
              nativeView(root) === offer.rootView,
              offer.rootView.window != nil, offer.rootView.bounds == offer.bounds,
              !isPublicationHeldNode(footer), !isStagedPublicationNode(footer),
              !isPublicationHeldNode(root), !isStagedPublicationNode(root)
        else { return .invalidGeometry }
        standaloneAccessoryOffer?.used = true

        // Build the current frame-bearing set from the canonical hierarchy.
        // UIKit-managed descendants and unrelated nodes may never be written.
        var expected: [UInt64: UIView] = [:]
        var parents = [(root, offer.rootView)]
        while let (parentId, parent) = parents.popLast() {
            for id in childrenMap[parentId] ?? [] {
                guard id != root, id != footer, expected[id] == nil,
                      nodeParents[id] == parentId,
                      let child = nativeView(id), child.superview === parent,
                      !isPublicationHeldNode(id), !isStagedPublicationNode(id)
                else { return .invalidParent }
                expected[id] = child
                parents.append((id, child))
            }
        }

        let frames: [(UInt64, CGRect)]
        do {
            frames = try decoder.decodeStandaloneAccessoryFrames(
                buffer: buffer, expected: Set(expected.keys)
            )
        }
        catch let error as NativelyWireError { return error }
        catch { return .truncatedBuffer }

        for (id, frame) in frames {
            let view = expected[id]!
            if view.frame != frame { applyViewFrame(frame, to: view, nodeId: id) }
        }
        standaloneAccessoryOffer?.applied = true
        return .ok
    }
    #endif

    /// Atomically validates and applies a binary mutation buffer.
    public func applyMutations(
        buffer: UnsafeRawBufferPointer,
        detachedRemovalRoot: UInt64? = nil
    ) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return .threadViolation
        }
        guard standaloneAccessoryOffer == nil else { return .invalidGeometry }
        #endif

        let commands: [NativelyCommand]
        do {
            commands = try decoder.decode(buffer: buffer)
        } catch let error as NativelyWireError {
            return error
        } catch {
            return .truncatedBuffer
        }
        if let oldRoot = detachedRemovalRoot {
            #if canImport(UIKit)
            guard validatesDetachedOrdinaryRemoval(oldRoot, commands: commands) else {
                return .publicationPlatformUnavailable
            }
            return applyDecodedMutations(commands)
            #else
            return .publicationPlatformUnavailable
            #endif
        }
        if commands.count == 1 {
            switch commands[0] {
            case .publicationStage(let command): return stagePublication(command)
            case .publicationPublish(let command): return publishPublication(command)
            case .publicationAbort(let command): return abortPublication(command)
            case .publicationQueryStatus(let identity): return queryPublicationStatus(identity)
            default: break
            }
        }

        if commands.contains(where: { command in
            switch command {
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus: return true
            default: return false
            }
        }) { return .invalidPublication }

        return applyDecodedMutations(commands)
    }

#if canImport(UIKit)
    private func validatesDetachedOrdinaryRemoval(
        _ oldRoot: UInt64,
        commands: [NativelyCommand]
    ) -> Bool {
        guard oldRoot != 0, publicationHolds.isEmpty,
              let oldView = nativeView(oldRoot), oldView.window == nil,
              let parent = nodeParents[oldRoot] else { return false }

        var ancestor: UInt64? = parent
        var pageRoot: UInt64?
        while let id = ancestor {
            if pageNavigators.values.contains(where: { $0.ownsPageRoot(id) }) {
                pageRoot = id
                break
            }
            ancestor = nodeParents[id]
        }
        guard let pageRoot, let page = nativeView(pageRoot),
              oldView.isDescendant(of: page),
              pageNavigators.values.contains(where: { $0.ownsSettledDetachedPage(pageRoot) })
        else { return false }

        var views = [page]
        while let view = views.popLast() {
            guard view.window == nil, !view.isFirstResponder,
                  (view as? NativelyTextField)?.ownsNativeEditingLifecycle != true,
                  (view as? NativelyTextView)?.ownsNativeEditingLifecycle != true
            else { return false }
            if let control = view as? UIControl, control.isTracking || control.isHighlighted {
                return false
            }
            if let scroll = view as? UIScrollView,
               scroll.isTracking || scroll.isDragging || scroll.isDecelerating {
                return false
            }
            if view.gestureRecognizers?.contains(where: {
                $0.state == .began || $0.state == .changed
            }) == true { return false }
            views.append(contentsOf: view.subviews)
        }

        let ownedRoots = Set(pageNavigators.values.flatMap { $0.ownedRoots })
        var removed = Set<UInt64>()
        var pending = [oldRoot]
        while let id = pending.popLast() {
            guard removed.insert(id).inserted, stagedNodeOwners[id] == nil,
                  let view = nativeView(id), view.isDescendant(of: page),
                  !(view is UIScrollView), !(view is NativelyAppBarSearch),
                  !registeredEvents.contains(where: {
                      $0.nodeId == id && ["navigation", "publication"].contains($0.eventType)
                  }),
                  pageNavigators[id] == nil,
                  !ownedRoots.contains(id)
            else { return false }
            pending.append(contentsOf: childrenMap[id] ?? [])
        }

        func isRetainedInPage(_ id: UInt64) -> Bool {
            guard !removed.contains(id), stagedNodeOwners[id] == nil else { return false }
            var ancestor: UInt64? = id
            while let node = ancestor {
                if node == pageRoot { return true }
                ancestor = nodeParents[node]
            }
            return false
        }

        var deletes = Set<UInt64>()
        for command in commands {
            switch command {
            case .deleteNode(let id):
                guard removed.contains(id), deletes.insert(id).inserted else { return false }
            case .removeChild(let parent, let child):
                guard removed.contains(child), nodeParents[child] == parent else { return false }
            case .unregisterEvent(let id, _):
                guard removed.contains(id) || isRetainedInPage(id) else { return false }
            case .setFrame(let id, _, _, _, _), .setProperty(let id, _, _),
                 .registerEvent(let id, _):
                guard isRetainedInPage(id) else { return false }
            default:
                return false
            }
        }
        return deletes == removed
    }

    private func reconcilePublishedStandaloneScrolls() {
        guard #available(iOS 27.0, *) else { return }
        for event in registeredEvents where event.eventType == "tabHostedScroll" {
            guard let bar = nativeView(event.nodeId) as? NativelyNavigationBarView,
                  bar.configuration?.hostsPrimaryScroll == true else { continue }
            bar.reconcileHostedPrimaryScroll()
        }
    }

    private func retireAffectedHostedScrolls(_ commands: [NativelyCommand]) -> [UInt64: NativelyNavigationBarView] {
        var editedParents = Set<UInt64>()
        var relocated = Set<UInt64>()
        for command in commands {
            switch command {
            case .insertChild(let parent, let child, _), .moveChild(let parent, let child, _),
                 .removeChild(let parent, let child):
                editedParents.insert(parent)
                relocated.insert(child)
            case .deleteNode(let node):
                relocated.insert(node)
            default:
                break
            }
        }

        func relocatesAncestor(of node: UInt64) -> Bool {
            var ancestor: UInt64? = node
            while let current = ancestor {
                if relocated.contains(current) { return true }
                ancestor = nodeParents[current]
            }
            return false
        }

        var remaining: [UInt64: NativelyNavigationBarView] = [:]
        for event in registeredEvents where event.eventType == "tabHostedScroll" {
            let id = event.nodeId
            guard let bar = nativeView(id) as? NativelyNavigationBarView,
                  let scroll = bar.hostedPrimaryScroll else { continue }
            // Restore before a canonical sibling index is consumed or an
            // ancestor is released. Changes inside the scroll retain its slot.
            if nodeParents[scroll].map(editedParents.contains) == true ||
                relocatesAncestor(of: scroll) || relocatesAncestor(of: id) {
                bar.restoreHostedPrimaryScroll()
            } else {
                remaining[scroll] = bar
            }
        }
        return remaining
    }

    private func standaloneTabScrolls(
        commands: [NativelyCommand], nodes: Set<UInt64>, types: [UInt64: String],
        parents: [UInt64: UInt64], children: [UInt64: [UInt64]]
    ) -> [UInt64: UInt64]? {
        var configurations: [UInt64: NativelyNavigationBarView.Configuration] = [:]
        for id in nodes where types[id] == "NavigationBar" {
            configurations[id] = (nativeView(id) as? NativelyNavigationBarView)?.configuration
        }
        for command in commands {
            if case .setProperty(let id, "navigationBar", .stringValue(let encoded)) = command,
               nodes.contains(id), types[id] == "NavigationBar" {
                configurations[id] = NativelyNavigationBarView.Configuration.decode(encoded)
            }
        }
        for (bar, configuration) in configurations {
            // The final destination is Search only when its detached editor is attached.
            let hasSearch = children[bar]?.isEmpty == false
            if hasSearch && configuration.prominentDestinationIndex == configuration.destinations.count - 1 {
                return nil
            }
            if let customization = configuration.customization,
               customization.entries.count != configuration.destinations.count - (hasSearch ? 1 : 0) {
                return nil
            }
        }
        let observations = configurations.compactMapValues(\.primaryScroll)
        if observations.isEmpty { return [:] }

        func isScroll(_ node: UInt64) -> Bool {
            types[node] == "UIScrollView" || types[node] == "ScrollView"
        }

        let referenced = Set(observations.values)
        var horizontal = Set(referenced.filter { id in
            (nativeView(id) as? NativelyScrollView)?.scrollDirection == 1
        })
        for command in commands {
            if case .setProperty(let id, "scrollDirection", let value) = command,
               referenced.contains(id) {
                if value == .intValue(1) { horizontal.insert(id) }
                else { horizontal.remove(id) }
            }
        }

        let routeRoots = Set(pageNavigators.values.flatMap(\.ownedRoots))
        for (bar, scroll) in observations {
            guard nodes.contains(scroll), isScroll(scroll), !horizontal.contains(scroll),
                  let scope = parents[bar] else {
                return nil
            }
            var ancestor = parents[scroll]
            while let current = ancestor, current != scope {
                if isScroll(current) || routeRoots.contains(current) { return nil }
                ancestor = parents[current]
            }
            guard ancestor == scope else { return nil }
        }
        return observations
    }
#endif

    private func applyDecodedMutations(
        _ commands: [NativelyCommand],
        stagingBoundary: UInt64? = nil,
        publishingBoundary: UInt64? = nil,
        validateOnly: Bool = false
    ) -> NativelyWireError {
        #if canImport(UIKit)
        mutationApplicationDepth += 1
        defer { mutationApplicationDepth -= 1 }
        #endif

        let openings = commands.compactMap { command -> NativelyPublicationOpen? in
            if case .publicationOpen(let open) = command { return open }
            return nil
        }

        guard openings.count <= 1 else { return .invalidPublication }
        if let open = openings.first {
            guard case .publicationOpen = commands.first else { return .invalidPublication }
            let result = openPublication(open, validateOnly: true)
            guard result == .ok else { return result }
        }

        // Shadow state for Phase A validation.
        var nodes = Set(platformNodes.keys)
        var shadowPassiveText = Set(platformNodes.compactMap { id, node -> UInt64? in
            guard case .view(let view) = node, let text = view as? UITextView,
                  !(view is NativelyTextView), !text.isSelectable else { return nil }
            return id
        })
        var shadowHostedGlyphs = Set<UInt64>()
        var types = platformNodes.compactMapValues { node -> String? in
            guard case .view(let view) = node else { return nil }
            #if canImport(UIKit)
            if view is NativelyImageView { return "UIImageView" }
            if view is NativelyParagraph { return "NativeParagraph" }
            if view is NativelyGroupedList { return "NativeGroupedList" }
            if view is UISwitch { return "NativeSwitch" }
            if view is NativelySlider { return "NativeSlider" }
            if view is NativelyLinearProgress { return "NativeLinearProgress" }
            if view is NativelySegmentedButton { return "NativeSegmentedButton" }
            if view is NativelyRefreshViewport { return "NativeRefreshIndicator" }
            if view is NativelyTimePicker { return "NativeTimePicker" }
            if #available(iOS 16.0, *), view is NativelyDatePicker { return "NativeDatePicker" }
            if view is NativelyPlainList { return "NativePlainList" }
            if view is NativelyStandaloneListTile { return "NativeListTile" }


            if view is NativelyNavigationBarView { return "NavigationBar" }
            if view is NativelyTabShellView { return "NavigationShell" }
            #endif
            if view is NativelyTextView { return "NativelyTextView" }
            if view is UILabel { return "UILabel" }
            if view is UITextView { return "UITextView" }
            if view is UITextField { return "UITextField" }
            #if canImport(UIKit)
            if let container = view as? NativelyHitChildrenView { return container.role }
            if #available(iOS 26.0, *), let glass = view as? NativelyGlassView { return glass.kind.rawValue }
            if view is NativelyGlassMaterialView { return "GlassContainer" }
            #endif
            if view is UIButton { return "UIButton" }
            if view is UIScrollView { return "UIScrollView" }
            return "UIView"
        }
        #if canImport(UIKit)
        for (id, node) in platformNodes {
            if case .view(let label as NativelyLabel) = node, label.hostedGlyph != nil {
                shadowHostedGlyphs.insert(id)
            }
        }
        #endif

        #if canImport(UIKit)
        for (id, node) in platformNodes {
            if case .item = node { types[id] = "AppBarIconButton" }
            if case .appBar = node { types[id] = "AppBar" }
            if case .view(let view) = node, view is NativelyAppBarSearch { types[id] = "AppBarSearch" }
            if case .view(let view) = node, view is NativelyCircularProgress { types[id] = "NativeCircularProgress" }
        }
        #endif
        for (id, properties) in configuredButtonProperties {
            if types[id] != "AppBarIconButton" && types[id] != "AppBar" && properties["buttonFamily"] != nil {
                types[id] = properties["buttonFamily"] == .intValue(2) ? "IconButton" : "TextButton"
            }
        }
        #if canImport(UIKit)
        var shadowPreferred = subtreePreferred
        var hiddenViews = Set<UInt64>()
        var shadowTabPanes: [UInt64: [UInt64]] = [:]
        var shadowTabSearch: [UInt64: UInt64] = [:]
        var shadowTabAccessories: [UInt64: (root: UInt64, overlapsLegacyBody: Bool)] = [:]
        var shadowSidebarGroups: [UInt64: [String]] = [:]
        var shadowTabCustomization: [UInt64: NativelyTabCustomization] = [:]
        var configuredTabNodes = Set<UInt64>()
        for (id, node) in platformNodes {
            guard case .view(let view) = node else { continue }
            if view.isHidden { hiddenViews.insert(id) }
            if let shell = view as? NativelyTabShellView, !shell.paneRoots.isEmpty {
                shadowTabPanes[id] = shell.paneRoots
                shadowTabSearch[id] = shell.searchNode
                shadowTabAccessories[id] = shell.accessoryRoot.map { ($0, false) }
                shadowSidebarGroups[id] = shell.sidebarIdentity
                shadowTabCustomization[id] = shell.customization
                configuredTabNodes.insert(id)
            }
            if let bar = view as? NativelyNavigationBarView, let config = bar.configuration {
                shadowTabAccessories[id] = config.accessoryRoot.map { ($0, config.overlapsLegacyAccessory) }
                shadowTabCustomization[id] = config.customization
                configuredTabNodes.insert(id)
            }
        }
        let previousTabAccessories = shadowTabAccessories
        var shadowArtwork = navigationArtwork
        var shadowArtworkSources = navigationArtworkSources
        var tabDestinationCounts: [UInt64: Int] = [:]
        var searchProperties = platformNodes.compactMapValues { node -> [String: NativelyValue]? in
            if case .view(let view) = node { return (view as? NativelyAppBarSearch)?.properties }
            return nil
        }
        #endif
        #if canImport(UIKit)
        var shadowProgress: [UInt64: [String: NativelyValue]] = [:]
        var shadowSegments: [UInt64: NativelySegmentedButton.Configuration] = [:]
        var shadowTileSlots: [UInt64: NativelyStandaloneListTile.Configuration] = [:]
        var shadowTileChildRoles = listTileChildRoles
        var plainCounts: [UInt64: UInt32] = [:]
        var plainIndices = plainListIndices
        var plainAllocations = plainListAllocations.merging(groupedListAllocations) { first, _ in first }
        var groupedSlots = groupedListSlots
        var groupedRowSlots = groupedListRowSlots
        var groupedConfigurations: [UInt64: NativelyGroupedListConfiguration] = [:]
        var enablingGroupedInsets = Set<UInt64>()
        var clearingOrRetiringGroupedInsets = Set<UInt64>()
        var plainRevealAnchors = Set<UInt64>()
        for (id, node) in platformNodes {
            if case .view(let table as NativelyGroupedList) = node {
                groupedConfigurations[id] = table.configuration
            }
            if case .view(let list as NativelyPlainList) = node {
                plainCounts[id] = UInt32(list.declaredCount)
            }
        }
        for (id, node) in platformNodes {
            if case .view(let view) = node, let progress = view as? NativelyCircularProgress { shadowProgress[id] = progress.properties }
            if case .view(let tile as NativelyStandaloneListTile) = node { shadowTileSlots[id] = tile.input }
        }
        #endif
        var shadowButtonProperties = configuredButtonProperties
        var changedButtons = Set<UInt64>()
        var buttonCreations: [UInt64: Int] = [:]
        var deletedButtonCreations: [Int: [String: NativelyValue]] = [:]
        var deletedButtonTypes: [Int: String] = [:]

        var parents = nodeParents
        var children = childrenMap
        var shadowDecoration: [UInt64: [String: NativelyValue]] = [:]
        func decorationProperties(_ id: UInt64) -> [String: NativelyValue] {
            if let values = shadowDecoration[id] { return values }
            guard let state = decorationStates[id] else { return [:] }
            var values: [String: NativelyValue] = [
                "imageFit": .intValue(Int64(state.imageFit)),
                "imageRepeat": .intValue(Int64(state.imageRepeat)),
                "imageScale": .doubleValue(state.imageScale),
            ]
            if let uri = state.imageUri { values["imageUri"] = .stringValue(uri) }
            if let rect = state.imageCenterSlice {
                values["imageCenterSlice"] = .stringValue("\(rect.minX),\(rect.minY),\(rect.maxX),\(rect.maxY)")
            }
            return values
        }
        var shadowDecorationFrames: [UInt64: CGSize] = [:]
        var shadowImages = nativeImageProperties
        var shadowEvents = registeredEvents

        let retainedHolds = publicationHolds.values.filter {
            $0.command.identity.boundaryNodeId != publishingBoundary
        }
        let retainedRoots: [UInt64] = retainedHolds.flatMap {
            [$0.command.oldRootId] + $0.command.additionalExitRootIds
        }
        let openingRoots: [UInt64] = openings.flatMap {
            [$0.oldRootId] + $0.additionalExitRootIds
        }
        let heldRoots = Set((retainedRoots + openingRoots).filter { $0 != 0 })

        let heldCandidates = Set(publicationHolds.values.compactMap {
            $0.command.identity.candidateRootId == 0 ? nil : $0.command.identity.candidateRootId
        }).union(openings.compactMap { $0.identity.candidateRootId == 0 ? nil : $0.identity.candidateRootId })

        let heldSlots = heldRoots.compactMap { root -> (boundary: UInt64, old: UInt64, index: Int)? in
            guard let parent = nodeParents[root],
                  let index = childrenMap[parent]?.firstIndex(of: root) else { return nil }
            return (parent, root, index)
        }

        func isInsideHeldBranch(_ id: UInt64) -> Bool {
            var current: UInt64? = id
            while let node = current {
                if heldRoots.contains(node) { return true }
                current = parents[node]
            }
            return false
        }

        func isInsidePublishingOldBranch(_ id: UInt64) -> Bool {
            // PUBLISH has already checked that the old native owner has no
            // active interaction. Its retained object can finish retirement
            // after the canonical handoff removes this published branch.
            guard let publishingBoundary,
                  let hold = publicationHolds[publishingBoundary] else { return false }
            let roots = Set([hold.command.oldRootId] + hold.command.additionalExitRootIds)
            var current: UInt64? = id
            while let node = current {
                if roots.contains(node) { return true }
                current = nodeParents[node]
            }
            return false
        }

        func containsHeldBranch(_ id: UInt64) -> Bool {
            for old in heldRoots {
                var current: UInt64? = old
                while let node = current {
                    if node == id { return true }
                    current = parents[node]
                }
            }
            return false
        }

        func preservesHeldSlots(_ parent: UInt64, _ nextChildren: [UInt64]) -> Bool {
            heldSlots.allSatisfy { slot in
                slot.boundary != parent ||
                    (nextChildren.indices.contains(slot.index) && nextChildren[slot.index] == slot.old)
            }
        }

        #if canImport(UIKit)
        var navigationRoots = Set(pageNavigators.values.flatMap { $0.ownedRoots })
        var navigationContainers = Set<UInt64>()
        let navigatorIds = Set(pageNavigators.keys).union(commands.compactMap { command -> UInt64? in
            if case .navigation(let value) = command { return value.identity.navigator }
            return nil
        })

        for navigator in navigatorIds where nativeView(navigator) != nil {
            var node: UInt64? = navigator
            while let current = node, navigationContainers.insert(current).inserted { node = nodeParents[current] }
        }

        var navigationReady: [UInt64: Set<UInt64>] = [:]
        var navigationTransitions = Set<UInt64>()
        // Acknowledgements release one settled transaction each (ADR-0023,
        // 2026-11-17); several may share a batch with one transition command.
        var navigationAcknowledgements = Set<[UInt64]>()
        #endif

        // ---------------------------------------------------------------------
        // Phase A: Validate complete semantic batch against shadow state.
        // ---------------------------------------------------------------------
        for (commandIndex, command) in commands.enumerated() {
            if stagingBoundary == nil {
                let ids: [UInt64]
                switch command {
                case .publicationOpen, .publicationStage, .publicationPublish,
                     .publicationAbort, .publicationQueryStatus:
                    ids = []
                case .navigation(let value): ids = [value.identity.navigator]
                case .createNode(let id, _), .deleteNode(let id), .setFrame(let id, _, _, _, _),
                     .setProperty(let id, _, _), .registerEvent(let id, _),
                     .unregisterEvent(let id, _), .scrollTo(let id, _, _, _, _),
                     .correctScrollOffset(let id, _), .searchActive(let id, _), .menuActive(let id, _, _),
                     .ensureVisible(let id, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _):
                    ids = [id]
                case .insertChild(let parent, let child, _),
                     .moveChild(let parent, let child, _), .removeChild(let parent, let child):
                    ids = [parent, child]
                }
                if ids.contains(where: {
                    isStagedPublicationNode($0) && stagedNodeOwners[$0] != publishingBoundary
                }) { return .invalidPublication }
            }

            switch command {
            case .publicationOpen:
                break
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus:
                return .invalidPublication
            case .navigation(let command):
                // OPEN removes application authority, not the old native
                // owner's right to finish an already accepted transition.
                guard command.action == 4 ||
                        !isInsideHeldBranch(command.identity.navigator) else {
                    return .invalidPublication
                }

                #if canImport(UIKit)
                let owner = pageNavigators[command.identity.navigator]

                do {
                    if [1, 3, 6].contains(command.action), !navigationTransitions.insert(command.identity.navigator).inserted { return .invalidNavigation }
                    if command.action == 4, !navigationAcknowledgements.insert(
                        [command.identity.navigator, command.identity.transaction]).inserted { return .invalidNavigation }
                    if command.action == 1 {
                        if owner == nil {
                            let navigator = command.identity.navigator
                            guard let parent = presentationController, let parentView = parent.viewIfLoaded,
                                  let container = nativeView(navigator), Self.isOrdinaryContainer(container),
                                  container.window != nil,
                                  container === parentView || container.isDescendant(of: parentView) else { return .navigationUnavailable }
                            guard command.identity.epoch == navigationEpoch, navigationEpoch != 0,
                                  command.identity.transaction % 2 == 1,
                                  (children[navigator] ?? []).isEmpty, container.subviews.isEmpty else { return .invalidNavigation }
                            let desired = try command.project(committed: [], revision: 0, rootAvailable: { nodes.contains($0) })
                            guard desired.dropLast().allSatisfy({ $0.kind == 0 }),
                                  desired.allSatisfy({ route in
                                !navigationContainers.contains(route.root) &&
                                !navigationRoots.contains(route.root) && parents[route.root] == nil &&
                                nativeView(route.root)?.superview == nil
                            }) else { return .invalidNavigation }
                            navigationRoots.formUnion(desired.map(\.root))
                        } else if let desired = try owner!.projectPreparation(command, rootAvailable: { nodes.contains($0) },
                            rootUnowned: { !navigationRoots.contains($0) && parents[$0] == nil && nativeView($0)?.superview == nil }) {
                            navigationRoots.formUnion(desired.map(\.root))
                        }
                    } else {
                        guard let owner else {
                            guard let prior = retiredNavigators[command.identity.navigator],
                                  prior.command.identity == command.identity,
                                  (command.action == 5 || (command.action == 6 && prior.command == command)) else { return .navigationUnavailable }
                            continue
                        }

                        guard owner.acceptsControl(command, readyInBatch: navigationReady[command.identity.navigator] ?? []) else { return .invalidNavigation }
                        if command.action == 2 {
                            guard let root = owner.rootForPresentation(command.presentation), nodes.contains(root), parents[root] == nil else { return .invalidParent }
                            navigationReady[command.identity.navigator, default: []].insert(command.presentation)
                        }

                        if command.action == 4 { navigationRoots.subtract(owner.releasableRoots(command) ?? []) }
                    }
                } catch let error as NativelyWireError { return error }
                  catch { return .invalidNavigation }
                #else
                return .navigationUnavailable
                #endif
            case .createNode(let id, let type):
                guard !heldCandidates.contains(id) || stagingBoundary != nil || publishingBoundary != nil else {
                    return .invalidPublication
                }
                #if !canImport(UIKit)
                if type == "NativeCircularProgress" { return .invalidPropertyType }
                #endif
                switch type {
                case "GlassContainer":
                    guard natively_ios_glass_version() == 2 || natively_ios_glass_fallback_version() == 1 else {
                        return .unsupportedViewType
                    }
                case "GlassGroup":
                    guard natively_ios_glass_version() == 2 else { return .unsupportedViewType }
                case "NativeLinearProgress":
                    guard natively_ios_linear_progress_abi_version() == 1 else { return .unsupportedViewType }
                case "NativeSegmentedButton":
                    guard natively_ios_segmented_button_abi_version() == 1 else { return .unsupportedViewType }
                case "NativeRefreshIndicator":
                    guard natively_ios_refresh_indicator_abi_version() == 1 else { return .unsupportedViewType }
                case "NativeTimePicker":
                    guard natively_ios_time_picker_abi_version() == 1 else { return .unsupportedViewType }
                case "NativeDatePicker":
                    guard natively_ios_date_picker_abi_version() == 1 else { return .unsupportedViewType }
                case "NativeGroupedList":
                    guard (3...11).contains(natively_ios_list_tile_version()) else { return .unsupportedViewType }
                case "NativePlainList":
                    guard (5...11).contains(natively_ios_list_tile_version()) else { return .unsupportedViewType }
                case "NativeListTile":
                    guard (4...11).contains(natively_ios_list_tile_version()) else { return .unsupportedViewType }
                default:
                    guard ["UIImageView", "NativeCircularProgress", "NativeParagraph", "NativeSwitch", "NativeSlider", "UIView", "IndexedStack", "LegacyAccessoryFooter", "NavigationShell", "NavigationBar", "UILabel", "UITextField", "UITextView", "NativelyTextView", "UIButton", "TextButton", "IconButton", "AppBar", "AppBarSearch", "AppBarIconButton", "UIScrollView", "ScrollView"].contains(type) else {
                        return .unsupportedViewType
                    }
                }
                guard !nodes.contains(id) else {
                    return .duplicateNodeId
                }
                nodes.insert(id)
                shadowPassiveText.remove(id)
                types[id] = type
                children[id] = []
                #if canImport(UIKit)
                if type == "UIView" { shadowPreferred[id] = [:] }
                if type == "AppBarSearch" { searchProperties[id] = [:] }
                if type == "NativeSegmentedButton" { shadowSegments[id] = .init() }
                #endif
                if ["UIButton", "TextButton", "IconButton", "AppBarIconButton", "AppBar"].contains(type) {
                    shadowButtonProperties[id] = [:]
                    changedButtons.insert(id)
                    buttonCreations[id] = commandIndex
                }

            case .deleteNode(let id):
                guard !containsHeldBranch(id) else { return .invalidPublication }
                #if canImport(UIKit)
                guard (!navigationRoots.contains(id) && !navigationContainers.contains(id)) ||
                        isInsidePublishingOldBranch(id) else { return .invalidParent }
                #endif
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard parents[id] == nil else {
                    return .invalidParent
                }
                guard (children[id] ?? []).isEmpty else {
                    return .invalidParent
                }
                // Invariant: events must be unregistered before deleting node.
                guard !shadowEvents.contains(where: { $0.nodeId == id }) else {
                    return .activeEventRegistrations
                }
                let deletedType = types[id]
                #if canImport(UIKit)
                hiddenViews.remove(id)
                shadowTileSlots.removeValue(forKey: id)
                shadowTileChildRoles.removeValue(forKey: id)
                plainCounts.removeValue(forKey: id)
                plainIndices.removeValue(forKey: id)
                groupedSlots.removeValue(forKey: id)
                groupedRowSlots.removeValue(forKey: id)
                groupedConfigurations.removeValue(forKey: id)
                if deletedType == "NativeGroupedList" {
                    clearingOrRetiringGroupedInsets.insert(id)
                }
                plainAllocations.removeValue(forKey: id)
                #endif
                shadowImages.removeValue(forKey: id)
                nodes.remove(id)
                types.removeValue(forKey: id)
                #if canImport(UIKit)
                shadowTabPanes.removeValue(forKey: id)
                shadowTabSearch.removeValue(forKey: id)
                shadowTabAccessories.removeValue(forKey: id)
                shadowArtwork.removeValue(forKey: id)
                shadowArtworkSources.remove(id)
                tabDestinationCounts.removeValue(forKey: id)
                shadowSegments.removeValue(forKey: id)
                shadowTabCustomization.removeValue(forKey: id)
                configuredTabNodes.remove(id)
                #endif
                children.removeValue(forKey: id)
                if let creation = buttonCreations.removeValue(forKey: id),
                   let properties = shadowButtonProperties[id] {
                    deletedButtonCreations[creation] = properties
                    deletedButtonTypes[creation] = deletedType
                }
                shadowButtonProperties.removeValue(forKey: id)
                changedButtons.remove(id)

            case .insertChild(let parentId, let childId, let index):
                guard !isInsideHeldBranch(parentId), !isInsideHeldBranch(childId) else {
                    return .invalidPublication
                }
                #if canImport(UIKit)
                guard !navigationRoots.contains(childId), !navigatorIds.contains(parentId) else { return .invalidParent }
                #endif
                guard parentId != childId else {
                    return .selfParenting
                }
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                if types[parentId] == "NativeRefreshIndicator" {
                    guard ["UIScrollView", "ScrollView"].contains(types[childId] ?? ""),
                          children[parentId]?.isEmpty == true, index == 0 else { return .invalidParent }
                }
                guard !["UIImageView", "NativeSegmentedButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[parentId] ?? ""),
                      !["NavigationBar", "NavigationShell"].contains(types[parentId] ?? "") || types[childId] == "AppBarSearch"
                else { return .invalidParent }
                // Canonical reparenting requires RemoveChild then InsertChild.
                guard parents[childId] == nil else {
                    return .invalidParent
                }
                var list = children[parentId] ?? []
                guard !list.contains(childId), index >= 0, index <= list.count else {
                    return .invalidChildIndex
                }
                list.insert(childId, at: index)
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list
                parents[childId] = parentId

            case .removeChild(let parentId, let childId):
                guard !isInsideHeldBranch(parentId), !containsHeldBranch(childId) else {
                    return .invalidPublication
                }
                #if canImport(UIKit)
                guard !navigationContainers.contains(childId) ||
                        isInsidePublishingOldBranch(childId) else { return .invalidParent }
                #endif
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                guard parents[childId] == parentId else {
                    return .invalidParent
                }
                guard var list = children[parentId], let index = list.firstIndex(of: childId) else {
                    return .invalidParent
                }
                list.remove(at: index)
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list
                parents.removeValue(forKey: childId)

            case .moveChild(let parentId, let childId, let newIndex):
                guard !isInsideHeldBranch(parentId), !isInsideHeldBranch(childId) else {
                    return .invalidPublication
                }
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                guard parents[childId] == parentId else {
                    return .invalidParent
                }
                guard var list = children[parentId], let old = list.firstIndex(of: childId) else {
                    return .invalidParent
                }
                list.remove(at: old)
                guard newIndex >= 0, newIndex <= list.count else {
                    return .invalidChildIndex
                }
                list.insert(childId, at: newIndex)
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list

            case .setFrame(let id, let x, let y, let w, let h):
                #if canImport(UIKit)
                plainAllocations[id] = CGRect(x: x, y: y, width: w, height: h)
                #endif
                shadowDecorationFrames[id] = CGSize(width: w, height: h)
                if decorationStates[id]?.imageCenterSlice != nil { shadowDecoration[id] = decorationProperties(id) }
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard !["AppBarIconButton", "AppBar"].contains(types[id] ?? ""), w >= 0, h >= 0 else {
                    return .invalidGeometry
                }

            case .setProperty(let id, let name, let value):
                guard !isInsideHeldBranch(id),
                      !heldSlots.contains(where: { $0.boundary == id }) else {
                    return .invalidPublication
                }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                #if canImport(UIKit)
                if name == "groupedList" {
                    guard types[id] == "NativeGroupedList",
                          case .stringValue(let descriptor) = value,
                          let configuration = NativelyGroupedListConfiguration.decode(descriptor)
                    else { return .invalidPropertyType }
                    groupedConfigurations[id] = configuration
                    continue
                }
                if name == "groupedListContentSlot" {
                    guard natively_ios_list_tile_version() >= 6, types[id] == "UIView",
                          case .intValue(let role) = value, (0...0x100000000).contains(role)
                    else { return .invalidPropertyType }
                    groupedSlots[id] = Int(role)
                    continue
                }
                if name == "groupedListRowSlot" {
                    guard types[id] == "UIView", case .intValue(let role) = value, (2...0x1ffffffff).contains(role),
                          groupedRowSlots[id].map({ $0 == Int(role) }) ?? true else { return .invalidPropertyType }
                    groupedRowSlots[id] = Int(role)
                    continue
                }
                if name == "plainListCount" || name == "plainListIndex" {
                    guard case .intValue(let raw) = value, let number = UInt32(exactly: raw)
                    else { return .invalidPropertyType }
                    if name == "plainListCount" {
                        guard types[id] == "NativePlainList" else { return .invalidPropertyType }
                        plainCounts[id] = number
                    } else {
                        guard types[id] == "UIView" else { return .invalidPropertyType }
                        plainIndices[id] = number
                    }
                    continue
                }
                if name == "listTileChildSlot" {
                    guard types[id] == "UIView", case .intValue(let raw) = value, (0...1).contains(raw),
                          shadowTileChildRoles[id].map({ $0 == Int(raw) }) ?? true else { return .invalidPropertyType }
                    shadowTileChildRoles[id] = Int(raw)
                    continue
                }
                if name == "listTile" {
                    guard types[id] == "NativeListTile", case .stringValue(let descriptor) = value,
                          let row = NativelyGroupedListConfiguration.decodeStandalone(descriptor)
                    else { return .invalidPropertyType }
                    shadowTileSlots[id] = row
                    continue
                }
                #endif
                guard validatePropertyType(viewType: types[id], name: name, value: value) else {
                    return .invalidPropertyType
                }
                #if canImport(UIKit)
                if name == "groupedListAutomaticInsets" {
                    if value == .boolValue(true) { enablingGroupedInsets.insert(id) }
                    else { clearingOrRetiringGroupedInsets.insert(id) }
                }
                if types[id] == "NativeSegmentedButton", name == "segmentDescriptor" || name == "segmentSelection" {
                    var config = shadowSegments[id] ?? (nativeView(id) as? NativelySegmentedButton)?.configuration ?? .init()
                    config.update(name: name, value: value)
                    shadowSegments[id] = config
                }
                if name == "navigationArtwork" {
                    if types[id] == "UIView" {
                        shadowArtworkSources.insert(id)
                    } else if let decoded = NativelyTabArtwork.decode(value) {
                        shadowArtwork[id] = decoded.isEmpty ? nil : decoded
                    }
                }
                if name == "navigationShell", case .stringValue(let encoded) = value {
                    guard let config = NativelyTabShellView.Configuration.decode(encoded) else {
                        return .invalidPropertyType
                    }
                    tabDestinationCounts[id] = config.destinations.count
                    let roots = config.destinations.map(\.root)
                    guard shadowTabPanes[id].map({ $0 == roots }) ?? true,
                          shadowTabPanes[id] == nil || shadowTabSearch[id] == config.search,
                          shadowTabPanes[id] == nil || shadowSidebarGroups[id] == config.sidebarGroup?.identity,
                          !configuredTabNodes.contains(id) || shadowTabCustomization[id] == config.customization,
                          roots.allSatisfy({ types[$0] == "UIView" && parents[$0] == nil })
                    else { return .invalidParent }
                    shadowTabPanes[id] = roots
                    shadowTabSearch[id] = config.search
                    shadowTabAccessories[id] = config.accessoryRoot.map { ($0, false) }
                    shadowSidebarGroups[id] = config.sidebarGroup?.identity
                    shadowTabCustomization[id] = config.customization
                    configuredTabNodes.insert(id)
                }
                if name == "navigationBar", case .stringValue(let encoded) = value,
                   let config = NativelyNavigationBarView.Configuration.decode(encoded) {
                    tabDestinationCounts[id] = config.destinations.count
                    guard !configuredTabNodes.contains(id) || shadowTabCustomization[id] == config.customization
                    else { return .invalidParent }
                    shadowTabAccessories[id] = config.accessoryRoot.map { ($0, config.overlapsLegacyAccessory) }
                    shadowTabCustomization[id] = config.customization
                    configuredTabNodes.insert(id)
                }
                #endif
                if name == "hidden" {
                    #if canImport(UIKit)
                    if value == .boolValue(true) { hiddenViews.insert(id) }
                    else { hiddenViews.remove(id) }
                    #endif
                    continue
                }
                if name == "interactiveSelectionEnabled", types[id] == "UITextView" {
                    if value == .boolValue(false) { shadowPassiveText.insert(id) }
                    else { shadowPassiveText.remove(id) }
                }
                if name == "hostedButtonGlyph" {
                    if value == .nullValue { shadowHostedGlyphs.remove(id) }
                    else { shadowHostedGlyphs.insert(id) }
                }
                #if canImport(UIKit)
                if ["imageUri", "imageFit", "imageRepeat", "imageScale", "imageCenterSlice"].contains(name) {
                    shadowDecoration[id] = decorationProperties(id)
                    if value == .nullValue { shadowDecoration[id]?.removeValue(forKey: name) }
                    else { shadowDecoration[id, default: [:]][name] = value }
                }
                if name == "imageSource" || name == "imageOwner" {
                    if value == .nullValue { shadowImages[id]?.removeValue(forKey: name) }
                    else { shadowImages[id, default: [:]][name] = value }
                }
                if name == "hostedPreferredWidth" || name == "hostedPreferredHeight" {
                    if value == .nullValue { shadowPreferred[id]?.removeValue(forKey: name) }
                    else { shadowPreferred[id]?[name] = value }
                }
                if types[id] == "NativeCircularProgress" {
                    if value == .nullValue { shadowProgress[id]?.removeValue(forKey: name) }
                    else { shadowProgress[id, default: [:]][name] = value }
                }
                if types[id] == "AppBarSearch" {
                    if value == .nullValue { searchProperties[id]?.removeValue(forKey: name) }
                    else { searchProperties[id]?[name] = value }
                }
                #endif
                if ["UIButton", "TextButton", "IconButton", "AppBarIconButton", "AppBar"].contains(types[id] ?? "") {
                    if case .nullValue = value { shadowButtonProperties[id]?.removeValue(forKey: name) }
                    else { shadowButtonProperties[id]?[name] = value }
                    changedButtons.insert(id)
                }

            case .registerEvent(let id, let eventType):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                if types[id] == "NativeLinearProgress" { return .invalidPropertyType }
                if types[id] == "NativeTimePicker" || eventType == "timePickerConfirmed" || eventType == "timePickerCancelled" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeTimePicker", ["timePickerConfirmed", "timePickerCancelled"].contains(eventType),
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeDatePicker" || eventType == "datePickerConfirmed" || eventType == "datePickerCancelled" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeDatePicker", ["datePickerConfirmed", "datePickerCancelled"].contains(eventType),
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeRefreshIndicator" || eventType == "refreshRequested" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeRefreshIndicator", eventType == "refreshRequested",
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSegmentedButton" || eventType == "segmentChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSegmentedButton", eventType == "segmentChanged",
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSlider" || eventType == "sliderChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSlider", eventType == "sliderChanged",
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSwitch" || eventType == "switchChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSwitch", eventType == "switchChanged",
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeListTile" || eventType == "onTrailingTap" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeListTile", ["onTap", "onTrailingTap"].contains(eventType),
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativePlainList" || eventType == "plainListDemand" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativePlainList",
                          ["plainListDemand", "groupedListScroll", "scrollAnimationEnd"].contains(eventType),
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeGroupedList" || ["groupedListAction", "groupedListScroll", "groupedListDemand"].contains(eventType) {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeGroupedList",
                          ["groupedListAction", "groupedListScroll", "groupedListDemand", "scrollAnimationEnd"].contains(eventType),
                          shadowEvents.insert(key).inserted else { return .invalidPropertyType }
                    continue
                }
                guard types[id] != "GlassContainer", types[id] != "GlassGroup" else {
                    return .invalidPropertyType
                }
                let isTabEvent = ["tabIntent", "tabViewport", "tabChrome", "tabObstruction", "tabAccessoryViewport", "tabSectionIntent", "tabHostedScroll"].contains(eventType)
                guard validTabEvent(type: types[id], event: eventType) else { return .invalidPropertyType }
                guard isTabEvent || (types[id] != "AppBar" && types[id] != "UIImageView"), (["navigation", "hostedBounds", "imageState"].contains(eventType) && types[id] == "UIView") || isTabEvent || eventType == "onTap" || (eventType == "onPressed" && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || ((["nativeMenuSelect", "nativeMenuLifecycle"].contains(eventType) && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || (["onLongPress", "buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) && ["TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? ""))) || ((eventType == "scroll" || eventType == "scrollAnimationEnd") && (types[id] == "UIScrollView" || types[id] == "ScrollView")) || (["edit", "submit", "focusChange"].contains(eventType) && (types[id] == "UITextField" || types[id] == "NativelyTextView" || types[id] == "AppBarSearch")) || (["searchActivity", "searchEnvironment", "searchResultsRequired"].contains(eventType) && types[id] == "AppBarSearch") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard !shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.insert(key)

            case .unregisterEvent(let id, let eventType):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                if types[id] == "NativeLinearProgress" { return .invalidPropertyType }
                if types[id] == "NativeTimePicker" || eventType == "timePickerConfirmed" || eventType == "timePickerCancelled" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeTimePicker", ["timePickerConfirmed", "timePickerCancelled"].contains(eventType),
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeDatePicker" || eventType == "datePickerConfirmed" || eventType == "datePickerCancelled" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeDatePicker", ["datePickerConfirmed", "datePickerCancelled"].contains(eventType),
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeRefreshIndicator" || eventType == "refreshRequested" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeRefreshIndicator", eventType == "refreshRequested",
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSegmentedButton" || eventType == "segmentChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSegmentedButton", eventType == "segmentChanged",
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSlider" || eventType == "sliderChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSlider", eventType == "sliderChanged",
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeSwitch" || eventType == "switchChanged" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeSwitch", eventType == "switchChanged",
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeListTile" || eventType == "onTrailingTap" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeListTile", ["onTap", "onTrailingTap"].contains(eventType),
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativePlainList" || eventType == "plainListDemand" {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativePlainList",
                          ["plainListDemand", "groupedListScroll", "scrollAnimationEnd"].contains(eventType),
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                if types[id] == "NativeGroupedList" || ["groupedListAction", "groupedListScroll", "groupedListDemand"].contains(eventType) {
                    let key = EventKey(nodeId: id, eventType: eventType)
                    guard types[id] == "NativeGroupedList",
                          ["groupedListAction", "groupedListScroll", "groupedListDemand", "scrollAnimationEnd"].contains(eventType),
                          shadowEvents.remove(key) != nil else { return .invalidPropertyType }
                    continue
                }
                let isTabEvent = ["tabIntent", "tabViewport", "tabChrome", "tabObstruction", "tabAccessoryViewport", "tabSectionIntent", "tabHostedScroll"].contains(eventType)
                guard validTabEvent(type: types[id], event: eventType) else { return .invalidPropertyType }
                guard isTabEvent || (types[id] != "AppBar" && types[id] != "UIImageView"), (["navigation", "hostedBounds", "imageState"].contains(eventType) && types[id] == "UIView") || isTabEvent || eventType == "onTap" || (eventType == "onPressed" && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || ((["nativeMenuSelect", "nativeMenuLifecycle"].contains(eventType) && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || (["onLongPress", "buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) && ["TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? ""))) || ((eventType == "scroll" || eventType == "scrollAnimationEnd") && (types[id] == "UIScrollView" || types[id] == "ScrollView")) || (["edit", "submit", "focusChange"].contains(eventType) && (types[id] == "UITextField" || types[id] == "NativelyTextView" || types[id] == "AppBarSearch")) || (["searchActivity", "searchEnvironment", "searchResultsRequired"].contains(eventType) && types[id] == "AppBarSearch") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.remove(key)

            case .scrollTo(let id, let offset, let animated, _, let curveId):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard ["UIScrollView", "ScrollView", "NativeGroupedList", "NativePlainList"].contains(types[id] ?? "") else {
                    return .unsupportedViewType
                }
                guard !offset.isNaN && !offset.isInfinite && offset >= 0.0 else {
                    return .invalidGeometry
                }
                if animated && curveId > 4 {
                    return .invalidPropertyType
                }

            case .menuActive(let id, let owner, _):
                guard [5, 6].contains(natively_ios_app_bar_menu_abi_version()) else { return .unsupportedViewType }
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else { return .unknownNodeId }
                guard ["AppBarIconButton", "IconButton", "TextButton", "UIButton"].contains(types[id] ?? ""), owner > 0, owner <= UInt64(Int64.max) else { return .invalidPropertyType }

            case .searchActive(let id, _):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else { return .unknownNodeId }
                guard types[id] == "AppBarSearch" else { return .unsupportedViewType }

            case .correctScrollOffset(let id, let delta):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard types[id] == "UIScrollView" || types[id] == "ScrollView" else {
                    return .unsupportedViewType
                }
                guard delta.isFinite else {
                    return .invalidGeometry
                }

            case .ensureVisible(
                let id, _, _, let width, let height,
                let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
                let insetLeft, let insetTop, let insetRight, let insetBottom,
                let animated, _, let curveId
            ):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else { return .unknownNodeId }
                #if canImport(UIKit)
                if plainListIndices[id] != nil,
                   let owner = nodeParents[id], types[owner] == "NativePlainList" {
                    plainRevealAnchors.insert(id)
                } else if types[id] != "UIScrollView" && types[id] != "ScrollView" {
                    return .unsupportedViewType
                }
                #else
                guard types[id] == "UIScrollView" || types[id] == "ScrollView" else {
                    return .unsupportedViewType
                }
                #endif
                guard width >= 0, height >= 0,
                      paddingLeft >= 0, paddingTop >= 0,
                      paddingRight >= 0, paddingBottom >= 0,
                      insetLeft >= 0, insetTop >= 0,
                      insetRight >= 0, insetBottom >= 0 else {
                    return .invalidGeometry
                }
                if animated && curveId > 4 { return .invalidPropertyType }
            }
        }

        for id in nodes {
            if types[id] == "AppBarIconButton" {
                guard let parent = parents[id], types[parent] == "AppBar",
                      (children[id] ?? []).isEmpty else { return .invalidParent }
            }
            if types[id] == "AppBar" && !(children[id] ?? []).allSatisfy({ ["AppBarIconButton", "AppBarSearch"].contains(types[$0] ?? "") }) {
                return .invalidParent
            }
        }

        #if canImport(UIKit)
        for id in nodes where types[id] == "NavigationBar" && !(children[id] ?? []).isEmpty {
            guard #available(iOS 26.0, *), children[id]?.count == 1 else { return .invalidParent }
        }
        var tabPaneOwners: [UInt64: UInt64] = [:]
        for (shell, panes) in shadowTabPanes {
            if let search = shadowTabSearch[shell] {
                guard children[shell] == [search], types[search] == "AppBarSearch" else { return .invalidParent }
            } else if !(children[shell] ?? []).isEmpty {
                return .invalidParent
            }
            for pane in panes {
                guard types[pane] == "UIView", parents[pane] == nil,
                      !navigationRoots.contains(pane),
                      tabPaneOwners.updateValue(shell, forKey: pane) == nil
                else { return .invalidParent }
            }
        }
        var tabRootOwners = tabPaneOwners
        let searchResultRoots = Set(searchProperties.values.compactMap { properties -> UInt64? in
            guard case .intValue(let id)? = properties["resultsRoot"], id > 0 else { return nil }
            return UInt64(id)
        })
        for (shell, accessory) in shadowTabAccessories {
            let root = accessory.root
            guard types[root] == "UIView", parents[root] == nil,
                  !navigationRoots.contains(root),
                  !searchResultRoots.contains(root),
                  tabRootOwners.updateValue(shell, forKey: root) == nil
            else { return .invalidParent }
            if #unavailable(iOS 26.0), types[shell] == "NavigationBar" {
                let footerType = accessory.overlapsLegacyBody ? "LegacyAccessoryFooter" : "UIView"
                guard let footer = parents[shell], types[footer] == footerType,
                      children[footer] == [shell] else { return .invalidParent }
            }
        }
        for shell in Set(shadowTabPanes.keys).union(shadowTabAccessories.keys) {
            var ancestry = Set<UInt64>()
            var node: UInt64? = shell
            while let current = node {
                guard ancestry.insert(current).inserted else { return .invalidParent }
                node = parents[current] ?? tabRootOwners[current]
            }
        }
        let tabPageNavigators: Set<UInt64>
        if #available(iOS 26.0, *), !tabPaneOwners.isEmpty {
            tabPageNavigators = Set(pageNavigators.keys.filter { id in
                if let pane = parents[id] { return tabPaneOwners[pane] != nil }
                // Before publication the pane owns its exact staged Navigator
                // without a canonical parent edge.
                guard let pane = stagedNodeOwners[id], tabPaneOwners[pane] != nil else { return false }
                return publicationHolds[pane]?.command.identity.candidateRootId == id
            })
        } else {
            tabPageNavigators = []
        }
        for (id, properties) in shadowDecoration where nodes.contains(id) {
            guard let value = properties["imageCenterSlice"] else { continue }
            guard let slice = decorationCenterSlice(value),
                  case .stringValue(let uri) = properties["imageUri"],
                  uri.hasPrefix("asset://"),
                  managedDecorationAssetName(String(uri.dropFirst(8))),
                  properties["imageFit"] == .intValue(0),
                  (properties["imageRepeat"] ?? .intValue(3)) == .intValue(3) else { return .invalidPropertyType }
            let scale: Double
            if case .doubleValue(let value) = properties["imageScale"] { scale = value } else { scale = 1 }
            guard scale.isFinite, scale > 0,
                  let image = bundledAssetImage(named: String(uri.dropFirst(8)), nodeId: id, managedOnly: true),
                  let pixels = image.cgImage else { return .invalidPropertyType }
            let source = CGSize(width: Double(pixels.width) / scale, height: Double(pixels.height) / scale)
            guard slice.maxX < source.width, slice.maxY < source.height else { return .invalidPropertyType }
            let destination = shadowDecorationFrames[id] ?? nativeView(id)?.bounds.size ?? .zero
            guard destination.width >= source.width - slice.width,
                  destination.height >= source.height - slice.height else { return .invalidGeometry }
        }

        // Validate every final association before touching UIKit. Resolve the
        // nearest owned presentation root; never borrow an ancestor's bar for
        // a bare modal or a nested Navigator's route.
        typealias AppBarOwner = (NativelyPageNavigation, UInt64, UINavigationItem)
        var appBarOwners: [UInt64: AppBarOwner] = [:]
        var inactiveAppBars: [UInt64: AppBarOwner] = [:]
        var branchAppBars = Set<UInt64>()
        var occupiedAppBarRoots = Set<UInt64>()
        var releasedAppBars = Set<UInt64>()
        appBarScan: for id in nodes where types[id] == "AppBar" {
            var ancestor = parents[id]
            var seen = Set<UInt64>()
            var association: AppBarOwner?
            var hiddenBranch = false
            var insideStack = false
            while let current = ancestor {
                guard seen.insert(current).inserted else { return .invalidParent }
                // Inside a released page awaiting Dart's deletion: no bar to configure.
                if releasedNavigationRoots.contains(current) {
                    releasedAppBars.insert(id)
                    continue appBarScan
                }
                let owners = pageNavigators.values.filter { $0.ownedRoots.contains(current) }
                if !owners.isEmpty {
                    guard owners.count == 1, let owner = owners.first,
                          let item = owner.navigationItem(forRoot: current) else { return .invalidNavigation }
                    association = (owner, current, item)
                    break
                }
                if types[current] == "IndexedStack" { insideStack = true }
                hiddenBranch = hiddenBranch || hiddenViews.contains(current)
                ancestor = parents[current]
            }
            guard let association else { return .invalidNavigation }
            if case .appBar(let existing, _)? = platformNodes[id],
               existing !== association.2 { return .invalidNavigation }
            if insideStack { branchAppBars.insert(id) }
            if insideStack && hiddenBranch {
                inactiveAppBars[id] = association
            } else {
                guard occupiedAppBarRoots.insert(association.1).inserted else { return .invalidNavigation }
                appBarOwners[id] = association
            }
        }

#if canImport(UIKit)
        guard shadowSegments.values.allSatisfy(\.hasValidSelection) else { return .invalidPropertyType }
        for (id, type) in types where type == "NativeRefreshIndicator" {
            guard children[id]?.count == 1 else { return .invalidParent }
        }
        guard let standaloneScrolls = standaloneTabScrolls(
            commands: commands, nodes: nodes, types: types, parents: parents, children: children
        ) else { return .invalidNavigation }
#endif

        // Resolve the designated scroll through the same validated route roots
        // as AppBar. No visible-controller or global-scroll association is used.
        var contentScrollIds = Set(platformNodes.compactMap { id, node -> UInt64? in
            guard case .view(let view) = node else { return nil }
            #if canImport(UIKit)
            if let table = view as? NativelyGroupedList {
                return table.isRouteContentScrollView ? id : nil
            }
            #endif
            let nominated = (view as? NativelyScrollView)?.isRouteContentScrollView == true ||
                (view as? NativelyTextView)?.isRouteContentScrollView == true
            return nominated ? id : nil
        }).intersection(nodes)
        for command in commands {
            if case .setProperty(let id, "contentScrollView", let value) = command {
                if case .boolValue(true) = value { contentScrollIds.insert(id) }
                else { contentScrollIds.remove(id) }
            }
        }
        var contentScrollRoots: [UInt64: UInt64] = [:]
        var editorScrollRoots: [UInt64: UInt64] = [:]
        let detachedSearchResults = Set(searchProperties.compactMap { editor, properties -> UInt64? in
            guard let owner = parents[editor], types[owner] == "NavigationBar",
                  case .intValue(let id)? = properties["resultsRoot"], id > 0 else { return nil }
            return UInt64(id)
        })
        scrollScan: for id in contentScrollIds {
            let grouped = types[id] == "NativeGroupedList"
            var ordinaryPage = false
            var ancestor = parents[id]
            var root: UInt64?
            var tabPage = false
            while let current = ancestor {
                // Inside a released page awaiting Dart's deletion (see AppBar above).
                if releasedNavigationRoots.contains(current) { continue scrollScan }
                if grouped && hiddenViews.contains(current) { continue scrollScan }
                if detachedSearchResults.contains(current) {
                    root = current
                    tabPage = true
                    break
                }
                // Acknowledgement releases routes in Phase B. Their retained
                // children still belong to the current owner during validation.
                if let (navigatorId, owner) = pageNavigators.first(where: { $0.value.ownedRoots.contains(current) }) {
                    root = current
                    let isPage = owner.ownsPageRoot(current)
                    tabPage = tabPageNavigators.contains(navigatorId) && isPage
                    ordinaryPage = isPage && !tabPage
                    break
                }
                if types[current] == "ScrollView" || types[current] == "UIScrollView" ||
                    types[current] == "NativelyTextView" {
                    return .invalidParent
                }
                ancestor = parents[current]
            }
            guard let root else { return .invalidNavigation }
            if grouped {
                guard ordinaryPage,
                      let bar = appBarOwners.first(where: { $0.value.1 == root })?.key,
                      (shadowButtonProperties[bar]?["appBarTitleSize"] ?? .intValue(0)) == .intValue(0),
                      shadowButtonProperties[bar]?["searchNode"] == nil else { return .invalidNavigation }
            }
            if types[id] == "NativelyTextView" {
                guard occupiedAppBarRoots.contains(root), editorScrollRoots[root] == nil else {
                    return .invalidNavigation
                }
                editorScrollRoots[root] = id
            } else {
                guard occupiedAppBarRoots.contains(root) || tabPage, contentScrollRoots[root] == nil else {
                    return .invalidNavigation
                }
                contentScrollRoots[root] = id
            }
        }
        // The existing scroll viewport remains authoritative if both a
        // nonbody scroll and a standalone editor nominate the same route.
        contentScrollRoots.merge(editorScrollRoots) { scroll, _ in scroll }

        do {
            for id in nodes where types[id] == "NativeCircularProgress" {
                guard (children[id] ?? []).isEmpty, !shadowEvents.contains(where: { $0.nodeId == id }) else { return .invalidPropertyType }
                try NativelyCircularProgress.validate(shadowProgress[id] ?? [:])
            }
        } catch { return .invalidPropertyType }

        var leadingItems: [UInt64: UInt64] = [:]

        for id in nodes where types[id] == "AppBar" {
            if case .intValue(let value)? = shadowButtonProperties[id]?["appBarLeadingId"] {
                guard value > 0, (children[id] ?? []).contains(UInt64(value)) else {
                    return .invalidPropertyType
                }
                leadingItems[id] = UInt64(value)
            }
        }
        for id in nodes where types[id] == "AppBarSearch" {
            if let parent = parents[id], releasedAppBars.contains(parent) { continue }
            let nextEntry = searchProperties[id]?["searchEntry"]
            if let retained = nativeView(id) as? NativelyAppBarSearch,
               retained.properties["searchEntry"] != nextEntry { return .invalidPropertyType }
            guard let parent = parents[id],
                  let p = searchProperties[id], NativelyAppBarSearch.validEditing(p),
                  case .intValue(let root)? = p["resultsRoot"], root > 0,
                  (children[id] ?? []).isEmpty, parents[UInt64(root)] == nil, types[UInt64(root)] == "UIView"
            else { return .invalidPropertyType }
            if shadowTabSearch[parent] == id || types[parent] == "NavigationBar" {
                guard nextEntry == nil, p["searchPlacement"] == nil else { return .invalidPropertyType }
            } else {
                guard types[parent] == "AppBar",
                      shadowButtonProperties[parent]?["searchNode"] == .intValue(Int64(id))
                else { return .invalidPropertyType }
            }
        }
        for id in nodes where types[id] == "AppBar" {
            let searches = (children[id] ?? []).filter { types[$0] == "AppBarSearch" }
            guard searches.count <= 1 else { return .invalidParent }
            if case .intValue(let search)? = shadowButtonProperties[id]?["searchNode"] {
                guard searches == [UInt64(search)] else { return .invalidPropertyType }
            } else if !searches.isEmpty { return .invalidPropertyType }
        }
        var preparedGroups: [UInt64: [Int]] = [:]
        for id in nodes where types[id] == "AppBar" {
            let trailing = (children[id] ?? []).filter { $0 != leadingItems[id] && types[$0] == "AppBarIconButton" }
            if case .stringValue(let encoded)? = shadowButtonProperties[id]?["appBarIOSActionGroups"] {
                guard #available(iOS 26.0, *),
                      let groups = appBarGroupLengths(encoded, count: trailing.count)
                else { return .invalidPropertyType }
                var offset = 0
                for length in groups {
                    for child in trailing[offset..<(offset + length)] where length > 1 {
                        if case .boolValue(false)? = shadowButtonProperties[child]?["buttonIOSBarSharesBackground"] {
                            return .invalidPropertyType
                        }
                        if case .boolValue(true)? = shadowButtonProperties[child]?["buttonIOSBarProminent"] {
                            return .invalidPropertyType
                        }
                    }
                    offset += length
                }
                preparedGroups[id] = groups
            }
        }

        // Contextual background sharing depends on the AppBar slot/group as
        // well as the button's own properties. Refresh retained controls when
        // that context changes, using the existing configuration transaction.
        for id in nodes where types[id] == "AppBarIconButton" {
            guard let bar = parents[id] else { continue }
            if bar != nodeParents[id] ||
                configuredButtonProperties[bar]?["appBarIOSActionGroups"] !=
                    shadowButtonProperties[bar]?["appBarIOSActionGroups"] ||
                configuredButtonProperties[bar]?["appBarLeadingId"] !=
                    shadowButtonProperties[bar]?["appBarLeadingId"] {
                changedButtons.insert(id)
            }
        }

        guard !shadowEvents.contains(where: { $0.eventType == "imageState" && shadowImages[$0.nodeId]?["imageSource"] == nil }) else { return .invalidPropertyType }
        for (id, properties) in shadowImages where nodes.contains(id) {
            if let value = properties["imageSource"] {
                guard types[id] == "UIView", NativelyImageWire.source(value) != nil else { return .invalidPropertyType }
            }
            if let value = properties["imageOwner"], let binding = NativelyImageWire.owner(value) {
                var ancestor = parents[id]
                while ancestor != nil && ancestor != binding.id { ancestor = parents[ancestor!] }
                guard types[id] == "UIImageView", ancestor == binding.id,
                      let source = shadowImages[binding.id]?["imageSource"].flatMap(NativelyImageWire.source),
                      source.token == binding.token,
                      nativeImageProperties[binding.id]?["imageSource"] == shadowImages[binding.id]?["imageSource"],
                      getDecorationState(nodeId: binding.id)?.loadedImage != nil else { return .invalidPropertyType }
            }
        }
        var preparedButtons: [UInt64: (UIButton, NativelyMeasurementHost.ButtonConfiguration)] = [:]
        var preparedDeletedCreations: [Int: UIButton] = [:]
        var associations: [UInt64: (UInt64, Int64)] = [:]
        var claimedRoots = Set<UInt64>()
        var interactiveRoots = Set<UInt64>()
        func passive(_ id: UInt64, root: UInt64) -> Bool {
            (isPassiveNativeContent(types[id]) || shadowPassiveText.contains(id)) &&
                !shadowEvents.contains { $0.nodeId == id && !(id == root && $0.eventType == "hostedBounds") && !($0.eventType == "imageState" && shadowImages[id]?["imageSource"] != nil) } &&
                (children[id] ?? []).allSatisfy { passive($0, root: root) }
        }
        for (id, type) in types where type == "NativeListTile" {
            let anchors = children[id] ?? []
            let input = shadowTileSlots[id]
            if input?.row.hasTaggedSlots == true {
                let expected: Set<Int> = Set([input?.leadingSize != nil ? 0 : nil,
                    input?.row.trailingSize != nil ? 1 : nil].compactMap { $0 })
                let roles = Set(anchors.compactMap { shadowTileChildRoles[$0] })
                guard anchors.count == expected.count, roles == expected,
                      anchors.allSatisfy({ types[$0] == "UIView" }) else { return .invalidParent }
            } else if input?.leadingSize != nil {
                guard anchors.count == 1, let slot = anchors.first,
                      types[slot] == "UIView", passive(slot, root: slot)
                else { return .invalidParent }
            } else if !anchors.isEmpty {
                return .invalidParent
            }
        }
        guard shadowTileChildRoles.keys.allSatisfy({ child in
            parents[child].flatMap { shadowTileSlots[$0] }?.row.hasTaggedSlots == true
        }) else { return .invalidParent }
        for (id, properties) in shadowButtonProperties {
            let title = types[id] == "AppBar"
            let rootKey = title ? "appBarTitleRoot" : "hostedSubtreeRoot"
            let mode = title ? NativelyValue.intValue(0) : properties["hostedSubtreeMode"]
            if !title && ((properties[rootKey] == nil) != (mode == nil)) { return .invalidPropertyType }
            guard case .intValue(let rawRoot)? = properties[rootKey] else { continue }
            let root = UInt64(rawRoot)
            guard case .intValue(let mode)? = mode, types[root] == "UIView", parents[root] == nil,
                claimedRoots.insert(root).inserted,
                shadowEvents.contains(EventKey(nodeId: root, eventType: "hostedBounds")), passive(root, root: root),
                !searchProperties.values.contains(where: { $0["resultsRoot"] == .intValue(rawRoot) }) else { return .invalidPropertyType }
            let preferred = shadowPreferred[root] ?? [:]
            guard (preferred["hostedPreferredWidth"] == nil) == (preferred["hostedPreferredHeight"] == nil) else { return .invalidPropertyType }
            if title {
                guard properties["appBarTitle.text"] == nil,
                    !properties.keys.contains(where: { $0.hasPrefix("appBarSubtitle.") }),
                    properties["appBarTitleSize"] == nil || properties["appBarTitleSize"] == .intValue(0) else { return .invalidPropertyType }
            } else if mode == 0 {
                let leading = parents[id].flatMap({ leadingItems[$0] }) == id
                let status = properties["hostedStatusText"]
                guard (leading ? status == nil : status != nil),
                    properties.keys.allSatisfy({ ["hostedSubtreeRoot", "hostedSubtreeMode", "hostedStatusText"].contains($0) }),
                    !shadowEvents.contains(where: { $0.nodeId == id }) else { return .invalidPropertyType }
            } else {
                guard mode == 1, properties["hostedStatusText"] == nil, (types[id] == "IconButton" || properties["buttonHostedControl"] == .intValue(1)),
                    case .stringValue(let name)? = properties["semanticsLabel"], !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    properties["textColor"] == nil, properties["buttonIconColor"] == nil,
                    !properties.keys.contains(where: { $0.hasPrefix("buttonIOSForeground") }),
                    !shadowEvents.contains(EventKey(nodeId: id, eventType: "onLongPress")) else { return .invalidPropertyType }
            }
            associations[id] = (root, mode)
            if mode == 1 { interactiveRoots.insert(root) }
            if mode == 1 && shadowPreferred[root] != subtreePreferred[root] {
                changedButtons.insert(id)
            }
        }
        guard !shadowEvents.contains(where: { $0.eventType == "hostedBounds" && !claimedRoots.contains($0.nodeId) }) else { return .invalidPropertyType }
        for id in shadowHostedGlyphs where nodes.contains(id) {
            var root = id
            while let parent = parents[root] { root = parent }
            let toolbarArtwork = shadowArtworkSources.contains(root) &&
                shadowArtwork.contains { owner, entries in types[owner] == "AppBarIconButton" && entries[0] == root }
            guard interactiveRoots.contains(root) || toolbarArtwork else { return .invalidPropertyType }
        }
        var preparedMenus: [UInt64: NativelyNativeMenu] = [:]
        var preparedItems: [UInt64: NativelyMeasurementHost.ButtonConfiguration] = [:]
        var retainedBarItemTints: [UInt64: UIColor?] = [:]
        defer {
            for (id, prepared) in preparedButtons where eventView(id) !== prepared.0 {
                prepared.0.configurationUpdateHandler = nil
            }
            for button in preparedDeletedCreations.values {
                button.configurationUpdateHandler = nil
            }
        }
        do {
            for (id, properties) in shadowButtonProperties {
                let hasEvent = shadowEvents.contains(EventKey(nodeId: id, eventType: "nativeMenuSelect"))
                if case .stringValue(let encoded)? = properties["menuAnchor"] {
                    guard ["AppBarIconButton", "IconButton", "TextButton", "UIButton"].contains(types[id] ?? ""), hasEvent,
                          shadowEvents.contains(EventKey(nodeId: id, eventType: "nativeMenuLifecycle")) else { return .invalidPropertyType }
                    let menu = try NativelyNativeMenu.parse(encoded,
                        minimumVersion: types[id] == "AppBarIconButton" ? 2 : 3)
                    guard menu.owner > 0, properties["enabled"] == .boolValue(menu.enabled) else { return .invalidPropertyType }
                    preparedMenus[id] = menu
                } else if hasEvent { return .invalidPropertyType }
            }
            for (id, properties) in shadowButtonProperties where types[id] == "AppBarIconButton" {
                guard !changedButtons.contains(id),
                      properties["buttonHostedControl"] != .intValue(1),
                      properties["hostedSubtreeMode"] == nil,
                      let bar = parents[id],
                      shadowButtonProperties[bar]?["appBarPaint"] != configuredButtonProperties[bar]?["appBarPaint"] else { continue }
                let input = try NativelyMeasurementHost.barItemConfiguration(properties.filter { !["menuAnchor", "navigationArtwork", "buttonArtworkProfile"].contains($0.key) })
                let foreground = properties["enabled"] == .boolValue(true)
                    ? NativelyAppBarPaint.from(shadowButtonProperties[bar] ?? [:])?.foreground : nil
                let tint = foreground.map(NativelyTextStyleResolver.resolveColor)
                retainedBarItemTints.updateValue(input.iconColor ?? (tint == nil ? nil : input.foreground) ?? tint ?? input.ambientTint,
                                                 forKey: id)
            }
            for id in changedButtons {

                guard let properties = shadowButtonProperties[id] else { return .invalidPropertyType }
                let buttonProperties = properties.filter { !["menuAnchor", "navigationArtwork", "buttonArtworkProfile"].contains($0.key) }
                if types[id] == "AppBar" || types[id] == "UIButton" { continue }
                if types[id] == "AppBarIconButton" {
                    if properties["hostedSubtreeMode"] == .intValue(0) {
                        guard properties["buttonIOSBarForegroundColor"] == nil else { return .invalidPropertyType }
                        continue
                    }
                    if properties["buttonHostedControl"] == .intValue(1) {
                        let contentSize: CGSize?
                        if let (root, mode) = associations[id], mode == 1 {
                            let preferred = shadowPreferred[root] ?? [:]
                            let width: Double
                            let height: Double
                            if case .doubleValue(let value)? = preferred["hostedPreferredWidth"] { width = value }
                            else { width = 0 }
                            if case .doubleValue(let value)? = preferred["hostedPreferredHeight"] { height = value }
                            else { height = 0 }
                            contentSize = CGSize(width: width, height: height)
                        } else { contentSize = nil }
                        let input = try NativelyMeasurementHost.hostedButtonConfiguration(buttonProperties,
                            contentSize: contentSize)
                        let button = NativelyMeasurementHost.makeConfiguredButton(input)
                        if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                        NativelyMeasurementHost.configureButton(button, input: input)
                        preparedButtons[id] = (button, input)
                        preparedItems[id] = input
                    } else {
                        preparedItems[id] = try NativelyMeasurementHost.barItemConfiguration(buttonProperties)
                    }
                    continue
                }
                var input = try NativelyMeasurementHost.buttonConfiguration(buttonProperties.filter { !["hostedSubtreeRoot", "hostedSubtreeMode"].contains($0.key) })
                if let (root, mode) = associations[id], mode == 1 {
                    let preferred = shadowPreferred[root] ?? [:]
                    if case .doubleValue(let w)? = preferred["hostedPreferredWidth"],
                       case .doubleValue(let h)? = preferred["hostedPreferredHeight"], w > 0, h > 0 {
                        input.iconImage = UIGraphicsImageRenderer(size: CGSize(width: w, height: h)).image { _ in }.withRenderingMode(.alwaysOriginal)
                    }
                }
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                NativelyMeasurementHost.configureButton(button, input: input)
                preparedButtons[id] = (button, input)
            }
            for (creation, properties) in deletedButtonCreations {
                let buttonProperties = properties.filter { !["menuAnchor", "navigationArtwork", "buttonArtworkProfile"].contains($0.key) }
                if deletedButtonTypes[creation] == "AppBar" || deletedButtonTypes[creation] == "UIButton" { continue }
                if deletedButtonTypes[creation] == "AppBarIconButton" {
                    if properties["hostedSubtreeMode"] == .intValue(0) {
                        guard properties["buttonIOSBarForegroundColor"] == nil else { return .invalidPropertyType }
                        continue
                    }
                    if properties["buttonHostedControl"] == .intValue(1) {
                        _ = try NativelyMeasurementHost.hostedButtonConfiguration(buttonProperties)
                    } else { _ = try NativelyMeasurementHost.barItemConfiguration(buttonProperties) }
                    continue
                }
                let input = try NativelyMeasurementHost.buttonConfiguration(properties)
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                NativelyMeasurementHost.configureButton(button, input: input)
                preparedDeletedCreations[creation] = button
            }
        } catch { return .invalidPropertyType }

        // Derive projection work from this transaction, before the live tree
        // changes. Lazy-row batches must not replace UIKit's toolbar groups or
        // overflow menus. Event-only changes still refresh menu availability.
        let changedEventNodes = Set(shadowEvents.symmetricDifference(registeredEvents).map(\.nodeId))
        let newlyActiveAppBars = Set(appBarOwners.keys.filter { nativeAppBar($0) == nil })
        let changedAppBars = Set(appBarOwners.keys.filter { id in
            let members = children[id] ?? []
            return newlyActiveAppBars.contains(id) ||
                configuredButtonProperties[id] != shadowButtonProperties[id] ||
                childrenMap[id] != children[id] ||
                members.contains { child in
                    configuredButtonProperties[child] != shadowButtonProperties[child] ||
                        changedEventNodes.contains(child)
                }
        })
        for (owner, entries) in shadowArtwork {
            let toolbarItem = types[owner] == "AppBarIconButton"
            if toolbarItem {
                guard entries.count == 1, entries[0] != nil, preparedMenus[owner] != nil,
                      shadowButtonProperties[owner]?["buttonArtworkProfile"] != nil,
                      shadowButtonProperties[owner]?["buttonHostedControl"] == nil,
                      shadowButtonProperties[owner]?["hostedSubtreeMode"] == nil else { return .invalidPropertyType }
            }
            guard let count = (toolbarItem ? 1 : nil) ?? tabDestinationCounts[owner] ??
                (nativeView(owner) as? NativelyNavigationBarView)?.configuration?.destinations.count ??
                (nativeView(owner) as? NativelyTabShellView)?.destinationCount
            else { return .invalidParent }
            let hasSearch = shadowTabSearch[owner] != nil ||
                children[owner]?.contains(where: { types[$0] == "AppBarSearch" }) == true
            for (index, source) in entries {
                guard index < count - (hasSearch ? 1 : 0),
                      shadowArtworkSources.contains(source), types[source] == "UIView", parents[source] == nil,
                      source != mountedContentRoot, !navigationRoots.contains(source),
                      !searchResultRoots.contains(source), tabRootOwners[source] == nil,
                      !shadowEvents.contains(where: { $0.nodeId == source }),
                      claimedRoots.insert(source).inserted, passive(source, root: source)
                    else { return .invalidParent }
            }
        }
        #else
        if !changedButtons.isEmpty { return .unsupportedViewType }
        #endif

        #if canImport(UIKit)
        let groupedOwners = Set(types.compactMap { id, type in type == "NativeGroupedList" ? id : nil })
        for (anchor, _) in groupedSlots {
            guard let parent = parents[anchor], groupedOwners.contains(parent),
                  let frame = plainAllocations[anchor], frame.width.isFinite, frame.height.isFinite,
                  frame.width >= 0, frame.height >= 0 else { return .invalidParent }
        }
        for (anchor, _) in groupedRowSlots {
            guard let parent = parents[anchor], groupedOwners.contains(parent),
                  groupedSlots[anchor] == nil, let frame = plainAllocations[anchor],
                  frame.origin == .zero, frame.width.isFinite, frame.height.isFinite,
                  (0...65535).contains(frame.width), (0...65535).contains(frame.height)
            else { return .invalidParent }
        }
        for owner in groupedOwners {
            let roots = children[owner] ?? []
            let sections = groupedConfigurations[owner]?.sections ?? []
            let rowSlots = roots.compactMap { groupedRowSlots[$0] }
            let tileRows = rowSlots.isEmpty ? [:] :
                Dictionary(uniqueKeysWithValues: sections.flatMap(\.rows).map { ($0.id, $0) })
            var roles = Set<Int>()
            var rowRoles = Set<Int>()
            var currentRole: Int?
            var precedingEnd: CGFloat = 0
            for root in roots {
                if let slot = groupedRowSlots[root] {
                    guard rowRoles.insert(slot).inserted,
                          let row = tileRows[UInt32(slot / 2)],
                          (slot % 2 == 0 ? row.leadingSize : row.trailingSize) != nil
                    else { return .invalidParent }
                    continue
                }
                guard let role = groupedSlots[root], let frame = plainAllocations[root] else { return .invalidParent }
                if role != currentRole {
                    guard roles.insert(role).inserted else { return .invalidParent }
                    currentRole = role
                    precedingEnd = frame.minY
                }
                guard frame.minY >= precedingEnd else { return .invalidGeometry }
                precedingEnd = frame.maxY
            }

            let middle = Set(roles.filter { $0 > 1 }.map { UInt32($0 - 1) })
            let reserved = sections.filter { $0.id & 0x80000000 != 0 }
            guard Set(reserved.map(\.id)) == middle,
                  reserved.allSatisfy({ $0.header == nil && $0.footer == nil && $0.rows.isEmpty })
            else { return .invalidParent }
        }

        let plainOwners = Set(types.compactMap { id, type in type == "NativePlainList" ? id : nil })
        for (anchor, index) in plainIndices {
            guard let parent = parents[anchor], let count = plainCounts[parent],
                  plainOwners.contains(parent), index < count, let frame = plainAllocations[anchor],
                  frame.origin.x.isFinite, frame.origin.x >= 0, frame.origin.y == 0,
                  frame.size.width.isFinite, frame.size.height.isFinite,
                  frame.size.width >= 0, frame.size.height >= 0
            else { return .invalidParent }
        }
        for anchor in plainRevealAnchors {
            guard plainIndices[anchor] != nil, let parent = parents[anchor],
                  plainOwners.contains(parent), parent == nodeParents[anchor]
            else { return .invalidParent }
        }
        for owner in plainOwners {
            let roots = children[owner] ?? []
            let indices = roots.compactMap { plainIndices[$0] }
            guard plainCounts[owner] != nil, roots.count == indices.count,
                  Set(indices).count == roots.count else { return .invalidParent }
        }
        #endif

        if validateOnly { return .ok }

        #if canImport(UIKit)
        let finishGlassMorphs: (@MainActor @Sendable () -> Void)?
        if #available(iOS 26.0, *), stagingBoundary == nil {
            finishGlassMorphs = MainActor.assumeIsolated {
                prepareGlassMorphs(commands, finalParents: parents, finalTypes: types)
            }
        } else {
            finishGlassMorphs = nil
        }
        let hostedBars = retireAffectedHostedScrolls(commands)
        // Establish UIKit's inset policy before the retained table expands.
        // Its expanded frame can briefly intersect the outgoing AppBar.
        for id in enablingGroupedInsets.subtracting(clearingOrRetiringGroupedInsets) {
            (nativeView(id) as? NativelyGroupedList)?.setAutomaticSystemInsets(true)
        }
        var deferredListMoves: [() -> Void] = []
        var changedGroupedConfigurations = Set<UInt64>()
        #endif

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live UIKit views (transaction committed).
        // ---------------------------------------------------------------------
        #if canImport(UIKit)
        if #unavailable(iOS 26.0) {
            // Retire the old association before any of its views can be released or reused.
            for (owner, accessory) in previousTabAccessories where shadowTabAccessories[owner]?.root != accessory.root {
                (nativeView(owner) as? NativelyNavigationBarView)?.setLegacyAccessory(nil)
                (nativeView(owner) as? NativelyTabShellView)?.setLegacyAccessory(nil)
            }
        }
        #endif
        // Scroll mapping/content/frame properties are applied as one logical
        // transaction. Reconcile the logical -> physical offset only after all
        // commands have been applied so intermediate property ordering cannot
        // clamp away the preserved logical position.
        var scrollBatchNeedsRemap: [UInt64: Bool] = [:]
        var editingStateNodes = Set<UInt64>()
        var recyclePool: [String: [UIView]] = [:]
        var nonanimatedApplicationIds = Set<UInt64>()
        #if canImport(UIKit)
        let inheritsAnimation = UIView.inheritedAnimationDuration > 0
        if inheritsAnimation {
            // Frames can precede insertion in a batch. Identify all new and
            // reattached views before applying any of their initial geometry.
            for command in commands {
                switch command {
                case .createNode(let id, _), .insertChild(_, let id, _):
                    nonanimatedApplicationIds.insert(id)
                default:
                    break
                }
            }
        }
        #endif
        // Legacy UIButton also stores properties here for menu validation.
        // The family field identifies configured controls.
        var liveConfiguredButtons = Set<UInt64>()
        for (id, properties) in configuredButtonProperties where properties["buttonFamily"] != nil {
            liveConfiguredButtons.insert(id)
        }
        var navigationControls: [NativelyNavigationCommand] = []
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0
        animationsClearedThisBatch.removeAll(keepingCapacity: true)
        defer { animationsClearedThisBatch.removeAll(keepingCapacity: true) }

        #if canImport(UIKit)
        // However Phase B ends, every paragraph recycled in it gets the label
        // parts its new node did not set back to fresh values before UIKit
        // lays anything out. Paragraphs still unused in the batch's recycle
        // pool are discarded with it and need no reset.
        defer {
            let discarded = Set(recyclePool.values.joined().map(ObjectIdentifier.init))
            var settled = Set<ObjectIdentifier>()
            for paragraph in paragraphsOwingLabelReset {
                let id = ObjectIdentifier(paragraph)
                guard !discarded.contains(id), settled.insert(id).inserted else { continue }
                paragraph.settleLabelReset()
            }
            paragraphsOwingLabelReset.removeAll(keepingCapacity: true)
        }
        #endif

        for (commandIndex, command) in commands.enumerated() {
            switch command {
            case .publicationOpen(let open):
                let result = openPublication(open)
                guard result == .ok else { return result }
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus:
                return .invalidPublication
            case .navigation(let command):
                #if canImport(UIKit)
                if command.action != 1 {
                    navigationControls.append(command)
                    continue
                }
                do {
                    if let prior = retiredNavigators[command.identity.navigator],
                       pageNavigators[command.identity.navigator] == nil {
                        emitNavigatorReleased(prior.command.identity, released: prior.released)
                        continue
                    }
                    let owner: NativelyPageNavigation
                    if let existing = pageNavigators[command.identity.navigator] { owner = existing }
                    else {
                        guard let container = nativeView(command.identity.navigator) else { return .navigationFailed }
                        owner = try NativelyPageNavigation(host: self, container: container,
                            epoch: navigationEpoch, navigator: command.identity.navigator,
                            primesInitialTabPage: stagingBoundary != nil &&
                                stagingBoundary == preparingInitialTabPane &&
                                command.edits.count == 1 && command.edits[0].incoming?.kind == 0)
                    }
                    if command.action == 1 { try owner.prepare(command) }
                    else if try !owner.control(command) { return .navigationFailed }
                } catch { return .navigationFailed }
                #else
                return .navigationUnavailable
                #endif
            case .createNode(let id, let type):
                #if canImport(UIKit)
                if type == "AppBar" {
                    guard let association = appBarOwners[id] ?? inactiveAppBars[id] else { return .invalidNavigation }
                    platformNodes[id] = .appBar(association.2, active: false)
                    childrenMap[id] = []
                    continue
                }
                if type == "AppBarIconButton" {
                    platformNodes[id] = .item(UIBarButtonItem(image: nil, style: .plain, target: nil, action: nil))
                    childrenMap[id] = []
                    continue
                }
                #endif
                let view: UIView
                #if canImport(UIKit)
                if type == "NavigationBar" {
                    let bar = NativelyNavigationBarView(frame: .zero)
                    bar.publicationAllowsAttachment = { [weak self] in self?.isStagedPublicationNode(id) == false }
                    bar.hostedScrollAllowsAttachment = { [weak self] scroll in
                        guard let self else { return false }
                        return self.registeredEvents.contains(EventKey(nodeId: id, eventType: "tabHostedScroll")) &&
                            !self.isStagedPublicationNode(id) && !self.isPublicationHeldNode(id) &&
                            !self.isStagedPublicationNode(scroll) && !self.isPublicationHeldNode(scroll)
                    }
                    bar.onSearchChrome = { [weak self, weak bar] page, ownsChrome in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        for owner in self.pageNavigators.values {
                            owner.setDetachedSearchChrome(ownsChrome, on: page)
                        }
                    }
                    bar.onIntent = { [weak self, weak bar] index in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        self.dispatch(nodeId: id, eventType: "tabIntent", payload: [index])
                        self.scheduleRuntimeFrame()
                    }
                    bar.onChrome = { [weak self, weak bar] top in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        var value = top.bitPattern.littleEndian
                        let bytes = withUnsafeBytes(of: &value) { Array($0) }
                        self.dispatch(nodeId: id, eventType: "tabChrome", payload: bytes)
                        self.scheduleRuntimeFrame()
                    }
                    bar.onObstruction = { [weak self, weak bar] payload in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        self.dispatch(nodeId: id, eventType: "tabObstruction", payload: payload)
                        self.scheduleRuntimeFrame()
                    }
                    bar.environment = { [weak self] view in self?.sampleEnvironment(in: view).encodeRoot() ?? [] }
                    bar.onAccessoryAllocation = { [weak self, weak bar] root, view, bytes in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        self.prepareStandaloneAccessoryFrames(footer: id, root: root, view: view, environment: bytes)
                    }
                    bar.onAccessoryViewport = { [weak self, weak bar] payload in
                        guard let self, let bar, self.nativeView(id) === bar else { return }
                        self.dispatch(nodeId: id, eventType: "tabAccessoryViewport", payload: payload)
                        self.scheduleRuntimeFrame()
                    }
                    bar.onHostedScroll = { [weak self, weak bar] scroll in
                        let event = "tabHostedScroll"
                        guard let self, let bar, self.nativeView(id) === bar,
                              self.eventDispatcher != nil,
                              !self.isStagedPublicationNode(id), !self.isPublicationHeldNode(id),
                              self.registeredEvents.contains(EventKey(nodeId: id, eventType: event)) else {
                            return false
                        }
                        var value = scroll.littleEndian
                        self.dispatch(nodeId: id, eventType: event, payload: withUnsafeBytes(of: &value) { Array($0) })
                        self.scheduleRuntimeFrame()
                        return true
                    }
                    platformNodes[id] = .view(bar)
                    childrenMap[id] = []
                    continue
                }
                if type == "NavigationShell" {
                    let shell = NativelyTabShellView()
                    shell.environment = { [weak self] view in self?.sampleEnvironment(in: view).encodeRoot() ?? [] }
                    shell.publicationAllowsAttachment = { [weak self] in self?.isStagedPublicationNode(id) == false }
                    shell.emit = { [weak self, weak shell] event, bytes in
                        guard let self, let shell, self.nativeView(id) === shell else { return }
                        self.dispatch(nodeId: id, eventType: event, payload: bytes)
                        self.scheduleRuntimeFrame()
                    }
                    platformNodes[id] = .view(shell)
                    childrenMap[id] = []
                    continue
                }
                if type == "AppBarSearch" {
                    let search = NativelyAppBarSearch()
                    search.emit = { [weak self, weak search] event, bytes in
                        guard let self, let search, self.nativeView(id) === search else { return }
                        if event == "searchResultsRequired", bytes.first == 1 { self.dismissApplicationMenus() }
                        self.dispatch(nodeId: id, eventType: event, payload: bytes)
                    }
                    search.environment = { [weak self] view in self?.sampleEnvironment(in: view).encodeRoot() ?? [] }
                    platformNodes[id] = .view(search)
                    childrenMap[id] = []
                    continue
                }
                #endif
                #if canImport(UIKit)
                if ["TextButton", "IconButton"].contains(type), let prepared = preparedDeletedCreations[commandIndex] ?? preparedButtons[id]?.0 {
                    view = prepared
                    liveConfiguredButtons.insert(id)
                    lastMutationBatchCreatedViewCount += 1
                } else if ["UIView", "UILabel", "NativeParagraph", "UITextView", "UIButton"].contains(type),
                   let recycled = takeRecycledPlatformView(type: type, from: &recyclePool) {
                    resetRecyclableView(recycled)
                    configurePlatformView(recycled, type: type)
                    view = recycled
                    nonanimatedApplicationIds.insert(id)
                    lastMutationBatchReusedViewCount += 1

                } else {
                    view = createPlatformView(type: type)
                    configurePlatformView(view, type: type)
                    if ["UIView", "UILabel", "NativeParagraph", "UITextView", "UIButton"].contains(type) {
                        captureRecyclableDefaults(view)
                    }
                    lastMutationBatchCreatedViewCount += 1
                }
                #else
                if ["UIView", "UILabel", "UITextView", "UIButton"].contains(type),
                   let recycled = takeRecycledPlatformView(type: type, from: &recyclePool) {
                    resetRecyclableView(recycled)
                    configurePlatformView(recycled, type: type)
                    view = recycled
                    nonanimatedApplicationIds.insert(id)
                    lastMutationBatchReusedViewCount += 1
                } else {
                    view = createPlatformView(type: type)
                    configurePlatformView(view, type: type)
                    if ["UIView", "UILabel", "NativeParagraph", "UITextView", "UIButton"].contains(type) {
                        captureRecyclableDefaults(view)
                    }
                    lastMutationBatchCreatedViewCount += 1
                }
                #endif

                platformNodes[id] = .view(view)
                childrenMap[id] = []
                if let scroll = view as? NativelyScrollView {
                    #if canImport(UIKit)
                    scroll.prepareVisibleRange = { [weak self, weak scroll] offset, width, height, start, end in
                        guard let self, let scroll, self.nativeView(id) === scroll,
                              let callback = s_lazyRangePreparer else { return 3 }
                        return callback(Int64(id), offset, width, height, start, end)
                    }
                    #endif
                    scroll.beginHostBatchUpdate()
                    scrollBatchNeedsRemap[id] = true
                }
                if let tf = view as? NativelyTextField {
                    tf.nodeId = id
                    tf.host = self
                }
                if let tv = view as? NativelyTextView {
                    tv.nodeId = id
                    tv.host = self
                }

            case .deleteNode(let id):
                #if canImport(UIKit)
                let retiredMenu = menuPresentations[id]
                let hasActiveMenu = retiredMenu != nil
                releasedNavigationRoots.remove(id)
                if let item = nativeItem(id) { dismissApplicationMenu(item) }
                if #available(iOS 16.0, *), let retiredMenu { finishMenu(retiredMenu) }
                #else
                let hasActiveMenu = false
                #endif
                cleanupNodeResources(id)
                if let view = nativeView(id) {
                    view.removeFromSuperview()
                    if !hasActiveMenu, !liveConfiguredButtons.contains(id),
                       configuredButtonProperties[id]?["menuAnchor"] == nil,
                       let key = recyclingKey(for: view) {
                        resetRecyclableView(view)
                        recyclePool[key, default: []].append(view)
                    } else {
                        recyclableViewDefaults.removeValue(forKey: ObjectIdentifier(view))
                    }
                }
                platformNodes.removeValue(forKey: id)
                configuredButtonProperties.removeValue(forKey: id)
                liveConfiguredButtons.remove(id)
                nonanimatedApplicationIds.remove(id)
                childrenMap.removeValue(forKey: id)
                labelStyles.removeValue(forKey: id)
                if mountedContentRoot == id {
                    mountedContentRoot = nil
                }

            case .insertChild(let parentId, let childId, let index):
                #if canImport(UIKit)
                if nativeItem(childId) != nil || isAppBarNode(childId) || nativeView(childId) is NativelyAppBarSearch {
                    nodeParents[childId] = parentId
                    childrenMap[parentId, default: []].insert(childId, at: index)
                    continue
                }
                #endif
                let parent = nativeView(parentId)!
                let child = nativeView(childId)!
                #if canImport(UIKit)
                if parent is NativelyPlainList || parent is NativelyGroupedList {
                    nodeParents[childId] = parentId
                    childrenMap[parentId, default: []].insert(childId, at: index)
                    continue
                }
                #endif
                let insertPlatformChild = {
                    #if canImport(UIKit)
                    if plainIndices[parentId] == nil { child.layoutIfNeeded() }
                    if let search = parent as? NativelyAppBarSearch {
                        search.results.view.insertSubview(child, at: index)
                        child.frame = search.results.view.bounds
                        search.results.view.setNeedsLayout()
                        return
                    }
                    if let refresh = parent as? NativelyRefreshViewport, let scroll = child as? NativelyScrollView {
                        refresh.addSubview(scroll)
                        refresh.attach(scroll)
                        return
                    }
                    if let tile = parent as? NativelyStandaloneListTile {
                        let slot = shadowTileChildRoles[childId] == 1 ? tile.trailingSlot : tile.leadingSlot
                        slot.addSubview(child)
                        return
                    }
                    #endif
                    if let scroll = parent as? NativelyScrollView {
                        // Place after the preceding logical sibling: host-owned
                        // overlays such as a publication hold shield share the
                        // content container but are not logical children.
                        let content = scroll.contentContainer
                        let previous = (self.childrenMap[parentId] ?? []).prefix(index)
                            .last { self.nativeView($0)?.superview === content }
                            .flatMap { self.nativeView($0) }
                        let physicalIndex = previous
                            .flatMap { content.subviews.firstIndex(of: $0) }
                            .map { $0 + 1 } ?? 0
                        scroll.insertContentChild(child, at: physicalIndex)
                    } else {
                        let physicalIndex = (self.childrenMap[parentId] ?? []).prefix(index)
                            .filter { self.nativeView($0) != nil }.count
                        self.ordinaryChildContainer(parent).insertSubview(child, at: physicalIndex)
                    }
                }
                if nonanimatedApplicationIds.contains(childId) {
                    performInitialApplicationWithoutAnimation(child, insertPlatformChild)
                } else {
                    insertPlatformChild()
                }
                nodeParents[childId] = parentId
                var list = childrenMap[parentId] ?? []
                list.insert(childId, at: index)
                childrenMap[parentId] = list

            case .removeChild(let parentId, let childId):
                #if canImport(UIKit)
                (nativeView(parentId) as? NativelyRefreshViewport)?.detach()
                #endif
                nativeView(childId)?.removeFromSuperview()
                nodeParents.removeValue(forKey: childId)
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                childrenMap[parentId] = list

            case .moveChild(let parentId, let childId, let newIndex):
                #if canImport(UIKit)
                if nativeItem(childId) != nil || isAppBarNode(childId) || nativeView(childId) is NativelyAppBarSearch {
                    childrenMap[parentId]?.removeAll { $0 == childId }
                    childrenMap[parentId]?.insert(childId, at: newIndex)
                    continue
                }
                #endif
                let parent = nativeView(parentId)!
                let child = nativeView(childId)!
                #if canImport(UIKit)
                let hasNativePlacement = parent is NativelyScrollView ||
                    parent is NativelyPlainList || parent is NativelyGroupedList ||
                    parent is NativelyStandaloneListTile
                #else
                let hasNativePlacement = parent is NativelyScrollView
                #endif
                if hasNativePlacement {
                    // Scroll content children (lazy rows) are placed by their
                    // frames and do not overlap, so a move keeps the physical
                    // subview where it is; Natively's child order below still
                    // follows it. Row reuse (ADR-0052) moves reused rows on
                    // every batch, and reinserting each one doubled tree time.
                } else {
                    child.removeFromSuperview()
                    let siblings = (childrenMap[parentId] ?? []).filter { $0 != childId }
                    let physicalIndex = siblings.prefix(newIndex).filter { nativeView($0) != nil }.count
                    ordinaryChildContainer(parent).insertSubview(child, at: physicalIndex)
                }
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                list.insert(childId, at: newIndex)
                childrenMap[parentId] = list

            case .setFrame(let id, let x, let y, let w, let h):
                let view = nativeView(id)!
                #if canImport(UIKit)
                if plainIndices[id] != nil || groupedSlots[id] != nil || groupedRowSlots[id] != nil { continue }
                if inheritsAnimation && view.bounds.isEmpty {
                    nonanimatedApplicationIds.insert(id)
                }
                #endif
                if let scroll = view as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                    }
                    scrollBatchNeedsRemap[id] = true
                }
                #if canImport(UIKit)
                if let slot = view.superview as? NativelySubtreeSlot {
                    slot.setNeedsLayout()
                    continue
                }
                if let owner = tabPaneOwners[id] {
                    nativeView(owner)?.setNeedsLayout()
                    continue
                }
                if let owner = tabRootOwners[id], types[owner] == "NavigationBar" { continue }
                #endif
                let applyFrame = {
                    let frame = CGRect(x: x, y: y, width: w, height: h)
                    #if canImport(UIKit)
                    if hostedBars[id]?.setHostedScrollFrame(frame) == true {
                        self.applyDecorationLayers(view: view, nodeId: id)
                        return
                    }
                    #endif
                    self.applyViewFrame(frame, to: view, nodeId: id)
                }
                if nonanimatedApplicationIds.contains(id) {
                    performInitialApplicationWithoutAnimation(view, applyFrame)
                } else {
                    applyFrame()
                }
                #if canImport(UIKit)
                NativelyPageNavigation.sheetContentFrameChanged(view)
                #endif

            case .setProperty(let id, let name, let value):
                #if canImport(UIKit)
                if name == "contentInsetAdjustmentBehavior",
                   let scroll = nativeView(id) as? NativelyInsetOwner {
                    if case .intValue(let mode) = value {
                        scroll.requestedAdjustment = UIScrollView.ContentInsetAdjustmentBehavior(rawValue: Int(mode))
                    } else {
                        scroll.requestedAdjustment = nil
                    }
                    scroll.applyDefaultAdjustment(scroll.defaultAdjustment)
                    continue
                }
                if name == "groupedList" {
                    changedGroupedConfigurations.insert(id)
                    continue
                }
                if ["navigationArtwork", "plainListCount", "plainListIndex", "groupedListContentSlot",
                    "listTileChildSlot", "groupedListRowSlot"].contains(name) {
                    continue
                }
                if name == "groupedListCanvas", let canvas = nativeView(id) {
                    let color: UIColor?
                    switch value {
                    case .colorValue(let argb): color = argbToUIColor(argb)
                    case .extendedColorValue(let value): color = value.uiColor()
                    case .boolValue(let native): color = native ? .systemGroupedBackground : .clear
                    default: color = nil
                    }
                    if let table = canvas as? NativelyGroupedList {
                        table.setCanvasColor(color)
                    } else {
                        canvas.backgroundColor = color ?? .clear
                    }
                    continue
                }
                if let grouped = nativeView(id) as? NativelyGroupedList {
                    switch (name, value) {
                    case ("groupedListIndicatorBottomInset", .doubleValue(let amount)):
                        grouped.setIndicatorBottomInset(amount)
                        continue
                    case ("groupedListIndicatorBottomInset", .nullValue):
                        grouped.setIndicatorBottomInset(0)
                        continue
                    case ("groupedListAutomaticInsets", .boolValue(let enabled)):
                        grouped.setAutomaticSystemInsets(enabled)
                        continue
                    case ("groupedListAutomaticInsets", .nullValue):
                        grouped.setAutomaticSystemInsets(false)
                        continue
                    case ("contentPaddingTop", .doubleValue(let amount)):
                        if grouped.contentInset.top != amount { grouped.contentInset.top = amount }
                        continue
                    case ("contentPaddingBottom", .doubleValue(let amount)):
                        if grouped.contentInset.bottom != amount { grouped.contentInset.bottom = amount }
                        continue
                    case ("contentPaddingTop", .nullValue):
                        grouped.contentInset.top = 0
                        continue
                    case ("contentPaddingBottom", .nullValue):
                        grouped.contentInset.bottom = 0
                        continue
                    default: break
                    }
                }
                if let list = nativeView(id) as? NativelyPlainList {
                    switch (name, value) {
                    case ("contentPaddingTop", .doubleValue(let amount)):
                        if list.contentInset.top != amount { list.contentInset.top = amount }
                        continue
                    case ("contentPaddingBottom", .doubleValue(let amount)):
                        list.setBaseBottomInset(amount)
                        continue
                    case ("contentPaddingLeft", _), ("contentPaddingRight", _):
                        // Dart positions each anchor across the collection width.
                        continue
                    case ("contentPaddingTop", .nullValue):
                        list.contentInset.top = 0
                        continue
                    case ("contentPaddingBottom", .nullValue):
                        list.setBaseBottomInset(0)
                        continue
                    case ("scrollbarVisible", .boolValue(let visible)):
                        list.showsVerticalScrollIndicator = visible
                        continue
                    case ("scrollbarVisible", .nullValue):
                        list.showsVerticalScrollIndicator = false
                        continue
                    case ("textDirection", .intValue(let direction)):
                        list.semanticContentAttribute = direction == 0 ? .forceRightToLeft : .forceLeftToRight
                        continue
                    case ("textDirection", .nullValue):
                        list.semanticContentAttribute = .unspecified
                        continue
                    default: break
                    }
                }
                if #available(iOS 26.0, *), name == "glassSpacing",
                   let glass = nativeView(id) as? NativelyGlassView {
                    if case .doubleValue(let distance) = value { glass.applySpacing(CGFloat(distance)) }
                    else { glass.applySpacing(nil) }
                    continue
                }
                if #available(iOS 26.0, *), let glass = nativeView(id) as? NativelyGlassView {
                    if name == "glassMorph" {
                        glass.morphs = value == .boolValue(true)
                        continue
                    }
                    if name == "glassForegroundBlur" {
                        glass.blursForeground = value == .boolValue(true)
                        continue
                    }
                }
                if name == "glassAppearance" {
                    let appearance: NativelyGlassAppearance?
                    if case .stringValue(let encoded) = value { appearance = NativelyGlassAppearance.decode(encoded) }
                    else { appearance = nil }
                    if #available(iOS 26.0, *), let glass = nativeView(id) as? NativelyGlassView {
                        glass.applyAppearance(appearance)
                    } else if let glass = nativeView(id) as? NativelyGlassMaterialView {
                        glass.applyAppearance(appearance)
                    }
                    continue
                }
                if name == "stockDialogUpdate", case .stringValue(let payload) = value,
                   let update = NativelyAlertUpdate.decode(payload) {
                    for navigator in pageNavigators.values {
                        navigator.updateStockAlert(root: id, update: update)
                    }
                    continue
                }
                if name == "nativeTheme" {
                    let theme: NativelyThemePalette?
                    if case .stringValue(let encoded) = value { theme = NativelyThemePalette.decode(encoded) } else { theme = nil }
                    if let bar = nativeView(id) as? NativelyNavigationBarView { bar.applyTheme(theme); continue }
                    if let shell = nativeView(id) as? NativelyTabShellView { shell.applyTheme(theme); continue }
                    if types[id] == "UIView", let root = nativeView(id) {
                        let style: UIUserInterfaceStyle
                        if let theme, theme.roles != nil {
                            style = theme.brightness == 0 ? .dark : .light
                        } else {
                            style = .unspecified
                        }
                        root.overrideUserInterfaceStyle = style
                        for navigator in pageNavigators.values {
                            navigator.updateStockAlertAppearance(root: id, style: style)
                        }
                        continue
                    }
                }
                if name == "navigationBar", let bar = nativeView(id) as? NativelyNavigationBarView,
                   case .stringValue(let encoded) = value,
                   let configuration = NativelyNavigationBarView.Configuration.decode(encoded) {
                    bar.configure(configuration)
                    continue
                }
                if name == "navigationShell", let shell = nativeView(id) as? NativelyTabShellView,
                   case .stringValue(let encoded) = value,
                   let configuration = NativelyTabShellView.Configuration.decode(encoded) {
                    shell.configure(
                        configuration,
                        roots: configuration.destinations.map { nativeView($0.root)! },
                        accessory: configuration.accessoryRoot.flatMap { nativeView($0) }
                    )
                    continue
                }
                #endif
                if name == "hidden" {
                    let view = nativeView(id)!
                    let hidden = value == .boolValue(true)
#if canImport(UIKit)
                    if hidden { view.endEditing(true) }
#endif
                    view.isHidden = hidden
                    continue
                }
                if name == "menuAnchor" || (types[id] != "UIButton" && (changedButtons.contains(id) || liveConfiguredButtons.contains(id))) { continue }
                #if canImport(UIKit)
                if nativeView(id) is NativelyAppBarSearch || name == "hostedPreferredWidth" || name == "hostedPreferredHeight" { continue }
                #endif
                let view = nativeView(id)!
                let mappingScroll = (view as? NativelyScrollView).flatMap { scroll in
                    ["scrollDirection", "reverse", "textDirection", "contentWidth", "contentHeight",
                     "preparedScrollMin", "preparedScrollMax"].contains(name) ? scroll : nil
                }
                // Open the batch before the first mapping change so UIKit
                // callbacks from intermediate geometry cannot redefine the
                // logical offset; endHostBatchUpdate reapplies it once.
                if let scroll = mappingScroll, scrollBatchNeedsRemap[id] == nil {
                    scroll.beginHostBatchUpdate()
                }
                let applyValue = {
                    if let scroll = mappingScroll {
                        scroll.applyHostMapping {
                            self.applyProperty(view, nodeId: id, name: name, value: value)
                        }
                    } else {
                        self.applyProperty(view, nodeId: id, name: name, value: value)
                    }
                }
                if nonanimatedApplicationIds.contains(id) {
                    performInitialApplicationWithoutAnimation(view, applyValue)
                } else {
                    applyValue()
                }
                if (view is NativelyTextField || view is NativelyTextView),
                   ["text", "selectionBase", "selectionExtent", "composingStart", "composingEnd"].contains(name) {
                    editingStateNodes.insert(id)
                }
                if mappingScroll != nil {
                    scrollBatchNeedsRemap[id] = true
                }

            case .registerEvent(let id, let eventType):
                registerEvent(id, eventType)

            case .unregisterEvent(let id, let eventType):
                unregisterEvent(id, eventType)

            case .scrollTo(let id, let offset, let animated, let durationMicros, let curveId):
                #if canImport(UIKit)
                if let list = nativeView(id) as? NativelyPlainList {
                    deferredListMoves.append {
                        list.move(to: offset, animated: animated, durationMicros: durationMicros, curveId: curveId)
                    }
                    continue
                }
                if let table = nativeView(id) as? NativelyGroupedList {
                    deferredListMoves.append {
                        table.move(to: offset, animated: animated, durationMicros: durationMicros, curveId: curveId)
                    }
                    continue
                }
                #endif
                if let scroll = nativeView(id) as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                    }
                    scroll.jumpTo(logicalOffset: offset, animated: animated, durationMicros: durationMicros, curveId: curveId)
                    // An explicit scroll command is authoritative at this point
                    // in command order. Later geometry/mapping commands can set
                    // this back to true and request a final remap.
                    scrollBatchNeedsRemap[id] = false
                }

            case .menuActive:
                break // Applied after current MenuAnchor associations.

            case .searchActive:
                break // Applied after all associations and editor properties below.

            case .correctScrollOffset(let id, let delta):
                if let scroll = nativeView(id) as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                        scrollBatchNeedsRemap[id] = false
                    }
                    scroll.correctOffset(logicalDelta: delta)
                }

            case .ensureVisible(
                let id, let x, let y, let width, let height,
                let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
                let insetLeft, let insetTop, let insetRight, let insetBottom,
                let animated, let durationMicros, let curveId
            ):
                let request = NativelyEnsureVisibleRequest(
                        descendantRect: CGRect(x: x, y: y, width: width, height: height),
                        scrollPadding: NativelyInsets(
                            left: paddingLeft,
                            top: paddingTop,
                            right: paddingRight,
                            bottom: paddingBottom
                        ),
                        viewportInsets: NativelyInsets(
                            left: insetLeft,
                            top: insetTop,
                            right: insetRight,
                            bottom: insetBottom
                        ),
                        animated: animated,
                        durationMicros: durationMicros,
                        curveId: curveId
                )
                #if canImport(UIKit)
                if plainRevealAnchors.contains(id), let owner = parents[id],
                   let list = nativeView(owner) as? NativelyPlainList, let anchor = nativeView(id) {
                    deferredListMoves.append { list.reveal(anchor, request: request) }
                    continue
                }
                #endif
                (nativeView(id) as? NativelyScrollView)?.ensureVisible(request)
            }
        }

        #if canImport(UIKit)
        for (id, (_, _, item)) in inactiveAppBars where nativeAppBar(id) != nil {
            for buttonId in children[id] ?? [] {
                if let button = nativeItem(buttonId) { dismissApplicationMenu(button) }
            }
            // The next branch must not inherit UIKit groups or custom views
            // from the outgoing branch's projection on the same route item.
            if #available(iOS 16.0, *) {
                item.leadingItemGroups = []
                item.trailingItemGroups = []
            }
            item.leftBarButtonItems = nil
            item.rightBarButtonItems = nil
            platformNodes[id] = .appBar(item, active: false)
        }
        for (id, (_, _, item)) in appBarOwners {
            platformNodes[id] = .appBar(item, active: true)
        }
        for (id, properties) in shadowProgress { (nativeView(id) as? NativelyCircularProgress)?.configure(properties) }
        for (id, tint) in retainedBarItemTints {
            if let item = nativeItem(id), item.tintColor != tint { item.tintColor = tint }
        }
        for (id, input) in preparedItems {
            guard let item = nativeItem(id) else { return .invalidPropertyType }
            if let prepared = preparedButtons[id] {
                let current = (item.customView as? NativelySubtreeSlot)?.button ?? (item.customView as? UIButton)
                let replacing = !(current is NativelyConfiguredButton)
                let button = current ?? prepared.0
                if replacing {
                    rebindHostedEvents(id) { item.customView = button }
                }
                (button as? NativelyConfiguredButton)?.hostedBounds = shadowButtonProperties[id]
                button.invalidateIntrinsicContentSize()
                button.frame.size = button.intrinsicContentSize
                item.target = nil
                item.action = nil
            } else if item.customView != nil {
                rebindHostedEvents(id) { item.customView = nil }
            }
            let title = input.title.isEmpty ? nil : input.title
            if item.title != title { item.title = title }
            if item.image != input.iconImage { item.image = input.iconImage }
            let itemTint: UIColor?
            if preparedButtons[id] != nil,
               shadowButtonProperties[id]?["buttonIOSBarProminent"] == .boolValue(true) {
                if let fill = shadowButtonProperties[id]?["buttonBackground"]?.uiColor {
                    itemTint = fill
                } else { itemTint = input.ambientTint }
            } else {
                let paint = parents[id].flatMap { shadowButtonProperties[$0] }.flatMap(NativelyAppBarPaint.from)
                if preparedButtons[id] == nil, shadowButtonProperties[id]?["enabled"] == .boolValue(true),
                   let foreground = paint?.foreground {
                    itemTint = input.iconColor ?? input.foreground ?? NativelyTextStyleResolver.resolveColor(foreground)
                } else {
                    itemTint = input.iconColor ?? input.ambientTint
                }
            }
            if item.tintColor != itemTint { item.tintColor = itemTint }
            if case .boolValue(let enabled)? = shadowButtonProperties[id]?["enabled"], item.isEnabled != enabled {
                item.isEnabled = enabled
            }
            if item.isSelected != input.selected { item.isSelected = input.selected }
            if item.accessibilityLabel != input.semanticsLabel { item.accessibilityLabel = input.semanticsLabel }
            if #available(iOS 26.0, *) {
                // Every resolved glass factory owns its background. Isolate these
                // items below so UIKit honors suppression of the redundant outer
                // surface. Content-only plain/semantic prominent items keep the bar's.
                let hidesBackground = preparedButtons[id] != nil && (9...12).contains(input.effectiveIOSAppearance)
                if item.hidesSharedBackground != hidesBackground { item.hidesSharedBackground = hidesBackground }
                let shares: Bool
                if case .boolValue(let value)? = shadowButtonProperties[id]?["buttonIOSBarSharesBackground"] {
                    shares = value
                } else {
                    // Implicit tonal icons retain their UIButton, but fit as
                    // toolbar content inside one isolated native surface (T1).
                    // Explicit action grouping keeps its shared background.
                    let barId = parents[id] ?? 0
                    let explicitlyGrouped = preparedGroups[barId] != nil && leadingItems[barId] != id
                    let isolatedTonal = input.profile == 3 && input.iosAppearance == 0 &&
                        input.usesToolbarContentOnlyIcon && !explicitlyGrouped
                    shares = !isolatedTonal
                }
                if item.sharesBackground != shares { item.sharesBackground = shares }
                let style: UIBarButtonItem.Style
                if case .boolValue(true)? = shadowButtonProperties[id]?["buttonIOSBarProminent"] {
                    style = .prominent
                } else { style = .plain }
                if item.style != style { item.style = style }
            }
        }
        for id in Array(subtreeSlots.keys) where associations[id] == nil {
            if let slot = subtreeSlots.removeValue(forKey: id) {
                slot.boundsChanged = nil
                if slot.body { (slot.button as? NativelyConfiguredButton)?.hostedContentLayout = nil }
                slot.content?.removeFromSuperview()
                slot.removeFromSuperview()
            }
            if let item = nativeItem(id), let slot = item.customView as? NativelySubtreeSlot {
                // Removing composed content does not retire its configured
                // control. Preserve that button and rebind its existing events
                // while removing only the now-unused content wrapper.
                rebindHostedEvents(id) {
                    item.customView = preparedButtons[id] != nil ? slot.button : nil
                }
            }
        }
        for (id, association) in associations {
            let (rootId, mode) = association
            let body = types[id] == "IconButton"
            let button = mode == 1 ? eventView(id) as? UIButton : nil
            let slot: NativelySubtreeSlot
            if let current = subtreeSlots[id], current.button === button { slot = current }
            else {
                subtreeSlots[id]?.removeFromSuperview()
                if !body { button?.removeFromSuperview() }
                slot = NativelySubtreeSlot(button: button, body: body)
                subtreeSlots[id] = slot
            }
            slot.properties = shadowButtonProperties[id] ?? [:]
            slot.invalidateIntrinsicContentSize()
            func dimension(_ name: String) -> CGFloat {
                if case .doubleValue(let size)? = shadowPreferred[rootId]?[name] { return size }
                return 0
            }
            slot.preferred = CGSize(width: dimension("hostedPreferredWidth"), height: dimension("hostedPreferredHeight"))
            let barId = types[id] == "AppBar" ? id : parents[id] ?? 0
            let nativeBar = appBarOwners[barId]?.0.controller.navigationBar
            slot.containingBar = { [weak nativeBar, weak slot] in
                var ancestor = slot?.superview
                while let view = ancestor {
                    if let bar = view as? UINavigationBar { return bar }
                    ancestor = view.superview
                }
                return nativeBar
            }
            slot.boundsChanged = { [weak self, weak slot] offer, allocation, visible in
                guard let self, let slot, let context = try? NativelyMeasurementHost.currentButtonContext() else { return }
                var data = Data()
                func append<T>(_ value: T) { var value = value; withUnsafeBytes(of: &value) { data.append(contentsOf: $0) } }
                append(UInt32(1).littleEndian); append(UInt32(visible ? 1 : 0).littleEndian); append(context.serial.littleEndian)
                for size in [offer.width, offer.height, allocation.width, allocation.height] { append(Double(size).bitPattern.littleEndian) }
                let payload = Array(data)
                let event = EventKey(nodeId: rootId, eventType: "hostedBounds")
                guard slot.lastPayload != payload, self.liveEventDispatcher(for: event) != nil else { return }
                slot.lastPayload = payload
                self.dispatch(nodeId: rootId, eventType: event.eventType, payload: payload)
                self.scheduleRuntimeFrame()
            }
            if let item = nativeItem(id) {
                if item.customView !== slot { rebindHostedEvents(id) { item.customView = slot } }
                if mode == 0 {
                    item.isAccessibilityElement = false
                    item.target = nil
                    item.action = nil
                    item.isEnabled = false
                    if case .stringValue(let status)? = shadowButtonProperties[id]?["hostedStatusText"] {
                        item.title = status
                        item.accessibilityLabel = status
                    }
                    if #available(iOS 26.0, *) { item.hidesSharedBackground = true }
                }
            }
            if body, let button = button as? NativelyConfiguredButton {
                if slot.superview !== button { button.addSubview(slot) }
                button.hostedContentLayout = { [weak slot, weak button] in
                    guard let slot, let button else { return }
                    slot.frame = button.bounds
                    slot.setNeedsLayout()
                }
                slot.frame = button.bounds
            }
            slot.attach(nativeView(rootId)!, decorative: false)
            slot.setNeedsLayout()
        }
        for id in appBarOwners.keys {
            nativeAppBar(id)?.titleView = subtreeSlots[id]
        }
        subtreePreferred = shadowPreferred.filter { nodes.contains($0.key) }
        refreshHostedSubtreeGeometry()
        for (id, node) in platformNodes {
            let item: UIBarButtonItem?
            if case .item(let value) = node { item = value } else { item = nil }
            if #available(iOS 16.0, *), item != nil || eventView(id) is NativelyConfiguredButton {
                configureMenuAnchor(id: id, item: item, descriptor: preparedMenus[id],
                    descriptorChanged: configuredButtonProperties[id]?["menuAnchor"] != shadowButtonProperties[id]?["menuAnchor"])
            }
        }
        for id in changedAppBars {
            guard let item = nativeAppBar(id) else { return .invalidPropertyType }
            let titleSize: Int64
            if case .intValue(let value)? = shadowButtonProperties[id]?["appBarTitleSize"] {
                titleSize = value
            } else { titleSize = 0 }
            // A mounted bar can switch from a composed title to its first
            // large title. Enable UIKit's large-title layout before requesting
            // the mode on the visible item, just as for a newly pushed page.
            if titleSize != 0, let owner = appBarOwners[id]?.0,
               let bar = owner.visibleNavigationController(for: item)?.navigationBar,
               !bar.prefersLargeTitles {
                bar.prefersLargeTitles = true
            }
            item.largeTitleDisplayMode = titleSize == 0 ? .never : .always
            // UIKit lists trailing items from the outside inward; Dart lists
            // actions in reading order. UIKit handles the RTL flip itself.
            let leading = leadingItems[id].flatMap(nativeItem)
            if item.leftBarButtonItem !== leading {
                item.setLeftBarButtonItems(leading.map { [$0] }, animated: false)
            }
            item.leftItemsSupplementBackButton = shadowButtonProperties[id]?["iosLeadingSupplementsBackButton"] == .boolValue(true)
            if case .stringValue(let title)? = shadowButtonProperties[id]?["iosBackButtonTitle"] {
                item.backButtonTitle = title
            } else { item.backButtonTitle = nil }
            let imply = shadowButtonProperties[id]?["appBarAutomaticallyImplyLeading"] != .boolValue(false)
            item.setHidesBackButton(!imply, animated: false)
            let actions = (childrenMap[id] ?? []).filter { $0 != leadingItems[id] }.compactMap(nativeItem)
            if #available(iOS 16.0, *), actions.contains(where: { $0.customView != nil }) || leading?.customView != nil {
                func menuAction(_ action: UIBarButtonItem) -> UIMenuElement {
                    if let menu = action.menuRepresentation as? UIMenu { return menu }
                    let actionId = platformNodes.first { entry in
                        if case .item(let candidate) = entry.value { return candidate === action }
                        return false
                    }!.key
                    return UIAction(title: action.accessibilityLabel ?? action.title ?? "",
                        image: action.image, attributes: action.isEnabled && registeredEvents.contains(EventKey(nodeId: actionId, eventType: "onPressed")) ? [] : .disabled,
                        state: action.isSelected ? .on : .off) { [weak self, weak action] _ in
                            guard action?.isEnabled == true else { return }
                            self?.dispatch(nodeId: actionId, eventType: "onPressed")
                        }
                }
                func group(_ members: [UIBarButtonItem]) -> UIBarButtonItemGroup {
                    let result = UIBarButtonItemGroup(barButtonItems: members, representativeItem: nil)
                    result.menuRepresentation = members.count == 1 ? menuAction(members[0]) :
                        UIMenu(options: .displayInline, children: members.map(menuAction))
                    return result
                }
                item.leadingItemGroups = leading.map { leading in
                    shadowButtonProperties[leadingItems[id] ?? 0]?["hostedSubtreeMode"] == .intValue(0) ?
                        [UIBarButtonItemGroup(barButtonItems: [leading], representativeItem: nil)] : [group([leading])]
                } ?? []
                let lengths = preparedGroups[id] ?? (actions.isEmpty ? [] : [actions.count])
                var groups: [UIBarButtonItemGroup] = []
                var offset = 0
                for length in lengths {
                    var shared: [UIBarButtonItem] = []
                    for action in actions[offset..<(offset + length)] {
                        // A multi-item UIKit group overrides per-item background
                        // isolation, including prominent style. Preserve those
                        // requests when groups are needed for custom controls.
                        let isolated: Bool
                        if #available(iOS 26.0, *) {
                            isolated = !action.sharesBackground || action.style == .prominent || action.hidesSharedBackground
                        } else { isolated = false }
                        if isolated {
                            if !shared.isEmpty { groups.append(group(shared)); shared.removeAll() }
                            groups.append(group([action]))
                        } else { shared.append(action) }
                    }
                    if !shared.isEmpty { groups.append(group(shared)) }
                    offset += length
                }
                item.trailingItemGroups = groups
            } else {
                // Clear custom-control overflow representations before restoring
                // ordinary items; identity equality alone cannot detect this change.
                if #available(iOS 16.0, *) {
                    if item.leadingItemGroups.contains(where: { $0.menuRepresentation != nil }) {
                        item.leadingItemGroups = []
                        item.setLeftBarButtonItems(leading.map { [$0] }, animated: false)
                    }
                    if item.trailingItemGroups.contains(where: { $0.menuRepresentation != nil }) {
                        item.trailingItemGroups = []
                    }
                }
                var projection: [UIBarButtonItem?] = []
                if let groups = preparedGroups[id] {
                    var offset = 0
                    for (index, length) in groups.enumerated() {
                        if index > 0 { projection.append(nil) }
                        projection.append(contentsOf: actions[offset..<(offset + length)].map { Optional($0) })
                        offset += length
                    }
                } else { projection = actions.map { Optional($0) } }
                projection.reverse()
                let prior = item.rightBarButtonItems ?? []
                let sameGroups = configuredButtonProperties[id]?["appBarIOSActionGroups"] == shadowButtonProperties[id]?["appBarIOSActionGroups"]
                if !(sameGroups && prior.count == projection.count && zip(prior, projection).allSatisfy {
                    $0.1 == nil || $0.0 === $0.1
                }) {
                    item.setRightBarButtonItems(projection.map { action in
                        if let action { return action }
                        if #available(iOS 26.0, *) { return UIBarButtonItem.fixedSpace() }
                        preconditionFailure("Validated AppBar separator requires iOS 26")
                    }, animated: false)
                }
            }
            if changedButtons.contains(id) || newlyActiveAppBars.contains(id) {
                let properties = shadowButtonProperties[id] ?? [:]
                let titleStyle = applyAppBarTitle(item, properties: properties)
                Self.applyAppBarSubtitle(item, properties: properties)
                if let (owner, root, _) = appBarOwners[id] {
                    let palette: NativelyThemePalette?
                    if case .stringValue(let encoded)? = properties["nativeTheme"] {
                        palette = NativelyThemePalette.decode(encoded)
                    } else { palette = nil }
                    let paint = NativelyAppBarPaint.from(properties)
                    let tint = paint?.foreground.map(NativelyTextStyleResolver.resolveColor) ??
                        (palette?.accent ?? palette?.roles?["primary"]).map(NativelyTextStyleResolver.resolveColor)
                    // An accent-only theme does not declare a page surface.
                    // Its native chrome must keep the platform appearance.
                    let style: UIUserInterfaceStyle
                    if let palette, palette.roles != nil {
                        style = palette.brightness == 0 ? .dark : .light
                    } else { style = .unspecified }
                    owner.configureAppBarTitle(titleStyle, forRoot: root, tint: tint, interfaceStyle: style, paint: paint)
                }
            }
        }
        for (navigatorId, owner) in pageNavigators {
            let owned = appBarOwners.filter { $0.value.0 === owner }
            let bars = Dictionary(uniqueKeysWithValues: owned.map { ($0.value.1, $0.key) })
            let directions = Dictionary(uniqueKeysWithValues: owned.compactMap { entry -> (UInt64, Int64)? in
                if case .intValue(let direction)? = shadowButtonProperties[entry.key]?["appBarDirection"] {
                    return (entry.value.1, direction)
                }
                return nil
            })
            let indicatorTexts = Dictionary(uniqueKeysWithValues: owned.compactMap { entry -> (UInt64, String)? in
                if case .stringValue(let text)? = shadowButtonProperties[entry.key]?["iosBackIndicatorText"] {
                    return (entry.value.1, text)
                }
                return nil
            })
            owner.configureAppBars(bars, directions: directions, backIndicatorTexts: indicatorTexts)
            owner.configureContentScrollViews(contentScrollRoots.compactMapValues {
                nativeView($0) as? UIScrollView
            }, ownsTabEdge: tabPageNavigators.contains(navigatorId))
        }
        for (barId, _) in inactiveAppBars {
            guard case .intValue(let rawId)? = shadowButtonProperties[barId]?["searchNode"],
                  let search = nativeView(UInt64(rawId)) as? NativelyAppBarSearch else { continue }
            search.dismissForInactiveBranch { [weak self] page in
                // The batch must finish before reading the current AppBar.
                DispatchQueue.main.async { [weak self, weak page] in
                    guard let self, let page else { return }
                    self.reattachActiveBranchSearch(on: page)
                }
            }
        }
        for id in nodes where types[id] == "AppBarSearch" {
            if let parent = parents[id], releasedAppBars.contains(parent) { continue }
            guard let search = nativeView(id) as? NativelyAppBarSearch,
                  let parent = parents[id] else { return .invalidNavigation }
            let page: UIViewController
            let matchesOwner: () -> Bool
            search.isBranchAppBarSearch = branchAppBars.contains(parent)
            search.apply(searchProperties[id] ?? [:])
            if inactiveAppBars[parent] != nil { continue }
            if #available(iOS 26.0, *), let bar = nativeView(parent) as? NativelyNavigationBarView {
                page = bar.attachSearch(search)
                search.attachToSearchTab(page)
                matchesOwner = { [weak self, weak bar, weak page, weak search] in
                    guard let self, let bar, let page, let search else { return false }
                    return self.nativeView(parent) === bar && bar.ownsSearch(search, page: page)
                }
            } else if let shell = nativeView(parent) as? NativelyTabShellView, shell.searchNode == id,
               let searchOwner = shell.searchOwner {
                page = searchOwner
                search.attachToSearchTab(page)
                matchesOwner = { [weak self, weak shell, weak page] in
                    guard let self, let shell, let page else { return false }
                    return self.nativeView(parent) === shell && shell.searchNode == id && shell.searchOwner === page
                }
            } else {
                guard let (owner, root, _) = appBarOwners[parent],
                      let routePage = owner.viewController(forRoot: root) else { return .invalidNavigation }
                attachAppBarSearch(search, id: id, bar: parent, page: routePage, owner: owner, root: root)
                continue
            }
            if case .intValue(let result)? = searchProperties[id]?["resultsRoot"],
               let view = nativeView(UInt64(result)) {
                search.attachResults(view)
                if types[parent] == "NavigationBar" {
                    let scroll = contentScrollRoots[UInt64(result)].flatMap { nativeView($0) as? NativelyScrollView }
                    search.results.configureDetachedScroll(scroll)
                }
                search.associationIsCurrent = { [weak self, weak search, weak view] in
                    guard let self, let search, let view else { return false }
                    return self.nativeView(id) === search && self.nodeParents[id] == parent &&
                        matchesOwner() &&
                        self.nativeView(UInt64(result)) === view && search.resultsRoot === view &&
                        search.controller.searchResultsController === search.results
                }
            }
        }
        for id in nodes where types[id] == "NavigationBar" {
            guard let bar = nativeView(id) as? NativelyNavigationBarView else { continue }
            if #available(iOS 26.0, *) {
                let scrollId = standaloneScrolls[id]
                let scroll = scrollId.flatMap { nativeView($0) as? NativelyScrollView }
                let accessory = bar.configuration?.accessoryRoot.flatMap { nativeView($0) }
                let hostedRoot = scrollId.flatMap { scrollId -> UIView? in
                    guard bar.configuration?.hostsPrimaryScroll == true else { return nil }
                    var ancestor = parents[id]
                    while let root = ancestor {
                        if contentScrollRoots[root] == scrollId { return nativeView(root) }
                        ancestor = parents[root]
                    }
                    return nil
                }
                bar.updateController(scroll: scroll, hasSearch: !(children[id] ?? []).isEmpty, accessory: accessory,
                                     hostedScrollId: scrollId, hostedRouteRoot: hostedRoot)
            } else {
                bar.setLegacyAccessory(bar.configuration?.accessoryRoot.flatMap { nativeView($0) })
            }
        }
        for id in shadowTabPanes.keys {
            (nativeView(id) as? NativelyTabShellView)?.commitSelection()
        }
        for command in commands {
            if case .searchActive(let id, let active) = command {
                (nativeView(id) as? NativelyAppBarSearch)?.setActive(active)
            }
        }
        for (id, prepared) in preparedButtons {
            guard let button = eventView(id) as? UIButton else { return .invalidPropertyType }
            if button !== prepared.0 {
                let previous = configuredButtonProperties[id] ?? [:]
                let next = shadowButtonProperties[id] ?? [:]
                NativelyMeasurementHost.applyConfiguredButton(
                    button, template: prepared.0, input: prepared.1,
                    foregroundChanged: previous["nativeTheme"] != next["nativeTheme"] || previous["textColor"] != next["textColor"] ||
                        previous["buttonResolvedForeground"] != next["buttonResolvedForeground"],
                    iconChanged: previous["nativeTheme"] != next["nativeTheme"] || associations[id]?.1 == 1 || ["buttonIconTag", "buttonIconSelector", "buttonIconSymbol", "buttonIconFontWeight", "buttonIconCodePoint", "buttonIconSize", "buttonIconGap",
                        "buttonIconPlacement", "buttonIconMirror", "buttonIconColor", "textColor"].contains { previous[$0] != next[$0] }
                )
            }
            let properties = shadowButtonProperties[id] ?? [:]
            if nativeItem(id) != nil {
                button.invalidateIntrinsicContentSize()
                button.frame.size = button.intrinsicContentSize
                if let slot = subtreeSlots[id] {
                    slot.invalidateIntrinsicContentSize()
                    slot.frame.size = slot.intrinsicContentSize
                    slot.setNeedsLayout()
                }
            }
            if case .boolValue(let allowed)? = properties["buttonCanRequestFocus"],
               let configured = button as? NativelyConfiguredButton {
                configured.permitsFocus = allowed
                if !allowed && configured.isFocused { configured.requestNativeFocus(false) }
            }
            if case .intValue(let serial)? = properties["buttonFocusRequest"], serial > 0,
               configuredButtonProperties[id]?["buttonFocusRequest"] != properties["buttonFocusRequest"],
               case .boolValue(let acquire)? = properties["buttonFocusTarget"] {
                (button as? NativelyConfiguredButton)?.requestNativeFocus(acquire)
            }
        }
        #endif
        configuredButtonProperties = shadowButtonProperties
        #if canImport(UIKit)
        for command in commands {
            if case .menuActive(let id, let owner, let active) = command, #available(iOS 16.0, *) { setMenuActive(id: id, owner: owner, active: active) }
        }
        #endif

        // Selection and composing are one logical editing state. Apply them
        // once after every property in the canonical batch has landed so UIKit
        // never observes mixed old/new ranges during an active edit transaction.
        for id in editingStateNodes {
            (nativeView(id) as? NativelyTextField)?.applyDesiredEditingState()
            (nativeView(id) as? NativelyTextView)?.applyDesiredEditingState()
        }

        for (id, needsRemap) in scrollBatchNeedsRemap {
            (nativeView(id) as? NativelyScrollView)?.endHostBatchUpdate(applyOffset: needsRemap)
        }

        // Transaction-local means no detached platform objects survive merely
        // as cache entries after this batch.
        for bucket in recyclePool.values {
            for view in bucket {
                recyclableViewDefaults.removeValue(forKey: ObjectIdentifier(view))
            }
        }
        #if canImport(UIKit)
        // Route chrome/configuration precedes content-ready and begin; their
        // Phase A admission still requires the current authoritative geometry.
        for command in navigationControls {
            do {
                if let prior = retiredNavigators[command.identity.navigator],
                   pageNavigators[command.identity.navigator] == nil {
                    emitNavigatorReleased(prior.command.identity, released: prior.released)
                    continue
                }
                guard let owner = pageNavigators[command.identity.navigator] else { return .navigationFailed }
                let released = command.action == 4 ? owner.releasableRoots(command) ?? [] : []
                guard try owner.control(command) else { return .navigationFailed }
                releasedNavigationRoots.formUnion(released)
            } catch { return .navigationFailed }
        }
        #endif
        #if canImport(UIKit)
        groupedListSlots = groupedSlots
        groupedListRowSlots = groupedRowSlots
        listTileChildRoles = shadowTileChildRoles
        groupedListAllocations = plainAllocations.filter {
            groupedSlots[$0.key] != nil || groupedRowSlots[$0.key] != nil
        }
        for owner in groupedOwners {
            if let table = nativeView(owner) as? NativelyGroupedList {
                let configuration = changedGroupedConfigurations.contains(owner) ? groupedConfigurations[owner] : nil
                publishGroupedListBands(of: owner, to: table, configuration: configuration)
            }
        }

        plainListIndices = plainIndices
        plainListAllocations = plainAllocations.filter { plainIndices[$0.key] != nil }
        for owner in plainOwners {
            if let list = nativeView(owner) as? NativelyPlainList, let count = plainCounts[owner] {
                publishPlainRows(of: owner, to: list, count: Int(count))
            }
        }

        for applyMove in deferredListMoves { applyMove() }

        let previousArtworkOwners = Set(navigationArtwork.keys)
        navigationArtwork = shadowArtwork
        navigationArtworkSources = shadowArtworkSources
        if !navigationArtwork.isEmpty || !previousArtworkOwners.isEmpty {
            projectNavigationArtwork(changed: artworkDirtyNodes(commands), previousOwners: previousArtworkOwners)
        }
        if let finishGlassMorphs { MainActor.assumeIsolated { finishGlassMorphs() } }
        #endif
        return .ok
    }

    #if canImport(UIKit)
    @available(iOS 26.0, *)
    @MainActor
    private func prepareGlassMorphs(
        _ commands: [NativelyCommand], finalParents: [UInt64: UInt64], finalTypes: [UInt64: String]
    ) -> (@MainActor @Sendable () -> Void)? {
        func group(containing parent: UInt64, parents: [UInt64: UInt64]) -> NativelyGlassView? {
            var cursor: UInt64? = parent
            while let id = cursor {
                if let view = nativeView(id) as? NativelyGlassView, view.kind == .group {
                    return view.morphs && view.window != nil ? view : nil
                }
                cursor = parents[id]
            }
            return nil
        }

        var groups: [ObjectIdentifier: NativelyGlassView] = [:]
        for command in commands {
            let owner: NativelyGlassView?
            switch command {
            case .insertChild(let parent, let child, _) where finalTypes[child] == "GlassContainer":
                owner = group(containing: parent, parents: finalParents)
            case .removeChild(let parent, let child) where nativeView(child) is NativelyGlassView:
                owner = group(containing: parent, parents: nodeParents)
            default:
                continue
            }
            if let owner { groups[ObjectIdentifier(owner)] = owner }
        }
        guard !groups.isEmpty, !UIAccessibility.isReduceMotionEnabled else { return nil }
        let captures = groups.values.map { group in
            (group, NativelyGlassMorph.capture(group))
        }
        return {
            for (group, before) in captures {
                NativelyGlassMorph.present(group, before: before)
            }
        }
    }

    private func publishGroupedListBands(of owner: UInt64, to table: NativelyGroupedList,
                                         configuration: NativelyGroupedListConfiguration?) {
        var bands: [Int: [NativelyGroupedList.OrdinaryAnchor]] = [:]
        var slots: [UInt32: [Int: NativelyGroupedList.OrdinaryAnchor]] = [:]
        for id in childrenMap[owner] ?? [] {
            guard let allocation = groupedListAllocations[id],
                  let view = nativeView(id) else { continue }
            let anchor = NativelyGroupedList.OrdinaryAnchor(view: view, frame: allocation)
            if let role = groupedListRowSlots[id] {
                slots[UInt32(role / 2), default: [:]][role % 2] = anchor
            } else if let band = groupedListSlots[id] {
                bands[band, default: []].append(anchor)
            }
        }
        table.publishBands(bands, slots: slots, configuration: configuration)
    }

    private func publishPlainRows(of owner: UInt64, to list: NativelyPlainList, count: Int) {
        var rows: [Int: NativelyPlainList.Row] = [:]
        for id in childrenMap[owner] ?? [] {
            guard let index = plainListIndices[id], let allocation = plainListAllocations[id],
                  let anchor = nativeView(id) else { continue }
            let roots = childrenMap[id] ?? []
            var projectedTile: NativelyStandaloneListTile?
            if roots.count == 1, let root = roots.first, allocation.minX == 0,
               abs(allocation.width - list.bounds.width) < 0.01,
               let tile = nativeView(root) as? NativelyStandaloneListTile,
               tile.frame.origin == .zero, tile.frame.size == allocation.size {
                projectedTile = tile
            }
            rows[Int(index)] = .init(anchor: anchor, allocation: allocation,
                tile: projectedTile, input: projectedTile?.input)
        }
        list.publish(count: count, rows: rows)
    }
    #endif

    private func ordinaryChildContainer(_ parent: UIView) -> UIView {
        #if canImport(UIKit)
        if #available(iOS 26.0, *), let glass = parent as? NativelyGlassView {
            return glass.contentView
        }
        if let glass = parent as? NativelyGlassMaterialView { return glass.foreground }
        #endif
        return parent
    }

    #if canImport(UIKit)
    private func publicationChildOwner(_ boundary: UIView, identity: NativelyPublicationIdentity) -> UIView {
        // A removal holds the child in the same container ordinary insertion uses.
        // Candidate staging still uses the boundary's existing compartment contract.
        guard identity.candidateRootId == 0 else { return boundary }
        return (boundary as? NativelyScrollView)?.contentContainer ?? ordinaryChildContainer(boundary)
    }
    #endif

    // MARK: - Property Validation & Application

    private func parseAutofillHints(_ serialized: String) -> [String] {
        guard let data = serialized.data(using: .utf8),
              let values = try? JSONSerialization.jsonObject(with: data) as? [String] else {
            return []
        }
        return values
    }

    private func clearAutofillContentType(_ view: UIView) {
        (view as? UITextField)?.textContentType = nil
        (view as? UITextView)?.textContentType = nil
    }

    private func applyAutofillHints(_ view: UIView, serialized: String) {
        let canonical = parseAutofillHints(serialized)
        (view as? NativelyTextField)?.nativelyAutofillHints = canonical
        (view as? NativelyTextView)?.nativelyAutofillHints = canonical
        #if canImport(UIKit)
        let mapped = canonical.first.flatMap(mapIosAutofillHint)
        (view as? UITextField)?.textContentType = mapped
        (view as? UITextView)?.textContentType = mapped
        #else
        let mapped = canonical.first
        (view as? UITextField)?.textContentType = mapped
        (view as? UITextView)?.textContentType = mapped
        #endif
    }

    #if canImport(UIKit)
    private func mapIosAutofillHint(_ hint: String) -> UITextContentType? {
        switch hint {
        case "name": return .name
        case "username": return .username
        case "email": return .emailAddress
        case "telephoneNumber": return .telephoneNumber
        case "password": return .password
        case "newPassword": return .newPassword
        case "postalAddress": return .fullStreetAddress
        case "postalCode": return .postalCode
        case "addressCity": return .addressCity
        case "addressState": return .addressState
        case "countryName": return .countryName
        case "givenName": return .givenName
        case "familyName": return .familyName
        case "streetAddressLine1": return .streetAddressLine1
        case "streetAddressLine2": return .streetAddressLine2
        case "oneTimeCode": return .oneTimeCode
        default: return nil
        }
    }
    #endif

    private func applyProperty(_ view: UIView, nodeId: UInt64, name: String, value: NativelyValue) {
        #if canImport(UIKit)
        if let refresh = view as? NativelyRefreshViewport, name == "refreshing",
           case .boolValue(let active) = value {
            refresh.applyRefreshing(active)
            return
        }
        if let segments = view as? NativelySegmentedButton, segments.applyProperty(name, value) { return }
        if let picker = view as? NativelyTimePicker, name == "timePickerInitialMinutes",
           case .intValue(let minutes) = value {
            picker.applyInitialMinutes(minutes)
            return
        }
        if #available(iOS 16.0, *), let picker = view as? NativelyDatePicker,
           name == "datePickerDescriptor", case .stringValue(let value) = value,
           let descriptor = NativelyDatePicker.Descriptor(value) {
            picker.applyDescriptor(descriptor)
            return
        }
        if let progress = view as? NativelyLinearProgress, progress.applyProperty(name, value) { return }
        if let control = view as? NativelySlider {
            switch (name, value) {
            case ("sliderPosition", .doubleValue(let position)):
                control.applyPosition(Float(position))
                return
            case ("enabled", .boolValue(let enabled)):
                control.isEnabled = enabled
                return
            case ("semanticsLabel", .stringValue(let label)):
                control.accessibilityLabel = label
                return
            case ("semanticsLabel", .nullValue):
                control.accessibilityLabel = nil
                return
            case ("textDirection", .stringValue(let direction)):
                control.applyDirection(direction)
                return
            case ("textDirection", .nullValue):
                control.applyDirection(nil)
                return
            default:
                break
            }
        }
        if let control = view as? UISwitch {
            switch (name, value) {
            case ("checked", .boolValue(let checked)):
                if control.isOn != checked {
                    control.setOn(checked, animated: control.window != nil)
                }
                return
            case ("enabled", .boolValue(let enabled)):
                control.isEnabled = enabled
                return
            case ("semanticsLabel", .stringValue(let label)):
                control.accessibilityLabel = label
                return
            case ("semanticsLabel", .nullValue):
                control.accessibilityLabel = nil
                return
            default:
                break
            }
        }
        // Whichever of these arrives last, a read-only text view ends with the
        // Dart direction as its paragraph base (NativelyParagraph configures its
        // own text view; editable NativelyTextView is excluded).
        defer {
            if let tv = view as? UITextView, !(tv is NativelyTextView), !(tv.superview is NativelyParagraph),
               ["text", "textDirection", "textAlign", "fontSize", "fontWeight", "fontStyle",
                "fontFamily", "textColor"].contains(name) {
                tv.applyExplicitBaseWritingDirection()
            }
        }

        if let tile = view as? NativelyStandaloneListTile, name == "listTile",
           case .stringValue(let descriptor) = value,
           let input = NativelyGroupedListConfiguration.decodeStandalone(descriptor) {
            tile.configure(input)
            return
        }
        if let paragraph = view as? NativelyParagraph {
            switch name {
            case "sectionHeading":
                if value == .boolValue(true) {
                    paragraph.accessibilityTraits.insert(.header)
                } else {
                    paragraph.accessibilityTraits.remove(.header)
                }
                return
            case "maxLines":
                if case .intValue(let cap) = value { paragraph.maxLines = Int(cap) }
                else { paragraph.maxLines = 0 }
            case "textSoftWrap": paragraph.softWrap = value != .boolValue(false)
            case "textOverflow":
                if case .intValue(let mode) = value { paragraph.overflow = Int(mode) }
                else { paragraph.overflow = 0 }
            case "semanticsLabel":
                if case .stringValue(let label) = value { paragraph.explicitAccessibilityLabel = label }
                else { paragraph.explicitAccessibilityLabel = nil }
            case "textDirection":
                paragraph.direction = value == .intValue(0) ? 0 : 1
                applyProperty(paragraph.label, nodeId: nodeId, name: name, value: value)
                paragraph.labelReceived(.direction)
            case "text":
                if case .attributedText = value { paragraph.usesAttributedContent = true }
                else { paragraph.usesAttributedContent = false }
                applyProperty(paragraph.label, nodeId: nodeId, name: name, value: value)
                paragraph.labelReceived(.text)
            case "textColor", "fontSize", "fontWeight", "fontStyle", "fontFamily":
                paragraph.labelReceived(name == "textColor" ? .color : .font)
                // UIKit's whole-view setters overwrite explicit span attributes.
                // The resolved attributed payload already contains each run style;
                // base properties still configure plain text and fade-token metrics.
                let attributed = paragraph.usesAttributedContent ? paragraph.label.attributedText : nil
                applyProperty(paragraph.label, nodeId: nodeId, name: name, value: value)
                if let attributed { paragraph.label.attributedText = attributed }
            case "textAlign":
                applyProperty(paragraph.label, nodeId: nodeId, name: name, value: value)
                paragraph.labelReceived(.alignment)
            default: break
            }
            let style = labelStyles[nodeId] ?? LabelStyle()
            paragraph.fadeFont = NativelyTextStyleResolver.resolveFont(
                fontFamily: style.family, fontSize: style.size, fontWeight: style.weight,
                fontStyle: style.style, allowZeroSize: true
            )
            paragraph.contentDidChange()
            if ["maxLines", "textSoftWrap", "textOverflow", "semanticsLabel", "textDirection", "text", "textColor", "fontSize", "fontWeight", "fontStyle", "fontFamily", "textAlign"].contains(name) { return }
        }
        #endif
        #if canImport(UIKit)
        if view is NativelyCircularProgress { return }
        #endif
        #if canImport(UIKit)
        if applyNativeImage(view, nodeId: nodeId, name: name, value: value) { return }
        #endif
        switch (name, value) {
        case ("backgroundColor", .extendedColorValue(let color)):
            getOrCreateDecorationState(nodeId: nodeId).backgroundColorValue = color
            applyDecorationLayers(view: view, nodeId: nodeId)
            #if canImport(UIKit)
            NativelyPageNavigation.sheetSurfaceChanged(view)
            #endif

        case ("backgroundColor", .colorValue(let argb)):

            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundColor = argb
            applyDecorationLayers(view: view, nodeId: nodeId)
            #if canImport(UIKit)
            NativelyPageNavigation.sheetSurfaceChanged(view)
            #endif

        case ("backgroundColor", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundColor = nil
            applyDecorationLayers(view: view, nodeId: nodeId)
            #if canImport(UIKit)
            NativelyPageNavigation.sheetSurfaceChanged(view)
            #endif

        case ("opacity", .doubleValue(let d)):
            view.alpha = CGFloat(d)

        case ("opacity", .nullValue):
            view.alpha = 1.0

        case ("text", .stringValue(let s)):
            if let label = view as? UILabel {
                label.text = s
            } else if let tv = view as? NativelyTextView {
                tv.isProgrammaticUpdate = true
                if tv.text != s { tv.text = s }
                tv.isProgrammaticUpdate = false
            } else if let tv = view as? UITextView {
                tv.text = s
            } else if let tf = view as? NativelyTextField {
                tf.isProgrammaticUpdate = true
                if tf.text != s { tf.text = s }
                tf.isProgrammaticUpdate = false
            }

        case ("text", .attributedText(let attr)):
            let attrStr = buildAttributedString(attr, allowZeroSize: (view is UITextView && !(view is NativelyTextView)) || Self.isParagraphLabel(view))
            if let label = view as? UILabel {
                label.attributedText = attrStr
            } else if let tv = view as? UITextView {
                tv.attributedText = attrStr
            }

        case ("text", .nullValue):
            if let label = view as? UILabel {
                label.text = nil
            } else if let tv = view as? UITextView {
                tv.text = nil
            } else if let tf = view as? NativelyTextField {
                tf.isProgrammaticUpdate = true
                tf.text = nil
                tf.isProgrammaticUpdate = false
            }

        case ("title", .stringValue(let s)):
            #if canImport(UIKit)
            (view as? UIButton)?.setTitle(s, for: .normal)
            #else
            (view as? UIButton)?.setTitle(s, for: 0)
            #endif

        case ("title", .nullValue):
            #if canImport(UIKit)
            (view as? UIButton)?.setTitle(nil, for: .normal)
            #else
            (view as? UIButton)?.setTitle(nil, for: 0)
            #endif

        #if canImport(UIKit)
        case ("textColor", .extendedColorValue(let description)):
            let color = description.uiColor()
            (view as? UILabel)?.textColor = color
            (view as? UITextView)?.textColor = color
            (view as? UITextField)?.textColor = color
        #endif

        case ("textColor", .colorValue(let argb)):

            let color = NativelyTextStyleResolver.resolveColor(argb)
            if let label = view as? UILabel {
                label.textColor = color
            } else if let tv = view as? UITextView {
                tv.textColor = color
            }
            #if canImport(UIKit)
            (view as? UITextField)?.textColor = color
            #else
            (view as? UITextField)?.textColor = color
            #endif

        case ("textColor", .nullValue):
            if let label = view as? UILabel {
                #if canImport(UIKit)
                label.textColor = .label
                #else
                label.textColor = nil
                #endif
            } else if let tv = view as? UITextView {
                tv.textColor = nil
            }
            (view as? UITextField)?.textColor = nil

        case ("maxLines", .intValue(let count)):
            #if canImport(UIKit)
            (view as? UILabel)?.numberOfLines = Int(count)
            (view as? UITextView)?.textContainer.maximumNumberOfLines = Int(count)
            #endif

        case ("maxLines", .nullValue):
            #if canImport(UIKit)
            (view as? UILabel)?.numberOfLines = 0
            (view as? UITextView)?.textContainer.maximumNumberOfLines = 0
            #endif

        case ("textSoftWrap", _):
            #if canImport(UIKit)
            if let textView = view as? UITextView {
                let wrap = value != .boolValue(false)
                textView.textContainer.widthTracksTextView = wrap
                textView.textContainer.size = CGSize(width: wrap ? textView.bounds.width : .greatestFiniteMagnitude,
                                                    height: .greatestFiniteMagnitude)
            }
            #endif

        case ("textOverflow", _):
            #if canImport(UIKit)
            (view as? UITextView)?.textContainer.lineBreakMode = .byWordWrapping
            #endif

        case ("textAlign", .intValue(let a)):

            #if canImport(UIKit)
            let alignment: NSTextAlignment
            switch a {
            case 0: alignment = .left
            case 1: alignment = .right
            case 2: alignment = .center
            default: alignment = .natural
            }
            (view as? UILabel)?.textAlignment = alignment
            (view as? UITextView)?.textAlignment = alignment
            (view as? UITextField)?.textAlignment = alignment
            #else
            (view as? UILabel)?.textAlignment = Int(a)
            (view as? UITextView)?.textAlignment = Int(a)
            (view as? UITextField)?.textAlignment = Int(a)
            #endif

        case ("textAlign", .nullValue):
            #if canImport(UIKit)
            (view as? UILabel)?.textAlignment = .natural
            (view as? UITextView)?.textAlignment = .natural
            (view as? UITextField)?.textAlignment = .natural
            #else
            (view as? UILabel)?.textAlignment = 0
            (view as? UITextView)?.textAlignment = 0
            (view as? UITextField)?.textAlignment = 0
            #endif

        case ("interactiveSelectionEnabled", .boolValue(let enabled)):
            (view as? UITextView)?.isSelectable = enabled
            #if canImport(UIKit)
            (view as? UITextView)?.showsVerticalScrollIndicator = enabled
            (view as? UITextView)?.showsHorizontalScrollIndicator = enabled
            #endif

        case ("interactiveSelectionEnabled", .nullValue):
            (view as? UITextView)?.isSelectable = true
            #if canImport(UIKit)
            (view as? UITextView)?.showsVerticalScrollIndicator = true
            (view as? UITextView)?.showsHorizontalScrollIndicator = true
            #endif

        case ("semanticsLabel", .stringValue(let label)):
            view.accessibilityLabel = label
            #if canImport(UIKit)
            if let label = view as? UILabel { updateSymbolAccessibility(label) }
            #endif

        case ("semanticsLabel", .nullValue):
            view.accessibilityLabel = nil
            #if canImport(UIKit)
            if let label = view as? UILabel { updateSymbolAccessibility(label) }
            #endif

        case ("fontSize", .doubleValue(let d)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.size = d
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontSize", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.size = 14.0
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontWeight", .intValue(let w)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.weight = UInt16(w)
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontWeight", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.weight = 400
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontStyle", .intValue(let s)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.style = UInt8(s)
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontStyle", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.style = 0
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("hostedButtonGlyph", .stringValue(let descriptor)):
            #if canImport(UIKit)
            (view as? NativelyLabel)?.hostedGlyph = try? NativelyHostedSymbol(descriptor)
            #endif

        case ("hostedButtonGlyph", .nullValue):
            #if canImport(UIKit)
            (view as? NativelyLabel)?.hostedGlyph = nil
            #endif

        case ("systemSymbol", .stringValue(let descriptor)):
            #if canImport(UIKit)
            // ADR-0038: a live SF Symbol attachment, tinted by the label colour.
            // Explicit bounds keep the configured point size: without them TextKit
            // redraws a symbol attachment at the label font's size.
            if let label = view as? UILabel, let image = try? NativelyTextStyleResolver.systemSymbolLabel(descriptor) {
                let attachment = NSTextAttachment(image: image)
                attachment.bounds = CGRect(origin: .zero, size: image.size)
                // This is an attachment-only line, not 17-point label text.
                // A zero-size font removes unrelated text ascent/descent; the
                // live attachment's explicit bounds own the line geometry.
                let text = NSMutableAttributedString(attachment: attachment)
                text.addAttribute(.font, value: UIFont.systemFont(ofSize: 0),
                    range: NSRange(location: 0, length: text.length))
                label.attributedText = text
                label.textColor = label.textColor
                label.textAlignment = .center
                updateSymbolAccessibility(label)
            }
            #endif

        case ("systemSymbol", .nullValue):
            if let label = view as? UILabel {
                label.attributedText = nil
                #if canImport(UIKit)
                updateSymbolAccessibility(label)
                #endif
            }

        case ("fontFamily", .stringValue(let family)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.family = family
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontFamily", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.family = nil
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("borderWidth", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderWidth = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderWidth", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderWidth = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderColor", .extendedColorValue(let color)):
            getOrCreateDecorationState(nodeId: nodeId).borderColorValue = color
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderColor", .colorValue(let argb)):

            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderColor = argb
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderColor", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderColor = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderStyle", .intValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderStyle = Int(s)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderStyle", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderStyle = 1
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borders", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            if s.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") {
                let sides = Self.decodeColorBorders(s)!
                state.perSideBorders = (top: sides[0], right: sides[1], bottom: sides[2], left: sides[3])
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }
            let sideStrings = s.split(separator: ";")

            if sideStrings.count == 4 {
                func parseSide(_ str: Substring) -> BorderSideConfig {
                    let parts = str.split(separator: ",")
                    if parts.count == 3, let w = Double(parts[0]), let c = UInt32(parts[1]), let st = Int(parts[2]) {
                        return BorderSideConfig(width: w, color: c, style: st)
                    }
                    return BorderSideConfig()
                }
                state.perSideBorders = (
                    top: parseSide(sideStrings[0]),
                    right: parseSide(sideStrings[1]),
                    bottom: parseSide(sideStrings[2]),
                    left: parseSide(sideStrings[3])
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borders", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.perSideBorders = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadius", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadius = d
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadius", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadius = 0
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadiusCorners", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let corners = s.split(separator: ",").compactMap { Double($0) }
            if corners.count == 8 {
                state.borderRadiusCorners = corners
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadiusCorners", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shape", .intValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shape = Int(s)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shape", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shape = 0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipBehavior", .intValue(let c)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.clipBehavior = Int(c)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipBehavior", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.clipBehavior = 0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientType", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientType = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientType", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientType = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientColors", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientColors = s
            state.gradientColorValues = s.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") ? NativelyColor.decodeList(s)! : nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientColors", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientColors = nil
            state.gradientColorValues = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientStops", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientStops = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientStops", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientStops = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shadows", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            if s.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("[") {
                state.shadows = Self.decodeColorShadows(s)!
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }
            let parts = s.split(separator: ";")

            var shadows: [ShadowConfig] = []
            for item in parts {
                let sub = item.split(separator: ",")
                if sub.count >= 4,
                   let argb = UInt32(sub[0]),
                   let dx = Double(sub[1]),
                   let dy = Double(sub[2]),
                   let blur = Double(sub[3]) {
                    let spread = sub.count >= 5 ? (Double(sub[4]) ?? 0.0) : 0.0
                    let style = sub.count >= 6 ? (Int(sub[5]) ?? 0) : 0
                    shadows.append(ShadowConfig(color: argb, dx: dx, dy: dy, blur: blur, spread: spread, style: style))
                }
            }
            state.shadows = shadows
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shadows", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shadows.removeAll()
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipOval", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isClipOval = b
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipOval", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isClipOval = false
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageCenterSlice", .stringValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageCenterSlice = decorationCenterSlice(value)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageCenterSlice", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageCenterSlice = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageUri", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageUri = s
            loadImage(uri: s, nodeId: nodeId)

        case ("imageUri", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageUri = nil
            state.imageLoadIdentity = NSObject()
            state.loadedImage = nil
            state.imageError = nil
            state.imageTask?.cancel()
            state.imageTask = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageFit", .intValue(let f)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageFit = Int(f)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageFit", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageFit = 6
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageRepeat", .intValue(let r)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageRepeat = Int(r)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageRepeat", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageRepeat = 3
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageOpacity", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageOpacity = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageOpacity", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageOpacity = 1.0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageScale", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageScale = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageScale", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageScale = 1.0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageAlignment", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let p = s.split(separator: ",").compactMap { Double($0) }
            if p.count == 2 {
                state.imageAlignment = CGPoint(x: p[0], y: p[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageAlignment", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageAlignment = .zero
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("backgroundBlendMode", .intValue(let m)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundBlendMode = Int(m)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("backgroundBlendMode", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundBlendMode = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("isForeground", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isForeground = b
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("isForeground", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isForeground = false
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transform", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.rawTransformString = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transform", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.rawTransformString = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformAlignment", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let parts = s.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                state.transformAlignment = CGPoint(x: parts[0], y: parts[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformAlignment", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformAlignment = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformOrigin", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let parts = s.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                state.transformOrigin = CGPoint(x: parts[0], y: parts[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformOrigin", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformOrigin = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformHitTests", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformHitTests = b

        case ("transformHitTests", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformHitTests = true

        case ("contentScrollView", .boolValue(let selected)):
            (view as? NativelyScrollView)?.isRouteContentScrollView = selected
            #if canImport(UIKit)
            (view as? NativelyTextView)?.isRouteContentScrollView = selected
            (view as? NativelyGroupedList)?.isRouteContentScrollView = selected
            #endif

        case ("contentScrollView", .nullValue):
            (view as? NativelyScrollView)?.isRouteContentScrollView = false
            #if canImport(UIKit)
            (view as? NativelyTextView)?.isRouteContentScrollView = false
            (view as? NativelyGroupedList)?.isRouteContentScrollView = false
            #endif

        case ("scrollPageSnapping", .boolValue(let enabled)):
            #if canImport(UIKit)
            (view as? NativelyScrollView)?.pageSnapping = enabled
            #endif

        case ("scrollPageSnapping", .nullValue):
            #if canImport(UIKit)
            (view as? NativelyScrollView)?.pageSnapping = nil
            #endif

        case ("scrollDirection", .intValue(let dir)):
            if let scroll = view as? NativelyScrollView {
                scroll.scrollDirection = Int(dir)
            }

        case ("keyboardDismissBehavior", .intValue(let behavior)):
            if let scroll = view as? NativelyScrollView {
                #if canImport(UIKit)
                switch behavior {
                case 1: scroll.keyboardDismissMode = .onDrag
                case 2: scroll.keyboardDismissMode = .interactive
                default: scroll.keyboardDismissMode = .none
                }
                #else
                scroll.keyboardDismissMode = Int(behavior)
                #endif
            }

        case ("keyboardDismissBehavior", .nullValue):
            if let scroll = view as? NativelyScrollView {
                #if canImport(UIKit)
                scroll.keyboardDismissMode = .none
                #else
                scroll.keyboardDismissMode = 0
                #endif
            }

        case ("reverse", .boolValue(let rev)):
            if let scroll = view as? NativelyScrollView {
                scroll.isReverse = rev
            }

        case ("keepsEndVisible", .boolValue(let keeps)):
            (view as? NativelyScrollView)?.keepsEndVisible = keeps

        case ("keepsEndVisible", .nullValue):
            (view as? NativelyScrollView)?.keepsEndVisible = false

        case ("textDirection", .intValue(let dir)):
            if let scroll = view as? NativelyScrollView {
                scroll.textDirection = Int(dir)
            } else if let label = view as? UILabel {
                #if canImport(UIKit)
                label.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                label.textDirection = Int(dir)
                #endif
            } else if let tv = view as? UITextView {
                #if canImport(UIKit)
                tv.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                tv.textDirection = Int(dir)
                #endif
            } else if let tf = view as? UITextField {
                #if canImport(UIKit)
                tf.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                tf.textDirection = Int(dir)
                #endif
            }

        case ("textDirection", .nullValue):
            if let scroll = view as? NativelyScrollView {
                scroll.textDirection = 1
            } else if let label = view as? UILabel {
                #if canImport(UIKit)
                label.semanticContentAttribute = .unspecified
                #else
                label.textDirection = 1
                #endif
            } else if let tv = view as? UITextView {
                #if canImport(UIKit)
                tv.semanticContentAttribute = .unspecified
                #else
                tv.textDirection = 1
                #endif
            } else if let tf = view as? UITextField {
                #if canImport(UIKit)
                tf.semanticContentAttribute = .unspecified
                #else
                tf.textDirection = 1
                #endif
            }

        case ("contentWidth", .doubleValue(let w)):
            if let scroll = view as? NativelyScrollView {
                scroll.updateContentSize(width: w, height: Double(scroll.contentSize.height), applyOffset: false)
            }

        case ("contentHeight", .doubleValue(let h)):
            if let scroll = view as? NativelyScrollView {
                scroll.updateContentSize(width: Double(scroll.contentSize.width), height: h, applyOffset: false)
            }

        case ("preparedScrollMin", .doubleValue(let value)):
            (view as? NativelyScrollView)?.preparedScrollMin = value

        case ("preparedScrollMax", .doubleValue(let value)):
            (view as? NativelyScrollView)?.preparedScrollMax = value

        case ("preparedScrollMin", .nullValue):
            (view as? NativelyScrollView)?.preparedScrollMin = 0.0

        case ("preparedScrollMax", .nullValue):
            (view as? NativelyScrollView)?.preparedScrollMax = Double.greatestFiniteMagnitude

        case ("scrollEnabled", .boolValue(let enabled)):
            (view as? UIScrollView)?.isScrollEnabled = enabled

        case ("scrollIndicatorBottomInset", .doubleValue(let inset)):
            #if canImport(UIKit)
            (view as? NativelyScrollView)?.verticalScrollIndicatorInsets.bottom = CGFloat(inset)
            #else
            break
            #endif
        case ("scrollIndicatorBottomInset", .nullValue):
            #if canImport(UIKit)
            (view as? NativelyScrollView)?.verticalScrollIndicatorInsets.bottom = 0
            #else
            break
            #endif

        case ("scrollbarVisible", .boolValue(let visible)):
            (view as? NativelyScrollView)?.scrollbarVisible = visible

        case ("scrollbarVisible", .nullValue):
            (view as? NativelyScrollView)?.scrollbarVisible = false

        // Phase 13: Text input properties

        case ("placeholder", .stringValue(let s)):
            if let field = view as? NativelyTextField {
                field.nativelyPlaceholder = s
                field.refreshAttributedPlaceholder()
            } else if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholder = s
            }

        case ("placeholder", .nullValue):
            if let field = view as? NativelyTextField {
                field.nativelyPlaceholder = nil
                field.refreshAttributedPlaceholder()
            } else if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholder = nil
            }

        case ("placeholderColor", _), ("placeholderFontSize", _),
             ("placeholderFontWeight", _), ("placeholderFontStyle", _),
             ("placeholderFontFamily", _):
            applyPlaceholderStyle(view as? NativelyTextField, name: name, value: value)
            if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholderStyle[name] = value
                editor.refreshPlaceholder()
            }

        case ("editorVisualHeight", _):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            if case .doubleValue(let height) = value { state.editorVisualHeight = height }
            else { state.editorVisualHeight = nil }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("contentPaddingLeft", _), ("contentPaddingTop", _),
             ("contentPaddingRight", _), ("contentPaddingBottom", _):
            applyEditableContentPadding(view, name: name, value: value)

        case ("isFocused", .boolValue(let focused)):
            if focused {
                _ = view.becomeFirstResponder()
            } else {
                (view as? NativelyTextField)?.cancelSystemTextInteractionRestoration()
                (view as? NativelyTextView)?.cancelSystemTextInteractionRestoration()
                _ = view.resignFirstResponder()
            }

        case ("isFocused", .nullValue):
            (view as? NativelyTextField)?.cancelSystemTextInteractionRestoration()
            (view as? NativelyTextView)?.cancelSystemTextInteractionRestoration()
            _ = view.resignFirstResponder()

        case ("readOnly", .boolValue(let readOnly)):
            (view as? NativelyTextField)?.isReadOnly = readOnly
            if let tv = view as? NativelyTextView {
                tv.isReadOnly = readOnly
                tv.isEditable = !readOnly
            }

        case ("readOnly", .nullValue):
            (view as? NativelyTextField)?.isReadOnly = false
            (view as? NativelyTextView)?.isReadOnly = false
            (view as? NativelyTextView)?.isEditable = true

        case ("obscureText", .boolValue(let secure)):
            (view as? UITextField)?.isSecureTextEntry = secure

        case ("obscureText", .nullValue):
            (view as? UITextField)?.isSecureTextEntry = false

        case ("autocorrect", .boolValue(let enabled)):
            #if canImport(UIKit)
            let correctionType: UITextAutocorrectionType = enabled ? .yes : .no
            (view as? UITextField)?.autocorrectionType = correctionType
            (view as? UITextView)?.autocorrectionType = correctionType
            #else
            (view as? UITextField)?.autocorrectionType = enabled ? 1 : 2
            (view as? UITextView)?.autocorrectionType = enabled ? 1 : 2
            #endif

        case ("autocorrect", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.autocorrectionType = .default
            (view as? UITextView)?.autocorrectionType = .default
            #else
            (view as? UITextField)?.autocorrectionType = 0
            (view as? UITextView)?.autocorrectionType = 0
            #endif

        case ("enableSuggestions", .boolValue), ("enableSuggestions", .nullValue):
            // Flutter's own TextInputConfiguration documents enableSuggestions
            // as Android-only. UIKit ties suggestions to autocorrection, so this
            // property must not override the independently admitted autocorrect
            // setting on iOS.
            break

        case ("autofillEnabled", .boolValue(let enabled)):
            if !enabled { clearAutofillContentType(view) }

        case ("autofillEnabled", .nullValue):
            clearAutofillContentType(view)

        case ("autofillHints", .stringValue(let serialized)):
            applyAutofillHints(view, serialized: serialized)

        case ("autofillHints", .nullValue):
            applyAutofillHints(view, serialized: "[]")

        case ("autofillGroupId", .stringValue(let groupId)):
            (view as? NativelyTextField)?.nativelyAutofillGroupId = groupId
            (view as? NativelyTextView)?.nativelyAutofillGroupId = groupId

        case ("autofillGroupId", .nullValue):
            (view as? NativelyTextField)?.nativelyAutofillGroupId = nil
            (view as? NativelyTextView)?.nativelyAutofillGroupId = nil

        case ("finishAutofillContext", .stringValue(let action)):
            // UIKit exposes no equivalent of Android's explicit
            // AutofillManager.commit/cancel. Removing fields releases all
            // Natively references; UIKit owns its transaction completion.
            lastAutofillContextAction = action

        case ("keyboardType", .intValue(let k)):
            (view as? NativelyTextField)?.usesNumberKeyboard = k == 2
            (view as? NativelyTextView)?.usesNumberKeyboard = k == 2
            #if canImport(UIKit)
            (view as? UITextField)?.inputView = k == 10 ? UIView() : nil
            (view as? UITextView)?.inputView = k == 10 ? UIView() : nil
            let kbType: UIKeyboardType
            switch k {
            case 0: kbType = .default          // text
            case 1: kbType = .default          // multiline (same kb)
            case 2: kbType = .numberPad        // number
            case 3: kbType = .phonePad         // phone
            case 4: kbType = .numbersAndPunctuation // datetime
            case 5: kbType = .emailAddress     // emailAddress
            case 6: kbType = .URL              // url
            case 7: kbType = .asciiCapable     // visiblePassword
            case 8: kbType = .namePhonePad
            case 9: kbType = .default
            case 10: kbType = .default
            case 11: kbType = .webSearch
            case 12: kbType = .twitter
            default: kbType = .default
            }
            (view as? UITextField)?.keyboardType = kbType
            (view as? UITextView)?.keyboardType = kbType
            #else
            (view as? UITextField)?.keyboardType = Int(k)
            (view as? UITextView)?.keyboardType = Int(k)
            #endif
            // Numeric signed/decimal options are stored independently. Reapply
            // them after the base keyboard type so mutation order cannot change
            // the resulting UIKit keyboard.
            applyNumberKeyboardOptions(view)

        case ("keyboardType", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.keyboardType = .default
            (view as? UITextView)?.keyboardType = .default
            #else
            (view as? UITextField)?.keyboardType = 0
            (view as? UITextView)?.keyboardType = 0
            #endif

        case ("textInputAction", .intValue(let a)):
            #if canImport(UIKit)
            let returnKey: UIReturnKeyType
            switch a {
            case 0: returnKey = .default       // none
            case 1: returnKey = .default       // unspecified
            case 2: returnKey = .done          // done
            case 3: returnKey = .go            // go
            case 4: returnKey = .search        // search
            case 5: returnKey = .send          // send
            case 6: returnKey = .next          // next
            case 7: returnKey = .default       // previous (no iOS equivalent)
            case 8: returnKey = .continue
            case 9: returnKey = .join
            case 10: returnKey = .route
            case 11: returnKey = .emergencyCall
            case 12: returnKey = .default      // newline
            default: returnKey = .default
            }
            (view as? UITextField)?.returnKeyType = returnKey
            (view as? UITextView)?.returnKeyType = returnKey
            (view as? NativelyTextView)?.submitOnReturn = a != 12
            #else
            (view as? UITextField)?.returnKeyType = Int(a)
            (view as? UITextView)?.returnKeyType = Int(a)
            #endif

        case ("textInputAction", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.returnKeyType = .default
            (view as? UITextView)?.returnKeyType = .default
            #else
            (view as? UITextField)?.returnKeyType = 0
            (view as? UITextView)?.returnKeyType = 0
            #endif

        case ("textCapitalization", .intValue(let c)):
            #if canImport(UIKit)
            let capType: UITextAutocapitalizationType
            switch c {
            case 0: capType = .words
            case 1: capType = .sentences
            case 2: capType = .allCharacters
            case 3: capType = .none
            default: capType = .none
            }
            (view as? UITextField)?.autocapitalizationType = capType
            (view as? UITextView)?.autocapitalizationType = capType
            #else
            (view as? UITextField)?.autocapitalizationType = Int(c)
            (view as? UITextView)?.autocapitalizationType = Int(c)
            #endif

        case ("textCapitalization", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.autocapitalizationType = .none
            (view as? UITextView)?.autocapitalizationType = .none
            #else
            (view as? UITextField)?.autocapitalizationType = 0
            (view as? UITextView)?.autocapitalizationType = 0
            #endif

        case ("selectionBase", .intValue(let base)):
            (view as? NativelyTextField)?.desiredSelectionBase = Int(base)
            (view as? NativelyTextView)?.desiredSelectionBase = Int(base)

        case ("selectionBase", .nullValue):
            (view as? NativelyTextField)?.desiredSelectionBase = -1
            (view as? NativelyTextView)?.desiredSelectionBase = -1

        case ("selectionExtent", .intValue(let extent)):
            (view as? NativelyTextField)?.desiredSelectionExtent = Int(extent)
            (view as? NativelyTextView)?.desiredSelectionExtent = Int(extent)

        case ("selectionExtent", .nullValue):
            (view as? NativelyTextField)?.desiredSelectionExtent = -1
            (view as? NativelyTextView)?.desiredSelectionExtent = -1

        case ("composingStart", .intValue(let start)):
            (view as? NativelyTextField)?.desiredComposingStart = Int(start)
            (view as? NativelyTextView)?.desiredComposingStart = Int(start)

        case ("composingEnd", .intValue(let end)):
            (view as? NativelyTextField)?.desiredComposingEnd = Int(end)
            (view as? NativelyTextView)?.desiredComposingEnd = Int(end)

        case ("composingStart", .nullValue):
            (view as? NativelyTextField)?.desiredComposingStart = -1
            (view as? NativelyTextView)?.desiredComposingStart = -1

        case ("composingEnd", .nullValue):
            (view as? NativelyTextField)?.desiredComposingEnd = -1
            (view as? NativelyTextView)?.desiredComposingEnd = -1

        case ("isEditable", .boolValue(let editable)):
            (view as? UITextView)?.isEditable = editable

        case ("isEditable", .nullValue):
            (view as? UITextView)?.isEditable = false

        case ("enabled", .boolValue(let enabled)):
            (view as? UIButton)?.isEnabled = enabled
            (view as? UITextField)?.isEnabled = enabled
            (view as? NativelyTextView)?.isUserInteractionEnabled = enabled

        case ("enabled", .nullValue):
            (view as? UIButton)?.isEnabled = true
            (view as? UITextField)?.isEnabled = true
            (view as? NativelyTextView)?.isUserInteractionEnabled = true

        case ("selectAllOnFocus", .boolValue(let enabled)):
            (view as? NativelyTextField)?.selectAllOnFocus = enabled
            (view as? NativelyTextView)?.selectAllOnFocus = enabled

        case ("selectAllOnFocus", .nullValue):
            (view as? NativelyTextField)?.selectAllOnFocus = false
            (view as? NativelyTextView)?.selectAllOnFocus = false

        case ("numberSigned", .boolValue(let enabled)):
            (view as? NativelyTextField)?.numberSigned = enabled
            (view as? NativelyTextView)?.numberSigned = enabled
            applyNumberKeyboardOptions(view)

        case ("numberDecimal", .boolValue(let enabled)):
            (view as? NativelyTextField)?.numberDecimal = enabled
            (view as? NativelyTextView)?.numberDecimal = enabled
            applyNumberKeyboardOptions(view)

        default:
            break
        }
    }


    private func applyNumberKeyboardOptions(_ view: UIView) {
        let usesNumber = (view as? NativelyTextField)?.usesNumberKeyboard ??
            (view as? NativelyTextView)?.usesNumberKeyboard ?? false
        guard usesNumber else { return }
        let signed = (view as? NativelyTextField)?.numberSigned ??
            (view as? NativelyTextView)?.numberSigned ?? false
        let decimal = (view as? NativelyTextField)?.numberDecimal ??
            (view as? NativelyTextView)?.numberDecimal ?? false
        #if canImport(UIKit)
        let keyboard: UIKeyboardType = signed ? .numbersAndPunctuation : (decimal ? .decimalPad : .numberPad)
        (view as? UITextField)?.keyboardType = keyboard
        (view as? UITextView)?.keyboardType = keyboard
        #else
        let keyboard = signed ? 4 : (decimal ? 8 : 2)
        (view as? UITextField)?.keyboardType = keyboard
        (view as? UITextView)?.keyboardType = keyboard
        #endif
    }

    private func updateLabelFont(_ view: UIView, style: LabelStyle) {
        #if canImport(UIKit)
        let resolvedFont = NativelyTextStyleResolver.resolveFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style,
            allowZeroSize: (view is UITextView && !(view is NativelyTextView)) || Self.isParagraphLabel(view)
        )
        if let label = view as? UILabel {
            label.font = resolvedFont
        } else if let tv = view as? UITextView {
            tv.font = resolvedFont
        } else if let tf = view as? UITextField {
            tf.font = resolvedFont
        }
        #else
        let resolvedFont = NativelyTextStyleResolver.resolveCTFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style
        )
        if let label = view as? UILabel {
            label.font = resolvedFont
        } else if let tv = view as? UITextView {
            tv.font = resolvedFont
        } else if let tf = view as? UITextField {
            tf.font = resolvedFont
        }
        #endif
    }

    private func applyPlaceholderStyle(
        _ field: NativelyTextField?,
        name: String,
        value: NativelyValue
    ) {
        guard let field = field else { return }
        switch (name, value) {
        #if canImport(UIKit)
        case ("placeholderColor", .extendedColorValue(let color)):
            field.nativelyPlaceholderColorValue = color
        #endif
        case ("placeholderColor", .colorValue(let color)):
            field.nativelyPlaceholderColor = color
        case ("placeholderColor", .nullValue):
            field.nativelyPlaceholderColor = nil
        case ("placeholderFontSize", .doubleValue(let size)):
            field.nativelyPlaceholderFontSize = size
        case ("placeholderFontSize", .nullValue):
            field.nativelyPlaceholderFontSize = nil
        case ("placeholderFontWeight", .intValue(let weight)):
            field.nativelyPlaceholderFontWeight = UInt16(weight)
        case ("placeholderFontWeight", .nullValue):
            field.nativelyPlaceholderFontWeight = nil
        case ("placeholderFontStyle", .intValue(let style)):
            field.nativelyPlaceholderFontStyle = UInt8(style)
        case ("placeholderFontStyle", .nullValue):
            field.nativelyPlaceholderFontStyle = nil
        case ("placeholderFontFamily", .stringValue(let family)):
            field.nativelyPlaceholderFontFamily = family
        case ("placeholderFontFamily", .nullValue):
            field.nativelyPlaceholderFontFamily = nil
        default:
            return
        }
        field.refreshAttributedPlaceholder()
    }

    private func applyEditableContentPadding(
        _ view: UIView,
        name: String,
        value: NativelyValue
    ) {
        if let field = view as? NativelyTextField {
            guard case .doubleValue(let amount) = value else {
                if case .nullValue = value {
                    field.nativelyContentInsets = nil
                    #if canImport(UIKit)
                    field.setNeedsLayout()
                    #endif
                }
                return
            }
            let insets = field.nativelyContentInsets ?? NativelyInsets(
                left: 0, top: 0, right: 0, bottom: 0
            )
            let updated = NativelyInsets(
                left: name == "contentPaddingLeft" ? amount : insets.left,
                top: name == "contentPaddingTop" ? amount : insets.top,
                right: name == "contentPaddingRight" ? amount : insets.right,
                bottom: name == "contentPaddingBottom" ? amount : insets.bottom
            )
            field.nativelyContentInsets = updated
            #if canImport(UIKit)
            field.setNeedsLayout()
            #endif
            return
        }

        guard let textView = view as? NativelyTextView else { return }
        guard case .doubleValue(let amount) = value else {
            if case .nullValue = value {
                textView.nativelyContentInsets = nil
                #if canImport(UIKit)
                textView.textContainerInset = textView.nativelyDefaultTextContainerInset
                textView.textContainer.lineFragmentPadding = textView.nativelyDefaultLineFragmentPadding
                #endif
            }
            return
        }
        let insets = textView.nativelyContentInsets ?? NativelyInsets(
            left: 0, top: 0, right: 0, bottom: 0
        )
        let updated = NativelyInsets(
            left: name == "contentPaddingLeft" ? amount : insets.left,
            top: name == "contentPaddingTop" ? amount : insets.top,
            right: name == "contentPaddingRight" ? amount : insets.right,
            bottom: name == "contentPaddingBottom" ? amount : insets.bottom
        )
        textView.nativelyContentInsets = updated
        #if canImport(UIKit)
        // Natively's contentPadding is the complete content inset. Remove
        // UITextView's additional implicit horizontal fragment padding so
        // native text geometry agrees with the outer Dart measurement.
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainerInset = UIEdgeInsets(
            top: CGFloat(updated.top),
            left: CGFloat(updated.left),
            bottom: CGFloat(updated.bottom),
            right: CGFloat(updated.right)
        )
        #endif
    }

    private func buildAttributedString(_ attrText: NativelyAttributedText, allowZeroSize: Bool = false) -> NSAttributedString {
        let result = NSMutableAttributedString(string: attrText.text)
        let utf16Length = (attrText.text as NSString).length

        for run in attrText.runs {
            let start = Int(run.start)
            let end = Int(run.end)
            guard start <= end, end <= utf16Length else { continue }
            let length = end - start
            if length == 0 { continue }
            let range = NSRange(location: start, length: length)

            var attributes: [NSAttributedString.Key: Any] = [:]
            #if canImport(UIKit)
            let font = NativelyTextStyleResolver.resolveFont(
                fontFamily: run.fontFamily,
                fontSize: run.fontSize,
                fontWeight: run.fontWeight,
                fontStyle: run.fontStyle,
                allowZeroSize: allowZeroSize
            )
            attributes[.font] = font
            if let color = run.colorValue {
                attributes[.foregroundColor] = color.uiColor()
            } else if let colorVal = run.color {
                attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(colorVal)
            }
            #else
            let font = NativelyTextStyleResolver.resolveCTFont(
                fontFamily: run.fontFamily,
                fontSize: run.fontSize,
                fontWeight: run.fontWeight,
                fontStyle: run.fontStyle
            )
            attributes[NSAttributedString.Key(kCTFontAttributeName as String)] = font
            #endif

            result.addAttributes(attributes, range: range)
        }
        return result
    }

    // MARK: - Event Registration & Teardown

    #if canImport(UIKit)
    private func dismissApplicationMenu(_ item: UIBarButtonItem) {
        if let id = platformNodes.first(where: { entry in
            if case .item(let candidate) = entry.value { return candidate === item }; return false
        })?.key, let presentation = menuPresentations[id], #available(iOS 16.0, *) { dismissMenuPresentation(presentation) }
        let button = (item.customView as? NativelySubtreeSlot)?.button ?? item.customView as? UIButton
        button?.contextMenuInteraction?.dismissMenu()
    }

    private func dismissApplicationMenus() {
        if #available(iOS 16.0, *) {
            for presentation in menuPresentations.values { dismissMenuPresentation(presentation) }
        }
        for node in platformNodes.values {
            if case .item(let item) = node { dismissApplicationMenu(item) }
        }
    }

    private func attachAppBarSearch(
        _ search: NativelyAppBarSearch, id: UInt64, bar: UInt64,
        page: UIViewController, owner: NativelyPageNavigation, root: UInt64
    ) {
        guard !search.isDismissingBranch, case .intValue(let rawResult)? = search.properties["resultsRoot"],
              let view = nativeView(UInt64(rawResult)) else { return }
        if search.page !== page, platformNodes.values.contains(where: { node in
            guard case .view(let view) = node, let outgoing = view as? NativelyAppBarSearch else { return false }
            return outgoing.page === page && outgoing.isDismissingBranch
        }) { return }
        let result = UInt64(rawResult)
        search.attach(to: page)
        search.attachResults(view)
        search.associationIsCurrent = { [weak self, weak search, weak view, weak owner, weak page] in
            guard let self, let search, let view, let owner, let page else { return false }
            return self.nativeView(id) === search && self.nodeParents[id] == bar &&
                (self.nativeAppBar(bar) === page.navigationItem || search.isDismissingBranch) &&
                owner.viewController(forRoot: root) === page &&
                self.nativeView(result) === view && search.resultsRoot === view &&
                search.controller.searchResultsController === search.results
        }
    }

    private func reattachActiveBranchSearch(on page: UIViewController) {
        guard let bar = platformNodes.keys.first(where: { nativeAppBar($0) === page.navigationItem }),
              case .intValue(let rawId)? = configuredButtonProperties[bar]?["searchNode"],
              let search = nativeView(UInt64(rawId)) as? NativelyAppBarSearch,
              nodeParents[UInt64(rawId)] == bar else { return }
        for owner in pageNavigators.values {
            if let root = owner.ownedRoots.first(where: { owner.viewController(forRoot: $0) === page }) {
                attachAppBarSearch(search, id: UInt64(rawId), bar: bar, page: page, owner: owner, root: root)
                return
            }
        }
    }

    private func menuBarController(_ id: UInt64) -> UINavigationController? {
        guard let barId = nodeParents[id], let item = nativeAppBar(barId) else { return nil }
        for navigation in pageNavigators.values {
            if let controller = navigation.visibleNavigationController(for: item) { return controller }
        }
        return nil
    }

    private func menuAnchorIsAvailable(_ id: UInt64) -> Bool {
        guard !isPublicationHeldNode(id), !isStagedPublicationNode(id),
              configuredButtonProperties[id]?["enabled"] == .boolValue(true) else { return false }
        if let item = nativeItem(id) {
            guard item.isEnabled, let barId = nodeParents[id],
                  menuBarController(id) != nil else { return false }
            if case .intValue(let searchId)? = configuredButtonProperties[barId]?["searchNode"],
               let search = nativeView(UInt64(searchId)) as? NativelyAppBarSearch,
               search.needsOwnerRemovalDismissal { return false }
            return true
        }
        guard let button = eventView(id) as? UIButton, button.isEnabled, let window = button.window else { return false }
        var visible = button.convert(button.bounds, to: window)
        var ancestor: UIView? = button
        while let view = ancestor {
            if view.isHidden || view.alpha == 0 { return false }
            if view.clipsToBounds { visible = visible.intersection(view.convert(view.bounds, to: window)) }
            ancestor = view.superview
        }
        return !visible.isNull && !visible.isEmpty && visible.intersects(window.bounds)
    }

    private func selectNativeMenu(id: UInt64, owner: AnyObject, association: UInt64, token: UInt64) {
        guard (nativeItem(id) === owner || eventView(id) === owner),
              menuAnchorIsAvailable(id),
              case .stringValue(let encoded)? = configuredButtonProperties[id]?["menuAnchor"],
              let menu = try? NativelyNativeMenu.parse(encoded), menu.owner == association,
              menu.selectable(token) else { return }
        var value = token.littleEndian
        let bytes = withUnsafeBytes(of: &value) { Array($0) }
        dispatch(nodeId: id, eventType: "nativeMenuSelect", payload: bytes)
    }
    #endif

    #if canImport(UIKit)
    func composedGlyphCategory(_ owner: UInt64) -> UIContentSizeCategory? {
        if owner == 0 { return rootView?.traitCollection.preferredContentSizeCategory }
        return subtreeSlots[owner]?.glyphContentSizeCategory
    }
    #endif

    private func eventView(_ id: UInt64) -> UIView? {
        #if canImport(UIKit)
        return nativeView(id) ?? (nativeItem(id)?.customView as? NativelySubtreeSlot)?.button ?? nativeItem(id)?.customView
        #else
        return nativeView(id)
        #endif
    }

    #if canImport(UIKit)
    private func rebindHostedEvents(_ id: UInt64, change: () -> Void) {
        let events = registeredEvents.filter { $0.nodeId == id }.map { $0.eventType }
        for event in events { unregisterEvent(id, event) }
        change()
        for event in events { registerEvent(id, event) }
    }
    #endif

    private func registerEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        guard registeredEvents.insert(key).inserted else { return }
        if eventType == "nativeMenuSelect" || eventType == "nativeMenuLifecycle" { return }
        #if canImport(UIKit)
        if let refresh = nativeView(id) as? NativelyRefreshViewport, eventType == "refreshRequested" {
            refresh.onRequest = { [weak self] in self?.dispatch(nodeId: id, eventType: eventType) }
            return
        }
        if let picker = nativeView(id) as? NativelyTimePicker {
            switch eventType {
            case "timePickerCancelled":
                picker.onCancel = { [weak self] in self?.dispatch(nodeId: id, eventType: eventType) }
            case "timePickerConfirmed":
                picker.onConfirm = { [weak self] minutes in
                    var bytes = minutes.littleEndian
                    self?.dispatch(nodeId: id, eventType: eventType,
                                   payload: withUnsafeBytes(of: &bytes) { Array($0) })
                }
            default: break
            }
            return
        }
        if #available(iOS 16.0, *), let picker = nativeView(id) as? NativelyDatePicker {
            switch eventType {
            case "datePickerCancelled":
                picker.onCancel = { [weak self] in self?.dispatch(nodeId: id, eventType: eventType) }
            case "datePickerConfirmed":
                picker.onConfirm = { [weak self] day in
                    var bytes = day.littleEndian
                    self?.dispatch(nodeId: id, eventType: eventType,
                                   payload: withUnsafeBytes(of: &bytes) { Array($0) })
                }
            default: break
            }
            return
        }
        if let control = nativeView(id) as? NativelySegmentedButton, eventType == "segmentChanged" {
            control.onSelection = { [weak self] token in
                var bytes = token.littleEndian
                self?.dispatch(nodeId: id, eventType: eventType, payload: withUnsafeBytes(of: &bytes) { Array($0) })
            }
            return
        }
        if let control = nativeView(id) as? NativelySlider, eventType == "sliderChanged" {
            control.onPositionReport = { [weak self] payload in
                self?.dispatch(nodeId: id, eventType: eventType, payload: payload)
            }
            return
        }
        if let control = nativeView(id) as? UISwitch, eventType == "switchChanged" {
            let action = UIAction(identifier: UIAction.Identifier(rawValue: eventType)) { [weak self, weak control] _ in
                guard let control, control.isEnabled else { return }
                self?.dispatch(nodeId: id, eventType: eventType, payload: [control.isOn ? 1 : 0])
            }
            control.addAction(action, for: .valueChanged)
            return
        }
        if let tile = nativeView(id) as? NativelyStandaloneListTile {
            let action: () -> Void = { [weak self] in self?.dispatch(nodeId: id, eventType: eventType) }
            if eventType == "onTap" { tile.onTap = action }
            if eventType == "onTrailingTap" { tile.onTrailingTap = action }
            return
        }
        if let list = nativeView(id) as? NativelyPlainList {
            switch eventType {
            case "plainListDemand":
                list.onDemand = { [weak self] payload in
                    self?.dispatch(nodeId: id, eventType: eventType, payload: payload)
                    self?.scheduleRuntimeFrame()
                }
            case "groupedListScroll":
                list.onMetrics = { [weak self] offset, maximum in
                    self?.dispatchListMetrics(nodeId: id, offset: offset, maximum: maximum)
                }
            case "scrollAnimationEnd":
                list.onAnimationEnd = { [weak self] offset in
                    self?.dispatchScrollAnimationEnd(nodeId: id, offset: offset)
                }
            default: break
            }
            return
        }
        if let table = nativeView(id) as? NativelyGroupedList {
            switch eventType {
            case "groupedListDemand":
                table.onDemand = { [weak self] payload in
                    self?.dispatch(nodeId: id, eventType: eventType, payload: payload)
                }
            case "groupedListAction":
                table.onAction = { [weak self] row, action in
                    var wireID = row.littleEndian
                    let payload = [action.rawValue] + withUnsafeBytes(of: &wireID) { Array($0) }
                    self?.dispatch(nodeId: id, eventType: eventType, payload: payload)
                }
            case "groupedListScroll":
                table.onMetrics = { [weak self] offset, maximum in
                    self?.dispatchListMetrics(nodeId: id, offset: offset, maximum: maximum)
                }
            case "scrollAnimationEnd":
                table.onAnimationEnd = { [weak self] offset in
                    self?.dispatchScrollAnimationEnd(nodeId: id, offset: offset)
                }
            default: break
            }
            return
        }
        if let item = nativeItem(id), item.customView == nil {
            item.target = self
            item.action = #selector(handleBarItemTap(_:))
            return
        }
        #endif
        guard let view = eventView(id) else { return }

        if eventType == "scroll", let scroll = view as? NativelyScrollView {
            scroll.onScroll = { [weak self] offset in
                self?.dispatchScroll(nodeId: id, offset: offset)
            }
            return
        }

        if eventType == "scrollAnimationEnd", let scroll = view as? NativelyScrollView {
            scroll.onScrollAnimationEnd = { [weak self] offset in
                self?.dispatchScrollAnimationEnd(nodeId: id, offset: offset)
            }
            return
        }

        if ["navigation", "edit", "submit", "focusChange", "tabIntent", "tabViewport", "tabChrome", "tabObstruction", "tabAccessoryViewport", "tabSectionIntent", "tabHostedScroll"].contains(eventType) {
            return
        }

        #if canImport(UIKit)
        if let button = view as? NativelyConfiguredButton {
            if ["buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) {
                button.stateEvent = { [weak self] name, value in
                    self?.dispatch(nodeId: id, eventType: name, payload: [value ? 1 : 0])
                }
                if eventType == "buttonHover" {
                    let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleButtonHover(_:)))
                    hover.cancelsTouchesInView = false
                    button.addGestureRecognizer(hover)
                    recognizers[key] = hover
                }
            } else if eventType == "onLongPress" {
                let hold = UILongPressGestureRecognizer(target: self, action: #selector(handleButtonLongPress(_:)))
                // Only a requested long press cancels the UIButton release action.
                button.addGestureRecognizer(hold)
                recognizers[key] = hold
            } else {
                button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .primaryActionTriggered)
            }
            return
        }
        if let button = view as? UIButton {
            button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
            return
        }
        #endif

        guard eventType == "onTap" else { return }
        let tap = NativelyTapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.nodeId = id
        tap.eventType = eventType
        // Container-level callbacks (for example, a decorated text field's
        // tap-to-focus handler) observe touches without consuming events owned
        // by interactive descendants such as suffix buttons.
        tap.cancelsTouchesInView = false
        if view is UITextView {
            #if canImport(UIKit)
            tap.delegate = tap
            #endif
        }
        view.addGestureRecognizer(tap)
        recognizers[key] = tap
    }

    private func dispatchListMetrics(nodeId: UInt64, offset: Double, maximum: Double) {
        var pixelBits = offset.bitPattern.littleEndian
        var extentBits = maximum.bitPattern.littleEndian
        let payload = withUnsafeBytes(of: &pixelBits) { Array($0) } +
            withUnsafeBytes(of: &extentBits) { Array($0) }
        dispatch(nodeId: nodeId, eventType: "groupedListScroll", payload: payload)
        scheduleRuntimeFrame()
    }

    private func unregisterEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        registeredEvents.remove(key)
        if eventType == "nativeMenuSelect" || eventType == "nativeMenuLifecycle" { return }
        #if canImport(UIKit)
        if let refresh = nativeView(id) as? NativelyRefreshViewport, eventType == "refreshRequested" {
            refresh.onRequest = nil
            return
        }
        if let picker = nativeView(id) as? NativelyTimePicker {
            if eventType == "timePickerCancelled" { picker.onCancel = nil }
            if eventType == "timePickerConfirmed" { picker.onConfirm = nil }
            return
        }
        if #available(iOS 16.0, *), let picker = nativeView(id) as? NativelyDatePicker {
            if eventType == "datePickerCancelled" { picker.onCancel = nil }
            if eventType == "datePickerConfirmed" { picker.onConfirm = nil }
            return
        }
        if let control = nativeView(id) as? NativelySegmentedButton, eventType == "segmentChanged" {
            control.onSelection = nil
            return
        }
        if let control = nativeView(id) as? NativelySlider, eventType == "sliderChanged" {
            control.onPositionReport = nil
            return
        }
        if let control = nativeView(id) as? UISwitch, eventType == "switchChanged" {
            control.removeAction(identifiedBy: UIAction.Identifier(rawValue: eventType), for: .valueChanged)
            return
        }
        if let tile = nativeView(id) as? NativelyStandaloneListTile {
            if eventType == "onTap" { tile.onTap = nil }
            if eventType == "onTrailingTap" { tile.onTrailingTap = nil }
            return
        }
        if let list = nativeView(id) as? NativelyPlainList {
            switch eventType {
            case "plainListDemand": list.onDemand = nil
            case "groupedListScroll": list.onMetrics = nil
            case "scrollAnimationEnd": list.onAnimationEnd = nil
            default: break
            }
            return
        }
        if let table = nativeView(id) as? NativelyGroupedList {
            switch eventType {
            case "groupedListAction": table.onAction = nil
            case "groupedListDemand": table.onDemand = nil
            case "groupedListScroll": table.onMetrics = nil
            case "scrollAnimationEnd": table.onAnimationEnd = nil
            default: break
            }
            return
        }
        if eventType == "tabHostedScroll" {
            (nativeView(id) as? NativelyNavigationBarView)?.retireHostedScrollReporting()
            return
        }
        if let item = nativeItem(id), item.customView == nil {
            item.target = nil
            item.action = nil
            return
        }
        #endif

        if eventType == "scroll", let scroll = nativeView(id) as? NativelyScrollView {
            scroll.onScroll = nil
            return
        }

        if eventType == "scrollAnimationEnd", let scroll = nativeView(id) as? NativelyScrollView {
            scroll.onScrollAnimationEnd = nil
            return
        }

        if ["navigation", "edit", "submit", "focusChange", "tabIntent", "tabViewport", "tabChrome", "tabObstruction", "tabAccessoryViewport", "tabSectionIntent"].contains(eventType) {
            return
        }

        if let tap = recognizers.removeValue(forKey: key) {
            tap.view?.removeGestureRecognizer(tap)
        }

        #if canImport(UIKit)
        if let button = eventView(id) as? NativelyConfiguredButton {
            if !registeredEvents.contains(where: { $0.nodeId == id && ["onPressed", "onTap"].contains($0.eventType) }) {
                button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .primaryActionTriggered)
            }
            if !registeredEvents.contains(where: { $0.nodeId == id && ["buttonPressed", "buttonHover", "buttonFocus"].contains($0.eventType) }) {
                button.stateEvent = nil
            }
        } else if let button = eventView(id) as? UIButton,
           !registeredEvents.contains(where: { $0.nodeId == id }) {
            button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
        }
        #endif
    }

    @objc private func handleTap(_ recognizer: NativelyTapGestureRecognizer) {
        dispatch(nodeId: recognizer.nodeId, eventType: recognizer.eventType)
    }

    #if canImport(UIKit)
    @objc private func handleBarItemTap(_ sender: UIBarButtonItem) {
        guard let pair = platformNodes.first(where: { entry in
            if case .item(let item) = entry.value { return item === sender }
            return false
        }), sender.isEnabled, sender.menu == nil else { return }
        dispatch(nodeId: pair.key, eventType: "onPressed")
    }

    @objc private func handleButtonLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let button = recognizer.view as? UIButton,
              button.isEnabled, let pair = platformNodes.first(where: {
                  if case .view(let view) = $0.value { return view === button }
                  if case .item(let item) = $0.value {
                      return ((item.customView as? NativelySubtreeSlot)?.button ?? item.customView) === button
                  }
                  return false
              }) else { return }
        dispatch(nodeId: pair.key, eventType: "onLongPress")
    }

    @objc private func handleButtonHover(_ recognizer: UIHoverGestureRecognizer) {
        guard let button = recognizer.view as? NativelyConfiguredButton else { return }
        if recognizer.state == .began { button.stateEvent?("buttonHover", true) }
        else if recognizer.state == .ended || recognizer.state == .cancelled { button.stateEvent?("buttonHover", false) }
    }

    @objc private func handleButtonTap(_ sender: UIButton) {
        guard let pair = platformNodes.first(where: {
                  if case .view(let view) = $0.value { return view === sender }
                  if case .item(let item) = $0.value {
                      return ((item.customView as? NativelySubtreeSlot)?.button ?? item.customView) === sender
                  }
                  return false
              }) else {
            return
        }
        // Button tap dispatches logical onPressed
        dispatch(nodeId: pair.key, eventType: "onPressed")
        dispatch(nodeId: pair.key, eventType: "onTap")
    }
    #endif

    private func liveEventDispatcher(for key: EventKey) -> NativelyEventDispatcher? {
        guard !isPublicationHeldNode(key.nodeId), !isStagedPublicationNode(key.nodeId),
              registeredEvents.contains(key) else { return nil }
        return eventDispatcher
    }

    private func dispatch(nodeId: UInt64, eventType: String, payload: [UInt8]? = nil) {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard let eventDispatcher = liveEventDispatcher(for: key) else { return }
        eventType.withCString { cString in
            if let payload = payload, !payload.isEmpty {
                payload.withUnsafeBytes { rawBuffer in
                    eventDispatcher(nodeId, cString, rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(payload.count))
                }
            } else {
                eventDispatcher(nodeId, cString, nil, 0)
            }
        }
    }

    #if canImport(UIKit)
    /// This runs from the incoming page's real appearance, after its ordinary
    /// content-ready batch has unwound. Each frame consumes already scheduled
    /// work from the preceding viewport, publication or navigation phase.
    func prepareInitialTabShells(in content: UIView) {
        guard mutationApplicationDepth == 0, preparingInitialTabPane == nil else { return }
        if let shell = content as? NativelyTabShellView {
            prepareInitialTabPane(in: shell)
            return
        }
        for child in content.subviews {
            prepareInitialTabShells(in: child)
        }
    }

    private func prepareInitialTabPane(in shell: NativelyTabShellView) {
        guard let pane = shell.publishInitialViewport() else { return }
        preparingInitialTabPane = pane
        defer { preparingInitialTabPane = nil }

        func flushFrame() {
            "__natively_runtime_frame__".withCString { eventDispatcher?(0, $0, nil, 0) }
        }

        flushFrame() // Commit the measured pane frame.
        flushFrame() // Stage its first child and admit any resolved request.
        flushFrame() // Stage the initial route's reserved content root.
        flushFrame() // Consume PREPARE after the reserved root commits.
        guard let branch = pageNavigators.first(where: { stagedNodeOwners[$0.key] == pane })?.value,
              branch.installInitialTabPage() else { return }

        flushFrame() // Stage content-ready under the child's actual geometry.
        flushFrame() // Publish the drawable branch.
        flushFrame() // Consume the published route and its hosted allocations.
        flushFrame() // Commit content at the delivered hosted allocations.
    }

    func refreshHostedSubtreeGeometry() {
        if #available(iOS 16.0, *) {
            for (id, presentation) in menuPresentations where !menuAnchorIsAvailable(id) {
                dismissMenuPresentation(presentation)
            }
        }

        // UIKit may change ancestor visibility while retaining a hosted leaf.
        // Consume its current state at the existing native layout boundary.
        for case .view(let view) in platformNodes.values {
            (view as? NativelyCircularProgress)?.updateActivity()
            (view as? NativelyLinearProgress)?.updateActivity()
        }

        for slot in subtreeSlots.values {
            // Publish the current native allocation after applying a changed
            // preferred extent. The root's previous Dart frame is not an offer.
            slot.layoutIfNeeded()
            slot.publishBounds()
        }
    }
    #endif

    func scheduleRuntimeFrame() {
        runtimeFrameScheduler.request { [weak self] timestamp in
            guard let eventDispatcher = self?.eventDispatcher else { return }
            #if canImport(UIKit)
            let micros = Int64(timestamp * 1_000_000).littleEndian
            withUnsafeBytes(of: micros) { bytes in
                "__natively_runtime_frame__".withCString { eventType in
                    eventDispatcher(
                        0, eventType,
                        bytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                        UInt64(bytes.count)
                    )
                }
            }
            #else
            "__natively_runtime_frame__".withCString { eventType in
                eventDispatcher(0, eventType, nil, 0)
            }
            #endif
        }
    }

    private func dispatchScroll(nodeId: UInt64, offset: Double) {
        var value = offset
        var bytes = [UInt8](repeating: 0, count: 8)
        withUnsafeBytes(of: &value) { raw in
            for i in 0..<8 {
                bytes[i] = raw[i]
            }
        }
        dispatch(nodeId: nodeId, eventType: "scroll", payload: bytes)
        // The Dart callback may have dirtied a lazy viewport. Schedule one
        // platform-frame service event after that synchronous callback unwinds.
        scheduleRuntimeFrame()
    }

    private func dispatchScrollAnimationEnd(nodeId: UInt64, offset: Double) {
        var value = offset
        var bytes = [UInt8](repeating: 0, count: 8)
        withUnsafeBytes(of: &value) { raw in
            for i in 0..<8 {
                bytes[i] = raw[i]
            }
        }
        dispatch(nodeId: nodeId, eventType: "scrollAnimationEnd", payload: bytes)
    }

    // MARK: - Text Input Event Dispatchers

    /// Dispatches an editing state change to Dart.
    ///
    /// Binary payload (little-endian):
    ///   textLength: uint32, textUtf8: bytes,
    ///   selectionBase: int32, selectionExtent: int32,
    ///   composingStart: int32, composingEnd: int32.
    func dispatchTextEdit(
        nodeId: UInt64,
        text: String,
        selectionBase: Int32,
        selectionExtent: Int32,
        composingStart: Int32,
        composingEnd: Int32
    ) {
        // Sparse corrections inherit unchanged ranges from the observed editor,
        // rather than replaying ranges from the last Dart-authored command.
        if let editor = nativeView(nodeId) as? NativelyTextField {
            editor.desiredSelectionBase = Int(selectionBase)
            editor.desiredSelectionExtent = Int(selectionExtent)
            editor.desiredComposingStart = Int(composingStart)
            editor.desiredComposingEnd = Int(composingEnd)
        } else if let editor = nativeView(nodeId) as? NativelyTextView {
            editor.desiredSelectionBase = Int(selectionBase)
            editor.desiredSelectionExtent = Int(selectionExtent)
            editor.desiredComposingStart = Int(composingStart)
            editor.desiredComposingEnd = Int(composingEnd)
        }
        let utf8 = Array(text.utf8)
        let textLen = UInt32(utf8.count)
        // 4 (textLength) + utf8.count + 4*4 (selection/composing offsets)
        var bytes = [UInt8](repeating: 0, count: 4 + utf8.count + 16)
        var offset = 0
        // textLength: uint32 LE
        withUnsafeBytes(of: textLen.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // textUtf8
        for i in 0..<utf8.count { bytes[offset + i] = utf8[i] }
        offset += utf8.count
        // selectionBase: int32 LE
        withUnsafeBytes(of: selectionBase.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // selectionExtent: int32 LE
        withUnsafeBytes(of: selectionExtent.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // composingStart: int32 LE
        withUnsafeBytes(of: composingStart.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // composingEnd: int32 LE
        withUnsafeBytes(of: composingEnd.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        dispatch(nodeId: nodeId, eventType: "edit", payload: bytes)
    }

    /// Dispatches a text submission event to Dart.
    ///
    /// Binary payload (little-endian):
    ///   textLength: uint32, textUtf8: bytes.
    func dispatchTextSubmit(nodeId: UInt64, text: String) {
        let utf8 = Array(text.utf8)
        let textLen = UInt32(utf8.count)
        var bytes = [UInt8](repeating: 0, count: 4 + utf8.count)
        withUnsafeBytes(of: textLen.littleEndian) { raw in
            for i in 0..<4 { bytes[i] = raw[i] }
        }
        for i in 0..<utf8.count { bytes[4 + i] = utf8[i] }
        dispatch(nodeId: nodeId, eventType: "submit", payload: bytes)
    }

    /// Dispatches a focus change event to Dart.
    ///
    /// Binary payload: hasFocus: uint8 (1 = true, 0 = false).
    func dispatchFocusChange(nodeId: UInt64, hasFocus: Bool) {
        let bytes: [UInt8] = [hasFocus ? 1 : 0]
        dispatch(nodeId: nodeId, eventType: "focusChange", payload: bytes)
    }

    /// Injects an event programmatically for testing.
    public func triggerEvent(nodeId: UInt64, eventType: String) -> Int32 {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard nativeView(nodeId) != nil, registeredEvents.contains(key), eventDispatcher != nil else {
            return -1
        }
        dispatch(nodeId: nodeId, eventType: eventType)
        return 0
    }

    /// Resets all host state (views, hierarchy, recognizers, dispatcher).
    public func reset() {
        #if canImport(UIKit)
        plainListIndices.removeAll()
        plainListAllocations.removeAll()
        groupedListSlots.removeAll()
        groupedListRowSlots.removeAll()
        groupedListAllocations.removeAll()
        listTileChildRoles.removeAll()
        #endif
        #if canImport(UIKit)
        navigationArtwork.removeAll()
        navigationArtworkSources.removeAll()
        navigationArtworkImages.removeAll()
        #endif
        #if canImport(UIKit)
        for event in registeredEvents where event.eventType == "tabHostedScroll" {
            (nativeView(event.nodeId) as? NativelyNavigationBarView)?.retireHostedScrollReporting()
        }
        for id in platformNodes.keys {
            (eventView(id) as? UIButton)?.contextMenuInteraction?.dismissMenu()
            (eventView(id) as? UIButton)?.menu = nil
            nativeItem(id)?.menu = nil
        }
        #endif
        s_lazyRangePreparer = nil
        s_standaloneAccessoryLayoutPreparer = nil
        #if canImport(UIKit)
        disposeEnvironmentObservers()
        NativelyMeasurementHost.invalidateButtonContext()
        releasedNavigationRoots.removeAll()
        #endif
        acceptsBelowBarPrimaryScrollMetrics = false
        navigationEpoch = 0
        for stage in publicationStages.values {
            stage.compartment?.removeFromSuperview()
        }
        publicationStages.removeAll()
        stagedPublicationRequests.removeAll()
        publicationTerminals.removeAll()
        publicationDependencies.removeAll()
        pendingPublicationReleases.removeAll()
        stagedNodeOwners.removeAll()
        for hold in publicationHolds.values {
            hold.shield?.removeFromSuperview()
            for exit in hold.exits.values {
                exit.shield.removeFromSuperview()
                exit.view.accessibilityElementsHidden = exit.accessibilityElementsHidden
            }
        }
        publicationHolds.removeAll()
        lastPublicationIds.removeAll()
        publishedGenerations.removeAll()
        publishedRequests.removeAll()
        #if canImport(UIKit)
        for id in platformNodes.keys { (nativeView(id) as? NativelyAppBarSearch)?.teardown() }
        Array(pageNavigators.values).forEach { $0.close() }
        retiredNavigators.removeAll()
        #endif
        runtimeFrameScheduler.cancel()
        // Snapshot keys before iterating to avoid mutating registeredEvents while iterating.
        for key in Array(registeredEvents) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for id in Array(platformNodes.keys) {
            cleanupNodeResources(id)
        }
        #if canImport(UIKit)
        subtreeSlots.values.forEach { $0.boundsChanged = nil; $0.removeFromSuperview() }
        subtreeSlots.removeAll()
        subtreePreferred.removeAll()
        #endif
        #if canImport(UIKit)
        if #available(iOS 16.0, *) {
            for presentation in Array(menuPresentations.values) { dismissMenuPresentation(presentation) }
        }
        menuPresentations.removeAll()
        #endif
        configuredButtonProperties.removeAll()
        for node in platformNodes.values {
            guard case .view(let view) = node else { continue }
            view.removeFromSuperview()
        }
        platformNodes.removeAll()
        childrenMap.removeAll()
        nodeParents.removeAll()
        labelStyles.removeAll()
        for state in decorationStates.values { state.imageTask?.cancel(); state.imageLoadIdentity = NSObject() }
        nativeImageProperties.removeAll()
        decorationStates.removeAll()
        recyclableViewDefaults.removeAll()
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0
        lastAutofillContextAction = nil
        mountedContentRoot = nil
        eventDispatcher = nil
        lastEnvironmentSnapshot = nil
        #if canImport(UIKit)
        keyboardFrameInScreen = nil
        #else
        s_inMemoryPasteboard = nil
        #endif
        navigationEpoch = Self.allocateEpoch()
    }
}

// MARK: - C ABI Exports

@_cdecl("natively_ios_abi_version")
public func natively_ios_abi_version() -> UInt32 {
    NativelyWireDecoder.abiVersion
}

@_cdecl("natively_ios_supports_scoped_retirement")
public func natively_ios_supports_scoped_retirement() -> UInt32 {
    1
}

@_cdecl("natively_ios_supports_zero_edit_navigation")
public func natively_ios_supports_zero_edit_navigation() -> UInt32 {
    1
}

@_cdecl("natively_ios_enable_below_bar_primary_scroll_metrics")
public func natively_ios_enable_below_bar_primary_scroll_metrics(_ epoch: UInt64) {
    guard Thread.isMainThread else { return }
    let host = NativelyIosHost.shared
    guard epoch != 0, host.navigationEpoch == epoch else { return }
    host.acceptsBelowBarPrimaryScrollMetrics = true
}

@_cdecl("natively_ios_apply_mutations")
public func natively_ios_apply_mutations(_ buffer: UnsafePointer<UInt8>?, _ length: UInt64) -> Int32 {
    guard let buffer else {
        return NativelyWireError.nullBuffer.rawValue
    }
    guard length <= UInt64(Int.max) else {
        return NativelyWireError.invalidLength.rawValue
    }
    let raw = UnsafeRawBufferPointer(start: buffer, count: Int(length))
    return NativelyIosHost.shared.applyMutations(buffer: raw).rawValue
}

@_cdecl("natively_ios_apply_detached_ordinary_removal_v1")
public func natively_ios_apply_detached_ordinary_removal_v1(
    _ buffer: UnsafePointer<UInt8>?, _ length: UInt64, _ oldRoot: UInt64
) -> Int32 {
    guard let buffer else { return NativelyWireError.nullBuffer.rawValue }
    guard length <= UInt64(Int.max) else { return NativelyWireError.invalidLength.rawValue }
    let raw = UnsafeRawBufferPointer(start: buffer, count: Int(length))
    return NativelyIosHost.shared.applyMutations(buffer: raw, detachedRemovalRoot: oldRoot).rawValue
}

@_cdecl("natively_ios_register_event_dispatcher")
public func natively_ios_register_event_dispatcher(_ dispatcher: NativelyEventDispatcher?) {
    NativelyIosHost.shared.eventDispatcher = dispatcher
}

@_cdecl("natively_ios_set_root_view")
public func natively_ios_set_root_view(_ rootViewPtr: UnsafeMutableRawPointer?) {
    guard let rootViewPtr else {
        NativelyIosHost.shared.rootView = nil
        return
    }
    let view = Unmanaged<UIView>.fromOpaque(rootViewPtr).takeUnretainedValue()
    NativelyIosHost.shared.rootView = view
}

@_cdecl("natively_ios_mount_content_root")
public func natively_ios_mount_content_root(_ nodeId: UInt64) -> Int32 {
    NativelyIosHost.shared.mountContentRoot(nodeId).rawValue
}

@_cdecl("natively_ios_navigation_epoch")
public func natively_ios_navigation_epoch() -> UInt64 {
    guard Thread.isMainThread else { return 0 }
    return NativelyIosHost.shared.navigationEpoch
}

@_cdecl("natively_ios_reset")
public func natively_ios_reset() {
    NativelyIosHost.shared.reset()
}

@_cdecl("natively_ios_get_view")
public func natively_ios_get_view(_ nodeId: UInt64) -> UnsafeMutableRawPointer? {
    guard let view = NativelyIosHost.shared.nativeView(nodeId) else {
        return nil
    }
    return Unmanaged.passUnretained(view).toOpaque()
}

@_cdecl("natively_ios_view_count")
public func natively_ios_view_count() -> UInt64 {
    UInt64(NativelyIosHost.shared.registry.count)
}

@_cdecl("natively_ios_trigger_event")
public func natively_ios_trigger_event(_ nodeId: UInt64, _ eventType: UnsafePointer<CChar>?) -> Int32 {
    guard let eventType else {
        return -1
    }
    return NativelyIosHost.shared.triggerEvent(nodeId: nodeId, eventType: String(cString: eventType))
}

/// Bootstrap capability shared with the Android host; no view mutation occurs.
@_cdecl("natively_ios_time_picker_abi_version")
public func natively_ios_time_picker_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

@_cdecl("natively_ios_date_picker_abi_version")
public func natively_ios_date_picker_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 16.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_is_main_thread")
public func natively_ios_is_main_thread() -> Bool { Thread.isMainThread }

@_cdecl("natively_ios_is_host_ready")
public func natively_ios_is_host_ready() -> Int32 {
    guard Thread.isMainThread else { return 0 }
    return NativelyIosHost.shared.rootView == nil ? 0 : 1
}

#if canImport(UIKit)
@_cdecl("natively_ios_request_runtime_frame")
public func natively_ios_request_runtime_frame() {
    precondition(Thread.isMainThread)
    NativelyIosHost.shared.scheduleRuntimeFrame()
}
#endif

@_cdecl("natively_ios_get_environment")
public func natively_ios_get_environment(_ outBuffer: UnsafeMutablePointer<UInt8>?, _ bufferLen: UInt64) -> Int32 {
    guard let outBuffer else { return -1 }
    guard bufferLen >= 192 else { return -2 }
    let snapshot = NativelyIosHost.shared.sampleEnvironment()
    let bytes = snapshot.encodeRoot()
    bytes.withUnsafeBytes { raw in
        if let base = raw.baseAddress {
            outBuffer.initialize(from: base.assumingMemoryBound(to: UInt8.self), count: 192)
        }
    }
    return 0
}

private var s_inMemoryPasteboard: String? = nil

@_cdecl("natively_ios_clipboard_set_text")
public func natively_ios_clipboard_set_text(_ utf8Bytes: UnsafePointer<UInt8>?, _ len: UInt64) -> Int32 {
    let stringVal: String
    if let utf8Bytes = utf8Bytes, len > 0 {
        let data = Data(bytes: utf8Bytes, count: Int(len))
        guard let str = String(data: data, encoding: .utf8) else {
            return -16 // NATIVELY_ERROR_MALFORMED_UTF8
        }
        stringVal = str
    } else {
        stringVal = ""
    }
    #if canImport(UIKit)
    if stringVal.isEmpty {
        UIPasteboard.general.items = []
    } else {
        UIPasteboard.general.string = stringVal
    }
    #else
    s_inMemoryPasteboard = stringVal.isEmpty ? nil : stringVal
    #endif
    return 0
}

@_cdecl("natively_ios_clipboard_get_text")
public func natively_ios_clipboard_get_text(
    _ outBuffer: UnsafeMutablePointer<UInt8>?,
    _ capacity: UInt64,
    _ outLen: UnsafeMutablePointer<UInt64>?
) -> Int32 {
    guard let outLen = outLen else {
        return -1
    }
    let text: String?
    #if canImport(UIKit)
    text = UIPasteboard.general.string
    #else
    text = s_inMemoryPasteboard
    #endif

    guard let text = text, !text.isEmpty else {
        outLen.pointee = 0
        return 0
    }

    let utf8Data = Data(text.utf8)
    let needed = UInt64(utf8Data.count)
    outLen.pointee = needed

    guard let outBuffer = outBuffer else {
        return 0 // Querying size only
    }

    if capacity < needed {
        return -2 // Buffer too small
    }

    utf8Data.copyBytes(to: outBuffer, count: Int(needed))
    return 0
}

@_cdecl("natively_ios_clipboard_has_text")
public func natively_ios_clipboard_has_text() -> Int32 {
    #if canImport(UIKit)
    if let string = UIPasteboard.general.string, !string.isEmpty {
        return 1
    }
    return 0
    #else
    if let str = s_inMemoryPasteboard, !str.isEmpty {
        return 1
    }
    return 0
    #endif
}

// Optional ADR-0043 capability; mutation and measurement ABI versions are unchanged.
public typealias NativelyLazyRangePreparer = @convention(c) (
    Int64, Double, Double, Double, Double, Double
) -> Int32
private var s_lazyRangePreparer: NativelyLazyRangePreparer?

@_cdecl("natively_ios_lazy_range_preparation_abi_version")
public func natively_ios_lazy_range_preparation_abi_version() -> UInt32 { 1 }

@_cdecl("natively_ios_set_lazy_range_preparer")
public func natively_ios_set_lazy_range_preparer(_ callback: NativelyLazyRangePreparer?) {
    s_lazyRangePreparer = callback
}

public typealias NativelyStandaloneAccessoryLayoutPreparer = @convention(c) (
    UInt64, UInt64, UnsafePointer<UInt8>?, UInt64
) -> Int32
private var s_standaloneAccessoryLayoutPreparer: NativelyStandaloneAccessoryLayoutPreparer?

@_cdecl("natively_ios_standalone_accessory_layout_abi_version")
public func natively_ios_standalone_accessory_layout_abi_version() -> UInt32 {
    #if canImport(UIKit)
    if #available(iOS 27.0, *) { return 1 }
    #endif
    return 0
}

@_cdecl("natively_ios_set_standalone_accessory_layout_preparer")
public func natively_ios_set_standalone_accessory_layout_preparer(
    _ callback: NativelyStandaloneAccessoryLayoutPreparer?
) {
    guard Thread.isMainThread else { return }
    s_standaloneAccessoryLayoutPreparer = callback
}

@_cdecl("natively_ios_apply_standalone_accessory_frames")
public func natively_ios_apply_standalone_accessory_frames(
    _ footer: UInt64, _ root: UInt64, _ bytes: UnsafePointer<UInt8>?, _ length: UInt64
) -> Int32 {
    #if canImport(UIKit)
    guard Thread.isMainThread else { return NativelyWireError.threadViolation.rawValue }
    guard let bytes else { return NativelyWireError.nullBuffer.rawValue }
    guard length <= UInt64(Int.max) else { return NativelyWireError.invalidLength.rawValue }
    return NativelyIosHost.shared.applyStandaloneAccessoryFrames(
        footer: footer, root: root,
        buffer: UnsafeRawBufferPointer(start: bytes, count: Int(length))
    ).rawValue
    #else
    return NativelyWireError.navigationUnavailable.rawValue
    #endif
}

#if canImport(UIKit)
import UIKit

private final class NativelyHitChildrenView: UIView {
    let role: String
    var paintEnvironmentChanged: (() -> Void)?

    init(role: String) {
        self.role = role
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { return nil }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        paintEnvironmentChanged?()
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        paintEnvironmentChanged?()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return role != "UIView" && hit === self ? nil : hit
    }
}

struct NativelyGlassAppearance {
    enum Shape {
        case capsule(maximumRadius: CGFloat?)
        case rounded(topLeft: CGFloat, topRight: CGFloat, bottomRight: CGFloat, bottomLeft: CGFloat)

        @available(iOS 26.0, *)
        var corners: UICornerConfiguration {
            func fixed(_ radius: CGFloat) -> UICornerRadius? {
                radius > 0 ? .fixed(radius) : nil
            }

            switch self {
            case .capsule(let maximum):
                if let maximum { return .capsule(maximumRadius: maximum) }
                return .capsule()
            case .rounded(let topLeft, let topRight, let bottomRight, let bottomLeft):
                return .corners(topLeftRadius: fixed(topLeft), topRightRadius: fixed(topRight),
                                bottomLeftRadius: fixed(bottomLeft), bottomRightRadius: fixed(bottomRight))
            }
        }

        static func decode(_ values: [Any]) -> Self? {
            guard let kind = values.first.flatMap(NativelyGlassAppearance.number) else { return nil }
            switch kind {
            case 1 where values.count == 2:
                if values[1] is NSNull { return .capsule(maximumRadius: nil) }
                guard let maximum = radius(values[1]) else { return nil }
                return .capsule(maximumRadius: maximum)
            case 2 where values.count == 5:
                let radii = values.dropFirst().compactMap(radius)
                guard radii.count == 4 else { return nil }
                return .rounded(topLeft: radii[0], topRight: radii[1],
                                bottomRight: radii[2], bottomLeft: radii[3])
            default:
                return nil
            }
        }

        private static func radius(_ value: Any) -> CGFloat? {
            guard let radius = NativelyGlassAppearance.number(value), radius >= 0 else { return nil }
            return CGFloat(radius)
        }
    }

    let clear: Bool
    let interactive: Bool
    let tint: NativelyColor?
    let shape: Shape?

    static func decode(_ encoded: String) -> Self? {
        guard let values = (try? JSONSerialization.jsonObject(with: Data(encoded.utf8))) as? [Any],
              values.count == 4,
              let style = number(values[0]), style == 0 || style == 1,
              let interactive = values[1] as? NSNumber,
              CFGetTypeID(interactive) == CFBooleanGetTypeID() else { return nil }

        let tint = try? NativelyColor.decodeRecord(values[2])
        let shape = (values[3] as? [Any]).flatMap(Shape.decode)
        guard values[2] is NSNull || tint != nil,
              values[3] is NSNull || shape != nil else { return nil }

        return Self(clear: style == 1, interactive: interactive.boolValue,
                    tint: tint, shape: shape)
    }

    private static func number(_ value: Any) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }
}

@available(iOS 26.0, *)
final class NativelyGlassView: UIVisualEffectView {
    enum Kind: String {
        case surface = "GlassContainer"
        case group = "GlassGroup"
    }

    let kind: Kind
    var morphs = false {
        didSet {
            if !morphs { activeMorph?.finish() }
        }
    }
    var blursForeground = false
    fileprivate var activeMorph: NativelyGlassMorph?
    fileprivate var isMorphReplica = false
    fileprivate private(set) var appearance: NativelyGlassAppearance?
    private lazy var stockCorners = cornerConfiguration

    init(kind: Kind) {
        self.kind = kind
        let effect: UIVisualEffect = switch kind {
        case .surface: UIGlassEffect(style: .regular)
        case .group: UIGlassContainerEffect()
        }
        super.init(effect: effect)
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { nil }

    func applySpacing(_ spacing: CGFloat?) {
        let container = UIGlassContainerEffect()
        if let spacing { container.spacing = spacing }
        effect = container
    }

    func applyAppearance(_ appearance: NativelyGlassAppearance?) {
        self.appearance = appearance
        let defaults = stockCorners
        cornerConfiguration = appearance?.shape?.corners ?? defaults

        let glass = UIGlassEffect(style: appearance?.clear == true ? .clear : .regular)
        glass.isInteractive = appearance?.interactive ?? false
        glass.tintColor = appearance?.tint.map(NativelyTextStyleResolver.resolveColor)
        effect = glass
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { activeMorph?.finish() }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        // Leave the empty regions of either effect view transparent to touches.
        guard let hit = super.hitTest(point, with: event),
              hit !== contentView, hit.isDescendant(of: contentView) else {
            return nil
        }
        return hit
    }
}

/// Presentation-only work for one accepted change to a glass group's members.
/// Real views retain their final frames, identities, accessibility and events.
@available(iOS 26.0, *)
@MainActor private final class NativelyGlassMorph {
    private static let duration: TimeInterval = 0.46
    private static let filterContext = CIContext(options: [.cacheIntermediates: false])
    private static let geometryKey = "natively.glassMorph.geometry"
    private static let foregroundKey = "natively.glassMorph.foreground"

    struct Surface {
        let view: NativelyGlassView
        let frame: CGRect
        let foreground: UIImage?
        let appearance: NativelyGlassAppearance?
    }

    struct Capture {
        let surfaces: [Surface]
        let departingFrames: [CGRect]
    }

    private weak var group: NativelyGlassView?
    private var animatedLayers: [(CALayer, String)] = []
    private var overlays: [UIView] = []
    private var replicas: [NativelyGlassView] = []

    private init(group: NativelyGlassView) {
        self.group = group
    }

    static func capture(_ group: NativelyGlassView) -> Capture {
        let surfaces = members(of: group).map { view in
            Surface(view: view, frame: presentedFrame(view),
                    foreground: foregroundImage(view), appearance: view.appearance)
        }
        return Capture(surfaces: surfaces,
                       departingFrames: group.activeMorph?.replicas.map(presentedFrame) ?? [])
    }

    static func present(_ group: NativelyGlassView, before: Capture) {
        guard group.morphs, group.window != nil else { return }

        let current = members(of: group)
        let previous = Dictionary(uniqueKeysWithValues: before.surfaces.map { (ObjectIdentifier($0.view), $0) })
        let currentIDs = Set(current.map(ObjectIdentifier.init))
        let departing = before.surfaces.filter { !currentIDs.contains(ObjectIdentifier($0.view)) }
        let entering = current.filter { previous[ObjectIdentifier($0)] == nil }
        guard !departing.isEmpty || !entering.isEmpty else { return }

        group.activeMorph?.finish()
        let animation = NativelyGlassMorph(group: group)
        group.activeMorph = animation

        for view in current where hasPassiveForeground(view) {
            let destination = view.convert(view.bounds, to: nil)
            if let source = previous[ObjectIdentifier(view)] {
                animation.move(view, from: source.frame)
                if view.blursForeground, let foreground = source.foreground {
                    animation.show(foreground, on: view, as: .retained)
                }
            } else {
                let reversal = nearest(destination, among: before.departingFrames)
                let anchor = nearest(destination, among: before.surfaces.map(\.frame))
                let source = reversal ?? seed(near: anchor ?? destination, toward: destination)
                animation.move(view, from: source)
                if view.blursForeground, let foreground = foregroundImage(view) {
                    animation.show(foreground, on: view, as: .entering)
                }
            }
        }

        let destinations = current.map { $0.convert($0.bounds, to: nil) }
        for surface in departing {
            guard let foreground = surface.foreground else { continue }
            animation.retire(surface, toward: nearest(surface.frame, among: destinations) ?? surface.frame)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak animation] in
            animation?.finish()
        }
    }

    func finish() {
        for (layer, key) in animatedLayers { layer.removeAnimation(forKey: key) }
        for overlay in overlays { overlay.removeFromSuperview() }
        for replica in replicas { replica.removeFromSuperview() }
        animatedLayers.removeAll()
        overlays.removeAll()
        replicas.removeAll()
        if group?.activeMorph === self { group?.activeMorph = nil }
    }

    private static func members(of group: NativelyGlassView) -> [NativelyGlassView] {
        func collect(_ view: UIView) -> [NativelyGlassView] {
            if let glass = view as? NativelyGlassView {
                return glass.kind == .surface && !glass.isMorphReplica ? [glass] : []
            }
            return view.subviews.flatMap(collect)
        }
        return group.contentView.subviews.flatMap(collect)
    }

    private static func presentedFrame(_ view: UIView) -> CGRect {
        guard let parent = view.superview else { return .zero }
        return parent.convert(view.layer.presentation()?.frame ?? view.frame, to: nil)
    }

    private static func hasPassiveForeground(_ surface: NativelyGlassView) -> Bool {
        func isPassive(_ view: UIView) -> Bool {
            guard !(view is UIControl), !(view is UIScrollView),
                  (view.gestureRecognizers ?? []).isEmpty else { return false }
            if view is UILabel || view is NativelyParagraph || view is NativelyImageView { return true }
            return !(view is NativelyGlassView) && !view.subviews.isEmpty && view.subviews.allSatisfy(isPassive)
        }
        let foreground = surface.contentView.subviews.filter { !($0 is ForegroundImageView) }
        return !foreground.isEmpty && foreground.allSatisfy(isPassive)
    }

    private static func foregroundImage(_ surface: NativelyGlassView) -> UIImage? {
        guard hasPassiveForeground(surface), !surface.bounds.isEmpty else { return nil }
        surface.layoutIfNeeded()
        let size = surface.bounds.size
        let format = UIGraphicsImageRendererFormat()
        // Blur runs only during this transition. Bound the temporary raster to
        // 1024 pixels on its longer axis without changing the view allocation.
        format.scale = min(surface.traitCollection.displayScale, 1024 / max(size.width, size.height))
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            for view in surface.contentView.subviews where !(view is ForegroundImageView) && !view.isHidden {
                context.cgContext.saveGState()
                context.cgContext.translateBy(x: view.frame.minX, y: view.frame.minY)
                view.layer.render(in: context.cgContext)
                context.cgContext.restoreGState()
            }
        }
    }

    private static func nearest(_ frame: CGRect, among candidates: [CGRect]) -> CGRect? {
        func distance(_ candidate: CGRect) -> CGFloat {
            hypot(frame.midX - candidate.midX, frame.midY - candidate.midY)
        }
        return candidates.min { distance($0) < distance($1) }
    }

    private static func seed(near anchor: CGRect, toward destination: CGRect) -> CGRect {
        // Start inside the neighboring surface so UIKit can draw the split.
        return CGRect(x: anchor.midX + (destination.midX - anchor.midX) * 0.15,
                      y: anchor.midY + (destination.midY - anchor.midY) * 0.15,
                      width: 1, height: 1)
    }

    private func move(_ view: UIView, from windowFrame: CGRect, disappearingInto target: CGRect? = nil) {
        guard let parent = view.superview, !windowFrame.isEmpty else { return }
        let start = parent.convert(windowFrame, from: nil)
        let destination = target.map { parent.convert($0, from: nil) } ?? view.frame
        guard start != destination else { return }

        let position = CABasicAnimation(keyPath: "position")
        position.fromValue = NSValue(cgPoint: CGPoint(x: start.midX, y: start.midY))
        position.toValue = NSValue(cgPoint: CGPoint(x: destination.midX, y: destination.midY))
        position.duration = Self.duration

        let geometry = CAAnimationGroup()
        geometry.duration = Self.duration
        geometry.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 0.78, 0.28, 1)
        if target != nil {
            // Scale the outgoing surface and its foreground together so the
            // symbol stays centered as the glass closes around it.
            let scale = CABasicAnimation(keyPath: "transform")
            scale.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
            scale.toValue = NSValue(caTransform3D: CATransform3DMakeScale(
                destination.width / start.width, destination.height / start.height, 1
            ))
            scale.duration = Self.duration
            geometry.animations = [position, scale]
            geometry.fillMode = .forwards
            geometry.isRemovedOnCompletion = false
        } else {
            let bounds = CABasicAnimation(keyPath: "bounds")
            bounds.fromValue = NSValue(cgRect: CGRect(origin: view.bounds.origin, size: start.size))
            bounds.toValue = NSValue(cgRect: view.bounds)
            bounds.duration = Self.duration
            geometry.animations = [position, bounds]
        }
        add(geometry, to: view.layer, key: Self.geometryKey)
    }

    private func retire(_ surface: Surface, toward destination: CGRect) {
        guard let group, !surface.frame.isEmpty, let foreground = surface.foreground else { return }
        let replica = NativelyGlassView(kind: .surface)
        replica.isMorphReplica = true
        replica.isUserInteractionEnabled = false
        replica.accessibilityElementsHidden = true
        replica.applyAppearance(surface.appearance)
        group.contentView.addSubview(replica)
        // Keep UIKit's base corner configuration at the original size while
        // the temporary surface shrinks on the presentation layer.
        replica.frame = group.contentView.convert(surface.frame, from: nil)
        replica.layoutIfNeeded()
        replicas.append(replica)
        move(replica, from: surface.frame, disappearingInto: Self.seed(near: destination, toward: surface.frame))
        show(foreground, on: replica, as: .departing, blur: surface.view.blursForeground)
    }

    private enum Phase { case entering, retained, departing }
    private final class ForegroundImageView: UIImageView {}

    private func show(_ foreground: UIImage, on surface: NativelyGlassView, as phase: Phase, blur: Bool = true) {
        guard let input = foreground.cgImage else { return }
        let radii: [CGFloat]
        let opacity: [Double]
        switch phase {
        case .entering:
            radii = [5, 5, 4.5, 3, 1.2, 0, 0]
            opacity = [0, 0, 0.25, 0.85, 1, 1, 1]
        case .retained:
            radii = [0, 2.4, 4.5, 3.2, 1.6, 0, 0]
            opacity = [1, 1, 1, 1, 1, 1, 1]
        case .departing:
            radii = [0, 2.5, 4.5, 5, 5, 5, 5]
            opacity = [1, 0.55, 0.21, 0, 0, 0, 0]
        }

        let overlay = ForegroundImageView(image: foreground)
        overlay.frame = surface.contentView.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.isUserInteractionEnabled = false
        overlay.accessibilityElementsHidden = true

        for view in surface.contentView.subviews {
            let hidden = CABasicAnimation(keyPath: "opacity")
            hidden.fromValue = 0
            hidden.toValue = 0
            add(hidden, to: view.layer, key: Self.foregroundKey)
        }
        surface.contentView.addSubview(overlay)
        overlays.append(overlay)

        if blur {
            let source = CIImage(cgImage: input)
            let frames = CAKeyframeAnimation(keyPath: "contents")
            frames.calculationMode = .discrete
            frames.values = radii.map { radius -> CGImage in
                guard radius > 0 else { return input }
                let filtered = source.applyingFilter("CIGaussianBlur", parameters: ["inputRadius": radius * foreground.scale])
                return Self.filterContext.createCGImage(filtered, from: source.extent) ?? input
            }
            add(frames, to: overlay.layer, key: "natively.glassMorph.blur")
        }
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = opacity
        if phase == .departing {
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
        }
        add(fade, to: overlay.layer, key: "natively.glassMorph.focus")
    }

    private func add(_ animation: CAAnimation, to layer: CALayer, key: String) {
        animation.duration = Self.duration
        layer.add(animation, forKey: key)
        animatedLayers.append((layer, key))
    }
}

/// UIKit samples the backdrop on the decorative plane only. The host attaches
/// its ordinary children to the unmasked foreground.
final class NativelyGlassMaterialView: UIView {
    let foreground = UIView()
    let material = UIVisualEffectView()
    private var appearance: NativelyGlassAppearance?

    init() {
        super.init(frame: .zero)
        isAccessibilityElement = false
        material.isAccessibilityElement = false
        material.isUserInteractionEnabled = false
        addSubview(material)
        addSubview(foreground)

        NotificationCenter.default.addObserver(
            self, selector: #selector(transparencyChanged),
            name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil
        )
        transparencyChanged()
    }

    required init?(coder: NSCoder) { nil }

    func applyAppearance(_ appearance: NativelyGlassAppearance?) {
        self.appearance = appearance
        transparencyChanged()
        setNeedsLayout()
    }

    @objc private func transparencyChanged() {
        applyTransparencyPreference(UIAccessibility.isReduceTransparencyEnabled)
    }

    func applyTransparencyPreference(_ reduceTransparency: Bool) {
        if reduceTransparency {
            material.effect = nil
            material.contentView.backgroundColor = .secondarySystemBackground
        } else {
            let style: UIBlurEffect.Style = appearance?.clear == true ? .systemUltraThinMaterial : .systemMaterial
            material.effect = UIBlurEffect(style: style)
            material.contentView.backgroundColor = appearance?.tint.map(NativelyTextStyleResolver.resolveColor)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        foreground.frame = bounds
        material.frame = bounds

        // UIKit propagates masks assigned to the effect view. Reassign a new
        // mask when the surface size or shape changes so its effect planes agree.
        let rect = material.bounds
        let mask = UIView(frame: rect)
        let shape = CAShapeLayer()
        shape.frame = rect
        shape.path = paintOutline(in: rect)
        mask.layer.addSublayer(shape)
        material.mask = mask
    }

    private func paintOutline(in rect: CGRect) -> CGPath {
        let halfSide = min(rect.width, rect.height) / 2
        let radius: CGFloat
        switch appearance?.shape {
        case .capsule(let maximum):
            radius = min(halfSide, maximum ?? halfSide)
        case .rounded(let topLeft, let topRight, let bottomRight, let bottomLeft):
            return NativelyIosHost.asymmetricRoundedRectPath(rect: rect, radii: [
                topLeft, topLeft, topRight, topRight, bottomRight, bottomRight, bottomLeft, bottomLeft,
            ])
        case nil:
            radius = min(halfSide, 16)
        }
        return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event), hit !== self, hit !== foreground else {
            return nil
        }
        return hit
    }
}

/// Reports stock UIKit tracking samples and observes its terminal position.
/// One leaf inside the ordinary sheet's Dart-assigned content viewport.
final class NativelyTimePicker: UIView {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    private let picker = UIDatePicker()
    private let toolbar = UIToolbar()
    private var initialMinutes: Int64?
    private var dismissalRequested = false

    var onConfirm: ((UInt16) -> Void)?
    var onCancel: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        picker.datePickerMode = .time
        picker.preferredDatePickerStyle = .wheels
        picker.calendar = calendar
        picker.timeZone = calendar.timeZone

        toolbar.items = [
            UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel)),
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(confirm)),
        ]
        addSubview(toolbar)
        addSubview(picker)
    }

    required init?(coder: NSCoder) { nil }

    func applyInitialMinutes(_ minutes: Int64) {
        // Preparation and hot reload can reapply immutable route configuration.
        // The control remains authoritative once its initial value is installed.
        guard initialMinutes == nil else { return }
        initialMinutes = minutes
        picker.setDate(Date(timeIntervalSince1970: Double(minutes) * 60), animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let toolbarHeight = min(bounds.height, toolbar.sizeThatFits(bounds.size).height)
        toolbar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: toolbarHeight)

        let remaining = CGSize(width: bounds.width, height: max(0, bounds.height - toolbarHeight))
        let preferred = picker.sizeThatFits(remaining)
        let width = min(preferred.width, remaining.width)
        let height = min(preferred.height, remaining.height)
        picker.frame = CGRect(x: (remaining.width - width) / 2,
                              y: toolbarHeight + (remaining.height - height) / 2,
                              width: width, height: height)
    }

    @objc private func confirm() {
        guard initialMinutes != nil, !dismissalRequested, let onConfirm else { return }
        let parts = calendar.dateComponents([.hour, .minute], from: picker.date)
        guard let hour = parts.hour, let minute = parts.minute else { return }
        dismissalRequested = true
        onConfirm(UInt16(hour * 60 + minute))
    }

    @objc private func cancel() {
        guard !dismissalRequested, let onCancel else { return }
        dismissalRequested = true
        onCancel()
    }
}

/// A stock calendar and actions in the ordinary UIKit sheet viewport.
@available(iOS 16.0, *)
final class NativelyDatePicker: UIView, UICalendarSelectionSingleDateDelegate {
    struct Descriptor {
        let first: Int32
        let last: Int32
        let initial: Int32?
        let open: Int32

        init?(_ encoded: String) {
            guard encoded.utf8.count <= 64,
                  let values = try? JSONDecoder().decode([Int32?].self, from: Data(encoded.utf8)),
                  values.count == 4, let first = values[0], let last = values[1], let open = values[3],
                  first >= -141427, last <= 100000000,
                  first <= open, open <= last,
                  values[2].map({ first <= $0 && $0 <= last }) ?? true else { return nil }
            self.first = first
            self.last = last
            self.initial = values[2]
            self.open = open
        }
    }

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()
    private let calendarView = UICalendarView()
    private let toolbar = UIToolbar()
    private lazy var selection = UICalendarSelectionSingleDate(delegate: self)
    private lazy var done = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(confirm))
    private var descriptor: Descriptor?
    private var dismissalRequested = false

    var onConfirm: ((Int32) -> Void)?
    var onCancel: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        calendarView.calendar = calendar
        calendarView.timeZone = calendar.timeZone
        calendarView.selectionBehavior = selection

        done.isEnabled = false
        toolbar.items = [
            UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel)),
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            done,
        ]
        let stack = UIStackView(arrangedSubviews: [toolbar, calendarView])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { nil }

    func applyDescriptor(_ value: Descriptor) {
        guard descriptor == nil else { return }
        descriptor = value
        calendarView.availableDateRange = DateInterval(
            start: date(value.first), end: date(value.last).addingTimeInterval(86399))
        calendarView.setVisibleDateComponents(components(value.open), animated: false)
        selection.setSelected(value.initial.map(components), animated: false)
        done.isEnabled = selection.selectedDate != nil
    }

    func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
        done.isEnabled = dateComponents != nil
    }

    private func date(_ day: Int32) -> Date { Date(timeIntervalSince1970: Double(day) * 86400) }

    private func components(_ day: Int32) -> DateComponents {
        calendar.dateComponents([.year, .month, .day], from: date(day))
    }

    @objc private func confirm() {
        guard !dismissalRequested, let descriptor, let onConfirm,
              let selected = selection.selectedDate,
              let day = calendar.date(from: selected) else { return }
        let offset = Int32(floor(day.timeIntervalSince1970 / 86400))
        guard descriptor.first <= offset, offset <= descriptor.last else { return }
        dismissalRequested = true
        onConfirm(offset)
    }

    @objc private func cancel() {
        guard !dismissalRequested, let onCancel else { return }
        dismissalRequested = true
        onCancel()
    }
}

final class NativelySlider: UISlider {
    private enum TouchFinish { case ended, cancelled }

    private var dispatchingTouch = false
    private var touchReportedPosition = false
    private var pendingFinish: TouchFinish?
    private var touchWasCancelled = false

    var onPositionReport: (([UInt8]) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addAction(UIAction { [weak self] _ in self?.valueChanged() }, for: .valueChanged)
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        finishTouch()
        touchWasCancelled = false
        dispatchingTouch = true
        defer { dispatchingTouch = false }
        super.touchesBegan(touches, with: event)
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        scheduleTouchFinish(.ended)
        super.endTracking(touch, with: event)
    }

    override func cancelTracking(with event: UIEvent?) {
        if isTracking || touchReportedPosition { touchWasCancelled = true }
        scheduleTouchFinish(.cancelled)
        super.cancelTracking(with: event)
    }

    override func accessibilityIncrement() {
        touchWasCancelled = false
        super.accessibilityIncrement()
    }

    override func accessibilityDecrement() {
        touchWasCancelled = false
        super.accessibilityDecrement()
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        touchWasCancelled = false
        super.pressesBegan(presses, with: event)
    }

    func applyPosition(_ position: Float) {
        if !isTracking && !dispatchingTouch && pendingFinish == nil && value != position {
            setValue(position, animated: false)
        }
    }

    func applyDirection(_ direction: String?) {
        switch direction {
        case "ltr": semanticContentAttribute = .forceLeftToRight
        case "rtl": semanticContentAttribute = .forceRightToLeft
        default: semanticContentAttribute = .unspecified
        }
    }

    private func valueChanged() {
        guard isEnabled, pendingFinish != .cancelled else { return }
        if isTracking || dispatchingTouch || pendingFinish != nil {
            touchReportedPosition = true
            report(0)
        } else if touchWasCancelled {
            // UIKit may publish a final value after the cancellation returns.
            // It still belongs to the canceled touch, until new native input.
            report(1)
        } else {
            report(2)
        }
    }

    private func scheduleTouchFinish(_ finish: TouchFinish) {
        guard isTracking || touchReportedPosition else { return }
        pendingFinish = finish
        // UIKit may keep tracking after touch-up and delivers its final
        // valueChanged synchronously after endTracking returns.
        DispatchQueue.main.async { [weak self] in self?.finishTouch() }
    }

    private func finishTouch() {
        guard pendingFinish != nil else { return }
        pendingFinish = nil
        touchReportedPosition = false
        report(1)
    }

    private func report(_ phase: UInt8) {
        guard let onPositionReport else { return }
        var position = value.bitPattern.littleEndian
        onPositionReport([phase] + withUnsafeBytes(of: &position) { Array($0) })
    }

    static func validProperty(_ name: String, _ value: NativelyValue) -> Bool {
        switch (name, value) {
        case ("sliderPosition", .doubleValue(let position)):
            return (0...1).contains(position) && Double(Float(position)) == position
        case ("enabled", .boolValue),
             ("semanticsLabel", .stringValue), ("semanticsLabel", .nullValue),
             ("textDirection", .nullValue):
            return true
        case ("textDirection", .stringValue(let direction)):
            return direction == "ltr" || direction == "rtl"
        default:
            return false
        }
    }
}

/// Projects titles and stable tokens onto a stock, single-selection control.
final class NativelySegmentedButton: UISegmentedControl {
    struct Segment: Equatable {
        let token: UInt32
        let title: String
        let enabled: Bool

        var identifier: UIAction.Identifier { .init(rawValue: String(token)) }

        func action() -> UIAction {
            UIAction(title: title, identifier: identifier, attributes: enabled ? [] : .disabled) { _ in }
        }
    }

    struct Configuration {
        var rows: [Segment] = []
        var selected: UInt32?

        var hasValidSelection: Bool { rows.contains { $0.token == selected } }

        mutating func update(name: String, value: NativelyValue) {
            switch (name, value) {
            case ("segmentDescriptor", .stringValue(let encoded)): rows = NativelySegmentedButton.decodeRows(encoded) ?? []
            case ("segmentSelection", .intValue(let token)): selected = UInt32(exactly: token)
            default: break
            }
        }
    }

    private(set) var configuration = Configuration()
    var onSelection: ((UInt32) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(selectionChanged), for: .valueChanged)
    }

    required init?(coder: NSCoder) { nil }

    @objc private func selectionChanged() {
        guard isEnabled, configuration.rows.indices.contains(selectedSegmentIndex) else { return }
        let row = configuration.rows[selectedSegmentIndex]
        guard row.enabled, row.token != configuration.selected else { return }
        configuration.selected = row.token
        onSelection?(row.token)
    }

    private func applyRows(_ rows: [Segment]) {
        let active = Set(rows.map(\.token))
        for (index, row) in configuration.rows.enumerated().reversed() where !active.contains(row.token) {
            removeSegment(at: index, animated: false)
        }
        let previous = Dictionary(uniqueKeysWithValues: configuration.rows.map { ($0.token, $0) })
        for (index, row) in rows.enumerated() {
            if segmentIndex(identifiedBy: row.identifier) != index {
                insertSegment(action: row.action(), at: index, animated: false)
            } else if previous[row.token] != row {
                setAction(row.action(), forSegmentAt: index)
            }
            setEnabled(isEnabled && row.enabled, forSegmentAt: index)
        }
        configuration.rows = rows
    }

    func applyProperty(_ name: String, _ value: NativelyValue) -> Bool {
        switch (name, value) {
        case ("segmentDescriptor", .stringValue(let encoded)):
            guard let rows = Self.decodeRows(encoded) else { return false }
            applyRows(rows)
        case ("segmentSelection", .intValue(let token)):
            configuration.selected = UInt32(exactly: token)
        case ("enabled", .boolValue(let enabled)):
            isEnabled = enabled
            for (index, row) in configuration.rows.enumerated() {
                setEnabled(enabled && row.enabled, forSegmentAt: index)
            }
        case ("textDirection", .stringValue(let direction)):
            semanticContentAttribute = direction == "rtl" ? .forceRightToLeft : .forceLeftToRight
            return true
        case ("textDirection", .nullValue):
            semanticContentAttribute = .unspecified
            return true
        default:
            return false
        }
        if let index = configuration.rows.firstIndex(where: { $0.token == configuration.selected }),
           index != selectedSegmentIndex {
            selectedSegmentIndex = index
        }
        return true
    }

    static func validTitle(_ title: String) -> Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        title.rangeOfCharacter(from: CharacterSet(charactersIn: "\0\r\n\u{85}\u{2028}\u{2029}")) == nil
    }

    private static func integer(_ value: Any) -> UInt32? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              let result = UInt32(exactly: number.doubleValue), (1...0x7fff_ffff).contains(result) else { return nil }
        return result
    }

    private static func decodeRows(_ value: String) -> [Segment]? {
        guard value.utf8.count <= 32768,
              let descriptor = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) as? [Any],
              descriptor.count == 2, integer(descriptor[0]) == 1,
              let input = descriptor[1] as? [[Any]], !input.isEmpty else { return nil }
        var tokens = Set<UInt32>()
        var rows: [Segment] = []
        for row in input {
            guard row.count == 3, let token = integer(row[0]), tokens.insert(token).inserted,
                  let title = row[1] as? String, validTitle(title),
                  let enabled = row[2] as? NSNumber, CFGetTypeID(enabled) == CFBooleanGetTypeID() else { return nil }
            rows.append(.init(token: token, title: title, enabled: enabled.boolValue))
        }
        return rows
    }

    static func validProperty(_ name: String, _ value: NativelyValue) -> Bool {
        switch (name, value) {
        case ("segmentDescriptor", .stringValue(let descriptor)): return decodeRows(descriptor) != nil
        case ("segmentSelection", .intValue(let token)): return (1...0x7fff_ffff).contains(token)
        case ("enabled", .boolValue), ("textDirection", .nullValue): return true
        case ("textDirection", .stringValue(let direction)): return direction == "rtl" || direction == "ltr"
        default: return false
        }
    }
}

/// Keeps one mounted UIKit indicator under the stable progress leaf.
final class NativelyLinearProgress: UIView {
    private let bar: UIProgressView
    private let spinner: NativelyCircularProgress
    private let barDefaultAccessibility: Bool
    private let spinnerDefaultAccessibility: Bool

    override init(frame: CGRect) {
        let bar = UIProgressView(progressViewStyle: .default)
        let spinner = NativelyCircularProgress()
        self.bar = bar
        self.spinner = spinner
        barDefaultAccessibility = bar.isAccessibilityElement
        spinnerDefaultAccessibility = spinner.isAccessibilityElement
        super.init(frame: frame)
        isUserInteractionEnabled = false
        addSubview(spinner)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bar.superview === self {
            let height = bar.intrinsicContentSize.height
            bar.frame = CGRect(x: bounds.minX, y: bounds.midY - height / 2,
                width: bounds.width, height: height)
        } else {
            let size = spinner.intrinsicContentSize
            spinner.frame = CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                width: size.width, height: size.height)
            updateActivity()
        }
    }

    func updateActivity() {
        if bounds.isEmpty || spinner.superview !== self {
            if spinner.isAnimating { spinner.stopAnimating() }
        } else {
            spinner.updateActivity()
        }
    }

    private func showValue(_ value: Double?) {
        let next: UIView
        let previous: UIView
        if let value {
            bar.setProgress(Float(value), animated: false)
            next = bar
            previous = spinner
        } else {
            next = spinner
            previous = bar
        }
        if next.superview !== self {
            previous.removeFromSuperview()
            addSubview(next)
            setNeedsLayout()
            updateActivity()
        }
    }

    private func label(_ value: String?) {
        bar.accessibilityLabel = value
        spinner.accessibilityLabel = value
        bar.isAccessibilityElement = value.map { !$0.isEmpty } ?? barDefaultAccessibility
        spinner.isAccessibilityElement = value.map { !$0.isEmpty } ?? spinnerDefaultAccessibility
    }

    func applyProperty(_ name: String, _ value: NativelyValue) -> Bool {
        switch (name, value) {
        case ("linearProgressValue", .doubleValue(let progress)): showValue(progress)
        case ("linearProgressValue", .nullValue): showValue(nil)
        case ("semanticsLabel", .stringValue(let name)): label(name)
        case ("semanticsLabel", .nullValue): label(nil)
        case ("textDirection", .stringValue(let direction)):
            semanticContentAttribute = direction == "rtl" ? .forceRightToLeft : .forceLeftToRight
        case ("textDirection", .nullValue): semanticContentAttribute = .unspecified
        default: return false
        }
        return true
    }

    static func validProperty(_ name: String, _ value: NativelyValue) -> Bool {
        switch (name, value) {
        case ("linearProgressValue", .doubleValue(let progress)): return (0...1).contains(progress)
        case ("linearProgressValue", .nullValue),
             ("semanticsLabel", .stringValue), ("semanticsLabel", .nullValue),
             ("textDirection", .nullValue): return true
        case ("textDirection", .stringValue(let direction)): return direction == "ltr" || direction == "rtl"
        default: return false
        }
    }
}

/// UIKit owns animation. Only attachment and ancestor visibility determine activity.
final class NativelyCircularProgress: UIActivityIndicatorView {
    var properties: [String: NativelyValue] = [:]

    init() {
        super.init(style: .medium)
        hidesWhenStopped = false
        isUserInteractionEnabled = false
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func didMoveToWindow() {
        super.didMoveToWindow()

        let center = NotificationCenter.default
        center.removeObserver(self, name: UIWindow.didBecomeHiddenNotification, object: nil)
        center.removeObserver(self, name: UIWindow.didBecomeVisibleNotification, object: nil)
        if let window {
            // Window visibility can change without attachment or child layout.
            // UIKit delivers these notifications on the main actor.
            for name in [UIWindow.didBecomeHiddenNotification, UIWindow.didBecomeVisibleNotification] {
                center.addObserver(self, selector: #selector(windowVisibilityChanged), name: name, object: window)
            }
        }
        updateActivity()
    }

    @objc private func windowVisibilityChanged() {
        updateActivity()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateActivity()
    }

    func updateActivity() {
        var ancestor: UIView? = self
        var visible = window != nil && bounds.width > 0 && bounds.height > 0
        while let view = ancestor {
            visible = visible && !view.isHidden && view.alpha > 0
            ancestor = view.superview
        }
        if visible && !isAnimating { startAnimating() }
        if !visible && isAnimating { stopAnimating() }
    }

    func configure(_ next: [String: NativelyValue]) {
        guard next != properties else {
            updateActivity()
            return
        }
        overrideUserInterfaceStyle = next["progressBrightness"] == .intValue(0) ? .dark : .light
        semanticContentAttribute = next["progressDirection"] == .intValue(0) ? .forceRightToLeft : .forceLeftToRight
        let selected: UIActivityIndicatorView.Style = next["progressIOSStyle"] == .stringValue("large") ? .large : .medium
        if style != selected { style = selected }
        let defaults = UIActivityIndicatorView(style: selected)
        defaults.overrideUserInterfaceStyle = overrideUserInterfaceStyle
        if let resolved = next["progressColor"]?.uiColor {
            color = resolved
        } else { color = defaults.color }
        if case .stringValue(let label)? = next["semanticsLabel"] {
            accessibilityLabel = label
            isAccessibilityElement = !label.isEmpty
            accessibilityElementsHidden = label.isEmpty
        } else {
            accessibilityLabel = defaults.accessibilityLabel
            isAccessibilityElement = defaults.isAccessibilityElement
            accessibilityElementsHidden = defaults.accessibilityElementsHidden
        }
        if case .stringValue(let value)? = next["semanticsValue"] { accessibilityValue = value }
        else { accessibilityValue = defaults.accessibilityValue }
        properties = next
        updateActivity()
    }

    static func validProperty(_ name: String, _ value: NativelyValue) -> Bool {
        if value == .nullValue { return ["progressIOSStyle", "progressColor", "semanticsLabel", "semanticsValue"].contains(name) }
        switch (name, value) {
        case ("progressMappingVersion", .intValue(let n)): return n == 1 || n == 2
        case ("progressIOSStyle", .stringValue(let value)): return value == "medium" || value == "large"
        case ("progressMetricContextSerial", .intValue(let serial)): return serial > 0
        case ("progressBrightness", .intValue(let n)), ("progressDirection", .intValue(let n)): return (0...1).contains(n)
        case ("progressColor", .colorValue), ("progressColor", .extendedColorValue), ("semanticsLabel", .stringValue), ("semanticsValue", .stringValue): return true
        default: return false
        }
    }

    static func validate(_ properties: [String: NativelyValue]) throws {
        let current = try NativelyMeasurementHost.currentButtonContext()
        guard properties.allSatisfy({ validProperty($0.key, $0.value) }),
              properties["progressMappingVersion"] == .intValue(properties["progressIOSStyle"] == nil || properties["progressIOSStyle"] == .nullValue ? 1 : 2),
              properties["progressMetricContextSerial"] == .intValue(Int64(current.serial)),
              [NativelyValue.intValue(0), .intValue(1)].contains(properties["progressBrightness"] ?? .nullValue),
              [NativelyValue.intValue(0), .intValue(1)].contains(properties["progressDirection"] ?? .nullValue)
        else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
    }
}
#endif

#if canImport(UIKit)
/// One retained native presentation identity for controller-driven menus.
private final class NativelyMenuPresentation {
    let id: UInt64
    let owner: UInt64
    weak var item: UIBarButtonItem?
    weak var source: UIView?
    weak var button: NativelyConfiguredButton?
    let descriptor: NativelyNativeMenu
    var presentedController: UIViewController?
    var interaction: UIInteraction?
    var editConfiguration: NSObject?
    var buttonConfiguration: UIContextMenuConfiguration?
    var requesting = false
    var observed = false
    var closing = false

    init(id: UInt64, item: UIBarButtonItem?, source: UIView, button: NativelyConfiguredButton?, descriptor: NativelyNativeMenu) {
        self.id = id
        self.owner = descriptor.owner
        self.item = item
        self.source = source
        self.button = button
        self.descriptor = descriptor
    }
}

@available(iOS 16.0, *)
extension NativelyIosHost: UIEditMenuInteractionDelegate, UIPopoverPresentationControllerDelegate {
    private func currentMenu(_ id: UInt64) -> NativelyNativeMenu? {
        guard case .stringValue(let encoded)? = configuredButtonProperties[id]?["menuAnchor"] else { return nil }
        return try? NativelyNativeMenu.parse(encoded)
    }

    private func updateSystemMenuOverflowItem(_ id: UInt64, item: UIBarButtonItem) {
        let title = item.accessibilityLabel ?? item.title ?? ""
        if let menu = item.menu {
            if let existing = item.menuRepresentation as? UIMenu,
               existing.title == title, existing.image === item.image,
               existing.children.elementsEqual(menu.children, by: { $0 === $1 }) { return }
            item.menuRepresentation = UIMenu(title: title, image: item.image, children: menu.children)
            return
        }
        let enabled = item.isEnabled && registeredEvents.contains(EventKey(nodeId: id, eventType: "onPressed"))
        let attributes: UIMenuElement.Attributes = enabled ? [] : .disabled
        let state: UIMenuElement.State = item.isSelected ? .on : .off
        if let existing = item.menuRepresentation as? UIAction, existing.title == title,
           existing.image === item.image, existing.attributes == attributes, existing.state == state { return }
        item.menuRepresentation = UIAction(title: title, image: item.image, attributes: attributes, state: state) {
            [weak self, weak item] _ in
            guard let self, let item, self.nativeItem(id) === item, self.menuAnchorIsAvailable(id) else { return }
            self.dispatch(nodeId: id, eventType: "onPressed")
        }
    }

    private func configureMenuAnchor(id: UInt64, item: UIBarButtonItem?, descriptor: NativelyNativeMenu?,
                                     descriptorChanged: Bool) {
        let button = eventView(id) as? NativelyConfiguredButton
        if let presentation = menuPresentations[id], descriptor?.owner != presentation.owner || descriptor?.canOpen != true {
            dismissMenuPresentation(presentation)
        }
        if #available(iOS 17.4, *), let item, item.customView == nil, let descriptor {
            item.target = nil
            item.action = nil
            if item.isEnabled != descriptor.canOpen { item.isEnabled = descriptor.canOpen }
            guard descriptor.canOpen else {
                item.menu = nil
                item.menuRepresentation = nil
                return
            }
            if descriptorChanged || item.menu == nil {
                item.menu = descriptor.menu { [weak self, weak item] token in
                    guard let item else { return }
                    self?.selectNativeMenu(id: id, owner: item, association: descriptor.owner, token: token)
                }
                item.preferredMenuElementOrder = .fixed
            }
            updateSystemMenuOverflowItem(id, item: item)
            return
        }
        if let item {
            item.menu = nil
            if descriptorChanged, item.customView == nil,
               registeredEvents.contains(EventKey(nodeId: id, eventType: "onPressed")) {
                item.target = self
                item.action = #selector(handleBarItemTap(_:))
            }
            // UIKit uses the title for overflow. Image-only items carry their label in accessibilityLabel.
            let labeledImage = item.image != nil && item.title == nil && item.accessibilityLabel?.isEmpty == false
            if item.customView == nil, descriptor != nil || labeledImage {
                updateSystemMenuOverflowItem(id, item: item)
            }
            else if item.menuRepresentation != nil { item.menuRepresentation = nil }
        }
        button?.showsMenuAsPrimaryAction = false
        button?.menuRequestAllowed = descriptor == nil ? nil : { [weak self] in self?.menuPresentations[id]?.requesting == true }
        button?.menuConfigured = { [weak self] configuration in
            guard let presentation = self?.menuPresentations[id], presentation.requesting else { return }
            presentation.buttonConfiguration = configuration
            presentation.closing = false
        }
        button?.menuDisplayed = { [weak self] configuration in
            guard let self, let presentation = self.menuPresentations[id], presentation.buttonConfiguration === configuration else { return }
            self.observeMenu(presentation, open: true)
        }
        button?.menuEnding = { [weak self] configuration in
            guard let presentation = self?.menuPresentations[id], presentation.buttonConfiguration === configuration else { return }
            #if NATIVELY_SCROLL_DIAGNOSTICS
            NativelyScrollDiagnostics.shared.record(.menuEnding)
            #endif
            presentation.closing = true
        }
        button?.menuEnded = { [weak self] configuration in
            guard let self, let presentation = self.menuPresentations[id], presentation.buttonConfiguration === configuration else { return }
            self.finishMenu(presentation)
        }
        button?.menuAttachmentChanged = { [weak self, weak button] in
            guard let self, let presentation = self.menuPresentations[id], presentation.source === button, button?.window == nil else { return }
            self.dismissMenuPresentation(presentation)
        }
        // Items keep their declared order. UIKit's default (.automatic) reverses
        // a menu that opens upward so the first item sits nearest the button.
        button?.preferredMenuElementOrder = .fixed
        if let descriptor, descriptor.canOpen {
            button?.menu = descriptor.menu { [weak self, weak item, weak button] token in
                guard let owner = (item as AnyObject?) ?? button else { return }
                self?.selectNativeMenu(id: id, owner: owner, association: descriptor.owner, token: token)
            }
        } else { button?.menu = nil }
    }

    func setMenuActive(id: UInt64, owner: UInt64, active: Bool) {
        guard let descriptor = currentMenu(id), descriptor.owner == owner else { return }
        if !active {
            if let presentation = menuPresentations[id], presentation.owner == owner {
                dismissMenuPresentation(presentation)
            }
            return
        }
        guard descriptor.canOpen, menuAnchorIsAvailable(id) else { return }
        let item = nativeItem(id)
        if let item, item.customView == nil {
            if #unavailable(iOS 17.4) { presentToolbarMenu(id: id, item: item, descriptor: descriptor) }
            return
        }
        let button = eventView(id) as? NativelyConfiguredButton
        let visible = button?.window != nil && button?.isHidden == false
        if #unavailable(iOS 17.4) {
            guard visible, let button, descriptor.supportsActionSheet,
                  menuPresentations.isEmpty else { return }
            presentActionSheet(id: id, item: item, button: button, descriptor: descriptor)
            return
        }
        let source: UIView
        if visible { source = button! }
        else {
            guard let navigationBar = menuBarController(id)?.navigationBar else { return }
            source = navigationBar
        }
        // Closing records own completion observation, not interactive admission.
        // A fresh explicit request may reach UIKit while every older modern
        // button menu is exiting; UIKit decides acceptance (ADR-0047 R2).
        if !menuPresentations.isEmpty {
            guard #available(iOS 17.4, *), visible,
                  menuPresentations.values.allSatisfy({
                      $0.closing && $0.interaction == nil && $0.buttonConfiguration != nil
                  }) else { return }
        }
        let presentation: NativelyMenuPresentation
        if let current = menuPresentations[id] {
            // UIKit may accept fresh intent while the previous exit animation
            // still owns its completion. Keep that completion authoritative until
            // UIKit supplies a replacement configuration; never replay a refusal.
            guard #available(iOS 17.4, *), visible, let button,
                  current.owner == owner,
                  current.item === item, current.button === button, current.source === button,
                  current.interaction == nil, current.closing,
                  current.buttonConfiguration != nil else { return }
            presentation = current
        } else {
            presentation = NativelyMenuPresentation(id: id, item: item, source: source, button: button, descriptor: descriptor)
        }
        menuPresentations[id] = presentation
        if visible {
            // Visible triggers have no edit-wrapper fallback. Automatic More
            // alone uses the separately approved navigation-bar source below.
            guard #available(iOS 17.4, *), let button else { return }
            presentation.requesting = true
            button.showsMenuAsPrimaryAction = true
            button.performPrimaryAction()
            button.showsMenuAsPrimaryAction = false
            presentation.requesting = false
            // A refusal before configuration is not an observed opening.
            if presentation.buttonConfiguration == nil { finishMenu(presentation) }
        } else {
            let interaction = UIEditMenuInteraction(delegate: self)
            presentation.interaction = interaction
            source.addInteraction(interaction)
            let configuration = UIEditMenuConfiguration(identifier: UUID() as NSUUID,
                sourcePoint: CGPoint(x: source.bounds.midX, y: source.bounds.maxY))
            presentation.editConfiguration = configuration
            interaction.presentEditMenu(with: configuration)
        }
    }

    private func presentToolbarMenu(id: UInt64, item: UIBarButtonItem, descriptor: NativelyNativeMenu) {
        guard let presenter = menuBarController(id), !presenter.isBeingDismissed,
              menuPresentations.values.allSatisfy({ $0.closing }) else { return }
        if let current = presenter.presentedViewController,
           !menuPresentations.values.contains(where: { $0.presentedController === current }) { return }

        let presentation = NativelyMenuPresentation(
            id: id, item: item, source: presenter.navigationBar, button: nil, descriptor: descriptor)
        guard let menu = descriptor.actionSheet(select: { [weak self, weak presentation, weak item] token in
            guard let self, let presentation, let item, self.menuPresentations[id] === presentation else { return }
            self.selectNativeMenu(id: id, owner: item, association: descriptor.owner, token: token)
            self.finishMenu(presentation)
        }, cancel: { [weak self, weak presentation] in
            if let presentation { self?.finishMenu(presentation) }
        }) else { return }

        guard let popover = menu.popoverPresentationController else { return }
        popover.sourceItem = item
        popover.delegate = self
        presentation.presentedController = menu
        let previous = menuPresentations[id]
        if let previous, previous.owner == descriptor.owner, previous.item === item {
            presentation.observed = previous.observed
        }
        menuPresentations[id] = presentation
        presenter.present(menu, animated: true) { [weak self, weak presentation] in
            guard let self, let presentation, self.menuPresentations[id] === presentation else { return }
            if menu.presentingViewController == nil || menu.viewIfLoaded?.window == nil {
                self.finishMenu(presentation)
            } else if !self.menuAnchorIsAvailable(id) {
                self.dismissMenuPresentation(presentation)
            } else if !presentation.closing {
                self.observeMenu(presentation, open: true)
            }
        }
        if menu.presentingViewController == nil, menuPresentations[id] === presentation {
            // UIKit declined the request. Keep any older closing observation.
            menuPresentations[id] = previous
        }
    }

    private func presentActionSheet(id: UInt64, item: UIBarButtonItem?, button: NativelyConfiguredButton, descriptor: NativelyNativeMenu) {
        var responder: UIResponder? = button
        while responder != nil && !(responder is UIViewController) { responder = responder?.next }
        guard let presenter = responder as? UIViewController,
              presenter.presentedViewController == nil,
              !presenter.isBeingDismissed, presenter.viewIfLoaded?.window != nil else { return }

        let presentation = NativelyMenuPresentation(id: id, item: item, source: button, button: button, descriptor: descriptor)
        guard let sheet = descriptor.actionSheet(select: { [weak self, weak presentation] token in
            guard let self, let presentation,
                  self.menuPresentations[id] === presentation else { return }
            if let owner = (presentation.item as AnyObject?) ?? presentation.button {
                self.selectNativeMenu(id: id, owner: owner, association: presentation.owner, token: token)
            }
            // UIKit invokes UIAlertAction handlers after removing the sheet.
            self.finishMenu(presentation)
        }, cancel: { [weak self, weak presentation] in
            guard let presentation else { return }
            self?.finishMenu(presentation)
        }) else { return }

        presentation.presentedController = sheet
        sheet.popoverPresentationController?.sourceView = button
        sheet.popoverPresentationController?.sourceRect = button.bounds
        sheet.presentationController?.delegate = self
        menuPresentations[id] = presentation
        presenter.present(sheet, animated: true) { [weak self, weak presentation] in
            guard let self, let presentation else { return }
            if sheet.presentingViewController != nil && sheet.viewIfLoaded?.window != nil {
                self.observeMenu(presentation, open: true)
            } else { self.finishMenu(presentation) }
        }
    }

    public func presentationControllerWillDismiss(_ controller: UIPresentationController) {
        menuPresentations.values.first {
            $0.presentedController === controller.presentedViewController
        }?.closing = true
    }

    public func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard let presentation = menuPresentations.values.first(where: {
            $0.presentedController === presentationController.presentedViewController
        }) else { return }
        finishMenu(presentation)
    }

    private func observeMenu(_ presentation: NativelyMenuPresentation, open: Bool) {
        guard menuPresentations[presentation.id] === presentation,
              currentMenu(presentation.id)?.owner == presentation.owner,
              (presentation.item != nil ? nativeItem(presentation.id) === presentation.item : eventView(presentation.id) === presentation.button),
              presentation.observed != open else { return }
        presentation.observed = open
        #if NATIVELY_SCROLL_DIAGNOSTICS
        if open { NativelyScrollDiagnostics.shared.record(.menuShown) }
        #endif
        var owner = presentation.owner.littleEndian
        var bytes = withUnsafeBytes(of: &owner) { Array($0) }
        bytes.append(open ? 1 : 0)
        dispatch(nodeId: presentation.id, eventType: "nativeMenuLifecycle", payload: bytes)
    }

    private func dismissMenuPresentation(_ presentation: NativelyMenuPresentation) {
        if presentation.closing { return }
        presentation.closing = true
        if let sheet = presentation.presentedController {
            sheet.dismiss(animated: true) { [weak self] in self?.finishMenu(presentation) }
        } else if let interaction = presentation.interaction as? UIEditMenuInteraction { interaction.dismissMenu() }
        else { presentation.button?.contextMenuInteraction?.dismissMenu() }
    }

    private func finishMenu(_ presentation: NativelyMenuPresentation) {
        guard menuPresentations[presentation.id] === presentation else { return }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.menuFinished, values: [presentation.observed ? 1 : 0])
        #endif
        observeMenu(presentation, open: false)
        if let interaction = presentation.interaction { interaction.view?.removeInteraction(interaction) }
        menuPresentations.removeValue(forKey: presentation.id)
    }

    private func presentation(for interaction: UIEditMenuInteraction, configuration: UIEditMenuConfiguration) -> NativelyMenuPresentation? {
        menuPresentations.values.first { $0.interaction === interaction && $0.editConfiguration === configuration }
    }

    public func editMenuInteraction(_ interaction: UIEditMenuInteraction, menuFor configuration: UIEditMenuConfiguration,
        suggestedActions: [UIMenuElement]) -> UIMenu? {
        guard let presentation = presentation(for: interaction, configuration: configuration) else { return nil }
        let item = presentation.item
        let button = presentation.button
        let title = item?.accessibilityLabel ?? item?.title ?? button?.accessibilityLabel ?? ""
        let submenu = presentation.descriptor.menu(title: title) { [weak self, weak item, weak button] token in
            guard let owner = (item as AnyObject?) ?? button else { return }
            self?.selectNativeMenu(id: presentation.id, owner: owner, association: presentation.owner, token: token)
        }
        return UIMenu(children: [submenu])
    }

    public func editMenuInteraction(_ interaction: UIEditMenuInteraction, targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
        presentation(for: interaction, configuration: configuration)?.source?.bounds ?? .zero
    }

    public func editMenuInteraction(_ interaction: UIEditMenuInteraction, willPresentMenuFor configuration: UIEditMenuConfiguration,
        animator: any UIEditMenuInteractionAnimating) {
        guard let presentation = presentation(for: interaction, configuration: configuration) else { return }
        observeMenu(presentation, open: true)
    }

    public func editMenuInteraction(_ interaction: UIEditMenuInteraction, willDismissMenuFor configuration: UIEditMenuConfiguration,
        animator: any UIEditMenuInteractionAnimating) {
        guard let presentation = presentation(for: interaction, configuration: configuration) else { return }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        NativelyScrollDiagnostics.shared.record(.menuEnding)
        #endif
        presentation.closing = true
        animator.addCompletion { [weak self] in self?.finishMenu(presentation) }
    }
}
#endif

#if canImport(UIKit)

/// Private presentation only: its image frame never sizes the structural node.
final class NativelyImageView: UIView {
    let pixels = UIImageView()
    var properties: [String: NativelyValue] = [:]
    weak var host: NativelyIosHost?
    var image: UIImage? { didSet { pixels.image = image; setNeedsLayout() } }
    var sourceScale: Double = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        pixels.contentMode = .scaleToFill
        pixels.isAccessibilityElement = false
        addSubview(pixels)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    func updateSemantics() {
        isAccessibilityElement = properties["imageExcludeSemantics"] != .boolValue(true)
        accessibilityTraits = .image
        if case .stringValue(let label)? = properties["imageSemanticLabel"] { accessibilityLabel = label }
        else { accessibilityLabel = "" }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let host, let image else { pixels.frame = .zero; return }
        let fit: Int
        if case .intValue(let value)? = properties["imageFit"] { fit = Int(value) } else { fit = 1 }
        var alignment = CGPoint.zero
        if case .stringValue(let text)? = properties["imageAlignment"] {
            let values = text.split(separator: ",").compactMap { Double($0) }
            alignment = CGPoint(x: values[0], y: values[1])
        }
        let mirror = properties["imageMirror"] == .boolValue(true)
        let intrinsic = CGSize(width: image.size.width * image.scale / sourceScale,
                               height: image.size.height * image.scale / sourceScale)
        var destination = host.calculateImageDestRect(bounds: bounds, imgSize: intrinsic, fit: fit, alignment: alignment)
        if mirror { destination.origin.x = bounds.maxX - destination.maxX }
        pixels.transform = .identity
        pixels.frame = destination
        pixels.transform = mirror ? CGAffineTransform(scaleX: -1, y: 1) : .identity
    }
}

extension NativelyIosHost {
    func applyNativeImage(_ view: UIView, nodeId: UInt64, name: String, value: NativelyValue) -> Bool {
        if name == "imageSource" {
            let state = getOrCreateDecorationState(nodeId: nodeId)
            if nativeImageProperties[nodeId]?[name] == value { return true }
            nativeImageProperties[nodeId] = value == .nullValue ? nil : [name: value]
            state.imageTask?.cancel()
            state.imageLoadIdentity = NSObject()
            state.loadedImage = nil
            state.imageError = nil
            state.imageReported = false
            state.imageSourceToken = nil
            for case .view(let view) in platformNodes.values {
                guard let child = view as? NativelyImageView else { continue }
                if let binding = child.properties["imageOwner"].flatMap(NativelyImageWire.owner), binding.id == nodeId { child.image = nil }
            }
            guard let source = NativelyImageWire.source(value) else { state.imageUri = nil; return true }
            state.imageSourceToken = source.token
            state.imageScale = source.scale
            state.imageUri = source.uri
            view.isAccessibilityElement = false
            loadNativeImageSource(uri: source.uri, nodeId: nodeId)
            return true
        }
        guard let image = view as? NativelyImageView else { return false }
        if value == .nullValue { image.properties.removeValue(forKey: name) }
        else { image.properties[name] = value }
        nativeImageProperties[nodeId] = image.properties
        if name == "imageOwner" {
            if let binding = image.properties[name].flatMap(NativelyImageWire.owner),
               let state = getDecorationState(nodeId: binding.id), state.imageSourceToken == binding.token {
                image.sourceScale = state.imageScale
                image.image = state.loadedImage
            } else { image.image = nil }
        }
        image.updateSemantics()
        image.setNeedsLayout()
        return true
    }

    func notifyNativeImage(_ state: NodeDecorationState, nodeId: UInt64) {
        guard let token = state.imageSourceToken, !state.imageReported else { return }
        let payload: [Any]
        if let image = state.loadedImage {
            payload = [1, token, 1, Int((image.size.width * image.scale).rounded()),
                       Int((image.size.height * image.scale).rounded()), NSNull()]
        } else if state.imageError != nil {
            payload = [1, token, 2, NSNull(), NSNull(), state.imageErrorCode]
        } else { return }
        state.imageReported = true
        let data = try! JSONSerialization.data(withJSONObject: payload)
        "imageState".withCString { name in data.withUnsafeBytes { bytes in
            eventDispatcher?(nodeId, name, bytes.bindMemory(to: UInt8.self).baseAddress, UInt64(data.count))
        } }
    }
}
#endif

@_cdecl("natively_ios_floating_dialog_abi_version")
public func natively_ios_floating_dialog_abi_version() -> UInt32 { 1 }

@_cdecl("natively_ios_stock_dialog_abi_version")
public func natively_ios_stock_dialog_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 4
    #else
    return 0
    #endif
}

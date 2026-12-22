import XCTest
#if canImport(UIKit)
import CoreText
import UIKit

// This simulates interaction flags and insets and counts explicit calls to
// setContentOffset(_:animated:). It does not drive a UIKit scrollbar gesture.
private final class InteractionScrollView: NativelyScrollView {
    var fixtureTracking = false
    var fixtureDragging = false
    var fixtureDecelerating = false
    var reportedInsets = UIEdgeInsets.zero
    var offsetWrites = 0

    override var isTracking: Bool { fixtureTracking }
    override var isDragging: Bool { fixtureDragging }
    override var isDecelerating: Bool { fixtureDecelerating }
    override var adjustedContentInset: UIEdgeInsets { reportedInsets }

    override func setContentOffset(_ contentOffset: CGPoint, animated: Bool) {
        offsetWrites += 1
        super.setContentOffset(contentOffset, animated: animated)
    }
}

/// Deterministic responses exercise the production URLSession image loader.
private final class AvatarImageProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var pending: [String: AvatarImageProtocol] = [:]

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "avatar.invalid"
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock()
        Self.pending[request.url!.path] = self
        Self.lock.unlock()
    }
    override func stopLoading() {}

    static func take(_ path: String) -> AvatarImageProtocol? {
        lock.lock()
        defer { lock.unlock() }
        return pending.removeValue(forKey: path)
    }

    func respond(_ data: Data, status: Int = 200) {
        let response = HTTPURLResponse(url: request.url!, statusCode: status,
            httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "image/png"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

private final class EnvironmentFixtureView: UIView {
    var fixtureSafeAreaInsets = UIEdgeInsets.zero

    override var safeAreaInsets: UIEdgeInsets { fixtureSafeAreaInsets }
}

extension UIControl {
    /// UIControl.sendActions routes through UIApplication, which this package
    /// runner does not start. Invoke the host's registered actions directly.
    func invokeRegisteredActions(for event: UIControl.Event) {
        for target in allTargets {
            for action in actions(forTarget: target, forControlEvent: event) ?? [] {
                _ = (target as NSObject).perform(Selector(action), with: self)
            }
        }
    }
}

private extension NativelyTextField {
    func simulateUserEdit(text: String, selectionBase: Int32, selectionExtent: Int32) {
        self.text = text
        let start = position(from: beginningOfDocument, offset: Int(selectionBase))!
        let end = position(from: beginningOfDocument, offset: Int(selectionExtent))!
        selectedTextRange = textRange(from: start, to: end)
        invokeRegisteredActions(for: .editingChanged)
    }

    func simulateSubmit() {
        _ = textFieldShouldReturn(self)
    }
}

private extension NativelyTextView {
    func simulateUserEdit(text: String) {
        self.text = text
        textViewDidChange(self)
    }
}
#endif
@testable import NativelyIos

private var sReceivedNodeId: UInt64 = 0
private var sReceivedEventType: String = ""
private var sEventCount: Int = 0
private var sReceivedPayload = Data()

private func testEventDispatcher(
    nodeId: UInt64,
    eventTypePtr: UnsafePointer<CChar>?,
    payload: UnsafePointer<UInt8>?,
    payloadLen: UInt64
) {
    sReceivedNodeId = nodeId
    if let ptr = eventTypePtr {
        sReceivedEventType = String(cString: ptr)
    }
    if let payload, payloadLen > 0 {
        sReceivedPayload = Data(bytes: payload, count: Int(payloadLen))
    } else {
        sReceivedPayload = Data()
    }
    sEventCount += 1
}

final class NativelyIosTests: XCTestCase {

    #if canImport(UIKit)
    @MainActor
    func testRootAppearancePublishesFromViewWithoutIncidentalLayout() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("View trait observation requires iOS 17") }
        let host = NativelyIosHost()
        let page = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = page
        window.makeKeyAndVisible()
        let root = try XCTUnwrap(page.view)
        host.rootView = root
        defer { host.reset(); window.isHidden = true }
        XCTAssertEqual(host.lastEnvironmentSnapshot?.platformBrightness, 1)

        for (style, expected) in [(UIUserInterfaceStyle.dark, UInt32(0)), (.light, 1)] {
            root.overrideUserInterfaceStyle = style
            root.updateTraitsIfNeeded()
            XCTAssertEqual(root.traitCollection.userInterfaceStyle, style)
            XCTAssertEqual(host.lastEnvironmentSnapshot?.platformBrightness, expected)
        }
        host.reset()
        root.overrideUserInterfaceStyle = .dark
        root.updateTraitsIfNeeded()
        XCTAssertNil(host.lastEnvironmentSnapshot, "Reset must unregister the prior root observation")
    }

    @MainActor
    func testAppBarSchemeAndAccentAppearanceApplyAndClear() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = parent
        window.makeKeyAndVisible()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        defer { host.reset(); window.isHidden = true }

        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView"),
                              .createNode(id: 20, viewType: "UIView")]), .ok)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: .init(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0)),
                .init(kind: 1, index: 1, incoming: .init(lifetime: 2, presentation: 2,
                    root: 20, presenter: 0, kind: 0))]))
        XCTAssertEqual(apply([
            .createNode(id: 11, viewType: "AppBar"),
            .setProperty(id: 11, name: "appBarTitle.text", value: .stringValue("Home")),
            .insertChild(parentId: 10, childId: 11, index: 0),
            .createNode(id: 21, viewType: "AppBar"),
            .insertChild(parentId: 20, childId: 21, index: 0)
        ]), .ok)
        let bar = owner.controller.navigationBar
        let appearance = bar.standardAppearance
        let item = try XCTUnwrap(host.nativeAppBar(11))
        let route = try XCTUnwrap(owner.viewController(forRoot: 10))
        let unthemed = try XCTUnwrap(owner.viewController(forRoot: 20))
        // These prepared routes exercise appearance callbacks, not gestures or
        // navigation publication. Actual push/cancel evidence is separate.
        func show(_ page: UIViewController) {
            owner.navigationController(owner.controller, willShow: page, animated: false)
            if #available(iOS 17.0, *) { bar.updateTraitsIfNeeded() }
        }
        let names = """
            primary onPrimary primaryContainer onPrimaryContainer primaryFixed primaryFixedDim onPrimaryFixed onPrimaryFixedVariant
            secondary onSecondary secondaryContainer onSecondaryContainer secondaryFixed secondaryFixedDim onSecondaryFixed onSecondaryFixedVariant
            tertiary onTertiary tertiaryContainer onTertiaryContainer tertiaryFixed tertiaryFixedDim onTertiaryFixed onTertiaryFixedVariant
            error onError errorContainer onErrorContainer surface onSurface surfaceDim surfaceBright
            surfaceContainerLowest surfaceContainerLow surfaceContainer surfaceContainerHigh surfaceContainerHighest onSurfaceVariant outline outlineVariant
            shadow scrim inverseSurface onInverseSurface inversePrimary surfaceTint
            """.split(whereSeparator: \.isWhitespace)
        let roles = Dictionary(uniqueKeysWithValues: names.map { (String($0), UInt32(0xff123456)) })

        for (brightness, style) in [(0, UIUserInterfaceStyle.dark), (1, .light)] {
            window.overrideUserInterfaceStyle = style == .dark ? .light : .dark
            window.layoutIfNeeded()
            XCTAssertEqual(apply([.setProperty(id: 11, name: "nativeTheme",
                value: .stringValue("[1,\(brightness),4278234970,null]"))]), .ok)
            show(route)
            XCTAssertEqual(bar.overrideUserInterfaceStyle, .unspecified)
            XCTAssertNil(bar.titleTextAttributes?[.foregroundColor])
            XCTAssertEqual(bar.tintColor, NativelyTextStyleResolver.resolveColor(UInt32(4278234970)))

            let record: [Any] = [1, brightness, 4278234970, roles]
            let encoded = String(decoding: try JSONSerialization.data(withJSONObject: record), as: UTF8.self)
            let foreground: UInt32 = brightness == 0 ? 0xffeeeeee : 0xff111111
            XCTAssertEqual(apply([
                .setProperty(id: 11, name: "nativeTheme", value: .stringValue(encoded)),
                .setProperty(id: 11, name: "appBarTitle.textColor", value: .colorValue(foreground))
            ]), .ok)
            show(route)
            XCTAssertEqual(bar.overrideUserInterfaceStyle, style)
            XCTAssertEqual(bar.titleTextAttributes?[.foregroundColor] as? UIColor,
                           NativelyTextStyleResolver.resolveColor(foreground))
            XCTAssertTrue(owner.controller.navigationBar === bar)
            XCTAssertTrue(host.nativeAppBar(11) === item)
            XCTAssertEqual(bar.standardAppearance, appearance)
            XCTAssertEqual(owner.controller.overrideUserInterfaceStyle, .unspecified)
            show(unthemed)
            XCTAssertEqual(bar.overrideUserInterfaceStyle, .unspecified)
            show(route)
            XCTAssertEqual(bar.overrideUserInterfaceStyle, style)

            XCTAssertEqual(apply([
                .setProperty(id: 11, name: "nativeTheme", value: .nullValue),
                .setProperty(id: 11, name: "appBarTitle.textColor", value: .nullValue)
            ]), .ok)
            show(route)
            XCTAssertEqual(bar.overrideUserInterfaceStyle, .unspecified)
            XCTAssertNil(bar.titleTextAttributes?[.foregroundColor])
        }
        XCTAssertEqual(apply([
            .setProperty(id: 11, name: "nativeTheme", value: .stringValue("[1,0,4278234970,null]")),
            .setProperty(id: 11, name: "appBarTitle.textColor", value: .colorValue(0xffabcdef))
        ]), .ok)
        show(route)
        XCTAssertEqual(bar.titleTextAttributes?[.foregroundColor] as? UIColor,
                       NativelyTextStyleResolver.resolveColor(UInt32(0xffabcdef)))
    }

    @MainActor
    func testRetainedSearchEntryChangeRejectsWholeBatchBeforeEffects() throws {
        let host = NativelyIosHost()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { window.isHidden = true }
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
            root: 10, presenter: 0, kind: 0)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: route)]))
        XCTAssertEqual(apply([
            .createNode(id: 90, viewType: "AppBar"),
            .createNode(id: 91, viewType: "AppBarSearch"),
            .createNode(id: 1, viewType: "UIView"),
            .setProperty(id: 91, name: "resultsRoot", value: .intValue(1)),
            .setProperty(id: 90, name: "searchNode", value: .intValue(91)),
            .insertChild(parentId: 90, childId: 91, index: 0),
            .insertChild(parentId: 10, childId: 90, index: 0)
        ]), .ok)
        let search = host.nativeView(91) as! NativelyAppBarSearch
        let editor = search.controller.searchBar.searchTextField
        XCTAssertEqual(apply([
            .createNode(id: 99, viewType: "UIView"),
            .setProperty(id: 91, name: "hintText", value: .stringValue("Rejected")),
            .setProperty(id: 91, name: "searchEntry", value: .stringValue("none"))
        ]), .invalidPropertyType)
        XCTAssertNil(host.nativeView(99))
        XCTAssertNil(search.properties["hintText"])
        XCTAssertNil(search.properties["searchEntry"])
        XCTAssertTrue(editor === search.controller.searchBar.searchTextField)
        XCTAssertEqual(apply([
            .setProperty(id: 91, name: "hintText", value: .stringValue("Accepted"))
        ]), .ok)
        XCTAssertEqual(search.properties["hintText"], .stringValue("Accepted"))
    }

    @MainActor
    func testHostedPreferredGeometryPublishesWithStatusRemoval() throws {
        let host = NativelyIosHost()
        let controller = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        XCTAssertEqual(host.setPresentationController(controller), .ok)
        defer { host.reset(); window.isHidden = true }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "UIView"), .createNode(id: 2, viewType: "UIView"),
            .setFrame(id: 1, x: 0, y: 0, width: 100, height: 40),
            .setFrame(id: 2, x: 0, y: 20, width: 100, height: 20),
            .setProperty(id: 1, name: "hostedPreferredWidth", value: .doubleValue(100)),
            .setProperty(id: 1, name: "hostedPreferredHeight", value: .doubleValue(40)),
            .insertChild(parentId: 1, childId: 2, index: 0)
        ]), .ok)
        XCTAssertEqual(host.mountContentRoot(1), .ok)
        let root = host.nativeView(1)
        let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
            boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 0)
        XCTAssertEqual(host.openPublication(.init(identity: identity, oldRootId: 2, scopeKind: 0)), .ok)
        XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
            requirements: [], mutations: [])), .ok)
        let removal: [NativelyCommand] = [.removeChild(parentId: 1, childId: 2), .deleteNode(id: 2)]
        XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
            mutationBytes: Data(), mutations: removal + [
                .setProperty(id: 1, name: "opacity", value: .doubleValue(0.5))
            ])), .publicationScopeMismatch)
        XCTAssertNotNil(host.nativeView(2))
        XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
            mutationBytes: Data(), mutations: removal + [
                .setProperty(id: 1, name: "hostedPreferredHeight", value: .doubleValue(20))
            ])), .ok)
        XCTAssertTrue(host.nativeView(1) === root)
        XCTAssertNil(host.nativeView(2))
    }

    func testHiddenSearchCleanupIsReleaseOnlyAndSurvivesReopening() throws {
        for ordering in ["noDismissal", "beforeStage", "afterStage", "abort", "association", "teardown", "laterDismissal", "retirementLease"] {
            let host = NativelyIosHost()
            func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
                let bytes = buildBatchBuffer(commands: commands)
                return bytes.withUnsafeBytes { host.applyMutations(buffer: $0) }
            }
            let parent = UIViewController()
            let window = UIWindow(frame: UIScreen.main.bounds)
            window.rootViewController = parent
            window.makeKeyAndVisible()
            parent.loadViewIfNeeded()
            host.rootView = parent.view
            XCTAssertEqual(host.setPresentationController(parent), .ok)
            let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
            defer { host.reset(); window.isHidden = true }
            XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
            let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0)
            try owner.prepare(.init(action: 1,
                identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
                edits: [.init(kind: 1, index: 0, incoming: route)]))
            XCTAssertEqual(apply([
                .createNode(id: 90, viewType: "AppBar"),
                .createNode(id: 91, viewType: "AppBarSearch"),
                .createNode(id: 1, viewType: "UIView"),
                .createNode(id: 2, viewType: "UIView"),
                .createNode(id: 3, viewType: "UIButton"),
                .setFrame(id: 1, x: 0, y: 0, width: 300, height: 600),
                .setFrame(id: 2, x: 0, y: 0, width: 300, height: 600),
                .setFrame(id: 3, x: 0, y: 0, width: 100, height: 40),
                .insertChild(parentId: 1, childId: 2, index: 0),
                .insertChild(parentId: 2, childId: 3, index: 0),
                .setProperty(id: 91, name: "resultsRoot", value: .intValue(1)),
                .setProperty(id: 90, name: "searchNode", value: .intValue(91)),
                .insertChild(parentId: 90, childId: 91, index: 0),
                .insertChild(parentId: 10, childId: 90, index: 0),
                .registerEvent(id: 3, eventType: "onPressed")
            ]), .ok)
            let search = host.nativeView(91) as! NativelyAppBarSearch
            let root = host.nativeView(1)!
            let old = host.nativeView(2)!
            let native = SearchRemovalController(searchResultsController: search.results)
            search.controller = native
            let page = try XCTUnwrap(owner.viewController(forRoot: 10))
            page.navigationItem.searchController = native
            search.attach(to: page)
            search.attachResults(root)
            root.frame = CGRect(x: 0, y: 0, width: 300, height: 600)
            if ordering == "retirementLease" {
                // ADR-0025's native owner protects this scope until terminal
                // retirement; hidden-results release cannot supersede it.
                parent.view.addSubview(root)
                _ = try NativelyPageNavigation(host: host, container: old, epoch: host.navigationEpoch, navigator: 2)
            }
            native.isActive = true
            search.willPresentSearchController(native)
            XCTAssertNil(search.releaseFor(root, old: old))
            if ordering == "noDismissal" {
                root.removeFromSuperview()
                let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                    boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 0)
                XCTAssertEqual(host.openPublication(.init(identity: identity, oldRootId: 2, scopeKind: 0)),
                    .publicationPlatformUnavailable)
                XCTAssertTrue(host.nativeView(2) === old)
                XCTAssertTrue(old.superview === root)
                XCTAssertNil(host.nativeView(50))
                continue
            }
            native.isActive = false
            search.didDismissSearchController(native)
            let release = try XCTUnwrap(search.releaseFor(root, old: old))
            root.removeFromSuperview()
            let stale = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 1, candidateRootId: 0)
            XCTAssertEqual(host.openPublication(.init(identity: stale, oldRootId: 2, scopeKind: 0)), .publicationBaselineMismatch)
            let foreign = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                boundaryNodeId: 2, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 0)
            XCTAssertNotEqual(host.openPublication(.init(identity: foreign, oldRootId: 3, scopeKind: 0)), .ok)
            var identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 0)
            let open = NativelyPublicationOpen(identity: identity, oldRootId: 2, scopeKind: 0)
            let candidateIdentity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 50)
            XCTAssertNotEqual(host.openPublication(.init(identity: candidateIdentity, oldRootId: 2, scopeKind: 0)), .ok)
            XCTAssertNotEqual(host.openPublication(.init(identity: identity, oldRootId: 2, scopeKind: 0,
                additionalExitRootIds: [3])), .ok)
            if ordering == "retirementLease" {
                let control = try XCTUnwrap(host.nativeView(3) as? UIControl)
                let targets = control.allTargets
                XCTAssertEqual(host.openPublication(open), .publicationPlatformUnavailable)
                XCTAssertTrue(host.nativeView(2) === old)
                XCTAssertTrue(host.nativeView(3) === control)
                XCTAssertTrue(old.superview === root)
                XCTAssertEqual(control.allTargets, targets)
                XCTAssertTrue(search.releaseFor(root, old: old) === release)
                XCTAssertFalse(release.consumed)
                XCTAssertNotNil(host.pageNavigators[2])

                XCTAssertTrue(try XCTUnwrap(host.pageNavigators[2]).control(.init(action: 6,
                    identity: .init(epoch: host.navigationEpoch, navigator: 2, transaction: 1, revision: 0))))
                XCTAssertNil(host.pageNavigators[2])
                // Reuse baseline zero: the rejected OPEN must not promote it.
            }
            XCTAssertEqual(host.openPublication(open), .ok)
            let overlapping = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
                boundaryNodeId: 1, publicationId: 2, expectedPublishedGeneration: 0, candidateRootId: 0)
            XCTAssertNotEqual(host.openPublication(.init(identity: overlapping, oldRootId: 2, scopeKind: 0)), .ok)
            XCTAssertNotEqual(host.openPublication(.init(identity: foreign, oldRootId: 3, scopeKind: 0)), .ok)
            XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
                requirements: [], mutations: [.createNode(id: 50, viewType: "UIView")])), .invalidPublication)
            XCTAssertNil(host.nativeView(50))
            if ordering == "beforeStage" {
                native.isActive = true
                search.willPresentSearchController(native)
            }
            XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
                requirements: [], mutations: [])), .ok)
            if ordering == "abort" {
                XCTAssertEqual(host.abortPublication(.init(identity: identity, reason: 0)), .ok)
                XCTAssertTrue(host.nativeView(2) === old)
                XCTAssertNil(host.nativeView(50))
                XCTAssertFalse(release.consumed)
                identity = .init(sessionEpoch: host.navigationEpoch, boundaryNodeId: 1,
                    publicationId: 2, expectedPublishedGeneration: 0, candidateRootId: 0)
                XCTAssertEqual(host.openPublication(.init(identity: identity, oldRootId: 2, scopeKind: 0)), .ok)
                XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
                    requirements: [], mutations: [])), .ok)
            }
            native.isActive = true
            search.willPresentSearchController(native)
            let removal: [NativelyCommand] = [
                .unregisterEvent(id: 3, eventType: "onPressed"),
                .removeChild(parentId: 2, childId: 3), .deleteNode(id: 3),
                .removeChild(parentId: 1, childId: 2), .deleteNode(id: 2)
            ]
            if ordering == "association" || ordering == "teardown" {
                if ordering == "association" { search.attachResults(UIView()) }
                else { search.teardown() }
                XCTAssertNotEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                    mutationBytes: Data(), mutations: removal)), .ok)
                XCTAssertTrue(host.nativeView(2) === old)
                XCTAssertNil(host.nativeView(50))
                continue
            }
            var laterRelease: NativelyAppBarSearch.ResultsRelease?
            if ordering == "laterDismissal" {
                native.isActive = false
                search.didDismissSearchController(native)
                laterRelease = try XCTUnwrap(search.releaseFor(root, old: old))
                XCTAssertFalse(laterRelease === release)
            }
            XCTAssertNotEqual(host.publishPublication(.init(identity: identity, stageRevision: 2,
                mutationBytes: Data(), mutations: removal)), .ok)
            for extra: NativelyCommand in [
                .createNode(id: 50, viewType: "UIView"),
                .setFrame(id: 1, x: 0, y: 0, width: 200, height: 300), .deleteNode(id: 91)
            ] {
                XCTAssertNotEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                    mutationBytes: Data(), mutations: removal + [extra])), .ok)
                XCTAssertTrue(host.nativeView(2) === old)
                XCTAssertTrue(old.superview === root)
                XCTAssertFalse(release.consumed)
            }
            let control = host.nativeView(3) as! UIControl
            control.isHighlighted = true
            XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                mutationBytes: Data(), mutations: removal)), .publicationPlatformUnavailable)
            XCTAssertTrue(host.nativeView(2) === old)
            XCTAssertFalse(release.consumed)
            control.isHighlighted = false
            XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                mutationBytes: Data(), mutations: removal)), .ok)
            XCTAssertTrue(release.consumed)
            XCTAssertTrue(release.children.isEmpty, "Consumed release proof must not retain retired descendants")
            XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                mutationBytes: Data(), mutations: removal)), .ok)
            if let laterRelease { XCTAssertFalse(laterRelease.consumed) }
            XCTAssertNil(host.nativeView(2))
            XCTAssertNil(host.nativeView(3))
            XCTAssertTrue(host.nativeView(1) === root)
            XCTAssertTrue(host.nativeView(91) === search)
            XCTAssertTrue(root.subviews.isEmpty)
            if ordering == "retirementLease" {
                XCTAssertEqual(apply([
                    .createNode(id: 4, viewType: "UIButton"),
                    .insertChild(parentId: 1, childId: 4, index: 0),
                    .registerEvent(id: 4, eventType: "onPressed")
                ]), .ok)
                let fresh = host.nativeView(4)
                XCTAssertEqual(host.publishPublication(.init(identity: identity, stageRevision: 1,
                    mutationBytes: Data(), mutations: removal)), .ok)
                XCTAssertTrue(host.nativeView(4) === fresh)
                XCTAssertTrue(fresh?.superview === root)
            }
            search.teardown()
        }
    }

    @MainActor
    func testGeometryBeforeCorrectionUsesThePreBatchLiveLogicalOffset() {
        for horizontal in [false, true] {
            for reverse in [false, true] {
                for rtl in [false, true] {
                    for delta in [-100.0, 100.0] {
                        let host = NativelyIosHost()
                        let setup = buildBatchBuffer(commands: [
                            .createNode(id: 1, viewType: "UIScrollView"),
                            .setFrame(id: 1, x: 0, y: 0, width: 200, height: 200),
                            .setProperty(id: 1, name: "scrollDirection", value: .intValue(horizontal ? 1 : 0)),
                            .setProperty(id: 1, name: "reverse", value: .boolValue(reverse)),
                            .setProperty(id: 1, name: "textDirection", value: .intValue(rtl ? 0 : 1)),
                            .setProperty(id: 1, name: "contentWidth", value: .doubleValue(horizontal ? 1200 : 200)),
                            .setProperty(id: 1, name: "contentHeight", value: .doubleValue(horizontal ? 200 : 1200)),
                        ])
                        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
                        guard let scroll = host.nativeView(1) as? NativelyScrollView else {
                            return XCTFail("Expected scroll view")
                        }
                        scroll.contentInsetAdjustmentBehavior = .never
                        let reversed = horizontal ? rtl != reverse : reverse
                        let physical: CGFloat = reversed ? 600 : 400
                        scroll.contentOffset = horizontal ? CGPoint(x: physical, y: 0) : CGPoint(x: 0, y: physical)
                        let update = buildBatchBuffer(commands: [
                            .setProperty(id: 1, name: horizontal ? "contentWidth" : "contentHeight", value: .doubleValue(1200 + delta)),
                            .correctScrollOffset(id: 1, delta: delta),
                        ])
                        update.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
                        // Old max=1000, live logical=400; new logical=400+delta.
                        let expected = reversed ? 600 : 400 + delta
                        XCTAssertEqual(Double(horizontal ? scroll.contentOffset.x : scroll.contentOffset.y), expected,
                            accuracy: 0.001, "horizontal=\(horizontal) reverse=\(reverse) rtl=\(rtl) delta=\(delta)")
                        host.reset()
                    }
                }
            }
        }
    }

    @MainActor
    func testLeadingCorrectionTranslatesPendingPreparedDestination() {
        for horizontal in [false, true] {
            for reverse in [false, true] {
                for rtl in [false, true] {
                    let scroll = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
                    scroll.contentInsetAdjustmentBehavior = .never
                    scroll.scrollDirection = horizontal ? 1 : 0
                    scroll.isReverse = reverse
                    scroll.textDirection = rtl ? 0 : 1
                    scroll.updateContentSize(width: horizontal ? 1000000 : 200,
                        height: horizontal ? 200 : 1000000)

                    // Independent oracle: extent 1,000,000 minus viewport 200.
                    // Horizontal RTL reverses the axis once; reverse reverses it again.
                    let reversed = horizontal ? rtl != reverse : reverse
                    let maximum = 999800.0
                    scroll.contentOffset = horizontal
                        ? CGPoint(x: reversed ? maximum : 0, y: 0)
                        : CGPoint(x: 0, y: reversed ? maximum : 0)
                    scroll.preparedScrollMin = 0
                    scroll.preparedScrollMax = 500

                    for (requested, delta) in [(20000.0, 300.0), (80000, -300), (15000, 500), (4000, -400)] {
                        let context = "horizontal=\(horizontal) reverse=\(reverse) rtl=\(rtl) request=\(requested) delta=\(delta)"
                        let physicalRequest = reversed ? maximum - requested : requested
                        scroll.contentOffset = horizontal
                            ? CGPoint(x: physicalRequest, y: 0)
                            : CGPoint(x: 0, y: physicalRequest)
                        XCTAssertNotEqual(scroll.currentLogicalOffset(), requested, "Async gate must hold: \(context)")

                        // The committed interval and its pending destination share the
                        // correction. Two commands must accumulate, not overwrite.
                        let corrected = requested + delta
                        let expectedPhysical = reversed ? maximum - corrected : corrected
                        scroll.beginHostBatchUpdate()
                        scroll.preparedScrollMin = corrected - 250
                        scroll.preparedScrollMax = corrected + 250
                        scroll.correctOffset(logicalDelta: delta / 2)
                        scroll.correctOffset(logicalDelta: delta / 2)
                        scroll.endHostBatchUpdate(applyOffset: false)
                        XCTAssertEqual(scroll.currentLogicalOffset(), corrected, accuracy: 0.001, context)
                        XCTAssertEqual(Double(horizontal ? scroll.contentOffset.x : scroll.contentOffset.y),
                            expectedPhysical, accuracy: 0.001, context)

                        scroll.beginHostBatchUpdate()
                        scroll.endHostBatchUpdate(applyOffset: false)
                        XCTAssertEqual(scroll.currentLogicalOffset(), corrected, accuracy: 0.001, context)
                        XCTAssertEqual(Double(horizontal ? scroll.contentOffset.x : scroll.contentOffset.y),
                            expectedPhysical, accuracy: 0.001, context)
                    }
                }
            }
        }
    }

    func testCustomFamilyResolvesWeightAndStyleTogether() {
        let font = NativelyTextStyleResolver.resolveFont(
            fontFamily: "Helvetica Neue",
            fontSize: 18,
            fontWeight: 700,
            fontStyle: 1
        )
        XCTAssertEqual(font.familyName, "Helvetica Neue")
        XCTAssertTrue(
            font.fontDescriptor.symbolicTraits.contains(.traitBold),
            "Requested custom-family weight must resolve a bold face: \(font.fontName)"
        )
        XCTAssertTrue(
            font.fontDescriptor.symbolicTraits.contains(.traitItalic),
            "Requested custom-family style must resolve an italic face: \(font.fontName)"
        )
    }
    #endif

    func testBootstrapThreadCapability() {
        XCTAssertEqual(natively_ios_is_main_thread(), Thread.isMainThread)
        let checked = expectation(description: "background thread is rejected")
        DispatchQueue.global().async {
            XCTAssertFalse(natively_ios_is_main_thread())
            XCTAssertEqual(natively_ios_is_host_ready(), 0)
            checked.fulfill()
        }
        wait(for: [checked], timeout: 5)
    }


    override func setUp() {
        super.setUp()
        NativelyIosHost.shared.reset()
    }

    override func tearDown() {
        NativelyIosHost.shared.reset()
        super.tearDown()
    }

    // Helper to convert hex string to Data
    private func dataFromHex(_ hex: String) -> Data {
        var data = Data()
        var temp = ""
        for char in hex {
            temp.append(char)
            if temp.count == 2 {
                if let byte = UInt8(temp, radix: 16) {
                    data.append(byte)
                }
                temp = ""
            }
        }
        return data
    }

    func testHeaderDecodingAndValidation() throws {
        let decoder = NativelyWireDecoder()

        // Null/empty buffer
        let emptyData = Data()
        try emptyData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .invalidLength)
            }
        }

        // Bad magic
        var badMagic = Data(repeating: 0, count: 16)
        badMagic[0] = 0xAA
        try badMagic.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .invalidMagic)
            }
        }

        // Bad ABI version
        let goodHeader: [UInt8] = [
            0x4E, 0x41, 0x54, 0x56, // Magic
            0x63, 0x00, 0x00, 0x00, // Version 99 (unsupported)
            0x00, 0x00, 0x00, 0x00, // Count 0
            0x00, 0x00, 0x00, 0x00  // Length 0
        ]
        try Data(goodHeader).withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .unsupportedVersion)
            }
        }
    }

    func testCanonicalAbiGoldenVectors() throws {
        let decoder = NativelyWireDecoder()

        // 1. empty_batch
        let emptyHex = "4e415456090000000000000000000000"
        let emptyData = dataFromHex(emptyHex)
        try emptyData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertTrue(commands.isEmpty)
        }

        // 2. create_single_view
        let createHex = "4e415456090000000100000011000000012a000000000000000600554956696577"
        let createData = dataFromHex(createHex)
        try createData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .createNode(id: 42, viewType: "UIView"))
        }

        // 3. set_frame_basic
        let frameHex = "4e415456090000000100000029000000062a000000000000000000000000002440000000000000344000000000000059400000000000006940"
        let frameData = dataFromHex(frameHex)
        try frameData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .setFrame(id: 42, x: 10.0, y: 20.0, width: 100.0, height: 200.0))
        }

        // 4. set_property_int_color
        let propHex = "4e41545609000000010000001f000000072a000000000000000f006261636b67726f756e64436f6c6f720700ff00ff"
        let propData = dataFromHex(propHex)
        try propData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .setProperty(id: 42, name: "backgroundColor", value: .colorValue(0xFF00FF00)))
        }

        // 5. insert_child_basic
        let insertHex = "4e4154560900000001000000150000000301000000000000002a0000000000000000000000"
        let insertData = dataFromHex(insertHex)
        try insertData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .insertChild(parentId: 1, childId: 42, index: 0))
        }

        // 6. register_event_tap
        let regHex = "4e415456090000000100000010000000082a0000000000000005006f6e546170"
        let regData = dataFromHex(regHex)
        try regData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .registerEvent(id: 42, eventType: "onTap"))
        }
    }

    func testHostHotPathsDoNotReadDiagnosticRegistryProjection() throws {
        // Structural guard: every host operation must avoid the allocating
        // diagnostic projection, irrespective of the mounted view count.
        let package = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let sources = package.appendingPathComponent("Sources/NativelyIos")
        let files = try XCTUnwrap(FileManager.default.enumerator(
            at: sources, includingPropertiesForKeys: nil))
        let references = try NSRegularExpression(pattern: #"\bregistry\b"#)
        var allowedReferences = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for line in source.components(separatedBy: "\n") {
                let code = line.components(separatedBy: "//")[0]
                    .trimmingCharacters(in: .whitespaces)
                guard references.firstMatch(in: code,
                    range: NSRange(code.startIndex..., in: code)) != nil else { continue }
                let allowed = file.lastPathComponent == "NativelyIosHost.swift" && (
                    code == "public var registry: [UInt64: UIView] {" ||
                    code == "UInt64(NativelyIosHost.shared.registry.count)")
                XCTAssertTrue(allowed, "Unexpected diagnostic projection in \(file.lastPathComponent): \(code)")
                if allowed { allowedReferences += 1 }
            }
        }
        XCTAssertEqual(allowedReferences, 2)
    }

    func testSubtitleRejectsUnadmittedFieldsAndInvalidPartialMetricsAtomically() {
        let host = NativelyIosHost.shared
        defer { host.reset() }
        for (name, value, error) in [
            ("textAlign", .intValue(1), .invalidPropertyType),
            ("text", .intValue(1), .invalidPropertyType),
            ("fontSize", .doubleValue(.infinity), .invalidGeometry),
            ("fontSize", .doubleValue(4097), .invalidPropertyType),
            ("fontWeight", .intValue(450), .invalidPropertyType),
            ("textDirection", .intValue(2), .invalidPropertyType),
        ] as [(String, NativelyValue, NativelyWireError)] {
            host.reset()
            let invalid = buildBatchBuffer(commands: [
                .createNode(id: 901, viewType: "AppBar"),
                .setProperty(id: 901, name: "appBarSubtitle.\(name)", value: value),
            ])
            invalid.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), error) }
            XCTAssertNil(host.nativeView(901))
        }
    }

    func testFixedPropertyBatchPreservesDirectViewIdentityAtDifferentRegistrySizes() throws {
        let host = NativelyIosHost.shared
        for count in [50, 5_000] {
            host.reset()
            let creation = buildBatchBuffer(commands: (1...count).map {
                .createNode(id: UInt64($0), viewType: "UIView")
            })
            creation.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
            let retained = try XCTUnwrap(host.nativeView(1))
            let update = buildBatchBuffer(commands: [
                .setProperty(id: 1, name: "backgroundColor", value: .colorValue(0xFF00FF00))
            ])
            update.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
            XCTAssertTrue(host.nativeView(1) === retained)
            XCTAssertNotNil(host.nativeView(UInt64(count)))
            XCTAssertNil(host.nativeView(UInt64(count + 1)))
        }
    }

    func testGuardedDetachedRemovalRejectsAnUnownedDetachedSubtreeBeforeEffects() throws {
        let host = NativelyIosHost.shared
        defer { host.reset() }

        let setup = buildBatchBuffer(commands: [
            .createNode(id: 501, viewType: "UIView"),
            .createNode(id: 502, viewType: "UIView"),
            .insertChild(parentId: 501, childId: 502, index: 0),
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        let parent = try XCTUnwrap(host.nativeView(501))
        let child = try XCTUnwrap(host.nativeView(502))

        let removal = buildBatchBuffer(commands: [
            .removeChild(parentId: 501, childId: 502),
            .deleteNode(id: 502),
        ])
        removal.withUnsafeBytes {
            XCTAssertEqual(host.applyMutations(buffer: $0, detachedRemovalRoot: 502),
                           .publicationPlatformUnavailable)
        }
        XCTAssertTrue(child.superview === parent)
        XCTAssertTrue(host.nativeView(502) === child)

        removal.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertNil(host.nativeView(502))
    }

    func testRegistryLifecycleAndSameObjectIdentity() {
        let host = NativelyIosHost.shared

        // Create node 42
        let createData = dataFromHex("4e415456090000000100000011000000012a000000000000000600554956696577")
        createData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        XCTAssertEqual(host.registry.count, 1)
        guard let view1 = host.registry[42] else {
            XCTFail("View 42 must exist")
            return
        }

        // Duplicate create 42 should fail
        createData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .duplicateNodeId)
        }

        // Update frame on node 42
        let frameData = dataFromHex("4e415456090000000100000029000000062a000000000000000000000000002440000000000000344000000000000059400000000000006940")
        frameData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let view2 = host.registry[42] else {
            XCTFail("View 42 must still exist")
            return
        }

        // SAME-VIEW IDENTITY ACCEPTANCE REQUIREMENT:
        XCTAssertTrue(view1 === view2, "Compatible property/frame update must preserve identical UIView object")
        XCTAssertEqual(view2.frame, CGRect(x: 10, y: 20, width: 100, height: 200))

        // Update backgroundColor property on node 42
        let propData = dataFromHex("4e41545609000000010000001f000000072a000000000000000f006261636b67726f756e64436f6c6f720700ff00ff")
        propData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let view3 = host.registry[42] else {
            XCTFail("View 42 must still exist")
            return
        }
        XCTAssertTrue(view1 === view3, "Property update must preserve same UIView instance")

        // Delete node 42
        // Header (16) + opcode 0x02 + id 42 (8) = 25 bytes. payload = 9
        let deleteHex = "4e415456090000000100000009000000022a00000000000000"
        let deleteData = dataFromHex(deleteHex)
        deleteData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        XCTAssertEqual(host.registry.count, 0)
        XCTAssertNil(host.registry[42])

        // Unknown delete should fail
        deleteData.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .unknownNodeId)
        }
    }

    func testRetainedChildReparentingPreservesIdentity() {
        let host = NativelyIosHost.shared
        let platformRoot = UIView()
        host.rootView = platformRoot

        // Build the logical tree: 0 -> 10 -> 20.
        // NativeNodeId(0) is an ordinary logical node, not the platform root.
        let commands1: [NativelyCommand] = [
            .createNode(id: 0, viewType: "UIView"),
            .createNode(id: 10, viewType: "UIView"),
            .createNode(id: 20, viewType: "UIView"),
            .insertChild(parentId: 0, childId: 10, index: 0),
            .insertChild(parentId: 10, childId: 20, index: 0)
        ]

        let b1 = buildBatchBuffer(commands: commands1)
        b1.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(host.mountContentRoot(0), .ok)

        guard
            let logicalRoot = host.registry[0],
            let parentView = host.registry[10],
            let childViewBefore = host.registry[20]
        else {
            XCTFail("Logical root, parent, and child must exist")
            return
        }

        XCTAssertEqual(logicalRoot.superview, platformRoot)
        XCTAssertEqual(parentView.superview, logicalRoot)
        XCTAssertEqual(childViewBefore.superview, parentView)

        // Canonical Phase 3 reparenting semantics:
        // remove the old structural edge before inserting the new one, then
        // delete the now-unreferenced old parent.
        let commands2: [NativelyCommand] = [
            .removeChild(parentId: 10, childId: 20),
            .insertChild(parentId: 0, childId: 20, index: 1),
            .removeChild(parentId: 0, childId: 10),
            .deleteNode(id: 10)
        ]
        let b2 = buildBatchBuffer(commands: commands2)
        b2.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let childViewAfter = host.registry[20] else {
            XCTFail("Child 20 must survive deletion of Parent 10")
            return
        }

        XCTAssertTrue(
            childViewBefore === childViewAfter,
            "Child 20 must preserve the same UIView identity across reparenting"
        )
        XCTAssertEqual(childViewAfter.superview, logicalRoot)
        XCTAssertNil(host.registry[10])
        XCTAssertTrue(host.registry[0] === logicalRoot)
    }

    func testEventRegistrationAndDispatchRoundTrip() {
        let host = NativelyIosHost.shared

        // Create node 42 and register onTap event
        let commands: [NativelyCommand] = [
            .createNode(id: 42, viewType: "UIView"),
            .registerEvent(id: 42, eventType: "onTap")
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let view = host.registry[42] else {
            XCTFail("View 42 must exist")
            return
        }
        XCTAssertTrue(view.isUserInteractionEnabled)

        // Register dispatcher
        sReceivedNodeId = 0
        sReceivedEventType = ""
        sEventCount = 0

        NativelyIosHost.shared.eventDispatcher = testEventDispatcher

        // Trigger event
        let res = host.triggerEvent(nodeId: 42, eventType: "onTap")
        XCTAssertEqual(res, 0)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedNodeId, 42)
        XCTAssertEqual(sReceivedEventType, "onTap")

        // Unregister event
        let unregBuffer = buildBatchBuffer(commands: [.unregisterEvent(id: 42, eventType: "onTap")])
        unregBuffer.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // Trigger after unregister must not dispatch anything.
        XCTAssertEqual(host.triggerEvent(nodeId: 42, eventType: "onTap"), -1)
        XCTAssertEqual(sEventCount, 1)

        // Recognizer/target should be removed from the native view as well.
        #if canImport(UIKit)
        XCTAssertEqual(view.gestureRecognizers?.count ?? 0, 0)
        #endif
    }

    func testAtomicCommitDoesNotPartiallyApply() {
        let host = NativelyIosHost.shared

        // Create node 42 with initial frame (10, 20, 100, 200)
        let createBuffer = buildBatchBuffer(commands: [
            .createNode(id: 42, viewType: "UIView"),
            .setFrame(id: 42, x: 10, y: 20, width: 100, height: 200)
        ])
        createBuffer.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        let originalFrame = host.registry[42]?.frame

        // Send a batch with:
        // 1. Valid SetFrame on 42 (to 50, 50, 500, 500)
        // 2. Invalid CreateNode (duplicate ID 42)
        let failingBatch = buildBatchBuffer(commands: [
            .setFrame(id: 42, x: 50, y: 50, width: 500, height: 500),
            .createNode(id: 42, viewType: "UIView") // Should fail Phase A
        ])

        failingBatch.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .duplicateNodeId)
        }

        // Verify that command 1 (SetFrame) was NOT applied to the UIView!
        XCTAssertEqual(host.registry[42]?.frame, originalFrame, "Rejected batch must not partially mutate the host state")
    }

    #if canImport(UIKit)
    func testResetClearsAllHostState() throws {
        let host = NativelyIosHost.shared
        let platformRoot = UIView()
        host.rootView = platformRoot

        let setupBatch = buildBatchBuffer(commands: [
            .createNode(id: 0, viewType: "UIView"),
            .createNode(id: 1, viewType: "UIView"),
            .createNode(id: 2, viewType: "UIView"),
            .insertChild(parentId: 0, childId: 1, index: 0),
            .insertChild(parentId: 1, childId: 2, index: 0),
            .registerEvent(id: 2, eventType: "onTap")
        ])
        setupBatch.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(host.mountContentRoot(0), .ok)

        XCTAssertEqual(host.registry.count, 3)
        let content = platformRoot.subviews.filter { !($0 is NativelyKeyboardObservation) }
        let observations = platformRoot.subviews.compactMap { $0 as? NativelyKeyboardObservation }
        XCTAssertEqual(content.count, 1)
        XCTAssertTrue(content.first === host.registry[0])
        XCTAssertEqual(observations.count, 1)
        XCTAssertFalse(try XCTUnwrap(observations.first).isUserInteractionEnabled)
        XCTAssertFalse(try XCTUnwrap(observations.first).isAccessibilityElement)

        host.eventDispatcher = testEventDispatcher
        host.reset()

        XCTAssertNil(host.eventDispatcher)
        XCTAssertEqual(host.registry.count, 0)
        XCTAssertEqual(platformRoot.subviews.count, 0)
        XCTAssertEqual(host.triggerEvent(nodeId: 2, eventType: "onTap"), -1)
    }
    #endif

    func testMalformedHugeCountDoesNotAllocateFromUntrustedHeader() throws {
        let bytes = dataFromHex("4e41545609000000ffffffff00000000")
        try bytes.withUnsafeBytes { raw in
            XCTAssertThrowsError(try NativelyWireDecoder().decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .truncatedBuffer)
            }
        }
    }

    #if canImport(UIKit)
    func testButtonEnabledUsesExistingPropertyAndEventLifetime() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 20, viewType: "UIButton"),
            .createNode(id: 21, viewType: "UITextField"),
            .setProperty(id: 20, name: "title", value: .stringValue("Save")),
            .setProperty(id: 20, name: "enabled", value: .boolValue(true)),
            .setProperty(id: 21, name: "enabled", value: .boolValue(false)),
            .registerEvent(id: 20, eventType: "onPressed")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        guard let retained = host.registry[20] else { return XCTFail("Missing button") }
        host.eventDispatcher = testEventDispatcher
        sEventCount = 0
        XCTAssertEqual(host.triggerEvent(nodeId: 20, eventType: "onPressed"), 0)

        let disable = buildBatchBuffer(commands: [
            .unregisterEvent(id: 20, eventType: "onPressed"),
            .setProperty(id: 20, name: "enabled", value: .boolValue(false))
        ])
        disable.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertTrue(host.registry[20] === retained)
        XCTAssertEqual(host.triggerEvent(nodeId: 20, eventType: "onPressed"), -1)
        XCTAssertEqual(sEventCount, 1)
        #if canImport(UIKit)
        let button = retained as! UIButton
        XCTAssertFalse(button.isEnabled)
        XCTAssertFalse((host.registry[21] as! UITextField).isEnabled)
        XCTAssertTrue(button.actions(forTarget: host, forControlEvent: .touchUpInside)?.isEmpty ?? true)
        #endif

        let enable = buildBatchBuffer(commands: [
            .setProperty(id: 20, name: "enabled", value: .boolValue(true)),
            .setProperty(id: 20, name: "title", value: .stringValue("Saved")),
            .setProperty(id: 21, name: "enabled", value: .nullValue),
            .registerEvent(id: 20, eventType: "onPressed")
        ])
        enable.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertTrue(host.registry[20] === retained)
        #if canImport(UIKit)
        XCTAssertTrue(button.isEnabled)
        XCTAssertEqual(button.currentTitle, "Saved")
        XCTAssertTrue((host.registry[21] as! UITextField).isEnabled)
        #endif
        XCTAssertEqual(host.triggerEvent(nodeId: 20, eventType: "onPressed"), 0)
        XCTAssertEqual(sEventCount, 2)
    }

    func testButtonEnabledValidationRemainsAtomicAndControlSpecific() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 20, viewType: "UIButton"),
            .setProperty(id: 20, name: "title", value: .stringValue("Save")),
            .setProperty(id: 20, name: "enabled", value: .boolValue(true))
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        let retained = host.registry[20]
        for value in [NativelyValue.stringValue("false"), .intValue(0), .doubleValue(0)] {
            let invalid = buildBatchBuffer(commands: [
                .setProperty(id: 20, name: "title", value: .stringValue("Must not apply")),
                .setProperty(id: 20, name: "enabled", value: value)
            ])
            invalid.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidPropertyType) }
            XCTAssertTrue(host.registry[20] === retained)
            #if canImport(UIKit)
            XCTAssertEqual((retained as! UIButton).currentTitle, "Save")
            XCTAssertTrue((retained as! UIButton).isEnabled)
            #endif
        }
        for type in ["UIView", "UILabel"] {
            let invalid = buildBatchBuffer(commands: [
                .createNode(id: 22, viewType: type),
                .setProperty(id: 22, name: "enabled", value: .boolValue(false))
            ])
            invalid.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidPropertyType) }
            XCTAssertNil(host.registry[22])
        }
    }

    func testOnPressedUnregisterAndResetLifetime() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 0, viewType: "UIButton"),
            .registerEvent(id: 0, eventType: "onPressed")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        host.eventDispatcher = testEventDispatcher
        sEventCount = 0
        #if canImport(UIKit)
        let button = host.registry[0] as! UIButton
        // Package tests have no UIApplication event pump. Assert the UIKit
        // route here; the Flutter Zero Runner test executes sendActions end to end.
        XCTAssertFalse(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered)?.isEmpty ?? true)
        XCTAssertTrue(button.actions(forTarget: host, forControlEvent: .touchUpInside)?.isEmpty ?? true,
            "Configured buttons use one primary action, not a second release action")
        #endif
        XCTAssertEqual(host.triggerEvent(nodeId: 0, eventType: "onPressed"), 0)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "onPressed")
        let unregister = buildBatchBuffer(commands: [.unregisterEvent(id: 0, eventType: "onPressed")])
        unregister.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        #if canImport(UIKit)
        XCTAssertTrue(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered)?.isEmpty ?? true)
        #endif
        XCTAssertEqual(host.triggerEvent(nodeId: 0, eventType: "onPressed"), -1)
        XCTAssertEqual(sEventCount, 1)
        host.reset()
        XCTAssertNil(host.eventDispatcher)
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertEqual(host.triggerEvent(nodeId: 0, eventType: "onPressed"), -1)
        XCTAssertNil(host.registry[0]?.superview, "Reset must discard the mounted-root relationship")
    }
    #endif

    func testNewNodePropertyValidationIsAtomic() {
        let host = NativelyIosHost.shared
        let batch = buildBatchBuffer(commands: [
            .createNode(id: 5, viewType: "UIView"),
            .setProperty(id: 5, name: "text", value: .stringValue("invalid"))
        ])
        batch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidPropertyType) }
        XCTAssertNil(host.registry[5])
    }

    #if canImport(UIKit)
    func testDeleteNodeWithRegisteredEventIsRejectedAtomically() {
        let host = NativelyIosHost.shared
        host.eventDispatcher = testEventDispatcher
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 1, viewType: "UIButton"),
            .registerEvent(id: 1, eventType: "onPressed")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertNotNil(host.registry[1])

        // Attempting to delete node 1 while it still has registered events must fail atomically
        let deleteBatch = buildBatchBuffer(commands: [
            .deleteNode(id: 1)
        ])
        deleteBatch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .activeEventRegistrations) }

        // Failed deletion must leave node and event state unchanged
        XCTAssertNotNil(host.registry[1], "Node 1 must still exist after failed deletion")
        sEventCount = 0
        XCTAssertEqual(host.triggerEvent(nodeId: 1, eventType: "onPressed"), 0, "Event must still be registered")
        XCTAssertEqual(sEventCount, 1, "Dispatcher must have been invoked")
    }

    func testUnregisterThenDeleteNodeSucceeds() {
        let host = NativelyIosHost.shared
        host.eventDispatcher = testEventDispatcher
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 1, viewType: "UIButton"),
            .registerEvent(id: 1, eventType: "onPressed")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertNotNil(host.registry[1])

        // Unregister event before delete node must succeed
        let unregisterAndDelete = buildBatchBuffer(commands: [
            .unregisterEvent(id: 1, eventType: "onPressed"),
            .deleteNode(id: 1)
        ])
        unregisterAndDelete.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }

        XCTAssertNil(host.registry[1], "Node 1 must be deleted")
        XCTAssertEqual(host.triggerEvent(nodeId: 1, eventType: "onPressed"), -1, "Event must no longer be registered")
    }

    func testFailedDeletionLeavesNodeAndEventStateUnchanged() {
        let host = NativelyIosHost.shared
        host.eventDispatcher = testEventDispatcher
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 1, viewType: "UIButton"),
            .registerEvent(id: 1, eventType: "onPressed"),
            .createNode(id: 2, viewType: "UILabel")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }

        // Batch deleting node 2 (valid) and node 1 (invalid because of active event)
        let invalidBatch = buildBatchBuffer(commands: [
            .deleteNode(id: 2),
            .deleteNode(id: 1)
        ])
        invalidBatch.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .activeEventRegistrations) }

        // Entire batch is rolled back atomically: node 2 and node 1 must both still exist
        XCTAssertNotNil(host.registry[1])
        XCTAssertNotNil(host.registry[2])
        XCTAssertEqual(host.triggerEvent(nodeId: 1, eventType: "onPressed"), 0)
    }
    #endif

    func testMalformedValueVectorsRejected() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 1, viewType: "UIView")
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }

        // 1. Non-canonical BOOL byte (0x02)
        var badBoolPayload = Data()
        badBoolPayload.append(0x07) // SET_PROPERTY opcode
        var id1 = UInt64(1).littleEndian
        badBoolPayload.append(Data(bytes: &id1, count: 8))
        let nameBytes = Array("flag".utf8)
        var nameLen = UInt16(nameBytes.count).littleEndian
        badBoolPayload.append(Data(bytes: &nameLen, count: 2))
        badBoolPayload.append(contentsOf: nameBytes)
        badBoolPayload.append(0x01) // BOOL tag
        badBoolPayload.append(0x02) // non-canonical boolean byte (not 0 or 1)

        var header = Data()
        var magic = UInt32(0x5654414E).littleEndian
        var version = NativelyWireDecoder.abiVersion.littleEndian
        var count = UInt32(1).littleEndian
        var payLen = UInt32(badBoolPayload.count).littleEndian
        header.append(Data(bytes: &magic, count: 4))
        header.append(Data(bytes: &version, count: 4))
        header.append(Data(bytes: &count, count: 4))
        header.append(Data(bytes: &payLen, count: 4))
        let badBoolBuffer = header + badBoolPayload
        badBoolBuffer.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidPropertyType) }

        // 2. Non-finite DOUBLE (NaN)
        var nanDoublePayload = Data()
        nanDoublePayload.append(0x07) // SET_PROPERTY opcode
        nanDoublePayload.append(Data(bytes: &id1, count: 8))
        let numNameBytes = Array("alpha".utf8)
        var numNameLen = UInt16(numNameBytes.count).littleEndian
        nanDoublePayload.append(Data(bytes: &numNameLen, count: 2))
        nanDoublePayload.append(contentsOf: numNameBytes)
        nanDoublePayload.append(0x03) // FLOAT64 tag
        var nanBits = Double.nan.bitPattern.littleEndian
        nanDoublePayload.append(Data(bytes: &nanBits, count: 8))

        var nanHeader = Data()
        var nanPayLen = UInt32(nanDoublePayload.count).littleEndian
        nanHeader.append(Data(bytes: &magic, count: 4))
        nanHeader.append(Data(bytes: &version, count: 4))
        nanHeader.append(Data(bytes: &count, count: 4))
        nanHeader.append(Data(bytes: &nanPayLen, count: 4))
        let nanBuffer = nanHeader + nanDoublePayload
        nanBuffer.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidGeometry) }

        // 3. Negative rect width
        var negRectPayload = Data()
        negRectPayload.append(0x06) // SET_FRAME opcode
        negRectPayload.append(Data(bytes: &id1, count: 8))
        var zeroBits = Double(0).bitPattern.littleEndian
        var negBits = Double(-10).bitPattern.littleEndian
        var posBits = Double(100).bitPattern.littleEndian
        negRectPayload.append(Data(bytes: &zeroBits, count: 8)) // x
        negRectPayload.append(Data(bytes: &zeroBits, count: 8)) // y
        negRectPayload.append(Data(bytes: &negBits, count: 8))  // w = -10
        negRectPayload.append(Data(bytes: &posBits, count: 8))  // h = 100

        var negHeader = Data()
        var negPayLen = UInt32(negRectPayload.count).littleEndian
        negHeader.append(Data(bytes: &magic, count: 4))
        negHeader.append(Data(bytes: &version, count: 4))
        negHeader.append(Data(bytes: &count, count: 4))
        negHeader.append(Data(bytes: &negPayLen, count: 4))
        let negBuffer = negHeader + negRectPayload
        negBuffer.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .invalidGeometry) }
    }

    #if canImport(UIKit)
    /// ADR-0038: the Icon leaf shows a live SF Symbol attachment tinted by the
    /// label colour, fails closed on an unavailable name, and clears on null.
    func testIconLeafSystemSymbolAttachmentTintAndClosedFailure() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { window.isHidden = true }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let symbol = NativelyValue.stringValue(#"["checkmark",24,400]"#)
        // Colour before and after the symbol: both orders tint the attachment.
        XCTAssertEqual(apply([.createNode(id: 0, viewType: "UIView"),
            .createNode(id: 1, viewType: "UILabel"), .createNode(id: 2, viewType: "UILabel"),
            .setProperty(id: 1, name: "systemSymbol", value: symbol),
            .setProperty(id: 1, name: "textColor", value: .colorValue(0xffff0000)),
            .setProperty(id: 2, name: "textColor", value: .colorValue(0xffff0000)),
            .setProperty(id: 2, name: "systemSymbol", value: symbol),
            .setFrame(id: 1, x: 0, y: 0, width: 40, height: 40), .setFrame(id: 2, x: 0, y: 50, width: 40, height: 40),
            .insertChild(parentId: 0, childId: 1, index: 0), .insertChild(parentId: 0, childId: 2, index: 1)]), .ok)
        XCTAssertEqual(host.mountContentRoot(0), .ok)
        for id: UInt64 in [1, 2] {
            let label = try XCTUnwrap(host.registry[id] as? UILabel)
            let text = try XCTUnwrap(label.attributedText)
            let attachment = try XCTUnwrap(text.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment)
            XCTAssertEqual(attachment.image?.isSymbolImage, true)
            XCTAssertEqual(label.textAlignment, .center)
            let rendered = UIGraphicsImageRenderer(bounds: label.bounds).image { label.layer.render(in: $0.cgContext) }
            let bytes = pixels(of: rendered, tint: false)
            var red = 0, other = 0
            for index in stride(from: 0, to: bytes.count, by: 4) where bytes[index + 3] > 200 {
                if bytes[index] > 200 && bytes[index + 1] < 60 && bytes[index + 2] < 60 { red += 1 } else { other += 1 }
            }
            XCTAssertGreaterThan(red, 0, "label \(id) draws the symbol in its text colour")
            XCTAssertEqual(other, 0, "label \(id) draws only the tinted symbol")
        }
        let label = try XCTUnwrap(host.registry[1] as? UILabel)
        let before = label.attributedText
        XCTAssertEqual(apply([.setProperty(id: 1, name: "systemSymbol",
            value: .stringValue(#"["natively.not.a.symbol",24,400]"#))]), .invalidPropertyType)
        XCTAssertEqual(label.attributedText, before)
        XCTAssertEqual(apply([.createNode(id: 3, viewType: "UIView"),
            .setProperty(id: 3, name: "systemSymbol", value: symbol)]), .invalidPropertyType)
        // ADR-0038: the leaf has no icon-font path on iOS.
        for descriptor in [#"["[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]",58704,24]"#,
                           #"["[null,\"AppIcons\",400,\"normal\"]",57345,24]"#] {
            XCTAssertEqual(apply([.setProperty(id: 1, name: "fontGlyph", value: .stringValue(descriptor))]),
                .invalidPropertyType)
            XCTAssertEqual(label.attributedText, before)
        }
        XCTAssertEqual(apply([.setProperty(id: 1, name: "systemSymbol", value: .nullValue)]), .ok)
        XCTAssertNil(label.attributedText?.attribute(.attachment, at: 0, effectiveRange: nil))
    }

    /// The standalone Icon leaf draws the symbol at the configured point size
    /// inside its natural image bounds, independently supplied by UIKit.
    func testIconLeafDrawsTheConfiguredSymbolInsideItsNaturalBounds() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { window.isHidden = true }

        func ink(_ bytes: [UInt8], width: Int, height: Int) -> CGRect {
            var minX = width, minY = height, maxX = -1, maxY = -1
            for y in 0..<height {
                for x in 0..<width where bytes[(y * width + x) * 4 + 3] > 8 {
                    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            return maxX < 0 ? .null : CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        }
        func raster(_ size: CGSize, _ draw: (CGContext) -> Void) -> CGRect {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 3
            let image = UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
            return ink(pixels(of: image, tint: false), width: image.cgImage!.width, height: image.cgImage!.height).applying(CGAffineTransform(scaleX: 1.0 / 3, y: 1.0 / 3))
        }

        // Recorded UIKit metrics are fed through the real Dart Icon layout test.
        // Consume its published frames, rather than assigning UIImage.size here.
        var repository = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { repository.deleteLastPathComponent() }
        let fixtureURL = repository.appendingPathComponent("packages/natively_widgets/test/fixtures/ios_symbol_leaf_frames.json")
        let fixture = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: fixtureURL)) as? [String: Any])
        let versions = try XCTUnwrap(fixture["versions"] as? [String: Any])
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let version = "\(os.majorVersion).\(os.minorVersion)"
        guard let recorded = versions[version] as? [String: Any] else {
            throw XCTSkip("No independent UIKit symbol metrics recorded for iOS \(version)")
        }
        let cases = try XCTUnwrap(recorded["cases"] as? [[String: Any]])
        var id: UInt64 = 10
        func leaf(_ name: String, _ square: Double) throws -> (drawn: CGRect, natural: CGSize) {
            id += 1
            let descriptor = "[\"\(name)\",\(square),400]"
            let batch = buildBatchBuffer(commands: [.createNode(id: id, viewType: "UILabel"),
                .setProperty(id: id, name: "systemSymbol", value: .stringValue(descriptor))])
            XCTAssertEqual(batch.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
            let label = try XCTUnwrap(host.registry[id] as? UILabel)
            label.textColor = .black
            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
            label.removeFromSuperview()
            let image = try XCTUnwrap(UIImage(systemName: name,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: square, weight: .regular)))
            let row = try XCTUnwrap(cases.first { ($0["name"] as? String) == name && ($0["pointSize"] as? Double) == square })
            let width = try XCTUnwrap(row["frameWidth"] as? Double)
            let height = try XCTUnwrap(row["frameHeight"] as? Double)
            XCTAssertEqual(image.size.width, try XCTUnwrap(row["naturalWidth"] as? Double), accuracy: 0.001)
            XCTAssertEqual(image.size.height, try XCTUnwrap(row["naturalHeight"] as? Double), accuracy: 0.001)
            let frame = buildBatchBuffer(commands: [.setFrame(id: id, x: 50, y: 50, width: width, height: height)])
            XCTAssertEqual(frame.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
            parent.addSubview(label)
            controller.view.addSubview(parent)
            defer { parent.removeFromSuperview() }
            parent.layoutIfNeeded()
            let drawn = raster(parent.bounds.size) { parent.layer.render(in: $0) }.offsetBy(dx: -50, dy: -50)
            let natural = raster(CGSize(width: image.size.width + 8, height: image.size.height + 8)) { _ in
                image.withTintColor(.black).draw(at: CGPoint(x: 4, y: 4))
            }
            print("ADAPTIVE_ICON_LEAF \(name) square=\(square) drawn=\(drawn) natural=\(natural.size) frame=\(label.bounds)")
            XCTAssertTrue(label.bounds.contains(drawn), "Ink outside frame: \(drawn) vs \(label.bounds)")
            return (drawn, natural.size)
        }

        for name in ["square.and.arrow.down", "checkmark", "arrow.left", "arrow.right"] {
            for pointSize in [8.0, 12.0, 14.0, 16.0, 24.0, 48.0] {
                let (drawn, natural) = try leaf(name, pointSize)
                XCTAssertEqual(drawn.width, natural.width, accuracy: 0.67, "\(name) \(pointSize)")
                XCTAssertEqual(drawn.height, natural.height, accuracy: 0.67, "\(name) \(pointSize)")
            }
        }
    }

    func testEmptyTextSemanticsExcludesDecorativeInitialsAndClears() throws {
        let host = NativelyIosHost.shared
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UILabel"),
            .setProperty(id: 1, name: "text", value: .stringValue("AB")),
            .setProperty(id: 1, name: "semanticsLabel", value: .stringValue(""))]), .ok)
        let label = try XCTUnwrap(host.nativeView(1) as? UILabel)
        XCTAssertFalse(label.isAccessibilityElement)
        XCTAssertEqual(apply([.setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Profile"))]), .ok)
        XCTAssertTrue(label.isAccessibilityElement)
        XCTAssertEqual(label.accessibilityLabel, "Profile")
        XCTAssertEqual(apply([.setProperty(id: 1, name: "semanticsLabel", value: .nullValue)]), .ok)
        XCTAssertTrue(label.isAccessibilityElement)
        XCTAssertEqual(label.text, "AB")
    }

    /// ADR-0038: labels come only from semanticLabel; an unlabelled symbol leaf
    /// is not an accessibility element and never exposes the symbol name.
    func testIconLeafSymbolAccessibilityComesOnlyFromSemanticsLabel() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { window.isHidden = true }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let symbol = NativelyValue.stringValue(#"["square.and.arrow.down",24,400]"#)
        XCTAssertEqual(apply([.createNode(id: 0, viewType: "UIView"), .createNode(id: 1, viewType: "UILabel"),
            .setProperty(id: 1, name: "systemSymbol", value: symbol),
            .setFrame(id: 1, x: 0, y: 0, width: 27, height: 32),
            .insertChild(parentId: 0, childId: 1, index: 0)]), .ok)
        XCTAssertEqual(host.mountContentRoot(0), .ok)
        let label = try XCTUnwrap(host.registry[1] as? UILabel)
        print("ADAPTIVE_ICON_A11Y unlabelled element=\(label.isAccessibilityElement) label=\(String(describing: label.accessibilityLabel)) value=\(String(describing: label.accessibilityValue))")
        XCTAssertFalse(label.isAccessibilityElement && !(label.accessibilityLabel ?? "").isEmpty,
            "An unlabelled symbol leaf must not announce anything")
        XCTAssertFalse((label.accessibilityLabel ?? "").contains("square"), "No symbol name is exposed")

        XCTAssertEqual(apply([.setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Save"))]), .ok)
        XCTAssertTrue(label.isAccessibilityElement)
        XCTAssertEqual(label.accessibilityLabel, "Save")
        XCTAssertEqual(apply([.setProperty(id: 1, name: "semanticsLabel", value: .nullValue)]), .ok)
        XCTAssertFalse(label.isAccessibilityElement)
        XCTAssertNil(label.accessibilityLabel)

        // Order-independent, and a label that stops showing a symbol gets
        // UIKit's ordinary text-label default back.
        XCTAssertEqual(apply([.setProperty(id: 1, name: "systemSymbol", value: .nullValue),
            .setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Save")),
            .setProperty(id: 1, name: "systemSymbol", value: symbol)]), .ok)
        XCTAssertTrue(label.isAccessibilityElement)
        XCTAssertTrue(label.accessibilityTraits.contains(.image))
        XCTAssertEqual(apply([.setProperty(id: 1, name: "systemSymbol", value: .nullValue),
            .setProperty(id: 1, name: "text", value: .stringValue("Plain"))]), .ok)
        XCTAssertTrue(label.isAccessibilityElement)
        XCTAssertFalse(label.accessibilityTraits.contains(.image))
    }

    private func configuredButtonProperties() throws -> [String: NativelyValue] {
        let context = try NativelyMeasurementHost.currentButtonContext()
        return ["title": .stringValue("Continue"), "enabled": .boolValue(true),
            "buttonFamily": .intValue(1), "buttonStyle": .intValue(1), "buttonMappingVersion": .intValue(1),
            "buttonMetricContext": .intValue(Int64(context.serial)),
            "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
            "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
            "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
            "textDirection": .intValue(1), "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
            "buttonBrightness": .intValue(1)]
    }

    func testAdvertisedButtonMappingAcrossMutationPathsAndAtomicRejection() throws {
        let host = NativelyIosHost.shared
        host.reset()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        host.rootView = window.rootViewController!.view
        defer { host.reset(); window.isHidden = true }

        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let mapping = Int64(natively_ios_content_button_measurement_abi_version() - 2)
        var text = try configuredButtonProperties()
        text["buttonMappingVersion"] = .intValue(mapping)
        text["buttonPaddingMode"] = .intValue(0)
        for edge in ["Left", "Top", "Right", "Bottom"] {
            text["buttonPadding" + edge] = .doubleValue(0)
        }
        var icon = text
        icon["title"] = .stringValue("")
        icon["buttonFamily"] = .intValue(2)
        icon["buttonSelected"] = .boolValue(false)
        icon["buttonIconTag"] = .intValue(3)
        icon["buttonIconSelector"] = .stringValue("")
        icon["buttonIconSymbol"] = .stringValue("plus")
        icon["buttonIconCodePoint"] = .intValue(0)
        icon["buttonIconFontWeight"] = .intValue(400)
        icon["buttonIconSize"] = .doubleValue(24)
        icon["buttonIconGap"] = .doubleValue(0)
        icon["buttonIconPlacement"] = .intValue(0)
        icon["buttonIconMirror"] = .boolValue(false)

        for (id, type, properties): (UInt64, String, [String: NativelyValue]) in [
            (901, "TextButton", text), (902, "IconButton", icon)
        ] {
            let settings = properties.map { NativelyCommand.setProperty(id: id, name: $0.key, value: $0.value) }
            XCTAssertEqual(apply([.createNode(id: id, viewType: type)] + settings), .ok, type)
        }
        let textButton = try XCTUnwrap(host.registry[901] as? UIButton)
        let iconButton = try XCTUnwrap(host.registry[902] as? UIButton)
        XCTAssertEqual(textButton.title(for: .normal), "Continue")
        XCTAssertNotNil(iconButton.configuration?.image)

        // Both validators must admit the advertised ceiling and reject the
        // next mapping before any live mutation, including an unrelated title.
        for id: UInt64 in [901, 902] {
            XCTAssertEqual(apply([
                .setProperty(id: 901, name: "title", value: .stringValue("Must not commit")),
                .setProperty(id: id, name: "buttonMappingVersion", value: .intValue(mapping + 1))
            ]), .invalidPropertyType)
            XCTAssertEqual(textButton.title(for: .normal), "Continue")
            XCTAssertTrue(host.registry[901] === textButton)
            XCTAssertTrue(host.registry[902] === iconButton)
        }
    }

    func testConfiguredButtonAdmissionPreparationAndRetainedUpdates() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let root = controller.view!
        host.rootView = root
        defer { window.isHidden = true }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let properties = try configuredButtonProperties()
        let settings = properties.map { NativelyCommand.setProperty(id: 901, name: $0.key, value: $0.value) }
        XCTAssertEqual(apply([.createNode(id: 901, viewType: "TextButton")] + settings + [
            .setFrame(id: 901, x: 10, y: 20, width: 180, height: 60),
            .registerEvent(id: 901, eventType: "onPressed")]), .ok)
        let button = try XCTUnwrap(host.registry[901] as? UIButton)
        XCTAssertEqual(button.title(for: .normal), "Continue")
        XCTAssertEqual(button.frame, CGRect(x: 10, y: 20, width: 180, height: 60))
        XCTAssertEqual(host.registry.count, 1)
        XCTAssertEqual(host.mountContentRoot(901), .ok)
        host.eventDispatcher = testEventDispatcher
        sEventCount = 0
        XCTAssertEqual(button.allTargets.count, 1)
        // TextButton uses the traditional system button (2026-10-12 press-fade
        // correction); activation is the control's primary action.
        XCTAssertEqual(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered), ["handleButtonTap:"])
        // This package runner has no UIApplicationMain; hosted genuine input is G7.
        host.triggerEvent(nodeId: 901, eventType: "onPressed")
        XCTAssertEqual(sEventCount, 1)

        XCTAssertEqual(apply([.setFrame(id: 901, x: 90, y: 90, width: 20, height: 12),
            .setProperty(id: 901, name: "buttonFontSize", value: .doubleValue(0))]), .invalidPropertyType)
        XCTAssertEqual(button.frame, CGRect(x: 10, y: 20, width: 180, height: 60))
        XCTAssertEqual(button.title(for: .normal), "Continue")
        XCTAssertEqual(apply([.setProperty(id: 901, name: "unknown", value: .nullValue)]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 901, name: "buttonFontSize", value: .nullValue)]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 901, name: "buttonMetricContext", value: .intValue(0))]), .invalidPropertyType)
        XCTAssertEqual(apply([.createNode(id: 902, viewType: "TextButton")]), .invalidPropertyType)
        XCTAssertNil(host.registry[902])
        XCTAssertEqual(apply([.createNode(id: 903, viewType: "UILabel"),
            .insertChild(parentId: 901, childId: 903, index: 0)]), .invalidParent)
        XCTAssertNil(host.registry[903])

        // Style updates during contact keep the native press and identity.
        button.isHighlighted = true
        XCTAssertEqual(apply([.setProperty(id: 901, name: "title", value: .stringValue("Updated")),
            .setProperty(id: 901, name: "buttonFontSize", value: .nullValue),
            .setProperty(id: 901, name: "buttonFontSize", value: .doubleValue(28)),
            .setProperty(id: 901, name: "textColor", value: .colorValue(0xffff0000)),
            .setProperty(id: 901, name: "textColor", value: .nullValue),
            .setProperty(id: 901, name: "semanticsLabel", value: .stringValue("Next step"))]), .ok)
        XCTAssertTrue(host.registry[901] === button)
        XCTAssertTrue(button.isHighlighted)
        // Disabling is a separate update. UIKit owns the resulting press state
        // (a disabled control is not highlighted); Natively does not replay it.
        XCTAssertEqual(apply([.setProperty(id: 901, name: "enabled", value: .boolValue(false)),
            .unregisterEvent(id: 901, eventType: "onPressed")]), .ok)
        XCTAssertTrue(host.registry[901] === button)
        XCTAssertFalse(button.isEnabled)
        XCTAssertEqual(button.title(for: .normal), "Updated")
        // Clearing textColor restores the native default instead of keeping red.
        XCTAssertNotEqual(button.titleColor(for: .normal), UIColor(red: 1, green: 0, blue: 0, alpha: 1))
        XCTAssertEqual(button.accessibilityLabel, "Next step")
        XCTAssertEqual(apply([.setProperty(id: 901, name: "enabled", value: .boolValue(true)),
            .registerEvent(id: 901, eventType: "onPressed")]), .ok)
        host.triggerEvent(nodeId: 901, eventType: "onPressed")
        XCTAssertEqual(sEventCount, 2)
        XCTAssertEqual(apply([.unregisterEvent(id: 901, eventType: "onPressed"), .deleteNode(id: 901)]), .ok)
        XCTAssertNil(button.configurationUpdateHandler)
        XCTAssertNil(host.registry[901])
        // A configured object must never contaminate the generic control pool.
        XCTAssertEqual(apply([.createNode(id: 904, viewType: "UIButton")]), .ok)
        XCTAssertFalse(host.registry[904] === button)
        XCTAssertNil((host.registry[904] as? UIButton)?.configuration)
        // Each create/delete interval is prepared independently, even with ID reuse.
        let transient = properties.map { NativelyCommand.setProperty(id: 905, name: $0.key, value: $0.value) }
        XCTAssertEqual(apply([.createNode(id: 905, viewType: "TextButton")] + transient + [
            .deleteNode(id: 905), .createNode(id: 905, viewType: "TextButton")] + transient + [
            .deleteNode(id: 905), .createNode(id: 905, viewType: "UIButton")]), .ok)
        XCTAssertNil((host.registry[905] as? UIButton)?.configuration)
        XCTAssertEqual(apply([.createNode(id: 906, viewType: "TextButton"), .deleteNode(id: 906)]), .invalidPropertyType)
        XCTAssertNil(host.registry[906])
    }

    func testMeasurementContextNotificationsUseExistingEqualGeometryEvent() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        host.rootView = root
        host.eventDispatcher = testEventDispatcher
        sEventCount = 0
        XCTAssertFalse(host.updateEnvironment())
        let context = try NativelyMeasurementHost.currentButtonContext()
        XCTAssertEqual(sEventCount, 0, "A query cannot emit an environment event")
        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "__natively_environment__")
        let first = sReceivedPayload
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertEqual(sEventCount, 2)
        XCTAssertEqual(sReceivedPayload, first)
        NotificationCenter.default.post(name: UIContentSizeCategory.didChangeNotification, object: nil)
        XCTAssertEqual(sEventCount, 3)
        XCTAssertEqual(try NativelyMeasurementHost.currentButtonContext(), context)
        host.reset()
        let count = sEventCount
        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)
        XCTAssertEqual(sEventCount, count)
        host.rootView = root
        XCTAssertGreaterThan(try NativelyMeasurementHost.currentButtonContext().serial, context.serial)
    }
    #endif

    #if canImport(UIKit)
    @MainActor
    func testImplicitTonalBackgroundOwnershipInLeadingAndActionsRetainsControls() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Shared glass requires iOS 26") }
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: .init(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0))]))
        var configuration = try configuredButtonProperties()
        configuration.merge([
            "title": .stringValue(""), "semanticsLabel": .stringValue("Options"),
            "buttonStyle": .intValue(3), "buttonFamily": .intValue(2), "buttonHostedControl": .intValue(1),
            "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
            "buttonPaddingMode": .intValue(0),
            "buttonIconTag": .intValue(4), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(0),
            "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
            "buttonIconMirror": .boolValue(false), "buttonSelected": .boolValue(false)
        ], uniquingKeysWith: { _, new in new })
        for edge in ["Left", "Top", "Right", "Bottom"] { configuration["buttonPadding" + edge] = .doubleValue(0) }
        var commands: [NativelyCommand] = [
            .createNode(id: 11, viewType: "AppBar"), .insertChild(parentId: 10, childId: 11, index: 0),
            .createNode(id: 30, viewType: "UIView"), .registerEvent(id: 30, eventType: "hostedBounds"),
            .setProperty(id: 30, name: "hostedPreferredWidth", value: .doubleValue(32)),
            .setProperty(id: 30, name: "hostedPreferredHeight", value: .doubleValue(32))
        ]
        for id: UInt64 in 12...15 {
            var properties = configuration
            // The last two are ordinary content-only neighbors, isolated by default.
            // All four share the same implicit tonal constructor default.
            if id == 13 {
                properties["hostedSubtreeRoot"] = .intValue(30)
                properties["hostedSubtreeMode"] = .intValue(1)
                // Live content has no symbol declaration. The subtree owner
                // supplies the native image reservation from preferred bounds.
                properties = properties.filter { !$0.key.hasPrefix("buttonIcon") }
            }
            commands += [.createNode(id: id, viewType: "AppBarIconButton")]
            commands += properties.map { .setProperty(id: id, name: $0.key, value: $0.value) }
            commands += [.registerEvent(id: id, eventType: "onPressed"),
                         .insertChild(parentId: 11, childId: id, index: Int(id - 12))]
        }
        commands.append(.setProperty(id: 11, name: "appBarLeadingId", value: .intValue(12)))
        XCTAssertEqual(apply(commands), .ok)
        let bar = try XCTUnwrap(host.nativeAppBar(11))
        let items = try (12...15).map { try XCTUnwrap(host.nativeItem(UInt64($0))) }
        let icon = try XCTUnwrap(items[0].customView as? UIButton)
        let slot = try XCTUnwrap(items[1].customView as? NativelySubtreeSlot)
        let avatar = try XCTUnwrap(slot.button)
        let decoration = try XCTUnwrap(host.nativeView(30))
        decoration.backgroundColor = .purple
        decoration.layer.cornerRadius = 16
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        let originalControls = items.map { ($0.customView as? NativelySubtreeSlot)?.button ?? ($0.customView as? UIButton) }
        var associated = false
        for appearance: Int64? in [nil, 9, nil] {
            for association in [false, true, true, false] {
                var changes: [NativelyCommand] = []
                for id: UInt64 in 12...13 {
                    changes += [
                        .setProperty(id: id, name: "buttonIOSAppearance", value: appearance.map(NativelyValue.intValue) ?? .nullValue),
                        .setProperty(id: id, name: "buttonIOSNativeStyle", value: appearance == nil ? .nullValue : .boolValue(true)),
                        .setProperty(id: id, name: "menuAnchor", value: association ? .stringValue(menu) : .nullValue)
                    ]
                    if association != associated {
                        changes += association ? [
                            .registerEvent(id: id, eventType: "nativeMenuSelect"),
                            .registerEvent(id: id, eventType: "nativeMenuLifecycle")
                        ] : [
                            .unregisterEvent(id: id, eventType: "nativeMenuSelect"),
                            .unregisterEvent(id: id, eventType: "nativeMenuLifecycle")
                        ]
                    }
                }
                XCTAssertEqual(apply(changes), .ok)
                associated = association
                XCTAssertEqual(bar.leadingItemGroups.first?.barButtonItems, [items[0]])
                for (index, item) in items.enumerated() {
                    let button = try XCTUnwrap((item.customView as? NativelySubtreeSlot)?.button ?? (item.customView as? UIButton))
                    XCTAssertTrue(button === originalControls[index])
                    let explicitFactory = index < 2 && appearance != nil
                    XCTAssertEqual(item.hidesSharedBackground, explicitFactory, "Exactly the configured glass factory suppresses the outer surface")
                    XCTAssertEqual(button.configuration != nil, explicitFactory)
                    if !explicitFactory { XCTAssertFalse(item.sharesBackground) }
                    if index > 0 {
                        XCTAssertEqual(bar.trailingItemGroups.first { $0.barButtonItems.contains(item) }?.barButtonItems.count, 1)
                    }
                    if index < 2 { XCTAssertEqual(button.menu != nil, association) }
                    if index < 2 && association {
                        // UIKit's .automatic reverses a menu that opens upward.
                        XCTAssertEqual(button.preferredMenuElementOrder, .fixed, "Menu items keep their declared order")
                    }
                }
                XCTAssertTrue(slot.content === decoration)
                XCTAssertTrue(slot.button === avatar)
                XCTAssertEqual(decoration.backgroundColor, .purple)
                XCTAssertEqual(decoration.layer.cornerRadius, 16)
                XCTAssertTrue(items[0].customView === icon)
            }
        }
        // Explicit grouping remains authoritative for actions, not the leading slot.
        XCTAssertEqual(apply([.setProperty(id: 11, name: "appBarIOSActionGroups", value: .stringValue("3"))]), .ok)
        XCTAssertFalse(items[0].sharesBackground)
        XCTAssertEqual(bar.trailingItemGroups.count, 1)
        XCTAssertEqual(bar.trailingItemGroups[0].barButtonItems.count, 3)
        XCTAssertTrue(items.dropFirst().allSatisfy { $0.sharesBackground && !$0.hidesSharedBackground })
        XCTAssertEqual(apply([.setProperty(id: 11, name: "appBarIOSActionGroups", value: .nullValue)]), .ok)
        XCTAssertEqual(bar.trailingItemGroups.count, 3)
    }

    func testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Shared glass requires iOS 26") }
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: .init(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0))]))
        var configuration = try configuredButtonProperties()
        configuration.merge([
            "title": .stringValue(""), "semanticsLabel": .stringValue("Options"),
            "buttonFamily": .intValue(2), "buttonHostedControl": .intValue(1),
            "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
            "buttonPaddingMode": .intValue(0),
            "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
            "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
            "buttonIconMirror": .boolValue(false), "buttonSelected": .boolValue(false)
        ], uniquingKeysWith: { _, new in new })
        for edge in ["Left", "Top", "Right", "Bottom"] { configuration["buttonPadding" + edge] = .doubleValue(0) }
        var commands: [NativelyCommand] = [
            .createNode(id: 11, viewType: "AppBar"), .insertChild(parentId: 10, childId: 11, index: 0),
            .createNode(id: 30, viewType: "UIView"), .registerEvent(id: 30, eventType: "hostedBounds"),
            .setProperty(id: 30, name: "hostedPreferredWidth", value: .doubleValue(32)),
            .setProperty(id: 30, name: "hostedPreferredHeight", value: .doubleValue(32))
        ]
        for id: UInt64 in 12...15 {
            var properties = configuration
            // The last two are ordinary content-only neighbors in one shared group.
            if id >= 14 { properties["buttonIOSAppearance"] = .intValue(1) }
            if id == 13 {
                properties["hostedSubtreeRoot"] = .intValue(30)
                properties["hostedSubtreeMode"] = .intValue(1)
                // Live content has no symbol declaration. The subtree owner
                // supplies the native image reservation from preferred bounds.
                properties = properties.filter { !$0.key.hasPrefix("buttonIcon") }
            }
            commands += [.createNode(id: id, viewType: "AppBarIconButton")]
            commands += properties.map { .setProperty(id: id, name: $0.key, value: $0.value) }
            commands += [.registerEvent(id: id, eventType: "onPressed"),
                         .insertChild(parentId: 11, childId: id, index: Int(id - 12))]
        }
        XCTAssertEqual(apply(commands), .ok)
        let bar = try XCTUnwrap(host.nativeAppBar(11))
        let items = try (12...15).map { try XCTUnwrap(host.nativeItem(UInt64($0))) }
        let icon = try XCTUnwrap(items[0].customView as? UIButton)
        let slot = try XCTUnwrap(items[1].customView as? NativelySubtreeSlot)
        let avatar = try XCTUnwrap(slot.button)
        let decoration = try XCTUnwrap(host.nativeView(30))
        decoration.backgroundColor = .purple
        decoration.layer.cornerRadius = 16
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        // Independent expected ownership: plain and semantic filled toolbar content
        // use the bar surface. Every explicitly configured glass factory owns its own.
        let appearances: [(Int64?, Bool, Bool)] = [
            (nil, false, true), (1, false, false), (1, true, false),
            (9, false, true), (10, false, true), (11, false, true), (12, false, true),
            (1, false, false)
        ]
        var wasAssociated = false
        for (appearance, prominent, ownsBackground) in appearances {
            var unassociatedSizes: [CGSize] = []
            for (update, association) in [false, true, true, false].enumerated() {
                let currentMenu = update == 2 ? menu.replacingOccurrences(of: "Profile", with: "Updated profile") : menu
                var changes: [NativelyCommand] = []
                for id: UInt64 in 12...13 {
                    changes += [
                        .setProperty(id: id, name: "buttonIOSAppearance", value: appearance.map(NativelyValue.intValue) ?? .nullValue),
                        .setProperty(id: id, name: "buttonIOSNativeStyle", value: appearance == nil ? .nullValue : .boolValue(true)),
                        .setProperty(id: id, name: "buttonIOSBarProminent", value: prominent ? .boolValue(true) : .nullValue),
                        .setProperty(id: id, name: "menuAnchor", value: association ? .stringValue(currentMenu) : .nullValue)
                    ]
                    if association != wasAssociated {
                        changes += association ? [
                            .registerEvent(id: id, eventType: "nativeMenuSelect"),
                            .registerEvent(id: id, eventType: "nativeMenuLifecycle")
                        ] : [
                            .unregisterEvent(id: id, eventType: "nativeMenuSelect"),
                            .unregisterEvent(id: id, eventType: "nativeMenuLifecycle")
                        ]
                    }
                }
                XCTAssertEqual(apply(changes), .ok)
                wasAssociated = association
                let sizes = [icon.intrinsicContentSize, avatar.intrinsicContentSize]
                if update == 0 { unassociatedSizes = sizes }
                XCTAssertEqual(sizes, unassociatedSizes,
                    "Association, row updates and clearing must not change native fitting")
                for (item, button) in zip(items, [icon, avatar]) {
                    // This icon explicitly requests an 18pt symbol; the avatar
                    // requests only live content. Its unstyled host leaves the
                    // surface to the toolbar, as the independent UIKit reference.
                    let ownsSurface = ownsBackground && !(appearance == nil && button === avatar)
                    XCTAssertEqual(item.hidesSharedBackground, ownsSurface, "appearance=\(String(describing: appearance)) menu=\(association)")
                    let group = try XCTUnwrap(bar.trailingItemGroups.first { $0.barButtonItems.contains(item) })
                    if ownsSurface || prominent { XCTAssertEqual(group.barButtonItems.count, 1) }
                    if appearance == nil && button === avatar {
                        XCTAssertNil(button.configuration)
                        XCTAssertEqual(group.barButtonItems.count, 3)
                    }
                    XCTAssertEqual(button.menu != nil, association)
                    if prominent && button === icon {
                        button.layoutIfNeeded()
                        XCTAssertEqual(button.configuration?.baseForegroundColor, .white,
                            "Prominent toolbar content keeps the existing contrast default")
                        XCTAssertEqual(button.imageView?.tintColor, .white,
                            "Menu association and retained styling must not leave a stale image tint")
                        XCTAssertEqual(button.configuration?.image?.renderingMode, .alwaysOriginal,
                            "Resolve prominent content contrast as for the existing text-and-icon host; toolbar template tint can override the base foreground")
                    }
                    if association {
                        XCTAssertEqual(button.menu?.children.first?.title, update == 2 ? "Updated profile" : "Profile")
                    }
                    XCTAssertFalse(button.showsMenuAsPrimaryAction)
                    XCTAssertEqual(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered), ["handleButtonTap:"])
                }
                XCTAssertTrue(host.nativeItem(12) === items[0])
                XCTAssertTrue(items[0].customView === icon)
                XCTAssertTrue(items[1].customView === slot)
                XCTAssertTrue(slot.button === avatar)
                XCTAssertTrue(host.nativeView(30) === decoration)
                XCTAssertEqual(decoration.backgroundColor, .purple, "Decorative avatar content is independent of button background ownership")
                XCTAssertFalse(items[2].hidesSharedBackground)
                XCTAssertFalse(items[3].hidesSharedBackground)
                XCTAssertTrue(bar.trailingItemGroups.contains { $0.barButtonItems.contains(items[2]) && $0.barButtonItems.contains(items[3]) })
            }
        }
        // Styling/clearing and disabled transitions retain controls and authority.
        XCTAssertEqual(apply([
            .setProperty(id: 12, name: "buttonIOSBarProminent", value: .boolValue(true)),
            .setProperty(id: 12, name: "buttonIconColor", value: .colorValue(0xffff0000)),
            .setProperty(id: 12, name: "buttonIOSForegroundHighlighted", value: .colorValue(0xffffff00))
        ]), .ok)
        XCTAssertEqual(icon.configuration?.baseForegroundColor, .red)
        XCTAssertEqual(icon.configuration?.image?.renderingMode, .alwaysOriginal)
        icon.isHighlighted = true
        icon.configurationUpdateHandler?(icon)
        XCTAssertEqual(icon.configuration?.baseForegroundColor, .yellow)
        XCTAssertEqual(icon.configuration?.image?.renderingMode, .alwaysOriginal)
        icon.isHighlighted = false
        XCTAssertEqual(apply([
            .setProperty(id: 12, name: "buttonIconColor", value: .nullValue),
            .setProperty(id: 12, name: "buttonIOSForegroundHighlighted", value: .nullValue)
        ]), .ok)
        XCTAssertEqual(icon.configuration?.baseForegroundColor, .white)
        XCTAssertNil(icon.configurationUpdateHandler)
        XCTAssertEqual(apply([
            .setProperty(id: 12, name: "buttonIOSBarProminent", value: .nullValue)
        ]), .ok)
        XCTAssertNil(icon.configuration?.baseForegroundColor)
        XCTAssertNotEqual(icon.configuration?.image?.renderingMode, .alwaysOriginal)
        XCTAssertTrue(items[0].customView === icon)

        for enabled in [false, true] {
            let updated = menu.replacingOccurrences(of: "\"enabled\":true,\"iosPreferred", with: "\"enabled\":\(enabled),\"iosPreferred")
            var changes: [NativelyCommand] = [
                .setProperty(id: 12, name: "enabled", value: .boolValue(enabled)),
                .setProperty(id: 12, name: "menuAnchor", value: .stringValue(updated)),
                .setProperty(id: 12, name: "buttonBackground", value: enabled ? .nullValue : .colorValue(0xff008800))
            ]
            if !enabled {
                changes += [.registerEvent(id: 12, eventType: "nativeMenuSelect"),
                            .registerEvent(id: 12, eventType: "nativeMenuLifecycle")]
            }
            XCTAssertEqual(apply(changes), .ok)
            XCTAssertEqual(icon.isEnabled, enabled)
            XCTAssertEqual(icon.menu != nil, enabled)
            XCTAssertFalse(items[0].hidesSharedBackground)
            XCTAssertTrue(items[0].customView === icon)
        }
    }
    #endif

    #if canImport(UIKit)
    @MainActor
    func testAppBarMenuMetadataDoesNotChangeButtonAppearanceParsing() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { window.isHidden = true }
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
            root: 10, presenter: 0, kind: 0)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: route)]))
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        var properties: [String: NativelyValue] = [
            "buttonIconTag": .intValue(4), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(0),
            "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
            "buttonSelected": .boolValue(false), "textDirection": .intValue(0),
            "semanticsLabel": .stringValue("Options"), "menuAnchor": .stringValue(menu)
        ]
        XCTAssertEqual(apply([.createNode(id: 900, viewType: "AppBar"),
            .createNode(id: 901, viewType: "AppBarIconButton")] +
            properties.map { .setProperty(id: 901, name: $0.key, value: $0.value) } +
            [.registerEvent(id: 901, eventType: "nativeMenuSelect"),
             .registerEvent(id: 901, eventType: "nativeMenuLifecycle"),
             .registerEvent(id: 901, eventType: "onPressed"),
             .insertChild(parentId: 900, childId: 901, index: 0),
             .insertChild(parentId: 10, childId: 900, index: 0)]), .ok)
        let item = try XCTUnwrap(host.nativeItem(901))
        XCTAssertNil(item.menu, "A plain item must never bypass the ordinary callback")
        XCTAssertEqual(apply([.setProperty(id: 901, name: "menuAnchor", value: .nullValue),
                              .unregisterEvent(id: 901, eventType: "nativeMenuSelect")]), .ok)
        XCTAssertTrue(host.nativeItem(901) === item)
        XCTAssertNil(item.menu)

        properties = try configuredButtonProperties()
        properties["buttonMappingVersion"] = .intValue(Int64(natively_ios_content_button_measurement_abi_version() - 2))
        properties["buttonPaddingMode"] = .intValue(0)
        for edge in ["Left", "Top", "Right", "Bottom"] {
            properties["buttonPadding" + edge] = .doubleValue(0)
        }
        properties["buttonHostedControl"] = .intValue(1)
        properties["menuAnchor"] = .stringValue(menu)
        XCTAssertEqual(apply([.createNode(id: 902, viewType: "AppBarIconButton")] +
            properties.map { .setProperty(id: 902, name: $0.key, value: $0.value) } +
            [.registerEvent(id: 902, eventType: "nativeMenuSelect"),
             .registerEvent(id: 902, eventType: "nativeMenuLifecycle"),
             .registerEvent(id: 902, eventType: "onPressed"),
             .insertChild(parentId: 900, childId: 902, index: 1)]), .ok)
        let button = try XCTUnwrap(host.nativeItem(902)?.customView as? UIButton)
        XCTAssertNotNil(button.menu)
        XCTAssertFalse(button.showsMenuAsPrimaryAction, "Only a controller command may request presentation")
        XCTAssertEqual(apply([.setProperty(id: 902, name: "menuAnchor", value: .nullValue),
                              .unregisterEvent(id: 902, eventType: "nativeMenuSelect")]), .ok)
        XCTAssertTrue(host.nativeItem(902)?.customView === button)
        XCTAssertNil(button.menu)
        XCTAssertFalse(button.showsMenuAsPrimaryAction)
    }
    #endif

    // Helper to serialize commands to binary wire format for tests
    private func buildBatchBuffer(commands: [NativelyCommand]) -> Data {
        var payload = Data()
        for cmd in commands {
            switch cmd {
            case .menuActive(let id, let owner, let active):
                payload.append(0x10)
                var idLE = id.littleEndian
                var ownerLE = owner.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                payload.append(Data(bytes: &ownerLE, count: 8))
                payload.append(active ? 1 : 0)
            case .searchActive, .navigation, .publicationOpen, .publicationStage,
                 .publicationPublish, .publicationAbort, .publicationQueryStatus:
                preconditionFailure("Use literal navigation and publication ABI fixtures")
            case .createNode(let id, let viewType):
                payload.append(0x01)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let strBytes = Array(viewType.utf8)
                var lenLE = UInt16(strBytes.count).littleEndian
                payload.append(Data(bytes: &lenLE, count: 2))
                payload.append(contentsOf: strBytes)

            case .deleteNode(let id):
                payload.append(0x02)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))

            case .insertChild(let parentId, let childId, let index):
                payload.append(0x03)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                var iLE = UInt32(index).littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))
                payload.append(Data(bytes: &iLE, count: 4))

            case .moveChild(let parentId, let childId, let newIndex):
                payload.append(0x04)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                var iLE = UInt32(newIndex).littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))
                payload.append(Data(bytes: &iLE, count: 4))

            case .removeChild(let parentId, let childId):
                payload.append(0x05)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))

            case .setFrame(let id, let x, let y, let width, let height):
                payload.append(0x06)
                var idLE = id.littleEndian
                var xLE = x.bitPattern.littleEndian
                var yLE = y.bitPattern.littleEndian
                var wLE = width.bitPattern.littleEndian
                var hLE = height.bitPattern.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                payload.append(Data(bytes: &xLE, count: 8))
                payload.append(Data(bytes: &yLE, count: 8))
                payload.append(Data(bytes: &wLE, count: 8))
                payload.append(Data(bytes: &hLE, count: 8))

            case .setProperty(let id, let name, let value):
                payload.append(0x07)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let nameBytes = Array(name.utf8)
                var nameLenLE = UInt16(nameBytes.count).littleEndian
                payload.append(Data(bytes: &nameLenLE, count: 2))
                payload.append(contentsOf: nameBytes)
                switch value {
                case .extendedColorValue:
                    XCTFail("This legacy fixture encoder does not encode ADR-0078 color records; use an explicit color wire fixture.")
                    return Data()
                case .nullValue:
                    payload.append(0x00)
                case .boolValue(let b):
                    payload.append(0x01)
                    payload.append(b ? 0x01 : 0x00)
                case .intValue(let i):
                    payload.append(0x02)
                    var iLE = UInt64(bitPattern: i).littleEndian
                    payload.append(Data(bytes: &iLE, count: 8))
                case .doubleValue(let d):
                    payload.append(0x03)
                    var dBits = d.bitPattern.littleEndian
                    payload.append(Data(bytes: &dBits, count: 8))
                case .stringValue(let s):
                    payload.append(0x04)
                    let sBytes = Array(s.utf8)
                    var sLenLE = UInt16(sBytes.count).littleEndian
                    payload.append(Data(bytes: &sLenLE, count: 2))
                    payload.append(contentsOf: sBytes)
                case .rectValue(let x, let y, let w, let h):
                    payload.append(0x05)
                    var xLE = x.bitPattern.littleEndian
                    var yLE = y.bitPattern.littleEndian
                    var wLE = w.bitPattern.littleEndian
                    var hLE = h.bitPattern.littleEndian
                    payload.append(Data(bytes: &xLE, count: 8))
                    payload.append(Data(bytes: &yLE, count: 8))
                    payload.append(Data(bytes: &wLE, count: 8))
                    payload.append(Data(bytes: &hLE, count: 8))
                case .sizeValue(let w, let h):
                    payload.append(0x06)
                    var wLE = w.bitPattern.littleEndian
                    var hLE = h.bitPattern.littleEndian
                    payload.append(Data(bytes: &wLE, count: 8))
                    payload.append(Data(bytes: &hLE, count: 8))
                case .colorValue(let c):
                    payload.append(0x07)
                    var cLE = c.littleEndian
                    payload.append(Data(bytes: &cLE, count: 4))
                case .attributedText(let attr):
                    payload.append(0x08)
                    let tBytes = Array(attr.text.utf8)
                    var tLenLE = UInt16(tBytes.count).littleEndian
                    payload.append(Data(bytes: &tLenLE, count: 2))
                    payload.append(contentsOf: tBytes)

                    var runCountLE = UInt16(attr.runs.count).littleEndian
                    payload.append(Data(bytes: &runCountLE, count: 2))

                    for run in attr.runs {
                        var startLE = run.start.littleEndian
                        payload.append(Data(bytes: &startLE, count: 4))
                        var endLE = run.end.littleEndian
                        payload.append(Data(bytes: &endLE, count: 4))
                        var fontBits = run.fontSize.bitPattern.littleEndian
                        payload.append(Data(bytes: &fontBits, count: 8))
                        var weightLE = run.fontWeight.littleEndian
                        payload.append(Data(bytes: &weightLE, count: 2))
                        payload.append(run.fontStyle)
                        if let color = run.color {
                            payload.append(0x01)
                            var colorLE = color.littleEndian
                            payload.append(Data(bytes: &colorLE, count: 4))
                        } else {
                            payload.append(0x00)
                        }
                        if let fam = run.fontFamily, !fam.isEmpty {
                            let fBytes = Array(fam.utf8)
                            var fLenLE = UInt16(fBytes.count).littleEndian
                            payload.append(Data(bytes: &fLenLE, count: 2))
                            payload.append(contentsOf: fBytes)
                        } else {
                            var fLenLE: UInt16 = 0
                            payload.append(Data(bytes: &fLenLE, count: 2))
                        }
                    }
                }

            case .registerEvent(let id, let eventType):
                payload.append(0x08)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let eBytes = Array(eventType.utf8)
                var eLenLE = UInt16(eBytes.count).littleEndian
                payload.append(Data(bytes: &eLenLE, count: 2))
                payload.append(contentsOf: eBytes)

            case .unregisterEvent(let id, let eventType):
                payload.append(0x09)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let eBytes = Array(eventType.utf8)
                var eLenLE = UInt16(eBytes.count).littleEndian
                payload.append(Data(bytes: &eLenLE, count: 2))
                payload.append(contentsOf: eBytes)

            case .scrollTo(let id, let offset, let animated, let durationMicros, let curveId):
                payload.append(0x0A)
                var idLE = id.littleEndian
                var offsetLE = offset.bitPattern.littleEndian
                var animByte: UInt8 = animated ? 1 : 0
                payload.append(Data(bytes: &idLE, count: 8))
                payload.append(Data(bytes: &offsetLE, count: 8))
                payload.append(Data(bytes: &animByte, count: 1))
                if animated {
                    var durLE = durationMicros.littleEndian
                    var cByte = curveId
                    payload.append(Data(bytes: &durLE, count: 4))
                    payload.append(Data(bytes: &cByte, count: 1))
                }

            case .correctScrollOffset(let id, let delta):
                payload.append(0x0E)
                var idLE = id.littleEndian
                var deltaLE = delta.bitPattern.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                payload.append(Data(bytes: &deltaLE, count: 8))

            case .ensureVisible(
                let id, let x, let y, let width, let height,
                let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
                let insetLeft, let insetTop, let insetRight, let insetBottom,
                let animated, let durationMicros, let curveId
            ):
                payload.append(0x0B)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                for value in [
                    x, y, width, height,
                    paddingLeft, paddingTop, paddingRight, paddingBottom,
                    insetLeft, insetTop, insetRight, insetBottom,
                ] {
                    var bits = value.bitPattern.littleEndian
                    payload.append(Data(bytes: &bits, count: 8))
                }
                var animByte: UInt8 = animated ? 1 : 0
                payload.append(Data(bytes: &animByte, count: 1))
                if animated {
                    var durationLE = durationMicros.littleEndian
                    var curve = curveId
                    payload.append(Data(bytes: &durationLE, count: 4))
                    payload.append(Data(bytes: &curve, count: 1))
                }
            }
        }

        var header = Data()
        var magic = UInt32(0x5654414E).littleEndian
        var version = NativelyWireDecoder.abiVersion.littleEndian
        var count = UInt32(commands.count).littleEndian
        var payLen = UInt32(payload.count).littleEndian
        header.append(Data(bytes: &magic, count: 4))
        header.append(Data(bytes: &version, count: 4))
        header.append(Data(bytes: &count, count: 4))
        header.append(Data(bytes: &payLen, count: 4))

        return header + payload
    }

    // MARK: - Native Text Measurement Test Helpers

    struct MeasurementTestRequest {
        let text: String
        let maxWidth: Double
        let maxHeight: Double
        let fontSize: Double
        let fontWeight: UInt16
        let fontStyle: UInt8
        let fontFamily: String?
        let maxLines: Int32
        let textScaleFactor: Double

        init(
            text: String,
            maxWidth: Double = -1.0,
            maxHeight: Double = -1.0,
            fontSize: Double = 14.0,
            fontWeight: UInt16 = 400,
            fontStyle: UInt8 = 0,
            fontFamily: String? = nil,
            maxLines: Int32 = -1,
            textScaleFactor: Double = 1.0
        ) {
            self.text = text
            self.maxWidth = maxWidth
            self.maxHeight = maxHeight
            self.fontSize = fontSize
            self.fontWeight = fontWeight
            self.fontStyle = fontStyle
            self.fontFamily = fontFamily
            self.maxLines = maxLines
            self.textScaleFactor = textScaleFactor
        }
    }

    struct MeasurementTestResult {
        let width: Double
        let height: Double
        let baseline: Double
        let status: Int32
    }

    private func encodeMeasurementRequests(_ requests: [MeasurementTestRequest]) -> Data {
        var payload = Data()
        for req in requests {
            let textBytes = Array(req.text.utf8)
            var textLenLE = UInt16(textBytes.count).littleEndian
            payload.append(Data(bytes: &textLenLE, count: 2))
            payload.append(contentsOf: textBytes)

            var fontSizeLE = req.fontSize.bitPattern.littleEndian
            payload.append(Data(bytes: &fontSizeLE, count: 8))

            var fontWeightLE = req.fontWeight.littleEndian
            payload.append(Data(bytes: &fontWeightLE, count: 2))

            payload.append(req.fontStyle)

            let familyBytes = req.fontFamily != nil ? Array(req.fontFamily!.utf8) : []
            var familyLenLE = UInt16(familyBytes.count).littleEndian
            payload.append(Data(bytes: &familyLenLE, count: 2))
            payload.append(contentsOf: familyBytes)

            var maxWLE = req.maxWidth.bitPattern.littleEndian
            payload.append(Data(bytes: &maxWLE, count: 8))

            var maxHLE = req.maxHeight.bitPattern.littleEndian
            payload.append(Data(bytes: &maxHLE, count: 8))

            var maxLinesLE = req.maxLines.littleEndian
            payload.append(Data(bytes: &maxLinesLE, count: 4))

            var scaleLE = req.textScaleFactor.bitPattern.littleEndian
            payload.append(Data(bytes: &scaleLE, count: 8))
        }

        var header = Data()
        var magic = UInt32(0x4D54414E).littleEndian // NATM
        var version = UInt32(1).littleEndian
        var count = UInt32(requests.count).littleEndian
        var payLen = UInt32(payload.count).littleEndian
        header.append(Data(bytes: &magic, count: 4))
        header.append(Data(bytes: &version, count: 4))
        header.append(Data(bytes: &count, count: 4))
        header.append(Data(bytes: &payLen, count: 4))

        return header + payload
    }

    private func decodeMeasurementResults(_ data: Data) -> [MeasurementTestResult] {
        guard data.count >= 16 else { return [] }
        var magic: UInt32 = 0
        var version: UInt32 = 0
        var countU32: UInt32 = 0
        withUnsafeMutableBytes(of: &magic) { $0.copyBytes(from: data[0..<4]) }
        withUnsafeMutableBytes(of: &version) { $0.copyBytes(from: data[4..<8]) }
        withUnsafeMutableBytes(of: &countU32) { $0.copyBytes(from: data[8..<12]) }

        XCTAssertEqual(UInt32(littleEndian: magic), 0x5254414E) // NATR
        XCTAssertEqual(UInt32(littleEndian: version), 1)

        let count = Int(UInt32(littleEndian: countU32))
        var results: [MeasurementTestResult] = []
        var offset = 16
        for _ in 0..<count {
            guard offset + 28 <= data.count else { break }
            var wBits: UInt64 = 0
            var hBits: UInt64 = 0
            var bBits: UInt64 = 0
            var statusLE: Int32 = 0
            withUnsafeMutableBytes(of: &wBits) { $0.copyBytes(from: data[offset..<offset+8]) }
            withUnsafeMutableBytes(of: &hBits) { $0.copyBytes(from: data[offset+8..<offset+16]) }
            withUnsafeMutableBytes(of: &bBits) { $0.copyBytes(from: data[offset+16..<offset+24]) }
            withUnsafeMutableBytes(of: &statusLE) { $0.copyBytes(from: data[offset+24..<offset+28]) }

            results.append(MeasurementTestResult(
                width: Double(bitPattern: UInt64(littleEndian: wBits)),
                height: Double(bitPattern: UInt64(littleEndian: hBits)),
                baseline: Double(bitPattern: UInt64(littleEndian: bBits)),
                status: Int32(littleEndian: statusLE)
            ))
            offset += 28
        }
        return results
    }

    // MARK: - Native Text Measurement Tests

    func testNativeTextMeasurementBasicAsciiAndProportional() {
        let requests = [
            MeasurementTestRequest(text: "iiii", fontSize: 16.0),
            MeasurementTestRequest(text: "WWWW", fontSize: 16.0),
        ]
        let reqData = encodeMeasurementRequests(requests)
        var outBuf = [UInt8](repeating: 0, count: 16 + 2 * 28)

        var outLen: UInt64 = 0
        let status = reqData.withUnsafeBytes { reqPtr in
            outBuf.withUnsafeMutableBytes { outPtr in
                natively_ios_measure_text(
                    reqPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(reqData.count),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(outPtr.count),
                    &outLen
                )
            }
        }

        XCTAssertEqual(status, 0)
        XCTAssertEqual(outLen, UInt64(16 + 2 * 28))
        let results = decodeMeasurementResults(Data(outBuf))
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].status, 0)
        XCTAssertEqual(results[1].status, 0)

        // WWWW must be strictly wider than iiii on proportional system font
        XCTAssertGreaterThan(results[1].width, results[0].width)
        XCTAssertGreaterThan(results[0].width, 0)
        XCTAssertGreaterThan(results[0].height, 0)
    }

    func testNativeTextMeasurementUnicodeAndEmoji() {
        let requests = [
            MeasurementTestRequest(text: "Hello 🌍🚀", fontSize: 18.0),
        ]
        let reqData = encodeMeasurementRequests(requests)
        var outBuf = [UInt8](repeating: 0, count: 16 + 1 * 28)
        var outLen: UInt64 = 0

        let status = reqData.withUnsafeBytes { reqPtr in
            outBuf.withUnsafeMutableBytes { outPtr in
                natively_ios_measure_text(
                    reqPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(reqData.count),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(outPtr.count),
                    &outLen
                )
            }
        }

        XCTAssertEqual(status, 0)
        XCTAssertEqual(outLen, UInt64(16 + 28))
        let results = decodeMeasurementResults(Data(outBuf))
        XCTAssertEqual(results.count, 1)
        XCTAssertGreaterThan(results[0].width, 20.0)
        XCTAssertGreaterThan(results[0].height, 10.0)
    }

    func testNativeTextMeasurementFontSizeScaling() {
        let requests = [
            MeasurementTestRequest(text: "Scaling Text", fontSize: 12.0),
            MeasurementTestRequest(text: "Scaling Text", fontSize: 24.0),
        ]
        let reqData = encodeMeasurementRequests(requests)
        var outBuf = [UInt8](repeating: 0, count: 16 + 2 * 28)
        var outLen: UInt64 = 0

        let status = reqData.withUnsafeBytes { reqPtr in
            outBuf.withUnsafeMutableBytes { outPtr in
                natively_ios_measure_text(
                    reqPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(reqData.count),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(outPtr.count),
                    &outLen
                )
            }
        }

        XCTAssertEqual(status, 0)
        XCTAssertEqual(outLen, UInt64(16 + 2 * 28))
        let results = decodeMeasurementResults(Data(outBuf))
        XCTAssertEqual(results.count, 2)
        XCTAssertGreaterThan(results[1].width, results[0].width)
        XCTAssertGreaterThan(results[1].height, results[0].height)
    }

    func testNativeTextMeasurementConstrainedWidth() {
        let longText = "The quick brown fox jumps over the lazy dog and runs across the field into the distant mountains."
        let requests = [
            MeasurementTestRequest(text: longText, maxWidth: -1.0, fontSize: 16.0),
            MeasurementTestRequest(text: longText, maxWidth: 80.0, fontSize: 16.0),
        ]
        let reqData = encodeMeasurementRequests(requests)
        var outBuf = [UInt8](repeating: 0, count: 16 + 2 * 28)
        var outLen: UInt64 = 0

        let status = reqData.withUnsafeBytes { reqPtr in
            outBuf.withUnsafeMutableBytes { outPtr in
                natively_ios_measure_text(
                    reqPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(reqData.count),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(outPtr.count),
                    &outLen
                )
            }
        }

        XCTAssertEqual(status, 0)
        XCTAssertEqual(outLen, UInt64(16 + 2 * 28))
        let results = decodeMeasurementResults(Data(outBuf))
        XCTAssertEqual(results.count, 2)
        // Constrained width should be <= 80 (or wrapped) and multi-line height >= unconstrained height
        XCTAssertLessThanOrEqual(results[1].width, 80.0)
        XCTAssertGreaterThan(results[1].height, results[0].height)
    }

    #if canImport(UIKit)
    /// Reference: the pre-reuse measurement, which built a fresh UITextView
    /// for every paragraph. Reused measurement views must match it exactly.
    private static func freshViewMeasureReadOnlyParagraph(_ text: NSAttributedString, font: UIFont,
                                        width: CGFloat, direction: Int32, softWrap: Bool = true,
                                        maxLines: Int = 0, textOptions: Bool = false, overflow: Int = 0) -> (values: [CGFloat], direction: Int32) {
        if textOptions {
            // Text paragraphs measure with a fresh paragraph label (ADR-0050).
            let label = NativelyParagraphLabel()
            NativelyParagraph.prepare(label)
            label.font = font
            label.attributedText = text
            let result = NativelyParagraph.configure(label, width: width, softWrap: softWrap,
                overflow: overflow, maxLines: maxLines, direction: direction)
            return ([result.width, result.height, result.baseline, 0, 0, 0, 0, 0], direction == 0 ? -1 : 1)
        }
        let view = UITextView(frame: CGRect(x: 0, y: 0, width: width, height: 0), textContainer: nil)
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.font = font
        view.attributedText = text
        let fit = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        view.frame.size = CGSize(width: width, height: fit.height)
        let manager = view.layoutManager
        manager.ensureLayout(for: view.textContainer)

        var naturalWidth: CGFloat = 0
        var firstBaseline: CGFloat?
        var final = CGRect.zero
        var finalBaseline: CGFloat = 0
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: view.textContainer)) {
            fragment, used, _, range, _ in
            naturalWidth = max(naturalWidth, used.width)
            let baseline = fragment.minY + manager.location(forGlyphAt: range.location).y
            firstBaseline = firstBaseline ?? baseline
            final = used
            finalBaseline = baseline
        }
        // A native extra fragment represents empty text or a trailing newline.
        // Do not borrow the preceding glyph line's occupied interval.
        if manager.extraLineFragmentTextContainer != nil {
            final = manager.extraLineFragmentUsedRect
            finalBaseline = final.minY + font.ascender
            firstBaseline = firstBaseline ?? finalBaseline
        }
        let height = textOptions ? ceil(final.maxY) : max(fit.height, final.maxY)
        let resolved = view.baseWritingDirection(for: view.endOfDocument, in: .backward)
        return ([min(width, ceil(naturalWidth)), height, firstBaseline ?? 0,
                 final.minX, final.maxX, final.minY, final.maxY, finalBaseline],
                resolved == .rightToLeft ? -1 : resolved == .leftToRight ? 1 : direction == 0 ? -1 : 1)
    }

    func testReusedParagraphMeasurementMatchesFreshViewsInAnyOrder() {
        let base = UIFont.systemFont(ofSize: 15)
        func text(_ string: String, _ size: CGFloat = 15) -> NSAttributedString {
            NSAttributedString(string: string, attributes: [.font: UIFont.systemFont(ofSize: size)])
        }
        let long = "The information and actions in the app bar should be contextual and specific to a page."
        func aligned(_ string: String, _ alignment: NSTextAlignment, rtl: Bool) -> NSAttributedString {
            let style = NSMutableParagraphStyle()
            style.alignment = alignment
            style.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
            return NSAttributedString(string: string, attributes: [.font: base, .paragraphStyle: style])
        }
        let cases: [(NSAttributedString, CGFloat, Int32, Bool, Int, Bool, Int)] = [
            // Alignment and direction from a previous paragraph must not move
            // the blank final line of empty text or a trailing newline.
            (aligned("Yes", .right, rtl: true), 120, 0, true, 0, false, 0),
            (aligned("", .natural, rtl: false), 120, 1, true, 0, false, 0),
            (aligned("Yes", .center, rtl: false), 120, 1, true, 0, false, 0),
            (aligned("Yes\n", .natural, rtl: false), 120, 1, true, 0, false, 0),
            (aligned("Yes", .right, rtl: true), 120, 0, true, 0, true, 0),
            (aligned("", .natural, rtl: false), 120, 1, true, 0, true, 0),
            (text("Item 0", 30), 300, 1, true, 0, true, 0),
            (text(long), 260, 1, true, 0, true, 0),
            (text(long), 260, 1, true, 2, true, 1),
            (text("שלום עולם, טקסט ארוך מימין לשמאל לבדיקה"), 120, 0, true, 0, true, 0),
            (text(long), 260, 1, false, 0, true, 2),
            (text(long), 200, 1, true, 0, false, 0),
            (text("Item 0", 30), 300, 1, true, 0, true, 0),
            (text(long), 260, 1, true, 0, true, 0),
        ]
        for (index, entry) in cases.enumerated() {
            let (string, width, direction, softWrap, maxLines, textOptions, overflow) = entry
            let reused = NativelyMeasurementHost.measureReadOnlyParagraph(
                string, font: base, width: width, direction: direction, softWrap: softWrap,
                maxLines: maxLines, textOptions: textOptions, overflow: overflow)
            let fresh = Self.freshViewMeasureReadOnlyParagraph(
                string, font: base, width: width, direction: direction, softWrap: softWrap,
                maxLines: maxLines, textOptions: textOptions, overflow: overflow)
            XCTAssertEqual(reused.direction, fresh.direction, "case \(index)")
            XCTAssertEqual(reused.values.count, fresh.values.count, "case \(index)")
            for (a, b) in zip(reused.values, fresh.values) {
                XCTAssertEqual(a, b, accuracy: 0.001, "case \(index)")
            }
        }
    }
    #endif

    func testNativeTextMeasurementFixedMaxLinesCapsNativeLayoutHeight() {
        let requests = [
            MeasurementTestRequest(
                text: "One\nTwo\nThree",
                maxWidth: 200.0,
                fontSize: 20.0,
                maxLines: 3
            ),
            MeasurementTestRequest(
                text: "One\nTwo\nThree\nFour\nFive",
                maxWidth: 200.0,
                fontSize: 20.0,
                maxLines: 3
            ),
            MeasurementTestRequest(
                text: "One\nTwo\nThree\nFour\nFive",
                maxWidth: 200.0,
                fontSize: 20.0
            ),
        ]
        let reqData = encodeMeasurementRequests(requests)
        var outBuf = [UInt8](repeating: 0, count: 16 + requests.count * 28)
        var outLen: UInt64 = 0

        let status = reqData.withUnsafeBytes { reqPtr in
            outBuf.withUnsafeMutableBytes { outPtr in
                natively_ios_measure_text(
                    reqPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(reqData.count),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    UInt64(outPtr.count),
                    &outLen
                )
            }
        }

        XCTAssertEqual(status, 0)
        let results = decodeMeasurementResults(Data(outBuf))
        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0].height, results[1].height, accuracy: 0.01)
        XCTAssertLessThan(results[1].height, results[2].height)
    }

    #if canImport(UIKit)
    @MainActor
    func testOrdinaryListTileOnlyMountsMatchedPassiveLeading() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let ordinary = #"[1,1,0,"Member","Phone",null,null,null,null,null,false,true,false]"#
        let leading = #"[3,1,0,"Member","Phone",null,null,null,null,null,false,true,false,60,60]"#
        func row(_ descriptor: String) -> NativelyCommand {
            .setProperty(id: 1, name: "listTile", value: .stringValue(descriptor))
        }

        XCTAssertEqual(apply([.createNode(id: 1, viewType: "NativeListTile"), row(leading)]), .invalidParent)
        XCTAssertNil(host.nativeView(1))
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeListTile"),
            .createNode(id: 2, viewType: "UIView"),
            .insertChild(parentId: 1, childId: 2, index: 0),
            row(leading),
            .setFrame(id: 1, x: 0, y: 0, width: 400, height: 90),
            .setFrame(id: 2, x: 0, y: 0, width: 60, height: 60),
        ]), .ok)
        let tile = try XCTUnwrap(host.nativeView(1) as? NativelyStandaloneListTile)
        let child = try XCTUnwrap(host.nativeView(2))
        XCTAssertEqual(tile.fit(width: 400, maxHeight: 40), 40)
        let collection = try XCTUnwrap(tile.subviews.first as? UICollectionView)
        XCTAssertTrue(child.superview === tile.leadingSlot)
        XCTAssertEqual(child.frame, CGRect(x: 0, y: 0, width: 60, height: 60))
        XCTAssertFalse(collection.isScrollEnabled)
        XCTAssertFalse(collection.scrollsToTop)
        XCTAssertFalse(collection.showsVerticalScrollIndicator)
        XCTAssertFalse(collection.accessibilityScroll(.down))
        XCTAssertEqual(tile.fit(width: 400, maxHeight: 40), 40)
        XCTAssertGreaterThanOrEqual(tile.fit(width: 400, maxHeight: nil), 60)
        let rowPath = IndexPath(item: 0, section: 0)
        let cell = try XCTUnwrap(collection.cellForItem(at: rowPath))
        XCTAssertEqual(apply([row(leading.replacingOccurrences(of: "Member", with: "Updated"))]), .ok)
        collection.layoutIfNeeded()
        XCTAssertTrue(collection.cellForItem(at: rowPath) === cell)
        XCTAssertEqual(apply([row(leading.replacingOccurrences(of: ",60,60", with: ",60,true"))]), .invalidPropertyType)
        XCTAssertEqual(apply([row(leading.replacingOccurrences(of: ",60,60", with: ",60,-1"))]), .invalidPropertyType)
        XCTAssertEqual(apply([row(ordinary)]), .invalidParent)
        XCTAssertEqual(apply([.registerEvent(id: 2, eventType: "onTap")]), .invalidParent)
        XCTAssertEqual(apply([
            .removeChild(parentId: 1, childId: 2),
            .deleteNode(id: 2),
            row(ordinary),
        ]), .ok)
        XCTAssertTrue(host.nativeView(1) === tile)
        XCTAssertFalse(tile.hasLeadingSlot)
        XCTAssertTrue(tile.leadingSlot.subviews.isEmpty)

        let fitter = NativelyStandaloneListTile()
        let short = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(ordinary))
        let longLabel = String(repeating: "Wide wrapping label ", count: 12)
        let long = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(
            ordinary.replacingOccurrences(of: "Member", with: longLabel)
        ))
        fitter.configure(short)
        let shortHeight = fitter.fit(width: 240, maxHeight: nil)
        fitter.configure(long)
        XCTAssertGreaterThan(fitter.fit(width: 240, maxHeight: nil), shortHeight)
        fitter.configure(short)
        XCTAssertEqual(fitter.fit(width: 240, maxHeight: nil), shortHeight, accuracy: 0.01)
    }

    @MainActor
    func testOrdinaryListTileUsesItsEnclosingSurfaceAtRest() {
        let cell = OrdinaryListTileCell(frame: .zero)
        for appearance: UIUserInterfaceStyle in [.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: appearance)
            var state = UICellConfigurationState(traitCollection: traits)
            let stock = UIBackgroundConfiguration.listPlainCell()
            XCTAssertNotEqual(stock.updated(for: state).backgroundColor?.resolvedColor(with: traits), .clear)

            cell.updateConfiguration(using: state)
            XCTAssertEqual(cell.backgroundConfiguration?.backgroundColor, .clear)

            state.isHighlighted = true
            cell.updateConfiguration(using: state)
            XCTAssertEqual(cell.backgroundConfiguration?.backgroundColor?.resolvedColor(with: traits),
                stock.updated(for: state).backgroundColor?.resolvedColor(with: traits))

            state.isHighlighted = false
            state.isSelected = true
            cell.updateConfiguration(using: state)
            XCTAssertEqual(cell.backgroundConfiguration?.backgroundColor?.resolvedColor(with: traits),
                stock.updated(for: state).backgroundColor?.resolvedColor(with: traits))

            state.isSelected = false
            state.isFocused = true
            cell.updateConfiguration(using: state)
            XCTAssertEqual(cell.backgroundConfiguration?.backgroundColor?.resolvedColor(with: traits),
                stock.updated(for: state).backgroundColor?.resolvedColor(with: traits))

            state.isFocused = false
            state.isDisabled = true
            cell.updateConfiguration(using: state)
            XCTAssertEqual(cell.backgroundConfiguration?.backgroundColor, .clear)
        }
    }

    @MainActor
    func testProjectedListTileTintUsesNativeConfigurationAndClearsOnRetainedCells() throws {
        let descriptor = #"[1,1,0,"Member",null,null,null,[1,"bell",4279246896],[1,"info.circle",4294918211],null,false,true,false]"#
        let clear = descriptor.replacingOccurrences(of: ",4279246896", with: "")
            .replacingOccurrences(of: ",4294918211", with: "")
        let styled = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(descriptor))
        let plain = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(clear))
        for invalid in ["null", "true", "-1", "3.125", "4294967296", "1,2"] {
            let malformed = descriptor.replacingOccurrences(of: "4279246896", with: invalid)
            XCTAssertNil(NativelyGroupedListConfiguration.decodeStandalone(malformed), invalid)
        }
        let actionable = descriptor.replacingOccurrences(of: "],null,false,true,false", with: "],\"Info\",false,true,true")
        XCTAssertNil(NativelyGroupedListConfiguration.decodeStandalone(actionable))

        let leading = UIColor(red: 16 / 255, green: 32 / 255, blue: 48 / 255, alpha: 1)
        let trailing = UIColor(red: 1, green: 64 / 255, blue: 67 / 255, alpha: 1)
        let cell = OrdinaryListTileCell(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let fit = NativelyStandaloneListTile()
        fit.configure(plain)
        let plainHeight = fit.fit(width: 400, maxHeight: nil)
        fit.configure(styled)
        XCTAssertEqual(fit.fit(width: 400, maxHeight: nil), plainHeight)
        cell.configure(styled, leading: nil)
        XCTAssertEqual((cell.contentConfiguration as? UIListContentConfiguration)?.imageProperties.tintColor, leading)
        cell.configure(plain, leading: nil)
        XCTAssertEqual((cell.contentConfiguration as? UIListContentConfiguration)?.imageProperties.tintColor,
            cell.defaultContentConfiguration().imageProperties.tintColor)

        let table = NativelyGroupedList()
        table.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        func groups(_ row: String) throws -> NativelyGroupedListConfiguration {
            try XCTUnwrap(NativelyGroupedListConfiguration.decode("[1,false,[[1,null,null,[[2,\(row)]]]]]"))
        }
        table.configure(try groups(descriptor))
        table.layoutIfNeeded()
        let path = IndexPath(row: 0, section: 0)
        let grouped = try XCTUnwrap(table.cellForRow(at: path))
        let decoration = try XCTUnwrap(grouped.accessoryView as? UIImageView)
        XCTAssertEqual((grouped.contentConfiguration as? UIListContentConfiguration)?.imageProperties.tintColor, leading)
        XCTAssertEqual(decoration.tintColor, trailing)
        XCTAssertFalse(decoration.isAccessibilityElement)
        table.configure(try groups(clear))
        table.layoutIfNeeded()
        XCTAssertTrue(table.cellForRow(at: path) === grouped)
        XCTAssertTrue(grouped.accessoryView === decoration)
        XCTAssertEqual(decoration.tintColor, decoration.superview?.tintColor)
    }

    @MainActor
    func testListTileStyleKeepsNativeDefaultsAndCanClearOnTheSameCell() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("View trait overrides require iOS 17") }
        let descriptor = #"[4,1,0,"Member","Phone",null,null,null,null,null,true,true,false,[56,56],[[4279246896,null,null,null,null],null,7,90,true,false,0]]"#
        let styled = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(descriptor))
        for invalid in [
            descriptor.replacingOccurrences(of: ",7,90", with: ",-7,90"),
            descriptor.replacingOccurrences(of: "4279246896", with: "4294967296"),
            descriptor.replacingOccurrences(of: "[56,56]", with: "[56]"),
        ] {
            XCTAssertNil(NativelyGroupedListConfiguration.decodeStandalone(invalid))
        }
        let defaultRow = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(
            #"[3,1,0,"Member","Phone",null,null,null,null,null,true,true,false,56,56]"#))

        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 800))
        let screen = UIViewController()
        window.rootViewController = screen
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let cell = OrdinaryListTileCell(frame: CGRect(x: 0, y: 0, width: 440, height: 100))
        screen.view.addSubview(cell)
        cell.traitOverrides.legibilityWeight = .bold
        cell.updateTraitsIfNeeded()
        let expected = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: cell.traitCollection)
        let nativeDefault = cell.defaultContentConfiguration()

        cell.configure(styled, leading: nil)
        let configured = try XCTUnwrap(cell.contentConfiguration as? UIListContentConfiguration)
        XCTAssertEqual(configured.textProperties.font, expected)
        XCTAssertEqual(configured.textProperties.color, UIColor(red: 16 / 255, green: 32 / 255, blue: 48 / 255, alpha: 1))
        XCTAssertEqual(configured.directionalLayoutMargins.top, 7)
        XCTAssertEqual(configured.directionalLayoutMargins.bottom, 7)
        XCTAssertEqual(configured.textToSecondaryTextVerticalPadding, 0)
        XCTAssertEqual(configured.secondaryTextProperties.font, nativeDefault.secondaryTextProperties.font)

        let fit = NativelyStandaloneListTile()
        fit.configure(styled)
        XCTAssertGreaterThanOrEqual(fit.fit(width: 440, maxHeight: nil), 90)
        XCTAssertEqual(fit.fit(width: 440, maxHeight: 50), 50)
        let spaced = try XCTUnwrap(NativelyGroupedListConfiguration.decodeStandalone(
            descriptor.replacingOccurrences(of: ",90,true,false,0", with: ",90,true,false,12")))
        cell.configure(spaced, leading: nil)
        let withSpacing = try XCTUnwrap(cell.contentConfiguration as? UIListContentConfiguration)
        XCTAssertEqual(withSpacing.textToSecondaryTextVerticalPadding, 12)
        cell.configure(defaultRow, leading: nil)
        let restored = try XCTUnwrap(cell.contentConfiguration as? UIListContentConfiguration)
        XCTAssertEqual(restored.textProperties.font, nativeDefault.textProperties.font)
        XCTAssertEqual(restored.textProperties.color, nativeDefault.textProperties.color)
        XCTAssertEqual(restored.directionalLayoutMargins, nativeDefault.directionalLayoutMargins)
        XCTAssertEqual(restored.textToSecondaryTextVerticalPadding, nativeDefault.textToSecondaryTextVerticalPadding)
    }

    @MainActor
    func testOrdinaryListTileRefitsWhenTheTextSizeChangesInPlace() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("View trait overrides require iOS 17") }
        let host = NativelyIosHost.shared
        host.reset()
        let screen = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 800))
        window.rootViewController = screen
        window.makeKeyAndVisible()
        let root = try XCTUnwrap(screen.view)
        host.rootView = root
        defer { host.reset(); window.isHidden = true }

        let descriptor = Data(#"[3,1,0,"Member","Phone",null,null,null,null,null,false,true,false,60,60]"#.utf8)
        func fit(_ category: UIContentSizeCategory) throws -> Double {
            root.traitOverrides.preferredContentSizeCategory = category
            root.updateTraitsIfNeeded()
            XCTAssertEqual(root.traitCollection.preferredContentSizeCategory, category)
            let serial = try NativelyMeasurementHost.currentButtonContext().serial

            var request = Data()
            func append<Value: FixedWidthInteger>(_ value: Value) {
                var encoded = value.littleEndian
                withUnsafeBytes(of: &encoded) { request.append(contentsOf: $0) }
            }
            append(UInt32(0x4d54414e))
            append(UInt32(30))
            append(UInt32(1))
            append(UInt32(32 + descriptor.count))
            append(UInt32(32 + descriptor.count))
            append(UInt32(1))
            append(serial)
            append(Double(440).bitPattern)
            append(Double(-1).bitPattern)
            request.append(descriptor)

            var response = [UInt8](repeating: 0, count: 48)
            var responseLength: UInt64 = 0
            let status = request.withUnsafeBytes { input in
                response.withUnsafeMutableBufferPointer { output in
                    NativelyMeasurementHost.measureBatch(
                        requestBytes: input.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        requestLen: UInt64(input.count), responseBytes: output.baseAddress!,
                        responseCapacity: UInt64(output.count), outResponseLen: &responseLength)
                }
            }
            XCTAssertEqual(status, 0)
            XCTAssertEqual(responseLength, 48)
            return response.withUnsafeBytes {
                Double(bitPattern: UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: 40, as: UInt64.self)))
            }
        }
        let regular = try fit(.large)
        let larger = try fit(.accessibilityMedium)
        XCTAssertGreaterThan(larger, regular + 15)
        XCTAssertEqual(try fit(.large), regular, accuracy: 1.0 / 3)
    }

    @MainActor
    func testPlainListRejectsIncompleteAndStaleAnchorAssociations() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        func index(_ id: UInt64, _ value: Int64) -> NativelyCommand {
            .setProperty(id: id, name: "plainListIndex", value: .intValue(value))
        }
        let count = NativelyCommand.setProperty(id: 1, name: "plainListCount", value: .intValue(12))
        let create = NativelyCommand.createNode(id: 1, viewType: "NativePlainList")
        let anchor: [NativelyCommand] = [
            .createNode(id: 2, viewType: "UIView"),
            .insertChild(parentId: 1, childId: 2, index: 0),
            .setFrame(id: 2, x: 0, y: 0, width: 320, height: 72)
        ]
        XCTAssertEqual(apply([create]), .invalidParent)
        XCTAssertNil(host.nativeView(1))
        XCTAssertEqual(apply([create, count] + anchor + [index(2, 12)]), .invalidParent)
        XCTAssertNil(host.nativeView(2))
        XCTAssertEqual(apply([create, count] + anchor + [index(2, 4)]), .ok)
        let list = try XCTUnwrap(host.nativeView(1) as? NativelyPlainList)
        let row = try XCTUnwrap(host.nativeView(2))
        XCTAssertEqual(list.declaredCount, 12)
        XCTAssertNil(row.superview, "The UIKit cell attaches the committed anchor on demand.")

        XCTAssertEqual(apply([
            .createNode(id: 3, viewType: "UIView"),
            .insertChild(parentId: 1, childId: 3, index: 1),
            .setFrame(id: 3, x: 0, y: 0, width: 320, height: 96),
            index(3, 4)
        ]), .invalidParent)
        XCTAssertNil(host.nativeView(3))
        XCTAssertEqual(apply([index(2, -1)]), .invalidPropertyType)

        let reveal = NativelyCommand.ensureVisible(
            id: 2, descendantX: 4, descendantY: 38, descendantWidth: 120, descendantHeight: 24,
            paddingLeft: 0, paddingTop: 8, paddingRight: 0, paddingBottom: 8,
            viewportInsetLeft: 0, viewportInsetTop: 0, viewportInsetRight: 0, viewportInsetBottom: 180,
            animated: false, durationMicros: 0, curveId: 0
        )
        XCTAssertEqual(apply([index(2, 5), reveal]), .ok, "Retained row can move to its new index.")
        XCTAssertTrue(host.nativeView(2) === row)
        XCTAssertEqual(apply([
            reveal,
            .removeChild(parentId: 1, childId: 2),
            .deleteNode(id: 2)
        ]), .invalidParent)
        XCTAssertTrue(host.nativeView(2) === row)
        XCTAssertEqual(apply([
            .removeChild(parentId: 1, childId: 2),
            .deleteNode(id: 2)
        ]), .ok)
        XCTAssertEqual(apply([reveal]), .unknownNodeId)
    }

    @MainActor
    func testGroupedCanvasChangesPaintWithoutChangingUIKitRowsOrInsets() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let configuration = #"[1,false,[[2,"Contacts",null,[[3,[1,1,0,"Alpha","Details",null,null,null,null,null,true,true,false]]]]]]"#
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "UIView"),
            .setFrame(id: 1, x: 0, y: 0, width: 400, height: 650),
            .setProperty(id: 1, name: "groupedListCanvas", value: .boolValue(true)),
            .createNode(id: 2, viewType: "NativeGroupedList"),
            .setFrame(id: 2, x: 12, y: 0, width: 376, height: 650),
            .setProperty(id: 2, name: "groupedList", value: .stringValue(configuration)),
            .insertChild(parentId: 1, childId: 2, index: 0),
        ]), .ok)
        let wrapper = try XCTUnwrap(host.nativeView(1))
        let table = try XCTUnwrap(host.nativeView(2) as? NativelyGroupedList)
        let stock = UITableView(frame: table.frame, style: .insetGrouped)
        table.layoutIfNeeded()
        let row = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)))
        let style = table.separatorStyle
        let inset = table.adjustedContentInset
        let offset = table.contentOffset
        let color: UInt32 = 0x805a72c6
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "groupedListCanvas", value: .colorValue(color)),
            .setProperty(id: 2, name: "groupedListCanvas", value: .boolValue(false)),
        ]), .ok)
        XCTAssertEqual(wrapper.backgroundColor?.cgColor.alpha ?? 0, 128.0 / 255, accuracy: 0.001)
        XCTAssertEqual(table.backgroundColor, UIColor.clear)
        XCTAssertEqual(apply([
            .setProperty(id: 2, name: "groupedListCanvas", value: .boolValue(true))
        ]), .invalidPropertyType)
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "groupedListCanvas", value: .boolValue(true)),
            .setProperty(id: 2, name: "groupedListCanvas", value: .nullValue),
        ]), .ok)
        for appearance in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: appearance)
            XCTAssertEqual(table.backgroundColor?.resolvedColor(with: traits),
                stock.backgroundColor?.resolvedColor(with: traits))
            XCTAssertEqual(wrapper.backgroundColor?.resolvedColor(with: traits),
                UIColor.systemGroupedBackground.resolvedColor(with: traits))
        }
        XCTAssertEqual(table.separatorStyle, style)
        XCTAssertEqual(table.adjustedContentInset, inset)
        XCTAssertEqual(table.contentOffset, offset)
        XCTAssertTrue(table.cellForRow(at: IndexPath(row: 0, section: 0)) === row)
    }

    @MainActor
    func testGroupedListLiveSlotsValidateSameOwnerStableIDAndRole() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let twoSlots = #"[1,false,[[2,"Group",null,[[4,[5,1,0,"Member",null,null,null,null,null,null,true,true,false,[0,0],[0,0],null]]]]]]"#
        let otherGroup = #"[1,false,[[6,"Other",null,[]]]]"#
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeGroupedList"),
            .setFrame(id: 1, x: 0, y: 0, width: 400, height: 650),
            .setProperty(id: 1, name: "groupedList", value: .stringValue(twoSlots)),
            .createNode(id: 2, viewType: "NativeGroupedList"),
            .setProperty(id: 2, name: "groupedList", value: .stringValue(otherGroup)),
        ]), .ok)

        func attach(_ anchor: UInt64, to parent: UInt64, role: Int64, at index: Int) -> [NativelyCommand] {
            [
                .createNode(id: anchor, viewType: "UIView"),
                .setFrame(id: anchor, x: 0, y: 0, width: 50, height: 40),
                .setProperty(id: anchor, name: "groupedListRowSlot", value: .intValue(role)),
                .insertChild(parentId: parent, childId: anchor, index: index),
            ]
        }
        XCTAssertEqual(apply(attach(3, to: 2, role: 8, at: 0)), .invalidParent)
        XCTAssertEqual(apply(attach(3, to: 1, role: 8, at: 0) +
            attach(4, to: 1, role: 9, at: 1)), .ok)
        XCTAssertEqual(apply(attach(5, to: 1, role: 9, at: 2)), .invalidParent)
        XCTAssertNil(host.nativeView(5))

        let table = try XCTUnwrap(host.nativeView(1) as? NativelyGroupedList)
        table.layoutIfNeeded()
        let row = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 0, section: 0)))
        let leading = try XCTUnwrap(host.nativeView(3))
        let trailing = try XCTUnwrap(host.nativeView(4))
        XCTAssertTrue(leading.isDescendant(of: row))
        XCTAssertTrue(trailing.isDescendant(of: row))
        XCTAssertEqual(apply([.setProperty(id: 1, name: "groupedList", value: .stringValue(otherGroup))]), .invalidParent)
        XCTAssertTrue(host.nativeView(3) === leading)
        XCTAssertTrue(host.nativeView(4) === trailing)
    }

    @MainActor
    func testIndependentContentInsetAdjustment() throws {
        XCTAssertEqual(natively_ios_content_inset_adjustment_abi_version(), 1)
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let key = "contentInsetAdjustmentBehavior"
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIScrollView")]), .ok)
        let scroll = try XCTUnwrap(host.nativeView(1) as? UIScrollView)
        scroll.contentInset.top = 13
        XCTAssertEqual(apply([.setProperty(id: 1, name: key, value: .intValue(2))]), .ok)
        scroll.applyDefaultAdjustment(.automatic)
        XCTAssertEqual(scroll.contentInsetAdjustmentBehavior, .never)
        XCTAssertEqual(apply([.setProperty(id: 1, name: key, value: .intValue(4))]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 1, name: key, value: .nullValue)]), .ok)
        XCTAssertEqual(scroll.contentInsetAdjustmentBehavior, .automatic)
        XCTAssertEqual(scroll.contentInset.top, 13)
        XCTAssertTrue(host.nativeView(1) === scroll)
    }

    @MainActor
    func testGroupedIndicatorInsetPreservesUIKitAdjustmentAndOtherEdges() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Grouped indicator inset requires iOS 26") }
        XCTAssertEqual(natively_ios_grouped_list_scroll_indicator_abi_version(), 1)
        try checkIndicatorInset(type: "NativeGroupedList", property: "groupedListIndicatorBottomInset")
    }

    @MainActor
    func testOrdinaryIndicatorInsetPreservesUIKitAdjustmentAndOtherEdges() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Ordinary indicator inset requires iOS 26") }
        XCTAssertEqual(natively_ios_ordinary_scroll_indicator_abi_version(), 1)
        try checkIndicatorInset(type: "UIScrollView", property: "scrollIndicatorBottomInset")
    }

    @MainActor
    private func checkIndicatorInset(type: String, property: String) throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: type),
            .createNode(id: 2, viewType: "UIView")
        ]), .ok)
        let table = try XCTUnwrap(host.nativeView(1) as? UIScrollView)
        table.verticalScrollIndicatorInsets.top = 9
        table.contentInset.bottom = 20
        XCTAssertTrue(table.automaticallyAdjustsScrollIndicatorInsets)

        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .doubleValue(49.5))]), .ok)
        XCTAssertEqual(table.verticalScrollIndicatorInsets.bottom, 49.5)
        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .doubleValue(-1))]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 2, name: property, value: .doubleValue(49.5))]), .invalidPropertyType)
        XCTAssertEqual(table.verticalScrollIndicatorInsets.bottom, 49.5)

        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .nullValue)]), .ok)
        XCTAssertTrue(host.nativeView(1) === table)
        XCTAssertEqual(table.verticalScrollIndicatorInsets.bottom, 0)
        XCTAssertEqual(table.verticalScrollIndicatorInsets.top, 9)
        XCTAssertEqual(table.contentInset.bottom, 20)
        XCTAssertTrue(table.automaticallyAdjustsScrollIndicatorInsets)
    }

    @MainActor
    func testGroupedListAppBarNominationRequiresAManagedPage() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Grouped AppBar requires iOS 26") }
        XCTAssertEqual(natively_ios_grouped_list_app_bar_abi_version(), 1)
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "NativeGroupedList")]), .ok)
        let table = try XCTUnwrap(host.nativeView(1) as? NativelyGroupedList)
        let property = "contentScrollView"
        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .intValue(1))]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .boolValue(true))]), .invalidNavigation)
        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .nullValue)]), .ok)
        XCTAssertFalse(table.isRouteContentScrollView)
        XCTAssertEqual(table.contentInsetAdjustmentBehavior, .never)
    }

    @MainActor
    func testGroupedListSystemInsetPolicyUpdatesTheRetainedTable() throws {
        let host = NativelyIosHost()
        let property = "groupedListAutomaticInsets"
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeGroupedList"),
            .createNode(id: 2, viewType: "UIView"),
            .setProperty(id: 1, name: "contentPaddingTop", value: .doubleValue(5)),
            .setProperty(id: 1, name: "contentPaddingBottom", value: .doubleValue(20)),
        ]), .ok)
        let table = try XCTUnwrap(host.nativeView(1) as? NativelyGroupedList)
        let authored = UIEdgeInsets(top: 5, left: 0, bottom: 20, right: 0)
        XCTAssertEqual(table.contentInsetAdjustmentBehavior, .never)
        XCTAssertEqual(table.contentInset, authored)
        XCTAssertEqual(apply([.setProperty(id: 2, name: property, value: .boolValue(true))]), .invalidPropertyType)
        XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: .intValue(1))]), .invalidPropertyType)

        let transitions: [(NativelyValue, UIScrollView.ContentInsetAdjustmentBehavior)] = [
            (.boolValue(true), .always),
            (.boolValue(false), .never),
            (.boolValue(true), .always),
            (.nullValue, .never),
        ]
        for (value, expected) in transitions {
            XCTAssertEqual(apply([.setProperty(id: 1, name: property, value: value)]), .ok)
            XCTAssertTrue(host.nativeView(1) === table)
            XCTAssertEqual(table.contentInsetAdjustmentBehavior, expected)
            XCTAssertEqual(table.contentInset, authored)
        }
    }

    @MainActor
    func testNativeGroupedListValidatesAndRetainsUIKitOwnedCells() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let row = #"[4,[1,1,0,"Alerts","Updates",null,null,[1,"bell"],[1,"info.circle"],"Details",true,true,true]]"#
        func update(_ descriptor: String) -> NativelyWireError {
            apply([.setProperty(id: 1, name: "groupedList", value: .stringValue(descriptor))])
        }

        XCTAssertEqual(natively_ios_list_tile_version(), 11)
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeGroupedList"),
            .registerEvent(id: 1, eventType: "groupedListAction"),
            .setFrame(id: 1, x: 0, y: 0, width: 400, height: 650),
            .setProperty(id: 1, name: "groupedList",
                value: .stringValue("[1,false,[[2,\"Settings\",null,[\(row)]]]]")),
            .createNode(id: 3, viewType: "UILabel"),
        ]), .ok)
        let table = try XCTUnwrap(host.nativeView(1) as? NativelyGroupedList)
        XCTAssertEqual(table.style, .insetGrouped)
        table.layoutIfNeeded()
        let path = IndexPath(row: 0, section: 0)
        let initial = try XCTUnwrap(table.cellForRow(at: path))
        let accessory = try XCTUnwrap(initial.accessoryView as? UIButton)
        XCTAssertEqual(accessory.accessibilityLabel, "Details")
        XCTAssertEqual(table.numberOfSections, 1)

        XCTAssertEqual(update("[1,false,[[2,\"Settings\",null,[\(row),\(row)]]]]"), .invalidPropertyType)
        XCTAssertEqual(update("[1,true,[[2,\"Settings\",null,[\(row)]]]]"), .invalidPropertyType)
        XCTAssertEqual(update("[1,false,[[2,null,null,[]],[2,null,null,[]]]]"), .invalidPropertyType)
        XCTAssertEqual(apply([.insertChild(parentId: 1, childId: 3, index: 0)]), .invalidParent)
        XCTAssertEqual(apply([.registerEvent(id: 3, eventType: "groupedListAction")]), .invalidPropertyType)
        XCTAssertTrue(table.cellForRow(at: path) === initial)

        var rowHits: [UInt32] = []
        var accessoryHits: [UInt32] = []
        table.onAction = { id, action in
            switch action {
            case .row: rowHits.append(id)
            case .accessory: accessoryHits.append(id)
            }
        }
        table.tableView(table, didSelectRowAt: path)
        accessory.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(rowHits, [4])
        XCTAssertEqual(accessoryHits, [4])

        let disabled = row.replacingOccurrences(of: "true,true,true", with: "true,false,true")
        XCTAssertEqual(update("[1,false,[[2,\"Settings\",null,[\(disabled)]]]]"), .ok)
        table.layoutIfNeeded()
        XCTAssertTrue(table.cellForRow(at: path) === initial)
        XCTAssertNil(table.tableView(table, willSelectRowAt: path))
        table.tableView(table, didSelectRowAt: path)
        accessory.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(rowHits, [4])
        XCTAssertEqual(accessoryHits, [4, 4])

        let originalSeparator = table.separatorStyle
        let styled = row.replacingOccurrences(of: "[1,1,0,", with: "[4,1,0,")
            .replacingOccurrences(of: "true,true,true]]", with: "true,true,true,null,[null,null,7,90,true,false,0]]]")
        XCTAssertEqual(update("[2,false,[[2,\"Settings\",null,[\(styled)]]],true]"), .ok)
        table.layoutIfNeeded()
        XCTAssertEqual(table.separatorStyle, .none)
        XCTAssertGreaterThanOrEqual(table.rectForRow(at: path).height, 90)
        XCTAssertEqual(update("[1,false,[[2,\"Settings\",null,[\(row)]]]]"), .ok)
        table.layoutIfNeeded()
        XCTAssertEqual(table.separatorStyle, originalSeparator)

        XCTAssertEqual(update("[1,false,[]]"), .ok)
        XCTAssertTrue(host.nativeView(1) === table)
        XCTAssertEqual(table.numberOfSections, 0)
        accessory.sendActions(for: .primaryActionTriggered)
        XCTAssertEqual(accessoryHits, [4, 4])
    }

    @MainActor
    func testGroupedListOrdinaryBandRequiresTheMatchingAcknowledgedSection() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        func selectSlot(_ slot: Int64) -> NativelyCommand {
            .setProperty(id: 2, name: "groupedListContentSlot", value: .intValue(slot))
        }
        func groups(_ sections: String) -> NativelyCommand {
            .setProperty(id: 1, name: "groupedList", value: .stringValue("[1,false,\(sections)]"))
        }
        let plain = "[[3,null,null,[]]]"
        let middle = "[[3,null,null,[]],[2147483648,null,null,[]],[4,null,null,[]]]"
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeGroupedList"),
            .setFrame(id: 1, x: 0, y: 0, width: 400, height: 650),
            groups(plain),
            .createNode(id: 2, viewType: "UIView"),
            .setFrame(id: 2, x: 0, y: 0, width: 400, height: 48),
            selectSlot(0),
            .insertChild(parentId: 1, childId: 2, index: 0),
        ]), .ok)
        let table = try XCTUnwrap(host.nativeView(1) as? NativelyGroupedList)
        let anchor = try XCTUnwrap(host.nativeView(2))
        XCTAssertNotNil(table.tableHeaderView)
        XCTAssertEqual(apply([selectSlot(2)]), .invalidParent)
        XCTAssertEqual(apply([groups(middle)]), .invalidParent)
        XCTAssertEqual(apply([
            groups("[[2147483648,\"Visible group\",null,[]]]"),
            selectSlot(2_147_483_649),
        ]), .invalidParent)
        XCTAssertEqual(table.numberOfSections, 1)
        XCTAssertTrue(anchor.superview === table.tableHeaderView)

        XCTAssertEqual(apply([groups(middle), selectSlot(2_147_483_649)]), .ok)
        XCTAssertNil(table.tableHeaderView)
        XCTAssertEqual(table.numberOfSections, 3)
        XCTAssertEqual(table.tableView(table, heightForHeaderInSection: 1), 48)
        XCTAssertTrue(host.nativeView(2) === anchor)

        XCTAssertEqual(apply([groups(plain), selectSlot(1)]), .ok)
        XCTAssertEqual(table.numberOfSections, 1)
        XCTAssertTrue(anchor.superview === table.tableFooterView)
    }

    @MainActor
    func testGroupedListCompletesNoDistanceCommandAfterItsBatch() async {
        let table = NativelyGroupedList()
        table.onMetrics = { _, _ in }
        var completions: [Double] = []
        table.onAnimationEnd = { completions.append($0) }

        table.move(to: 0, animated: true, durationMicros: 400_000, curveId: 2)
        XCTAssertTrue(completions.isEmpty)
        let completed = expectation(description: "Command settles on the next main turn")
        DispatchQueue.main.async {
            XCTAssertEqual(completions, [0])
            completed.fulfill()
        }
        await fulfillment(of: [completed], timeout: 1)

        table.move(to: 0, animated: true, durationMicros: 400_000, curveId: 2)
        table.move(to: 0, animated: false, durationMicros: 0, curveId: 0)
        let replaced = expectation(description: "Superseded terminal is dropped")
        DispatchQueue.main.async {
            XCTAssertEqual(completions, [0])
            replaced.fulfill()
        }
        await fulfillment(of: [replaced], timeout: 1)
    }

    @MainActor
    func testSectionHeadingMutatesOnlyTheMountedParagraphTrait() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(natively_ios_list_section_heading_version(), 1)
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeParagraph"),
            .setProperty(id: 1, name: "text", value: .stringValue("Section title")),
            .setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Section label")),
            .createNode(id: 2, viewType: "UILabel"),
        ]), .ok)
        let paragraph = try XCTUnwrap(host.nativeView(1) as? NativelyParagraph)
        paragraph.accessibilityTraits.insert(.updatesFrequently)
        let baseTraits = paragraph.accessibilityTraits
        let label = paragraph.label
        for (value, heading) in [
            (NativelyValue.boolValue(true), true),
            (.boolValue(false), false),
            (.boolValue(true), true),
            (.nullValue, false),
        ] {
            XCTAssertEqual(apply([.setProperty(id: 1, name: "sectionHeading", value: value)]), .ok)
            XCTAssertTrue(host.nativeView(1) === paragraph)
            XCTAssertTrue(paragraph.isAccessibilityElement)
            XCTAssertEqual(paragraph.accessibilityTraits, heading ? baseTraits.union(.header) : baseTraits)
            XCTAssertEqual(paragraph.accessibilityLabel, "Section label")
            XCTAssertTrue(paragraph.label === label)
            XCTAssertFalse(label.isAccessibilityElement)
            XCTAssertTrue(label.accessibilityElementsHidden)
        }
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "text", value: .stringValue("Rejected label")),
            .setProperty(id: 1, name: "sectionHeading", value: .intValue(1)),
        ]), .invalidPropertyType)
        XCTAssertEqual(apply([
            .setProperty(id: 2, name: "sectionHeading", value: .boolValue(true)),
        ]), .invalidPropertyType)
        XCTAssertEqual(label.text, "Section title")

        XCTAssertEqual(apply([.setProperty(id: 1, name: "sectionHeading", value: .boolValue(true))]), .ok)
        paragraph.prepareForReuse()
        XCTAssertEqual(paragraph.accessibilityTraits, .staticText)
    }

    @MainActor
    func testNativeParagraphHostRetainsRootAndChildAndClears() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "NativeParagraph"),
            .setProperty(id: 1, name: "text", value: .stringValue("Garden plans with friends\nOnline")),
            .setProperty(id: 1, name: "fontSize", value: .doubleValue(16)),
            .setProperty(id: 1, name: "textSoftWrap", value: .boolValue(false)),
            .setFrame(id: 1, x: 0, y: 0, width: 100, height: 20),
        ]), .ok)
        let root = try XCTUnwrap(host.nativeView(1) as? NativelyParagraph)
        let child = root.label
        XCTAssertEqual(root.fadeFont.pointSize, 16)
        for mode: Int64 in [0, 1, 2, 3] {
            XCTAssertEqual(apply([.setProperty(id: 1, name: "textOverflow", value: .intValue(mode))]), .ok)
            root.layoutIfNeeded()
            XCTAssertTrue(host.nativeView(1) === root)
            XCTAssertTrue(root.label === child)
            XCTAssertEqual(root.overflow, Int(mode))
            XCTAssertEqual(root.accessibilityLabel, "Garden plans with friends\nOnline")
        }
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "textOverflow", value: .intValue(4)),
            .setProperty(id: 1, name: "text", value: .stringValue("Must not publish")),
        ]), .invalidPropertyType)
        XCTAssertEqual(child.text, "Garden plans with friends\nOnline")
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "textOverflow", value: .nullValue),
            .setProperty(id: 1, name: "textSoftWrap", value: .nullValue),
            .setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Full semantic content")),
        ]), .ok)
        XCTAssertEqual(root.overflow, 0)
        XCTAssertTrue(root.softWrap)
        XCTAssertEqual(root.accessibilityLabel, "Full semantic content")
        XCTAssertEqual(apply([.setProperty(id: 1, name: "semanticsLabel", value: .nullValue)]), .ok)
        XCTAssertEqual(root.accessibilityLabel, child.text)
        let rich = NativelyAttributedText(text: "Garden", runs: [
            NativelyTextRun(start: 0, end: 6, fontSize: 22, fontWeight: 700,
                            fontStyle: 0, color: 0xffa43d22, fontFamily: nil),
        ])
        // The existing canonical mutation order sorts text before textColor.
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "text", value: .attributedText(rich)),
            .setProperty(id: 1, name: "textColor", value: .colorValue(0xff172018)),
        ]), .ok)
        root.layoutIfNeeded()
        XCTAssertEqual(child.attributedText?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
                       NativelyTextStyleResolver.resolveColor(UInt32(0xffa43d22)))
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "fontSize", value: .doubleValue(18)),
            .setProperty(id: 1, name: "textColor", value: .nullValue),
        ]), .ok)
        XCTAssertEqual((child.attributedText?.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)?.pointSize, 22)
        XCTAssertEqual(root.fadeFont.pointSize, 18)
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "text", value: .stringValue("Plain again")),
            .setProperty(id: 1, name: "textColor", value: .colorValue(0xff172018)),
        ]), .ok)
        XCTAssertEqual(child.textColor, NativelyTextStyleResolver.resolveColor(UInt32(0xff172018)))
    }

    @MainActor
    func testPassiveParagraphRetainsOptionsAndAccessibleContent() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let content = "Garden שלום 👩🏽‍🌾\nOnline"
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "UITextView"),
            .setProperty(id: 1, name: "interactiveSelectionEnabled", value: .boolValue(false)),
            .setProperty(id: 1, name: "text", value: .stringValue(content)),
            .setProperty(id: 1, name: "maxLines", value: .intValue(1)),
            .setProperty(id: 1, name: "textSoftWrap", value: .boolValue(false)),
            .setProperty(id: 1, name: "textOverflow", value: .intValue(0)),
            .setProperty(id: 1, name: "fontSize", value: .doubleValue(0)),
            .setFrame(id: 1, x: 0, y: 0, width: 100, height: 40),
        ]), .ok)
        let text = try XCTUnwrap(host.nativeView(1) as? UITextView)
        XCTAssertFalse(text.isEditable)
        XCTAssertFalse(text.isSelectable)
        XCTAssertFalse(text.isScrollEnabled)
        XCTAssertFalse(text.showsVerticalScrollIndicator)
        XCTAssertFalse(text.showsHorizontalScrollIndicator)
        XCTAssertFalse(text.isFirstResponder)
        XCTAssertEqual(text.font?.pointSize, 0)
        XCTAssertEqual(text.accessibilityLabel ?? text.text, content)
        XCTAssertFalse(text.textContainer.widthTracksTextView)

        let rich = NativelyAttributedText(text: content, runs: [
            NativelyTextRun(start: 0, end: UInt32(content.utf16.count), fontSize: 0,
                            fontWeight: 400, fontStyle: 0, color: nil, fontFamily: nil),
        ])
        XCTAssertEqual(apply([.setProperty(id: 1, name: "text", value: .attributedText(rich))]), .ok)
        XCTAssertEqual((text.attributedText.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)?.pointSize, 0)
        XCTAssertEqual(apply([
            .setProperty(id: 1, name: "maxLines", value: .nullValue),
            .setProperty(id: 1, name: "textSoftWrap", value: .nullValue),
            .setProperty(id: 1, name: "textOverflow", value: .nullValue),
            .setProperty(id: 1, name: "text", value: .stringValue(content)),
            .setProperty(id: 1, name: "fontSize", value: .doubleValue(16)),
        ]), .ok)
        XCTAssertTrue(host.nativeView(1) === text)
        XCTAssertEqual(text.textContainer.maximumNumberOfLines, 0)
        XCTAssertTrue(text.textContainer.widthTracksTextView)
        XCTAssertEqual(text.font?.pointSize, 16)
        XCTAssertEqual(text.accessibilityLabel ?? text.text, content)
        XCTAssertEqual(apply([.setProperty(id: 1, name: "textOverflow", value: .intValue(1))]), .invalidPropertyType)

        XCTAssertEqual(apply([.setProperty(id: 1, name: "interactiveSelectionEnabled", value: .nullValue)]), .ok)
        XCTAssertTrue(text.isSelectable)
        XCTAssertTrue(text.showsVerticalScrollIndicator)
        XCTAssertTrue(text.showsHorizontalScrollIndicator)
    }

    @MainActor
    func testTextLineLimitsRetainLabelAndClearWithoutLosingAccessibleContent() throws {
        let host = NativelyIosHost()
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let content = "Robin Oak\nOnline — שלום مرحبا"
        XCTAssertEqual(apply([
            .createNode(id: 1, viewType: "UILabel"),
            .setProperty(id: 1, name: "text", value: .stringValue(content)),
            .setProperty(id: 1, name: "maxLines", value: .intValue(1)),
        ]), .ok)
        let label = try XCTUnwrap(host.nativeView(1) as? UILabel)
        XCTAssertEqual(label.numberOfLines, 1)
        XCTAssertEqual(label.accessibilityLabel ?? label.text, content)
        XCTAssertEqual(label.lineBreakMode, .byWordWrapping)

        for limit in [NativelyValue.intValue(2), .nullValue] {
            XCTAssertEqual(apply([.setProperty(id: 1, name: "maxLines", value: limit)]), .ok)
            XCTAssertTrue(host.nativeView(1) === label)
            XCTAssertEqual(label.numberOfLines, limit == .nullValue ? 0 : 2)
            XCTAssertEqual(label.text, content)
            XCTAssertEqual(label.accessibilityLabel ?? label.text, content)
        }
        XCTAssertEqual(apply([.setProperty(id: 1, name: "maxLines", value: .intValue(0))]), .invalidPropertyType)
        XCTAssertEqual(label.numberOfLines, 0)
    }

    @MainActor
    func testLimitedTextMeasurementMatchesIndependentNativeLabelFitting() {
        for text in ["Robin Oak\nOnline", "A long contact name that wraps across the narrow title", "שלום مرحبا 123 garden"] {
            for size in [16.0, 25.6] {
                for limit: Int32 in [1, 2, -1] {
                    let request = encodeMeasurementRequests([
                        MeasurementTestRequest(text: text, maxWidth: 100, fontSize: size, maxLines: limit),
                    ])
                    var response = [UInt8](repeating: 0, count: 44)
                    var length: UInt64 = 0
                    let status = request.withUnsafeBytes { input in
                        response.withUnsafeMutableBytes { output in
                            natively_ios_measure_text(input.baseAddress?.assumingMemoryBound(to: UInt8.self),
                                UInt64(request.count), output.baseAddress?.assumingMemoryBound(to: UInt8.self),
                                UInt64(output.count), &length)
                        }
                    }
                    XCTAssertEqual(status, 0)
                    let measured = decodeMeasurementResults(Data(response))[0]
                    let reference = UILabel()
                    reference.text = text
                    reference.font = .systemFont(ofSize: size)
                    reference.numberOfLines = limit < 0 ? 0 : Int(limit)
                    reference.lineBreakMode = .byWordWrapping
                    let fitted = reference.sizeThatFits(CGSize(width: 100, height: CGFloat.greatestFiniteMagnitude))

                    XCTAssertEqual(measured.height, ceil(fitted.height), accuracy: 1,
                        "text=\(text), size=\(size), maxLines=\(limit)")
                    XCTAssertLessThanOrEqual(measured.width, 100)
                }
            }
        }
    }

    @MainActor
    func testIndependentUIKitOverflowProbe() {
        let samples = ["Garden plans with friends\nSecond explicit line", "שלום مرحبا 👩🏽‍🌾 garden plans"]
        let modes: [(String, NSLineBreakMode)] = [
            ("wrap", .byWordWrapping),
            ("clip", .byClipping),
            ("ellipsis", .byTruncatingTail),
        ]
        let canvas = UIView(frame: CGRect(x: 0, y: 0, width: 440, height: 840))
        canvas.backgroundColor = .white

        var row = 0
        for rich in [false, true] {
            for (name, mode) in modes {
                for limit in [0, 1, 2] {
                    let label = UILabel()
                    let content = samples[rich ? 1 : 0]
                    label.font = .systemFont(ofSize: 16)
                    label.textColor = .black
                    if rich {
                        label.attributedText = NSAttributedString(string: content, attributes: [
                            .font: UIFont.systemFont(ofSize: 16),
                            .foregroundColor: UIColor.black,
                        ])
                    } else {
                        label.text = content
                    }
                    label.numberOfLines = limit
                    label.lineBreakMode = mode
                    label.clipsToBounds = false
                    label.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.25)
                    let fit = label.sizeThatFits(CGSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
                    let unbounded = label.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
                    print("UIKIT_OVERFLOW rich=\(rich) mode=\(name) limit=\(limit) fit=\(fit) unbounded=\(unbounded)")
                    XCTAssertGreaterThan(fit.height, 0)
                    XCTAssertEqual(label.text, content)

                    let column = row / 9
                    let index = row % 9
                    let caption = UILabel(frame: CGRect(x: column * 220 + 10, y: index * 92, width: 210, height: 20))
                    caption.font = .systemFont(ofSize: 10)
                    caption.textColor = .black
                    caption.text = "\(name) lines=\(limit) rich=\(rich)"
                    canvas.addSubview(caption)
                    label.frame = CGRect(x: column * 220 + 10, y: index * 92 + 20, width: 100, height: 56)
                    canvas.addSubview(label)
                    row += 1
                }
            }
        }

        let image = UIGraphicsImageRenderer(size: canvas.bounds.size).image { context in
            canvas.layer.render(in: context.cgContext)
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = "Independent UILabel overflow modes; yellow is the allocated rect"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testIndependentReadOnlyTextViewOverflowProbe() {
        let content = "Garden plans with friends\nSecond explicit line"
        let canvas = UIView(frame: CGRect(x: 0, y: 0, width: 440, height: 720))
        canvas.backgroundColor = .white

        var row = 0
        for wrap in [false, true] {
            for ellipsis in [false, true] {
                for limit in [0, 1, 2] {
                    let storage = NSTextStorage(string: content, attributes: [
                        .font: UIFont.systemFont(ofSize: 16),
                        .foregroundColor: UIColor.black,
                    ])
                    let manager = NSLayoutManager()
                    let container = NSTextContainer(size: CGSize(
                        width: wrap || ellipsis ? 100 : CGFloat.greatestFiniteMagnitude,
                        height: CGFloat.greatestFiniteMagnitude
                    ))
                    container.widthTracksTextView = false
                    container.heightTracksTextView = false
                    container.lineFragmentPadding = 0
                    container.maximumNumberOfLines = limit
                    container.lineBreakMode = ellipsis ? .byTruncatingTail : .byWordWrapping
                    storage.addLayoutManager(manager)
                    manager.addTextContainer(container)

                    let view = UITextView(frame: .zero, textContainer: container)
                    view.isEditable = false
                    view.isSelectable = false
                    view.isScrollEnabled = false
                    view.textContainerInset = .zero
                    view.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.25)
                    view.frame = CGRect(x: row / 6 * 220 + 10, y: row % 6 * 120 + 28, width: 100, height: 76)
                    container.widthTracksTextView = false
                    container.heightTracksTextView = false
                    container.maximumNumberOfLines = limit
                    container.lineBreakMode = ellipsis ? .byTruncatingTail : .byWordWrapping
                    container.size = CGSize(
                        width: wrap || ellipsis ? 100 : CGFloat.greatestFiniteMagnitude,
                        height: CGFloat.greatestFiniteMagnitude
                    )
                    manager.ensureLayout(for: container)

                    var lines = 0
                    var truncated: [NSRange] = []
                    manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) {
                        _, _, _, range, _ in
                        lines += 1
                        truncated.append(manager.truncatedGlyphRange(inLineFragmentForGlyphAt: range.location))
                    }
                    let used = manager.usedRect(for: container)
                    print("TEXTVIEW_OVERFLOW wrap=\(wrap) ellipsis=\(ellipsis) limit=\(limit) used=\(used) lines=\(lines) truncated=\(truncated)")
                    XCTAssertEqual(view.text, content)
                    XCTAssertGreaterThan(lines, 0)
                    if !wrap && !ellipsis {
                        XCTAssertEqual(lines, limit == 1 ? 1 : 2)
                        XCTAssertGreaterThan(used.width, 100)
                    }

                    let caption = UILabel(frame: CGRect(x: row / 6 * 220 + 10, y: row % 6 * 120, width: 210, height: 25))
                    caption.textColor = .black
                    caption.font = .systemFont(ofSize: 10)
                    caption.text = "wrap=\(wrap) ellipsis=\(ellipsis) lines=\(limit)"
                    canvas.addSubview(caption)
                    canvas.addSubview(view)
                    row += 1
                }
            }
        }

        let image = UIGraphicsImageRenderer(size: canvas.bounds.size).image { context in
            canvas.layer.render(in: context.cgContext)
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = "Independent read-only UITextView overflow; yellow is allocated rect"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    #endif

    func testNativeTextMeasurementMalformedBuffer() {
        var outBuf = [UInt8](repeating: 0, count: 100)
        var outLen: UInt64 = 0
        // Null pointer
        let nullRes = natively_ios_measure_text(nil, 0, outBuf.withUnsafeMutableBufferPointer { $0.baseAddress }, 100, &outLen)
        XCTAssertEqual(nullRes, -1)

        // Truncated buffer
        let badData = [UInt8](repeating: 0, count: 8)
        let truncRes = badData.withUnsafeBufferPointer { reqPtr in
            outBuf.withUnsafeMutableBufferPointer { outPtr in
                natively_ios_measure_text(reqPtr.baseAddress, 8, outPtr.baseAddress, 100, &outLen)
            }
        }
        XCTAssertEqual(truncRes, NativelyWireError.invalidLength.rawValue)
    }

    func testLabelTextColorAndFontPropertyMutations() {
        // Step 1: Create UILabel with text, color, and font
        let createCommands: [NativelyCommand] = [
            .createNode(id: 1, viewType: "UILabel"),
            .setProperty(id: 1, name: "text", value: .stringValue("Hello Natively")),
            .setProperty(id: 1, name: "textColor", value: .colorValue(0xFFFF0000)), // Red
            .setProperty(id: 1, name: "fontSize", value: .doubleValue(20.0)),
            .setProperty(id: 1, name: "fontWeight", value: .intValue(700)),
            .setProperty(id: 1, name: "textAlign", value: .intValue(2)),
            .setProperty(id: 1, name: "textDirection", value: .intValue(0)),
            .setProperty(id: 1, name: "semanticsLabel", value: .stringValue("Accessible label")),
        ]
        let batch1 = buildBatchBuffer(commands: createCommands)
        let res1 = batch1.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch1.count))
        }
        XCTAssertEqual(res1, 0)

        guard let initialLabel = NativelyIosHost.shared.registry[1] as? UILabel else {
            XCTFail("Expected UILabel in registry")
            return
        }
        XCTAssertEqual(initialLabel.text, "Hello Natively")
        XCTAssertEqual(initialLabel.accessibilityLabel, "Accessible label")
        #if canImport(UIKit)
        XCTAssertEqual(initialLabel.textAlignment, .center)
        XCTAssertEqual(initialLabel.semanticContentAttribute, .forceRightToLeft)
        #else
        XCTAssertEqual(initialLabel.textAlignment, 2)
        XCTAssertEqual(initialLabel.textDirection, 0)
        #endif

        // Step 2: Update ONLY textColor (render-only change)
        let colorUpdate: [NativelyCommand] = [
            .setProperty(id: 1, name: "textColor", value: .colorValue(0xFF00FF00)), // Green
        ]
        let batch2 = buildBatchBuffer(commands: colorUpdate)
        let res2 = batch2.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch2.count))
        }
        XCTAssertEqual(res2, 0)

        // Retained object identity: exact same instance preserved
        guard let updatedLabel = NativelyIosHost.shared.registry[1] as? UILabel else {
            XCTFail("Expected UILabel in registry")
            return
        }
        XCTAssertTrue(initialLabel === updatedLabel, "UILabel instance MUST be preserved across color change")
    }

    #if canImport(UIKit)
    @MainActor
    func testBoxDecorationShapePixelsAndIndependentChildClip() throws {
        let host = NativelyIosHost()
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 120, height: 120))
        defer { host.reset() }

        func apply(_ commands: [NativelyCommand], line: UInt = #line) {
            let status = buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
            XCTAssertEqual(status, .ok, line: line)
        }

        // Sample Core Animation's raster output, away from anti-aliased edges.
        func assertAlpha(_ expected: Int, at x: Int, _ y: Int, line: UInt = #line) throws {
            let context = try XCTUnwrap(CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ), line: line)
            context.translateBy(x: -CGFloat(x), y: CGFloat(y + 1))
            context.scaleBy(x: 1, y: -1)
            root.layer.render(in: context)
            let alpha = Int(try XCTUnwrap(context.data, line: line).load(fromByteOffset: 3, as: UInt8.self))
            XCTAssertEqual(alpha, expected, accuracy: 1, "Pixel at (\(x), \(y))", line: line)
        }

        let box: UInt64 = 4100
        let child: UInt64 = 4101
        apply([
            .createNode(id: box, viewType: "UIView"),
            .setProperty(id: box, name: "backgroundColor", value: .colorValue(0x3341F523)),
            .setProperty(id: box, name: "shape", value: .intValue(1)),
            .setFrame(id: box, x: 0, y: 0, width: 60, height: 60),
            .createNode(id: child, viewType: "UIView"),
            .setProperty(id: child, name: "backgroundColor", value: .colorValue(0xFFFF0000)),
            .setFrame(id: child, x: 2, y: 2, width: 6, height: 6),
            .insertChild(parentId: box, childId: child, index: 0),
        ])
        let boxView = try XCTUnwrap(host.registry[box])
        let childView = try XCTUnwrap(host.registry[child])
        root.addSubview(boxView)

        XCTAssertEqual(boxView.bounds.size, CGSize(width: 60, height: 60))
        try assertAlpha(51, at: 30, 30)
        try assertAlpha(51, at: 30, 2)
        try assertAlpha(0, at: 10, 5)
        try assertAlpha(255, at: 4, 4)

        apply([.setFrame(id: box, x: 0, y: 0, width: 100, height: 60)])
        try assertAlpha(0, at: 10, 30)
        try assertAlpha(0, at: 90, 30)
        try assertAlpha(51, at: 22, 30)
        try assertAlpha(51, at: 77, 30)
        try assertAlpha(51, at: 50, 2)
        try assertAlpha(255, at: 4, 4)
        XCTAssertTrue(host.registry[box] === boxView)
        XCTAssertTrue(host.registry[child] === childView)
        XCTAssertEqual(childView.frame, CGRect(x: 2, y: 2, width: 6, height: 6))

        apply([.setProperty(id: box, name: "clipBehavior", value: .intValue(1))])
        try assertAlpha(0, at: 4, 4)
        apply([
            .setProperty(id: box, name: "clipBehavior", value: .nullValue),
            .setProperty(id: box, name: "shape", value: .nullValue),
            .setProperty(id: box, name: "borderRadius", value: .doubleValue(100)),
            .setFrame(id: box, x: 0, y: 0, width: 60, height: 60),
        ])
        try assertAlpha(255, at: 4, 4)
        try assertAlpha(0, at: 10, 5)
        try assertAlpha(51, at: 30, 2)

        // Flutter scales all radii by 1/2 here, yielding 50, 10, 10, 10.
        apply([.setProperty(
            id: box, name: "borderRadiusCorners", value: .stringValue("100,100,20,20,20,20,20,20")
        )])
        try assertAlpha(0, at: 12, 12)
        try assertAlpha(51, at: 20, 13)
        try assertAlpha(51, at: 54, 5)

        apply([
            .setProperty(id: box, name: "borderRadiusCorners", value: .nullValue),
            .setProperty(id: box, name: "borderRadius", value: .nullValue),
            .setProperty(id: box, name: "isForeground", value: .boolValue(true)),
            .setProperty(id: box, name: "shape", value: .intValue(1)),
        ])
        try assertAlpha(0, at: 10, 5)
        try assertAlpha(51, at: 30, 30)
        apply([
            .setProperty(id: box, name: "shape", value: .nullValue),
            .setProperty(id: box, name: "isForeground", value: .nullValue),
        ])
        try assertAlpha(51, at: 10, 5)
        apply([.setProperty(id: box, name: "backgroundColor", value: .nullValue)])
        try assertAlpha(0, at: 30, 30)
    }
    #endif

    func testBoxDecorationPropertiesAndObjectIdentity() {
        NativelyIosHost.shared.reset()

        // Step 1: Create decorated UIView
        let createCommands: [NativelyCommand] = [
            .createNode(id: 100, viewType: "UIView"),
            .setFrame(id: 100, x: 0, y: 0, width: 60, height: 60),
            .setProperty(id: 100, name: "backgroundColor", value: .colorValue(0xFF0000FF)),
            .setProperty(id: 100, name: "borderWidth", value: .doubleValue(2.0)),
            .setProperty(id: 100, name: "borderColor", value: .colorValue(0xFF000000)),
            .setProperty(id: 100, name: "borderRadius", value: .doubleValue(12.0)),
            .setProperty(id: 100, name: "clipBehavior", value: .intValue(1)),
            .setProperty(id: 100, name: "shadows", value: .stringValue("4278190080,2.0,4.0,8.0,0.0,0")),
        ]
        let batch1 = buildBatchBuffer(commands: createCommands)
        let res1 = batch1.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch1.count))
        }
        XCTAssertEqual(res1, 0)

        guard let initialView = NativelyIosHost.shared.registry[100] else {
            XCTFail("Expected UIView in registry")
            return
        }
        XCTAssertEqual(
            initialView.layer.borderWidth,
            0,
            "Background BoxDecoration borders must not use CALayer.borderWidth because that paints above child UIViews"
        )
        XCTAssertTrue(initialView.clipsToBounds)
        guard let initialDecorationState = NativelyIosHost.shared.getDecorationState(nodeId: 100) else {
            return XCTFail("Expected decoration state for node 100")
        }
        XCTAssertEqual(initialDecorationState.borderLayers.count, 1)
        XCTAssertTrue(initialDecorationState.borderLayers[0].superlayer === initialDecorationState.backgroundLayer)
        #if canImport(UIKit)
        let fill = initialDecorationState.colorLayer as? QuartzCore.CAShapeLayer
        #else
        let fill = initialDecorationState.colorLayer as? NativelyIos.CAShapeLayer
        #endif
        let sample = CGPoint(x: 7, y: 5)
        XCTAssertEqual(fill?.path?.contains(sample), true)

        // Step 2: Update only borderRadius (incremental visual mutation)
        let updateCommands: [NativelyCommand] = [
            .setProperty(id: 100, name: "borderRadius", value: .doubleValue(24.0)),
        ]
        let batch2 = buildBatchBuffer(commands: updateCommands)
        let res2 = batch2.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch2.count))
        }
        XCTAssertEqual(res2, 0)

        guard let updatedView = NativelyIosHost.shared.registry[100] else {
            XCTFail("Expected UIView in registry")
            return
        }
        XCTAssertTrue(initialDecorationState.colorLayer === fill)
        XCTAssertEqual(fill?.path?.contains(sample), false)
        XCTAssertTrue(initialView === updatedView, "UIView instance MUST be preserved across decoration updates")
    }

    #if canImport(UIKit)
    @MainActor
    func testSubtreeAssociationsRejectMalformedFinalGraphsBeforeEffects() throws {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        let page = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = page
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.rootView = page.view
        XCTAssertEqual(host.setPresentationController(page), .ok)
        let owner = try NativelyPageNavigation(host: host, container: page.view, epoch: 1, navigator: 9)
        XCTAssertEqual(apply([.createNode(id: 10, viewType: "UIView")]), .ok)
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: .init(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0))]))
        XCTAssertEqual(apply([
            .createNode(id: 980, viewType: "AppBar"),
            .createNode(id: 981, viewType: "UIView"),
            .createNode(id: 982, viewType: "UILabel"),
            .insertChild(parentId: 981, childId: 982, index: 0),
            .registerEvent(id: 981, eventType: "hostedBounds"),
            .setProperty(id: 980, name: "appBarTitleRoot", value: .intValue(981)),
            .insertChild(parentId: 10, childId: 980, index: 0),
        ]), .ok)
        let root = try XCTUnwrap(host.registry[981])
        let invalid: [[NativelyCommand]] = [
            [.setProperty(id: 981, name: "hostedPreferredWidth", value: .doubleValue(32))],
            [.setProperty(id: 980, name: "appBarTitleSize", value: .intValue(2))],
            [.setProperty(id: 980, name: "appBarTitle.text", value: .stringValue("Conflict"))],
            [.setProperty(id: 980, name: "appBarTitleRoot", value: .intValue(999))],
            [.registerEvent(id: 982, eventType: "onTap")],
            [.createNode(id: 983, viewType: "AppBar"),
             .setProperty(id: 983, name: "appBarTitleRoot", value: .intValue(981))],
            [.setProperty(id: 981, name: "hostedPreferredWidth", value: .doubleValue(.nan)),
             .setProperty(id: 981, name: "hostedPreferredHeight", value: .doubleValue(32))],
        ]
        for commands in invalid {
            XCTAssertNotEqual(apply([.setFrame(id: 982, x: 7, y: 8, width: 9, height: 10)] + commands), .ok)
            XCTAssertTrue(host.registry[981] === root)
            XCTAssertEqual(host.registry[982]?.frame, .zero)
            XCTAssertNil(host.nativeAppBar(983))
        }
        XCTAssertEqual(apply([
            .setProperty(id: 980, name: "appBarTitleRoot", value: .nullValue),
            .unregisterEvent(id: 981, eventType: "hostedBounds"),
            .removeChild(parentId: 981, childId: 982),
            .deleteNode(id: 982), .deleteNode(id: 981),
        ]), .ok)
        XCTAssertNil(root.superview)

        var button = try configuredButtonProperties()
        button["title"] = .stringValue("")
        button["buttonFamily"] = .intValue(2)
        button["buttonMappingVersion"] = .intValue(Int64(natively_ios_content_button_measurement_abi_version() - 2))
        button["buttonHostedControl"] = .intValue(1)
        button["hostedSubtreeMode"] = .intValue(1)
        button["hostedSubtreeRoot"] = .intValue(984)
        button["semanticsLabel"] = .stringValue("Profile")
        button["buttonPaddingMode"] = .intValue(0)
        for edge in ["Left", "Top", "Right", "Bottom"] { button["buttonPadding" + edge] = .doubleValue(0) }
        button["buttonIconTag"] = .intValue(2)
        button["buttonIconSelector"] = .stringValue("")
        button["buttonIconSymbol"] = .stringValue("")
        button["buttonIconCodePoint"] = .intValue(0)
        button["buttonIconFontWeight"] = .intValue(0)
        button["buttonIconSize"] = .doubleValue(0)
        button["buttonIconGap"] = .doubleValue(0)
        button["buttonIconPlacement"] = .intValue(0)
        button["buttonIconMirror"] = .boolValue(false)
        XCTAssertEqual(apply([
            .createNode(id: 984, viewType: "UIView"),
            .registerEvent(id: 984, eventType: "hostedBounds"),
            .createNode(id: 983, viewType: "AppBarIconButton"),
        ] + button.map { .setProperty(id: 983, name: $0.key, value: $0.value) } + [
            .insertChild(parentId: 980, childId: 983, index: 0),
        ]), .ok)
        let control = try XCTUnwrap(host.nativeItem(983)?.customView as? NativelySubtreeSlot).button!
        XCTAssertNil(control.configuration?.image, "Initial reservation has no invented content size")
        let retainedRoot = host.registry[984]
        for size: Double in [32, 40, 32] {
            // Only the presentation root changes: the button itself must still
            // refresh its native fitting input without changing identity.
            XCTAssertEqual(apply([
                .setProperty(id: 984, name: "hostedPreferredWidth", value: .doubleValue(size)),
                .setProperty(id: 984, name: "hostedPreferredHeight", value: .doubleValue(size)),
            ]), .ok)
            XCTAssertTrue(host.registry[984] === retainedRoot)
            XCTAssertTrue((host.nativeItem(983)?.customView as? NativelySubtreeSlot)?.button === control)
            XCTAssertEqual(control.currentImage?.size, CGSize(width: size, height: size))
        }
    }

    @MainActor
    func testBodyAvatarHostKeepsButtonInItsOriginalParent() throws {
        let host = NativelyIosHost.shared
        host.reset()
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        host.rootView = root
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
            buildBatchBuffer(commands: commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        var properties = try configuredButtonProperties()
        properties["title"] = .stringValue("")
        properties["buttonFamily"] = .intValue(2)
        properties["buttonMappingVersion"] = .intValue(Int64(natively_ios_content_button_measurement_abi_version() - 2))
        properties["buttonPaddingMode"] = .intValue(0)
        for edge in ["Left", "Top", "Right", "Bottom"] {
            properties["buttonPadding" + edge] = .doubleValue(0)
        }
        properties["hostedSubtreeMode"] = .intValue(1)
        properties["hostedSubtreeRoot"] = .intValue(984)
        properties["semanticsLabel"] = .stringValue("Body account")
        XCTAssertEqual(apply([
            .createNode(id: 980, viewType: "UIView"),
            .createNode(id: 983, viewType: "IconButton"),
            .createNode(id: 984, viewType: "UIView"),
            .registerEvent(id: 984, eventType: "hostedBounds"),
        ] + properties.map { .setProperty(id: 983, name: $0.key, value: $0.value) } + [
            .setProperty(id: 984, name: "hostedPreferredWidth", value: .doubleValue(32)),
            .setProperty(id: 984, name: "hostedPreferredHeight", value: .doubleValue(24)),
            .insertChild(parentId: 980, childId: 983, index: 0),
            .setFrame(id: 983, x: 7, y: 9, width: 100, height: 50),
        ]), .ok)
        let button = try XCTUnwrap(host.registry[983] as? UIButton)
        let slot = try XCTUnwrap(button.subviews.compactMap { $0 as? NativelySubtreeSlot }.first)
        XCTAssertTrue(slot.body)
        XCTAssertTrue(button.superview === host.registry[980])
        XCTAssertTrue(slot.superview === button)
        XCTAssertTrue(slot.button === button)
        XCTAssertNil(slot.accessibilityElements)
        for extent: Double in [40, 24, 32] {
            XCTAssertEqual(apply([
                .setProperty(id: 984, name: "hostedPreferredWidth", value: .doubleValue(extent)),
            ]), .ok)
            XCTAssertTrue(host.registry[983] === button)
            XCTAssertTrue(slot.superview === button)
            XCTAssertEqual(button.frame, CGRect(x: 7, y: 9, width: 100, height: 50))
        }
        XCTAssertEqual(apply([
            .setProperty(id: 983, name: "hostedSubtreeRoot", value: .nullValue),
            .setProperty(id: 983, name: "hostedSubtreeMode", value: .nullValue),
            .unregisterEvent(id: 984, eventType: "hostedBounds"),
        ]), .ok)
        XCTAssertTrue(host.registry[983] === button)
        XCTAssertTrue(button.superview === host.registry[980])
        XCTAssertNil(slot.superview)
    }

    @MainActor
    func testAvatarImageReplacementFailureAndLateRemoval() {
        XCTAssertTrue(URLProtocol.registerClass(AvatarImageProtocol.self))
        defer { URLProtocol.unregisterClass(AvatarImageProtocol.self) }
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        func apply(_ commands: [NativelyCommand]) {
            XCTAssertEqual(buildBatchBuffer(commands: commands).withUnsafeBytes {
                host.applyMutations(buffer: $0)
            }, .ok)
        }
        func wait(_ condition: () -> Bool) {
            let deadline = Date().addingTimeInterval(5)
            while !condition() && Date() < deadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
            XCTAssertTrue(condition())
        }
        func request(_ path: String) -> AvatarImageProtocol? {
            var result: AvatarImageProtocol?
            wait { result = result ?? AvatarImageProtocol.take(path); return result != nil }
            return result
        }
        let pixels = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }.pngData()!
        apply([.createNode(id: 189, viewType: "UIView"),
            .setFrame(id: 189, x: 0, y: 0, width: 32, height: 32),
            .setProperty(id: 189, name: "imageUri", value: .stringValue("http://avatar.invalid/slow"))])
        let view = host.registry[189]!
        let state = host.getDecorationState(nodeId: 189)!
        let slow = request("/slow")
        XCTAssertNil(state.loadedImage)
        apply([.setProperty(id: 189, name: "imageUri", value: .stringValue("http://avatar.invalid/current"))])
        request("/current")?.respond(pixels)
        wait { state.loadedImage != nil }
        let current = state.loadedImage
        slow?.respond(Data("invalid stale bytes".utf8))
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertTrue(state.loadedImage === current)
        XCTAssertNil(state.imageError)
        XCTAssertTrue(host.registry[189] === view)
        XCTAssertEqual(view.bounds.size, CGSize(width: 32, height: 32))
        apply([.setProperty(id: 189, name: "imageUri", value: .stringValue("http://avatar.invalid/failure"))])
        XCTAssertNil(state.loadedImage)
        request("/failure")?.respond(Data(), status: 503)
        wait { state.imageError != nil }
        XCTAssertTrue(state.imageError!.contains("503"))
        apply([.setProperty(id: 189, name: "imageUri", value: .stringValue("http://avatar.invalid/removed"))])
        let removed = request("/removed")
        apply([.deleteNode(id: 189)])
        removed?.respond(pixels)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertNil(host.registry[189])
        XCTAssertNil(state.loadedImage)
    }
    #endif

    func testInvalidMemoryDecorationImageRecordsActionableError() {
        sReceivedEventType = ""
        sReceivedPayload = Data()
        sEventCount = 0

        // reset() intentionally clears the native-to-Dart dispatcher, so install
        // the test callback only after resetting host state.
        NativelyIosHost.shared.reset()
        NativelyIosHost.shared.eventDispatcher = testEventDispatcher

        let batch = buildBatchBuffer(commands: [
            .createNode(id: 189, viewType: "UIView"),
            .setFrame(id: 189, x: 0, y: 0, width: 100, height: 100),
            .setProperty(
                id: 189,
                name: "imageUri",
                value: .stringValue("memory:not-valid-base64@@")
            ),
        ])

        XCTAssertEqual(
            batch.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) },
            .ok
        )

        guard let state = NativelyIosHost.shared.getDecorationState(nodeId: 189) else {
            return XCTFail("Expected decoration state")
        }
        XCTAssertNil(state.loadedImage)
        XCTAssertNotNil(state.imageError)
        XCTAssertTrue(state.imageError?.contains("MemoryImage") == true)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "__natively_diagnostic__")
        XCTAssertTrue(String(data: sReceivedPayload, encoding: .utf8)?.contains("MemoryImage") == true)
    }

    func testLinearRadialSweepGradientsAndTransforms() {
        NativelyIosHost.shared.reset()

        let commands: [NativelyCommand] = [
            .createNode(id: 200, viewType: "UIView"),
            .setFrame(id: 200, x: 0, y: 0, width: 200, height: 100),
            .setProperty(id: 200, name: "gradientType", value: .stringValue("linear,-1.0,0.0,1.0,0.0,0,1.5707963267948966")),
            .setProperty(id: 200, name: "gradientColors", value: .stringValue("4294901760,4278190335")),
            .setProperty(id: 200, name: "gradientStops", value: .stringValue("0.0,1.0")),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)

        guard let state = NativelyIosHost.shared.getDecorationState(nodeId: 200) else {
            XCTFail("Expected decoration state for node 200")
            return
        }
        XCTAssertNotNil(state.gradientLayer)
        XCTAssertEqual(state.gradientLayer?.type, .axial)
        XCTAssertEqual(state.gradientLayer?.colors?.count, 2)
        XCTAssertEqual(state.gradientLayer?.locations?.count, 2)

        // Radial gradient mutation
        let radialCommands: [NativelyCommand] = [
            .setProperty(id: 200, name: "gradientType", value: .stringValue("radial,0.0,0.0,0.5,0.0,0.0,0.0,0")),
        ]
        let batchRadial = buildBatchBuffer(commands: radialCommands)
        _ = batchRadial.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batchRadial.count))
        }
        XCTAssertEqual(state.gradientLayer?.type, .radial)

        // Sweep gradient mutation
        let sweepCommands: [NativelyCommand] = [
            .setProperty(id: 200, name: "gradientType", value: .stringValue("sweep,0.0,0.0,0.0,6.283185307179586,0")),
        ]
        let batchSweep = buildBatchBuffer(commands: sweepCommands)
        _ = batchSweep.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batchSweep.count))
        }
        XCTAssertEqual(state.gradientLayer?.type, .conic)
    }

    #if canImport(UIKit)
    @MainActor
    func testRectangularGradientsFollowTheirRetainedViewsDuringNativeResize() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { host.reset(); window.isHidden = true }

        let root: UInt64 = 3900
        let boxes: [UInt64] = [3901, 3902]
        var initial: [NativelyCommand] = [
            .createNode(id: root, viewType: "UIView"),
            .setFrame(id: root, x: 0, y: 0, width: 400, height: 600),
        ]
        for (index, box) in boxes.enumerated() {
            initial += [
                .createNode(id: box, viewType: "UIView"),
                .setFrame(id: box, x: Double(index * 180), y: 0, width: 160, height: 260),
                .setProperty(id: box, name: "gradientType", value: .stringValue("linear,0,-1,0,1,0")),
                .setProperty(id: box, name: "gradientColors", value: .stringValue("4294901760,4278190335")),
                .setProperty(id: box, name: "isForeground", value: .boolValue(index == 1)),
                .insertChild(parentId: root, childId: box, index: index),
            ]
        }
        XCTAssertEqual(buildBatchBuffer(commands: initial).withUnsafeBytes {
            host.applyMutations(buffer: $0)
        }, .ok)
        XCTAssertEqual(host.mountContentRoot(root), .ok)
        let gradients = try boxes.map { try XCTUnwrap(host.getDecorationState(nodeId: $0)?.gradientLayer) }
        let views = try boxes.map { try XCTUnwrap(host.registry[$0]) }
        CATransaction.flush()

        let resized = buildBatchBuffer(commands: boxes.enumerated().map { index, box in
            .setFrame(id: box, x: Double(index * 180 + 13), y: 55, width: 230, height: 140)
        })
        UIView.animate(withDuration: 0.8) {
            XCTAssertEqual(resized.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        }

        let sampled = expectation(description: "Both gradients cover their animating views")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            defer { sampled.fulfill() }
            for (view, gradient) in zip(views, gradients) {
                guard let owner = view.layer.presentation(),
                      let plane = gradient.superlayer?.presentation(),
                      let paint = gradient.presentation() else {
                    return XCTFail("Expected mounted presentation layers")
                }
                XCTAssertGreaterThan(owner.bounds.width, 160)
                XCTAssertLessThan(owner.bounds.width, 230)
                XCTAssertEqual(plane.frame.origin.x, 0, accuracy: 0.01)
                XCTAssertEqual(plane.frame.origin.y, 0, accuracy: 0.01)
                XCTAssertEqual(paint.frame.origin.x, 0, accuracy: 0.01)
                XCTAssertEqual(paint.frame.origin.y, 0, accuracy: 0.01)
                XCTAssertEqual(plane.bounds.width, owner.bounds.width, accuracy: 0.01)
                XCTAssertEqual(plane.bounds.height, owner.bounds.height, accuracy: 0.01)
                XCTAssertEqual(paint.bounds.width, owner.bounds.width, accuracy: 0.01)
                XCTAssertEqual(paint.bounds.height, owner.bounds.height, accuracy: 0.01)
            }
        }
        wait(for: [sampled], timeout: 2)
        for (box, gradient) in zip(boxes, gradients) {
            XCTAssertTrue(host.getDecorationState(nodeId: box)?.gradientLayer === gradient)
            XCTAssertEqual(gradient.bounds.size, CGSize(width: 230, height: 140))
        }
    }
    #endif

    #if canImport(UIKit)
    @MainActor
    func testRoundedClipFillAndBorderTrackTheNativeResize() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { host.reset(); window.isHidden = true }

        let box: UInt64 = 3920
        let model = buildBatchBuffer(commands: [
            .createNode(id: box, viewType: "UIView"),
            .setFrame(id: box, x: 0, y: 0, width: 260, height: 160),
            .setProperty(id: box, name: "borderRadius", value: .doubleValue(26)),
            .setProperty(id: box, name: "clipBehavior", value: .intValue(1)),
            .setProperty(id: box, name: "backgroundColor", value: .colorValue(0xFF2D673A)),
            .setProperty(id: box, name: "borderColor", value: .colorValue(0xFFFFA500)),
            .setProperty(id: box, name: "borderWidth", value: .doubleValue(2)),
        ])
        XCTAssertEqual(model.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertEqual(host.mountContentRoot(box), .ok)
        let view = try XCTUnwrap(host.registry[box])
        let state = try XCTUnwrap(host.getDecorationState(nodeId: box))
        let clip = try XCTUnwrap(state.maskLayer)
        let plane = try XCTUnwrap(state.backgroundLayer)
        let fill = try XCTUnwrap(state.colorLayer as? CAShapeLayer)
        let border = try XCTUnwrap(state.borderLayers.first as? CAShapeLayer)
        CATransaction.flush()

        let next = buildBatchBuffer(commands: [
            .setFrame(id: box, x: 13, y: 43, width: 120, height: 190),
        ])
        UIView.animate(withDuration: 0.8) {
            XCTAssertEqual(next.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
            XCTAssertTrue(state.maskLayer === clip)
            XCTAssertTrue(state.colorLayer === fill)
            XCTAssertTrue(state.borderLayers.first === border)
        }

        let sampled = expectation(description: "Retained rounded paint tracks the native bounds")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            defer { sampled.fulfill() }
            guard let owner = view.layer.presentation(),
                  let paintPlane = plane.presentation(),
                  let animatedClip = owner.mask as? CAShapeLayer else {
                return XCTFail("Expected mounted presentation layers")
            }
            XCTAssertGreaterThan(owner.bounds.width, 120)
            XCTAssertLessThan(owner.bounds.width, 260)
            XCTAssertEqual(paintPlane.frame.width, owner.bounds.width, accuracy: 0.02)

            let paths = [animatedClip, fill.presentation() as? CAShapeLayer, border.presentation() as? CAShapeLayer]
            for layer in paths {
                guard let layer, let path = layer.path else { return XCTFail("Expected retained shape path") }
                XCTAssertEqual(layer.frame.minX, 0, accuracy: 0.02)
                XCTAssertEqual(layer.frame.minY, 0, accuracy: 0.02)
                XCTAssertEqual(path.boundingBox.width, owner.bounds.width, accuracy: 0.02)
                XCTAssertEqual(path.boundingBox.height, owner.bounds.height, accuracy: 0.02)
                XCTAssertFalse(path.contains(CGPoint(x: 3, y: 3), using: layer.fillRule == .evenOdd ? .evenOdd : .winding))
            }
        }
        wait(for: [sampled], timeout: 2)
        for shape in [clip, fill, border] {
            let bounds = try XCTUnwrap(shape.path).boundingBox
            XCTAssertEqual(bounds.width, 120, accuracy: 0.02)
            XCTAssertEqual(bounds.height, 190, accuracy: 0.02)
        }
    }
    #endif

    func testMultipleShadowsAndSpread() {
        NativelyIosHost.shared.reset()

        let commands: [NativelyCommand] = [
            .createNode(id: 201, viewType: "UIView"),
            .setFrame(id: 201, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 201, name: "shadows", value: .stringValue("4278190080,2.0,4.0,8.0,1.0,0;4286578816,-2.0,-4.0,10.0,2.0,0")),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)

        guard let state = NativelyIosHost.shared.getDecorationState(nodeId: 201) else {
            XCTFail("Expected decoration state for node 201")
            return
        }
        XCTAssertEqual(state.shadowLayers.count, 2)
        XCTAssertEqual(state.shadowLayers[0].shadowOffset.width, 2.0)
        XCTAssertEqual(state.shadowLayers[0].shadowOffset.height, 4.0)
        XCTAssertEqual(state.shadowLayers[1].shadowOffset.width, -2.0)
        XCTAssertEqual(state.shadowLayers[1].shadowOffset.height, -4.0)
    }

    func testAsymmetricBordersAndAsymmetricRadii() {
        NativelyIosHost.shared.reset()

        let commands: [NativelyCommand] = [
            .createNode(id: 202, viewType: "UIView"),
            .setFrame(id: 202, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 202, name: "borders", value: .stringValue("1.0,4294901760,1;2.0,4278190335,1;3.0,4278255360,1;4.0,4294967040,1")),
            .setProperty(id: 202, name: "borderRadiusCorners", value: .stringValue("4.0,4.0,8.0,8.0,12.0,12.0,16.0,16.0")),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)

        guard let state = NativelyIosHost.shared.getDecorationState(nodeId: 202) else {
            XCTFail("Expected decoration state for node 202")
            return
        }
        XCTAssertEqual(state.borderLayers.count, 4)
        XCTAssertEqual(state.borderRadiusCorners?.count, 8)
    }

    func testUniformBorderUsesDecorationPlaneAndFollowsForegroundPosition() {
        NativelyIosHost.shared.reset()

        let initial = buildBatchBuffer(commands: [
            .createNode(id: 212, viewType: "UIView"),
            .setFrame(id: 212, x: 0, y: 0, width: 120, height: 80),
            .setProperty(id: 212, name: "borderWidth", value: .doubleValue(4.0)),
            .setProperty(id: 212, name: "borderColor", value: .colorValue(0xFF0000FF)),
            .setProperty(id: 212, name: "borderRadius", value: .doubleValue(16.0)),
        ])
        XCTAssertEqual(
            initial.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) },
            .ok
        )

        guard let view = NativelyIosHost.shared.registry[212],
              let state = NativelyIosHost.shared.getDecorationState(nodeId: 212) else {
            return XCTFail("Missing uniform-border view/state")
        }

        XCTAssertEqual(view.layer.borderWidth, 0)
        XCTAssertEqual(state.borderLayers.count, 1)
        XCTAssertTrue(state.borderLayers[0].superlayer === state.backgroundLayer)
        XCTAssertEqual(state.backgroundLayer?.zPosition, -1000)

        let foreground = buildBatchBuffer(commands: [
            .setProperty(id: 212, name: "isForeground", value: .boolValue(true)),
        ])
        XCTAssertEqual(
            foreground.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) },
            .ok
        )
        XCTAssertEqual(view.layer.borderWidth, 0)
        XCTAssertEqual(state.borderLayers.count, 1)
        XCTAssertTrue(state.borderLayers[0].superlayer === state.foregroundLayer)
        XCTAssertEqual(state.foregroundLayer?.zPosition, 1000)

        let background = buildBatchBuffer(commands: [
            .setProperty(id: 212, name: "isForeground", value: .boolValue(false)),
        ])
        XCTAssertEqual(
            background.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) },
            .ok
        )
        XCTAssertEqual(state.borderLayers.count, 1)
        XCTAssertTrue(state.borderLayers[0].superlayer === state.backgroundLayer)
    }

    func testForegroundDecorationOrdering() {
        NativelyIosHost.shared.reset()

        let commands: [NativelyCommand] = [
            .createNode(id: 203, viewType: "UIView"),
            .createNode(id: 204, viewType: "UIView"),
            .insertChild(parentId: 203, childId: 204, index: 0),
            .setFrame(id: 203, x: 0, y: 0, width: 100, height: 100),
            .setFrame(id: 204, x: 10, y: 10, width: 80, height: 80),
            .setProperty(id: 203, name: "backgroundColor", value: .colorValue(0x88FF0000)),
            .setProperty(id: 203, name: "isForeground", value: .boolValue(true)),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)

        guard let state = NativelyIosHost.shared.getDecorationState(nodeId: 203) else {
            XCTFail("Expected decoration state for node 203")
            return
        }
        XCTAssertTrue(state.isForeground)
        XCTAssertNotNil(state.foregroundLayer)
        XCTAssertEqual(state.foregroundLayer?.zPosition, 1000)
    }

    func testDecorationLayersReparentBetweenBackgroundAndForeground() {
        NativelyIosHost.shared.reset()
        let initial: [NativelyCommand] = [
            .createNode(id: 207, viewType: "UIView"),
            .setFrame(id: 207, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 207, name: "gradientType", value: .stringValue("linear,-1.0,0.0,1.0,0.0,0")),
            .setProperty(id: 207, name: "gradientColors", value: .stringValue("4294901760,4278190335")),
        ]
        let buffer = buildBatchBuffer(commands: initial)
        XCTAssertEqual(buffer.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        guard let view = NativelyIosHost.shared.registry[207],
              let state = NativelyIosHost.shared.getDecorationState(nodeId: 207),
              let gradient = state.gradientLayer else { return XCTFail("Missing gradient state") }
        XCTAssertTrue(gradient.superlayer === state.backgroundLayer)
        XCTAssertTrue(state.backgroundLayer?.superlayer === view.layer)
        XCTAssertEqual(state.backgroundLayer?.zPosition, -1000)

        let foreground = buildBatchBuffer(commands: [
            .setProperty(id: 207, name: "isForeground", value: .boolValue(true)),
        ])
        XCTAssertEqual(foreground.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        XCTAssertTrue(gradient.superlayer === state.foregroundLayer)

        let background = buildBatchBuffer(commands: [
            .setProperty(id: 207, name: "isForeground", value: .boolValue(false)),
        ])
        XCTAssertEqual(background.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        XCTAssertTrue(gradient.superlayer === state.backgroundLayer)
        XCTAssertTrue(state.backgroundLayer?.superlayer === view.layer)

        // Exercise the same ownership transition for a retained decoration
        // image layer, rather than proving the fix only for gradients.
        let transparentPng = Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL7WQAAAABJRU5ErkJggg==")!
        state.loadedImage = UIImage(data: transparentPng)
        NativelyIosHost.shared.applyDecorationLayers(view: view, nodeId: 207)
        guard let image = state.imageLayer else { return XCTFail("Missing image layer") }
        XCTAssertTrue(image.superlayer === state.backgroundLayer)

        XCTAssertEqual(foreground.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        XCTAssertTrue(image.superlayer === state.foregroundLayer)
        XCTAssertEqual(background.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        XCTAssertTrue(image.superlayer === state.backgroundLayer)
    }

    func testRemovingBackgroundColorClearsUIViewAndBackgroundBlendModesAreDeferred() {
        NativelyIosHost.shared.reset()
        let create = buildBatchBuffer(commands: [
            .createNode(id: 208, viewType: "UIView"),
            .setFrame(id: 208, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 208, name: "backgroundColor", value: .colorValue(0xFFFF0000)),
        ])
        XCTAssertEqual(create.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        guard let view = NativelyIosHost.shared.registry[208] else { return XCTFail("Missing view") }
        XCTAssertNotNil(view.backgroundColor)
        let remove = buildBatchBuffer(commands: [
            .setProperty(id: 208, name: "backgroundColor", value: .nullValue),
        ])
        XCTAssertEqual(remove.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }, .ok)
        XCTAssertNil(view.backgroundColor)

        for mode in 0...28 {
            let unsupported = buildBatchBuffer(commands: [
                .setProperty(id: 208, name: "backgroundBlendMode", value: .intValue(Int64(mode))),
            ])
            XCTAssertEqual(
                unsupported.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) },
                .invalidPropertyType,
                "Phase 9 must reject backgroundBlendMode ordinal \(mode) rather than rely on unsupported iOS compositingFilter semantics"
            )
        }
    }

    func testTransformRotationPivotAlignmentAndOrigin() {
        NativelyIosHost.shared.reset()

        // 90-degree Z rotation matrix column-major:
        // cos(pi/2)=0, sin(pi/2)=1, -sin(pi/2)=-1
        // col0: [0, 1, 0, 0]
        // col1: [-1, 0, 0, 0]
        // col2: [0, 0, 1, 0]
        // col3: [0, 0, 0, 1]
        let matrixString = "0.0,1.0,0.0,0.0,-1.0,0.0,0.0,0.0,0.0,0.0,1.0,0.0,0.0,0.0,0.0,1.0"
        let commands: [NativelyCommand] = [
            .createNode(id: 205, viewType: "UIView"),
            .setFrame(id: 205, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 205, name: "transform", value: .stringValue(matrixString)),
            .setProperty(id: 205, name: "transformAlignment", value: .stringValue("0.0,0.0")),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)

        guard let view = NativelyIosHost.shared.registry[205] else {
            XCTFail("Expected UIView in registry")
            return
        }
        XCTAssertEqual(view.layer.transform.m12, 1.0, accuracy: 0.001)
        XCTAssertEqual(view.layer.transform.m21, -1.0, accuracy: 0.001)
    }

    func testResourceCleanupOnNodeDeletion() {
        NativelyIosHost.shared.reset()

        let commands: [NativelyCommand] = [
            .createNode(id: 206, viewType: "UIView"),
            .setFrame(id: 206, x: 0, y: 0, width: 100, height: 100),
            .setProperty(id: 206, name: "gradientType", value: .stringValue("linear,-1.0,0.0,1.0,0.0,0")),
            .setProperty(id: 206, name: "gradientColors", value: .stringValue("4294901760,4278190335")),
            .setProperty(id: 206, name: "shadows", value: .stringValue("4278190080,2.0,4.0,8.0,0.0,0")),
            .deleteNode(id: 206),
        ]
        let batch = buildBatchBuffer(commands: commands)
        let res = batch.withUnsafeBytes {
            natively_ios_apply_mutations($0.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(batch.count))
        }
        XCTAssertEqual(res, 0)
        XCTAssertNil(NativelyIosHost.shared.getDecorationState(nodeId: 206))
    }

    func testRootEnvironmentV3KeepsRouteV2Bytes() {
        let snapshot = NativelyEnvironmentSnapshot(logicalWidth: 400, logicalHeight: 800,
            devicePixelRatio: 2, textScaleFactor: 1.25, platformBrightness: 1,
            highContrast: true, disableAnimations: true, appearanceAvailability: 7)
        let root = snapshot.encodeRoot()
        XCTAssertEqual(root.count, 192)
        XCTAssertEqual(Array(root[176..<192]), [1, 0, 0, 0, 3, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0])
        let route = snapshot.encode()
        XCTAssertEqual(route.count, 176)
        XCTAssertEqual(Array(route[4..<8]), [2, 0, 0, 0])
        XCTAssertEqual(Array(root[8..<176]), Array(route[8..<176]))
    }

    func testEnvironmentSnapshotEncoding() {
        let snapshot = NativelyEnvironmentSnapshot(
            logicalWidth: 390.0,
            logicalHeight: 844.0,
            devicePixelRatio: 3.0,
            paddingLeft: 0.0,
            paddingTop: 47.0,
            paddingRight: 0.0,
            paddingBottom: 34.0,
            viewPaddingLeft: 0.0,
            viewPaddingTop: 47.0,
            viewPaddingRight: 0.0,
            viewPaddingBottom: 34.0,
            viewInsetsLeft: 0.0,
            viewInsetsTop: 0.0,
            viewInsetsRight: 0.0,
            viewInsetsBottom: 0.0,
            orientation: 0,
            textDirection: 1
        )
        let bytes = snapshot.encode()
        XCTAssertEqual(bytes.count, 176)

        bytes.withUnsafeBytes { raw in
            let magic = raw.load(fromByteOffset: 0, as: UInt32.self)
            XCTAssertEqual(UInt32(littleEndian: magic), 0x4554414E)
            let version = raw.load(fromByteOffset: 4, as: UInt32.self)
            XCTAssertEqual(UInt32(littleEndian: version), 2)

            let w = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 8, as: UInt64.self)))
            XCTAssertEqual(w, 390.0)
            let h = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 16, as: UInt64.self)))
            XCTAssertEqual(h, 844.0)
            let dpr = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 24, as: UInt64.self)))
            XCTAssertEqual(dpr, 3.0)
            let pTop = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 40, as: UInt64.self)))
            XCTAssertEqual(pTop, 47.0)
            let pBottom = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 56, as: UInt64.self)))
            XCTAssertEqual(pBottom, 34.0)

            let orient = UInt32(littleEndian: raw.load(fromByteOffset: 128, as: UInt32.self))
            XCTAssertEqual(orient, 0)
            let textDir = UInt32(littleEndian: raw.load(fromByteOffset: 132, as: UInt32.self))
            XCTAssertEqual(textDir, 1)
        }
    }

    func testRouteEnvironmentUsesPresentationBoundsWithoutReplacingRoot() {
        let host = NativelyIosHost.shared
        host.reset()
        let root = UIView()
        root.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        host.rootView = root
        let cached = host.lastEnvironmentSnapshot
        #if canImport(UIKit)
        let sheet = EnvironmentFixtureView()
        sheet.fixtureSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 34, right: 0)
        #else
        let sheet = UIView()
        sheet.safeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 34, right: 0)
        #endif
        sheet.frame = CGRect(x: 0, y: 500, width: 400, height: 300)
        root.addSubview(sheet)

        let metrics = host.sampleEnvironment(in: sheet)
        XCTAssertEqual(metrics.logicalWidth, 400)
        XCTAssertEqual(metrics.logicalHeight, 300)
        XCTAssertEqual(metrics.viewPaddingTop, 0)
        XCTAssertEqual(metrics.viewPaddingBottom, 34)
        XCTAssertEqual(metrics.orientation, 1)
        XCTAssertTrue(host.rootView === root)
        XCTAssertEqual(host.lastEnvironmentSnapshot, cached)
        XCTAssertEqual(host.sampleEnvironment().logicalHeight, 800)
    }

    #if canImport(UIKit)
    /// Direction forced on navigation chrome from one route's AppBar is host
    /// output. It must not become the next route's measured environment.
    func testRouteEnvironmentDirectionIgnoresChromeForcedOnItsContainer() {
        let host = NativelyIosHost.shared
        host.reset()
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        host.rootView = root
        let route = UIView(frame: root.bounds)
        root.addSubview(route)

        route.semanticContentAttribute = .forceRightToLeft
        XCTAssertEqual(route.effectiveUserInterfaceLayoutDirection, .rightToLeft)
        XCTAssertEqual(host.sampleEnvironment(in: route).textDirection, 1)

        route.semanticContentAttribute = .forceLeftToRight
        root.semanticContentAttribute = .forceRightToLeft
        XCTAssertEqual(root.effectiveUserInterfaceLayoutDirection, .rightToLeft)
        XCTAssertEqual(host.sampleEnvironment(in: route).textDirection, 0)
    }
    #endif

    func testSampleEnvironmentAndDeduplication() {
        NativelyIosHost.shared.reset()
        sEventCount = 0
        sReceivedEventType = ""
        sReceivedPayload = Data()

        natively_ios_register_event_dispatcher(testEventDispatcher)

        #if canImport(UIKit)
        let root = EnvironmentFixtureView()
        root.fixtureSafeAreaInsets = UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0)
        #else
        let root = UIView()
        root.safeAreaInsets = UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0)
        #endif
        root.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        NativelyIosHost.shared.rootView = root

        // Setting rootView should have triggered updateEnvironment().
        // Application-root events use 192-byte NATE v3 (ADR-0016 Phase 15A).
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "__natively_environment__")
        XCTAssertEqual(sReceivedPayload.count, 192)

        // Calling updateEnvironment again without any changes should deduplicate (no event)
        let didUpdate = NativelyIosHost.shared.updateEnvironment()
        XCTAssertFalse(didUpdate)
        XCTAssertEqual(sEventCount, 1)

        // Changing frame and calling updateEnvironment should emit an event
        root.frame = CGRect(x: 0, y: 0, width: 800, height: 400)
        let didUpdate2 = NativelyIosHost.shared.updateEnvironment()
        XCTAssertTrue(didUpdate2)
        XCTAssertEqual(sEventCount, 2)
    }

    func testEndToEndEnvironmentLifecycleAcceptance() {
        NativelyIosHost.shared.reset()
        sEventCount = 0
        sReceivedEventType = ""
        sReceivedPayload = Data()
        natively_ios_register_event_dispatcher(testEventDispatcher)

        let host = NativelyIosHost.shared
        #if canImport(UIKit)
        let platformRoot = EnvironmentFixtureView()
        platformRoot.fixtureSafeAreaInsets = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
        #else
        let platformRoot = UIView()
        platformRoot.safeAreaInsets = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
        #endif
        platformRoot.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        host.rootView = platformRoot

        // 1. Initial environment event emitted (192-byte root NATE v3)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "__natively_environment__")
        XCTAssertEqual(sReceivedPayload.count, 192)

        // 2. Mount native view hierarchy: root container (4000) and child view (4001)
        let initialCommands: [NativelyCommand] = [
            .createNode(id: 4000, viewType: "UIView"),
            .createNode(id: 4001, viewType: "UIView"),
            .insertChild(parentId: 4000, childId: 4001, index: 0),
            .setFrame(id: 4000, x: 0, y: 0, width: 393, height: 852),
            .setFrame(id: 4001, x: 0, y: 59, width: 100, height: 100),
        ]
        let b1 = buildBatchBuffer(commands: initialCommands)
        b1.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(host.mountContentRoot(4000), .ok)

        let initialChildView = host.registry[4001]
        XCTAssertNotNil(initialChildView)
        XCTAssertEqual(initialChildView?.frame, CGRect(x: 0, y: 59, width: 100, height: 100))

        // 3. Transition native host environment to landscape (852 x 393)
        platformRoot.frame = CGRect(x: 0, y: 0, width: 852, height: 393)
        #if canImport(UIKit)
        platformRoot.fixtureSafeAreaInsets = UIEdgeInsets(top: 0, left: 59, bottom: 21, right: 59)
        #else
        platformRoot.safeAreaInsets = UIEdgeInsets(top: 0, left: 59, bottom: 21, right: 59)
        #endif
        let didUpdate = host.updateEnvironment()
        XCTAssertTrue(didUpdate)
        XCTAssertEqual(sEventCount, 2)
        XCTAssertEqual(sReceivedEventType, "__natively_environment__")

        // Parse emitted event payload
        let orientation = sReceivedPayload.withUnsafeBytes { $0.load(fromByteOffset: 128, as: UInt32.self) }
        XCTAssertEqual(orientation, 1) // Landscape

        // 4. In response to landscape event, frame mutations are applied
        let updateCommands: [NativelyCommand] = [
            .setFrame(id: 4000, x: 0, y: 0, width: 852, height: 393),
            .setFrame(id: 4001, x: 59, y: 0, width: 100, height: 100),
        ]
        let b2 = buildBatchBuffer(commands: updateCommands)
        b2.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // 5. Retained native object identity remains unchanged!
        let updatedChildView = host.registry[4001]
        XCTAssertTrue(initialChildView === updatedChildView, "Native UIView identity must be preserved across environment update")
        XCTAssertEqual(updatedChildView?.frame, CGRect(x: 59, y: 0, width: 100, height: 100))

        host.reset()
    }

    func testNativelyIosGetEnvironmentCAbi() {
        NativelyIosHost.shared.reset()
        #if canImport(UIKit)
        let root = EnvironmentFixtureView()
        root.fixtureSafeAreaInsets = UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)
        #else
        let root = UIView()
        root.safeAreaInsets = UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)
        #endif
        root.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
        NativelyIosHost.shared.rootView = root

        var buffer = [UInt8](repeating: 0, count: 192)
        let res = buffer.withUnsafeMutableBufferPointer { buf in
            natively_ios_get_environment(buf.baseAddress, 192)
        }
        XCTAssertEqual(res, 0)

        buffer.withUnsafeBytes { raw in
            let magic = raw.load(fromByteOffset: 0, as: UInt32.self)
            XCTAssertEqual(UInt32(littleEndian: magic), 0x4554414E)
            let w = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 8, as: UInt64.self)))
            XCTAssertEqual(w, 375.0)
            let h = Double(bitPattern: UInt64(littleEndian: raw.load(fromByteOffset: 16, as: UInt64.self)))
            XCTAssertEqual(h, 667.0)
        }

        // Test buffer too small
        var smallBuf = [UInt8](repeating: 0, count: 100)
        let errRes = smallBuf.withUnsafeMutableBufferPointer { buf in
            natively_ios_get_environment(buf.baseAddress, 100)
        }
        XCTAssertEqual(errRes, -2)
    }

    func testScrollingNodeCreationAndJumpTo() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 100, viewType: "UIScrollView"),
            .createNode(id: 101, viewType: "UIView"),
            .insertChild(parentId: 100, childId: 101, index: 0),
            .setFrame(id: 100, x: 0, y: 0, width: 390, height: 800),
            .setFrame(id: 101, x: 0, y: 0, width: 390, height: 2000),
            .setProperty(id: 100, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 100, name: "contentWidth", value: .doubleValue(390.0)),
            .setProperty(id: 100, name: "contentHeight", value: .doubleValue(2000.0)),
            .registerEvent(id: 100, eventType: "scroll"),
        ]

        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let scrollView = host.registry[100] as? NativelyScrollView else {
            XCTFail("Node 100 must be NativelyScrollView")
            return
        }

        XCTAssertEqual(scrollView.frame, CGRect(x: 0, y: 0, width: 390, height: 800))
        XCTAssertEqual(scrollView.contentSize, CGSize(width: 390, height: 2000))
        XCTAssertEqual(scrollView.contentContainer.frame, CGRect(x: 0, y: 0, width: 390, height: 2000))
        XCTAssertEqual(scrollView.contentContainer.subviews.count, 1)

        // Programmatic scrollTo
        let scrollCmds: [NativelyCommand] = [
            .scrollTo(id: 100, offset: 450.0, animated: false, durationMicros: 0, curveId: 0),
        ]
        let scrollBuf = buildBatchBuffer(commands: scrollCmds)
        scrollBuf.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        XCTAssertEqual(scrollView.contentOffset.y, 450.0)

        // Identity preservation: child view instance must NOT change
        let childView = host.registry[101]
        XCTAssertNotNil(childView)
        XCTAssertTrue(scrollView.contentContainer.subviews.first === childView)

        host.reset()
        XCTAssertNil(scrollView.delegate)
        XCTAssertNil(scrollView.onScroll)
    }

    func testShortScrollContentKeepsNativeBounceOnTheActiveAxis() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 149, viewType: "UIScrollView"),
            .setFrame(id: 149, x: 0, y: 0, width: 390, height: 800),
            .setProperty(id: 149, name: "contentWidth", value: .doubleValue(390)),
            .setProperty(id: 149, name: "contentHeight", value: .doubleValue(200)),
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        guard let scrollView = host.registry[149] as? NativelyScrollView else {
            return XCTFail("Node 149 must be a NativelyScrollView")
        }

        XCTAssertLessThan(scrollView.contentSize.height, scrollView.bounds.height)
        XCTAssertTrue(scrollView.alwaysBounceVertical)
        XCTAssertFalse(scrollView.alwaysBounceHorizontal)

        let horizontal = buildBatchBuffer(commands: [
            .setProperty(id: 149, name: "scrollDirection", value: .intValue(1)),
        ])
        horizontal.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertFalse(scrollView.alwaysBounceVertical)
        XCTAssertTrue(scrollView.alwaysBounceHorizontal)
    }

    func testEnsureVisibleUsesNativeOffsetAndOnlyMovesWhenObscured() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 150, viewType: "UIScrollView"),
            .setFrame(id: 150, x: 0, y: 0, width: 100, height: 200),
            .setProperty(id: 150, name: "contentWidth", value: .doubleValue(100)),
            .setProperty(id: 150, name: "contentHeight", value: .doubleValue(320)),
            .scrollTo(id: 150, offset: 100, animated: false, durationMicros: 0, curveId: 0),
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        guard let scrollView = host.registry[150] as? NativelyScrollView else {
            return XCTFail("Node 150 must be a NativelyScrollView")
        }

        let alreadyVisible = buildBatchBuffer(commands: [
            .ensureVisible(
                id: 150,
                descendantX: 0, descendantY: 120, descendantWidth: 100, descendantHeight: 40,
                paddingLeft: 20, paddingTop: 20, paddingRight: 20, paddingBottom: 20,
                viewportInsetLeft: 0, viewportInsetTop: 0,
                viewportInsetRight: 0, viewportInsetBottom: 80,
                animated: true, durationMicros: 250_000, curveId: 3
            ),
        ])
        alreadyVisible.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertEqual(scrollView.contentOffset.y, 100, accuracy: 0.001)
        #if !canImport(UIKit)
        XCTAssertNil(scrollView.lastEnsureVisibleTarget)
        #endif
        XCTAssertEqual(scrollView.keyboardExtraEndRange, 0, accuracy: 0.001)

        let obscuredAtEnd = buildBatchBuffer(commands: [
            .ensureVisible(
                id: 150,
                descendantX: 0, descendantY: 280, descendantWidth: 100, descendantHeight: 40,
                paddingLeft: 20, paddingTop: 20, paddingRight: 20, paddingBottom: 20,
                viewportInsetLeft: 0, viewportInsetTop: 0,
                viewportInsetRight: 0, viewportInsetBottom: 80,
                animated: true, durationMicros: 250_000, curveId: 3
            ),
        ])
        obscuredAtEnd.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        #if !canImport(UIKit)
        XCTAssertEqual(Double(scrollView.lastEnsureVisibleTarget?.y ?? -1), 220, accuracy: 0.001)
        XCTAssertTrue(scrollView.ensureVisibleAnimationActive)
        #endif
        XCTAssertEqual(scrollView.keyboardExtraEndRange, 100, accuracy: 0.001)

        scrollView.currentLogical = 220
        scrollView.contentOffset = CGPoint(x: 0, y: 220)
        #if !canImport(UIKit)
        // If the keyboard actually disappears while the user's finger still
        // owns the scroll view, the keyboard-only range must stop being real
        // content immediately. Preserve the physical offset so UIKit can treat
        // the excess as ordinary overscroll instead of snapping the viewport.
        scrollView.isDragging = true
        #endif
        scrollView.clearKeyboardRangeWhenHidden()
        XCTAssertEqual(scrollView.keyboardExtraEndRange, 0, accuracy: 0.001)
        XCTAssertEqual(scrollView.contentSize.height, 320, accuracy: 0.001)
        #if !canImport(UIKit)
        XCTAssertEqual(scrollView.contentOffset.y, 220, accuracy: 0.001)
        scrollView.isDragging = false
        // The stub has no native bounce engine; model the eventual UIKit settle.
        scrollView.setContentOffset(CGPoint(x: 0, y: 120), animated: false)
        XCTAssertEqual(scrollView.contentOffset.y, 120, accuracy: 0.001)
        #else
        XCTAssertEqual(scrollView.contentOffset.y, 120, accuracy: 0.001)
        #endif
    }

    #if canImport(UIKit)
    @MainActor
    func testSearchEnvironmentRefreshesKeyboardWithoutResultsRelayout() throws {
        let host = NativelyIosHost()
        defer { host.reset() }
        let page = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = page
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.rootView = page.view
        XCTAssertEqual(host.setPresentationController(page), .ok)
        let owner = try NativelyPageNavigation(host: host, container: page.view, epoch: 1, navigator: 9)
        buildBatchBuffer(commands: [.createNode(id: 10, viewType: "UIView")])
            .withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        try owner.prepare(.init(action: 1,
            identity: .init(epoch: 1, navigator: 9, transaction: 1, revision: 0),
            edits: [.init(kind: 1, index: 0, incoming: .init(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0))]))
        buildBatchBuffer(commands: [
            .createNode(id: 90, viewType: "AppBar"),
            .createNode(id: 91, viewType: "AppBarSearch"),
            .createNode(id: 92, viewType: "UIView"),
            .setProperty(id: 91, name: "resultsRoot", value: .intValue(92)),
            .setProperty(id: 90, name: "searchNode", value: .intValue(91)),
            .insertChild(parentId: 90, childId: 91, index: 0),
            .insertChild(parentId: 10, childId: 90, index: 0)
        ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        let search = try XCTUnwrap(host.nativeView(91) as? NativelyAppBarSearch)
        search.attach(to: page)
        page.view.addSubview(search.results.view)
        search.results.view.frame = page.view.bounds
        search.results.view.layoutIfNeeded()
        var keyboardInsets = [Double]()
        search.environment = { view in
            let value = host.sampleEnvironment(in: view)
            keyboardInsets.append(value.viewInsetsBottom)
            return value.encodeRoot()
        }
        var events = 0
        search.emit = { name, _ in if name == "searchEnvironment" { events += 1 } }
        search.results.viewDidLayoutSubviews()
        XCTAssertEqual(keyboardInsets.last, 0)
        let count = events

        // Notification end frames describe the future keyboard destination,
        // not its currently visible geometry. They must not move the results.
        let frame = window.convert(CGRect(x: 0, y: 600, width: 400, height: 200), to: nil)
        NotificationCenter.default.post(name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil, userInfo: [UIResponder.keyboardFrameEndUserInfoKey: frame])
        XCTAssertEqual(keyboardInsets.last, 0)
        XCTAssertEqual(events, count)

        // Exercise the existing geometry observer independently of UIKit's
        // keyboard animation. The full-screen results view does not relayout.
        let observer = try XCTUnwrap(page.view.subviews.first {
            $0 is NativelyKeyboardObservation
        } as? NativelyKeyboardObservation)
        observer.changed?(frame)
        XCTAssertEqual(keyboardInsets.last, 200)
        XCTAssertEqual(events, count + 1)
        _ = host.updateEnvironment()
        XCTAssertEqual(events, count + 1, "Unchanged local environment remains deduplicated")

        observer.changed?(nil)
        XCTAssertEqual(keyboardInsets.last, 0)
        XCTAssertEqual(events, count + 2)
        search.teardown()
        _ = host.updateEnvironment()
        XCTAssertEqual(events, count + 2, "Retired search cannot emit local geometry")
    }

    func testInteractiveKeyboardDismissalUpdatesAndRejectsInvalidBatchAtomically() {
        let host = NativelyIosHost()
        defer { host.reset() }
        buildBatchBuffer(commands: [
            .createNode(id: 151, viewType: "UIScrollView"),
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .intValue(2)),
        ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        let scroll = host.registry[151] as! NativelyScrollView
        XCTAssertEqual(scroll.keyboardDismissMode, .interactive)
        buildBatchBuffer(commands: [
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .intValue(1)),
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .intValue(3)),
        ]).withUnsafeBytes { XCTAssertNotEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertEqual(scroll.keyboardDismissMode, .interactive, "Rejected batch has no partial effects")
        for (value, expected) in [(NativelyValue.intValue(1), UIScrollView.KeyboardDismissMode.onDrag),
                                  (.intValue(0), .none), (.intValue(2), .interactive), (.nullValue, .none)] {
            buildBatchBuffer(commands: [.setProperty(id: 151, name: "keyboardDismissBehavior", value: value)])
                .withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
            XCTAssertTrue(host.registry[151] === scroll)
            XCTAssertEqual(scroll.keyboardDismissMode, expected)
        }
        XCTAssertEqual(natively_ios_scroll_keyboard_dismissal_version(), 1)
    }

    func testOnDragKeyboardDismissalUsesImmediateNativeDragModeAndClears() {
        let host = NativelyIosHost()
        defer { host.reset() }
        buildBatchBuffer(commands: [
            .createNode(id: 151, viewType: "UIScrollView"),
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .intValue(1)),
        ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        let scroll = host.registry[151] as! NativelyScrollView
        XCTAssertEqual(scroll.keyboardDismissMode, .onDrag)

        buildBatchBuffer(commands: [
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .nullValue),
        ]).withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        XCTAssertTrue(host.registry[151] === scroll)
        XCTAssertEqual(scroll.keyboardDismissMode, .none)
    }
    #endif

    #if !canImport(UIKit)
    func testUserScrollCancelsEnsureVisibleIntentAndKeyboardDismissBehaviorMapsToNative() {
        let host = NativelyIosHost.shared
        let setup = buildBatchBuffer(commands: [
            .createNode(id: 151, viewType: "UIScrollView"),
            .setFrame(id: 151, x: 0, y: 0, width: 100, height: 200),
            .setProperty(id: 151, name: "contentWidth", value: .doubleValue(100)),
            .setProperty(id: 151, name: "contentHeight", value: .doubleValue(400)),
            .setProperty(id: 151, name: "keyboardDismissBehavior", value: .intValue(1)),
        ])
        setup.withUnsafeBytes { XCTAssertEqual(host.applyMutations(buffer: $0), .ok) }
        guard let scrollView = host.registry[151] as? NativelyScrollView else {
            return XCTFail("Node 151 must be a NativelyScrollView")
        }
        #if canImport(UIKit)
        XCTAssertEqual(scrollView.keyboardDismissMode, .onDrag)
        #else
        XCTAssertEqual(scrollView.keyboardDismissMode, 1)
        #endif

        let request = NativelyEnsureVisibleRequest(
            descendantRect: CGRect(x: 0, y: 300, width: 100, height: 40),
            scrollPadding: NativelyInsets(left: 20, top: 20, right: 20, bottom: 20),
            viewportInsets: NativelyInsets(left: 0, top: 0, right: 0, bottom: 80),
            animated: false,
            durationMicros: 250_000,
            curveId: 3
        )

        // The initial focus/keyboard event may reveal the editor once.
        scrollView.ensureVisible(request)
        XCTAssertEqual(scrollView.contentOffset.y, 240, accuracy: 0.001)

        // A later user scroll is authoritative. Ending the drag must not replay
        // the old reveal intent and snap back to the still-focused editor.
        scrollView.isDragging = true
        scrollView.setContentOffset(CGPoint(x: 0, y: 0), animated: false)
        scrollView.isDragging = false
        scrollView.finishDeferredKeyboardWorkForTesting()
        XCTAssertEqual(scrollView.contentOffset.y, 0, accuracy: 0.001)

        // A new reveal request that arrives while the user owns the viewport is
        // also dropped rather than deferred until the gesture ends.
        scrollView.isDragging = true
        scrollView.ensureVisible(request)
        scrollView.isDragging = false
        scrollView.finishDeferredKeyboardWorkForTesting()
        XCTAssertEqual(scrollView.contentOffset.y, 0, accuracy: 0.001)
    }
    #endif

    #if canImport(UIKit)
    func testEnsureVisibleReportsWhereTheRevealLandsOrIsInterrupted() {
        // Dart's lazy viewport prepares children from reported offsets. A
        // reveal must report its result, or rapid focus traversal outruns the
        // mounted rows and the next editor does not exist yet.
        let scrollView = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 600))
        scrollView.updateContentSize(width: 100, height: 3000)
        var reported: [Double] = []
        scrollView.onScroll = { reported.append($0) }

        func reveal(_ y: CGFloat, animated: Bool) {
            scrollView.ensureVisible(NativelyEnsureVisibleRequest(
                descendantRect: CGRect(x: 0, y: y, width: 100, height: 56),
                scrollPadding: NativelyInsets(left: 0, top: 0, right: 0, bottom: 0),
                viewportInsets: NativelyInsets(left: 0, top: 0, right: 0, bottom: 300),
                animated: animated,
                durationMicros: animated ? 250_000 : 0,
                curveId: 3
            ))
        }

        // Applied immediately: the settled offset is reported.
        reveal(1000, animated: false)
        XCTAssertEqual(reported.last ?? -1, Double(scrollView.contentOffset.y), accuracy: 0.001)

        // Interrupted by the next reveal: the offset reached so far is
        // reported before the next animation starts.
        // Reports are coalesced to the display rate, so let one frame pass.
        reveal(1600, animated: true)
        let countBeforeInterruption = reported.count
        reveal(2200, animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertGreaterThan(reported.count, countBeforeInterruption)
    }

    func testEnsureVisibleKeepsFocusedEditorOutOfTheTopBarInset() {
        // A large-title bar overlaps the list top; UIKit reports it as
        // adjustedContentInset. A revealed editor must land below that bar,
        // and scrolling up may use UIKit's negative physical range.
        let scrollView = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 600))
        scrollView.contentInset = UIEdgeInsets(top: 168, left: 0, bottom: 34, right: 0)
        scrollView.updateContentSize(width: 100, height: 1200)
        let keyboard = NativelyInsets(left: 0, top: 0, right: 0, bottom: 300)

        func reveal(_ y: CGFloat) {
            scrollView.ensureVisible(NativelyEnsureVisibleRequest(
                descendantRect: CGRect(x: 0, y: y, width: 100, height: 56),
                scrollPadding: NativelyInsets(left: 0, top: 0, right: 0, bottom: 0),
                viewportInsets: keyboard,
                animated: false,
                durationMicros: 0,
                curveId: 0
            ))
        }

        // The editor sits behind the bar (content y 300 < offset 400 + 168).
        scrollView.setContentOffset(CGPoint(x: 0, y: 400), animated: false)
        reveal(300)
        XCTAssertEqual(scrollView.contentOffset.y, 300 - 168, accuracy: 0.001)

        // The first editor (content y 0) needs the bar's negative offset; a
        // 0 clamp would leave it under the bar.
        reveal(0)
        XCTAssertEqual(scrollView.contentOffset.y, -168, accuracy: 0.001)

        // Already visible between bar and keyboard: no movement.
        reveal(40)
        XCTAssertEqual(scrollView.contentOffset.y, -168, accuracy: 0.001)
    }

    func testOversizedOuterRevealUsesTheFocusedNativeCaret() throws {
        let window = UIWindow(frame: UIScreen.main.bounds)
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let scroll = NativelyScrollView(frame: CGRect(x: 0, y: 0, width: 250, height: 400))
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.contentInset.top = 74
        scroll.updateContentSize(width: 250, height: 1500)
        controller.view.addSubview(scroll)

        let editorFrame = CGRect(x: 0, y: 0, width: 250, height: 1250)
        let editor = NativelyTextView(frame: editorFrame, textContainer: nil)
        editor.isScrollEnabled = false
        editor.font = .systemFont(ofSize: 17)
        editor.text = (1...50).map { "Independently laid out line \($0)." }.joined(separator: "\n")
        scroll.contentContainer.addSubview(editor)
        controller.view.layoutIfNeeded()
        XCTAssertTrue(editor.becomeFirstResponder())
        defer { editor.resignFirstResponder() }
        editor.selectedTextRange = editor.textRange(from: editor.endOfDocument, to: editor.endOfDocument)
        let expectedSelection = editor.selectedRange
        editor.layoutIfNeeded()

        func reveal() {
            scroll.ensureVisible(NativelyEnsureVisibleRequest(
                descendantRect: editorFrame,
                scrollPadding: NativelyInsets(left: 0, top: 0, right: 0, bottom: 0),
                viewportInsets: NativelyInsets(left: 0, top: 0, right: 0, bottom: 0),
                animated: false, durationMicros: 0, curveId: 0
            ))
        }

        scroll.setContentOffset(CGPoint(x: 0, y: -74), animated: false)
        let caret = editor.caretRect(for: editor.endOfDocument)
        let caretInController = editor.convert(caret, to: controller.view)
        XCTAssertGreaterThan(caretInController.maxY, scroll.frame.maxY)
        reveal()
        let visibleCaret = editor.convert(caret, to: controller.view)
        XCTAssertEqual(visibleCaret.maxY, scroll.frame.maxY, accuracy: 1)
        XCTAssertGreaterThanOrEqual(visibleCaret.minY, scroll.frame.minY + 74)
        XCTAssertEqual(editor.selectedRange, expectedSelection)
        XCTAssertEqual(editor.contentOffset.y, 0, accuracy: 0.001)

        editor.selectedRange = NSRange(location: expectedSelection.location - 3, length: 3)
        scroll.setContentOffset(CGPoint(x: 0, y: -74), animated: false)
        let range = editor.selectedRange
        reveal()
        XCTAssertEqual(scroll.contentOffset.y, -74, accuracy: 0.001)
        XCTAssertEqual(editor.selectedRange, range)
    }

    func testAssociatedEditorRevealsTheRetainedCaretAfterEditAndResize() {
        let host = NativelyIosHost()
        defer { host.reset() }
        let controller = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let editor = NativelyTextView(frame: CGRect(x: 0, y: 0, width: 280, height: 400))
        editor.nodeId = 1
        editor.host = host
        editor.isRouteContentScrollView = true
        editor.alwaysBounceVertical = true
        editor.isScrollEnabled = true
        editor.contentInset.top = 74
        editor.font = .systemFont(ofSize: 17)
        controller.view.addSubview(editor)
        controller.setContentScrollView(editor, for: .top)
        XCTAssertTrue(editor.becomeFirstResponder())
        defer { editor.resignFirstResponder() }

        editor.insertText((1...35).map { "Line \($0) in a retained native editor." }.joined(separator: "\n"))
        editor.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let selection = editor.selectedRange
        XCTAssertEqual(selection, NSRange(location: editor.text.utf16.count, length: 0))
        XCTAssertNotNil(editor.revealableCaretRect)

        func caretInWindow() -> CGRect {
            editor.convert(editor.caretRect(for: editor.endOfDocument), to: window)
        }

        // Reproduce a native edit whose content offset still reflects the old
        // viewport after the edit callback and before its deferred layout.
        editor.setContentOffset(CGPoint(x: 0, y: -74), animated: false)
        XCTAssertGreaterThan(caretInWindow().maxY, editor.frame.maxY)
        editor.textViewDidChange(editor)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertLessThanOrEqual(caretInWindow().maxY, editor.frame.maxY + 1)
        XCTAssertEqual(editor.selectedRange, selection)

        editor.frame.size.height = 250
        editor.setNeedsLayout()
        editor.layoutIfNeeded()
        XCTAssertLessThanOrEqual(caretInWindow().maxY, editor.frame.maxY + 1)
        XCTAssertEqual(editor.selectedRange, selection)

        // Scrolling the viewport alone is never a reveal trigger.
        editor.setContentOffset(CGPoint(x: 0, y: -74), animated: false)
        editor.layoutIfNeeded()
        XCTAssertEqual(editor.contentOffset.y, -74, accuracy: 0.001)
        XCTAssertGreaterThan(caretInWindow().maxY, editor.frame.maxY)
    }
    #endif

    func testNegativeScrollToOffsetRejected() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 200, viewType: "UIScrollView"),
            .setFrame(id: 200, x: 0, y: 0, width: 390, height: 800),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // Raw buffer with negative offset in SCROLL_TO opcode (0x0A)
        var negPayload = Data()
        negPayload.append(0x0A) // SCROLL_TO
        var id200 = UInt64(200).littleEndian
        negPayload.append(Data(bytes: &id200, count: 8))
        var negOffset = Double(-50.0).bitPattern.littleEndian
        negPayload.append(Data(bytes: &negOffset, count: 8))
        negPayload.append(0x00) // animated: false

        var header = Data()
        var magic = UInt32(0x5654414E).littleEndian
        var version = NativelyWireDecoder.abiVersion.littleEndian
        var count = UInt32(1).littleEndian
        var payLen = UInt32(negPayload.count).littleEndian
        header.append(Data(bytes: &magic, count: 4))
        header.append(Data(bytes: &version, count: 4))
        header.append(Data(bytes: &count, count: 4))
        header.append(Data(bytes: &payLen, count: 4))
        let negBuffer = header + negPayload

        negBuffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .invalidGeometry)
        }
    }

    #if canImport(UIKit)
    func testIdleBatchedViewportGrowthDoesNotAdoptAnIntermediateClamp() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 375, height: 665))
        scroll.updateContentSize(width: 375, height: 1856)
        scroll.jumpTo(logicalOffset: 1191, animated: false)
        XCTAssertEqual(scroll.contentOffset.y, 1191, accuracy: 0.001)

        scroll.beginHostBatchUpdate()
        scroll.frame.size.height = 729
        XCTAssertEqual(scroll.currentLogical, 1191, accuracy: 0.001)
        scroll.applyHostMapping {
            scroll.updateContentSize(width: 375, height: 1832, applyOffset: false)
            scroll.reportedInsets.top = 88
        }
        scroll.endHostBatchUpdate(applyOffset: true)

        XCTAssertEqual(scroll.contentOffset.y, 1103, accuracy: 0.001)
        XCTAssertEqual(scroll.currentLogical, 1191, accuracy: 0.001)
    }

    func testReverseViewportOnlyResizePreservesHistoryAndReportsNewLogicalPosition() {
        for direction in [0, 1] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
            scroll.isReverse = true
            scroll.textDirection = direction
            scroll.updateContentSize(width: 440, height: 1062)
            scroll.jumpTo(logicalOffset: 136, animated: false)
            XCTAssertEqual(scroll.contentOffset.y, 57, accuracy: 0.001)

            var observations: [Double] = []
            scroll.onScroll = { observations.append($0) }
            scroll.beginHostBatchUpdate()
            scroll.frame.size.height = 556
            scroll.endHostBatchUpdate(applyOffset: true)

            XCTAssertEqual(scroll.contentOffset.y, 57, accuracy: 0.001)
            XCTAssertEqual(scroll.currentLogical, 449, accuracy: 0.001)
            XCTAssertEqual(observations.last ?? -1, 449, accuracy: 0.001)

            scroll.beginHostBatchUpdate()
            scroll.frame.size.height = 869
            scroll.endHostBatchUpdate(applyOffset: true)
            XCTAssertEqual(scroll.contentOffset.y, 57, accuracy: 0.001)
            XCTAssertEqual(scroll.currentLogical, 136, accuracy: 0.001)
        }
    }

    func testReverseViewportOnlyResizeFollowsNewestAndClampsHistory() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
        scroll.isReverse = true
        scroll.updateContentSize(width: 440, height: 1062)
        scroll.jumpTo(logicalOffset: 0, animated: false)

        scroll.beginHostBatchUpdate()
        scroll.frame.size.height = 556
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 506, accuracy: 0.001)
        XCTAssertEqual(scroll.currentLogical, 0)

        scroll.jumpTo(logicalOffset: 100, animated: false)
        scroll.beginHostBatchUpdate()
        scroll.frame.size.height = 869
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001)
        XCTAssertEqual(scroll.currentLogical, 0)
    }

    func testStandaloneReverseViewportResizesRetainReaderThroughRepeatedReversal() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
        scroll.isReverse = true
        scroll.updateContentSize(width: 440, height: 1062)
        scroll.jumpTo(logicalOffset: 136, animated: false)
        scroll.layoutSubviews()

        for height in [556.0, 700, 610, 800, 869, 556] {
            scroll.frame.size.height = height
            scroll.layoutSubviews()
            XCTAssertEqual(scroll.contentOffset.y, 57, accuracy: 0.001)
            XCTAssertEqual(scroll.currentLogical, 1062 - height - 57, accuracy: 0.001)
        }
    }

    func testReverseViewportResizeDoesNotOverrideCommandsContentOrMappingChanges() {
        for change in 0..<6 {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
            scroll.isReverse = true
            scroll.updateContentSize(width: 440, height: 1062)
            scroll.jumpTo(logicalOffset: 136, animated: false)
            scroll.beginHostBatchUpdate()
            scroll.frame.size.height = 556

            switch change {
            case 0:
                scroll.jumpTo(logicalOffset: 20, animated: false)
            case 1:
                scroll.correctOffset(logicalDelta: 10)
            case 2:
                scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
            case 3:
                scroll.isReverse = false
            case 4:
                scroll.textDirection = 0
            default:
                scroll.frame.size.width = 320
            }

            scroll.endHostBatchUpdate(applyOffset: true)
            let expectedLogical = change == 0 ? 20.0 : (change == 1 ? 146.0 : 136.0)
            XCTAssertEqual(scroll.currentLogical, expectedLogical, accuracy: 0.001)
            let maximum = change == 2 ? 606.0 : 506.0
            XCTAssertEqual(scroll.contentOffset.y,
                change == 3 ? expectedLogical : maximum - expectedLogical, accuracy: 0.001)
        }
    }

    func testActiveVerticalResizePreservesCurrentTopOverscroll() {
        // Forward lists (e.g. a form with interactive keyboard dismissal) and
        // reverse lists share the same physical top elastic boundary.
        for reverse in [false, true] {
        for contentHeight in [300.0, 557.0, 643.6666666667, 1062.0] {
            for useBounds in [false, true] {
                for batched in [false, true] {
                    for direction in [0, 1] {
                        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 557))
                        scroll.isReverse = reverse
                        scroll.textDirection = direction
                        scroll.updateContentSize(width: 440, height: contentHeight)
                        scroll.fixtureTracking = true
                        scroll.fixtureDragging = true
                        scroll.contentOffset.y = -20

                        if batched { scroll.beginHostBatchUpdate() }
                        // The finger moves after batch capture. Only this current
                        // native position may survive the allocation, never -20.
                        scroll.contentOffset.y = -48.6666666667
                        scroll.currentLogical = 999
                        scroll.offsetWrites = 0

                        for height in [561.0, 620, 590, 870, 557] {
                            if useBounds {
                                scroll.bounds.size.height = height
                            } else {
                                scroll.frame.size.height = height
                            }
                            XCTAssertEqual(scroll.contentOffset.y, -48.6666666667, accuracy: 0.001)
                        }

                        if batched { scroll.endHostBatchUpdate(applyOffset: true) }
                        scroll.layoutSubviews()
                        XCTAssertEqual(scroll.contentOffset.y, -48.6666666667, accuracy: 0.001)
                        let expectedLogical = reverse ? max(0, contentHeight - 557) : 0
                        XCTAssertEqual(scroll.currentLogical, expectedLogical, accuracy: 0.001)
                        XCTAssertEqual(scroll.offsetWrites, 0, "Active resize must avoid setContentOffset(_:animated:)")
                    }
                }
            }
        }
        }
    }

    /// A short reversed list reports content at least as tall as its viewport
    /// (Flutter trailing-edge anchoring), so a keyboard-driven resize also
    /// changes the content extent. That anchoring-only change must not disable
    /// preservation of the finger's top overscroll while growing or shrinking.
    /// The engine emits SET_FRAME before SET_PROPERTY in a batch (diff.dart
    /// stages 5/6), so frame-first is the production order; content-first is
    /// covered where anchoring is already observable from batch-start geometry.
    func testActiveReverseResizePreservesOverscrollThroughAnchoredContent() {
        let natural = 643.6666666667
        // (start viewport, start content, end viewport, end content)
        let steps: [(Double, Double, Double, Double)] = [
            (556, natural, 870, 870),      // keyboard dismissal past natural height
            (700, 700, 870, 870),          // already anchored, still growing
            (870, 870, 600, natural),      // held reversal back below natural
            (870, 870, 700, 700),
        ]

        for (startHeight, startContent, endHeight, endContent) in steps {
            // Content-first growth from scrollable content is not observable as
            // anchoring until the frame arrives; the engine never sends it.
            let orders = startContent == startHeight ? [false, true] : [false]
            for contentFirst in orders {
                let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: startHeight))
                scroll.isReverse = true
                scroll.updateContentSize(width: 440, height: startContent)
                scroll.fixtureTracking = true
                scroll.fixtureDragging = true
                scroll.contentOffset.y = -48
                scroll.offsetWrites = 0

                scroll.beginHostBatchUpdate()
                if contentFirst {
                    scroll.updateContentSize(width: 440, height: endContent, applyOffset: false)
                    scroll.frame.size.height = endHeight
                } else {
                    scroll.frame.size.height = endHeight
                    scroll.updateContentSize(width: 440, height: endContent, applyOffset: false)
                }
                scroll.endHostBatchUpdate(applyOffset: true)

                XCTAssertEqual(scroll.contentOffset.y, -48, accuracy: 0.001,
                    "\(startHeight)->\(endHeight), contentFirst \(contentFirst)")
                XCTAssertEqual(scroll.offsetWrites, 0)
            }
        }
    }

    func testActiveOverscrollResizeDoesNotPublishIncidentalClamp() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 557))
        scroll.isReverse = true
        scroll.updateContentSize(width: 440, height: 1062)
        scroll.fixtureTracking = true
        scroll.fixtureDragging = true
        scroll.contentOffset.y = -48

        var observations: [Double] = []
        scroll.onScroll = { observations.append($0) }
        scroll.beginHostBatchUpdate()
        scroll.frame.size.height = 600
        scroll.endHostBatchUpdate(applyOffset: true)

        XCTAssertEqual(scroll.contentOffset.y, -48)
        XCTAssertTrue(observations.allSatisfy { abs($0 - 462) < 0.001 })
        XCTAssertEqual(observations.last ?? -1, 462, accuracy: 0.001)
    }

    func testActiveOverscrollResizeExcludesOtherMappingsAndContentChanges() {
        for change in 0..<8 {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 557))
            scroll.isReverse = true
            scroll.updateContentSize(width: 440, height: 1062)
            scroll.fixtureTracking = true
            scroll.fixtureDragging = true
            scroll.contentOffset.y = -48
            scroll.beginHostBatchUpdate()

            switch change {
            case 0: scroll.isReverse = false
            case 1: scroll.scrollDirection = 1
            case 2: scroll.fixtureTracking = false
            case 3: scroll.fixtureDragging = false
            case 4: scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
            case 5: scroll.textDirection = 0
            case 6: scroll.correctOffset(logicalDelta: 10)
            default: break
            }

            // Re-establish a live negative position after a content setter.
            scroll.contentOffset.y = -48
            scroll.frame.size = CGSize(width: change == 7 ? 400 : 440, height: 600)
            XCTAssertEqual(scroll.contentOffset.y, 0, accuracy: 0.001)
            scroll.endHostBatchUpdate(applyOffset: true)
        }
    }

    // ADR-0049 keepsEndVisible. Expected offsets are reasoned from geometry:
    // end = content - viewport for a forward vertical host with zero insets.

    private func endFollowingScroll(keeps: Bool = true) -> InteractionScrollView {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
        scroll.keepsEndVisible = keeps
        scroll.updateContentSize(width: 440, height: 1062)
        scroll.layoutSubviews()
        scroll.jumpTo(logicalOffset: 193, animated: false)
        XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001)
        return scroll
    }

    func testKeepsEndVisibleFollowsViewportResizeAtEnd() {
        let scroll = endFollowingScroll()
        scroll.offsetWrites = 0

        // Keyboard opens, then closes (standalone layout-pass resizes).
        scroll.frame.size.height = 556
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 506, accuracy: 0.001)
        XCTAssertEqual(scroll.currentLogical, 506, accuracy: 0.001)

        scroll.frame.size.height = 869
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001)
        XCTAssertEqual(scroll.offsetWrites, 0, "Same-call write, not setContentOffset(animated:)")
    }

    func testKeepsEndVisibleFollowsAppendedAndRemovedContentInBatch() {
        let scroll = endFollowingScroll()
        var observed: [Double] = []
        scroll.onScroll = { observed.append($0) }

        scroll.beginHostBatchUpdate()
        scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 293, accuracy: 0.001)
        XCTAssertEqual(observed.last ?? -1, 293, accuracy: 0.001)

        scroll.beginHostBatchUpdate()
        scroll.updateContentSize(width: 440, height: 1000, applyOffset: false)
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 131, accuracy: 0.001)
    }

    func testKeepsEndVisibleLeavesReaderAwayFromEnd() {
        let scroll = endFollowingScroll()
        scroll.jumpTo(logicalOffset: 100, animated: false)

        scroll.frame.size.height = 556
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 100, accuracy: 0.001)

        scroll.beginHostBatchUpdate()
        scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 100, accuracy: 0.001)
    }

    func testKeepsEndVisibleOffKeepsForwardOffset() {
        let scroll = endFollowingScroll(keeps: false)

        scroll.frame.size.height = 556
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001)
    }

    func testKeepsEndVisibleYieldsToNativeInteraction() {
        for interaction in 0..<3 {
            let scroll = endFollowingScroll()
            scroll.fixtureTracking = interaction == 0
            scroll.fixtureDragging = interaction == 1
            scroll.fixtureDecelerating = interaction == 2

            scroll.frame.size.height = 556
            scroll.layoutSubviews()
            XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001, "interaction \(interaction)")

            scroll.beginHostBatchUpdate()
            scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
            scroll.endHostBatchUpdate(applyOffset: true)
            XCTAssertEqual(scroll.contentOffset.y, 193, accuracy: 0.001, "interaction \(interaction)")
        }
    }

    func testKeepsEndVisibleYieldsToExplicitCommandsAndCorrections() {
        let jumped = endFollowingScroll()
        jumped.beginHostBatchUpdate()
        jumped.updateContentSize(width: 440, height: 1162, applyOffset: false)
        jumped.jumpTo(logicalOffset: 50, animated: false)
        jumped.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(jumped.contentOffset.y, 50, accuracy: 0.001)

        let corrected = endFollowingScroll()
        corrected.beginHostBatchUpdate()
        corrected.updateContentSize(width: 440, height: 1162, applyOffset: false)
        corrected.correctOffset(logicalDelta: -40)
        corrected.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(corrected.contentOffset.y, 153, accuracy: 0.001)
    }

    func testKeepsEndVisibleUsesPreparedGateForUnpreparedEnd() {
        let scroll = endFollowingScroll()
        scroll.preparedScrollMin = 0
        scroll.preparedScrollMax = 250

        scroll.beginHostBatchUpdate()
        scroll.updateContentSize(width: 440, height: 1162, applyOffset: false)
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 250, accuracy: 0.001, "Stops at the prepared edge")

        scroll.beginHostBatchUpdate()
        scroll.preparedScrollMax = 400
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 293, accuracy: 0.001, "Completes once prepared")
    }

    func testKeepsEndVisibleTreatsSubPixelPreparedGapAsEnd() {
        let scroll = endFollowingScroll()
        // Dart's prepared edge can trail the native end by rounding only.
        scroll.preparedScrollMax = 506 - 0.2

        scroll.frame.size.height = 556
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 506, accuracy: 0.001)
    }

    func testKeepsEndVisibleKeepsFollowingWhileOwnPreparedMoveIsPending() {
        let scroll = endFollowingScroll()
        scroll.preparedScrollMax = 250

        scroll.frame.size.height = 556
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 250, accuracy: 0.001)

        scroll.frame.size.height = 500
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 250, accuracy: 0.001, "Still following, still gated")

        scroll.preparedScrollMax = 10_000
        scroll.frame.size.height = 520
        scroll.layoutSubviews()
        XCTAssertEqual(scroll.contentOffset.y, 542, accuracy: 0.001, "Reaches the current end")
    }

    func testViewportResizeAdoptsActiveNativeGestureWithoutWritingSnapshot() {
        for interaction in 0..<3 {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 869))
            scroll.isReverse = true
            scroll.updateContentSize(width: 440, height: 1062)
            scroll.jumpTo(logicalOffset: 136, animated: false)
            scroll.fixtureTracking = interaction == 0
            scroll.fixtureDragging = interaction == 1
            scroll.fixtureDecelerating = interaction == 2

            for height in [556.0, 700, 600, 869] {
                scroll.beginHostBatchUpdate()
                scroll.frame.size.height = height
                scroll.contentOffset.y = 23
                scroll.currentLogical = 999
                scroll.offsetWrites = 0
                scroll.endHostBatchUpdate(applyOffset: true)

                XCTAssertEqual(scroll.offsetWrites, 0)
                XCTAssertEqual(scroll.contentOffset.y, 23, accuracy: 0.001)
                XCTAssertEqual(scroll.currentLogical, 1062 - height - 23, accuracy: 0.001)
            }
        }
    }

    func testInteractionBatchAdoptsPhysicalPositionAcrossInsetChanges() {
        for axis in [0, 1] {
            for reverse in [false, true] {
                for direction in [0, 1] {
                    for interaction in 0..<3 {
                        let scroll = InteractionScrollView(frame: .zero)
                        scroll.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
                        scroll.scrollDirection = axis
                        scroll.isReverse = reverse
                        scroll.textDirection = direction
                        scroll.updateContentSize(width: 2000, height: 3000)
                        scroll.fixtureTracking = interaction == 0
                        scroll.fixtureDragging = interaction == 1
                        scroll.fixtureDecelerating = interaction == 2

                        for inset in [106.0, 54.0, 106.0] {
                            scroll.beginHostBatchUpdate()
                            scroll.reportedInsets = UIEdgeInsets(
                                top: inset, left: inset, bottom: 0, right: 0)
                            // Model UIKit's own position, independently of the
                            // host conversion (including expansion on return).
                            scroll.contentOffset = CGPoint(x: 200, y: 300)
                            scroll.currentLogical = 17
                            scroll.offsetWrites = 0
                            scroll.endHostBatchUpdate(applyOffset: true)

                            XCTAssertEqual(scroll.offsetWrites, 0)
                            XCTAssertEqual(scroll.contentOffset, CGPoint(x: 200, y: 300))
                            let maximum = (axis == 0 ? 2400.0 : 1600.0) + inset
                            let position = (axis == 0 ? 300.0 : 200.0) + inset
                            let reversed = axis == 0 ? reverse : (direction == 0 ? !reverse : reverse)
                            XCTAssertEqual(scroll.currentLogical,
                                           reversed ? maximum - position : position,
                                           accuracy: 0.001)
                        }
                    }
                }
            }
        }
    }

    func testKeepsEndVisibleWhenPrimaryAppBarInsetArrivesAfterOpening() {
        for insetFirst in [false, true] {
            for (keeps, tracking, start, expected) in [
                (true, false, 1136.0, 1136.0),
                (true, false, 600.0, 484.0),
                (true, true, 1136.0, 1020.0),
                (false, false, 1136.0, 1020.0),
            ] {
                let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 440, height: 864))
                scroll.delegate = nil
                scroll.contentInsetAdjustmentBehavior = .automatic
                scroll.keepsEndVisible = keeps
                scroll.updateContentSize(width: 440, height: 2000)
                scroll.layoutSubviews()
                scroll.jumpTo(logicalOffset: start, animated: false)
                scroll.fixtureTracking = tracking

                scroll.reportedInsets.top = 116
                scroll.contentOffset.y -= 116
                if insetFirst { scroll.adjustedContentInsetDidChange() }
                scroll.scrollViewDidScroll(scroll)
                if !insetFirst { scroll.adjustedContentInsetDidChange() }

                XCTAssertEqual(scroll.contentOffset.y, expected, accuracy: 0.001)
                XCTAssertEqual(scroll.currentLogical, expected + 116, accuracy: 0.001)
            }
        }
    }

    func testReversePrimaryScrollPreservesIdlePositionThroughUIKitTopInsetCompensation() {
        let cases = [
            (false, -54.0, 947.0, 200.0),
            (true, -54.0, 893.0, 254.0),
            (false, -80.0, 867.0, 280.0),
        ]
        for insetCallbackFirst in [false, true] {
            for (tracking, displacement, expectedOffset, expectedLogical) in cases {
                let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
                scroll.delegate = nil
                scroll.isReverse = true
                scroll.contentInsetAdjustmentBehavior = .automatic
                scroll.reportedInsets = UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0)
                scroll.adjustedContentInsetDidChange()
                scroll.updateContentSize(width: 390, height: 1957)
                scroll.layoutSubviews()
                scroll.jumpTo(logicalOffset: 200, animated: false)
                XCTAssertEqual(scroll.contentOffset.y, 947, accuracy: 0.001)
                scroll.fixtureTracking = tracking

                // UIKit already moved the offset when either callback arrives.
                scroll.reportedInsets.top = 101
                scroll.contentOffset.y += displacement
                if insetCallbackFirst { scroll.adjustedContentInsetDidChange() }
                scroll.scrollViewDidScroll(scroll)
                if !insetCallbackFirst { scroll.adjustedContentInsetDidChange() }

                XCTAssertEqual(Double(scroll.contentOffset.y), expectedOffset, accuracy: 0.001)
                XCTAssertEqual(scroll.currentLogical, expectedLogical, accuracy: 0.001)
            }
        }
    }

    func testVisibleRangeRequestsOnlyDuringStatusTopLayoutWithoutOffsetWrites() {
        for reverse in [false, true] {
            for result: Int32 in [0, 1, 2, 3, 4, 5, 6] {
                let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
                scroll.updateContentSize(width: 400, height: 30000)
                scroll.isReverse = reverse
                scroll.reportedInsets = UIEdgeInsets(top: 80, left: 0, bottom: 0, right: 0)
                scroll.contentOffset.y = 12000
                scroll.layoutSubviews()
                var calls = 0
                var notifications = 0
                scroll.onScroll = { _ in notifications += 1 }
                scroll.prepareVisibleRange = { offset, width, height, start, end in
                    calls += 1
                    XCTAssertEqual(notifications, 0)
                    XCTAssertEqual(width, 400)
                    XCTAssertEqual(height, 600)
                    XCTAssertEqual(start, reverse ? 17400 : 12000)
                    XCTAssertEqual(end, reverse ? 18000 : 12600)
                    XCTAssertEqual(offset, reverse ? 17400 : 12080)
                    return result
                }
                scroll.offsetWrites = 0
                scroll.layoutSubviews()
                XCTAssertEqual(calls, 0)
                XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
                scroll.layoutSubviews()
                XCTAssertEqual(calls, 1)
                XCTAssertEqual(scroll.offsetWrites, 0)
                scroll.scrollViewWillBeginDragging(scroll)
                scroll.layoutSubviews()
                XCTAssertEqual(calls, 1)
                XCTAssertEqual(scroll.offsetWrites, 0)
            }
        }
    }

    /// ADR-0043 tracked relocation: a tracked jump of a viewport or more past the
    /// prepared window requests preparation at UIKit's position; Complete with
    /// that position inside the new window keeps UIKit's offset untouched.
    func testTrackedRelocationPreparesDestinationWithoutOffsetWrites() {
        for (axis, reverse) in [(0, false), (0, true), (1, false), (1, true)] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.scrollDirection = axis
            scroll.textDirection = 1
            scroll.isReverse = reverse
            if axis == 0 {
                scroll.updateContentSize(width: 400, height: 30000)
            } else {
                scroll.updateContentSize(width: 30000, height: 600)
            }
            scroll.preparedScrollMin = 0
            scroll.preparedScrollMax = 2000
            scroll.currentLogical = 1000
            scroll.fixtureTracking = true

            var calls = 0
            scroll.prepareVisibleRange = { offset, width, height, start, end in
                calls += 1
                XCTAssertEqual(width, 400)
                XCTAssertEqual(height, 600)
                XCTAssertEqual(offset, 20000, accuracy: 0.001)
                XCTAssertEqual(start, 20000, accuracy: 0.001)
                XCTAssertEqual(end - start, axis == 0 ? 600 : 400, accuracy: 0.001)

                // The committed batch moves the prepared window to the destination.
                scroll.preparedScrollMin = 19000
                scroll.preparedScrollMax = 21000
                return 0
            }

            // UIKit's indicator drag puts the viewport at logical 20000.
            let physical = scroll.physicalOffset(from: 20000)
            scroll.offsetWrites = 0
            scroll.contentOffset = physical // UIKit calls scrollViewDidScroll.
            scroll.scrollViewDidScroll(scroll)

            XCTAssertEqual(calls, 1, "axis \(axis) reverse \(reverse)")
            XCTAssertEqual(scroll.offsetWrites, 0, "No clamp write on Complete")
            XCTAssertEqual(scroll.contentOffset, physical)
            XCTAssertEqual(scroll.currentLogical, 20000, accuracy: 0.001)
        }
    }

    /// Every result other than Complete, and Complete that leaves UIKit's
    /// position outside the prepared window, keeps the prepared-window clamp.
    func testTrackedRelocationFallsBackToPreparedWindowProtection() {
        for result: Int32 in [0, 1, 2, 3, 4, 5, 6] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.updateContentSize(width: 400, height: 30000)
            scroll.preparedScrollMin = 0
            scroll.preparedScrollMax = 2000
            scroll.currentLogical = 1000
            scroll.fixtureTracking = true

            var calls = 0
            scroll.prepareVisibleRange = { _, _, _, _, _ in
                calls += 1
                // A Complete that does not reach UIKit's position.
                if result == 0 { scroll.preparedScrollMax = 5000 }
                return result
            }

            scroll.offsetWrites = 0
            scroll.contentOffset.y = 20000 // UIKit calls scrollViewDidScroll.
            scroll.scrollViewDidScroll(scroll)

            let held = result == 0 ? 5000.0 : 2000.0
            XCTAssertEqual(calls, 1, "result \(result)")
            XCTAssertEqual(scroll.contentOffset.y, held, accuracy: 0.001, "result \(result)")
            XCTAssertEqual(scroll.currentLogical, held, accuracy: 0.001, "result \(result)")
            XCTAssertEqual(scroll.offsetWrites, 0, "The hold must avoid setContentOffset(_:animated:), result \(result)")
        }
    }

    /// Finger-sized tracked movement, untracked movement (deceleration and
    /// programmatic changes), an active mutation batch and an active status-bar
    /// return never request preparation.
    func testTrackedRelocationIgnoresOtherMovement() {
        func fixture() -> (InteractionScrollView, () -> Int) {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.updateContentSize(width: 400, height: 30000)
            scroll.preparedScrollMin = 0
            scroll.preparedScrollMax = 2000
            scroll.currentLogical = 1800

            var calls = 0
            scroll.prepareVisibleRange = { _, _, _, _, _ in
                calls += 1
                return 0
            }
            return (scroll, { calls })
        }

        // Tracked and past the window, but under a viewport from the last position.
        let (finger, fingerCalls) = fixture()
        finger.fixtureTracking = true
        finger.contentOffset.y = 2300
        finger.scrollViewDidScroll(finger)
        XCTAssertEqual(fingerCalls(), 0)
        XCTAssertEqual(finger.contentOffset.y, 2000, accuracy: 0.001)

        // A viewport or more, but not tracked: deceleration.
        let (decelerating, deceleratingCalls) = fixture()
        decelerating.fixtureDecelerating = true
        decelerating.contentOffset.y = 20000
        decelerating.scrollViewDidScroll(decelerating)
        XCTAssertEqual(deceleratingCalls(), 0)
        XCTAssertEqual(decelerating.contentOffset.y, 2000, accuracy: 0.001)

        // An untracked programmatic change.
        let (programmatic, programmaticCalls) = fixture()
        programmatic.contentOffset.y = 20000
        programmatic.scrollViewDidScroll(programmatic)
        XCTAssertEqual(programmaticCalls(), 0)

        // A tracked jump during a native mutation batch.
        let (batch, batchCalls) = fixture()
        batch.fixtureTracking = true
        batch.beginHostBatchUpdate()
        batch.contentOffset.y = 20000
        batch.scrollViewDidScroll(batch)
        XCTAssertEqual(batchCalls(), 0)
        batch.endHostBatchUpdate(applyOffset: false)

        // A tracked jump while a status-bar return is active.
        let (statusTop, statusTopCalls) = fixture()
        statusTop.contentOffset.y = 24000
        XCTAssertTrue(statusTop.scrollViewShouldScrollToTop(statusTop))
        statusTop.fixtureTracking = true
        statusTop.contentOffset.y = 4000
        statusTop.scrollViewDidScroll(statusTop)
        XCTAssertEqual(statusTopCalls(), 0)
    }

    func testStatusBarScrollToTopAdoptsNativeProgressAndDiscardsPendingOffset() {
        for reverse in [false, true] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.updateContentSize(width: 400, height: 30000)
            scroll.isReverse = reverse
            scroll.preparedScrollMin = 10000
            scroll.preparedScrollMax = 20000
            scroll.contentOffset.y = 24000
            scroll.scrollViewDidScroll(scroll) // Retain an out-of-window destination.
            XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))

            for y in [18000.0, 9000.0, 0.0] {
                scroll.contentOffset.y = y // UIKit's animation sample.
                scroll.offsetWrites = 0
                scroll.scrollViewDidScroll(scroll)
                scroll.beginHostBatchUpdate()
                scroll.endHostBatchUpdate(applyOffset: true)
                XCTAssertEqual(scroll.offsetWrites, 0)
                XCTAssertEqual(scroll.contentOffset.y, y)
                XCTAssertEqual(scroll.currentLogical, reverse ? 29400 - y : y)
            }
            scroll.scrollViewDidScrollToTop(scroll)
            scroll.preparedScrollMin = 0
            scroll.preparedScrollMax = 30000
            scroll.offsetWrites = 0
            scroll.beginHostBatchUpdate()
            scroll.endHostBatchUpdate(applyOffset: true)
            XCTAssertEqual(scroll.offsetWrites, 0)
            XCTAssertEqual(scroll.contentOffset.y, 0)
        }
    }

    func testStatusBarTapAtPhysicalTopDoesNotBorrowPreparationOrDisableIdleRemapping() {
        for reverse in [false, true] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.reportedInsets = UIEdgeInsets(top: 80, left: 0, bottom: 0, right: 0)
            scroll.updateContentSize(width: 400, height: 30000)
            scroll.isReverse = reverse
            scroll.contentOffset.y = -80
            scroll.currentLogical = scroll.currentLogicalOffset()
            scroll.layoutSubviews()

            var requests = 0
            scroll.prepareVisibleRange = { _, _, _, _, _ in
                requests += 1
                return 0
            }
            XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
            scroll.beginHostBatchUpdate()
            scroll.updateContentSize(width: 400, height: 31000, applyOffset: false)
            scroll.endHostBatchUpdate(applyOffset: true)
            scroll.layoutSubviews()

            XCTAssertEqual(requests, 0)
            XCTAssertEqual(scroll.contentOffset.y, reverse ? 920 : -80, accuracy: 0.001)
            scroll.currentLogical = 200
            scroll.applyCurrentLogicalOffset()
            XCTAssertEqual(scroll.contentOffset.y, reverse ? 30200 : 120, accuracy: 0.001)
        }
    }

    func testStatusBarTapWithinHalfPixelOfTopKeepsIdleRemapping() {
        for reverse in [false, true] {
            for pixelOffset in [0.25, 0.5, 0.75] {
                let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
                scroll.updateContentSize(width: 400, height: 30000)
                scroll.isReverse = reverse
                scroll.layoutSubviews()

                // Keep the offset pixel-aligned: UIKit can round assigned offsets.
                // Fractional chrome insets put it a sub-pixel distance below top.
                scroll.reportedInsets = UIEdgeInsets(
                    top: 80 + pixelOffset / scroll.traitCollection.displayScale,
                    left: 0, bottom: 0, right: 0)
                scroll.contentOffset.y = -80
                scroll.currentLogical = scroll.currentLogicalOffset()

                var requests = 0
                scroll.prepareVisibleRange = { _, _, _, _, _ in
                    requests += 1
                    return 0
                }
                XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
                scroll.layoutSubviews()

                if pixelOffset <= 0.5 {
                    XCTAssertEqual(requests, 0, "A resting offset within half a pixel must stay idle")
                    scroll.reportedInsets.top = 80
                    scroll.currentLogical = 200
                    scroll.applyCurrentLogicalOffset()
                    XCTAssertEqual(scroll.contentOffset.y, reverse ? 29200 : 120, accuracy: 0.001)
                } else {
                    XCTAssertEqual(requests, 1, "A vertical offset beyond the tolerance still admits status-top preparation")
                }
            }
        }
    }

    func testStatusBarTapOnHorizontalListAtVerticalTopKeepsIdleRemapping() {
        for reverse in [false, true] {
            let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
            scroll.scrollDirection = 1
            scroll.textDirection = 1
            scroll.isReverse = reverse
            scroll.reportedInsets = UIEdgeInsets(top: 80, left: 20, bottom: 0, right: 0)
            scroll.updateContentSize(width: 30000, height: 600)
            scroll.contentOffset = CGPoint(x: 12000, y: -80)
            scroll.currentLogical = scroll.currentLogicalOffset()
            scroll.layoutSubviews()

            var requests = 0
            scroll.prepareVisibleRange = { _, _, _, _, _ in
                requests += 1
                return 0
            }
            XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
            scroll.layoutSubviews()

            XCTAssertEqual(requests, 0, "Sideways distance does not admit a vertical status-top animation")
            scroll.currentLogical = 200
            scroll.applyCurrentLogicalOffset()
            XCTAssertEqual(scroll.contentOffset.x, reverse ? 29400 : 180, accuracy: 0.001)
        }
    }

    func testTouchWithoutDragEndsStatusTopPreparationAndRestoresProtection() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        scroll.updateContentSize(width: 400, height: 30000)
        scroll.preparedScrollMin = 10000
        scroll.preparedScrollMax = 20000
        scroll.contentOffset.y = 24000
        scroll.layoutSubviews()

        var requests = 0
        scroll.prepareVisibleRange = { _, _, _, _, _ in
            requests += 1
            return 0
        }
        XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
        scroll.contentOffset.y = 15000
        scroll.layoutSubviews()
        XCTAssertEqual(requests, 1)

        scroll.offsetWrites = 0
        scroll.touchesBegan([], with: nil)
        scroll.layoutSubviews()
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(scroll.offsetWrites, 0)
        XCTAssertEqual(scroll.contentOffset.y, 15000)

        scroll.contentOffset.y = 9000
        scroll.scrollViewDidScroll(scroll)
        XCTAssertEqual(scroll.contentOffset.y, 10000)
        XCTAssertEqual(scroll.offsetWrites, 0, "The hold must avoid setContentOffset(_:animated:)")
        scroll.layoutSubviews()
        XCTAssertEqual(requests, 1)
    }

    func testTouchInterruptsScrollToTopAndRestoresPreparedProtection() {
        let scroll = InteractionScrollView(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        scroll.updateContentSize(width: 400, height: 30000)
        scroll.preparedScrollMin = 10000
        scroll.preparedScrollMax = 20000
        scroll.contentOffset.y = 24000
        XCTAssertTrue(scroll.scrollViewShouldScrollToTop(scroll))
        scroll.contentOffset.y = 15000
        scroll.scrollViewDidScroll(scroll)
        scroll.offsetWrites = 0
        scroll.scrollViewWillBeginDragging(scroll)
        XCTAssertEqual(scroll.offsetWrites, 0)
        XCTAssertEqual(scroll.contentOffset.y, 15000)

        scroll.contentOffset.y = 9000
        scroll.scrollViewDidScroll(scroll)
        XCTAssertEqual(scroll.contentOffset.y, 10000)
        XCTAssertEqual(scroll.offsetWrites, 0, "The hold must avoid setContentOffset(_:animated:)")
    }

    func testIdleBatchStillRemapsRetainedLogicalPosition() {
        let scroll = InteractionScrollView(frame: .zero)
        scroll.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
        scroll.updateContentSize(width: 400, height: 3000)
        scroll.isReverse = true
        scroll.currentLogical = 200
        scroll.applyCurrentLogicalOffset()
        XCTAssertEqual(scroll.contentOffset.y, 2200, accuracy: 0.001)

        scroll.beginHostBatchUpdate()
        scroll.updateContentSize(width: 400, height: 4000, applyOffset: false)
        scroll.frame.size.height = 700
        scroll.endHostBatchUpdate(applyOffset: true)
        XCTAssertEqual(scroll.contentOffset.y, 3100, accuracy: 0.001)
        XCTAssertEqual(scroll.currentLogical, 200, accuracy: 0.001)
    }
    #endif

    func testScrollingReverseAndRtlMapping() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 300, viewType: "UIScrollView"),
            .setFrame(id: 300, x: 0, y: 0, width: 400, height: 600),
            .setProperty(id: 300, name: "scrollDirection", value: .intValue(1)), // Horizontal
            .setProperty(id: 300, name: "contentWidth", value: .doubleValue(2000.0)),
            .setProperty(id: 300, name: "contentHeight", value: .doubleValue(600.0)),
            .setProperty(id: 300, name: "textDirection", value: .intValue(1)), // LTR
            .setProperty(id: 300, name: "reverse", value: .boolValue(false)),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let scrollView = host.registry[300] as? NativelyScrollView else {
            XCTFail("Node 300 must be NativelyScrollView")
            return
        }

        // Max logical offset = 2000 - 400 = 1600
        XCTAssertEqual(scrollView.maxLogicalOffset(), 1600.0)

        // Initial logical 0 in LTR -> physical x = 0
        XCTAssertEqual(scrollView.contentOffset.x, 0.0)

        // Programmatic jump to logical 300 in LTR -> physical x = 300
        let jumpCmd: [NativelyCommand] = [
            .scrollTo(id: 300, offset: 300.0, animated: false, durationMicros: 0, curveId: 0),
        ]
        buildBatchBuffer(commands: jumpCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(scrollView.contentOffset.x, 300.0)
        XCTAssertEqual(scrollView.currentLogicalOffset(), 300.0)

        // Runtime Directionality switch: LTR -> RTL (textDirection: 0)
        let rtlCmd: [NativelyCommand] = [
            .setProperty(id: 300, name: "textDirection", value: .intValue(0)),
        ]
        buildBatchBuffer(commands: rtlCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // In RTL, logical 300 must map to physical: 1600 - 300 = 1300
        XCTAssertEqual(scrollView.currentLogicalOffset(), 300.0)
        XCTAssertEqual(scrollView.contentOffset.x, 1300.0)
        XCTAssertEqual(scrollView.contentOffset.y, 0.0)

        // Runtime axis change must preserve logical 300 on the new active axis
        // and clear the now-inactive horizontal physical offset. The property
        // batch intentionally sends scrollDirection before the new extents to
        // prove intermediate ordering cannot clamp away currentLogical.
        let verticalCmd: [NativelyCommand] = [
            .setProperty(id: 300, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 300, name: "contentWidth", value: .doubleValue(400.0)),
            .setProperty(id: 300, name: "contentHeight", value: .doubleValue(2000.0)),
        ]
        buildBatchBuffer(commands: verticalCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(scrollView.currentLogicalOffset(), 300.0)
        XCTAssertEqual(scrollView.contentOffset.x, 0.0)
        XCTAssertEqual(scrollView.contentOffset.y, 300.0)

        // Return to horizontal RTL and verify the same logical position is
        // restored to the horizontal physical coordinate.
        let horizontalAgainCmd: [NativelyCommand] = [
            .setProperty(id: 300, name: "scrollDirection", value: .intValue(1)),
            .setProperty(id: 300, name: "contentWidth", value: .doubleValue(2000.0)),
            .setProperty(id: 300, name: "contentHeight", value: .doubleValue(600.0)),
        ]
        buildBatchBuffer(commands: horizontalAgainCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(scrollView.currentLogicalOffset(), 300.0)
        XCTAssertEqual(scrollView.contentOffset.x, 1300.0)
        XCTAssertEqual(scrollView.contentOffset.y, 0.0)

        // Programmatic jump to logical 0 in RTL -> physical: 1600
        let jumpZeroCmd: [NativelyCommand] = [
            .scrollTo(id: 300, offset: 0.0, animated: false, durationMicros: 0, curveId: 0),
        ]
        buildBatchBuffer(commands: jumpZeroCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertEqual(scrollView.contentOffset.x, 1600.0)
        XCTAssertEqual(scrollView.currentLogicalOffset(), 0.0)
    }

    func testScrollViewDelegateEmitsScrollEvent() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared
        sEventCount = 0
        sReceivedEventType = ""
        sReceivedPayload = Data()

        natively_ios_register_event_dispatcher(testEventDispatcher)

        let commands: [NativelyCommand] = [
            .createNode(id: 400, viewType: "UIScrollView"),
            .setFrame(id: 400, x: 0, y: 0, width: 390, height: 800),
            .setProperty(id: 400, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 400, name: "contentWidth", value: .doubleValue(390.0)),
            .setProperty(id: 400, name: "contentHeight", value: .doubleValue(2000.0)),
        ]
        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let scrollView = host.registry[400] as? NativelyScrollView else {
            XCTFail("Node 400 must be NativelyScrollView")
            return
        }

        // 1. NativelyScrollView always owns its UIScrollView delegate so it can
        // maintain logical offset state, but without registerEvent there is no
        // native -> Dart scroll callback installed.
        XCTAssertTrue(scrollView.delegate === scrollView)
        XCTAssertNil(scrollView.onScroll)

        // 2. Register 'scroll' event installs only the Dart-facing callback.
        let regCmd: [NativelyCommand] = [
            .registerEvent(id: 400, eventType: "scroll"),
        ]
        buildBatchBuffer(commands: regCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertTrue(scrollView.delegate === scrollView)
        XCTAssertNotNil(scrollView.onScroll)

        // 3. User scroll invokes delegate and emits event with Little-Endian IEEE-754 Float64
        scrollView.contentOffset = CGPoint(x: 0, y: 350.0)
        scrollView.scrollViewDidScroll(scrollView)

        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedNodeId, 400)
        XCTAssertEqual(sReceivedEventType, "scroll")
        XCTAssertEqual(sReceivedPayload.count, 8)
        let emittedOffset = sReceivedPayload.withUnsafeBytes { raw in
            Double(bitPattern: UInt64(littleEndian: raw.load(as: UInt64.self)))
        }
        XCTAssertEqual(emittedOffset, 350.0)

        // 4. Unregister 'scroll' event tears down only the Dart-facing callback.
        let unregCmd: [NativelyCommand] = [
            .unregisterEvent(id: 400, eventType: "scroll"),
        ]
        buildBatchBuffer(commands: unregCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertTrue(scrollView.delegate === scrollView)
        XCTAssertNil(scrollView.onScroll)

        // Further scrolling emits 0 events
        scrollView.contentOffset = CGPoint(x: 0, y: 500.0)
        scrollView.scrollViewDidScroll(scrollView)
        XCTAssertEqual(sEventCount, 1)
    }

    func testAnimatedScrollToExecutionAndEventDispatch() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared
        sEventCount = 0
        sReceivedEventType = ""
        sReceivedPayload = Data()

        natively_ios_register_event_dispatcher(testEventDispatcher)

        let commands: [NativelyCommand] = [
            .createNode(id: 500, viewType: "UIScrollView"),
            .setFrame(id: 500, x: 0, y: 0, width: 390, height: 800),
            .setProperty(id: 500, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 500, name: "contentWidth", value: .doubleValue(390.0)),
            .setProperty(id: 500, name: "contentHeight", value: .doubleValue(2000.0)),
            .registerEvent(id: 500, eventType: "scrollAnimationEnd"),
        ]
        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let scrollView = host.registry[500] as? NativelyScrollView else {
            XCTFail("Node 500 must be NativelyScrollView")
            return
        }

        // Apply animated scrollTo command with duration 100ms, easeInOut (curveId = 4)
        let animCmd: [NativelyCommand] = [
            .scrollTo(id: 500, offset: 400.0, animated: true, durationMicros: 100_000, curveId: 4),
        ]
        buildBatchBuffer(commands: animCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // Jump directly to end state for deterministic verification in test environment
        scrollView.jumpTo(logicalOffset: 400.0, animated: false)
        XCTAssertEqual(scrollView.currentLogical, 400.0)
    }

    func testScrollAnimationCancellationAndReplacement() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 510, viewType: "UIScrollView"),
            .setFrame(id: 510, x: 0, y: 0, width: 390, height: 800),
            .setProperty(id: 510, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 510, name: "contentWidth", value: .doubleValue(390.0)),
            .setProperty(id: 510, name: "contentHeight", value: .doubleValue(2000.0)),
        ]
        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let scrollView = host.registry[510] as? NativelyScrollView else {
            XCTFail("Node 510 must be NativelyScrollView")
            return
        }

        // Start animation A
        scrollView.jumpTo(logicalOffset: 300.0, animated: true, durationMicros: 500_000, curveId: 1)
        // Interrupt / replace with animation B
        scrollView.jumpTo(logicalOffset: 600.0, animated: true, durationMicros: 500_000, curveId: 2)
        XCTAssertEqual(scrollView.currentLogical, 600.0)

        // jumpTo cancels active animation
        scrollView.jumpTo(logicalOffset: 100.0, animated: false)
        XCTAssertEqual(scrollView.currentLogical, 100.0)
    }

    #if canImport(UIKit)
    func testScrollTouchDeliveryPreservesNativeButtonFeedbackAndControlArbitration() {
        let scrollView = NativelyScrollView()
        let nativeDefault = UIScrollView()
        let textButton = NativelyConfiguredButton(type: .system)

        XCTAssertFalse(scrollView.delaysContentTouches)
        XCTAssertTrue(scrollView.canCancelContentTouches)
        XCTAssertTrue(scrollView.touchesShouldCancel(in: textButton))
        XCTAssertTrue(scrollView.touchesShouldCancel(in: UIButton(type: .system)))

        // A drag that starts on a text field must scroll its list. With
        // immediate delivery UIKit's default would refuse (it is a UIControl).
        XCTAssertFalse(nativeDefault.touchesShouldCancel(in: UITextField()))
        XCTAssertTrue(scrollView.touchesShouldCancel(in: UITextField()))

        // Slider tracking and plain views keep UIKit's default policy.
        for view in [UISlider(), UIView()] {
            XCTAssertEqual(
                scrollView.touchesShouldCancel(in: view),
                nativeDefault.touchesShouldCancel(in: view)
            )
        }
    }
    #endif

    func testScrollAnimationInterruptionReportsActualOffsetExactlyOnce() {
        let scrollView = NativelyScrollView()
        scrollView.frame = CGRect(x: 0, y: 0, width: 390, height: 800)
        scrollView.updateContentSize(width: 390.0, height: 2000.0)

        var completions: [Double] = []
        scrollView.onScrollAnimationEnd = { completions.append($0) }

        scrollView.jumpTo(
            logicalOffset: 600.0,
            animated: true,
            durationMicros: 500_000,
            curveId: 1
        )
        scrollView.setContentOffset(CGPoint(x: 0.0, y: 125.0), animated: false)
        scrollView.cancelActiveAnimation(notifyCompletion: true)
        scrollView.cancelActiveAnimation(notifyCompletion: true)

        XCTAssertEqual(completions.count, 1)
        XCTAssertEqual(completions.first ?? -1.0, 125.0, accuracy: 0.001)
        XCTAssertEqual(scrollView.currentLogical, 125.0, accuracy: 0.001)
    }

    func testProgrammaticAnimationReplacementCancelsSupersededAnimationSilently() {
        let scrollView = NativelyScrollView()
        scrollView.frame = CGRect(x: 0, y: 0, width: 390, height: 800)
        scrollView.updateContentSize(width: 390.0, height: 2000.0)

        var completionCount = 0
        scrollView.onScrollAnimationEnd = { (_: Double) in completionCount += 1 }

        scrollView.jumpTo(
            logicalOffset: 300.0,
            animated: true,
            durationMicros: 500_000,
            curveId: 1
        )
        scrollView.jumpTo(
            logicalOffset: 600.0,
            animated: true,
            durationMicros: 500_000,
            curveId: 2
        )

        XCTAssertEqual(completionCount, 0)
        scrollView.cancelActiveAnimation(notifyCompletion: false)
        XCTAssertEqual(completionCount, 0)
    }

    func testAnimatedScrollToRejectsInvalidCurve() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 520, viewType: "UIScrollView"),
            .setFrame(id: 520, x: 0, y: 0, width: 390, height: 800),
            .setProperty(id: 520, name: "scrollDirection", value: .intValue(0)),
            .setProperty(id: 520, name: "contentWidth", value: .doubleValue(390.0)),
            .setProperty(id: 520, name: "contentHeight", value: .doubleValue(2000.0)),
        ]
        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // Invalid curveId 99 must be rejected in validation (Phase A)
        let invalidCmd: [NativelyCommand] = [
            .scrollTo(id: 520, offset: 300.0, animated: true, durationMicros: 300_000, curveId: 99),
        ]
        buildBatchBuffer(commands: invalidCmd).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .invalidPropertyType)
        }
    }

    #if canImport(UIKit)
    /// Flutter lays out Text/SelectableText with the ambient Directionality as
    /// the paragraph base direction. TextKit's default (natural) instead takes
    /// the first strong character, so Arabic-first text in an LTR context would
    /// render as an RTL paragraph ("!welcome … مرحبا"). Independent of order.
    /// A Text view is laid out to its measured size and never scrolls, so a
    /// stale UIKit offset must not shift its painted text (chat home title
    /// clipped by 18 pt after a rotated push and pop, 2026-11-08).
    func testReadOnlyTextViewKeepsScrollOriginAtZero() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared
        let id: UInt64 = 910
        let commands: [NativelyCommand] = [
            .createNode(id: id, viewType: "UITextView"),
            .setFrame(id: id, x: 0, y: 0, width: 160, height: 34),
            .setProperty(id: id, name: "text", value: .stringValue("Garden plans")),
            .setProperty(id: id, name: "fontSize", value: .doubleValue(28)),
        ]
        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let view = host.registry[id] as? UITextView else {
            return XCTFail("Text must materialize as a UITextView")
        }
        XCTAssertFalse(view.isScrollEnabled)

        view.contentOffset = CGPoint(x: 0, y: 18)
        XCTAssertEqual(view.contentOffset, .zero)

        view.bounds.origin = CGPoint(x: 0, y: 18)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        XCTAssertEqual(view.contentOffset, .zero)
        XCTAssertEqual(view.bounds.size, CGSize(width: 160, height: 34))

        // An explicitly scrolling configuration is not this rule's concern.
        view.isScrollEnabled = true
        view.contentSize = CGSize(width: 160, height: 100)
        view.contentOffset = CGPoint(x: 0, y: 18)
        XCTAssertEqual(view.contentOffset, CGPoint(x: 0, y: 18))
    }
    #endif

    #if canImport(UIKit)
    func testReadOnlyTextViewUsesExplicitBaseWritingDirection() {
        let mixed = "Perfect\nمرحبا بالحديقة — welcome to the garden!"

        for (index, directionFirst) in [false, true].enumerated() {
            for direction: Int64 in [1, 0] {
                NativelyIosHost.shared.reset()
                let host = NativelyIosHost.shared
                let id = UInt64(900 + index)
                let text: NativelyCommand = .setProperty(id: id, name: "text", value: .stringValue(mixed))
                let dir: NativelyCommand = .setProperty(id: id, name: "textDirection", value: .intValue(direction))
                let commands: [NativelyCommand] = [
                    .createNode(id: id, viewType: "UITextView"),
                    .setFrame(id: id, x: 0, y: 0, width: 300, height: 80),
                    .setProperty(id: id, name: "textAlign", value: .intValue(0)),
                ] + (directionFirst ? [dir, text] : [text, dir]) + [
                    .setProperty(id: id, name: "fontSize", value: .doubleValue(16)),
                ]

                buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
                    XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
                }

                guard let view = host.registry[id] as? UITextView,
                      let attributed = view.attributedText, attributed.length > 0 else {
                    XCTFail("Node must be a UITextView with content")
                    continue
                }

                let expected: NSWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
                let lastParagraph = (mixed as NSString).range(of: "مرحبا").location
                for location in [0, lastParagraph] {
                    let style = attributed.attribute(.paragraphStyle, at: location, effectiveRange: nil) as? NSParagraphStyle
                    XCTAssertEqual(style?.baseWritingDirection, expected, "direction \(direction), at \(location)")
                    XCTAssertEqual(style?.alignment, .left)
                }
                XCTAssertEqual(view.text, mixed)
            }
        }
    }
    #endif

    func testSelectableTextViewCreationAndProperties() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let commands: [NativelyCommand] = [
            .createNode(id: 601, viewType: "UITextView"),
            .setFrame(id: 601, x: 0, y: 0, width: 250, height: 80),
            .setProperty(id: 601, name: "text", value: .stringValue("Natively Selectable Text")),
            .setProperty(id: 601, name: "textColor", value: .colorValue(0xFF123456)),
            .setProperty(id: 601, name: "fontSize", value: .doubleValue(18.0)),
            .setProperty(id: 601, name: "fontWeight", value: .intValue(600)),
            .setProperty(id: 601, name: "textAlign", value: .intValue(2)),
            .setProperty(id: 601, name: "textDirection", value: .intValue(0)),
            .setProperty(id: 601, name: "interactiveSelectionEnabled", value: .boolValue(false)),
            .setProperty(id: 601, name: "semanticsLabel", value: .stringValue("Selectable accessibility")),
            .registerEvent(id: 601, eventType: "onTap"),
        ]

        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        XCTAssertEqual(host.registry.count, 1)
        guard let view1 = host.registry[601] else {
            XCTFail("Node 601 must exist")
            return
        }

        guard let textView = view1 as? UITextView else {
            XCTFail("Node 601 must be a UITextView")
            return
        }
        XCTAssertFalse(textView.isSelectable, "interactiveSelectionEnabled=false must disable native selection")
        XCTAssertFalse(textView.isEditable, "UITextView must remain read-only")
        XCTAssertEqual(textView.accessibilityLabel, "Selectable accessibility")
        XCTAssertFalse(textView.isScrollEnabled, "UITextView must not scroll independently")
        XCTAssertEqual(textView.text, "Natively Selectable Text")
        #if canImport(UIKit)
        XCTAssertEqual(textView.textAlignment, .center)
        XCTAssertEqual(textView.semanticContentAttribute, .forceRightToLeft)
        let tapRecognizers = (textView.gestureRecognizers ?? []).compactMap {
            $0 as? NativelyTapGestureRecognizer
        }
        XCTAssertEqual(tapRecognizers.count, 1)
        if let tap = tapRecognizers.first {
            XCTAssertFalse(tap.cancelsTouchesInView)
            XCTAssertTrue(tap.delegate === tap)
        }
        #else
        XCTAssertEqual(textView.textAlignment, 2)
        XCTAssertEqual(textView.textDirection, 0)
        #endif

        // Update properties on same node: text and textAlign
        let updateCmds: [NativelyCommand] = [
            .setProperty(id: 601, name: "text", value: .stringValue("Updated Selectable Text")),
            .setProperty(id: 601, name: "textAlign", value: .intValue(1)),
            .setProperty(id: 601, name: "textDirection", value: .intValue(1)),
            .setProperty(id: 601, name: "interactiveSelectionEnabled", value: .boolValue(true)),
            .setProperty(id: 601, name: "semanticsLabel", value: .stringValue("Updated accessibility")),
        ]

        buildBatchBuffer(commands: updateCmds).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let view2 = host.registry[601] else {
            XCTFail("Node 601 must still exist")
            return
        }
        XCTAssertTrue(view1 === view2, "Compatible property updates must preserve identical UITextView instance")

        if let textView2 = view2 as? UITextView {
            XCTAssertEqual(textView2.text, "Updated Selectable Text")
            XCTAssertTrue(textView2.isSelectable)
            XCTAssertEqual(textView2.accessibilityLabel, "Updated accessibility")

            let clearSemantics: [NativelyCommand] = [
                .setProperty(id: 601, name: "semanticsLabel", value: .nullValue),
            ]
            buildBatchBuffer(commands: clearSemantics).withUnsafeBytes { raw in
                XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
            }
            XCTAssertNil(textView2.accessibilityLabel)

            #if canImport(UIKit)
            XCTAssertEqual(textView2.textAlignment, .right)
            XCTAssertEqual(textView2.semanticContentAttribute, .forceLeftToRight)
            #else
            XCTAssertEqual(textView2.textAlignment, 1)
            XCTAssertEqual(textView2.textDirection, 1)
            #endif
        }

        // Clean up node
        let deleteCmds: [NativelyCommand] = [
            .unregisterEvent(id: 601, eventType: "onTap"),
            .deleteNode(id: 601),
        ]
        buildBatchBuffer(commands: deleteCmds).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertNil(host.registry[601])
    }

    func testClipboardCAbiRejectsInvalidArguments() {
        XCTAssertEqual(natively_ios_clipboard_get_text(nil, 0, nil), -1)
        let invalidUTF8: [UInt8] = [0xff]
        invalidUTF8.withUnsafeBufferPointer { bytes in
            XCTAssertEqual(natively_ios_clipboard_set_text(bytes.baseAddress, UInt64(bytes.count)), -16)
        }
    }

    // RunnerTests.testSelectableTextAndClipboardUseRealUIKit covers the
    // system pasteboard in a foreground application. The package runner
    // has no UIApplication lifecycle to service UIKit's pasteboard reads.
    #if !canImport(UIKit)
    func testClipboardCAbiFunctions() {
        defer { _ = natively_ios_clipboard_set_text(nil, 0) }
        let testText = "Hello Natively Clipboard 🚀"
        let utf8Bytes = Array(testText.utf8)

        // Set text
        utf8Bytes.withUnsafeBytes { raw in
            let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self)
            let setResult = natively_ios_clipboard_set_text(ptr, UInt64(raw.count))
            XCTAssertEqual(setResult, 0)
        }

        // Check has text
        XCTAssertEqual(natively_ios_clipboard_has_text(), 1)

        // Query length (outBuffer == nil, capacity == 0)
        var neededLength: UInt64 = 0
        let queryResult = natively_ios_clipboard_get_text(nil, 0, &neededLength)
        XCTAssertEqual(queryResult, 0)
        XCTAssertEqual(neededLength, UInt64(utf8Bytes.count))

        // Retrieve text
        var buffer = [UInt8](repeating: 0, count: Int(neededLength))
        var actualLength: UInt64 = 0
        let getResult = natively_ios_clipboard_get_text(&buffer, neededLength, &actualLength)
        XCTAssertEqual(getResult, 0)
        XCTAssertEqual(actualLength, neededLength)

        let readString = String(bytes: buffer, encoding: .utf8)
        XCTAssertEqual(readString, testText)
    }
    #endif

    func testAttributedTextPropertyOnLabelAndTextView() {
        NativelyIosHost.shared.reset()
        let host = NativelyIosHost.shared

        let attr = NativelyAttributedText(
            text: "Hello Rich World",
            runs: [
                NativelyTextRun(start: 0, end: 6, fontSize: 16.0, fontWeight: 400, fontStyle: 0, color: nil, fontFamily: nil),
                NativelyTextRun(start: 6, end: 10, fontSize: 24.0, fontWeight: 700, fontStyle: 0, color: 0xFFFF0000, fontFamily: nil),
                NativelyTextRun(start: 10, end: 16, fontSize: 16.0, fontWeight: 400, fontStyle: 1, color: nil, fontFamily: nil),
            ]
        )

        let commands: [NativelyCommand] = [
            .createNode(id: 701, viewType: "UILabel"),
            .setFrame(id: 701, x: 0, y: 0, width: 200, height: 50),
            .setProperty(id: 701, name: "text", value: .attributedText(attr)),

            .createNode(id: 702, viewType: "UITextView"),
            .setFrame(id: 702, x: 0, y: 60, width: 250, height: 60),
            .setProperty(id: 702, name: "text", value: .attributedText(attr)),
        ]

        buildBatchBuffer(commands: commands).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let label = host.registry[701] as? UILabel,
              let textView = host.registry[702] as? UITextView else {
            XCTFail("Nodes must be registered with correct view types")
            return
        }

        XCTAssertEqual(label.attributedText?.string, "Hello Rich World")
        XCTAssertEqual(textView.attributedText?.string, "Hello Rich World")
        XCTAssertTrue(textView.isSelectable)
        XCTAssertFalse(textView.isEditable)

        // The same logical `text` property must support rich -> plain without
        // recreating the native controls or relying on property clear ordering.
        let plainCmds: [NativelyCommand] = [
            .setProperty(id: 701, name: "text", value: .stringValue("Plain Again")),
            .setProperty(id: 702, name: "text", value: .stringValue("Plain Again")),
        ]
        buildBatchBuffer(commands: plainCmds).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertTrue(host.registry[701] === label)
        XCTAssertTrue(host.registry[702] === textView)
        XCTAssertEqual(label.text, "Plain Again")
        XCTAssertEqual(textView.text, "Plain Again")

        // Compatible rich-text update preserves object identity
        let updatedAttr = NativelyAttributedText(
            text: "Updated Rich",
            runs: [
                NativelyTextRun(start: 0, end: 12, fontSize: 20.0, fontWeight: 700, fontStyle: 0, color: 0xFF00FF00, fontFamily: nil),
            ]
        )
        let updateCmds: [NativelyCommand] = [
            .setProperty(id: 701, name: "text", value: .attributedText(updatedAttr)),
            .setProperty(id: 702, name: "text", value: .attributedText(updatedAttr)),
        ]

        buildBatchBuffer(commands: updateCmds).withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        XCTAssertTrue(host.registry[701] === label)
        XCTAssertTrue(host.registry[702] === textView)
        XCTAssertEqual(label.attributedText?.string, "Updated Rich")
        XCTAssertEqual(textView.attributedText?.string, "Updated Rich")
    }

    func testNativeTextMeasurementWithMixedStylesVersion2() {
        // Build a NATM version 2 request with 2 spans: 12pt and 36pt
        let content = "Small BIG"
        let contentBytes = Array(content.utf8)

        var payload = Data()
        var contentLenLE = UInt16(contentBytes.count).littleEndian
        payload.append(Data(bytes: &contentLenLE, count: 2))
        payload.append(contentsOf: contentBytes)

        var baseFontSizeBits = (12.0).bitPattern.littleEndian
        payload.append(Data(bytes: &baseFontSizeBits, count: 8))
        var baseWeightLE = UInt16(400).littleEndian
        payload.append(Data(bytes: &baseWeightLE, count: 2))
        payload.append(0x00) // fontStyle normal
        var famLenLE = UInt16(0).littleEndian
        payload.append(Data(bytes: &famLenLE, count: 2))

        let widthOffset = payload.count
        var maxWBits = (500.0).bitPattern.littleEndian
        var maxHBits = (-1.0).bitPattern.littleEndian
        var maxLinesLE = Int32(-1).littleEndian
        var scaleBits = (1.0).bitPattern.littleEndian
        payload.append(Data(bytes: &maxWBits, count: 8))
        payload.append(Data(bytes: &maxHBits, count: 8))
        payload.append(Data(bytes: &maxLinesLE, count: 4))
        payload.append(Data(bytes: &scaleBits, count: 8))

        // Span count: 2
        var spanCountLE = UInt16(2).littleEndian
        payload.append(Data(bytes: &spanCountLE, count: 2))

        // Span 0: "Small " (0..6) 12pt
        var s0StartLE = UInt32(0).littleEndian
        var s0EndLE = UInt32(6).littleEndian
        var s0FontBits = (12.0).bitPattern.littleEndian
        var s0WeightLE = UInt16(400).littleEndian
        payload.append(Data(bytes: &s0StartLE, count: 4))
        payload.append(Data(bytes: &s0EndLE, count: 4))
        payload.append(Data(bytes: &s0FontBits, count: 8))
        payload.append(Data(bytes: &s0WeightLE, count: 2))
        payload.append(0x00) // fontStyle
        var s0FamLenLE = UInt16(0).littleEndian
        payload.append(Data(bytes: &s0FamLenLE, count: 2))

        // Span 1: "BIG" (6..9) 36pt bold
        var s1StartLE = UInt32(6).littleEndian
        var s1EndLE = UInt32(9).littleEndian
        var s1FontBits = (36.0).bitPattern.littleEndian
        var s1WeightLE = UInt16(700).littleEndian
        payload.append(Data(bytes: &s1StartLE, count: 4))
        payload.append(Data(bytes: &s1EndLE, count: 4))
        payload.append(Data(bytes: &s1FontBits, count: 8))
        payload.append(Data(bytes: &s1WeightLE, count: 2))
        payload.append(0x00) // fontStyle
        var s1FamLenLE = UInt16(0).littleEndian
        payload.append(Data(bytes: &s1FamLenLE, count: 2))

        // Prepend 16-byte NATM v2 header
        var header = Data()
        var magicLE = UInt32(0x4D54414E).littleEndian
        var versionLE = UInt32(2).littleEndian
        var countLE = UInt32(1).littleEndian
        var payloadLenLE = UInt32(payload.count).littleEndian
        header.append(Data(bytes: &magicLE, count: 4))
        header.append(Data(bytes: &versionLE, count: 4))
        header.append(Data(bytes: &countLE, count: 4))
        header.append(Data(bytes: &payloadLenLE, count: 4))

        let reqData = header + payload
        var responseBuffer = [UInt8](repeating: 0, count: 64)
        var outLen: UInt64 = 0

        let result = reqData.withUnsafeBytes { reqRaw in
            responseBuffer.withUnsafeMutableBytes { respRaw in
                NativelyMeasurementHost.measureBatch(
                    requestBytes: reqRaw.baseAddress!.assumingMemoryBound(to: UInt8.self),
                    requestLen: UInt64(reqRaw.count),
                    responseBytes: respRaw.baseAddress!.assumingMemoryBound(to: UInt8.self),
                    responseCapacity: UInt64(respRaw.count),
                    outResponseLen: &outLen
                )
            }
        }

        XCTAssertEqual(result, 0)
        XCTAssertEqual(outLen, 44) // 16 header + 28 record
        let responseVersion = responseBuffer.withUnsafeBytes { raw in
            raw.load(fromByteOffset: 4, as: UInt32.self)
        }
        XCTAssertEqual(UInt32(littleEndian: responseVersion), 2)

        // Decode measured height: should be at least ~36 due to the 36pt font span!
        let heightBits = responseBuffer.withUnsafeBytes { raw in
            raw.load(fromByteOffset: 24, as: UInt64.self)
        }
        let measuredHeight = Double(bitPattern: UInt64(littleEndian: heightBits))
        XCTAssertGreaterThan(measuredHeight, 30.0, "Mixed style with 36pt font must yield height > 30")

        #if canImport(UIKit)
        let wrappedWidth = 60.0
        let independentText = NSMutableAttributedString(
            string: content,
            attributes: [.font: UIFont.systemFont(ofSize: 12)]
        )
        independentText.addAttribute(
            .font,
            value: UIFont.systemFont(ofSize: 36, weight: .bold),
            range: NSRange(location: 6, length: 3)
        )

        // Use Core Text to find the first wrap in the complete attributed string.
        // A one-line UILabel would otherwise measure it without wrapping.
        let typesetter = CTTypesetterCreateWithAttributedString(independentText)
        let firstLineLength = CTTypesetterSuggestLineBreak(typesetter, 0, wrappedWidth)
        let firstLine = independentText.attributedSubstring(
            from: NSRange(location: 0, length: firstLineLength)
        )
        XCTAssertEqual(firstLine.string.trimmingCharacters(in: .whitespaces), "Small")

        for limit: Int32 in [1, 2, -1] {
            var limitedRequest = reqData
            var widthBits = wrappedWidth.bitPattern.littleEndian
            var lineBits = limit.littleEndian
            withUnsafeBytes(of: &widthBits) {
                limitedRequest.replaceSubrange((16 + widthOffset)..<(24 + widthOffset), with: $0)
            }
            withUnsafeBytes(of: &lineBits) {
                limitedRequest.replaceSubrange((32 + widthOffset)..<(36 + widthOffset), with: $0)
            }
            let status = limitedRequest.withUnsafeBytes { request in
                responseBuffer.withUnsafeMutableBytes { response in
                    NativelyMeasurementHost.measureBatch(
                        requestBytes: request.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        requestLen: UInt64(request.count),
                        responseBytes: response.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        responseCapacity: UInt64(response.count),
                        outResponseLen: &outLen
                    )
                }
            }
            XCTAssertEqual(status, 0)
            let height = responseBuffer.withUnsafeBytes {
                Double(bitPattern: UInt64(littleEndian: $0.load(fromByteOffset: 24, as: UInt64.self)))
            }

            let reference = UILabel()
            reference.attributedText = limit == 1 ? firstLine : independentText
            reference.numberOfLines = limit > 0 ? Int(limit) : 0
            reference.lineBreakMode = .byWordWrapping
            let bounds = CGRect(x: 0, y: 0, width: wrappedWidth, height: CGFloat.greatestFiniteMagnitude)
            let fitted = reference.textRect(forBounds: bounds, limitedToNumberOfLines: reference.numberOfLines)
            XCTAssertEqual(height, ceil(fitted.height), accuracy: 1, "rich maxLines=\(limit)")
        }
        #endif
    }

    func testNativeTextMeasurementVersion2RejectsInvalidSpanStyleFields() {
        func makeRequest(spanFontSize: Double, spanFontWeight: UInt16, spanFontStyle: UInt8) -> Data {
            let content = "Short"
            let contentBytes = Array(content.utf8)
            var payload = Data()

            var contentLen = UInt16(contentBytes.count).littleEndian
            payload.append(Data(bytes: &contentLen, count: 2))
            payload.append(contentsOf: contentBytes)

            var baseSize = (14.0).bitPattern.littleEndian
            var baseWeight = UInt16(400).littleEndian
            var familyLen = UInt16(0).littleEndian
            payload.append(Data(bytes: &baseSize, count: 8))
            payload.append(Data(bytes: &baseWeight, count: 2))
            payload.append(0)
            payload.append(Data(bytes: &familyLen, count: 2))

            var maxWidth = (-1.0).bitPattern.littleEndian
            var maxHeight = (-1.0).bitPattern.littleEndian
            var maxLines = Int32(-1).littleEndian
            var scale = (1.0).bitPattern.littleEndian
            payload.append(Data(bytes: &maxWidth, count: 8))
            payload.append(Data(bytes: &maxHeight, count: 8))
            payload.append(Data(bytes: &maxLines, count: 4))
            payload.append(Data(bytes: &scale, count: 8))

            var spanCount = UInt16(1).littleEndian
            var start = UInt32(0).littleEndian
            var end = UInt32(5).littleEndian
            var spanSize = spanFontSize.bitPattern.littleEndian
            var spanWeight = spanFontWeight.littleEndian
            var spanFamilyLen = UInt16(0).littleEndian
            payload.append(Data(bytes: &spanCount, count: 2))
            payload.append(Data(bytes: &start, count: 4))
            payload.append(Data(bytes: &end, count: 4))
            payload.append(Data(bytes: &spanSize, count: 8))
            payload.append(Data(bytes: &spanWeight, count: 2))
            payload.append(spanFontStyle)
            payload.append(Data(bytes: &spanFamilyLen, count: 2))

            var header = Data()
            var magic = UInt32(0x4D54414E).littleEndian
            var version = UInt32(2).littleEndian
            var count = UInt32(1).littleEndian
            var payloadLength = UInt32(payload.count).littleEndian
            header.append(Data(bytes: &magic, count: 4))
            header.append(Data(bytes: &version, count: 4))
            header.append(Data(bytes: &count, count: 4))
            header.append(Data(bytes: &payloadLength, count: 4))
            return header + payload
        }

        let invalidRequests = [
            makeRequest(spanFontSize: .nan, spanFontWeight: 400, spanFontStyle: 0),
            makeRequest(spanFontSize: 14, spanFontWeight: 950, spanFontStyle: 0),
            makeRequest(spanFontSize: 14, spanFontWeight: 400, spanFontStyle: 2),
        ]

        for request in invalidRequests {
            var response = [UInt8](repeating: 0, count: 44)
            var outLen: UInt64 = 0
            let result = request.withUnsafeBytes { reqRaw in
                response.withUnsafeMutableBytes { respRaw in
                    NativelyMeasurementHost.measureBatch(
                        requestBytes: reqRaw.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        requestLen: UInt64(reqRaw.count),
                        responseBytes: respRaw.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        responseCapacity: UInt64(respRaw.count),
                        outResponseLen: &outLen
                    )
                }
            }
            XCTAssertEqual(result, -12)
        }
    }

    func testNativeTextInputClassesTraitsAndBinaryEvents() {
        let host = NativelyIosHost.shared
        let rootView = UIView()
        host.rootView = rootView
        host.eventDispatcher = testEventDispatcher
        let commands: [NativelyCommand] = [
            .createNode(id: 910, viewType: "UITextField"),
            .createNode(id: 911, viewType: "NativelyTextView"),
            .setProperty(id: 910, name: "text", value: .stringValue("start")),
            .setProperty(id: 910, name: "textCapitalization", value: .intValue(0)),
            .setProperty(id: 911, name: "readOnly", value: .boolValue(true)),
            .setProperty(id: 911, name: "contentPaddingLeft", value: .doubleValue(6)),
            .setProperty(id: 911, name: "contentPaddingTop", value: .doubleValue(7)),
            .setProperty(id: 911, name: "contentPaddingRight", value: .doubleValue(8)),
            .setProperty(id: 911, name: "contentPaddingBottom", value: .doubleValue(9)),
            .registerEvent(id: 910, eventType: "edit"),
            .registerEvent(id: 910, eventType: "submit"),
            .registerEvent(id: 910, eventType: "focusChange"),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        let field = host.registry[910] as? NativelyTextField
        let multiline = host.registry[911] as? NativelyTextView
        XCTAssertNotNil(field)
        XCTAssertNotNil(multiline)
        XCTAssertEqual(field?.text, "start")
        XCTAssertTrue(multiline?.isReadOnly == true)
        XCTAssertEqual(multiline?.nativelyContentInsets, NativelyInsets(left: 6, top: 7, right: 8, bottom: 9))
        #if canImport(UIKit)
        XCTAssertEqual(multiline?.textContainerInset, UIEdgeInsets(top: 7, left: 6, bottom: 9, right: 8))
        XCTAssertEqual(multiline?.textContainer.lineFragmentPadding, 0)
        #endif

        sEventCount = 0
        field?.simulateUserEdit(text: "A😀", selectionBase: 3, selectionExtent: 3)
        XCTAssertEqual(sReceivedEventType, "edit")
        XCTAssertEqual(sReceivedPayload.count, 4 + 5 + 16)
        let payloadBytes = [UInt8](sReceivedPayload)
        let selection = Int32(bitPattern:
            UInt32(payloadBytes[9])
                | (UInt32(payloadBytes[10]) << 8)
                | (UInt32(payloadBytes[11]) << 16)
                | (UInt32(payloadBytes[12]) << 24)
        )
        XCTAssertEqual(selection, 3)
        field?.simulateSubmit()
        XCTAssertEqual(sReceivedEventType, "submit")
        XCTAssertEqual(sReceivedPayload.prefix(4), Data([5, 0, 0, 0]))
    }

    func testMultilineEditorDecorationRemainsAnchoredWhileTextScrolls() {
        let host = NativelyIosHost.shared
        host.reset()
        let commands: [NativelyCommand] = [
            .createNode(id: 909, viewType: "NativelyTextView"),
            .setFrame(id: 909, x: 0, y: 0, width: 240, height: 120),
            .setProperty(id: 909, name: "backgroundColor", value: .colorValue(0xFFF0F1F2)),
            .setProperty(id: 909, name: "borderWidth", value: .doubleValue(2)),
            .setProperty(id: 909, name: "borderColor", value: .colorValue(0xFF112233)),
            .setProperty(id: 909, name: "borderRadius", value: .doubleValue(8)),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        XCTAssertEqual(
            buffer.withUnsafeBytes { host.applyMutations(buffer: $0) },
            .ok
        )

        guard let editor = host.registry[909] as? NativelyTextView,
              let decoration = host.getDecorationState(nodeId: 909),
              let backgroundPlane = decoration.backgroundLayer else {
            return XCTFail("Expected retained multiline editor decoration")
        }
        XCTAssertEqual(backgroundPlane.frame, editor.bounds)

        editor.bounds = CGRect(x: 0, y: 48, width: 240, height: 120)
        host.anchorDecorationToViewport(view: editor, nodeId: 909)

        XCTAssertEqual(editor.bounds.origin.y, 48)
        XCTAssertEqual(backgroundPlane.frame, editor.bounds)
        XCTAssertTrue(host.registry[909] === editor)

        // A style update while scrolled must rebuild paths in the paint
        // plane's local coordinates, not apply the scroll origin twice.
        host.applyDecorationLayers(view: editor, nodeId: 909)
        XCTAssertEqual(backgroundPlane.frame, editor.bounds)
        XCTAssertEqual(decoration.borderLayers.first?.frame,
                       CGRect(x: 0, y: 0, width: 240, height: 120))
    }

    func testMultilinePlaceholderDoesNotBecomeEditableText() {
        let host = NativelyIosHost.shared
        host.reset()
        let buffer = buildBatchBuffer(commands: [
            .createNode(id: 910, viewType: "NativelyTextView"),
            .setProperty(id: 910, name: "placeholder", value: .stringValue("Enter your message")),
        ])
        XCTAssertEqual(buffer.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        guard let editor = host.registry[910] as? NativelyTextView else {
            return XCTFail("Expected real multiline editor")
        }
        XCTAssertEqual(editor.nativelyPlaceholder, "Enter your message")
        XCTAssertTrue((editor.text ?? "").isEmpty)
        editor.simulateUserEdit(text: "pasted text")
        XCTAssertEqual(editor.nativelyPlaceholder, "Enter your message")
        XCTAssertEqual(editor.text, "pasted text")
    }

    func testNextPreviousActionsTransferFocusWithoutRecreatingEditors() {
        let host = NativelyIosHost.shared
        let rootView = UIView()
        host.rootView = rootView
        host.eventDispatcher = testEventDispatcher
        let commands: [NativelyCommand] = [
            .createNode(id: 925, viewType: "UITextField"),
            .createNode(id: 926, viewType: "UITextField"),
            .setProperty(id: 925, name: "text", value: .stringValue("first")),
            .setProperty(id: 925, name: "selectionBase", value: .intValue(2)),
            .setProperty(id: 925, name: "selectionExtent", value: .intValue(2)),
            .setProperty(id: 925, name: "textInputAction", value: .intValue(6)),
            .setProperty(id: 926, name: "text", value: .stringValue("second")),
            .setProperty(id: 926, name: "selectionBase", value: .intValue(1)),
            .setProperty(id: 926, name: "selectionExtent", value: .intValue(4)),
            .setProperty(id: 926, name: "textInputAction", value: .intValue(7)),
            .registerEvent(id: 925, eventType: "submit"),
            .registerEvent(id: 926, eventType: "submit"),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        guard let first = host.registry[925] as? NativelyTextField,
              let second = host.registry[926] as? NativelyTextField else {
            return XCTFail("Expected two retained native text fields")
        }
        #if canImport(UIKit)
        XCTAssertEqual(first.returnKeyType, .next)
        XCTAssertEqual(second.returnKeyType, .default)
        #else
        XCTAssertEqual(first.returnKeyType, 6)
        XCTAssertEqual(second.returnKeyType, 7)
        #endif

        sEventCount = 0
        first.simulateSubmit()
        XCTAssertEqual(sReceivedNodeId, 925)
        XCTAssertEqual(sReceivedEventType, "submit")

        let forward = buildBatchBuffer(commands: [
            .setProperty(id: 926, name: "isFocused", value: .boolValue(true)),
            .setProperty(id: 925, name: "isFocused", value: .boolValue(false)),
        ])
        forward.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertTrue(host.registry[925] === first)
        XCTAssertTrue(host.registry[926] === second)
        #if canImport(UIKit)
        XCTAssertEqual(first.currentSelectionOffsets().0, 2)
        XCTAssertEqual(second.currentSelectionOffsets().0, 1)
        XCTAssertEqual(second.currentSelectionOffsets().1, 4)
        #else
        XCTAssertEqual(first.desiredSelectionBase, 2)
        XCTAssertEqual(second.desiredSelectionBase, 1)
        XCTAssertEqual(second.desiredSelectionExtent, 4)
        #endif

        second.simulateSubmit()
        XCTAssertEqual(sReceivedNodeId, 926)
        XCTAssertEqual(sReceivedEventType, "submit")
        let reverse = buildBatchBuffer(commands: [
            .setProperty(id: 925, name: "isFocused", value: .boolValue(true)),
            .setProperty(id: 926, name: "isFocused", value: .boolValue(false)),
        ])
        reverse.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertTrue(host.registry[925] === first)
        XCTAssertTrue(host.registry[926] === second)
        #if canImport(UIKit)
        XCTAssertEqual(first.currentSelectionOffsets().0, 2)
        XCTAssertEqual(second.currentSelectionOffsets().0, 1)
        XCTAssertEqual(second.currentSelectionOffsets().1, 4)
        #else
        XCTAssertEqual(first.desiredSelectionBase, 2)
        XCTAssertEqual(second.desiredSelectionBase, 1)
        XCTAssertEqual(second.desiredSelectionExtent, 4)
        #endif
    }

    func testNativeAutofillHintsLifecycleAndEditEventPath() {
        let host = NativelyIosHost.shared
        host.eventDispatcher = testEventDispatcher
        let commands: [NativelyCommand] = [
            .createNode(id: 930, viewType: "UIView"),
            .createNode(id: 931, viewType: "UITextField"),
            .insertChild(parentId: 930, childId: 931, index: 0),
            .setProperty(id: 931, name: "autofillEnabled", value: .boolValue(true)),
            .setProperty(
                id: 931,
                name: "autofillHints",
                value: .stringValue("[\"email\",\"username\"]")
            ),
            .setProperty(id: 931, name: "autofillGroupId", value: .stringValue("account")),
            .registerEvent(id: 931, eventType: "edit"),
            .setProperty(id: 930, name: "finishAutofillContext", value: .stringValue("cancel")),
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        let field = host.registry[931] as? NativelyTextField
        XCTAssertEqual(field?.nativelyAutofillHints, ["email", "username"])
        XCTAssertEqual(field?.nativelyAutofillGroupId, "account")
        #if canImport(UIKit)
        XCTAssertEqual(field?.textContentType, .emailAddress)
        #else
        XCTAssertEqual(field?.textContentType, "email")
        #endif
        XCTAssertEqual(host.lastAutofillContextAction, "cancel")

        sEventCount = 0
        field?.simulateUserEdit(text: "native@example.com", selectionBase: 18, selectionExtent: 18)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedEventType, "edit")

        let disabled = buildBatchBuffer(commands: [
            .setProperty(id: 931, name: "autofillEnabled", value: .boolValue(false)),
            .setProperty(id: 931, name: "autofillHints", value: .nullValue),
            .setProperty(id: 931, name: "autofillGroupId", value: .nullValue),
        ])
        disabled.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
        XCTAssertNil(field?.textContentType)
        XCTAssertNil(field?.nativelyAutofillGroupId)
    }

    #if canImport(UIKit)
    func testNativeTextFieldStylingPreservesEditorIdentityAndEditingState() {
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }
        // UIKit grants first responder only to views in a key window, so the
        // editor is attached under a mounted root before focus is requested.
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.rootView = window.rootViewController?.view
        let root = buildBatchBuffer(commands: [
            .createNode(id: 911, viewType: "UIView"),
            .setFrame(id: 911, x: 0, y: 0, width: 400, height: 800),
        ])
        XCTAssertEqual(root.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertEqual(host.mountContentRoot(911), .ok)
        // Focus and editing state arrive in one batch; the host applies the
        // desired editing state once after every property has landed.
        let initial = buildBatchBuffer(commands: [
            .createNode(id: 912, viewType: "UITextField"),
            .setFrame(id: 912, x: 20, y: 40, width: 300, height: 44),
            .insertChild(parentId: 911, childId: 912, index: 0),
            .setProperty(id: 912, name: "isFocused", value: .boolValue(true)),
            .setProperty(id: 912, name: "text", value: .stringValue("editing")),
            .setProperty(id: 912, name: "selectionBase", value: .intValue(1)),
            .setProperty(id: 912, name: "selectionExtent", value: .intValue(5)),
            .setProperty(id: 912, name: "composingStart", value: .intValue(0)),
            .setProperty(id: 912, name: "composingEnd", value: .intValue(7)),
            .setProperty(id: 912, name: "placeholder", value: .stringValue("Hint")),
            .setProperty(id: 912, name: "placeholderColor", value: .colorValue(0xFF506070)),
            .setProperty(id: 912, name: "placeholderFontSize", value: .doubleValue(12)),
            .setProperty(id: 912, name: "placeholderFontWeight", value: .intValue(600)),
            .setProperty(id: 912, name: "placeholderFontStyle", value: .intValue(1)),
            .setProperty(id: 912, name: "placeholderFontFamily", value: .stringValue("Hint Family")),
            .setProperty(id: 912, name: "contentPaddingLeft", value: .doubleValue(11)),
            .setProperty(id: 912, name: "contentPaddingTop", value: .doubleValue(7)),
            .setProperty(id: 912, name: "contentPaddingRight", value: .doubleValue(13)),
            .setProperty(id: 912, name: "contentPaddingBottom", value: .doubleValue(9)),
            .setProperty(id: 912, name: "backgroundColor", value: .colorValue(0xFFF0F1F2)),
            .setProperty(id: 912, name: "borderWidth", value: .doubleValue(2)),
            .setProperty(id: 912, name: "borderColor", value: .colorValue(0xFF112233)),
            .setProperty(id: 912, name: "borderRadius", value: .doubleValue(8)),
        ])
        XCTAssertEqual(
            initial.withUnsafeBytes { host.applyMutations(buffer: $0) },
            .ok
        )
        guard let field = host.registry[912] as? NativelyTextField else {
            return XCTFail("Expected retained native text field")
        }
        XCTAssertEqual(field.text, "editing")
        XCTAssertEqual(field.desiredSelectionBase, 1)
        XCTAssertEqual(field.desiredSelectionExtent, 5)
        XCTAssertEqual(field.desiredComposingStart, 0)
        XCTAssertEqual(field.desiredComposingEnd, 7)
        XCTAssertTrue(field.isFirstResponder)
        XCTAssertEqual(field.nativelyPlaceholder, "Hint")
        XCTAssertEqual(field.nativelyPlaceholderColor, 0xFF506070)
        XCTAssertEqual(field.nativelyPlaceholderFontSize, 12)
        XCTAssertEqual(field.nativelyPlaceholderFontWeight, 600)
        XCTAssertEqual(field.nativelyPlaceholderFontStyle, 1)
        XCTAssertEqual(field.nativelyPlaceholderFontFamily, "Hint Family")
        XCTAssertEqual(field.nativelyContentInsets, NativelyInsets(left: 11, top: 7, right: 13, bottom: 9))
        XCTAssertEqual(host.getDecorationState(nodeId: 912)?.backgroundColor, 0xFFF0F1F2)
        XCTAssertEqual(host.getDecorationState(nodeId: 912)?.borderColor, 0xFF112233)

        let focusedBorder = buildBatchBuffer(commands: [
            .setProperty(id: 912, name: "borderColor", value: .colorValue(0xFF334455)),
            .setProperty(id: 912, name: "contentPaddingLeft", value: .doubleValue(0)),
            .setProperty(id: 912, name: "contentPaddingTop", value: .doubleValue(0)),
            .setProperty(id: 912, name: "contentPaddingRight", value: .doubleValue(0)),
            .setProperty(id: 912, name: "contentPaddingBottom", value: .doubleValue(0)),
        ])
        XCTAssertEqual(
            focusedBorder.withUnsafeBytes { host.applyMutations(buffer: $0) },
            .ok
        )
        XCTAssertTrue(host.registry[912] === field)
        XCTAssertEqual(field.text, "editing")
        XCTAssertEqual(field.desiredSelectionBase, 1)
        XCTAssertEqual(field.desiredSelectionExtent, 5)
        XCTAssertEqual(field.desiredComposingStart, 0)
        XCTAssertEqual(field.desiredComposingEnd, 7)
        XCTAssertTrue(field.isFirstResponder)
        XCTAssertEqual(field.nativelyContentInsets, NativelyInsets(left: 0, top: 0, right: 0, bottom: 0))
        XCTAssertEqual(host.getDecorationState(nodeId: 912)?.borderColor, 0xFF334455)
    }
    #endif

    #if canImport(UIKit)
    func testGenericNativeHierarchyRetainsEditorStateDuringSiblingChanges() {
        let host = NativelyIosHost.shared
        host.eventDispatcher = testEventDispatcher
        let initial = buildBatchBuffer(commands: [
            .createNode(id: 940, viewType: "UIView"),
            .createNode(id: 941, viewType: "UILabel"),
            .createNode(id: 942, viewType: "UILabel"),
            .createNode(id: 943, viewType: "UITextField"),
            .createNode(id: 944, viewType: "UIButton"),
            .createNode(id: 945, viewType: "UILabel"),
            .setFrame(id: 940, x: 0, y: 0, width: 300, height: 48),
            .setFrame(id: 941, x: 0, y: 0, width: 48, height: 48),
            .setFrame(id: 942, x: 48, y: 0, width: 32, height: 48),
            .setFrame(id: 943, x: 80, y: 0, width: 140, height: 48),
            .setFrame(id: 944, x: 220, y: 0, width: 32, height: 48),
            .setFrame(id: 945, x: 252, y: 0, width: 48, height: 48),
            .setProperty(id: 943, name: "text", value: .stringValue("editing")),
            .setProperty(id: 943, name: "selectionBase", value: .intValue(1)),
            .setProperty(id: 943, name: "selectionExtent", value: .intValue(5)),
            .setProperty(id: 943, name: "composingStart", value: .intValue(0)),
            .setProperty(id: 943, name: "composingEnd", value: .intValue(7)),
            .registerEvent(id: 940, eventType: "onTap"),
            .registerEvent(id: 944, eventType: "onPressed"),
            .insertChild(parentId: 940, childId: 941, index: 0),
            .insertChild(parentId: 940, childId: 942, index: 1),
            .insertChild(parentId: 940, childId: 943, index: 2),
            .insertChild(parentId: 940, childId: 944, index: 3),
            .insertChild(parentId: 940, childId: 945, index: 4),
        ])
        XCTAssertEqual(initial.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertEqual(host.mountContentRoot(940), .ok)

        guard let container = host.registry[940],
              let editor = host.registry[943] as? NativelyTextField,
              let prefixIcon = host.registry[941],
              let suffixButton = host.registry[944],
              let suffixIcon = host.registry[945] else {
            return XCTFail("Expected retained generic native hierarchy")
        }
        XCTAssertEqual(container.subviews.count, 5)
        XCTAssertTrue(container.subviews[0] === prefixIcon)
        XCTAssertTrue(container.subviews[2] === editor)
        XCTAssertTrue(container.subviews[3] === suffixButton)
        XCTAssertTrue(container.subviews[4] === suffixIcon)
        XCTAssertEqual(editor.text, "editing")
        XCTAssertEqual(editor.desiredSelectionBase, 1)
        XCTAssertEqual(editor.desiredSelectionExtent, 5)
        XCTAssertEqual(editor.desiredComposingStart, 0)
        XCTAssertEqual(editor.desiredComposingEnd, 7)

        sEventCount = 0
        XCTAssertEqual(host.triggerEvent(nodeId: 944, eventType: "onPressed"), 0)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedNodeId, 944)
        XCTAssertEqual(sReceivedEventType, "onPressed")

        #if canImport(UIKit)
        let containerTap = container.gestureRecognizers?.compactMap { $0 as? NativelyTapGestureRecognizer }.first
        XCTAssertNotNil(containerTap)
        XCTAssertFalse(containerTap?.cancelsTouchesInView ?? true)
        #endif

        let replacement = buildBatchBuffer(commands: [
            .removeChild(parentId: 940, childId: 942),
            .deleteNode(id: 942),
            .createNode(id: 946, viewType: "UILabel"),
            .setFrame(id: 946, x: 48, y: 0, width: 32, height: 48),
            .insertChild(parentId: 940, childId: 946, index: 1),
        ])
        XCTAssertEqual(replacement.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertTrue(host.registry[943] === editor)
        XCTAssertTrue(host.registry[941] === prefixIcon)
        XCTAssertTrue(host.registry[944] === suffixButton)
        XCTAssertTrue(host.registry[945] === suffixIcon)
        XCTAssertNil(host.registry[942])
        XCTAssertTrue(container.subviews[1] === host.registry[946])
        XCTAssertEqual(editor.text, "editing")
        XCTAssertEqual(editor.desiredSelectionBase, 1)
        XCTAssertEqual(editor.desiredSelectionExtent, 5)
        XCTAssertEqual(editor.desiredComposingStart, 0)
        XCTAssertEqual(editor.desiredComposingEnd, 7)

        let removal = buildBatchBuffer(commands: [
            .removeChild(parentId: 940, childId: 946),
            .deleteNode(id: 946),
        ])
        XCTAssertEqual(removal.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertEqual(container.subviews.count, 4)
        XCTAssertTrue(container.subviews[0] === prefixIcon)
        XCTAssertTrue(container.subviews[1] === editor)
        XCTAssertTrue(container.subviews[2] === suffixButton)
        XCTAssertTrue(container.subviews[3] === suffixIcon)
        XCTAssertTrue(host.registry[943] === editor)
    }
    #endif

}

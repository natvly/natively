#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

private var navigationReceiver: ((String, Data) -> Void)?
private func receiveNavigation(_ node: UInt64, _ name: UnsafePointer<CChar>?, _ bytes: UnsafePointer<UInt8>?, _ count: UInt64) {
    navigationReceiver?(name.map { String(cString: $0) } ?? "", bytes.map { Data(bytes: $0, count: Int(count)) } ?? Data())
}

private final class PageAppearanceObserver: UIViewController {
    var onFirstAppearance: (() -> Void)?
    private(set) var hasAppeared = false

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        let observe = onFirstAppearance
        onFirstAppearance = nil
        observe?()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
    }
}

/// Holds the public animation completion independently of presentation admission.
private final class HeldMenuAnimator: NSObject, UIContextMenuInteractionAnimating {
    var previewViewController: UIViewController? { nil }
    var completions: [() -> Void] = []

    func addAnimations(_ animations: @escaping () -> Void) { animations() }
    func addCompletion(_ completion: @escaping () -> Void) { completions.append(completion) }
    func complete() {
        let pending = completions
        completions.removeAll()
        pending.forEach { $0() }
    }
}

final class NavigationPageTests: XCTestCase {
    func testBelowBarPrimaryScrollRuntimeEligibility() {
        let cases: [(major: Int, minor: Int, patch: Int, eligible: Bool)] = [
            (26, 4, 0, false),
            (27, 0, 0, true),
            (27, 0, 3, true),
            (27, 1, 0, false),
            (27, 2, 0, false),
            (27, 2, 1, true),
            (27, 2, 2, false),
            (27, 3, 0, false),
            (28, 0, 0, false),
        ]

        for (major, minor, patch, eligible) in cases {
            let version = OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: patch)
            XCTAssertEqual(NativelyPageNavigation.supportsBelowBarPrimaryScroll(on: version), eligible,
                           "iOS \(major).\(minor).\(patch)")
        }
    }

    func testPrimedInitialTabPageAttachesDuringOuterAppearance() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let source = PageAppearanceObserver()
        let outer = UINavigationController(rootViewController: source)
        window.rootViewController = outer
        window.makeKeyAndVisible()
        host.rootView = outer.view
        XCTAssertEqual(host.setPresentationController(outer), .ok)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        wait { source.hasAppeared }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        XCTAssertEqual(apply(batch([node(page.root)]), host), .ok)
        var generation: UInt64?
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation", payload[2] == 2 {
                generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[47 + $1]) << ($1 * 8) }
            } else if name == "__natively_runtime_frame__", let current = generation, current > 1 {
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: identity, presentation: 1,
                                                           generation: current)),
                    self.command(NativelyNavigationCommand(action: 3, identity: identity))
                ]), host), .ok)
            }
        }

        let destination = PageAppearanceObserver()
        var observed = false
        destination.onFirstAppearance = {
            let pane = UIView(frame: destination.view.bounds)
            destination.view.addSubview(pane)
            do {
                let branch = try NativelyPageNavigation(host: host, container: pane, epoch: 1,
                    navigator: identity.navigator, primesInitialTabPage: true)
                try branch.prepare(NativelyNavigationCommand(action: 1, identity: identity,
                    edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))
                XCTAssertNil(branch.controller.parent)
                XCTAssertTrue(branch.installInitialTabPage())
                XCTAssertTrue(branch.controller.parent === destination)
                let route = try XCTUnwrap(branch.controller.topViewController)
                XCTAssertTrue(route.view.window === window)
                XCTAssertTrue(host.registry[page.root]?.superview === route.view)
                XCTAssertFalse(branch.installInitialTabPage(), "The queued ordinary install is consumed")
            } catch {
                XCTFail("Initial tab preparation failed: \(error)")
            }
            observed = true
        }
        outer.setViewControllers([destination], animated: true)
        outer.view.layoutIfNeeded()
        wait { observed }
        XCTAssertTrue(observed)
    }

    func testDirectSystemToolbarMenuRetainsItemAndHasNoPresenter() throws {
        guard #available(iOS 17.4, *) else { throw XCTSkip("Requires the direct system toolbar menu mapping") }
        guard let scene = UIApplication.shared.connectedScenes.first(where: {
            $0.activationState == .foregroundActive
        }) as? UIWindowScene else {
            throw XCTSkip("Requires a foreground UIKit app scene")
        }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        let initial = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var generation: UInt64?
        var tags: [UInt8] = []
        var menuStates: [Bool] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "nativeMenuLifecycle" {
                menuStates.append(bytes[8] == 1)
            } else if name == "navigation" {
                tags.append(bytes[2])
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation, measured > 1 {
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(.init(action: 2, identity: initial, presentation: page.presentation, generation: measured)),
                    self.command(.init(action: 3, identity: initial))
                ]), host), .ok)
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(.init(action: 1, identity: initial,
            edits: [.init(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { tags.contains(4) }
        XCTAssertEqual(apply(batch([command(.init(action: 4, identity: initial, outcome: 0, actualRevision: 1))]), host), .ok)

        let descriptor = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Read all","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        let properties: [String: NativelyValue] = [
            "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
            "buttonIconMirror": .boolValue(false), "buttonSelected": .boolValue(false),
            "textDirection": .intValue(0), "enabled": .boolValue(true), "menuAnchor": .stringValue(descriptor)
        ]
        XCTAssertEqual(apply(batch([
            node(11, type: "AppBar"), insert(parent: 10, child: 11),
            node(12, type: "AppBarIconButton"), insert(parent: 11, child: 12),
            barProperty(11, "appBarLeadingId", .intValue(12))
        ] + properties.map { barProperty(12, $0.key, $0.value) } + [
            hostedEvent(12, "onPressed", registered: true),
            hostedEvent(12, "nativeMenuSelect", registered: true),
            hostedEvent(12, "nativeMenuLifecycle", registered: true)
        ]), host), .ok)
        let item = try XCTUnwrap(host.nativeItem(12))
        XCTAssertNil(item.customView)
        owner.controller.view.layoutIfNeeded()

        let first = try XCTUnwrap(item.menu)
        XCTAssertNil(item.target)
        XCTAssertNil(item.action)
        XCTAssertEqual(first.children.map(\.title), ["Read all"])
        XCTAssertEqual((item.menuRepresentation as? UIMenu)?.children.map(\.title), ["Read all"])

        host.setMenuActive(id: 12, owner: 7, active: true)
        host.setMenuActive(id: 12, owner: 7, active: false)
        XCTAssertNil(owner.controller.presentedViewController)
        XCTAssertTrue(menuStates.isEmpty)
        XCTAssertFalse(owner.controller.view.subviews.contains { $0 is NativelyConfiguredButton })

        XCTAssertEqual(apply(batch([node(15)]), host), .ok)
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertTrue(item.menu === first, "An unrelated batch must keep the native menu snapshot")

        let refreshed = descriptor.replacingOccurrences(of: "Read all", with: "Mark read")
        XCTAssertEqual(apply(batch([barProperty(12, "menuAnchor", .stringValue(refreshed))]), host), .ok)
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertEqual(item.menu?.children.map(\.title), ["Mark read"])
        XCTAssertFalse(item.menu === first)

        XCTAssertEqual(apply(batch([
            barProperty(12, "buttonIconTag", .intValue(0)),
            barProperty(12, "buttonIconFontWeight", .intValue(0)),
            barProperty(12, "buttonIconSize", .doubleValue(0)),
            barProperty(12, "buttonIconSymbol", .nullValue),
            barProperty(12, "title", .stringValue("Options"))
        ]), host), .ok)
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertNil(item.customView)
        XCTAssertNil(item.image)
        XCTAssertEqual(item.title, "Options")
        XCTAssertEqual((item.menuRepresentation as? UIMenu)?.title, "Options")
        XCTAssertEqual(item.menu?.children.map(\.title), ["Mark read"])

        XCTAssertEqual(apply(batch([
            barProperty(12, "title", .nullValue),
            barProperty(12, "buttonIconTag", .intValue(3)),
            barProperty(12, "buttonIconFontWeight", .intValue(400)),
            barProperty(12, "buttonIconSize", .doubleValue(18)),
            barProperty(12, "buttonIconSymbol", .stringValue("ellipsis"))
        ]), host), .ok)
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertNil(item.title)
        XCTAssertNotNil(item.image)

        let disabled = refreshed.replacingOccurrences(of: #""enabled":true"#, with: #""enabled":false"#)
        XCTAssertEqual(apply(batch([
            barProperty(12, "menuAnchor", .stringValue(disabled)),
            barProperty(12, "enabled", .boolValue(false))
        ]), host), .ok)
        XCTAssertFalse(item.isEnabled)
        XCTAssertNil(item.menu)

        XCTAssertEqual(apply(batch([
            barProperty(12, "menuAnchor", .nullValue),
            barProperty(12, "enabled", .boolValue(true)),
            hostedEvent(12, "nativeMenuSelect", registered: false),
            hostedEvent(12, "nativeMenuLifecycle", registered: false)
        ]), host), .ok)
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertTrue(item.isEnabled)
        XCTAssertNil(item.menu)
        XCTAssertTrue(item.target === host)
        XCTAssertNotNil(item.action)
    }

    func testAvatarRemovalRetainsConfiguredButtonsAndMenuEventsInBothAppBarSlots() throws {
        guard #available(iOS 17.4, *) else {
            throw XCTSkip("Public UIButton opening requires iOS 17.4")
        }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        NativelyIosHost.shared.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        _ = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer {
            navigationReceiver = nil
            host.reset()
            NativelyIosHost.shared.reset()
            window.isHidden = true
        }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        var pendingGeneration: UInt64?
        var submittedReadiness = false
        var settled = false
        var observations: [UInt64: [Bool]] = [:]
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "nativeMenuLifecycle" {
                let owner = (0..<8).reduce(UInt64(0)) {
                    $0 | UInt64(bytes[$1]) << ($1 * 8)
                }
                observations[owner, default: []].append(bytes[8] == 1)
            } else if name == "navigation" {
                if bytes[2] == 2, !submittedReadiness {
                    pendingGeneration = (0..<8).reduce(UInt64(0)) {
                        $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
                    }
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__", let generation = pendingGeneration {
                pendingGeneration = nil
                if generation == 1 {
                    let context = try! NativelyMeasurementHost.currentButtonContext()
                    var properties: [String: NativelyValue] = [
                        "title": .stringValue(""), "buttonHostedControl": .intValue(1),
                        "buttonFamily": .intValue(2), "buttonStyle": .intValue(1),
                        "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
                        "buttonMetricContext": .intValue(Int64(context.serial)),
                        "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
                        "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
                        "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
                        "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
                        "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
                        "buttonHostedMinWidth": .doubleValue(44), "buttonHostedMinHeight": .doubleValue(44),
                        "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
                        "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
                        "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
                        "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
                        "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
                        "buttonSelected": .boolValue(false), "textDirection": .intValue(0),
                        "semanticsLabel": .stringValue("Options"), "menuAnchor": .stringValue(menu)]
                    for edge in ["Left", "Top", "Right", "Bottom"] {
                        properties["buttonPadding" + edge] = .doubleValue(0)
                    }
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11),
                        self.node(12, type: "AppBarIconButton"), self.insert(parent: 11, child: 12),
                        self.node(13, type: "AppBarIconButton"), self.insert(parent: 11, child: 13, index: 1)
                    ] + properties.map { self.barProperty(12, $0.key, $0.value) } + properties.map { key, value in
                        let secondValue = key == "menuAnchor"
                            ? NativelyValue.stringValue(menu.replacingOccurrences(
                                of: "0000000000000007", with: "0000000000000009"))
                            : value
                        return self.barProperty(13, key, secondValue)
                    } + [self.hostedEvent(13, "onPressed", registered: true),
                        self.hostedEvent(13, "nativeMenuSelect", registered: true),
                        self.hostedEvent(13, "nativeMenuLifecycle", registered: true),
                        self.hostedEvent(12, "onPressed", registered: true),
                        self.hostedEvent(12, "nativeMenuSelect", registered: true),
                        self.hostedEvent(12, "nativeMenuLifecycle", registered: true)]), host), .ok)
                } else {
                    submittedReadiness = true
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(.init(action: 2, identity: identity, presentation: 1, generation: generation)),
                        self.command(.init(action: 3, identity: identity))]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(.init(action: 1, identity: identity,
            edits: [.init(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        // Settlement ends readiness even while the acknowledgement is pending.
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        XCTAssertEqual(apply(batch([command(.init(action: 4, identity: identity,
            outcome: 0, actualRevision: 1))]), host), .ok)
        // Runtime frames can still service unrelated work after settlement.
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        let leadingItem = try XCTUnwrap(host.nativeItem(12))
        let actionItem = try XCTUnwrap(host.nativeItem(13))
        let leading = try XCTUnwrap(leadingItem.customView as? NativelyConfiguredButton)
        let action = try XCTUnwrap(actionItem.customView as? NativelyConfiguredButton)
        var presses = 0
        navigationReceiver = { name, _ in if name == "onPressed" { presses += 1 } }

        // Exercise both directions on each retained control. The application
        // regression swaps both slots together; removing either avatar must
        // preserve the configured button, rather than clear its customView.
        for (id, item, button) in [(UInt64(12), leadingItem, leading), (UInt64(13), actionItem, action)] {
            let root = id + 100
            let iconKeys = ["buttonIconTag", "buttonIconSelector", "buttonIconSymbol", "buttonIconCodePoint",
                "buttonIconFontWeight", "buttonIconSize", "buttonIconGap", "buttonIconPlacement", "buttonIconMirror"]
            let attach = [node(root),
                barProperty(root, "hostedPreferredWidth", .doubleValue(32)),
                barProperty(root, "hostedPreferredHeight", .doubleValue(32)),
                hostedEvent(root, "hostedBounds", registered: true),
                barProperty(id, "hostedSubtreeRoot", .intValue(Int64(root))),
                barProperty(id, "hostedSubtreeMode", .intValue(1))] +
                iconKeys.map { barProperty(id, $0, .nullValue) }
            XCTAssertEqual(apply(batch(attach), host), .ok)
            let slot = try XCTUnwrap(item.customView as? NativelySubtreeSlot)
            XCTAssertTrue(slot.button === button)
            XCTAssertTrue(slot.content === host.nativeView(root))
            for target in button.allTargets {
                for name in button.actions(forTarget: target, forControlEvent: .primaryActionTriggered) ?? [] {
                    (target as? NSObject)?.perform(NSSelectorFromString(name), with: button)
                }
            }
            let before = presses

            let detach = [hostedEvent(root, "hostedBounds", registered: false), hostedDeletion(root),
                barProperty(id, "hostedSubtreeRoot", .nullValue),
                barProperty(id, "hostedSubtreeMode", .nullValue),
                barProperty(id, "buttonIconTag", .intValue(3)),
                barProperty(id, "buttonIconSymbol", .stringValue("ellipsis")),
                barProperty(id, "buttonIconCodePoint", .intValue(0)),
                barProperty(id, "buttonIconPlacement", .intValue(0)),
                barProperty(id, "buttonIconFontWeight", .intValue(400)),
                barProperty(id, "buttonIconMirror", .boolValue(false)),
                barProperty(id, "buttonIconGap", .doubleValue(0)),
                barProperty(id, "buttonIconSize", .doubleValue(18)),
                barProperty(id, "buttonIconSelector", .stringValue(""))]
            let result = apply(batch(detach), host)
            XCTAssertEqual(result, .ok)
            guard result == .ok else { return }
            XCTAssertTrue(item.customView === button)
            XCTAssertNil(slot.content?.superview)
            XCTAssertNil(slot.superview)
            XCTAssertNotNil(button.menu)
            for target in button.allTargets {
                for name in button.actions(forTarget: target, forControlEvent: .primaryActionTriggered) ?? [] {
                    (target as? NSObject)?.perform(NSSelectorFromString(name), with: button)
                }
            }
            XCTAssertEqual(presses, before + 1, "No stale wrapper or duplicate event target")
            XCTAssertEqual(apply(batch([barProperty(id, "enabled", .boolValue(false)),
                barProperty(id, "menuAnchor", .stringValue(menu.replacingOccurrences(
                    of: "\"enabled\":true", with: "\"enabled\":false").replacingOccurrences(
                    of: "0000000000000007", with: id == 12 ? "0000000000000007" : "0000000000000009")))]), host), .ok)
            XCTAssertFalse(button.isEnabled)
            XCTAssertTrue(item.customView === button)
            XCTAssertTrue(host.nativeItem(id) === item)
        }
    }

    func testMenuSwitchingKeepsEachOwnersConfigurationAndCompletionAuthority() throws {
        guard #available(iOS 17.4, *) else {
            throw XCTSkip("Public UIButton opening requires iOS 17.4")
        }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        NativelyIosHost.shared.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        _ = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer {
            navigationReceiver = nil
            host.reset()
            NativelyIosHost.shared.reset()
            window.isHidden = true
        }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        var generation: UInt64 = 0
        var settled = false
        var observations: [UInt64: [Bool]] = [:]
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "nativeMenuLifecycle" {
                let owner = (0..<8).reduce(UInt64(0)) {
                    $0 | UInt64(bytes[$1]) << ($1 * 8)
                }
                observations[owner, default: []].append(bytes[8] == 1)
            } else if name == "navigation" {
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) {
                        $0 | UInt64(bytes[47 + $1]) << ($1 * 8)
                    }
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    let context = try! NativelyMeasurementHost.currentButtonContext()
                    var properties: [String: NativelyValue] = [
                        "title": .stringValue(""), "buttonHostedControl": .intValue(1),
                        "buttonFamily": .intValue(2), "buttonStyle": .intValue(1),
                        "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
                        "buttonMetricContext": .intValue(Int64(context.serial)),
                        "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
                        "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
                        "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
                        "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
                        "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
                        "buttonHostedMinWidth": .doubleValue(44), "buttonHostedMinHeight": .doubleValue(44),
                        "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
                        "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
                        "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
                        "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
                        "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
                        "buttonSelected": .boolValue(false), "textDirection": .intValue(0),
                        "semanticsLabel": .stringValue("Options"), "menuAnchor": .stringValue(menu)]
                    for edge in ["Left", "Top", "Right", "Bottom"] {
                        properties["buttonPadding" + edge] = .doubleValue(0)
                    }
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11),
                        self.node(12, type: "AppBarIconButton"), self.insert(parent: 11, child: 12),
                        self.node(13, type: "AppBarIconButton"), self.insert(parent: 11, child: 13, index: 1)
                    ] + properties.map { self.barProperty(12, $0.key, $0.value) } + properties.map { key, value in
                        let secondValue = key == "menuAnchor"
                            ? NativelyValue.stringValue(menu.replacingOccurrences(
                                of: "0000000000000007", with: "0000000000000009"))
                            : value
                        return self.barProperty(13, key, secondValue)
                    } + [self.hostedEvent(13, "onPressed", registered: true),
                        self.hostedEvent(13, "nativeMenuSelect", registered: true),
                        self.hostedEvent(13, "nativeMenuLifecycle", registered: true),
                        self.hostedEvent(12, "onPressed", registered: true),
                        self.hostedEvent(12, "nativeMenuSelect", registered: true),
                        self.hostedEvent(12, "nativeMenuLifecycle", registered: true)]), host), .ok)
                } else {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(.init(action: 2, identity: identity, presentation: 1, generation: generation)),
                        self.command(.init(action: 3, identity: identity))]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(.init(action: 1, identity: identity,
            edits: [.init(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        let item = try XCTUnwrap(host.nativeItem(12))
        let button = try XCTUnwrap(item.customView as? NativelyConfiguredButton)
        XCTAssertNotNil(button.window)
        let interaction = try XCTUnwrap(button.contextMenuInteraction)
        let secondItem = try XCTUnwrap(host.nativeItem(13))
        let second = try XCTUnwrap(secondItem.customView as? NativelyConfiguredButton)
        let secondInteraction = try XCTUnwrap(second.contextMenuInteraction)
        var firstRequests = 0
        var secondRequests = 0
        var acceptSecond = true
        var firstConfiguration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        var secondConfiguration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        button.menuRequestAllowed = {
            firstRequests += 1
            button.menuConfigured?(firstConfiguration)
            button.menuDisplayed?(firstConfiguration)
            return false
        }
        second.menuRequestAllowed = {
            secondRequests += 1
            if acceptSecond {
                second.menuConfigured?(secondConfiguration)
                second.menuDisplayed?(secondConfiguration)
            }
            return false
        }

        host.setMenuActive(id: 12, owner: 7, active: true)
        XCTAssertEqual(firstRequests, 1)
        host.setMenuActive(id: 13, owner: 9, active: true)
        XCTAssertEqual(secondRequests, 0, "Another interactive menu still owns presentation")
        let firstExit = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: firstConfiguration, animator: firstExit)
        secondItem.isEnabled = false
        host.setMenuActive(id: 13, owner: 9, active: true)
        XCTAssertEqual(secondRequests, 0, "A disabled destination cannot open")
        secondItem.isEnabled = true
        acceptSecond = false
        host.setMenuActive(id: 13, owner: 9, active: true)
        XCTAssertEqual(secondRequests, 1, "Fresh cross-owner intent reaches UIKit while the older menu closes")
        XCTAssertEqual(observations[7], [true])
        XCTAssertNil(observations[9], "A native refusal cannot report an opening")
        acceptSecond = true
        host.setMenuActive(id: 13, owner: 9, active: true)
        XCTAssertEqual(secondRequests, 2)
        XCTAssertEqual(observations[9], [true])
        host.setMenuActive(id: 12, owner: 7, active: true)
        XCTAssertEqual(firstRequests, 1, "The new interactive menu prevents reopening A")

        let secondExit = HeldMenuAnimator()
        second.contextMenuInteraction(secondInteraction, willEndFor: secondConfiguration, animator: secondExit)
        firstConfiguration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        host.setMenuActive(id: 12, owner: 7, active: true)
        XCTAssertEqual(firstRequests, 2, "A → B → A must reuse the retained first button")
        firstExit.complete()
        XCTAssertEqual(observations[7], [true], "Old A completion cannot close new A")
        XCTAssertEqual(observations[9], [true], "Old A completion cannot change B")
        secondExit.complete()
        XCTAssertEqual(observations[7], [true], "B completion cannot close newer A")
        XCTAssertEqual(observations[9], [true, false])
        let currentExit = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: firstConfiguration, animator: currentExit)
        currentExit.complete()
        XCTAssertEqual(observations[7], [true, false])
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertTrue(item.customView === button)
        XCTAssertTrue(secondItem.customView === second)

        // Removal/reset retires completion authority without detached callbacks.
        secondConfiguration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        host.setMenuActive(id: 13, owner: 9, active: true)
        let retired = HeldMenuAnimator()
        second.contextMenuInteraction(secondInteraction, willEndFor: secondConfiguration, animator: retired)
        host.reset()
        retired.complete()
        XCTAssertEqual(observations[9], [true, false, true])
    }

    func testMenuReopeningKeepsCurrentConfigurationAndCompletionAuthority() throws {
        guard #available(iOS 17.4, *) else { throw XCTSkip("Public UIButton opening requires iOS 17.4") }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        NativelyIosHost.shared.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        _ = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); NativelyIosHost.shared.reset(); window.isHidden = true }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        var generation: UInt64 = 0
        var settled = false
        var observations: [Bool] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "nativeMenuLifecycle" { observations.append(bytes[8] == 1) }
            else if name == "navigation" {
                if bytes[2] == 2 { generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) } }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    let context = try! NativelyMeasurementHost.currentButtonContext()
                    var properties: [String: NativelyValue] = [
                        "title": .stringValue(""), "buttonHostedControl": .intValue(1),
                        "buttonFamily": .intValue(2), "buttonStyle": .intValue(1),
                        "buttonMappingVersion": .intValue(NativelyMeasurementHost.contentButtonMappingVersion),
                        "buttonMetricContext": .intValue(Int64(context.serial)),
                        "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
                        "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
                        "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
                        "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
                        "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
                        "buttonHostedMinWidth": .doubleValue(44), "buttonHostedMinHeight": .doubleValue(44),
                        "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
                        "buttonIconSymbol": .stringValue("ellipsis"), "buttonIconCodePoint": .intValue(0),
                        "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
                        "buttonIconGap": .doubleValue(0), "buttonIconPlacement": .intValue(0),
                        "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
                        "buttonSelected": .boolValue(false), "textDirection": .intValue(0),
                        "semanticsLabel": .stringValue("Options"), "menuAnchor": .stringValue(menu)]
                    for edge in ["Left", "Top", "Right", "Bottom"] { properties["buttonPadding" + edge] = .doubleValue(0) }
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11),
                        self.node(12, type: "AppBarIconButton"), self.insert(parent: 11, child: 12)
                    ] + properties.map { self.barProperty(12, $0.key, $0.value) } + [
                        self.hostedEvent(12, "onPressed", registered: true),
                        self.hostedEvent(12, "nativeMenuSelect", registered: true),
                        self.hostedEvent(12, "nativeMenuLifecycle", registered: true)]), host), .ok)
                } else {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(.init(action: 2, identity: identity, presentation: 1, generation: generation)),
                        self.command(.init(action: 3, identity: identity))]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(.init(action: 1, identity: identity,
            edits: [.init(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        let item = try XCTUnwrap(host.nativeItem(12))
        let button = try XCTUnwrap(item.customView as? NativelyConfiguredButton)
        XCTAssertNotNil(button.window)
        let interaction = try XCTUnwrap(button.contextMenuInteraction)
        var requests = 0
        var accepted = true
        var configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        // The platform boundary supplies independent configurations. Refuse actual
        // drawing here so native animation scheduling cannot determine this test.
        button.menuRequestAllowed = {
            requests += 1
            if accepted {
                button.menuConfigured?(configuration)
                button.menuDisplayed?(configuration)
            }
            return false
        }
        func request(_ active: Bool = true, owner: UInt64 = 7) {
            host.setMenuActive(id: 12, owner: owner, active: active)
        }
        request()
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(observations, [true])
        request()
        XCTAssertEqual(requests, 1, "Live duplicate open remains idempotent")
        let foreign = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        let foreignAnimator = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: foreign, animator: foreignAnimator)
        request()
        foreignAnimator.complete()
        XCTAssertEqual(requests, 1, "An unrelated native configuration cannot admit reopening")
        XCTAssertEqual(observations, [true])
        let first = configuration
        let oldAnimator = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: first, animator: oldAnimator)
        XCTAssertEqual(observations, [true], "willEnd must not report completion")
        request(owner: 8)
        XCTAssertEqual(requests, 1, "Another association cannot reuse the presentation")
        item.isEnabled = false
        request()
        XCTAssertEqual(requests, 1, "A disabled trigger cannot reopen during dismissal")
        item.isEnabled = true
        accepted = false
        request()
        XCTAssertEqual(requests, 2, "Fresh explicit intent must reach the platform during dismissal")
        XCTAssertEqual(observations, [true], "Refusal retains the old completion authority")
        configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        accepted = true
        request()
        XCTAssertEqual(requests, 3)
        XCTAssertEqual(observations, [true], "Accepted overlap remains continuously open")
        oldAnimator.complete()
        XCTAssertEqual(observations, [true], "An older completion cannot close the new configuration")
        let currentAnimator = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: configuration, animator: currentAnimator)
        currentAnimator.complete()
        currentAnimator.complete()
        XCTAssertEqual(observations, [true, false])
        XCTAssertTrue(host.nativeItem(12) === item)
        XCTAssertTrue(item.customView === button)
        configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        request()
        XCTAssertEqual(requests, 4, "A completed menu can be reopened")
        let refusedAnimator = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: configuration, animator: refusedAnimator)
        accepted = false
        request()
        XCTAssertEqual(requests, 5)
        refusedAnimator.complete()
        XCTAssertEqual(observations, [true, false, true, false], "A refused replacement must retain the old completion")
        configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in UIMenu(children: []) }
        accepted = true
        request()
        let retiredAnimator = HeldMenuAnimator()
        button.contextMenuInteraction(interaction, willEndFor: configuration, animator: retiredAnimator)
        host.reset()
        retiredAnimator.complete()
        XCTAssertEqual(observations, [true, false, true, false, true], "Teardown must not deliver detached lifecycle callbacks")
    }

    func testHostedButtonsUseSharedConfigurationRetainControlsAndRefreshMenus() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native glass grouping requires iOS 26") }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        NativelyIosHost.shared.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); NativelyIosHost.shared.reset(); window.isHidden = true }
        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        func values(_ id: UInt64) -> [String: NativelyValue] {
            let context = try! NativelyMeasurementHost.currentButtonContext()
            let variant = id == 19 ? 1 : Int(id - 12)
            var result: [String: NativelyValue] = [
                "title": .stringValue(variant >= 3 ? "" : "Action \(id)"),
                "semanticsLabel": .stringValue("Action \(id)"), "enabled": .boolValue(true),
                "buttonHostedControl": .intValue(1), "buttonFamily": .intValue(variant >= 3 ? 2 : 1),
                "buttonStyle": .intValue(variant >= 3 ? Int64(variant - 2) : 1),
                "buttonMappingVersion": .intValue(Int64(natively_ios_content_button_measurement_abi_version() - 2)),
                "buttonMetricContext": .intValue(Int64(context.serial)),
                "buttonDensity": .doubleValue(context.density), "buttonResourceIdentity": .stringValue(context.resource),
                "buttonLocale": .stringValue(context.locale), "buttonFontSize": .doubleValue(14),
                "buttonTextScale": .doubleValue(1), "buttonFontWeight": .intValue(400), "buttonFontStyle": .intValue(0),
                "textDirection": .intValue(1), "buttonAlignment": .intValue(0), "buttonLinePolicy": .intValue(0),
                "buttonBrightness": .intValue(1), "buttonPaddingMode": .intValue(0),
                "buttonHostedMinWidth": .doubleValue(44), "buttonHostedMinHeight": .doubleValue(44)]
            for edge in ["Left", "Top", "Right", "Bottom"] { result["buttonPadding" + edge] = .doubleValue(0) }
            if variant == 4 {
                result.merge([
                    "buttonIOSAppearance": .intValue(1), "buttonIOSNativeStyle": .boolValue(true),
                    "buttonIOSBarProminent": .boolValue(true), "buttonIOSBarSharesBackground": .boolValue(false)
                ], uniquingKeysWith: { _, new in new })
            }
            if variant == 0 { result["buttonHostedGeneric"] = .boolValue(true) }
            if variant >= 2 {
                result.merge(["buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
                    "buttonIconSymbol": .stringValue("plus"), "buttonIconCodePoint": .intValue(0),
                    "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
                    "buttonIconGap": .doubleValue(4), "buttonIconPlacement": .intValue(0),
                    "buttonIconMirror": .boolValue(false), "buttonSelected": .boolValue(false)], uniquingKeysWith: { _, new in new })
            }
            return result
        }
        var generation: UInt64 = 0
        var settled = false
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                if bytes[2] == 2 { generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) } }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    var commands = [self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11)]
                    for id: UInt64 in 12...19 {
                        commands += [self.node(id, type: "AppBarIconButton"), self.insert(parent: 11, child: id, index: UInt32(id - 12))]
                        commands += values(id).map { self.barProperty(id, $0.key, $0.value) }
                        commands.append(self.hostedEvent(id, "onPressed", registered: true))
                    }
                    commands.append(self.barProperty(11, "appBarLeadingId", .intValue(12)))
                    XCTAssertEqual(self.apply(self.batch(commands), host), .ok)
                } else {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity, presentation: 1, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1, identity: identity,
            edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        let bar = try XCTUnwrap(host.nativeAppBar(11))
        let originals = try (12...19).map { id -> UIButton in
            let button = try XCTUnwrap(host.nativeItem(UInt64(id))?.customView as? UIButton)
            XCTAssertGreaterThanOrEqual(button.intrinsicContentSize.width, 44)
            XCTAssertGreaterThanOrEqual(button.intrinsicContentSize.height, 44)
            XCTAssertEqual(button.actions(forTarget: host, forControlEvent: .primaryActionTriggered), ["handleButtonTap:"])
            XCTAssertNil(host.nativeItem(UInt64(id))?.target, "The custom control owns visible activation")
            return button
        }
        // Dart's contextual filled default transports semantic bar prominence.
        // Explicit button appearances keep their independently requested factory.
        let filledItem = try XCTUnwrap(host.nativeItem(16))
        let filledControl = originals[4]
        for leading in [false, true] {
            XCTAssertEqual(apply(batch([
                barProperty(11, "appBarLeadingId", .intValue(leading ? 16 : 12))
            ]), host), .ok)
            let cases: [(Int64, Bool, Bool)] = [
                (1, true, false), (1, false, false), (9, false, true),
                (10, false, true), (11, false, true), (12, false, true),
                (1, true, false)
            ]
            for (appearance, prominent, controlOwnsBackground) in cases {
                XCTAssertEqual(apply(batch([
                    barProperty(16, "buttonIOSAppearance", .intValue(appearance)),
                    barProperty(16, "buttonIOSNativeStyle", .boolValue(true)),
                    barProperty(16, "buttonIOSBarProminent", prominent ? .boolValue(true) : .nullValue),
                    barProperty(16, "buttonIOSBarSharesBackground", prominent ? .boolValue(false) : .nullValue)
                ]), host), .ok)
                XCTAssertEqual(filledItem.hidesSharedBackground, controlOwnsBackground)
                XCTAssertEqual(filledItem.style, prominent ? .prominent : .plain)
                if prominent {
                    XCTAssertNil(filledControl.configuration?.baseBackgroundColor,
                        "The bar, not the content button, supplies filled toolbar appearance")
                }
                let groups = leading ? bar.leadingItemGroups : bar.trailingItemGroups
                let group = try XCTUnwrap(groups.first { $0.barButtonItems.contains(filledItem) })
                if prominent || controlOwnsBackground { XCTAssertEqual(group.barButtonItems.count, 1) }
                XCTAssertTrue(host.nativeItem(16) === filledItem)
                XCTAssertTrue(filledItem.customView === filledControl)
                XCTAssertTrue(filledControl.isEnabled)
                XCTAssertNotNil(group.menuRepresentation)
            }
            for profile: Int64 in [1, 3, 4, 2] {
                let prominent = profile == 2
                XCTAssertEqual(apply(batch([
                    barProperty(16, "buttonStyle", .intValue(profile)),
                    barProperty(16, "buttonIOSAppearance", prominent ? .intValue(1) : .nullValue),
                    barProperty(16, "buttonIOSNativeStyle", prominent ? .boolValue(true) : .nullValue),
                    barProperty(16, "buttonIOSBarProminent", prominent ? .boolValue(true) : .nullValue),
                    barProperty(16, "buttonIOSBarSharesBackground", prominent ? .boolValue(false) : .nullValue)
                ]), host), .ok)
                XCTAssertEqual(filledItem.hidesSharedBackground, !prominent)
                XCTAssertEqual(filledItem.style, prominent ? .prominent : .plain)
                XCTAssertTrue(host.nativeItem(16) === filledItem)
                XCTAssertTrue(filledItem.customView === filledControl)
            }
        }
        // Subsequent cases independently exercise explicitly requested bar styles.
        XCTAssertEqual(apply(batch([
            barProperty(16, "buttonIOSAppearance", .intValue(1)),
            barProperty(16, "buttonIOSNativeStyle", .boolValue(true)),
            barProperty(16, "buttonIOSBarProminent", .boolValue(true)),
            barProperty(16, "buttonIOSBarSharesBackground", .boolValue(false))
        ]), host), .ok)
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarLeadingId", .intValue(12))
        ]), host), .ok)
        let originalConfigurations = originals.map(\.configuration)
        // Independent native configuration is the oracle for default toolbar tint.
        let textImage = originals[2]
        XCTAssertEqual(textImage.configuration?.title, "Action 14")
        XCTAssertEqual(textImage.configuration?.baseForegroundColor, UIColor.label)
        XCTAssertEqual(textImage.configuration?.image?.renderingMode, .alwaysTemplate)
        func assertAdaptivePressForeground(_ button: UIButton) throws {
            for appearance in [UIUserInterfaceStyle.light, .dark] {
                button.overrideUserInterfaceStyle = appearance
                // Allow UIKit to resolve the attached toolbar's trait change
                // before inspecting the rendered title across press states.
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
                let expected = UIColor.label.resolvedColor(with: button.traitCollection)
                for pressed in [false, true, false] {
                    button.isHighlighted = pressed
                    button.updateConfiguration()
                    button.layoutIfNeeded()
                    let actual = try XCTUnwrap(button.titleLabel?.textColor).resolvedColor(with: button.traitCollection)
                    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
                    var er: CGFloat = 0, eg: CGFloat = 0, eb: CGFloat = 0, ea: CGFloat = 0
                    XCTAssertTrue(actual.getRed(&r, green: &g, blue: &b, alpha: &alpha))
                    XCTAssertTrue(expected.getRed(&er, green: &eg, blue: &eb, alpha: &ea))
                    // UIKit may fade the foreground while highlighted. Its hue
                    // must stay adaptive instead of becoming standalone blue.
                    XCTAssertEqual(r, er, accuracy: 0.001)
                    XCTAssertEqual(g, eg, accuracy: 0.001)
                    XCTAssertEqual(b, eb, accuracy: 0.001)
                    XCTAssertGreaterThan(alpha, 0)
                }
            }
        }
        try assertAdaptivePressForeground(textImage)
        var standaloneValues = values(14)
        for key in standaloneValues.keys.filter({ $0.hasPrefix("buttonHosted") }) { standaloneValues.removeValue(forKey: key) }
        let standalone = try NativelyMeasurementHost.buttonConfiguration(standaloneValues)
        XCTAssertNil(standalone.foreground, "Standalone defaults must not acquire a toolbar foreground")
        // Exercise actual image-view ink, not only baseForegroundColor: UIKit
        // can independently resolve a template image against the toolbar tint.
        func assertRenderedSymbol(_ button: UIButton, color: UIColor) throws {
            button.layoutIfNeeded()
            let imageView = try XCTUnwrap(button.imageView)
            XCTAssertGreaterThan(imageView.bounds.width, 0)
            XCTAssertGreaterThan(imageView.bounds.height, 0)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let image = UIGraphicsImageRenderer(bounds: imageView.bounds, format: format).image { context in
                imageView.layer.render(in: context.cgContext)
            }
            let cg = try XCTUnwrap(image.cgImage)
            var pixels = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            let context = try XCTUnwrap(CGContext(data: &pixels, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            var er: CGFloat = 0, eg: CGFloat = 0, eb: CGFloat = 0, ea: CGFloat = 0
            XCTAssertTrue(color.resolvedColor(with: button.traitCollection).getRed(&er, green: &eg, blue: &eb, alpha: &ea))
            var ink = 0
            var greatestError: CGFloat = 0
            for i in stride(from: 0, to: pixels.count, by: 4) where pixels[i + 3] > 128 {
                let alpha = CGFloat(pixels[i + 3])
                greatestError = max(greatestError, abs(CGFloat(pixels[i]) / alpha - er),
                    abs(CGFloat(pixels[i + 1]) / alpha - eg), abs(CGFloat(pixels[i + 2]) / alpha - eb))
                ink += 1
            }
            XCTAssertGreaterThan(ink, 0, "The image must actually draw")
            XCTAssertLessThanOrEqual(greatestError, 0.03, "Rendered symbol must use its resolved foreground")
        }
        // Identical mounted control, both slots, light -> dark -> light. Explicit
        // title-only colour must not become an implicit shared image override.
        for leading in [true, false] {
            XCTAssertEqual(apply(batch([barProperty(11, "appBarLeadingId", .intValue(leading ? 14 : 12))]), host), .ok)
            for (symbol, title) in [(nil, nil), (UInt32(0xffff3300), UInt32(0xff33ccff)),
                                    (UInt32(0xff993399), UInt32(0xff993399)), (nil, UInt32(0xff33ccff)), (nil, nil)] {
                for brightness: Int64 in [1, 0, 1] {
                    XCTAssertEqual(apply(batch([
                        barProperty(14, "buttonIOSBarProminent", .boolValue(true)),
                        barProperty(14, "buttonBackground", .colorValue(0xff00af5a)),
                        barProperty(14, "buttonBrightness", .intValue(brightness)),
                        barProperty(14, "buttonResolvedForeground", .boolValue(title != nil)),
                        barProperty(14, "textColor", title.map { .colorValue($0) } ?? .nullValue),
                        barProperty(14, "buttonIconColor", symbol.map { .colorValue($0) } ?? .nullValue)
                    ]), host), .ok)
                    XCTAssertTrue(host.nativeItem(14)?.customView === textImage)
                    for enabled in [true, false, true] {
                        textImage.isEnabled = enabled
                        for pressed in [false, true, false] {
                            textImage.isHighlighted = pressed
                            textImage.updateConfiguration()
                            textImage.layoutIfNeeded()
                            func uiColor(_ value: UInt32?) -> UIColor {
                                guard let value else { return .white }
                                return UIColor(red: CGFloat((value >> 16) & 255) / 255,
                                    green: CGFloat((value >> 8) & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: 1)
                            }
                            try assertRenderedSymbol(textImage, color: uiColor(symbol))
                            let actual = try XCTUnwrap(textImage.titleLabel?.textColor).resolvedColor(with: textImage.traitCollection)
                            var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
                            var er: CGFloat = 0, eg: CGFloat = 0, eb: CGFloat = 0, ea: CGFloat = 0
                            XCTAssertTrue(actual.getRed(&ar, green: &ag, blue: &ab, alpha: &aa))
                            // UIKit owns the disabled-title transformation; it is not
                            // the requested active foreground. Check active ink against
                            // independent requested colours, and keep disabled content
                            // present without replacing UIKit's state palette.
                            if enabled {
                                let expected = uiColor(title).resolvedColor(with: textImage.traitCollection)
                                XCTAssertTrue(expected.getRed(&er, green: &eg, blue: &eb, alpha: &ea))
                                XCTAssertEqual(ar, er, accuracy: 0.03)
                                XCTAssertEqual(ag, eg, accuracy: 0.03)
                                XCTAssertEqual(ab, eb, accuracy: 0.03)
                            }
                            XCTAssertGreaterThan(aa, 0)
                            // UIKit's bar supplies presentation dimming to both
                            // content views. The configured title must retain the
                            // same requested input as its independent image; the
                            // native bar then applies its presentation treatment.
                            textImage.tintAdjustmentMode = .dimmed
                            textImage.setNeedsUpdateConfiguration()
                            textImage.updateConfiguration()
                            textImage.layoutIfNeeded()
                            let attributes = try XCTUnwrap(textImage.titleLabel?.attributedText)
                            let drawn = try XCTUnwrap(attributes.attribute(.foregroundColor, at: 0,
                                effectiveRange: nil) as? UIColor).resolvedColor(with: textImage.traitCollection)
                            let expectedTitle = uiColor(title).resolvedColor(with: textImage.traitCollection)
                            XCTAssertEqual(drawn, expectedTitle,
                                "Presentation must not replace the title foreground independently of the symbol")
                            textImage.tintAdjustmentMode = .automatic
                        }
                    }
                }
            }
        }
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarLeadingId", .intValue(12)),
            barProperty(14, "buttonIOSBarProminent", .nullValue),
            barProperty(14, "buttonBackground", .nullValue),
            barProperty(14, "textColor", .nullValue),
            barProperty(14, "buttonIconColor", .nullValue),
            barProperty(14, "buttonResolvedForeground", .boolValue(false)),
            barProperty(14, "buttonBrightness", .intValue(1))
        ]), host), .ok)
        try assertAdaptivePressForeground(textImage)
        let green = UIColor(red: 0, green: 175.0 / 255, blue: 90.0 / 255, alpha: 1)
        // All seven constructor profiles use the same
        // configured-content contract. Compare against an independent plain
        // UIButton hosted by a prominent UIBarButtonItem.
        for id: UInt64 in 12...18 {
            let control = originals[Int(id - 12)]
            for fill: UInt32? in [nil, 0xff00af5a] {
                XCTAssertEqual(apply(batch([
                    barProperty(id, "buttonIOSBarProminent", .boolValue(true)),
                    barProperty(id, "buttonBackground", fill.map { .colorValue($0) } ?? .nullValue),
                    barProperty(id, "buttonResolvedForeground", .boolValue(false)),
                    barProperty(id, "textColor", .nullValue)
                ]), host), .ok)
                for appearance in [UIUserInterfaceStyle.light, .dark] {
                    control.overrideUserInterfaceStyle = appearance
                    for pressed in [false, true, false] {
                        control.isHighlighted = pressed
                        control.updateConfiguration()
                        XCTAssertEqual(control.configuration?.baseForegroundColor, UIColor.white,
                            "Prominent toolbar content keeps native contrast without standalone accent blue")
                        XCTAssertNil(control.configuration?.baseBackgroundColor,
                            "Only the bar item draws the prominent background")
                    }
                }
                XCTAssertEqual(apply(batch([
                    barProperty(id, "buttonIOSNativeStyle", .boolValue(true)),
                    barProperty(id, "buttonIOSAppearance", .intValue(1)),
                    barProperty(id, "buttonIOSBarProminent", .boolValue(true)),
                    barProperty(id, "buttonBackground", fill.map { .colorValue($0) } ?? .nullValue),
                    barProperty(id, "buttonResolvedForeground", .boolValue(true)),
                    barProperty(id, "textColor", .colorValue(0xff993399)),
                    barProperty(id, "textDirection", .intValue(0)),
                    barProperty(id, "buttonIOSBarSharesBackground", .boolValue(false))
                ]), host), .ok)
                let reference = UIButton(configuration: .plain())
                let referenceItem = UIBarButtonItem(customView: reference)
                referenceItem.style = .prominent
                referenceItem.tintColor = fill == nil ? nil : green
                reference.configuration?.title = id >= 15 ? nil : "Action \(id)"
                reference.configuration?.baseForegroundColor = UIColor(red: 0.6, green: 0.2, blue: 0.6, alpha: 1)
                XCTAssertEqual(control.configuration?.title, reference.configuration?.title)
                XCTAssertEqual(control.configuration?.baseBackgroundColor, reference.configuration?.baseBackgroundColor)
                XCTAssertEqual(control.configuration?.baseForegroundColor, reference.configuration?.baseForegroundColor)
                XCTAssertTrue(host.nativeItem(id)?.customView === control)
                XCTAssertFalse(host.nativeItem(id)!.sharesBackground)
                XCTAssertEqual(host.nativeItem(id)!.style, referenceItem.style)
                XCTAssertEqual(host.nativeItem(id)!.tintColor, referenceItem.tintColor)
                XCTAssertFalse(host.nativeItem(id)!.hidesSharedBackground,
                    "The bar item owns prominence and native press interaction; the content button draws no glass")
                XCTAssertTrue(bar.leadingItemGroups.allSatisfy { $0.barButtonItems.count == 1 })
                XCTAssertTrue(bar.trailingItemGroups.filter { $0.barButtonItems.contains(host.nativeItem(id)!) }
                    .allSatisfy { $0.barButtonItems.count == 1 },
                    "Prominent configured content stays in its own native bar group")
                if id == 14 {
                    XCTAssertNotNil(control.configuration?.image)
                    XCTAssertEqual(control.configuration?.imagePlacement, .leading)
                }
                for pressed in [true, false] {
                    control.isHighlighted = pressed
                    control.updateConfiguration()
                    XCTAssertEqual(control.configuration?.baseForegroundColor, reference.configuration?.baseForegroundColor)
                }
                XCTAssertEqual(apply(batch([barProperty(id, "enabled", .boolValue(false))]), host), .ok)
                XCTAssertFalse(control.isEnabled)
                XCTAssertEqual(apply(batch([
                    barProperty(id, "enabled", .boolValue(true)),
                    barProperty(id, "buttonIOSNativeStyle", id == 16 ? .boolValue(true) : .nullValue),
                    barProperty(id, "buttonIOSBarProminent", id == 16 ? .boolValue(true) : .nullValue),
                    barProperty(id, "buttonIOSAppearance", id == 16 ? .intValue(1) : .nullValue),
                    barProperty(id, "buttonBackground", .nullValue),
                    barProperty(id, "textColor", .nullValue),
                    barProperty(id, "buttonResolvedForeground", .boolValue(false)),
                    barProperty(id, "textDirection", .intValue(1)),
                    barProperty(id, "buttonIOSBarSharesBackground", id == 16 ? .boolValue(false) : .nullValue)
                ]), host), .ok)
                XCTAssertTrue(host.nativeItem(id)?.customView === control)
                XCTAssertEqual(host.nativeItem(id)!.style, id == 16 ? .prominent : .plain)
                let original = originalConfigurations[Int(id - 12)]
                XCTAssertEqual(control.configuration?.baseForegroundColor, original?.baseForegroundColor)
                XCTAssertEqual(control.configuration?.baseBackgroundColor, original?.baseBackgroundColor)
                XCTAssertEqual(host.nativeItem(id)!.hidesSharedBackground, [15, 17, 18].contains(id),
                    "Clearing explicit styling restores the contextual toolbar defaults")
            }
        }
        XCTAssertEqual(apply(batch([
            barProperty(14, "buttonIOSNativeStyle", .boolValue(true)),
            barProperty(14, "buttonResolvedForeground", .boolValue(true)),
            barProperty(14, "buttonIOSAppearance", .intValue(10)),
            barProperty(14, "textColor", .colorValue(0xffffffff)),
            barProperty(14, "buttonIconColor", .colorValue(0xffffffff)),
            barProperty(14, "buttonBackground", .colorValue(0xff00af5a)),
            barProperty(14, "buttonIOSForegroundDisabled", .colorValue(0xff999999)),
            barProperty(14, "enabled", .boolValue(false))
        ]), host), .ok)
        XCTAssertEqual(textImage.configuration?.baseBackgroundColor, green)
        XCTAssertEqual(textImage.configuration?.baseForegroundColor, UIColor(red: 0.6, green: 0.6, blue: 0.6, alpha: 1))
        try assertRenderedSymbol(textImage, color: UIColor(red: 0.6, green: 0.6, blue: 0.6, alpha: 1))
        textImage.tintAdjustmentMode = .dimmed
        textImage.setNeedsUpdateConfiguration()
        textImage.updateConfiguration()
        textImage.layoutIfNeeded()
        let disabledTitle = try XCTUnwrap(textImage.titleLabel?.attributedText)
        XCTAssertEqual(disabledTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor,
            UIColor(red: 0.6, green: 0.6, blue: 0.6, alpha: 1),
            "An explicit disabled foreground remains shared by the image and title during presentation")
        textImage.tintAdjustmentMode = .automatic
        XCTAssertTrue(host.nativeItem(14)!.hidesSharedBackground)
        XCTAssertEqual(bar.trailingItemGroups.first { $0.barButtonItems.contains(host.nativeItem(14)!) }?.barButtonItems.count, 1,
            "Direct prominent configuration also isolates its background without explicit bar metadata")
        XCTAssertEqual(apply(batch([barProperty(14, "buttonIOSAppearance", .intValue(12))]), host), .ok)
        XCTAssertTrue(host.nativeItem(14)!.hidesSharedBackground)
        XCTAssertTrue(host.nativeItem(14)?.customView === textImage)
        XCTAssertEqual(apply(batch([
            barProperty(14, "buttonIOSNativeStyle", .nullValue),
            barProperty(14, "buttonIOSAppearance", .nullValue),
            barProperty(14, "textColor", .nullValue),
            barProperty(14, "buttonResolvedForeground", .boolValue(false)),
            barProperty(14, "buttonIconColor", .nullValue),
            barProperty(14, "buttonBackground", .nullValue),
            barProperty(14, "buttonIOSForegroundDisabled", .nullValue),
            barProperty(14, "enabled", .boolValue(true))
        ]), host), .ok)
        XCTAssertTrue(host.nativeItem(14)?.customView === textImage)
        XCTAssertEqual(textImage.configuration?.baseForegroundColor, UIColor.label)
        XCTAssertNil(textImage.configuration?.baseBackgroundColor)
        XCTAssertFalse(host.nativeItem(14)!.hidesSharedBackground)
        XCTAssertEqual(textImage.configuration?.image?.renderingMode, .alwaysTemplate)
        try assertAdaptivePressForeground(textImage)
        XCTAssertEqual(bar.leadingItemGroups.count, 1)
        XCTAssertEqual(bar.trailingItemGroups.flatMap(\.barButtonItems).count, 7)
        func menuActions() -> [UIAction] {
            bar.trailingItemGroups.flatMap { group -> [UIAction] in
                if let menu = group.menuRepresentation as? UIMenu { return menu.children.compactMap { $0 as? UIAction } }
                return [group.menuRepresentation].compactMap { $0 as? UIAction }
            }
        }
        XCTAssertEqual(menuActions().map(\.title), (13...19).map { "Action \($0)" })
        let retainedGroups = bar.leadingItemGroups + bar.trailingItemGroups
        let retainedMenus = retainedGroups.map(\.menuRepresentation)
        for commands in [[], [node(900)]] {
            XCTAssertEqual(apply(batch(commands), host), .ok)
            let currentGroups = bar.leadingItemGroups + bar.trailingItemGroups
            XCTAssertEqual(currentGroups.count, retainedGroups.count)
            for (index, group) in currentGroups.enumerated() {
                XCTAssertTrue(group === retainedGroups[index], "Unrelated work must not replay toolbar groups")
                XCTAssertTrue(group.menuRepresentation === retainedMenus[index], "Unrelated work must not recreate overflow menus")
            }
        }
        XCTAssertEqual(apply(batch([
            barProperty(13, "title", .stringValue("Updated")),
            barProperty(13, "semanticsLabel", .stringValue("Updated")),
            barProperty(13, "enabled", .boolValue(false)),
            barProperty(14, "buttonBackground", .colorValue(0xff123456)),
            hostedRelation(4, parent: 11, child: 19, index: 1)
        ]), host), .ok)
        XCTAssertEqual(menuActions().map(\.title), ["Action 19", "Updated"] + (14...18).map { "Action \($0)" })
        XCTAssertTrue(try XCTUnwrap(menuActions().first { $0.title == "Updated" }).attributes.contains(.disabled))
        for (offset, id) in (12...19).enumerated() {
            XCTAssertTrue(host.nativeItem(UInt64(id))?.customView === originals[offset])
        }
        for id: UInt64 in 12...18 {
            XCTAssertEqual(apply(batch([barProperty(id, "enabled", .boolValue(false))]), host), .ok)
            let control = try XCTUnwrap(host.nativeItem(id)?.customView as? UIButton)
            XCTAssertFalse(control.isEnabled)
            XCTAssertTrue(control.accessibilityTraits.contains(.notEnabled), "Disabled hosted control must expose its state to accessibility: \(id)")
            XCTAssertEqual(apply(batch([barProperty(id, "enabled", .boolValue(true))]), host), .ok)
        }
        // Removing the only primary callback disables its overflow representation,
        // without removing the control's independently admitted long press.
        XCTAssertEqual(apply(batch([hostedEvent(14, "onPressed", registered: false)]), host), .ok)
        XCTAssertTrue(try XCTUnwrap(menuActions().first { $0.title == "Action 14" }).attributes.contains(.disabled))
        XCTAssertEqual(apply(batch([hostedEvent(19, "onPressed", registered: false), hostedRelation(5, parent: 11, child: 19), hostedDeletion(19)]), host), .ok)
        XCTAssertEqual(bar.trailingItemGroups.flatMap(\.barButtonItems).count, 6)
        XCTAssertNil(host.nativeItem(19))
        XCTAssertEqual(apply(batch([barProperty(13, "buttonHostedMinWidth", .doubleValue(-1))]), host), .invalidPropertyType)
        XCTAssertEqual(originals[1].configuration?.title, "Updated")
        // A system prominent item must retain its own background when a
        // neighboring custom control requires native overflow groups.
        let prominentValues: [String: NativelyValue] = [
            "buttonIconTag": .intValue(3), "buttonIconSelector": .stringValue(""),
            "buttonIconSymbol": .stringValue("plus"), "buttonIconCodePoint": .intValue(0),
            "buttonIconFontWeight": .intValue(400), "buttonIconSize": .doubleValue(18),
            "buttonIconMirror": .boolValue(false), "enabled": .boolValue(true),
            "buttonSelected": .boolValue(false), "textDirection": .intValue(1),
            "semanticsLabel": .stringValue("Green plus"),
            "buttonIOSBarProminent": .boolValue(true),
            "buttonIOSBarSharesBackground": .boolValue(false),
            "buttonIconColor": .colorValue(0xff00af5a)]
        XCTAssertEqual(apply(batch([node(20, type: "AppBarIconButton"), insert(parent: 11, child: 20, index: 7)] +
            prominentValues.map { barProperty(20, $0.key, $0.value) }), host), .ok)
        let prominent = try XCTUnwrap(host.nativeItem(20))
        XCTAssertEqual(prominent.style, .prominent)
        XCTAssertEqual(prominent.tintColor, UIColor(red: 0, green: 175.0 / 255, blue: 90.0 / 255, alpha: 1))
        XCTAssertEqual(bar.trailingItemGroups.last?.barButtonItems.count, 1,
            "A multi-item UIKit group overrides individual background-sharing requests")
        XCTAssertTrue(bar.trailingItemGroups.last?.barButtonItems.first === prominent)

        // Leaving custom-control mode must discard its overflow representations,
        // without replacing the retained system item or keeping explicit leading.
        var removal = [barProperty(11, "appBarLeadingId", .nullValue)]
        for id: UInt64 in 12...18 {
            if id != 14 { removal.append(hostedEvent(id, "onPressed", registered: false)) }
            removal += [hostedRelation(5, parent: 11, child: id), hostedDeletion(id)]
        }
        XCTAssertEqual(apply(batch(removal), host), .ok)
        XCTAssertTrue(host.nativeItem(20) === prominent)
        XCTAssertEqual(bar.rightBarButtonItems?.count, 1)
        XCTAssertTrue(bar.rightBarButtonItems?.first === prominent)
        XCTAssertTrue(bar.leadingItemGroups.isEmpty)
        XCTAssertTrue(bar.trailingItemGroups.allSatisfy { $0.menuRepresentation == nil })
        XCTAssertEqual(apply(batch([
            barProperty(20, "buttonIOSBarProminent", .nullValue),
            barProperty(20, "buttonIOSBarSharesBackground", .nullValue),
            barProperty(20, "buttonIconColor", .nullValue)]), host), .ok)
        XCTAssertTrue(host.nativeItem(20) === prominent)
        XCTAssertEqual(prominent.style, .plain)
        XCTAssertTrue(prominent.sharesBackground)
        XCTAssertNil(prominent.tintColor)
        _ = owner // Keep the navigation owner alive for the whole assertion scope.
    }

    func testKeyedAppBarGroupsRetainItemsAndRejectConflictingBatches() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native glass grouping requires iOS 26") }
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var generation: UInt64 = 0
        var settled = false
        var presses = 0
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "onPressed" {
                presses += 1
            } else if name == "navigation" {
                if bytes[2] == 2 { generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) } }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    var commands = [self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11)]
                    for id: UInt64 in 12...14 {
                        commands += [self.node(id, type: "AppBarIconButton"), self.insert(parent: 11, child: id, index: UInt32(id - 12))]
                        let values: [(String, NativelyValue)] = [
                            ("buttonIconTag", .intValue(3)), ("buttonIconSelector", .stringValue("")),
                            ("buttonIconSymbol", .stringValue("plus")), ("buttonIconCodePoint", .intValue(0)),
                            ("buttonIconFontWeight", .intValue(400)), ("buttonIconSize", .doubleValue(24)),
                            ("buttonIconMirror", .boolValue(false)), ("enabled", .boolValue(true)),
                            ("buttonSelected", .boolValue(false)), ("textDirection", .intValue(1)),
                            ("semanticsLabel", .stringValue("Action \(id)"))]
                        commands += values.map { self.barProperty(id, $0.0, $0.1) }
                    }
                    commands += [self.hostedEvent(12, "onPressed", registered: true),
                                 self.barProperty(11, "appBarIOSActionGroups", .stringValue("1,2")),
                                 self.barProperty(12, "buttonIOSBarSharesBackground", .boolValue(false))]
                    XCTAssertEqual(self.apply(self.batch(commands), host), .ok)
                } else {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity, presentation: 1, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1, identity: identity,
            edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        let bar = try XCTUnwrap(host.nativeAppBar(11))
        for size: Int64 in [1, 2, 0] {
            XCTAssertEqual(apply(batch([barProperty(11, "appBarTitleSize", .intValue(size))]), host), .ok)
            XCTAssertTrue(host.nativeAppBar(11) === bar)
            XCTAssertEqual(bar.largeTitleDisplayMode, size == 0 ? .never : .always)
            if size != 0 { XCTAssertTrue(owner.controller.navigationBar.prefersLargeTitles) }
            if #available(iOS 17.0, *) {
                XCTAssertEqual(apply(batch([barProperty(11, "appBarDirection", .intValue(0))]), host), .ok)
                XCTAssertEqual(owner.controller.traitCollection.layoutDirection, .rightToLeft,
                               "Native placement and hit regions share one direction at every title size")
                XCTAssertEqual(apply(batch([barProperty(11, "appBarDirection", .intValue(1))]), host), .ok)
            }
        }
        // An explicit title direction is text-only: it isolates the title inside
        // the bar's direction without changing the navigation container.
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarDirection", .intValue(0)),
            barProperty(11, "appBarTitle.text", .stringValue("Chats")),
            barProperty(11, "appBarTitle.textDirection", .intValue(1))
        ]), host), .ok)
        XCTAssertEqual(bar.title, "\u{2066}Chats\u{2069}")
        XCTAssertEqual(owner.controller.navigationBar.semanticContentAttribute, .forceRightToLeft)
        XCTAssertEqual(apply(batch([barProperty(11, "appBarTitle.textDirection", .nullValue)]), host), .ok)
        XCTAssertEqual(bar.title, "Chats")
        XCTAssertEqual(owner.controller.navigationBar.semanticContentAttribute, .forceRightToLeft)
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarDirection", .intValue(1)),
            barProperty(11, "appBarTitle.text", .nullValue)
        ]), host), .ok)
        XCTAssertEqual(apply(batch([barProperty(11, "appBarTitleSize", .intValue(3))]), host), .invalidPropertyType)
        XCTAssertEqual(bar.largeTitleDisplayMode, .never)
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarTitleSize", .intValue(2)),
            barProperty(11, "appBarTitle.fontSize", .doubleValue(22)),
            barProperty(11, "appBarTitle.fontWeight", .intValue(700))
        ]), host), .ok)
        let referenceFont = UIFont.systemFont(ofSize: 22, weight: .bold)
        for attributes in [bar.standardAppearance?.titleTextAttributes,
                           bar.scrollEdgeAppearance?.largeTitleTextAttributes] {
            let actual = try XCTUnwrap(attributes?[.font] as? UIFont)
            XCTAssertEqual(actual.pointSize, referenceFont.pointSize)
            XCTAssertEqual(actual.fontDescriptor.symbolicTraits, referenceFont.fontDescriptor.symbolicTraits)
        }
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarTitle.fontSize", .nullValue),
            barProperty(11, "appBarTitle.fontWeight", .nullValue),
            barProperty(11, "appBarTitleSize", .intValue(0))
        ]), host), .ok)
        XCTAssertNil(bar.standardAppearance)
        XCTAssertNil(bar.scrollEdgeAppearance)
        var original = try XCTUnwrap(bar.rightBarButtonItems)
        XCTAssertEqual(original.count, 4)
        XCTAssertTrue(original[0] === host.nativeItem(14))
        XCTAssertTrue(original[1] === host.nativeItem(13))
        XCTAssertTrue(original[3] === host.nativeItem(12))
        XCTAssertEqual(original[2].width, 0)
        XCTAssertNil(original[2].target)
        XCTAssertNil(original[2].customView)
        XCTAssertFalse(original[3].sharesBackground)
        XCTAssertTrue(original[0].sharesBackground)
        let referencePage = UIViewController()
        let reference = UINavigationController(rootViewController: referencePage)
        let referenceWindow = UIWindow(frame: window.frame)
        referenceWindow.rootViewController = reference
        referenceWindow.makeKeyAndVisible()
        defer { referenceWindow.isHidden = true }
        let referenceItems = (12...14).map { id -> UIBarButtonItem in
            let image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .regular, scale: .medium))
            let item = UIBarButtonItem(image: image, style: .plain, target: nil, action: nil)
            item.accessibilityLabel = "Action \(id)"
            return item
        }
        referenceItems[0].sharesBackground = false
        referencePage.navigationItem.rightBarButtonItems = [referenceItems[2], referenceItems[1], .fixedSpace(), referenceItems[0]]
        func frames(_ bar: UINavigationBar) -> [CGRect] {
            var result: [CGRect] = []
            func visit(_ view: UIView) {
                if let image = view as? UIImageView, image.image != nil {
                    result.append(view.convert(view.bounds, to: bar))
                }
                view.subviews.forEach(visit)
            }
            visit(bar)
            return result.sorted { $0.minX < $1.minX }
        }
        // Both modes use independent UIKit configuration as the geometry oracle.
        // Prominence isolates even when background sharing is explicitly allowed.
        // Dart's prominent(fill:) projects through this existing tint property.
        // Independent visible red/blue UIKit captures are recorded in ADR-0038.
        for (packed, color): (UInt32, UIColor) in [(0xffff0000, .red), (0xff0000ff, .blue)] {
            XCTAssertEqual(apply(batch([
                barProperty(12, "buttonIOSBarProminent", .boolValue(true)),
                barProperty(12, "buttonIconColor", .colorValue(packed))
            ]), host), .ok)
            referenceItems[0].style = .prominent
            referenceItems[0].tintColor = color
            XCTAssertTrue(original[3] === host.nativeItem(12))
            XCTAssertEqual(original[3].style, referenceItems[0].style)
            XCTAssertEqual(original[3].tintColor, referenceItems[0].tintColor)
        }
        XCTAssertEqual(apply(batch([
            barProperty(12, "buttonIconColor", .nullValue)
        ]), host), .ok)
        XCTAssertNil(original[3].tintColor)
        referenceItems[0].tintColor = nil

        // Both slots may use native prominence. The authored glyph must not
        // consume the tint channel that UIKit uses to color the fill.
        XCTAssertGreaterThanOrEqual(natively_ios_app_bar_button_abi_version(), 2)
        let fill = NativelyValue.colorValue(0xff00af5a)
        let glyph = NativelyValue.colorValue(0xff000000)
        let referenceImage = referenceItems[0].image
        referenceItems[0].image = referenceImage?.withTintColor(.black, renderingMode: .alwaysOriginal)
        referenceItems[0].tintColor = NativelyTextStyleResolver.resolveColor(UInt32(0xff00af5a))
        referenceItems[0].style = .prominent
        for leading in [true, false] {
            XCTAssertEqual(apply(batch([
                barProperty(11, "appBarLeadingId", leading ? .intValue(12) : .nullValue),
                barProperty(11, "appBarIOSActionGroups", .stringValue(leading ? "2" : "1,2")),
                barProperty(12, "buttonIOSBarProminent", .boolValue(true)),
                barProperty(12, "buttonIconColor", fill),
                barProperty(12, "buttonIOSBarForegroundColor", glyph)
            ]), host), .ok)
            let item = try XCTUnwrap(host.nativeItem(12))
            XCTAssertTrue(item === original[3])
            XCTAssertTrue(leading ? bar.leftBarButtonItem === item : bar.rightBarButtonItems?.contains(item) == true)
            XCTAssertNil(item.customView)
            XCTAssertEqual(item.style, .prominent)
            XCTAssertEqual(item.tintColor, NativelyTextStyleResolver.resolveColor(UInt32(0xff00af5a)))
            XCTAssertEqual(item.image?.renderingMode, .alwaysOriginal)
            XCTAssertEqual(item.accessibilityLabel, "Action 12")
            let target = try XCTUnwrap(item.target as? NSObject)
            let action = try XCTUnwrap(item.action)
            let before = presses
            _ = target.perform(action, with: item)
            XCTAssertEqual(presses, before + 1)
            let paintedImage = try XCTUnwrap(item.image)
            referencePage.navigationItem.leftBarButtonItem = leading ? referenceItems[0] : nil
            referencePage.navigationItem.rightBarButtonItems = leading
                ? [referenceItems[2], referenceItems[1]]
                : [referenceItems[2], referenceItems[1], .fixedSpace(), referenceItems[0]]
            for appearance: UIUserInterfaceStyle in [.light, .dark] {
                window.overrideUserInterfaceStyle = appearance
                referenceWindow.overrideUserInterfaceStyle = appearance
                owner.controller.view.layoutIfNeeded()
                reference.view.layoutIfNeeded()
                XCTAssertEqual(item.image, paintedImage)
                XCTAssertEqual(item.tintColor, NativelyTextStyleResolver.resolveColor(UInt32(0xff00af5a)))
                let actual = frames(owner.controller.navigationBar)
                let expected = frames(reference.navigationBar)
                XCTAssertEqual(actual.count, 3)
                XCTAssertEqual(expected.count, 3)
                for (ours, native) in zip(actual, expected) {
                    XCTAssertEqual(ours.minX, native.minX, accuracy: 0.5)
                    XCTAssertEqual(ours.minY, native.minY, accuracy: 0.5)
                    XCTAssertEqual(ours.width, native.width, accuracy: 0.5)
                    XCTAssertEqual(ours.height, native.height, accuracy: 0.5)
                }
            }
        }
        window.overrideUserInterfaceStyle = .unspecified
        referenceWindow.overrideUserInterfaceStyle = .unspecified
        referenceItems[0].image = referenceImage
        referenceItems[0].tintColor = nil
        XCTAssertEqual(apply(batch([
            barProperty(12, "buttonIOSBarProminent", .nullValue)
        ]), host), .invalidPropertyType)
        XCTAssertEqual(original[3].style, .prominent)
        XCTAssertEqual(apply(batch([
            barProperty(12, "buttonIOSBarForegroundColor", .nullValue),
            barProperty(12, "buttonIconColor", .nullValue)
        ]), host), .ok)
        XCTAssertNotEqual(original[3].image?.renderingMode, .alwaysOriginal)
        // Moving a real item between slots removes and reinstates the
        // generated fixed space. Only the real item identities must survive.
        original[2] = try XCTUnwrap(bar.rightBarButtonItems?[2])

        for titleSize: Int64 in [0, 2] {
            XCTAssertEqual(apply(batch([barProperty(11, "appBarTitleSize", .intValue(titleSize))]), host), .ok)
            reference.navigationBar.prefersLargeTitles = true
            referencePage.navigationItem.largeTitleDisplayMode = titleSize == 2 ? .always : .never
            for prominent in [false, true] {
                XCTAssertEqual(apply(batch([
                    barProperty(12, "buttonIOSBarProminent", .boolValue(prominent)),
                    barProperty(12, "buttonIOSBarSharesBackground", .boolValue(prominent))
                ]), host), .ok)
                referenceItems[0].style = prominent ? .prominent : .plain
                referenceItems[0].sharesBackground = prominent
                XCTAssertEqual(original[3].style, prominent ? .prominent : .plain)
                for direction: Int64 in [0, 1] {
                    XCTAssertEqual(apply(batch([barProperty(11, "appBarDirection", .intValue(direction))]), host), .ok)
                    if #available(iOS 17.0, *) {
                        reference.traitOverrides.layoutDirection = direction == 0 ? .rightToLeft : .leftToRight
                    }
                    reference.navigationBar.semanticContentAttribute = direction == 0 ? .forceRightToLeft : .forceLeftToRight
                    owner.controller.view.layoutIfNeeded()
                    reference.view.layoutIfNeeded()
                    wait { frames(owner.controller.navigationBar).count == 3 && frames(reference.navigationBar).count == 3 }
                    let actual = frames(owner.controller.navigationBar)
                    let expected = frames(reference.navigationBar)
                    XCTAssertEqual(actual.count, 3)
                    XCTAssertEqual(expected.count, 3)
                    for (actualFrame, expectedFrame) in zip(actual, expected) {
                        XCTAssertEqual(actualFrame.minX, expectedFrame.minX, accuracy: 0.5)
                        XCTAssertEqual(actualFrame.minY, expectedFrame.minY, accuracy: 0.5)
                        XCTAssertEqual(actualFrame.width, expectedFrame.width, accuracy: 0.5)
                        XCTAssertEqual(actualFrame.height, expectedFrame.height, accuracy: 0.5)
                    }
                    XCTAssertTrue(zip(original, bar.rightBarButtonItems!).allSatisfy { $0 === $1 })
                    XCTAssertEqual(owner.controller.navigationBar.semanticContentAttribute, direction == 0 ? .forceRightToLeft : .forceLeftToRight)
                }
            }
        }
        XCTAssertEqual(apply(batch([barProperty(13, "buttonIOSBarProminent", .boolValue(true))]), host), .invalidPropertyType)
        XCTAssertEqual(original[1].style, .plain, "Invalid grouped prominence must be atomic")
        XCTAssertEqual(apply(batch([barProperty(12, "buttonIOSBarProminent", .stringValue("true"))]), host), .invalidPropertyType)
        for cleared in [NativelyValue.boolValue(false), .nullValue] {
            XCTAssertEqual(apply(batch([barProperty(12, "buttonIOSBarProminent", .boolValue(true))]), host), .ok)
            XCTAssertEqual(original[3].style, .prominent)
            XCTAssertEqual(apply(batch([barProperty(12, "buttonIOSBarProminent", cleared)]), host), .ok)
            XCTAssertEqual(original[3].style, .plain)
            XCTAssertTrue(host.nativeItem(12) === original[3])
        }
        XCTAssertEqual(apply(batch([barProperty(12, "buttonIOSBarSharesBackground", .boolValue(false))]), host), .ok)
        for invalid in ["3", "2,1", "1,1", "0,3", "1,,2", "01,2", "999999999999999999999999"] {
            XCTAssertEqual(apply(batch([barProperty(11, "appBarIOSActionGroups", .stringValue(invalid))]), host), .invalidPropertyType)
            XCTAssertTrue(zip(original, bar.rightBarButtonItems!).allSatisfy { $0 === $1 })
        }
        XCTAssertEqual(apply(batch([barProperty(13, "buttonIOSBarSharesBackground", .boolValue(false))]), host), .invalidPropertyType)
        XCTAssertTrue(original[1].sharesBackground, "Failed batches never partially style a live item")
        XCTAssertEqual(apply(batch([barProperty(11, "appBarIOSActionGroups", .boolValue(true))]), host), .invalidPropertyType)
        XCTAssertEqual(apply(batch([barProperty(12, "buttonIOSBarSharesBackground", .stringValue("false"))]), host), .invalidPropertyType)
        XCTAssertEqual(apply(batch([barProperty(11, "appBarIOSActionGroups", .stringValue("1,1,1"))]), host), .ok)
        let regrouped = try XCTUnwrap(bar.rightBarButtonItems)
        XCTAssertEqual(regrouped.count, 5)
        XCTAssertTrue(regrouped[0] === original[0])
        XCTAssertTrue(regrouped[2] === original[1])
        XCTAssertTrue(regrouped[4] === original[3])
        XCTAssertEqual(apply(batch([barProperty(11, "appBarIOSActionGroups", .nullValue),
                                   barProperty(12, "buttonIOSBarSharesBackground", .nullValue)]), host), .ok)
        XCTAssertEqual(bar.rightBarButtonItems!.count, 3)
        XCTAssertTrue(zip(bar.rightBarButtonItems!, [original[0], original[1], original[3]]).allSatisfy { $0 === $1 })
        XCTAssertTrue(original[3].sharesBackground)

        // The same native item moves into the leading slot without becoming a
        // trailing group member. Expected identities are captured before update.
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarLeadingId", .intValue(12)),
            barProperty(11, "appBarIOSActionGroups", .stringValue("2")),
            barProperty(11, "appBarAutomaticallyImplyLeading", .boolValue(false))
        ]), host), .ok)
        XCTAssertTrue(bar.leftBarButtonItem === original[3])
        XCTAssertFalse(bar.leftItemsSupplementBackButton)
        XCTAssertTrue(bar.hidesBackButton)
        XCTAssertEqual(bar.rightBarButtonItems?.count, 2)
        XCTAssertTrue(bar.rightBarButtonItems?[0] === original[0])
        XCTAssertTrue(bar.rightBarButtonItems?[1] === original[1])
        XCTAssertEqual(apply(batch([barProperty(11, "appBarLeadingId", .intValue(999))]), host), .invalidPropertyType)
        XCTAssertTrue(bar.leftBarButtonItem === original[3], "Invalid leading reference is atomic")
        XCTAssertEqual(apply(batch([
            barProperty(11, "appBarLeadingId", .nullValue),
            barProperty(11, "appBarIOSActionGroups", .nullValue),
            barProperty(11, "appBarAutomaticallyImplyLeading", .nullValue)
        ]), host), .ok)
        XCTAssertNil(bar.leftBarButtonItem)
        XCTAssertFalse(bar.hidesBackButton)
        XCTAssertTrue(bar.rightBarButtonItems?[2] === original[3])
    }

    private func barProperty(_ id: UInt64, _ name: String, _ value: NativelyValue) -> Data {
        var bytes = Data([7])
        put(id, &bytes)
        func string(_ value: String) { put(UInt16(value.utf8.count), &bytes); bytes.append(contentsOf: value.utf8) }
        string(name)
        switch value {
        case .nullValue: bytes.append(0)
        case .boolValue(let value): bytes.append(contentsOf: [1, value ? 1 : 0])
        case .intValue(let value): bytes.append(2); put(value, &bytes)
        case .doubleValue(let value): bytes.append(3); put(value.bitPattern, &bytes)
        case .stringValue(let value): bytes.append(4); string(value)
        case .colorValue(let value): bytes.append(7); put(value, &bytes)
        default: preconditionFailure("Unsupported test property")
        }
        return bytes
    }

    func testDecorativeBackIndicatorRetainsHistoryAndRestoresOwnedAppearance() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var pendingGeneration: UInt64?
        var submittedReadiness = false
        var settled = false
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                if bytes[2] == 2, !submittedReadiness {
                    pendingGeneration = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__", let generation = pendingGeneration {
                pendingGeneration = nil
                if generation == 1 {
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11)
                    ]), host), .ok)
                } else {
                    submittedReadiness = true
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: 1, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1,
            identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        // A runtime frame can arrive while the settled transaction awaits release.
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }
        XCTAssertEqual(apply(batch([command(.init(action: 4, identity: identity,
            outcome: 0, actualRevision: 1))]), host), .ok)
        "__natively_runtime_frame__".withCString { host.eventDispatcher?(0, $0, nil, 0) }

        // Exercise the existing route's chrome against an independent UIKit
        // predecessor. This tests appearance ownership, not route transactions.
        let route = try XCTUnwrap(owner.viewController(forRoot: 10))
        let previous = UIViewController()
        previous.navigationItem.title = "Local chat lab"
        previous.navigationItem.backButtonDisplayMode = .generic
        owner.controller.delegate = nil
        owner.controller.setViewControllers([previous, route], animated: false)
        let original = UINavigationBarAppearance()
        original.configureWithOpaqueBackground()
        original.backgroundColor = .purple
        route.navigationItem.standardAppearance = original
        let nativeBarAppearance = owner.controller.navigationBar.standardAppearance
        let titleView = UILabel()
        titleView.text = "Robin Oak"
        route.navigationItem.titleView = titleView

        let nativeArrowSize = try ordinaryNativeBackArrowSize()
        var sizes: [CGSize] = []
        for value in ["3", "4", "12", "128", ""] {
            owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: value])
            let decorated = try XCTUnwrap(route.navigationItem.standardAppearance)
            let image = try XCTUnwrap(decorated.backIndicatorImage)
            sizes.append(image.size)
            XCTAssertEqual(decorated.backgroundColor, .purple)
            XCTAssertEqual(previous.navigationItem.title, "Local chat lab")
            XCTAssertNil(previous.navigationItem.backButtonTitle)
            XCTAssertEqual(previous.navigationItem.backButtonDisplayMode, .minimal)
            XCTAssertTrue(route.navigationItem.titleView === titleView)
            XCTAssertTrue(owner.controller.navigationBar.standardAppearance === nativeBarAppearance)

            owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: value])
            XCTAssertTrue(route.navigationItem.standardAppearance === decorated,
                          "Unrelated publication must not invalidate native Back again")
        }
        XCTAssertGreaterThan(sizes[3].width, sizes[0].width)
        XCTAssertLessThan(sizes[4].width, sizes[0].width)
        XCTAssertEqual(sizes[4], nativeArrowSize,
                       "Arrow-only decoration must preserve UIKit's original Back indicator dimensions")
        XCTAssertGreaterThanOrEqual(sizes[0].height, nativeArrowSize.height,
                                    "Adding text must not shrink UIKit's native arrow")

        if #available(iOS 17.0, *) {
            owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: ""])
            owner.controller.traitOverrides.preferredContentSizeCategory = .extraSmall
            wait { route.traitCollection.preferredContentSizeCategory == .extraSmall }
            let smallNativeArrow = try ordinaryNativeBackArrowSize(contentSizeCategory: .extraSmall)
            XCTAssertEqual(route.navigationItem.standardAppearance?.backIndicatorImage.size, smallNativeArrow,
                           "Small text must preserve UIKit's native Back indicator dimensions")
            owner.controller.traitOverrides.preferredContentSizeCategory = .large
            wait { route.traitCollection.preferredContentSizeCategory == .large }

            owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: "3"])
            let ordinarySize = route.navigationItem.standardAppearance!.backIndicatorImage.size
            owner.controller.traitOverrides.preferredContentSizeCategory = .accessibilityMedium
            wait { route.traitCollection.preferredContentSizeCategory == .accessibilityMedium }
            XCTAssertGreaterThan(route.navigationItem.standardAppearance!.backIndicatorImage.size.height,
                                 ordinarySize.height)
            owner.controller.traitOverrides.preferredContentSizeCategory = .large
            wait { route.traitCollection.preferredContentSizeCategory == .large }
            XCTAssertEqual(route.navigationItem.standardAppearance!.backIndicatorImage.size, ordinarySize)
        }

        owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: ""])
        let ltr = route.navigationItem.standardAppearance?.backIndicatorImage.pngData()
        owner.configureAppBars([10: 11], directions: [10: 0], backIndicatorTexts: [10: ""])
        XCTAssertNotEqual(route.navigationItem.standardAppearance?.backIndicatorImage.pngData(), ltr)
        owner.configureAppBars([10: 11], directions: [10: 1])
        XCTAssertEqual(route.navigationItem.standardAppearance?.backgroundColor, .purple)
        XCTAssertEqual(route.navigationItem.standardAppearance?.backIndicatorImage.pngData(), original.backIndicatorImage.pngData())
        XCTAssertNil(route.navigationItem.compactAppearance)
        XCTAssertNil(route.navigationItem.scrollEdgeAppearance)
        XCTAssertNil(route.navigationItem.compactScrollEdgeAppearance)
        XCTAssertEqual(previous.navigationItem.backButtonDisplayMode, .generic)
        XCTAssertEqual(previous.navigationItem.title, "Local chat lab")

        owner.configureAppBars([10: 11], directions: [10: 1], backIndicatorTexts: [10: "3"])
        XCTAssertEqual(previous.navigationItem.backButtonDisplayMode, .minimal)
        owner.configureAppBars([:], directions: [:])
        XCTAssertEqual(previous.navigationItem.backButtonDisplayMode, .generic)
        XCTAssertNil(route.navigationItem.standardAppearance)
    }

    private func ordinaryNativeBackArrowSize(contentSizeCategory: UIContentSizeCategory? = nil) throws -> CGSize {
        let previous = UIViewController()
        previous.title = "Local chat lab"
        previous.navigationItem.backButtonDisplayMode = .minimal
        let controller = UINavigationController(rootViewController: previous)
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        if #available(iOS 17.0, *), let contentSizeCategory {
            controller.traitOverrides.preferredContentSizeCategory = contentSizeCategory
        }

        let destination = UIViewController()
        destination.title = "Garden plans"
        destination.navigationItem.style = .browser
        controller.pushViewController(destination, animated: false)
        window.layoutIfNeeded()

        var nativeSize: CGSize?
        func inspect(_ view: UIView) {
            if let button = view as? UIButton, let imageView = button.imageView,
               imageView.image != nil {
                nativeSize = imageView.bounds.size
            }
            for child in view.subviews { inspect(child) }
        }
        inspect(controller.navigationBar)
        return try XCTUnwrap(nativeSize, "Independent UIKit Back must display its indicator")
    }

    func testManagedChromePreparationRejectsProvisionalAndDuplicateOwnership() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        let identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var generation: UInt64 = 0
        var generations: [UInt64] = []
        var safeAreas: [CGFloat] = []
        var settled = false
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                    generations.append(generation)
                    safeAreas.append(owner.controller.topViewController?.view.safeAreaInsets.top ?? 0)
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    XCTAssertTrue(owner.controller.viewControllers.isEmpty,
                        "Provisional chrome is committed before the first page enters UIKit's stack")
                    XCTAssertNil(host.registry[10]?.superview)
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: 1, generation: 1))
                    ]), host), .invalidNavigation)
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(11, type: "AppBar"), self.insert(parent: 10, child: 11)
                    ]), host), .ok)
                } else {
                    XCTAssertEqual(generation, 2)
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: 1, generation: 1)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .invalidNavigation)
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: 1, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .ok)
                }
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1,
            identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { settled }
        XCTAssertEqual(generations, [1, 2])
        XCTAssertGreaterThan(safeAreas[1], safeAreas[0])
        XCTAssertFalse(owner.controller.isNavigationBarHidden)
        XCTAssertNil(host.registry[11], "Route chrome never creates a placeholder UIView")
        XCTAssertTrue(host.nativeAppBar(11) === owner.controller.topViewController?.navigationItem)
        let originalItem = host.nativeAppBar(11)
        XCTAssertEqual(apply(batch([node(12, type: "AppBar"), insert(parent: 10, child: 12, index: 1)]), host), .invalidNavigation)
        XCTAssertNil(host.nativeAppBar(12))
        XCTAssertTrue(host.nativeAppBar(11) === originalItem)
        XCTAssertEqual(apply(batch([node(13, type: "AppBar")]), host), .invalidNavigation)
        XCTAssertNil(host.nativeAppBar(13))

        owner.configureAppBars([10: 11], directions: [10: 0])
        XCTAssertEqual(owner.controller.navigationBar.semanticContentAttribute, .forceRightToLeft)
        if #available(iOS 17.0, *) {
            XCTAssertEqual(owner.controller.traitCollection.layoutDirection, .rightToLeft,
                           "Compact bar placement and native hit regions need the same direction")
        }
        XCTAssertTrue(host.nativeAppBar(11) === originalItem)
        owner.configureAppBars([10: 11], directions: [10: 1])
        XCTAssertEqual(owner.controller.navigationBar.semanticContentAttribute, .forceLeftToRight)
        if #available(iOS 17.0, *) {
            XCTAssertEqual(owner.controller.traitCollection.layoutDirection, .leftToRight)
        }
        XCTAssertTrue(host.nativeAppBar(11) === originalItem)

        // UIKit search temporarily hides route chrome. An unchanged AppBar
        // projection must not replay route visibility over that interaction.
        owner.controller.setNavigationBarHidden(true, animated: false)
        owner.configureAppBars([10: 11], directions: [10: 1])
        XCTAssertTrue(owner.controller.isNavigationBarHidden,
                      "Unrelated publication must preserve UIKit-owned search visibility")
        owner.configureAppBars([:], directions: [:])
        if #available(iOS 17.0, *) {
            XCTAssertFalse(owner.controller.traitOverrides.contains(UITraitLayoutDirection.self),
                           "Removing the directed AppBar restores the inherited native direction")
        }
        owner.configureAppBars([10: 11], directions: [10: 1])
        XCTAssertFalse(owner.controller.isNavigationBarHidden,
                       "A genuine AppBar attachment still establishes route chrome")
    }

    func testRouteContentScrollAssociationSurvivesPopAcknowledgement() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        var identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var root: UInt64 = 10
        var presentation: UInt64 = 1
        var generation: UInt64?
        var settled = false
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                generation = nil
                if host.nativeAppBar(root + 1) == nil {
                    let scrollType = presentation == 1 ? "UIScrollView" : "NativelyTextView"
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(root + 1, type: "AppBar"), self.insert(parent: root, child: root + 1),
                        self.node(root + 2, type: scrollType), self.insert(parent: root, child: root + 2, index: 1),
                        self.contentScrollProperty(root + 2)
                    ]), host), .ok)
                } else if measured > 1 {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: presentation, generation: measured)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .ok)
                }
            }
        }
        for index in 0..<2 {
            presentation = UInt64(index + 1)
            root = presentation * 10
            settled = false
            identity = NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            let page = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: root, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(root), command(NativelyNavigationCommand(action: 1,
                identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: page)]))]), host), .ok)
            wait { settled }
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
                identity: identity, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
            let scroll = try XCTUnwrap(host.registry[root + 2] as? UIScrollView)
            XCTAssertTrue(owner.controller.topViewController?.contentScrollView(for: .top) === scroll)
            XCTAssertEqual(scroll.contentInsetAdjustmentBehavior, .automatic)
            let route = try XCTUnwrap(owner.controller.topViewController)
            let bar = root + 1
            XCTAssertEqual(apply(batch([barProperty(bar, "appBarPaint", .stringValue("[1,0,null,null]"))]), host), .ok)
            XCTAssertTrue(route.contentScrollView(for: .top) === scroll)
            let transparent = try XCTUnwrap(route.navigationItem.standardAppearance)
            XCTAssertNil(transparent.backgroundEffect)
            XCTAssertEqual(transparent.backgroundColor?.cgColor.alpha ?? 0, 0)
            if #available(iOS 26, *) {
                XCTAssertTrue(scroll.topEdgeEffect.isHidden)
                XCTAssertFalse(scroll.bottomEdgeEffect.isHidden)
            }
            XCTAssertEqual(apply(batch([barProperty(bar, "appBarPaint", .nullValue)]), host), .ok)
            if #available(iOS 26, *) { XCTAssertFalse(scroll.topEdgeEffect.isHidden) }
            XCTAssertFalse(try XCTUnwrap(owner.controller.delegate).responds(to:
                #selector(UINavigationControllerDelegate.navigationController(_:animationControllerFor:from:to:))))
            for appearance in [UIUserInterfaceStyle.light, .dark] {
                let traits = UITraitCollection(userInterfaceStyle: appearance)
                let background = try XCTUnwrap(route.view.backgroundColor).resolvedColor(with: traits)
                XCTAssertEqual(background, UIColor.systemBackground.resolvedColor(with: traits))
                XCTAssertEqual(background.cgColor.alpha, 1)
            }
            let content = try XCTUnwrap(host.registry[root])
            XCTAssertTrue(content.superview === route.view)
            content.backgroundColor = .systemRed
            XCTAssertEqual(content.backgroundColor, .systemRed)
            XCTAssertEqual(route.view.backgroundColor, .systemBackground)
            content.backgroundColor = nil
            XCTAssertEqual(route.view.backgroundColor, .systemBackground)
        }

        let first = owner.controller.viewControllers[0]
        let second = owner.controller.viewControllers[1]
        XCTAssertTrue(first.contentScrollView(for: .top) === host.registry[12])
        let editor = try XCTUnwrap(host.registry[22] as? NativelyTextView)
        XCTAssertTrue(second.contentScrollView(for: .top) === editor)

        XCTAssertEqual(apply(batch([contentScrollProperty(22, clear: true)]), host), .ok)
        XCTAssertFalse(second.contentScrollView(for: .top) === editor)
        XCTAssertEqual(editor.contentInsetAdjustmentBehavior, .never)
        XCTAssertTrue(host.registry[22] === editor)
        XCTAssertEqual(apply(batch([contentScrollProperty(22)]), host), .ok)
        XCTAssertTrue(second.contentScrollView(for: .top) === editor)
        XCTAssertEqual(editor.contentInsetAdjustmentBehavior, .automatic)

        settled = false
        owner.controller.popViewController(animated: true)
        wait { settled }
        let pop = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 2, revision: 2)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: pop, outcome: 0, actualRevision: 3))]), host), .ok)
        XCTAssertTrue(first.contentScrollView(for: .top) === host.registry[12])
        XCTAssertNil(host.registry[20]?.superview)
    }

    func testIncomingChromeIsConfiguredBeforePushIncludingGenuineNoBarPages() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        var identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var root: UInt64 = 10
        var generation: UInt64 = 0
        var hasBar = true
        var settled = false
        var priorControllers: [UIViewController] = []
        var provisionalCount = 0
        var authoritativeCount = 0
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
                if bytes[2] == 4 { settled = true }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1 {
                    provisionalCount += 1
                    XCTAssertEqual(owner.controller.viewControllers, priorControllers)
                    XCTAssertNil(host.registry[root]?.superview)
                    if hasBar {
                        XCTAssertEqual(self.apply(self.batch([
                            self.node(root + 1, type: "AppBar"), self.insert(parent: root, child: root + 1)
                        ]), host), .ok)
                        let item = host.nativeAppBar(root + 1)
                        XCTAssertNotNil(item)
                        XCTAssertFalse(priorControllers.contains { $0.navigationItem === item })
                    }
                } else {
                    authoritativeCount += 1
                    XCTAssertEqual(generation, 2)
                    XCTAssertEqual(owner.controller.viewControllers.count, priorControllers.count + 1)
                    XCTAssertEqual(owner.controller.isNavigationBarHidden, !hasBar,
                        "willShow must already see the destination's actual bar intent")
                    if hasBar {
                        XCTAssertTrue(owner.controller.topViewController?.navigationItem === host.nativeAppBar(root + 1))
                    }
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: presentation, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .ok)
                }
            }
        }

        // Visible -> visible, visible -> hidden, and hidden -> visible use
        // the same preparation contract without guessing the outgoing intent.
        for (index, bar) in [true, true, false, true].enumerated() {
            hasBar = bar
            presentation = UInt64(index + 1)
            root = presentation * 10
            identity = NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            priorControllers = owner.controller.viewControllers
            settled = false
            let page = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: root, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(root), command(NativelyNavigationCommand(action: 1,
                identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: page)]))]), host), .ok)
            wait { settled }
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
                identity: identity, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
            XCTAssertEqual(owner.controller.isNavigationBarHidden, !hasBar)
        }
        XCTAssertEqual(provisionalCount, 4)
        XCTAssertEqual(authoritativeCount, 4)
    }

    private func contentScrollProperty(_ id: UInt64, clear: Bool = false) -> Data {
        var bytes = Data([7])
        put(id, &bytes)
        let name = Data("contentScrollView".utf8)
        put(UInt16(name.count), &bytes)
        bytes.append(name)
        bytes.append(contentsOf: clear ? [0] : [1, 1])
        return bytes
    }

    func testZeroEditPreparationSettlesWithoutReplacingPageAndReplaysEvidence() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        let initial = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var generation: UInt64?
        var events: [Data] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                events.append(bytes)
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: initial,
                        presentation: 1, generation: measured)),
                    self.command(NativelyNavigationCommand(action: 3, identity: initial))
                ]), host), .ok)
            }
        }
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 1,
            identity: initial, edits: []))]), host), .invalidNavigation,
            "A zero-edit prepare cannot create the initial native page")
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1,
            identity: initial, edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: page)]))]), host), .ok)
        wait { events.contains { $0[2] == 4 } }
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: initial, outcome: 0, actualRevision: 1))]), host), .ok)

        let original = try XCTUnwrap(owner.controller.topViewController)
        let zero = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 3, revision: 1)
        events.removeAll()
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 1, identity: zero, edits: []))]), host), .ok)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 3, identity: zero))]), host), .ok)
        XCTAssertEqual(events.map { $0[2] }, [3, 4])
        XCTAssertTrue(owner.controller.topViewController === original)
        XCTAssertEqual(owner.ownedRoots, [10])

        let terminal = events[1]
        events.removeAll()
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 5, identity: zero))]), host), .ok)
        XCTAssertEqual(events.map { $0[2] }, [7, 4])
        XCTAssertEqual(events[1], terminal)

        events.removeAll()
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: zero, outcome: 0, actualRevision: 2))]), host), .ok)
        XCTAssertEqual(events.map { $0[2] }, [5])
        let release = events[0]
        events.removeAll()
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 5, identity: zero))]), host), .ok)
        XCTAssertEqual(events.map { $0[2] }, [7, 4, 5])
        XCTAssertEqual(events[1], terminal)
        XCTAssertEqual(events[2], release)
        XCTAssertTrue(owner.controller.topViewController === original)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 1,
            identity: NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 5, revision: 1),
            edits: []))]), host), .invalidNavigation,
            "A stale base revision cannot reuse the retained projection")
    }

    func testScopedRetirementReleasesCommittedPageBeforeProof() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        let id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1,
            root: 10, presenter: 0, kind: 0)
        var tags: [UInt8] = []
        var generation: UInt64?
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                tags.append(bytes[2])
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id,
                        presentation: 1, generation: measured)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1,
            identity: id, edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)]))]), host), .ok)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: id, outcome: 0, actualRevision: 1))]), host), .ok)
        XCTAssertEqual(owner.ownedRoots, [10])
        XCTAssertNotNil(host.registry[10]?.superview)

        tags.removeAll()
        let retireID = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 3, revision: 1)
        let retire = command(NativelyNavigationCommand(action: 6, identity: retireID))
        XCTAssertEqual(apply(batch([retire]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 8 }.count, 1)
        XCTAssertNil(host.pageNavigators[9])
        XCTAssertNil(owner.controller.parent)
        XCTAssertNil(host.registry[10]?.superview)
        XCTAssertEqual(apply(batch([retire]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 8 }.count, 2)
    }

    func testScopedRetirementReleasesOnlyMatchingContainerAndReplaysProof() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let first = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        let sibling = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 11)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var releases: [Data] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" && bytes.count > 2 && bytes[2] == 8 { releases.append(bytes) }
        }
        let id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let retire = command(NativelyNavigationCommand(action: 6, identity: id))
        XCTAssertEqual(apply(batch([retire]), host), .ok)
        XCTAssertNil(host.pageNavigators[9])
        XCTAssertTrue(host.pageNavigators[11] === sibling)
        XCTAssertNil(first.controller.parent)
        XCTAssertTrue(sibling.controller.parent === parent)
        XCTAssertEqual(releases.count, 1)
        XCTAssertEqual(apply(batch([retire]), host), .ok)
        XCTAssertEqual(releases.count, 2)
        XCTAssertEqual(releases[0], releases[1])
    }

    func testVoiceOverEscapeUsesNativePageSettlement() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var generation: UInt64?
        var tags: [UInt8] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                tags.append(bytes[2])
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id, presentation: presentation, generation: measured)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }
        for index in 0..<2 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1,
                identity: id, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6))
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
                identity: id, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
            tags.removeAll()
        }

        let detail = try XCTUnwrap(owner.controller.topViewController)
        XCTAssertTrue(detail.accessibilityPerformEscape(), "The top no-chrome page must admit VoiceOver Back")
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1, "Escape must settle once through UIKit")
        XCTAssertEqual(owner.controller.viewControllers.count, 1)
        XCTAssertFalse(detail.accessibilityPerformEscape(), "The departing route cannot pop another page")
        let nativeID = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 2, revision: 2)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: nativeID, outcome: 0, actualRevision: 3))]), host), .ok)
        XCTAssertFalse(try XCTUnwrap(owner.controller.topViewController).accessibilityPerformEscape(),
                       "VoiceOver Back at the root must not remove the initial route")
    }

    func testFirstPrepareActivatesOnlyAfterWholeBatchValidation() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        XCTAssertEqual(apply(batch([node(9)]), host), .ok)
        XCTAssertEqual(host.mountContentRoot(9), .ok)
        defer { host.reset(); window.isHidden = true }
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        func prepare(_ epoch: UInt64) -> NativelyNavigationCommand {
            NativelyNavigationCommand(action: 1,
                identity: NativelyNavigationIdentity(epoch: epoch, navigator: 9, transaction: 1, revision: 0),
                edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)])
        }
        let valid = command(prepare(host.navigationEpoch))
        var invalid = Data([2]); put(UInt64(999), &invalid)
        XCTAssertEqual(apply(batch([node(10), valid, invalid]), host), .unknownNodeId)
        XCTAssertTrue(host.pageNavigators.isEmpty)
        XCTAssertNil(host.registry[10])
        XCTAssertTrue(parent.children.isEmpty)
        XCTAssertEqual(apply(batch([node(10), command(prepare(host.navigationEpoch + 1))]), host), .invalidNavigation)
        XCTAssertTrue(parent.children.isEmpty)
        XCTAssertEqual(apply(batch([node(10), valid]), host), .ok)
        let owner = try XCTUnwrap(host.pageNavigators[9])
        XCTAssertTrue(owner.controller.parent === parent)
        XCTAssertEqual(apply(batch([valid]), host), .ok)
        XCTAssertTrue(host.pageNavigators[9] === owner)
        XCTAssertEqual(parent.children.count, 1)
        host.reset()
        XCTAssertTrue(host.pageNavigators.isEmpty)
        XCTAssertTrue(parent.children.isEmpty)
    }

    func testFirstPrepareAdmitsCompletePageHierarchy() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        XCTAssertEqual(apply(batch([node(9)]), host), .ok)
        XCTAssertEqual(host.mountContentRoot(9), .ok)
        defer { host.reset(); window.isHidden = true }

        let routes = [
            NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0),
            NativelyNavigationPresentation(lifetime: 2, presentation: 2, root: 20, presenter: 0, kind: 0),
        ]
        let identity = NativelyNavigationIdentity(epoch: host.navigationEpoch, navigator: 9,
            transaction: 1, revision: 0)
        let prepare = NativelyNavigationCommand(action: 1, identity: identity,
            edits: routes.enumerated().map { index, route in
                NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)
            })

        XCTAssertEqual(apply(batch([node(10), node(20), command(prepare)]), host), .ok)
        let owner = try XCTUnwrap(host.pageNavigators[9])
        XCTAssertEqual(owner.ownedRoots, Set([10, 20]))
        XCTAssertTrue(owner.controller.parent === parent)
    }

    func testInitialDidShowBeforePreparationBeginSettlesAndAdmitsNextPush() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var generation: UInt64?
        var tags: [UInt8] = []
        var injectedEarlyDidShow = false
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" {
                tags.append(payload[2])
                if payload[2] == 2 {
                    presentation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[39 + $1]) << ($1 * 8) }
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                if !injectedEarlyDidShow {
                    injectedEarlyDidShow = true
                    let incoming = owner.controller.topViewController!
                    owner.navigationController(owner.controller, didShow: incoming, animated: false)
                    XCTAssertFalse(tags.contains(4), "An early didShow must wait for route readiness")
                }
                var controls = [self.command(NativelyNavigationCommand(action: 2,
                    identity: id, presentation: presentation, generation: measured))]
                if id.transaction != 7 || presentation == 6 {
                    controls.append(self.command(NativelyNavigationCommand(action: 3, identity: id)))
                }
                XCTAssertEqual(self.apply(self.batch(controls), host), .ok)
                if id.transaction == 1 {
                    let pendingShow = Mirror(reflecting: owner).children
                        .first { $0.label == "initialPageShownBeforeBegin" }?.value
                    XCTAssertEqual(pendingShow as? UInt64, id.transaction,
                        "An early didShow must remain pending until content layout actually begins the transaction")
                }
            }
        }
        for index in 0..<2 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1,
                identity: id, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6))
            XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
                identity: id, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
            XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
        }
        XCTAssertTrue(injectedEarlyDidShow)
        XCTAssertEqual(owner.controller.viewControllers.count, 2)
        // UIKit may re-show a contained controller after a sibling is removed
        // without changing this Navigator's stack. That callback must not
        // consume a native Back slot or fault the next Dart pop.
        owner.navigationController(owner.controller,
            willShow: try XCTUnwrap(owner.controller.topViewController), animated: false)
        let pop = NativelyNavigationCommand(action: 1,
            identity: NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: 5, revision: 2),
            edits: [NativelyNavigationEdit(kind: 0, index: 1,
                lifetime: 2, oldPresentation: 2)])
        XCTAssertNotNil(try owner.projectPreparation(pop,
            rootAvailable: { host.registry[$0] != nil },
            rootUnowned: { host.registry[$0]?.superview == nil }))

        XCTAssertEqual(apply(batch([node(30), node(40)]), host), .ok)
        let store = NativelyNavigationPresentation(lifetime: 3, presentation: 3,
            root: 30, presenter: 0, kind: 0)
        let product = NativelyNavigationPresentation(lifetime: 4, presentation: 4,
            root: 40, presenter: 0, kind: 0)
        let replace = NativelyNavigationCommand(action: 1,
            identity: NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: 5, revision: 2), edits: [
                NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2),
                NativelyNavigationEdit(kind: 1, index: 1, incoming: store)
            ])
        XCTAssertEqual(try owner.projectPreparation(replace,
            rootAvailable: { host.registry[$0] != nil },
            rootUnowned: { host.registry[$0]?.superview == nil }),
            [NativelyNavigationPresentation(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0), store])

        let go = NativelyNavigationCommand(action: 1,
            identity: NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: 5, revision: 2), edits: [
                NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2),
                NativelyNavigationEdit(kind: 0, index: 0, lifetime: 1, oldPresentation: 1),
                NativelyNavigationEdit(kind: 1, index: 0, incoming: store),
                NativelyNavigationEdit(kind: 1, index: 1, incoming: product)
            ])
        XCTAssertEqual(try owner.projectPreparation(go,
            rootAvailable: { host.registry[$0] != nil },
            rootUnowned: { host.registry[$0]?.superview == nil }), [store, product])

        XCTAssertEqual(apply(batch([node(70), node(80)]), host), .ok)
        let premium = NativelyNavigationPresentation(lifetime: 7, presentation: 7,
            root: 70, presenter: 0, kind: 0)
        let buy = NativelyNavigationPresentation(lifetime: 8, presentation: 8,
            root: 80, presenter: 7, kind: 2)
        let pageAndSheet = NativelyNavigationCommand(action: 1,
            identity: replace.identity, edits: [
                NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2),
                NativelyNavigationEdit(kind: 1, index: 1, incoming: premium),
                NativelyNavigationEdit(kind: 1, index: 2, incoming: buy)
            ])
        XCTAssertEqual(try owner.projectPreparation(pageAndSheet,
            rootAvailable: { host.registry[$0] != nil },
            rootUnowned: { host.registry[$0]?.superview == nil }),
            [NativelyNavigationPresentation(lifetime: 1, presentation: 1,
                root: 10, presenter: 0, kind: 0), premium, buy])

        id = replace.identity
        presentation = store.presentation
        tags.removeAll()
        XCTAssertEqual(apply(batch([command(replace)]), host), .ok)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertEqual(owner.controller.viewControllers.count, 2)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: id, outcome: 0, actualRevision: 3))]), host), .ok)

        let nextStore = NativelyNavigationPresentation(lifetime: 5, presentation: 5,
            root: 50, presenter: 0, kind: 0)
        let nextProduct = NativelyNavigationPresentation(lifetime: 6, presentation: 6,
            root: 60, presenter: 0, kind: 0)
        XCTAssertEqual(apply(batch([node(50), node(60)]), host), .ok)
        let goAfterReplace = NativelyNavigationCommand(action: 1,
            identity: NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: 7, revision: 3), edits: [
                NativelyNavigationEdit(kind: 0, index: 1, lifetime: 3, oldPresentation: 3),
                NativelyNavigationEdit(kind: 0, index: 0, lifetime: 1, oldPresentation: 1),
                NativelyNavigationEdit(kind: 1, index: 0, incoming: nextStore),
                NativelyNavigationEdit(kind: 1, index: 1, incoming: nextProduct)
            ])
        id = goAfterReplace.identity
        presentation = nextStore.presentation
        tags.removeAll()
        XCTAssertEqual(apply(batch([command(goAfterReplace)]), host), .ok)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertEqual(owner.controller.viewControllers.count, 2)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: id, outcome: 0, actualRevision: 4))]), host), .ok)
    }

    func testSuffixRemovalRetainsDestinationAndSettlesOnce() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var tags: [UInt8] = []
        var generation: UInt64?
        var presentation: UInt64 = 1
        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                tags.append(bytes[2])
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id, presentation: presentation, generation: measured)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }
        for index in 0..<3 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1, identity: id,
                edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6))
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
                outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
        }
        let destination = owner.controller.viewControllers.first
        let content = host.registry[10]
        tags.removeAll(); generation = nil
        id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 7, revision: 3)
        let prepare = NativelyNavigationCommand(action: 1, identity: id, edits: [
            NativelyNavigationEdit(kind: 0, index: 2, lifetime: 3, oldPresentation: 3),
            NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2)
        ])
        XCTAssertEqual(apply(batch([command(prepare)]), host), .ok)
        XCTAssertEqual(owner.controller.viewControllers.count, 3, "Preparation must not remove pages")
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 3, identity: id))]), host), .ok)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertTrue(owner.controller.topViewController === destination)
        XCTAssertTrue(host.registry[10] === content)
        XCTAssertEqual(owner.ownedRoots, [10, 20, 30], "Exits remain reserved until acknowledgement")
        let ack = NativelyNavigationCommand(action: 4, identity: id, outcome: 0, actualRevision: 4)
        XCTAssertEqual(apply(batch([command(ack)]), host), .ok)
        XCTAssertEqual(owner.ownedRoots, [10])
        XCTAssertNil(host.registry[20]?.superview)
        XCTAssertNil(host.registry[30]?.superview)
        XCTAssertEqual(apply(batch([command(ack)]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
    }

    func testRemovalDuringOwnedSearchOpeningWaitsForDismissalAndSettlesOnce() throws {
        try assertSearchRemovalHandoff(ordering: .alreadyOpening)
    }

    func testRemovalActivatingSearchBetweenPreparationAndBeginOwnsCompletion() throws {
        try assertSearchRemovalHandoff(ordering: .opensBeforeBegin)
    }

    func testRemovalReactivatingSearchAfterPreparedDismissalOwnsNewCompletion() throws {
        try assertSearchRemovalHandoff(ordering: .reopensBeforeBegin)
    }

    func testLateSearchRemovalAssociationLossRollsBackAndRetiredCompletionCannotStartNextTransaction() throws {
        try assertSearchRemovalHandoff(ordering: .opensBeforeBegin, ending: .associationLoss)
    }

    func testLateSearchRemovalTeardownTerminatesPendingHandoff() throws {
        try assertSearchRemovalHandoff(ordering: .opensBeforeBegin, ending: .searchTeardown)
    }

    func testLateSearchRemovalOwnerCloseRetiresPendingCompletion() throws {
        try assertSearchRemovalHandoff(ordering: .opensBeforeBegin, ending: .ownerClose)
    }

    func testLateSearchRemovalRefusedCompletionRollsBackInsteadOfWaitingForever() throws {
        try assertSearchRemovalHandoff(ordering: .opensBeforeBegin, ending: .refusedCompletion)
    }

    private enum SearchRemovalOrdering { case alreadyOpening, opensBeforeBegin, reopensBeforeBegin }
    private enum SearchRemovalEnding { case success, associationLoss, searchTeardown, ownerClose, refusedCompletion }

    private func assertSearchRemovalHandoff(ordering: SearchRemovalOrdering,
                                            ending: SearchRemovalEnding = .success) throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded(); host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var tags: [UInt8] = []
        var generation: UInt64?
        var presentation: UInt64 = 1
        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, bytes in
            if name == "navigation" {
                tags.append(bytes[2])
                if bytes[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(bytes[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let measured = generation {
                guard measured > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id, presentation: presentation, generation: measured)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }
        for index in 0..<3 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1, identity: id,
                edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6))
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
                outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
        }
        let destination = owner.controller.viewControllers.first
        let intermediate = owner.controller.viewControllers[1]
        let content = host.registry[10]
        tags.removeAll(); generation = nil
        id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 7, revision: 3)
        XCTAssertEqual(apply(batch([
            node(31, type: "AppBar"), insert(parent: 30, child: 31),
            node(32, type: "AppBarSearch"), insert(parent: 31, child: 32), node(33),
            barProperty(31, "searchNode", .intValue(32)),
            barProperty(32, "resultsRoot", .intValue(33))
        ]), host), .ok)
        let search = try XCTUnwrap(host.nativeView(32) as? NativelyAppBarSearch)
        let departing = try XCTUnwrap(owner.controller.topViewController)
        XCTAssertTrue(search.page === departing)
        // Package tests have no UIApplication scene. Model only the public
        // completion boundary; the scene-backed Dart XCUITest covers UIKit.
        let nativeSearch = SearchRemovalController(searchResultsController: search.results)
        nativeSearch.delegate = search
        search.controller = nativeSearch
        departing.navigationItem.searchController = nativeSearch
        nativeSearch.isActive = ordering != .opensBeforeBegin
        var transition = SearchRemovalTransition(from: departing, to: nativeSearch)
        if nativeSearch.isActive { nativeSearch.pendingTransition = transition }
        let searchResults = search.results
        let prepare = NativelyNavigationCommand(action: 1, identity: id, edits: [
            NativelyNavigationEdit(kind: 0, index: 2, lifetime: 3, oldPresentation: 3),
            NativelyNavigationEdit(kind: 0, index: 1, lifetime: 2, oldPresentation: 2)
        ])
        XCTAssertEqual(apply(batch([command(prepare)]), host), .ok)
        XCTAssertEqual(owner.controller.viewControllers.count, 3, "Preparation must not remove pages")
        XCTAssertTrue(transition.completions.isEmpty, "Dismissal must not start inside the PREPARE commit")

        var preparedTransition: SearchRemovalTransition?
        if ordering == .reopensBeforeBegin {
            wait { transition.completions.count == 1 }
            nativeSearch.pendingTransition = nil
            transition.finish(cancelled: false)
            XCTAssertFalse(nativeSearch.isActive)
            XCTAssertFalse(tags.contains(3), "Finishing preparation dismissal cannot substitute for BEGIN")
            preparedTransition = transition
            transition = SearchRemovalTransition(from: departing, to: nativeSearch)
        }
        nativeSearch.isActive = true
        nativeSearch.pendingTransition = transition
        transition.acceptsCompletion = ending != .refusedCompletion
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 3, identity: id))]), host), .ok)
        XCTAssertFalse(tags.contains(3), "BEGIN is accepted but not started inside the search transition")

        if ending == .refusedCompletion {
            wait { tags.contains(4) || tags.contains(6) }
        } else {
            wait { transition.completions.count == 1 }
            XCTAssertFalse(tags.contains(3), "Only UIKit completion can release removal")
            XCTAssertFalse(applying, "Completion registration must occur outside the originating commit")
            preparedTransition?.finish(cancelled: false)
            XCTAssertFalse(tags.contains(3), "Retired preparation completion cannot release the new opening")
            switch ending {
            case .associationLoss: departing.navigationItem.searchController = nil
            case .searchTeardown: search.teardown()
            case .ownerClose:
                owner.close()
                nativeSearch.pendingTransition = nil
                transition.finish(cancelled: true)
                transition.finish(cancelled: false)
                XCTAssertFalse(tags.contains(3))
                XCTAssertFalse(tags.contains(4))
                XCTAssertNil(host.pageNavigators[9])
                return
            default: break
            }
            nativeSearch.pendingTransition = nil
            transition.finish(cancelled: true)
        }

        if ending != .success {
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6), "An attributable handoff failure uses existing rollback")
            XCTAssertFalse(tags.contains(3), "Failure must not begin removal")
            XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
            XCTAssertTrue(owner.controller.topViewController === departing)
            XCTAssertEqual(Set(owner.ownedRoots), Set([10, 20, 30]))
            let failedAck = NativelyNavigationCommand(action: 4, identity: id, outcome: 2, actualRevision: 3)
            XCTAssertEqual(apply(batch([command(failedAck)]), host), .ok)
            transition.finish(cancelled: false)
            XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
            guard ending == .associationLoss else { return }

            // A subsequent accepted transaction on the same route cannot be
            // released by the retired native completion.
            search.attach(to: departing)
            departing.navigationItem.searchController = nativeSearch
            nativeSearch.isActive = true
            let replacement = SearchRemovalTransition(from: departing, to: nativeSearch)
            nativeSearch.pendingTransition = replacement
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 9, revision: 3)
            tags.removeAll()
            let retry = NativelyNavigationCommand(action: 1, identity: id, edits: prepare.edits)
            XCTAssertEqual(apply(batch([command(retry)]), host), .ok)
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 3, identity: id))]), host), .ok)
            wait { replacement.completions.count == 1 }
            transition.finish(cancelled: false)
            XCTAssertFalse(tags.contains(3))
            XCTAssertFalse(tags.contains(4))
            nativeSearch.pendingTransition = nil
            replacement.finish(cancelled: false)
        }
        wait { tags.contains(4) || tags.contains(6) }
        transition.finish(cancelled: false)
        preparedTransition?.finish(cancelled: false)
        XCTAssertFalse(tags.contains(6))
        XCTAssertNil(search.controller.presentingViewController)
        XCTAssertFalse(search.controller.isActive)
        XCTAssertTrue(search.results === searchResults)
        XCTAssertEqual(tags.filter { $0 == 3 }.count, 1)
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertTrue(owner.controller.topViewController === destination)
        XCTAssertTrue(host.registry[10] === content)
        XCTAssertEqual(Set(owner.ownedRoots), Set([10, 20, 30]), "Exits remain reserved until acknowledgement")
        wait {
            departing.parent == nil && departing.viewIfLoaded?.window == nil &&
                intermediate.parent == nil && intermediate.viewIfLoaded?.window == nil
        }
        // Dart unmounts departing controls before acknowledging their route.
        // Their registry entries must not request reattachment after release.
        func detach(_ parent: UInt64, _ child: UInt64) -> Data {
            var bytes = Data([5]); put(parent, &bytes); put(child, &bytes); return bytes
        }
        func delete(_ id: UInt64) -> Data {
            var bytes = Data([2]); put(id, &bytes); return bytes
        }
        let ack = NativelyNavigationCommand(action: 4, identity: id, outcome: 0, actualRevision: 4)
        XCTAssertEqual(apply(batch([
            detach(31, 32), delete(32), detach(30, 31), delete(31), delete(33), command(ack)
        ]), host), .ok)
        XCTAssertEqual(owner.ownedRoots, [10])
        XCTAssertNil(host.registry[20]?.superview)
        XCTAssertNil(host.registry[30]?.superview)
        XCTAssertEqual(apply(batch([command(ack)]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
    }

    func testNavigationEventRegistrationDoesNotInstallGestureHandler() throws {
        let host = NativelyIosHost()
        func registration(_ opcode: UInt8) -> Data {
            var bytes = Data([opcode]); put(UInt64(9), &bytes)
            let name = Data("navigation".utf8)
            put(UInt16(name.count), &bytes); bytes.append(name)
            return bytes
        }
        XCTAssertEqual(apply(batch([node(9), registration(8)]), host), .ok)
        let view = try XCTUnwrap(host.registry[9])
        XCTAssertTrue(view.gestureRecognizers?.isEmpty ?? true)
        XCTAssertEqual(apply(batch([registration(9)]), host), .ok)
        XCTAssertTrue(view.gestureRecognizers?.isEmpty ?? true)
        host.reset()
    }

    func testSessionEpochAdvancesAcrossResetAndHostReplacement() {
        let host = NativelyIosHost()
        let first = host.navigationEpoch
        XCTAssertGreaterThan(first, 0)
        XCTAssertEqual(host.navigationEpoch, first)
        host.reset()
        XCTAssertGreaterThan(host.navigationEpoch, first)
        let replacement = NativelyIosHost()
        XCTAssertGreaterThan(replacement.navigationEpoch, host.navigationEpoch)
        XCTAssertEqual(natively_ios_navigation_epoch(), NativelyIosHost.shared.navigationEpoch)
    }

    private func hostedEvent(_ id: UInt64, _ name: String, registered: Bool) -> Data {
        var bytes = Data([registered ? 8 : 9])
        put(id, &bytes)
        let encoded = Data(name.utf8)
        put(UInt16(encoded.count), &bytes)
        bytes.append(encoded)
        return bytes
    }

    private func hostedRelation(_ opcode: UInt8, parent: UInt64, child: UInt64, index: UInt32? = nil) -> Data {
        var bytes = Data([opcode])
        put(parent, &bytes)
        put(child, &bytes)
        if let index { put(index, &bytes) }
        return bytes
    }

    private func hostedDeletion(_ id: UInt64) -> Data {
        var bytes = Data([2])
        put(id, &bytes)
        return bytes
    }

    private func put<T: FixedWidthInteger>(_ value: T, _ bytes: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
    }
    private func batch(_ bodies: [Data]) -> Data {
        var bytes = Data()
        put(UInt32(0x5654414e), &bytes); put(UInt32(NativelyWireDecoder.abiVersion), &bytes)
        put(UInt32(bodies.count), &bytes); put(UInt32(bodies.reduce(0) { $0 + $1.count }), &bytes)
        bodies.forEach { bytes.append($0) }; return bytes
    }
    private func command(_ command: NativelyNavigationCommand) -> Data {
        var body = Data()
        let id = command.identity
        for value in [id.epoch, id.navigator, id.transaction, id.revision] { put(value, &body) }
        if command.action == 1 {
            put(UInt16(command.edits.count), &body)
            for edit in command.edits {
                put(edit.kind, &body); put(edit.index, &body)
                if edit.kind == 0 { put(edit.lifetime, &body); put(edit.oldPresentation, &body) }
                else if let p = edit.incoming {
                    for value in [p.lifetime, p.presentation, p.root, p.presenter] { put(value, &body) }
                    put(p.kind, &body)
                }
            }
        } else if command.action == 2 { put(command.presentation, &body); put(command.generation, &body) }
        else if command.action == 4 { put(command.outcome, &body); put(command.actualRevision, &body) }
        var bytes = Data([0x0c, command.action]); put(UInt32(body.count), &bytes); bytes.append(body); return bytes
    }
    private func node(_ id: UInt64, type: String = "UIView") -> Data {
        var bytes = Data([1]); put(id, &bytes)
        let name = Data(type.utf8); put(UInt16(name.count), &bytes); bytes.append(name)
        return bytes
    }
    private func insert(parent: UInt64, child: UInt64, index: UInt32 = 0) -> Data {
        var bytes = Data([3])
        put(parent, &bytes); put(child, &bytes); put(index, &bytes)
        return bytes
    }
    private var applying = false
    private func apply(_ bytes: Data, _ host: NativelyIosHost) -> NativelyWireError {
        XCTAssertFalse(applying, "Native preparation must not reenter a mutation commit")
        applying = true
        defer { applying = false }
        return bytes.withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
    private func wait(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) {
        let end = Date().addingTimeInterval(4)
        while !condition() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertTrue(condition(), file: file, line: line)
    }
    func testPresentationOwnerIsExplicitAndCannotChangeWhileRegistered() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        parent.loadViewIfNeeded()
        XCTAssertThrowsError(try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9))
        XCTAssertTrue(host.pageNavigators.isEmpty)
        XCTAssertTrue(parent.children.isEmpty)
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        XCTAssertThrowsError(try NativelyPageNavigation(host: host, container: UIView(), epoch: 1, navigator: 9))
        XCTAssertTrue(host.pageNavigators.isEmpty)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        XCTAssertTrue(owner.controller.parent === parent)
        XCTAssertEqual(host.setPresentationController(nil), .invalidNavigation)
        XCTAssertEqual(host.setPresentationController(UIViewController()), .invalidNavigation)
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        host.reset()
        XCTAssertNil(owner.controller.parent)
        XCTAssertTrue(host.presentationController === parent)
        XCTAssertEqual(host.setPresentationController(nil), .ok)
    }

    func testProductionPagePreparationCommitAndNativePop() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let parent = UIViewController()
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(apply(batch([node(90)]), host), .ok)
        let applicationContent = try XCTUnwrap(host.registry[90])
        XCTAssertEqual(host.mountContentRoot(90), .ok)
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var generation: UInt64?
        var latestMetrics: Data?
        var withholdReadiness = false
        var tags: [UInt8] = []
        func assertRootMountRejected(_ root: UInt64, file: StaticString = #filePath, line: UInt = #line) {
            guard let content = host.registry[root] else {
                XCTFail("Expected reserved registry content", file: file, line: line)
                return
            }
            let previousParent = content.superview
            let previousTags = tags
            XCTAssertEqual(host.mountContentRoot(root), .invalidParent, file: file, line: line)
            XCTAssertTrue(content.superview === previousParent, file: file, line: line)
            XCTAssertTrue(applicationContent.superview === parent.view, file: file, line: line)
            XCTAssertEqual(tags, previousTags, file: file, line: line)
        }
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" {
                let tag = payload[2]; tags.append(tag)
                if tag == 2 {
                    latestMetrics = payload
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let current = generation {
                guard current > 1 else { return }
                if withholdReadiness { return }
                XCTAssertFalse(self.applying, "The ordinary runtime frame must run after commit returns")
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id, presentation: presentation, generation: current)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }
        for index in 0..<2 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1, identity: id,
                edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            assertRootMountRejected(route.root) // Reserved before UIKit preparation runs.
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6), "Unexpected fault: \(tags)")
            XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
            XCTAssertTrue(tags.contains(2)); XCTAssertTrue(tags.contains(3))
            XCTAssertNotNil(host.registry[route.root]?.superview)
            assertRootMountRejected(route.root) // Attached, but still awaiting acknowledgement.
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
                outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
            assertRootMountRejected(10) // Committed home, including when covered by another page.
            assertRootMountRejected(route.root)
            // A retained container still reports under its preparation identity
            // after acknowledgement; it does not begin another transaction.
            let top = try XCTUnwrap(owner.controller.topViewController)
            let originalBounds = top.view.bounds
            let priorGeneration = generation ?? 0
            tags.removeAll()
            top.view.bounds.size.width = originalBounds.width - 1
            top.view.setNeedsLayout(); top.view.layoutIfNeeded()
            XCTAssertEqual(tags, [2])
            XCTAssertGreaterThan(generation ?? 0, priorGeneration)
            let metricBytes = try XCTUnwrap(latestMetrics)
            for (offset, expected) in [(7, id.epoch), (15, id.navigator), (23, id.transaction), (31, id.revision), (39, presentation)] {
                XCTAssertEqual((0..<8).reduce(UInt64(0)) { $0 | UInt64(metricBytes[offset + $1]) << ($1 * 8) }, expected)
            }
            XCTAssertTrue(host.registry[route.root]?.superview === top.view)
            top.view.bounds = originalBounds
            top.view.setNeedsLayout(); top.view.layoutIfNeeded()
        }
        let popGesture = try XCTUnwrap(owner.controller.interactivePopGestureRecognizer)
        XCTAssertTrue(owner.controller.isNavigationBarHidden)
        let edgeGesture = try XCTUnwrap(owner.edgePopGestureRecognizer,
            "A no-chrome page must admit native Back without an OS or model allowlist")
        XCTAssertTrue(edgeGesture.isEnabled)
        XCTAssertFalse(popGesture.isEnabled, "The fallback has one gesture owner")
        XCTAssertEqual(edgeGesture.name, "NativelyNoChromeEdgePop")
        XCTAssertFalse(owner.gestureRecognizerShouldBegin(edgeGesture),
            "A pan with no horizontal back intent must not begin")
        XCTAssertNil(owner.controller.delegate?.navigationController?(owner.controller, animationControllerFor: .push,
            from: owner.controller.viewControllers[0], to: owner.controller.viewControllers[1]))
        XCTAssertNil(owner.controller.delegate?.navigationController?(owner.controller, animationControllerFor: .pop,
            from: owner.controller.viewControllers[1], to: owner.controller.viewControllers[0]),
            "Programmatic pop keeps UIKit's standard animator")
        if #available(iOS 26.0, *) {
            let contentPop = try XCTUnwrap(owner.controller.interactiveContentPopGestureRecognizer)
            XCTAssertFalse(contentPop.isEnabled)
        }
        // A failed incoming push must restore the identical committed stack.
        let previousTop = owner.controller.topViewController
        let previousContent = host.registry[20]
        withholdReadiness = true
        tags.removeAll()
        id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 5, revision: 2)
        let failedRoute = NativelyNavigationPresentation(lifetime: 3, presentation: 3, root: 30, presenter: 0, kind: 0)
        XCTAssertEqual(apply(batch([node(30), command(NativelyNavigationCommand(action: 1, identity: id,
            edits: [NativelyNavigationEdit(kind: 1, index: 2, incoming: failedRoute)]))]), host), .ok)
        assertRootMountRejected(30)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6)); XCTAssertFalse(tags.contains(3))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertEqual(owner.controller.viewControllers.count, 2)
        XCTAssertTrue(owner.controller.topViewController === previousTop)
        if #available(iOS 26.0, *) {
            let contentPop = try XCTUnwrap(owner.controller.interactiveContentPopGestureRecognizer)
            XCTAssertFalse(contentPop.isEnabled, "No second swipe may begin before rollback acknowledgement")
        }
        XCTAssertTrue(host.registry[20] === previousContent)
        XCTAssertNotNil(previousContent?.window)
        assertRootMountRejected(30) // Rolled back, but release has not been acknowledged.
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
            outcome: 2, actualRevision: 2))]), host), .ok)
        XCTAssertNil(host.registry[30]?.superview)
        XCTAssertEqual(owner.ownedRoots, [10, 20])
        if #available(iOS 26.0, *) {
            let contentPop = try XCTUnwrap(owner.controller.interactiveContentPopGestureRecognizer)
            XCTAssertEqual(contentPop.isEnabled, owner.edgePopGestureRecognizer == nil)
        }
        withholdReadiness = false
        tags.removeAll()
        owner.controller.popViewController(animated: true)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertEqual(tags.filter { $0 == 1 }.count, 1)
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertFalse(tags.contains(6))
        if #available(iOS 26.0, *) {
            let contentPop = try XCTUnwrap(owner.controller.interactiveContentPopGestureRecognizer)
            XCTAssertFalse(contentPop.isEnabled, "An unacknowledged native pop must not admit another swipe")
        }
        let nativeId = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 2, revision: 2)
        assertRootMountRejected(20) // An exiting root cannot become the application root.
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: nativeId,
            outcome: 0, actualRevision: 3))]), host), .ok)
        XCTAssertNil(host.registry[20]?.superview, "Native release must precede Dart disposal")
        XCTAssertNotNil(host.registry[10]?.superview)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: nativeId,
            outcome: 0, actualRevision: 3))]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
        XCTAssertEqual(owner.ownedRoots, [10])
        XCTAssertEqual(owner.controller.viewControllers.count, 1)
        assertRootMountRejected(10)
        // The reservation is lifetime-bound, not a permanent ban on the node ID.
        XCTAssertEqual(host.mountContentRoot(20), .ok)
        XCTAssertTrue(host.registry[20]?.superview === parent.view)
        XCTAssertNil(applicationContent.superview)
        XCTAssertNotNil(host.registry[10]?.superview)

        // A retained page can move horizontally without a layout pass or a new
        // keyboard guide sample. The settled page must publish the docked overlap.
        withholdReadiness = true
        let retained = try XCTUnwrap(owner.viewController(forRoot: 10))
        let keyboard = try XCTUnwrap(parent.view.subviews.compactMap { $0 as? NativelyKeyboardObservation }.first)
        let viewport = parent.view.bounds
        retained.view.transform = CGAffineTransform(translationX: viewport.width, y: 0)
        let docked = CGRect(x: 0, y: viewport.maxY - 200, width: viewport.width, height: 200)
        keyboard.changed?(parent.view.convert(docked, to: nil))
        XCTAssertEqual(host.sampleEnvironment(in: retained.view).viewInsetsBottom, 0)

        tags.removeAll()
        retained.view.transform = .identity
        owner.navigationController(owner.controller, didShow: retained, animated: true)
        XCTAssertEqual(tags, [2])
        let refreshedMetrics = try XCTUnwrap(latestMetrics)
        let bottomInset = refreshedMetrics.withUnsafeBytes {
            // NAV1 metrics embed the NATE v2 environment at byte 55.
            Double(bitPattern: UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: 55 + 120, as: UInt64.self)))
        }
        XCTAssertEqual(bottomInset, 200, accuracy: 0.5)

        owner.navigationController(owner.controller, didShow: retained, animated: true)
        XCTAssertEqual(tags, [2], "An unchanged settled environment must not emit another event")
    }

    /// ADR-0023 (2026-11-17): a Back UIKit accepts after a push settles but
    /// before Dart acknowledges its release is reported at once, and both
    /// transactions' releases then complete.
    func testNativeBackBeforePushReleaseIsReported() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let parent = UIViewController()
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var generation: UInt64?
        var tags: [UInt8] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" {
                let tag = payload[2]; tags.append(tag)
                if tag == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__", let current = generation {
                guard current > 1 else { return }
                generation = nil
                XCTAssertEqual(self.apply(self.batch([
                    self.command(NativelyNavigationCommand(action: 2, identity: id, presentation: presentation, generation: current)),
                    self.command(NativelyNavigationCommand(action: 3, identity: id))
                ]), host), .ok)
            }
        }

        // Home, then a pushed page whose release Dart has not acknowledged yet.
        for index in 0..<2 {
            presentation = UInt64(index + 1)
            id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let route = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(route.root), command(NativelyNavigationCommand(action: 1, identity: id,
                edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: route)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6), "Unexpected fault: \(tags)")
            if index == 0 {
                XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
                    outcome: 0, actualRevision: 1))]), host), .ok)
            }
        }
        let push = id
        XCTAssertEqual(owner.controller.viewControllers.count, 2)
        // The pushed page has an AppBar, as an ordinary Scaffold page does.
        XCTAssertEqual(apply(batch([node(21, type: "AppBar"), insert(parent: 20, child: 21)]), host), .ok)

        // UIKit's Back, before the push's acknowledgement.
        tags.removeAll()
        owner.controller.popViewController(animated: true)
        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6), "Unexpected fault: \(tags)")
        XCTAssertEqual(tags.filter { $0 == 1 }.count, 1, "The accepted Back must be reported")
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertEqual(owner.controller.viewControllers.count, 1)

        // Both releases complete, each once. Dart can send both acknowledgements
        // in one batch; the host must accept them together.
        let back = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 2, revision: 2)
        XCTAssertEqual(apply(batch([
            command(NativelyNavigationCommand(action: 4, identity: push, outcome: 0, actualRevision: 2)),
            command(NativelyNavigationCommand(action: 4, identity: back, outcome: 0, actualRevision: 3)),
        ]), host), .ok)
        // The same acknowledgement twice in one batch is still refused.
        XCTAssertEqual(apply(batch([
            command(NativelyNavigationCommand(action: 4, identity: push, outcome: 0, actualRevision: 2)),
            command(NativelyNavigationCommand(action: 4, identity: push, outcome: 0, actualRevision: 2)),
        ]), host), .invalidNavigation)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 2)
        XCTAssertNil(host.registry[20]?.superview, "The popped page is released")
        XCTAssertEqual(owner.ownedRoots, [10])
        // Dart deletes the released page only after the released event. A batch
        // sent before then still carries its AppBar and must not be refused.
        XCTAssertEqual(apply(batch([node(99)]), host), .ok)
        XCTAssertEqual(apply(batch([node(98)]), host), .ok)
    }

    func testFailedVisibleBarPushRestoresVisibleBar() throws {
        try assertFailedPushRestoresChrome(committedHasBar: true, incomingHasBar: true)
    }

    func testFailedNoBarPushRestoresVisibleBar() throws {
        try assertFailedPushRestoresChrome(committedHasBar: true, incomingHasBar: false)
    }

    func testFailedVisibleBarPushRestoresNoBar() throws {
        try assertFailedPushRestoresChrome(committedHasBar: false, incomingHasBar: true)
    }

    private func assertFailedPushRestoresChrome(committedHasBar: Bool, incomingHasBar: Bool) throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        host.rootView = parent.view
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }

        var identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        var presentation: UInt64 = 1
        var generation: UInt64 = 0
        var hasBar = committedHasBar
        var withholdReadiness = false
        var tags: [UInt8] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" {
                tags.append(payload[2])
                if payload[2] == 2 {
                    generation = (0..<8).reduce(UInt64(0)) { $0 | UInt64(payload[47 + $1]) << ($1 * 8) }
                }
            } else if name == "__natively_runtime_frame__" {
                if generation == 1, hasBar {
                    let root = presentation * 10
                    XCTAssertEqual(self.apply(self.batch([
                        self.node(root + 1, type: "AppBar"), self.insert(parent: root, child: root + 1)
                    ]), host), .ok)
                } else if generation > 1, !withholdReadiness {
                    XCTAssertEqual(self.apply(self.batch([
                        self.command(NativelyNavigationCommand(action: 2, identity: identity,
                            presentation: presentation, generation: generation)),
                        self.command(NativelyNavigationCommand(action: 3, identity: identity))
                    ]), host), .ok)
                }
            }
        }

        for index in 0..<2 {
            presentation = UInt64(index + 1)
            identity = NativelyNavigationIdentity(epoch: 1, navigator: 9,
                transaction: UInt64(index * 2 + 1), revision: UInt64(index))
            tags.removeAll()
            let page = NativelyNavigationPresentation(lifetime: presentation, presentation: presentation,
                root: presentation * 10, presenter: 0, kind: 0)
            XCTAssertEqual(apply(batch([node(page.root), command(NativelyNavigationCommand(action: 1,
                identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: UInt32(index), incoming: page)]))]), host), .ok)
            wait { tags.contains(4) || tags.contains(6) }
            XCTAssertFalse(tags.contains(6))
            XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
                identity: identity, outcome: 0, actualRevision: UInt64(index + 1)))]), host), .ok)
        }

        let retainedControllers = owner.controller.viewControllers
        let retainedContent = try XCTUnwrap(host.registry[20])
        let retainedItem = owner.controller.topViewController?.navigationItem
        presentation = 3
        identity = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 5, revision: 2)
        hasBar = incomingHasBar
        withholdReadiness = true
        tags.removeAll()
        let incoming = NativelyNavigationPresentation(lifetime: 3, presentation: 3, root: 30, presenter: 0, kind: 0)
        XCTAssertEqual(apply(batch([node(30), command(NativelyNavigationCommand(action: 1,
            identity: identity, edits: [NativelyNavigationEdit(kind: 1, index: 2, incoming: incoming)]))]), host), .ok)

        wait { tags.contains(4) || tags.contains(6) }
        XCTAssertFalse(tags.contains(6), "An in-progress UIKit restoration must not fault the Navigator")
        XCTAssertFalse(tags.contains(3), "Failed preparation never begins a logical transaction")
        XCTAssertFalse(tags.contains(5), "Staged resources remain reserved until acknowledgement")
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertEqual(owner.controller.viewControllers, retainedControllers)
        XCTAssertTrue(owner.controller.topViewController?.navigationItem === retainedItem)
        XCTAssertTrue(host.registry[20] === retainedContent)
        XCTAssertNotNil(retainedContent.window)
        XCTAssertEqual(owner.controller.isNavigationBarHidden, !committedHasBar)
        XCTAssertNil(host.registry[30]?.superview)
        XCTAssertEqual(Set(owner.ownedRoots), Set([10, 20, 30]))
        XCTAssertFalse(owner.edgePopGestureRecognizer?.isEnabled ?? false)
        XCTAssertFalse(owner.controller.interactivePopGestureRecognizer?.isEnabled ?? false)
        if #available(iOS 26.0, *) {
            XCTAssertFalse(owner.controller.interactiveContentPopGestureRecognizer?.isEnabled ?? false)
        }

        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4,
            identity: identity, outcome: 2, actualRevision: 2))]), host), .ok)
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
        XCTAssertEqual(owner.ownedRoots, [10, 20])
        XCTAssertEqual(owner.edgePopGestureRecognizer?.isEnabled, !committedHasBar)
        XCTAssertEqual(owner.controller.interactivePopGestureRecognizer?.isEnabled, committedHasBar)
        XCTAssertEqual(owner.controller.isNavigationBarHidden, !committedHasBar)
        XCTAssertTrue(owner.controller.topViewController?.navigationItem === retainedItem)
    }

    func testInvalidWholeBatchDoesNotScheduleUIKitPreparation() throws {
        let host = NativelyIosHost()
        let parent = UIViewController()
        parent.loadViewIfNeeded()
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { host.reset() }
        let id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        let prepare = command(NativelyNavigationCommand(action: 1, identity: id,
            edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)]))
        XCTAssertEqual(apply(batch([node(10), prepare, node(10)]), host), .duplicateNodeId)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        XCTAssertTrue(owner.controller.viewControllers.isEmpty)
        XCTAssertTrue(owner.ownedRoots.isEmpty)
        XCTAssertNil(host.registry[10])
        XCTAssertEqual(apply(batch([node(10), prepare]), host), .ok)
        host.reset()
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        XCTAssertTrue(owner.controller.viewControllers.isEmpty)
        XCTAssertNil(owner.controller.parent)
        XCTAssertTrue(host.pageNavigators.isEmpty)
    }

    func testMissingContentReadinessRestoresBeforeBeginAndReleasesAfterAcknowledgement() throws {
        let host = NativelyIosHost()
        let window = UIWindow(frame: UIScreen.main.bounds)
        let parent = UIViewController()
        window.rootViewController = parent; window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        XCTAssertEqual(host.setPresentationController(parent), .ok)
        let owner = try NativelyPageNavigation(host: host, container: parent.view, epoch: 1, navigator: 9)
        defer { navigationReceiver = nil; host.reset(); window.isHidden = true }
        var tags: [UInt8] = []
        var diagnostics: [String] = []
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" { tags.append(payload[2]) }
            if name == "__natively_diagnostic__" { diagnostics.append(String(decoding: payload, as: UTF8.self)) }
            // Deliberately withhold content-ready at the actual UIKit boundary.
        }
        let id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 1, revision: 0)
        let route = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        XCTAssertEqual(apply(batch([node(10), command(NativelyNavigationCommand(action: 1, identity: id,
            edits: [NativelyNavigationEdit(kind: 1, index: 0, incoming: route)]))]), host), .ok)
        wait { tags.contains(4) || tags.contains(6) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertFalse(tags.contains(6))
        XCTAssertEqual(tags.filter { $0 == 4 }.count, 1)
        XCTAssertFalse(tags.contains(3)); XCTAssertFalse(tags.contains(5))
        // The first cause names the stage, identities and readiness state once.
        let failures = diagnostics.filter { $0.contains("preparation failed") }
        XCTAssertEqual(failures.count, 1, "\(diagnostics)")
        let message = try XCTUnwrap(failures.first)
        for part in ["navigator 9", "transaction 1", "presentation 1",
                     "content was not ready when UIKit made the route appear",
                     "metrics generation 2", "content ready for generation 0",
                     "Restoring the previous navigation state"] {
            XCTAssertTrue(message.contains(part), "\(part) missing from: \(message)")
        }
        XCTAssertTrue(owner.controller.viewControllers.isEmpty)
        XCTAssertEqual(owner.ownedRoots, [10])
        XCTAssertNotNil(host.registry[10])
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
            outcome: 0, actualRevision: 1))]), host), .invalidNavigation)
        var delete = Data([2]); put(UInt64(10), &delete)
        XCTAssertEqual(apply(batch([delete]), host), .invalidParent)
        XCTAssertEqual(apply(batch([command(NativelyNavigationCommand(action: 4, identity: id,
            outcome: 2, actualRevision: 0)), delete]), host), .ok)
        XCTAssertTrue(owner.ownedRoots.isEmpty)
        XCTAssertNil(host.registry[10])
        XCTAssertEqual(tags.filter { $0 == 5 }.count, 1)
    }

}
#endif

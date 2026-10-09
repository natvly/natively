#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

private var navigationReceiver: ((String, Data) -> Void)?
private func receiveNavigation(_ node: UInt64, _ name: UnsafePointer<CChar>?, _ bytes: UnsafePointer<UInt8>?, _ count: UInt64) {
    navigationReceiver?(name.map { String(cString: $0) } ?? "", bytes.map { Data(bytes: $0, count: Int(count)) } ?? Data())
}

final class NavigationPageTests: XCTestCase {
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
    private func node(_ id: UInt64) -> Data {
        var bytes = Data([1]); put(id, &bytes)
        let name = Data("UIView".utf8); put(UInt16(name.count), &bytes); bytes.append(name)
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
        XCTAssertNil(owner.navigationController(owner.controller, animationControllerFor: .push,
            from: owner.controller.viewControllers[0], to: owner.controller.viewControllers[1]))
        XCTAssertNil(owner.navigationController(owner.controller, animationControllerFor: .pop,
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
        host.eventDispatcher = receiveNavigation
        navigationReceiver = { name, payload in
            if name == "navigation" { tags.append(payload[2]) }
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

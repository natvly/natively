#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

final class StagedInitialPageSupersessionTests: XCTestCase {
    func testSupersessionReleasesTheNeverAttachedPageAndAcceptsSuccessor() throws {
        try verifyTerminalRelease(reason: 1, releasesStage: true)
    }

    func testPlainAbortKeepsTheAcceptedPageLeasedUntilHostReset() throws {
        try verifyTerminalRelease(reason: 0, releasesStage: false)
    }

    private func verifyTerminalRelease(reason: UInt8, releasesStage: Bool) throws {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else {
            throw XCTSkip("Requires a foreground UIKit app scene.")
        }

        let parent = UIViewController()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = parent
        window.makeKeyAndVisible()
        parent.loadViewIfNeeded()
        let host = NativelyIosHost()
        host.rootView = parent.view
        defer { host.reset(); window.isHidden = true }
        XCTAssertEqual(host.setPresentationController(parent), .ok)

        let batch = originalSlotBatch()
        XCTAssertEqual(batch.withUnsafeBytes { host.applyMutations(buffer: $0) }, .ok)
        XCTAssertEqual(host.mountContentRoot(1), .ok)
        let boundary = try XCTUnwrap(host.nativeView(1))
        let published = try XCTUnwrap(host.nativeView(2))
        boundary.layoutIfNeeded()
        XCTAssertTrue(published.superview === boundary)

        let identity = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
            boundaryNodeId: 1, publicationId: 1, expectedPublishedGeneration: 0, candidateRootId: 3)
        let successor = NativelyPublicationIdentity(sessionEpoch: host.navigationEpoch,
            boundaryNodeId: 1, publicationId: 2, expectedPublishedGeneration: 0, candidateRootId: 5)
        let openSuccessor = NativelyPublicationOpen(identity: successor, oldRootId: 2, scopeKind: 0)
        XCTAssertEqual(host.openPublication(.init(identity: identity, oldRootId: 2, scopeKind: 0)), .ok)
        XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 1,
            requirements: [], mutations: [
                .createNode(id: 3, viewType: "UIView"),
                .setFrame(id: 3, x: 0, y: 0, width: 240, height: 360)
            ])), .ok)

        let navigation = NativelyNavigationIdentity(epoch: host.navigationEpoch,
            navigator: 3, transaction: 1, revision: 0)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 4, presenter: 0, kind: 0)
        XCTAssertEqual(host.stagePublication(.init(identity: identity, revision: 2,
            requirements: [], mutations: [
                .createNode(id: 4, viewType: "UIView"),
                .navigation(.init(action: 1, identity: navigation, edits: [.init(kind: 1, index: 0, incoming: page)]))
            ])), .ok)
        let owner = try XCTUnwrap(host.pageNavigators[3])
        let candidate = try XCTUnwrap(host.nativeView(3))
        let content = try XCTUnwrap(host.nativeView(4))
        XCTAssertEqual(owner.ownedRoots, [4])
        XCTAssertNil(content.superview)
        XCTAssertTrue(owner.blocksPublicationRemoval(of: [3, 4], oldView: candidate))
        XCTAssertNotEqual(host.openPublication(openSuccessor), .ok)

        let abort = NativelyPublicationAbort(identity: identity, reason: reason)
        XCTAssertEqual(host.abortPublication(abort), .ok)
        XCTAssertEqual(host.abortPublication(abort), .ok)
        XCTAssertTrue(host.nativeView(2) === published)
        XCTAssertTrue(published.superview === boundary)
        XCTAssertNil(content.superview)

        if releasesStage {
            XCTAssertNil(host.pageNavigators[3])
            XCTAssertNil(host.nativeView(3))
            XCTAssertNil(host.nativeView(4))
            XCTAssertNil(candidate.superview)
            XCTAssertEqual(host.openPublication(openSuccessor), .ok)
            XCTAssertTrue(published.superview === boundary)
        } else {
            XCTAssertTrue(host.pageNavigators[3] === owner)
            XCTAssertTrue(host.nativeView(3) === candidate)
            XCTAssertTrue(host.nativeView(4) === content)
            XCTAssertNotEqual(host.openPublication(openSuccessor), .ok)
            host.reset()
            XCTAssertNil(host.pageNavigators[3])
            XCTAssertNil(host.nativeView(4))
        }
    }

    private func originalSlotBatch() -> Data {
        var payload = Data()
        for id: UInt64 in [1, 2] {
            payload.append(1)
            append(id, to: &payload)
            append(UInt16(6), to: &payload)
            payload.append(contentsOf: "UIView".utf8)

            payload.append(6)
            append(id, to: &payload)
            for coordinate: Double in [0, 0, 240, 360] {
                append(coordinate.bitPattern, to: &payload)
            }
        }
        payload.append(3)
        append(UInt64(1), to: &payload)
        append(UInt64(2), to: &payload)
        append(UInt32(0), to: &payload)

        var header = Data()
        append(NativelyWireDecoder.magic, to: &header)
        append(NativelyWireDecoder.abiVersion, to: &header)
        append(UInt32(5), to: &header)
        append(UInt32(payload.count), to: &header)
        return header + payload
    }

    private func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var encoded = value.littleEndian
        withUnsafeBytes(of: &encoded) { data.append(contentsOf: $0) }
    }
}
#endif

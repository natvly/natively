import Foundation
import XCTest
#if canImport(UIKit)
import UIKit
#endif
@testable import NativelyIos

private var recyclingEventNodeId: UInt64 = 0
private var recyclingEventType = ""

private func recyclingEventDispatcher(
    nodeId: UInt64,
    eventTypePtr: UnsafePointer<CChar>?,
    payload: UnsafePointer<UInt8>?,
    payloadLen: UInt64
) {
    recyclingEventNodeId = nodeId
    recyclingEventType = eventTypePtr.map { String(cString: $0) } ?? ""
}

final class NativeRecyclingTests: XCTestCase {
    private enum Mutation {
        case create(UInt64, String)
        case delete(UInt64)
        case insert(UInt64, UInt64, UInt32)
        case remove(UInt64, UInt64)
        case frame(UInt64, Double, Double, Double, Double)
        case stringProperty(UInt64, String, String)
        case doubleProperty(UInt64, String, Double)
        case boolProperty(UInt64, String, Bool)
        case colorProperty(UInt64, String, UInt32)
        case register(UInt64, String)
        case unregister(UInt64, String)
    }

    private func appendInteger<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private func appendDouble(_ value: Double, to data: inout Data) {
        appendInteger(value.bitPattern, to: &data)
    }

    private func appendString(_ value: String, to data: inout Data) {
        let bytes = Array(value.utf8)
        appendInteger(UInt16(bytes.count), to: &data)
        data.append(contentsOf: bytes)
    }

    private func buildBatch(_ mutations: [Mutation]) -> Data {
        var payload = Data()
        for mutation in mutations {
            switch mutation {
            case .create(let id, let type):
                payload.append(0x01)
                appendInteger(id, to: &payload)
                appendString(type, to: &payload)

            case .delete(let id):
                payload.append(0x02)
                appendInteger(id, to: &payload)

            case .insert(let parent, let child, let index):
                payload.append(0x03)
                appendInteger(parent, to: &payload)
                appendInteger(child, to: &payload)
                appendInteger(index, to: &payload)

            case .remove(let parent, let child):
                payload.append(0x05)
                appendInteger(parent, to: &payload)
                appendInteger(child, to: &payload)

            case .frame(let id, let x, let y, let width, let height):
                payload.append(0x06)
                appendInteger(id, to: &payload)
                appendDouble(x, to: &payload)
                appendDouble(y, to: &payload)
                appendDouble(width, to: &payload)
                appendDouble(height, to: &payload)

            case .stringProperty(let id, let name, let value):
                payload.append(0x07)
                appendInteger(id, to: &payload)
                appendString(name, to: &payload)
                payload.append(0x04)
                appendString(value, to: &payload)

            case .doubleProperty(let id, let name, let value):
                payload.append(0x07)
                appendInteger(id, to: &payload)
                appendString(name, to: &payload)
                payload.append(0x03)
                appendDouble(value, to: &payload)

            case .boolProperty(let id, let name, let value):
                payload.append(0x07)
                appendInteger(id, to: &payload)
                appendString(name, to: &payload)
                payload.append(0x01)
                payload.append(value ? 1 : 0)

            case .colorProperty(let id, let name, let value):
                payload.append(0x07)
                appendInteger(id, to: &payload)
                appendString(name, to: &payload)
                payload.append(0x07)
                appendInteger(value, to: &payload)

            case .register(let id, let eventType):
                payload.append(0x08)
                appendInteger(id, to: &payload)
                appendString(eventType, to: &payload)

            case .unregister(let id, let eventType):
                payload.append(0x09)
                appendInteger(id, to: &payload)
                appendString(eventType, to: &payload)
            }
        }

        var result = Data()
        appendInteger(NativelyWireDecoder.magic, to: &result)
        appendInteger(NativelyWireDecoder.abiVersion, to: &result)
        appendInteger(UInt32(mutations.count), to: &result)
        appendInteger(UInt32(payload.count), to: &result)
        result.append(payload)
        return result
    }

    private func apply(_ mutations: [Mutation], host: NativelyIosHost) {
        let batch = buildBatch(mutations)
        batch.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }
    }

    #if canImport(UIKit)
    func testAnimatedEnvironmentChangeStartsNewAndReattachedViewsAtFinalFrames() throws {
        let host = NativelyIosHost.shared
        host.reset()
        let animationsWereEnabled = UIView.areAnimationsEnabled
        UIView.setAnimationsEnabled(true)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 900))
        window.isHidden = false
        defer {
            window.isHidden = true
            UIView.setAnimationsEnabled(animationsWereEnabled)
            host.reset()
        }

        apply([
            .create(1, "UIView"), .frame(1, 0, 0, 440, 900),
            .create(2, "UIView"), .frame(2, 0, 0, 400, 80), .insert(1, 2, 0),
            .create(3, "UILabel"), .frame(3, 0, 80, 400, 80), .insert(1, 3, 1),
            .create(4, "UIView"), .frame(4, 0, 160, 400, 80), .insert(1, 4, 2),
            // Created in a prior batch, but not given its first frame yet.
            .create(5, "UIScrollView"), .insert(1, 5, 3),
        ], host: host)
        let root = try XCTUnwrap(host.nativeView(1))
        window.addSubview(root)
        window.layoutIfNeeded()
        CATransaction.flush()
        let retained = try XCTUnwrap(host.nativeView(2))
        let recycled = try XCTUnwrap(host.nativeView(3))
        let reattached = try XCTUnwrap(host.nativeView(4))

        UIView.animate(withDuration: 2) {
            XCTAssertGreaterThan(UIView.inheritedAnimationDuration, 0)
            self.apply([
                .frame(2, 10, 10, 800, 100),
                .remove(1, 3), .delete(3),
                .create(6, "UILabel"), .frame(6, 0, 100, 800, 100), .insert(1, 6, 1),
                .create(7, "UIView"), .frame(7, 0, 200, 800, 100), .insert(1, 7, 2),
                // A retained identity can also be detached and reattached.
                // Frame-before-insert ordering must not animate its stale location.
                .remove(1, 4), .frame(4, 0, 300, 800, 100), .insert(1, 4, 3),
                .frame(5, 0, 400, 800, 100),
            ], host: host)
        }
        CATransaction.flush()

        XCTAssertTrue(host.nativeView(6) === recycled)
        XCTAssertTrue(host.nativeView(4) === reattached)
        XCTAssertTrue((retained.layer.animationKeys() ?? []).contains("position"))
        XCTAssertTrue((retained.layer.animationKeys() ?? []).contains("bounds.size"))
        for (id, y) in [(UInt64(6), 100.0), (7, 200.0), (4, 300.0), (5, 400.0)] {
            let view = try XCTUnwrap(host.nativeView(id))
            XCTAssertEqual(view.frame, CGRect(x: 0, y: y, width: 800, height: 100))
            XCTAssertTrue((view.layer.animationKeys() ?? []).isEmpty,
                          "New attachment \(id) inherited animations: \(view.layer.animationKeys() ?? [])")
        }
        print("ROTATION_MUTATION retained=\(retained.layer.animationKeys() ?? []) recycled=\(recycled.layer.animationKeys() ?? []) fresh=\(host.nativeView(7)!.layer.animationKeys() ?? []) reattached=\(reattached.layer.animationKeys() ?? [])")
    }
    #endif

    #if canImport(UIKit)
    func testCanonicalRangeReplacementReusesAndScrubsCompatibleViews() {
        let host = NativelyIosHost.shared
        host.reset()
        recyclingEventNodeId = 0
        recyclingEventType = ""
        host.eventDispatcher = recyclingEventDispatcher

        apply([
            .create(1, "UIView"),
            .create(2, "UILabel"),
            .create(3, "UIButton"),
            .frame(1, 0, 0, 320, 640),
            .frame(2, 0, 0, 200, 50),
            .frame(3, 200, 0, 100, 50),
            .stringProperty(2, "text", "old-label"),
            .doubleProperty(2, "opacity", 0.25),
            .boolProperty(2, "hidden", true),
            .colorProperty(2, "backgroundColor", 0xFFFF0000),
            .stringProperty(3, "title", "old-button"),
            .doubleProperty(3, "opacity", 0.40),
            .boolProperty(3, "hidden", true),
            .colorProperty(3, "backgroundColor", 0xFF0000FF),
            .register(3, "onPressed"),
            .insert(1, 2, 0),
            .insert(1, 3, 1),
        ], host: host)

        let oldLabel = host.registry[2]
        let oldButton = host.registry[3]
        XCTAssertNotNil(oldLabel)
        XCTAssertNotNil(oldButton)

        apply([
            .unregister(3, "onPressed"),
            .remove(1, 2),
            .remove(1, 3),
            .delete(2),
            .delete(3),
            .create(4, "UILabel"),
            .create(5, "UIButton"),
            .frame(4, 0, 64, 200, 50),
            .frame(5, 200, 64, 100, 50),
            .stringProperty(4, "text", "fresh-label"),
            .stringProperty(5, "title", "fresh-button"),
            .register(5, "onPressed"),
            .insert(1, 4, 0),
            .insert(1, 5, 1),
        ], host: host)

        XCTAssertTrue(oldLabel === host.registry[4])
        XCTAssertTrue(oldButton === host.registry[5])
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 0)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 2)

        guard let label = host.registry[4] as? UILabel,
              let button = host.registry[5] as? UIButton else {
            XCTFail("Expected recycled UILabel and UIButton")
            return
        }

        XCTAssertEqual(label.text, "fresh-label")
        XCTAssertFalse(label.isHidden)
        XCTAssertEqual(label.alpha, 1.0)
        // Recycling restores the fresh-view default; UIKit's own UILabel
        // default background differs by OS release (nil or clear).
        XCTAssertEqual(label.backgroundColor, NativelyLabel().backgroundColor)

        XCTAssertFalse(button.isHidden)
        XCTAssertEqual(button.alpha, 1.0)
        XCTAssertNil(button.backgroundColor)
        #if canImport(UIKit)
        XCTAssertEqual(button.title(for: .normal), "fresh-button")
        button.invokeRegisteredActions(for: .primaryActionTriggered)
        XCTAssertEqual(recyclingEventNodeId, 5)
        XCTAssertEqual(recyclingEventType, "onPressed")
        #else
        XCTAssertEqual(button.title, "fresh-button")
        XCTAssertEqual(host.triggerEvent(nodeId: 5, eventType: "onPressed"), 0)
        XCTAssertEqual(recyclingEventNodeId, 5)
        XCTAssertEqual(recyclingEventType, "onPressed")
        #endif
        XCTAssertEqual(host.triggerEvent(nodeId: 3, eventType: "onPressed"), -1)
    }
    #endif

    #if canImport(UIKit)
    func testParagraphRecyclesAndResetsToAFreshParagraph() {
        // Every Text is a NativeParagraph. Lazy lists replace rows constantly,
        // so paragraphs are recycled like the former UILabel mapping, and a
        // reused paragraph must carry nothing from its previous node.
        let host = NativelyIosHost.shared
        host.reset()

        apply([
            .create(30, "NativeParagraph"),
            .stringProperty(30, "text", "A previous row with a long body of text"),
        ], host: host)
        guard let old = host.registry[30] as? NativelyParagraph else {
            return XCTFail("NativeParagraph must create a NativelyParagraph")
        }
        old.maxLines = 2
        old.overflow = 1
        old.softWrap = false
        old.direction = 0
        old.explicitAccessibilityLabel = "previous"
        old.label.textAlignment = .right
        old.label.textColor = .red

        apply([
            .delete(30),
            .create(31, "NativeParagraph"),
        ], host: host)

        XCTAssertTrue(old === host.registry[31])
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 1)
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 0)

        let fresh = NativelyParagraph()
        let reused = old
        XCTAssertEqual(reused.maxLines, fresh.maxLines)
        XCTAssertEqual(reused.overflow, fresh.overflow)
        XCTAssertEqual(reused.softWrap, fresh.softWrap)
        XCTAssertEqual(reused.direction, fresh.direction)
        XCTAssertNil(reused.explicitAccessibilityLabel)
        XCTAssertFalse(reused.usesAttributedContent)
        XCTAssertEqual(reused.label.text ?? "", fresh.label.text ?? "")
        XCTAssertEqual(reused.label.textAlignment, fresh.label.textAlignment)
        XCTAssertEqual(reused.label.textColor, fresh.label.textColor)
        XCTAssertEqual(reused.label.font, fresh.label.font)
        XCTAssertNil(reused.accessibilityLabel)
    }

    func testReusedParagraphKeepsItsNewTextAndFreshDefaultsForTheRest() {
        // The label reset of a recycled paragraph waits for the reusing batch:
        // what the new node sets stays, everything it does not set is fresh.
        let host = NativelyIosHost.shared
        host.reset()
        defer { host.reset() }

        apply([
            .create(40, "NativeParagraph"),
            .stringProperty(40, "text", "Old row"),
        ], host: host)
        guard let old = host.registry[40] as? NativelyParagraph else {
            return XCTFail("NativeParagraph must create a NativelyParagraph")
        }
        old.label.textColor = .red
        old.label.textAlignment = .right
        old.label.font = .systemFont(ofSize: 30)

        apply([
            .delete(40),
            .create(41, "NativeParagraph"),
            .stringProperty(41, "text", "New row"),
        ], host: host)

        XCTAssertTrue(old === host.registry[41])
        let fresh = NativelyParagraph()
        XCTAssertEqual(old.label.text, "New row")
        XCTAssertEqual(old.label.textColor, fresh.label.textColor)
        XCTAssertEqual(old.label.textAlignment, fresh.label.textAlignment)
        XCTAssertEqual(old.label.font, fresh.label.font)
        XCTAssertEqual(old.accessibilityLabel, "New row")
    }
    #endif

    #if canImport(UIKit)
    func testGenericUIViewRecyclesButTypeMismatchDoesNotCrossPool() {
        let host = NativelyIosHost.shared
        host.reset()

        apply([
            .create(10, "UIView"),
            .doubleProperty(10, "opacity", 0.2),
            .boolProperty(10, "hidden", true),
        ], host: host)
        let oldView = host.registry[10]

        apply([
            .delete(10),
            .create(11, "UIView"),
        ], host: host)

        XCTAssertTrue(oldView === host.registry[11])
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 0)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 1)
        XCTAssertFalse(host.registry[11]?.isHidden ?? true)
        XCTAssertEqual(host.registry[11]?.alpha, 1.0)

        host.reset()
        apply([.create(20, "UILabel")], host: host)
        let oldLabel = host.registry[20]
        apply([
            .delete(20),
            .create(21, "UIButton"),
        ], host: host)

        XCTAssertFalse(oldLabel === host.registry[21])
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 1)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 0)
    }

    func testRepeatedCompatibleRangeReplacementDoesNotAllocateAfterWarmup() {
        let host = NativelyIosHost.shared
        host.reset()

        apply([
            .create(100, "UIView"),
            .create(101, "UILabel"),
            .create(102, "UIButton"),
            .insert(100, 101, 0),
            .insert(100, 102, 1),
        ], host: host)

        let physicalLabel = host.registry[101]
        let physicalButton = host.registry[102]
        var currentLabelId: UInt64 = 101
        var currentButtonId: UInt64 = 102

        for step in 0..<100 {
            let nextLabelId = UInt64(1_000 + step * 2)
            let nextButtonId = nextLabelId + 1
            apply([
                .remove(100, currentLabelId),
                .remove(100, currentButtonId),
                .delete(currentLabelId),
                .delete(currentButtonId),
                .create(nextLabelId, "UILabel"),
                .create(nextButtonId, "UIButton"),
                .insert(100, nextLabelId, 0),
                .insert(100, nextButtonId, 1),
            ], host: host)

            XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 0)
            XCTAssertEqual(host.lastMutationBatchReusedViewCount, 2)
            XCTAssertTrue(physicalLabel === host.registry[nextLabelId])
            XCTAssertTrue(physicalButton === host.registry[nextButtonId])
            currentLabelId = nextLabelId
            currentButtonId = nextButtonId
        }
    }
    #endif

    func testRecyclePoolDoesNotPersistAcrossMutationTransactions() {
        let host = NativelyIosHost.shared
        host.reset()

        apply([.create(200, "UILabel")], host: host)
        let first = host.registry[200]
        apply([.delete(200)], host: host)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 0)

        apply([.create(201, "UILabel")], host: host)
        XCTAssertFalse(first === host.registry[201])
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 1)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 0)
    }

    func testScrollContainersAreNeverRecycled() {
        let host = NativelyIosHost.shared
        host.reset()

        apply([.create(30, "UIScrollView")], host: host)
        let oldScroll = host.registry[30]
        apply([
            .delete(30),
            .create(31, "UIScrollView"),
        ], host: host)

        XCTAssertFalse(oldScroll === host.registry[31])
        XCTAssertEqual(host.lastMutationBatchCreatedViewCount, 1)
        XCTAssertEqual(host.lastMutationBatchReusedViewCount, 0)
    }
}

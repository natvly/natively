import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

@MainActor
final class GlassTests: XCTestCase {
    func testHostOwnsGlassFramesContentsAndReset() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native glass requires iOS 26") }
        XCTAssertEqual(natively_ios_glass_version(), 1)

        let host = NativelyIosHost()
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
        let behind = UIButton(frame: root.bounds)
        root.addSubview(behind)
        host.rootView = root
        defer { host.reset() }

        XCTAssertEqual(apply(host, [
            node(1, "GlassGroup"), node(2, "GlassContainer"), node(3, "UIButton"),
            node(4, "GlassContainer"),
            frame(1, [0, 0, 200, 100]), frame(2, [0, 0, 70, 50]),
            frame(3, [0, 0, 70, 50]), frame(4, [82, 0, 70, 50]),
            child(3, parent: 1, id: 2), child(3, parent: 1, id: 4, index: 1),
            child(3, parent: 2, id: 3), spacing(1, 50),
        ]), .ok)
        XCTAssertEqual(host.mountContentRoot(1), .ok)
        root.layoutIfNeeded()

        let group = try XCTUnwrap(host.nativeView(1) as? NativelyGlassView)
        let first = try XCTUnwrap(host.nativeView(2) as? NativelyGlassView)
        let button = try XCTUnwrap(host.nativeView(3) as? UIButton)
        let second = try XCTUnwrap(host.nativeView(4) as? NativelyGlassView)
        XCTAssertTrue(first.effect is UIGlassEffect)
        XCTAssertTrue(second.effect is UIGlassEffect)
        XCTAssertEqual((group.effect as? UIGlassContainerEffect)?.spacing, 50)
        XCTAssertTrue(first.superview === group.contentView)
        XCTAssertTrue(second.superview === group.contentView)
        XCTAssertTrue(button.superview === first.contentView)
        XCTAssertFalse(group.isAccessibilityElement)
        XCTAssertFalse(first.isAccessibilityElement)
        XCTAssertTrue(root.hitTest(CGPoint(x: 35, y: 25), with: nil) === button)
        XCTAssertTrue(root.hitTest(CGPoint(x: 76, y: 25), with: nil) === behind)
        XCTAssertTrue(root.hitTest(CGPoint(x: 100, y: 25), with: nil) === behind)

        XCTAssertEqual(apply(host, [spacing(1, -1)]), .invalidPropertyType)
        XCTAssertEqual(apply(host, [spacing(2, 50)]), .invalidPropertyType)
        XCTAssertEqual((group.effect as? UIGlassContainerEffect)?.spacing, 50)
        XCTAssertEqual(apply(host, [spacing(1, 0)]), .ok)
        XCTAssertEqual((group.effect as? UIGlassContainerEffect)?.spacing, 0)
        XCTAssertEqual(apply(host, [spacing(1, nil), child(4, parent: 1, id: 4)]), .ok)
        XCTAssertEqual((group.effect as? UIGlassContainerEffect)?.spacing,
                       UIGlassContainerEffect().spacing)
        XCTAssertTrue(host.nativeView(1) === group)
        XCTAssertTrue(group.contentView.subviews.first === second)
        XCTAssertTrue(button.superview === first.contentView)
        XCTAssertEqual(first.frame, CGRect(x: 0, y: 0, width: 70, height: 50))
    }

    private func node(_ id: UInt64, _ type: String) -> Data {
        var body = Data([1])
        put(id, into: &body)
        string(type, into: &body)
        return body
    }

    private func frame(_ id: UInt64, _ dimensions: [Double]) -> Data {
        var body = Data([6])
        put(id, into: &body)
        for dimension in dimensions { put(dimension.bitPattern, into: &body) }
        return body
    }

    private func child(_ opcode: UInt8, parent: UInt64, id: UInt64, index: UInt32 = 0) -> Data {
        var body = Data([opcode])
        put(parent, into: &body)
        put(id, into: &body)
        put(index, into: &body)
        return body
    }

    private func spacing(_ id: UInt64, _ distance: Double?) -> Data {
        var body = Data([7])
        put(id, into: &body)
        string("glassSpacing", into: &body)
        if let distance {
            body.append(3)
            put(distance.bitPattern, into: &body)
        } else {
            body.append(0)
        }
        return body
    }

    private func apply(_ host: NativelyIosHost, _ records: [Data]) -> NativelyWireError {
        var batch = Data()
        for value in [UInt32(0x5654414e), NativelyWireDecoder.abiVersion,
                      UInt32(records.count), UInt32(records.reduce(0) { $0 + $1.count })] {
            put(value, into: &batch)
        }
        for record in records { batch.append(record) }
        return batch.withUnsafeBytes { host.applyMutations(buffer: $0) }
    }

    private func string(_ value: String, into buffer: inout Data) {
        put(UInt16(value.utf8.count), into: &buffer)
        buffer.append(contentsOf: value.utf8)
    }

    private func put<T: FixedWidthInteger>(_ value: T, into buffer: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { buffer.append(contentsOf: $0) }
    }
}
#endif

import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

@MainActor
final class GlassTests: XCTestCase {
    func testBackdropMaterialPaintDoesNotMaskForegroundOrTakeItsTouch() throws {
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 160, height: 100))
        let behind = UIButton(frame: root.bounds)
        root.addSubview(behind)
        let glass = NativelyGlassMaterialView()
        glass.frame = CGRect(x: 10, y: 10, width: 100, height: 40)
        root.addSubview(glass)
        let control = UIButton(frame: CGRect(x: 0, y: 0, width: 50, height: 30))
        glass.foreground.addSubview(control)

        let tint = NativelyTextStyleResolver.resolveColor(0x66008000)
        let authored = try XCTUnwrap(NativelyGlassAppearance.decode("[1,true,1711308800,[2,18,0,7,0]]"))
        glass.applyAppearance(authored)
        glass.applyTransparencyPreference(false)
        glass.layoutIfNeeded()

        let mask = try XCTUnwrap(glass.material.mask?.layer.sublayers?.first as? CAShapeLayer)
        let outline = try XCTUnwrap(mask.path)
        XCTAssertFalse(outline.contains(CGPoint(x: 1, y: 1)))
        XCTAssertTrue(outline.contains(CGPoint(x: 99, y: 1)))
        XCTAssertNil(glass.foreground.mask)
        XCTAssertFalse(glass.isAccessibilityElement)
        XCTAssertFalse(glass.material.isAccessibilityElement)
        XCTAssertTrue(glass.material.effect is UIBlurEffect)
        XCTAssertEqual(glass.material.contentView.backgroundColor, tint)
        XCTAssertTrue(root.hitTest(CGPoint(x: 11, y: 11), with: nil) === control)
        XCTAssertTrue(root.hitTest(CGPoint(x: 90, y: 25), with: nil) === behind)

        glass.applyTransparencyPreference(true)
        XCTAssertNil(glass.material.effect)
        XCTAssertEqual(glass.material.contentView.backgroundColor, .secondarySystemBackground)
        glass.applyTransparencyPreference(false)
        XCTAssertEqual(glass.material.contentView.backgroundColor, tint)
        glass.applyAppearance(nil)
        glass.applyTransparencyPreference(false)
        XCTAssertNil(glass.material.contentView.backgroundColor)
        XCTAssertTrue(control.superview === glass.foreground)
        XCTAssertEqual(control.frame, CGRect(x: 0, y: 0, width: 50, height: 30))
    }

    func testHostSelectsThePreLiquidGlassSurface() throws {
        if #available(iOS 26.0, *) {
            XCTAssertEqual(natively_ios_glass_fallback_version(), 0)
            throw XCTSkip("This host uses Liquid Glass")
        }
        XCTAssertEqual(natively_ios_glass_fallback_version(), 1)
        XCTAssertEqual(natively_ios_glass_version(), 0)

        let host = NativelyIosHost()
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        host.rootView = root
        defer { host.reset() }
        XCTAssertEqual(apply(host, [node(1, "GlassGroup")]), .unsupportedViewType)
        XCTAssertEqual(apply(host, [node(1, "GlassContainer"), node(2, "UIButton"),
                                     child(3, parent: 1, id: 2), frame(1, [0, 0, 60, 50])]), .ok)
        let surface = try XCTUnwrap(host.nativeView(1) as? NativelyGlassMaterialView)
        XCTAssertTrue(host.nativeView(2)?.superview === surface.foreground)
        XCTAssertEqual(apply(host, [appearance(1, "[0,1,null,null]")]), .invalidPropertyType)
        XCTAssertEqual(apply(host, [appearance(1, "[1,true,null,[1,2]]"), appearance(1, nil)]), .ok)
        XCTAssertTrue(host.nativeView(1) === surface)
    }

    func testHostOwnsGlassFramesContentsAndReset() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Native glass requires iOS 26") }
        XCTAssertEqual(natively_ios_glass_version(), 2)
        XCTAssertEqual(natively_ios_glass_fallback_version(), 0)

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

        let stockRadius = first.effectiveRadius(corner: .topLeft)
        XCTAssertEqual(apply(host, [appearance(2, "[1,true,4278222848,[1,null]]")]), .ok)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), 25, accuracy: 0.01)
        let styled = try XCTUnwrap(first.effect as? UIGlassEffect)
        XCTAssertTrue(styled.isInteractive)
        XCTAssertEqual(styled.tintColor, NativelyTextStyleResolver.resolveColor(0xff008000))
        XCTAssertTrue(root.hitTest(CGPoint(x: 35, y: 25), with: nil) === button)
        XCTAssertTrue(root.hitTest(CGPoint(x: 76, y: 25), with: nil) === behind)

        for malformed in ["[1,1,null,null]", "[1,false,-1,null]", "[1,false,null,[2,1,1,1]]",
                          "[1,false,null,[1,-1]]", "[false,false,null,null]"] {
            XCTAssertEqual(apply(host, [appearance(2, malformed)]), .invalidPropertyType)
        }
        XCTAssertEqual(apply(host, [appearance(1, "[0,false,null,null]")]), .invalidPropertyType)
        XCTAssertTrue((first.effect as? UIGlassEffect)?.isInteractive == true)
        XCTAssertEqual(apply(host, [appearance(2, "[0,false,null,[2,12,3,7,0]]")]), .ok)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), 12, accuracy: 0.01)
        XCTAssertEqual(first.effectiveRadius(corner: .bottomRight), 7, accuracy: 0.01)
        XCTAssertFalse(first.clipsToBounds)

        XCTAssertEqual(apply(host, [appearance(2, "[0,false,null,[1,12]]")]), .ok)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), 12, accuracy: 0.01)
        XCTAssertEqual(apply(host, [appearance(2, "[0,false,null,[1,null]]"),
                                     frame(2, [0, 0, 70, 34])]), .ok)
        root.layoutIfNeeded()
        first.layoutIfNeeded()
        XCTAssertEqual(first.bounds.height, 34, accuracy: 0.01)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), 17, accuracy: 0.01)
        XCTAssertEqual(apply(host, [appearance(2, "[0,false,null,[1,0]]")]), .ok)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), 0, accuracy: 0.01)

        XCTAssertEqual(apply(host, [appearance(2, nil)]), .ok)
        XCTAssertTrue(host.nativeView(2) === first)
        XCTAssertTrue(button.superview === first.contentView)
        XCTAssertEqual(first.effectiveRadius(corner: .topLeft), stockRadius, accuracy: 0.01)
        let reset = try XCTUnwrap(first.effect as? UIGlassEffect)
        XCTAssertFalse(reset.isInteractive)
        XCTAssertNil(reset.tintColor)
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

    private func appearance(_ id: UInt64, _ options: String?) -> Data {
        var body = Data([7])
        put(id, into: &body)
        string("glassAppearance", into: &body)
        if let options {
            body.append(4)
            string(options, into: &body)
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

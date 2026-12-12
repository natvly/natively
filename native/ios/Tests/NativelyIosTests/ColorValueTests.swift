import XCTest
#if canImport(UIKit)
import UIKit
#endif
@testable import NativelyIos

final class ColorValueTests: XCTestCase {
    func testExtendedWireRecordAndMalformedLength() throws {
        let json = Data("[1,0,2,0.5,0.125,0.25,0.75]".utf8)
        var payload = Data([7, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 99, 9])
        var length = UInt32(json.count).littleEndian
        withUnsafeBytes(of: &length) { payload.append(contentsOf: $0) }
        payload.append(json)
        var packet = Data()
        for value: UInt32 in [0x5654414e, 9, 1, UInt32(payload.count)] {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { packet.append(contentsOf: $0) }
        }
        packet.append(payload)
        let decoded = try packet.withUnsafeBytes { try NativelyWireDecoder().decode(buffer: $0) }
        XCTAssertEqual(decoded, [.setProperty(id: 1, name: "c", value: .extendedColorValue(.literal(NativelyColorComponents(a: 0.5, r: 0.125, g: 0.25, b: 0.75, space: 2))))])
        packet[29] = 255 // Declared JSON length exceeds the actual payload.
        XCTAssertThrowsError(try packet.withUnsafeBytes { try NativelyWireDecoder().decode(buffer: $0) })
    }

    func testCanonicalNumericAndP3Conversion() throws {
        let color = try NativelyColor.decode(Data("[1,0,2,0.7,1,0,0]".utf8))
        let value = color.resolved { _ in XCTFail("Unexpected role"); return NativelyColorComponents(argb: 0) }
        XCTAssertEqual(value.space, 2)
        XCTAssertEqual(value.a, 0.7)
        let extended = value.converted(to: 1)
        XCTAssertEqual(extended.r, 1.09306636, accuracy: 0.0000001)
        XCTAssertEqual(extended.g, -0.22674197, accuracy: 0.0000001)
        XCTAssertEqual(extended.b, -0.15013458, accuracy: 0.0000001)
        XCTAssertEqual(value.converted(to: 0).argb, 0xb3ff0000)
    }

    func testDeferredRolesUseSuppliedEnvironment() throws {
        let color = try NativelyColor.decode(Data("[1,2,[1,1,\"label\",4278190080],0.5,null,null,null,null]".utf8))
        XCTAssertTrue(color.isAdaptive)
        let light = color.resolved { name in
            XCTAssertEqual(name, "label")
            return NativelyColorComponents(argb: 0xff000000)
        }
        let dark = color.resolved { _ in NativelyColorComponents(argb: 0xffffffff) }
        XCTAssertEqual(light.argb, 0x80000000)
        XCTAssertEqual(dark.argb, 0x80ffffff)
    }

    func testSourceOverAndNullableLerp() throws {
        let blend = try NativelyColor.decode(Data("[1,5,[1,0,0,0.5,1,0,0],4278190335]".utf8))
        let result = blend.resolved { _ in fatalError("No role expected") }
        XCTAssertEqual(result.a, 1)
        XCTAssertEqual(result.r, 0.5)
        XCTAssertEqual(result.b, 0.5)
        let lerp = try NativelyColor.decode(Data("[1,4,null,4294901760,0.25]".utf8))
        XCTAssertEqual(lerp.resolved { _ in fatalError("No role") }.argb, 0x40ff0000)
    }

    func testMalformedRecordsDoNotBecomeColors() {
        for json in ["true", "-1", "4294967296", "[1,0,3,1,0,0,0]", "[1,0,0,2,0,0,0]", "[1,1,\"invented\",0]", "[1,4,null,null,0.5]", "[1,3,\"red\",0,1.2]"] {
            XCTAssertThrowsError(try NativelyColor.decode(Data(json.utf8)), json)
        }
        XCTAssertEqual(NativelyColor.roleNames.count, 54)
    }

    func testIntegerReplacementRetainsLowBits() throws {
        let color = try NativelyColor.decode(Data("[1,3,\"red\",4278190080,9223372036854775807]".utf8))
        XCTAssertEqual(color.resolved { _ in fatalError("No role") }.argb, 0xffff0000)
    }

    func testEmbeddedThemeRecordsRetainSemanticRolesAndP3() throws {
        let palette = try XCTUnwrap(NativelyThemePalette.decode("[2,1,[1,1,\"systemBlue\",4278190335],null,[1,0,2,0.7,1,0.2,0.1]]"))
        XCTAssertEqual(palette.accent, .role("systemBlue", fallback: .literal(NativelyColorComponents(argb: 0xff0000ff))))
        XCTAssertEqual(palette.surface, .literal(NativelyColorComponents(a: 0.7, r: 1, g: 0.2, b: 0.1, space: 2)))
        #if canImport(UIKit)
        for style: UIUserInterfaceStyle in [.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            XCTAssertEqual(palette.accent!.uiColor().resolvedColor(with: traits), UIColor.systemBlue.resolvedColor(with: traits))
        }
        XCTAssertEqual(NativelyAppBarPaint.decode("[1,[1,0,2,0.7,1,0.2,0.1],[1,1,\"label\",4278190080],null]")?.background, palette.surface)
        #endif
    }

    func testSelfReferentialTintIsRejectedBeforePainting() throws {
        let color = try NativelyColor.decode(Data("[1,2,[1,1,\"tintColor\",4278190080],null,0.2,null,null,null]".utf8))
        XCTAssertFalse(color.canBeViewTint)
        #if canImport(UIKit)
        XCTAssertFalse(NativelyMeasurementHost.validButtonProperty("buttonIconColor", .extendedColorValue(color)))
        XCTAssertNil(NativelyAppBarPaint.decode("[1,null,[1,2,[1,1,\"tintColor\",4278190080],null,0.2,null,null,null],null]"))
        #endif
    }

    #if canImport(UIKit)
    private func packet(_ commands: [Data]) -> Data {
        let payload = commands.reduce(into: Data()) { $0.append($1) }
        var result = Data()
        for value: UInt32 in [0x5654414e, 9, UInt32(commands.count), UInt32(payload.count)] {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { result.append(contentsOf: $0) }
        }
        result.append(payload)
        return result
    }

    @MainActor
    func testCommittedDecorationTracksLocalTraitsAndSnapshotRejectsRetirement() throws {
        let host = NativelyIosHost.shared
        let previous = host.rootView
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 200, height: 200))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        host.rootView = window.rootViewController!.view
        let id: UInt64 = 987812
        func command(_ opcode: UInt8, _ body: (inout Data) -> Void = { _ in }) -> Data {
            var bytes = Data([opcode])
            var little = id.littleEndian
            withUnsafeBytes(of: &little) { bytes.append(contentsOf: $0) }
            body(&bytes)
            return bytes
        }
        func text(_ value: String, to bytes: inout Data) {
            var count = UInt16(value.utf8.count).littleEndian
            withUnsafeBytes(of: &count) { bytes.append(contentsOf: $0) }
            bytes.append(contentsOf: value.utf8)
        }
        func property(_ name: String, _ json: String) -> Data {
            command(7) { bytes in
                text(name, to: &bytes)
                bytes.append(9)
                var count = UInt32(json.utf8.count).littleEndian
                withUnsafeBytes(of: &count) { bytes.append(contentsOf: $0) }
                bytes.append(contentsOf: json.utf8)
            }
        }
        func apply(_ commands: [Data]) -> NativelyWireError {
            packet(commands).withUnsafeBytes { host.applyMutations(buffer: $0) }
        }
        defer {
            _ = apply([command(2)])
            host.rootView = previous
            window.isHidden = true
        }
        let border = "[1,2,[1,1,\"label\",4278190080],0.5,null,null,null,null]"
        let width = command(7) { bytes in
            text("borderWidth", to: &bytes)
            bytes.append(3)
            var value = Double(4).bitPattern.littleEndian
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        XCTAssertEqual(apply([command(1) { text("UIView", to: &$0) }, width, property("borderColor", border)]), .ok)
        let retained = try XCTUnwrap(host.nativeView(id))
        host.rootView!.addSubview(retained)
        retained.frame = CGRect(x: 10, y: 10, width: 80, height: 80)
        host.applyDecorationLayers(view: retained, nodeId: id)
        for style: UIUserInterfaceStyle in [.light, .dark, .light] {
            retained.overrideUserInterfaceStyle = style
            window.layoutIfNeeded()
            let state = try XCTUnwrap(host.getDecorationState(nodeId: id))
            let actual = try XCTUnwrap((state.borderLayers.first as? QuartzCore.CAShapeLayer)?.fillColor)
            let expected = UIColor.label.resolvedColor(with: retained.traitCollection).withAlphaComponent(0.5).cgColor
            XCTAssertEqual(actual, expected)
            XCTAssertTrue(host.nativeView(id) === retained)
        }
        let source = Array(border.utf8)
        var output = [Double](repeating: 0, count: 4)
        var space: UInt32 = 0
        let status = source.withUnsafeBufferPointer { input in
            output.withUnsafeMutableBufferPointer { rgba in
                natively_ios_resolve_color(id, input.baseAddress, UInt32(input.count), rgba.baseAddress, &space)
            }
        }
        XCTAssertEqual(status, 0)
        XCTAssertEqual(output[0], 0.5)
        XCTAssertEqual(space, 1)
        XCTAssertEqual(apply([command(2)]), .ok)
        let retired = source.withUnsafeBufferPointer { input in
            output.withUnsafeMutableBufferPointer { rgba in
                natively_ios_resolve_color(id, input.baseAddress, UInt32(input.count), rgba.baseAddress, &space)
            }
        }
        XCTAssertEqual(retired, NativelyWireError.unknownNodeId.rawValue)
    }

    @MainActor
    func testDynamicNativeLabelAndFixedSnapshotAcrossLocalTraits() throws {
        let source = try NativelyColor.decode(Data("[1,2,[1,1,\"label\",4278190080],0.5,null,null,null,null]".utf8))
        let dynamic = source.uiColor()
        let light = UITraitCollection(traitsFrom: [UITraitCollection(userInterfaceStyle: .light), UITraitCollection(accessibilityContrast: .normal)])
        let dark = UITraitCollection(traitsFrom: [UITraitCollection(userInterfaceStyle: .dark), UITraitCollection(accessibilityContrast: .high)])
        let fixed = source.snapshot(in: light)
        for traits in [light, dark, light] {
            let actual = dynamic.resolvedColor(with: traits)
            let stock = UIColor.label.resolvedColor(with: traits).withAlphaComponent(0.5)
            XCTAssertTrue(actual.isEqual(stock) || actual.cgColor.converted(to: stock.cgColor.colorSpace!, intent: .relativeColorimetric, options: nil) == stock.cgColor)
        }
        XCTAssertEqual(fixed, source.snapshot(in: light))
        XCTAssertNotEqual(fixed, source.snapshot(in: dark))
    }

    @MainActor
    func testP3ComponentsAgainstCoreGraphicsConversion() throws {
        let color = try NativelyColor.decode(Data("[1,0,2,0.7,1,0.2,0.1]".utf8))
        let stock = UIColor(displayP3Red: 1, green: 0.2, blue: 0.1, alpha: 0.7)
        let target = CGColorSpace(name: CGColorSpace.extendedSRGB)!
        let actual = color.uiColor().cgColor.converted(to: target, intent: .relativeColorimetric, options: nil)!
        let expected = stock.cgColor.converted(to: target, intent: .relativeColorimetric, options: nil)!
        for (a, b) in zip(actual.components!, expected.components!) {
            XCTAssertEqual(a, b, accuracy: 0.00001)
        }
    }

    @MainActor
    func testTintedNativeSymbolRetainsAdaptivePaint() throws {
        let color = try NativelyColor.decode(Data("[1,1,\"label\",4278190080]".utf8))
        let symbol = try XCTUnwrap(UIImage(systemName: "circle.fill"))
        let tinted = symbol.withTintColor(color.uiColor(), renderingMode: .alwaysOriginal)
        func pixel(_ image: UIImage, _ style: UIUserInterfaceStyle) -> [UInt8] {
            var result = [UInt8](repeating: 0, count: 4)
            UITraitCollection(userInterfaceStyle: style).performAsCurrent {
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.preferredRange = .standard
                let rendered = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20), format: format).image { _ in
                    image.draw(in: CGRect(x: 0, y: 0, width: 20, height: 20))
                }
                result.withUnsafeMutableBytes { bytes in
                    let context = CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                        bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                    context.draw(rendered.cgImage!, in: CGRect(x: -10, y: -10, width: 20, height: 20))
                }
            }
            return result
        }
        XCTAssertNotEqual(pixel(tinted, .light), pixel(tinted, .dark))
    }

    @MainActor
    func testInheritedTintRoleAndTransformedTint() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let parent = window.rootViewController!.view!
        parent.tintColor = .systemGreen
        let child = UIView(frame: parent.bounds)
        parent.addSubview(child)
        let source = try NativelyColor.decode(Data("[1,1,\"tintColor\",4278190080]".utf8))
        child.tintColor = source.uiColor()
        XCTAssertEqual(child.tintColor, parent.tintColor)
        let transformed = try NativelyColor.decode(Data("[1,2,[1,1,\"tintColor\",4278190080],0.5,null,null,null,null]".utf8))
        child.backgroundColor = transformed.uiColor()
        let snapshot = transformed.snapshot(in: child.traitCollection)
        XCTAssertEqual(snapshot.a, 0.5)
        child.tintColor = transformed.uiColor()
        XCTAssertEqual(child.tintColor.cgColor.alpha, 0.5)
    }
    #endif
}

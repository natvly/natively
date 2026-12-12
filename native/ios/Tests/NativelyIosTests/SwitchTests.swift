import XCTest

#if canImport(UIKit)
import UIKit
@testable import NativelyIos

private let switchId: UInt64 = 984701
private var switchEvents: [[UInt8]] = []

final class SwitchTests: XCTestCase {
    @MainActor
    func testNativeFitAndAtomicV31Validation() throws {
        let host = NativelyIosHost.shared
        let previous = host.rootView
        let root = UIView()
        host.rootView = root
        defer {
            host.rootView = previous
            withExtendedLifetime(root) {}
        }
        let serial = try NativelyMeasurementHost.currentButtonContext().serial
        let record = [UInt8(16), 0, 0, 0, 7, 0, 0, 0] + little(serial)

        let good = measure(record)
        let stock = UISwitch(frame: .zero).intrinsicContentSize
        XCTAssertEqual(good.status, 0)
        XCTAssertEqual(good.length, 44)
        XCTAssertEqual(bits(good.bytes, 16), Double(stock.width).bitPattern)
        XCTAssertEqual(bits(good.bytes, 24), Double(stock.height).bitPattern)
        XCTAssertEqual(bits(good.bytes, 32), (-1.0).bitPattern)

        for offset in [0, 4, 6, 8] {
            var bad = record
            bad[offset] ^= 1
            let rejected = measure(record + bad, count: 2)
            XCTAssertNotEqual(rejected.status, 0)
            XCTAssertEqual(rejected.length, 0)
            XCTAssertTrue(rejected.bytes.allSatisfy { $0 == 0x5a })
        }
        XCTAssertEqual(natively_ios_switch_abi_version(), 1)
    }

    @MainActor
    func testHostProjectsLabelAndDoesNotEchoProgrammaticValue() throws {
        let host = NativelyIosHost.shared
        let previousRoot = host.rootView
        let previousDispatcher = host.eventDispatcher
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let root = controller.view!
        host.rootView = root
        switchEvents = []
        host.eventDispatcher = { node, name, payload, count in
            guard node == switchId, let name, String(cString: name) == "switchChanged",
                  let payload else { return }
            switchEvents.append(Array(UnsafeBufferPointer(start: payload, count: Int(count))))
        }
        defer {
            _ = apply([[2] + little(switchId)])
            host.rootView = previousRoot
            host.eventDispatcher = previousDispatcher
            switchEvents = []
            window.isHidden = true
        }

        let create = [UInt8(1)] + little(switchId) + string("NativeSwitch")
        let register = [UInt8(8)] + little(switchId) + string("switchChanged")
        XCTAssertEqual(apply([create, boolean("enabled", true), boolean("checked", false),
                              property("semanticsLabel", [4] + string("Alerts")), register]), .ok)
        let control = try XCTUnwrap(host.nativeView(switchId) as? UISwitch)
        root.addSubview(control)
        control.sizeToFit()
        let stock = UISwitch(frame: .zero)
        root.addSubview(stock)
        XCTAssertEqual(control.isAccessibilityElement, stock.isAccessibilityElement)
        XCTAssertEqual(control.accessibilityLabel, "Alerts")

        XCTAssertEqual(apply([boolean("checked", true)]), .ok)
        XCTAssertTrue(control.isOn)
        XCTAssertTrue(switchEvents.isEmpty)
        XCTAssertTrue(host.nativeView(switchId) === control)
        XCTAssertEqual(control.accessibilityValue, stockOnValue())

        stock.isOn = true
        let stockActivated = stock.accessibilityActivate()
        XCTAssertEqual(control.accessibilityActivate(), stockActivated)
        XCTAssertEqual(control.isOn, stock.isOn)
        XCTAssertEqual(switchEvents, stockActivated && !stock.isOn ? [[0]] : [])
        print("SWITCH_AX_ACTIVATION return=\(stockActivated) value=\(stock.isOn)")
        switchEvents = []

        control.setOn(false, animated: false)
        control.sendActions(for: .valueChanged)
        XCTAssertEqual(switchEvents, [[0]])

        XCTAssertEqual(apply([boolean("enabled", false), property("semanticsLabel", [0])]), .ok)
        XCTAssertFalse(control.isEnabled)
        XCTAssertNil(control.accessibilityLabel)
        control.sendActions(for: .valueChanged)
        XCTAssertEqual(switchEvents, [[0]])
    }

    private func stockOnValue() -> String? {
        let stock = UISwitch(frame: .zero)
        stock.isOn = true
        return stock.accessibilityValue
    }

    private func little<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        var word = value.littleEndian
        return withUnsafeBytes(of: &word) { Array($0) }
    }

    private func bits(_ data: [UInt8], _ offset: Int) -> UInt64 {
        data[offset..<(offset + 8)].enumerated().reduce(0) {
            $0 | UInt64($1.element) << ($1.offset * 8)
        }
    }

    private func string(_ value: String) -> [UInt8] {
        little(UInt16(value.utf8.count)) + value.utf8
    }

    private func boolean(_ name: String, _ value: Bool) -> [UInt8] {
        property(name, [1, value ? 1 : 0])
    }

    private func property(_ name: String, _ encoded: [UInt8]) -> [UInt8] {
        [7] + little(switchId) + string(name) + encoded
    }

    private func apply(_ mutations: [[UInt8]]) -> NativelyWireError {
        let body = mutations.flatMap { $0 }
        let header: [UInt32] = [0x5654_414e, 9, UInt32(mutations.count), UInt32(body.count)]
        let bytes = header.flatMap(little) + body
        return bytes.withUnsafeBytes { NativelyIosHost.shared.applyMutations(buffer: $0) }
    }

    private func measure(_ body: [UInt8], count: UInt32 = 1)
        -> (status: Int32, length: UInt64, bytes: [UInt8]) {
        let header: [UInt32] = [0x4d54_414e, 31, count, UInt32(body.count)]
        let request = header.flatMap(little) + body
        var output = [UInt8](repeating: 0x5a, count: 72)
        var length: UInt64 = 999
        let status = request.withUnsafeBufferPointer { input in
            output.withUnsafeMutableBufferPointer { output in
                NativelyMeasurementHost.measureBatch(
                    requestBytes: input.baseAddress!, requestLen: UInt64(input.count),
                    responseBytes: output.baseAddress!, responseCapacity: UInt64(output.count),
                    outResponseLen: &length)
            }
        }
        return (status, length, output)
    }
}
#endif

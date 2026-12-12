import XCTest

#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class SliderTests: XCTestCase {
    @MainActor
    func testStockFittingAndAtomicV32Validation() throws {
        let host = NativelyIosHost.shared
        let previous = host.rootView
        let root = UIView()
        host.rootView = root
        defer {
            host.rootView = previous
            withExtendedLifetime(root) {}
        }
        let serial = try NativelyMeasurementHost.currentButtonContext().serial
        let record = [UInt8(24), 0, 0, 0, 8, 0, 0, 0] + little(serial) + little(240.0.bitPattern)
        let result = measure(record, count: 1)
        XCTAssertEqual(natively_ios_slider_abi_version(), 1)
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.written, 44)
        XCTAssertEqual(bits(result.output, 16), 240.0.bitPattern)
        XCTAssertEqual(bits(result.output, 24), Double(UISlider().intrinsicContentSize.height).bitPattern)

        for offset in [0, 4, 6, 8] {
            var bad = record
            bad[offset] ^= 1
            let rejected = measure(record + bad, count: 2)
            XCTAssertNotEqual(rejected.status, 0)
            XCTAssertEqual(rejected.written, 0)
            XCTAssertTrue(rejected.output.allSatisfy { $0 == 0x5a })
        }
        let narrow = Array(record.prefix(16)) + little(1.0.bitPattern)
        XCTAssertNotEqual(measure(narrow, count: 1).status, 0)
    }

    @MainActor
    func testProgrammaticAndDirectAdjustmentsUseTheStockControl() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let frame = CGRect(x: 20, y: 150, width: 240, height: 44)
        let stock = UISlider(frame: frame)
        let control = NativelySlider(frame: frame)
        controller.view.addSubview(stock)
        controller.view.addSubview(control)
        var reports: [[UInt8]] = []
        control.onPositionReport = { reports.append($0) }

        stock.setValue(0.25, animated: false)
        control.applyPosition(0.25)
        XCTAssertTrue(reports.isEmpty)
        XCTAssertEqual(control.value, stock.value)
        stock.accessibilityIncrement()
        control.accessibilityIncrement()
        XCTAssertEqual(control.value, stock.value)
        // This XCTest host can leave both controls outside active scene
        // delivery. The application driver independently exercises a
        // successful native accessibility adjustment.
        let expected = stock.value == 0.25 ? [] : [[UInt8(2)] + little(stock.value.bitPattern)]
        XCTAssertEqual(reports, expected)
    }

    private func little<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        var littleValue = value.littleEndian
        return withUnsafeBytes(of: &littleValue) { Array($0) }
    }

    private func bits(_ output: [UInt8], _ offset: Int) -> UInt64 {
        output[offset..<(offset + 8)].enumerated().reduce(0) {
            $0 | UInt64($1.element) << ($1.offset * 8)
        }
    }

    private func measure(_ records: [UInt8], count: UInt32)
        -> (status: Int32, written: UInt64, output: [UInt8]) {
        let request = little(UInt32(0x4d54414e)) + little(UInt32(32)) + little(count)
            + little(UInt32(records.count)) + records
        var output = [UInt8](repeating: 0x5a, count: 16 + Int(count) * 28)
        var written: UInt64 = 77
        let status = request.withUnsafeBufferPointer { input in
            output.withUnsafeMutableBufferPointer { result in
                natively_ios_measure_text(input.baseAddress, UInt64(input.count),
                    result.baseAddress, UInt64(result.count), &written)
            }
        }
        return (status, written, output)
    }
}
#endif

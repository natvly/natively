import XCTest

#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class SegmentedButtonTests: XCTestCase {
    @MainActor
    func testV34FitsStockAndRejectsAnInvalidSecondRecordAtomically() throws {
        let host = NativelyIosHost.shared
        let previous = host.rootView
        let root = UIView()
        host.rootView = root
        defer { host.rootView = previous }

        let serial = try NativelyMeasurementHost.currentButtonContext().serial
        let titles = ["Daily", "Weekly", "Monthly"]
        let input = [UInt8](#"["Daily","Weekly","Monthly"]"#.utf8)
        let record = little(UInt32(16 + input.count)) + [10, 0, 0, 0] + little(serial) + input
        let result = measure(record + record)
        let stock = UISegmentedControl(items: titles).sizeThatFits(.zero)

        XCTAssertEqual(natively_ios_segmented_button_abi_version(), 1)
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.written, 72)
        for start in [16, 44] {
            XCTAssertEqual(bits(result.output, start), Double(stock.width).bitPattern)
            XCTAssertEqual(bits(result.output, start + 8), Double(stock.height).bitPattern)
        }

        var malformed = record
        malformed[6] = 1
        let failure = measure(record + malformed)
        XCTAssertNotEqual(failure.status, 0)
        XCTAssertEqual(failure.written, 0)
        XCTAssertTrue(failure.output.allSatisfy { $0 == 0x5a })
    }

    @MainActor
    func testOrderEnablementAndSelectedTokenRemainIndependent() {
        let control = NativelySegmentedButton(frame: .zero)
        var proposed: [UInt32] = []
        control.onSelection = { proposed.append($0) }
        XCTAssertTrue(control.applyProperty("segmentSelection", .intValue(2)))
        XCTAssertTrue(control.applyProperty("segmentDescriptor", .stringValue(#"[1,[[1,"Daily",true],[2,"Weekly",false]]]"#)))
        XCTAssertEqual(control.selectedSegmentIndex, 1)
        XCTAssertFalse(control.isEnabledForSegment(at: 1))

        XCTAssertTrue(control.applyProperty("segmentDescriptor", .stringValue(#"[1,[[2,"Weekly",false],[1,"Daily",true]]]"#)))
        XCTAssertEqual(control.selectedSegmentIndex, 0)
        XCTAssertEqual(control.titleForSegment(at: 0), "Weekly")
        XCTAssertTrue(control.applyProperty("enabled", .boolValue(false)))
        XCTAssertFalse(control.isEnabledForSegment(at: 0))
        XCTAssertFalse(control.isEnabledForSegment(at: 1))
        XCTAssertTrue(control.applyProperty("enabled", .boolValue(true)))
        XCTAssertFalse(control.isEnabledForSegment(at: 0))
        XCTAssertTrue(control.isEnabledForSegment(at: 1))
        XCTAssertTrue(proposed.isEmpty)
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

    private func measure(_ records: [UInt8]) -> (status: Int32, written: UInt64, output: [UInt8]) {
        let request = little(UInt32(0x4d54414e)) + little(UInt32(34)) + little(UInt32(2))
            + little(UInt32(records.count)) + records
        var output = [UInt8](repeating: 0x5a, count: 72)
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

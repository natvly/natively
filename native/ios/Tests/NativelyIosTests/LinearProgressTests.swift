import XCTest

#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class LinearProgressTests: XCTestCase {
    @MainActor
    func testRetainedLeafPresentsOnlyTheCurrentNativeIndicator() throws {
        let control = NativelyLinearProgress(frame: CGRect(x: 0, y: 0, width: 250, height: 40))
        XCTAssertFalse(control.isUserInteractionEnabled)
        XCTAssertTrue(control.applyProperty("semanticsLabel", .stringValue("Transfer")))
        XCTAssertTrue(control.applyProperty("linearProgressValue", .doubleValue(0.4)))
        control.layoutSubviews()
        let bar = try XCTUnwrap(control.subviews.first as? UIProgressView)
        XCTAssertEqual(control.subviews.count, 1)
        XCTAssertEqual(bar.progress, 0.4, accuracy: 0.0001)
        XCTAssertEqual(bar.accessibilityLabel, "Transfer")

        XCTAssertTrue(control.applyProperty("linearProgressValue", .nullValue))
        control.layoutSubviews()
        let spinner = try XCTUnwrap(control.subviews.first as? UIActivityIndicatorView)
        XCTAssertEqual(control.subviews.count, 1)
        XCTAssertNil(bar.superview)
        XCTAssertEqual(spinner.style, .medium)
        XCTAssertEqual(spinner.accessibilityLabel, "Transfer")
        XCTAssertFalse(spinner.accessibilityValue?.contains("%") ?? false)
        XCTAssertEqual(spinner.center.x, control.bounds.midX)
        XCTAssertEqual(spinner.intrinsicContentSize, UIActivityIndicatorView(style: .medium).intrinsicContentSize)

        XCTAssertTrue(control.applyProperty("linearProgressValue", .doubleValue(0.65)))
        XCTAssertTrue(control.subviews.first === bar)
        XCTAssertNil(spinner.superview)
        XCTAssertFalse(spinner.isAnimating)
        XCTAssertEqual(bar.progress, 0.65, accuracy: 0.0001)
    }

    @MainActor
    func testV33FitsBothModesAndRejectsReservedBitsAtomically() throws {
        let host = NativelyIosHost.shared
        let previous = host.rootView
        let root = UIView()
        host.rootView = root
        defer {
            host.rootView = previous
            withExtendedLifetime(root) {}
        }
        let serial = try NativelyMeasurementHost.currentButtonContext().serial
        let bar = [UInt8(32), 0, 0, 0, 9, 0, 0, 0] + little(serial) +
            little(250.0.bitPattern) + [0, 0, 0, 0, 0, 0, 0, 0]
        var spinner = bar
        spinner[24] = 1
        let valid = measure(bar + spinner, count: 2)
        XCTAssertEqual(natively_ios_linear_progress_abi_version(), 1)
        XCTAssertEqual(valid.status, 0)
        XCTAssertEqual(valid.written, 72)
        XCTAssertEqual(bits(valid.output, 16), 250.0.bitPattern)
        XCTAssertEqual(bits(valid.output, 24), Double(UIProgressView(progressViewStyle: .default).intrinsicContentSize.height).bitPattern)
        XCTAssertEqual(bits(valid.output, 44), 250.0.bitPattern)
        XCTAssertEqual(bits(valid.output, 52), Double(UIActivityIndicatorView(style: .medium).intrinsicContentSize.height).bitPattern)

        spinner[25] = 1
        let rejected = measure(bar + spinner, count: 2)
        XCTAssertNotEqual(rejected.status, 0)
        XCTAssertEqual(rejected.written, 0)
        XCTAssertTrue(rejected.output.allSatisfy { $0 == 0x5a })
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
        let request = little(UInt32(0x4d54414e)) + little(UInt32(33)) + little(count)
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

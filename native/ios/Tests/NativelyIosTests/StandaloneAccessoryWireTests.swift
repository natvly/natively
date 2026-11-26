import XCTest
@testable import NativelyIos

final class StandaloneAccessoryWireTests: XCTestCase {
    #if canImport(UIKit)
    func testLegacyAccessoryUnderlapRequiresIOS18() async throws {
        try await MainActor.run {
            let standalone = #"[0,true,false,[["Home","house",null,true],["Calls","phone",null,true]],{"version":13,"iosBottomAccessoryRoot":23}]"#
            let legacy = standalone.replacingOccurrences(of: "\"version\":13", with: "\"version\":12")
            let paired = #"[0,[[11,"Home","house",null],[12,"Calls","phone",null]],{"version":13,"iosBottomAccessoryRoot":23}]"#
            let invalid = standalone.replacingOccurrences(of: "Root\":23", with: "Root\":0")
            let bar = NativelyNavigationBarView.Configuration.self
            let config = try XCTUnwrap(bar.decode(standalone, osMajorVersion: 18))
            let shell = NativelyTabShellView.Configuration.self
            let pairedConfig = try XCTUnwrap(shell.decode(paired, osMajorVersion: 18))

            XCTAssertTrue(config.overlapsLegacyAccessory)
            XCTAssertEqual(config.accessoryRoot, 23)
            XCTAssertTrue(pairedConfig.overlapsLegacyAccessory)
            XCTAssertEqual(pairedConfig.accessoryRoot, 23)
            XCTAssertEqual(bar.decode(legacy, osMajorVersion: 18)?.overlapsLegacyAccessory, false)
            for otherOS in [15, 17, 19, 26, 27] {
                XCTAssertNil(bar.decode(standalone, osMajorVersion: otherOS))
                XCTAssertNil(shell.decode(paired, osMajorVersion: otherOS))
            }
            XCTAssertNil(bar.decode(invalid, osMajorVersion: 18))
        }
    }
    #endif

    func testFrameBatchMustCoverTheEntireLiveScope() throws {
        let left = frame(id: 8, x: 15, width: 24)
        let right = frame(id: 9, x: 246.333, width: 36)
        let valid = try decode([left, right])
        XCTAssertEqual(valid.map { $0.0 }, [8, 9])
        XCTAssertEqual(valid.map { $0.1 }, [
            CGRect(x: 15, y: 8, width: 24, height: 32),
            CGRect(x: 246.333, y: 8, width: 36, height: 32)
        ])

        assertRejected([left], .invalidLength)
        assertRejected([left, right, frame(id: 10, x: 5, width: 30)], .invalidLength)
        assertRejected([left, left], .duplicateNodeId)
        assertRejected([left, frame(id: 10, x: 5, width: 30)], .unknownNodeId)
        assertRejected([left, frame(id: 9, x: 4, width: -1)], .invalidGeometry)
        assertRejected([left, frame(id: 9, x: .infinity, width: 1)], .invalidGeometry)
        let large = Double(Float.greatestFiniteMagnitude)
        assertRejected([left, frame(id: 9, x: large, width: large)], .invalidGeometry)
    }

    private func assertRejected(
        _ records: [[UInt8]], _ expected: NativelyWireError,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try decode(records), file: file, line: line) { error in
            XCTAssertEqual(error as? NativelyWireError, expected, file: file, line: line)
        }
    }

    private func decode(_ records: [[UInt8]]) throws -> [(UInt64, CGRect)] {
        let payload = records.flatMap { $0 }
        let header = littleEndian(UInt32(0x5654414e))
            + littleEndian(NativelyWireDecoder.abiVersion)
            + littleEndian(UInt32(records.count))
            + littleEndian(UInt32(payload.count))
        return try (header + payload).withUnsafeBytes {
            try NativelyWireDecoder().decodeStandaloneAccessoryFrames(buffer: $0, expected: [8, 9])
        }
    }

    private func frame(id: UInt64, x: Double, width: Double) -> [UInt8] {
        [0x06] + littleEndian(id)
            + [x, 8.0, width, 32.0].flatMap { littleEndian($0.bitPattern) }
    }

    private func littleEndian<T: FixedWidthInteger>(_ value: T) -> [UInt8] {
        var value = value.littleEndian
        return withUnsafeBytes(of: &value, Array.init)
    }
}

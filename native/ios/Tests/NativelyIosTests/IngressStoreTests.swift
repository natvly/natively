import XCTest
@testable import NativelyIos

private var signalledEpochs: [UInt64] = []
private func recordSignal(_ epoch: UInt64) { signalledEpochs.append(epoch) }

final class IngressStoreTests: XCTestCase {
    func testColdWarmAcknowledgementAndRebind() {
        let store = NativelyIngressStore(incarnation: 71)
        XCTAssertEqual(store.capture("https://example.com/app?x=1", cold: true), 1)
        XCTAssertEqual(store.capture("https://example.com/app?x=1", cold: false), 2)

        var fields = [UInt64](repeating: 0, count: 4)
        var bytes = [UInt8](repeating: 0, count: 8192)
        func read(_ initial: Bool, _ epoch: UInt64, _ capacity: UInt32 = 8192) -> Int32 {
            fields.withUnsafeMutableBytes { record in
                bytes.withUnsafeMutableBufferPointer { buffer in
                    store.read(initial: initial, epoch: epoch,
                               record: record.baseAddress, buffer: buffer.baseAddress,
                               capacity: capacity)
                }
            }
        }

        XCTAssertEqual(read(true, 1, 2), 2)
        XCTAssertEqual(fields, [71, 1, 1, 27])
        XCTAssertEqual(read(true, 1), 0)
        XCTAssertEqual(String(bytes: bytes.prefix(Int(fields[3])), encoding: .utf8),
                       "https://example.com/app?x=1")

        signalledEpochs.removeAll()
        XCTAssertEqual(store.bind(epoch: 1, notification: recordSignal), 0)
        XCTAssertEqual(signalledEpochs, [1])
        XCTAssertEqual(read(false, 1), 0)
        XCTAssertEqual(fields[1], 2)
        XCTAssertEqual(store.acknowledge(epoch: 1, incarnation: 71, sequence: 1), 0)
        XCTAssertEqual(store.acknowledge(epoch: 1, incarnation: 71, sequence: 1), 0)
        XCTAssertEqual(read(true, 1), 1)
        XCTAssertEqual(store.acknowledge(epoch: 1, incarnation: 72, sequence: 2), -2)

        store.unbind(epoch: 1)
        XCTAssertEqual(read(false, 1), -2)
        XCTAssertEqual(read(false, 2), 0)
        XCTAssertEqual(fields.prefix(3), [71, 2, 2])
        XCTAssertEqual(store.acknowledge(epoch: 2, incarnation: 71, sequence: 2), 0)
        XCTAssertEqual(read(false, 2), 1)
    }

    func testSecondColdDeliveryBecomesWarmWithoutURIEqualityDeduplication() {
        let store = NativelyIngressStore(incarnation: 9)
        XCTAssertEqual(store.capture("https://example.com/a", cold: true), 1)
        XCTAssertEqual(store.capture("https://example.com/a", cold: true), 2)

        var fields = [UInt64](repeating: 0, count: 4)
        var bytes = [UInt8](repeating: 0, count: 64)
        let result = fields.withUnsafeMutableBytes { record in
            bytes.withUnsafeMutableBufferPointer { buffer in
                store.read(initial: false, epoch: 1,
                           record: record.baseAddress, buffer: buffer.baseAddress,
                           capacity: 64)
            }
        }
        XCTAssertEqual(result, 0)
        XCTAssertEqual(fields[1], 2)
    }

    func testAmbiguousColdConnectionCannotChooseAnArbitraryActivity() {
        let store = NativelyIngressStore(incarnation: 11)
        store.rejectAmbiguousInitial()

        var fields = [UInt64](repeating: 0, count: 4)
        var bytes = [UInt8](repeating: 0, count: 1)
        let result = fields.withUnsafeMutableBytes { record in
            bytes.withUnsafeMutableBufferPointer { buffer in
                store.read(initial: true, epoch: 1,
                           record: record.baseAddress, buffer: buffer.baseAddress,
                           capacity: 1)
            }
        }

        XCTAssertEqual(result, -3)
        XCTAssertEqual(store.capture("https://example.com/later", cold: false), 1)
    }

    func testMalformedColdActivityIsReportedInsteadOfFallingBack() {
        let store = NativelyIngressStore(incarnation: 12)
        store.rejectMalformedInitial()

        var fields = [UInt64](repeating: 0, count: 4)
        var bytes = [UInt8](repeating: 0, count: 1)
        let result = fields.withUnsafeMutableBytes { record in
            bytes.withUnsafeMutableBufferPointer { buffer in
                store.read(initial: true, epoch: 1,
                           record: record.baseAddress, buffer: buffer.baseAddress,
                           capacity: 1)
            }
        }

        XCTAssertEqual(result, -4)
    }

    func testUnbindStopsSignalsAndPreservesWarmIdentityAcrossRebind() {
        let store = NativelyIngressStore(incarnation: 83)
        signalledEpochs.removeAll()

        XCTAssertEqual(store.bind(epoch: 4, notification: recordSignal), 0)
        XCTAssertEqual(store.capture("https://example.com/first", cold: false), 1)
        XCTAssertEqual(signalledEpochs, [4])

        store.unbind(epoch: 4)
        XCTAssertEqual(store.capture("https://example.com/second", cold: false), 2)
        XCTAssertEqual(signalledEpochs, [4])
        XCTAssertEqual(store.bind(epoch: 4, notification: recordSignal), -2)
        XCTAssertEqual(store.bind(epoch: 5, notification: recordSignal), 0)
        XCTAssertEqual(signalledEpochs, [4, 5])

        var fields = [UInt64](repeating: 0, count: 4)
        var bytes = [UInt8](repeating: 0, count: 64)
        func read() -> Int32 {
            fields.withUnsafeMutableBytes { record in
                bytes.withUnsafeMutableBufferPointer { buffer in
                    store.read(initial: false, epoch: 5,
                               record: record.baseAddress, buffer: buffer.baseAddress,
                               capacity: 64)
                }
            }
        }

        XCTAssertEqual(read(), 0)
        XCTAssertEqual(fields.prefix(3), [83, 1, 5])
        XCTAssertEqual(store.acknowledge(epoch: 5, incarnation: 83, sequence: 1), 0)
        XCTAssertEqual(read(), 0)
        XCTAssertEqual(fields[1], 2)
    }
}

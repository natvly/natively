import XCTest
@testable import NativelyIos

final class NavigationTransactionTests: XCTestCase {
    private let home = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
    private let detail = NativelyNavigationPresentation(lifetime: 2, presentation: 2, root: 20, presenter: 0, kind: 0)
    private let id = NativelyNavigationIdentity(epoch: 1, navigator: 9, transaction: 3, revision: 1)

    func testMeasuredGenerationAndLayoutGateBegin() throws {
        let tx = NativelyNavigationTransaction(identity: id, before: [home], desired: [home, detail])
        XCTAssertTrue(tx.requestBegin(id))
        XCTAssertNil(try tx.begin(id))
        try tx.measured(2, generation: 1)
        XCTAssertTrue(tx.contentReady(id, presentation: 2, generation: 1))
        XCTAssertNil(try tx.begin(id))
        try tx.measured(2, generation: 2)
        tx.contentLaidOut(2, generation: 1)
        XCTAssertFalse(tx.contentReady(id, presentation: 2, generation: 1))
        XCTAssertNil(try tx.begin(id))
        XCTAssertTrue(tx.contentReady(id, presentation: 2, generation: 2))
        tx.contentLaidOut(2, generation: 2)
        XCTAssertEqual(try tx.begin(id)?[2], 3)
        XCTAssertEqual(tx.phase, 1)
        XCTAssertNil(try tx.begin(id))
        XCTAssertThrowsError(try tx.measured(2, generation: 3))
    }

    func testCancelledPopReleasesNothingAndRejectsWrongAcknowledgement() throws {
        let tx = NativelyNavigationTransaction(identity: id, before: [home, detail], desired: [home])
        XCTAssertTrue(tx.requestBegin(id))
        XCTAssertNotNil(try tx.begin(id))
        let event = try tx.settle(outcome: 1, actual: [home, detail])
        XCTAssertEqual(event[2], 4)
        XCTAssertEqual(event[39], 1)
        XCTAssertEqual(event[40], 1) // Cancellation preserves revision 1.
        XCTAssertEqual(try tx.settle(outcome: 1, actual: [home, detail]), event)
        XCTAssertThrowsError(try tx.settle(outcome: 0, actual: [home]))
        var ack = NativelyNavigationCommand(action: 4, identity: id, outcome: 0, actualRevision: 2)
        XCTAssertNil(tx.acknowledge(ack))
        ack.outcome = 1; ack.actualRevision = 1
        XCTAssertEqual(tx.acknowledge(ack), [])
        XCTAssertNil(try tx.released(ack, actualReleased: [2]))
        XCTAssertEqual(try tx.released(ack, actualReleased: [])?[2], 5)
        XCTAssertEqual(tx.phase, 3)
        XCTAssertNil(try tx.released(ack, actualReleased: []))
    }

    func testCommitRetainsExitUntilExactRelease() throws {
        let tx = NativelyNavigationTransaction(identity: id, before: [home, detail], desired: [home])
        XCTAssertTrue(tx.requestBegin(id))
        XCTAssertNotNil(try tx.begin(id))
        XCTAssertThrowsError(try tx.settle(outcome: 0, actual: [home, detail]))
        let event = try tx.settle(outcome: 0, actual: [home])
        XCTAssertEqual(event[40], 2)
        let ack = NativelyNavigationCommand(action: 4, identity: id, outcome: 0, actualRevision: 2)
        XCTAssertEqual(tx.acknowledge(ack), [2])
        XCTAssertNil(try tx.released(ack, actualReleased: []))
        XCTAssertEqual(tx.phase, 2)
        XCTAssertEqual(try tx.released(ack, actualReleased: [2])?[2], 5)
    }
}

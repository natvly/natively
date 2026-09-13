import XCTest
@testable import NativelyIos

private var sReceivedNodeId: UInt64 = 0
private var sReceivedEventType: String = ""
private var sEventCount: Int = 0

private func testEventDispatcher(
    nodeId: UInt64,
    eventTypePtr: UnsafePointer<CChar>?,
    payload: UnsafePointer<UInt8>?,
    payloadLen: Int
) {
    sReceivedNodeId = nodeId
    if let ptr = eventTypePtr {
        sReceivedEventType = String(cString: ptr)
    }
    sEventCount += 1
}

final class NativelyIosTests: XCTestCase {

    override func setUp() {
        super.setUp()
        NativelyIosHost.shared.reset()
    }

    override func tearDown() {
        NativelyIosHost.shared.reset()
        super.tearDown()
    }

    // Helper to convert hex string to Data
    private func dataFromHex(_ hex: String) -> Data {
        var data = Data()
        var temp = ""
        for char in hex {
            temp.append(char)
            if temp.count == 2 {
                if let byte = UInt8(temp, radix: 16) {
                    data.append(byte)
                }
                temp = ""
            }
        }
        return data
    }

    func testHeaderDecodingAndValidation() throws {
        let decoder = NativelyWireDecoder()

        // Null/empty buffer
        let emptyData = Data()
        try emptyData.withUnsafeBytes { raw in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .bufferTooSmall)
            }
        }

        // Bad magic
        var badMagic = Data(repeating: 0, count: 16)
        badMagic[0] = 0xAA
        try badMagic.withUnsafeBytes { raw in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .invalidMagic)
            }
        }

        // Bad ABI version
        let goodHeader: [UInt8] = [
            0x4E, 0x41, 0x54, 0x56, // Magic
            0x02, 0x00, 0x00, 0x00, // Version 2 (unsupported)
            0x00, 0x00, 0x00, 0x00, // Count 0
            0x00, 0x00, 0x00, 0x00  // Length 0
        ]
        try Data(goodHeader).withUnsafeBytes { raw in
            XCTAssertThrowsError(try decoder.decode(buffer: raw)) { error in
                XCTAssertEqual(error as? NativelyWireError, .unsupportedVersion)
            }
        }
    }

    func testCanonicalAbiGoldenVectors() throws {
        let decoder = NativelyWireDecoder()

        // 1. empty_batch
        let emptyHex = "4e415456010000000000000000000000"
        let emptyData = dataFromHex(emptyHex)
        try emptyData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertTrue(commands.isEmpty)
        }

        // 2. create_single_view
        let createHex = "4e415456010000000100000011000000012a000000000000000600554956696577"
        let createData = dataFromHex(createHex)
        try createData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .createNode(id: 42, viewType: "UIView"))
        }

        // 3. set_frame_basic
        let frameHex = "4e415456010000000100000029000000062a000000000000000000000000002440000000000000344000000000000059400000000000006940"
        let frameData = dataFromHex(frameHex)
        try frameData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .setFrame(id: 42, x: 10.0, y: 20.0, width: 100.0, height: 200.0))
        }

        // 4. set_property_int_color
        let propHex = "4e41545601000000010000001f000000072a000000000000000f006261636b67726f756e64436f6c6f720700ff00ff"
        let propData = dataFromHex(propHex)
        try propData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .setProperty(id: 42, name: "backgroundColor", value: .colorValue(0xFF00FF00)))
        }

        // 5. insert_child_basic
        let insertHex = "4e4154560100000001000000150000000301000000000000002a0000000000000000000000"
        let insertData = dataFromHex(insertHex)
        try insertData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .insertChild(parentId: 1, childId: 42, index: 0))
        }

        // 6. register_event_tap
        let regHex = "4e415456010000000100000010000000082a0000000000000005006f6e546170"
        let regData = dataFromHex(regHex)
        try regData.withUnsafeBytes { raw in
            let commands = try decoder.decode(buffer: raw)
            XCTAssertEqual(commands.count, 1)
            XCTAssertEqual(commands[0], .registerEvent(id: 42, eventType: "onTap"))
        }
    }

    func testRegistryLifecycleAndSameObjectIdentity() {
        let host = NativelyIosHost.shared

        // Create node 42
        let createData = dataFromHex("4e415456010000000100000011000000012a000000000000000600554956696577")
        createData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        XCTAssertEqual(host.registry.count, 1)
        guard let view1 = host.registry[42] else {
            XCTFail("View 42 must exist")
            return
        }

        // Duplicate create 42 should fail
        createData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .nodeAlreadyExists)
        }

        // Update frame on node 42
        let frameData = dataFromHex("4e415456010000000100000029000000062a000000000000000000000000002440000000000000344000000000000059400000000000006940")
        frameData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let view2 = host.registry[42] else {
            XCTFail("View 42 must still exist")
            return
        }

        // SAME-VIEW IDENTITY ACCEPTANCE REQUIREMENT:
        XCTAssertTrue(view1 === view2, "Compatible property/frame update must preserve identical UIView object")
        XCTAssertEqual(view2.frame, CGRect(x: 10, y: 20, width: 100, height: 200))

        // Update backgroundColor property on node 42
        let propData = dataFromHex("4e41545601000000010000001f000000072a000000000000000f006261636b67726f756e64436f6c6f720700ff00ff")
        propData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let view3 = host.registry[42] else {
            XCTFail("View 42 must still exist")
            return
        }
        XCTAssertTrue(view1 === view3, "Property update must preserve same UIView instance")

        // Delete node 42
        // Header (16) + opcode 0x02 + id 42 (8) = 25 bytes. payload = 9
        let deleteHex = "4e415456010000000100000009000000022a00000000000000"
        let deleteData = dataFromHex(deleteHex)
        deleteData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        XCTAssertEqual(host.registry.count, 0)
        XCTAssertNil(host.registry[42])

        // Unknown delete should fail
        deleteData.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .nodeNotFound)
        }
    }

    func testRetainedChildReparentingPreservesIdentity() {
        let host = NativelyIosHost.shared
        let root = UIView()
        host.rootView = root

        // Build: Root (0) -> Parent (10) -> Child (20)
        // Create 10, Create 20, Insert 10 into 0, Insert 20 into 10
        // Batch 1: Create 10, Create 20, Insert 10 into 0 at 0, Insert 20 into 10 at 0
        // We encode this batch directly via commands
        let commands1: [NativelyCommand] = [
            .createNode(id: 10, viewType: "UIView"),
            .createNode(id: 20, viewType: "UIView"),
            .insertChild(parentId: 0, childId: 10, index: 0),
            .insertChild(parentId: 10, childId: 20, index: 0)
        ]

        // Manually build buffer for commands1
        let b1 = buildBatchBuffer(commands: commands1)
        b1.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let childViewBefore = host.registry[20] else {
            XCTFail("Child 20 must exist")
            return
        }
        XCTAssertEqual(childViewBefore.superview, host.registry[10])

        // Batch 2: Reparent Child 20 to Root 0, Remove 20 from 10, Delete 10
        let commands2: [NativelyCommand] = [
            .insertChild(parentId: 0, childId: 20, index: 0),
            .deleteNode(id: 10)
        ]
        let b2 = buildBatchBuffer(commands: commands2)
        b2.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .ok)
        }

        guard let childViewAfter = host.registry[20] else {
            XCTFail("Child 20 must survive deletion of Parent 10")
            return
        }

        XCTAssertTrue(childViewBefore === childViewAfter, "Child 20 MUST preserve exact same UIView identity across reparenting")
        XCTAssertEqual(childViewAfter.superview, root)
        XCTAssertNil(host.registry[10])
    }

    func testEventRegistrationAndDispatchRoundTrip() {
        let host = NativelyIosHost.shared

        // Create node 42 and register onTap event
        let commands: [NativelyCommand] = [
            .createNode(id: 42, viewType: "UIView"),
            .registerEvent(id: 42, eventType: "onTap")
        ]
        let buffer = buildBatchBuffer(commands: commands)
        buffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        guard let view = host.registry[42] else {
            XCTFail("View 42 must exist")
            return
        }
        XCTAssertTrue(view.isUserInteractionEnabled)

        // Register dispatcher
        sReceivedNodeId = 0
        sReceivedEventType = ""
        sEventCount = 0

        NativelyIosHost.shared.eventDispatcher = testEventDispatcher

        // Trigger event
        let res = host.triggerEvent(nodeId: 42, eventType: "onTap")
        XCTAssertEqual(res, 0)
        XCTAssertEqual(sEventCount, 1)
        XCTAssertEqual(sReceivedNodeId, 42)
        XCTAssertEqual(sReceivedEventType, "onTap")

        // Unregister event
        let unregBuffer = buildBatchBuffer(commands: [.unregisterEvent(id: 42, eventType: "onTap")])
        unregBuffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        // Trigger after unregister
        // Recognizer should be removed from view
        #if canImport(UIKit)
        XCTAssertEqual(view.gestureRecognizers?.count ?? 0, 0)
        #endif
    }

    func testAtomicCommitDoesNotPartiallyApply() {
        let host = NativelyIosHost.shared

        // Create node 42 with initial frame (10, 20, 100, 200)
        let createBuffer = buildBatchBuffer(commands: [
            .createNode(id: 42, viewType: "UIView"),
            .setFrame(id: 42, x: 10, y: 20, width: 100, height: 200)
        ])
        createBuffer.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        let originalFrame = host.registry[42]?.frame

        // Send a batch with:
        // 1. Valid SetFrame on 42 (to 50, 50, 500, 500)
        // 2. Invalid CreateNode (duplicate ID 42)
        let failingBatch = buildBatchBuffer(commands: [
            .setFrame(id: 42, x: 50, y: 50, width: 500, height: 500),
            .createNode(id: 42, viewType: "UIView") // Should fail Phase A
        ])

        failingBatch.withUnsafeBytes { raw in
            let err = host.applyMutations(buffer: raw)
            XCTAssertEqual(err, .nodeAlreadyExists)
        }

        // Verify that command 1 (SetFrame) was NOT applied to the UIView!
        XCTAssertEqual(host.registry[42]?.frame, originalFrame, "Rejected batch must not partially mutate the host state")
    }

    func testResetClearsAllHostState() {
        let host = NativelyIosHost.shared
        let root = UIView()
        host.rootView = root

        let setupBatch = buildBatchBuffer(commands: [
            .createNode(id: 1, viewType: "UIView"),
            .createNode(id: 2, viewType: "UIView"),
            .insertChild(parentId: 0, childId: 1, index: 0),
            .insertChild(parentId: 1, childId: 2, index: 0),
            .registerEvent(id: 2, eventType: "onTap")
        ])
        setupBatch.withUnsafeBytes { raw in
            XCTAssertEqual(host.applyMutations(buffer: raw), .ok)
        }

        XCTAssertEqual(host.registry.count, 2)
        XCTAssertEqual(root.subviews.count, 1)

        host.reset()

        XCTAssertEqual(host.registry.count, 0)
        XCTAssertEqual(root.subviews.count, 0)
        XCTAssertEqual(host.triggerEvent(nodeId: 2, eventType: "onTap"), -1)
    }

    // Helper to serialize commands to binary wire format for tests
    private func buildBatchBuffer(commands: [NativelyCommand]) -> Data {
        var payload = Data()
        for cmd in commands {
            switch cmd {
            case .createNode(let id, let viewType):
                payload.append(0x01)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let strBytes = Array(viewType.utf8)
                var lenLE = UInt16(strBytes.count).littleEndian
                payload.append(Data(bytes: &lenLE, count: 2))
                payload.append(contentsOf: strBytes)

            case .deleteNode(let id):
                payload.append(0x02)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))

            case .insertChild(let parentId, let childId, let index):
                payload.append(0x03)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                var iLE = UInt32(index).littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))
                payload.append(Data(bytes: &iLE, count: 4))

            case .moveChild(let parentId, let childId, let newIndex):
                payload.append(0x04)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                var iLE = UInt32(newIndex).littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))
                payload.append(Data(bytes: &iLE, count: 4))

            case .removeChild(let parentId, let childId):
                payload.append(0x05)
                var pLE = parentId.littleEndian
                var cLE = childId.littleEndian
                payload.append(Data(bytes: &pLE, count: 8))
                payload.append(Data(bytes: &cLE, count: 8))

            case .setFrame(let id, let x, let y, let w, let h):
                payload.append(0x06)
                var idLE = id.littleEndian
                var xBits = x.bitPattern.littleEndian
                var yBits = y.bitPattern.littleEndian
                var wBits = w.bitPattern.littleEndian
                var hBits = h.bitPattern.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                payload.append(Data(bytes: &xBits, count: 8))
                payload.append(Data(bytes: &yBits, count: 8))
                payload.append(Data(bytes: &wBits, count: 8))
                payload.append(Data(bytes: &hBits, count: 8))

            case .setProperty(let id, let name, let value):
                payload.append(0x07)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let nameBytes = Array(name.utf8)
                var nameLenLE = UInt16(nameBytes.count).littleEndian
                payload.append(Data(bytes: &nameLenLE, count: 2))
                payload.append(contentsOf: nameBytes)
                switch value {
                case .nullValue:
                    payload.append(0x00)
                case .boolValue(let b):
                    payload.append(0x01)
                    payload.append(b ? 0x01 : 0x00)
                case .intValue(let i):
                    payload.append(0x02)
                    var iLE = UInt64(bitPattern: i).littleEndian
                    payload.append(Data(bytes: &iLE, count: 8))
                case .doubleValue(let d):
                    payload.append(0x03)
                    var dBits = d.bitPattern.littleEndian
                    payload.append(Data(bytes: &dBits, count: 8))
                case .stringValue(let s):
                    payload.append(0x04)
                    let sBytes = Array(s.utf8)
                    var sLenLE = UInt16(sBytes.count).littleEndian
                    payload.append(Data(bytes: &sLenLE, count: 2))
                    payload.append(contentsOf: sBytes)
                case .colorValue(let c):
                    payload.append(0x07)
                    var cLE = c.littleEndian
                    payload.append(Data(bytes: &cLE, count: 4))
                default:
                    break
                }

            case .registerEvent(let id, let eventType):
                payload.append(0x08)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let eBytes = Array(eventType.utf8)
                var eLenLE = UInt16(eBytes.count).littleEndian
                payload.append(Data(bytes: &eLenLE, count: 2))
                payload.append(contentsOf: eBytes)

            case .unregisterEvent(let id, let eventType):
                payload.append(0x09)
                var idLE = id.littleEndian
                payload.append(Data(bytes: &idLE, count: 8))
                let eBytes = Array(eventType.utf8)
                var eLenLE = UInt16(eBytes.count).littleEndian
                payload.append(Data(bytes: &eLenLE, count: 2))
                payload.append(contentsOf: eBytes)
            }
        }

        var header = Data()
        var magic = UInt32(0x5654414E).littleEndian
        var version = UInt32(1).littleEndian
        var count = UInt32(commands.count).littleEndian
        var payLen = UInt32(payload.count).littleEndian
        header.append(Data(bytes: &magic, count: 4))
        header.append(Data(bytes: &version, count: 4))
        header.append(Data(bytes: &count, count: 4))
        header.append(Data(bytes: &payLen, count: 4))

        return header + payload
    }
}

import Foundation

public enum NativelyWireError: Int32, Error {
    case ok = 0
    case nullBuffer = -1
    case invalidLength = -2
    case invalidMagic = -3
    case unsupportedVersion = -4
    case truncatedBuffer = -5
    case unknownOpcode = -6
    case unknownNodeId = -7
    case duplicateNodeId = -8
    case invalidParent = -9
    case invalidChildIndex = -10
    case unsupportedViewType = -11
    case invalidPropertyType = -12
    case invalidGeometry = -13
    case threadViolation = -14
    case trailingBytes = -15
    case malformedUtf8 = -16
    case selfParenting = -17
}

public enum NativelyValue: Equatable {
    case nullValue
    case boolValue(Bool)
    case intValue(Int64)
    case doubleValue(Double)
    case stringValue(String)
    case rectValue(Double, Double, Double, Double)
    case sizeValue(Double, Double)
    case colorValue(UInt32)
}

public enum NativelyCommand: Equatable {
    case createNode(id: UInt64, viewType: String)
    case deleteNode(id: UInt64)
    case insertChild(parentId: UInt64, childId: UInt64, index: Int)
    case moveChild(parentId: UInt64, childId: UInt64, newIndex: Int)
    case removeChild(parentId: UInt64, childId: UInt64)
    case setFrame(id: UInt64, x: Double, y: Double, width: Double, height: Double)
    case setProperty(id: UInt64, name: String, value: NativelyValue)
    case registerEvent(id: UInt64, eventType: String)
    case unregisterEvent(id: UInt64, eventType: String)
}

public final class NativelyWireDecoder {
    public static let magic: UInt32 = 0x5654414E
    public static let abiVersion: UInt32 = 1
    public static let headerLength = 16

    public init() {}

    public func decode(buffer: UnsafeRawBufferPointer) throws -> [NativelyCommand] {
        guard buffer.baseAddress != nil else { throw NativelyWireError.nullBuffer }
        guard buffer.count >= Self.headerLength else { throw NativelyWireError.invalidLength }
        var offset = 0
        guard try readUInt32LE(buffer, at: &offset) == Self.magic else { throw NativelyWireError.invalidMagic }
        guard try readUInt32LE(buffer, at: &offset) == Self.abiVersion else { throw NativelyWireError.unsupportedVersion }
        let mutationCount = Int(try readUInt32LE(buffer, at: &offset))
        let payloadLength = Int(try readUInt32LE(buffer, at: &offset))
        guard payloadLength == buffer.count - Self.headerLength else { throw NativelyWireError.invalidLength }

        var commands: [NativelyCommand] = []
        commands.reserveCapacity(min(mutationCount, buffer.count / 9))
        for _ in 0..<mutationCount {
            guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
            let opcode = buffer[offset]; offset += 1
            switch opcode {
            case 0x01:
                commands.append(.createNode(id: try readUInt64LE(buffer, at: &offset), viewType: try readString(buffer, at: &offset)))
            case 0x02:
                commands.append(.deleteNode(id: try readUInt64LE(buffer, at: &offset)))
            case 0x03:
                let p = try readUInt64LE(buffer, at: &offset); let c = try readUInt64LE(buffer, at: &offset)
                guard p != c else { throw NativelyWireError.selfParenting }
                commands.append(.insertChild(parentId: p, childId: c, index: Int(try readUInt32LE(buffer, at: &offset))))
            case 0x04:
                commands.append(.moveChild(parentId: try readUInt64LE(buffer, at: &offset), childId: try readUInt64LE(buffer, at: &offset), newIndex: Int(try readUInt32LE(buffer, at: &offset))))
            case 0x05:
                commands.append(.removeChild(parentId: try readUInt64LE(buffer, at: &offset), childId: try readUInt64LE(buffer, at: &offset)))
            case 0x06:
                let id = try readUInt64LE(buffer, at: &offset)
                let x = try readFiniteDouble(buffer, at: &offset); let y = try readFiniteDouble(buffer, at: &offset)
                let w = try readFiniteDouble(buffer, at: &offset); let h = try readFiniteDouble(buffer, at: &offset)
                guard w >= 0, h >= 0 else { throw NativelyWireError.invalidGeometry }
                commands.append(.setFrame(id: id, x: x, y: y, width: w, height: h))
            case 0x07:
                let id = try readUInt64LE(buffer, at: &offset)
                let name = try readString(buffer, at: &offset)
                guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
                let tag = buffer[offset]; offset += 1
                commands.append(.setProperty(id: id, name: name, value: try readValue(buffer, tag: tag, at: &offset)))
            case 0x08:
                commands.append(.registerEvent(id: try readUInt64LE(buffer, at: &offset), eventType: try readString(buffer, at: &offset)))
            case 0x09:
                commands.append(.unregisterEvent(id: try readUInt64LE(buffer, at: &offset), eventType: try readString(buffer, at: &offset)))
            default:
                throw NativelyWireError.unknownOpcode
            }
        }
        guard offset == buffer.count else { throw NativelyWireError.trailingBytes }
        return commands
    }

    private func readUInt16LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt16 {
        guard o + 2 <= b.count else { throw NativelyWireError.truncatedBuffer }; var v: UInt16 = 0
        withUnsafeMutableBytes(of: &v) { $0.copyBytes(from: b[o..<(o+2)]) }; o += 2; return UInt16(littleEndian: v)
    }
    private func readUInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt32 {
        guard o + 4 <= b.count else { throw NativelyWireError.truncatedBuffer }; var v: UInt32 = 0
        withUnsafeMutableBytes(of: &v) { $0.copyBytes(from: b[o..<(o+4)]) }; o += 4; return UInt32(littleEndian: v)
    }
    private func readUInt64LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt64 {
        guard o + 8 <= b.count else { throw NativelyWireError.truncatedBuffer }; var v: UInt64 = 0
        withUnsafeMutableBytes(of: &v) { $0.copyBytes(from: b[o..<(o+8)]) }; o += 8; return UInt64(littleEndian: v)
    }
    private func readDouble(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> Double { Double(bitPattern: try readUInt64LE(b, at: &o)) }
    private func readFiniteDouble(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> Double {
        let d = try readDouble(b, at: &o); guard d.isFinite else { throw NativelyWireError.invalidGeometry }; return d
    }
    private func readString(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> String {
        let n = Int(try readUInt16LE(b, at: &o)); guard o + n <= b.count else { throw NativelyWireError.truncatedBuffer }
        let bytes = b[o..<(o+n)]; o += n
        guard let s = String(bytes: bytes, encoding: .utf8) else { throw NativelyWireError.malformedUtf8 }
        return s
    }
    private func readValue(_ b: UnsafeRawBufferPointer, tag: UInt8, at o: inout Int) throws -> NativelyValue {
        switch tag {
        case 0x00: return .nullValue
        case 0x01:
            guard o < b.count else { throw NativelyWireError.truncatedBuffer }; let v = b[o]; o += 1
            guard v == 0 || v == 1 else { throw NativelyWireError.invalidPropertyType }; return .boolValue(v == 1)
        case 0x02: return .intValue(Int64(bitPattern: try readUInt64LE(b, at: &o)))
        case 0x03: return .doubleValue(try readFiniteDouble(b, at: &o))
        case 0x04: return .stringValue(try readString(b, at: &o))
        case 0x05:
            return .rectValue(try readFiniteDouble(b, at: &o), try readFiniteDouble(b, at: &o), try readFiniteDouble(b, at: &o), try readFiniteDouble(b, at: &o))
        case 0x06:
            return .sizeValue(try readFiniteDouble(b, at: &o), try readFiniteDouble(b, at: &o))
        case 0x07: return .colorValue(try readUInt32LE(b, at: &o))
        default: throw NativelyWireError.invalidPropertyType
        }
    }
}

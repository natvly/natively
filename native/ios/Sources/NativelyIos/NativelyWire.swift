// Canonical binary wire protocol decoder for Natively iOS host.
//
// Conforms to docs/FFI_ABI.md and docs/MUTATION_ORDERING.md.

import Foundation

public enum NativelyWireError: Int32, Error {
    case ok = 0
    case nullBuffer = -1
    case bufferTooSmall = -2
    case invalidMagic = -3
    case unsupportedVersion = -4
    case payloadLengthMismatch = -5
    case unsupportedOpcode = -6
    case truncatedRecord = -7
    case invalidString = -8
    case nodeAlreadyExists = -9
    case nodeNotFound = -10
    case parentNotFound = -11
    case invalidIndex = -12
    case selfParenting = -13
    case invalidGeometry = -14
    case unsupportedProperty = -15
    case invalidPropertyType = -16
    case wrongThread = -17
}

public enum NativelyValue: Equatable {
    case nullValue
    case boolValue(Bool)
    case intValue(Int64)
    case doubleValue(Double)
    case stringValue(String)
    case enumValue(String)
    case bytesValue([UInt8])
    case colorValue(UInt32) // ARGB
}

public enum NativelyCommand: Equatable {
    case createNode(id: UInt64, viewType: String)
    case deleteNode(id: UInt64)
    case insertChild(parentId: UInt64, childId: UInt64, index: Int)
    case removeChild(parentId: UInt64, childId: UInt64)
    case moveChild(parentId: UInt64, childId: UInt64, newIndex: Int)
    case setFrame(id: UInt64, x: Double, y: Double, width: Double, height: Double)
    case setProperty(id: UInt64, name: String, value: NativelyValue)
    case registerEvent(id: UInt64, eventType: String)
    case unregisterEvent(id: UInt64, eventType: String)
}

public final class NativelyWireDecoder {
    public static let magic: UInt32 = 0x5654414E // 'NATV'
    public static let abiVersion: UInt32 = 1
    public static let headerLength = 16

    public init() {}

    public func decode(buffer: UnsafeRawBufferPointer) throws -> [NativelyCommand] {
        guard buffer.baseAddress != nil else {
            throw NativelyWireError.nullBuffer
        }
        guard buffer.count >= Self.headerLength else {
            throw NativelyWireError.bufferTooSmall
        }

        var offset = 0
        let magic = try readUInt32LE(buffer, at: &offset)
        guard magic == Self.magic else {
            throw NativelyWireError.invalidMagic
        }

        let version = try readUInt32LE(buffer, at: &offset)
        guard version == Self.abiVersion else {
            throw NativelyWireError.unsupportedVersion
        }

        let mutationCount = Int(try readUInt32LE(buffer, at: &offset))
        let payloadByteLength = Int(try readUInt32LE(buffer, at: &offset))

        guard buffer.count == Self.headerLength + payloadByteLength else {
            throw NativelyWireError.payloadLengthMismatch
        }

        var commands: [NativelyCommand] = []
        commands.reserveCapacity(mutationCount)

        for _ in 0..<mutationCount {
            guard offset < buffer.count else {
                throw NativelyWireError.truncatedRecord
            }

            let opcode = buffer[offset]
            offset += 1

            switch opcode {
            case 0x01: // CREATE_NODE
                let id = try readUInt64LE(buffer, at: &offset)
                let viewType = try readString(buffer, at: &offset)
                commands.append(.createNode(id: id, viewType: viewType))

            case 0x02: // DELETE_NODE
                let id = try readUInt64LE(buffer, at: &offset)
                commands.append(.deleteNode(id: id))

            case 0x03: // INSERT_CHILD
                let parentId = try readUInt64LE(buffer, at: &offset)
                let childId = try readUInt64LE(buffer, at: &offset)
                guard parentId != childId else {
                    throw NativelyWireError.selfParenting
                }
                let index = Int(try readUInt32LE(buffer, at: &offset))
                commands.append(.insertChild(parentId: parentId, childId: childId, index: index))

            case 0x04: // MOVE_CHILD
                let parentId = try readUInt64LE(buffer, at: &offset)
                let childId = try readUInt64LE(buffer, at: &offset)
                let newIndex = Int(try readUInt32LE(buffer, at: &offset))
                commands.append(.moveChild(parentId: parentId, childId: childId, newIndex: newIndex))

            case 0x05: // REMOVE_CHILD
                let parentId = try readUInt64LE(buffer, at: &offset)
                let childId = try readUInt64LE(buffer, at: &offset)
                commands.append(.removeChild(parentId: parentId, childId: childId))

            case 0x06: // SET_FRAME
                let id = try readUInt64LE(buffer, at: &offset)
                let x = try readFloat64LE(buffer, at: &offset)
                let y = try readFloat64LE(buffer, at: &offset)
                let width = try readFloat64LE(buffer, at: &offset)
                let height = try readFloat64LE(buffer, at: &offset)
                guard !x.isNaN, !x.isInfinite,
                      !y.isNaN, !y.isInfinite,
                      !width.isNaN, !width.isInfinite, width >= 0,
                      !height.isNaN, !height.isInfinite, height >= 0 else {
                    throw NativelyWireError.invalidGeometry
                }
                commands.append(.setFrame(id: id, x: x, y: y, width: width, height: height))

            case 0x07: // SET_PROPERTY
                let id = try readUInt64LE(buffer, at: &offset)
                let name = try readString(buffer, at: &offset)
                guard offset < buffer.count else {
                    throw NativelyWireError.truncatedRecord
                }
                let valueTag = buffer[offset]
                offset += 1
                let value = try readValue(buffer, tag: valueTag, at: &offset)
                commands.append(.setProperty(id: id, name: name, value: value))

            case 0x08: // REGISTER_EVENT
                let id = try readUInt64LE(buffer, at: &offset)
                let eventType = try readString(buffer, at: &offset)
                commands.append(.registerEvent(id: id, eventType: eventType))

            case 0x09: // UNREGISTER_EVENT
                let id = try readUInt64LE(buffer, at: &offset)
                let eventType = try readString(buffer, at: &offset)
                commands.append(.unregisterEvent(id: id, eventType: eventType))

            default:
                throw NativelyWireError.unsupportedOpcode
            }
        }

        guard offset == buffer.count else {
            throw NativelyWireError.payloadLengthMismatch
        }

        return commands
    }

    private func readUInt16LE(_ buffer: UnsafeRawBufferPointer, at offset: inout Int) throws -> UInt16 {
        guard offset + 2 <= buffer.count else { throw NativelyWireError.truncatedRecord }
        var value: UInt16 = 0
        withUnsafeMutableBytes(of: &value) { ptr in
            ptr.copyBytes(from: buffer[offset..<(offset + 2)])
        }
        offset += 2
        return UInt16(littleEndian: value)
    }

    private func readUInt32LE(_ buffer: UnsafeRawBufferPointer, at offset: inout Int) throws -> UInt32 {
        guard offset + 4 <= buffer.count else { throw NativelyWireError.truncatedRecord }
        var value: UInt32 = 0
        withUnsafeMutableBytes(of: &value) { ptr in
            ptr.copyBytes(from: buffer[offset..<(offset + 4)])
        }
        offset += 4
        return UInt32(littleEndian: value)
    }

    private func readUInt64LE(_ buffer: UnsafeRawBufferPointer, at offset: inout Int) throws -> UInt64 {
        guard offset + 8 <= buffer.count else { throw NativelyWireError.truncatedRecord }
        var value: UInt64 = 0
        withUnsafeMutableBytes(of: &value) { ptr in
            ptr.copyBytes(from: buffer[offset..<(offset + 8)])
        }
        offset += 8
        return UInt64(littleEndian: value)
    }

    private func readFloat64LE(_ buffer: UnsafeRawBufferPointer, at offset: inout Int) throws -> Double {
        let bits = try readUInt64LE(buffer, at: &offset)
        return Double(bitPattern: bits)
    }

    private func readString(_ buffer: UnsafeRawBufferPointer, at offset: inout Int) throws -> String {
        let length = Int(try readUInt16LE(buffer, at: &offset))
        guard length > 0 else { throw NativelyWireError.invalidString }
        guard offset + length <= buffer.count else { throw NativelyWireError.truncatedRecord }
        let slice = buffer[offset..<(offset + length)]
        offset += length
        guard let str = String(bytes: slice, encoding: .utf8) else {
            throw NativelyWireError.invalidString
        }
        return str
    }

    private func readValue(_ buffer: UnsafeRawBufferPointer, tag: UInt8, at offset: inout Int) throws -> NativelyValue {
        switch tag {
        case 0x00: // NULL
            return .nullValue

        case 0x01: // BOOL
            guard offset < buffer.count else { throw NativelyWireError.truncatedRecord }
            let b = buffer[offset] != 0
            offset += 1
            return .boolValue(b)

        case 0x02: // INT64
            let val = Int64(bitPattern: try readUInt64LE(buffer, at: &offset))
            return .intValue(val)

        case 0x03: // FLOAT64
            let val = try readFloat64LE(buffer, at: &offset)
            guard !val.isNaN, !val.isInfinite else { throw NativelyWireError.invalidGeometry }
            return .doubleValue(val)

        case 0x04: // STRING
            let str = try readString(buffer, at: &offset)
            return .stringValue(str)

        case 0x05: // ENUM
            let str = try readString(buffer, at: &offset)
            return .enumValue(str)

        case 0x06: // BYTES
            let length = Int(try readUInt32LE(buffer, at: &offset))
            guard offset + length <= buffer.count else { throw NativelyWireError.truncatedRecord }
            let slice = Array(buffer[offset..<(offset + length)])
            offset += length
            return .bytesValue(slice)

        case 0x07: // COLOR
            let color = try readUInt32LE(buffer, at: &offset)
            return .colorValue(color)

        default:
            throw NativelyWireError.invalidPropertyType
        }
    }
}

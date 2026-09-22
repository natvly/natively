import Foundation

// MARK: - Error Codes

/// Typed error codes returned by the binary wire decoder and host validator.
///
/// Matches `docs/FFI_ABI.md` Section 5 and Dart's `NativeHostErrorCode`.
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
    case activeEventRegistrations = -18
}

// MARK: - Value Types

public struct NativelyTextRun: Equatable {
    public let start: UInt32
    public let end: UInt32
    public let fontSize: Double
    public let fontWeight: UInt16
    public let fontStyle: UInt8
    public let color: UInt32?
    public let fontFamily: String?

    public init(start: UInt32, end: UInt32, fontSize: Double, fontWeight: UInt16, fontStyle: UInt8, color: UInt32? = nil, fontFamily: String? = nil) {
        self.start = start
        self.end = end
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.fontStyle = fontStyle
        self.color = color
        self.fontFamily = fontFamily
    }
}

public struct NativelyAttributedText: Equatable {
    public let text: String
    public let runs: [NativelyTextRun]

    public init(text: String, runs: [NativelyTextRun]) {
        self.text = text
        self.runs = runs
    }
}

/// Platform-neutral typed value representation for SET_PROPERTY commands.
public enum NativelyValue: Equatable {
    case nullValue
    case boolValue(Bool)
    case intValue(Int64)
    case doubleValue(Double)
    case stringValue(String)
    case rectValue(Double, Double, Double, Double)
    case sizeValue(Double, Double)
    case colorValue(UInt32)
    case attributedText(NativelyAttributedText)
}

// MARK: - Decoded Commands

/// Canonical mutation commands parsed from the Little-Endian binary wire stream.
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
    case scrollTo(id: UInt64, offset: Double, animated: Bool, durationMicros: UInt32, curveId: UInt8)
    case ensureVisible(
        id: UInt64,
        descendantX: Double, descendantY: Double,
        descendantWidth: Double, descendantHeight: Double,
        paddingLeft: Double, paddingTop: Double,
        paddingRight: Double, paddingBottom: Double,
        viewportInsetLeft: Double, viewportInsetTop: Double,
        viewportInsetRight: Double, viewportInsetBottom: Double,
        animated: Bool, durationMicros: UInt32, curveId: UInt8
    )
}

// MARK: - Wire Decoder

/// Decodes contiguous Little-Endian binary MutationBatch wire buffers into commands.
///
/// Implements strict defensive bounds checking, DoS allocation guards,
/// UTF-8 validation, and geometry finiteness checks.
public final class NativelyWireDecoder {
    public static let magic: UInt32 = 0x5654414E // 'NATV'
    public static let abiVersion: UInt32 = 3
    public static let headerLength = 16

    public init() {}

    /// Decodes a binary mutation buffer into a sequence of validated commands.
    ///
    /// - Parameter buffer: Contiguous memory buffer holding the wire payload.
    /// - Returns: An array of decoded commands.
    /// - Throws: `NativelyWireError` if header, payload framing, or scalar bounds are violated.
    public func decode(buffer: UnsafeRawBufferPointer) throws -> [NativelyCommand] {
        guard buffer.baseAddress != nil else {
            throw NativelyWireError.nullBuffer
        }
        guard buffer.count >= Self.headerLength else {
            throw NativelyWireError.invalidLength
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
        let payloadLength = Int(try readUInt32LE(buffer, at: &offset))

        guard payloadLength == buffer.count - Self.headerLength else {
            throw NativelyWireError.invalidLength
        }

        var commands: [NativelyCommand] = []
        // Guard against unbounded allocation from malicious/corrupt mutation count.
        commands.reserveCapacity(min(mutationCount, buffer.count / 9))

        for _ in 0..<mutationCount {
            guard offset < buffer.count else {
                throw NativelyWireError.truncatedBuffer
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
                let x = try readFiniteDouble(buffer, at: &offset)
                let y = try readFiniteDouble(buffer, at: &offset)
                let w = try readFiniteDouble(buffer, at: &offset)
                let h = try readFiniteDouble(buffer, at: &offset)
                guard w >= 0, h >= 0 else {
                    throw NativelyWireError.invalidGeometry
                }
                commands.append(.setFrame(id: id, x: x, y: y, width: w, height: h))

            case 0x07: // SET_PROPERTY
                let id = try readUInt64LE(buffer, at: &offset)
                let name = try readString(buffer, at: &offset)
                guard offset < buffer.count else {
                    throw NativelyWireError.truncatedBuffer
                }
                let tag = buffer[offset]
                offset += 1
                let value = try readValue(buffer, tag: tag, at: &offset)
                commands.append(.setProperty(id: id, name: name, value: value))

            case 0x08: // REGISTER_EVENT
                let id = try readUInt64LE(buffer, at: &offset)
                let eventType = try readString(buffer, at: &offset)
                commands.append(.registerEvent(id: id, eventType: eventType))

            case 0x09: // UNREGISTER_EVENT
                let id = try readUInt64LE(buffer, at: &offset)
                let eventType = try readString(buffer, at: &offset)
                commands.append(.unregisterEvent(id: id, eventType: eventType))

            case 0x0A: // SCROLL_TO
                let id = try readUInt64LE(buffer, at: &offset)
                let scrollOffset = try readFiniteDouble(buffer, at: &offset)
                guard scrollOffset >= 0.0 else {
                    throw NativelyWireError.invalidGeometry
                }
                guard offset < buffer.count else {
                    throw NativelyWireError.truncatedBuffer
                }
                let animatedByte = buffer[offset]
                offset += 1
                guard animatedByte <= 1 else {
                    throw NativelyWireError.invalidPropertyType
                }
                if animatedByte == 1 {
                    guard offset + 5 <= buffer.count else {
                        throw NativelyWireError.truncatedBuffer
                    }
                    let durationMicros = try readUInt32LE(buffer, at: &offset)
                    guard offset < buffer.count else {
                        throw NativelyWireError.truncatedBuffer
                    }
                    let curveId = buffer[offset]
                    offset += 1
                    guard curveId <= 4 else {
                        throw NativelyWireError.invalidPropertyType
                    }
                    commands.append(.scrollTo(id: id, offset: scrollOffset, animated: true, durationMicros: durationMicros, curveId: curveId))
                } else {
                    commands.append(.scrollTo(id: id, offset: scrollOffset, animated: false, durationMicros: 0, curveId: 0))
                }

            case 0x0B: // ENSURE_VISIBLE
                let id = try readUInt64LE(buffer, at: &offset)
                var values: [Double] = []
                values.reserveCapacity(12)
                for _ in 0..<12 {
                    values.append(try readFiniteDouble(buffer, at: &offset))
                }
                guard values[2] >= 0, values[3] >= 0,
                      values[4...11].allSatisfy({ $0 >= 0 }) else {
                    throw NativelyWireError.invalidGeometry
                }
                guard offset < buffer.count else {
                    throw NativelyWireError.truncatedBuffer
                }
                let animatedByte = buffer[offset]
                offset += 1
                guard animatedByte <= 1 else {
                    throw NativelyWireError.invalidPropertyType
                }
                var durationMicros: UInt32 = 0
                var curveId: UInt8 = 0
                if animatedByte == 1 {
                    durationMicros = try readUInt32LE(buffer, at: &offset)
                    guard offset < buffer.count else {
                        throw NativelyWireError.truncatedBuffer
                    }
                    curveId = buffer[offset]
                    offset += 1
                    guard curveId <= 4 else {
                        throw NativelyWireError.invalidPropertyType
                    }
                }
                commands.append(.ensureVisible(
                    id: id,
                    descendantX: values[0], descendantY: values[1],
                    descendantWidth: values[2], descendantHeight: values[3],
                    paddingLeft: values[4], paddingTop: values[5],
                    paddingRight: values[6], paddingBottom: values[7],
                    viewportInsetLeft: values[8], viewportInsetTop: values[9],
                    viewportInsetRight: values[10], viewportInsetBottom: values[11],
                    animated: animatedByte == 1,
                    durationMicros: durationMicros,
                    curveId: curveId
                ))

            default:
                throw NativelyWireError.unknownOpcode
            }
        }

        guard offset == buffer.count else {
            throw NativelyWireError.trailingBytes
        }

        return commands
    }

    // MARK: - Scalar Deserialization Helpers

    private func readUInt16LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt16 {
        guard o + 2 <= b.count else {
            throw NativelyWireError.truncatedBuffer
        }
        var value: UInt16 = 0
        withUnsafeMutableBytes(of: &value) {
            $0.copyBytes(from: b[o..<(o + 2)])
        }
        o += 2
        return UInt16(littleEndian: value)
    }

    private func readUInt32LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt32 {
        guard o + 4 <= b.count else {
            throw NativelyWireError.truncatedBuffer
        }
        var value: UInt32 = 0
        withUnsafeMutableBytes(of: &value) {
            $0.copyBytes(from: b[o..<(o + 4)])
        }
        o += 4
        return UInt32(littleEndian: value)
    }

    private func readUInt64LE(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> UInt64 {
        guard o + 8 <= b.count else {
            throw NativelyWireError.truncatedBuffer
        }
        var value: UInt64 = 0
        withUnsafeMutableBytes(of: &value) {
            $0.copyBytes(from: b[o..<(o + 8)])
        }
        o += 8
        return UInt64(littleEndian: value)
    }

    private func readDouble(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> Double {
        let bits = try readUInt64LE(b, at: &o)
        return Double(bitPattern: bits)
    }

    private func readFiniteDouble(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> Double {
        let value = try readDouble(b, at: &o)
        guard value.isFinite else {
            throw NativelyWireError.invalidGeometry
        }
        return value
    }

    private func readString(_ b: UnsafeRawBufferPointer, at o: inout Int) throws -> String {
        let length = Int(try readUInt16LE(b, at: &o))
        guard o + length <= b.count else {
            throw NativelyWireError.truncatedBuffer
        }
        let bytes = b[o..<(o + length)]
        o += length
        guard let string = String(bytes: bytes, encoding: .utf8) else {
            throw NativelyWireError.malformedUtf8
        }
        return string
    }

    private func readValue(_ b: UnsafeRawBufferPointer, tag: UInt8, at o: inout Int) throws -> NativelyValue {
        switch tag {
        case 0x00: // NULL
            return .nullValue

        case 0x01: // BOOL
            guard o < b.count else {
                throw NativelyWireError.truncatedBuffer
            }
            let byte = b[o]
            o += 1
            guard byte == 0 || byte == 1 else {
                throw NativelyWireError.invalidPropertyType
            }
            return .boolValue(byte == 1)

        case 0x02: // INT64
            let bits = try readUInt64LE(b, at: &o)
            return .intValue(Int64(bitPattern: bits))

        case 0x03: // FLOAT64
            let doubleVal = try readFiniteDouble(b, at: &o)
            return .doubleValue(doubleVal)

        case 0x04: // STRING
            let stringVal = try readString(b, at: &o)
            return .stringValue(stringVal)

        case 0x05: // RECT
            let x = try readFiniteDouble(b, at: &o)
            let y = try readFiniteDouble(b, at: &o)
            let w = try readFiniteDouble(b, at: &o)
            let h = try readFiniteDouble(b, at: &o)
            guard w >= 0, h >= 0 else {
                throw NativelyWireError.invalidGeometry
            }
            return .rectValue(x, y, w, h)

        case 0x06: // SIZE
            let w = try readFiniteDouble(b, at: &o)
            let h = try readFiniteDouble(b, at: &o)
            guard w >= 0, h >= 0 else {
                throw NativelyWireError.invalidGeometry
            }
            return .sizeValue(w, h)

        case 0x07: // COLOR
            let argb = try readUInt32LE(b, at: &o)
            return .colorValue(argb)

        case 0x08: // ATTRIBUTED_TEXT
            let text = try readString(b, at: &o)
            let runCount = Int(try readUInt16LE(b, at: &o))
            // Guard: each run has at least 22 bytes
            guard o + runCount * 22 <= b.count else {
                throw NativelyWireError.truncatedBuffer
            }
            let utf16Count = (text as NSString).length
            var runs: [NativelyTextRun] = []
            runs.reserveCapacity(runCount)

            for _ in 0..<runCount {
                let start = try readUInt32LE(b, at: &o)
                let end = try readUInt32LE(b, at: &o)
                guard start <= end, end <= utf16Count else {
                    throw NativelyWireError.invalidPropertyType
                }
                let fontSize = try readFiniteDouble(b, at: &o)
                guard fontSize > 0 else {
                    throw NativelyWireError.invalidPropertyType
                }
                let fontWeight = try readUInt16LE(b, at: &o)
                guard o < b.count else { throw NativelyWireError.truncatedBuffer }
                let fontStyle = b[o]; o += 1
                guard fontStyle <= 1 else { throw NativelyWireError.invalidPropertyType }

                guard o < b.count else { throw NativelyWireError.truncatedBuffer }
                let hasColor = b[o]; o += 1
                var color: UInt32? = nil
                if hasColor == 1 {
                    color = try readUInt32LE(b, at: &o)
                } else if hasColor != 0 {
                    throw NativelyWireError.invalidPropertyType
                }

                let familyLen = Int(try readUInt16LE(b, at: &o))
                var fontFamily: String? = nil
                if familyLen > 0 {
                    guard o + familyLen <= b.count else {
                        throw NativelyWireError.truncatedBuffer
                    }
                    let familyBytes = b[o..<(o + familyLen)]
                    o += familyLen
                    guard let fam = String(bytes: familyBytes, encoding: .utf8) else {
                        throw NativelyWireError.malformedUtf8
                    }
                    fontFamily = fam
                }

                runs.append(NativelyTextRun(
                    start: start,
                    end: end,
                    fontSize: fontSize,
                    fontWeight: fontWeight,
                    fontStyle: fontStyle,
                    color: color,
                    fontFamily: fontFamily
                ))
            }
            return .attributedText(NativelyAttributedText(text: text, runs: runs))

        default:
            throw NativelyWireError.invalidPropertyType
        }
    }
}

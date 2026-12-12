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
    case invalidNavigation = -20
    case navigationUnavailable = -21
    case navigationFailed = -22
    case invalidPublication = -23
    case publicationStaleEpoch = -24
    case publicationScopeMismatch = -25
    case publicationBaselineMismatch = -26
    case publicationGeometryMismatch = -27
    case publicationPlatformUnavailable = -28
    case publicationStageFailed = -29
    case publicationNotDrawable = -30
}

// MARK: - Value Types

public struct NativelyTextRun: Equatable {
    public let start: UInt32
    public let end: UInt32
    public let fontSize: Double
    public let fontWeight: UInt16
    public let fontStyle: UInt8
    public let color: UInt32?
    public let colorValue: NativelyColor?
    public let fontFamily: String?

    public init(start: UInt32, end: UInt32, fontSize: Double, fontWeight: UInt16, fontStyle: UInt8, color: UInt32? = nil, fontFamily: String? = nil, colorValue: NativelyColor? = nil) {
        self.start = start
        self.end = end
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.fontStyle = fontStyle
        self.color = color
        self.colorValue = colorValue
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
    case extendedColorValue(NativelyColor)
    case attributedText(NativelyAttributedText)
}

// MARK: - Decoded Commands

/// Canonical mutation commands parsed from the Little-Endian binary wire stream.
public enum NativelyCommand: Equatable {
    case navigation(NativelyNavigationCommand)
    case publicationOpen(NativelyPublicationOpen)
    case publicationStage(NativelyPublicationStage)
    case publicationPublish(NativelyPublicationPublish)
    case publicationAbort(NativelyPublicationAbort)
    case publicationQueryStatus(NativelyPublicationIdentity)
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
    /// ADR-0018: relative, momentum-preserving logical offset correction.
    case menuActive(id: UInt64, owner: UInt64, active: Bool)
    case searchActive(id: UInt64, active: Bool)
    case correctScrollOffset(id: UInt64, delta: Double)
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

private extension NativelyCommand {
    var isPublication: Bool {
        switch self {
        case .publicationOpen, .publicationStage, .publicationPublish,
             .publicationAbort, .publicationQueryStatus:
            return true
        default:
            return false
        }
    }
}

/// The shared ABI-v5 publication identity.
public struct NativelyPublicationIdentity: Equatable {
    public let sessionEpoch: UInt64
    public let boundaryNodeId: UInt64
    public let publicationId: UInt64
    public let expectedPublishedGeneration: UInt64
    public let candidateRootId: UInt64

    public init(sessionEpoch: UInt64, boundaryNodeId: UInt64, publicationId: UInt64,
                expectedPublishedGeneration: UInt64, candidateRootId: UInt64) {
        self.sessionEpoch = sessionEpoch
        self.boundaryNodeId = boundaryNodeId
        self.publicationId = publicationId
        self.expectedPublishedGeneration = expectedPublishedGeneration
        self.candidateRootId = candidateRootId
    }
}

public struct NativelyPublicationOpen: Equatable {
    public let identity: NativelyPublicationIdentity
    public let oldRootId: UInt64
    public let scopeKind: UInt8
    public let additionalExitRootIds: [UInt64]

    public init(identity: NativelyPublicationIdentity, oldRootId: UInt64, scopeKind: UInt8,
                additionalExitRootIds: [UInt64] = []) {
        self.identity = identity
        self.oldRootId = oldRootId
        self.scopeKind = scopeKind
        self.additionalExitRootIds = additionalExitRootIds
    }
}

public struct NativelyPublicationRequirement: Equatable {
    public let navigatorNodeId: UInt64
    public let presentationId: UInt64
    public let contentRootId: UInt64
    public let metricsGeneration: UInt64
}

public struct NativelyPublicationStage: Equatable {
    public let identity: NativelyPublicationIdentity
    public let revision: UInt64
    public let requirements: [NativelyPublicationRequirement]
    public let mutations: [NativelyCommand]
}

public struct NativelyPublicationPublish: Equatable {
    public let identity: NativelyPublicationIdentity
    public let stageRevision: UInt64
    public let mutationBytes: Data
    public let mutations: [NativelyCommand]

    public init(identity: NativelyPublicationIdentity, stageRevision: UInt64,
                mutationBytes: Data, mutations: [NativelyCommand]) {
        self.identity = identity
        self.stageRevision = stageRevision
        self.mutationBytes = mutationBytes
        self.mutations = mutations
    }
}

public struct NativelyPublicationAbort: Equatable {
    public let identity: NativelyPublicationIdentity
    public let reason: UInt8

    public init(identity: NativelyPublicationIdentity, reason: UInt8) {
        self.identity = identity
        self.reason = reason
    }
}

/// The shared ADR-0027 advisory event shape. Emission does not publish the
/// candidate or advance a Navigator transaction.
enum NativelyPublicationEvents {
    static func drawable(_ identity: NativelyPublicationIdentity, revision: UInt64) -> Data {
        event(identity, revision: revision, tag: 1, phase: 2)
    }

    static func published(_ identity: NativelyPublicationIdentity, revision: UInt64) -> Data {
        event(identity, revision: revision, tag: 2, phase: 4)
    }

    static func aborted(_ identity: NativelyPublicationIdentity, revision: UInt64,
                        superseded: Bool) -> Data {
        event(identity, revision: revision, tag: 3, phase: superseded ? 6 : 5)
    }

    static func fault(_ identity: NativelyPublicationIdentity, revision: UInt64,
                      error: Int32) -> Data {
        precondition(error < 0)
        return event(identity, revision: revision, tag: 4, phase: 7, error: error)
    }

    static func status(_ identity: NativelyPublicationIdentity, revision: UInt64,
                       phase: UInt8) -> Data {
        event(identity, revision: revision, tag: 5, phase: phase)
    }

    private static func event(_ identity: NativelyPublicationIdentity,
                              revision: UInt64, tag: UInt8, phase: UInt8,
                              error: Int32 = 0) -> Data {
        var data = Data()

        func append<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
        }

        append(UInt16(1))
        append(tag)
        append(UInt32(53))
        append(identity.sessionEpoch)
        append(identity.boundaryNodeId)
        append(identity.publicationId)
        append(identity.expectedPublishedGeneration)
        append(identity.candidateRootId)
        append(revision)
        append(phase)
        append(error)
        return data
    }
}

// MARK: - Wire Decoder

/// Decodes contiguous Little-Endian binary MutationBatch wire buffers into commands.
///
/// Implements strict defensive bounds checking, DoS allocation guards,
/// UTF-8 validation, and geometry finiteness checks.
public final class NativelyWireDecoder {
    public static let magic: UInt32 = 0x5654414E // 'NATV'
    public static let abiVersion: UInt32 = 9
    public static let headerLength = 16

    /// All-or-nothing wire admission for a live standalone accessory offer.
    func decodeStandaloneAccessoryFrames(
        buffer: UnsafeRawBufferPointer, expected: Set<UInt64>
    ) throws -> [(UInt64, CGRect)] {
        let recordLength = 1 + 8 + 4 * 8 // SET_FRAME opcode, ID and four doubles.
        guard !expected.isEmpty, buffer.count >= Self.headerLength,
              (buffer.count - Self.headerLength).quotientAndRemainder(dividingBy: recordLength) ==
                (expected.count, 0)
        else { throw NativelyWireError.invalidLength }

        let commands = try decode(buffer: buffer)
        guard commands.count == expected.count else { throw NativelyWireError.invalidLength }
        var remaining = expected
        return try commands.map { command in
            guard case .setFrame(let id, let x, let y, let width, let height) = command else {
                throw NativelyWireError.unknownOpcode
            }
            guard expected.contains(id) else { throw NativelyWireError.unknownNodeId }
            guard remaining.remove(id) != nil else { throw NativelyWireError.duplicateNodeId }
            // Core Animation consumes these coordinates as finite floats.
            guard Float(x).isFinite, Float(y).isFinite,
                  Float(x + width).isFinite, Float(y + height).isFinite,
                  Float(width).isFinite, Float(height).isFinite
            else { throw NativelyWireError.invalidGeometry }

            return (id, CGRect(x: x, y: y, width: width, height: height))
        }
    }

    public init() {}

    /// Decodes the ABI-v5 recovery bodies used by external publication records.
    public func decodePublicationAbortBody(_ body: UnsafeRawBufferPointer) throws -> NativelyPublicationAbort {
        guard body.count == 41 else { throw NativelyWireError.invalidLength }
        var offset = 0
        let identity = try readPublicationIdentity(body, offset: &offset)
        let reason = body[offset]
        guard reason <= 2 else { throw NativelyWireError.invalidPublication }
        return NativelyPublicationAbort(identity: identity, reason: reason)
    }

    public func decodePublicationQueryStatusBody(_ body: UnsafeRawBufferPointer) throws -> NativelyPublicationIdentity {
        guard body.count == 40 else { throw NativelyWireError.invalidLength }
        var offset = 0
        return try readPublicationIdentity(body, offset: &offset)
    }

    private func readPublicationIdentity(_ body: UnsafeRawBufferPointer,
                                         offset: inout Int) throws -> NativelyPublicationIdentity {
        let identity = NativelyPublicationIdentity(
            sessionEpoch: try readUInt64LE(body, at: &offset),
            boundaryNodeId: try readUInt64LE(body, at: &offset),
            publicationId: try readUInt64LE(body, at: &offset),
            expectedPublishedGeneration: try readUInt64LE(body, at: &offset),
            candidateRootId: try readUInt64LE(body, at: &offset)
        )
        let maximum = UInt64(Int64.max)
        guard identity.sessionEpoch > 0, identity.publicationId > 0,
              [identity.sessionEpoch, identity.boundaryNodeId,
               identity.publicationId, identity.expectedPublishedGeneration,
               identity.candidateRootId].allSatisfy({ $0 <= maximum }) else {
            throw NativelyWireError.invalidPublication
        }
        return identity
    }

    /// Parses the OPEN body used by the external publication record.
    public func decodePublicationOpenBody(_ body: UnsafeRawBufferPointer) throws -> NativelyPublicationOpen {
        guard body.count >= 51 else { throw NativelyWireError.invalidLength }

        var offset = 0
        let epoch = try readUInt64LE(body, at: &offset)
        let boundary = try readUInt64LE(body, at: &offset)
        let publication = try readUInt64LE(body, at: &offset)
        let generation = try readUInt64LE(body, at: &offset)
        let candidate = try readUInt64LE(body, at: &offset)
        let old = try readUInt64LE(body, at: &offset)
        let scope = body[offset]
        offset += 1
        let count = Int(try readUInt16LE(body, at: &offset))
        guard body.count == 51 + count * 8 else { throw NativelyWireError.invalidLength }
        var exits: [UInt64] = []
        var prior: UInt64 = 0
        for _ in 0..<count {
            let root = try readUInt64LE(body, at: &offset)
            guard root > prior, root <= UInt64(Int64.max), root != old,
                  candidate == 0, scope == 0 else { throw NativelyWireError.invalidPublication }
            exits.append(root)
            prior = root
        }

        let maximum = UInt64(Int64.max)
        guard epoch > 0, epoch <= maximum,
              boundary <= maximum,
              publication > 0, publication <= maximum,
              generation <= maximum,
              candidate <= maximum,
              old <= maximum,
              scope <= 1,
              (scope == 0 && boundary > 0) || (scope == 1 && boundary == 0),
              (old != 0 || candidate != 0), old != candidate else {
            throw NativelyWireError.invalidPublication
        }

        return NativelyPublicationOpen(
            identity: NativelyPublicationIdentity(
                sessionEpoch: epoch,
                boundaryNodeId: boundary,
                publicationId: publication,
                expectedPublishedGeneration: generation,
                candidateRootId: candidate
            ),
            oldRootId: old,
            scopeKind: scope,
            additionalExitRootIds: exits
        )
    }

    /// Parses the exact v5 STAGE body using the ordinary/navigation decoder.
    public func decodePublicationStageBody(_ body: UnsafeRawBufferPointer) throws -> NativelyPublicationStage {
        guard body.count >= 58 else { throw NativelyWireError.invalidLength }

        var offset = 0
        let identity = NativelyPublicationIdentity(
            sessionEpoch: try readUInt64LE(body, at: &offset),
            boundaryNodeId: try readUInt64LE(body, at: &offset),
            publicationId: try readUInt64LE(body, at: &offset),
            expectedPublishedGeneration: try readUInt64LE(body, at: &offset),
            candidateRootId: try readUInt64LE(body, at: &offset)
        )
        let revision = try readUInt64LE(body, at: &offset)
        let count = Int(try readUInt16LE(body, at: &offset))
        guard count <= (body.count - offset - 8) / 32 else { throw NativelyWireError.invalidLength }

        var requirements: [NativelyPublicationRequirement] = []
        requirements.reserveCapacity(count)
        var prior: (UInt64, UInt64) = (0, 0)
        for _ in 0..<count {
            let entry = NativelyPublicationRequirement(
                navigatorNodeId: try readUInt64LE(body, at: &offset),
                presentationId: try readUInt64LE(body, at: &offset),
                contentRootId: try readUInt64LE(body, at: &offset),
                metricsGeneration: try readUInt64LE(body, at: &offset)
            )
            guard entry.navigatorNodeId > 0, entry.presentationId > 0,
                  entry.contentRootId > 0, entry.metricsGeneration > 0,
                  entry.navigatorNodeId > prior.0 ||
                    (entry.navigatorNodeId == prior.0 && entry.presentationId > prior.1) else {
                throw NativelyWireError.invalidPublication
            }
            prior = (entry.navigatorNodeId, entry.presentationId)
            requirements.append(entry)
        }

        let mutationCount = try readUInt32LE(body, at: &offset)
        let mutationLength = Int(try readUInt32LE(body, at: &offset))
        guard mutationLength == body.count - offset,
              identity.sessionEpoch > 0, identity.publicationId > 0,
              identity.boundaryNodeId > 0,
              revision > 0,
              [identity.sessionEpoch, identity.boundaryNodeId, identity.publicationId,
               identity.expectedPublishedGeneration, identity.candidateRootId, revision]
                .allSatisfy({ $0 <= UInt64(Int64.max) }) else {
            throw NativelyWireError.invalidPublication
        }

        var packet = Data()
        for value in [Self.magic, Self.abiVersion, mutationCount, UInt32(mutationLength)] {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { packet.append(contentsOf: $0) }
        }
        packet.append(contentsOf: body[offset..<body.count])
        let mutations = try packet.withUnsafeBytes { try decode(buffer: $0) }
        guard !mutations.contains(where: { $0.isPublication }) else {
            throw NativelyWireError.invalidPublication
        }

        return NativelyPublicationStage(identity: identity, revision: revision,
                                        requirements: requirements, mutations: mutations)
    }

    /// Parses the exact v5 PUBLISH body using the ordinary/navigation decoder.
    public func decodePublicationPublishBody(_ body: UnsafeRawBufferPointer) throws -> NativelyPublicationPublish {
        guard body.count >= 56 else { throw NativelyWireError.invalidLength }

        var offset = 0
        let identity = NativelyPublicationIdentity(
            sessionEpoch: try readUInt64LE(body, at: &offset),
            boundaryNodeId: try readUInt64LE(body, at: &offset),
            publicationId: try readUInt64LE(body, at: &offset),
            expectedPublishedGeneration: try readUInt64LE(body, at: &offset),
            candidateRootId: try readUInt64LE(body, at: &offset)
        )
        let revision = try readUInt64LE(body, at: &offset)
        let mutationCount = try readUInt32LE(body, at: &offset)
        let mutationLength = Int(try readUInt32LE(body, at: &offset))
        guard mutationLength == body.count - offset,
              identity.sessionEpoch > 0, identity.boundaryNodeId > 0,
              identity.publicationId > 0,
              revision > 0,
              [identity.sessionEpoch, identity.boundaryNodeId, identity.publicationId,
               identity.expectedPublishedGeneration, identity.candidateRootId, revision]
                .allSatisfy({ $0 <= UInt64(Int64.max) }) else {
            throw NativelyWireError.invalidPublication
        }

        let mutationBytes = Data(body[offset..<body.count])
        var packet = Data()
        for value in [Self.magic, Self.abiVersion, mutationCount, UInt32(mutationLength)] {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { packet.append(contentsOf: $0) }
        }
        packet.append(mutationBytes)
        let mutations = try packet.withUnsafeBytes { try decode(buffer: $0) }
        guard !mutations.contains(where: { $0.isPublication }) else {
            throw NativelyWireError.invalidPublication
        }

        return NativelyPublicationPublish(identity: identity, stageRevision: revision,
                                           mutationBytes: mutationBytes, mutations: mutations)
    }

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

            case 0x10: // MENU_ACTIVE
                let id = try readUInt64LE(buffer, at: &offset)
                let owner = try readUInt64LE(buffer, at: &offset)
                guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
                let active = buffer[offset]
                offset += 1
                guard owner > 0, owner <= UInt64(Int64.max), active <= 1 else { throw NativelyWireError.invalidPropertyType }
                commands.append(.menuActive(id: id, owner: owner, active: active == 1))

            case 0x0F: // SEARCH_ACTIVE
                let id = try readUInt64LE(buffer, at: &offset)
                guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
                let active = buffer[offset]
                offset += 1
                guard active <= 1 else { throw NativelyWireError.invalidPropertyType }
                commands.append(.searchActive(id: id, active: active == 1))

            case 0x0E: // CORRECT_SCROLL_OFFSET
                let id = try readUInt64LE(buffer, at: &offset)
                let delta = try readFiniteDouble(buffer, at: &offset)
                commands.append(.correctScrollOffset(id: id, delta: delta))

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

            case 0x0C:
                guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
                let action = buffer[offset]; offset += 1
                let length = Int(try readUInt32LE(buffer, at: &offset))
                guard length <= buffer.count - offset else { throw NativelyWireError.truncatedBuffer }
                let body = UnsafeRawBufferPointer(rebasing: buffer[offset..<(offset + length)])
                commands.append(.navigation(try decodeNavigation(action: action, body: body)))
                offset += length
            case 0x0D: // PUBLICATION
                guard offset < buffer.count else { throw NativelyWireError.truncatedBuffer }
                let action = buffer[offset]
                offset += 1
                let length = Int(try readUInt32LE(buffer, at: &offset))
                guard length <= buffer.count - offset else { throw NativelyWireError.truncatedBuffer }
                let body = UnsafeRawBufferPointer(rebasing: buffer[offset..<(offset + length)])

                switch action {
                case 1: commands.append(.publicationOpen(try decodePublicationOpenBody(body)))
                case 2: commands.append(.publicationStage(try decodePublicationStageBody(body)))
                case 3: commands.append(.publicationPublish(try decodePublicationPublishBody(body)))
                case 4: commands.append(.publicationAbort(try decodePublicationAbortBody(body)))
                case 5: commands.append(.publicationQueryStatus(try decodePublicationQueryStatusBody(body)))
                default: throw NativelyWireError.invalidPublication
                }
                offset += length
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

        case 0x09: // COLOR_VALUE
            return .extendedColorValue(try readColor(b, at: &o))

        case 0x08, 0x0A: // ATTRIBUTED_TEXT / ATTRIBUTED_TEXT_VALUE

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
                guard fontSize >= 0 else {
                    throw NativelyWireError.invalidPropertyType
                }
                let fontWeight = try readUInt16LE(b, at: &o)
                guard o < b.count else { throw NativelyWireError.truncatedBuffer }
                let fontStyle = b[o]; o += 1
                guard fontStyle <= 1 else { throw NativelyWireError.invalidPropertyType }

                guard o < b.count else { throw NativelyWireError.truncatedBuffer }
                let hasColor = b[o]; o += 1
                var color: UInt32? = nil
                var colorValue: NativelyColor? = nil
                if hasColor == 1 {
                    if tag == 0x0A {
                        let value = try readColor(b, at: &o)
                        colorValue = value
                    } else {
                        color = try readUInt32LE(b, at: &o)
                    }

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
                    fontFamily: fontFamily,
                    colorValue: colorValue
                ))
            }
            return .attributedText(NativelyAttributedText(text: text, runs: runs))

        default:
            throw NativelyWireError.invalidPropertyType
        }
    }
    private func readColor(_ bytes: UnsafeRawBufferPointer, at offset: inout Int) throws -> NativelyColor {
        let length = Int(try readUInt32LE(bytes, at: &offset))
        guard length <= bytes.count - offset else { throw NativelyWireError.truncatedBuffer }
        let data = Data(bytes[offset..<(offset + length)])
        offset += length
        do { return try NativelyColor.decode(data) }
        catch { throw NativelyWireError.invalidPropertyType }
    }

}

/// Payloads for the existing native event dispatcher. Interactive progress stays native.
public enum NativelyNavigationEvents {
    private static func check(_ condition: Bool) throws {
        if !condition { throw NativelyWireError.invalidNavigation }
    }
    private static func put<T: FixedWidthInteger>(_ value: T, into data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }
    private static func frame(_ id: NativelyNavigationIdentity, _ tag: UInt8, _ body: Data = Data(), version: UInt16 = 1) throws -> Data {
        try check(id.epoch > 0 && id.navigator > 0 && id.transaction > 0)
        try check([id.epoch, id.navigator, id.transaction, id.revision].allSatisfy { $0 <= UInt64(Int64.max) })
        var data = Data()
        put(version, into: &data); put(tag, into: &data); put(UInt32(32 + body.count), into: &data)
        for value in [id.epoch, id.navigator, id.transaction, id.revision] { put(value, into: &data) }
        data.append(body)
        return data
    }
    public static func began(_ id: NativelyNavigationIdentity) throws -> Data { try frame(id, 3) }
    public static func start(_ id: NativelyNavigationIdentity, lifetime: UInt64, presentation: UInt64) throws -> Data {
        try check(id.transaction % 2 == 0 && lifetime > 0 && presentation > 0 && lifetime <= UInt64(Int64.max) && presentation <= UInt64(Int64.max))
        var data = Data(); put(lifetime, into: &data); put(presentation, into: &data)
        return try frame(id, 1, data)
    }
    public static func status(_ id: NativelyNavigationIdentity, phase: UInt8) throws -> Data {
        try check(phase <= 5)
        return try frame(id, 7, Data([phase]))
    }
    public static func fault(_ id: NativelyNavigationIdentity, error: Int32) throws -> Data {
        try check(error < 0)
        var data = Data(); put(error, into: &data)
        return try frame(id, 6, data)
    }
    public static func released(_ id: NativelyNavigationIdentity, presentations: [UInt64]) throws -> Data {
        try check(presentations.count <= 65535 && Set(presentations).count == presentations.count)
        try check(presentations.allSatisfy { $0 > 0 && $0 <= UInt64(Int64.max) })
        var data = Data(); put(UInt16(presentations.count), into: &data)
        for value in presentations { put(value, into: &data) }
        return try frame(id, 5, data)
    }
    public static func navigatorReleased(_ id: NativelyNavigationIdentity, presentations: [UInt64]) throws -> Data {
        try check(presentations.count <= 65535 && Set(presentations).count == presentations.count)
        try check(presentations.allSatisfy { $0 > 0 && $0 <= UInt64(Int64.max) } && presentations == presentations.sorted())
        var data = Data(); put(UInt16(presentations.count), into: &data)
        for value in presentations { put(value, into: &data) }
        return try frame(id, 8, data)
    }
    public static func settled(_ id: NativelyNavigationIdentity, outcome: UInt8, revision: UInt64,
                               error: Int32, projection: [NativelyNavigationPresentation],
                               stockResult: NativelyStockDialogResult? = nil) throws -> Data {
        try check(outcome <= 2 && id.revision <= UInt64(Int64.max))
        try check(outcome != 0 || id.revision < UInt64(Int64.max))
        try check(revision == id.revision + (outcome == 0 ? 1 : 0))
        try check(outcome == 2 ? error < 0 : error == 0)
        try check(projection.count <= 65535 && (!projection.isEmpty || (outcome == 2 && id.revision == 0)))
        let configured = stockResult != nil || projection.contains { $0.sheetOptions != nil }
        var lifetimes = Set<UInt64>(), presentations = Set<UInt64>(), roots = Set<UInt64>()
        var data = Data(); put(outcome, into: &data); put(revision, into: &data)
        put(error, into: &data); put(UInt16(projection.count), into: &data)
        for (index, p) in projection.enumerated() {
            try check([p.lifetime, p.presentation, p.root].allSatisfy { $0 > 0 && $0 <= UInt64(Int64.max) })
            try check(p.kind <= 2 && lifetimes.insert(p.lifetime).inserted && presentations.insert(p.presentation).inserted && roots.insert(p.root).inserted)
            try check(p.kind == 0 ? p.presenter == 0 : index > 0 && index == projection.count - 1 && p.presenter == projection[index - 1].presentation)
            for value in [p.lifetime, p.presentation, p.root, p.presenter] { put(value, into: &data) }
            put(p.kind, into: &data)
            if configured {
                let bytes = p.sheetOptions?.bytes ?? Data([0, 0, 0, 0])
                put(UInt32(bytes.count), into: &data)
                data.append(bytes)
            }
        }
        if let stockResult {
            try check(outcome == 0 && id.transaction % 2 == 0 && stockResult.presentation > 0 &&
                stockResult.presentation <= UInt64(Int64.max) && !presentations.contains(stockResult.presentation) &&
                stockResult.action < UInt16.max)
            put(stockResult.presentation, into: &data)
            put(stockResult.action, into: &data)
            if let input = stockResult.input {
                try check(input.count <= Int(UInt32.max))
                put(UInt32(input.count), into: &data)
                data.append(input)
            }
        }
        return try frame(id, 4, data, version: stockResult?.input != nil ? 8 : stockResult != nil ? 7 : configured ? 3 : 1)
    }
    public static func metrics(_ id: NativelyNavigationIdentity, presentation: UInt64, generation: UInt64,
                               environment: NativelyEnvironmentSnapshot,
                               layoutOffer: (width: Double, height: Double)? = nil,
                               belowBarPrimaryScroll: Bool = false) throws -> Data {
        try check(presentation > 0 && generation > 0 && presentation <= UInt64(Int64.max) && generation <= UInt64(Int64.max))
        try check(!belowBarPrimaryScroll || layoutOffer == nil)
        let bytes = environment.encode()
        for offset in Array(stride(from: 8, through: 120, by: 8)) + Array(stride(from: 136, through: 168, by: 8)) {
            var bits: UInt64 = 0
            for index in 0..<8 { bits |= UInt64(bytes[offset + index]) << (index * 8) }
            let value = Double(bitPattern: bits)
            try check(value.isFinite && value >= 0)
        }
        try check(environment.logicalWidth > 0 && environment.logicalHeight > 0 && environment.devicePixelRatio > 0 && environment.textScaleFactor > 0)
        try check(environment.orientation <= 1 && environment.textDirection <= 1)
        var data = Data(); put(presentation, into: &data); put(generation, into: &data)
        data.append(contentsOf: bytes)
        if let layoutOffer {
            try check(layoutOffer.width.isFinite && layoutOffer.width > 0 &&
                      layoutOffer.height.isFinite && layoutOffer.height > 0)
            put(layoutOffer.width.bitPattern, into: &data)
            put(layoutOffer.height.bitPattern, into: &data)
        }
        let version: UInt16 = belowBarPrimaryScroll ? 4 : (layoutOffer == nil ? 1 : 2)
        return try frame(id, 2, data, version: version)
    }
}

public struct NativelyStockDialogResult: Equatable {
    let presentation: UInt64
    let action: UInt16
    var input: Data? = nil
}

public struct NativelyNavigationIdentity: Equatable {
    public let epoch: UInt64, navigator: UInt64, transaction: UInt64, revision: UInt64
}
public struct NativelyNavigationPresentation: Equatable {
    public let lifetime: UInt64, presentation: UInt64, root: UInt64, presenter: UInt64
    public let kind: UInt8
    public var sheetOptions: NativelySheetOptions? = nil
}
public struct NativelyNavigationEdit: Equatable {
    public let kind: UInt8
    public let index: UInt32
    public var lifetime: UInt64 = 0, oldPresentation: UInt64 = 0
    public var incoming: NativelyNavigationPresentation? = nil
}
public struct NativelyNavigationCommand: Equatable {
    public let action: UInt8
    public let identity: NativelyNavigationIdentity
    public var edits: [NativelyNavigationEdit] = []
    public var presentation: UInt64 = 0, generation: UInt64 = 0
    public var outcome: UInt8 = 0
    public var actualRevision: UInt64 = 0
}

extension NativelyNavigationCommand {
    /// Applies a decoded delta to a copy; presentation cannot begin until this proof succeeds.
    public func project(committed: [NativelyNavigationPresentation], revision: UInt64,
                        rootAvailable: (UInt64) -> Bool) throws -> [NativelyNavigationPresentation] {
        func valid(_ condition: Bool) throws {
            if !condition { throw NativelyWireError.invalidNavigation }
        }
        try valid(action == 1 && identity.revision == revision)
        var next = committed
        let oldLifetimes = Set(committed.map(\.lifetime))
        let oldPresentations = Set(committed.map(\.presentation))
        let oldRoots = Set(committed.map(\.root))
        for edit in edits {
            let index = Int(edit.index)
            try valid(index <= next.count)
            switch edit.kind {
            case 0:
                try valid(index < next.count)
                let old = next[index]
                try valid(old.lifetime == edit.lifetime && old.presentation == edit.oldPresentation)
                next.remove(at: index)
            case 1:
                guard let incoming = edit.incoming else { throw NativelyWireError.invalidNavigation }
                try valid(!oldLifetimes.contains(incoming.lifetime) && !oldPresentations.contains(incoming.presentation) && !oldRoots.contains(incoming.root))
                next.insert(incoming, at: index)
            case 2:
                try valid(index < next.count)
                let old = next[index]
                guard let incoming = edit.incoming else { throw NativelyWireError.invalidNavigation }
                try valid(old.presentation == edit.oldPresentation && old.lifetime == incoming.lifetime && old.root == incoming.root)
                try valid(!oldPresentations.contains(incoming.presentation))
                next[index] = incoming
            default: throw NativelyWireError.invalidNavigation
            }
        }
        try valid(!next.isEmpty && next.count <= 65535)
        try valid(Set(next.map(\.lifetime)).count == next.count && Set(next.map(\.presentation)).count == next.count && Set(next.map(\.root)).count == next.count)
        for (index, p) in next.enumerated() {
            try valid([p.lifetime, p.presentation, p.root].allSatisfy { $0 > 0 && $0 <= UInt64(Int64.max) })
            try valid(rootAvailable(p.root) && p.kind <= 2)
            try valid(p.kind == 0 ? p.presenter == 0 : index > 0 && index == next.count - 1 && p.presenter == next[index - 1].presentation)
        }
        return next
    }
}

private func decodeNavigation(action: UInt8, body: UnsafeRawBufferPointer) throws -> NativelyNavigationCommand {
    var offset = 0
    func valid(_ condition: Bool) throws { if !condition { throw NativelyWireError.invalidNavigation } }
    func number(_ size: Int) throws -> UInt64 {
        guard size <= body.count - offset else { throw NativelyWireError.truncatedBuffer }
        var result: UInt64 = 0
        for i in 0..<size { result |= UInt64(body[offset + i]) << (i * 8) }
        offset += size; return result
    }
    func id(_ allowZero: Bool = false) throws -> UInt64 {
        let value = try number(8)
        try valid(value <= UInt64(Int64.max) && (allowZero || value > 0)); return value
    }
    func presentation() throws -> NativelyNavigationPresentation {
        var p = NativelyNavigationPresentation(lifetime: try id(), presentation: try id(), root: try id(), presenter: try id(true), kind: UInt8(try number(1)))
        if action == 8 {
            let count = Int(try number(4))
            try valid(count <= 16384 && count <= body.count - offset)
            let bytes = Data(body[offset..<(offset + count)])
            offset += count
            let options = try NativelySheetOptions.decode(bytes, kind: p.kind)
            if bytes != Data([0, 0, 0, 0]) { p.sheetOptions = options }
        }
        try valid(p.kind <= 2 && (p.kind == 0 ? p.presenter == 0 : p.presenter > 0 && p.presenter != p.presentation))
        return p
    }
    try valid((1...6).contains(action) || action == 8)
    let identity = NativelyNavigationIdentity(epoch: try id(), navigator: try id(), transaction: try id(), revision: try id(true))
    var result = NativelyNavigationCommand(action: action == 8 ? 1 : action, identity: identity)
    switch action {
    case 1, 8:
        try valid(identity.transaction % 2 == 1)
        let count = Int(try number(2))
        guard count * 21 <= body.count - offset else { throw NativelyWireError.truncatedBuffer }
        var additions = false, previousRemove: Int64 = 0x100000000, previousAdd: Int64 = -1
        var incoming = Set<UInt64>(), outgoing = Set<UInt64>(), lifetimes = Set<UInt64>(), roots = Set<UInt64>()
        for _ in 0..<count {
            let kind = UInt8(try number(1)); try valid(kind <= 2)
            let index = UInt32(try number(4)); var edit = NativelyNavigationEdit(kind: kind, index: index)
            if kind == 0 {
                try valid(!additions && Int64(index) < previousRemove); previousRemove = Int64(index)
                edit.lifetime = try id(); edit.oldPresentation = try id()
                try valid(outgoing.insert(edit.oldPresentation).inserted)
            } else {
                additions = true; try valid(Int64(index) > previousAdd); previousAdd = Int64(index)
                if kind == 2 { edit.oldPresentation = try id() }
                let p = try presentation(); edit.incoming = p
                try valid(incoming.insert(p.presentation).inserted && lifetimes.insert(p.lifetime).inserted && roots.insert(p.root).inserted)
                if kind == 2 { try valid(edit.oldPresentation != p.presentation && outgoing.insert(edit.oldPresentation).inserted) }
            }
            result.edits.append(edit)
        }
        try valid(incoming.intersection(outgoing).isEmpty)
    case 2:
        result.presentation = try id(); result.generation = try id()
    case 4:
        result.outcome = UInt8(try number(1)); try valid(result.outcome <= 2)
        result.actualRevision = try id(true)
        try valid(result.outcome != 0 || identity.revision < UInt64(Int64.max))
        try valid(result.actualRevision == identity.revision + (result.outcome == 0 ? 1 : 0))
    case 6:
        try valid(identity.transaction % 2 == 1)
    default: break
    }
    try valid(offset == body.count)
    return result
}

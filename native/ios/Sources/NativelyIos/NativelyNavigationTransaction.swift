import Foundation

/// Captured presentation work and release proof. Logical routing stays in Dart.
final class NativelyNavigationTransaction {
    let identity: NativelyNavigationIdentity
    let before: [NativelyNavigationPresentation]
    let desired: [NativelyNavigationPresentation]
    private let incoming: Set<UInt64>
    private var generations: [UInt64: UInt64] = [:]
    private var ready: [UInt64: UInt64] = [:]
    private var laidOut: [UInt64: UInt64] = [:]
    private var beginRequested = false
    private(set) var phase: UInt8 = 0
    private var terminalOutcome: UInt8?
    private var terminalProjection: [NativelyNavigationPresentation]?
    private var terminalBytes: Data?
    private var releasedBytes: Data?

    var hasRequestedBegin: Bool { beginRequested }

    var terminalEvidence: Data? { terminalBytes }
    var releaseEvidence: Data? { releasedBytes }

    init(identity: NativelyNavigationIdentity, before: [NativelyNavigationPresentation],
         desired: [NativelyNavigationPresentation]) {
        self.identity = identity
        self.before = before
        self.desired = desired
        incoming = Set(desired.filter { next in next.sheetOptions?.stockDialog == nil &&
            !before.contains { $0.presentation == next.presentation } }.map(\.presentation))
    }

    func measured(_ presentation: UInt64, generation: UInt64) throws {
        guard phase == 0, incoming.contains(presentation), generation > (generations[presentation] ?? 0) else {
            throw NativelyWireError.invalidNavigation
        }
        generations[presentation] = generation
        ready.removeValue(forKey: presentation)
        laidOut.removeValue(forKey: presentation)
    }

    func contentReady(_ id: NativelyNavigationIdentity, presentation: UInt64, generation: UInt64) -> Bool {
        guard id == identity, phase == 0, incoming.contains(presentation), generations[presentation] == generation else { return false }
        ready[presentation] = generation
        return true
    }

    func contentLaidOut(_ presentation: UInt64, generation: UInt64) {
        if phase == 0 && ready[presentation] == generation { laidOut[presentation] = generation }
    }

    func acceptsBegin(_ id: NativelyNavigationIdentity) -> Bool {
        id == identity && phase == 0 && !beginRequested
    }

    func requestBegin(_ id: NativelyNavigationIdentity) -> Bool {
        guard acceptsBegin(id) else { return false }
        beginRequested = true
        return true
    }

    func begin(_ id: NativelyNavigationIdentity) throws -> Data? {
        guard id == identity, phase == 0, beginRequested,
              incoming.allSatisfy({ generations[$0] != nil && ready[$0] == generations[$0] && laidOut[$0] == generations[$0] }) else { return nil }
        let event = try NativelyNavigationEvents.began(identity)
        phase = 1
        return event
    }

    func settle(outcome: UInt8, actual: [NativelyNavigationPresentation], error: Int32 = 0,
                stockResult: NativelyStockDialogResult? = nil) throws -> Data {
        guard phase <= 2 else { throw NativelyWireError.invalidNavigation }
        if let bytes = terminalBytes {
            guard outcome == terminalOutcome, actual == terminalProjection else { throw NativelyWireError.invalidNavigation }
            return bytes
        }
        guard outcome <= 2, outcome == 2 || phase == 1,
              actual == (outcome == 0 ? desired : before),
              outcome != 0 || identity.revision < UInt64(Int64.max) else { throw NativelyWireError.invalidNavigation }
        let bytes = try NativelyNavigationEvents.settled(identity, outcome: outcome,
            revision: identity.revision + (outcome == 0 ? 1 : 0), error: error, projection: actual,
            stockResult: stockResult)
        terminalOutcome = outcome
        terminalProjection = actual
        terminalBytes = bytes
        phase = 2
        return bytes
    }

    func acknowledge(_ command: NativelyNavigationCommand) -> [UInt64]? {
        guard command.action == 4, command.identity == identity, phase == 2,
              command.outcome == terminalOutcome,
              command.actualRevision == identity.revision + (terminalOutcome == 0 ? 1 : 0),
              let projection = terminalProjection else { return nil }
        let retained = Set(projection.map(\.presentation))
        var seen = Set<UInt64>()
        return (before + desired).map(\.presentation).filter { seen.insert($0).inserted && !retained.contains($0) }
    }

    func released(_ command: NativelyNavigationCommand, actualReleased: [UInt64]) throws -> Data? {
        guard let expected = acknowledge(command), actualReleased == expected else { return nil }
        let bytes = try NativelyNavigationEvents.released(identity, presentations: expected)
        releasedBytes = bytes
        phase = 3
        return bytes
    }
}

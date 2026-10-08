import Foundation

/// A host-owned OS delivery envelope. It never contains route or policy state.
final class NativelyIngressStore {
    static let shared = NativelyIngressStore()

    typealias Notification = @convention(c) (UInt64) -> Void

    private struct Delivery {
        let sequence: UInt64
        let bytes: [UInt8]
        let initial: Bool
    }

    let incarnation: UInt64

    private let condition = NSCondition()
    private var sequence: UInt64 = 0
    private var pending: [Delivery] = []
    private var hasInitial = false
    private var ambiguousInitial = false
    private var malformedInitial = false
    private var epoch: UInt64 = 0
    private var closedEpoch: UInt64 = 0
    private var notification: Notification?
    private var notificationsInFlight = 0

    init(incarnation: UInt64 = UInt64.random(in: 1...UInt64.max)) {
        precondition(incarnation != 0)
        self.incarnation = incarnation
    }

    @discardableResult
    func capture(_ originalURI: String, cold: Bool) -> UInt64? {
        let bytes = Array(originalURI.utf8)
        guard !bytes.isEmpty, bytes.count <= 8192 else { return nil }

        condition.lock()
        guard sequence < UInt64.max else {
            condition.unlock()
            return nil
        }
        sequence += 1
        let capturedSequence = sequence
        let initial = cold && !hasInitial
        if initial { hasInitial = true }
        pending.append(Delivery(sequence: capturedSequence, bytes: bytes, initial: initial))
        let shouldSignal = !initial && notification != nil
        condition.unlock()

        if shouldSignal { signal() }
        return capturedSequence
    }

    func read(initial: Bool, epoch requestedEpoch: UInt64,
              record: UnsafeMutableRawPointer?, buffer: UnsafeMutablePointer<UInt8>?,
              capacity: UInt32) -> Int32 {
        guard requestedEpoch != 0, let record, let buffer else { return -1 }
        condition.lock()
        guard admitEpoch(requestedEpoch) else {
            condition.unlock()
            return -2
        }
        if initial && ambiguousInitial {
            condition.unlock()
            return -3
        }
        if initial && malformedInitial {
            condition.unlock()
            return -4
        }
        guard let delivery = pending.first(where: { $0.initial == initial }) else {
            condition.unlock()
            return 1
        }

        // The record is written even on a short buffer so Dart can allocate the
        // exact size. The URI is copied only when the full buffer is available.
        let fields = record.assumingMemoryBound(to: UInt64.self)
        fields[0] = incarnation
        fields[1] = delivery.sequence
        fields[2] = requestedEpoch
        fields[3] = UInt64(delivery.bytes.count)
        guard Int(capacity) >= delivery.bytes.count else {
            condition.unlock()
            return 2
        }
        delivery.bytes.withUnsafeBufferPointer { bytes in
            buffer.update(from: bytes.baseAddress!, count: bytes.count)
        }
        condition.unlock()
        return 0
    }

    func rejectAmbiguousInitial() {
        condition.lock()
        ambiguousInitial = true
        condition.unlock()
    }

    func rejectMalformedInitial() {
        condition.lock()
        malformedInitial = true
        condition.unlock()
    }

    func bind(epoch requestedEpoch: UInt64, notification callback: Notification?) -> Int32 {
        guard requestedEpoch != 0, let callback else { return -1 }
        condition.lock()
        guard admitEpoch(requestedEpoch), notification == nil else {
            condition.unlock()
            return -2
        }
        notification = callback
        let hasWarm = pending.contains(where: { !$0.initial })
        condition.unlock()
        if hasWarm { signal() }
        return 0
    }

    func acknowledge(epoch requestedEpoch: UInt64, incarnation requestedIncarnation: UInt64,
                     sequence requestedSequence: UInt64) -> Int32 {
        condition.lock()
        defer { condition.unlock() }
        guard requestedEpoch == epoch, requestedIncarnation == incarnation,
              requestedSequence != 0, requestedSequence <= sequence else { return -2 }
        pending.removeAll(where: { $0.sequence == requestedSequence })
        return 0
    }

    func unbind(epoch requestedEpoch: UInt64) {
        condition.lock()
        guard requestedEpoch == epoch else {
            condition.unlock()
            return
        }
        notification = nil
        while notificationsInFlight != 0 { condition.wait() }
        closedEpoch = requestedEpoch
        epoch = 0
        condition.unlock()
    }

    private func admitEpoch(_ requested: UInt64) -> Bool {
        if epoch == 0 {
            guard requested > closedEpoch else { return false }
            epoch = requested
        }
        return epoch == requested
    }

    private func signal() {
        condition.lock()
        guard let callback = notification, epoch != 0 else {
            condition.unlock()
            return
        }
        let currentEpoch = epoch
        notificationsInFlight += 1
        condition.unlock()

        callback(currentEpoch)

        condition.lock()
        notificationsInFlight -= 1
        condition.broadcast()
        condition.unlock()
    }
}

@_cdecl("natively_ios_ingress_abi_version")
public func natively_ios_ingress_abi_version() -> UInt32 { 1 }

@_cdecl("natively_ios_ingress_initial")
public func natively_ios_ingress_initial(
    _ epoch: UInt64, _ record: UnsafeMutableRawPointer?,
    _ buffer: UnsafeMutablePointer<UInt8>?, _ capacity: UInt32
) -> Int32 {
    NativelyIngressStore.shared.read(initial: true, epoch: epoch,
                                     record: record, buffer: buffer, capacity: capacity)
}

@_cdecl("natively_ios_ingress_next")
public func natively_ios_ingress_next(
    _ epoch: UInt64, _ record: UnsafeMutableRawPointer?,
    _ buffer: UnsafeMutablePointer<UInt8>?, _ capacity: UInt32
) -> Int32 {
    NativelyIngressStore.shared.read(initial: false, epoch: epoch,
                                     record: record, buffer: buffer, capacity: capacity)
}

@_cdecl("natively_ios_ingress_bind")
public func natively_ios_ingress_bind(
    _ epoch: UInt64, _ callback: (@convention(c) (UInt64) -> Void)?
) -> Int32 {
    NativelyIngressStore.shared.bind(epoch: epoch, notification: callback)
}

@_cdecl("natively_ios_ingress_ack")
public func natively_ios_ingress_ack(
    _ epoch: UInt64, _ incarnation: UInt64, _ sequence: UInt64
) -> Int32 {
    NativelyIngressStore.shared.acknowledge(epoch: epoch,
                                           incarnation: incarnation, sequence: sequence)
}

@_cdecl("natively_ios_ingress_unbind")
public func natively_ios_ingress_unbind(_ epoch: UInt64) {
    NativelyIngressStore.shared.unbind(epoch: epoch)
}

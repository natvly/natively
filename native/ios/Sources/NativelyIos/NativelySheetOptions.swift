import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Validated creation values. UIKit owns subsequent selection and interaction.
public struct NativelySheetOptions: Equatable {
    let bytes: Data
    private let ios: [Value?]
    let sharedStops: [SharedStop]
    let sharedInitialIndex: Int?

    struct SharedStop: Equatable {
        let kind: UInt8
        let value: Double?
    }

    var usesSharedStopsOnIOS: Bool { !sharedStops.isEmpty && ios[0] == nil }
    var offersSharedContentExtent: Bool {
        usesSharedStopsOnIOS && sharedStops.first?.kind == 0
    }

    private enum Value: Equatable {
        case bool(Bool), number(Double), text(String), detents([Detent])
    }

    private struct Detent: Equatable {
        let id: String
        let kind: UInt8
        let value: Double?
    }

    static func decode(_ bytes: Data, kind: UInt8) throws -> Self {
        var offset = 0
        func valid(_ condition: Bool) throws {
            if !condition { throw NativelyWireError.invalidNavigation }
        }
        func number(_ size: Int) throws -> UInt64 {
            try valid(size <= bytes.count - offset)
            var value: UInt64 = 0
            for i in 0..<size { value |= UInt64(bytes[offset + i]) << (8 * i) }
            offset += size
            return value
        }
        func scalar() throws -> Double {
            let value = Double(bitPattern: try number(8))
            try valid(value.isFinite)
            return value
        }
        func boolean() throws -> Bool {
            let value = try number(1); try valid(value <= 1)
            return value == 1
        }
        func string() throws -> String {
            let count = Int(try number(2)); try valid(count <= bytes.count - offset)
            guard let value = String(data: bytes.subdata(in: offset..<(offset + count)), encoding: .utf8)
            else { throw NativelyWireError.invalidNavigation }
            offset += count
            return value
        }
        let im = try number(2); try valid(im < 1 << 10)
        var ios = [Value?](repeating: nil, count: 10)
        var detents: [Detent]?
        for bit in ios.indices where im & (1 << bit) != 0 {
            switch bit {
            case 0:
                let count = Int(try number(1)); try valid((1...32).contains(count))
                var stops: [Detent] = []
                for _ in 0..<count {
                    let id = try string(), tag = UInt8(try number(1)); try valid(tag <= 3)
                    let value = tag >= 2 ? try scalar() : nil
                    try valid(tag == 0 ? id == "medium" : tag == 1 ? id == "large" :
                        !id.isEmpty && id.utf16.count <= 128 && id != "medium" && id != "large")
                    if let value { try valid(value > 0 && (tag != 3 || value <= 1)) }
                    stops.append(Detent(id: id, kind: tag, value: value))
                }
                try valid(Set(stops.map(\.id)).count == stops.count)
                let custom = Set(stops.filter { $0.kind >= 2 }.map(\.kind))
                try valid(custom.count <= 1 && !(custom.count > 0 && stops.contains { $0.kind == 0 }))
                for (previous, current) in zip(stops, stops.dropFirst()) {
                    try valid(previous.kind != 1 && (current.kind == 1 ||
                        previous.value != nil && current.value != nil && previous.value! < current.value!))
                }
                detents = stops; ios[bit] = .detents(stops)
            case 1: ios[bit] = .text(try string())
            case 6, 7:
                let value = try scalar(); try valid(bit == 6 ? value > 0 : value >= 0)
                ios[bit] = .number(value)
            default: ios[bit] = .bool(try boolean())
            }
        }
        if case .text(let selected) = ios[1] {
            try valid((detents ?? [Detent(id: "large", kind: 1, value: nil)]).contains { $0.id == selected })
        }
        let am = try number(2); try valid(am < 1 << 14)
        try valid(kind == 2 || im == 0 && am == 0)
        var android = [Value?](repeating: nil, count: 14)
        for bit in android.indices where am & (1 << bit) != 0 {
            switch bit {
            case 0:
                let state = try number(1); try valid(state <= 2)
                android[bit] = .number(Double(state))
            case 2...6:
                let value = try scalar()
                try valid(bit == 2 ? value == -1 || value >= 0 : bit == 3 ? value > 0 && value < 1 && Float(value) > 0 && Float(value) < 1 : bit == 4 ? value >= 0 : value > 0)
                android[bit] = .number(value)
            case 13:
                let value = try string(); try valid(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && value.utf16.count <= 256)
                android[bit] = .text(value)
            default: android[bit] = .bool(try boolean())
            }
        }
        try valid(android[0] != .number(2) || android[1] == .bool(false))
        try valid(android[3] == nil && android[4] == nil || android[1] == .bool(false))
        try valid(android[10] != .bool(false) || android[11] != .bool(true) && android[9] != .bool(true))
        var sharedStops: [SharedStop] = []
        var sharedInitialIndex: Int?
        if offset < bytes.count {
            try valid(kind == 2 && (try number(1)) == 1)
            let androidOverride = try boolean()
            let count = Int(try number(1))
            let initial = Int(try number(1))
            try valid((1...32).contains(count) && initial <= count)
            sharedInitialIndex = initial == 0 ? nil : initial - 1
            for _ in 0..<count {
                let tag = UInt8(try number(1))
                try valid(tag <= 3)
                let value = tag >= 2 ? try scalar() : nil
                if let value { try valid(value > 0 && (tag != 3 || value < 1)) }
                sharedStops.append(SharedStop(kind: tag, value: value))
            }
            try valid(sharedStops.firstIndex { $0.kind == 1 }.map { $0 == count - 1 } ?? true)
            if let content = sharedStops.firstIndex(where: { $0.kind == 0 }) {
                try valid(content == 0 && (count == 1 || (count == 2 && sharedStops[1].kind == 1)))
            }
            for tag in [UInt8(2), UInt8(3)] {
                let values = sharedStops.filter { $0.kind == tag }.compactMap(\.value)
                try valid(zip(values, values.dropFirst()).allSatisfy { $0.0 < $0.1 })
            }
            try valid(ios[1] == nil || detents != nil)
            try valid(androidOverride || [0, 1, 2, 3, 4, 6, 9].allSatisfy { android[$0] == nil })
        }
        try valid(offset == bytes.count)
        return Self(bytes: bytes, ios: ios, sharedStops: sharedStops, sharedInitialIndex: sharedInitialIndex)
    }

    /// iOS 15 cannot express custom heights. Keep the modal usable at native
    /// large, without an unresolved selection or duplicate system detents.
    func nativeFallbackForIOS15() -> Self {
        var adapted = ios
        if case .detents(let stops) = adapted[0] {
            var seen = Set<String>()
            adapted[0] = .detents(stops.compactMap { stop in
                let id = stop.kind == 0 ? "medium" : "large"
                guard seen.insert(id).inserted else { return nil }
                return Detent(id: id, kind: stop.kind == 0 ? 0 : 1, value: nil)
            })
        }
        if case .text(let selected) = adapted[1], selected != "medium" {
            adapted[1] = .text("large")
        }
        return Self(bytes: bytes, ios: adapted, sharedStops: sharedStops, sharedInitialIndex: sharedInitialIndex)
    }

    #if canImport(UIKit)
    func apply(to controller: UIViewController, sharedContentHeight: ((CGFloat) -> CGFloat?)? = nil) {
        let ios: [Value?]
        if #available(iOS 16.0, *) { ios = self.ios }
        else { ios = nativeFallbackForIOS15().ios }
        if case .bool(let pageSizing) = ios[8] {
            if #available(iOS 17.0, *) {
                controller.sheetPresentationController?.prefersPageSizing = pageSizing
            } else {
                controller.modalPresentationStyle = pageSizing ? .pageSheet : .formSheet
            }
        }
        guard let sheet = controller.sheetPresentationController else { return }
        if case .detents(let stops) = ios[0] {
            var mapped: [UISheetPresentationController.Detent] = []
            var mappedIDs = Set<String>()
            for stop in stops {
                let detent: UISheetPresentationController.Detent
                switch stop.kind {
                case 0: detent = .medium()
                case 1: detent = .large()
                default:
                    if #available(iOS 16.0, *) {
                        detent = .custom(identifier: .init(stop.id)) { context in
                            stop.kind == 2 ? min(stop.value!, context.maximumDetentValue) :
                                stop.value! * context.maximumDetentValue
                        }
                    } else {
                        // iOS 15 has no custom detents. Preserve the modal and
                        // its content using UIKit's native large presentation.
                        detent = .large()
                    }
                }
                let mappedID: String
                if #available(iOS 16.0, *) { mappedID = stop.id }
                else { mappedID = stop.kind == 0 ? "medium" : "large" }
                if mappedIDs.insert(mappedID).inserted {
                    mapped.append(detent)
                }
            }
            sheet.detents = mapped
        } else if usesSharedStopsOnIOS {
            if #available(iOS 16.0, *) {
                let scale = max(controller.traitCollection.displayScale, 1)
                let full = sharedStops.last?.kind == 1
                let count = sharedStops.count - (full ? 1 : 0)
                sheet.detents = (0..<count).map { rank in
                    .custom(identifier: Self.sharedIdentifier(rank)) { context in
                        let maximum = context.maximumDetentValue
                        let content = sharedContentHeight?(maximum)
                        let positions = sharedPositions(maximum: maximum, content: content, scale: scale)
                        return positions.indices.contains(rank) ? positions[rank].height : nil
                    }
                } + (full ? [.large()] : [])

                // Use the authored position until UIKit supplies its actual
                // maximum. The route resolves the same request once on entry.
                let index = sharedInitialIndex ?? 0
                sheet.selectedDetentIdentifier = index == count ? .large : Self.sharedIdentifier(index)
            } else {
                sheet.detents = [.large()]
                sheet.selectedDetentIdentifier = .large
            }
        }
        if case .text(let selected) = ios[1] {
            if #available(iOS 16.0, *) {
                sheet.selectedDetentIdentifier = selected == "medium" ? .medium : selected == "large" ? .large : .init(selected)
            } else {
                sheet.selectedDetentIdentifier = selected == "medium" ? .medium : .large
            }
        }
        if case .bool(let value) = ios[2] { sheet.prefersGrabberVisible = value }
        if case .bool(let value) = ios[3] { sheet.prefersScrollingExpandsWhenScrolledToEdge = value }
        if case .bool(let value) = ios[4] { sheet.prefersEdgeAttachedInCompactHeight = value }
        if case .bool(let value) = ios[5] { sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = value }
        if case .number(let value) = ios[6] { controller.preferredContentSize.width = value }
        if case .number(let value) = ios[7] { sheet.preferredCornerRadius = value }
        if case .bool(let value) = ios[9] { controller.isModalInPresentation = !value }
    }

    @available(iOS 16.0, *)
    private static func sharedIdentifier(_ rank: Int) -> UISheetPresentationController.Detent.Identifier {
        .init("natively-shared-stop-\(rank)")
    }

    private func sharedPositions(maximum: CGFloat, content: CGFloat?, scale: CGFloat)
        -> [(height: CGFloat, indices: [Int])] {
        let full = sharedStops.last?.kind == 1
        let maxPixel = (maximum * scale).rounded()
        let numeric = sharedStops.enumerated().compactMap { index, stop -> (CGFloat, Int)? in
            let height: CGFloat
            switch stop.kind {
            case 0: height = content ?? max(1 / scale, maximum - 1 / scale)
            case 1: return nil
            case 2: height = stop.value!
            default: height = stop.value! * maximum
            }
            let capped = min(max(1 / scale, height), maximum)
            if full && (capped * scale).rounded() >= maxPixel { return nil }
            return (capped, index)
        }.sorted { $0.0 < $1.0 }

        var positions: [(height: CGFloat, indices: [Int])] = []
        for (height, index) in numeric {
            if let last = positions.last, (last.height * scale).rounded() == (height * scale).rounded() {
                positions[positions.count - 1].indices.append(index)
            } else {
                positions.append((height, [index]))
            }
        }
        return positions
    }

    @available(iOS 16.0, *)
    func applyInitialSharedSelection(to sheet: UISheetPresentationController,
                                    maximum: CGFloat, content: CGFloat?, scale: CGFloat) {
        let index = sharedInitialIndex ?? 0
        let rank = sharedPositions(maximum: maximum, content: content, scale: max(1, scale))
            .firstIndex { $0.indices.contains(index) }
        let identifier = rank.map(Self.sharedIdentifier) ?? .large
        if sheet.selectedDetentIdentifier != identifier {
            sheet.selectedDetentIdentifier = identifier
        }
    }
    #endif
}

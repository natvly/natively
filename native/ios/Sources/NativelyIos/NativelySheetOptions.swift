import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Validated creation values. UIKit owns subsequent selection and interaction.
public struct NativelySheetOptions: Equatable {
    let bytes: Data
    private let ios: [Value?]
    var stockDialog: NativelyStockDialogOptions? = nil
    var dialogDismissible: Bool? = nil
    var offersContentExtent: Bool {
        if case .detents(let stops) = ios[0] { return stops.first?.kind == 4 }
        return false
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
                    let id = try string(), tag = UInt8(try number(1)); try valid(tag <= 4)
                    let value = tag == 2 || tag == 3 ? try scalar() : nil
                    try valid(tag == 0 ? id == "medium" : tag == 1 ? id == "large" : tag == 4 ? id == "content" :
                        !id.isEmpty && id.utf16.count <= 128 && id != "medium" && id != "large")
                    if let value { try valid(value > 0 && (tag != 3 || value <= 1)) }
                    stops.append(Detent(id: id, kind: tag, value: value))
                }
                try valid(Set(stops.map(\.id)).count == stops.count)
                if let content = stops.firstIndex(where: { $0.kind == 4 }) {
                    try valid(content == 0 && (count == 1 || (count == 2 && stops.last?.kind == 1)))
                }
                let custom = Set(stops.filter { $0.value != nil }.map(\.kind))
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
        let am = try number(2)
        if am == 0xa000 {
            try valid(kind == 2 && im == 0)
            let dismissible = try boolean()
            try valid(offset == bytes.count)
            return Self(bytes: bytes, ios: ios, dialogDismissible: dismissible)
        }
        if am == 0x9000 {
            try valid(kind == 2 && im == 0)
            let flags = try number(1)
            try valid(flags <= 15)
            let title = flags & 2 == 0 ? nil : try string()
            let message = flags & 4 == 0 ? nil : try string()
            let count = Int(try number(2))
            try valid(count <= (bytes.count - offset) / 5)
            let actions = try (0..<count).map { _ in
                let label = try string(), style = try number(1), actionFlags = try number(1)
                let slot = try number(1)
                try valid(!label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                    style <= 2 && actionFlags <= 3 && slot == 0)
                return NativelyStockDialogOptions.Action(label: label, style: Int(style),
                    enabled: actionFlags & 1 != 0, preferred: actionFlags & 2 != 0)
            }
            var input: NativelyStockDialogOptions.Input?
            if flags & 8 != 0 {
                let encoded = try string()
                guard let value = try? JSONDecoder().decode(NativelyStockDialogOptions.Input.self,
                                                             from: Data(encoded.utf8)) else {
                    throw NativelyWireError.invalidNavigation
                }
                try valid(value.capture.allSatisfy { actions.indices.contains($0) } &&
                    (value.capture.isEmpty || !value.fields.isEmpty) &&
                    value.fields.allSatisfy {
                        !$0.label.isEmpty && (0...12).contains($0.keyboard) && $0.keyboard != 1 &&
                        (0...3).contains($0.capitalization) && (0...11).contains($0.action) &&
                        (!$0.secure || ($0.value.isEmpty && [0, 2].contains($0.keyboard)))
                    })
                input = value
            }
            try valid(actions.filter { $0.style == 1 }.count <= 1 &&
                actions.filter(\.preferred).count <= 1 && offset == bytes.count)
            return Self(bytes: bytes, ios: ios, stockDialog: .init(title: title, message: message, actions: actions, input: input))
        }
        try valid(am < 1 << 15)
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
        if am & (1 << 14) != 0 {
            let count = Int(try number(1))
            let initial = Int(try number(1))
            try valid((1...3).contains(count) && initial <= count)
            var stops: [(tag: UInt8, value: Double?)] = []
            for _ in 0..<count {
                let tag = UInt8(try number(1))
                try valid(tag <= 3)
                let value = tag >= 2 ? try scalar() : nil
                if let value { try valid(value > 0 && (tag != 3 || value < 1)) }
                stops.append((tag, value))
            }
            try valid(stops.firstIndex { $0.tag == 1 }.map { $0 == count - 1 } ?? true)
            if let content = stops.firstIndex(where: { $0.tag == 0 }) {
                try valid(content == 0 && (count == 1 || (count == 2 && stops.last?.tag == 1)))
            }
            for tag in [UInt8(2), UInt8(3)] {
                let values = stops.filter { $0.tag == tag }.compactMap(\.value)
                try valid(zip(values, values.dropFirst()).allSatisfy { $0.0 < $0.1 })
            }
            try valid([0, 1, 2, 3, 4, 6, 9].allSatisfy { android[$0] == nil })
        }
        try valid(offset == bytes.count)
        return Self(bytes: bytes, ios: ios)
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
        return Self(bytes: bytes, ios: adapted)
    }

    #if canImport(UIKit)
    func apply(to controller: UIViewController, contentHeight: ((CGFloat) -> CGFloat?)? = nil) {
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
            let includesLarge = stops.last?.kind == 1
            let scale = max(controller.traitCollection.displayScale, 1)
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
                            let maximum = context.maximumDetentValue
                            if stop.kind == 4 {
                                return Self.resolvedContentDetent(maximum: maximum, content: contentHeight?(maximum),
                                                                  scale: scale, includesLarge: includesLarge)
                            }
                            return stop.kind == 2 ? min(stop.value!, maximum) : stop.value! * maximum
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

    private static func resolvedContentDetent(maximum: CGFloat, content: CGFloat?, scale: CGFloat,
                                              includesLarge: Bool) -> CGFloat? {
        let pixel = 1 / scale
        let height = min(max(pixel, content ?? maximum - pixel), maximum)
        if includesLarge && (height * scale).rounded() == (maximum * scale).rounded() { return nil }
        return height
    }

    @available(iOS 16.0, *)
    func applyInitialContentSelection(to sheet: UISheetPresentationController,
                                      maximum: CGFloat, content: CGFloat?, scale: CGFloat) {
        guard case .detents(let stops) = ios[0], stops.first?.kind == 4, stops.last?.kind == 1 else { return }
        if case .text("large") = ios[1] { return }

        let height = Self.resolvedContentDetent(maximum: maximum, content: content,
                                               scale: max(1, scale), includesLarge: true)
        let identifier: UISheetPresentationController.Detent.Identifier =
            height == nil ? .large : .init(stops[0].id)
        if sheet.selectedDetentIdentifier != identifier {
            sheet.selectedDetentIdentifier = identifier
        }
    }
    #endif
}

struct NativelyStockDialogOptions: Equatable {
    struct Action: Equatable {
        let label: String
        let style: Int
        let enabled: Bool
        let preferred: Bool
    }

    let title: String?
    let message: String?
    let actions: [Action]
    var input: Input? = nil

    struct Input: Decodable, Equatable {
        struct Field: Decodable, Equatable {
            let label: String
            let hint: String
            let value: String
            let secure: Bool
            let keyboard: Int
            let signed: Bool
            let decimal: Bool
            let capitalization: Int
            let action: Int
        }

        let fields: [Field]
        let capture: [Int]
    }
}

struct NativelyAlertUpdate: Decodable {
    let title: String?
    let message: String?
    let preferred: Int?
    let enabled: [String: Bool]

    static func decode(_ encoded: String) -> Self? {
        guard let value = try? JSONDecoder().decode(Self.self, from: Data(encoded.utf8)),
              value.enabled.keys.allSatisfy({ (Int($0) ?? -1) >= 0 }),
              (value.preferred ?? -1) >= -1 else { return nil }
        return value
    }
}


import Foundation
import CoreGraphics

#if canImport(UIKit)
import UIKit
#else
// Non-UIKit stub types for compilation and unit testing on macOS.
public class UIColor: NSObject {
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}
}

public class UIView: NSObject {
    public var frame: CGRect = .zero
    public var isHidden = false
    public var alpha: CGFloat = 1
    public var backgroundColor: UIColor?
    public var isUserInteractionEnabled = true
    public weak var superview: UIView?
    public private(set) var subviews: [UIView] = []

    public func addSubview(_ view: UIView) {
        insertSubview(view, at: subviews.count)
    }

    public func insertSubview(_ view: UIView, at index: Int) {
        view.removeFromSuperview()
        view.superview = self
        subviews.insert(view, at: min(max(0, index), subviews.count))
    }

    public func removeFromSuperview() {
        superview?.subviews.removeAll { $0 === self }
        superview = nil
    }

    public func addGestureRecognizer(_ recognizer: UIGestureRecognizer) {
        recognizer.view = self
    }

    public func removeGestureRecognizer(_ recognizer: UIGestureRecognizer) {
        if recognizer.view === self {
            recognizer.view = nil
        }
    }
}

public class UILabel: UIView {
    public var text: String?
    public var textColor: UIColor?
    public var font: Any?
}

public class UIControl: UIView {}

public class UIButton: UIControl {
    public var title: String?

    public func setTitle(_ title: String?, for state: Int) {
        self.title = title
    }

    public func addTarget(_ target: Any?, action: Selector, for event: Int) {}
    public func removeTarget(_ target: Any?, action: Selector?, for event: Int) {}
}

public class UIGestureRecognizer: NSObject {
    public weak var view: UIView?
    public init(target: AnyObject?, action: Selector?) {}
}

public typealias UITapGestureRecognizer = UIGestureRecognizer
#endif

// MARK: - Event Dispatcher Typedef

/// C callback signature invoked by the host to dispatch native events back to Dart.
/// Uses fixed-width UInt64 payload length parameter.
public typealias NativelyEventDispatcher = @convention(c) (
    UInt64,
    UnsafePointer<CChar>?,
    UnsafePointer<UInt8>?,
    UInt64
) -> Void

// MARK: - Tap Gesture Recognizer

/// Custom gesture recognizer holding the originating logical node ID and event type.
public final class NativelyTapGestureRecognizer: UITapGestureRecognizer {
    public var nodeId: UInt64 = 0
    public var eventType = ""
}

// MARK: - Event Key

/// Compound key identifying an event registration by node ID and event name.
public struct EventKey: Hashable {
    public let nodeId: UInt64
    public let eventType: String

    public init(nodeId: UInt64, eventType: String) {
        self.nodeId = nodeId
        self.eventType = eventType
    }
}

// MARK: - Natively iOS Host

/// Primary iOS native host managing the platform view registry, two-phase mutation
/// commits, and native-to-Dart event dispatching.
///
/// Invariants:
/// - Main-thread execution: All UIKit modifications and event dispatches occur on the main thread.
/// - Two-phase atomic commit: Phase A pre-validates all preconditions (existence, relations, types, geometry).
///   If any check fails, zero changes are made to the live registry.
/// - Clean event teardown: Events must be unregistered before their owning node is deleted.
/// - Retained identity: Retained controls preserve their underlying UIKit object instance across updates.
public final class NativelyIosHost {
    public static let shared = NativelyIosHost()

    /// Active platform view registry mapping logical NativeNodeId to live UIView instances.
    public private(set) var registry: [UInt64: UIView] = [:]

    /// Externally owned platform container root view, held weakly.
    public weak var rootView: UIView? {
        didSet {
            if let id = mountedContentRoot, let view = registry[id], let rootView {
                rootView.addSubview(view)
            }
        }
    }

    /// Registered event dispatcher callback pointer into the Dart runtime.
    public var eventDispatcher: NativelyEventDispatcher?

    private let decoder = NativelyWireDecoder()
    private var childrenMap: [UInt64: [UInt64]] = [:]
    private var nodeParents: [UInt64: UInt64] = [:]
    private var recognizers: [EventKey: NativelyTapGestureRecognizer] = [:]
    private var registeredEvents = Set<EventKey>()
    private var mountedContentRoot: UInt64?

    private struct LabelStyle {
        var family: String?
        var size: Double = 14.0
        var weight: UInt16 = 400
        var style: UInt8 = 0
    }
    private var labelStyles: [UInt64: LabelStyle] = [:]

    public init() {}

    // MARK: - Content Root Mounting

    /// Explicitly attaches an existing logical node's view to the externally owned rootView.
    ///
    /// NativeNodeId(0) is an ordinary logical ID and never acts as an implicit root.
    public func mountContentRoot(_ nodeId: UInt64) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return .threadViolation
        }
        #endif

        guard let view = registry[nodeId] else {
            return .unknownNodeId
        }
        guard nodeParents[nodeId] == nil else {
            return .invalidParent
        }

        if let previous = mountedContentRoot, previous != nodeId {
            registry[previous]?.removeFromSuperview()
        }
        mountedContentRoot = nodeId

        if let rootView {
            view.removeFromSuperview()
            rootView.addSubview(view)
        }
        return .ok
    }

    // MARK: - Mutation Application (Two-Phase Commit)

    /// Atomically validates and applies a binary mutation buffer.
    public func applyMutations(buffer: UnsafeRawBufferPointer) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return .threadViolation
        }
        #endif

        let commands: [NativelyCommand]
        do {
            commands = try decoder.decode(buffer: buffer)
        } catch let error as NativelyWireError {
            return error
        } catch {
            return .truncatedBuffer
        }

        // Shadow state for Phase A validation.
        var nodes = Set(registry.keys)
        var types = registry.mapValues { view -> String in
            if view is UILabel { return "UILabel" }
            if view is UIButton { return "UIButton" }
            return "UIView"
        }
        var parents = nodeParents
        var children = childrenMap
        var shadowEvents = registeredEvents

        // ---------------------------------------------------------------------
        // Phase A: Validate complete semantic batch against shadow state.
        // ---------------------------------------------------------------------
        for command in commands {
            switch command {
            case .createNode(let id, let type):
                guard ["UIView", "UILabel", "UIButton"].contains(type) else {
                    return .unsupportedViewType
                }
                guard !nodes.contains(id) else {
                    return .duplicateNodeId
                }
                nodes.insert(id)
                types[id] = type
                children[id] = []

            case .deleteNode(let id):
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard parents[id] == nil else {
                    return .invalidParent
                }
                guard (children[id] ?? []).isEmpty else {
                    return .invalidParent
                }
                // Invariant: events must be unregistered before deleting node.
                guard !shadowEvents.contains(where: { $0.nodeId == id }) else {
                    return .activeEventRegistrations
                }
                nodes.remove(id)
                types.removeValue(forKey: id)
                children.removeValue(forKey: id)

            case .insertChild(let parentId, let childId, let index):
                guard parentId != childId else {
                    return .selfParenting
                }
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                // Canonical reparenting requires RemoveChild then InsertChild.
                guard parents[childId] == nil else {
                    return .invalidParent
                }
                var list = children[parentId] ?? []
                guard !list.contains(childId), index >= 0, index <= list.count else {
                    return .invalidChildIndex
                }
                list.insert(childId, at: index)
                children[parentId] = list
                parents[childId] = parentId

            case .removeChild(let parentId, let childId):
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                guard parents[childId] == parentId else {
                    return .invalidParent
                }
                guard var list = children[parentId], let index = list.firstIndex(of: childId) else {
                    return .invalidParent
                }
                list.remove(at: index)
                children[parentId] = list
                parents.removeValue(forKey: childId)

            case .moveChild(let parentId, let childId, let newIndex):
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                guard parents[childId] == parentId else {
                    return .invalidParent
                }
                guard var list = children[parentId], let old = list.firstIndex(of: childId) else {
                    return .invalidParent
                }
                list.remove(at: old)
                guard newIndex >= 0, newIndex <= list.count else {
                    return .invalidChildIndex
                }
                list.insert(childId, at: newIndex)
                children[parentId] = list

            case .setFrame(let id, _, _, let w, let h):
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard w >= 0, h >= 0 else {
                    return .invalidGeometry
                }

            case .setProperty(let id, let name, let value):
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard validatePropertyType(viewType: types[id], name: name, value: value) else {
                    return .invalidPropertyType
                }

            case .registerEvent(let id, let eventType):
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard eventType == "onTap" || (eventType == "onPressed" && types[id] == "UIButton") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard !shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.insert(key)

            case .unregisterEvent(let id, let eventType):
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard eventType == "onTap" || (eventType == "onPressed" && types[id] == "UIButton") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.remove(key)
            }
        }

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live UIKit views (transaction committed).
        // ---------------------------------------------------------------------
        for command in commands {
            switch command {
            case .createNode(let id, let type):
                let view: UIView
                switch type {
                case "UILabel":
                    let label = UILabel()
                    #if canImport(UIKit)
                    // Match Phase 6 intrinsic measurement semantics: unconstrained
                    // line count with word wrapping under finite width.
                    label.numberOfLines = 0
                    label.lineBreakMode = .byWordWrapping
                    #endif
                    view = label
                case "UIButton":
                    view = UIButton()
                default:
                    view = UIView()
                }
                registry[id] = view
                childrenMap[id] = []

            case .deleteNode(let id):
                registry[id]?.removeFromSuperview()
                registry.removeValue(forKey: id)
                childrenMap.removeValue(forKey: id)
                labelStyles.removeValue(forKey: id)
                if mountedContentRoot == id {
                    mountedContentRoot = nil
                }

            case .insertChild(let parentId, let childId, let index):
                let parent = registry[parentId]!
                let child = registry[childId]!
                parent.insertSubview(child, at: index)
                nodeParents[childId] = parentId
                var list = childrenMap[parentId] ?? []
                list.insert(childId, at: index)
                childrenMap[parentId] = list

            case .removeChild(let parentId, let childId):
                registry[childId]?.removeFromSuperview()
                nodeParents.removeValue(forKey: childId)
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                childrenMap[parentId] = list

            case .moveChild(let parentId, let childId, let newIndex):
                let parent = registry[parentId]!
                let child = registry[childId]!
                child.removeFromSuperview()
                parent.insertSubview(child, at: newIndex)
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                list.insert(childId, at: newIndex)
                childrenMap[parentId] = list

            case .setFrame(let id, let x, let y, let w, let h):
                registry[id]!.frame = CGRect(x: x, y: y, width: w, height: h)

            case .setProperty(let id, let name, let value):
                applyProperty(registry[id]!, nodeId: id, name: name, value: value)

            case .registerEvent(let id, let eventType):
                registerEvent(id, eventType)

            case .unregisterEvent(let id, let eventType):
                unregisterEvent(id, eventType)
            }
        }
        return .ok
    }

    // MARK: - Property Validation & Application

    private func validatePropertyType(viewType: String?, name: String, value: NativelyValue) -> Bool {
        switch name {
        case "backgroundColor":
            if case .colorValue = value { return true }
            if case .nullValue = value { return true }

        case "opacity":
            if case .doubleValue(let d) = value { return d >= 0 && d <= 1 }
            if case .nullValue = value { return true }

        case "hidden":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "text":
            if viewType == nil || viewType == "UILabel" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "title":
            if viewType == nil || viewType == "UIButton" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textColor":
            if viewType == nil || viewType == "UILabel" {
                if case .colorValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "fontSize":
            if viewType == nil || viewType == "UILabel" {
                if case .doubleValue(let d) = value { return d > 0 }
                if case .nullValue = value { return true }
            }

        case "fontWeight":
            if viewType == nil || viewType == "UILabel" {
                if case .intValue(let w) = value { return w >= 100 && w <= 900 }
                if case .nullValue = value { return true }
            }

        case "fontStyle":
            if viewType == nil || viewType == "UILabel" {
                if case .intValue(let s) = value { return s == 0 || s == 1 }
                if case .nullValue = value { return true }
            }

        case "fontFamily":
            if viewType == nil || viewType == "UILabel" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        default:
            break
        }
        return false
    }

    private func applyProperty(_ view: UIView, nodeId: UInt64, name: String, value: NativelyValue) {
        switch (name, value) {
        case ("backgroundColor", .colorValue(let argb)):
            let a = CGFloat((argb >> 24) & 0xff) / 255.0
            let r = CGFloat((argb >> 16) & 0xff) / 255.0
            let g = CGFloat((argb >> 8) & 0xff) / 255.0
            let b = CGFloat(argb & 0xff) / 255.0
            view.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: a)

        case ("backgroundColor", .nullValue):
            view.backgroundColor = nil

        case ("opacity", .doubleValue(let d)):
            view.alpha = CGFloat(d)

        case ("opacity", .nullValue):
            view.alpha = 1.0

        case ("hidden", .boolValue(let h)):
            view.isHidden = h

        case ("hidden", .nullValue):
            view.isHidden = false

        case ("text", .stringValue(let s)):
            (view as? UILabel)?.text = s

        case ("text", .nullValue):
            (view as? UILabel)?.text = nil

        case ("title", .stringValue(let s)):
            #if canImport(UIKit)
            (view as? UIButton)?.setTitle(s, for: .normal)
            #else
            (view as? UIButton)?.setTitle(s, for: 0)
            #endif

        case ("title", .nullValue):
            #if canImport(UIKit)
            (view as? UIButton)?.setTitle(nil, for: .normal)
            #else
            (view as? UIButton)?.setTitle(nil, for: 0)
            #endif

        case ("textColor", .colorValue(let argb)):
            (view as? UILabel)?.textColor = NativelyTextStyleResolver.resolveColor(argb)

        case ("textColor", .nullValue):
            (view as? UILabel)?.textColor = nil

        case ("fontSize", .doubleValue(let d)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.size = d
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontSize", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.size = 14.0
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontWeight", .intValue(let w)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.weight = UInt16(w)
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontWeight", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.weight = 400
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontStyle", .intValue(let s)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.style = UInt8(s)
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontStyle", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.style = 0
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontFamily", .stringValue(let family)):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.family = family
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        case ("fontFamily", .nullValue):
            var style = labelStyles[nodeId] ?? LabelStyle()
            style.family = nil
            labelStyles[nodeId] = style
            updateLabelFont(view, style: style)

        default:
            break
        }
    }

    private func updateLabelFont(_ view: UIView, style: LabelStyle) {
        guard let label = view as? UILabel else { return }
        #if canImport(UIKit)
        label.font = NativelyTextStyleResolver.resolveFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style
        )
        #else
        label.font = NativelyTextStyleResolver.resolveCTFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style
        )
        #endif
    }

    // MARK: - Event Registration & Teardown

    private func registerEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        guard registeredEvents.insert(key).inserted, let view = registry[id] else {
            return
        }

        #if canImport(UIKit)
        if let button = view as? UIButton {
            button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
            return
        }
        #endif

        let tap = NativelyTapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.nodeId = id
        tap.eventType = eventType
        view.addGestureRecognizer(tap)
        recognizers[key] = tap
    }

    private func unregisterEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        registeredEvents.remove(key)

        if let tap = recognizers.removeValue(forKey: key) {
            tap.view?.removeGestureRecognizer(tap)
        }

        #if canImport(UIKit)
        if let button = registry[id] as? UIButton,
           !registeredEvents.contains(where: { $0.nodeId == id }) {
            button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
        }
        #endif
    }

    @objc private func handleTap(_ recognizer: NativelyTapGestureRecognizer) {
        dispatch(nodeId: recognizer.nodeId, eventType: recognizer.eventType)
    }

    #if canImport(UIKit)
    @objc private func handleButtonTap(_ sender: UIButton) {
        guard let pair = registry.first(where: { $0.value === sender }) else {
            return
        }
        // Button tap dispatches logical onPressed
        dispatch(nodeId: pair.key, eventType: "onPressed")
        dispatch(nodeId: pair.key, eventType: "onTap")
    }
    #endif

    private func dispatch(nodeId: UInt64, eventType: String) {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard registeredEvents.contains(key), let eventDispatcher else {
            return
        }
        eventType.withCString { cString in
            eventDispatcher(nodeId, cString, nil, 0)
        }
    }

    /// Injects an event programmatically for testing.
    public func triggerEvent(nodeId: UInt64, eventType: String) -> Int32 {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard registry[nodeId] != nil, registeredEvents.contains(key), eventDispatcher != nil else {
            return -1
        }
        dispatch(nodeId: nodeId, eventType: eventType)
        return 0
    }

    /// Resets all host state (views, hierarchy, recognizers, dispatcher).
    public func reset() {
        // Snapshot keys before iterating to avoid mutating registeredEvents while iterating.
        for key in Array(registeredEvents) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for view in registry.values {
            view.removeFromSuperview()
        }
        registry.removeAll()
        childrenMap.removeAll()
        nodeParents.removeAll()
        labelStyles.removeAll()
        mountedContentRoot = nil
        eventDispatcher = nil
    }
}

// MARK: - C ABI Exports

@_cdecl("natively_ios_abi_version")
public func natively_ios_abi_version() -> UInt32 {
    1
}

@_cdecl("natively_ios_apply_mutations")
public func natively_ios_apply_mutations(_ buffer: UnsafePointer<UInt8>?, _ length: UInt64) -> Int32 {
    guard let buffer else {
        return NativelyWireError.nullBuffer.rawValue
    }
    guard length <= UInt64(Int.max) else {
        return NativelyWireError.invalidLength.rawValue
    }
    let raw = UnsafeRawBufferPointer(start: buffer, count: Int(length))
    return NativelyIosHost.shared.applyMutations(buffer: raw).rawValue
}

@_cdecl("natively_ios_register_event_dispatcher")
public func natively_ios_register_event_dispatcher(_ dispatcher: NativelyEventDispatcher?) {
    NativelyIosHost.shared.eventDispatcher = dispatcher
}

@_cdecl("natively_ios_set_root_view")
public func natively_ios_set_root_view(_ rootViewPtr: UnsafeMutableRawPointer?) {
    guard let rootViewPtr else {
        NativelyIosHost.shared.rootView = nil
        return
    }
    let view = Unmanaged<UIView>.fromOpaque(rootViewPtr).takeUnretainedValue()
    NativelyIosHost.shared.rootView = view
}

@_cdecl("natively_ios_mount_content_root")
public func natively_ios_mount_content_root(_ nodeId: UInt64) -> Int32 {
    NativelyIosHost.shared.mountContentRoot(nodeId).rawValue
}

@_cdecl("natively_ios_reset")
public func natively_ios_reset() {
    NativelyIosHost.shared.reset()
}

@_cdecl("natively_ios_get_view")
public func natively_ios_get_view(_ nodeId: UInt64) -> UnsafeMutableRawPointer? {
    guard let view = NativelyIosHost.shared.registry[nodeId] else {
        return nil
    }
    return Unmanaged.passUnretained(view).toOpaque()
}

@_cdecl("natively_ios_view_count")
public func natively_ios_view_count() -> UInt64 {
    UInt64(NativelyIosHost.shared.registry.count)
}

@_cdecl("natively_ios_trigger_event")
public func natively_ios_trigger_event(_ nodeId: UInt64, _ eventType: UnsafePointer<CChar>?) -> Int32 {
    guard let eventType else {
        return -1
    }
    return NativelyIosHost.shared.triggerEvent(nodeId: nodeId, eventType: String(cString: eventType))
}

/// Bootstrap capability shared with the Android host; no view mutation occurs.
@_cdecl("natively_ios_is_main_thread")
public func natively_ios_is_main_thread() -> Bool { Thread.isMainThread }

@_cdecl("natively_ios_is_host_ready")
public func natively_ios_is_host_ready() -> Int32 {
    guard Thread.isMainThread else { return 0 }
    return NativelyIosHost.shared.rootView == nil ? 0 : 1
}

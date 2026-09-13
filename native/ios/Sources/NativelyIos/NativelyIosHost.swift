import Foundation
import CoreGraphics

#if canImport(UIKit)
import UIKit
#else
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
    public func addSubview(_ view: UIView) { insertSubview(view, at: subviews.count) }
    public func insertSubview(_ view: UIView, at index: Int) {
        view.removeFromSuperview(); view.superview = self; subviews.insert(view, at: min(max(0,index), subviews.count))
    }
    public func removeFromSuperview() { superview?.subviews.removeAll { $0 === self }; superview = nil }
    public func addGestureRecognizer(_ recognizer: UIGestureRecognizer) { recognizer.view = self }
    public func removeGestureRecognizer(_ recognizer: UIGestureRecognizer) { if recognizer.view === self { recognizer.view = nil } }
}
public class UILabel: UIView { public var text: String? }
public class UIControl: UIView {}
public class UIButton: UIControl {
    public var title: String?
    public func setTitle(_ title: String?, for state: Int) { self.title = title }
    public func addTarget(_ target: Any?, action: Selector, for event: Int) {}
    public func removeTarget(_ target: Any?, action: Selector?, for event: Int) {}
}
public class UIGestureRecognizer: NSObject {
    public weak var view: UIView?
    public init(target: AnyObject?, action: Selector?) {}
}
public typealias UITapGestureRecognizer = UIGestureRecognizer
#endif

public typealias NativelyEventDispatcher = @convention(c) (UInt64, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Void

public final class NativelyTapGestureRecognizer: UITapGestureRecognizer {
    public var nodeId: UInt64 = 0
    public var eventType = ""
}

public struct EventKey: Hashable {
    public let nodeId: UInt64
    public let eventType: String
}

public final class NativelyIosHost {
    public static let shared = NativelyIosHost()
    public private(set) var registry: [UInt64: UIView] = [:]
    public weak var rootView: UIView? {
        didSet {
            if let id = mountedContentRoot, let view = registry[id], let rootView {
                rootView.addSubview(view)
            }
        }
    }
    public var eventDispatcher: NativelyEventDispatcher?

    private let decoder = NativelyWireDecoder()
    private var childrenMap: [UInt64: [UInt64]] = [:]
    private var nodeParents: [UInt64: UInt64] = [:]
    private var recognizers: [EventKey: NativelyTapGestureRecognizer] = [:]
    private var registeredEvents = Set<EventKey>()
    private var mountedContentRoot: UInt64?

    public init() {}

    public func mountContentRoot(_ nodeId: UInt64) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }
        #endif
        guard let view = registry[nodeId] else { return .unknownNodeId }
        guard nodeParents[nodeId] == nil else { return .invalidParent }
        if let previous = mountedContentRoot, previous != nodeId { registry[previous]?.removeFromSuperview() }
        mountedContentRoot = nodeId
        if let rootView {
            view.removeFromSuperview()
            rootView.addSubview(view)
        }
        return .ok
    }

    public func applyMutations(buffer: UnsafeRawBufferPointer) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }
        #endif
        let commands: [NativelyCommand]
        do { commands = try decoder.decode(buffer: buffer) }
        catch let error as NativelyWireError { return error }
        catch { return .truncatedBuffer }

        var nodes = Set(registry.keys)
        var types = registry.mapValues { view in view is UILabel ? "UILabel" : (view is UIButton ? "UIButton" : "UIView") }
        var parents = nodeParents
        var children = childrenMap

        // Phase A: validate complete semantic batch against shadow state.
        for command in commands {
            switch command {
            case .createNode(let id, let type):
                guard ["UIView", "UILabel", "UIButton"].contains(type) else { return .unsupportedViewType }
                guard !nodes.contains(id) else { return .duplicateNodeId }
                nodes.insert(id); types[id] = type; children[id] = []

            case .deleteNode(let id):
                guard nodes.contains(id) else { return .unknownNodeId }
                guard parents[id] == nil else { return .invalidParent }
                guard (children[id] ?? []).isEmpty else { return .invalidParent }
                nodes.remove(id); types.removeValue(forKey: id); children.removeValue(forKey: id)

            case .insertChild(let parentId, let childId, let index):
                guard parentId != childId else { return .selfParenting }
                guard nodes.contains(parentId), nodes.contains(childId) else { return .unknownNodeId }
                // Reparenting must use canonical RemoveChild then InsertChild.
                guard parents[childId] == nil else { return .invalidParent }
                var list = children[parentId] ?? []
                guard !list.contains(childId), index >= 0, index <= list.count else { return .invalidChildIndex }
                list.insert(childId, at: index); children[parentId] = list; parents[childId] = parentId

            case .removeChild(let parentId, let childId):
                guard nodes.contains(parentId), nodes.contains(childId) else { return .unknownNodeId }
                guard parents[childId] == parentId else { return .invalidParent }
                guard var list = children[parentId], let index = list.firstIndex(of: childId) else { return .invalidParent }
                list.remove(at: index); children[parentId] = list; parents.removeValue(forKey: childId)

            case .moveChild(let parentId, let childId, let newIndex):
                guard nodes.contains(parentId), nodes.contains(childId) else { return .unknownNodeId }
                guard parents[childId] == parentId else { return .invalidParent }
                guard var list = children[parentId], let old = list.firstIndex(of: childId) else { return .invalidParent }
                list.remove(at: old); guard newIndex >= 0, newIndex <= list.count else { return .invalidChildIndex }
                list.insert(childId, at: newIndex); children[parentId] = list

            case .setFrame(let id, _, _, let w, let h):
                guard nodes.contains(id) else { return .unknownNodeId }
                guard w >= 0, h >= 0 else { return .invalidGeometry }

            case .setProperty(let id, let name, let value):
                guard nodes.contains(id) else { return .unknownNodeId }
                guard validatePropertyType(viewType: types[id], name: name, value: value) else { return .invalidPropertyType }

            case .registerEvent(let id, let eventType), .unregisterEvent(let id, let eventType):
                guard nodes.contains(id) else { return .unknownNodeId }
                guard eventType == "onTap" || (eventType == "onPressed" && types[id] == "UIButton") else { return .invalidPropertyType }
            }
        }

        // Phase B: apply only after whole batch validated.
        for command in commands {
            switch command {
            case .createNode(let id, let type):
                switch type {
                case "UILabel": registry[id] = UILabel()
                case "UIButton": registry[id] = UIButton()
                default: registry[id] = UIView()
                }
                childrenMap[id] = []

            case .deleteNode(let id):
                removeEvents(for: id)
                registry[id]?.removeFromSuperview(); registry.removeValue(forKey: id); childrenMap.removeValue(forKey: id)
                if mountedContentRoot == id { mountedContentRoot = nil }

            case .insertChild(let parentId, let childId, let index):
                let parent = registry[parentId]!; let child = registry[childId]!
                parent.insertSubview(child, at: index); nodeParents[childId] = parentId
                var list = childrenMap[parentId] ?? []; list.insert(childId, at: index); childrenMap[parentId] = list

            case .removeChild(let parentId, let childId):
                registry[childId]?.removeFromSuperview(); nodeParents.removeValue(forKey: childId)
                var list = childrenMap[parentId] ?? []; list.removeAll { $0 == childId }; childrenMap[parentId] = list

            case .moveChild(let parentId, let childId, let newIndex):
                let parent = registry[parentId]!; let child = registry[childId]!
                child.removeFromSuperview(); parent.insertSubview(child, at: newIndex)
                var list = childrenMap[parentId] ?? []; list.removeAll { $0 == childId }; list.insert(childId, at: newIndex); childrenMap[parentId] = list

            case .setFrame(let id, let x, let y, let w, let h):
                registry[id]!.frame = CGRect(x: x, y: y, width: w, height: h)

            case .setProperty(let id, let name, let value): applyProperty(registry[id]!, name: name, value: value)
            case .registerEvent(let id, let eventType): registerEvent(id, eventType)
            case .unregisterEvent(let id, let eventType): unregisterEvent(id, eventType)
            }
        }
        return .ok
    }

    private func validatePropertyType(viewType: String?, name: String, value: NativelyValue) -> Bool {
        switch name {
        case "backgroundColor": if case .colorValue = value { return true }; if case .nullValue = value { return true }
        case "opacity": if case .doubleValue(let d) = value { return d >= 0 && d <= 1 }; if case .nullValue = value { return true }
        case "hidden": if case .boolValue = value { return true }; if case .nullValue = value { return true }
        case "text": if viewType == nil || viewType == "UILabel" { if case .stringValue = value { return true }; if case .nullValue = value { return true } }
        case "title": if viewType == nil || viewType == "UIButton" { if case .stringValue = value { return true }; if case .nullValue = value { return true } }
        default: break
        }
        return false
    }

    private func applyProperty(_ view: UIView, name: String, value: NativelyValue) {
        switch (name, value) {
        case ("backgroundColor", .colorValue(let argb)):
            view.backgroundColor = UIColor(red: CGFloat((argb >> 16) & 0xff)/255, green: CGFloat((argb >> 8) & 0xff)/255, blue: CGFloat(argb & 0xff)/255, alpha: CGFloat((argb >> 24) & 0xff)/255)
        case ("backgroundColor", .nullValue): view.backgroundColor = nil
        case ("opacity", .doubleValue(let d)): view.alpha = CGFloat(d)
        case ("opacity", .nullValue): view.alpha = 1
        case ("hidden", .boolValue(let h)): view.isHidden = h
        case ("hidden", .nullValue): view.isHidden = false
        case ("text", .stringValue(let s)): (view as? UILabel)?.text = s
        case ("text", .nullValue): (view as? UILabel)?.text = nil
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
        default: break
        }
    }

    private func registerEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        guard registeredEvents.insert(key).inserted, let view = registry[id] else { return }
        #if canImport(UIKit)
        if let button = view as? UIButton {
            button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
            return
        }
        #endif
        let tap = NativelyTapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.nodeId = id; tap.eventType = eventType; view.addGestureRecognizer(tap); recognizers[key] = tap
    }

    private func unregisterEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType); registeredEvents.remove(key)
        if let tap = recognizers.removeValue(forKey: key) { tap.view?.removeGestureRecognizer(tap) }
        #if canImport(UIKit)
        if let button = registry[id] as? UIButton, !registeredEvents.contains(where: { $0.nodeId == id }) { button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside) }
        #endif
    }

    private func removeEvents(for id: UInt64) {
        for key in registeredEvents where key.nodeId == id { unregisterEvent(key.nodeId, key.eventType) }
    }

    @objc private func handleTap(_ recognizer: NativelyTapGestureRecognizer) { dispatch(nodeId: recognizer.nodeId, eventType: recognizer.eventType) }
    #if canImport(UIKit)
    @objc private func handleButtonTap(_ sender: UIButton) {
        guard let pair = registry.first(where: { $0.value === sender }) else { return }
        dispatch(nodeId: pair.key, eventType: "onPressed")
        dispatch(nodeId: pair.key, eventType: "onTap")
    }
    #endif

    private func dispatch(nodeId: UInt64, eventType: String) {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard registeredEvents.contains(key), let eventDispatcher else { return }
        eventType.withCString { eventDispatcher(nodeId, $0, nil, 0) }
    }

    public func triggerEvent(nodeId: UInt64, eventType: String) -> Int32 {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard registry[nodeId] != nil, registeredEvents.contains(key), eventDispatcher != nil else { return -1 }
        dispatch(nodeId: nodeId, eventType: eventType); return 0
    }

    public func reset() {
        for key in Array(registeredEvents) { unregisterEvent(key.nodeId, key.eventType) }
        for view in registry.values { view.removeFromSuperview() }
        registry.removeAll(); childrenMap.removeAll(); nodeParents.removeAll(); mountedContentRoot = nil
        eventDispatcher = nil
    }
}

@_cdecl("natively_ios_abi_version") public func natively_ios_abi_version() -> UInt32 { NativelyWireDecoder.abiVersion }
@_cdecl("natively_ios_apply_mutations") public func natively_ios_apply_mutations(_ buffer: UnsafePointer<UInt8>?, _ length: Int) -> Int32 {
    guard let buffer else { return NativelyWireError.nullBuffer.rawValue }
    return NativelyIosHost.shared.applyMutations(buffer: UnsafeRawBufferPointer(start: buffer, count: length)).rawValue
}
@_cdecl("natively_ios_register_event_dispatcher") public func natively_ios_register_event_dispatcher(_ dispatcher: NativelyEventDispatcher?) { NativelyIosHost.shared.eventDispatcher = dispatcher }
@_cdecl("natively_ios_set_root_view") public func natively_ios_set_root_view(_ ptr: UnsafeMutableRawPointer?) {
    NativelyIosHost.shared.rootView = ptr.map { Unmanaged<UIView>.fromOpaque($0).takeUnretainedValue() }
}
@_cdecl("natively_ios_mount_content_root") public func natively_ios_mount_content_root(_ nodeId: UInt64) -> Int32 { NativelyIosHost.shared.mountContentRoot(nodeId).rawValue }
@_cdecl("natively_ios_reset") public func natively_ios_reset() { NativelyIosHost.shared.reset() }
@_cdecl("natively_ios_get_view") public func natively_ios_get_view(_ nodeId: UInt64) -> UnsafeMutableRawPointer? { NativelyIosHost.shared.registry[nodeId].map { Unmanaged.passUnretained($0).toOpaque() } }
@_cdecl("natively_ios_view_count") public func natively_ios_view_count() -> Int { NativelyIosHost.shared.registry.count }
@_cdecl("natively_ios_trigger_event") public func natively_ios_trigger_event(_ nodeId: UInt64, _ eventType: UnsafePointer<CChar>?) -> Int32 {
    guard let eventType else { return -1 }; return NativelyIosHost.shared.triggerEvent(nodeId: nodeId, eventType: String(cString: eventType))
}

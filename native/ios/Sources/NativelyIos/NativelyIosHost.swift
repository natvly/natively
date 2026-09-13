// Canonical iOS Native Host implementation.
//
// Conforms to docs/FFI_ABI.md, docs/NATIVE_HOSTS.md, and ARCHITECTURE.md.

import Foundation
import CoreGraphics

#if canImport(UIKit)
import UIKit
#else
public class UIView: NSObject {
    public var frame: CGRect = .zero
    public var isHidden: Bool = false
    public var alpha: CGFloat = 1.0
    public var backgroundColor: Any?
    public var isUserInteractionEnabled: Bool = true
    public weak var superview: UIView?
    public private(set) var subviews: [UIView] = []

    public func addSubview(_ view: UIView) {
        insertSubview(view, at: subviews.count)
    }

    public func insertSubview(_ view: UIView, at index: Int) {
        view.superview?.subviews.removeAll { $0 === view }
        view.superview = self
        let idx = min(max(0, index), subviews.count)
        subviews.insert(view, at: idx)
    }

    public func bringSubviewToFront(_ view: UIView) {
        guard let idx = subviews.firstIndex(where: { $0 === view }) else { return }
        subviews.remove(at: idx)
        subviews.append(view)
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

public class UIColor: NSObject {
    public let red: CGFloat
    public let green: CGFloat
    public let blue: CGFloat
    public let alpha: CGFloat
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public class UIGestureRecognizer: NSObject {
    public weak var view: UIView?
    public weak var target: AnyObject?
    public var action: Selector?
    public init(target: AnyObject?, action: Selector?) {
        self.target = target
        self.action = action
    }
}

public typealias UITapGestureRecognizer = UIGestureRecognizer
#endif

public final class NativelyTapGestureRecognizer: UITapGestureRecognizer {
    public var nodeId: UInt64 = 0
    public var eventType: String = ""
}

public struct EventKey: Hashable {
    public let nodeId: UInt64
    public let eventType: String

    public init(nodeId: UInt64, eventType: String) {
        self.nodeId = nodeId
        self.eventType = eventType
    }
}

public typealias NativelyEventDispatcher = @convention(c) (
    UInt64,
    UnsafePointer<CChar>?,
    UnsafePointer<UInt8>?,
    Int
) -> Void

public final class NativelyIosHost {
    public static let shared = NativelyIosHost()

    public private(set) var registry: [UInt64: UIView] = [:]
    public weak var rootView: UIView?
    public var eventDispatcher: NativelyEventDispatcher?

    private var recognizers: [EventKey: NativelyTapGestureRecognizer] = [:]
    private var childrenMap: [UInt64: [UInt64]] = [:]
    private var nodeParents: [UInt64: UInt64] = [:]

    private let decoder = NativelyWireDecoder()

    public init() {}

    public func applyMutations(buffer: UnsafeRawBufferPointer) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else {
            return .wrongThread
        }
        #endif

        let commands: [NativelyCommand]
        do {
            commands = try decoder.decode(buffer: buffer)
        } catch let error as NativelyWireError {
            return error
        } catch {
            return .truncatedRecord
        }

        // --- Phase A: Pre-validation ---
        var shadowNodes = Set(registry.keys)
        var shadowParents = nodeParents
        var shadowChildren = childrenMap

        for command in commands {
            switch command {
            case .createNode(let id, let viewType):
                guard viewType == "UIView" else {
                    return .unsupportedProperty
                }
                guard !shadowNodes.contains(id) else {
                    return .nodeAlreadyExists
                }
                shadowNodes.insert(id)
                shadowChildren[id] = []

            case .deleteNode(let id):
                guard shadowNodes.contains(id) else {
                    return .nodeNotFound
                }
                shadowNodes.remove(id)
                shadowParents.removeValue(forKey: id)
                shadowChildren.removeValue(forKey: id)

            case .insertChild(let parentId, let childId, let index):
                guard parentId != childId else {
                    return .selfParenting
                }
                if parentId != 0 {
                    guard shadowNodes.contains(parentId) else {
                        return .parentNotFound
                    }
                }
                guard shadowNodes.contains(childId) else {
                    return .nodeNotFound
                }
                var children = shadowChildren[parentId] ?? []
                if let existingIndex = children.firstIndex(of: childId) {
                    children.remove(at: existingIndex)
                }
                guard index >= 0, index <= children.count else {
                    return .invalidIndex
                }
                children.insert(childId, at: index)
                shadowChildren[parentId] = children
                shadowParents[childId] = parentId

            case .removeChild(let parentId, let childId):
                if parentId != 0 {
                    guard shadowNodes.contains(parentId) else {
                        return .parentNotFound
                    }
                }
                guard shadowNodes.contains(childId) else {
                    return .nodeNotFound
                }
                if var children = shadowChildren[parentId], let idx = children.firstIndex(of: childId) {
                    children.remove(at: idx)
                    shadowChildren[parentId] = children
                }
                shadowParents.removeValue(forKey: childId)

            case .moveChild(let parentId, let childId, let newIndex):
                if parentId != 0 {
                    guard shadowNodes.contains(parentId) else {
                        return .parentNotFound
                    }
                }
                guard shadowNodes.contains(childId) else {
                    return .nodeNotFound
                }
                var children = shadowChildren[parentId] ?? []
                guard let oldIndex = children.firstIndex(of: childId) else {
                    return .nodeNotFound
                }
                children.remove(at: oldIndex)
                guard newIndex >= 0, newIndex <= children.count else {
                    return .invalidIndex
                }
                children.insert(childId, at: newIndex)
                shadowChildren[parentId] = children

            case .setFrame(let id, _, _, _, _):
                guard shadowNodes.contains(id) else {
                    return .nodeNotFound
                }

            case .setProperty(let id, let name, let value):
                guard shadowNodes.contains(id) else {
                    return .nodeNotFound
                }
                switch name {
                case "backgroundColor":
                    switch value {
                    case .colorValue, .nullValue: break
                    default: return .invalidPropertyType
                    }
                case "opacity":
                    switch value {
                    case .doubleValue(let d):
                        guard d >= 0.0, d <= 1.0 else { return .invalidPropertyType }
                    case .nullValue: break
                    default: return .invalidPropertyType
                    }
                case "hidden":
                    switch value {
                    case .boolValue, .nullValue: break
                    default: return .invalidPropertyType
                    }
                default:
                    return .unsupportedProperty
                }

            case .registerEvent(let id, let eventType):
                guard shadowNodes.contains(id) else {
                    return .nodeNotFound
                }
                guard eventType == "onTap" else {
                    return .unsupportedProperty
                }

            case .unregisterEvent(let id, let eventType):
                guard shadowNodes.contains(id) else {
                    return .nodeNotFound
                }
                guard eventType == "onTap" else {
                    return .unsupportedProperty
                }
            }
        }

        // --- Phase B: Execution on UIKit ---
        for command in commands {
            switch command {
            case .createNode(let id, _):
                let view = UIView()
                registry[id] = view
                nodeParents[id] = nil
                childrenMap[id] = []

            case .deleteNode(let id):
                // Unregister any associated event recognizers
                for (key, tap) in recognizers where key.nodeId == id {
                    tap.view?.removeGestureRecognizer(tap)
                    recognizers.removeValue(forKey: key)
                }
                if let view = registry.removeValue(forKey: id) {
                    view.removeFromSuperview()
                }
                nodeParents.removeValue(forKey: id)
                childrenMap.removeValue(forKey: id)

            case .insertChild(let parentId, let childId, let index):
                guard let child = registry[childId] else { continue }
                let parent: UIView? = (parentId == 0) ? rootView : registry[parentId]
                if let parent = parent {
                    if child.superview != nil {
                        child.removeFromSuperview()
                    }
                    if index >= parent.subviews.count {
                        parent.addSubview(child)
                    } else {
                        parent.insertSubview(child, at: index)
                    }
                }
                nodeParents[childId] = parentId
                var cList = childrenMap[parentId] ?? []
                if let existing = cList.firstIndex(of: childId) {
                    cList.remove(at: existing)
                }
                if index <= cList.count {
                    cList.insert(childId, at: index)
                } else {
                    cList.append(childId)
                }
                childrenMap[parentId] = cList

            case .removeChild(let parentId, let childId):
                guard let child = registry[childId] else { continue }
                child.removeFromSuperview()
                nodeParents.removeValue(forKey: childId)
                if var cList = childrenMap[parentId], let idx = cList.firstIndex(of: childId) {
                    cList.remove(at: idx)
                    childrenMap[parentId] = cList
                }

            case .moveChild(let parentId, let childId, let newIndex):
                guard let child = registry[childId] else { continue }
                let parent: UIView? = (parentId == 0) ? rootView : registry[parentId]
                if let parent = parent {
                    if newIndex >= parent.subviews.count {
                        parent.bringSubviewToFront(child)
                    } else {
                        parent.insertSubview(child, at: newIndex)
                    }
                }
                if var cList = childrenMap[parentId], let oldIdx = cList.firstIndex(of: childId) {
                    cList.remove(at: oldIdx)
                    cList.insert(childId, at: min(newIndex, cList.count))
                    childrenMap[parentId] = cList
                }

            case .setFrame(let id, let x, let y, let width, let height):
                guard let view = registry[id] else { continue }
                view.frame = CGRect(x: x, y: y, width: width, height: height)

            case .setProperty(let id, let name, let value):
                guard let view = registry[id] else { continue }
                switch name {
                case "backgroundColor":
                    if case .colorValue(let argb) = value {
                        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
                        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
                        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
                        let b = CGFloat(argb & 0xFF) / 255.0
                        view.backgroundColor = UIColor(red: r, green: g, blue: b, alpha: a)
                    } else if case .nullValue = value {
                        view.backgroundColor = nil
                    }

                case "opacity":
                    if case .doubleValue(let d) = value {
                        view.alpha = CGFloat(d)
                    } else if case .nullValue = value {
                        view.alpha = 1.0
                    }

                case "hidden":
                    if case .boolValue(let h) = value {
                        view.isHidden = h
                    } else if case .nullValue = value {
                        view.isHidden = false
                    }

                default:
                    break
                }

            case .registerEvent(let id, let eventType):
                guard let view = registry[id] else { continue }
                view.isUserInteractionEnabled = true
                let key = EventKey(nodeId: id, eventType: eventType)
                if recognizers[key] == nil {
                    let tap = NativelyTapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
                    tap.nodeId = id
                    tap.eventType = eventType
                    view.addGestureRecognizer(tap)
                    recognizers[key] = tap
                }

            case .unregisterEvent(let id, let eventType):
                let key = EventKey(nodeId: id, eventType: eventType)
                if let tap = recognizers.removeValue(forKey: key) {
                    tap.view?.removeGestureRecognizer(tap)
                }
            }
        }

        return .ok
    }

    @objc func handleTap(_ recognizer: NativelyTapGestureRecognizer) {
        guard let dispatcher = self.eventDispatcher else { return }
        let nodeId = recognizer.nodeId
        recognizer.eventType.withCString { cStr in
            dispatcher(nodeId, cStr, nil, 0)
        }
    }

    public func triggerEvent(nodeId: UInt64, eventType: String) -> Int32 {
        guard let dispatcher = self.eventDispatcher else { return -1 }
        guard registry[nodeId] != nil else { return -1 }
        eventType.withCString { cStr in
            dispatcher(nodeId, cStr, nil, 0)
        }
        return 0
    }

    public func reset() {
        for (_, tap) in recognizers {
            tap.view?.removeGestureRecognizer(tap)
        }
        recognizers.removeAll()
        for (_, view) in registry {
            view.removeFromSuperview()
        }
        registry.removeAll()
        childrenMap.removeAll()
        nodeParents.removeAll()
    }
}

// MARK: - C ABI Exports

@_cdecl("natively_ios_abi_version")
public func natively_ios_abi_version() -> UInt32 {
    return NativelyWireDecoder.abiVersion
}

@_cdecl("natively_ios_apply_mutations")
public func natively_ios_apply_mutations(_ buffer: UnsafePointer<UInt8>?, _ length: Int) -> Int32 {
    guard let buffer = buffer else {
        return NativelyWireError.nullBuffer.rawValue
    }
    let rawBuffer = UnsafeRawBufferPointer(start: buffer, count: length)
    return NativelyIosHost.shared.applyMutations(buffer: rawBuffer).rawValue
}

@_cdecl("natively_ios_register_event_dispatcher")
public func natively_ios_register_event_dispatcher(_ dispatcher: (@convention(c) (UInt64, UnsafePointer<CChar>?, UnsafePointer<UInt8>?, Int) -> Void)?) {
    NativelyIosHost.shared.eventDispatcher = dispatcher
}

@_cdecl("natively_ios_set_root_view")
public func natively_ios_set_root_view(_ rootViewPtr: UnsafeMutableRawPointer?) {
    if let ptr = rootViewPtr {
        let view = Unmanaged<UIView>.fromOpaque(ptr).takeUnretainedValue()
        NativelyIosHost.shared.rootView = view
    } else {
        NativelyIosHost.shared.rootView = nil
    }
}

@_cdecl("natively_ios_reset")
public func natively_ios_reset() {
    NativelyIosHost.shared.reset()
}

@_cdecl("natively_ios_get_view")
public func natively_ios_get_view(_ nodeId: UInt64) -> UnsafeMutableRawPointer? {
    guard let view = NativelyIosHost.shared.registry[nodeId] else { return nil }
    return Unmanaged.passUnretained(view).toOpaque()
}

@_cdecl("natively_ios_view_count")
public func natively_ios_view_count() -> Int {
    return NativelyIosHost.shared.registry.count
}

@_cdecl("natively_ios_trigger_event")
public func natively_ios_trigger_event(_ nodeId: UInt64, _ eventType: UnsafePointer<CChar>?) -> Int32 {
    guard let eventType = eventType else { return -1 }
    return NativelyIosHost.shared.triggerEvent(nodeId: nodeId, eventType: String(cString: eventType))
}

import Foundation
#if canImport(UIKit)
import UIKit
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

#if canImport(UIKit)
extension NativelyTapGestureRecognizer: UIGestureRecognizerDelegate {
    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        // Selectable UITextView owns its native tap/long-press selection
        // recognizers. An admitted onTap callback observes the tap without
        // becoming a competing selection gesture.
        return view is UITextView
    }
}
#endif

// MARK: - Environment Snapshot

public struct NativelyEnvironmentSnapshot: Equatable {
    public var logicalWidth: Double
    public var logicalHeight: Double
    public var devicePixelRatio: Double
    public var paddingLeft: Double
    public var paddingTop: Double
    public var paddingRight: Double
    public var paddingBottom: Double
    public var viewPaddingLeft: Double
    public var viewPaddingTop: Double
    public var viewPaddingRight: Double
    public var viewPaddingBottom: Double
    public var viewInsetsLeft: Double
    public var viewInsetsTop: Double
    public var viewInsetsRight: Double
    public var viewInsetsBottom: Double
    public var systemGestureInsetsLeft: Double
    public var systemGestureInsetsTop: Double
    public var systemGestureInsetsRight: Double
    public var systemGestureInsetsBottom: Double
    public var textScaleFactor: Double
    public var orientation: UInt32 // 0 = portrait, 1 = landscape
    public var textDirection: UInt32 // 0 = rtl, 1 = ltr
    public var platformBrightness: UInt32
    public var highContrast: Bool
    public var disableAnimations: Bool
    public var appearanceAvailability: UInt32

    public init(
        logicalWidth: Double = 0,
        logicalHeight: Double = 0,
        devicePixelRatio: Double = 1,
        paddingLeft: Double = 0,
        paddingTop: Double = 0,
        paddingRight: Double = 0,
        paddingBottom: Double = 0,
        viewPaddingLeft: Double = 0,
        viewPaddingTop: Double = 0,
        viewPaddingRight: Double = 0,
        viewPaddingBottom: Double = 0,
        viewInsetsLeft: Double = 0,
        viewInsetsTop: Double = 0,
        viewInsetsRight: Double = 0,
        viewInsetsBottom: Double = 0,
        systemGestureInsetsLeft: Double = 0,
        systemGestureInsetsTop: Double = 0,
        systemGestureInsetsRight: Double = 0,
        systemGestureInsetsBottom: Double = 0,
        textScaleFactor: Double = 1,
        orientation: UInt32 = 0,
        textDirection: UInt32 = 1,
        platformBrightness: UInt32 = 0,
        highContrast: Bool = false,
        disableAnimations: Bool = false,
        appearanceAvailability: UInt32 = 0
    ) {
        self.logicalWidth = logicalWidth
        self.logicalHeight = logicalHeight
        self.devicePixelRatio = devicePixelRatio
        self.paddingLeft = paddingLeft
        self.paddingTop = paddingTop
        self.paddingRight = paddingRight
        self.paddingBottom = paddingBottom
        self.viewPaddingLeft = viewPaddingLeft
        self.viewPaddingTop = viewPaddingTop
        self.viewPaddingRight = viewPaddingRight
        self.viewPaddingBottom = viewPaddingBottom
        self.viewInsetsLeft = viewInsetsLeft
        self.viewInsetsTop = viewInsetsTop
        self.viewInsetsRight = viewInsetsRight
        self.viewInsetsBottom = viewInsetsBottom
        self.systemGestureInsetsLeft = systemGestureInsetsLeft
        self.systemGestureInsetsTop = systemGestureInsetsTop
        self.systemGestureInsetsRight = systemGestureInsetsRight
        self.systemGestureInsetsBottom = systemGestureInsetsBottom
        self.textScaleFactor = textScaleFactor
        self.orientation = orientation
        self.textDirection = textDirection
        self.platformBrightness = platformBrightness
        self.highContrast = highContrast
        self.disableAnimations = disableAnimations
        self.appearanceAvailability = appearanceAvailability
    }

    /// Root observations use v3. Embedded route records continue to call encode().
    public func encodeRoot() -> [UInt8] {
        var data = encode() + [UInt8](repeating: 0, count: 16)
        data.withUnsafeMutableBytes { raw in
            raw.storeBytes(of: UInt32(3).littleEndian, toByteOffset: 4, as: UInt32.self)
            raw.storeBytes(of: platformBrightness.littleEndian, toByteOffset: 176, as: UInt32.self)
            let preferences: UInt32 = (highContrast ? 1 : 0) | (disableAnimations ? 2 : 0)
            raw.storeBytes(of: preferences.littleEndian, toByteOffset: 180, as: UInt32.self)
            raw.storeBytes(of: appearanceAvailability.littleEndian, toByteOffset: 184, as: UInt32.self)
        }
        return data
    }

    public func encode() -> [UInt8] {
        var data = [UInt8](repeating: 0, count: 176)
        data.withUnsafeMutableBytes { raw in
            raw.storeBytes(of: UInt32(0x4554414E).littleEndian, toByteOffset: 0, as: UInt32.self)
            raw.storeBytes(of: UInt32(2).littleEndian, toByteOffset: 4, as: UInt32.self)
            raw.storeBytes(of: logicalWidth.bitPattern.littleEndian, toByteOffset: 8, as: UInt64.self)
            raw.storeBytes(of: logicalHeight.bitPattern.littleEndian, toByteOffset: 16, as: UInt64.self)
            raw.storeBytes(of: devicePixelRatio.bitPattern.littleEndian, toByteOffset: 24, as: UInt64.self)
            raw.storeBytes(of: paddingLeft.bitPattern.littleEndian, toByteOffset: 32, as: UInt64.self)
            raw.storeBytes(of: paddingTop.bitPattern.littleEndian, toByteOffset: 40, as: UInt64.self)
            raw.storeBytes(of: paddingRight.bitPattern.littleEndian, toByteOffset: 48, as: UInt64.self)
            raw.storeBytes(of: paddingBottom.bitPattern.littleEndian, toByteOffset: 56, as: UInt64.self)
            raw.storeBytes(of: viewPaddingLeft.bitPattern.littleEndian, toByteOffset: 64, as: UInt64.self)
            raw.storeBytes(of: viewPaddingTop.bitPattern.littleEndian, toByteOffset: 72, as: UInt64.self)
            raw.storeBytes(of: viewPaddingRight.bitPattern.littleEndian, toByteOffset: 80, as: UInt64.self)
            raw.storeBytes(of: viewPaddingBottom.bitPattern.littleEndian, toByteOffset: 88, as: UInt64.self)
            raw.storeBytes(of: viewInsetsLeft.bitPattern.littleEndian, toByteOffset: 96, as: UInt64.self)
            raw.storeBytes(of: viewInsetsTop.bitPattern.littleEndian, toByteOffset: 104, as: UInt64.self)
            raw.storeBytes(of: viewInsetsRight.bitPattern.littleEndian, toByteOffset: 112, as: UInt64.self)
            raw.storeBytes(of: viewInsetsBottom.bitPattern.littleEndian, toByteOffset: 120, as: UInt64.self)
            raw.storeBytes(of: orientation.littleEndian, toByteOffset: 128, as: UInt32.self)
            raw.storeBytes(of: textDirection.littleEndian, toByteOffset: 132, as: UInt32.self)
            raw.storeBytes(of: systemGestureInsetsLeft.bitPattern.littleEndian, toByteOffset: 136, as: UInt64.self)
            raw.storeBytes(of: systemGestureInsetsTop.bitPattern.littleEndian, toByteOffset: 144, as: UInt64.self)
            raw.storeBytes(of: systemGestureInsetsRight.bitPattern.littleEndian, toByteOffset: 152, as: UInt64.self)
            raw.storeBytes(of: systemGestureInsetsBottom.bitPattern.littleEndian, toByteOffset: 160, as: UInt64.self)
            raw.storeBytes(of: textScaleFactor.bitPattern.littleEndian, toByteOffset: 168, as: UInt64.self)
        }
        return data
    }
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

// MARK: - Observed Keyboard Geometry

#if canImport(UIKit)
import UIKit

/// Observes native keyboard layout only; it owns no Dart descendant geometry.
final class NativelyKeyboardObservation: UIView {
    var changed: ((CGRect?) -> Void)?
    private var guideHost: UIView?
    private var initialGuideConstraint: NSLayoutConstraint?

    init(in root: UIView, changed: @escaping (CGRect?) -> Void) {
        super.init(frame: .zero)
        self.changed = changed
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(self)

        // A hidden guide can keep the prior orientation's safe-area height.
        // Configure the viewport-sized observation guide itself so the app's
        // root guide keeps its own safe-area policy.
        let guide: UIKeyboardLayoutGuide
        if #available(iOS 17.0, *) {
            let host = UIView()
            host.translatesAutoresizingMaskIntoConstraints = false
            host.isUserInteractionEnabled = false
            host.accessibilityElementsHidden = true
            root.addSubview(host)
            NSLayoutConstraint.activate([
                host.leadingAnchor.constraint(equalTo: root.leadingAnchor),
                host.trailingAnchor.constraint(equalTo: root.trailingAnchor),
                host.topAnchor.constraint(equalTo: root.topAnchor),
                host.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            ])
            guideHost = host
            guide = host.keyboardLayoutGuide
            guide.usesBottomSafeArea = false
        } else {
            guide = root.keyboardLayoutGuide
        }
        let top = topAnchor.constraint(equalTo: guide.topAnchor)
        if guideHost != nil { initialGuideConstraint = top }
        NSLayoutConstraint.activate([
            // The guide's default docked-keyboard policy supplies the vertical
            // occlusion. UIKit can translate the guide horizontally during a
            // page transition, even though the keyboard docks to this window.
            leadingAnchor.constraint(equalTo: root.leadingAnchor),
            trailingAnchor.constraint(equalTo: root.trailingAnchor),
            top,
            bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func observeKeyboardPresentation() {
        guard let root = superview, let initialGuideConstraint else { return }
        initialGuideConstraint.isActive = false
        topAnchor.constraint(equalTo: root.keyboardLayoutGuide.topAnchor).isActive = true
        self.initialGuideConstraint = nil
    }

    func stopObserving() {
        changed = nil
        removeFromSuperview()
        guideHost?.removeFromSuperview()
        guideHost = nil
    }

    func dockedGuideFrame(in window: UIWindow) -> CGRect? {
        guard let owner = guideHost ?? superview, owner.window === window else { return nil }

        return window.convert(owner.keyboardLayoutGuide.layoutFrame, from: owner)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard superview?.window != nil else { return }
        changed?(visibleKeyboardFrame)
    }

    /// The keyboard's current screen frame from UIKit's live keyboard layout
    /// guide, or nil when no keyboard occludes the root.
    var visibleKeyboardFrame: CGRect? {
        guard let root = superview, root.window != nil else { return nil }

        // A hidden guide occupies the bottom safe area. It is not IME occlusion.
        // The root guide delivers this layout inside UIKit’s keyboard animation.
        // The auxiliary guide only distinguishes an empty keyboard from stale
        // safe-area geometry after rotation.
        if #available(iOS 17.0, *), let guideHost,
           guideHost.keyboardLayoutGuide.layoutFrame.height == 0 { return nil }
        let frame = root.convert(bounds, from: self)
        let hiddenTop = root.bounds.maxY - root.safeAreaInsets.bottom
        let visible = frame.minY < hiddenTop - 0.5
        return visible ? root.convert(frame, to: nil) : nil
    }
}
#endif

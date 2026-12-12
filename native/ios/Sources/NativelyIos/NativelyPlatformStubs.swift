import Foundation
import CoreGraphics
#if canImport(CoreText)
import CoreText
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

#if !canImport(UIKit)
// Non-UIKit stub types for compilation and unit testing on macOS.
final class NativelyRuntimeFrameScheduler {
    private var generation: UInt64 = 0
    private var scheduled = false

    func request(_ callback: @escaping (TimeInterval) -> Void) {
        guard !scheduled else { return }
        scheduled = true
        generation &+= 1
        let expected = generation
        DispatchQueue.main.async { [weak self] in
            guard let self, self.scheduled, self.generation == expected else { return }
            self.scheduled = false
            callback(ProcessInfo.processInfo.systemUptime)
        }
    }

    func cancel() {
        generation &+= 1
        scheduled = false
    }
}

public class UIColor: NSObject {
    public let red: CGFloat
    public let green: CGFloat
    public let blue: CGFloat
    public let alpha: CGFloat
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
    }
    public var cgColor: CGColor? {
        #if canImport(CoreGraphics)
        return CGColor(red: red, green: green, blue: blue, alpha: alpha)
        #else
        return nil
        #endif
    }
}

public struct CAGradientLayerType: RawRepresentable, Equatable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let axial = CAGradientLayerType(rawValue: "axial")
    public static let radial = CAGradientLayerType(rawValue: "radial")
    public static let conic = CAGradientLayerType(rawValue: "conic")
}

public struct CALayerContentsGravity: RawRepresentable, Equatable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public static let resize = CALayerContentsGravity(rawValue: "resize")
    public static let resizeAspect = CALayerContentsGravity(rawValue: "resizeAspect")
    public static let resizeAspectFill = CALayerContentsGravity(rawValue: "resizeAspectFill")
}

public class CALayer: NSObject {
    public var borderWidth: CGFloat = 0
    public var borderColor: CGColor?
    public var cornerRadius: CGFloat = 0
    public var shadowColor: CGColor?
    public var shadowOffset: CGSize = .zero
    public var shadowRadius: CGFloat = 0
    public var shadowOpacity: Float = 0
    public var masksToBounds: Bool = false
    public var contents: Any?
    public var contentsGravity: CALayerContentsGravity = .resize
    public var backgroundColor: CGColor?
    public var sublayers: [CALayer]?
    public weak var superlayer: CALayer?
    public var zPosition: CGFloat = 0
    public var opacity: Float = 1.0
    public var frame: CGRect = .zero
    public var bounds: CGRect = .zero
    public var mask: CALayer?
    public var shadowPath: CGPath?
    public var transform: CATransform3D = CATransform3DIdentity
    public var compositingFilter: Any?

    public func addSublayer(_ layer: CALayer) {
        layer.removeFromSuperlayer()
        layer.superlayer = self
        if var list = sublayers {
            list.append(layer)
            sublayers = list
        } else {
            sublayers = [layer]
        }
    }
    public func insertSublayer(_ layer: CALayer, at index: UInt32) {
        layer.removeFromSuperlayer()
        layer.superlayer = self
        if var list = sublayers {
            let idx = min(Int(index), list.count)
            list.insert(layer, at: idx)
            sublayers = list
        } else {
            sublayers = [layer]
        }
    }
    public func removeFromSuperlayer() {
        if var list = superlayer?.sublayers {
            list.removeAll { $0 === self }
            superlayer?.sublayers = list
        }
        superlayer = nil
    }
}

public class CAGradientLayer: CALayer {
    public var colors: [Any]?
    public var locations: [NSNumber]?
    public var startPoint: CGPoint = .zero
    public var endPoint: CGPoint = .zero
    public var type: CAGradientLayerType = .axial
}

public struct CAShapeLayerFillRule: RawRepresentable, Equatable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }

    public static let nonZero = CAShapeLayerFillRule(rawValue: "non-zero")
    public static let evenOdd = CAShapeLayerFillRule(rawValue: "even-odd")
}

public class CAShapeLayer: CALayer {
    public var path: CGPath?
    public var strokeColor: CGColor?
    public var fillColor: CGColor?
    public var lineWidth: CGFloat = 0
    public var fillRule: CAShapeLayerFillRule = .nonZero
}

public class UIBezierPath: NSObject {
    public var cgPath: CGPath
    public init(rect: CGRect = .zero) {
        self.cgPath = CGPath(rect: rect, transform: nil)
    }
    public init(ovalIn: CGRect) {
        self.cgPath = CGPath(ellipseIn: ovalIn, transform: nil)
    }
    public init(roundedRect: CGRect, cornerRadius: CGFloat) {
        self.cgPath = CGPath(roundedRect: roundedRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    }
    public func move(to: CGPoint) {}
    public func addLine(to: CGPoint) {}
    public func addQuadCurve(to: CGPoint, controlPoint: CGPoint) {}
    public func close() {}
}

public class UIImage: NSObject {
    public var cgImage: CGImage?
    public init?(data: Data) {}
    public init?(contentsOfFile: String) {}
    public init?(named: String) {}
    public init?(named: String, in bundle: Bundle?, compatibleWith: Any?) {}
}

public class UIView: NSObject {
    public var frame: CGRect = .zero {
        didSet { bounds = CGRect(origin: .zero, size: frame.size) }
    }
    public var bounds: CGRect = .zero
    public var isHidden = false
    public var alpha: CGFloat = 1
    public var backgroundColor: UIColor?
    public var isUserInteractionEnabled = true
    public var clipsToBounds: Bool = false
    public var accessibilityLabel: String?
    public var accessibilityElementsHidden = false
    public var layer: CALayer = CALayer()
    public weak var superview: UIView?
    public private(set) var subviews: [UIView] = []
    public var safeAreaInsets: UIEdgeInsets = .zero
    public var effectiveUserInterfaceLayoutDirection: UIUserInterfaceLayoutDirection = .leftToRight
    public var window: UIWindow?
    public var tintColor: UIColor?
    public var isFirstResponder: Bool = false

    public func becomeFirstResponder() -> Bool {
        isFirstResponder = true
        return true
    }

    public func resignFirstResponder() -> Bool {
        isFirstResponder = false
        return true
    }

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

public struct UIEdgeInsets: Equatable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat
    public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
        self.top = top; self.left = left; self.bottom = bottom; self.right = right
    }
    public static let zero = UIEdgeInsets()
}

public enum UIUserInterfaceLayoutDirection: Int {
    case leftToRight = 0
    case rightToLeft = 1
}

public class UIScreen: NSObject {
    public static let main = UIScreen()
    public var scale: CGFloat = 2.0
}

public class UIWindow: UIView {
    public var screen: UIScreen = UIScreen.main
}

public class UILabel: UIView {
    public var text: String?
    public var textColor: UIColor?
    public var font: Any?
    public var textAlignment: Int = 0
    public var textDirection: Int = 1
    public var attributedText: NSAttributedString?
}

public class NativelyLabel: UILabel {}

public class UITextView: UIView {
    public var text: String?
    public var placeholder: String?
    public var textColor: UIColor?
    public var font: Any?
    public var isEditable: Bool = false
    public var isSelectable: Bool = true
    public var isScrollEnabled: Bool = false
    public var textAlignment: Int = 0
    public var textDirection: Int = 1
    public var attributedText: NSAttributedString?
    public weak var delegate: AnyObject?
    public var keyboardType: Int = 0
    public var returnKeyType: Int = 0
    public var autocapitalizationType: Int = 0
    public var autocorrectionType: Int = 0
    public var textContentType: String?
}

public class UIControl: UIView {}

public class UIButton: UIControl {
    public var isEnabled: Bool = true
    public var title: String?

    public func setTitle(_ title: String?, for state: Int) {
        self.title = title
    }

    public func addTarget(_ target: Any?, action: Selector, for event: Int) {}
    public func removeTarget(_ target: Any?, action: Selector?, for event: Int) {}
}

public class UITextField: UIControl {
    public var text: String?
    public var placeholder: String?
    public var textColor: UIColor?
    public var font: Any?
    public var textAlignment: Int = 0
    public var textDirection: Int = 1
    public var isSecureTextEntry: Bool = false
    public var isEnabled: Bool = true
    public var keyboardType: Int = 0
    public var returnKeyType: Int = 0
    public var autocapitalizationType: Int = 0
    public var autocorrectionType: Int = 0
    public var textContentType: String?
    public weak var delegate: AnyObject?
}

public class NativelyTextField: UITextField {
    public var nodeId: UInt64?
    public weak var host: NativelyIosHost?
    public var isProgrammaticUpdate: Bool = false
    public var desiredSelectionBase: Int = -1
    public var desiredSelectionExtent: Int = -1
    public var desiredComposingStart: Int = -1
    public var desiredComposingEnd: Int = -1
    public var isReadOnly = false
    public var selectAllOnFocus = false
    public var usesNumberKeyboard = false
    public var numberSigned = false
    public var numberDecimal = false
    public var nativelyPlaceholder: String?
    public var nativelyPlaceholderColor: UInt32?
    public var nativelyPlaceholderFontSize: Double?
    public var nativelyPlaceholderFontWeight: UInt16?
    public var nativelyPlaceholderFontStyle: UInt8?
    public var nativelyPlaceholderFontFamily: String?
    public var nativelyContentInsets: NativelyInsets?
    public var nativelyAutofillGroupId: String?
    public var nativelyAutofillHints: [String] = []

    public func refreshAttributedPlaceholder() {
        placeholder = nativelyPlaceholder
    }

    public func setupEditingHooks() {}

    public func applyDesiredSelection() {}
    public func applyDesiredEditingState() {}
    func cancelSystemTextInteractionRestoration() {}

    public func simulateUserEdit(text: String, selectionBase: Int32 = -1, selectionExtent: Int32 = -1, composingStart: Int32 = -1, composingEnd: Int32 = -1) {
        self.text = text
        guard !isProgrammaticUpdate, let nodeId = nodeId, let host = host else { return }
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: text,
            selectionBase: selectionBase,
            selectionExtent: selectionExtent,
            composingStart: composingStart,
            composingEnd: composingEnd
        )
    }

    public func simulateSubmit() {
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchTextSubmit(nodeId: nodeId, text: text ?? "")
    }

    public func simulateFocusChange(hasFocus: Bool) {
        guard let nodeId = nodeId, let host = host else { return }
        if hasFocus {
            _ = becomeFirstResponder()
        } else {
            _ = resignFirstResponder()
        }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: hasFocus)
    }
}

public class NativelyTextView: UITextView {
    public var nativelyPlaceholder: String?
    public var nativelyPlaceholderStyle: [String: NativelyValue] = [:]
    public func refreshPlaceholder() {}
    public var nodeId: UInt64?
    public weak var host: NativelyIosHost?
    public var isProgrammaticUpdate: Bool = false
    public var desiredSelectionBase: Int = -1
    public var desiredSelectionExtent: Int = -1
    public var desiredComposingStart: Int = -1
    public var desiredComposingEnd: Int = -1
    public var isReadOnly = false
    public var submitOnReturn = false
    public var selectAllOnFocus = false
    public var usesNumberKeyboard = false
    public var numberSigned = false
    public var numberDecimal = false
    public var nativelyContentInsets: NativelyInsets?
    public var nativelyAutofillGroupId: String?
    public var nativelyAutofillHints: [String] = []

    public func setupEditingHooks() {}

    public func applyDesiredSelection() {}
    public func applyDesiredEditingState() {}
    func cancelSystemTextInteractionRestoration() {}

    public func simulateUserEdit(text: String, selectionBase: Int32 = -1, selectionExtent: Int32 = -1, composingStart: Int32 = -1, composingEnd: Int32 = -1) {
        self.text = text
        guard !isProgrammaticUpdate, let nodeId = nodeId, let host = host else { return }
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: text,
            selectionBase: selectionBase,
            selectionExtent: selectionExtent,
            composingStart: composingStart,
            composingEnd: composingEnd
        )
    }

    public func simulateSubmit() {
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchTextSubmit(nodeId: nodeId, text: text ?? "")
    }

    public func simulateFocusChange(hasFocus: Bool) {
        guard let nodeId = nodeId, let host = host else { return }
        if hasFocus {
            _ = becomeFirstResponder()
        } else {
            _ = resignFirstResponder()
        }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: hasFocus)
    }
}

public class UIGestureRecognizer: NSObject {
    public weak var view: UIView?
    public var cancelsTouchesInView: Bool = true
    public init(target: AnyObject?, action: Selector?) {}
}

public typealias UITapGestureRecognizer = UIGestureRecognizer

public protocol UIScrollViewDelegate: AnyObject {
    func scrollViewDidScroll(_ scrollView: UIScrollView)
}

public class UIScrollView: UIView {
    public weak var delegate: UIScrollViewDelegate?
    public var contentOffset: CGPoint = .zero
    public var contentSize: CGSize = .zero
    public var isScrollEnabled: Bool = true
    public var isDragging: Bool = false
    public var isTracking: Bool = false
    public var isDecelerating: Bool = false
    public var alwaysBounceVertical: Bool = false
    public var alwaysBounceHorizontal: Bool = false
    public var keyboardDismissMode: Int = 0
    public func setContentOffset(_ offset: CGPoint, animated: Bool) {
        contentOffset = offset
        delegate?.scrollViewDidScroll(self)
    }
}

public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {
    public let contentContainer = UIView()
    public var onScroll: ((Double) -> Void)?
    public var onScrollAnimationEnd: ((Double) -> Void)?
    public var scrollDirection: Int = 0 { // 0 = vertical, 1 = horizontal
        didSet {
            updateBounceAxes()
            applyEffectiveContentSize()
        }
    }
    public var scrollbarVisible: Bool = false
    var isRouteContentScrollView = false
    public var isReverse: Bool = false
    public var keepsEndVisible: Bool = false
    public var textDirection: Int = 1 // 1 = LTR, 0 = RTL
    public var preparedScrollMin: Double = 0.0
    public var preparedScrollMax: Double = Double.greatestFiniteMagnitude
    private var pendingPreparedLogicalOffset: Double?
    private var applyingPreparedGate = false
    public var currentLogical: Double = 0.0
    private var hostBatchDepth: Int = 0
    private var animationActive = false
    private var pendingScrollLogical: Double?
    private var scrollDispatchScheduled = false
    private var lastScrollDispatchUptime: TimeInterval = -.infinity
    private var baseContentSize: CGSize = .zero
    public private(set) var keyboardExtraEndRange: Double = 0.0
    public private(set) var ensureVisibleAnimationActive = false
    public private(set) var lastEnsureVisibleTarget: CGPoint?
    private var pendingKeyboardRangeCleanup = false

    private func dispatchScrollCoalesced(_ logical: Double) {
        guard onScroll != nil else {
            pendingScrollLogical = nil
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let minimumInterval = 1.0 / 120.0
        if !scrollDispatchScheduled && now - lastScrollDispatchUptime >= minimumInterval {
            lastScrollDispatchUptime = now
            onScroll?(logical)
            return
        }

        pendingScrollLogical = logical
        guard !scrollDispatchScheduled else { return }
        scrollDispatchScheduled = true
        let remaining = max(0.0, minimumInterval - (now - lastScrollDispatchUptime))
        DispatchQueue.main.asyncAfter(deadline: .now() + remaining) { [weak self] in
            guard let self else { return }
            self.scrollDispatchScheduled = false
            guard let latest = self.pendingScrollLogical else { return }
            self.pendingScrollLogical = nil
            self.lastScrollDispatchUptime = ProcessInfo.processInfo.systemUptime
            self.onScroll?(latest)
        }
    }

    private func flushPendingScrollDispatch() {
        guard let latest = pendingScrollLogical else { return }
        pendingScrollLogical = nil
        lastScrollDispatchUptime = ProcessInfo.processInfo.systemUptime
        onScroll?(latest)
    }

    private var applyingHostMapping = false

    /// Applies a Natively-owned mapping change (axis, direction, extents or
    /// prepared range). Scroll callbacks it causes are not user scrolls.
    public func applyHostMapping(_ body: () -> Void) {
        let previous = applyingHostMapping
        applyingHostMapping = true
        defer { applyingHostMapping = previous }
        body()
    }

    public func beginHostBatchUpdate() {
        if hostBatchDepth == 0 {
            batchInitialLogicalOffset = currentLogicalOffset()
        }
        hostBatchDepth += 1
    }

    // ADR-0018: a batch's relative correction, as a logical target captured
    // against the geometry the user saw before the batch.
    private var batchInitialLogicalOffset: Double?
    private var pendingCorrectionTarget: Double?

    /// Shifts the current logical offset by [delta] once this batch's geometry
    /// is applied. Relative to the live position, never a jump.
    public func correctOffset(logicalDelta delta: Double) {
        pendingCorrectionTarget = (pendingCorrectionTarget ?? batchInitialLogicalOffset ?? currentLogicalOffset()) + delta
        // Leading measurements translate the held offset and any destination
        // waiting for its prepared window into the same content coordinates.
        if let pending = pendingPreparedLogicalOffset {
            pendingPreparedLogicalOffset = pending + delta
        }
    }

    public func endHostBatchUpdate(applyOffset: Bool) {
        if hostBatchDepth == 1, let target = pendingCorrectionTarget {
            pendingCorrectionTarget = nil
            applyCorrection(to: target)
        }
        if hostBatchDepth > 0 {
            hostBatchDepth -= 1
        }
        if hostBatchDepth == 0 {
            batchInitialLogicalOffset = nil
            if applyOffset {
                applyCurrentLogicalOffset()
            }
            applyPendingPreparedOffsetIfPossible()
        }
    }

    public override init() {
        super.init()
        clipsToBounds = true
        updateBounceAxes()
        delegate = self
        addSubview(contentContainer)
    }

    private func updateBounceAxes() {
        alwaysBounceVertical = scrollDirection == 0
        alwaysBounceHorizontal = scrollDirection == 1
    }

    public func insertContentChild(_ child: UIView, at index: Int) {
        contentContainer.insertSubview(child, at: index)
    }

    public func updateContentSize(width: Double, height: Double, applyOffset: Bool = true) {
        let size = CGSize(width: width, height: height)
        baseContentSize = size
        applyEffectiveContentSize()
        contentContainer.frame = CGRect(origin: .zero, size: size)
        if applyOffset {
            applyCurrentLogicalOffset()
        }
    }

    private func applyEffectiveContentSize() {
        var effective = baseContentSize
        if scrollDirection == 0 {
            effective.height += CGFloat(keyboardExtraEndRange)
        } else {
            effective.width += CGFloat(keyboardExtraEndRange)
        }
        contentSize = effective
    }

    private func normalPhysicalMax() -> Double {
        scrollDirection == 0
            ? max(0.0, Double(baseContentSize.height - bounds.height))
            : max(0.0, Double(baseContentSize.width - bounds.width))
    }

    public func ensureVisible(_ request: NativelyEnsureVisibleRequest) {
        // Do not replay a reveal after a user-controlled scroll. If the user
        // deliberately moves the focused editor off-screen, that position wins.
        if isDragging || isTracking || isDecelerating {
            return
        }
        if !request.hasKeyboardOcclusion { clearKeyboardRangeWhenHidden() }
        let current = scrollDirection == 0 ? Double(contentOffset.y) : Double(contentOffset.x)
        let viewportExtent = scrollDirection == 0 ? Double(bounds.height) : Double(bounds.width)
        let insetStart = scrollDirection == 0 ? Double(request.viewportInsets.top) : Double(request.viewportInsets.left)
        let insetEnd = scrollDirection == 0 ? Double(request.viewportInsets.bottom) : Double(request.viewportInsets.right)
        let targetStart = scrollDirection == 0
            ? Double(request.descendantRect.minY) - request.scrollPadding.top
            : Double(request.descendantRect.minX) - request.scrollPadding.left
        let targetEnd = scrollDirection == 0
            ? Double(request.descendantRect.maxY) + request.scrollPadding.bottom
            : Double(request.descendantRect.maxX) + request.scrollPadding.right
        var desired = current
        if targetStart < current + insetStart {
            desired = targetStart - insetStart
        } else if targetEnd > current + viewportExtent - insetEnd {
            desired = targetEnd - (viewportExtent - insetEnd)
        } else {
            return
        }
        let normalMax = normalPhysicalMax()
        if request.hasKeyboardOcclusion && desired > normalMax {
            keyboardExtraEndRange = max(keyboardExtraEndRange, desired - normalMax)
            applyEffectiveContentSize()
        }
        desired = max(0.0, min(desired, maxLogicalOffset()))
        guard abs(desired - current) > 0.000001 else { return }
        let target = scrollDirection == 0
            ? CGPoint(x: contentOffset.x, y: CGFloat(desired))
            : CGPoint(x: CGFloat(desired), y: contentOffset.y)
        lastEnsureVisibleTarget = target
        ensureVisibleAnimationActive = request.animated && request.durationMicros > 0
        if !ensureVisibleAnimationActive {
            setContentOffset(target, animated: false)
        }
    }

    public func clearKeyboardRangeWhenHidden() {
        if isDragging || isTracking || isDecelerating {
            retireKeyboardRangePreservingPhysicalOffset()
            return
        }
        pendingKeyboardRangeCleanup = false
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()
        applyCurrentLogicalOffset()
    }

    private func retireKeyboardRangePreservingPhysicalOffset() {
        pendingKeyboardRangeCleanup = false
        guard keyboardExtraEndRange != 0 else { return }
        let physicalOffset = contentOffset
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()
        contentOffset = physicalOffset
        currentLogical = currentLogicalOffset()
    }

    public func finishDeferredKeyboardWorkForTesting() {
        if pendingKeyboardRangeCleanup {
            clearKeyboardRangeWhenHidden()
        }
    }

    public func maxLogicalOffset() -> Double {
        if scrollDirection == 0 {
            return max(0.0, Double(contentSize.height - bounds.height))
        }
        return max(0.0, Double(contentSize.width - bounds.width))
    }

    private func applyCorrection(to target: Double) {
        currentLogical = max(0.0, min(target, maxLogicalOffset()))
        let offset = physicalOffset(from: currentLogical)
        if contentOffset != offset {
            applyHostMapping { contentOffset = offset }
        }
    }

    public func applyCurrentLogicalOffset() {
        currentLogical = max(0.0, min(currentLogical, maxLogicalOffset()))
        let offset = physicalOffset(from: currentLogical)
        if contentOffset != offset {
            setContentOffset(offset, animated: false)
        }
    }

    private func preparedBounds() -> (Double, Double) {
        let maximum = maxLogicalOffset()
        let normalMaximum = normalPhysicalMax()
        let extensionRange = max(0.0, maximum - normalMaximum)
        let reversed = scrollDirection == 0
            ? isReverse : (textDirection == 0 ? !isReverse : isReverse)

        // The keyboard range reveals already-materialised trailing content.
        // Admit it only when that physical end is backed. Reverse coordinates
        // shift with the effective extent; partially prepared content stays gated.
        let preparedLower = reversed && preparedScrollMin > 0
            ? preparedScrollMin + extensionRange : preparedScrollMin
        let preparedUpper = reversed
            ? preparedScrollMax + extensionRange
            : (preparedScrollMax >= normalMaximum ? maximum : preparedScrollMax)
        let lower = max(0.0, min(preparedLower, maximum))
        let upper = max(lower, min(preparedUpper, maximum))
        return (lower, upper)
    }

    private func applyPendingPreparedOffsetIfPossible() {
        guard let pending = pendingPreparedLogicalOffset else { return }
        let (lower, upper) = preparedBounds()
        guard pending >= lower && pending <= upper else { return }
        pendingPreparedLogicalOffset = nil
        currentLogical = pending
        let target = physicalOffset(from: pending)
        if contentOffset != target {
            applyingPreparedGate = true
            setContentOffset(target, animated: false)
            applyingPreparedGate = false
        }
    }

    public func jumpTo(logicalOffset: Double, animated: Bool, durationMicros: UInt32 = 0, curveId: UInt8 = 0) {
        cancelActiveAnimation(notifyCompletion: false)
        let clampedLogical = max(0.0, min(logicalOffset, maxLogicalOffset()))
        currentLogical = clampedLogical
        let target = physicalOffset(from: clampedLogical)

        if animated && durationMicros > 0 {
            if contentOffset == target {
                currentLogical = currentLogicalOffset()
                flushPendingScrollDispatch()
                onScrollAnimationEnd?(currentLogical)
                return
            }
            // The non-UIKit package-test stub has no display link. Preserve the
            // same lifecycle semantics as the UIKit implementation: the target
            // is pending until completion/interruption rather than being applied
            // synchronously.
            animationActive = true
            return
        }

        setContentOffset(target, animated: false)
        if animated {
            currentLogical = currentLogicalOffset()
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    public func cancelActiveAnimation(notifyCompletion: Bool = false) {
        guard animationActive else {
            return
        }
        animationActive = false
        currentLogical = currentLogicalOffset()
        if notifyCompletion {
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    public func physicalOffset(from logicalOffset: Double) -> CGPoint {
        if scrollDirection == 0 { // vertical
            let maxOffset = max(0.0, Double(contentSize.height - bounds.height))
            let clamped = max(0.0, min(logicalOffset, maxOffset))
            let y = isReverse ? (maxOffset - clamped) : clamped
            return CGPoint(x: 0, y: CGFloat(y))
        } else { // horizontal
            let maxOffset = max(0.0, Double(contentSize.width - bounds.width))
            let clamped = max(0.0, min(logicalOffset, maxOffset))
            let isRtl = (textDirection == 0)
            let effectiveReverse = isRtl ? !isReverse : isReverse
            let x = effectiveReverse ? (maxOffset - clamped) : clamped
            return CGPoint(x: CGFloat(x), y: 0)
        }
    }

    public func currentLogicalOffset() -> Double {
        if scrollDirection == 0 { // vertical
            let maxOffset = max(0.0, Double(contentSize.height - bounds.height))
            let y = Double(contentOffset.y)
            let clamped = max(0.0, min(y, maxOffset))
            return isReverse ? (maxOffset - clamped) : clamped
        } else { // horizontal
            let maxOffset = max(0.0, Double(contentSize.width - bounds.width))
            let x = Double(contentOffset.x)
            let clamped = max(0.0, min(x, maxOffset))
            let isRtl = (textDirection == 0)
            let effectiveReverse = isRtl ? !isReverse : isReverse
            return effectiveReverse ? (maxOffset - clamped) : clamped
        }
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if applyingPreparedGate || applyingHostMapping { return }
        let requested = currentLogicalOffset()
        let (lower, upper) = preparedBounds()
        if hostBatchDepth == 0 && (requested < lower || requested > upper) {
            pendingPreparedLogicalOffset = requested
            let safeLogical = max(lower, min(requested, upper))
            currentLogical = safeLogical
            let safeOffset = physicalOffset(from: safeLogical)
            if contentOffset != safeOffset {
                applyingPreparedGate = true
                setContentOffset(safeOffset, animated: false)
                applyingPreparedGate = false
            }
            dispatchScrollCoalesced(requested)
            return
        }
        pendingPreparedLogicalOffset = nil
        currentLogical = requested
        dispatchScrollCoalesced(requested)
    }
}
#endif

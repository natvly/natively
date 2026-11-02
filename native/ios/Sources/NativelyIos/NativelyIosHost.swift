import Foundation
import CoreGraphics
#if canImport(CoreText)
import CoreText
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

public struct NativelyInsets: Equatable {
    public let left: Double
    public let top: Double
    public let right: Double
    public let bottom: Double

    public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }
}

public struct NativelyEnsureVisibleRequest: Equatable {
    public let descendantRect: CGRect
    public let scrollPadding: NativelyInsets
    public let viewportInsets: NativelyInsets
    public let animated: Bool
    public let durationMicros: UInt32
    public let curveId: UInt8

    public init(
        descendantRect: CGRect,
        scrollPadding: NativelyInsets,
        viewportInsets: NativelyInsets,
        animated: Bool,
        durationMicros: UInt32,
        curveId: UInt8
    ) {
        self.descendantRect = descendantRect
        self.scrollPadding = scrollPadding
        self.viewportInsets = viewportInsets
        self.animated = animated
        self.durationMicros = durationMicros
        self.curveId = curveId
    }

    public var hasKeyboardOcclusion: Bool {
        viewportInsets.top > 0 || viewportInsets.left > 0 ||
            viewportInsets.bottom > 0 || viewportInsets.right > 0
    }
}

#if canImport(UIKit)
import UIKit

public class NativelyLabel: UILabel {
    public override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
        var rect = super.textRect(forBounds: bounds, limitedToNumberOfLines: numberOfLines)
        rect.origin.y = bounds.origin.y
        return rect
    }

    public override func drawText(in rect: CGRect) {
        let actualRect = textRect(forBounds: rect, limitedToNumberOfLines: numberOfLines)
        super.drawText(in: actualRect)
    }
}

public class NativelyTextField: UITextField, UITextFieldDelegate {
    public var nodeId: UInt64?
    public weak var host: NativelyIosHost?

    public override var canBecomeFirstResponder: Bool {
        guard let nodeId else { return super.canBecomeFirstResponder }
        return host?.isPublicationHeldNode(nodeId) != true &&
            host?.isStagedPublicationNode(nodeId) != true && super.canBecomeFirstResponder
    }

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
    // UIKit can temporarily transfer responder ownership to system text UI.
    // Keep that transient lifecycle native instead of publishing it as focus.
    private var isSystemTextInteractionTransition = false
    private var suspendedSystemSelection: (base: Int32, extent: Int32)?

    var ownsNativeEditingLifecycle: Bool {
        isFirstResponder || isSystemTextInteractionTransition || suspendedSystemSelection != nil
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)
        self.delegate = self
        self.addTarget(self, action: #selector(handleEditingChanged), for: .editingChanged)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.delegate = self
        self.addTarget(self, action: #selector(handleEditingChanged), for: .editingChanged)
    }

    public func refreshAttributedPlaceholder() {
        guard let text = nativelyPlaceholder else {
            placeholder = nil
            attributedPlaceholder = nil
            return
        }
        placeholder = text
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let size = nativelyPlaceholderFontSize {
            attributes[.font] = NativelyTextStyleResolver.resolveFont(
                fontFamily: nativelyPlaceholderFontFamily,
                fontSize: size,
                fontWeight: nativelyPlaceholderFontWeight ?? 400,
                fontStyle: nativelyPlaceholderFontStyle ?? 0
            )
        }
        if let color = nativelyPlaceholderColor {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        attributedPlaceholder = NSAttributedString(string: text, attributes: attributes)
    }

    private var nativelyUIContentInsets: UIEdgeInsets? {
        guard let nativelyContentInsets else { return nil }
        return UIEdgeInsets(
            top: CGFloat(nativelyContentInsets.top),
            left: CGFloat(nativelyContentInsets.left),
            bottom: CGFloat(nativelyContentInsets.bottom),
            right: CGFloat(nativelyContentInsets.right)
        )
    }

    public override func textRect(forBounds bounds: CGRect) -> CGRect {
        guard let insets = nativelyUIContentInsets else {
            return super.textRect(forBounds: bounds)
        }
        return bounds.inset(by: insets)
    }

    public override func editingRect(forBounds bounds: CGRect) -> CGRect {
        guard let insets = nativelyUIContentInsets else {
            return super.editingRect(forBounds: bounds)
        }
        return bounds.inset(by: insets)
    }

    public override func placeholderRect(forBounds bounds: CGRect) -> CGRect {
        guard let insets = nativelyUIContentInsets else {
            return super.placeholderRect(forBounds: bounds)
        }
        return bounds.inset(by: insets)
    }

    @objc private func handleEditingChanged() {
        guard !isProgrammaticUpdate, let nodeId = nodeId, let host = host else { return }
        let currentText = text ?? ""
        let (base, extent) = currentSelectionOffsets()
        let (compStart, compEnd) = currentComposingOffsets()
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: currentText,
            selectionBase: base,
            selectionExtent: extent,
            composingStart: compStart,
            composingEnd: compEnd
        )
    }

    public func textFieldDidChangeSelection(_ textField: UITextField) {
        // UIKit owns temporary selection/responder transitions used by system
        // text UI (Look Up, Translate, etc.). Only publish user-visible native
        // selection while this editor actually owns first responder.
        guard !isProgrammaticUpdate, isFirstResponder,
              let nodeId = nodeId, let host = host else { return }
        let currentText = text ?? ""
        let (base, extent) = currentSelectionOffsets()
        let (compStart, compEnd) = currentComposingOffsets()
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: currentText,
            selectionBase: base,
            selectionExtent: extent,
            composingStart: compStart,
            composingEnd: compEnd
        )
    }

    @available(iOS 16.0, *)
    public func textField(
        _ textField: UITextField,
        willPresentEditMenuWith animator: any UIEditMenuInteractionAnimating
    ) {
        isSystemTextInteractionTransition = false
    }

    @available(iOS 16.0, *)
    public func textField(
        _ textField: UITextField,
        willDismissEditMenuWith animator: any UIEditMenuInteractionAnimating
    ) {
        // On a physical device UIKit may not present the destination controller
        // until after this callback. Record the eligible menu transition here,
        // then require actual presentation if editing subsequently ends.
        isSystemTextInteractionTransition = canBeginSystemTextInteractionTransition
    }

    public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        guard let nodeId = nodeId, let host = host else { return true }
        host.dispatchTextSubmit(nodeId: nodeId, text: text ?? "")
        return true
    }

    public func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        return !isReadOnly
    }

    public func textFieldDidBeginEditing(_ textField: UITextField) {
        if restoreSuspendedSystemSelection() { return }
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: true)
        if selectAllOnFocus { selectAll(nil) }
    }

    public func textFieldDidEndEditing(_ textField: UITextField) {
        let shouldSuspend: Bool
        if #available(iOS 16.0, *) {
            shouldSuspend = isSystemTextInteractionTransition && hasPresentedSystemTextInteraction
        } else {
            shouldSuspend = hasPresentedSystemTextInteraction
        }
        if shouldSuspend {
            let selection = currentSelectionOffsets()
            suspendedSystemSelection = (selection.0, selection.1)
            return
        }
        cancelSystemTextInteractionRestoration()
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: false)
    }

    func cancelSystemTextInteractionRestoration() {
        isSystemTextInteractionTransition = false
        suspendedSystemSelection = nil
    }

    private var hasPresentedSystemTextInteraction: Bool {
        return canBeginSystemTextInteractionTransition &&
            window?.rootViewController?.presentedViewController != nil
    }

    private var canBeginSystemTextInteractionTransition: Bool {
        let selection = currentSelectionOffsets()
        return selection.0 >= 0 && selection.1 > selection.0 &&
            window?.isKeyWindow == true &&
            UIApplication.shared.applicationState == .active
    }

    private func restoreSuspendedSystemSelection() -> Bool {
        guard let selection = suspendedSystemSelection else { return false }
        cancelSystemTextInteractionRestoration()

        let length = (text ?? "").utf16.count
        guard selection.base >= 0, selection.extent >= selection.base,
              selection.extent <= length,
              let start = position(from: beginningOfDocument, offset: Int(selection.base)),
              let end = position(from: beginningOfDocument, offset: Int(selection.extent)) else {
            return true
        }

        let wasProgrammaticUpdate = isProgrammaticUpdate
        isProgrammaticUpdate = true
        selectedTextRange = textRange(from: start, to: end)
        isProgrammaticUpdate = wasProgrammaticUpdate
        return true
    }

    public func currentSelectionOffsets() -> (Int32, Int32) {
        if let sel = selectedTextRange {
            let base = Int32(offset(from: beginningOfDocument, to: sel.start))
            let extent = Int32(offset(from: beginningOfDocument, to: sel.end))
            return (base, extent)
        }
        return (-1, -1)
    }

    public func currentComposingOffsets() -> (Int32, Int32) {
        if let marked = markedTextRange {
            let start = Int32(offset(from: beginningOfDocument, to: marked.start))
            let end = Int32(offset(from: beginningOfDocument, to: marked.end))
            return (start, end)
        }
        return (-1, -1)
    }

    public func applyDesiredSelection() {
        applyDesiredEditingState()
    }

    public func applyDesiredEditingState() {
        let currentText = text ?? ""
        let length = currentText.utf16.count
        let selectionUnset = desiredSelectionBase == -1 && desiredSelectionExtent == -1
        let selectionValid = desiredSelectionBase >= 0 && desiredSelectionBase <= length &&
            desiredSelectionExtent >= 0 && desiredSelectionExtent <= length
        guard selectionUnset || selectionValid else { return }

        let composingUnset = desiredComposingStart == -1 && desiredComposingEnd == -1
        let composingValid = desiredComposingStart >= 0 &&
            desiredComposingEnd >= desiredComposingStart && desiredComposingEnd <= length
        guard composingUnset || composingValid else { return }
        // UIKit's marked-text API needs a concrete selection within/around the
        // marked range. An unset programmatic selection can still clear marked
        // text, but cannot establish a new composing range safely.
        guard composingUnset || selectionValid else { return }

        let currentSelection = currentSelectionOffsets()
        let currentComposing = currentComposingOffsets()
        if (!selectionValid || currentSelection == (Int32(desiredSelectionBase), Int32(desiredSelectionExtent))) &&
            currentComposing == (Int32(desiredComposingStart), Int32(desiredComposingEnd)) {
            return
        }

        isProgrammaticUpdate = true
        defer { isProgrammaticUpdate = false }
        if composingUnset {
            if markedTextRange != nil { unmarkText() }
        } else if let composingStart = position(from: beginningOfDocument, offset: desiredComposingStart),
                  let composingEnd = position(from: beginningOfDocument, offset: desiredComposingEnd) {
            selectedTextRange = textRange(from: composingStart, to: composingEnd)
            let markedText = (currentText as NSString).substring(
                with: NSRange(location: desiredComposingStart, length: desiredComposingEnd - desiredComposingStart)
            )
            let relativeStart = max(
                0,
                min(
                    desiredSelectionBase - desiredComposingStart,
                    desiredComposingEnd - desiredComposingStart
                )
            )
            let relativeEnd = max(
                relativeStart,
                min(
                    desiredSelectionExtent - desiredComposingStart,
                    desiredComposingEnd - desiredComposingStart
                )
            )
            setMarkedText(
                markedText,
                selectedRange: NSRange(
                    location: relativeStart,
                    length: relativeEnd - relativeStart
                )
            )
        }

        guard selectionValid else { return }
        let startOffset = min(desiredSelectionBase, desiredSelectionExtent)
        let endOffset = max(desiredSelectionBase, desiredSelectionExtent)
        guard let startPos = position(from: beginningOfDocument, offset: startOffset),
              let endPos = position(from: beginningOfDocument, offset: endOffset) else {
            return
        }
        selectedTextRange = textRange(from: startPos, to: endPos)
    }

    public func setupEditingHooks() {}
}

public class NativelyTextView: UITextView, UITextViewDelegate {
    public var nativelyPlaceholder: String? {
        didSet { refreshPlaceholder() }
    }
    private let placeholderLabel = UILabel()
    public var nativelyPlaceholderStyle: [String: NativelyValue] = [:]

    public override var text: String! {
        didSet { refreshPlaceholder() }
    }

    public func refreshPlaceholder() {
        if placeholderLabel.superview == nil {
            placeholderLabel.isUserInteractionEnabled = false
            placeholderLabel.isAccessibilityElement = false
            placeholderLabel.numberOfLines = 0
            addSubview(placeholderLabel)
        }
        placeholderLabel.text = nativelyPlaceholder
        placeholderLabel.font = font
        placeholderLabel.textColor = .placeholderText
        if case .doubleValue(let size) = nativelyPlaceholderStyle["placeholderFontSize"] {
            var weight: UInt16 = 400
            var style: UInt8 = 0
            var family: String?
            if case .intValue(let value) = nativelyPlaceholderStyle["placeholderFontWeight"] {
                weight = UInt16(value)
            }
            if case .intValue(let value) = nativelyPlaceholderStyle["placeholderFontStyle"] {
                style = UInt8(value)
            }
            if case .stringValue(let value) = nativelyPlaceholderStyle["placeholderFontFamily"] {
                family = value
            }
            placeholderLabel.font = NativelyTextStyleResolver.resolveFont(
                fontFamily: family, fontSize: size, fontWeight: weight, fontStyle: style)
        }
        if case .colorValue(let color) = nativelyPlaceholderStyle["placeholderColor"] {
            placeholderLabel.textColor = NativelyTextStyleResolver.resolveColor(color)
        }
        placeholderLabel.textAlignment = textAlignment
        placeholderLabel.isHidden = !(text ?? "").isEmpty
        let inset = textContainerInset
        let padding = textContainer.lineFragmentPadding
        let width = max(0, bounds.width - inset.left - inset.right - padding * 2)
        let size = placeholderLabel.sizeThatFits(
            CGSize(width: width, height: CGFloat.greatestFiniteMagnitude))
        placeholderLabel.frame = CGRect(
            x: inset.left + padding, y: inset.top, width: width, height: size.height)
    }
    public var nodeId: UInt64?
    public weak var host: NativelyIosHost?

    public override var canBecomeFirstResponder: Bool {
        guard let nodeId else { return super.canBecomeFirstResponder }
        return host?.isPublicationHeldNode(nodeId) != true &&
            host?.isStagedPublicationNode(nodeId) != true && super.canBecomeFirstResponder
    }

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
    public private(set) var nativelyDefaultTextContainerInset = UIEdgeInsets.zero
    public private(set) var nativelyDefaultLineFragmentPadding: CGFloat = 0
    // UIKit can temporarily transfer responder ownership to system text UI.
    // Keep that transient lifecycle native instead of publishing it as focus.
    private var isSystemTextInteractionTransition = false
    private var suspendedSystemSelection: (base: Int32, extent: Int32)?

    var ownsNativeEditingLifecycle: Bool {
        isFirstResponder || isSystemTextInteractionTransition || suspendedSystemSelection != nil
    }

    public override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        nativelyDefaultTextContainerInset = textContainerInset
        nativelyDefaultLineFragmentPadding = self.textContainer.lineFragmentPadding
        self.delegate = self
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        nativelyDefaultTextContainerInset = textContainerInset
        nativelyDefaultLineFragmentPadding = textContainer.lineFragmentPadding
        self.delegate = self
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        refreshPlaceholder()
        guard let nodeId = nodeId else { return }
        host?.anchorDecorationToViewport(view: self, nodeId: nodeId)
    }

    public func textViewDidChange(_ textView: UITextView) {
        refreshPlaceholder()
        guard !isProgrammaticUpdate, let nodeId = nodeId, let host = host else { return }
        let currentText = text ?? ""
        let (base, extent) = currentSelectionOffsets()
        let (compStart, compEnd) = currentComposingOffsets()
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: currentText,
            selectionBase: base,
            selectionExtent: extent,
            composingStart: compStart,
            composingEnd: compEnd
        )
    }

    public func textViewDidChangeSelection(_ textView: UITextView) {
        // Match UITextField: system-owned responder transitions are not a Dart
        // selection command. UIKit remains authoritative while this view is not
        // first responder.
        guard !isProgrammaticUpdate, isFirstResponder,
              let nodeId = nodeId, let host = host else { return }
        let currentText = text ?? ""
        let (base, extent) = currentSelectionOffsets()
        let (compStart, compEnd) = currentComposingOffsets()
        host.dispatchTextEdit(
            nodeId: nodeId,
            text: currentText,
            selectionBase: base,
            selectionExtent: extent,
            composingStart: compStart,
            composingEnd: compEnd
        )
    }

    @available(iOS 16.0, *)
    public func textView(
        _ textView: UITextView,
        willPresentEditMenuWith animator: any UIEditMenuInteractionAnimating
    ) {
        isSystemTextInteractionTransition = false
    }

    @available(iOS 16.0, *)
    public func textView(
        _ textView: UITextView,
        willDismissEditMenuWith animator: any UIEditMenuInteractionAnimating
    ) {
        // Match UITextField's two-phase check: presentation may begin between
        // the menu callback and didEndEditing on a physical device.
        isSystemTextInteractionTransition = canBeginSystemTextInteractionTransition
    }

    public func textViewDidBeginEditing(_ textView: UITextView) {
        if restoreSuspendedSystemSelection() { return }
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: true)
        if selectAllOnFocus { selectAll(nil) }
    }

    public func textViewDidEndEditing(_ textView: UITextView) {
        let shouldSuspend: Bool
        if #available(iOS 16.0, *) {
            shouldSuspend = isSystemTextInteractionTransition && hasPresentedSystemTextInteraction
        } else {
            shouldSuspend = hasPresentedSystemTextInteraction
        }
        if shouldSuspend {
            let selection = currentSelectionOffsets()
            suspendedSystemSelection = (selection.0, selection.1)
            return
        }
        cancelSystemTextInteractionRestoration()
        guard let nodeId = nodeId, let host = host else { return }
        host.dispatchFocusChange(nodeId: nodeId, hasFocus: false)
    }

    func cancelSystemTextInteractionRestoration() {
        isSystemTextInteractionTransition = false
        suspendedSystemSelection = nil
    }

    private var hasPresentedSystemTextInteraction: Bool {
        return canBeginSystemTextInteractionTransition &&
            window?.rootViewController?.presentedViewController != nil
    }

    private var canBeginSystemTextInteractionTransition: Bool {
        let selection = currentSelectionOffsets()
        return selection.0 >= 0 && selection.1 > selection.0 &&
            window?.isKeyWindow == true &&
            UIApplication.shared.applicationState == .active
    }

    private func restoreSuspendedSystemSelection() -> Bool {
        guard let selection = suspendedSystemSelection else { return false }
        cancelSystemTextInteractionRestoration()

        let length = (text ?? "").utf16.count
        guard selection.base >= 0, selection.extent >= selection.base,
              selection.extent <= length,
              let start = position(from: beginningOfDocument, offset: Int(selection.base)),
              let end = position(from: beginningOfDocument, offset: Int(selection.extent)) else {
            return true
        }

        let wasProgrammaticUpdate = isProgrammaticUpdate
        isProgrammaticUpdate = true
        selectedTextRange = textRange(from: start, to: end)
        isProgrammaticUpdate = wasProgrammaticUpdate
        return true
    }

    public func textView(
        _ textView: UITextView,
        shouldChangeTextIn range: NSRange,
        replacementText text: String
    ) -> Bool {
        if isReadOnly { return false }
        if submitOnReturn && text == "\n", let nodeId, let host {
            host.dispatchTextSubmit(nodeId: nodeId, text: self.text ?? "")
            return false
        }
        return true
    }

    public func currentSelectionOffsets() -> (Int32, Int32) {
        if let sel = selectedTextRange {
            let base = Int32(offset(from: beginningOfDocument, to: sel.start))
            let extent = Int32(offset(from: beginningOfDocument, to: sel.end))
            return (base, extent)
        }
        return (-1, -1)
    }

    public func currentComposingOffsets() -> (Int32, Int32) {
        if let marked = markedTextRange {
            let start = Int32(offset(from: beginningOfDocument, to: marked.start))
            let end = Int32(offset(from: beginningOfDocument, to: marked.end))
            return (start, end)
        }
        return (-1, -1)
    }

    public func applyDesiredSelection() {
        applyDesiredEditingState()
    }

    public func applyDesiredEditingState() {
        let currentText = text ?? ""
        let length = currentText.utf16.count
        let selectionUnset = desiredSelectionBase == -1 && desiredSelectionExtent == -1
        let selectionValid = desiredSelectionBase >= 0 && desiredSelectionBase <= length &&
            desiredSelectionExtent >= 0 && desiredSelectionExtent <= length
        guard selectionUnset || selectionValid else { return }

        let composingUnset = desiredComposingStart == -1 && desiredComposingEnd == -1
        let composingValid = desiredComposingStart >= 0 &&
            desiredComposingEnd >= desiredComposingStart && desiredComposingEnd <= length
        guard composingUnset || composingValid else { return }
        // UIKit's marked-text API needs a concrete selection within/around the
        // marked range. An unset programmatic selection can still clear marked
        // text, but cannot establish a new composing range safely.
        guard composingUnset || selectionValid else { return }

        let currentSelection = currentSelectionOffsets()
        let currentComposing = currentComposingOffsets()
        if (!selectionValid || currentSelection == (Int32(desiredSelectionBase), Int32(desiredSelectionExtent))) &&
            currentComposing == (Int32(desiredComposingStart), Int32(desiredComposingEnd)) {
            return
        }

        isProgrammaticUpdate = true
        defer { isProgrammaticUpdate = false }
        if composingUnset {
            if markedTextRange != nil { unmarkText() }
        } else if let composingStart = position(from: beginningOfDocument, offset: desiredComposingStart),
                  let composingEnd = position(from: beginningOfDocument, offset: desiredComposingEnd) {
            selectedTextRange = textRange(from: composingStart, to: composingEnd)
            let markedText = (currentText as NSString).substring(
                with: NSRange(location: desiredComposingStart, length: desiredComposingEnd - desiredComposingStart)
            )
            let relativeStart = max(
                0,
                min(
                    desiredSelectionBase - desiredComposingStart,
                    desiredComposingEnd - desiredComposingStart
                )
            )
            let relativeEnd = max(
                relativeStart,
                min(
                    desiredSelectionExtent - desiredComposingStart,
                    desiredComposingEnd - desiredComposingStart
                )
            )
            setMarkedText(
                markedText,
                selectedRange: NSRange(
                    location: relativeStart,
                    length: relativeEnd - relativeStart
                )
            )
        }

        guard selectionValid else { return }
        let startOffset = min(desiredSelectionBase, desiredSelectionExtent)
        let endOffset = max(desiredSelectionBase, desiredSelectionExtent)
        guard let startPos = position(from: beginningOfDocument, offset: startOffset),
              let endPos = position(from: beginningOfDocument, offset: endOffset) else {
            return
        }
        selectedTextRange = textRange(from: startPos, to: endPos)
    }

    public func setupEditingHooks() {}
}

private final class NativelyRuntimeFrameScheduler: NSObject {
    private var displayLink: CADisplayLink?
    private var callback: (() -> Void)?

    func request(_ callback: @escaping () -> Void) {
        self.callback = callback
        guard displayLink == nil else { return }

        let link = CADisplayLink(target: self, selector: #selector(tick))
        // `.common` includes UITrackingRunLoopMode, so the runtime continues to
        // service prepared-range work while a UIScrollView scrollbar is dragged.
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func cancel() {
        displayLink?.invalidate()
        displayLink = nil
        callback = nil
    }

    @objc private func tick() {
        displayLink?.invalidate()
        displayLink = nil
        let pending = callback
        callback = nil
        pending?()
    }
}

private final class NativelyScrollAnimator {
    private weak var scrollView: NativelyScrollView?
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var duration: CFTimeInterval = 0
    private var startOffset: CGPoint = .zero
    private var targetOffset: CGPoint = .zero
    private var curveId: UInt8 = 0
    private var isRunning: Bool = false

    init(scrollView: NativelyScrollView) {
        self.scrollView = scrollView
    }

    deinit {
        cancel()
    }

    func start(from start: CGPoint, to target: CGPoint, durationMicros: UInt32, curveId: UInt8) {
        cancel()
        self.startOffset = start
        self.targetOffset = target
        self.duration = max(0.001, Double(durationMicros) / 1_000_000.0)
        self.curveId = curveId
        self.isRunning = true
        self.startTime = CACurrentMediaTime()

        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }

    @objc private func tick() {
        guard isRunning, let scroll = scrollView else {
            cancel()
            return
        }
        let elapsed = CACurrentMediaTime() - startTime
        let t = min(1.0, elapsed / duration)
        let progress = evaluateCurve(t, curveId: curveId)
        let currentX = startOffset.x + (targetOffset.x - startOffset.x) * CGFloat(progress)
        let currentY = startOffset.y + (targetOffset.y - startOffset.y) * CGFloat(progress)
        scroll.setContentOffset(CGPoint(x: currentX, y: currentY), animated: false)

        if t >= 1.0 {
            cancel()
            scroll.finishAnimation()
        }
    }

    private func evaluateCurve(_ t: Double, curveId: UInt8) -> Double {
        switch curveId {
        case 0: // linear
            return t
        case 1: // ease
            return cubicBezier(t, x1: 0.25, y1: 0.1, x2: 0.25, y2: 1.0)
        case 2: // easeIn
            return cubicBezier(t, x1: 0.42, y1: 0.0, x2: 1.0, y2: 1.0)
        case 3: // easeOut
            return cubicBezier(t, x1: 0.0, y1: 0.0, x2: 0.58, y2: 1.0)
        case 4: // easeInOut
            return cubicBezier(t, x1: 0.42, y1: 0.0, x2: 0.58, y2: 1.0)
        default:
            return t
        }
    }

    private func cubicBezier(_ t: Double, x1: Double, y1: Double, x2: Double, y2: Double) -> Double {
        var u = t
        for _ in 0..<8 {
            let currentX = sampleCurve(u, p1: x1, p2: x2) - t
            if abs(currentX) < 1e-6 { break }
            let d = sampleCurveDerivative(u, p1: x1, p2: x2)
            if abs(d) < 1e-6 { break }
            u -= currentX / d
            u = max(0.0, min(1.0, u))
        }
        return sampleCurve(u, p1: y1, p2: y2)
    }

    private func sampleCurve(_ u: Double, p1: Double, p2: Double) -> Double {
        let inv = 1.0 - u
        return 3.0 * inv * inv * u * p1 + 3.0 * inv * u * u * p2 + u * u * u
    }

    private func sampleCurveDerivative(_ u: Double, p1: Double, p2: Double) -> Double {
        let inv = 1.0 - u
        return 3.0 * inv * inv * p1 + 6.0 * inv * u * (p2 - p1) + 3.0 * u * u * (1.0 - p2)
    }

    @discardableResult
    func cancel() -> Bool {
        let wasRunning = isRunning
        isRunning = false
        displayLink?.invalidate()
        displayLink = nil
        return wasRunning
    }
}

public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {
    public let contentContainer = UIView()
    public var onScroll: ((Double) -> Void)?
    public var onScrollAnimationEnd: ((Double) -> Void)?
    var prepareVisibleRange: ((Double, Double, Double, Double, Double) -> Int32)?
    public var scrollDirection: Int = 0 { // 0 = vertical, 1 = horizontal
        didSet {
            updateScrollIndicatorVisibility()
            updateBounceAxes()
            applyEffectiveContentSize()
        }
    }
    public var scrollbarVisible: Bool = false {
        didSet { updateScrollIndicatorVisibility() }
    }
    var isRouteContentScrollView = false
    public var isReverse: Bool = false
    public var textDirection: Int = 1 // 1 = LTR, 0 = RTL
    public var preparedScrollMin: Double = 0.0
    public var preparedScrollMax: Double = Double.greatestFiniteMagnitude
    private var pendingPreparedLogicalOffset: Double?
    private var applyingPreparedGate = false
    private var statusBarScrollToTopActive = false
    private var animator: NativelyScrollAnimator?
    private var baseContentSize: CGSize = .zero
    public private(set) var keyboardExtraEndRange: Double = 0.0
    private var pendingKeyboardRangeCleanup = false
    private var keyboardRangeCleanupAnimationActive = false
    private var keyboardOcclusionEnded = false
    private var keyboardRangeCleanupDurationMicros: UInt32 = 250_000
    private var keyboardRangeCleanupCurveId: UInt8 = 4
    private var suppressEnsureVisibleScrollDispatch = false
    private var ensureVisibleAnimationActive = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    deinit {
        scrollDispatchDisplayLink?.invalidate()
        cancelActiveAnimation()
    }

    private func setup() {
        contentInsetAdjustmentBehavior = .never
        delaysContentTouches = false
        clipsToBounds = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        updateBounceAxes()
        delegate = self
        addSubview(contentContainer)
        animator = NativelyScrollAnimator(scrollView: self)
    }

    public override func touchesShouldCancel(in view: UIView) -> Bool {
        // Immediate button tracking must yield to UIKit when a scroll begins.
        if view is UIButton {
            return true
        }

        return super.touchesShouldCancel(in: view)
    }

    private func updateBounceAxes() {
        // Flutter's default iOS scroll behavior remains drag-responsive when
        // content is shorter than the viewport. Let UIScrollView provide that
        // elastic interaction on the configured axis; logical range and
        // settled offsets remain unchanged.
        alwaysBounceVertical = scrollDirection == 0
        alwaysBounceHorizontal = scrollDirection == 1
    }

    private func updateScrollIndicatorVisibility() {
        showsVerticalScrollIndicator = scrollbarVisible && scrollDirection == 0
        showsHorizontalScrollIndicator = scrollbarVisible && scrollDirection == 1
    }

    public func insertContentChild(_ child: UIView, at index: Int) {
        contentContainer.insertSubview(child, at: index)
    }

    public var currentLogical: Double = 0.0
    private var lastViewportSize: CGSize = .zero
    private var hostBatchDepth: Int = 0
    private var pendingScrollLogical: Double?
    private var scrollDispatchScheduled = false
    private var scrollDispatchDisplayLink: CADisplayLink?
    private var lastScrollDispatchUptime: TimeInterval = -.infinity

    private func dispatchScrollCoalesced(_ logical: Double, deferred: Bool = false) {
        guard onScroll != nil else {
            pendingScrollLogical = nil
            scrollDispatchDisplayLink?.invalidate()
            scrollDispatchDisplayLink = nil
            scrollDispatchScheduled = false
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        let minimumInterval = 1.0 / 120.0
        if !deferred && !scrollDispatchScheduled && now - lastScrollDispatchUptime >= minimumInterval {
            lastScrollDispatchUptime = now
            onScroll?(logical)
            return
        }

        pendingScrollLogical = logical
        guard !scrollDispatchScheduled else { return }
        scrollDispatchScheduled = true

        // A timer/GCD delay can be starved while UIScrollView is in
        // UITrackingRunLoopMode. CADisplayLink in `.common` continues to tick
        // during scrollbar/thumb tracking and always delivers the latest sample.
        let link = CADisplayLink(target: self, selector: #selector(flushScrollOnDisplayLink))
        link.add(to: .main, forMode: .common)
        scrollDispatchDisplayLink = link
    }

    @objc private func flushScrollOnDisplayLink() {
        scrollDispatchDisplayLink?.invalidate()
        scrollDispatchDisplayLink = nil
        scrollDispatchScheduled = false
        guard let latest = pendingScrollLogical else { return }
        pendingScrollLogical = nil
        lastScrollDispatchUptime = ProcessInfo.processInfo.systemUptime
        onScroll?(latest)
    }

    private func flushPendingScrollDispatch() {
        scrollDispatchDisplayLink?.invalidate()
        scrollDispatchDisplayLink = nil
        scrollDispatchScheduled = false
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
        if scrollDirection == 0 {
            return max(0.0, Double(baseContentSize.height - bounds.height))
        }
        return max(0.0, Double(baseContentSize.width - bounds.width))
    }

    public func ensureVisible(_ request: NativelyEnsureVisibleRequest) {
        if request.hasKeyboardOcclusion {
            keyboardOcclusionEnded = false
            if keyboardRangeCleanupAnimationActive {
                cancelActiveAnimation(notifyCompletion: false)
            }
            pendingKeyboardRangeCleanup = false
        }
        // A user-owned scroll gesture cancels reveal intent. Keyboard avoidance
        // is a one-shot response to focus/occlusion changes, not a persistent
        // constraint that keeps a focused editor pinned inside the viewport.
        if isDragging || isTracking || isDecelerating {
            return
        }

        if !request.hasKeyboardOcclusion {
            clearKeyboardRangeWhenHidden()
        }

        let current = scrollDirection == 0 ? Double(contentOffset.y) : Double(contentOffset.x)
        let viewportExtent = scrollDirection == 0 ? Double(bounds.height) : Double(bounds.width)
        let insetStart = scrollDirection == 0
            ? Double(request.viewportInsets.top)
            : Double(request.viewportInsets.left)
        let insetEnd = scrollDirection == 0
            ? Double(request.viewportInsets.bottom)
            : Double(request.viewportInsets.right)
        let targetStart = scrollDirection == 0
            ? Double(request.descendantRect.minY) - request.scrollPadding.top
            : Double(request.descendantRect.minX) - request.scrollPadding.left
        let targetEnd = scrollDirection == 0
            ? Double(request.descendantRect.maxY) + request.scrollPadding.bottom
            : Double(request.descendantRect.maxX) + request.scrollPadding.right
        let visibleStart = current + insetStart
        let visibleEnd = current + viewportExtent - insetEnd

        var desired = current
        if targetStart < visibleStart {
            desired = targetStart - insetStart
        } else if targetEnd > visibleEnd {
            desired = targetEnd - (viewportExtent - insetEnd)
        } else {
            // Minimum-scroll invariant: an already-visible target causes no
            // range, offset, or animation side effect.
            return
        }

        let normalMax = normalPhysicalMax()
        if request.hasKeyboardOcclusion && desired > normalMax {
            keyboardExtraEndRange = max(keyboardExtraEndRange, desired - normalMax)
            applyEffectiveContentSize()
        }
        desired = max(0.0, min(desired, maxLogicalOffset()))
        if abs(desired - current) <= 0.000001 { return }

        let target = scrollDirection == 0
            ? CGPoint(x: contentOffset.x, y: CGFloat(desired))
            : CGPoint(x: CGFloat(desired), y: contentOffset.y)
        cancelActiveAnimation(notifyCompletion: true)
        suppressEnsureVisibleScrollDispatch = true
        ensureVisibleAnimationActive = request.animated && request.durationMicros > 0
        if ensureVisibleAnimationActive {
            animator?.start(
                from: contentOffset,
                to: target,
                durationMicros: request.durationMicros,
                curveId: request.curveId
            )
        } else {
            setContentOffset(target, animated: false)
            suppressEnsureVisibleScrollDispatch = false
            currentLogical = currentLogicalOffset()
        }
    }

    /// Starts releasing the temporary keyboard-only scroll range in step with
    /// the platform keyboard dismissal instead of snapping immediately back to
    /// the normal content extent. The extra range stays alive until the native
    /// offset reaches the normal range, so shrinking contentSize cannot clamp
    /// the scroll view underneath the keyboard animation.
    public func beginKeyboardRangeCleanup(durationMicros: UInt32, curveId: UInt8) {
        keyboardRangeCleanupDurationMicros = durationMicros
        keyboardRangeCleanupCurveId = curveId
        pendingKeyboardRangeCleanup = true
        startKeyboardRangeCleanupIfPossible()
    }

    public func clearKeyboardRangeWhenHidden(animated: Bool = false) {
        keyboardOcclusionEnded = true

        // Once UIKit says the keyboard is actually gone, its temporary range
        // must stop being real scrollable content immediately. If the user's
        // finger or native inertia still owns the viewport, preserve the exact
        // physical offset while shrinking contentSize. That turns any portion
        // beyond the normal maximum into ordinary UIScrollView overscroll, so
        // native bounce physics can settle it without a snap and without a
        // second fast drag being able to scroll through keyboard-only space.
        if isDragging || isTracking || isDecelerating {
            retireKeyboardRangePreservingPhysicalOffset()
            return
        }

        if keyboardRangeCleanupAnimationActive {
            return
        }
        if animated {
            pendingKeyboardRangeCleanup = true
            startKeyboardRangeCleanupIfPossible()
            return
        }
        finalizeKeyboardRangeCleanup()
    }

    private func retireKeyboardRangePreservingPhysicalOffset() {
        pendingKeyboardRangeCleanup = false
        keyboardRangeCleanupAnimationActive = false
        guard keyboardExtraEndRange != 0 else {
            suppressEnsureVisibleScrollDispatch = false
            return
        }

        let physicalOffset = contentOffset
        suppressEnsureVisibleScrollDispatch = true
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()

        // UIKit is allowed to adjust contentOffset when contentSize changes.
        // Restore the gesture-owned physical position without clamping it to
        // the new maximum; offsets beyond that maximum are now native bounce.
        if contentOffset != physicalOffset {
            setContentOffset(physicalOffset, animated: false)
        }
        currentLogical = currentLogicalOffset()
        suppressEnsureVisibleScrollDispatch = false
    }

    private func startKeyboardRangeCleanupIfPossible() {
        guard pendingKeyboardRangeCleanup, keyboardExtraEndRange != 0 else {
            pendingKeyboardRangeCleanup = false
            return
        }
        guard !isDragging, !isTracking else { return }

        let current = scrollDirection == 0 ? Double(contentOffset.y) : Double(contentOffset.x)
        let targetValue = max(0.0, min(current, normalPhysicalMax()))
        guard abs(targetValue - current) > 0.000001 else {
            finalizeKeyboardRangeCleanup()
            return
        }

        cancelActiveAnimation(notifyCompletion: true)
        pendingKeyboardRangeCleanup = false
        suppressEnsureVisibleScrollDispatch = true

        // A fast interactive keyboard dismissal can leave UIScrollView
        // decelerating inside the temporary keyboard-only range after the
        // finger is up. Stop that inertia at its current physical position
        // before starting our range-retirement animation. Otherwise momentum
        // can continue further into the extra range and reveal blank space.
        if isDecelerating {
            setContentOffset(contentOffset, animated: false)
        }

        keyboardRangeCleanupAnimationActive = true
        let target = scrollDirection == 0
            ? CGPoint(x: contentOffset.x, y: CGFloat(targetValue))
            : CGPoint(x: CGFloat(targetValue), y: contentOffset.y)
        animator?.start(
            from: contentOffset,
            to: target,
            durationMicros: keyboardRangeCleanupDurationMicros,
            curveId: keyboardRangeCleanupCurveId
        )
    }

    private func finalizeKeyboardRangeCleanup() {
        pendingKeyboardRangeCleanup = false
        keyboardRangeCleanupAnimationActive = false
        guard keyboardExtraEndRange != 0 else {
            suppressEnsureVisibleScrollDispatch = false
            return
        }
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()
        currentLogical = currentLogicalOffset()
        suppressEnsureVisibleScrollDispatch = false
        applyCurrentLogicalOffset()
    }

    private func finishDeferredKeyboardWork() {
        if pendingKeyboardRangeCleanup {
            startKeyboardRangeCleanupIfPossible()
            return
        }
    }

    public func jumpTo(logicalOffset: Double, animated: Bool, durationMicros: UInt32 = 0, curveId: UInt8 = 0) {
        cancelActiveAnimation(notifyCompletion: false)
        let maxLogical = maxLogicalOffset()
        let clampedLogical = max(0.0, min(logicalOffset, maxLogical))
        currentLogical = clampedLogical
        let target = physicalOffset(from: clampedLogical)

        if animated && durationMicros > 0 {
            if contentOffset == target {
                flushPendingScrollDispatch()
                onScrollAnimationEnd?(currentLogical)
                return
            }
            animator?.start(from: contentOffset, to: target, durationMicros: durationMicros, curveId: curveId)
        } else {
            setContentOffset(target, animated: false)
            if animated {
                flushPendingScrollDispatch()
                onScrollAnimationEnd?(currentLogicalOffset())
            }
        }
    }

    public func cancelActiveAnimation(notifyCompletion: Bool = false) {
        guard animator?.cancel() == true else {
            return
        }
        currentLogical = currentLogicalOffset()
        let wasEnsureVisible = ensureVisibleAnimationActive
        let wasKeyboardRangeCleanup = keyboardRangeCleanupAnimationActive
        ensureVisibleAnimationActive = false
        keyboardRangeCleanupAnimationActive = false
        suppressEnsureVisibleScrollDispatch = false
        if wasKeyboardRangeCleanup {
            if keyboardOcclusionEnded {
                retireKeyboardRangePreservingPhysicalOffset()
            } else {
                pendingKeyboardRangeCleanup = keyboardExtraEndRange != 0
            }
        }
        if notifyCompletion && !wasEnsureVisible && !wasKeyboardRangeCleanup {
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    fileprivate func finishAnimation() {
        currentLogical = currentLogicalOffset()
        if keyboardRangeCleanupAnimationActive {
            finalizeKeyboardRangeCleanup()
        } else if ensureVisibleAnimationActive {
            ensureVisibleAnimationActive = false
            suppressEnsureVisibleScrollDispatch = false
        } else {
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if statusBarScrollToTopActive {
            endStatusBarScrollToTop()
        }
        cancelActiveAnimation(notifyCompletion: true)
        super.touchesBegan(touches, with: event)
    }

    public func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        pendingPreparedLogicalOffset = nil
        // UIKit may omit completion when there is no distance to animate.
        // Status-bar scrolling is vertical, independent of list axis or reversal.
        // Fractional chrome insets can leave a resting offset within half a pixel.
        let top = -adjustedContentInset.top
        let tolerance = 0.5 / traitCollection.displayScale
        statusBarScrollToTopActive = contentOffset.y > top + tolerance
        return true
    }

    public func scrollViewDidScrollToTop(_ scrollView: UIScrollView) {
        endStatusBarScrollToTop()
    }

    // End ownership without releasing a destination retained before the tap.
    // Preparation continues through ordinary coalesced native scroll events.
    fileprivate func endStatusBarScrollToTop() {
        statusBarScrollToTopActive = false
        pendingPreparedLogicalOffset = nil
        currentLogical = currentLogicalOffset()
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        endStatusBarScrollToTop()
        cancelActiveAnimation(notifyCompletion: true)
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { finishDeferredKeyboardWork() }
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        finishDeferredKeyboardWork()
    }

    public func maxLogicalOffset() -> Double {
        if scrollDirection == 0 {
            return max(0.0, Double(contentSize.height - bounds.height + adjustedContentInset.top + adjustedContentInset.bottom))
        } else {
            return max(0.0, Double(contentSize.width - bounds.width + adjustedContentInset.left + adjustedContentInset.right))
        }
    }

    private func applyCorrection(to target: Double) {
        // UIKit owns the offset during status-bar scroll-to-top: the batch's
        // content change applies, the physical offset is left to UIKit.
        guard !statusBarScrollToTopActive else {
            currentLogical = currentLogicalOffset()
            return
        }
        currentLogical = max(0.0, min(target, maxLogicalOffset()))
        let offset = physicalOffset(from: currentLogical)
        guard contentOffset != offset else { return }
        // Assigning contentOffset keeps UIKit's deceleration;
        // setContentOffset(_:animated:) would end it (ADR-0018 momentum probe).
        applyHostMapping { contentOffset = offset }
    }

    public func applyCurrentLogicalOffset() {
        // UIKit owns the physical position during status-bar scroll-to-top, touch,
        // and deceleration, including inset changes from collapsing navigation chrome.
        // A geometry/preparation batch must adopt that position, not replay the
        // logical value measured against the previous inset or extent.
        if statusBarScrollToTopActive || isTracking || isDragging || isDecelerating {
            currentLogical = currentLogicalOffset()
            return
        }

        let maxLogical = maxLogicalOffset()
        currentLogical = max(0.0, min(currentLogical, maxLogical))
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
        guard !statusBarScrollToTopActive else { return }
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

    #if canImport(UIKit)
    public override func layoutSubviews() {
        super.layoutSubviews()
        // UIScrollView may lay out while contentOffset changes during an active
        // native gesture. Reapplying currentLogical on every layout pass can
        // fight the user's physical scroll. Only remap when viewport size
        // changes, which is when logical/physical bounds actually change.
        if bounds.size != lastViewportSize {
            lastViewportSize = bounds.size
            if hostBatchDepth == 0 {
                applyCurrentLogicalOffset()
            }
        }

        // UIKit owns the animation. Preparation follows the physical bounds,
        // including the area underneath translucent navigation chrome. It never
        // moves the viewport or admits the synchronous path for touch scrolling.
        if statusBarScrollToTopActive && hostBatchDepth == 0,
           let prepare = prepareVisibleRange {
            let vertical = scrollDirection == 0
            let extent = Double(vertical ? contentSize.height : contentSize.width)
            let position = Double(vertical ? contentOffset.y : contentOffset.x)
            let viewport = Double(vertical ? bounds.height : bounds.width)
            var start = max(0, min(extent, position))
            var end = max(start, min(extent, position + viewport))
            let reversed = vertical ? isReverse : (textDirection == 0 ? !isReverse : isReverse)
            if reversed {
                (start, end) = (extent - end, extent - start)
            }
            currentLogical = currentLogicalOffset()
            dispatchScrollCoalesced(currentLogical, deferred: true)
            _ = prepare(currentLogical, Double(bounds.width), Double(bounds.height), start, end)
            // Replace any older queued sample after the acknowledged layout.
            // Listener delivery stays on the existing coalesced event path.
            currentLogical = currentLogicalOffset()
            dispatchScrollCoalesced(currentLogical, deferred: true)
        }
    }
    #endif

    public func physicalOffset(from logicalOffset: Double) -> CGPoint {
        let maximum = maxLogicalOffset()
        let clamped = max(0.0, min(logicalOffset, maximum))
        let inset = adjustedContentInset
        if scrollDirection == 0 {
            let y = (isReverse ? maximum - clamped : clamped) - Double(inset.top)
            return CGPoint(x: -inset.left, y: CGFloat(y))
        }

        let reversed = textDirection == 0 ? !isReverse : isReverse
        let x = (reversed ? maximum - clamped : clamped) - Double(inset.left)
        return CGPoint(x: CGFloat(x), y: -inset.top)
    }

    public func currentLogicalOffset() -> Double {
        let maximum = maxLogicalOffset()
        let position = scrollDirection == 0
            ? Double(contentOffset.y + adjustedContentInset.top)
            : Double(contentOffset.x + adjustedContentInset.left)
        let clamped = max(0.0, min(position, maximum))
        let reversed = scrollDirection == 0
            ? isReverse : (textDirection == 0 ? !isReverse : isReverse)
        return reversed ? maximum - clamped : clamped
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if applyingPreparedGate || applyingHostMapping { return }

        let requested = currentLogicalOffset()
        if suppressEnsureVisibleScrollDispatch {
            currentLogical = requested
            return
        }
        let (lower, upper) = preparedBounds()
        if !statusBarScrollToTopActive && hostBatchDepth == 0 && (requested < lower || requested > upper) {
            // The physical viewport has outrun the children committed by Dart.
            // Keep UIKit on the nearest fully-backed offset, but report the real
            // requested destination. Dart prepares that destination on the next
            // platform-frame flush; endHostBatchUpdate then releases it.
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
        if !suppressEnsureVisibleScrollDispatch {
            dispatchScrollCoalesced(requested)
        }
    }
}
#else
// Non-UIKit stub types for compilation and unit testing on macOS.
private final class NativelyRuntimeFrameScheduler {
    private var generation: UInt64 = 0
    private var scheduled = false

    func request(_ callback: @escaping () -> Void) {
        guard !scheduled else { return }
        scheduled = true
        generation &+= 1
        let expected = generation
        DispatchQueue.main.async { [weak self] in
            guard let self, self.scheduled, self.generation == expected else { return }
            self.scheduled = false
            callback()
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
public final class NativelyIosHost: NSObject {
    #if canImport(UIKit)
    var pageNavigators: [UInt64: NativelyPageNavigation] = [:]
    private var retiredNavigators: [UInt64: (command: NativelyNavigationCommand, released: [UInt64])] = [:]

    func rememberNavigatorRetirement(_ command: NativelyNavigationCommand, released: [UInt64]) {
        retiredNavigators[command.identity.navigator] = (command, released)
    }

    func emitNavigatorReleased(_ identity: NativelyNavigationIdentity, released: [UInt64]) {
        guard let data = try? NativelyNavigationEvents.navigatorReleased(identity, presentations: released) else { return }
        "navigation".withCString { name in data.withUnsafeBytes { bytes in
            eventDispatcher?(identity.navigator, name, bytes.bindMemory(to: UInt8.self).baseAddress, UInt64(bytes.count))
        } }
    }
    #endif
    private static let epochLock = NSLock()
    private static var lastEpoch: UInt64 = 0
    private static func allocateEpoch() -> UInt64 {
        epochLock.lock()
        defer { epochLock.unlock() }
        guard lastEpoch < UInt64(Int64.max) else { return 0 }
        lastEpoch += 1
        return lastEpoch
    }
    public private(set) var navigationEpoch = NativelyIosHost.allocateEpoch()
    public static let shared = NativelyIosHost()

    private let runtimeFrameScheduler = NativelyRuntimeFrameScheduler()

    private enum PlatformNode {
        case view(UIView)
        #if canImport(UIKit)
        case item(UIBarButtonItem)
        case appBar(UINavigationItem)
        #endif
    }

    /// One authoritative registry; view-only clients receive a filtered projection.
    private var platformNodes: [UInt64: PlatformNode] = [:]
    public var registry: [UInt64: UIView] {
        platformNodes.compactMapValues { node in
            if case .view(let view) = node { return view }
            return nil
        }
    }

    /// Direct view lookup without allocating the diagnostic registry projection.
    public func nativeView(_ id: UInt64) -> UIView? {
        if case .view(let view)? = platformNodes[id] { return view }
        return nil
    }

    #if canImport(UIKit)
    public func nativeItem(_ id: UInt64) -> UIBarButtonItem? {
        if case .item(let item)? = platformNodes[id] { return item }
        return nil
    }
    public func nativeAppBar(_ id: UInt64) -> UINavigationItem? {
        if case .appBar(let item)? = platformNodes[id] { return item }
        return nil
    }
    #endif

    /// Number of platform views allocated during the most recent committed
    /// mutation batch. Recycled views do not contribute to this count.
    public private(set) var lastMutationBatchCreatedViewCount: Int = 0

    /// Number of platform views rebound from transaction-local recycling during
    /// the most recent committed mutation batch.
    public private(set) var lastMutationBatchReusedViewCount: Int = 0

    /// Last logical context action received. UIKit owns context completion and
    /// exposes no public commit/cancel API, so this is intentionally diagnostic.
    public private(set) var lastAutofillContextAction: String?

    private struct RecyclableViewDefaults {
        let isHidden: Bool
        let alpha: CGFloat
        let backgroundColor: UIColor?
        let isUserInteractionEnabled: Bool
        let clipsToBounds: Bool
        let textColor: UIColor?
    }

    private var recyclableViewDefaults: [ObjectIdentifier: RecyclableViewDefaults] = [:]

    #if canImport(UIKit)
    /// Supplied by the application host, never discovered through the responder chain.
    public private(set) weak var presentationController: UIViewController?

    public func setPresentationController(_ controller: UIViewController?) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard pageNavigators.isEmpty || presentationController === controller else {
            return .invalidNavigation
        }
        presentationController = controller
        return .ok
    }
    #endif

    /// Externally owned platform container root view, held weakly.
    public weak var rootView: UIView? {
        didSet {
            #if canImport(UIKit)
            disposeEnvironmentObservers()
            #endif
            if let id = mountedContentRoot, let view = nativeView(id), let rootView {
                rootView.addSubview(view)
            }
            _ = updateEnvironment(forceMeasurementContext: true)
        }
    }

    /// Cached environment snapshot to deduplicate redundant updates.
    public private(set) var lastEnvironmentSnapshot: NativelyEnvironmentSnapshot?

    #if canImport(UIKit)
    private var keyboardFrameInScreen: CGRect?
    private var environmentObservers: [NSObjectProtocol] = []
    #endif

    /// Samples the current platform environment metrics from the active root view.
    public func sampleEnvironment() -> NativelyEnvironmentSnapshot {
        #if canImport(UIKit)
        ensureEnvironmentObservers()
        #endif
        guard let rootView else {
            return NativelyEnvironmentSnapshot(
                logicalWidth: 0,
                logicalHeight: 0,
                devicePixelRatio: 2.0,
                orientation: 0,
                textDirection: 1
            )
        }
        return sampleEnvironment(in: rootView)
    }

    /// Samples a measured presentation container without changing the application
    /// root or its deduplication cache. Keyboard geometry is converted into this
    /// container's coordinates, including for a sheet smaller than the window.
    func sampleEnvironment(in rootView: UIView) -> NativelyEnvironmentSnapshot {
        let bounds = rootView.bounds
        let width = Double(bounds.width)
        let height = Double(bounds.height)
        let scale: Double
        #if canImport(UIKit)
        scale = Double(rootView.window?.screen.scale ?? UIScreen.main.scale)
        #else
        scale = Double(rootView.window?.screen.scale ?? UIScreen.main.scale)
        #endif

        let safeInsets = rootView.safeAreaInsets
        let vpLeft = Double(safeInsets.left)
        let vpTop = Double(safeInsets.top)
        let vpRight = Double(safeInsets.right)
        let vpBottom = Double(safeInsets.bottom)

        var viLeft = 0.0
        var viTop = 0.0
        var viRight = 0.0
        var viBottom = 0.0
        var textScaleFactor = 1.0

        #if canImport(UIKit)
        if let keyboardFrameInScreen {
            let keyboardFrame = rootView.convert(keyboardFrameInScreen, from: nil)
            let intersection = rootView.bounds.intersection(keyboardFrame)
            if !intersection.isNull && !intersection.isEmpty {
                let epsilon: CGFloat = 0.5
                let coversFullWidth =
                    intersection.minX <= rootView.bounds.minX + epsilon &&
                    intersection.maxX >= rootView.bounds.maxX - epsilon
                let coversFullHeight =
                    intersection.minY <= rootView.bounds.minY + epsilon &&
                    intersection.maxY >= rootView.bounds.maxY - epsilon

                // Edge insets represent complete obscuration extending inward
                // from an edge. A normal bottom keyboard spans the full width,
                // so it contributes only a bottom inset rather than also
                // looking like left/right obstruction.
                if coversFullHeight &&
                    abs(intersection.minX - rootView.bounds.minX) <= epsilon {
                    viLeft = Double(intersection.maxX - rootView.bounds.minX)
                }
                if coversFullWidth &&
                    abs(intersection.minY - rootView.bounds.minY) <= epsilon {
                    viTop = Double(intersection.maxY - rootView.bounds.minY)
                }
                if coversFullHeight &&
                    abs(intersection.maxX - rootView.bounds.maxX) <= epsilon {
                    viRight = Double(rootView.bounds.maxX - intersection.minX)
                }
                if coversFullWidth &&
                    abs(intersection.maxY - rootView.bounds.maxY) <= epsilon {
                    viBottom = Double(rootView.bounds.maxY - intersection.minY)
                }
            }
        }
        let referenceFontSize: CGFloat = 14.0
        let scaledReference = UIFontMetrics.default.scaledValue(
            for: referenceFontSize,
            compatibleWith: rootView.traitCollection
        )
        let scaleRatio = scaledReference / referenceFontSize
        if scaleRatio.isFinite && scaleRatio > 0 {
            textScaleFactor = Double(scaleRatio)
        }
        #endif

        let pLeft = max(0, vpLeft - viLeft)
        let pTop = max(0, vpTop - viTop)
        let pRight = max(0, vpRight - viRight)
        let pBottom = max(0, vpBottom - viBottom)

        #if canImport(UIKit)
        let brightness: UInt32 = rootView.traitCollection.userInterfaceStyle == .light ? 1 : 0
        let highContrast = rootView.traitCollection.accessibilityContrast == .high
        let disableAnimations = UIAccessibility.isReduceMotionEnabled
        let appearanceAvailability: UInt32 =
            (rootView.traitCollection.userInterfaceStyle == .unspecified ? 0 : 1) |
            (rootView.traitCollection.accessibilityContrast == .unspecified ? 0 : 2) | 4
        #else
        let brightness: UInt32 = 0
        let highContrast = false
        let disableAnimations = false
        let appearanceAvailability: UInt32 = 0
        #endif

        let orientation: UInt32 = width > height ? 1 : 0
        // Route containers inherit direction that Natively forces on navigation
        // chrome from a route's AppBar. That is output, never environment input:
        // read the host root, which chrome direction does not reach.
        let directionSource = self.rootView ?? rootView
        let textDirection: UInt32 = (directionSource.effectiveUserInterfaceLayoutDirection == .rightToLeft) ? 0 : 1

        return NativelyEnvironmentSnapshot(
            logicalWidth: width,
            logicalHeight: height,
            devicePixelRatio: scale,
            paddingLeft: pLeft,
            paddingTop: pTop,
            paddingRight: pRight,
            paddingBottom: pBottom,
            viewPaddingLeft: vpLeft,
            viewPaddingTop: vpTop,
            viewPaddingRight: vpRight,
            viewPaddingBottom: vpBottom,
            viewInsetsLeft: viLeft,
            viewInsetsTop: viTop,
            viewInsetsRight: viRight,
            viewInsetsBottom: viBottom,
            systemGestureInsetsLeft: 0,
            systemGestureInsetsTop: 0,
            systemGestureInsetsRight: 0,
            systemGestureInsetsBottom: 0,
            textScaleFactor: textScaleFactor,
            orientation: orientation,
            textDirection: textDirection,
            platformBrightness: brightness,
            highContrast: highContrast,
            disableAnimations: disableAnimations,
            appearanceAvailability: appearanceAvailability
        )
    }

    /// Dispatches an environment update event to Dart if metrics have changed.
    @discardableResult
    public func updateEnvironment() -> Bool {
        updateEnvironment(forceMeasurementContext: false)
    }

    @discardableResult
    private func updateEnvironment(forceMeasurementContext: Bool) -> Bool {
        let snapshot = sampleEnvironment()
        #if canImport(UIKit)
        // A search presentation can keep its full-size bounds while keyboard
        // occlusion changes. Its local environment is independent of root
        // geometry and must refresh even when the root snapshot deduplicates.
        for node in platformNodes.values {
            if case .view(let view) = node, let search = view as? NativelyAppBarSearch {
                search.refreshEnvironment()
            }
        }
        #endif
        guard snapshot.logicalWidth > 0, snapshot.logicalHeight > 0 else {
            // Ignore transient unmeasured/detached states and do not cache
            // them, so the next measured environment is still dispatched.
            return false
        }
        if !forceMeasurementContext, let last = lastEnvironmentSnapshot, last == snapshot {
            return false
        }
        lastEnvironmentSnapshot = snapshot
        let bytes = snapshot.encodeRoot()
        bytes.withUnsafeBufferPointer { buf in
            let eventType = "__natively_environment__"
            eventType.withCString { cStr in
                eventDispatcher?(0, cStr, buf.baseAddress, UInt64(buf.count))
            }
        }
        return true
    }

    /// Registered event dispatcher callback pointer into the Dart runtime.
    public var eventDispatcher: NativelyEventDispatcher?

    private let decoder = NativelyWireDecoder()
    private var childrenMap: [UInt64: [UInt64]] = [:]
    private var configuredButtonProperties: [UInt64: [String: NativelyValue]] = [:]
    private var nodeParents: [UInt64: UInt64] = [:]
    private var recognizers: [EventKey: UIGestureRecognizer] = [:]
    private var registeredEvents = Set<EventKey>()
    private var mountedContentRoot: UInt64?

    #if canImport(UIKit)
    /// A local admission barrier. UIKit keeps delivering an already accepted
    /// touch to its original view; only later hit tests can select this view.
    private final class PublicationHitShield: UIView {
        weak var heldView: UIView?

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            guard let heldView, heldView.superview === superview else { return false }
            return heldView.point(inside: convert(point, to: heldView), with: event)
        }
    }
    #endif

    #if canImport(UIKit)
    private struct SearchResultsReleaseProof {
        let owner: NativelyAppBarSearch
        let release: NativelyAppBarSearch.ResultsRelease
        let root: UIView
        let old: UIView
        let nodes: [UInt64: UIView]
        let parents: [UInt64: UInt64]
        let children: [UInt64: [UInt64]]
        let rootChildren: [UInt64]
    }
    #endif

    private struct PublicationHold {
        let command: NativelyPublicationOpen
        let oldView: UIView?
        let boundaryView: UIView
        let childOwner: UIView
        let publishedIndex: Int
        let shield: UIView?
        let exits: [UInt64: PublicationExitHold]
        #if canImport(UIKit)
        var resultsRelease: SearchResultsReleaseProof? = nil
        #endif
    }

    private struct PublicationExitHold {
        let view: UIView
        let parent: UIView
        let shield: UIView
        let accessibilityElementsHidden: Bool
    }

    private struct PublicationStageState {
        let command: NativelyPublicationStage
        let compartment: UIView?
        let candidate: UIView?
        let expectedFrame: CGRect?
        let appliedMutations: [NativelyCommand]
        var drawableEvidence: PublicationDrawableEvidence?
    }

    private struct PublicationDrawableEvidence {
        let windowId: ObjectIdentifier
        let boundaryFrame: CGRect
        let boundaryBounds: CGRect
        let boundarySafeArea: UIEdgeInsets
        #if canImport(UIKit)
        let boundaryTraits: UITraitCollection
        #endif
        let layoutDirection: UIUserInterfaceLayoutDirection
        let clipsToBounds: Bool
        #if canImport(UIKit)
        let routeTraits: [UITraitCollection]
        #endif
    }

    private var publicationHolds: [UInt64: PublicationHold] = [:]
    private var publicationStages: [UInt64: PublicationStageState] = [:]
    private struct PublicationTerminal {
        let open: NativelyPublicationOpen
        let revision: UInt64
        let phase: UInt8
        let error: Int32
        let abort: NativelyPublicationAbort?
    }

    private struct PublicationKey: Hashable {
        let boundary: UInt64
        let publication: UInt64
    }

    private var publicationTerminals: [PublicationKey: PublicationTerminal] = [:]
    private var publicationDependencies: [PublicationKey: PublicationKey] = [:]
    private var stagedPublicationRequests: [PublicationKey: [UInt64: NativelyPublicationStage]] = [:]
    private var pendingPublicationReleases: Set<UInt64> = []
    private var stagedNodeOwners: [UInt64: UInt64] = [:]
    private var lastPublicationIds: [UInt64: UInt64] = [:]
    private var publishedGenerations: [UInt64: UInt64] = [:]
    private var publishedRequests: [UInt64: [UInt64: NativelyPublicationPublish]] = [:]

    private func publicationKey(_ identity: NativelyPublicationIdentity) -> PublicationKey {
        PublicationKey(boundary: identity.boundaryNodeId, publication: identity.publicationId)
    }

    private func emitPublicationEvent(_ data: Data, boundary: UInt64) {
        "publication".withCString { name in data.withUnsafeBytes { bytes in
            eventDispatcher?(boundary, name, bytes.bindMemory(to: UInt8.self).baseAddress,
                             UInt64(bytes.count))
        } }
    }

    /// A native event may finish after logical retirement, but it cannot
    /// regain application authority through the retired projection.
    func isPublicationHeldNode(_ nodeId: UInt64) -> Bool {
        var current: UInt64? = nodeId
        while let id = current {
            if publicationHolds.values.contains(where: { ($0.command.oldRootId == id || $0.command.additionalExitRootIds.contains(id)) }) {
                return true
            }
            current = nodeParents[id]
        }
        return false
    }

    func isStagedPublicationNode(_ nodeId: UInt64) -> Bool {
        var current: UInt64? = nodeId
        while let id = current {
            if stagedNodeOwners[id] != nil { return true }
            current = nodeParents[id]
        }
        return false
    }

    /// Gate A's local UIKit hold. The shield wins only new hit tests; it does
    /// not disable an old view that UIKit has already chosen for a touch.
    #if canImport(UIKit)
    private func searchResultsReleaseProof(
        _ command: NativelyPublicationOpen
    ) -> SearchResultsReleaseProof? {
        guard command.scopeKind == 0, command.identity.candidateRootId == 0,
              command.additionalExitRootIds.isEmpty,
              let root = nativeView(command.identity.boundaryNodeId),
              let old = nativeView(command.oldRootId),
              type(of: old) == UIView.self,
              root.bounds.width > 0, root.bounds.height > 0 else { return nil }
        let owners = platformNodes.keys.compactMap { nativeView($0) as? NativelyAppBarSearch }
            .filter { $0.resultsRoot === root }
        guard owners.count == 1, let owner = owners.first,
              let release = owner.releaseFor(root, old: old) else { return nil }
        var views: [UInt64: UIView] = [:]
        var parents: [UInt64: UInt64] = [:]
        var children: [UInt64: [UInt64]] = [:]
        func collect(_ id: UInt64) -> Bool {
            guard views[id] == nil, let view = nativeView(id),
                  let parent = nodeParents[id], stagedNodeOwners[id] == nil,
                  pageNavigators[id] == nil, !(view is NativelyAppBarSearch) else { return false }
            views[id] = view
            parents[id] = parent
            children[id] = childrenMap[id] ?? []
            return (children[id] ?? []).allSatisfy(collect)
        }
        guard collect(command.oldRootId) else { return nil }
        return SearchResultsReleaseProof(owner: owner, release: release, root: root,
                                         old: old, nodes: views, parents: parents, children: children,
                                         rootChildren: childrenMap[command.identity.boundaryNodeId] ?? [])
    }

    private func validSearchResultsRelease(_ hold: PublicationHold) -> Bool {
        guard let proof = hold.resultsRelease,
              hold.command.identity.candidateRootId == 0,
              hold.command.additionalExitRootIds.isEmpty,
              nativeView(hold.command.identity.boundaryNodeId) === proof.root,
              hold.boundaryView === proof.root, hold.oldView === proof.old,
              proof.root.bounds.width > 0, proof.root.bounds.height > 0,
              proof.owner.ownsRelease(proof.release, root: proof.root, old: proof.old),
              platformNodes.keys.contains(where: { nativeView($0) === proof.owner }),
              proof.old.superview === proof.root,
              (childrenMap[hold.command.identity.boundaryNodeId] ?? []) == proof.rootChildren,
              nodeParents[hold.command.oldRootId] == hold.command.identity.boundaryNodeId else { return false }
        return proof.nodes.allSatisfy { id, view in
            nativeView(id) === view && nodeParents[id] == proof.parents[id] &&
                (childrenMap[id] ?? []) == proof.children[id]
        }
    }

    private func isSearchResultsReleaseReady(_ state: PublicationStageState) -> Bool {
        guard let hold = publicationHolds[state.command.identity.boundaryNodeId],
              hold.command.identity == state.command.identity,
              state.command.mutations.isEmpty, state.command.requirements.isEmpty,
              state.candidate == nil, state.compartment == nil,
              state.command.identity.expectedPublishedGeneration ==
                (publishedGenerations[state.command.identity.boundaryNodeId] ?? 0) else { return false }
        return validSearchResultsRelease(hold)
    }
    #endif

    @discardableResult
    public func openPublication(
        _ command: NativelyPublicationOpen,
        validateOnly: Bool = false
    ) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard command.additionalExitRootIds.count <= 65535,
              command.additionalExitRootIds.allSatisfy({ $0 > 0 && $0 <= UInt64(Int64.max) && $0 != command.oldRootId }),
              zip(command.additionalExitRootIds, command.additionalExitRootIds.dropFirst()).allSatisfy({ $0 < $1 }),
              command.additionalExitRootIds.isEmpty || (identity.candidateRootId == 0 && command.scopeKind == 0) else {
            return .invalidPublication
        }
        let key = publicationKey(identity)
        if let terminal = publicationTerminals[key] {
            return terminal.open == command ? .ok : .invalidPublication
        }
        if let existing = publicationHolds[identity.boundaryNodeId] {
            if existing.command == command { return .ok }
            let previousKey = publicationKey(existing.command.identity)
            guard let terminal = publicationTerminals[previousKey],
                  (5...7).contains(terminal.phase),
                  command.oldRootId == existing.command.oldRootId,
                  command.scopeKind == existing.command.scopeKind,
                  Set(command.additionalExitRootIds).isSuperset(of: existing.command.additionalExitRootIds),
                  !pendingPublicationReleases.contains(identity.boundaryNodeId) else {
                return .invalidPublication
            }
        }
        guard identity.publicationId > (lastPublicationIds[identity.boundaryNodeId] ?? 0) else {
            return .invalidPublication
        }
        guard identity.expectedPublishedGeneration == (publishedGenerations[identity.boundaryNodeId] ?? 0) else {
            return .publicationBaselineMismatch
        }
        guard command.scopeKind == 0, identity.boundaryNodeId != 0,
              command.oldRootId != identity.candidateRootId,
              let boundary = nativeView(identity.boundaryNodeId),
              identity.candidateRootId == 0 || nativeView(identity.candidateRootId) == nil else {
            return .publicationScopeMismatch
        }

        // Use the same existing content owner as canonical scroll insertion.
        // Nonzero-candidate publication retains its existing admission.
        let childOwner: UIView
        if let scroll = boundary as? NativelyScrollView {
            guard identity.candidateRootId == 0 else { return .publicationScopeMismatch }
            childOwner = scroll.contentContainer
        } else {
            childOwner = boundary
        }
        let old = command.oldRootId == 0 ? nil : nativeView(command.oldRootId)
        let logicalIndex: Int
        if let old {
            guard nodeParents[command.oldRootId] == identity.boundaryNodeId,
                  old.superview === childOwner,
                  let index = childrenMap[identity.boundaryNodeId]?.firstIndex(of: command.oldRootId),
                  childOwner.subviews.firstIndex(of: old) == index else {
                return .publicationScopeMismatch
            }
            logicalIndex = index
        } else {
            guard command.oldRootId == 0, identity.candidateRootId != 0 else {
                return .publicationScopeMismatch
            }
            logicalIndex = childrenMap[identity.boundaryNodeId]?.count ?? 0
        }
        let resultsRelease = searchResultsReleaseProof(command)
        if resultsRelease == nil {
            guard let window = boundary.window,
                  let scene = window.windowScene,
                  scene.activationState == .foregroundActive,
                  boundary.bounds.width > 0, boundary.bounds.height > 0 else {
                return .publicationPlatformUnavailable
            }
        }

        if let old, old.bounds.width <= 0 || old.bounds.height <= 0 ||
            old.isHidden || old.alpha < 0.01 {
            return .publicationPlatformUnavailable
        }

        let exitRoots = Set(command.additionalExitRootIds)
        var exitIds = Set<UInt64>()
        func isDescendant(_ node: UInt64, of ancestor: UInt64) -> Bool {
            var current: UInt64? = node
            while let id = current {
                if id == ancestor { return true }
                current = nodeParents[id]
            }
            return false
        }
        if publicationHolds.values.contains(where: { other in
            other.command.identity.boundaryNodeId != identity.boundaryNodeId &&
                ([other.command.oldRootId] + other.command.additionalExitRootIds).contains {
                    $0 != 0 && isDescendant(identity.boundaryNodeId, of: $0)
                }
        }) { return .publicationScopeMismatch }
        let routeRoots = Set(pageNavigators.values.flatMap { $0.ownedRoots })
        func ordinaryExit(_ id: UInt64) -> Bool {
            guard exitIds.insert(id).inserted, let view = nativeView(id),
                  stagedNodeOwners[id] == nil, pageNavigators[id] == nil, !routeRoots.contains(id),
                  !(view is NativelyScrollView), !(view is NativelyAppBarSearch),
                  !registeredEvents.contains(where: { $0.nodeId == id && ["navigation", "publication"].contains($0.eventType) }),
                  !publicationHolds.values.contains(where: {
                      $0.command.identity.boundaryNodeId != identity.boundaryNodeId &&
                      (isDescendant(id, of: $0.command.identity.boundaryNodeId) ||
                       isDescendant($0.command.identity.boundaryNodeId, of: id))
                  }) else { return false }
            if case .appBar = platformNodes[id] { return false }
            return (childrenMap[id] ?? []).allSatisfy(ordinaryExit)
        }
        for root in command.additionalExitRootIds {
            var ancestor = nodeParents[root]
            while let id = ancestor, id != identity.boundaryNodeId {
                if stagedNodeOwners[id] != nil || pageNavigators[id] != nil || routeRoots.contains(id) ||
                    nativeView(id) is NativelyAppBarSearch ||
                    registeredEvents.contains(where: { $0.nodeId == id && ["navigation", "publication"].contains($0.eventType) }) {
                    return .publicationScopeMismatch
                }
                ancestor = nodeParents[id]
            }
            guard let parentId = nodeParents[root], parentId != identity.boundaryNodeId,
                  let scroll = nativeView(parentId) as? NativelyScrollView,
                  let view = nativeView(root), view.superview === scroll.contentContainer,
                  isDescendant(parentId, of: identity.boundaryNodeId),
                  !isDescendant(root, of: command.oldRootId), !isDescendant(command.oldRootId, of: root),
                  !exitRoots.contains(where: { $0 != root && isDescendant(root, of: $0) }),
                  ordinaryExit(root) else { return .publicationScopeMismatch }
        }
        for id in exitIds {
            guard let view = nativeView(id) else { return .publicationScopeMismatch }
            #if canImport(UIKit)
            if let control = view as? UIControl, control.isTracking || control.isHighlighted {
                return .publicationPlatformUnavailable
            }
            #endif
            if view.isFirstResponder ||
                (view as? NativelyTextField)?.ownsNativeEditingLifecycle == true ||
                (view as? NativelyTextView)?.ownsNativeEditingLifecycle == true {
                return .publicationPlatformUnavailable
            }
        }

        if validateOnly { return .ok }

        func holdExits(_ previous: [UInt64: PublicationExitHold] = [:]) -> [UInt64: PublicationExitHold] {
            var exits = previous
            for id in command.additionalExitRootIds where exits[id] == nil {
                let view = nativeView(id)!
                let parent = view.superview!
                let shield = PublicationHitShield(frame: parent.bounds)
                shield.heldView = view
                shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                shield.isAccessibilityElement = false
                shield.accessibilityElementsHidden = true
                parent.insertSubview(shield, aboveSubview: view)
                exits[id] = PublicationExitHold(view: view, parent: parent, shield: shield,
                                               accessibilityElementsHidden: view.accessibilityElementsHidden)
                view.accessibilityElementsHidden = true
            }
            return exits
        }

        if let existing = publicationHolds[identity.boundaryNodeId] {
            publicationHolds[identity.boundaryNodeId] = PublicationHold(
                command: command, oldView: existing.oldView,
                boundaryView: existing.boundaryView, childOwner: existing.childOwner, publishedIndex: existing.publishedIndex,
                shield: existing.shield, exits: holdExits(existing.exits),
                resultsRelease: existing.resultsRelease ?? resultsRelease
            )
            lastPublicationIds[identity.boundaryNodeId] = identity.publicationId
            if let ancestorBoundary = stagedNodeOwners[identity.boundaryNodeId],
               let ancestor = publicationHolds[ancestorBoundary]?.command.identity {
                publicationDependencies[key] = publicationKey(ancestor)
            }
            return .ok
        }

        var shield: PublicationHitShield?
        if let old {
            let hitShield = PublicationHitShield(frame: childOwner.bounds)
            hitShield.heldView = old
            hitShield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            hitShield.backgroundColor = .clear
            hitShield.isUserInteractionEnabled = true
            hitShield.isAccessibilityElement = false
            hitShield.accessibilityElementsHidden = true
            childOwner.insertSubview(hitShield, aboveSubview: old)
            old.accessibilityElementsHidden = true
            shield = hitShield
        }

        publicationHolds[identity.boundaryNodeId] = PublicationHold(
            command: command,
            oldView: old,
            boundaryView: boundary,
            childOwner: childOwner,
            publishedIndex: logicalIndex,
            shield: shield, exits: holdExits(), resultsRelease: resultsRelease
        )
        lastPublicationIds[identity.boundaryNodeId] = identity.publicationId
        if let ancestorBoundary = stagedNodeOwners[identity.boundaryNodeId],
           let ancestor = publicationHolds[ancestorBoundary]?.command.identity {
            publicationDependencies[key] = publicationKey(ancestor)
        }
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    /// Internal Gate B entry point. The external iOS transport still rejects
    /// ABI-v5 packets until every publication gate is implemented.
    @discardableResult
    public func stagePublication(_ command: NativelyPublicationStage) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        let key = publicationKey(identity)
        if let previous = stagedPublicationRequests[key]?[command.revision] {
            return previous == command ? .ok : .invalidPublication
        }
        if publicationTerminals[key] != nil { return .invalidPublication }
        guard let hold = publicationHolds[identity.boundaryNodeId],
              hold.command.identity == identity else { return .invalidPublication }
        guard identity.expectedPublishedGeneration ==
                (publishedGenerations[identity.boundaryNodeId] ?? 0) else {
            return .publicationBaselineMismatch
        }

        let prior = publicationStages[identity.boundaryNodeId]
        if let prior, command.revision == prior.command.revision {
            return command == prior.command ? .ok : .invalidPublication
        }
        guard command.revision == (prior?.command.revision ?? 0) + 1 else {
            return .invalidPublication
        }
        var previousRequirement: (UInt64, UInt64)?
        for requirement in command.requirements {
            guard requirement.navigatorNodeId > 0,
                  requirement.presentationId > 0,
                  requirement.contentRootId > 0,
                  requirement.metricsGeneration > 0,
                  [requirement.navigatorNodeId, requirement.presentationId,
                   requirement.contentRootId, requirement.metricsGeneration].allSatisfy({ $0 <= UInt64(Int64.max) }) else {
                return .invalidPublication
            }
            let key = (requirement.navigatorNodeId, requirement.presentationId)
            if let previousRequirement,
               key.0 < previousRequirement.0 ||
               (key.0 == previousRequirement.0 && key.1 <= previousRequirement.1) {
                return .invalidPublication
            }
            previousRequirement = key
        }
        if hold.resultsRelease != nil {
            guard validSearchResultsRelease(hold) else { return .publicationScopeMismatch }
        } else {
        guard nativeView(identity.boundaryNodeId) === hold.boundaryView,
              ((hold.boundaryView as? NativelyScrollView)?.contentContainer
                ?? hold.boundaryView) === hold.childOwner,
              let window = hold.boundaryView.window,
              let scene = window.windowScene,
              scene.activationState == .foregroundActive,
              hold.boundaryView.bounds.width > 0,
              hold.boundaryView.bounds.height > 0,
              let root = presentationController?.viewIfLoaded,
              hold.boundaryView === root || hold.boundaryView.isDescendant(of: root) else {
            return .publicationPlatformUnavailable
        }
        }
        if let old = hold.oldView,
           old.superview !== hold.childOwner ||
           hold.shield?.superview !== hold.childOwner {
            return .publicationPlatformUnavailable
        }
        if identity.candidateRootId == 0 {
            guard hold.command.oldRootId != 0, command.requirements.isEmpty,
                  command.mutations.isEmpty else { return .invalidPublication }
            publicationStages[identity.boundaryNodeId] = PublicationStageState(
                command: command, compartment: nil, candidate: nil,
                expectedFrame: nil, appliedMutations: [], drawableEvidence: nil
            )
            stagedPublicationRequests[key, default: [:]][command.revision] = command
            provePublicationDrawable(identity, revision: command.revision)
            return .ok
        }

        let newIds = Set(command.mutations.compactMap { mutation -> UInt64? in
            if case .createNode(let id, _) = mutation { return id }
            return nil
        })
        if prior == nil {
            guard command.mutations.contains(where: {
                if case .createNode(let id, let type) = $0 {
                    return id == identity.candidateRootId && type == "UIView"
                }
                return false
            }) else { return .publicationScopeMismatch }
        } else {
            guard !newIds.contains(identity.candidateRootId),
                  let priorCandidate = prior?.candidate,
                  let priorCompartment = prior?.compartment,
                  nativeView(identity.candidateRootId) === priorCandidate,
                  priorCandidate.superview === priorCompartment,
                  priorCompartment.superview === hold.boundaryView else {
                return .publicationScopeMismatch
            }
        }

        func staged(_ id: UInt64) -> Bool {
            newIds.contains(id) || stagedNodeOwners[id] == identity.boundaryNodeId
        }
        for mutation in command.mutations {
            let ids: [UInt64]
            switch mutation {
            case .createNode(let id, _), .deleteNode(let id), .setFrame(let id, _, _, _, _),
                 .setProperty(let id, _, _), .registerEvent(let id, _),
                 .unregisterEvent(let id, _):
                ids = [id]
            case .insertChild(let parent, let child, _),
                 .moveChild(let parent, let child, _), .removeChild(let parent, let child):
                ids = [parent, child]
                if child == identity.candidateRootId { return .publicationScopeMismatch }
            case .navigation(let navigation):
                guard (1...2).contains(navigation.action) else {
                    return .invalidPublication
                }
                ids = [navigation.identity.navigator]
            case .publicationOpen, .publicationStage, .publicationPublish,
                 .publicationAbort, .publicationQueryStatus:
                return .invalidPublication
            case .scrollTo, .ensureVisible, .correctScrollOffset, .searchActive:
                return .invalidPublication
            }
            guard ids.allSatisfy(staged) else { return .invalidPublication }
            if case .deleteNode(let id) = mutation, id == identity.candidateRootId {
                return .invalidPublication
            }
            if case .setProperty(_, "isFocused", .boolValue(true)) = mutation {
                return .invalidPublication
            }
        }
        let navigationCommands = command.mutations.compactMap { mutation -> NativelyNavigationCommand? in
            if case .navigation(let navigation) = mutation { return navigation }
            return nil
        }
        guard navigationCommands.count <= 1 else { return .publicationStageFailed }
        if navigationCommands.first?.action != 1, !navigationCommands.isEmpty,
           command.mutations.count != 1 { return .publicationStageFailed }

        let frame = command.mutations.reversed().compactMap { mutation -> CGRect? in
            if case .setFrame(identity.candidateRootId, let x, let y, let width, let height) = mutation {
                return CGRect(x: x, y: y, width: width, height: height)
            }
            return nil
        }.first ?? prior?.expectedFrame
        guard let frame, frame.width > 0, frame.height > 0,
              frame.minX.isFinite, frame.minY.isFinite,
              frame.width.isFinite, frame.height.isFinite,
              frame.minX >= hold.boundaryView.bounds.minX,
              frame.minY >= hold.boundaryView.bounds.minY,
              frame.maxX <= hold.boundaryView.bounds.maxX,
              frame.maxY <= hold.boundaryView.bounds.maxY else {
            return .publicationGeometryMismatch
        }

        for requirement in command.requirements {
            guard staged(requirement.navigatorNodeId),
                  staged(requirement.contentRootId),
                  pageNavigators[requirement.navigatorNodeId]?.matchesStagedRequirement(
                    requirement, host: self, requireReadyContent: false
                  ) == true else { return .invalidPublication }
        }

        let validation = applyDecodedMutations(command.mutations,
                                               stagingBoundary: identity.boundaryNodeId,
                                               validateOnly: true)
        guard validation == .ok else { return validation }
        let result = applyDecodedMutations(command.mutations,
                                           stagingBoundary: identity.boundaryNodeId)
        guard result == .ok, let candidate = nativeView(identity.candidateRootId) else {
            return .publicationStageFailed
        }

        for id in newIds { stagedNodeOwners[id] = identity.boundaryNodeId }
        for mutation in command.mutations {
            if case .deleteNode(let id) = mutation { stagedNodeOwners.removeValue(forKey: id) }
        }

        let compartment = prior?.compartment ?? UIView(frame: hold.boundaryView.bounds)
        if prior == nil {
            compartment.isHidden = true
            compartment.isUserInteractionEnabled = false
            compartment.isAccessibilityElement = false
            compartment.accessibilityElementsHidden = true
            compartment.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            if let shield = hold.shield {
                hold.boundaryView.insertSubview(compartment, aboveSubview: shield)
            } else {
                hold.boundaryView.addSubview(compartment)
            }
        }
        compartment.clipsToBounds = hold.boundaryView.clipsToBounds
        compartment.semanticContentAttribute = hold.boundaryView.semanticContentAttribute
        compartment.frame = hold.boundaryView.bounds
        if candidate.superview == nil { compartment.addSubview(candidate) }
        candidate.frame = frame
        // UIKit does not promise that a view's effective layout direction
        // propagates to its descendants. Carry the route boundary's direction
        // through Natively's structural views without overriding native leaves.
        let direction: UISemanticContentAttribute =
            hold.boundaryView.effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? .forceRightToLeft : .forceLeftToRight
        for (id, node) in platformNodes where stagedNodeOwners[id] == identity.boundaryNodeId {
            guard case .view(let view) = node, type(of: view) == UIView.self else { continue }
            view.semanticContentAttribute = direction
        }
        for (id, navigator) in pageNavigators where stagedNodeOwners[id] == identity.boundaryNodeId {
            navigator.alignStagedDirection(hold.boundaryView.effectiveUserInterfaceLayoutDirection)
        }
        compartment.layoutIfNeeded()

        publicationStages[identity.boundaryNodeId] = PublicationStageState(
            command: command, compartment: compartment, candidate: candidate,
            expectedFrame: frame,
            appliedMutations: (prior?.appliedMutations ?? []) + command.mutations,
            drawableEvidence: nil
        )
        stagedPublicationRequests[key, default: [:]][command.revision] = command
        provePublicationDrawable(identity, revision: command.revision)
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    #if canImport(UIKit)
    /// Readiness is local native evidence for one staged revision. It does not
    /// change the published projection or start the contained route.
    private func currentPublicationDrawableEvidence(
        _ state: PublicationStageState,
        resolveLayout: Bool
    ) -> PublicationDrawableEvidence? {
        let identity = state.command.identity
        guard identity.sessionEpoch == navigationEpoch,
              let hold = publicationHolds[identity.boundaryNodeId],
              hold.command.identity == identity,
              nativeView(identity.boundaryNodeId) === hold.boundaryView,
              ((hold.boundaryView as? NativelyScrollView)?.contentContainer
                ?? hold.boundaryView) === hold.childOwner,
              identity.expectedPublishedGeneration ==
                (publishedGenerations[identity.boundaryNodeId] ?? 0),
              let window = hold.boundaryView.window,
              window.windowScene?.activationState == .foregroundActive,
              let root = presentationController?.viewIfLoaded,
              hold.boundaryView === root || hold.boundaryView.isDescendant(of: root),
              hold.boundaryView.bounds.width > 0,
              hold.boundaryView.bounds.height > 0 else { return nil }

        if let old = hold.oldView {
            guard old.superview === hold.childOwner,
                  !old.isHidden, old.alpha >= 0.01,
                  hold.shield?.superview === hold.childOwner,
                  old.accessibilityElementsHidden else { return nil }
        }
        if identity.candidateRootId == 0 {
            guard hold.oldView != nil, state.command.requirements.isEmpty,
                  state.candidate == nil, state.compartment == nil else { return nil }
            if resolveLayout { hold.boundaryView.layoutIfNeeded() }
            guard !hold.boundaryView.layer.needsLayout() else { return nil }
            return PublicationDrawableEvidence(
                windowId: ObjectIdentifier(window),
                boundaryFrame: hold.boundaryView.frame,
                boundaryBounds: hold.boundaryView.bounds,
                boundarySafeArea: hold.boundaryView.safeAreaInsets,
                boundaryTraits: hold.boundaryView.traitCollection,
                layoutDirection: hold.boundaryView.effectiveUserInterfaceLayoutDirection,
                clipsToBounds: hold.boundaryView.clipsToBounds,
                routeTraits: []
            )
        }

        guard let compartment = state.compartment,
              let candidate = state.candidate,
              let expectedFrame = state.expectedFrame,
              compartment.superview === hold.boundaryView,
              compartment.window === window,
              candidate.superview === compartment,
              candidate.window === window,
              nativeView(identity.candidateRootId) === candidate,
              stagedNodeOwners[identity.candidateRootId] == identity.boundaryNodeId,
              compartment.isHidden,
              !compartment.isUserInteractionEnabled,
              compartment.accessibilityElementsHidden,
              !candidate.isFirstResponder else { return nil }

        if resolveLayout {
            hold.boundaryView.layoutIfNeeded()
            compartment.layoutIfNeeded()
            candidate.layoutIfNeeded()
            for requirement in state.command.requirements {
                pageNavigators[requirement.navigatorNodeId]?.controller.view.layoutIfNeeded()
                pageNavigators[requirement.navigatorNodeId]?.controller
                    .viewControllers.forEach { $0.view.layoutIfNeeded() }
            }
        }

        let boundary = hold.boundaryView
        guard boundary.bounds.width > 0, boundary.bounds.height > 0,
              compartment.frame == boundary.bounds,
              compartment.clipsToBounds == boundary.clipsToBounds,
              candidate.frame == expectedFrame,
              candidate.bounds.size == expectedFrame.size,
              expectedFrame.width > 0, expectedFrame.height > 0,
              expectedFrame.minX >= boundary.bounds.minX,
              expectedFrame.minY >= boundary.bounds.minY,
              expectedFrame.maxX <= boundary.bounds.maxX,
              expectedFrame.maxY <= boundary.bounds.maxY,
              candidate.effectiveUserInterfaceLayoutDirection ==
                boundary.effectiveUserInterfaceLayoutDirection,
              !boundary.layer.needsLayout(),
              !compartment.layer.needsLayout(),
              !candidate.layer.needsLayout() else { return nil }

        var routeTraits: [UITraitCollection] = []
        // The staged Navigator container can precede its route manifest.
        // Readiness must cover the route content, not only the container.
        let stagedNavigators = pageNavigators.keys.filter {
            stagedNodeOwners[$0] == identity.boundaryNodeId
        }
        guard stagedNavigators.allSatisfy({ navigatorId in
            state.command.requirements.contains { $0.navigatorNodeId == navigatorId }
        }) else { return nil }
        for requirement in state.command.requirements {
            guard stagedNodeOwners[requirement.navigatorNodeId] == identity.boundaryNodeId,
                  stagedNodeOwners[requirement.contentRootId] == identity.boundaryNodeId,
                  let traits = pageNavigators[requirement.navigatorNodeId]?
                    .stagedDrawableTraits(requirement, host: self) else { return nil }
            routeTraits.append(traits)
        }

        return PublicationDrawableEvidence(
            windowId: ObjectIdentifier(window),
            boundaryFrame: boundary.frame,
            boundaryBounds: boundary.bounds,
            boundarySafeArea: boundary.safeAreaInsets,
            boundaryTraits: boundary.traitCollection,
            layoutDirection: boundary.effectiveUserInterfaceLayoutDirection,
            clipsToBounds: boundary.clipsToBounds,
            routeTraits: routeTraits
        )
    }

    private func provePublicationDrawable(_ identity: NativelyPublicationIdentity, revision: UInt64) {
        if publicationTerminals[publicationKey(identity)] != nil { return }
        guard var stage = publicationStages[identity.boundaryNodeId],
              stage.command.identity == identity,
              stage.command.revision == revision,
              stage.drawableEvidence == nil else { return }

        if identity.candidateRootId != 0,
           let hold = publicationHolds[identity.boundaryNodeId] {
            guard let candidate = stage.candidate,
                  let compartment = stage.compartment,
                  nativeView(identity.candidateRootId) === candidate,
                  candidate.superview === compartment,
                  compartment.superview === hold.boundaryView else {
                faultPublication(identity, error: .publicationStageFailed)
                return
            }
        }

        if stage.command.identity.candidateRootId == 0,
           publicationHolds[identity.boundaryNodeId]?.resultsRelease != nil {
            guard isSearchResultsReleaseReady(stage) else { return }
            emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                                 boundary: identity.boundaryNodeId)
            return
        }

        guard let evidence = currentPublicationDrawableEvidence(stage, resolveLayout: true) else {
            return
        }

        stage.drawableEvidence = evidence
        publicationStages[identity.boundaryNodeId] = stage
        emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                             boundary: identity.boundaryNodeId)
    }

    /// Any changed geometry, environment, route readiness or manifest makes an
    /// earlier advisory event unusable. A new STAGE revision is then required.
    func isPublicationDrawable(_ identity: NativelyPublicationIdentity, revision: UInt64) -> Bool {
        guard Thread.isMainThread,
              var stage = publicationStages[identity.boundaryNodeId],
              stage.command.identity == identity,
              stage.command.revision == revision,
              let prior = stage.drawableEvidence else {
            return false
        }
        guard let current = currentPublicationDrawableEvidence(stage, resolveLayout: false) else {
            stage.drawableEvidence = nil
            publicationStages[identity.boundaryNodeId] = stage
            return false
        }
        let matches = current.windowId == prior.windowId &&
            current.boundaryFrame == prior.boundaryFrame &&
            current.boundaryBounds == prior.boundaryBounds &&
            current.boundarySafeArea == prior.boundarySafeArea &&
            current.boundaryTraits.isEqual(prior.boundaryTraits) &&
            current.layoutDirection == prior.layoutDirection &&
            current.clipsToBounds == prior.clipsToBounds &&
            current.routeTraits.count == prior.routeTraits.count &&
            zip(current.routeTraits, prior.routeTraits).allSatisfy { $0.0.isEqual($0.1) }
        if !matches {
            stage.drawableEvidence = nil
            publicationStages[identity.boundaryNodeId] = stage
        }
        return matches
    }
    #endif

    /// Gate D adopts only objects already proved by STAGE/DRAWABLE. The final
    /// hierarchy change is the validated canonical mutation batch.
    @discardableResult
    public func publishPublication(_ command: NativelyPublicationPublish) -> NativelyWireError {
        #if canImport(UIKit)
        guard Thread.isMainThread else { return .threadViolation }

        let identity = command.identity
        let boundaryId = identity.boundaryNodeId
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        if let terminal = publicationTerminals[publicationKey(identity)], terminal.phase != 4 {
            return .invalidPublication
        }
        if let completed = publishedRequests[boundaryId]?[identity.publicationId] {
            guard completed == command else { return .invalidPublication }
            emitPublicationPublished(command)
            return .ok
        }
        guard let hold = publicationHolds[boundaryId],
              let stage = publicationStages[boundaryId],
              hold.command.identity == identity,
              stage.command.identity == identity,
              stage.command.revision == command.stageRevision else {
            return .invalidPublication
        }
        guard identity.expectedPublishedGeneration == (publishedGenerations[boundaryId] ?? 0) else {
            return .publicationBaselineMismatch
        }
        if let ancestor = publicationDependencies[publicationKey(identity)],
           publicationTerminals[ancestor]?.phase != 4 {
            return .publicationNotDrawable
        }
        let authorized = hold.resultsRelease != nil ? isSearchResultsReleaseReady(stage) :
            (stage.drawableEvidence != nil && isPublicationDrawable(identity, revision: command.stageRevision))
        guard authorized else {
            return .publicationNotDrawable
        }

        let oldId = hold.command.oldRootId
        let stagedIds = Set(stagedNodeOwners.compactMap { $0.value == boundaryId ? $0.key : nil })
        let currentChildOwner = (hold.boundaryView as? NativelyScrollView)?.contentContainer
            ?? hold.boundaryView
        guard nativeView(boundaryId) === hold.boundaryView,
              currentChildOwner === hold.childOwner,
              (identity.candidateRootId == 0 && stagedIds.isEmpty && stage.candidate == nil) ||
                (identity.candidateRootId != 0 && stagedIds.contains(identity.candidateRootId) &&
                 nativeView(identity.candidateRootId) === stage.candidate &&
                 nodeParents[identity.candidateRootId] == nil) else {
            return .publicationScopeMismatch
        }
        if let old = hold.oldView {
            guard nativeView(oldId) === old,
                  nodeParents[oldId] == boundaryId,
                  old.superview === hold.childOwner,
                  hold.shield?.superview === hold.childOwner,
                  hold.childOwner.subviews.firstIndex(of: old) == hold.publishedIndex,
                  childrenMap[boundaryId]?.firstIndex(of: oldId) == hold.publishedIndex else {
                return .publicationScopeMismatch
            }
        } else {
            guard oldId == 0,
                  (childrenMap[boundaryId]?.count ?? 0) == hold.publishedIndex else {
                return .publicationScopeMismatch
            }
        }

        let exitRoots = Set(hold.command.additionalExitRootIds)
        for (id, exit) in hold.exits {
            guard nativeView(id) === exit.view, exit.view.superview === exit.parent,
                  exit.shield.superview === exit.parent else { return .publicationScopeMismatch }
        }
        let heldRoots = exitRoots.union(oldId == 0 ? [] : [oldId])
        var oldIds = heldRoots
        for id in platformNodes.keys {
            var parent = nodeParents[id]
            while let current = parent {
                if heldRoots.contains(current) { oldIds.insert(id); break }
                parent = nodeParents[current]
            }
        }
        for id in oldIds {
            guard platformNodes[id] != nil else { return .publicationScopeMismatch }
            guard let view = nativeView(id) else { continue }
            #if canImport(UIKit)
            if let control = view as? UIControl, control.isTracking || control.isHighlighted {
                return .publicationPlatformUnavailable
            }
            #endif
            if view.isFirstResponder ||
                (view as? NativelyTextField)?.ownsNativeEditingLifecycle == true ||
                (view as? NativelyTextView)?.ownsNativeEditingLifecycle == true {
                return .publicationPlatformUnavailable
            }
        }
        if let old = hold.oldView,
           pageNavigators.values.contains(where: {
               $0.blocksPublicationRemoval(of: oldIds, oldView: old)
           }) {
            return .publicationPlatformUnavailable
        }

        // Hidden release authority is exclusively destructive. Reuse the full
        // canonical removal validator below after excluding all other effects.
        if let proof = hold.resultsRelease {
            guard oldIds == Set(proof.nodes.keys), command.mutations.allSatisfy({ mutation in
                switch mutation {
                case .unregisterEvent(let id, _), .deleteNode(let id):
                    return oldIds.contains(id)
                case .removeChild(let parent, let child):
                    return oldIds.contains(child) && proof.parents[child] == parent
                default:
                    return false
                }
            }) else { return .publicationScopeMismatch }
        }

        let expectedEvents = Set(registeredEvents.filter { stagedIds.contains($0.nodeId) })
        var expectedFrames = Set<UInt64>()
        var expectedProperties: [UInt64: Set<String>] = [:]
        for mutation in stage.appliedMutations {
            switch mutation {
            case .setFrame(let id, _, _, _, _) where stagedIds.contains(id):
                expectedFrames.insert(id)
            case .setProperty(let id, let name, _) where stagedIds.contains(id):
                expectedProperties[id, default: []].insert(name)
            default:
                break
            }
        }
        var finalCreates = Set<UInt64>()
        var finalEvents = Set<EventKey>()
        var finalFrames = Set<UInt64>()
        var finalProperties: [UInt64: Set<String>] = [:]
        var finalInternalEdges = Set<UInt64>()
        var rootInserts = 0
        var oldRemoves = 0
        var removedExitRoots = Set<UInt64>()
        var deletedHeldIds = Set<UInt64>()
        var normalized: [NativelyCommand] = []

        // ADR-0026: no-slot removal admits the original scroll-boundary suffix
        // and fresh ordinary entries under retained scroll descendants. Validate
        // the complete shadow batch before changing the published projection.
        let admitsEntries = identity.candidateRootId == 0
        var entryIds = Set<UInt64>()
        var entryEdges = Set<UInt64>()
        var boundaryChildren = childrenMap[boundaryId] ?? []

        func retainedRemovalGeometry(_ id: UInt64) -> Bool {
            guard identity.candidateRootId == 0,
                  nativeView(id) != nil, stagedNodeOwners[id] == nil,
                  !oldIds.contains(id), pageNavigators[id] == nil else { return false }
            var current: UInt64? = id
            while let node = current {
                if pageNavigators[node] != nil || publicationHolds.values.contains(where: {
                    $0.command.identity.boundaryNodeId != boundaryId &&
                        ($0.command.identity.boundaryNodeId == node || $0.command.oldRootId == node)
                }) { return false }
                if node == boundaryId { return true }
                current = nodeParents[node]
            }
            return false
        }

        for mutation in command.mutations {
            switch mutation {
            case .createNode(let id, let type) where !stagedIds.contains(id):
                guard admitsEntries, nativeView(id) == nil, platformNodes[id] == nil,
                      !["AppBar", "AppBarIconButton", "AppBarEnvelope", "AppBarSearch"].contains(type),
                      entryIds.insert(id).inserted else { return .publicationScopeMismatch }
                normalized.append(mutation)

            case .createNode(let id, _):
                guard stagedIds.contains(id), !finalCreates.contains(id),
                      stage.appliedMutations.contains(mutation) else { return .invalidPublication }
                finalCreates.insert(id)

            case .setFrame(let id, _, _, _, _) where entryIds.contains(id),
                 .setProperty(let id, _, _) where entryIds.contains(id):
                normalized.append(mutation)

            case .registerEvent(let id, let eventType) where entryIds.contains(id):
                guard eventType != "navigation", eventType != "publication" else {
                    return .publicationScopeMismatch
                }
                normalized.append(mutation)

            case .insertChild(let parent, let child, let index) where entryIds.contains(child):
                guard entryEdges.insert(child).inserted else { return .publicationScopeMismatch }
                if parent == boundaryId {
                    // Contiguous trailing run: each root appends after the
                    // retained children and any earlier entry root.
                    guard hold.boundaryView is NativelyScrollView,
                          index == boundaryChildren.count else { return .publicationScopeMismatch }
                    boundaryChildren.append(child)
                } else {
                    guard entryIds.contains(parent) ||
                          (nativeView(parent) is NativelyScrollView && retainedRemovalGeometry(parent))
                    else { return .publicationScopeMismatch }
                }
                normalized.append(mutation)

            case .setFrame(let id, _, _, _, _):
                if stagedIds.contains(id) {
                    let latest = stage.appliedMutations.last {
                        if case .setFrame(let stagedId, _, _, _, _) = $0 { return stagedId == id }
                        return false
                    }
                    guard latest == mutation,
                          finalFrames.insert(id).inserted else {
                        return .publicationGeometryMismatch
                    }
                } else {
                    guard retainedRemovalGeometry(id) else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                }

            case .setProperty(let id, let name, _):
                if stagedIds.contains(id) {
                    let latest = stage.appliedMutations.last {
                        if case .setProperty(let stagedId, let stagedName, _) = $0 {
                            return stagedId == id && stagedName == name
                        }
                        return false
                    }
                    guard latest == mutation,
                          finalProperties[id, default: []].insert(name).inserted else {
                        return .invalidPublication
                    }
                } else {
                    guard (id == boundaryId || nativeView(id) is NativelyScrollView),
                          retainedRemovalGeometry(id),
                          ["contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax"].contains(name)
                    else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                }

            case .registerEvent(let id, let eventType):
                let key = EventKey(nodeId: id, eventType: eventType)
                guard stagedIds.contains(id), expectedEvents.contains(key),
                      finalEvents.insert(key).inserted else { return .invalidPublication }

            case .insertChild(let parent, let child, let index):
                if child == identity.candidateRootId {
                    rootInserts += 1
                    guard parent == boundaryId, index == hold.publishedIndex,
                          rootInserts == 1 else { return .publicationScopeMismatch }
                    normalized.append(mutation)
                } else {
                    guard stagedIds.contains(parent), stagedIds.contains(child),
                          nodeParents[child] == parent,
                          childrenMap[parent]?.firstIndex(of: child) == index,
                          finalInternalEdges.insert(child).inserted else {
                        return .publicationScopeMismatch
                    }
                }

            case .navigation:
                guard stage.appliedMutations.contains(mutation) else { return .invalidPublication }

            case .removeChild(let parent, let child):
                if child == oldId {
                    oldRemoves += 1
                    guard parent == boundaryId, oldRemoves == 1,
                          entryEdges.isEmpty else {
                        return .publicationScopeMismatch
                    }
                    boundaryChildren.removeAll { $0 == oldId }
                } else {
                    if exitRoots.contains(child) {
                        guard nodeParents[child] == parent,
                              removedExitRoots.insert(child).inserted else { return .publicationScopeMismatch }
                    } else {
                        guard oldIds.contains(parent), oldIds.contains(child),
                              nodeParents[child] == parent else { return .publicationScopeMismatch }
                    }
                }
                normalized.append(mutation)

            case .unregisterEvent(let id, _):
                guard oldIds.contains(id) else { return .publicationScopeMismatch }
                normalized.append(mutation)

            case .deleteNode(let id):
                guard oldIds.contains(id), deletedHeldIds.insert(id).inserted else { return .publicationScopeMismatch }
                normalized.append(mutation)

            default:
                return .invalidPublication
            }
        }

        let expectedEdges = Set(stagedIds.filter { nodeParents[$0].map(stagedIds.contains) == true })
        guard finalCreates == stagedIds,
              finalEvents == expectedEvents,
              finalFrames == expectedFrames,
              finalProperties == expectedProperties,
              finalInternalEdges == expectedEdges,
              rootInserts == (identity.candidateRootId == 0 ? 0 : 1),
              entryEdges == entryIds,
              oldRemoves == (oldId == 0 ? 0 : 1),
              removedExitRoots == exitRoots, deletedHeldIds == oldIds,
              (oldId == 0 || command.mutations.contains(where: { $0 == .deleteNode(id: oldId) })) else {
            return .invalidPublication
        }
        let validation = applyDecodedMutations(normalized,
                                               publishingBoundary: boundaryId,
                                               validateOnly: true)
        guard validation == .ok else { return validation }

        // UIKit cannot run a display traversal between mutations in this
        // synchronous main-thread batch. Keep the hold while old callbacks end.
        let result = applyDecodedMutations(normalized, publishingBoundary: boundaryId)
        precondition(result == .ok, "Validated publication changed during UIKit handoff")

        stage.compartment?.removeFromSuperview()
        hold.shield?.removeFromSuperview()
        for exit in hold.exits.values { exit.shield.removeFromSuperview() }
        for id in stagedIds { stagedNodeOwners.removeValue(forKey: id) }
        publicationStages.removeValue(forKey: boundaryId)
        hold.resultsRelease?.release.consumed = true
        publicationHolds.removeValue(forKey: boundaryId)
        publishedGenerations[boundaryId] = identity.publicationId
        publishedRequests[boundaryId, default: [:]][identity.publicationId] = command
        publicationTerminals[publicationKey(identity)] = PublicationTerminal(
            open: hold.command, revision: command.stageRevision, phase: 4, error: 0, abort: nil
        )
        publicationDependencies.removeValue(forKey: publicationKey(identity))

        emitPublicationPublished(command)
        return .ok
        #else
        return .publicationPlatformUnavailable
        #endif
    }

    private func emitPublicationPublished(_ command: NativelyPublicationPublish) {
        emitPublicationEvent(NativelyPublicationEvents.published(command.identity,
                                                                revision: command.stageRevision),
                             boundary: command.identity.boundaryNodeId)
    }

    private func releaseTerminatedPublicationStage(_ boundaryId: UInt64) {
        guard let stage = publicationStages[boundaryId] else { return }
        let ids = Set(stagedNodeOwners.compactMap { $0.value == boundaryId ? $0.key : nil })

        // Revocation precedes release. UIKit may still own an accepted editor
        // or controller interaction, in which case the native objects stay
        // leased until a later safe host entry point.
        #if canImport(UIKit)
        let blocksNavigationRemoval = stage.candidate.map { candidate in
            pageNavigators.values.contains {
                $0.blocksPublicationRemoval(of: ids, oldView: candidate)
            }
        } ?? false
        #else
        let blocksNavigationRemoval = false
        #endif
        if ids.contains(where: { nativeView($0)?.isFirstResponder == true }) ||
            blocksNavigationRemoval {
            pendingPublicationReleases.insert(boundaryId)
            return
        }

        let ordered = ids.sorted { left, right in
            func depth(_ id: UInt64) -> Int {
                var level = 0
                var parent = nodeParents[id]
                while let current = parent, ids.contains(current) {
                    level += 1
                    parent = nodeParents[current]
                }
                return level
            }
            return depth(left) > depth(right)
        }
        for id in ordered {
            #if canImport(UIKit)
            pageNavigators[id]?.close()
            #endif
            for key in Array(registeredEvents) where key.nodeId == id {
                unregisterEvent(id, key.eventType)
            }
            cleanupNodeResources(id)
            nativeView(id)?.removeFromSuperview()
            platformNodes.removeValue(forKey: id)
            configuredButtonProperties.removeValue(forKey: id)
            if let parent = nodeParents.removeValue(forKey: id) {
                childrenMap[parent]?.removeAll(where: { $0 == id })
            }
            childrenMap.removeValue(forKey: id)
            stagedNodeOwners.removeValue(forKey: id)
        }
        stage.compartment?.removeFromSuperview()
        publicationStages.removeValue(forKey: boundaryId)
        pendingPublicationReleases.remove(boundaryId)
    }

    private func terminatePublication(_ open: NativelyPublicationOpen, phase: UInt8,
                                      error: Int32 = 0,
                                      abort: NativelyPublicationAbort? = nil,
                                      emit: Bool = true) {
        let identity = open.identity
        let key = publicationKey(identity)
        let revision = publicationStages[identity.boundaryNodeId]?.command.revision ?? 0
        publicationTerminals[key] = PublicationTerminal(
            open: open, revision: revision, phase: phase, error: error, abort: abort
        )

        // A subordinate candidate has no independent authority once its
        // unpublished ancestor becomes terminal.
        for dependent in publicationDependencies.filter({ $0.value == key }).map(\.key) {
            guard let child = publicationHolds[dependent.boundary]?.command,
                  child.identity.publicationId == dependent.publication else { continue }
            terminatePublication(child, phase: 6,
                abort: NativelyPublicationAbort(identity: child.identity, reason: 1))
        }

        releaseTerminatedPublicationStage(identity.boundaryNodeId)
        if emit {
            let evidence = phase == 7
                ? NativelyPublicationEvents.fault(identity, revision: revision, error: error)
                : NativelyPublicationEvents.aborted(identity, revision: revision,
                                                    superseded: phase == 6)
            emitPublicationEvent(evidence, boundary: identity.boundaryNodeId)
        }
    }

    @discardableResult
    public func abortPublication(_ command: NativelyPublicationAbort) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        let identity = command.identity
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard command.reason <= 2 else { return .invalidPublication }

        let key = publicationKey(identity)
        if let terminal = publicationTerminals[key] {
            guard terminal.open.identity == identity, terminal.abort == command else {
                return .invalidPublication
            }
            let data = NativelyPublicationEvents.aborted(identity, revision: terminal.revision,
                                                         superseded: terminal.phase == 6)
            emitPublicationEvent(data, boundary: identity.boundaryNodeId)
            return .ok
        }
        guard let open = publicationHolds[identity.boundaryNodeId]?.command,
              open.identity == identity else { return .invalidPublication }

        terminatePublication(open, phase: command.reason == 1 ? 6 : 5, abort: command)
        return .ok
    }

    /// Records an accepted pre-handoff native failure. Validation failures
    /// remain synchronous errors, and a successful visibility handoff wins.
    @discardableResult
    func faultPublication(_ identity: NativelyPublicationIdentity,
                          error: NativelyWireError) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        guard error.rawValue < 0,
              publicationTerminals[publicationKey(identity)] == nil,
              let open = publicationHolds[identity.boundaryNodeId]?.command,
              open.identity == identity else { return .invalidPublication }
        terminatePublication(open, phase: 7, error: error.rawValue)
        return .ok
    }

    @discardableResult
    public func queryPublicationStatus(_ identity: NativelyPublicationIdentity) -> NativelyWireError {
        guard Thread.isMainThread else { return .threadViolation }
        guard identity.sessionEpoch == navigationEpoch, navigationEpoch != 0 else {
            return .publicationStaleEpoch
        }
        let key = publicationKey(identity)
        let live = publicationHolds[identity.boundaryNodeId]?.command
        if publicationTerminals[key] == nil, let live, live.identity == identity,
           identity.candidateRootId != 0,
           let stage = publicationStages[identity.boundaryNodeId],
           let hold = publicationHolds[identity.boundaryNodeId],
           (nativeView(identity.candidateRootId) !== stage.candidate ||
            stage.candidate?.superview !== stage.compartment ||
            stage.compartment?.superview !== hold.boundaryView) {
            terminatePublication(live, phase: 7,
                                 error: NativelyWireError.publicationStageFailed.rawValue,
                                 emit: false)
        }
        let terminal = publicationTerminals[key]
        let exact = terminal?.open.identity == identity || live?.identity == identity
        guard exact else {
            emitPublicationEvent(NativelyPublicationEvents.status(identity, revision: 0, phase: 8),
                                 boundary: identity.boundaryNodeId)
            return .ok
        }

        if let terminal {
            emitPublicationEvent(NativelyPublicationEvents.status(identity,
                                 revision: terminal.revision, phase: terminal.phase),
                                 boundary: identity.boundaryNodeId)
            let evidence: Data
            switch terminal.phase {
            case 4:
                evidence = NativelyPublicationEvents.published(identity,
                                                               revision: terminal.revision)
            case 7:
                evidence = NativelyPublicationEvents.fault(identity,
                                                           revision: terminal.revision,
                                                           error: terminal.error)
            default:
                evidence = NativelyPublicationEvents.aborted(identity,
                                                             revision: terminal.revision,
                                                             superseded: terminal.phase == 6)
            }
            emitPublicationEvent(evidence, boundary: identity.boundaryNodeId)
            return .ok
        }

        let stage = publicationStages[identity.boundaryNodeId]
        let phase: UInt8 = stage?.drawableEvidence != nil ? 2 : (stage == nil ? 0 : 1)
        let revision = stage?.command.revision ?? 0
        emitPublicationEvent(NativelyPublicationEvents.status(identity,
                             revision: revision, phase: phase),
                             boundary: identity.boundaryNodeId)
        if phase == 2 {
            emitPublicationEvent(NativelyPublicationEvents.drawable(identity, revision: revision),
                                 boundary: identity.boundaryNodeId)
        }
        return .ok
    }

    private struct LabelStyle {
        var family: String?
        var size: Double = 14.0
        var weight: UInt16 = 400
        var style: UInt8 = 0
    }
    private var labelStyles: [UInt64: LabelStyle] = [:]

    #if canImport(UIKit)
    // ADR-0038: UILabel derives accessibility from its text, and a symbol
    // attachment is not text. Symbol leaves follow semanticsLabel explicitly;
    // these labels get UIKit's own default back when they stop showing one.
    private var symbolAccessibilityLabels = Set<ObjectIdentifier>()

    private func updateSymbolAccessibility(_ label: UILabel) {
        let showsSymbol = label.attributedText?.attribute(.attachment, at: 0, effectiveRange: nil) != nil &&
            label.attributedText?.length == 1
        if showsSymbol {
            symbolAccessibilityLabels.insert(ObjectIdentifier(label))
            label.isAccessibilityElement = label.accessibilityLabel != nil
            label.accessibilityTraits.insert(.image)
        } else if symbolAccessibilityLabels.remove(ObjectIdentifier(label)) != nil {
            label.accessibilityTraits.remove(.image)
            label.isAccessibilityElement = true
        }
    }
    #endif

    public struct BorderSideConfig {
        public var width: Double = 0
        public var color: UInt32 = 0
        public var style: Int = 1
    }

    public struct ShadowConfig {
        public var color: UInt32 = 0
        public var dx: Double = 0
        public var dy: Double = 0
        public var blur: Double = 0
        public var spread: Double = 0
        public var style: Int = 0
    }

    public final class NodeDecorationState {
        public var backgroundColor: UInt32?
        public var borderWidth: Double?
        public var borderColor: UInt32?
        public var borderStyle: Int = 1
        public var perSideBorders: (top: BorderSideConfig, right: BorderSideConfig, bottom: BorderSideConfig, left: BorderSideConfig)?
        public var borderRadius: Double = 0.0
        public var borderRadiusCorners: [Double]?
        public var shape: Int = 0
        public var clipBehavior: Int = 0
        public var gradientType: String?
        public var gradientColors: String?
        public var gradientStops: String?
        public var shadows: [ShadowConfig] = []
        public var imageUri: String?
        // DecorationImage defaults to BoxFit.scaleDown when it has no centre slice.
        public var imageFit: Int = 6
        public var imageRepeat: Int = 3
        public var imageOpacity: Double = 1.0
        public var imageScale: Double = 1.0
        public var imageAlignment: CGPoint = .zero
        public var backgroundBlendMode: Int?
        public var isForeground: Bool = false
        public var isClipOval: Bool = false
        public var rawTransformString: String?
        public var transformAlignment: CGPoint?
        public var transformOrigin: CGPoint?
        public var transformHitTests: Bool = true

        public var gradientLayer: CAGradientLayer?
        public var colorLayer: CALayer?
        public var shadowLayers: [CALayer] = []
        public var borderLayers: [CALayer] = []
        public var imageLayer: CALayer?
        public var backgroundLayer: CALayer?
        public var foregroundLayer: CALayer?
        public var maskLayer: CAShapeLayer?
        public var loadedImage: UIImage?
        public var imageTask: URLSessionDataTask?
        public var imageError: String?
    }
    private var decorationStates: [UInt64: NodeDecorationState] = [:]

    public func getDecorationState(nodeId: UInt64) -> NodeDecorationState? {
        return decorationStates[nodeId]
    }

    /// UIScrollView subclasses express their scroll offset through a non-zero
    /// bounds origin. Decoration planes attached to that layer must follow the
    /// viewport or their borders and effects scroll with the editable text.
    public func anchorDecorationToViewport(view: UIView, nodeId: UInt64) {
        guard let state = decorationStates[nodeId] else { return }
        #if canImport(UIKit)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        #endif
        let viewport = view.bounds
        state.backgroundLayer?.frame = viewport
        state.foregroundLayer?.frame = viewport
        state.maskLayer?.frame = viewport
    }

    private func getOrCreateDecorationState(nodeId: UInt64) -> NodeDecorationState {
        if let state = decorationStates[nodeId] {
            return state
        }
        let state = NodeDecorationState()
        decorationStates[nodeId] = state
        return state
    }

    public func cleanupNodeResources(_ id: UInt64) {
        #if canImport(UIKit)
        (nativeView(id) as? NativelyAppBarSearch)?.teardown()
        if configuredButtonProperties[id] != nil {
            (nativeView(id) as? UIButton)?.configurationUpdateHandler = nil
        }
        nativeItem(id)?.target = nil
        nativeItem(id)?.action = nil
        #endif
        if let tf = nativeView(id) as? NativelyTextField {
            tf.cancelSystemTextInteractionRestoration()
            tf.nodeId = nil
            tf.host = nil
            _ = tf.resignFirstResponder()
        }
        if let tv = nativeView(id) as? NativelyTextView {
            tv.cancelSystemTextInteractionRestoration()
            tv.nodeId = nil
            tv.host = nil
            _ = tv.resignFirstResponder()
        }
        if let scroll = nativeView(id) as? NativelyScrollView {
            #if canImport(UIKit)
            scroll.endStatusBarScrollToTop()
            #endif
            scroll.cancelActiveAnimation()
            scroll.delegate = nil
            scroll.onScroll = nil
            scroll.onScrollAnimationEnd = nil
        }
        guard let state = decorationStates.removeValue(forKey: id) else { return }
        state.gradientLayer?.removeFromSuperlayer()
        state.gradientLayer = nil
        state.colorLayer?.removeFromSuperlayer()
        state.colorLayer = nil
        for layer in state.shadowLayers {
            layer.removeFromSuperlayer()
        }
        state.shadowLayers.removeAll()
        for layer in state.borderLayers {
            layer.removeFromSuperlayer()
        }
        state.borderLayers.removeAll()
        state.imageLayer?.removeFromSuperlayer()
        state.imageLayer = nil
        state.backgroundLayer?.removeFromSuperlayer()
        state.backgroundLayer = nil
        state.foregroundLayer?.removeFromSuperlayer()
        state.foregroundLayer = nil
        state.maskLayer?.removeFromSuperlayer()
        state.maskLayer = nil
        state.loadedImage = nil
        state.imageTask?.cancel()
        state.imageTask = nil
    }

    // MARK: - Transaction-local Native View Recycling

    /// Returns the exact recyclable host-view family for a detached platform
    /// object. Scroll containers intentionally retain dedicated lifecycle state
    /// and are never recycled.
    private func recyclingKey(for view: UIView) -> String? {
        if view is NativelyScrollView {
            return nil
        }
        if view is UIButton {
            return "UIButton"
        }
        if view is NativelyLabel {
            return "UILabel"
        }
        if view is NativelyTextView || view is NativelyTextField {
            return nil
        }
        if view is UITextView {
            return "UITextView"
        }
        if type(of: view) == UIView.self {
            return "UIView"
        }
        return nil
    }

    private func takeRecycledPlatformView(
        type: String,
        from pool: inout [String: [UIView]]
    ) -> UIView? {
        guard var bucket = pool[type], let view = bucket.popLast() else {
            return nil
        }
        if bucket.isEmpty {
            pool.removeValue(forKey: type)
        } else {
            pool[type] = bucket
        }
        return view
    }

    private func captureRecyclableDefaults(_ view: UIView) {
        let key = ObjectIdentifier(view)
        guard recyclableViewDefaults[key] == nil else { return }
        let textColor = (view as? UILabel)?.textColor ?? (view as? UITextView)?.textColor ?? (view as? UITextField)?.textColor
        recyclableViewDefaults[key] = RecyclableViewDefaults(
            isHidden: view.isHidden,
            alpha: view.alpha,
            backgroundColor: view.backgroundColor,
            isUserInteractionEnabled: view.isUserInteractionEnabled,
            clipsToBounds: view.clipsToBounds,
            textColor: textColor
        )
    }

    private func createPlatformView(type: String) -> UIView {
        switch type {
        case "UILabel":
            return NativelyLabel()
        case "UITextField":
            #if canImport(UIKit)
            let tf = NativelyTextField()
            tf.backgroundColor = .clear
            return tf
            #else
            return NativelyTextField()
            #endif
        case "UITextView":
            #if canImport(UIKit)
            let tv = UITextView()
            tv.isEditable = false
            tv.isSelectable = true
            tv.isScrollEnabled = false
            tv.textContainerInset = .zero
            tv.textContainer.lineFragmentPadding = 0
            tv.backgroundColor = .clear
            return tv
            #else
            return UITextView()
            #endif
        case "NativelyTextView":
            #if canImport(UIKit)
            let tv = NativelyTextView()
            tv.isEditable = true
            tv.isSelectable = true
            tv.isScrollEnabled = true
            tv.backgroundColor = .clear
            return tv
            #else
            return NativelyTextView()
            #endif
        case "UIButton":
            #if canImport(UIKit)
            // Use UIKit's semantic system button so the title tint remains
            // visible and adapts to the active iOS appearance.
            return UIButton(type: .system)
            #else
            return UIButton()
            #endif
        case "UIScrollView", "ScrollView":
            #if canImport(UIKit)
            return NativelyScrollView(frame: .zero)
            #else
            return NativelyScrollView()
            #endif
        default:
            return UIView()
        }
    }

    /// Initial attachment has no previous visible geometry to interpolate from.
    /// Rebinding also must not retain a former owner's presentation-layer state.
    /// Clear those animations and suppress actions while applying initial state;
    /// retained views continue to participate in the surrounding UIKit animation.
    private func performInitialApplicationWithoutAnimation(
        _ view: UIView,
        _ body: () -> Void
    ) {
        #if canImport(UIKit)
        func clearAnimations(_ current: UIView) {
            current.layer.removeAllAnimations()
            for child in current.subviews {
                clearAnimations(child)
            }
        }

        clearAnimations(view)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        UIView.performWithoutAnimation {
            body()
        }
        CATransaction.commit()
        #else
        body()
        #endif
    }

    /// Restores every admitted mutable host property that can survive logical
    /// node deletion. Logical Element/NativeNode identity is never recycled;
    /// only the detached platform object is scrubbed for a later compatible ID.
    private func resetRecyclableView(_ view: UIView) {
        let defaults = recyclableViewDefaults[ObjectIdentifier(view)]
        performInitialApplicationWithoutAnimation(view) {
            view.removeFromSuperview()
            view.frame = .zero
            view.isHidden = defaults?.isHidden ?? false
            view.alpha = defaults?.alpha ?? 1.0
            view.backgroundColor = defaults?.backgroundColor
            view.isUserInteractionEnabled = defaults?.isUserInteractionEnabled ?? true
            view.clipsToBounds = defaults?.clipsToBounds ?? false
            view.accessibilityLabel = nil

            view.layer.borderWidth = 0
            view.layer.borderColor = nil
            view.layer.cornerRadius = 0
            view.layer.shadowColor = nil
            view.layer.shadowOffset = .zero
            view.layer.shadowRadius = 0
            view.layer.shadowOpacity = 0
            view.layer.shadowPath = nil
            view.layer.mask = nil
            view.layer.masksToBounds = false
            view.layer.transform = CATransform3DIdentity
            view.layer.compositingFilter = nil

            if type(of: view) == UIView.self {
                for child in view.subviews {
                    child.removeFromSuperview()
                }
            }

            if let label = view as? UILabel {
                label.text = nil
                #if canImport(UIKit)
                updateSymbolAccessibility(label)
                label.textColor = defaults?.textColor ?? .label
                label.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                label.numberOfLines = 0
                label.lineBreakMode = .byWordWrapping
                #else
                label.textColor = defaults?.textColor
                label.font = nil
                label.textDirection = 1
                #endif
            }

            if let tv = view as? UITextView {
                tv.text = nil
                #if canImport(UIKit)
                tv.textColor = defaults?.textColor ?? .label
                tv.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                tv.isEditable = false
                tv.isSelectable = true
                tv.isScrollEnabled = false
                tv.textContainerInset = .zero
                tv.textContainer.lineFragmentPadding = 0
                tv.backgroundColor = .clear
                tv.semanticContentAttribute = .unspecified
                #else
                tv.textColor = defaults?.textColor
                tv.font = nil
                tv.textDirection = 1
                #endif
            }

            if let tf = view as? UITextField {
                tf.text = nil
                tf.placeholder = nil
                tf.isSecureTextEntry = false
                tf.isEnabled = true
                #if canImport(UIKit)
                tf.textColor = defaults?.textColor ?? .label
                tf.font = UIFont.systemFont(ofSize: 14.0, weight: .regular)
                tf.keyboardType = .default
                tf.returnKeyType = .default
                tf.autocapitalizationType = .none
                tf.autocorrectionType = .default
                #else
                tf.textColor = defaults?.textColor
                tf.font = nil
                #endif
            }

            if let button = view as? UIButton {
                #if canImport(UIKit)
                button.removeTarget(nil, action: nil, for: .allEvents)
                button.setTitle(nil, for: .normal)
                button.setTitleColor(nil, for: .normal)
                button.isEnabled = true
                button.isSelected = false
                button.isHighlighted = false
                button.transform = .identity
                button.tintColor = nil
                #else
                button.setTitle(nil, for: 0)
                #endif
            }

            #if canImport(UIKit)
            view.transform = .identity
            view.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            for recognizer in view.gestureRecognizers ?? [] where recognizer is NativelyTapGestureRecognizer {
                view.removeGestureRecognizer(recognizer)
            }
            #endif

            // Anchor-point restoration can affect layer position; finish from the
            // same detached zero-frame baseline as a freshly-created object.
            view.frame = .zero
        }
    }

    private func configurePlatformView(_ view: UIView, type: String) {
        if type == "UILabel", let label = view as? NativelyLabel {
            #if canImport(UIKit)
            // Match Phase 6 intrinsic measurement semantics: unconstrained
            // line count with word wrapping under finite width.
            label.numberOfLines = 0
            label.lineBreakMode = .byWordWrapping
            #endif
        }
        if type == "UITextField", let tf = view as? UITextField {
            #if canImport(UIKit)
            tf.backgroundColor = .clear
            #endif
        }
        if type == "UITextView", let tv = view as? UITextView {
            #if canImport(UIKit)
            tv.isEditable = false
            tv.isSelectable = true
            tv.isScrollEnabled = false
            tv.textContainerInset = .zero
            tv.textContainer.lineFragmentPadding = 0
            tv.backgroundColor = .clear
            #endif
        }
    }

    public func argbToUIColor(_ argb: UInt32) -> UIColor {
        let a = CGFloat((argb >> 24) & 0xff) / 255.0
        let r = CGFloat((argb >> 16) & 0xff) / 255.0
        let g = CGFloat((argb >> 8) & 0xff) / 255.0
        let b = CGFloat(argb & 0xff) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }

    public func buildAsymmetricPath(rect: CGRect, state: NodeDecorationState, radiusInset: CGFloat = 0) -> CGPath {
        if state.shape == 1 {
            let shortestSide = min(rect.width, rect.height)
            let circleRect = CGRect(
                x: rect.midX - shortestSide / 2.0,
                y: rect.midY - shortestSide / 2.0,
                width: shortestSide,
                height: shortestSide
            )
            return CGPath(ellipseIn: circleRect, transform: nil)
        }
        if state.shape == 2 || state.isClipOval {
            return CGPath(ellipseIn: rect, transform: nil)
        }
        if let corners = state.borderRadiusCorners, corners.count == 8 {
            let path = CGMutablePath()
            let tlX = max(0, CGFloat(corners[0]) - radiusInset)
            let tlY = max(0, CGFloat(corners[1]) - radiusInset)
            let trX = max(0, CGFloat(corners[2]) - radiusInset)
            let trY = max(0, CGFloat(corners[3]) - radiusInset)
            let brX = max(0, CGFloat(corners[4]) - radiusInset)
            let brY = max(0, CGFloat(corners[5]) - radiusInset)
            let blX = max(0, CGFloat(corners[6]) - radiusInset)
            let blY = max(0, CGFloat(corners[7]) - radiusInset)

            let minX = rect.minX, maxX = rect.maxX
            let minY = rect.minY, maxY = rect.maxY

            let k: CGFloat = 0.5522847498307935
            let invK = 1.0 - k

            path.move(to: CGPoint(x: minX + tlX, y: minY))
            path.addLine(to: CGPoint(x: maxX - trX, y: minY))
            path.addCurve(to: CGPoint(x: maxX, y: minY + trY),
                          control1: CGPoint(x: maxX - trX * invK, y: minY),
                          control2: CGPoint(x: maxX, y: minY + trY * invK))
            path.addLine(to: CGPoint(x: maxX, y: maxY - brY))
            path.addCurve(to: CGPoint(x: maxX - brX, y: maxY),
                          control1: CGPoint(x: maxX, y: maxY - brY * invK),
                          control2: CGPoint(x: maxX - brX * invK, y: maxY))
            path.addLine(to: CGPoint(x: minX + blX, y: maxY))
            path.addCurve(to: CGPoint(x: minX, y: maxY - blY),
                          control1: CGPoint(x: minX + blX * invK, y: maxY),
                          control2: CGPoint(x: minX, y: maxY - blY * invK))
            path.addLine(to: CGPoint(x: minX, y: minY + tlY))
            path.addCurve(to: CGPoint(x: minX + tlX, y: minY),
                          control1: CGPoint(x: minX, y: minY + tlY * invK),
                          control2: CGPoint(x: minX + tlX * invK, y: minY))
            path.closeSubpath()
            return path
        } else if state.borderRadius > 0 {
            let radius = max(0, CGFloat(state.borderRadius) - radiusInset)
            return CGPath(
                roundedRect: rect,
                cornerWidth: radius,
                cornerHeight: radius,
                transform: nil
            )
        } else {
            return CGPath(rect: rect, transform: nil)
        }
    }

    private func imageLogLabel(_ uri: String) -> String {
        guard uri.hasPrefix("http://") || uri.hasPrefix("https://"),
              var components = URLComponents(string: uri) else {
            return uri
        }
        components.query = nil
        components.fragment = nil
        return components.string ?? uri
    }

    private static let diagnosticEventType = "__natively_diagnostic__"

    private func emitImageDiagnostic(_ message: String, nodeId: UInt64) {
        emitDiagnostic(message, nodeId: nodeId)
    }

    /// Developer diagnostics for native-owned stages Dart cannot observe. The
    /// message must not contain application text or query content.
    func emitDiagnostic(_ message: String, nodeId: UInt64) {
        // Native stdout/stderr/unified logging is not reliably forwarded by the
        // managed Flutter runtime. Prefer the already-registered native-to-Dart
        // callback so diagnostics are emitted by Dart and are therefore visible
        // in `natively run` from the first application commit onward.
        if let eventDispatcher {
            let bytes = Array(message.utf8)
            Self.diagnosticEventType.withCString { eventType in
                bytes.withUnsafeBytes { rawBuffer in
                    let payload = rawBuffer.bindMemory(to: UInt8.self).baseAddress
                    eventDispatcher(nodeId, eventType, payload, UInt64(bytes.count))
                }
            }
            return
        }

        // Fallback for host-only tests or startup paths that do not yet have a
        // Dart dispatcher installed.
        if let data = (message + "\n").data(using: .utf8) {
            FileHandle.standardError.write(data)
        }
    }

    @discardableResult
    private func reportImageError(
        state: NodeDecorationState,
        nodeId: UInt64,
        uri: String,
        reason: String
    ) -> String {
        let message = "Natively Image Error [node=\(nodeId)] \(imageLogLabel(uri)): \(reason)"
        state.imageError = message
        emitImageDiagnostic(message, nodeId: nodeId)
        return message
    }

    func bundledAssetImage(named assetName: String, nodeId: UInt64, bundle: Bundle = .main) -> UIImage? {
        let normalized = assetName.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        // Assets declared under `natively.assets` are copied into one managed
        // folder reference so their project-relative keys stay intact without
        // adding every file individually to the Xcode project.
        if let resourceRoot = bundle.resourceURL {
            let managedURL = resourceRoot
                .appendingPathComponent("NativelyAssets", isDirectory: true)
                .appendingPathComponent(normalized)
            if FileManager.default.fileExists(atPath: managedURL.path),
               // UIKit shares immutable bundled resources and evicts unused images under
               // memory pressure. Full paths keep distinct asset keys independent.
               let image = UIImage(named: managedURL.path, in: bundle, compatibleWith: nil) {
                return image
            }
        }

        // Keep direct Runner resources working for existing Natively projects.
        var candidates: [String] = [normalized]
        let basename = URL(fileURLWithPath: normalized).lastPathComponent
        if basename != normalized && !basename.isEmpty {
            candidates.append(basename)
        }

        for candidate in candidates {
            if let image = UIImage(named: candidate) {
                if candidate != normalized {
                    emitImageDiagnostic(
                        "Natively Image Warning [node=\(nodeId)]: asset \"\(assetName)\" " +
                            "resolved as bundled resource \"\(candidate)\". " +
                            "Prefer AssetImage(\"\(candidate)\").",
                        nodeId: nodeId
                    )
                }
                return image
            }

            if let resourceRoot = bundle.resourceURL {
                let url = resourceRoot.appendingPathComponent(candidate)
                if FileManager.default.fileExists(atPath: url.path),
                   let image = UIImage(contentsOfFile: url.path) {
                    return image
                }
            }
        }

        return nil
    }

    private func loadImage(uri: String, nodeId: UInt64) {
        guard let view = nativeView(nodeId) else { return }
        let state = getOrCreateDecorationState(nodeId: nodeId)
        state.imageTask?.cancel()
        state.imageTask = nil

        // A provider change must not leave stale pixels from the previous image.
        state.loadedImage = nil
        state.imageError = nil

        if uri.hasPrefix("http://") || uri.hasPrefix("https://") {
            guard let url = URL(string: uri) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "NetworkImage URL is invalid."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            request.setValue(
                "image/png,image/jpeg,image/webp,image/gif,*/*;q=0.5",
                forHTTPHeaderField: "Accept"
            )
            request.setValue("Natively/0.1", forHTTPHeaderField: "User-Agent")

            // Remove the previous image immediately while loading.
            applyDecorationLayers(view: view, nodeId: nodeId)

            let task = URLSession.shared.dataTask(with: request) { [weak self, weak view] data, response, error in
                guard let self, let view else { return }

                DispatchQueue.main.async {
                    guard self.nativeView(nodeId) === view, state.imageUri == uri else { return }

                    if let error {
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage request failed (\(error.localizedDescription))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    let http = response as? HTTPURLResponse
                    let status = http?.statusCode
                    let contentType = http?.value(forHTTPHeaderField: "Content-Type") ?? "unknown"

                    if let status, !(200...299).contains(status) {
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage request failed with HTTP \(status) " +
                                "(Content-Type: \(contentType))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    guard let data, !data.isEmpty else {
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage response contained no image bytes " +
                                "(Content-Type: \(contentType))."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    guard let image = UIImage(data: data) else {
                        let statusText = status.map(String.init) ?? "unknown"
                        self.reportImageError(
                            state: state,
                            nodeId: nodeId,
                            uri: uri,
                            reason: "NetworkImage response could not be decoded " +
                                "(HTTP \(statusText), Content-Type: \(contentType), \(data.count) bytes)."
                        )
                        self.applyDecorationLayers(view: view, nodeId: nodeId)
                        return
                    }

                    state.loadedImage = image
                    state.imageError = nil
                    self.applyDecorationLayers(view: view, nodeId: nodeId)
                }
            }
            state.imageTask = task
            task.resume()

        } else if uri.hasPrefix("asset://") {
            let assetName = String(uri.dropFirst("asset://".count))
            if let image = bundledAssetImage(named: assetName, nodeId: nodeId) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "Asset \"\(assetName)\" was not found in the iOS application bundle. " +
                        "Declare it under natively.assets in pubspec.yaml and rerun natively run/build, " +
                        "or add it as a native Runner resource."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("file://") {
            let filePath = String(uri.dropFirst("file://".count))
            if !FileManager.default.fileExists(atPath: filePath) {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "FileImage path does not exist: \"\(filePath)\"."
                )
            } else if let image = UIImage(contentsOfFile: filePath) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "FileImage \"\(filePath)\" could not be decoded."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("memory:") {
            let base64 = String(uri.dropFirst("memory:".count))
            guard let data = Data(base64Encoded: base64) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "MemoryImage base64 payload is invalid."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            if let image = UIImage(data: data) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: uri,
                    reason: "MemoryImage bytes are not a decodable image."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else if uri.hasPrefix("data:") {
            guard let commaIndex = uri.firstIndex(of: ",") else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI is malformed."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            let base64 = String(uri[uri.index(after: commaIndex)...])
            guard let data = Data(base64Encoded: base64) else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI contains invalid base64."
                )
                applyDecorationLayers(view: view, nodeId: nodeId)
                return
            }

            if let image = UIImage(data: data) {
                state.loadedImage = image
                state.imageError = nil
            } else {
                reportImageError(
                    state: state,
                    nodeId: nodeId,
                    uri: "data:",
                    reason: "Data image URI bytes could not be decoded."
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        } else {
            reportImageError(
                state: state,
                nodeId: nodeId,
                uri: uri,
                reason: "Unsupported image URI scheme."
            )
            applyDecorationLayers(view: view, nodeId: nodeId)
        }
    }

    public func calculateImageDestRect(bounds: CGRect, imgSize: CGSize, fit: Int, alignment: CGPoint) -> CGRect {
        let bw = imgSize.width
        let bh = imgSize.height
        if bw <= 0 || bh <= 0 { return bounds }

        let scaleX = bounds.width / bw
        let scaleY = bounds.height / bh

        let targetW: CGFloat
        let targetH: CGFloat

        switch fit {
        case 0: // fill
            targetW = bounds.width
            targetH = bounds.height
        case 1: // contain
            let s = min(scaleX, scaleY)
            targetW = bw * s
            targetH = bh * s
        case 2: // cover
            let s = max(scaleX, scaleY)
            targetW = bw * s
            targetH = bh * s
        case 3: // fitWidth
            targetW = bounds.width
            targetH = bh * scaleX
        case 4: // fitHeight
            targetW = bw * scaleY
            targetH = bounds.height
        case 5: // none
            targetW = bw
            targetH = bh
        case 6: // scaleDown
            let s = min(1.0, min(scaleX, scaleY))
            targetW = bw * s
            targetH = bh * s
        default:
            targetW = bounds.width
            targetH = bounds.height
        }

        let left = bounds.minX + (bounds.width - targetW) / 2.0 + alignment.x * (bounds.width - targetW) / 2.0
        let top = bounds.minY + (bounds.height - targetH) / 2.0 + alignment.y * (bounds.height - targetH) / 2.0

        return CGRect(x: left, y: top, width: targetW, height: targetH)
    }

    public func applyDecorationLayers(view: UIView, nodeId: UInt64) {
        guard let state = decorationStates[nodeId] else { return }
        #if canImport(UIKit)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        #endif
        // Only the outer planes follow UIScrollView's bounds origin. Their
        // children and paths use local coordinates or the offset is doubled.
        let viewport = view.bounds
        let bounds = CGRect(origin: .zero, size: viewport.size)
        let path = buildAsymmetricPath(rect: bounds, state: state)

        // 1. Decoration paint planes.
        //
        // UIKit inserts a subview's backing CALayer into view.layer when the
        // child is attached. Phase 9 properties are commonly applied before
        // INSERT_CHILD, so attaching background decoration layers directly to
        // view.layer makes their final paint order depend on mutation order.
        //
        // Keep background and foreground decoration in explicit retained
        // planes instead:
        //
        //   background decoration (z = -1000)
        //   native child UIView layers (z = 0)
        //   foreground decoration (z = +1000)
        //
        // This makes Flutter's DecoratedBox.position semantics independent of
        // whether SET_PROPERTY or INSERT_CHILD happened first.
        if state.isForeground {
            state.backgroundLayer?.removeFromSuperlayer()
            state.backgroundLayer = nil

            if state.foregroundLayer == nil {
                let fg = CALayer()
                fg.zPosition = 1000
                view.layer.addSublayer(fg)
                state.foregroundLayer = fg
            } else if state.foregroundLayer?.superlayer !== view.layer {
                state.foregroundLayer?.removeFromSuperlayer()
                if let fg = state.foregroundLayer {
                    view.layer.addSublayer(fg)
                }
            }

            state.foregroundLayer?.frame = viewport
            view.backgroundColor = nil
            if let bg = state.backgroundColor, state.backgroundBlendMode == nil {
                state.foregroundLayer?.backgroundColor = argbToUIColor(bg).cgColor
            } else {
                state.foregroundLayer?.backgroundColor = nil
            }
        } else {
            state.foregroundLayer?.removeFromSuperlayer()
            state.foregroundLayer = nil

            if state.backgroundLayer == nil {
                let bg = CALayer()
                bg.zPosition = -1000
                view.layer.insertSublayer(bg, at: 0)
                state.backgroundLayer = bg
            } else if state.backgroundLayer?.superlayer !== view.layer {
                state.backgroundLayer?.removeFromSuperlayer()
                if let bg = state.backgroundLayer {
                    view.layer.insertSublayer(bg, at: 0)
                }
            }

            state.backgroundLayer?.frame = viewport
            if let bg = state.backgroundColor, state.backgroundBlendMode == nil {
                view.backgroundColor = argbToUIColor(bg)
            } else {
                // Removing a decoration colour must not leave UIKit's previous
                // UIView background behind.
                view.backgroundColor = nil
            }
        }

        let hostLayer: CALayer = state.isForeground
            ? (state.foregroundLayer ?? view.layer)
            : (state.backgroundLayer ?? view.layer)

        // A compositing filter must be scoped to decoration paint, rather than
        // UIView/CALayer ownership that also contains child content.  A plain
        // UIColor background cannot carry that filter, so it becomes a retained
        // decoration sublayer only while a background blend mode is active.
        if let bg = state.backgroundColor, state.backgroundBlendMode != nil {
            let cl = state.colorLayer ?? CALayer()
            cl.frame = bounds
            cl.backgroundColor = argbToUIColor(bg).cgColor
            cl.mask = {
                let mask = CAShapeLayer()
                mask.path = path
                return mask
            }()
            if cl.superlayer !== hostLayer {
                cl.removeFromSuperlayer()
                hostLayer.insertSublayer(cl, at: 0)
            }
            state.colorLayer = cl
        } else {
            state.colorLayer?.removeFromSuperlayer()
            state.colorLayer = nil
        }

        // 2. Background Color (applied in foreground logic above)

        // 3. Transform with pivot / alignment / origin
        if let s = state.rawTransformString {
            let nums = s.split(separator: ",").compactMap { Double($0) }
            if nums.count == 16 {
                var m = CATransform3DIdentity
                m.m11 = CGFloat(nums[0])
                m.m12 = CGFloat(nums[1])
                m.m13 = CGFloat(nums[2])
                m.m14 = CGFloat(nums[3])
                m.m21 = CGFloat(nums[4])
                m.m22 = CGFloat(nums[5])
                m.m23 = CGFloat(nums[6])
                m.m24 = CGFloat(nums[7])
                m.m31 = CGFloat(nums[8])
                m.m32 = CGFloat(nums[9])
                m.m33 = CGFloat(nums[10])
                m.m34 = CGFloat(nums[11])
                m.m41 = CGFloat(nums[12])
                m.m42 = CGFloat(nums[13])
                m.m43 = CGFloat(nums[14])
                m.m44 = CGFloat(nums[15])

                let anchorX = bounds.width * 0.5
                let anchorY = bounds.height * 0.5
                let pivotX = (state.transformAlignment != nil ? (CGFloat(state.transformAlignment!.x + 1.0) / 2.0 * bounds.width) : 0) + (state.transformOrigin != nil ? CGFloat(state.transformOrigin!.x) : 0)
                let pivotY = (state.transformAlignment != nil ? (CGFloat(state.transformAlignment!.y + 1.0) / 2.0 * bounds.height) : 0) + (state.transformOrigin != nil ? CGFloat(state.transformOrigin!.y) : 0)

                var t = CATransform3DMakeTranslation(pivotX - anchorX, pivotY - anchorY, 0)
                t = CATransform3DConcat(m, t)
                t = CATransform3DTranslate(t, -(pivotX - anchorX), -(pivotY - anchorY), 0)
                view.layer.transform = t
            }
        } else {
            view.layer.transform = CATransform3DIdentity
        }

        // 4. Corner radius on the owning view.
        //
        // Borders are intentionally NOT rendered through view.layer.borderWidth.
        // CALayer's built-in border paints above subview layers, which violates
        // Flutter DecoratedBox.background ordering: a child must be able to
        // paint over a background border. All Phase 9 borders are rendered into
        // the selected background/foreground decoration plane below.
        let isUniformRect = state.shape == 0 && state.borderRadiusCorners == nil
        view.layer.cornerRadius = isUniformRect ? CGFloat(state.borderRadius) : 0
        view.layer.borderWidth = 0
        view.layer.borderColor = nil

        // 5. Clipping
        if state.clipBehavior != 0 {
            let mask = state.maskLayer ?? CAShapeLayer()
            mask.frame = viewport
            mask.path = path
            view.layer.mask = mask
            view.clipsToBounds = true
            state.maskLayer = mask
        } else {
            if view.layer.mask === state.maskLayer {
                view.layer.mask = nil
            }
            state.maskLayer = nil
            // No decorative clip is not permission to disable a native
            // scroll viewport's clipping. UITextView inherits UIScrollView.
            view.clipsToBounds = view is UIScrollView
        }

        // 5. Multiple Shadows
        for sl in state.shadowLayers {
            sl.removeFromSuperlayer()
        }
        state.shadowLayers.removeAll()

        if !state.shadows.isEmpty {
            for shadow in state.shadows {
                let sl = CALayer()
                sl.frame = bounds
                let c = argbToUIColor(shadow.color)
                sl.shadowColor = c.cgColor
                sl.shadowOpacity = Float((shadow.color >> 24) & 0xFF) / 255.0
                sl.shadowOffset = CGSize(width: CGFloat(shadow.dx), height: CGFloat(shadow.dy))
                sl.shadowRadius = CGFloat(shadow.blur / 2.0)
                if shadow.spread != 0 {
                    let spreadRect = bounds.insetBy(dx: -CGFloat(shadow.spread), dy: -CGFloat(shadow.spread))
                    sl.shadowPath = buildAsymmetricPath(rect: spreadRect, state: state)
                } else {
                    sl.shadowPath = path
                }
                hostLayer.insertSublayer(sl, at: 0)
                state.shadowLayers.append(sl)
            }
        }

        // 6. Gradient
        if let gType = state.gradientType, let gColors = state.gradientColors {
            let gl = state.gradientLayer ?? CAGradientLayer()
            gl.frame = bounds
            let colorInts = gColors.split(separator: ",").compactMap { UInt32($0) }
            gl.colors = colorInts.compactMap { argbToUIColor($0).cgColor }

            if let gStops = state.gradientStops, !gStops.isEmpty {
                let stops = gStops.split(separator: ",").compactMap { Double($0) }
                gl.locations = stops.map { NSNumber(value: $0) }
            } else {
                gl.locations = nil
            }

            let parts = gType.split(separator: ",")
            let kind = String(parts.first ?? "")
            if kind == "linear" {
                gl.type = .axial
                if parts.count >= 6,
                   let bx = Double(parts[1]), let by = Double(parts[2]),
                   let ex = Double(parts[3]), let ey = Double(parts[4]) {
                    gl.startPoint = CGPoint(x: (CGFloat(bx) + 1.0) / 2.0, y: (CGFloat(by) + 1.0) / 2.0)
                    gl.endPoint = CGPoint(x: (CGFloat(ex) + 1.0) / 2.0, y: (CGFloat(ey) + 1.0) / 2.0)
                }
                if parts.count >= 7, let rot = Double(parts[6]), rot != 0 {
                    gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                } else {
                    gl.transform = CATransform3DIdentity
                }
            } else if kind == "radial" {
                gl.type = .radial
                if parts.count >= 4,
                   let cx = Double(parts[1]), let cy = Double(parts[2]),
                   let r = Double(parts[3]) {
                    let center = CGPoint(x: (CGFloat(cx) + 1.0) / 2.0, y: (CGFloat(cy) + 1.0) / 2.0)
                    gl.startPoint = center
                    let shortestSide = min(bounds.width, bounds.height)
                    let rx = CGFloat(r) * shortestSide / max(1.0, bounds.width)
                    let ry = CGFloat(r) * shortestSide / max(1.0, bounds.height)
                    gl.endPoint = CGPoint(x: center.x + rx, y: center.y + ry)
                }
                if parts.count >= 9, let rot = Double(parts[8]), rot != 0 {
                    gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                } else {
                    gl.transform = CATransform3DIdentity
                }
            } else if kind == "sweep" {
                gl.type = .conic
                if parts.count >= 3,
                   let cx = Double(parts[1]), let cy = Double(parts[2]) {
                    gl.startPoint = CGPoint(x: (CGFloat(cx) + 1.0) / 2.0, y: (CGFloat(cy) + 1.0) / 2.0)
                    gl.endPoint = CGPoint(x: 1.0, y: 0.5)
                    var rot = 0.0
                    if parts.count >= 5, let startAngle = Double(parts[3]) {
                        rot = startAngle
                    }
                    if parts.count >= 7, let r = Double(parts[6]) {
                        rot += r
                    }
                    if rot != 0 {
                        gl.transform = CATransform3DMakeRotation(CGFloat(rot), 0, 0, 1)
                    } else {
                        gl.transform = CATransform3DIdentity
                    }
                }
            }

            let gMask = CAShapeLayer()
            gMask.path = path
            gl.mask = gMask

            // The same decoration state may move between the background view
            // layer and the retained foreground layer.  A non-nil superlayer
            // does not establish that it is still owned by the correct host.
            if gl.superlayer !== hostLayer {
                gl.removeFromSuperlayer()
                hostLayer.insertSublayer(gl, at: UInt32(state.colorLayer != nil ? 1 : 0))
            }
            state.gradientLayer = gl
        } else {
            state.gradientLayer?.removeFromSuperlayer()
            state.gradientLayer = nil
        }

        // 7. Decoration Image
        if let img = state.loadedImage {
            let il = state.imageLayer ?? CALayer()
            il.sublayers?.removeAll()
            let rawSize = CGSize(width: CGFloat(img.cgImage?.width ?? 100), height: CGFloat(img.cgImage?.height ?? 100))
            let sFactor = CGFloat(max(0.001, state.imageScale))
            let logicalSize = CGSize(width: rawSize.width / sFactor, height: rawSize.height / sFactor)
            let destRect = calculateImageDestRect(bounds: bounds, imgSize: logicalSize, fit: state.imageFit, alignment: state.imageAlignment)

            il.frame = bounds
            il.opacity = Float(state.imageOpacity)

            switch state.imageRepeat {
            case 0: // repeat (both X and Y)
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var x = destRect.minX
                    while x > bounds.minX { x -= destRect.width }
                    while x < bounds.maxX {
                        var y = destRect.minY
                        while y > bounds.minY { y -= destRect.height }
                        while y < bounds.maxY {
                            let tile = CALayer()
                            tile.frame = CGRect(x: x, y: y, width: destRect.width, height: destRect.height)
                            tile.contents = img.cgImage
                            tile.contentsGravity = .resize
                            il.addSublayer(tile)
                            y += destRect.height
                        }
                        x += destRect.width
                    }
                }
            case 1: // repeatX
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var x = destRect.minX
                    while x > bounds.minX { x -= destRect.width }
                    while x < bounds.maxX {
                        let tile = CALayer()
                        tile.frame = CGRect(x: x, y: destRect.minY, width: destRect.width, height: destRect.height)
                        tile.contents = img.cgImage
                        tile.contentsGravity = .resize
                        il.addSublayer(tile)
                        x += destRect.width
                    }
                }
            case 2: // repeatY
                il.contents = nil
                if destRect.width > 0 && destRect.height > 0 {
                    var y = destRect.minY
                    while y > bounds.minY { y -= destRect.height }
                    while y < bounds.maxY {
                        let tile = CALayer()
                        tile.frame = CGRect(x: destRect.minX, y: y, width: destRect.width, height: destRect.height)
                        tile.contents = img.cgImage
                        tile.contentsGravity = .resize
                        il.addSublayer(tile)
                        y += destRect.height
                    }
                }
            default: // noRepeat (3)
                il.contents = nil
                let single = CALayer()
                single.frame = destRect
                single.contents = img.cgImage
                single.contentsGravity = .resize
                il.addSublayer(single)
            }

            let imgMask = CAShapeLayer()
            imgMask.path = path
            il.mask = imgMask

            if il.superlayer !== hostLayer {
                il.removeFromSuperlayer()
                hostLayer.insertSublayer(il, at: UInt32(state.gradientLayer != nil ? 1 : 0))
            }
            state.imageLayer = il
        } else {
            state.imageLayer?.removeFromSuperlayer()
            state.imageLayer = nil
        }

        // 8. Borders
        for b in state.borderLayers {
            b.removeFromSuperlayer()
        }
        state.borderLayers.removeAll()

        if let borders = state.perSideBorders {
            if borders.top.width > 0 && borders.top.style == 1 {
                let tl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX, y: bounds.minY + CGFloat(borders.top.width / 2.0)))
                p.addLine(to: CGPoint(x: bounds.maxX, y: bounds.minY + CGFloat(borders.top.width / 2.0)))
                tl.path = p
                tl.lineWidth = CGFloat(borders.top.width)
                tl.strokeColor = argbToUIColor(borders.top.color).cgColor
                tl.fillColor = nil
                hostLayer.addSublayer(tl)
                state.borderLayers.append(tl)
            }
            if borders.right.width > 0 && borders.right.style == 1 {
                let rl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.maxX - CGFloat(borders.right.width / 2.0), y: bounds.minY))
                p.addLine(to: CGPoint(x: bounds.maxX - CGFloat(borders.right.width / 2.0), y: bounds.maxY))
                rl.path = p
                rl.lineWidth = CGFloat(borders.right.width)
                rl.strokeColor = argbToUIColor(borders.right.color).cgColor
                rl.fillColor = nil
                hostLayer.addSublayer(rl)
                state.borderLayers.append(rl)
            }
            if borders.bottom.width > 0 && borders.bottom.style == 1 {
                let bl = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX, y: bounds.maxY - CGFloat(borders.bottom.width / 2.0)))
                p.addLine(to: CGPoint(x: bounds.maxX, y: bounds.maxY - CGFloat(borders.bottom.width / 2.0)))
                bl.path = p
                bl.lineWidth = CGFloat(borders.bottom.width)
                bl.strokeColor = argbToUIColor(borders.bottom.color).cgColor
                bl.fillColor = nil
                hostLayer.addSublayer(bl)
                state.borderLayers.append(bl)
            }
            if borders.left.width > 0 && borders.left.style == 1 {
                let ll = CAShapeLayer()
                let p = CGMutablePath()
                p.move(to: CGPoint(x: bounds.minX + CGFloat(borders.left.width / 2.0), y: bounds.minY))
                p.addLine(to: CGPoint(x: bounds.minX + CGFloat(borders.left.width / 2.0), y: bounds.maxY))
                ll.path = p
                ll.lineWidth = CGFloat(borders.left.width)
                ll.strokeColor = argbToUIColor(borders.left.color).cgColor
                ll.fillColor = nil
                hostLayer.addSublayer(ll)
                state.borderLayers.append(ll)
            }
        } else if let w = state.borderWidth, w > 0, state.borderStyle == 1, let argb = state.borderColor {
            // Flutter's default BorderSide is inside-aligned. Render the
            // uniform border as a filled outer-minus-inner ring in the active
            // decoration paint plane. Besides matching the geometry more
            // closely, this makes background borders paint below child UIViews
            // and foreground borders paint above them.
            let width = CGFloat(w)
            let ringPath = CGMutablePath()
            ringPath.addPath(path)

            let innerRect = bounds.insetBy(dx: width, dy: width)
            if innerRect.width > 0, innerRect.height > 0 {
                ringPath.addPath(
                    buildAsymmetricPath(
                        rect: innerRect,
                        state: state,
                        radiusInset: width
                    )
                )
            }

            let bl = CAShapeLayer()
            bl.frame = bounds
            bl.path = ringPath
            bl.fillRule = .evenOdd
            bl.fillColor = argbToUIColor(argb).cgColor
            bl.strokeColor = nil
            hostLayer.addSublayer(bl)
            state.borderLayers.append(bl)
        }

        // 9. Blend Mode.  The filter belongs to the decoration paint layers,
        // never view.layer: the latter would blend child content as well.
        if let bm = state.backgroundBlendMode {
            let filterName: String?
            switch bm {
            case 0: filterName = "clear"
            case 1: filterName = "copy"
            case 3: filterName = nil // normal srcOver
            case 11: filterName = "xor"
            case 12: filterName = "plusLighter"
            case 14: filterName = "screenBlendMode"
            case 15: filterName = "overlayBlendMode"
            case 16: filterName = "darkenBlendMode"
            case 17: filterName = "lightenBlendMode"
            case 18: filterName = "colorDodgeBlendMode"
            case 19: filterName = "colorBurnBlendMode"
            case 20: filterName = "hardLightBlendMode"
            case 21: filterName = "softLightBlendMode"
            case 22: filterName = "differenceBlendMode"
            case 23: filterName = "exclusionBlendMode"
            case 24: filterName = "multiplyBlendMode"
            case 25: filterName = "hueBlendMode"
            case 26: filterName = "saturationBlendMode"
            case 27: filterName = "colorBlendMode"
            case 28: filterName = "luminosityBlendMode"
            default: filterName = nil
            }
            state.colorLayer?.compositingFilter = filterName
            state.gradientLayer?.compositingFilter = filterName
            state.imageLayer?.compositingFilter = nil
        } else {
            state.colorLayer?.compositingFilter = nil
            state.gradientLayer?.compositingFilter = nil
        }
    }

    public override init() { super.init() }

    #if canImport(UIKit)
    private func ensureEnvironmentObservers() {
        guard rootView != nil, environmentObservers.isEmpty else { return }
        let center = NotificationCenter.default
        for name in [UIAccessibility.reduceMotionStatusDidChangeNotification,
                     UIAccessibility.darkerSystemColorsStatusDidChangeNotification] {
            environmentObservers.append(center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in _ = self?.updateEnvironment()
            })
        }
        for name in [UIApplication.didBecomeActiveNotification, NSLocale.currentLocaleDidChangeNotification] {
            environmentObservers.append(center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] _ in _ = self?.updateEnvironment(forceMeasurementContext: true)
            })
        }
        environmentObservers.append(
            center.addObserver(
                forName: UIResponder.keyboardWillChangeFrameNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self else { return }
                let previousFrame = self.keyboardFrameInScreen
                self.keyboardFrameInScreen = notification.userInfo?[
                    UIResponder.keyboardFrameEndUserInfoKey
                ] as? CGRect
                let snapshot = self.sampleEnvironment()
                let stillOccluded = snapshot.viewInsetsLeft > 0 ||
                    snapshot.viewInsetsTop > 0 ||
                    snapshot.viewInsetsRight > 0 ||
                    snapshot.viewInsetsBottom > 0
                if stillOccluded {
                    _ = self.updateEnvironment()
                    for owner in Array(self.pageNavigators.values) { owner.refreshEnvironment() }
                } else {
                    // A will-change notification carries the final off-screen
                    // frame before the dismissal animation completes. Keep the
                    // old Dart occlusion until keyboardDidHide, but start
                    // returning any keyboard-only scroll range to its normal
                    // extent now so the content settles alongside the keyboard.
                    let durationSeconds = (notification.userInfo?[
                        UIResponder.keyboardAnimationDurationUserInfoKey
                    ] as? NSNumber)?.doubleValue ?? 0.25
                    let durationMicros = UInt32(
                        max(0.0, min(durationSeconds * 1_000_000.0, Double(UInt32.max)))
                    )
                    let nativeCurve = (notification.userInfo?[
                        UIResponder.keyboardAnimationCurveUserInfoKey
                    ] as? NSNumber)?.intValue ?? UIView.AnimationCurve.easeInOut.rawValue
                    let curveId: UInt8
                    switch nativeCurve {
                    case UIView.AnimationCurve.linear.rawValue:
                        curveId = 0
                    case UIView.AnimationCurve.easeIn.rawValue:
                        curveId = 2
                    case UIView.AnimationCurve.easeOut.rawValue:
                        curveId = 3
                    default:
                        curveId = 4
                    }
                    for node in self.platformNodes.values {
                        guard case .view(let view) = node else { continue }
                        (view as? NativelyScrollView)?.beginKeyboardRangeCleanup(
                            durationMicros: durationMicros,
                            curveId: curveId
                        )
                    }
                    self.keyboardFrameInScreen = previousFrame
                }
            }
        )
        environmentObservers.append(
            center.addObserver(
                forName: UIResponder.keyboardDidHideNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                self.keyboardFrameInScreen = nil
                for node in self.platformNodes.values {
                    guard case .view(let view) = node else { continue }
                    (view as? NativelyScrollView)?.clearKeyboardRangeWhenHidden(animated: true)
                }
                _ = self.updateEnvironment()
                for owner in Array(self.pageNavigators.values) { owner.refreshEnvironment() }
            }
        )
        environmentObservers.append(
            center.addObserver(
                forName: UIContentSizeCategory.didChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                _ = self?.updateEnvironment(forceMeasurementContext: true)
            }
        )
    }

    private func disposeEnvironmentObservers() {
        let center = NotificationCenter.default
        for observer in environmentObservers { center.removeObserver(observer) }
        environmentObservers.removeAll()
    }
    #endif

    deinit {
        #if canImport(UIKit)
        disposeEnvironmentObservers()
        #endif
    }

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

        guard let view = nativeView(nodeId) else {
            return .unknownNodeId
        }
        guard nodeParents[nodeId] == nil else {
            return .invalidParent
        }
        #if canImport(UIKit)
        // Presentation ownership is not a logical node-parent edge. A staged
        // or detached exit root remains reserved until navigation releases it.
        guard !pageNavigators.values.contains(where: { $0.ownedRoots.contains(nodeId) }) else {
            return .invalidParent
        }
        #endif

        if let previous = mountedContentRoot, previous != nodeId {
            nativeView(previous)?.removeFromSuperview()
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

        if commands.count == 1 {
            switch commands[0] {
            case .publicationStage(let command): return stagePublication(command)
            case .publicationPublish(let command): return publishPublication(command)
            case .publicationAbort(let command): return abortPublication(command)
            case .publicationQueryStatus(let identity): return queryPublicationStatus(identity)
            default: break
            }
        }

        if commands.contains(where: { command in
            switch command {
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus: return true
            default: return false
            }
        }) { return .invalidPublication }

        return applyDecodedMutations(commands)
    }

    private func applyDecodedMutations(
        _ commands: [NativelyCommand],
        stagingBoundary: UInt64? = nil,
        publishingBoundary: UInt64? = nil,
        validateOnly: Bool = false
    ) -> NativelyWireError {

        let openings = commands.compactMap { command -> NativelyPublicationOpen? in
            if case .publicationOpen(let open) = command { return open }
            return nil
        }

        guard openings.count <= 1 else { return .invalidPublication }
        if let open = openings.first {
            guard case .publicationOpen = commands.first else { return .invalidPublication }
            let result = openPublication(open, validateOnly: true)
            guard result == .ok else { return result }
        }

        // Shadow state for Phase A validation.
        var nodes = Set(platformNodes.keys)
        var types = platformNodes.compactMapValues { node -> String? in
            guard case .view(let view) = node else { return nil }
            if view is NativelyTextView { return "NativelyTextView" }
            if view is UILabel { return "UILabel" }
            if view is UITextView { return "UITextView" }
            if view is UITextField { return "UITextField" }
            if view is UIButton { return "UIButton" }
            if view is UIScrollView { return "UIScrollView" }
            return "UIView"
        }

        #if canImport(UIKit)
        for (id, node) in platformNodes {
            if case .item = node { types[id] = "AppBarIconButton" }
            if case .appBar = node { types[id] = "AppBar" }
            if case .view(let view) = node, view is NativelyAppBarSearch { types[id] = "AppBarSearch" }
        }
        #endif
        for (id, properties) in configuredButtonProperties {
            if types[id] != "AppBarIconButton" && types[id] != "AppBar" {
                types[id] = properties["buttonFamily"] == .intValue(2) ? "IconButton" : "TextButton"
            }
        }
        #if canImport(UIKit)
        var searchProperties = platformNodes.compactMapValues { node -> [String: NativelyValue]? in
            if case .view(let view) = node { return (view as? NativelyAppBarSearch)?.properties }
            return nil
        }
        #endif
        var shadowButtonProperties = configuredButtonProperties
        var changedButtons = Set<UInt64>()
        var buttonCreations: [UInt64: Int] = [:]
        var deletedButtonCreations: [Int: [String: NativelyValue]] = [:]
        var deletedButtonTypes: [Int: String] = [:]

        var parents = nodeParents
        var children = childrenMap
        var shadowEvents = registeredEvents

        let retainedHolds = publicationHolds.values.filter {
            $0.command.identity.boundaryNodeId != publishingBoundary
        }
        let retainedRoots: [UInt64] = retainedHolds.flatMap {
            [$0.command.oldRootId] + $0.command.additionalExitRootIds
        }
        let openingRoots: [UInt64] = openings.flatMap {
            [$0.oldRootId] + $0.additionalExitRootIds
        }
        let heldRoots = Set((retainedRoots + openingRoots).filter { $0 != 0 })

        let heldCandidates = Set(publicationHolds.values.compactMap {
            $0.command.identity.candidateRootId == 0 ? nil : $0.command.identity.candidateRootId
        }).union(openings.compactMap { $0.identity.candidateRootId == 0 ? nil : $0.identity.candidateRootId })

        let heldSlots = heldRoots.compactMap { root -> (boundary: UInt64, old: UInt64, index: Int)? in
            guard let parent = nodeParents[root],
                  let index = childrenMap[parent]?.firstIndex(of: root) else { return nil }
            return (parent, root, index)
        }

        func isInsideHeldBranch(_ id: UInt64) -> Bool {
            var current: UInt64? = id
            while let node = current {
                if heldRoots.contains(node) { return true }
                current = parents[node]
            }
            return false
        }

        func isInsidePublishingOldBranch(_ id: UInt64) -> Bool {
            // PUBLISH has already checked that the old native owner has no
            // active interaction. Its retained object can finish retirement
            // after the canonical handoff removes this published branch.
            guard let publishingBoundary,
                  let hold = publicationHolds[publishingBoundary] else { return false }
            let roots = Set([hold.command.oldRootId] + hold.command.additionalExitRootIds)
            var current: UInt64? = id
            while let node = current {
                if roots.contains(node) { return true }
                current = nodeParents[node]
            }
            return false
        }

        func containsHeldBranch(_ id: UInt64) -> Bool {
            for old in heldRoots {
                var current: UInt64? = old
                while let node = current {
                    if node == id { return true }
                    current = parents[node]
                }
            }
            return false
        }

        func preservesHeldSlots(_ parent: UInt64, _ nextChildren: [UInt64]) -> Bool {
            heldSlots.allSatisfy { slot in
                slot.boundary != parent ||
                    (nextChildren.indices.contains(slot.index) && nextChildren[slot.index] == slot.old)
            }
        }

        #if canImport(UIKit)
        var navigationRoots = Set(pageNavigators.values.flatMap { $0.ownedRoots })
        var navigationContainers = Set<UInt64>()
        let navigatorIds = Set(pageNavigators.keys).union(commands.compactMap { command -> UInt64? in
            if case .navigation(let value) = command { return value.identity.navigator }
            return nil
        })

        for navigator in navigatorIds where nativeView(navigator) != nil {
            var node: UInt64? = navigator
            while let current = node, navigationContainers.insert(current).inserted { node = nodeParents[current] }
        }

        var navigationReady: [UInt64: Set<UInt64>] = [:]
        var navigationTransitions = Set<UInt64>()
        #endif

        // ---------------------------------------------------------------------
        // Phase A: Validate complete semantic batch against shadow state.
        // ---------------------------------------------------------------------
        for (commandIndex, command) in commands.enumerated() {
            if stagingBoundary == nil {
                let ids: [UInt64]
                switch command {
                case .publicationOpen, .publicationStage, .publicationPublish,
                     .publicationAbort, .publicationQueryStatus:
                    ids = []
                case .navigation(let value): ids = [value.identity.navigator]
                case .createNode(let id, _), .deleteNode(let id), .setFrame(let id, _, _, _, _),
                     .setProperty(let id, _, _), .registerEvent(let id, _),
                     .unregisterEvent(let id, _), .scrollTo(let id, _, _, _, _),
                     .correctScrollOffset(let id, _), .searchActive(let id, _),
                     .ensureVisible(let id, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _):
                    ids = [id]
                case .insertChild(let parent, let child, _),
                     .moveChild(let parent, let child, _), .removeChild(let parent, let child):
                    ids = [parent, child]
                }
                if ids.contains(where: {
                    isStagedPublicationNode($0) && stagedNodeOwners[$0] != publishingBoundary
                }) { return .invalidPublication }
            }

            switch command {
            case .publicationOpen:
                break
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus:
                return .invalidPublication
            case .navigation(let command):
                // OPEN removes application authority, not the old native
                // owner's right to finish an already accepted transition.
                guard command.action == 4 ||
                        !isInsideHeldBranch(command.identity.navigator) else {
                    return .invalidPublication
                }

                #if canImport(UIKit)
                let owner = pageNavigators[command.identity.navigator]

                do {
                    if [1, 3, 4, 6].contains(command.action), !navigationTransitions.insert(command.identity.navigator).inserted { return .invalidNavigation }
                    if command.action == 1 {
                        if owner == nil {
                            let navigator = command.identity.navigator
                            guard let parent = presentationController, let parentView = parent.viewIfLoaded,
                                  let container = nativeView(navigator), type(of: container) == UIView.self,
                                  container.window != nil,
                                  container === parentView || container.isDescendant(of: parentView) else { return .navigationUnavailable }
                            guard command.identity.epoch == navigationEpoch, navigationEpoch != 0,
                                  command.identity.transaction % 2 == 1,
                                  (children[navigator] ?? []).isEmpty, container.subviews.isEmpty else { return .invalidNavigation }
                            let desired = try command.project(committed: [], revision: 0, rootAvailable: { nodes.contains($0) })
                            guard desired.dropLast().allSatisfy({ $0.kind == 0 }),
                                  desired.allSatisfy({ route in
                                !navigationContainers.contains(route.root) &&
                                !navigationRoots.contains(route.root) && parents[route.root] == nil &&
                                nativeView(route.root)?.superview == nil
                            }) else { return .invalidNavigation }
                            navigationRoots.formUnion(desired.map(\.root))
                        } else if let desired = try owner!.projectPreparation(command, rootAvailable: { nodes.contains($0) },
                            rootUnowned: { !navigationRoots.contains($0) && parents[$0] == nil && nativeView($0)?.superview == nil }) {
                            navigationRoots.formUnion(desired.map(\.root))
                        }
                    } else {
                        guard let owner else {
                            guard let prior = retiredNavigators[command.identity.navigator],
                                  prior.command.identity == command.identity,
                                  (command.action == 5 || (command.action == 6 && prior.command == command)) else { return .navigationUnavailable }
                            continue
                        }

                        guard owner.acceptsControl(command, readyInBatch: navigationReady[command.identity.navigator] ?? []) else { return .invalidNavigation }
                        if command.action == 2 {
                            guard let root = owner.rootForPresentation(command.presentation), nodes.contains(root), parents[root] == nil else { return .invalidParent }
                            navigationReady[command.identity.navigator, default: []].insert(command.presentation)
                        }

                        if command.action == 4 { navigationRoots.subtract(owner.releasableRoots(command) ?? []) }
                    }
                } catch let error as NativelyWireError { return error }
                  catch { return .invalidNavigation }
                #else
                return .navigationUnavailable
                #endif
            case .createNode(let id, let type):
                guard !heldCandidates.contains(id) || stagingBoundary != nil || publishingBoundary != nil else {
                    return .invalidPublication
                }
                guard ["UIView", "UILabel", "UITextField", "UITextView", "NativelyTextView", "UIButton", "TextButton", "IconButton", "AppBar", "AppBarSearch", "AppBarIconButton", "UIScrollView", "ScrollView"].contains(type) else {
                    return .unsupportedViewType
                }
                guard !nodes.contains(id) else {
                    return .duplicateNodeId
                }
                nodes.insert(id)
                types[id] = type
                children[id] = []
                #if canImport(UIKit)
                if type == "AppBarSearch" { searchProperties[id] = [:] }
                #endif
                if ["TextButton", "IconButton", "AppBarIconButton", "AppBar"].contains(type) {
                    shadowButtonProperties[id] = [:]
                    changedButtons.insert(id)
                    buttonCreations[id] = commandIndex
                }

            case .deleteNode(let id):
                guard !containsHeldBranch(id) else { return .invalidPublication }
                #if canImport(UIKit)
                guard (!navigationRoots.contains(id) && !navigationContainers.contains(id)) ||
                        isInsidePublishingOldBranch(id) else { return .invalidParent }
                #endif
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
                let deletedType = types[id]
                nodes.remove(id)
                types.removeValue(forKey: id)
                children.removeValue(forKey: id)
                if let creation = buttonCreations.removeValue(forKey: id),
                   let properties = shadowButtonProperties[id] {
                    deletedButtonCreations[creation] = properties
                    deletedButtonTypes[creation] = deletedType
                }
                shadowButtonProperties.removeValue(forKey: id)
                changedButtons.remove(id)

            case .insertChild(let parentId, let childId, let index):
                guard !isInsideHeldBranch(parentId), !isInsideHeldBranch(childId) else {
                    return .invalidPublication
                }
                #if canImport(UIKit)
                guard !navigationRoots.contains(childId), !navigatorIds.contains(parentId) else { return .invalidParent }
                #endif
                guard parentId != childId else {
                    return .selfParenting
                }
                guard nodes.contains(parentId), nodes.contains(childId) else {
                    return .unknownNodeId
                }
                guard !["TextButton", "IconButton", "AppBarIconButton"].contains(types[parentId] ?? "") else { return .invalidParent }
                // Canonical reparenting requires RemoveChild then InsertChild.
                guard parents[childId] == nil else {
                    return .invalidParent
                }
                var list = children[parentId] ?? []
                guard !list.contains(childId), index >= 0, index <= list.count else {
                    return .invalidChildIndex
                }
                list.insert(childId, at: index)
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list
                parents[childId] = parentId

            case .removeChild(let parentId, let childId):
                guard !isInsideHeldBranch(parentId), !containsHeldBranch(childId) else {
                    return .invalidPublication
                }
                #if canImport(UIKit)
                guard !navigationContainers.contains(childId) ||
                        isInsidePublishingOldBranch(childId) else { return .invalidParent }
                #endif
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
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list
                parents.removeValue(forKey: childId)

            case .moveChild(let parentId, let childId, let newIndex):
                guard !isInsideHeldBranch(parentId), !isInsideHeldBranch(childId) else {
                    return .invalidPublication
                }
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
                guard preservesHeldSlots(parentId, list) else { return .invalidPublication }
                children[parentId] = list

            case .setFrame(let id, _, _, let w, let h):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard !["AppBarIconButton", "AppBar"].contains(types[id] ?? ""), w >= 0, h >= 0 else {
                    return .invalidGeometry
                }

            case .setProperty(let id, let name, let value):
                guard !isInsideHeldBranch(id),
                      !heldSlots.contains(where: { $0.boundary == id }) else {
                    return .invalidPublication
                }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard validatePropertyType(viewType: types[id], name: name, value: value) else {
                    return .invalidPropertyType
                }
                #if canImport(UIKit)
                if types[id] == "AppBarSearch" {
                    if value == .nullValue { searchProperties[id]?.removeValue(forKey: name) }
                    else { searchProperties[id]?[name] = value }
                }
                #endif
                if ["TextButton", "IconButton", "AppBarIconButton", "AppBar"].contains(types[id] ?? "") {
                    if case .nullValue = value { shadowButtonProperties[id]?.removeValue(forKey: name) }
                    else { shadowButtonProperties[id]?[name] = value }
                    changedButtons.insert(id)
                }

            case .registerEvent(let id, let eventType):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard types[id] != "AppBar", (eventType == "navigation" && types[id] == "UIView") || eventType == "onTap" || (eventType == "onPressed" && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || (["onLongPress", "buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) && ["TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || ((eventType == "scroll" || eventType == "scrollAnimationEnd") && (types[id] == "UIScrollView" || types[id] == "ScrollView")) || (["edit", "submit", "focusChange"].contains(eventType) && (types[id] == "UITextField" || types[id] == "NativelyTextView" || types[id] == "AppBarSearch")) || (["searchActivity", "searchEnvironment", "searchResultsRequired"].contains(eventType) && types[id] == "AppBarSearch") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard !shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.insert(key)

            case .unregisterEvent(let id, let eventType):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard types[id] != "AppBar", (eventType == "navigation" && types[id] == "UIView") || eventType == "onTap" || (eventType == "onPressed" && ["UIButton", "TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || (["onLongPress", "buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) && ["TextButton", "IconButton", "AppBarIconButton"].contains(types[id] ?? "")) || ((eventType == "scroll" || eventType == "scrollAnimationEnd") && (types[id] == "UIScrollView" || types[id] == "ScrollView")) || (["edit", "submit", "focusChange"].contains(eventType) && (types[id] == "UITextField" || types[id] == "NativelyTextView" || types[id] == "AppBarSearch")) || (["searchActivity", "searchEnvironment", "searchResultsRequired"].contains(eventType) && types[id] == "AppBarSearch") else {
                    return .invalidPropertyType
                }
                let key = EventKey(nodeId: id, eventType: eventType)
                guard shadowEvents.contains(key) else {
                    return .invalidPropertyType
                }
                shadowEvents.remove(key)

            case .scrollTo(let id, let offset, let animated, _, let curveId):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard types[id] == "UIScrollView" || types[id] == "ScrollView" else {
                    return .unsupportedViewType
                }
                guard !offset.isNaN && !offset.isInfinite && offset >= 0.0 else {
                    return .invalidGeometry
                }
                if animated && curveId > 4 {
                    return .invalidPropertyType
                }

            case .searchActive(let id, _):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else { return .unknownNodeId }
                guard types[id] == "AppBarSearch" else { return .unsupportedViewType }

            case .correctScrollOffset(let id, let delta):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else {
                    return .unknownNodeId
                }
                guard types[id] == "UIScrollView" || types[id] == "ScrollView" else {
                    return .unsupportedViewType
                }
                guard delta.isFinite else {
                    return .invalidGeometry
                }

            case .ensureVisible(
                let id, _, _, let width, let height,
                let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
                let insetLeft, let insetTop, let insetRight, let insetBottom,
                let animated, _, let curveId
            ):
                guard !isInsideHeldBranch(id) else { return .invalidPublication }
                guard nodes.contains(id) else { return .unknownNodeId }
                guard types[id] == "UIScrollView" || types[id] == "ScrollView" else {
                    return .unsupportedViewType
                }
                guard width >= 0, height >= 0,
                      paddingLeft >= 0, paddingTop >= 0,
                      paddingRight >= 0, paddingBottom >= 0,
                      insetLeft >= 0, insetTop >= 0,
                      insetRight >= 0, insetBottom >= 0 else {
                    return .invalidGeometry
                }
                if animated && curveId > 4 { return .invalidPropertyType }
            }
        }

        for id in nodes {
            if types[id] == "AppBarIconButton" {
                guard let parent = parents[id], types[parent] == "AppBar",
                      (children[id] ?? []).isEmpty else { return .invalidParent }
            }
            if types[id] == "AppBar" && !(children[id] ?? []).allSatisfy({ ["AppBarIconButton", "AppBarSearch"].contains(types[$0] ?? "") }) {
                return .invalidParent
            }
        }

        #if canImport(UIKit)
        // Validate every final association before touching UIKit. Resolve the
        // nearest owned presentation root; never borrow an ancestor's bar for
        // a bare modal or a nested Navigator's route.
        var appBarOwners: [UInt64: (NativelyPageNavigation, UInt64, UINavigationItem)] = [:]
        var occupiedAppBarRoots = Set<UInt64>()
        for id in nodes where types[id] == "AppBar" {
            var ancestor = parents[id]
            var seen = Set<UInt64>()
            var association: (NativelyPageNavigation, UInt64, UINavigationItem)?
            while let current = ancestor {
                guard seen.insert(current).inserted else { return .invalidParent }
                let owners = pageNavigators.values.filter { $0.ownedRoots.contains(current) }
                if !owners.isEmpty {
                    guard owners.count == 1, let owner = owners.first,
                          let item = owner.navigationItem(forRoot: current) else { return .invalidNavigation }
                    association = (owner, current, item)
                    break
                }
                ancestor = parents[current]
            }
            guard let association,
                  occupiedAppBarRoots.insert(association.1).inserted else { return .invalidNavigation }
            if let existing = nativeAppBar(id), existing !== association.2 { return .invalidNavigation }
            appBarOwners[id] = association
        }

        // Resolve the designated scroll through the same validated route roots
        // as AppBar. No visible-controller or global-scroll association is used.
        var contentScrollIds = Set(platformNodes.compactMap { id, node -> UInt64? in
            guard case .view(let view) = node else { return nil }
            return (view as? NativelyScrollView)?.isRouteContentScrollView == true ? id : nil
        }).intersection(nodes)
        for command in commands {
            if case .setProperty(let id, "contentScrollView", let value) = command {
                if case .boolValue(true) = value { contentScrollIds.insert(id) }
                else { contentScrollIds.remove(id) }
            }
        }
        var contentScrollRoots: [UInt64: UInt64] = [:]
        for id in contentScrollIds {
            var ancestor = parents[id]
            var root: UInt64?
            while let current = ancestor {
                // Acknowledgement releases routes in Phase B. Their retained
                // children still belong to the current owner during validation.
                if pageNavigators.values.contains(where: { $0.ownedRoots.contains(current) }) {
                    root = current
                    break
                }
                if types[current] == "ScrollView" || types[current] == "UIScrollView" {
                    return .invalidParent
                }
                ancestor = parents[current]
            }
            guard let root, occupiedAppBarRoots.contains(root),
                  contentScrollRoots[root] == nil else { return .invalidNavigation }
            contentScrollRoots[root] = id
        }

        var leadingItems: [UInt64: UInt64] = [:]
        for id in nodes where types[id] == "AppBar" {
            if case .intValue(let value)? = shadowButtonProperties[id]?["appBarLeadingId"] {
                guard value > 0, (children[id] ?? []).contains(UInt64(value)) else {
                    return .invalidPropertyType
                }
                leadingItems[id] = UInt64(value)
            }
        }
        for id in nodes where types[id] == "AppBarSearch" {
            let nextEntry = searchProperties[id]?["searchEntry"]
            if let retained = nativeView(id) as? NativelyAppBarSearch,
               retained.properties["searchEntry"] != nextEntry { return .invalidPropertyType }
            guard let parent = parents[id], types[parent] == "AppBar",
                  let p = searchProperties[id], NativelyAppBarSearch.validEditing(p),
                  case .intValue(let root)? = p["resultsRoot"], root > 0,
                  (children[id] ?? []).isEmpty, parents[UInt64(root)] == nil, types[UInt64(root)] == "UIView",
                  shadowButtonProperties[parent]?["searchNode"] == .intValue(Int64(id))
            else { return .invalidPropertyType }
        }
        for id in nodes where types[id] == "AppBar" {
            let searches = (children[id] ?? []).filter { types[$0] == "AppBarSearch" }
            guard searches.count <= 1 else { return .invalidParent }
            if case .intValue(let search)? = shadowButtonProperties[id]?["searchNode"] {
                guard searches == [UInt64(search)] else { return .invalidPropertyType }
            } else if !searches.isEmpty { return .invalidPropertyType }
        }
        var preparedGroups: [UInt64: [Int]] = [:]
        for id in nodes where types[id] == "AppBar" {
            let trailing = (children[id] ?? []).filter { $0 != leadingItems[id] && types[$0] == "AppBarIconButton" }
            if case .stringValue(let encoded)? = shadowButtonProperties[id]?["appBarIOSActionGroups"] {
                guard #available(iOS 26.0, *),
                      let groups = appBarGroupLengths(encoded, count: trailing.count)
                else { return .invalidPropertyType }
                var offset = 0
                for length in groups {
                    for child in trailing[offset..<(offset + length)] where length > 1 {
                        if case .boolValue(false)? = shadowButtonProperties[child]?["buttonIOSBarSharesBackground"] {
                            return .invalidPropertyType
                        }
                        if case .boolValue(true)? = shadowButtonProperties[child]?["buttonIOSBarProminent"] {
                            return .invalidPropertyType
                        }
                    }
                    offset += length
                }
                preparedGroups[id] = groups
            }
        }

        var preparedButtons: [UInt64: (UIButton, NativelyMeasurementHost.ButtonConfiguration)] = [:]
        var preparedDeletedCreations: [Int: UIButton] = [:]
        var preparedItems: [UInt64: NativelyMeasurementHost.ButtonConfiguration] = [:]
        defer {
            for (id, prepared) in preparedButtons where eventView(id) !== prepared.0 {
                prepared.0.configurationUpdateHandler = nil
            }
            for button in preparedDeletedCreations.values {
                button.configurationUpdateHandler = nil
            }
        }
        do {
            for id in changedButtons {
                guard let properties = shadowButtonProperties[id] else { return .invalidPropertyType }
                if types[id] == "AppBar" { continue }
                if types[id] == "AppBarIconButton" {
                    if properties["buttonHostedControl"] == .intValue(1) {
                        let input = try NativelyMeasurementHost.hostedButtonConfiguration(properties)
                        let button = NativelyMeasurementHost.makeConfiguredButton(input)
                        if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                        NativelyMeasurementHost.configureButton(button, input: input)
                        preparedButtons[id] = (button, input)
                        preparedItems[id] = input
                    } else {
                        preparedItems[id] = try NativelyMeasurementHost.barItemConfiguration(properties)
                    }
                    continue
                }
                let input = try NativelyMeasurementHost.buttonConfiguration(properties)
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                NativelyMeasurementHost.configureButton(button, input: input)
                preparedButtons[id] = (button, input)
            }
            for (creation, properties) in deletedButtonCreations {
                if deletedButtonTypes[creation] == "AppBar" { continue }
                if deletedButtonTypes[creation] == "AppBarIconButton" {
                    if properties["buttonHostedControl"] == .intValue(1) {
                        _ = try NativelyMeasurementHost.hostedButtonConfiguration(properties)
                    } else { _ = try NativelyMeasurementHost.barItemConfiguration(properties) }
                    continue
                }
                let input = try NativelyMeasurementHost.buttonConfiguration(properties)
                let button = NativelyMeasurementHost.makeConfiguredButton(input)
                if case .boolValue(let enabled)? = properties["enabled"] { button.isEnabled = enabled }
                NativelyMeasurementHost.configureButton(button, input: input)
                preparedDeletedCreations[creation] = button
            }
        } catch { return .invalidPropertyType }

        // Derive projection work from this transaction, before the live tree
        // changes. Lazy-row batches must not replace UIKit's toolbar groups or
        // overflow menus. Event-only changes still refresh menu availability.
        let changedEventNodes = Set(shadowEvents.symmetricDifference(registeredEvents).map(\.nodeId))
        let changedAppBars = Set(nodes.filter { id in
            guard types[id] == "AppBar" else { return false }
            let members = children[id] ?? []
            return nativeAppBar(id) == nil ||
                configuredButtonProperties[id] != shadowButtonProperties[id] ||
                childrenMap[id] != children[id] ||
                members.contains { child in
                    configuredButtonProperties[child] != shadowButtonProperties[child] ||
                        changedEventNodes.contains(child)
                }
        })
        #else
        if !changedButtons.isEmpty { return .unsupportedViewType }
        #endif

        if validateOnly { return .ok }

        // ---------------------------------------------------------------------
        // Phase B: Apply mutations to live UIKit views (transaction committed).
        // ---------------------------------------------------------------------
        // Scroll mapping/content/frame properties are applied as one logical
        // transaction. Reconcile the logical -> physical offset only after all
        // commands have been applied so intermediate property ordering cannot
        // clamp away the preserved logical position.
        var scrollBatchNeedsRemap: [UInt64: Bool] = [:]
        var editingStateNodes = Set<UInt64>()
        var recyclePool: [String: [UIView]] = [:]
        var nonanimatedApplicationIds = Set<UInt64>()
        #if canImport(UIKit)
        let inheritsAnimation = UIView.inheritedAnimationDuration > 0
        if inheritsAnimation {
            // Frames can precede insertion in a batch. Identify all new and
            // reattached views before applying any of their initial geometry.
            for command in commands {
                switch command {
                case .createNode(let id, _), .insertChild(_, let id, _):
                    nonanimatedApplicationIds.insert(id)
                default:
                    break
                }
            }
        }
        #endif
        var liveConfiguredButtons = Set(configuredButtonProperties.keys)
        var navigationControls: [NativelyNavigationCommand] = []
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0

        for (commandIndex, command) in commands.enumerated() {
            switch command {
            case .publicationOpen(let open):
                let result = openPublication(open)
                guard result == .ok else { return result }
            case .publicationStage, .publicationPublish, .publicationAbort,
                 .publicationQueryStatus:
                return .invalidPublication
            case .navigation(let command):
                #if canImport(UIKit)
                if command.action != 1 {
                    navigationControls.append(command)
                    continue
                }
                do {
                    if let prior = retiredNavigators[command.identity.navigator],
                       pageNavigators[command.identity.navigator] == nil {
                        emitNavigatorReleased(prior.command.identity, released: prior.released)
                        continue
                    }
                    let owner: NativelyPageNavigation
                    if let existing = pageNavigators[command.identity.navigator] { owner = existing }
                    else {
                        guard let container = nativeView(command.identity.navigator) else { return .navigationFailed }
                        owner = try NativelyPageNavigation(host: self, container: container,
                            epoch: navigationEpoch, navigator: command.identity.navigator)
                    }
                    if command.action == 1 { try owner.prepare(command) }
                    else if try !owner.control(command) { return .navigationFailed }
                } catch { return .navigationFailed }
                #else
                return .navigationUnavailable
                #endif
            case .createNode(let id, let type):
                #if canImport(UIKit)
                if type == "AppBar" {
                    guard let association = appBarOwners[id] else { return .invalidNavigation }
                    platformNodes[id] = .appBar(association.2)
                    childrenMap[id] = []
                    continue
                }
                if type == "AppBarIconButton" {
                    platformNodes[id] = .item(UIBarButtonItem(image: nil, style: .plain, target: nil, action: nil))
                    childrenMap[id] = []
                    continue
                }
                #endif
                let view: UIView
                #if canImport(UIKit)
                if type == "AppBarSearch" {
                    let search = NativelyAppBarSearch()
                    search.emit = { [weak self, weak search] event, bytes in
                        guard let self, let search, self.nativeView(id) === search else { return }
                        self.dispatch(nodeId: id, eventType: event, payload: bytes)
                    }
                    search.environment = { [weak self] view in self?.sampleEnvironment(in: view).encodeRoot() ?? [] }
                    platformNodes[id] = .view(search)
                    childrenMap[id] = []
                    continue
                }
                #endif
                #if canImport(UIKit)
                if ["TextButton", "IconButton"].contains(type), let prepared = preparedDeletedCreations[commandIndex] ?? preparedButtons[id]?.0 {
                    view = prepared
                    liveConfiguredButtons.insert(id)
                    lastMutationBatchCreatedViewCount += 1
                } else if ["UIView", "UILabel", "UITextView", "UIButton"].contains(type),
                   let recycled = takeRecycledPlatformView(type: type, from: &recyclePool) {
                    resetRecyclableView(recycled)
                    configurePlatformView(recycled, type: type)
                    view = recycled
                    nonanimatedApplicationIds.insert(id)
                    lastMutationBatchReusedViewCount += 1

                } else {
                    view = createPlatformView(type: type)
                    configurePlatformView(view, type: type)
                    if ["UIView", "UILabel", "UITextView", "UIButton"].contains(type) {
                        captureRecyclableDefaults(view)
                    }
                    lastMutationBatchCreatedViewCount += 1
                }
                #else
                if ["UIView", "UILabel", "UITextView", "UIButton"].contains(type),
                   let recycled = takeRecycledPlatformView(type: type, from: &recyclePool) {
                    resetRecyclableView(recycled)
                    configurePlatformView(recycled, type: type)
                    view = recycled
                    nonanimatedApplicationIds.insert(id)
                    lastMutationBatchReusedViewCount += 1
                } else {
                    view = createPlatformView(type: type)
                    configurePlatformView(view, type: type)
                    if ["UIView", "UILabel", "UITextView", "UIButton"].contains(type) {
                        captureRecyclableDefaults(view)
                    }
                    lastMutationBatchCreatedViewCount += 1
                }
                #endif

                platformNodes[id] = .view(view)
                childrenMap[id] = []
                if let scroll = view as? NativelyScrollView {
                    #if canImport(UIKit)
                    scroll.prepareVisibleRange = { [weak self, weak scroll] offset, width, height, start, end in
                        guard let self, let scroll, self.nativeView(id) === scroll,
                              let callback = s_lazyRangePreparer else { return 3 }
                        return callback(Int64(id), offset, width, height, start, end)
                    }
                    #endif
                    scroll.beginHostBatchUpdate()
                    scrollBatchNeedsRemap[id] = true
                }
                if let tf = view as? NativelyTextField {
                    tf.nodeId = id
                    tf.host = self
                }
                if let tv = view as? NativelyTextView {
                    tv.nodeId = id
                    tv.host = self
                }

            case .deleteNode(let id):
                cleanupNodeResources(id)
                if let view = nativeView(id) {
                    view.removeFromSuperview()
                    if !liveConfiguredButtons.contains(id), let key = recyclingKey(for: view) {
                        resetRecyclableView(view)
                        recyclePool[key, default: []].append(view)
                    }
                }
                platformNodes.removeValue(forKey: id)
                configuredButtonProperties.removeValue(forKey: id)
                liveConfiguredButtons.remove(id)
                nonanimatedApplicationIds.remove(id)
                childrenMap.removeValue(forKey: id)
                labelStyles.removeValue(forKey: id)
                if mountedContentRoot == id {
                    mountedContentRoot = nil
                }

            case .insertChild(let parentId, let childId, let index):
                #if canImport(UIKit)
                if nativeItem(childId) != nil || nativeAppBar(childId) != nil || nativeView(childId) is NativelyAppBarSearch {
                    nodeParents[childId] = parentId
                    childrenMap[parentId, default: []].insert(childId, at: index)
                    continue
                }
                #endif
                let parent = nativeView(parentId)!
                let child = nativeView(childId)!
                let insertPlatformChild = {
                    #if canImport(UIKit)
                    child.layoutIfNeeded()
                    if let search = parent as? NativelyAppBarSearch {
                        search.results.view.insertSubview(child, at: index)
                        child.frame = search.results.view.bounds
                        search.results.view.setNeedsLayout()
                        return
                    }
                    #endif
                    if let scroll = parent as? NativelyScrollView {
                        // Place after the preceding logical sibling: host-owned
                        // overlays such as a publication hold shield share the
                        // content container but are not logical children.
                        let content = scroll.contentContainer
                        let previous = (self.childrenMap[parentId] ?? []).prefix(index)
                            .last { self.nativeView($0)?.superview === content }
                            .flatMap { self.nativeView($0) }
                        let physicalIndex = previous
                            .flatMap { content.subviews.firstIndex(of: $0) }
                            .map { $0 + 1 } ?? 0
                        scroll.insertContentChild(child, at: physicalIndex)
                    } else {
                        let physicalIndex = (self.childrenMap[parentId] ?? []).prefix(index)
                            .filter { self.nativeView($0) != nil }.count
                        parent.insertSubview(child, at: physicalIndex)
                    }
                }
                if nonanimatedApplicationIds.contains(childId) {
                    performInitialApplicationWithoutAnimation(child, insertPlatformChild)
                } else {
                    insertPlatformChild()
                }
                nodeParents[childId] = parentId
                var list = childrenMap[parentId] ?? []
                list.insert(childId, at: index)
                childrenMap[parentId] = list

            case .removeChild(let parentId, let childId):
                nativeView(childId)?.removeFromSuperview()
                nodeParents.removeValue(forKey: childId)
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                childrenMap[parentId] = list

            case .moveChild(let parentId, let childId, let newIndex):
                #if canImport(UIKit)
                if nativeItem(childId) != nil || nativeAppBar(childId) != nil || nativeView(childId) is NativelyAppBarSearch {
                    childrenMap[parentId]?.removeAll { $0 == childId }
                    childrenMap[parentId]?.insert(childId, at: newIndex)
                    continue
                }
                #endif
                let parent = nativeView(parentId)!
                let child = nativeView(childId)!
                child.removeFromSuperview()
                if let scroll = parent as? NativelyScrollView {
                    scroll.insertContentChild(child, at: newIndex)
                } else {
                    let siblings = (childrenMap[parentId] ?? []).filter { $0 != childId }
                    let physicalIndex = siblings.prefix(newIndex).filter { nativeView($0) != nil }.count
                    parent.insertSubview(child, at: physicalIndex)
                }
                var list = childrenMap[parentId] ?? []
                list.removeAll { $0 == childId }
                list.insert(childId, at: newIndex)
                childrenMap[parentId] = list

            case .setFrame(let id, let x, let y, let w, let h):
                let view = nativeView(id)!
                #if canImport(UIKit)
                if inheritsAnimation && view.bounds.isEmpty {
                    nonanimatedApplicationIds.insert(id)
                }
                #endif
                if let scroll = view as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                    }
                    scrollBatchNeedsRemap[id] = true
                }
                let applyFrame = {
                    view.frame = CGRect(x: x, y: y, width: w, height: h)
                    self.applyDecorationLayers(view: view, nodeId: id)
                }
                if nonanimatedApplicationIds.contains(id) {
                    performInitialApplicationWithoutAnimation(view, applyFrame)
                } else {
                    applyFrame()
                }

            case .setProperty(let id, let name, let value):
                if changedButtons.contains(id) || liveConfiguredButtons.contains(id) { continue }
                #if canImport(UIKit)
                if nativeView(id) is NativelyAppBarSearch { continue }
                #endif
                let view = nativeView(id)!
                let mappingScroll = (view as? NativelyScrollView).flatMap { scroll in
                    ["scrollDirection", "reverse", "textDirection", "contentWidth", "contentHeight",
                     "preparedScrollMin", "preparedScrollMax"].contains(name) ? scroll : nil
                }
                // Open the batch before the first mapping change so UIKit
                // callbacks from intermediate geometry cannot redefine the
                // logical offset; endHostBatchUpdate reapplies it once.
                if let scroll = mappingScroll, scrollBatchNeedsRemap[id] == nil {
                    scroll.beginHostBatchUpdate()
                }
                let applyValue = {
                    if let scroll = mappingScroll {
                        scroll.applyHostMapping {
                            self.applyProperty(view, nodeId: id, name: name, value: value)
                        }
                    } else {
                        self.applyProperty(view, nodeId: id, name: name, value: value)
                    }
                }
                if nonanimatedApplicationIds.contains(id) {
                    performInitialApplicationWithoutAnimation(view, applyValue)
                } else {
                    applyValue()
                }
                if (view is NativelyTextField || view is NativelyTextView),
                   ["text", "selectionBase", "selectionExtent", "composingStart", "composingEnd"].contains(name) {
                    editingStateNodes.insert(id)
                }
                if mappingScroll != nil {
                    scrollBatchNeedsRemap[id] = true
                }

            case .registerEvent(let id, let eventType):
                registerEvent(id, eventType)

            case .unregisterEvent(let id, let eventType):
                unregisterEvent(id, eventType)

            case .scrollTo(let id, let offset, let animated, let durationMicros, let curveId):
                if let scroll = nativeView(id) as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                    }
                    scroll.jumpTo(logicalOffset: offset, animated: animated, durationMicros: durationMicros, curveId: curveId)
                    // An explicit scroll command is authoritative at this point
                    // in command order. Later geometry/mapping commands can set
                    // this back to true and request a final remap.
                    scrollBatchNeedsRemap[id] = false
                }

            case .searchActive:
                break // Applied after all associations and editor properties below.

            case .correctScrollOffset(let id, let delta):
                if let scroll = nativeView(id) as? NativelyScrollView {
                    if scrollBatchNeedsRemap[id] == nil {
                        scroll.beginHostBatchUpdate()
                        scrollBatchNeedsRemap[id] = false
                    }
                    scroll.correctOffset(logicalDelta: delta)
                }

            case .ensureVisible(
                let id, let x, let y, let width, let height,
                let paddingLeft, let paddingTop, let paddingRight, let paddingBottom,
                let insetLeft, let insetTop, let insetRight, let insetBottom,
                let animated, let durationMicros, let curveId
            ):
                (nativeView(id) as? NativelyScrollView)?.ensureVisible(
                    NativelyEnsureVisibleRequest(
                        descendantRect: CGRect(x: x, y: y, width: width, height: height),
                        scrollPadding: NativelyInsets(
                            left: paddingLeft,
                            top: paddingTop,
                            right: paddingRight,
                            bottom: paddingBottom
                        ),
                        viewportInsets: NativelyInsets(
                            left: insetLeft,
                            top: insetTop,
                            right: insetRight,
                            bottom: insetBottom
                        ),
                        animated: animated,
                        durationMicros: durationMicros,
                        curveId: curveId
                    )
                )
            }
        }

        #if canImport(UIKit)
        for (id, input) in preparedItems {
            guard let item = nativeItem(id) else { return .invalidPropertyType }
            if let prepared = preparedButtons[id] {
                let replacing = !(item.customView is NativelyConfiguredButton)
                let button = (item.customView as? NativelyConfiguredButton) ?? prepared.0
                if replacing {
                    rebindHostedEvents(id) { item.customView = button }
                }
                (button as? NativelyConfiguredButton)?.hostedBounds = shadowButtonProperties[id]
                button.invalidateIntrinsicContentSize()
                button.frame.size = button.intrinsicContentSize
                item.target = nil
                item.action = nil
                item.title = input.title
            } else if item.customView != nil {
                rebindHostedEvents(id) { item.customView = nil }
            }
            if item.image != input.iconImage { item.image = input.iconImage }
            let itemTint: UIColor?
            if preparedButtons[id] != nil,
               shadowButtonProperties[id]?["buttonIOSBarProminent"] == .boolValue(true) {
                if case .colorValue(let fill)? = shadowButtonProperties[id]?["buttonBackground"] {
                    itemTint = NativelyTextStyleResolver.resolveColor(fill)
                } else { itemTint = nil }
            } else { itemTint = input.iconColor }
            if item.tintColor != itemTint { item.tintColor = itemTint }
            if case .boolValue(let enabled)? = shadowButtonProperties[id]?["enabled"], item.isEnabled != enabled {
                item.isEnabled = enabled
            }
            if item.isSelected != input.selected { item.isSelected = input.selected }
            if item.accessibilityLabel != input.semanticsLabel { item.accessibilityLabel = input.semanticsLabel }
            if #available(iOS 26.0, *) {
                // Resolved prominent-glass factories, including constructor defaults,
                // own their background. Semantic bar prominence instead keeps
                // the bar's background and interaction.
                let hidesBackground = preparedButtons[id] != nil && [10, 12].contains(input.effectiveIOSAppearance)
                if item.hidesSharedBackground != hidesBackground { item.hidesSharedBackground = hidesBackground }
                let shares: Bool
                if case .boolValue(let value)? = shadowButtonProperties[id]?["buttonIOSBarSharesBackground"] {
                    shares = value
                } else { shares = true }
                if item.sharesBackground != shares { item.sharesBackground = shares }
                let style: UIBarButtonItem.Style
                if case .boolValue(true)? = shadowButtonProperties[id]?["buttonIOSBarProminent"] {
                    style = .prominent
                } else { style = .plain }
                if item.style != style { item.style = style }
            }
        }
        for id in changedAppBars {
            guard let item = nativeAppBar(id) else { return .invalidPropertyType }
            let titleSize: Int64
            if case .intValue(let value)? = shadowButtonProperties[id]?["appBarTitleSize"] {
                titleSize = value
            } else { titleSize = 0 }
            item.largeTitleDisplayMode = titleSize == 0 ? .never : .always
            // UIKit lists trailing items from the outside inward; Dart lists
            // actions in reading order. UIKit handles the RTL flip itself.
            let leading = leadingItems[id].flatMap(nativeItem)
            if item.leftBarButtonItem !== leading {
                item.setLeftBarButtonItems(leading.map { [$0] }, animated: false)
            }
            item.leftItemsSupplementBackButton = false
            let imply = shadowButtonProperties[id]?["appBarAutomaticallyImplyLeading"] != .boolValue(false)
            item.setHidesBackButton(!imply, animated: false)
            let actions = (childrenMap[id] ?? []).filter { $0 != leadingItems[id] }.compactMap(nativeItem)
            if #available(iOS 16.0, *), actions.contains(where: { $0.customView != nil }) || leading?.customView != nil {
                func menuAction(_ action: UIBarButtonItem) -> UIAction {
                    let actionId = platformNodes.first { entry in
                        if case .item(let candidate) = entry.value { return candidate === action }
                        return false
                    }!.key
                    return UIAction(title: action.accessibilityLabel ?? action.title ?? "",
                        image: action.image, attributes: action.isEnabled && registeredEvents.contains(EventKey(nodeId: actionId, eventType: "onPressed")) ? [] : .disabled,
                        state: action.isSelected ? .on : .off) { [weak self, weak action] _ in
                            guard action?.isEnabled == true else { return }
                            self?.dispatch(nodeId: actionId, eventType: "onPressed")
                        }
                }
                func group(_ members: [UIBarButtonItem]) -> UIBarButtonItemGroup {
                    let result = UIBarButtonItemGroup(barButtonItems: members, representativeItem: nil)
                    result.menuRepresentation = members.count == 1 ? menuAction(members[0]) :
                        UIMenu(options: .displayInline, children: members.map(menuAction))
                    return result
                }
                item.leadingItemGroups = leading.map { [group([$0])] } ?? []
                let lengths = preparedGroups[id] ?? (actions.isEmpty ? [] : [actions.count])
                var groups: [UIBarButtonItemGroup] = []
                var offset = 0
                for length in lengths {
                    var shared: [UIBarButtonItem] = []
                    for action in actions[offset..<(offset + length)] {
                        // A multi-item UIKit group overrides per-item background
                        // isolation, including prominent style. Preserve those
                        // requests when groups are needed for custom controls.
                        let isolated: Bool
                        if #available(iOS 26.0, *) {
                            isolated = !action.sharesBackground || action.style == .prominent || action.hidesSharedBackground
                        } else { isolated = false }
                        if isolated {
                            if !shared.isEmpty { groups.append(group(shared)); shared.removeAll() }
                            groups.append(group([action]))
                        } else { shared.append(action) }
                    }
                    if !shared.isEmpty { groups.append(group(shared)) }
                    offset += length
                }
                item.trailingItemGroups = groups
            } else {
                // Clear custom-control overflow representations before restoring
                // ordinary items; identity equality alone cannot detect this change.
                if #available(iOS 16.0, *) {
                    if item.leadingItemGroups.contains(where: { $0.menuRepresentation != nil }) {
                        item.leadingItemGroups = []
                        item.setLeftBarButtonItems(leading.map { [$0] }, animated: false)
                    }
                    if item.trailingItemGroups.contains(where: { $0.menuRepresentation != nil }) {
                        item.trailingItemGroups = []
                    }
                }
                var projection: [UIBarButtonItem?] = []
                if let groups = preparedGroups[id] {
                    var offset = 0
                    for (index, length) in groups.enumerated() {
                        if index > 0 { projection.append(nil) }
                        projection.append(contentsOf: actions[offset..<(offset + length)].map { Optional($0) })
                        offset += length
                    }
                } else { projection = actions.map { Optional($0) } }
                projection.reverse()
                let prior = item.rightBarButtonItems ?? []
                let sameGroups = configuredButtonProperties[id]?["appBarIOSActionGroups"] == shadowButtonProperties[id]?["appBarIOSActionGroups"]
                if !(sameGroups && prior.count == projection.count && zip(prior, projection).allSatisfy {
                    $0.1 == nil || $0.0 === $0.1
                }) {
                    item.setRightBarButtonItems(projection.map { action in
                        if let action { return action }
                        if #available(iOS 26.0, *) { return UIBarButtonItem.fixedSpace() }
                        preconditionFailure("Validated AppBar separator requires iOS 26")
                    }, animated: false)
                }
            }
            if changedButtons.contains(id) {
                let properties = shadowButtonProperties[id] ?? [:]
                let attributes = applyAppBarTitle(item, properties: properties)
                Self.applyAppBarSubtitle(item, properties: properties)
                if let (owner, root, _) = appBarOwners[id] {
                    owner.configureAppBarTitle(attributes, forRoot: root)
                }
                configuredButtonProperties[id] = properties
            }
        }
        for owner in pageNavigators.values {
            let owned = appBarOwners.filter { $0.value.0 === owner }
            let bars = Dictionary(uniqueKeysWithValues: owned.map { ($0.value.1, $0.key) })
            let directions = Dictionary(uniqueKeysWithValues: owned.compactMap { entry -> (UInt64, Int64)? in
                if case .intValue(let direction)? = shadowButtonProperties[entry.key]?["appBarDirection"] {
                    return (entry.value.1, direction)
                }
                return nil
            })
            owner.configureAppBars(bars, directions: directions)
            owner.configureContentScrollViews(contentScrollRoots.compactMapValues {
                nativeView($0) as? NativelyScrollView
            })
        }
        for id in nodes where types[id] == "AppBarSearch" {
            guard let search = nativeView(id) as? NativelyAppBarSearch,
                  let parent = parents[id], let (owner, root, _) = appBarOwners[parent],
                  let page = owner.viewController(forRoot: root) else { return .invalidNavigation }
            search.apply(searchProperties[id] ?? [:])
            search.attach(to: page)
            if case .intValue(let result)? = searchProperties[id]?["resultsRoot"],
               let view = nativeView(UInt64(result)) {
                search.attachResults(view)
                search.associationIsCurrent = { [weak self, weak search, weak owner, weak page, weak view] in
                    guard let self, let search, let owner, let page, let view else { return false }
                    return self.nativeView(id) === search && self.nodeParents[id] == parent &&
                        self.nativeAppBar(parent) === page.navigationItem && owner.viewController(forRoot: root) === page &&
                        self.nativeView(UInt64(result)) === view && search.resultsRoot === view &&
                        search.controller.searchResultsController === search.results
                }
            }
        }
        for command in commands {
            if case .searchActive(let id, let active) = command {
                (nativeView(id) as? NativelyAppBarSearch)?.setActive(active)
            }
        }
        for (id, prepared) in preparedButtons {
            guard let button = eventView(id) as? UIButton else { return .invalidPropertyType }
            if button !== prepared.0 {
                let previous = configuredButtonProperties[id] ?? [:]
                let next = shadowButtonProperties[id] ?? [:]
                NativelyMeasurementHost.applyConfiguredButton(
                    button, template: prepared.0, input: prepared.1,
                    foregroundChanged: previous["textColor"] != next["textColor"] ||
                        previous["buttonResolvedForeground"] != next["buttonResolvedForeground"],
                    iconChanged: ["buttonIconTag", "buttonIconSelector", "buttonIconSymbol", "buttonIconFontWeight", "buttonIconCodePoint", "buttonIconSize", "buttonIconGap",
                        "buttonIconPlacement", "buttonIconMirror", "buttonIconColor", "textColor"].contains { previous[$0] != next[$0] }
                )
            }
            let properties = shadowButtonProperties[id] ?? [:]
            if nativeItem(id) != nil {
                button.invalidateIntrinsicContentSize()
                button.frame.size = button.intrinsicContentSize
            }
            if case .boolValue(let allowed)? = properties["buttonCanRequestFocus"],
               let configured = button as? NativelyConfiguredButton {
                configured.permitsFocus = allowed
                if !allowed && configured.isFocused { configured.requestNativeFocus(false) }
            }
            if case .intValue(let serial)? = properties["buttonFocusRequest"], serial > 0,
               configuredButtonProperties[id]?["buttonFocusRequest"] != properties["buttonFocusRequest"],
               case .boolValue(let acquire)? = properties["buttonFocusTarget"] {
                (button as? NativelyConfiguredButton)?.requestNativeFocus(acquire)
            }
        }
        #endif
        configuredButtonProperties = shadowButtonProperties

        // Selection and composing are one logical editing state. Apply them
        // once after every property in the canonical batch has landed so UIKit
        // never observes mixed old/new ranges during an active edit transaction.
        for id in editingStateNodes {
            (nativeView(id) as? NativelyTextField)?.applyDesiredEditingState()
            (nativeView(id) as? NativelyTextView)?.applyDesiredEditingState()
        }

        for (id, needsRemap) in scrollBatchNeedsRemap {
            (nativeView(id) as? NativelyScrollView)?.endHostBatchUpdate(applyOffset: needsRemap)
        }

        // Transaction-local means no detached platform objects survive merely
        // as cache entries after this batch.
        for bucket in recyclePool.values {
            for view in bucket {
                recyclableViewDefaults.removeValue(forKey: ObjectIdentifier(view))
            }
        }
        #if canImport(UIKit)
        // Route chrome/configuration precedes content-ready and begin; their
        // Phase A admission still requires the current authoritative geometry.
        for command in navigationControls {
            do {
                if let prior = retiredNavigators[command.identity.navigator],
                   pageNavigators[command.identity.navigator] == nil {
                    emitNavigatorReleased(prior.command.identity, released: prior.released)
                    continue
                }
                guard let owner = pageNavigators[command.identity.navigator],
                      try owner.control(command) else { return .navigationFailed }
            } catch { return .navigationFailed }
        }
        #endif
        return .ok
    }

    // MARK: - Property Validation & Application

    /// Keeps the ABI admission contract equal to Android View's 2D transform
    /// surface. UIKit could accept richer CATransform3D values, but admitting
    /// them here would make the cross-platform API silently asymmetric.
    private func isSupported2DTransform(_ serialized: String) -> Bool {
        let values = serialized.split(separator: ",").compactMap { Double($0) }
        guard values.count == 16, values.allSatisfy({ $0.isFinite }) else { return false }
        let e = 1e-9
        guard abs(values[2]) <= e, abs(values[3]) <= e,
              abs(values[6]) <= e, abs(values[7]) <= e,
              abs(values[8]) <= e, abs(values[9]) <= e,
              abs(values[10] - 1) <= e, abs(values[11]) <= e,
              abs(values[14]) <= e, abs(values[15] - 1) <= e else { return false }
        // The two 2D basis vectors must be orthogonal; otherwise the matrix
        // contains shear that Android View cannot represent with scale/rotate.
        return abs(values[0] * values[4] + values[1] * values[5]) <= e
    }

    private func isSupportedGradientDescriptor(_ descriptor: String) -> Bool {
        let p = descriptor.split(separator: ",").map(String.init)
        func tileIsClamp(_ index: Int) -> Bool {
            guard p.indices.contains(index), let tile = Int(p[index]) else { return false }
            return tile == 0
        }
        switch p.first {
        case "linear":
            return (p.count == 6 || p.count == 7) && tileIsClamp(5)
        case "radial":
            guard (p.count == 8 || p.count == 9), tileIsClamp(7),
                  let cx = Double(p[1]), let cy = Double(p[2]),
                  let fx = Double(p[4]), let fy = Double(p[5]),
                  let focalRadius = Double(p[6]) else { return false }
            return cx == fx && cy == fy && focalRadius == 0
        case "sweep":
            guard (p.count == 6 || p.count == 7), tileIsClamp(5),
                  let start = Double(p[3]), let end = Double(p[4]) else { return false }
            return abs((end - start) - 2.0 * Double.pi) <= 1e-9
        default:
            return false
        }
    }

    private func hasOnlyNormalBlurStyles(_ serialized: String) -> Bool {
        return serialized.split(separator: ";").allSatisfy { record in
            let fields = record.split(separator: ",")
            guard fields.count >= 4 else { return false }
            return fields.count < 6 || Int(fields[5]) == 0
        }
    }

    /// Strict positive decimal lengths bounded by the final action count.
    private func appBarGroupLengths(_ encoded: String, count: Int) -> [Int]? {
        if encoded.isEmpty { return count == 0 ? [] : nil }
        var remaining = count
        var result: [Int] = []
        for field in encoded.split(separator: ",", omittingEmptySubsequences: false) {
            guard let length = Int(field), length > 0, length <= remaining,
                  String(length) == field else { return nil }
            remaining -= length
            result.append(length)
        }
        return remaining == 0 ? result : nil
    }

    private func validatePropertyType(viewType: String?, name: String, value: NativelyValue) -> Bool {
        #if canImport(UIKit)
        if viewType == "AppBarSearch" { return NativelyAppBarSearch.valid(name, value) }
        if viewType == "AppBar" && name == "searchNode" {
            if value == .nullValue { return true }
            if case .intValue(let id) = value { return id > 0 }
            return false
        }
        if ["TextButton", "IconButton"].contains(viewType ?? "") {
            return NativelyMeasurementHost.validButtonProperty(name, value)
        }
        if viewType == "AppBarIconButton" {
            if name == "buttonIOSBarSharesBackground" || name == "buttonIOSBarProminent" {
                if case .nullValue = value { return true }
                guard #available(iOS 26.0, *) else { return false }
                if case .boolValue = value { return true }
                return false
            }
            if name == "buttonHostedGeneric" {
                return value == .nullValue || value == .boolValue(true)
            }
            if name == "buttonHostedControl" {
                if case .nullValue = value { return true }
                return value == .intValue(1)
            }
            if NativelyMeasurementHost.hostedBoundsProperties.contains(name) {
                if case .nullValue = value { return true }
                if case .doubleValue(let number) = value { return number.isFinite && number >= 0 }
                return false
            }
            return NativelyMeasurementHost.validButtonProperty(name, value)
        }
        if viewType == "AppBar" {
            if name == "appBarTitleSize" {
                if case .nullValue = value { return true }
                if case .intValue(let size) = value { return (0...2).contains(size) }
                return false
            }
            if name == "appBarLeadingId" {
                if case .nullValue = value { return true }
                if case .intValue(let id) = value { return id > 0 }
                return false
            }
            if name == "appBarAutomaticallyImplyLeading" {
                if case .nullValue = value { return true }
                if case .boolValue = value { return true }
                return false
            }
            if name == "appBarIOSActionGroups" {
                if case .nullValue = value { return true }
                guard #available(iOS 26.0, *) else { return false }
                if case .stringValue = value { return true }
                return false
            }
            if name == "appBarDirection" {
                if case .nullValue = value { return true }
                if case .intValue(let direction) = value { return direction == 0 || direction == 1 }
                return false
            }
            if name == "appBarTitleAlignment" || name == "appBarExpandedTitleAlignment" {
                if case .nullValue = value { return true }
                if case .intValue(let alignment) = value { return alignment == 1 || alignment == 2 }
                return false
            }
            if name.hasPrefix("appBarSubtitle.") {
                let field = String(name.dropFirst("appBarSubtitle.".count))
                guard ["text", "fontFamily", "textColor", "fontSize", "fontWeight",
                       "fontStyle", "textDirection"].contains(field) else { return false }
                if case .nullValue = value { return true }
                switch (field, value) {
                case ("text", .stringValue), ("fontFamily", .stringValue), ("textColor", .colorValue):
                    return true
                case ("fontSize", .doubleValue(let size)):
                    return size.isFinite && size > 0 && size <= 4096
                case ("fontWeight", .intValue(let weight)):
                    return (100...900).contains(weight) && weight % 100 == 0
                case ("fontStyle", .intValue(let number)), ("textDirection", .intValue(let number)):
                    return number == 0 || number == 1
                default: return false
                }
            }
            if name.hasPrefix("appBarTitle.") {
                return validatePropertyType(viewType: "UILabel", name: String(name.dropFirst("appBarTitle.".count)), value: value)
            }
            return false
        }
        #endif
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
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .attributedText = value { return true }
                if case .nullValue = value { return true }
            }

        case "title":
            if viewType == nil || viewType == "UIButton" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textColor":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .colorValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "fontSize":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let d) = value { return d > 0 }
                if case .nullValue = value { return true }
            }

        case "fontWeight":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let w) = value { return w >= 100 && w <= 900 }
                if case .nullValue = value { return true }
            }

        case "fontStyle":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let s) = value { return s == 0 || s == 1 }
                if case .nullValue = value { return true }
            }

        case "systemSymbol":
            guard viewType == "UILabel" else { return false }
            if case .nullValue = value { return true }
            if case .stringValue(let descriptor) = value {
                #if canImport(UIKit)
                return (try? NativelyTextStyleResolver.systemSymbolLabel(descriptor)) != nil
                #else
                return false
                #endif
            }

        case "fontFamily":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "textAlign":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let a) = value { return a >= 0 && a <= 2 }
                if case .nullValue = value { return true }
            }

        case "interactiveSelectionEnabled":
            if viewType == nil || viewType == "UITextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "semanticsLabel":
            if viewType == nil || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "borderWidth":
            if case .doubleValue(let d) = value { return d >= 0 }
            if case .nullValue = value { return true }

        case "borderColor":
            if case .colorValue = value { return true }
            if case .nullValue = value { return true }

        case "borderStyle":
            if case .intValue = value { return true }
            if case .nullValue = value { return true }

        case "borders":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "borderRadius":
            if case .doubleValue(let d) = value { return d >= 0 }
            if case .nullValue = value { return true }

        case "borderRadiusCorners":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "shape":
            if case .intValue(let s) = value { return s >= 0 && s <= 2 }
            if case .nullValue = value { return true }

        case "clipOval":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "clipBehavior":
            if case .intValue(let c) = value { return c >= 0 && c <= 1 }
            if case .nullValue = value { return true }

        case "transform":
            if case .stringValue(let s) = value { return isSupported2DTransform(s) }
            if case .nullValue = value { return true }

        case "transformAlignment", "transformOrigin":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "transformHitTests":
            if case .boolValue(let b) = value { return b }
            if case .nullValue = value { return true }

        case "gradientType":
            if case .stringValue(let descriptor) = value { return isSupportedGradientDescriptor(descriptor) }
            if case .nullValue = value { return true }

        case "gradientColors", "gradientStops":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "shadows":
            if case .stringValue(let serialized) = value { return hasOnlyNormalBlurStyles(serialized) }
            if case .nullValue = value { return true }

        case "imageUri":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "imageFit":
            if case .intValue(let fit) = value { return fit >= 0 && fit <= 6 }
            if case .nullValue = value { return true }

        case "imageRepeat":
            if case .intValue(let repeatMode) = value { return repeatMode >= 0 && repeatMode <= 3 }
            if case .nullValue = value { return true }

        case "imageOpacity":
            if case .doubleValue(let d) = value { return d >= 0 && d <= 1 }
            if case .nullValue = value { return true }

        case "imageScale":
            if case .doubleValue(let d) = value { return d > 0 }
            if case .nullValue = value { return true }

        case "imageAlignment":
            if case .stringValue = value { return true }
            if case .nullValue = value { return true }

        case "backgroundBlendMode":
            // Phase 9 defers background blend modes on iOS. Core Animation's
            // compositingFilter is not an admitted iOS rendering contract here,
            // so only property removal is accepted.
            if case .nullValue = value { return true }

        case "isForeground":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "scrollDirection":
            if case .intValue(let dir) = value { return dir == 0 || dir == 1 }
            if case .nullValue = value { return true }

        case "contentScrollView":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "keyboardDismissBehavior":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" {
                if case .intValue(let behavior) = value { return (0...2).contains(behavior) }
                if case .nullValue = value { return true }
            }

        case "reverse":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        case "textDirection":
            if viewType == nil || viewType == "UIScrollView" || viewType == "ScrollView" || viewType == "UILabel" || viewType == "UITextView" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let dir) = value { return dir == 0 || dir == 1 }
                if case .nullValue = value { return true }
            }

        case "contentWidth", "contentHeight", "preparedScrollMin", "preparedScrollMax":
            if case .doubleValue(let d) = value { return !d.isNaN && !d.isInfinite && d >= 0 }
            if case .nullValue = value { return true }


        case "scrollEnabled", "scrollbarVisible":
            if case .boolValue = value { return true }
            if case .nullValue = value { return true }

        // Phase 13: Text input properties
        case "placeholder":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "placeholderColor":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .colorValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "placeholderFontSize":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let size) = value { return size > 0 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontWeight":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let weight) = value { return weight >= 100 && weight <= 900 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontStyle":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let style) = value { return style == 0 || style == 1 }
                if case .nullValue = value { return true }
            }

        case "placeholderFontFamily":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "contentPaddingLeft", "contentPaddingTop", "contentPaddingRight", "contentPaddingBottom":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .doubleValue(let inset) = value { return inset >= 0 }
                if case .nullValue = value { return true }
            }

        case "isFocused":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "readOnly":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "obscureText":
            if viewType == nil || viewType == "UITextField" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "autocorrect":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "enableSuggestions":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "keyboardType":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let k) = value { return k >= 0 && k <= 12 }
                if case .nullValue = value { return true }
            }

        case "textInputAction":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                // UIKit has no Previous return-key glyph, but the neutral key
                // can still submit action 7 for Dart-owned reverse traversal.
                if case .intValue(let a) = value { return a >= 1 && a <= 12 }
                if case .nullValue = value { return true }
            }

        case "textCapitalization":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let c) = value { return c >= 0 && c <= 3 }
                if case .nullValue = value { return true }
            }

        case "selectionBase", "selectionExtent", "composingStart", "composingEnd":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .intValue(let offset) = value { return offset >= -1 }
                if case .nullValue = value { return true }
            }

        case "autofillEnabled":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "autofillHints", "autofillGroupId":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .stringValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "finishAutofillContext":
            if viewType == nil || viewType == "UIView" {
                if case .stringValue(let action) = value {
                    return action == "commit" || action == "cancel"
                }
            }

        case "enabled":
            if viewType == nil || viewType == "UIButton" || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        case "numberSigned", "numberDecimal", "selectAllOnFocus":
            if viewType == nil || viewType == "UITextField" || viewType == "NativelyTextView" {
                if case .boolValue = value { return true }
                if case .nullValue = value { return true }
            }

        default:
            break
        }
        return false
    }

    private func parseAutofillHints(_ serialized: String) -> [String] {
        guard let data = serialized.data(using: .utf8),
              let values = try? JSONSerialization.jsonObject(with: data) as? [String] else {
            return []
        }
        return values
    }

    private func clearAutofillContentType(_ view: UIView) {
        (view as? UITextField)?.textContentType = nil
        (view as? UITextView)?.textContentType = nil
    }

    private func applyAutofillHints(_ view: UIView, serialized: String) {
        let canonical = parseAutofillHints(serialized)
        (view as? NativelyTextField)?.nativelyAutofillHints = canonical
        (view as? NativelyTextView)?.nativelyAutofillHints = canonical
        #if canImport(UIKit)
        let mapped = canonical.first.flatMap(mapIosAutofillHint)
        (view as? UITextField)?.textContentType = mapped
        (view as? UITextView)?.textContentType = mapped
        #else
        let mapped = canonical.first
        (view as? UITextField)?.textContentType = mapped
        (view as? UITextView)?.textContentType = mapped
        #endif
    }

    #if canImport(UIKit)
    private func mapIosAutofillHint(_ hint: String) -> UITextContentType? {
        switch hint {
        case "name": return .name
        case "username": return .username
        case "email": return .emailAddress
        case "telephoneNumber": return .telephoneNumber
        case "password": return .password
        case "newPassword": return .newPassword
        case "postalAddress": return .fullStreetAddress
        case "postalCode": return .postalCode
        case "addressCity": return .addressCity
        case "addressState": return .addressState
        case "countryName": return .countryName
        case "givenName": return .givenName
        case "familyName": return .familyName
        case "streetAddressLine1": return .streetAddressLine1
        case "streetAddressLine2": return .streetAddressLine2
        case "oneTimeCode": return .oneTimeCode
        default: return nil
        }
    }
    #endif

    private func applyProperty(_ view: UIView, nodeId: UInt64, name: String, value: NativelyValue) {
        switch (name, value) {
        case ("backgroundColor", .colorValue(let argb)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundColor = argb
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("backgroundColor", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundColor = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("opacity", .doubleValue(let d)):
            view.alpha = CGFloat(d)

        case ("opacity", .nullValue):
            view.alpha = 1.0

        case ("hidden", .boolValue(let h)):
            view.isHidden = h

        case ("hidden", .nullValue):
            view.isHidden = false

        case ("text", .stringValue(let s)):
            if let label = view as? UILabel {
                label.text = s
            } else if let tv = view as? NativelyTextView {
                tv.isProgrammaticUpdate = true
                if tv.text != s { tv.text = s }
                tv.isProgrammaticUpdate = false
            } else if let tv = view as? UITextView {
                tv.text = s
            } else if let tf = view as? NativelyTextField {
                tf.isProgrammaticUpdate = true
                if tf.text != s { tf.text = s }
                tf.isProgrammaticUpdate = false
            }

        case ("text", .attributedText(let attr)):
            let attrStr = buildAttributedString(attr)
            if let label = view as? UILabel {
                label.attributedText = attrStr
            } else if let tv = view as? UITextView {
                tv.attributedText = attrStr
            }

        case ("text", .nullValue):
            if let label = view as? UILabel {
                label.text = nil
            } else if let tv = view as? UITextView {
                tv.text = nil
            } else if let tf = view as? NativelyTextField {
                tf.isProgrammaticUpdate = true
                tf.text = nil
                tf.isProgrammaticUpdate = false
            }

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
            let color = NativelyTextStyleResolver.resolveColor(argb)
            if let label = view as? UILabel {
                label.textColor = color
            } else if let tv = view as? UITextView {
                tv.textColor = color
            }
            #if canImport(UIKit)
            (view as? UITextField)?.textColor = color
            #else
            (view as? UITextField)?.textColor = color
            #endif

        case ("textColor", .nullValue):
            if let label = view as? UILabel {
                #if canImport(UIKit)
                label.textColor = .label
                #else
                label.textColor = nil
                #endif
            } else if let tv = view as? UITextView {
                tv.textColor = nil
            }
            (view as? UITextField)?.textColor = nil

        case ("textAlign", .intValue(let a)):
            #if canImport(UIKit)
            let alignment: NSTextAlignment
            switch a {
            case 0: alignment = .left
            case 1: alignment = .right
            case 2: alignment = .center
            default: alignment = .natural
            }
            (view as? UILabel)?.textAlignment = alignment
            (view as? UITextView)?.textAlignment = alignment
            (view as? UITextField)?.textAlignment = alignment
            #else
            (view as? UILabel)?.textAlignment = Int(a)
            (view as? UITextView)?.textAlignment = Int(a)
            (view as? UITextField)?.textAlignment = Int(a)
            #endif

        case ("textAlign", .nullValue):
            #if canImport(UIKit)
            (view as? UILabel)?.textAlignment = .natural
            (view as? UITextView)?.textAlignment = .natural
            (view as? UITextField)?.textAlignment = .natural
            #else
            (view as? UILabel)?.textAlignment = 0
            (view as? UITextView)?.textAlignment = 0
            (view as? UITextField)?.textAlignment = 0
            #endif

        case ("interactiveSelectionEnabled", .boolValue(let enabled)):
            (view as? UITextView)?.isSelectable = enabled

        case ("interactiveSelectionEnabled", .nullValue):
            (view as? UITextView)?.isSelectable = true

        case ("semanticsLabel", .stringValue(let label)):
            view.accessibilityLabel = label
            #if canImport(UIKit)
            if let label = view as? UILabel { updateSymbolAccessibility(label) }
            #endif

        case ("semanticsLabel", .nullValue):
            view.accessibilityLabel = nil
            #if canImport(UIKit)
            if let label = view as? UILabel { updateSymbolAccessibility(label) }
            #endif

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

        case ("systemSymbol", .stringValue(let descriptor)):
            #if canImport(UIKit)
            // ADR-0038: a live SF Symbol attachment, tinted by the label colour.
            // Explicit bounds keep the configured point size: without them TextKit
            // redraws a symbol attachment at the label font's size.
            if let label = view as? UILabel, let image = try? NativelyTextStyleResolver.systemSymbolLabel(descriptor) {
                let attachment = NSTextAttachment(image: image)
                attachment.bounds = CGRect(origin: .zero, size: image.size)
                // This is an attachment-only line, not 17-point label text.
                // A zero-size font removes unrelated text ascent/descent; the
                // live attachment's explicit bounds own the line geometry.
                let text = NSMutableAttributedString(attachment: attachment)
                text.addAttribute(.font, value: UIFont.systemFont(ofSize: 0),
                    range: NSRange(location: 0, length: text.length))
                label.attributedText = text
                label.textColor = label.textColor
                label.textAlignment = .center
                updateSymbolAccessibility(label)
            }
            #endif

        case ("systemSymbol", .nullValue):
            if let label = view as? UILabel {
                label.attributedText = nil
                #if canImport(UIKit)
                updateSymbolAccessibility(label)
                #endif
            }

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

        case ("borderWidth", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderWidth = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderWidth", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderWidth = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderColor", .colorValue(let argb)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderColor = argb
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderColor", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderColor = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderStyle", .intValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderStyle = Int(s)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderStyle", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderStyle = 1
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borders", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let sideStrings = s.split(separator: ";")
            if sideStrings.count == 4 {
                func parseSide(_ str: Substring) -> BorderSideConfig {
                    let parts = str.split(separator: ",")
                    if parts.count == 3, let w = Double(parts[0]), let c = UInt32(parts[1]), let st = Int(parts[2]) {
                        return BorderSideConfig(width: w, color: c, style: st)
                    }
                    return BorderSideConfig()
                }
                state.perSideBorders = (
                    top: parseSide(sideStrings[0]),
                    right: parseSide(sideStrings[1]),
                    bottom: parseSide(sideStrings[2]),
                    left: parseSide(sideStrings[3])
                )
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borders", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.perSideBorders = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadius", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadius = d
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadius", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadius = 0
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadiusCorners", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let corners = s.split(separator: ",").compactMap { Double($0) }
            if corners.count == 8 {
                state.borderRadiusCorners = corners
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("borderRadiusCorners", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.borderRadiusCorners = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shape", .intValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shape = Int(s)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shape", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shape = 0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipBehavior", .intValue(let c)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.clipBehavior = Int(c)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipBehavior", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.clipBehavior = 0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientType", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientType = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientType", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientType = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientColors", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientColors = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientColors", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientColors = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientStops", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientStops = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("gradientStops", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.gradientStops = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shadows", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let parts = s.split(separator: ";")
            var shadows: [ShadowConfig] = []
            for item in parts {
                let sub = item.split(separator: ",")
                if sub.count >= 4,
                   let argb = UInt32(sub[0]),
                   let dx = Double(sub[1]),
                   let dy = Double(sub[2]),
                   let blur = Double(sub[3]) {
                    let spread = sub.count >= 5 ? (Double(sub[4]) ?? 0.0) : 0.0
                    let style = sub.count >= 6 ? (Int(sub[5]) ?? 0) : 0
                    shadows.append(ShadowConfig(color: argb, dx: dx, dy: dy, blur: blur, spread: spread, style: style))
                }
            }
            state.shadows = shadows
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("shadows", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.shadows.removeAll()
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipOval", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isClipOval = b
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("clipOval", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isClipOval = false
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageUri", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageUri = s
            loadImage(uri: s, nodeId: nodeId)

        case ("imageUri", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageUri = nil
            state.loadedImage = nil
            state.imageError = nil
            state.imageTask?.cancel()
            state.imageTask = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageFit", .intValue(let f)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageFit = Int(f)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageFit", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageFit = 6
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageRepeat", .intValue(let r)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageRepeat = Int(r)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageRepeat", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageRepeat = 3
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageOpacity", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageOpacity = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageOpacity", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageOpacity = 1.0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageScale", .doubleValue(let d)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageScale = d
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageScale", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageScale = 1.0
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageAlignment", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let p = s.split(separator: ",").compactMap { Double($0) }
            if p.count == 2 {
                state.imageAlignment = CGPoint(x: p[0], y: p[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("imageAlignment", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.imageAlignment = .zero
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("backgroundBlendMode", .intValue(let m)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundBlendMode = Int(m)
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("backgroundBlendMode", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.backgroundBlendMode = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("isForeground", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isForeground = b
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("isForeground", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.isForeground = false
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transform", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.rawTransformString = s
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transform", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.rawTransformString = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformAlignment", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let parts = s.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                state.transformAlignment = CGPoint(x: parts[0], y: parts[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformAlignment", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformAlignment = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformOrigin", .stringValue(let s)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            let parts = s.split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 {
                state.transformOrigin = CGPoint(x: parts[0], y: parts[1])
            }
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformOrigin", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformOrigin = nil
            applyDecorationLayers(view: view, nodeId: nodeId)

        case ("transformHitTests", .boolValue(let b)):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformHitTests = b

        case ("transformHitTests", .nullValue):
            let state = getOrCreateDecorationState(nodeId: nodeId)
            state.transformHitTests = true

        case ("contentScrollView", .boolValue(let selected)):
            (view as? NativelyScrollView)?.isRouteContentScrollView = selected

        case ("contentScrollView", .nullValue):
            (view as? NativelyScrollView)?.isRouteContentScrollView = false

        case ("scrollDirection", .intValue(let dir)):
            if let scroll = view as? NativelyScrollView {
                scroll.scrollDirection = Int(dir)
            }

        case ("keyboardDismissBehavior", .intValue(let behavior)):
            if let scroll = view as? NativelyScrollView {
                #if canImport(UIKit)
                switch behavior {
                case 1: scroll.keyboardDismissMode = .onDrag
                case 2: scroll.keyboardDismissMode = .interactive
                default: scroll.keyboardDismissMode = .none
                }
                #else
                scroll.keyboardDismissMode = Int(behavior)
                #endif
            }

        case ("keyboardDismissBehavior", .nullValue):
            if let scroll = view as? NativelyScrollView {
                #if canImport(UIKit)
                scroll.keyboardDismissMode = .none
                #else
                scroll.keyboardDismissMode = 0
                #endif
            }

        case ("reverse", .boolValue(let rev)):
            if let scroll = view as? NativelyScrollView {
                scroll.isReverse = rev
            }

        case ("textDirection", .intValue(let dir)):
            if let scroll = view as? NativelyScrollView {
                scroll.textDirection = Int(dir)
            } else if let label = view as? UILabel {
                #if canImport(UIKit)
                label.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                label.textDirection = Int(dir)
                #endif
            } else if let tv = view as? UITextView {
                #if canImport(UIKit)
                tv.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                tv.textDirection = Int(dir)
                #endif
            } else if let tf = view as? UITextField {
                #if canImport(UIKit)
                tf.semanticContentAttribute = dir == 0 ? .forceRightToLeft : .forceLeftToRight
                #else
                tf.textDirection = Int(dir)
                #endif
            }

        case ("textDirection", .nullValue):
            if let scroll = view as? NativelyScrollView {
                scroll.textDirection = 1
            } else if let label = view as? UILabel {
                #if canImport(UIKit)
                label.semanticContentAttribute = .unspecified
                #else
                label.textDirection = 1
                #endif
            } else if let tv = view as? UITextView {
                #if canImport(UIKit)
                tv.semanticContentAttribute = .unspecified
                #else
                tv.textDirection = 1
                #endif
            } else if let tf = view as? UITextField {
                #if canImport(UIKit)
                tf.semanticContentAttribute = .unspecified
                #else
                tf.textDirection = 1
                #endif
            }

        case ("contentWidth", .doubleValue(let w)):
            if let scroll = view as? NativelyScrollView {
                scroll.updateContentSize(width: w, height: Double(scroll.contentSize.height), applyOffset: false)
            }

        case ("contentHeight", .doubleValue(let h)):
            if let scroll = view as? NativelyScrollView {
                scroll.updateContentSize(width: Double(scroll.contentSize.width), height: h, applyOffset: false)
            }

        case ("preparedScrollMin", .doubleValue(let value)):
            (view as? NativelyScrollView)?.preparedScrollMin = value

        case ("preparedScrollMax", .doubleValue(let value)):
            (view as? NativelyScrollView)?.preparedScrollMax = value

        case ("preparedScrollMin", .nullValue):
            (view as? NativelyScrollView)?.preparedScrollMin = 0.0

        case ("preparedScrollMax", .nullValue):
            (view as? NativelyScrollView)?.preparedScrollMax = Double.greatestFiniteMagnitude

        case ("scrollEnabled", .boolValue(let enabled)):
            (view as? UIScrollView)?.isScrollEnabled = enabled

        case ("scrollbarVisible", .boolValue(let visible)):
            (view as? NativelyScrollView)?.scrollbarVisible = visible

        case ("scrollbarVisible", .nullValue):
            (view as? NativelyScrollView)?.scrollbarVisible = false

        // Phase 13: Text input properties

        case ("placeholder", .stringValue(let s)):
            if let field = view as? NativelyTextField {
                field.nativelyPlaceholder = s
                field.refreshAttributedPlaceholder()
            } else if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholder = s
            }

        case ("placeholder", .nullValue):
            if let field = view as? NativelyTextField {
                field.nativelyPlaceholder = nil
                field.refreshAttributedPlaceholder()
            } else if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholder = nil
            }

        case ("placeholderColor", _), ("placeholderFontSize", _),
             ("placeholderFontWeight", _), ("placeholderFontStyle", _),
             ("placeholderFontFamily", _):
            applyPlaceholderStyle(view as? NativelyTextField, name: name, value: value)
            if let editor = view as? NativelyTextView {
                editor.nativelyPlaceholderStyle[name] = value
                editor.refreshPlaceholder()
            }

        case ("contentPaddingLeft", _), ("contentPaddingTop", _),
             ("contentPaddingRight", _), ("contentPaddingBottom", _):
            applyEditableContentPadding(view, name: name, value: value)

        case ("isFocused", .boolValue(let focused)):
            if focused {
                _ = view.becomeFirstResponder()
            } else {
                (view as? NativelyTextField)?.cancelSystemTextInteractionRestoration()
                (view as? NativelyTextView)?.cancelSystemTextInteractionRestoration()
                _ = view.resignFirstResponder()
            }

        case ("isFocused", .nullValue):
            (view as? NativelyTextField)?.cancelSystemTextInteractionRestoration()
            (view as? NativelyTextView)?.cancelSystemTextInteractionRestoration()
            _ = view.resignFirstResponder()

        case ("readOnly", .boolValue(let readOnly)):
            (view as? NativelyTextField)?.isReadOnly = readOnly
            if let tv = view as? NativelyTextView {
                tv.isReadOnly = readOnly
                tv.isEditable = !readOnly
            }

        case ("readOnly", .nullValue):
            (view as? NativelyTextField)?.isReadOnly = false
            (view as? NativelyTextView)?.isReadOnly = false
            (view as? NativelyTextView)?.isEditable = true

        case ("obscureText", .boolValue(let secure)):
            (view as? UITextField)?.isSecureTextEntry = secure

        case ("obscureText", .nullValue):
            (view as? UITextField)?.isSecureTextEntry = false

        case ("autocorrect", .boolValue(let enabled)):
            #if canImport(UIKit)
            let correctionType: UITextAutocorrectionType = enabled ? .yes : .no
            (view as? UITextField)?.autocorrectionType = correctionType
            (view as? UITextView)?.autocorrectionType = correctionType
            #else
            (view as? UITextField)?.autocorrectionType = enabled ? 1 : 2
            (view as? UITextView)?.autocorrectionType = enabled ? 1 : 2
            #endif

        case ("autocorrect", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.autocorrectionType = .default
            (view as? UITextView)?.autocorrectionType = .default
            #else
            (view as? UITextField)?.autocorrectionType = 0
            (view as? UITextView)?.autocorrectionType = 0
            #endif

        case ("enableSuggestions", .boolValue), ("enableSuggestions", .nullValue):
            // Flutter's own TextInputConfiguration documents enableSuggestions
            // as Android-only. UIKit ties suggestions to autocorrection, so this
            // property must not override the independently admitted autocorrect
            // setting on iOS.
            break

        case ("autofillEnabled", .boolValue(let enabled)):
            if !enabled { clearAutofillContentType(view) }

        case ("autofillEnabled", .nullValue):
            clearAutofillContentType(view)

        case ("autofillHints", .stringValue(let serialized)):
            applyAutofillHints(view, serialized: serialized)

        case ("autofillHints", .nullValue):
            applyAutofillHints(view, serialized: "[]")

        case ("autofillGroupId", .stringValue(let groupId)):
            (view as? NativelyTextField)?.nativelyAutofillGroupId = groupId
            (view as? NativelyTextView)?.nativelyAutofillGroupId = groupId

        case ("autofillGroupId", .nullValue):
            (view as? NativelyTextField)?.nativelyAutofillGroupId = nil
            (view as? NativelyTextView)?.nativelyAutofillGroupId = nil

        case ("finishAutofillContext", .stringValue(let action)):
            // UIKit exposes no equivalent of Android's explicit
            // AutofillManager.commit/cancel. Removing fields releases all
            // Natively references; UIKit owns its transaction completion.
            lastAutofillContextAction = action

        case ("keyboardType", .intValue(let k)):
            (view as? NativelyTextField)?.usesNumberKeyboard = k == 2
            (view as? NativelyTextView)?.usesNumberKeyboard = k == 2
            #if canImport(UIKit)
            (view as? UITextField)?.inputView = k == 10 ? UIView() : nil
            (view as? UITextView)?.inputView = k == 10 ? UIView() : nil
            let kbType: UIKeyboardType
            switch k {
            case 0: kbType = .default          // text
            case 1: kbType = .default          // multiline (same kb)
            case 2: kbType = .numberPad        // number
            case 3: kbType = .phonePad         // phone
            case 4: kbType = .numbersAndPunctuation // datetime
            case 5: kbType = .emailAddress     // emailAddress
            case 6: kbType = .URL              // url
            case 7: kbType = .asciiCapable     // visiblePassword
            case 8: kbType = .namePhonePad
            case 9: kbType = .default
            case 10: kbType = .default
            case 11: kbType = .webSearch
            case 12: kbType = .twitter
            default: kbType = .default
            }
            (view as? UITextField)?.keyboardType = kbType
            (view as? UITextView)?.keyboardType = kbType
            #else
            (view as? UITextField)?.keyboardType = Int(k)
            (view as? UITextView)?.keyboardType = Int(k)
            #endif
            // Numeric signed/decimal options are stored independently. Reapply
            // them after the base keyboard type so mutation order cannot change
            // the resulting UIKit keyboard.
            applyNumberKeyboardOptions(view)

        case ("keyboardType", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.keyboardType = .default
            (view as? UITextView)?.keyboardType = .default
            #else
            (view as? UITextField)?.keyboardType = 0
            (view as? UITextView)?.keyboardType = 0
            #endif

        case ("textInputAction", .intValue(let a)):
            #if canImport(UIKit)
            let returnKey: UIReturnKeyType
            switch a {
            case 0: returnKey = .default       // none
            case 1: returnKey = .default       // unspecified
            case 2: returnKey = .done          // done
            case 3: returnKey = .go            // go
            case 4: returnKey = .search        // search
            case 5: returnKey = .send          // send
            case 6: returnKey = .next          // next
            case 7: returnKey = .default       // previous (no iOS equivalent)
            case 8: returnKey = .continue
            case 9: returnKey = .join
            case 10: returnKey = .route
            case 11: returnKey = .emergencyCall
            case 12: returnKey = .default      // newline
            default: returnKey = .default
            }
            (view as? UITextField)?.returnKeyType = returnKey
            (view as? UITextView)?.returnKeyType = returnKey
            (view as? NativelyTextView)?.submitOnReturn = a != 12
            #else
            (view as? UITextField)?.returnKeyType = Int(a)
            (view as? UITextView)?.returnKeyType = Int(a)
            #endif

        case ("textInputAction", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.returnKeyType = .default
            (view as? UITextView)?.returnKeyType = .default
            #else
            (view as? UITextField)?.returnKeyType = 0
            (view as? UITextView)?.returnKeyType = 0
            #endif

        case ("textCapitalization", .intValue(let c)):
            #if canImport(UIKit)
            let capType: UITextAutocapitalizationType
            switch c {
            case 0: capType = .words
            case 1: capType = .sentences
            case 2: capType = .allCharacters
            case 3: capType = .none
            default: capType = .none
            }
            (view as? UITextField)?.autocapitalizationType = capType
            (view as? UITextView)?.autocapitalizationType = capType
            #else
            (view as? UITextField)?.autocapitalizationType = Int(c)
            (view as? UITextView)?.autocapitalizationType = Int(c)
            #endif

        case ("textCapitalization", .nullValue):
            #if canImport(UIKit)
            (view as? UITextField)?.autocapitalizationType = .none
            (view as? UITextView)?.autocapitalizationType = .none
            #else
            (view as? UITextField)?.autocapitalizationType = 0
            (view as? UITextView)?.autocapitalizationType = 0
            #endif

        case ("selectionBase", .intValue(let base)):
            (view as? NativelyTextField)?.desiredSelectionBase = Int(base)
            (view as? NativelyTextView)?.desiredSelectionBase = Int(base)

        case ("selectionBase", .nullValue):
            (view as? NativelyTextField)?.desiredSelectionBase = -1
            (view as? NativelyTextView)?.desiredSelectionBase = -1

        case ("selectionExtent", .intValue(let extent)):
            (view as? NativelyTextField)?.desiredSelectionExtent = Int(extent)
            (view as? NativelyTextView)?.desiredSelectionExtent = Int(extent)

        case ("selectionExtent", .nullValue):
            (view as? NativelyTextField)?.desiredSelectionExtent = -1
            (view as? NativelyTextView)?.desiredSelectionExtent = -1

        case ("composingStart", .intValue(let start)):
            (view as? NativelyTextField)?.desiredComposingStart = Int(start)
            (view as? NativelyTextView)?.desiredComposingStart = Int(start)

        case ("composingEnd", .intValue(let end)):
            (view as? NativelyTextField)?.desiredComposingEnd = Int(end)
            (view as? NativelyTextView)?.desiredComposingEnd = Int(end)

        case ("composingStart", .nullValue):
            (view as? NativelyTextField)?.desiredComposingStart = -1
            (view as? NativelyTextView)?.desiredComposingStart = -1

        case ("composingEnd", .nullValue):
            (view as? NativelyTextField)?.desiredComposingEnd = -1
            (view as? NativelyTextView)?.desiredComposingEnd = -1

        case ("isEditable", .boolValue(let editable)):
            (view as? UITextView)?.isEditable = editable

        case ("isEditable", .nullValue):
            (view as? UITextView)?.isEditable = false

        case ("enabled", .boolValue(let enabled)):
            (view as? UIButton)?.isEnabled = enabled
            (view as? UITextField)?.isEnabled = enabled
            (view as? NativelyTextView)?.isUserInteractionEnabled = enabled

        case ("enabled", .nullValue):
            (view as? UIButton)?.isEnabled = true
            (view as? UITextField)?.isEnabled = true
            (view as? NativelyTextView)?.isUserInteractionEnabled = true

        case ("selectAllOnFocus", .boolValue(let enabled)):
            (view as? NativelyTextField)?.selectAllOnFocus = enabled
            (view as? NativelyTextView)?.selectAllOnFocus = enabled

        case ("selectAllOnFocus", .nullValue):
            (view as? NativelyTextField)?.selectAllOnFocus = false
            (view as? NativelyTextView)?.selectAllOnFocus = false

        case ("numberSigned", .boolValue(let enabled)):
            (view as? NativelyTextField)?.numberSigned = enabled
            (view as? NativelyTextView)?.numberSigned = enabled
            applyNumberKeyboardOptions(view)

        case ("numberDecimal", .boolValue(let enabled)):
            (view as? NativelyTextField)?.numberDecimal = enabled
            (view as? NativelyTextView)?.numberDecimal = enabled
            applyNumberKeyboardOptions(view)

        default:
            break
        }
    }


    private func applyNumberKeyboardOptions(_ view: UIView) {
        let usesNumber = (view as? NativelyTextField)?.usesNumberKeyboard ??
            (view as? NativelyTextView)?.usesNumberKeyboard ?? false
        guard usesNumber else { return }
        let signed = (view as? NativelyTextField)?.numberSigned ??
            (view as? NativelyTextView)?.numberSigned ?? false
        let decimal = (view as? NativelyTextField)?.numberDecimal ??
            (view as? NativelyTextView)?.numberDecimal ?? false
        #if canImport(UIKit)
        let keyboard: UIKeyboardType = signed ? .numbersAndPunctuation : (decimal ? .decimalPad : .numberPad)
        (view as? UITextField)?.keyboardType = keyboard
        (view as? UITextView)?.keyboardType = keyboard
        #else
        let keyboard = signed ? 4 : (decimal ? 8 : 2)
        (view as? UITextField)?.keyboardType = keyboard
        (view as? UITextView)?.keyboardType = keyboard
        #endif
    }

    private func updateLabelFont(_ view: UIView, style: LabelStyle) {
        #if canImport(UIKit)
        let resolvedFont = NativelyTextStyleResolver.resolveFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style
        )
        if let label = view as? UILabel {
            label.font = resolvedFont
        } else if let tv = view as? UITextView {
            tv.font = resolvedFont
        } else if let tf = view as? UITextField {
            tf.font = resolvedFont
        }
        #else
        let resolvedFont = NativelyTextStyleResolver.resolveCTFont(
            fontFamily: style.family,
            fontSize: style.size,
            fontWeight: style.weight,
            fontStyle: style.style
        )
        if let label = view as? UILabel {
            label.font = resolvedFont
        } else if let tv = view as? UITextView {
            tv.font = resolvedFont
        } else if let tf = view as? UITextField {
            tf.font = resolvedFont
        }
        #endif
    }

    private func applyPlaceholderStyle(
        _ field: NativelyTextField?,
        name: String,
        value: NativelyValue
    ) {
        guard let field = field else { return }
        switch (name, value) {
        case ("placeholderColor", .colorValue(let color)):
            field.nativelyPlaceholderColor = color
        case ("placeholderColor", .nullValue):
            field.nativelyPlaceholderColor = nil
        case ("placeholderFontSize", .doubleValue(let size)):
            field.nativelyPlaceholderFontSize = size
        case ("placeholderFontSize", .nullValue):
            field.nativelyPlaceholderFontSize = nil
        case ("placeholderFontWeight", .intValue(let weight)):
            field.nativelyPlaceholderFontWeight = UInt16(weight)
        case ("placeholderFontWeight", .nullValue):
            field.nativelyPlaceholderFontWeight = nil
        case ("placeholderFontStyle", .intValue(let style)):
            field.nativelyPlaceholderFontStyle = UInt8(style)
        case ("placeholderFontStyle", .nullValue):
            field.nativelyPlaceholderFontStyle = nil
        case ("placeholderFontFamily", .stringValue(let family)):
            field.nativelyPlaceholderFontFamily = family
        case ("placeholderFontFamily", .nullValue):
            field.nativelyPlaceholderFontFamily = nil
        default:
            return
        }
        field.refreshAttributedPlaceholder()
    }

    private func applyEditableContentPadding(
        _ view: UIView,
        name: String,
        value: NativelyValue
    ) {
        if let field = view as? NativelyTextField {
            guard case .doubleValue(let amount) = value else {
                if case .nullValue = value {
                    field.nativelyContentInsets = nil
                    #if canImport(UIKit)
                    field.setNeedsLayout()
                    #endif
                }
                return
            }
            let insets = field.nativelyContentInsets ?? NativelyInsets(
                left: 0, top: 0, right: 0, bottom: 0
            )
            let updated = NativelyInsets(
                left: name == "contentPaddingLeft" ? amount : insets.left,
                top: name == "contentPaddingTop" ? amount : insets.top,
                right: name == "contentPaddingRight" ? amount : insets.right,
                bottom: name == "contentPaddingBottom" ? amount : insets.bottom
            )
            field.nativelyContentInsets = updated
            #if canImport(UIKit)
            field.setNeedsLayout()
            #endif
            return
        }

        guard let textView = view as? NativelyTextView else { return }
        guard case .doubleValue(let amount) = value else {
            if case .nullValue = value {
                textView.nativelyContentInsets = nil
                #if canImport(UIKit)
                textView.textContainerInset = textView.nativelyDefaultTextContainerInset
                textView.textContainer.lineFragmentPadding = textView.nativelyDefaultLineFragmentPadding
                #endif
            }
            return
        }
        let insets = textView.nativelyContentInsets ?? NativelyInsets(
            left: 0, top: 0, right: 0, bottom: 0
        )
        let updated = NativelyInsets(
            left: name == "contentPaddingLeft" ? amount : insets.left,
            top: name == "contentPaddingTop" ? amount : insets.top,
            right: name == "contentPaddingRight" ? amount : insets.right,
            bottom: name == "contentPaddingBottom" ? amount : insets.bottom
        )
        textView.nativelyContentInsets = updated
        #if canImport(UIKit)
        // Natively's contentPadding is the complete content inset. Remove
        // UITextView's additional implicit horizontal fragment padding so
        // native text geometry agrees with the outer Dart measurement.
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainerInset = UIEdgeInsets(
            top: CGFloat(updated.top),
            left: CGFloat(updated.left),
            bottom: CGFloat(updated.bottom),
            right: CGFloat(updated.right)
        )
        #endif
    }

    private func buildAttributedString(_ attrText: NativelyAttributedText) -> NSAttributedString {
        let result = NSMutableAttributedString(string: attrText.text)
        let utf16Length = (attrText.text as NSString).length

        for run in attrText.runs {
            let start = Int(run.start)
            let end = Int(run.end)
            guard start <= end, end <= utf16Length else { continue }
            let length = end - start
            if length == 0 { continue }
            let range = NSRange(location: start, length: length)

            var attributes: [NSAttributedString.Key: Any] = [:]
            #if canImport(UIKit)
            let font = NativelyTextStyleResolver.resolveFont(
                fontFamily: run.fontFamily,
                fontSize: run.fontSize,
                fontWeight: run.fontWeight,
                fontStyle: run.fontStyle
            )
            attributes[.font] = font
            if let colorVal = run.color {
                attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(colorVal)
            }
            #else
            let font = NativelyTextStyleResolver.resolveCTFont(
                fontFamily: run.fontFamily,
                fontSize: run.fontSize,
                fontWeight: run.fontWeight,
                fontStyle: run.fontStyle
            )
            attributes[NSAttributedString.Key(kCTFontAttributeName as String)] = font
            #endif

            result.addAttributes(attributes, range: range)
        }
        return result
    }

    // MARK: - Event Registration & Teardown

    private func eventView(_ id: UInt64) -> UIView? {
        #if canImport(UIKit)
        return nativeView(id) ?? nativeItem(id)?.customView
        #else
        return nativeView(id)
        #endif
    }

    #if canImport(UIKit)
    private func rebindHostedEvents(_ id: UInt64, change: () -> Void) {
        let events = registeredEvents.filter { $0.nodeId == id }.map { $0.eventType }
        for event in events { unregisterEvent(id, event) }
        change()
        for event in events { registerEvent(id, event) }
    }
    #endif

    private func registerEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        guard registeredEvents.insert(key).inserted else { return }
        #if canImport(UIKit)
        if let item = nativeItem(id), item.customView == nil {
            item.target = self
            item.action = #selector(handleBarItemTap(_:))
            return
        }
        #endif
        guard let view = eventView(id) else { return }

        if eventType == "scroll", let scroll = view as? NativelyScrollView {
            scroll.onScroll = { [weak self] offset in
                self?.dispatchScroll(nodeId: id, offset: offset)
            }
            return
        }

        if eventType == "scrollAnimationEnd", let scroll = view as? NativelyScrollView {
            scroll.onScrollAnimationEnd = { [weak self] offset in
                self?.dispatchScrollAnimationEnd(nodeId: id, offset: offset)
            }
            return
        }

        if ["navigation", "edit", "submit", "focusChange"].contains(eventType) {
            return
        }

        #if canImport(UIKit)
        if let button = view as? NativelyConfiguredButton {
            if ["buttonPressed", "buttonHover", "buttonFocus"].contains(eventType) {
                button.stateEvent = { [weak self] name, value in
                    self?.dispatch(nodeId: id, eventType: name, payload: [value ? 1 : 0])
                }
                if eventType == "buttonHover" {
                    let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleButtonHover(_:)))
                    hover.cancelsTouchesInView = false
                    button.addGestureRecognizer(hover)
                    recognizers[key] = hover
                }
            } else if eventType == "onLongPress" {
                let hold = UILongPressGestureRecognizer(target: self, action: #selector(handleButtonLongPress(_:)))
                // Only a requested long press cancels the UIButton release action.
                button.addGestureRecognizer(hold)
                recognizers[key] = hold
            } else {
                button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .primaryActionTriggered)
            }
            return
        }
        if let button = view as? UIButton {
            button.addTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
            return
        }
        #endif

        let tap = NativelyTapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.nodeId = id
        tap.eventType = eventType
        // Container-level callbacks (for example, a decorated text field's
        // tap-to-focus handler) observe touches without consuming events owned
        // by interactive descendants such as suffix buttons.
        tap.cancelsTouchesInView = false
        if view is UITextView {
            #if canImport(UIKit)
            tap.delegate = tap
            #endif
        }
        view.addGestureRecognizer(tap)
        recognizers[key] = tap
    }

    private func unregisterEvent(_ id: UInt64, _ eventType: String) {
        let key = EventKey(nodeId: id, eventType: eventType)
        registeredEvents.remove(key)
        #if canImport(UIKit)
        if let item = nativeItem(id), item.customView == nil {
            item.target = nil
            item.action = nil
            return
        }
        #endif

        if eventType == "scroll", let scroll = nativeView(id) as? NativelyScrollView {
            scroll.onScroll = nil
            return
        }

        if eventType == "scrollAnimationEnd", let scroll = nativeView(id) as? NativelyScrollView {
            scroll.onScrollAnimationEnd = nil
            return
        }

        if ["navigation", "edit", "submit", "focusChange"].contains(eventType) {
            return
        }

        if let tap = recognizers.removeValue(forKey: key) {
            tap.view?.removeGestureRecognizer(tap)
        }

        #if canImport(UIKit)
        if let button = eventView(id) as? NativelyConfiguredButton {
            if !registeredEvents.contains(where: { $0.nodeId == id && ["onPressed", "onTap"].contains($0.eventType) }) {
                button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .primaryActionTriggered)
            }
            if !registeredEvents.contains(where: { $0.nodeId == id && ["buttonPressed", "buttonHover", "buttonFocus"].contains($0.eventType) }) {
                button.stateEvent = nil
            }
        } else if let button = eventView(id) as? UIButton,
           !registeredEvents.contains(where: { $0.nodeId == id }) {
            button.removeTarget(self, action: #selector(handleButtonTap(_:)), for: .touchUpInside)
        }
        #endif
    }

    @objc private func handleTap(_ recognizer: NativelyTapGestureRecognizer) {
        dispatch(nodeId: recognizer.nodeId, eventType: recognizer.eventType)
    }

    #if canImport(UIKit)
    @objc private func handleBarItemTap(_ sender: UIBarButtonItem) {
        guard let pair = platformNodes.first(where: { entry in
            if case .item(let item) = entry.value { return item === sender }
            return false
        }), sender.isEnabled else { return }
        dispatch(nodeId: pair.key, eventType: "onPressed")
    }

    // The OS gate is distinct from the host's projection capability. The major
    // parameter also makes the intentional legacy no-op independently testable.
    static func applyAppBarSubtitle(_ item: UINavigationItem, properties: [String: NativelyValue],
        operatingSystemMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) {
        guard operatingSystemMajor >= 26 else { return }
        if #available(iOS 26.0, *) {
            guard case .stringValue(let text)? = properties["appBarSubtitle.text"] else {
                item.__attributedSubtitle = nil
                item.__largeAttributedSubtitle = nil
                item.subtitle = nil
                item.largeSubtitle = nil
                return
            }
            let appearance = UINavigationBarAppearance()
            item.__attributedSubtitle = NSAttributedString(string: text,
                attributes: subtitleAttributes(properties, defaults: appearance.subtitleTextAttributes))
            item.__largeAttributedSubtitle = NSAttributedString(string: text,
                attributes: subtitleAttributes(properties, defaults: appearance.largeSubtitleTextAttributes))
        }
    }

    private static func subtitleAttributes(_ properties: [String: NativelyValue],
        defaults: [NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any] {
        let prefix = "appBarSubtitle."
        var attributes: [NSAttributedString.Key: Any] = [:]
        if case .colorValue(let color)? = properties[prefix + "textColor"] {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        if case .intValue(let direction)? = properties[prefix + "textDirection"] {
            let paragraph = NSMutableParagraphStyle()
            paragraph.baseWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
            attributes[.paragraphStyle] = paragraph
        }
        let fontKeys = ["fontFamily", "fontSize", "fontWeight", "fontStyle"]
        if fontKeys.contains(where: { properties[prefix + $0] != nil }),
           let nativeFont = defaults[.font] as? UIFont {
            // Named dynamic-type descriptors can retain their original face despite
            // added weight traits. Resolve explicit font fields from the public
            // native family/traits while preserving every omitted field.
            var descriptor = UIFontDescriptor(fontAttributes: [
                .family: nativeFont.familyName,
                .traits: nativeFont.fontDescriptor.object(forKey: .traits) ?? [:],
            ])
            var size = nativeFont.pointSize
            if case .stringValue(let family)? = properties[prefix + "fontFamily"] {
                descriptor = descriptor.withFamily(family)
            }
            if case .doubleValue(let explicitSize)? = properties[prefix + "fontSize"] { size = explicitSize }
            if case .intValue(let weight)? = properties[prefix + "fontWeight"] {
                let weights: [Int64: UIFont.Weight] = [100: .ultraLight, 200: .thin, 300: .light,
                    400: .regular, 500: .medium, 600: .semibold, 700: .bold, 800: .heavy, 900: .black]
                var traits = descriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any] ?? [:]
                traits[.weight] = (weights[weight] ?? .regular).rawValue
                descriptor = descriptor.addingAttributes([.traits: traits])
            }
            if case .intValue(let style)? = properties[prefix + "fontStyle"] {
                var traits = descriptor.symbolicTraits
                if style == 1 { traits.insert(.traitItalic) } else { traits.remove(.traitItalic) }
                descriptor = descriptor.withSymbolicTraits(traits) ?? descriptor
            }
            attributes[.font] = UIFont(descriptor: descriptor, size: size)
        }
        return attributes
    }

    private func applyAppBarTitle(_ item: UINavigationItem, properties: [String: NativelyValue]) -> [NSAttributedString.Key: Any] {
        let prefix = "appBarTitle."
        if case .stringValue(let title)? = properties[prefix + "text"] {
            // An explicit title direction applies only to the title text, as an
            // isolate inside the bar's own direction (appBarDirection).
            if case .intValue(let direction)? = properties[prefix + "textDirection"] {
                item.title = (direction == 0 ? "\u{2067}" : "\u{2066}") + title + "\u{2069}"
            } else { item.title = title }
        } else { item.title = nil }
        var attributes: [NSAttributedString.Key: Any] = [:]
        if case .colorValue(let color)? = properties[prefix + "textColor"] {
            attributes[.foregroundColor] = NativelyTextStyleResolver.resolveColor(color)
        }
        if case .doubleValue(let size)? = properties[prefix + "fontSize"] {
            let weight: UInt16
            if case .intValue(let value)? = properties[prefix + "fontWeight"] { weight = UInt16(value) }
            else { weight = 400 }
            let style: UInt8
            if case .intValue(let value)? = properties[prefix + "fontStyle"] { style = UInt8(value) }
            else { style = 0 }
            let family: String?
            if case .stringValue(let value)? = properties[prefix + "fontFamily"] { family = value }
            else { family = nil }
            attributes[.font] = NativelyTextStyleResolver.resolveFont(fontFamily: family,
                fontSize: size, fontWeight: weight, fontStyle: style)
        }
        return attributes
    }

    @objc private func handleButtonLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let button = recognizer.view as? UIButton,
              button.isEnabled, let pair = platformNodes.first(where: {
                  if case .view(let view) = $0.value { return view === button }
                  if case .item(let item) = $0.value { return item.customView === button }
                  return false
              }) else { return }
        dispatch(nodeId: pair.key, eventType: "onLongPress")
    }

    @objc private func handleButtonHover(_ recognizer: UIHoverGestureRecognizer) {
        guard let button = recognizer.view as? NativelyConfiguredButton else { return }
        if recognizer.state == .began { button.stateEvent?("buttonHover", true) }
        else if recognizer.state == .ended || recognizer.state == .cancelled { button.stateEvent?("buttonHover", false) }
    }

    @objc private func handleButtonTap(_ sender: UIButton) {
        guard let pair = platformNodes.first(where: {
                  if case .view(let view) = $0.value { return view === sender }
                  if case .item(let item) = $0.value { return item.customView === sender }
                  return false
              }) else {
            return
        }
        // Button tap dispatches logical onPressed
        dispatch(nodeId: pair.key, eventType: "onPressed")
        dispatch(nodeId: pair.key, eventType: "onTap")
    }
    #endif

    private func dispatch(nodeId: UInt64, eventType: String, payload: [UInt8]? = nil) {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard !isPublicationHeldNode(nodeId), !isStagedPublicationNode(nodeId),
              registeredEvents.contains(key), let eventDispatcher else {
            return
        }
        eventType.withCString { cString in
            if let payload = payload, !payload.isEmpty {
                payload.withUnsafeBytes { rawBuffer in
                    eventDispatcher(nodeId, cString, rawBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self), UInt64(payload.count))
                }
            } else {
                eventDispatcher(nodeId, cString, nil, 0)
            }
        }
    }

    private func scheduleRuntimeFrame() {
        runtimeFrameScheduler.request { [weak self] in
            guard let eventDispatcher = self?.eventDispatcher else { return }
            "__natively_runtime_frame__".withCString { eventType in
                eventDispatcher(0, eventType, nil, 0)
            }
        }
    }

    private func dispatchScroll(nodeId: UInt64, offset: Double) {
        var value = offset
        var bytes = [UInt8](repeating: 0, count: 8)
        withUnsafeBytes(of: &value) { raw in
            for i in 0..<8 {
                bytes[i] = raw[i]
            }
        }
        dispatch(nodeId: nodeId, eventType: "scroll", payload: bytes)
        // The Dart callback may have dirtied a lazy viewport. Schedule one
        // platform-frame service event after that synchronous callback unwinds.
        scheduleRuntimeFrame()
    }

    private func dispatchScrollAnimationEnd(nodeId: UInt64, offset: Double) {
        var value = offset
        var bytes = [UInt8](repeating: 0, count: 8)
        withUnsafeBytes(of: &value) { raw in
            for i in 0..<8 {
                bytes[i] = raw[i]
            }
        }
        dispatch(nodeId: nodeId, eventType: "scrollAnimationEnd", payload: bytes)
    }

    // MARK: - Text Input Event Dispatchers

    /// Dispatches an editing state change to Dart.
    ///
    /// Binary payload (little-endian):
    ///   textLength: uint32, textUtf8: bytes,
    ///   selectionBase: int32, selectionExtent: int32,
    ///   composingStart: int32, composingEnd: int32.
    func dispatchTextEdit(
        nodeId: UInt64,
        text: String,
        selectionBase: Int32,
        selectionExtent: Int32,
        composingStart: Int32,
        composingEnd: Int32
    ) {
        // Sparse corrections inherit unchanged ranges from the observed editor,
        // rather than replaying ranges from the last Dart-authored command.
        if let editor = nativeView(nodeId) as? NativelyTextField {
            editor.desiredSelectionBase = Int(selectionBase)
            editor.desiredSelectionExtent = Int(selectionExtent)
            editor.desiredComposingStart = Int(composingStart)
            editor.desiredComposingEnd = Int(composingEnd)
        } else if let editor = nativeView(nodeId) as? NativelyTextView {
            editor.desiredSelectionBase = Int(selectionBase)
            editor.desiredSelectionExtent = Int(selectionExtent)
            editor.desiredComposingStart = Int(composingStart)
            editor.desiredComposingEnd = Int(composingEnd)
        }
        let utf8 = Array(text.utf8)
        let textLen = UInt32(utf8.count)
        // 4 (textLength) + utf8.count + 4*4 (selection/composing offsets)
        var bytes = [UInt8](repeating: 0, count: 4 + utf8.count + 16)
        var offset = 0
        // textLength: uint32 LE
        withUnsafeBytes(of: textLen.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // textUtf8
        for i in 0..<utf8.count { bytes[offset + i] = utf8[i] }
        offset += utf8.count
        // selectionBase: int32 LE
        withUnsafeBytes(of: selectionBase.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // selectionExtent: int32 LE
        withUnsafeBytes(of: selectionExtent.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // composingStart: int32 LE
        withUnsafeBytes(of: composingStart.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        offset += 4
        // composingEnd: int32 LE
        withUnsafeBytes(of: composingEnd.littleEndian) { raw in
            for i in 0..<4 { bytes[offset + i] = raw[i] }
        }
        dispatch(nodeId: nodeId, eventType: "edit", payload: bytes)
    }

    /// Dispatches a text submission event to Dart.
    ///
    /// Binary payload (little-endian):
    ///   textLength: uint32, textUtf8: bytes.
    func dispatchTextSubmit(nodeId: UInt64, text: String) {
        let utf8 = Array(text.utf8)
        let textLen = UInt32(utf8.count)
        var bytes = [UInt8](repeating: 0, count: 4 + utf8.count)
        withUnsafeBytes(of: textLen.littleEndian) { raw in
            for i in 0..<4 { bytes[i] = raw[i] }
        }
        for i in 0..<utf8.count { bytes[4 + i] = utf8[i] }
        dispatch(nodeId: nodeId, eventType: "submit", payload: bytes)
    }

    /// Dispatches a focus change event to Dart.
    ///
    /// Binary payload: hasFocus: uint8 (1 = true, 0 = false).
    func dispatchFocusChange(nodeId: UInt64, hasFocus: Bool) {
        let bytes: [UInt8] = [hasFocus ? 1 : 0]
        dispatch(nodeId: nodeId, eventType: "focusChange", payload: bytes)
    }

    /// Injects an event programmatically for testing.
    public func triggerEvent(nodeId: UInt64, eventType: String) -> Int32 {
        let key = EventKey(nodeId: nodeId, eventType: eventType)
        guard nativeView(nodeId) != nil, registeredEvents.contains(key), eventDispatcher != nil else {
            return -1
        }
        dispatch(nodeId: nodeId, eventType: eventType)
        return 0
    }

    /// Resets all host state (views, hierarchy, recognizers, dispatcher).
    public func reset() {
        s_lazyRangePreparer = nil
        #if canImport(UIKit)
        disposeEnvironmentObservers()
        NativelyMeasurementHost.invalidateButtonContext()
        #endif
        navigationEpoch = 0
        for stage in publicationStages.values {
            stage.compartment?.removeFromSuperview()
        }
        publicationStages.removeAll()
        stagedPublicationRequests.removeAll()
        publicationTerminals.removeAll()
        publicationDependencies.removeAll()
        pendingPublicationReleases.removeAll()
        stagedNodeOwners.removeAll()
        for hold in publicationHolds.values {
            hold.shield?.removeFromSuperview()
            for exit in hold.exits.values {
                exit.shield.removeFromSuperview()
                exit.view.accessibilityElementsHidden = exit.accessibilityElementsHidden
            }
        }
        publicationHolds.removeAll()
        lastPublicationIds.removeAll()
        publishedGenerations.removeAll()
        publishedRequests.removeAll()
        #if canImport(UIKit)
        for id in platformNodes.keys { (nativeView(id) as? NativelyAppBarSearch)?.teardown() }
        Array(pageNavigators.values).forEach { $0.close() }
        retiredNavigators.removeAll()
        #endif
        runtimeFrameScheduler.cancel()
        // Snapshot keys before iterating to avoid mutating registeredEvents while iterating.
        for key in Array(registeredEvents) {
            unregisterEvent(key.nodeId, key.eventType)
        }
        for id in Array(platformNodes.keys) {
            cleanupNodeResources(id)
        }
        configuredButtonProperties.removeAll()
        for node in platformNodes.values {
            guard case .view(let view) = node else { continue }
            view.removeFromSuperview()
        }
        platformNodes.removeAll()
        childrenMap.removeAll()
        nodeParents.removeAll()
        labelStyles.removeAll()
        decorationStates.removeAll()
        recyclableViewDefaults.removeAll()
        lastMutationBatchCreatedViewCount = 0
        lastMutationBatchReusedViewCount = 0
        lastAutofillContextAction = nil
        mountedContentRoot = nil
        eventDispatcher = nil
        lastEnvironmentSnapshot = nil
        #if canImport(UIKit)
        keyboardFrameInScreen = nil
        #else
        s_inMemoryPasteboard = nil
        #endif
        navigationEpoch = Self.allocateEpoch()
    }
}

// MARK: - C ABI Exports

@_cdecl("natively_ios_abi_version")
public func natively_ios_abi_version() -> UInt32 {
    NativelyWireDecoder.abiVersion
}

@_cdecl("natively_ios_supports_scoped_retirement")
public func natively_ios_supports_scoped_retirement() -> UInt32 {
    1
}

@_cdecl("natively_ios_supports_zero_edit_navigation")
public func natively_ios_supports_zero_edit_navigation() -> UInt32 {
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

@_cdecl("natively_ios_navigation_epoch")
public func natively_ios_navigation_epoch() -> UInt64 {
    guard Thread.isMainThread else { return 0 }
    return NativelyIosHost.shared.navigationEpoch
}

@_cdecl("natively_ios_reset")
public func natively_ios_reset() {
    NativelyIosHost.shared.reset()
}

@_cdecl("natively_ios_get_view")
public func natively_ios_get_view(_ nodeId: UInt64) -> UnsafeMutableRawPointer? {
    guard let view = NativelyIosHost.shared.nativeView(nodeId) else {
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

@_cdecl("natively_ios_get_environment")
public func natively_ios_get_environment(_ outBuffer: UnsafeMutablePointer<UInt8>?, _ bufferLen: UInt64) -> Int32 {
    guard let outBuffer else { return -1 }
    guard bufferLen >= 192 else { return -2 }
    let snapshot = NativelyIosHost.shared.sampleEnvironment()
    let bytes = snapshot.encodeRoot()
    bytes.withUnsafeBytes { raw in
        if let base = raw.baseAddress {
            outBuffer.initialize(from: base.assumingMemoryBound(to: UInt8.self), count: 192)
        }
    }
    return 0
}

private var s_inMemoryPasteboard: String? = nil

@_cdecl("natively_ios_clipboard_set_text")
public func natively_ios_clipboard_set_text(_ utf8Bytes: UnsafePointer<UInt8>?, _ len: UInt64) -> Int32 {
    let stringVal: String
    if let utf8Bytes = utf8Bytes, len > 0 {
        let data = Data(bytes: utf8Bytes, count: Int(len))
        guard let str = String(data: data, encoding: .utf8) else {
            return -16 // NATIVELY_ERROR_MALFORMED_UTF8
        }
        stringVal = str
    } else {
        stringVal = ""
    }
    #if canImport(UIKit)
    if stringVal.isEmpty {
        UIPasteboard.general.items = []
    } else {
        UIPasteboard.general.string = stringVal
    }
    #else
    s_inMemoryPasteboard = stringVal.isEmpty ? nil : stringVal
    #endif
    return 0
}

@_cdecl("natively_ios_clipboard_get_text")
public func natively_ios_clipboard_get_text(
    _ outBuffer: UnsafeMutablePointer<UInt8>?,
    _ capacity: UInt64,
    _ outLen: UnsafeMutablePointer<UInt64>?
) -> Int32 {
    guard let outLen = outLen else {
        return -1
    }
    let text: String?
    #if canImport(UIKit)
    text = UIPasteboard.general.string
    #else
    text = s_inMemoryPasteboard
    #endif

    guard let text = text, !text.isEmpty else {
        outLen.pointee = 0
        return 0
    }

    let utf8Data = Data(text.utf8)
    let needed = UInt64(utf8Data.count)
    outLen.pointee = needed

    guard let outBuffer = outBuffer else {
        return 0 // Querying size only
    }

    if capacity < needed {
        return -2 // Buffer too small
    }

    utf8Data.copyBytes(to: outBuffer, count: Int(needed))
    return 0
}

@_cdecl("natively_ios_clipboard_has_text")
public func natively_ios_clipboard_has_text() -> Int32 {
    #if canImport(UIKit)
    if let string = UIPasteboard.general.string, !string.isEmpty {
        return 1
    }
    return 0
    #else
    if let str = s_inMemoryPasteboard, !str.isEmpty {
        return 1
    }
    return 0
    #endif
}

// Optional ADR-0043 capability; mutation and measurement ABI versions are unchanged.
public typealias NativelyLazyRangePreparer = @convention(c) (
    Int64, Double, Double, Double, Double, Double
) -> Int32
private var s_lazyRangePreparer: NativelyLazyRangePreparer?

@_cdecl("natively_ios_lazy_range_preparation_abi_version")
public func natively_ios_lazy_range_preparation_abi_version() -> UInt32 { 1 }

@_cdecl("natively_ios_set_lazy_range_preparer")
public func natively_ios_set_lazy_range_preparer(_ callback: NativelyLazyRangePreparer?) {
    s_lazyRangePreparer = callback
}

import Foundation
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

#endif

#if canImport(UIKit)
import UIKit

/// Read-only `Text` content. Natively lays the frame out to the measured text
/// and scrolling is disabled, so the bounds origin is never a scroll position
/// that the user or UIKit owns; it must stay at zero (as NativelyParagraph's
/// inner text view does). UIKit can otherwise leave a nonzero offset on a
/// non-scrolling text view of a covered route that was laid out across an
/// interface rotation, which paints the text shifted up and clipped when the
/// route returns (iOS 27: offset 18 on a 34 pt title after landscape push,
/// portrait rotation and pop).
final class NativelyPassiveTextView: UITextView {
    override var contentOffset: CGPoint {
        didSet { resetScrollOriginIfDisabled() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        resetScrollOriginIfDisabled()
    }

    private func resetScrollOriginIfDisabled() {
        guard !isScrollEnabled, super.contentOffset != .zero else { return }
        super.contentOffset = .zero
    }
}

extension UITextView {
    /// Read-only text (SelectableText, trailing-text bodies) takes its paragraph
    /// base direction from the Dart Directionality, like Flutter, instead of
    /// TextKit's natural first-strong-character rule. The forced semantic
    /// attribute carries that direction; `.unspecified` keeps natural behavior.
    /// Editable NativelyTextView content is outside this rule (Phase 13).
    func applyExplicitBaseWritingDirection() {
        let direction: NSWritingDirection
        switch semanticContentAttribute {
        case .forceRightToLeft: direction = .rightToLeft
        case .forceLeftToRight: direction = .leftToRight
        default: return
        }
        guard let current = attributedText, current.length > 0 else { return }

        let alignment = textAlignment
        let source = NSMutableAttributedString(attributedString: current)
        let whole = NSRange(location: 0, length: source.length)
        var changed = false

        source.enumerateAttribute(.paragraphStyle, in: whole) { value, range, _ in
            let existing = value as? NSParagraphStyle
            guard existing?.baseWritingDirection != direction else { return }

            let style = (existing?.mutableCopy() as? NSMutableParagraphStyle) ?? NSMutableParagraphStyle()
            if existing == nil { style.alignment = alignment }
            style.baseWritingDirection = direction
            source.addAttribute(.paragraphStyle, value: style, range: range)
            changed = true
        }

        if changed { attributedText = source }
    }
}

/// A passive paragraph's allocation is independent of its native glyph viewport.
/// Only this root participates in layout and accessibility. TextKit owns all
/// shaping, line breaking and truncation; no text is shortened or replayed.
final class NativelyParagraph: UIView {
    let textView: UITextView = NativelyPassiveTextView()

    var softWrap = true
    var overflow = 0
    var maxLines = 0
    var direction: Int32 = 1
    var explicitAccessibilityLabel: String?
    var fadeFont = UIFont.systemFont(ofSize: 14)
    var usesAttributedContent = false

    private let fade = CAGradientLayer()
    private(set) var metrics = NativelyParagraphMetrics.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        backgroundColor = .clear
        Self.prepare(textView)
        addSubview(textView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    static func prepare(_ view: UITextView) {
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.backgroundColor = .clear
    }

    func contentDidChange() {
        accessibilityLabel = explicitAccessibilityLabel ?? textView.attributedText?.string ?? textView.text
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        metrics = Self.configure(textView, width: bounds.width, softWrap: softWrap,
                                 overflow: overflow, maxLines: maxLines, direction: direction)
        let paintWidth = metrics.paintWidth
        textView.frame = CGRect(x: direction == 0 ? bounds.width - paintWidth : 0, y: 0,
                                width: paintWidth, height: metrics.height)
        textView.contentOffset = .zero
        clipsToBounds = overflow != 3
        updateFade()
    }

    private func updateFade() {
        textView.layer.mask = nil
        guard overflow == 1, bounds.width > 0, bounds.height > 0 else { return }
        let horizontal = metrics.paintWidth > bounds.width
        let vertical = metrics.unlimitedHeight > bounds.height || metrics.hiddenLines
        guard horizontal || vertical else { return }

        let token = NSAttributedString(string: "\u{2026}", attributes: [.font: fadeFont]).size()
        let extent = min(horizontal ? bounds.width : bounds.height,
                         horizontal ? token.width : token.height / 2)
        guard extent > 0 else { return }
        let allocation = CGRect(x: -textView.frame.minX, y: 0, width: bounds.width, height: bounds.height)
        fade.frame = allocation
        let fraction = extent / (horizontal ? bounds.width : bounds.height)
        if horizontal && direction == 0 {
            fade.colors = [UIColor.clear.cgColor, UIColor.black.cgColor, UIColor.black.cgColor]
            fade.locations = [0, NSNumber(value: Double(fraction)), 1]
        } else {
            fade.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
            fade.locations = [0, NSNumber(value: Double(1 - fraction)), 1]
        }
        fade.startPoint = .zero
        fade.endPoint = horizontal ? CGPoint(x: 1, y: 0) : CGPoint(x: 0, y: 1)
        textView.layer.mask = fade
    }

    /// The shared native configuration used for detached measurement and mounted
    /// paint. An unwrapped native pass supplies explicit-paragraph widths/caps;
    /// the final TextKit container supplies all published metrics and glyphs.
    static func configure(_ view: UITextView, width: CGFloat, softWrap: Bool,
                          overflow: Int, maxLines: Int, direction: Int32) -> NativelyParagraphMetrics {
        // Select the existing TextKit 1 paragraph owner before configuring its
        // container. UIKit can replace the container during that first access.
        _ = view.layoutManager
        let source = NSMutableAttributedString(attributedString: view.attributedText ?? NSAttributedString(string: view.text ?? ""))
        let style = NSMutableParagraphStyle()
        style.alignment = view.textAlignment
        style.baseWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
        style.lineBreakMode = .byWordWrapping
        if source.length > 0 {
            source.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: source.length))
        }
        view.attributedText = source
        view.textContainer.widthTracksTextView = false
        view.textContainer.heightTracksTextView = false
        view.textContainer.maximumNumberOfLines = 0
        view.textContainer.lineBreakMode = .byWordWrapping
        view.textContainer.size = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        let unwrapped = fragments(view)
        let naturalWidth = unwrapped.width
        let constrainedWidth = width == CGFloat.greatestFiniteMagnitude ? ceil(naturalWidth) : width
        let layoutWidth = softWrap || overflow == 2 ? constrainedWidth : max(constrainedWidth, ceil(naturalWidth))
        var cap = maxLines
        if overflow == 2 && cap == 0,
           let first = unwrapped.widths.firstIndex(where: { $0 > constrainedWidth }) {
            cap = first + 1
        }

        view.textContainer.size = CGSize(width: layoutWidth, height: CGFloat.greatestFiniteMagnitude)
        view.textContainer.maximumNumberOfLines = 0
        let unlimited = fragments(view)
        view.textContainer.maximumNumberOfLines = cap
        view.textContainer.lineBreakMode = overflow == 2 ? .byTruncatingTail : .byWordWrapping
        let final = fragments(view)
        return NativelyParagraphMetrics(width: min(constrainedWidth, ceil(final.width)), height: ceil(final.height),
            baseline: final.baseline, naturalWidth: naturalWidth, paintWidth: layoutWidth,
            unlimitedHeight: unlimited.height, hiddenLines: cap > 0 && unlimited.widths.count > cap)
    }

    private static func fragments(_ view: UITextView) -> (width: CGFloat, height: CGFloat, baseline: CGFloat, widths: [CGFloat]) {
        let manager = view.layoutManager
        manager.ensureLayout(for: view.textContainer)
        var width: CGFloat = 0
        var height: CGFloat = 0
        var baseline: CGFloat?
        var widths: [CGFloat] = []
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: view.textContainer)) { fragment, used, _, range, _ in
            width = max(width, used.width)
            height = used.maxY
            widths.append(used.width)
            baseline = baseline ?? fragment.minY + manager.location(forGlyphAt: range.location).y
        }
        if manager.extraLineFragmentTextContainer != nil &&
           (view.textContainer.maximumNumberOfLines == 0 || widths.count < view.textContainer.maximumNumberOfLines) {
            height = manager.extraLineFragmentUsedRect.maxY
            baseline = baseline ?? manager.extraLineFragmentUsedRect.minY + (view.font?.ascender ?? 0)
            widths.append(0)
        }
        return (width, height, baseline ?? 0, widths)
    }
}

struct NativelyParagraphMetrics {
    var width: CGFloat
    var height: CGFloat
    var baseline: CGFloat
    var naturalWidth: CGFloat
    var paintWidth: CGFloat
    var unlimitedHeight: CGFloat
    var hiddenLines: Bool

    static let zero = NativelyParagraphMetrics(width: 0, height: 0, baseline: 0,
        naturalWidth: 0, paintWidth: 0, unlimitedHeight: 0, hiddenLines: false)
}
#endif

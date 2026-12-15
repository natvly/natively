import Foundation
#if canImport(UIKit)
import UIKit
import CoreFoundation

struct NativelyHostedSymbol {
    let image: UIImage
    let usesNativeSize: Bool
    let scale: CGFloat
    let usesNativeTint: Bool

    init(_ descriptor: String) throws {
        guard let values = try JSONSerialization.jsonObject(with: Data(descriptor.utf8)) as? [Any],
              values.count == 7, let name = values[0] as? String,
              values[1] is NSNull, values[2] is NSNull,
              let weight = values[3] as? NSNumber, CFGetTypeID(weight) != CFBooleanGetTypeID(),
              (100...900).contains(weight.doubleValue), weight.doubleValue.truncatingRemainder(dividingBy: 100) == 0,
              let scale = values[5] as? NSNumber, CFGetTypeID(scale) != CFBooleanGetTypeID(),
              scale.doubleValue.isFinite, scale.doubleValue > 0, scale.doubleValue <= 4096,
              let tint = values[6] as? NSNumber, CFGetTypeID(tint) == CFBooleanGetTypeID()
        else { throw NativelyMeasurementHost.ButtonFittingError.configuration }
        let pointSize: Double?
        if values[4] is NSNull {
            pointSize = nil
        } else if let size = values[4] as? NSNumber, CFGetTypeID(size) != CFBooleanGetTypeID(),
                  scale.doubleValue == 1, tint.boolValue {
            pointSize = size.doubleValue
        } else {
            throw NativelyMeasurementHost.ButtonFittingError.configuration
        }
        image = try NativelyTextStyleResolver.systemSymbol(name: name, size: pointSize, weight: weight.uint16Value)
        usesNativeSize = pointSize == nil
        self.scale = CGFloat(scale.doubleValue)
        usesNativeTint = tint.boolValue
    }
}

public class NativelyLabel: UILabel {
    private struct GlyphTraits: Equatable {
        let category: UIContentSizeCategory
        let appearance: UInt8
        let controlSize: UInt8
        let profile: UInt16
    }

    var hostedGlyph: NativelyHostedSymbol? {
        didSet {
            glyphTraits = nil
            if hostedGlyph == nil {
                hostedImage?.removeFromSuperview()
                hostedImage = nil
            }
            setNeedsLayout()
        }
    }

    private var hostedImage: UIImageView?
    private var glyphTraits: GlyphTraits?
    private var glyphSize = CGSize.zero

    public override var textColor: UIColor! {
        didSet {
            if hostedGlyph?.usesNativeTint == false { hostedImage?.tintColor = textColor }
        }
    }

    func refreshHostedGlyph(_ button: NativelyConfiguredButton) {
        guard #available(iOS 17.0, *), let appearance = button.composedGlyphAppearance else { return }
        refreshHostedGlyph(appearance, category: button.traitCollection.preferredContentSizeCategory,
                           tint: button.imageView?.tintColor ?? button.tintColor)
    }

    @available(iOS 17.0, *)
    func refreshHostedGlyph(_ appearance: NativelyMeasurementHost.ButtonConfiguration,
                            category: UIContentSizeCategory, tint: UIColor) {
        guard let glyph = hostedGlyph else { return }

        let image: UIImageView
        if let current = hostedImage {
            image = current
        } else {
            image = UIImageView()
            image.isAccessibilityElement = false
            image.isUserInteractionEnabled = false
            image.contentMode = .scaleAspectFit
            addSubview(image)
            hostedImage = image
        }
        let traits = GlyphTraits(category: category, appearance: appearance.effectiveIOSAppearance,
            controlSize: appearance.iosControlSize, profile: appearance.profile)
        if traits != glyphTraits {
            glyphTraits = traits
            image.image = glyph.image
            image.traitOverrides.preferredContentSizeCategory = category
            if glyph.usesNativeSize {
                let (size, configuration) = NativelyMeasurementHost.fitComposedSymbol(
                    glyph.image, input: appearance, category: category)
                glyphSize = CGSize(width: size.width * glyph.scale, height: size.height * glyph.scale)
                image.preferredSymbolConfiguration = configuration
            } else {
                glyphSize = glyph.image.size
                image.preferredSymbolConfiguration = nil
            }
        }

        image.tintColor = glyph.usesNativeTint
            ? tint
            : textColor
        image.frame = CGRect(x: bounds.midX - glyphSize.width / 2, y: bounds.midY - glyphSize.height / 2,
            width: glyphSize.width, height: glyphSize.height)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        guard hostedGlyph != nil else { return }
        var ancestor = superview
        while let view = ancestor {
            if let slot = view as? NativelySubtreeSlot {
                if let button = slot.button as? NativelyConfiguredButton { refreshHostedGlyph(button) }
                return
            }
            ancestor = view.superview
        }
    }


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
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if let nodeId { host?.applyDecorationLayers(view: self, nodeId: nodeId) }
    }

    public override func tintColorDidChange() {
        super.tintColorDidChange()
        if let nodeId { host?.applyDecorationLayers(view: self, nodeId: nodeId) }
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
    public var selectAllOnFocus = false
    public var usesNumberKeyboard = false
    public var numberSigned = false
    public var numberDecimal = false
    public var nativelyPlaceholder: String?
    var nativelyPlaceholderColorValue: NativelyColor?
    public var nativelyPlaceholderColor: UInt32? {
        get { if case .literal(let color)? = nativelyPlaceholderColorValue { return color.argb }; return nil }
        set { nativelyPlaceholderColorValue = newValue.map { .literal(NativelyColorComponents(argb: $0)) } }
    }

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
        if let color = nativelyPlaceholderColorValue {
            attributes[.foregroundColor] = color.uiColor()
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
    var isRouteContentScrollView = false {
        didSet {
            if !isRouteContentScrollView { pendingCaretRangeGrowth = nil }
        }
    }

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
        if let color = nativelyPlaceholderStyle["placeholderColor"]?.uiColor {
            placeholderLabel.textColor = color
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
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if let nodeId { host?.applyDecorationLayers(view: self, nodeId: nodeId) }
    }

    public override func tintColorDidChange() {
        super.tintColorDidChange()
        if let nodeId { host?.applyDecorationLayers(view: self, nodeId: nodeId) }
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
    private var lastCaretViewportSize = CGSize.zero
    private var needsCaretRevealAfterEditing = false
    private var pendingCaretRangeGrowth: (height: CGFloat, selection: NSRange)?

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

    public override var contentSize: CGSize {
        didSet {
            guard let pending = pendingCaretRangeGrowth, contentSize.height > pending.height else { return }
            pendingCaretRangeGrowth = nil
            // UIKit may update its range outside layoutSubviews.
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.needsCaretRevealAfterEditing,
                      self.selectedRange == pending.selection else { return }
                self.revealRouteCaretIfNeeded()
            }
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        refreshPlaceholder()
        let viewportSize = bounds.inset(by: adjustedContentInset).size
        let resized = lastCaretViewportSize != viewportSize
        lastCaretViewportSize = viewportSize
        if let pending = pendingCaretRangeGrowth {
            if !isFirstResponder || isTracking || isDragging || isDecelerating ||
                selectedRange != pending.selection || markedTextRange != nil {
                pendingCaretRangeGrowth = nil
            }
        }
        if !needsCaretRevealAfterEditing && resized {
            revealRouteCaretIfNeeded()
        }
        guard let nodeId = nodeId else { return }
        host?.anchorDecorationToViewport(view: self, nodeId: nodeId)
    }

    // A reveal can follow the insertion caret, but may not interfere with
    // TextKit's range handles, input method composition, or active scrolling.
    var revealableCaretRect: CGRect? {
        guard isFirstResponder, markedTextRange == nil,
              !isTracking, !isDragging, !isDecelerating,
              let range = selectedTextRange, range.isEmpty else { return nil }
        let rect = caretRect(for: range.end)
        guard !rect.isEmpty, !rect.isNull, !rect.isInfinite else { return nil }
        return rect
    }

    private func revealRouteCaretIfNeeded(retryOnRangeGrowth: Bool = false) {
        let inset = adjustedContentInset
        let visible = bounds.inset(by: inset)
        guard isRouteContentScrollView, alwaysBounceVertical,
              visible.height > 0, let caret = revealableCaretRect else { return }
        var offset = contentOffset
        if caret.minY < visible.minY {
            offset.y += caret.minY - visible.minY
        } else if caret.maxY > visible.maxY {
            offset.y += caret.maxY - visible.maxY
        } else { return }

        let maxY = max(-inset.top, contentSize.height - bounds.height + inset.bottom)
        // UITextView can publish the full scroll range in a subsequent layout
        // after TextKit resolves the caret. Retry once on that native growth.
        if retryOnRangeGrowth && offset.y > maxY {
            pendingCaretRangeGrowth = (contentSize.height, selectedRange)
        }
        offset.y = min(maxY, max(-inset.top, offset.y))
        if offset != contentOffset { setContentOffset(offset, animated: false) }
    }

    private func scheduleRouteCaretRevealAfterEdit() {
        guard isRouteContentScrollView, alwaysBounceVertical,
              !needsCaretRevealAfterEditing else { return }
        pendingCaretRangeGrowth = nil
        needsCaretRevealAfterEditing = true
        // The delegate can run before TextKit publishes the new content range.
        // Finish the edit callback and lay out that range before measuring.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.layoutIfNeeded()
            self.layoutOffscreenEditedCaret()
            self.needsCaretRevealAfterEditing = false
            self.revealRouteCaretIfNeeded(retryOnRangeGrowth: true)
        }
    }

    private func layoutOffscreenEditedCaret() {
        guard #available(iOS 16.0, *), isRouteContentScrollView, alwaysBounceVertical,
              let caret = revealableCaretRect,
              let manager = textLayoutManager, let content = manager.textContentManager else { return }
        let visible = bounds.inset(by: adjustedContentInset)
        guard caret.minY < visible.minY || caret.maxY > visible.maxY else { return }

        // TextKit 2 can report an estimated caret and scroll range just after
        // paste. Resolve the text between its native viewport and the caret.
        let documentStart = content.documentRange.location
        guard let location = content.location(documentStart, offsetBy: selectedRange.location) else { return }
        let viewportStart = manager.textViewportLayoutController.viewportRange?.location ?? documentStart
        let beforeViewport = location.compare(viewportStart) == .orderedAscending
        guard let range = NSTextRange(
            location: beforeViewport ? location : viewportStart,
            end: beforeViewport ? viewportStart : location
        ) else { return }
        manager.ensureLayout(for: range)
        setNeedsLayout()
        layoutIfNeeded()
    }

    public func textViewDidChange(_ textView: UITextView) {
        refreshPlaceholder()
        guard !isProgrammaticUpdate, let nodeId = nodeId, let host = host else { return }
        scheduleRouteCaretRevealAfterEdit()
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
import CoreText

/// Read-only text views (SelectableText, trailing-text bodies). Natively lays
/// the frame out to the measured text and scrolling is disabled, so the bounds
/// origin is never a scroll position that the user or UIKit owns; it must stay
/// at zero. UIKit can otherwise leave a nonzero offset on a non-scrolling text
/// view of a covered route that was laid out across an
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

/// The native glyph owner of an ordinary Text (ADR-0050): a top-aligned
/// UILabel, the view UIKit itself uses for static list and cell text.
final class NativelyParagraphLabel: NativelyLabel {}

/// A passive paragraph's allocation is independent of its native glyph area.
/// Only this root participates in layout and accessibility. UIKit's label text
/// engine owns all shaping, line breaking and truncation; no text is shortened
/// or replayed.
final class NativelyParagraph: UIView {
    var paintEnvironmentChanged: (() -> Void)?

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        paintEnvironmentChanged?()
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        paintEnvironmentChanged?()
    }

    let label = NativelyParagraphLabel()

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
        Self.prepare(label)
        addSubview(label)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    static func prepare(_ label: UILabel) {
        label.isUserInteractionEnabled = false
        label.isAccessibilityElement = false
        label.accessibilityElementsHidden = true
        label.backgroundColor = .clear
        label.numberOfLines = 0
    }

    func contentDidChange() {
        accessibilityLabel = explicitAccessibilityLabel ?? label.attributedText?.string ?? label.text
        configuredWidth = nil
        setNeedsLayout()
    }

    /// The width the label was last configured for. Configuration depends only
    /// on content, line options and width; every content or option change
    /// arrives through `contentDidChange`. Ancestor layout passes that keep the
    /// width (scrolling, sibling changes) reuse the configured label.
    private var configuredWidth: CGFloat?

    /// A never-configured label: the reference for UIKit's fresh defaults.
    private static let freshLabel: UILabel = {
        let label = NativelyParagraphLabel()
        prepare(label)
        return label
    }()

    /// Returns a recycled paragraph to the state of a newly created one, so no
    /// text, style, line cap or overflow of its previous node can leak into the
    /// node that reuses it. Generic view state is reset by the host.
    ///
    /// With [deferringLabel], the label keeps its contents until
    /// [settleLabelReset], called once the batch that reuses this paragraph has
    /// applied its properties: only the label parts the new node did not set
    /// are then returned to their fresh values. Every UILabel setter rebuilds
    /// its text content, so resetting a part the same batch overwrites is
    /// wasted work (iOS scroll parity, 2026-11-16 profile).
    func prepareForReuse(deferringLabel: Bool = false) {
        softWrap = true
        overflow = 0
        maxLines = 0
        direction = 1
        explicitAccessibilityLabel = nil
        fadeFont = UIFont.systemFont(ofSize: 14)
        usesAttributedContent = false
        metrics = .zero
        configuredWidth = nil

        if deferringLabel {
            owedLabelReset = LabelPart.all
        } else {
            owedLabelReset = nil
            resetLabel(LabelPart.all)
        }

        isAccessibilityElement = true
        accessibilityTraits = .staticText
        accessibilityLabel = nil
    }

    /// The label's independently reset parts.
    enum LabelPart: CaseIterable {
        case text, font, color, alignment, direction
        /// Line cap, line breaking, fade mask and frame. A paragraph whose
        /// text is set is reconfigured for them at its next layout
        /// (`configuredWidth` is nil after reuse), so text satisfies them.
        case lineLayout

        static let all = Set(allCases)
    }

    /// Label parts still owed their fresh values after a deferred reuse.
    private var owedLabelReset: Set<LabelPart>?

    /// The reusing node set [part]; its value replaces the old one.
    func labelReceived(_ part: LabelPart) {
        owedLabelReset?.remove(part)
        if part == .text { owedLabelReset?.remove(.lineLayout) }
    }

    /// Returns every label part the reusing batch did not set to its fresh
    /// value. A no-op unless the paragraph was reused with a deferred reset.
    func settleLabelReset() {
        guard let owed = owedLabelReset else { return }
        owedLabelReset = nil
        guard !owed.isEmpty else { return }
        resetLabel(owed)
        contentDidChange()
    }

    private func resetLabel(_ parts: Set<LabelPart>) {
        if parts.contains(.text) {
            label.attributedText = nil
            label.text = nil
        }
        if parts.contains(.font) { label.font = Self.freshLabel.font }
        if parts.contains(.color) { label.textColor = Self.freshLabel.textColor }
        if parts.contains(.alignment) { label.textAlignment = Self.freshLabel.textAlignment }
        if parts.contains(.direction) { label.semanticContentAttribute = .unspecified }
        if parts.contains(.lineLayout) {
            label.numberOfLines = 0
            label.lineBreakMode = Self.freshLabel.lineBreakMode
            label.layer.mask = nil
            label.frame = .zero
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Wrapped, clipped text paints inside its allocation, which Dart sized
        // from this same configuration's measurement: the label fills it and
        // the paragraph clips, so mounting does not lay the text out again.
        let fillsAllocation = softWrap && overflow == 0 && bounds.width != CGFloat.greatestFiniteMagnitude
        if configuredWidth != bounds.width {
            metrics = Self.configure(label, width: bounds.width, softWrap: softWrap,
                                     overflow: overflow, maxLines: maxLines, direction: direction,
                                     measuring: !fillsAllocation)
            configuredWidth = bounds.width
        }
        if fillsAllocation {
            label.frame = CGRect(origin: .zero, size: bounds.size)
        } else {
            let paintWidth = metrics.paintWidth
            label.frame = CGRect(x: direction == 0 ? bounds.width - paintWidth : 0, y: 0,
                                 width: paintWidth, height: metrics.height)
        }
        clipsToBounds = overflow != 3
        updateFade()
    }

    private func updateFade() {
        label.layer.mask = nil
        guard overflow == 1, bounds.width > 0, bounds.height > 0 else { return }
        let horizontal = metrics.paintWidth > bounds.width
        let vertical = metrics.unlimitedHeight > bounds.height || metrics.hiddenLines
        guard horizontal || vertical else { return }

        let token = NSAttributedString(string: "\u{2026}", attributes: [.font: fadeFont]).size()
        let extent = min(horizontal ? bounds.width : bounds.height,
                         horizontal ? token.width : token.height / 2)
        guard extent > 0 else { return }
        let allocation = CGRect(x: -label.frame.minX, y: 0, width: bounds.width, height: bounds.height)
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
        label.layer.mask = fade
    }

    /// The shared native configuration used for detached measurement and
    /// mounted paint, so both describe the same label layout.
    ///
    /// - The paragraph style carries alignment, the Dart base direction and the
    ///   line-break mode (word wrapping; tail truncation for ellipsis).
    /// - noWrap lays out at the widest explicit line, so only explicit newlines
    ///   break; the allocation clips.
    /// - An ellipsis without a cap stops at the first explicit line that
    ///   overflows the allocation (pinned-baseline rule).
    /// - Empty text and a trailing newline occupy one blank final line.
    static func configure(_ label: UILabel, width: CGFloat, softWrap: Bool,
                          overflow: Int, maxLines: Int, direction: Int32,
                          measuring: Bool = true) -> NativelyParagraphMetrics {
        let source = NSMutableAttributedString(
            attributedString: label.attributedText ?? NSAttributedString(string: label.text ?? ""))
        let whole = NSRange(location: 0, length: source.length)
        let truncates = overflow == 2
        let style = NSMutableParagraphStyle()
        style.alignment = label.textAlignment
        style.baseWritingDirection = direction == 0 ? .rightToLeft : .leftToRight
        style.lineBreakMode = .byWordWrapping
        if source.length > 0 {
            source.addAttribute(.paragraphStyle, value: style, range: whole)
        }

        // Explicit-line natural widths only when a mode depends on them.
        let needsNatural = !softWrap || truncates || width == CGFloat.greatestFiniteMagnitude
        let explicitWidths = needsNatural ? explicitLineWidths(source) : []
        let naturalWidth = explicitWidths.max() ?? 0
        let constrainedWidth = width == CGFloat.greatestFiniteMagnitude ? ceil(naturalWidth) : width
        let layoutWidth = softWrap || truncates ? constrainedWidth : max(constrainedWidth, ceil(naturalWidth))
        var cap = maxLines
        if truncates && cap == 0, let first = explicitWidths.firstIndex(where: { $0 > constrainedWidth }) {
            cap = first + 1
        }

        if truncates, source.length > 0 {
            let truncating = style.mutableCopy() as! NSMutableParagraphStyle
            truncating.lineBreakMode = .byTruncatingTail
            source.addAttribute(.paragraphStyle, value: truncating, range: whole)
        }
        // A one-line UILabel is a single-line layout that never wraps. A
        // wrapped Text capped at one line shows its first wrapped line, so it
        // lays out unlimited and the paragraph clips to that line.
        let firstWrappedLineOnly = cap == 1 && softWrap && !truncates
        label.numberOfLines = firstWrappedLineOnly ? 0 : cap
        label.clipsToBounds = firstWrappedLineOnly
        label.attributedText = source
        // The label's own mode governs its last line and overrides the
        // paragraph style there (UILabel defaults to tail truncation). Clip
        // keeps the capped last line word-wrapped, as the paragraph does.
        label.lineBreakMode = truncates ? .byTruncatingTail : .byWordWrapping
        guard measuring else {
            return NativelyParagraphMetrics(width: width, height: 0, baseline: 0, naturalWidth: 0,
                paintWidth: width, unlimitedHeight: 0, hiddenLines: false)
        }

        let bounds = CGRect(x: 0, y: 0, width: layoutWidth, height: CGFloat.greatestFiniteMagnitude)
        let fitted: CGRect
        if source.length == 0 {
            fitted = .zero
        } else if firstWrappedLineOnly {
            fitted = firstLineRect(source, width: layoutWidth)
        } else {
            fitted = label.textRect(forBounds: bounds, limitedToNumberOfLines: cap)
        }
        var height = fitted.height
        var unlimitedHeight = height
        var hiddenLines = false
        if overflow == 1 && cap > 0 {
            unlimitedHeight = label.textRect(forBounds: bounds, limitedToNumberOfLines: 0).height
            hiddenLines = unlimitedHeight > height + 0.5
        }

        // Empty text still occupies one blank line (a trailing newline's blank
        // line is already part of the label's layout).
        let finalFont = label.font ?? UIFont.systemFont(ofSize: 17)
        if source.length == 0 {
            height = finalFont.lineHeight
            unlimitedHeight = height
        }

        return NativelyParagraphMetrics(
            width: min(constrainedWidth, ceil(fitted.width)), height: ceil(height),
            baseline: source.length == 0 ? finalFont.ascender : firstBaseline(source, width: layoutWidth),
            naturalWidth: naturalWidth, paintWidth: layoutWidth,
            unlimitedHeight: ceil(unlimitedHeight), hiddenLines: hiddenLines)
    }

    /// The extent of the first wrapped line at `width`: the label's text
    /// engine (CoreText) chooses the break; the line is measured as the label
    /// would draw it on its own.
    private static func firstLineRect(_ text: NSAttributedString, width: CGFloat) -> CGRect {
        let typesetter = CTTypesetterCreateWithAttributedString(text as CFAttributedString)
        let count = max(1, CTTypesetterSuggestLineBreak(typesetter, 0, Double(width)))
        var range = NSRange(location: 0, length: count)
        // The break's trailing whitespace and newline are not drawn.
        let string = text.string as NSString
        while range.length > 1,
              let scalar = Unicode.Scalar(string.character(at: range.length - 1)),
              CharacterSet.whitespacesAndNewlines.contains(scalar) {
            range.length -= 1
        }
        let line = text.attributedSubstring(from: range)
        let rect = line.boundingRect(
            with: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin], context: nil)
        return CGRect(x: 0, y: 0, width: rect.width, height: rect.height)
    }

    /// Widths of the explicit (newline-separated) lines, unwrapped.
    private static func explicitLineWidths(_ text: NSAttributedString) -> [CGFloat] {
        var widths: [CGFloat] = []
        let string = text.string as NSString
        string.enumerateSubstrings(in: NSRange(location: 0, length: string.length),
                                   options: [.byParagraphs, .substringNotRequired]) { _, range, _, _ in
            guard range.length > 0 else { widths.append(0); return }
            let line = text.attributedSubstring(from: range)
            widths.append(line.boundingRect(
                with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin], context: nil).width)
        }
        return widths
    }

    /// The first line's baseline below the top of the label's text: its tallest
    /// ascent. A single-font paragraph reads it from the font; mixed fonts ask
    /// CoreText which runs share the first line.
    private static func firstBaseline(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
        var fonts: [UIFont] = []
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            if let font = value as? UIFont, !fonts.contains(font) { fonts.append(font) }
        }
        if fonts.count <= 1 { return (fonts.first ?? UIFont.systemFont(ofSize: 17)).ascender }

        let typesetter = CTTypesetterCreateWithAttributedString(text as CFAttributedString)
        let count = CTTypesetterSuggestLineBreak(typesetter, 0, Double(width))
        let line = CTTypesetterCreateLine(typesetter, CFRange(location: 0, length: max(1, count)))
        var ascent: CGFloat = 0
        _ = CTLineGetTypographicBounds(line, &ascent, nil, nil)
        return ascent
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

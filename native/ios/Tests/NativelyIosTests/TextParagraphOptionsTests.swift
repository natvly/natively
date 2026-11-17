#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

@MainActor
final class TextParagraphOptionsTests: XCTestCase {
    func testPublicNativeZeroFontBehavior() {
        let font = UIFont.systemFont(ofSize: 0)
        let attributed = NSAttributedString(string: "Garden", attributes: [.font: font])
        let view = UITextView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.attributedText = attributed
        view.layoutManager.ensureLayout(for: view.textContainer)
        print("ZERO_FONT requested=0 actual=\(font.pointSize) line=\(font.lineHeight) used=\(view.layoutManager.usedRect(for: view.textContainer))")
        XCTAssertTrue(font.pointSize.isFinite)
    }

    func testOptionsMatchIndependentNativeFragments() {
        var comparisons = 0
        for content in ["Small BIG", "Garden שלום 👩🏽‍🌾\nOnline", "", "Garden\n"] {
            for wrap in [true, false] {
                for cap in [0, 1, 2] {
                    for rtl in [false, true] {
                        let paragraph = NSMutableParagraphStyle()
                        paragraph.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
                        paragraph.lineBreakMode = .byWordWrapping
                        let font = UIFont.systemFont(ofSize: 12)
                        let attributed = NSMutableAttributedString(string: content, attributes: [
                            .font: font, .paragraphStyle: paragraph,
                        ])
                        if content == "Small BIG" {
                            attributed.addAttribute(.font, value: UIFont.boldSystemFont(ofSize: 36), range: NSRange(location: 6, length: 3))
                        }

                        let actual = NativelyMeasurementHost.measureReadOnlyParagraph(
                            attributed, font: font, width: 60, direction: rtl ? 0 : 1,
                            softWrap: wrap, maxLines: cap, textOptions: true
                        )
                        let display = UITextView(usingTextLayoutManager: false)
                        display.frame = CGRect(x: 0, y: 0, width: 60, height: 2000)
                        display.isEditable = false
                        display.isSelectable = false
                        display.isScrollEnabled = false
                        display.textContainerInset = .zero
                        display.textContainer.lineFragmentPadding = 0
                        display.font = font
                        display.attributedText = attributed
                        display.textContainer.widthTracksTextView = wrap
                        display.textContainer.size = CGSize(width: wrap ? 60 : CGFloat.greatestFiniteMagnitude,
                                                           height: CGFloat.greatestFiniteMagnitude)
                        display.textContainer.maximumNumberOfLines = cap
                        display.textContainer.lineBreakMode = .byWordWrapping
                        display.layoutManager.ensureLayout(for: display.textContainer)
                        let manager = display.layoutManager
                        var naturalWidth: CGFloat = 0
                        var bottom: CGFloat = 0
                        var baseline: CGFloat?
                        var lineCount = 0
                        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: display.textContainer)) {
                            fragment, used, _, range, _ in
                            // The drawn line: trailing whitespace at a wrap is
                            // not painted (ADR-0050 label metrics).
                            var chars = manager.characterRange(forGlyphRange: range, actualGlyphRange: nil)
                            let string = display.textStorage.string as NSString
                            while chars.length > 0,
                                  let scalar = Unicode.Scalar(string.character(at: chars.location + chars.length - 1)),
                                  CharacterSet.whitespacesAndNewlines.contains(scalar) {
                                chars.length -= 1
                            }
                            let drawn = chars.length == 0 ? 0
                                : display.textStorage.attributedSubstring(from: chars).size().width
                            naturalWidth = max(naturalWidth, min(used.width, drawn))
                            bottom = used.maxY
                            baseline = baseline ?? fragment.minY + manager.location(forGlyphAt: range.location).y
                            lineCount += 1
                        }
                        // TextKit exposes an extra blank fragment even beyond a
                        // cap; it is not part of the allocated visible lines.
                        if manager.extraLineFragmentTextContainer != nil && (cap == 0 || lineCount < cap) {
                            bottom = manager.extraLineFragmentUsedRect.maxY
                            baseline = baseline ?? manager.extraLineFragmentUsedRect.minY + font.ascender
                        }
                        XCTAssertEqual(actual.values[0], min(60, ceil(naturalWidth)), accuracy: 0.01, "\(content) wrap=\(wrap) cap=\(cap)")
                        XCTAssertEqual(actual.values[1], ceil(bottom), accuracy: 0.01, "\(content) wrap=\(wrap) cap=\(cap)")
                        XCTAssertEqual(actual.values[2], baseline ?? 0, accuracy: 0.01)
                        comparisons += 1
                    }
                }
            }
        }
        XCTAssertEqual(comparisons, 48)
    }

    func testOptionsZeroFontAndUnboundedWidth() {
        let font = NativelyTextStyleResolver.resolveFont(fontFamily: nil, fontSize: 0,
            fontWeight: 400, fontStyle: 0, allowZeroSize: true)
        let value = NativelyMeasurementHost.measureReadOnlyParagraph(
            NSAttributedString(string: "Garden", attributes: [.font: font]), font: font,
            width: CGFloat.greatestFiniteMagnitude, direction: 1, textOptions: true
        )
        XCTAssertEqual(value.values[0], 0)
        XCTAssertEqual(value.values[1], 0)
        XCTAssertEqual(value.values[2], 0)
        XCTAssertEqual(NativelyTextStyleResolver.resolveFont(fontFamily: nil, fontSize: 0,
            fontWeight: 400, fontStyle: 0).pointSize, 14)
    }

}
#endif

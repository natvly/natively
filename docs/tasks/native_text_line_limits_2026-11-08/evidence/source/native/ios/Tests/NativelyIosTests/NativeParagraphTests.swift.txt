#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

@MainActor
final class NativeParagraphTests: XCTestCase {
    func testWrappedRTLAlignedParagraphKeepsEveryLineInsideItsAllocation() {
        let root = NativelyParagraph(frame: CGRect(x: 0, y: 0, width: 165, height: 180))
        root.textView.font = .systemFont(ofSize: 22.4)
        root.textView.text = "Saturday works for me.\nShall we meet by the gate?"
        root.textView.textAlignment = .right
        root.direction = 0
        root.contentDidChange()
        root.layoutIfNeeded()

        let manager = root.textView.layoutManager
        var lines = 0
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: root.textView.textContainer)) { _, used, _, _, _ in
            lines += 1
            XCTAssertGreaterThanOrEqual(used.minX, -0.01)
            XCTAssertLessThanOrEqual(used.maxX, 165.01)
        }

        XCTAssertGreaterThan(lines, 2)
        XCTAssertEqual(root.textView.frame.minX, 0)
        XCTAssertEqual(root.textView.bounds.origin, .zero)
        XCTAssertEqual(root.textView.textContainer.size.width, 165)
    }

    func testExplicitParagraphEllipsisCapsAndFullAccessibleContent() {
        let cases: [(String, Int, Int)] = [
            ("One\nTwo", 0, 2), ("One\nTwo", 1, 1), ("One\nTwo", 2, 2),
            ("One\nA second paragraph wider than allocation\nThree", 0, 2),
            ("A first paragraph wider than allocation\nTwo", 0, 1),
        ]
        for (content, cap, expectedLines) in cases {
            let root = NativelyParagraph(frame: CGRect(x: 0, y: 0, width: 90, height: 100))
            root.textView.font = .systemFont(ofSize: 16)
            root.textView.text = content
            root.overflow = 2
            root.maxLines = cap
            root.contentDidChange()
            root.layoutIfNeeded()
            var lines = 0
            let manager = root.textView.layoutManager
            manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: root.textView.textContainer)) { _, _, _, _, _ in lines += 1 }
            XCTAssertEqual(lines, expectedLines, "\(content) cap=\(cap)")
            XCTAssertEqual(root.accessibilityLabel, content)
            XCTAssertFalse(root.textView.isAccessibilityElement)
            XCTAssertFalse(root.textView.isUserInteractionEnabled)
            XCTAssertEqual(root.bounds.size, CGSize(width: 90, height: 100))
        }
    }

    func testRetainedPaintChildModesDirectionAndBoundedAllocation() {
        let root = NativelyParagraph(frame: CGRect(x: 20, y: 20, width: 100, height: 18))
        let child = root.textView
        child.font = .systemFont(ofSize: 16)
        child.text = "Garden plans with friends\nSecond line"
        root.softWrap = false
        root.contentDidChange()
        for mode in [0, 1, 2, 3, 0] {
            for direction: Int32 in [1, 0] {
                root.overflow = mode
                root.direction = direction
                root.setNeedsLayout()
                root.layoutIfNeeded()
                XCTAssertTrue(root.textView === child)
                XCTAssertEqual(root.clipsToBounds, mode != 3)
                XCTAssertEqual(child.layer.mask != nil, mode == 1)
                XCTAssertFalse(root.point(inside: CGPoint(x: 101, y: 5), with: nil))
                XCTAssertEqual(root.accessibilityLabel, child.text)
                if mode != 2 {
                    XCTAssertGreaterThan(child.frame.width, root.bounds.width)
                    XCTAssertEqual(child.frame.minX, direction == 0 ? root.bounds.width - child.frame.width : 0)
                }
                let measured = NativelyMeasurementHost.measureReadOnlyParagraph(
                    child.attributedText, font: child.font!, width: 100, direction: direction,
                    softWrap: false, textOptions: true, overflow: mode)
                print("PARAGRAPH_COMPARE mode=\(mode) dir=\(direction) font=\(child.font!.pointSize) source=\(child.attributedText.string) root=\(root.metrics) measured=\(measured.values) container=\(child.textContainer.size) childframe=\(child.frame)")
                XCTAssertEqual(measured.values[0], root.metrics.width)
                XCTAssertEqual(measured.values[1], root.metrics.height)
                XCTAssertEqual(measured.values[2], root.metrics.baseline)
            }
        }
    }

    func testRichPaintAttributesSurviveLayoutAndFadeUsesRootStyle() {
        let root = NativelyParagraph(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
        let source = NSMutableAttributedString(string: "One\nGarden with friends", attributes: [.font: UIFont.systemFont(ofSize: 16), .foregroundColor: UIColor.green])
        source.addAttributes([.font: UIFont.boldSystemFont(ofSize: 22), .foregroundColor: UIColor.red], range: NSRange(location: 4, length: 19))
        root.textView.attributedText = source
        root.fadeFont = .systemFont(ofSize: 24)
        root.softWrap = false
        root.overflow = 1
        root.contentDidChange()
        root.layoutIfNeeded()
        XCTAssertEqual(root.textView.attributedText.attribute(.foregroundColor, at: 5, effectiveRange: nil) as? UIColor, .red)
        XCTAssertEqual((root.textView.attributedText.attribute(.font, at: 5, effectiveRange: nil) as? UIFont)?.pointSize, 22)
        let mask = root.textView.layer.mask as? CAGradientLayer
        let token = NSAttributedString(string: "\u{2026}", attributes: [.font: UIFont.systemFont(ofSize: 24)]).size()
        XCTAssertEqual(mask?.locations?[1].doubleValue ?? 0, Double(1 - token.width / 100), accuracy: 0.001)
    }

    func testRichNativeMetricsMatchIndependentFiniteContainer() {
        for rtl in [false, true] {
            for cap in [1, 2] {
                let font = UIFont.systemFont(ofSize: 16)
                let source = NSMutableAttributedString(string: "Garden שלום 👩🏽‍🌾\nSecond paragraph", attributes: [.font: font])
                source.addAttribute(.font, value: UIFont.boldSystemFont(ofSize: 24), range: NSRange(location: 0, length: 6))
                let style = NSMutableParagraphStyle()
                style.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
                source.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: source.length))
                let actual = NativelyMeasurementHost.measureReadOnlyParagraph(source, font: font, width: 120,
                    direction: rtl ? 0 : 1, maxLines: cap, textOptions: true, overflow: 2)

                let independent = UITextView(frame: CGRect(x: 0, y: 0, width: 120, height: 400))
                independent.textContainerInset = .zero
                independent.textContainer.lineFragmentPadding = 0
                independent.font = font
                independent.attributedText = source
                independent.textContainer.maximumNumberOfLines = cap
                independent.textContainer.lineBreakMode = .byTruncatingTail
                independent.layoutManager.ensureLayout(for: independent.textContainer)
                let used = independent.layoutManager.usedRect(for: independent.textContainer)
                XCTAssertEqual(actual.values[0], min(120, ceil(used.width)), accuracy: 0.01)
                XCTAssertEqual(actual.values[1], ceil(used.maxY), accuracy: 0.01)
            }
        }
    }
}
#endif

#if canImport(UIKit)
import CoreText
import UIKit
import XCTest

/// Disposable comparisons for the separately approved overflow assessment.
@MainActor
final class TextOverflowComparisons: XCTestCase {
    func testPublicNativeTruncationPreservesAttributedTextAndGlyphClusters() throws {
        var comparisons = 0
        for content in ["Garden plans with friends\nSecond explicit line", "שלום مرحبا 👩🏽‍🌾 garden"] {
            for rich in [false, true] {
                let font = UIFont.systemFont(ofSize: 16)
                let source = NSMutableAttributedString(string: content, attributes: [.font: font])
                if rich {
                    source.addAttribute(.foregroundColor, value: UIColor.systemBlue,
                                        range: NSRange(location: 0, length: source.length))
                    source.addAttribute(.font, value: UIFont.boldSystemFont(ofSize: 24),
                                        range: NSRange(location: 0, length: 2))
                }
                let line = CTLineCreateWithAttributedString(source)
                let token = CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: [.font: font]))
                for width: Double in [40, 100] {
                    let truncated = try XCTUnwrap(CTLineCreateTruncatedLine(line, width, .end, token))
                    XCTAssertLessThanOrEqual(CTLineGetTypographicBounds(truncated, nil, nil, nil), width + 0.01)
                    XCTAssertEqual(source.string, content)
                    let runs = CTLineGetGlyphRuns(truncated) as! [CTRun]
                    XCTAssertTrue(runs.contains { (CTRunGetAttributes($0) as NSDictionary)[kCTFontAttributeName] != nil })
                    print("CORETEXT_TRUNCATION rich=\(rich) width=\(width) range=\(CTLineGetStringRange(truncated)) runs=\(runs.count)")
                    comparisons += 1
                }
            }
        }
        XCTAssertEqual(comparisons, 8)
        // A line-level primitive works; it does not establish paragraph cap,
        // explicit-newline policy, baseline allocation or retained integration.
    }

    func testNativeTailTruncationAtExplicitParagraphBoundaries() {
        for content in ["One\nTwo", "One\nSecond paragraph with many words\nThree", "First paragraph with many words\nTwo"] {
            for cap in [0, 1, 2] {
                let view = UITextView(frame: CGRect(x: 0, y: 0, width: 100, height: 300))
                view.textContainerInset = .zero
                view.textContainer.lineFragmentPadding = 0
                view.font = .systemFont(ofSize: 16)
                view.text = content
                view.textContainer.maximumNumberOfLines = cap
                view.textContainer.lineBreakMode = .byTruncatingTail
                let manager = view.layoutManager
                manager.ensureLayout(for: view.textContainer)
                var lines: [String] = []
                manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: view.textContainer)) { _, used, _, range, _ in
                    let truncation = manager.truncatedGlyphRange(inLineFragmentForGlyphAt: range.location)
                    lines.append("range=\(range),width=\(used.width),truncated=\(truncation)")
                }
                print("TEXTKIT_ELLIPSIS content=\(content.replacingOccurrences(of: "\n", with: "|")) cap=\(cap) lines=\(lines)")
                XCTAssertEqual(view.text, content)
                if cap > 0 { XCTAssertLessThanOrEqual(lines.count, cap) }
            }
        }
    }

    func testNativeOverflowAllocationAndMaskGeometry() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 150))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer { window.isHidden = true }

        let root = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 150))
        root.backgroundColor = .white
        controller.view.addSubview(root)
        let allocation = UIView(frame: CGRect(x: 10, y: 10, width: 100, height: 18))
        allocation.clipsToBounds = false
        allocation.accessibilityLabel = "Garden plans with friends\nSecond explicit line"
        allocation.isAccessibilityElement = true
        root.addSubview(allocation)

        let native = UITextView(frame: CGRect(x: 0, y: 0, width: 280, height: 60))
        native.isEditable = false
        native.isSelectable = false
        native.isScrollEnabled = false
        native.isUserInteractionEnabled = false
        native.textContainerInset = .zero
        native.textContainer.lineFragmentPadding = 0
        native.font = .systemFont(ofSize: 16)
        native.text = allocation.accessibilityLabel
        native.backgroundColor = .clear
        native.isAccessibilityElement = false
        allocation.addSubview(native)
        root.layoutIfNeeded()
        XCTAssertEqual(allocation.bounds.size, CGSize(width: 100, height: 18))
        XCTAssertFalse(allocation.point(inside: CGPoint(x: 140, y: 8), with: nil))
        XCTAssertTrue(root.hitTest(CGPoint(x: 150, y: 18), with: nil) === root)
        XCTAssertEqual(allocation.accessibilityLabel, native.text)
        let mask = CAGradientLayer()
        mask.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
        mask.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
        let tokenWidth = ("…" as NSString).size(withAttributes: [.font: native.font!]).width
        mask.locations = [0, NSNumber(value: Double(1 - tokenWidth / 100)), 1]
        mask.startPoint = CGPoint(x: 0, y: 0.5)
        mask.endPoint = CGPoint(x: 1, y: 0.5)
        native.layer.mask = mask
        XCTAssertEqual(allocation.bounds.size, CGSize(width: 100, height: 18))
        XCTAssertTrue(native.layer.mask === mask)
        XCTAssertEqual(mask.frame, CGRect(x: 0, y: 0, width: 100, height: 60))
        XCTAssertEqual(mask.locations?.last, 1)
        // Offscreen UIKit snapshotting returned blank images in the first two
        // candidates. This test establishes allocation/hit/AX/mask geometry;
        // glyph paint is evidenced separately by the on-screen native probe.

    }
}
#endif

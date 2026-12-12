#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

@MainActor
final class TrailingParagraphTests: XCTestCase {
    func testMeasurementMatchesAllocatedNativeDisplayIncludingBlankFinalLine() {
        var comparisons = 0
        for text in ["Yes", "A longer first line\nYes", "مرحبا بكم", "Hello مرحبا 123", "Garden 🌱", "Yes\n", ""] {
            for width in [CGFloat(120), 241.25] {
                for scale in [CGFloat(1), 1.6] {
                    for rtl in [false, true] {
                        for alignment in [NSTextAlignment.natural, .left, .right, .center] {
                            let font = UIFont.systemFont(ofSize: 16 * scale)
                            let paragraph = NSMutableParagraphStyle()
                            paragraph.lineBreakMode = .byWordWrapping
                            paragraph.alignment = alignment
                            paragraph.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
                            let attributed = NSAttributedString(string: text, attributes: [
                                .font: font, .paragraphStyle: paragraph,
                            ])
                            let measured = NativelyMeasurementHost.measureReadOnlyParagraph(
                                attributed, font: font, width: width, direction: rtl ? 0 : 1)

                            // Independent native display allocation, not a second
                            // invocation of the production measurement helper.
                            let display = UITextView(frame: CGRect(x: 0, y: 0, width: width, height: 2000))
                            display.isEditable = false
                            display.isSelectable = false
                            display.isScrollEnabled = false
                            display.textContainerInset = .zero
                            display.textContainer.lineFragmentPadding = 0
                            display.font = font
                            display.attributedText = attributed
                            display.layoutIfNeeded()
                            let manager = display.layoutManager
                            manager.ensureLayout(for: display.textContainer)
                            var expected = CGRect.zero
                            var expectedBaseline: CGFloat = 0
                            manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: display.textContainer)) {
                                fragment, used, _, range, _ in
                                expected = used
                                expectedBaseline = fragment.minY + manager.location(forGlyphAt: range.location).y
                            }
                            if text.isEmpty || text.hasSuffix("\n") {
                                expected = manager.extraLineFragmentUsedRect
                                expectedBaseline = expected.minY + font.ascender
                                XCTAssertEqual(expected.width, 0, accuracy: 0.01)
                            }
                            XCTAssertEqual(measured.values[3], expected.minX, accuracy: 0.01)
                            XCTAssertEqual(measured.values[4], expected.maxX, accuracy: 0.01)
                            XCTAssertEqual(measured.values[5], expected.minY, accuracy: 0.01)
                            XCTAssertEqual(measured.values[6], expected.maxY, accuracy: 0.01)
                            XCTAssertEqual(measured.values[7], expectedBaseline, accuracy: 0.01)
                            XCTAssertLessThanOrEqual(expected.maxY, measured.values[1])
                            comparisons += 1
                        }
                    }
                }
            }
        }
        XCTAssertEqual(comparisons, 224)
    }

    func testParagraphWireRejectsMalformedRecordWithoutAffectingLegacyText() {
        func u16(_ value: UInt16, _ bytes: inout Data) {
            var value = value.littleEndian
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        func u32(_ value: UInt32, _ bytes: inout Data) {
            var value = value.littleEndian
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        func f64(_ value: Double, _ bytes: inout Data) {
            var value = value.bitPattern.littleEndian
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        func envelope(_ payload: Data, version: UInt32) -> Data {
            var result = Data()
            for value in [UInt32(0x4D54414E), version, 1, UInt32(payload.count)] { u32(value, &result) }
            result.append(payload)
            return result
        }
        func run(_ bytes: Data) -> (Int32, Data) {
            var output = Data(count: 256)
            var length: UInt64 = 0
            let result = bytes.withUnsafeBytes { input in
                output.withUnsafeMutableBytes { response in
                    NativelyMeasurementHost.measureBatch(requestBytes: input.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        requestLen: UInt64(bytes.count), responseBytes: response.baseAddress!.assumingMemoryBound(to: UInt8.self),
                        responseCapacity: 256, outResponseLen: &length)
                }
            }
            return (result, output.prefix(Int(length)))
        }
        var canonical = Data()
        u16(3, &canonical)
        canonical.append(contentsOf: "Yes".utf8)
        f64(16, &canonical)
        u16(0, &canonical)
        canonical.append(0)
        u16(0, &canonical)
        f64(120, &canonical)
        f64(-1, &canonical)
        u32(UInt32.max, &canonical)
        f64(1, &canonical)
        u16(0, &canonical)
        XCTAssertEqual(run(envelope(canonical, version: 2)).0, 0)

        var paragraph = Data()
        u32(UInt32(canonical.count + 20), &paragraph)
        u16(5, &paragraph)
        u16(0, &paragraph)
        u32(UInt32(canonical.count), &paragraph)
        paragraph.append(canonical)
        u32(0, &paragraph)
        u32(1, &paragraph)
        let valid = run(envelope(paragraph, version: 24))
        XCTAssertEqual(valid.0, 0)
        XCTAssertEqual(valid.1.count, 100)
        XCTAssertEqual(natively_ios_paragraph_metrics_version(), 1)

        paragraph[6] = 1
        XCTAssertEqual(run(envelope(paragraph, version: 24)).0, -12)
        paragraph[6] = 0
        paragraph.append(0)
        XCTAssertEqual(run(envelope(paragraph, version: 24)).0, -2)
    }
}
#endif

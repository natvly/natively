import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class AppBarSubtitleTests: XCTestCase {
    func testPartialSubtitleAndClearingUseIndependentCompactAndExpandedDefaults() throws {
        guard #available(iOS 26, *) else { throw XCTSkip("Managed subtitles require iOS 26") }
        let item = UINavigationItem(title: "Title")
        let appearance = UINavigationBarAppearance()
        let properties: [String: NativelyValue] = [
            "appBarSubtitle.text": .stringValue("Subtitle"),
            "appBarSubtitle.fontWeight": .intValue(700),
            "appBarSubtitle.textDirection": .intValue(0),
        ]
        NativelyIosHost.applyAppBarSubtitle(item, properties: properties)
        for (actual, defaults) in [(item.__attributedSubtitle, appearance.subtitleTextAttributes),
            (item.__largeAttributedSubtitle, appearance.largeSubtitleTextAttributes)] {
            let value = try XCTUnwrap(actual)
            XCTAssertEqual(value.string, "Subtitle")
            let font = try XCTUnwrap(value.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)
            let native = try XCTUnwrap(defaults[.font] as? UIFont)
            XCTAssertEqual(font.pointSize, native.pointSize)
            XCTAssertEqual(font.familyName, native.familyName)
            let expectedWeight = UIFont.systemFont(ofSize: native.pointSize, weight: .bold)
            let expectedTraits = expectedWeight.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
            let actualTraits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
            XCTAssertEqual((actualTraits?[.weight] as? NSNumber)?.doubleValue ?? 0,
                           (expectedTraits?[.weight] as? NSNumber)?.doubleValue ?? 0, accuracy: 0.001)
            XCTAssertNil(value.attribute(.foregroundColor, at: 0, effectiveRange: nil))
            let paragraph = try XCTUnwrap(value.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)
            XCTAssertEqual(paragraph.baseWritingDirection, .rightToLeft)
        }
        NativelyIosHost.applyAppBarSubtitle(item, properties: ["appBarSubtitle.text": .stringValue("New")])
        XCTAssertEqual(item.__attributedSubtitle?.attributes(at: 0, effectiveRange: nil).count, 0)
        XCTAssertEqual(item.__largeAttributedSubtitle?.attributes(at: 0, effectiveRange: nil).count, 0)
        NativelyIosHost.applyAppBarSubtitle(item, properties: [:])
        XCTAssertNil(item.__attributedSubtitle)
        XCTAssertNil(item.__largeAttributedSubtitle)
        XCTAssertNil(item.subtitle)
        XCTAssertNil(item.largeSubtitle)
        XCTAssertEqual(item.title, "Title")
    }

    func testLegacyNoOpLeavesNavigationContentAndGeometryUntouched() {
        let item = UINavigationItem(title: "Title")
        let action = UIBarButtonItem(title: "Save", style: .plain, target: nil, action: nil)
        item.rightBarButtonItem = action
        let bar = UINavigationBar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        bar.items = [item]
        let before = bar.frame
        NativelyIosHost.applyAppBarSubtitle(item, properties: [
            "appBarSubtitle.text": .stringValue("Not displayed"),
            "appBarSubtitle.fontSize": .doubleValue(18),
        ], operatingSystemMajor: 25)
        XCTAssertEqual(item.title, "Title")
        XCTAssertNil(item.prompt)
        XCTAssertNil(item.titleView)
        XCTAssertTrue(item.rightBarButtonItem === action)
        XCTAssertEqual(bar.frame, before)
        if #available(iOS 26, *) {
            XCTAssertNil(item.subtitle)
            XCTAssertNil(item.largeSubtitle)
        }
    }
}
#endif

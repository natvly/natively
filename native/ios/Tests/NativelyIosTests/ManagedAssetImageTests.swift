#if canImport(UIKit)
import UIKit
import XCTest
@testable import NativelyIos

final class ManagedAssetImageTests: XCTestCase {
    @MainActor
    func testManagedAssetSharesBackingAcrossRowsAndRevisitsWithoutAliasingKeys() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let info = ["CFBundleIdentifier": "natively.test." + UUID().uuidString]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: root.appendingPathComponent("Info.plist"))
        let bundle = try XCTUnwrap(Bundle(url: root))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        for (key, color) in [("one/photo.png", UIColor.red), ("two/photo.png", UIColor.blue)] {
            let url = root.appendingPathComponent("NativelyAssets/" + key)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let image = UIGraphicsImageRenderer(size: CGSize(width: 129, height: 83), format: format).image { context in
                color.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 129, height: 83))
            }
            try XCTUnwrap(image.pngData()).write(to: url)
        }

        let host = NativelyIosHost()
        let rows = try (1...40).map { id in
            try XCTUnwrap(host.bundledAssetImage(named: "one/photo.png", nodeId: UInt64(id), bundle: bundle))
        }
        let first = try XCTUnwrap(rows.first?.cgImage)
        XCTAssertEqual(first.width, 129)
        XCTAssertEqual(first.height, 83)
        XCTAssertEqual(rows[0].scale, 1)
        for row in rows {
            XCTAssertTrue(row.cgImage === first, "Live rows must reuse the bundled resource, not independently load/decode it")
        }

        host.reset()
        let revisit = try XCTUnwrap(host.bundledAssetImage(named: "/one/photo.png/", nodeId: 99, bundle: bundle))
        XCTAssertTrue(revisit.cgImage === first, "Disposing a row does not invalidate another row's immutable resource")
        let other = try XCTUnwrap(host.bundledAssetImage(named: "two/photo.png", nodeId: 100, bundle: bundle))
        XCTAssertFalse(other.cgImage === first, "Full asset keys, not basenames, identify managed resources")
        XCTAssertNotEqual(other.pngData(), rows[0].pngData())
        XCTAssertNil(host.bundledAssetImage(named: "missing.png", nodeId: 101, bundle: bundle))
    }

    @MainActor
    func testManagedAssetPreservesUIKitScaleSelectionAndRejectsInvalidData() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        try PropertyListSerialization.data(
            fromPropertyList: ["CFBundleIdentifier": "natively.test." + UUID().uuidString],
            format: .xml,
            options: 0
        ).write(to: root.appendingPathComponent("Info.plist"))
        let bundle = try XCTUnwrap(Bundle(url: root))
        let folder = root.appendingPathComponent("NativelyAssets/assets")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        for (name, width) in [("sample.png", 20), ("sample@3x.png", 90)] {
            let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: 30), format: format).image { context in
                UIColor.red.setFill()
                context.fill(CGRect(x: 0, y: 0, width: width, height: 30))
            }
            try XCTUnwrap(image.pngData()).write(to: folder.appendingPathComponent(name))
        }
        try Data("invalid image".utf8).write(to: folder.appendingPathComponent("invalid.png"))

        // Compare resource selection with the previous public UIKit loader, not
        // the managed loader under test. No downsampling or rescaling is admitted.
        let reference = try XCTUnwrap(UIImage(contentsOfFile: folder.appendingPathComponent("sample.png").path))
        let host = NativelyIosHost()
        let actual = try XCTUnwrap(host.bundledAssetImage(named: "assets/sample.png", nodeId: 1, bundle: bundle))
        XCTAssertEqual(actual.scale, reference.scale)
        XCTAssertEqual(actual.cgImage?.width, reference.cgImage?.width)
        XCTAssertEqual(actual.cgImage?.height, reference.cgImage?.height)
        XCTAssertEqual(actual.pngData(), reference.pngData())
        XCTAssertNil(host.bundledAssetImage(named: "assets/invalid.png", nodeId: 2, bundle: bundle))
    }
}
#endif

import XCTest
@testable import NativelyIos
#if canImport(UIKit)
import UIKit
#endif

final class SheetOptionsTests: XCTestCase {
    let payload = Data([4, 0, 1, 3, 0, 1, 0])

    func testCenteredDialogPolicyIsExclusiveAndCanonical() throws {
        for flag: UInt8 in [0, 1] {
            let bytes = Data([0, 0, 0, 0xa0, flag])
            let options = try NativelySheetOptions.decode(bytes, kind: 2)
            XCTAssertEqual(options.dialogDismissible, flag == 1)
            XCTAssertFalse(options.offersContentExtent)
            XCTAssertThrowsError(try NativelySheetOptions.decode(bytes, kind: 1))
            XCTAssertThrowsError(try NativelySheetOptions.decode(bytes + Data([0]), kind: 2))
        }
        XCTAssertThrowsError(try NativelySheetOptions.decode(Data([0, 0, 0, 0xa0, 2]), kind: 2))
    }

    func testStockAlertDecodesWithNoActions() throws {
        let bytes = Data([0, 0, 0, 0x90, 5, 4, 0, 76, 105, 118, 101, 0, 0])
        let dialog = try XCTUnwrap(NativelySheetOptions.decode(bytes, kind: 2).stockDialog)
        XCTAssertNil(dialog.title)
        XCTAssertEqual(dialog.message, "Live")
        XCTAssertTrue(dialog.actions.isEmpty)

        var malformed = bytes
        malformed[11] = 1
        XCTAssertThrowsError(try NativelySheetOptions.decode(malformed, kind: 2))
    }

    func testPromptRejectsInitialSecretsAndUnknownCaptureActions() throws {
        func descriptor(value: String, index: Int) -> Data {
            let json = """
            {"capture":[\(index)],"fields":[{"label":"PIN","hint":"","value":"\(value)",
            "secure":true,"keyboard":2,"signed":false,"decimal":false,"capitalization":0,"action":0}]}
            """
            // One enabled action labeled OK, followed by the input configuration.
            return Data([0, 0, 0, 0x90, 8, 1, 0, 2, 0, 79, 75, 0, 1, 0,
                         UInt8(json.utf8.count), 0]) + Data(json.utf8)
        }

        let valid = descriptor(value: "", index: 0)
        let options = try NativelySheetOptions.decode(valid, kind: 2)
        XCTAssertEqual(options.stockDialog?.input?.capture, [0])
        XCTAssertThrowsError(try NativelySheetOptions.decode(descriptor(value: "x", index: 0), kind: 2))
        XCTAssertThrowsError(try NativelySheetOptions.decode(descriptor(value: "", index: 1), kind: 2))
        XCTAssertThrowsError(try NativelySheetOptions.decode(valid.dropLast(), kind: 2))
    }

    func testIndependentPayloadAndEveryTruncatedPrefix() throws {
        _ = try NativelySheetOptions.decode(payload, kind: 2)
        for count in 0..<payload.count {
            XCTAssertThrowsError(try NativelySheetOptions.decode(Data(payload.prefix(count)), kind: 2))
        }
        XCTAssertThrowsError(try NativelySheetOptions.decode(payload, kind: 0))
        XCTAssertThrowsError(try NativelySheetOptions.decode(Data([0, 128, 0, 0]), kind: 2))
        XCTAssertThrowsError(try NativelySheetOptions.decode(Data([4, 0, 2, 0, 0]), kind: 2))
        XCTAssertThrowsError(try NativelySheetOptions.decode(Data([0, 0, 0, 12, 0, 1]), kind: 2))
    }

    func testSettlementPreservesConfiguredIdentity() throws {
        let options = try NativelySheetOptions.decode(payload, kind: 2)
        let page = NativelyNavigationPresentation(lifetime: 1, presentation: 1, root: 10, presenter: 0, kind: 0)
        var sheet = NativelyNavigationPresentation(lifetime: 2, presentation: 2, root: 20, presenter: 1, kind: 2)
        sheet.sheetOptions = options
        let event = try NativelyNavigationEvents.settled(.init(epoch: 1, navigator: 2, transaction: 3, revision: 0),
            outcome: 0, revision: 1, error: 0, projection: [page, sheet])
        XCTAssertEqual(event[0], 3)
        XCTAssertEqual(event.count, 139)
        XCTAssertEqual(event.suffix(7), payload)
    }

    func testPlatformContentAndStopFieldsDecodeIndependently() throws {
        // iOS content + large, selected content; Android content + full, selected full.
        let ios = Data([3, 0, 2, 7, 0, 99, 111, 110, 116, 101, 110, 116, 4,
            5, 0, 108, 97, 114, 103, 101, 1,
            7, 0, 99, 111, 110, 116, 101, 110, 116])
        let android = Data([0, 64, 2, 2, 0, 1])
        let combined = try NativelySheetOptions.decode(ios + android, kind: 2)
        XCTAssertEqual(combined.bytes, ios + android)
        XCTAssertTrue(combined.offersContentExtent)
        XCTAssertFalse(combined.nativeFallbackForIOS15().offersContentExtent)
        XCTAssertFalse(try NativelySheetOptions.decode(Data([0, 0]) + android, kind: 2).offersContentExtent)
        XCTAssertThrowsError(try NativelySheetOptions.decode(ios + android.dropLast(), kind: 2))
        XCTAssertThrowsError(try NativelySheetOptions.decode(ios + Data([0, 64, 2, 3, 0, 1]), kind: 2))
    }

    #if canImport(UIKit)
    @MainActor func testExplicitUIKitOptionsAndAdaptiveCustomResolution() throws {
        var bytes = Data([0xff, 3, 2, 6, 0, 109, 101, 100, 105, 117, 109, 0,
            5, 0, 108, 97, 114, 103, 101, 1,
            5, 0, 108, 97, 114, 103, 101, 1, 0, 1, 1])
        for value in [320.0, 0.0] {
            var bits = value.bitPattern.littleEndian
            withUnsafeBytes(of: &bits) { bytes.append(contentsOf: $0) }
        }
        bytes.append(contentsOf: [0, 0, 0, 0])
        let controller = UINavigationController(rootViewController: UIViewController())
        controller.modalPresentationStyle = .pageSheet
        try NativelySheetOptions.decode(bytes, kind: 2).apply(to: controller)
        let sheet = try XCTUnwrap(controller.sheetPresentationController)
        XCTAssertEqual(sheet.detents.map(\.identifier), [.medium, .large])
        XCTAssertEqual(sheet.selectedDetentIdentifier, .large)
        XCTAssertTrue(sheet.prefersGrabberVisible)
        XCTAssertFalse(sheet.prefersScrollingExpandsWhenScrolledToEdge)
        XCTAssertTrue(sheet.prefersEdgeAttachedInCompactHeight)
        XCTAssertTrue(sheet.widthFollowsPreferredContentSizeWhenEdgeAttached)
        XCTAssertEqual(controller.preferredContentSize.width, 320)
        XCTAssertEqual(sheet.preferredCornerRadius, 0)
        XCTAssertTrue(controller.isModalInPresentation)
        if #available(iOS 17.0, *) { XCTAssertFalse(sheet.prefersPageSizing) }

        for (tag, value, expected) in [(UInt8(2), 250.0, [250.0, 150.0]), (UInt8(3), 0.4, [320.0, 60.0])] {
            var custom = Data([1, 0, 1, 1, 0, 120, tag])
            var bits = value.bitPattern.littleEndian
            withUnsafeBytes(of: &bits) { custom.append(contentsOf: $0) }
            custom.append(contentsOf: [0, 0])
            try NativelySheetOptions.decode(custom, kind: 2).apply(to: controller)
            let detent = try XCTUnwrap(sheet.detents.first)
            XCTAssertEqual(Double(try XCTUnwrap(detent.resolvedValue(in: SheetResolutionContext(maximum: 800)))), expected[0], accuracy: 0.001)
            XCTAssertEqual(Double(try XCTUnwrap(detent.resolvedValue(in: SheetResolutionContext(maximum: 150)))), expected[1], accuracy: 0.001)
        }
    }

    @MainActor func testIOS15CustomFallbackDeduplicatesLargeAndResolvesInitialSelection() throws {
        // Two detents: fraction("small", .35), large; selected "small".
        let bytes = Data([3, 0, 2, 5, 0, 115, 109, 97, 108, 108, 3,
            0x66, 0x66, 0x66, 0x66, 0x66, 0x66, 0xd6, 0x3f,
            5, 0, 108, 97, 114, 103, 101, 1,
            5, 0, 115, 109, 97, 108, 108, 0, 0])
        let options = try NativelySheetOptions.decode(bytes, kind: 2)
        let controller = UINavigationController(rootViewController: UIViewController())
        controller.modalPresentationStyle = .pageSheet
        options.nativeFallbackForIOS15().apply(to: controller)
        XCTAssertEqual(controller.sheetPresentationController!.detents.map(\.identifier), [.large])
        XCTAssertEqual(controller.sheetPresentationController!.selectedDetentIdentifier, .large)
        XCTAssertFalse(controller.sheetPresentationController!.prefersGrabberVisible)
    }

    @MainActor func testOmissionLeavesUIKitDefaultsAndExplicitGrabberOnlyChangesGrabber() throws {
        let stock = UINavigationController(rootViewController: UIViewController())
        stock.modalPresentationStyle = .pageSheet
        let omitted = UINavigationController(rootViewController: UIViewController())
        omitted.modalPresentationStyle = .pageSheet
        try NativelySheetOptions.decode(Data([0, 0, 0, 0]), kind: 2).apply(to: omitted)
        XCTAssertEqual(omitted.sheetPresentationController!.detents.map(\.identifier), stock.sheetPresentationController!.detents.map(\.identifier))
        XCTAssertEqual(omitted.sheetPresentationController!.selectedDetentIdentifier, stock.sheetPresentationController!.selectedDetentIdentifier)
        XCTAssertEqual(omitted.sheetPresentationController!.prefersGrabberVisible, stock.sheetPresentationController!.prefersGrabberVisible)
        try NativelySheetOptions.decode(payload, kind: 2).apply(to: omitted)
        XCTAssertTrue(omitted.sheetPresentationController!.prefersGrabberVisible)
        XCTAssertEqual(omitted.sheetPresentationController!.detents.map(\.identifier), [.large])
    }

    @MainActor func testMeasuredContentDetentAndNativeLargeFallback() throws {
        guard #available(iOS 16.0, *) else { return }
        let bytes = Data([3, 0, 2, 7, 0, 99, 111, 110, 116, 101, 110, 116, 4,
            5, 0, 108, 97, 114, 103, 101, 1,
            7, 0, 99, 111, 110, 116, 101, 110, 116, 0, 0])
        let options = try NativelySheetOptions.decode(bytes, kind: 2)
        let controller = UINavigationController(rootViewController: UIViewController())
        controller.modalPresentationStyle = .pageSheet
        options.apply(to: controller) { _ in 180 }
        let sheet = try XCTUnwrap(controller.sheetPresentationController)
        let content = try XCTUnwrap(sheet.detents.first)
        XCTAssertEqual(content.identifier, .init("content"))
        XCTAssertEqual(content.resolvedValue(in: SheetResolutionContext(maximum: 800)), 180)
        XCTAssertNil(content.resolvedValue(in: SheetResolutionContext(maximum: 170)))
        options.nativeFallbackForIOS15().apply(to: controller)
        XCTAssertEqual(sheet.detents.map(\.identifier), [.large])
        XCTAssertEqual(sheet.selectedDetentIdentifier, .large)
    }

    @MainActor func testIOS15SoleContentUsesNativeLarge() throws {
        let contentID = Array("content".utf8)
        let bytes = Data([1, 0, 1, 7, 0] + contentID + [4, 0, 0])
        let options = try NativelySheetOptions.decode(bytes, kind: 2)
        XCTAssertTrue(options.offersContentExtent)

        let fallback = options.nativeFallbackForIOS15()
        XCTAssertFalse(fallback.offersContentExtent)
        let controller = UINavigationController(rootViewController: UIViewController())
        controller.modalPresentationStyle = .pageSheet
        fallback.apply(to: controller)

        let sheet = try XCTUnwrap(controller.sheetPresentationController)
        XCTAssertEqual(sheet.detents.map(\.identifier), [.large])
    }
    #endif
}

#if canImport(UIKit)
private final class SheetResolutionContext: NSObject, UISheetPresentationControllerDetentResolutionContext {
    init(maximum: CGFloat) { maximumDetentValue = maximum }
    let maximumDetentValue: CGFloat
    let containerTraitCollection = UITraitCollection(verticalSizeClass: .regular)
}
#endif

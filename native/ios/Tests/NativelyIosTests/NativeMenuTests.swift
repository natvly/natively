import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class NativeMenuTests: XCTestCase {
    private let valid = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Show Completed","enabled":true,"checked":false,"icon":{"kind":"symbol","name":"person"},"iconColor":null},{"token":"0000000000000002","label":"Export","enabled":false,"checked":true,"icon":null,"iconColor":null}]}"#

    func testRecursiveHierarchyUsesNativeMenusAndOnlyEnabledLeavesSelect() throws {
        let leaf = #"{"token":"0000000000000003","label":"Checked","enabled":true,"checked":true,"icon":null,"iconColor":null,"children":null}"#
        let empty = #"{"token":"0000000000000004","label":"Empty","enabled":false,"checked":null,"icon":null,"iconColor":null,"children":[]}"#
        let branch = #"{"token":"0000000000000002","label":"Branch","enabled":true,"checked":null,"icon":null,"iconColor":null,"children":["# + leaf + "]}"
        let encoded = #"{"version":3,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":["# + branch + "," + empty + "]}"
        let descriptor = try NativelyNativeMenu.parse(encoded)
        let native = descriptor.menu { _ in }
        let submenu = try XCTUnwrap(native.children.first as? UIMenu)
        let action = try XCTUnwrap(submenu.children.first as? UIAction)
        XCTAssertEqual(action.title, "Checked")
        XCTAssertEqual(action.state, .on)
        XCTAssertTrue((native.children.last as? UIAction)?.attributes.contains(.disabled) == true)
        XCTAssertTrue(descriptor.selectable(3))
        XCTAssertFalse(descriptor.selectable(2))
        XCTAssertFalse(descriptor.selectable(4))
        for malformed in [
            encoded.replacingOccurrences(of: "0000000000000003", with: "0000000000000002"),
            encoded.replacingOccurrences(of: #""enabled":false,"checked":null,"icon":null,"iconColor":null,"children":[]"#, with: #""enabled":true,"checked":null,"icon":null,"iconColor":null,"children":[]"#),
            encoded.replacingOccurrences(of: #""checked":null"#, with: #""checked":true"#),
            encoded.replacingOccurrences(of: #""children":null"#, with: #""children":false"#),
            encoded.replacingOccurrences(of: #""version":3"#, with: #""version":2"#)
        ] { XCTAssertThrowsError(try NativelyNativeMenu.parse(malformed)) }
    }

    func testAssociationOwnerValidation() throws {
        let current = valid
        XCTAssertEqual(try NativelyNativeMenu.parse(current).owner, 7)
        XCTAssertThrowsError(try NativelyNativeMenu.parse(current, minimumVersion: 3))
        for owner in ["0000000000000000", "8000000000000000", "7"] {
            XCTAssertThrowsError(try NativelyNativeMenu.parse(current.replacingOccurrences(of: "0000000000000007", with: owner)))
        }
    }

    func testStatesAndOmittedPreferenceUseIndependentUIKitDefaults() throws {
        let descriptor = try NativelyNativeMenu.parse(valid)
        XCTAssertTrue(descriptor.canOpen)
        let actual = descriptor.menu { _ in }
        let reference = UIMenu(children: [])
        if #available(iOS 16.0, *) { XCTAssertEqual(actual.preferredElementSize, reference.preferredElementSize) }
        let actions = actual.children.compactMap { $0 as? UIAction }
        XCTAssertEqual(actions.map(\.title), ["Show Completed", "Export"])
        XCTAssertEqual(actions.map(\.state), [.off, .on])
        XCTAssertTrue(actions[1].attributes.contains(.disabled))
        XCTAssertEqual(actions[0].image?.renderingMode, UIImage(systemName: "person")?.renderingMode)
    }

    func testMalformedSnapshotsAreRejected() {
        for invalid in [
            valid.replacingOccurrences(of: "\"version\":2,\"owner\":\"0000000000000007\"", with: "\"version\":1"),
            valid.replacingOccurrences(of: "0000000000000002", with: "0000000000000001"),
            valid.replacingOccurrences(of: "0000000000000001", with: "8000000000000001"),
            valid.replacingOccurrences(of: "\"checked\":false", with: "\"checked\":0"),
            valid.replacingOccurrences(of: "\"iconColor\":null", with: "\"iconColor\":4294967296"),
            valid.replacingOccurrences(of: "\"iosPreferredElementSize\":null", with: "\"iosPreferredElementSize\":1"),
            valid.replacingOccurrences(of: "\"version\":2", with: "\"extra\":1,\"version\":2")
        ] { XCTAssertThrowsError(try NativelyNativeMenu.parse(invalid)) }
    }
}
#endif

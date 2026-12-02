import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class NativeMenuTests: XCTestCase {
    @MainActor
    func testToolbarPopoverProjectsRichRowsAndKeepsSubmenuNavigationLocal() throws {
        let checked = NativelyNativeMenu.Row(token: 1, label: "Selected", enabled: true, checked: true, image: nil)
        let disabled = NativelyNativeMenu.Row(token: 2, label: "Unavailable", enabled: false, checked: nil, image: nil)
        let image = try XCTUnwrap(UIImage(systemName: "trash"))
        let destructive = NativelyNativeMenu.Row(token: 3, label: "Remove", enabled: true, checked: nil,
                                                 image: image, destructive: true)
        let submenu = NativelyNativeMenu.Row(token: 4, label: "More", enabled: true, checked: nil,
                                             image: nil, children: [destructive])
        var tokens: [UInt64] = []
        let rows = NativelyToolbarMenuRows(rows: [checked, disabled, submenu],
                                          select: { tokens.append($0) }, cancel: { XCTFail("Unexpected cancel") })
        let navigation = UINavigationController(rootViewController: rows)
        rows.loadViewIfNeeded()
        let first = IndexPath(row: 0, section: 0)
        let second = IndexPath(row: 1, section: 0)
        let third = IndexPath(row: 2, section: 0)

        let selected = rows.tableView(rows.tableView, cellForRowAt: first)
        XCTAssertTrue(selected.accessibilityTraits.contains(.selected))
        XCTAssertEqual(selected.accessoryType, .checkmark)
        let unavailable = rows.tableView(rows.tableView, cellForRowAt: second)
        XCTAssertTrue(unavailable.accessibilityTraits.contains(.notEnabled))
        XCTAssertFalse(rows.tableView(rows.tableView, canPerformPrimaryActionForRowAt: second))
        rows.tableView(rows.tableView, performPrimaryActionForRowAt: second)
        XCTAssertTrue(tokens.isEmpty)

        rows.tableView(rows.tableView, performPrimaryActionForRowAt: third)
        let child = try XCTUnwrap(navigation.topViewController as? NativelyToolbarMenuRows)
        XCTAssertFalse(child === rows)
        XCTAssertEqual(child.title, "More")
        child.loadViewIfNeeded()
        let remove = child.tableView(child.tableView, cellForRowAt: first)
        let content = try XCTUnwrap(remove.contentConfiguration as? UIListContentConfiguration)
        XCTAssertEqual(content.textProperties.color, .systemRed)
        XCTAssertEqual(content.image, image)
        child.tableView(child.tableView, performPrimaryActionForRowAt: first)
        XCTAssertEqual(tokens, [3])
        navigation.popViewController(animated: false)
        XCTAssertTrue(navigation.topViewController === rows)
    }

    @MainActor
    func testActionSheetKeepsFlatDisabledDestructiveAndCancelSemantics() throws {
        let rows = [
            NativelyNativeMenu.Row(token: 1, label: "Call", enabled: true, checked: nil, image: nil),
            NativelyNativeMenu.Row(token: 2, label: "Unavailable", enabled: false, checked: nil, image: nil),
            NativelyNativeMenu.Row(token: 3, label: "Delete", enabled: true, checked: nil, image: nil, destructive: true),
        ]
        let descriptor = NativelyNativeMenu(enabled: true, owner: 7, elementSize: nil, rows: rows)
        var selected: [UInt64] = []
        var cancelled = 0
        let sheet = try XCTUnwrap(descriptor.actionSheet(select: { selected.append($0) }, cancel: { cancelled += 1 }))

        XCTAssertEqual(sheet.preferredStyle, .actionSheet)
        XCTAssertEqual(sheet.actions.map(\.title), ["Call", "Unavailable", "Delete", NSLocalizedString("Cancel", comment: "")])
        XCTAssertEqual(sheet.actions.map(\.isEnabled), [true, false, true, true])
        XCTAssertEqual(sheet.actions.map(\.style), [.default, .default, .destructive, .cancel])
        XCTAssertTrue(selected.isEmpty)
        XCTAssertEqual(cancelled, 0)
        XCTAssertTrue(descriptor.selectable(1))
        XCTAssertFalse(descriptor.selectable(2))
    }

    @MainActor
    func testActionSheetRejectsRatherThanDropsUnmappedDeclarations() {
        let plain = NativelyNativeMenu.Row(token: 1, label: "Call", enabled: true, checked: nil, image: nil)
        let checked = NativelyNativeMenu.Row(token: 1, label: "Check", enabled: true, checked: false, image: nil)
        let icon = NativelyNativeMenu.Row(token: 1, label: "Icon", enabled: true, checked: nil, image: UIImage(systemName: "phone"))
        var nested = plain
        nested.children = [plain]
        var styled = plain
        styled.styled = true

        for row in [checked, icon, nested, styled] {
            let descriptor = NativelyNativeMenu(enabled: true, owner: 7, elementSize: nil, rows: [row])
            XCTAssertFalse(descriptor.supportsActionSheet)
            XCTAssertNil(descriptor.actionSheet(select: { _ in XCTFail("Unexpected selection") }, cancel: { XCTFail("Unexpected cancellation") }))
        }

        let sized = NativelyNativeMenu(enabled: true, owner: 7, elementSize: 2, rows: [plain])
        XCTAssertFalse(sized.supportsActionSheet)
    }

    func testDestructiveFiveUsesPublicAttributesAndRetainsDisabledAuthority() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(valid.utf8)) as? [String: Any])
        json["version"] = 5
        var rows = try XCTUnwrap(json["items"] as? [[String: Any]])
        for index in rows.indices {
            rows[index]["children"] = NSNull()
            rows[index]["style"] = NSNull()
            rows[index]["checked"] = NSNull()
            rows[index]["destructive"] = true
        }
        func encoded(_ rows: [[String: Any]]) throws -> String {
            var copy = json; copy["items"] = rows
            return String(decoding: try JSONSerialization.data(withJSONObject: copy), as: UTF8.self)
        }
        let menu = try NativelyNativeMenu.parse(encoded(rows))
        let actions = menu.menu { _ in }.children.compactMap { $0 as? UIAction }
        let reference = UIAction(title: "Show Completed", image: UIImage(systemName: "person"), attributes: .destructive) { _ in }
        XCTAssertEqual(actions[0].attributes, reference.attributes)
        XCTAssertEqual(actions[0].image?.pngData(), reference.image?.pngData())
        XCTAssertEqual(actions[1].attributes, [.destructive, .disabled])
        XCTAssertTrue(menu.selectable(1))
        XCTAssertFalse(menu.selectable(2))

        rows[0]["iconColor"] = UInt32(0xff0000ff)
        let styled = try XCTUnwrap(NativelyNativeMenu.parse(encoded(rows)).menu { _ in }.children.first as? UIAction)
        let explicitReference = UIImage(systemName: "person")?.withTintColor(.blue, renderingMode: .alwaysOriginal)
        XCTAssertEqual(styled.image?.pngData(), explicitReference?.pngData())
        XCTAssertTrue(styled.attributes.contains(.destructive))

        var branch = rows[0]
        branch["token"] = "0000000000000003"
        branch["destructive"] = false
        branch["children"] = [rows[0]]
        let nativeBranch = try XCTUnwrap(NativelyNativeMenu.parse(encoded([branch])).menu { _ in }.children.first as? UIMenu)
        XCTAssertTrue((nativeBranch.children.first as? UIAction)?.attributes.contains(.destructive) == true)
        branch["destructive"] = true
        XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded([branch])))

        for invalid in [NSNull(), "true", 1] as [Any] {
            rows[0]["destructive"] = invalid
            XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded(rows)))
        }
        rows[0].removeValue(forKey: "destructive")
        XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded(rows)))
        rows[0]["destructive"] = true; rows[0]["checked"] = true
        XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded(rows)))
        rows[0]["checked"] = NSNull(); rows[0]["destructive"] = false
        let cleared = try XCTUnwrap(NativelyNativeMenu.parse(encoded(rows)).menu { _ in }.children.first as? UIAction)
        XCTAssertFalse(cleared.attributes.contains(.destructive))
        XCTAssertEqual(cleared.image?.pngData(), explicitReference?.pngData())
        for index in rows.indices { rows[index].removeValue(forKey: "destructive") }
        json["version"] = 4
        XCTAssertFalse(try NativelyNativeMenu.parse(encoded(rows)).rows[0].destructive)
        for index in rows.indices { rows[index].removeValue(forKey: "style") }
        json["version"] = 3
        XCTAssertFalse(try NativelyNativeMenu.parse(encoded(rows)).rows[0].destructive)
    }

    func testStateTintDisabledAuthorityAndClearingUsePublicNativeImages() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(valid.utf8)) as? [String: Any])
        json["version"] = 4
        var rows = try XCTUnwrap(json["items"] as? [[String: Any]])
        for index in rows.indices { rows[index]["children"] = NSNull(); rows[index]["style"] = NSNull() }
        rows[0]["checked"] = NSNull()
        for (enabled, tint) in [(true, UInt32(0xffff0000)), (false, UInt32(0xffef9a9a)),
                                (false, UInt32(0xff81c784)), (true, UInt32(0xff2457a6))] {
            rows[0]["enabled"] = enabled
            rows[0]["iconColor"] = tint
            rows[0]["style"] = ["foregroundColor": tint, "backgroundColor": NSNull(),
                "textStyle": NSNull(), "padding": NSNull(), "iconSize": NSNull()]
            json["items"] = rows
            let encoded = String(decoding: try JSONSerialization.data(withJSONObject: json), as: UTF8.self)
            let menu = try NativelyNativeMenu.parse(encoded)
            let action = try XCTUnwrap(menu.menu { _ in }.children.first as? UIAction)
            let red = CGFloat((tint >> 16) & 255) / 255
            let green = CGFloat((tint >> 8) & 255) / 255
            let blue = CGFloat(tint & 255) / 255
            let reference = UIImage(systemName: "person")?.withTintColor(
                UIColor(red: red, green: green, blue: blue, alpha: 1), renderingMode: .alwaysOriginal)
            XCTAssertEqual(action.image?.pngData(), reference?.pngData())
            XCTAssertEqual(action.attributes.contains(.disabled), !enabled)
            XCTAssertEqual(menu.selectable(1), enabled)
            XCTAssertFalse(action.attributes.contains(.destructive))
        }
        rows[0]["iconColor"] = NSNull(); rows[0]["style"] = NSNull(); json["items"] = rows
        let encoded = String(decoding: try JSONSerialization.data(withJSONObject: json), as: UTF8.self)
        let cleared = try XCTUnwrap(NativelyNativeMenu.parse(encoded).menu { _ in }.children.first as? UIAction)
        XCTAssertEqual(cleared.image?.pngData(), UIImage(systemName: "person")?.pngData())
    }

    func testStyleFourValidatesNoOpsAndRetainsNativeActionDefaults() throws {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(valid.utf8)) as? [String: Any])
        json["version"] = 4
        var rows = try XCTUnwrap(json["items"] as? [[String: Any]])
        for index in rows.indices { rows[index]["children"] = NSNull(); rows[index]["style"] = NSNull() }
        rows[0]["checked"] = NSNull()
        rows[0]["iconColor"] = UInt32(0xff123456)
        let style: [String: Any] = ["foregroundColor": UInt32(0xff123456), "backgroundColor": UInt32(0xffeeeeee),
            "textStyle": ["fontSize": 18, "fontWeight": 700, "fontStyle": 1, "fontFamily": "serif"],
            "padding": [2, 4, 8, 6], "iconSize": 30]
        rows[0]["style"] = style
        func encoded(_ rows: [[String: Any]]) throws -> String {
            var copy = json; copy["items"] = rows
            return String(decoding: try JSONSerialization.data(withJSONObject: copy, options: [.sortedKeys]), as: UTF8.self)
        }
        let native = try NativelyNativeMenu.parse(encoded(rows)).menu { _ in }
        let action = try XCTUnwrap(native.children.first as? UIAction)
        XCTAssertEqual(action.title, "Show Completed")
        XCTAssertFalse(action.attributes.contains(.destructive))
        XCTAssertEqual(action.image?.renderingMode, .alwaysOriginal)
        XCTAssertTrue((native.children.last as? UIAction)?.attributes.contains(.disabled) == true)
        for (key, value) in [("iconSize", -1 as Any), ("foregroundColor", true), ("padding", [1, 2, 3]),
                             ("textStyle", ["fontSize": false, "fontWeight": 700, "fontStyle": 1, "fontFamily": "serif"])] {
            var malformed = rows; var invalid = style; invalid[key] = value; malformed[0]["style"] = invalid
            XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded(malformed)))
        }
        var checked = rows; checked[0]["checked"] = true
        XCTAssertThrowsError(try NativelyNativeMenu.parse(encoded(checked)))
        rows[0]["style"] = NSNull(); rows[0]["iconColor"] = NSNull()
        let cleared = try NativelyNativeMenu.parse(encoded(rows)).menu { _ in }
        XCTAssertEqual((cleared.children.first as? UIAction)?.image?.renderingMode, UIImage(systemName: "person")?.renderingMode)
    }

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

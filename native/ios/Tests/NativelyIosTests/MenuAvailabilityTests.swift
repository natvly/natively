import XCTest
@testable import NativelyIos

final class MenuAvailabilityTests: XCTestCase {
    func testFlatActionSheetAvailabilityPreservesFrameworkFloor() {
        for (major, minor, expected) in [(16, 0, 6), (16, 7, 6), (17, 0, 6), (17, 3, 6), (17, 4, 5), (17, 5, 5), (18, 0, 5), (26, 4, 5), (27, 0, 5)] {
            let version = OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
            XCTAssertEqual(NativelyMeasurementHost.menuVersion(forIOS: version), UInt32(expected))
        }
    }

    func testExportReflectsOnlyAdmittedMenuAvailability() {
        #if canImport(UIKit)
        if #available(iOS 17.4, *) { XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 5) }
        else { XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 6) }
        #else
        XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 0)
        #endif
    }

    #if canImport(UIKit)
    func testSystemMenuCapabilityDoesNotChangeTheMenuProtocol() {
        if #available(iOS 17.4, *) {
            XCTAssertEqual(natively_ios_app_bar_button_abi_version(), 5)
            XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 5)
        } else {
            XCTAssertEqual(natively_ios_app_bar_button_abi_version(), 3)
            XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 6)
        }
    }

    func testUnavailableDescriptorsRejectWhileClearingAndOrdinaryButtonsRemainValid() {
        let host = NativelyIosHost()
        let menu = #"{"version":2,"owner":"0000000000000007","enabled":true,"iosPreferredElementSize":null,"items":[{"token":"0000000000000001","label":"Profile","enabled":true,"checked":false,"icon":null,"iconColor":null}]}"#
        let admitted: Bool
        if #available(iOS 17.4, *) { admitted = true }
        else { admitted = false }

        XCTAssertEqual(host.validatePropertyType(viewType: "AppBarIconButton", name: "menuAnchor", value: .stringValue(menu)), admitted)
        XCTAssertFalse(host.validatePropertyType(viewType: "AppBarIconButton", name: "menuAnchor", value: .stringValue("invalid")))
        for type in ["AppBarIconButton", "IconButton", "TextButton", "UIButton"] {
            XCTAssertTrue(host.validatePropertyType(viewType: type, name: "menuAnchor", value: .nullValue))
        }
        XCTAssertTrue(host.validatePropertyType(viewType: "IconButton", name: "enabled", value: .boolValue(false)))
    }
    #endif
}

import XCTest
@testable import NativelyIos

final class MenuAvailabilityTests: XCTestCase {
    func testInitialAvailabilityDoesNotRaiseFrameworkFloor() {
        for (major, minor, expected) in [(16, 0, 0), (16, 7, 0), (17, 0, 0), (17, 3, 0), (17, 4, 3), (17, 5, 3), (18, 0, 3), (26, 4, 3), (27, 0, 3)] {
            let version = OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
            XCTAssertEqual(NativelyMeasurementHost.menuVersion(forIOS: version), UInt32(expected))
        }
    }

    func testExportReflectsOnlyAdmittedMenuAvailability() {
        #if canImport(UIKit)
        if #available(iOS 17.4, *) { XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 3) }
        else { XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 0) }
        #else
        XCTAssertEqual(natively_ios_app_bar_menu_abi_version(), 0)
        #endif
    }

    #if canImport(UIKit)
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

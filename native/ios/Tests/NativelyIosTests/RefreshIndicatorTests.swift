import XCTest

#if canImport(UIKit)
import UIKit
@testable import NativelyIos

final class RefreshIndicatorTests: XCTestCase {
    @MainActor
    func testRetainsTheAttachedStockControlAndClearsItOnRetirement() throws {
        let viewport = NativelyRefreshViewport(frame: CGRect(x: 0, y: 0, width: 300, height: 500))
        let scroll = NativelyScrollView(frame: viewport.bounds)
        viewport.addSubview(scroll)
        viewport.attach(scroll)
        let indicator = try XCTUnwrap(scroll.refreshControl)
        var requests = 0
        viewport.onRequest = { requests += 1 }

        XCTAssertEqual(natively_ios_refresh_indicator_abi_version(), 1)
        viewport.applyRefreshing(false)
        XCTAssertFalse(indicator.isRefreshing)
        XCTAssertTrue(scroll.refreshControl === indicator)
        XCTAssertEqual(requests, 0)

        viewport.detach()
        XCTAssertFalse(indicator.isRefreshing)
        XCTAssertNil(scroll.refreshControl)
        XCTAssertTrue(scroll.superview === viewport)
    }
}
#endif

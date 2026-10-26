import XCTest
import UIKit

final class ImageScrollProbe: XCTestCase {
    private let acceptanceBundleIdentifier = "com.natively.example.counter"
    func testDisposableImageScroll() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: acceptanceBundleIdentifier)
        app.activate()
        XCTAssertTrue(app.buttons["Toggle images"].waitForExistence(timeout: 30))
        for mode in ["empty", "images"] {
            if mode == "images" { app.buttons["Toggle images"].tap() }
            print("IMAGE_RUN_BEGIN mode=\(mode) date=\(Date().timeIntervalSince1970)")
            for run in 0..<2 {
                app.buttons["Jump deep"].tap()
                Thread.sleep(forTimeInterval: 0.4)
                app.scrollViews.firstMatch.swipeUp(velocity: .fast)
                Thread.sleep(forTimeInterval: 0.2)
                let scroll = app.scrollViews.firstMatch
                XCTAssertTrue(scroll.exists)
                let frame = scroll.frame
                print("IMAGE_GESTURE mode=\(mode) run=\(run) date=\(Date().timeIntervalSince1970) scroll=\(frame)")
                let shot = app.screenshot().image
                let cg = try XCTUnwrap(shot.cgImage)
                var pixels = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
                let context = try XCTUnwrap(CGContext(data: &pixels, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
                let scale = Double(cg.width) / frame.width
                let x = Int((frame.maxX - 4) * scale)
                let candidates = (Int(125 * scale)..<Int((frame.maxY - 70) * scale)).filter { y in
                    let i = (y * cg.width + x) * 4
                    return max(pixels[i], pixels[i+1], pixels[i+2]) < 180
                }
                // The colored fixture has no dark content at the right edge.
                // Acquire the visible indicator from its rendered pixels.
                let thumbY = Double(try XCTUnwrap(candidates.first) + min(candidates.count / 2, Int(15 * scale))) / scale
                print("IMAGE_THUMB mode=\(mode) run=\(run) y=\(thumbY) pixels=\(candidates.count)")
                let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.maxX - 4, dy: thumbY))
                let bottom = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.maxX - 3, dy: frame.maxY - 100))
                start.press(forDuration: 0.8, thenDragTo: bottom, withVelocity: 650, thenHoldForDuration: 0.1)
                bottom.press(forDuration: 0.8, thenDragTo: start, withVelocity: 650, thenHoldForDuration: 0.1)
                scroll.swipeUp(velocity: .fast)
                scroll.swipeDown(velocity: .fast)
            }
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 80, dy: 24)).tap()
            XCTAssertTrue(app.staticTexts["Item 0"].waitForExistence(timeout: 15))
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(app.staticTexts["Item 0"].exists)
            print("IMAGE_RUN_END mode=\(mode) date=\(Date().timeIntervalSince1970)")
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "image-probe-" + mode
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

}

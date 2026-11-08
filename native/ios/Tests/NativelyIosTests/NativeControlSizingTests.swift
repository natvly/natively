import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

@MainActor
final class NativeControlSizingTests: XCTestCase {
    func testCompactButtonKeepsNativeTargetAndClearsOnRetainedControl() throws {
        var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
        input.family = 2
        input.profile = 2
        input.iosNativeStyle = true
        input.iosAppearance = 4
        input.iosControlSize = 1
        input.iosCornerStyle = 6
        input.iconTag = 3
        input.iconSymbol = "mic.fill"
        input.iconSize = 18
        input.background = .green
        input.visualInsetX = 8
        input.visualInsetY = 8

        let button = NativelyMeasurementHost.makeConfiguredButton(input)
        button.frame = CGRect(x: 0, y: 0, width: 48, height: 48)
        button.accessibilityLabel = "Record"
        let identity = ObjectIdentifier(button)
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 96, height: 48))
        let editor = UITextField(frame: CGRect(x: 48, y: 0, width: 48, height: 48))
        container.addSubview(button)
        container.addSubview(editor)

        XCTAssertEqual(button.configuration?.background.backgroundInsets.top, 8)
        XCTAssertEqual(button.bounds.height, 48)
        XCTAssertTrue(container.hitTest(CGPoint(x: 47, y: 24), with: nil) === button)
        XCTAssertTrue(container.hitTest(CGPoint(x: 49, y: 24), with: nil) === editor)
        XCTAssertEqual(button.accessibilityLabel, "Record")

        button.isHighlighted = true
        button.configurationUpdateHandler?(button)
        XCTAssertEqual(button.configuration?.background.backgroundInsets.top, 8)
        button.isHighlighted = false

        input.visualInsetX = 0
        input.visualInsetY = 0
        NativelyMeasurementHost.applyConfiguredButton(button,
            template: NativelyMeasurementHost.makeConfiguredButton(input), input: input)
        XCTAssertEqual(button.configuration?.background.backgroundInsets.top, 0)
        XCTAssertEqual(ObjectIdentifier(button), identity)
        XCTAssertEqual(button.bounds.height, 48)
    }
}
#endif

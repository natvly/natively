import XCTest
#if canImport(UIKit)
import UIKit
import SwiftUI
@testable import NativelyIos

@available(iOS 26.0, *)
private struct SymbolSizingReference: View {
    let large: Bool
    var body: some View {
        Button {} label: {
            Label("Add item", systemImage: "plus").font(.system(size: 40))
        }
        .labelStyle(.iconOnly)
        .buttonBorderShape(.circle)
        .buttonStyle(.glass)
        .controlSize(large ? .large : .regular)
        .tint(.black)
    }
}

final class SymbolSizingComparisonTests: XCTestCase {
    @MainActor func testThreeWaySizing() throws {
        guard #available(iOS 26.0, *) else { throw XCTSkip("Glass") }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 440, height: 956))
        let root = UIViewController()
        window.rootViewController = root
        window.overrideUserInterfaceStyle = .light
        window.makeKeyAndVisible()
        root.view.backgroundColor = .white
        defer { window.isHidden = true }
        for (index, large) in [false, true].enumerated() {
            let swiftRenderer = ImageRenderer(content: SymbolSizingReference(large: large).padding(20).background(.white))
            swiftRenderer.scale = 3
            if let swiftImage = swiftRenderer.uiImage {
                print("SIZING_SWIFT large=\(large) paddedSize=\(swiftImage.size)")
                try swiftImage.pngData()?.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("symbol-swift-\(large).png"))
            }
            let host = UIHostingController(rootView: SymbolSizingReference(large: large))
            root.addChild(host)
            root.view.addSubview(host.view)
            host.didMove(toParent: root)
            host.view.frame = CGRect(x: 20, y: 100 + index * 230, width: 120, height: 180)
            host.view.backgroundColor = .white
            for (column, native) in [false, true].enumerated() {
                let button: UIButton
                if native {
                    var input = NativelyMeasurementHost.ButtonConfiguration(title: "")
                    input.family = 2; input.iconTag = 3; input.iconSymbol = "plus"
                    input.iconSize = 40; input.iconSymbolWeight = 400
                    input.iosControlSize = large ? 4 : 0
                    input.iconImage = try NativelyTextStyleResolver.systemSymbol(name: "plus", size: 40, weight: 400)
                    input.foreground = .black
                    button = NativelyMeasurementHost.makeConfiguredButton(input)
                } else {
                    var configuration = UIButton.Configuration.glass()
                    if large { configuration.buttonSize = .large }
                    configuration.image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .regular))
                    configuration.baseForegroundColor = .black
                    button = UIButton(configuration: configuration)
                }
                root.view.addSubview(button)
                button.sizeToFit()
                button.center = CGPoint(x: 210 + column * 140, y: 190 + index * 230)
                button.layoutIfNeeded()
                print("SIZING native=\(native) large=\(large) button=\(button.bounds.size) image=\(String(describing: button.imageView?.image?.size)) imageFrame=\(String(describing: button.imageView?.frame))")
            }
        }
        root.view.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        let renderer = UIGraphicsImageRenderer(bounds: root.view.bounds)
        let image = renderer.image { _ in root.view.drawHierarchy(in: root.view.bounds, afterScreenUpdates: true) }
        let attachment = XCTAttachment(image: image)
        attachment.name = "SwiftUI-UIKit-Natively-default-large"
        attachment.lifetime = .keepAlways
        add(attachment)
        try image.pngData()?.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("symbol-sizing-comparison.png"))
        print("SIZING_CAPTURE \(NSTemporaryDirectory())symbol-sizing-comparison.png")
        for scale in [UIImage.SymbolScale.small, .medium, .large, .unspecified, .default] {
            let image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .regular, scale: scale))!
            var config = UIButton.Configuration.glass()
            config.image = image
            let button = UIButton(configuration: config)
            root.view.addSubview(button)
            button.sizeToFit()
            button.layoutIfNeeded()
            print("SIZING_EXPLICIT_SCALE \(scale.rawValue) button=\(button.bounds.size) imageFrame=\(String(describing: button.imageView?.frame))")
            print("SIZING_SCALE \(scale.rawValue) size=\(image.size)")
        }
    }
}
#endif

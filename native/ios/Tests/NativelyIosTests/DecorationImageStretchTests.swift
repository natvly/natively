import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

@MainActor
final class DecorationImageStretchTests: XCTestCase {
    private func fixture(scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: CGSize(width: 26, height: 26), format: format).image { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 26, height: 26))
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 10, height: 13))
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 13, width: 10, height: 13))
        }
    }

    private func pixels(_ view: UIView, scale: CGFloat) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(bounds: view.bounds, format: format).image {
            view.layer.render(in: $0.cgContext)
        }.pngData()
    }

    func testExistingDecorationLayerMatchesIndependentResizableUIImage() throws {
        let host = NativelyIosHost()
        let actual = UIView()
        let state = host.getOrCreateDecorationState(nodeId: 1)
        state.imageFit = 0
        state.imageCenterSlice = CGRect(x: 10, y: 10, width: 6, height: 6)

        for sourceScale: CGFloat in [1, 1.5, 2, 3] {
            let source = fixture(scale: sourceScale)
            state.loadedImage = source
            state.imageScale = Double(sourceScale)
            let expected = UIImageView(image: source.resizableImage(
                withCapInsets: UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10),
                resizingMode: .stretch))

            for size in [CGSize(width: 96, height: 40), CGSize(width: 240, height: 90),
                         CGSize(width: 20, height: 20)] {
                actual.frame = CGRect(origin: .zero, size: size)
                expected.frame = actual.frame
                host.applyDecorationLayers(view: actual, nodeId: 1)
                for outputScale: CGFloat in [1, 2, 3] {
                    XCTAssertEqual(pixels(actual, scale: outputScale), pixels(expected, scale: outputScale),
                        "source=\(sourceScale), output=\(outputScale), destination=\(size)")
                }
            }
        }

        let layer = try XCTUnwrap(state.imageLayer)
        state.imageCenterSlice = nil
        host.applyDecorationLayers(view: actual, nodeId: 1)
        XCTAssertTrue(state.imageLayer === layer)
        XCTAssertEqual(layer.sublayers?.first?.contentsCenter, CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    func testRectangleParsingAndManagedKeys() {
        let host = NativelyIosHost()
        for value in ["0,1,4,4", "1,1,1,4", "1,1,NaN,4", "1,1,4,4,5"] {
            XCTAssertNil(host.decorationCenterSlice(.stringValue(value)))
        }
        XCTAssertEqual(host.decorationCenterSlice(.stringValue("1.25,2.5,6.75,9")),
            CGRect(x: 1.25, y: 2.5, width: 5.5, height: 6.5))
        for name in ["", "../a.png", "/a.png", "a//b.png", "a\\b.png"] {
            XCTAssertFalse(host.managedDecorationAssetName(name))
        }
        XCTAssertTrue(host.managedDecorationAssetName("assets/bubble.png"))
    }
}
#endif

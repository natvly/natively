import XCTest
import UIKit

final class ImageResourceCostProbe: XCTestCase {
    @MainActor
    func testDisposableRepeatedAssetCost() throws {
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("ImageCost.bundle")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": "test.image.cost"], format: .xml, options: 0).write(to: root.appendingPathComponent("Info.plist"))
        let bundle = try XCTUnwrap(Bundle(url: root))
        let folder = root.appendingPathComponent("NativelyAssets/assets", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("image-cost-probe.jpg")
        let source = URL(fileURLWithPath: "/Users/binemmanuel/Projects/natively (antigravity)/examples/counter/assets/running 5.jpg")
        try Data(contentsOf: source).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        for mode in ["file", "named"] {
            var retained: [UIImage] = []
            var unique = Set<ObjectIdentifier>()
            var loadTimes: [Double] = []
            var drawTimes: [Double] = []
            for index in 0..<120 {
                let start = CACurrentMediaTime()
                let image = try XCTUnwrap(mode == "file"
                    ? UIImage(contentsOfFile: url.path)
                    : UIImage(named: "NativelyAssets/assets/image-cost-probe.jpg", in: bundle, compatibleWith: nil))
                let loaded = CACurrentMediaTime()
                let format = UIGraphicsImageRendererFormat()
                format.scale = 3
                _ = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100), format: format).image { _ in
                    image.draw(in: CGRect(x: -25, y: 0, width: 150, height: 100))
                }
                let drawn = CACurrentMediaTime()
                unique.insert(ObjectIdentifier(try XCTUnwrap(image.cgImage)))
                retained.append(image)
                loadTimes.append((loaded-start)*1000)
                drawTimes.append((drawn-loaded)*1000)
                if [0, 9, 59, 119].contains(index) {
                    print("IMAGE_COST mode=\(mode) n=\(index+1) uniqueCG=\(unique.count) loadMS=\(loadTimes.last!) drawMS=\(drawTimes.last!)")
                }
            }
            print("IMAGE_COST_SUM mode=\(mode) loadMS=\(loadTimes.reduce(0,+)) drawMS=\(drawTimes.reduce(0,+)) warmLoadMS=\(loadTimes.dropFirst().reduce(0,+)/119) warmDrawMS=\(drawTimes.dropFirst().reduce(0,+)/119) retained=\(retained.count) uniqueCG=\(unique.count)")
        }

    }
}

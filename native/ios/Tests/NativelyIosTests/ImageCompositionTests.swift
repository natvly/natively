import XCTest
#if canImport(UIKit)
import UIKit
@testable import NativelyIos

private var imageEvents: [[Any]] = []
private func imageEvent(_ id: UInt64, _ name: UnsafePointer<CChar>?, _ bytes: UnsafePointer<UInt8>?, _ length: UInt64) {
    guard let name, String(cString: name) == "imageState", let bytes,
          let fields = try? JSONSerialization.jsonObject(with: Data(bytes: bytes, count: Int(length))) as? [Any] else { return }
    imageEvents.append(fields)
}

/// Controlled URLSession responses, retaining distinct requests even for A→B→A.
private final class CompositionImageProtocol: URLProtocol {
    static let lock = NSLock()
    static var requests: [CompositionImageProtocol] = []

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "composition.invalid" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock()
        Self.requests.append(self)
        Self.lock.unlock()
    }
    override func stopLoading() {}

    static func take() -> CompositionImageProtocol? {
        lock.lock()
        defer { lock.unlock() }
        return requests.isEmpty ? nil : requests.removeFirst()
    }

    func respond(_ data: Data, status: Int = 200) {
        let response = HTTPURLResponse(url: request.url!, statusCode: status,
            httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "image/png"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
final class ImageCompositionTests: XCTestCase {
    private var host: NativelyIosHost!
    private let first = "000000000000000a"
    private let second = "000000000000000b"
    private let third = "000000000000000c"

    override func setUp() {
        super.setUp()
        host = NativelyIosHost()
        imageEvents = []
        host.eventDispatcher = imageEvent
        URLProtocol.registerClass(CompositionImageProtocol.self)
    }

    override func tearDown() {
        host.reset()
        URLProtocol.unregisterClass(CompositionImageProtocol.self)
        super.tearDown()
    }

    private func source(_ token: String, _ path: String = "a") -> NativelyValue {
        .stringValue("[1,\"\(token)\",\"http://composition.invalid/\(path)\",1]")
    }

    private func wait(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(5)
        while !condition() && Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertTrue(condition())
    }

    private func request() -> CompositionImageProtocol? {
        var result: CompositionImageProtocol?
        wait { result = result ?? CompositionImageProtocol.take(); return result != nil }
        return result
    }

    private func fixture(_ name: String = "wide.png") throws -> Data {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return try Data(contentsOf: root.appendingPathComponent("examples/image_composition/assets/\(name)"))
    }

    func testCoverImageFitsItsRetainedClipInTheSameNativeResize() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 600))
        let controller = UIViewController()
        window.rootViewController = controller
        window.makeKeyAndVisible()
        host.rootView = controller.view
        defer { window.isHidden = true }

        let id: UInt64 = 35
        XCTAssertEqual(apply([
            .createNode(id: id, viewType: "UIImageView"),
            .setProperty(id: id, name: "imageFit", value: .intValue(2)),
            .setFrame(id: id, x: 0, y: 0, width: 320, height: 160),
        ]), .ok)
        XCTAssertEqual(host.mountContentRoot(id), .ok)
        let image = try XCTUnwrap(host.registry[id] as? NativelyImageView)
        image.image = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 80)).image {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 40, height: 80))
        }
        image.layoutIfNeeded()
        XCTAssertEqual(image.pixels.frame, CGRect(x: 0, y: -240, width: 320, height: 640))
        CATransaction.flush()

        UIView.animate(withDuration: 0.8) {
            XCTAssertEqual(self.apply([.setFrame(id: id, x: 0, y: 0, width: 160, height: 320)]), .ok)
            XCTAssertEqual(image.pixels.frame, CGRect(x: 0, y: 0, width: 160, height: 320))
        }

        let sampled = expectation(description: "Cover image still covers the interpolated clip")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            defer { sampled.fulfill() }
            guard let clip = image.layer.presentation(), let pixels = image.pixels.layer.presentation() else {
                return XCTFail("Expected mounted presentation layers")
            }
            XCTAssertGreaterThan(clip.bounds.width, 160)
            XCTAssertLessThan(clip.bounds.width, 320)
            XCTAssertEqual(pixels.frame.width, clip.bounds.width, accuracy: 0.01)
            XCTAssertLessThanOrEqual(pixels.frame.minY, clip.bounds.minY + 0.01)
            XCTAssertGreaterThanOrEqual(pixels.frame.maxY, clip.bounds.maxY - 0.01)
        }
        wait(for: [sampled], timeout: 2)
        XCTAssertTrue(host.registry[id] === image)
    }

    func testAcquisitionWithoutPixelsThenNativeBindingAndFailure() throws {
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIView"),
            .setProperty(id: 1, name: "imageSource", value: source(first)),
            .registerEvent(id: 1, eventType: "imageState")]), .ok)
        XCTAssertEqual(host.registry.count, 1)
        let owner = try XCTUnwrap(host.nativeView(1))
        XCTAssertFalse((owner.gestureRecognizers ?? []).contains { $0 is NativelyTapGestureRecognizer })
        request()?.respond(try fixture())
        wait { imageEvents.count == 1 }
        XCTAssertEqual(imageEvents[0][1] as? String, first)
        XCTAssertEqual(imageEvents[0][2] as? Int, 1)
        XCTAssertEqual(imageEvents[0][3] as? Int, 80)
        XCTAssertEqual(imageEvents[0][4] as? Int, 40)
        XCTAssertFalse(host.registry[1]!.isAccessibilityElement)
        XCTAssertEqual(apply([.createNode(id: 2, viewType: "UIImageView"),
            .insertChild(parentId: 1, childId: 2, index: 0),
            .setFrame(id: 2, x: 0, y: 0, width: 48, height: 48),
            .setProperty(id: 2, name: "imageOwner", value: .stringValue("[1,\"0000000000000001\",\"\(first)\"]")),
            .setProperty(id: 2, name: "imageSemanticLabel", value: .stringValue("Profile"))]), .ok)
        let pixels = host.registry[2] as! NativelyImageView
        XCTAssertTrue(pixels.image === host.getDecorationState(nodeId: 1)?.loadedImage)
        pixels.layoutIfNeeded()
        XCTAssertEqual(pixels.pixels.frame, CGRect(x: 0, y: 12, width: 48, height: 24))
        XCTAssertTrue(pixels.isAccessibilityElement)
        XCTAssertEqual(pixels.accessibilityTraits, .image)
        XCTAssertEqual(pixels.accessibilityLabel, "Profile")
        XCTAssertEqual(apply([
            .setProperty(id: 2, name: "imageOwner", value: .nullValue),
            .setProperty(id: 1, name: "imageSource", value: source(second, "failure"))]), .ok)
        XCTAssertNil(pixels.image)
        request()?.respond(Data(), status: 503)
        wait { imageEvents.count == 2 }
        XCTAssertEqual(imageEvents[1][2] as? Int, 2)
        XCTAssertEqual(imageEvents[1][5] as? String, "http")
        XCTAssertEqual(apply([.setProperty(id: 2, name: "imageExcludeSemantics", value: .boolValue(true))]), .ok)
        XCTAssertFalse(pixels.isAccessibilityElement)
    }

    func testABAStaleResponseRemovalAndReset() throws {
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIView"),
            .setProperty(id: 1, name: "imageSource", value: source(first)),
            .registerEvent(id: 1, eventType: "imageState")]), .ok)
        let stale = request()
        let state = host.getDecorationState(nodeId: 1)!
        let acquisition = state.imageLoadIdentity
        XCTAssertEqual(apply([.setProperty(id: 1, name: "imageSource", value: source(second, "b"))]), .ok)
        _ = request()
        XCTAssertEqual(apply([.setProperty(id: 1, name: "imageSource", value: source(third))]), .ok)
        XCTAssertFalse(state.imageLoadIdentity === acquisition)
        request()?.respond(try fixture())
        wait { imageEvents.count == 1 }
        XCTAssertEqual(imageEvents[0][1] as? String, third)
        let current = state.loadedImage
        stale?.respond(Data("stale failure".utf8))
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertTrue(state.loadedImage === current)
        XCTAssertNil(state.imageError)
        XCTAssertEqual(imageEvents.count, 1)
        XCTAssertEqual(apply([.setProperty(id: 1, name: "imageSource", value: source(second, "removed"))]), .ok)
        let removed = request()
        XCTAssertEqual(apply([.unregisterEvent(id: 1, eventType: "imageState"), .deleteNode(id: 1)]), .ok)
        removed?.respond(try fixture())
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertNil(state.loadedImage)
        XCTAssertNil(host.registry[1])
        XCTAssertEqual(imageEvents.count, 1)
        XCTAssertEqual(apply([.createNode(id: 3, viewType: "UIView"),
            .setProperty(id: 3, name: "imageSource", value: source(first, "reset")),
            .registerEvent(id: 3, eventType: "imageState")]), .ok)
        let reset = request()
        host.reset()
        reset?.respond(try fixture())
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertTrue(host.registry.isEmpty)
        XCTAssertEqual(imageEvents.count, 1)
    }

    func testInvalidMetadataBindingsAndEventsRejectBeforeEffects() {
        for value in ["[]", "[1,\"0000000000000000\",\"asset://a\",1]",
            "[1,\"\(first)\",\"asset://../a\",1]", "[1,\"\(first)\",\"file:///a\",1]",
            "[1,\"\(first)\",\"https://a.test/a\",0]"] {
            XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIView"),
                .setProperty(id: 1, name: "imageSource", value: .stringValue(value))]), .invalidPropertyType)
            XCTAssertNil(host.registry[1])
        }
        XCTAssertNotEqual(apply([.createNode(id: 2, viewType: "UIImageView"),
            .registerEvent(id: 2, eventType: "onTap")]), .ok)
        XCTAssertNil(host.registry[2])
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIView"), .createNode(id: 2, viewType: "UIImageView"),
            .insertChild(parentId: 1, childId: 2, index: 0),
            .setProperty(id: 2, name: "imageOwner", value: .stringValue("[1,\"0000000000000001\",\"\(first)\"]"))]), .invalidPropertyType)
        XCTAssertTrue(host.registry.isEmpty)
    }

    func testOrientedNetworkDimensions() throws {
        XCTAssertEqual(apply([.createNode(id: 1, viewType: "UIView"),
            .setProperty(id: 1, name: "imageSource", value: source(first, "orientation")),
            .registerEvent(id: 1, eventType: "imageState")]), .ok)
        request()?.respond(try fixture("rotated.jpg"))
        wait { imageEvents.count == 1 }
        guard let event = imageEvents.first else { return }
        XCTAssertEqual(event[3] as? Int, 40)
        XCTAssertEqual(event[4] as? Int, 80)
    }

    func testAllFitsAlignmentMirroringAndResizeUseNativePixels() throws {
        let image = UIImage(data: try fixture())!
        let pixels = NativelyImageView(frame: CGRect(x: 0, y: 0, width: 48, height: 48))
        pixels.host = host
        pixels.image = image
        pixels.layoutIfNeeded()
        let reference = UIImageView(image: image)
        reference.frame = pixels.bounds
        reference.contentMode = .scaleAspectFit
        reference.clipsToBounds = true
        func rendered(_ view: UIView) -> Data? {
            UIGraphicsImageRenderer(bounds: view.bounds).image { context in
                view.layer.render(in: context.cgContext)
            }.pngData()
        }
        XCTAssertEqual(rendered(pixels), rendered(reference), "Matched UIKit aspect-fit pixels")
        let expected = [CGRect(x: 0, y: 0, width: 48, height: 48),
            CGRect(x: 0, y: 12, width: 48, height: 24), CGRect(x: -24, y: 0, width: 96, height: 48),
            CGRect(x: 0, y: 12, width: 48, height: 24), CGRect(x: -24, y: 0, width: 96, height: 48),
            CGRect(x: -16, y: 4, width: 80, height: 40), CGRect(x: 0, y: 12, width: 48, height: 24)]
        for fit in 0...6 {
            pixels.properties["imageFit"] = .intValue(Int64(fit))
            pixels.setNeedsLayout()
            pixels.layoutIfNeeded()
            XCTAssertEqual(pixels.pixels.frame, expected[fit], "fit \(fit)")
        }
        pixels.properties["imageFit"] = .intValue(5)
        pixels.properties["imageAlignment"] = .stringValue("-1,0")
        pixels.properties["imageMirror"] = .boolValue(true)
        pixels.setNeedsLayout()
        pixels.layoutIfNeeded()
        XCTAssertEqual(pixels.pixels.frame, CGRect(x: -32, y: 4, width: 80, height: 40))
        XCTAssertEqual(pixels.pixels.transform.a, -1)
        pixels.frame.size = CGSize(width: 32, height: 32)
        pixels.layoutIfNeeded()
        XCTAssertEqual(pixels.pixels.frame, CGRect(x: -48, y: -4, width: 80, height: 40))
        XCTAssertTrue(pixels.clipsToBounds)
    }

    private func apply(_ commands: [NativelyCommand]) -> NativelyWireError {
        var payload = Data()
        func integer<T: FixedWidthInteger>(_ value: T) { var value = value.littleEndian; withUnsafeBytes(of: &value) { payload.append(contentsOf: $0) } }
        func string(_ value: String) { let bytes = Array(value.utf8); integer(UInt16(bytes.count)); payload.append(contentsOf: bytes) }
        for command in commands {
            switch command {
            case .createNode(let id, let type): payload.append(1); integer(id); string(type)
            case .deleteNode(let id): payload.append(2); integer(id)
            case .insertChild(let parent, let child, let index): payload.append(3); integer(parent); integer(child); integer(UInt32(index))
            case .setFrame(let id, let x, let y, let width, let height):
                payload.append(6); integer(id); for number in [x, y, width, height] { integer(number.bitPattern) }
            case .setProperty(let id, let name, let value):
                payload.append(7); integer(id); string(name)
                switch value {
                case .nullValue: payload.append(0)
                case .boolValue(let flag): payload.append(1); payload.append(flag ? 1 : 0)
                case .intValue(let value): payload.append(2); integer(value)
                case .stringValue(let value): payload.append(4); string(value)
                default: preconditionFailure("Not used by these independent fixtures")
                }
            case .registerEvent(let id, let event): payload.append(8); integer(id); string(event)
            case .unregisterEvent(let id, let event): payload.append(9); integer(id); string(event)
            default: preconditionFailure("Not used by these independent fixtures")
            }
        }
        var header = Data()
        for value in [UInt32(0x5654414e), NativelyWireDecoder.abiVersion,
                      UInt32(commands.count), UInt32(payload.count)] {
            var word = value.littleEndian; withUnsafeBytes(of: &word) { header.append(contentsOf: $0) }
        }
        header.append(payload)
        return header.withUnsafeBytes { host.applyMutations(buffer: $0) }
    }
}
#endif

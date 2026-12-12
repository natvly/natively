import UIKit
import XCTest
@testable import Runner

/// Exercises the actual Dart composition and its UIKit controls on an existing simulator.
@MainActor
final class RunnerTests: XCTestCase {
    private let host = NativelyIosHost.shared

    private func wait(_ condition: () -> Bool) {
        let limit = Date().addingTimeInterval(15)
        while !condition() && Date() < limit { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        XCTAssertTrue(condition())
    }

    private func button(_ label: String) -> UIButton? {
        host.registry.values.compactMap { $0 as? UIButton }.first { $0.accessibilityLabel == label }
    }

    private func tap(_ label: String) {
        guard let control = button(label) else { XCTFail("Missing \(label)"); return }
        control.sendActions(for: .touchUpInside)
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))
    }

    private func descendants(_ view: UIView) -> [UIView] {
        [view] + view.subviews.flatMap(descendants)
    }

    private func profileButtons() -> [UIButton] {
        guard let window = host.rootView?.window else { return [] }
        return descendants(window).compactMap { $0 as? UIButton }
            .filter { $0.accessibilityLabel == "Open profile" }
    }

    private func contentSlot(_ button: UIButton) -> NativelySubtreeSlot? {
        (button.superview as? NativelySubtreeSlot) ?? button.subviews.compactMap { $0 as? NativelySubtreeSlot }.first
    }

    private func capture(_ name: String) throws {
        guard let window = host.rootView?.window else { XCTFail("No window"); return }
        window.layoutIfNeeded()
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { _ in
            XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true))
        }
        try image.pngData()!.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(name + ".png"))
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testLiveImagesButtonsAndAppearance() throws {
        wait { self.button("Next source") != nil }
        wait {
            let buttons = self.profileButtons()
            return buttons.count == 2 && buttons.allSatisfy { button in
                guard let content = self.contentSlot(button)?.content else { return false }
                return self.descendants(content).compactMap { $0 as? UILabel }.contains { $0.text == "BE" }
            }
        }
        try capture("image-loading")
        wait { self.host.registry.values.compactMap { $0 as? UILabel }.allSatisfy { $0.text != "BE" } }
        let originals = host.registry.compactMap { id, view in (view as? NativelyImageView).map { (id, $0) } }
        let profileButtons = profileButtons()
        let buttonPixels = profileButtons.flatMap { button in
            self.contentSlot(button)?.content.map { self.descendants($0).compactMap { $0 as? NativelyImageView } } ?? []
        }
        XCTAssertEqual(profileButtons.count, 2)
        XCTAssertEqual(buttonPixels.count, 2)
        XCTAssertTrue(profileButtons.allSatisfy { $0.isAccessibilityElement && $0.isEnabled })
        // The retained hosted root hides all descendants from button traversal.
        XCTAssertTrue(profileButtons.allSatisfy { self.contentSlot($0)?.content?.accessibilityElementsHidden == true })
        try capture("image-ready")
        for button in profileButtons {
            button.sendActions(for: .touchUpInside)
            RunLoop.main.run(until: Date().addingTimeInterval(0.25))
        }
        wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 11") } }
        tap("Disable profile buttons")
        XCTAssertTrue(profileButtons.allSatisfy { !$0.isEnabled })
        tap("Enable profile buttons")
        XCTAssertTrue(profileButtons.allSatisfy { $0.isEnabled })
        tap("Resize avatars")
        tap("Toggle direction")
        tap("Toggle theme")
        tap("Toggle text size")
        // Lazy list rows may legitimately leave the mounted range after resizing.
        // Mounted image IDs and both persistent action images retain their views.
        XCTAssertTrue(originals.filter { self.host.registry[$0.0] != nil }.allSatisfy { self.host.registry[$0.0] === $0.1 })
        XCTAssertTrue(buttonPixels.allSatisfy { pixel in self.host.registry.values.contains { $0 === pixel } })
        try capture("image-rtl-theme-large-text")
        tap("Next source")
        tap("Next source")
        tap("Next source")
        wait { self.host.nativeImageProperties.keys.compactMap { self.host.getDecorationState(nodeId: $0) }
            .filter { ($0.imageUri ?? "").contains("/failure") && $0.imageError != nil }.count >= 3 }
        XCTAssertFalse(host.registry.values.compactMap { $0 as? UILabel }.filter { $0.text == "BE" }.isEmpty)
        try capture("image-failure-initials")
        tap("Remove / reinsert images")
        wait { self.host.nativeImageProperties.keys.compactMap { self.host.getDecorationState(nodeId: $0) }
            .allSatisfy { !($0.imageUri ?? "").hasPrefix("http") } }
        tap("Remove / reinsert images")
        wait { self.host.nativeImageProperties.keys.compactMap { self.host.getDecorationState(nodeId: $0) }
            .filter { ($0.imageUri ?? "").contains("/failure") && $0.imageError != nil }.count >= 3 }
        let scrolls = host.registry.values.compactMap { $0 as? UIScrollView }.filter { $0.contentSize.height > $0.bounds.height }
        XCTAssertFalse(scrolls.isEmpty)
        scrolls.first?.setContentOffset(CGPoint(x: 0, y: 450), animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        try capture("image-list-collapsed")
    }

    /// A file-driven test keeps UIKit observations alive across real VM reload/restart.
    /// No test command is part of the application or framework API.
    func testChangedCodeLifecycle() throws {
        guard ProcessInfo.processInfo.environment["NATIVELY_IMAGE_INTERACTIVE"] == "1" else {
            throw XCTSkip("Requires an attached VM and the documented host command sequence")
        }

        wait { self.button("Next source") != nil }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let command = documents.appendingPathComponent("image-acceptance-command")
        let response = documents.appendingPathComponent("image-acceptance-response.json")
        try? FileManager.default.removeItem(at: command)
        var retained: [UInt64: UIView] = [:]
        var last = ""
        var finished = false
        var completed = Set<String>()
        let deadline = Date().addingTimeInterval(900)

        func snapshot(_ step: String) throws {
            let images = host.registry.compactMap { id, view -> [String: Any]? in
                guard let image = view as? NativelyImageView else { return nil }
                return ["id": id, "object": String(describing: ObjectIdentifier(image)),
                        "width": image.bounds.width, "height": image.bounds.height,
                        "label": image.accessibilityLabel ?? ""]
            }
            let labels = host.registry.values.compactMap { ($0 as? UILabel)?.text }
            let controls = profileButtons().map { button in
                ["object": String(describing: ObjectIdentifier(button)),
                 "enabled": button.isEnabled,
                 "accessible": button.isAccessibilityElement,
                 "descendantsHidden": contentSlot(button)?.content?.accessibilityElementsHidden == true] as [String: Any]
            }
            let result: [String: Any] = ["step": step, "images": images, "labels": labels,
                                        "controls": controls, "registryCount": host.registry.count]

            try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
                .write(to: response, options: .atomic)
            try capture("lifecycle-" + step)
        }

        try snapshot("ready")
        while !finished && Date() < deadline {
            if let text = try? String(contentsOf: command, encoding: .utf8), text != last {
                last = text
                switch text {
                case "baseline":
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.allSatisfy { $0.text != "BE" } }
                    for control in profileButtons() { control.sendActions(for: .touchUpInside) }
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 11") } }
                    retained = host.registry
                case "after-reload":
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 11") } }
                    let survivingImages = retained.filter { $0.value is NativelyImageView && host.registry[$0.key] != nil }
                    XCTAssertFalse(survivingImages.isEmpty)
                    XCTAssertTrue(survivingImages.allSatisfy { host.registry[$0.key] === $0.value })
                    for control in profileButtons() { control.sendActions(for: .touchUpInside) }
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 33") } }
                case "pending":
                    tap("Next source")
                    tap("Next source")
                    tap("Next source")
                    tap("Next source")
                    tap("Next source")
                    tap("Next source")
                case "after-restart":
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 0") } }
                    XCTAssertTrue(host.registry.values.allSatisfy { view in !retained.values.contains { $0 === view } })
                    for control in profileButtons() { control.sendActions(for: .touchUpInside) }
                    wait { self.host.registry.values.compactMap { $0 as? UILabel }.contains { ($0.text ?? "").contains("Opened 22") } }
                case "finish":
                    XCTAssertTrue(Set(["baseline", "after-reload", "after-restart"]).isSubset(of: completed))
                    finished = true
                default:
                    break
                }
                completed.insert(text)

                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                try snapshot(text)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(finished, "Host must finish the interactive lifecycle protocol")
    }
}

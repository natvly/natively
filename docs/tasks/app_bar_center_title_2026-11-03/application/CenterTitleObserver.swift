import Flutter
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testCenterTitleNativeOwnership() throws {
    let host = NativelyIosHost.shared
    let directory = URL(fileURLWithPath: "/tmp/center-title-ios-observation")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var retainedBar: UINavigationBar?
    var retainedItem: UINavigationItem?
    var retainedSearch: UISearchController?
    var rows: [[String: Any]] = []
    var seen = Set<String>()
    var signatures: [String: String] = [:]
    var lastState = ""
    var changedAt = Date()
    var lastGeometry = ""
    var geometryChangedAt = Date()
    var finished = false
    let deadline = Date().addingTimeInterval(300)
    while Date() < deadline && !finished {
      RunLoop.main.run(until: Date().addingTimeInterval(0.05))
      guard let root = host.rootView, let window = root.window else { continue }
      let state = host.registry.values.compactMap { ($0 as? UILabel)?.text }
        .first(where: { $0.hasPrefix("Shared:") }) ?? ""
      if state != lastState { lastState = state; changedAt = Date() }
      finished = state.contains("calls: 999")
      var bars: [UINavigationBar] = []
      func findBars(_ view: UIView) {
        if let bar = view as? UINavigationBar { bars.append(bar) }
        view.subviews.forEach(findBars)
      }
      findBars(window)
      guard let bar = bars.first, let item = bar.topItem else { continue }
      if let retainedBar { XCTAssertTrue(retainedBar === bar) } else { retainedBar = bar }
      if let retainedItem { XCTAssertTrue(retainedItem === item) } else { retainedItem = item }
      if let controller = item.searchController {
        if let retainedSearch { XCTAssertTrue(retainedSearch === controller) } else { retainedSearch = controller }
      }
      guard Date().timeIntervalSince(changedAt) > 0.8 else { continue }
      var labels: [String] = []
      func inspect(_ view: UIView) {
        if let label = view as? UILabel, ["Workspace", "Native subtitle", "Team", "Available"].contains(label.text ?? "") {
          labels.append((label.text ?? "") + ":" + NSCoder.string(for: label.convert(label.bounds, to: bar)))
        }
        view.subviews.forEach(inspect)
      }
      inspect(bar)
      labels.sort()
      let titleRoot = item.titleView.map { String(describing: Unmanaged.passUnretained($0).toOpaque()) } ?? "plain"
      let active = item.searchController?.isActive ?? false
      let leading = item.leftBarButtonItems?.map { $0.title ?? $0.accessibilityLabel ?? "image" }.joined(separator: ",") ?? "none"
      let key = "\(titleRoot)|\(bar.bounds.height)|\(bar.prefersLargeTitles)|\(item.largeTitleDisplayMode.rawValue)|\(leading)|\(bar.effectiveUserInterfaceLayoutDirection.rawValue)|\(active)"
      let geometry = labels.joined(separator: ";") + "|" + (item.titleView.map { NSCoder.string(for: $0.frame) } ?? "plain")
      // A configuration toggle need not change the body state string. Wait for
      // the native representation itself to settle, including title attachment.
      if item.titleView != nil && labels.isEmpty { continue }
      let observation = key + "|" + geometry
      if observation != lastGeometry {
        lastGeometry = observation
        geometryChangedAt = Date()
      }
      guard Date().timeIntervalSince(geometryChangedAt) > 0.8 else { continue }
      let value = state.components(separatedBy: " ·").first ?? state
      let signature = key + "|" + value
      if seen.insert(signature).inserted {
        // UIKit's active search transitions may hide heading content. Compare
        // settled idle placements only, while retaining search ownership above.
        if !active, let expected = signatures[key] { XCTAssertEqual(geometry, expected, "centerTitle must not reposition UIKit content") }
        if !active { signatures[key] = geometry }
        let row: [String: Any] = ["state": state, "key": key, "labels": labels,
          "titleView": item.titleView.map { NSCoder.string(for: $0.frame) } ?? "none",
          "bar": NSCoder.string(for: bar.frame), "searchActive": active,
          "barIdentity": String(describing: Unmanaged.passUnretained(bar).toOpaque())]
        rows.append(row)
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
          .write(to: directory.appendingPathComponent("geometry.json"), options: .atomic)
      }
    }
    XCTAssertTrue(finished, "real input driver must reach Finish assessment")
    XCTAssertNotNil(retainedBar)
    XCTAssertNotNil(retainedSearch)
    XCTAssertTrue(rows.contains(where: { ($0["state"] as? String)?.hasPrefix("Shared: true") == true }))
    XCTAssertTrue(rows.contains(where: { ($0["state"] as? String)?.hasPrefix("Shared: false") == true }))
    XCTAssertTrue(rows.contains(where: { $0["searchActive"] as? Bool == true }))
  }
}

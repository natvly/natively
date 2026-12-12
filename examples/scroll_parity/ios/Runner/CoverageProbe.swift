import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Scroll-bench coverage probe. The same file is compiled into every measured
/// app (UIKitBench, and a copy in Natively's examples/scroll_parity Runner), so
/// every app is judged by identical code.
///
/// It answers the owner's criterion: on each displayed frame, does the list
/// area show rows, and do those rows show the right content? Started only by
/// the launch argument `-coverageProbe`; otherwise it does nothing.
///
/// Each CADisplayLink tick reads what the app has committed for display:
/// - the list: the UIScrollView with the tallest content in the key window;
/// - its rows: every visible UILabel inside it whose text is "Item N";
/// - blank: the part of the visible list area that no row slot covers, where
///   a row slot is [label y - c, label y - c + pitch), with c and pitch taken
///   from Item 0 and Item 1 at launch, before anything scrolls;
/// - wrong: rows whose index does not follow their neighbour's (a reused row
///   still showing another row's text, or rows out of place);
/// - gap: time since the previous tick, so frames the app missed show up.
///
/// Rows hidden, transparent or out of the window are not seen by the owner and
/// are not counted. Writes Documents/coverage.csv, one line per tick.
final class CoverageProbe: NSObject {
  static let shared = CoverageProbe()

  static func startIfRequested() {
    guard ProcessInfo.processInfo.arguments.contains("-coverageProbe") else { return }
    shared.start()
  }

  private var link: CADisplayLink?
  private var file: FileHandle?
  private var buffer = ""
  private var lines = 0

  private var startTime: CFTimeInterval = 0
  private var lastTimestamp: CFTimeInterval = 0
  private weak var list: UIScrollView?
  /// Where the finger is, so thumb lag reads as thumb_y - finger_y.
  private let touches = TouchWatcher()

  private var pitch: CGFloat = 0
  private var labelInset: CGFloat = 0
  /// Font size of the first "Item N" label found this tick.
  private var titlePoints: CGFloat = 0

  private func start() {
    let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("coverage.csv")
    FileManager.default.createFile(atPath: url.path, contents: nil)
    file = try? FileHandle(forWritingTo: url)
    buffer = "t_ms,gap_ms,offset,visible_px,blank_px,rows,wrong,top_index,thumb_y,title_pt,finger_y\n"

    let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
    link.add(to: .main, forMode: .common)
    self.link = link

    // Measure after Core Animation commits the frame (its observer runs at
    // order 2,000,000), so what is measured is what was sent to the screen,
    // not a state between a scroll-position change and the row layout.
    let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.exit.rawValue, true, 3_000_000) {
      [weak self] _, _ in self?.measure()
    }
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
  }

  @objc private func tick(_ link: CADisplayLink) {
    if startTime == 0 { startTime = link.timestamp }
    let gap = lastTimestamp == 0 ? 0 : link.timestamp - lastTimestamp
    lastTimestamp = link.timestamp

    // Stop after 70 s: longer than any scripted run.
    if link.timestamp - startTime > 70 {
      flush()
      link.invalidate()
      pending = nil
      return
    }

    pending = (link.timestamp - startTime, gap)
  }

  /// The latest frame start not yet measured: time since launch and gap.
  private var pending: (t: CFTimeInterval, gap: CFTimeInterval)?

  private func measure() {
    guard let frame = pending, let list = findList() else { return }
    pending = nil
    if touches.view == nil, let window = list.window { window.addGestureRecognizer(touches) }

    titlePoints = 0
    var rows: [(index: Int, y: CGFloat)] = []
    collect(list, in: list, into: &rows)
    rows.sort { $0.y < $1.y }

    if pitch == 0 {
      calibrate(rows)
      if pitch == 0 { return }
    }

    // Only the list's own content counts: the empty space shown when the list
    // is pulled past its first or last row is not a missing row.
    let top = max(list.bounds.minY + list.adjustedContentInset.top, 0)
    let bottom = min(list.bounds.maxY, list.contentSize.height)
    let visible = max(0, bottom - top)

    // Union of row slots clipped to the visible area; rows are sorted by y.
    var covered: CGFloat = 0
    var reach = top
    for row in rows {
      let start = max(row.y - labelInset, reach)
      let end = min(row.y - labelInset + pitch, bottom)
      if end > start {
        covered += end - start
        reach = end
      }
    }

    // Only rows whose slot overlaps the visible list area can be seen; rows
    // parked or prepared outside it are not judged.
    let seen = rows.filter { $0.y - labelInset + pitch > top && $0.y - labelInset < bottom }
    var wrong = 0
    for (previous, next) in zip(seen, seen.dropFirst()) {
      let steps = ((next.y - previous.y) / pitch).rounded()
      if next.index - previous.index != Int(steps) { wrong += 1 }
    }

    let topIndex = rows.first { $0.y - labelInset + pitch > top }?.index ?? -1

    buffer += String(
      format: "%.1f,%.2f,%.1f,%.0f,%.0f,%d,%d,%d,%.0f,%.0f,%.0f\n",
      frame.t * 1000, frame.gap * 1000, list.contentOffset.y,
      visible, visible - covered, rows.count, wrong, topIndex, thumbY(list), titlePoints, touches.y)
    lines += 1
    if lines % 120 == 0 { flush() }
  }

  /// Window y of the vertical scroll indicator's centre, or -1 while it is
  /// not shown. Logged so the scripted scrollbar drags can be checked against
  /// where the thumb really is.
  private func thumbY(_ list: UIScrollView) -> CGFloat {
    for view in list.subviews where String(describing: type(of: view)).contains("ScrollIndicator") {
      guard view.alpha > 0.01, !view.isHidden, view.bounds.height > view.bounds.width else { continue }
      let f = view.convert(view.bounds, to: nil)
      return f.midY
    }
    return -1
  }

  private func calibrate(_ rows: [(index: Int, y: CGFloat)]) {
    guard let first = rows.first(where: { $0.index == 0 }),
      let second = rows.first(where: { $0.index == 1 })
    else { return }

    pitch = second.y - first.y
    labelInset = first.y
  }

  private func findList() -> UIScrollView? {
    if let list, list.window != nil { return list }

    let window = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    var best: UIScrollView?
    func walk(_ view: UIView) {
      if let scroll = view as? UIScrollView,
        scroll.contentSize.height > (best?.contentSize.height ?? 0)
      {
        best = scroll
      }
      view.subviews.forEach(walk)
    }
    if let window { walk(window) }
    list = best
    return best
  }

  private func collect(_ view: UIView, in list: UIScrollView, into rows: inout [(index: Int, y: CGFloat)]) {
    if view.isHidden || view.alpha < 0.01 { return }

    if let label = view as? UILabel, let text = label.text, text.hasPrefix("Item "),
      let index = Int(text.dropFirst(5))
    {
      rows.append((index, label.convert(label.bounds, to: list).minY))
      if titlePoints == 0 { titlePoints = label.font.pointSize }
      return
    }

    for child in view.subviews { collect(child, in: list, into: &rows) }
  }

  private func flush() {
    guard !buffer.isEmpty, let data = buffer.data(using: .utf8) else { return }
    file?.write(data)
    buffer = ""
  }
}

/// Passive recorder of the first touch's window y (-1 with no touch). It
/// never recognizes and recognizes simultaneously with every other gesture,
/// so the app's scrolling and the scroll indicator's drag are unaffected.
private final class TouchWatcher: UIGestureRecognizer, UIGestureRecognizerDelegate {
  private(set) var y: CGFloat = -1

  init() {
    super.init(target: nil, action: nil)
    cancelsTouchesInView = false
    delaysTouchesBegan = false
    delaysTouchesEnded = false
    delegate = self
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { record(touches) }
  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { record(touches) }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { finish() }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { finish() }

  private func record(_ touches: Set<UITouch>) {
    if let touch = touches.first { y = touch.location(in: nil).y }
  }

  private func finish() {
    y = -1
    state = .failed
  }

  override func reset() {
    super.reset()
    y = -1
  }

  func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

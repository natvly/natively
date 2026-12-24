import Foundation
import CoreGraphics
#if canImport(CoreText)
import CoreText
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif

public struct NativelyInsets: Equatable {
    public let left: Double
    public let top: Double
    public let right: Double
    public let bottom: Double

    public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }
}

public struct NativelyEnsureVisibleRequest: Equatable {
    public let descendantRect: CGRect
    public let scrollPadding: NativelyInsets
    public let viewportInsets: NativelyInsets
    public let animated: Bool
    public let durationMicros: UInt32
    public let curveId: UInt8

    public init(
        descendantRect: CGRect,
        scrollPadding: NativelyInsets,
        viewportInsets: NativelyInsets,
        animated: Bool,
        durationMicros: UInt32,
        curveId: UInt8
    ) {
        self.descendantRect = descendantRect
        self.scrollPadding = scrollPadding
        self.viewportInsets = viewportInsets
        self.animated = animated
        self.durationMicros = durationMicros
        self.curveId = curveId
    }

    public var hasKeyboardOcclusion: Bool {
        viewportInsets.top > 0 || viewportInsets.left > 0 ||
            viewportInsets.bottom > 0 || viewportInsets.right > 0
    }
}

#if canImport(UIKit)
import UIKit

#if NATIVELY_SCROLL_DIAGNOSTICS
/// Opt-in build diagnostics. Capture scalar snapshots on the UI thread and
/// format and write them on a worker. Nothing reads these records at runtime.
final class NativelyScrollDiagnostics: @unchecked Sendable {
    enum Event: String {
        case sample, viewportBefore, viewportAfter, contentBefore, contentAfter, insetChange
        case resizeRestore, contentRestore, ensureVisible, keyboardRestore, keyboardStop
        case jump, animation, followEnd, correction, viewportRemap, replay
        case preparedHold, preparedRehold, preparedRelease, prepareResult
        case dragBegin, dragEnd, decelerationEnd, statusBarTop
        case pageWillShow, pageDidShow, presentationWillShow, presentationWillDismiss, presentationDidDismiss
        case navigationSettled, navigationFault
        case menuShown, menuEnding, menuFinished
    }

    private struct Record {
        let time: TimeInterval
        let event: Event
        let scrollID: UInt64
        let values: [Double]
    }

    static let shared = NativelyScrollDiagnostics()

    private let segmentLimit = 1_048_576
    private let pendingLimit = 1_024
    private let session = UUID()
    private let lock = NSLock()
    private let timer: DispatchSourceTimer
    private var pending: [Record] = []
    private var dropped = 0

    @MainActor private static var lastScrollID: UInt64 = 0

    @MainActor static func allocateScrollID() -> UInt64 {
        lastScrollID += 1
        return lastScrollID
    }

    private init() {
        let worker = DispatchQueue(label: "NativelyScrollDiagnostics", qos: .utility)
        timer = DispatchSource.makeTimerSource(queue: worker)
        timer.schedule(deadline: .now() + .seconds(1), repeating: .seconds(1), leeway: .milliseconds(150))
        timer.setEventHandler { [weak self] in self?.flush() }
        timer.resume()
    }

    func record(_ event: Event, scrollID: UInt64 = 0, values: [Double] = []) {
        let record = Record(time: CACurrentMediaTime(), event: event, scrollID: scrollID, values: values)
        lock.lock()
        if pending.count < pendingLimit {
            pending.append(record)
        } else {
            dropped += 1
        }
        lock.unlock()
    }

    private func flush() {
        lock.lock()
        let records = pending
        let lost = dropped
        pending = []
        dropped = 0
        lock.unlock()
        guard !records.isEmpty else { return }

        // Pair wall time with uptime so a reported incident time can be located
        // across app launches and each batch can be decoded after rotation.
        var batch = "batch\t1\t\(session.uuidString)\t\(Date().timeIntervalSince1970)\t\(CACurrentMediaTime())\t\(lost)\n"
        for record in records {
            batch += "\(record.time)\t\(record.event.rawValue)\t\(record.scrollID)"
            for value in record.values {
                let rounded = (value * 100).rounded() / 100
                batch += "\t\(rounded.isFinite ? String(rounded) : "-")"
            }
            batch += "\n"
        }
        let data = Data(batch.utf8)
        guard data.count <= segmentLimit else { return }

        do {
            try append(data)
        } catch {
            // Diagnostics are best-effort; storage failure cannot affect UIKit.
            NSLog("Natively scroll diagnostics could not write a batch")
        }
    }

    private func append(_ data: Data) throws {
        let files = FileManager.default
        let support = try files.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                    appropriateFor: nil, create: true)
        var directory = support.appendingPathComponent("NativelyScrollDiagnostics", isDirectory: true)
        if !files.fileExists(atPath: directory.path) {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
        }

        let current = directory.appendingPathComponent("current.tsv")
        let previous = directory.appendingPathComponent("previous.tsv")
        if files.fileExists(atPath: previous.path),
           try previous.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 > segmentLimit {
            try files.removeItem(at: previous)
        }
        if files.fileExists(atPath: current.path) {
            let size = try current.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            if size > segmentLimit {
                try files.removeItem(at: current)
            } else if size > segmentLimit - data.count {
                if files.fileExists(atPath: previous.path) { try files.removeItem(at: previous) }
                try files.moveItem(at: current, to: previous)
            }
        }
        if !files.fileExists(atPath: current.path) {
            guard files.createFile(atPath: current.path, contents: nil,
                                   attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
            else { throw CocoaError(.fileWriteUnknown) }
        }
        let handle = try FileHandle(forWritingTo: current)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }
}
#endif

final class NativelyRuntimeFrameScheduler: NSObject {
    private var displayLink: CADisplayLink?
    private var callback: ((TimeInterval) -> Void)?

    func request(_ callback: @escaping (TimeInterval) -> Void) {
        self.callback = callback
        guard displayLink == nil else { return }

        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        // `.common` includes UITrackingRunLoopMode, so the runtime continues to
        // service prepared-range work while a UIScrollView scrollbar is dragged.
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func cancel() {
        displayLink?.invalidate()
        displayLink = nil
        callback = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let timestamp = link.timestamp
        displayLink?.invalidate()
        displayLink = nil
        let pending = callback
        callback = nil
        pending?(timestamp)
    }
}

final class NativelyScrollAnimator {
    private let applyOffset: (CGPoint) -> Bool
    private let finish: () -> Void
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var duration: CFTimeInterval = 0
    private var startOffset: CGPoint = .zero
    private var targetOffset: CGPoint = .zero
    private var curveId: UInt8 = 0
    private(set) var isRunning: Bool = false

    init(applyOffset: @escaping (CGPoint) -> Bool, finish: @escaping () -> Void) {
        self.applyOffset = applyOffset
        self.finish = finish
    }

    deinit {
        cancel()
    }

    func start(from start: CGPoint, to target: CGPoint, durationMicros: UInt32, curveId: UInt8) {
        cancel()
        self.startOffset = start
        self.targetOffset = target
        self.duration = max(0.001, Double(durationMicros) / 1_000_000.0)
        self.curveId = curveId
        self.isRunning = true
        self.startTime = CACurrentMediaTime()

        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }

    @objc private func tick() {
        guard isRunning else {
            cancel()
            return
        }
        let elapsed = CACurrentMediaTime() - startTime
        let t = min(1.0, elapsed / duration)
        let progress = evaluateCurve(t, curveId: curveId)
        let currentX = startOffset.x + (targetOffset.x - startOffset.x) * CGFloat(progress)
        let currentY = startOffset.y + (targetOffset.y - startOffset.y) * CGFloat(progress)
        guard applyOffset(CGPoint(x: currentX, y: currentY)) else {
            cancel()
            return
        }

        if t >= 1.0 {
            cancel()
            finish()
        }
    }

    private func evaluateCurve(_ t: Double, curveId: UInt8) -> Double {
        switch curveId {
        case 0: // linear
            return t
        case 1: // ease
            return cubicBezier(t, x1: 0.25, y1: 0.1, x2: 0.25, y2: 1.0)
        case 2: // easeIn
            return cubicBezier(t, x1: 0.42, y1: 0.0, x2: 1.0, y2: 1.0)
        case 3: // easeOut
            return cubicBezier(t, x1: 0.0, y1: 0.0, x2: 0.58, y2: 1.0)
        case 4: // easeInOut
            return cubicBezier(t, x1: 0.42, y1: 0.0, x2: 0.58, y2: 1.0)
        default:
            return t
        }
    }

    private func cubicBezier(_ t: Double, x1: Double, y1: Double, x2: Double, y2: Double) -> Double {
        var u = t
        for _ in 0..<8 {
            let currentX = sampleCurve(u, p1: x1, p2: x2) - t
            if abs(currentX) < 1e-6 { break }
            let d = sampleCurveDerivative(u, p1: x1, p2: x2)
            if abs(d) < 1e-6 { break }
            u -= currentX / d
            u = max(0.0, min(1.0, u))
        }
        return sampleCurve(u, p1: y1, p2: y2)
    }

    private func sampleCurve(_ u: Double, p1: Double, p2: Double) -> Double {
        let inv = 1.0 - u
        return 3.0 * inv * inv * u * p1 + 3.0 * inv * u * u * p2 + u * u * u
    }

    private func sampleCurveDerivative(_ u: Double, p1: Double, p2: Double) -> Double {
        let inv = 1.0 - u
        return 3.0 * inv * inv * p1 + 6.0 * inv * u * (p2 - p1) + 3.0 * u * u * (1.0 - p2)
    }

    @discardableResult
    func cancel() -> Bool {
        let wasRunning = isRunning
        isRunning = false
        displayLink?.invalidate()
        displayLink = nil
        return wasRunning
    }
}

// Route attachment may change the default while an explicit request is active.
protocol NativelyInsetOwner: UIScrollView {
    var defaultAdjustment: UIScrollView.ContentInsetAdjustmentBehavior { get set }
    var requestedAdjustment: UIScrollView.ContentInsetAdjustmentBehavior? { get set }
}

extension UIScrollView {
    func applyDefaultAdjustment(_ policy: ContentInsetAdjustmentBehavior) {
        let owner = self as? NativelyInsetOwner
        owner?.defaultAdjustment = policy
        let effective = owner?.requestedAdjustment ?? policy
        if contentInsetAdjustmentBehavior != effective {
            contentInsetAdjustmentBehavior = effective
        }
    }
}

public class NativelyScrollView: UIScrollView, UIScrollViewDelegate, NativelyInsetOwner {
    var defaultAdjustment: UIScrollView.ContentInsetAdjustmentBehavior = .never
    var requestedAdjustment: UIScrollView.ContentInsetAdjustmentBehavior?

    var paintEnvironmentChanged: (() -> Void)?

    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        paintEnvironmentChanged?()
    }

    public override func tintColorDidChange() {
        super.tintColorDidChange()
        paintEnvironmentChanged?()
    }

    public let contentContainer = UIView()
    // Native viewport changes can conceal a mounted MenuAnchor without Dart input.
    var viewportChanged: (() -> Void)?
    public var onScroll: ((Double) -> Void)?
    public var onScrollAnimationEnd: ((Double) -> Void)?
    var prepareVisibleRange: ((Double, Double, Double, Double, Double) -> Int32)?
    public var scrollDirection: Int = 0 { // 0 = vertical, 1 = horizontal
        didSet {
            updateScrollIndicatorVisibility()
            updateBounceAxes()
            applyEffectiveContentSize()
        }
    }
    var pageSnapping: Bool? {
        didSet {
            isPagingEnabled = pageSnapping == true
            scrollsToTop = pageSnapping == nil
        }
    }

    public var scrollbarVisible: Bool = false {
        didSet { updateScrollIndicatorVisibility() }
    }
    var isRouteContentScrollView = false
    public var isReverse: Bool = false
    /// ADR-0049: an at-end position follows the end through viewport and
    /// content changes, applied in this host's layout pass.
    public var keepsEndVisible: Bool = false
    // The prepared destination this rule set, so it is re-evaluated on the next
    // resize rather than mistaken for explicit intent.
    private var endFollowPending: Double?
    public var textDirection: Int = 1 // 1 = LTR, 0 = RTL
    public var preparedScrollMin: Double = 0.0
    public var preparedScrollMax: Double = Double.greatestFiniteMagnitude
    private var pendingPreparedLogicalOffset: Double?
    private var applyingPreparedGate = false
    private var statusBarScrollToTopActive = false
    private var animator: NativelyScrollAnimator?
    private var baseContentSize: CGSize = .zero
    public private(set) var keyboardExtraEndRange: Double = 0.0
    private var pendingKeyboardRangeCleanup = false
    private var keyboardRangeCleanupAnimationActive = false
    private var keyboardOcclusionEnded = false
    private var keyboardRangeCleanupDurationMicros: UInt32 = 250_000
    private var keyboardRangeCleanupCurveId: UInt8 = 4
    private var suppressEnsureVisibleScrollDispatch = false
    private var ensureVisibleAnimationActive = false

    #if NATIVELY_SCROLL_DIAGNOSTICS
    private lazy var diagnosticID = NativelyScrollDiagnostics.allocateScrollID()
    private var lastDiagnosticTime: TimeInterval = 0
    private var lastDiagnosticOffset: CGPoint = .zero

    fileprivate func diagnoseScroll(_ event: NativelyScrollDiagnostics.Event, target: CGPoint? = nil,
                                     detail: Double = .nan) {
        guard scrollbarVisible else { return }
        let offset = contentOffset
        let viewport = bounds.size
        let insets = adjustedContentInset
        let (lower, upper) = preparedBounds()

        NativelyScrollDiagnostics.shared.record(event, scrollID: diagnosticID, values: [
            offset.x, offset.y, target?.x ?? .nan, target?.y ?? .nan,
            viewport.width, viewport.height, contentSize.width, contentSize.height,
            insets.top, insets.left, insets.bottom, insets.right,
            currentLogical, lower, upper, pendingPreparedLogicalOffset ?? .nan,
            keyboardExtraEndRange, Double(scrollDirection), isReverse ? 1 : 0,
            isTracking ? 1 : 0, isDragging ? 1 : 0, isDecelerating ? 1 : 0,
            Double(panGestureRecognizer.state.rawValue), Double(hostBatchDepth),
            applyingPreparedGate ? 1 : 0, applyingHostMapping ? 1 : 0,
            animator?.isRunning == true ? 1 : 0, statusBarScrollToTopActive ? 1 : 0, detail,
        ])
    }

    private func diagnoseScrollSample() {
        guard scrollbarVisible else { return }
        let now = CACurrentMediaTime()
        let offset = contentOffset
        let delta = scrollDirection == 0 ? offset.y - lastDiagnosticOffset.y : offset.x - lastDiagnosticOffset.x
        // Keep abrupt jumps between samples while bounding ordinary gesture traffic.
        guard now - lastDiagnosticTime >= 0.05 || abs(delta) >= max(1, viewportExtent()) else { return }
        lastDiagnosticTime = now
        lastDiagnosticOffset = offset
        diagnoseScroll(.sample)
    }

    #endif

    private var settledAdjustedInsets: UIEdgeInsets = .zero

    public override func adjustedContentInsetDidChange() {
        super.adjustedContentInsetDidChange()
        // UIKit can notify either the inset or scroll delegate first.
        _ = restoreEndPositionAfterTopInsetAdjustment()
        settledAdjustedInsets = adjustedContentInset
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.insetChange)
        #endif
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    deinit {
        scrollDispatchDisplayLink?.invalidate()
        cancelActiveAnimation()
    }

    private func setup() {
        contentInsetAdjustmentBehavior = .never
        delaysContentTouches = false
        clipsToBounds = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        updateBounceAxes()
        delegate = self
        addSubview(contentContainer)
        animator = NativelyScrollAnimator(applyOffset: { [weak self] offset in
            guard let self else { return false }
            #if NATIVELY_SCROLL_DIAGNOSTICS
            self.diagnoseScroll(.animation, target: offset)
            #endif
            self.setContentOffset(offset, animated: false)
            return true
        }, finish: { [weak self] in self?.finishAnimation() })
    }

    public override func touchesShouldCancel(in view: UIView) -> Bool {
        // Touches reach content immediately (delaysContentTouches = false), so
        // UIKit's default refuses to cancel a UIControl and a drag starting on
        // one never scrolls. Buttons and text fields must yield when UIKit
        // begins scrolling, as they do in a default-delay UIScrollView; text
        // editing gestures (caret drag, selection) start with a press, not a pan.
        if view is UIButton || view is UITextField {
            return true
        }

        return super.touchesShouldCancel(in: view)
    }

    private func updateBounceAxes() {
        // Flutter's default iOS scroll behavior remains drag-responsive when
        // content is shorter than the viewport. Let UIScrollView provide that
        // elastic interaction on the configured axis; logical range and
        // settled offsets remain unchanged.
        alwaysBounceVertical = scrollDirection == 0
        alwaysBounceHorizontal = scrollDirection == 1
    }

    private func updateScrollIndicatorVisibility() {
        showsVerticalScrollIndicator = scrollbarVisible && scrollDirection == 0
        showsHorizontalScrollIndicator = scrollbarVisible && scrollDirection == 1
    }

    public func insertContentChild(_ child: UIView, at index: Int) {
        contentContainer.insertSubview(child, at: index)
    }

    public var currentLogical: Double = 0.0
    private var lastViewportSize: CGSize = .zero
    private var hostBatchDepth: Int = 0

    // Geometry, not a retained scroll intent. A viewport-only change may keep
    // an idle reader's physical coordinate instead of its distance from the end.
    private struct GeometrySnapshot {
        let viewport: CGSize
        let content: CGSize
        let insets: UIEdgeInsets
        let axis: Int
        let reverse: Bool
        let direction: Int
        let keyboardRange: Double
        let physical: CGPoint
        let logical: Double
    }

    private var batchGeometry: GeometrySnapshot?
    private var viewportGeometry: GeometrySnapshot?

    public override var frame: CGRect {
        get { super.frame }
        set {
            resizeViewport(to: newValue.size) { super.frame = newValue }
        }
    }

    public override var bounds: CGRect {
        get { super.bounds }
        set {
            resizeViewport(to: newValue.size) { super.bounds = newValue }
        }
    }

    private func resizeViewport(to size: CGSize, apply: () -> Void) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        let sizeChanged = bounds.size != size
        if sizeChanged { diagnoseScroll(.viewportBefore) }
        defer {
            if sizeChanged { diagnoseScroll(.viewportAfter) }
        }
        #endif
        captureViewportResize(size)
        let live = captureGeometry()
        let preserveDrag = isActiveTopOverscroll(live) &&
            live.viewport.height > 0 && live.viewport.width == size.width &&
            live.viewport.height != size.height &&
            (batchGeometry.map { hasActiveResizeMapping($0, viewportHeight: size.height) } ?? true)

        guard preserveDrag else {
            let idleBatchResize = hostBatchDepth > 0 && live.viewport != size &&
                !isTracking && !isDragging && !isDecelerating &&
                !statusBarScrollToTopActive && animator?.isRunning != true &&
                !ensureVisibleAnimationActive && !keyboardRangeCleanupAnimationActive
            if idleBatchResize {
                // A size setter can clamp against the old content and insets.
                // Commit all three before taking that clamp as the new position.
                applyHostMapping(apply)
            } else {
                apply()
            }
            return
        }

        // A UIKit size setter can clamp elastic contentOffset even while the
        // finger still owns it. Preserve only the position read in this call,
        // never the batch snapshot or a Dart offset (ADR-0017 active resize).
        applyHostMapping {
            apply()
            if hasUnchangedScrollMapping(live), contentOffset != live.physical {
                #if NATIVELY_SCROLL_DIAGNOSTICS
                diagnoseScroll(.resizeRestore, target: live.physical)
                #endif
                contentOffset = live.physical
            }
        }
        currentLogical = currentLogicalOffset()
    }

    private func captureViewportResize(_ size: CGSize) {
        if size != bounds.size, hostBatchDepth == 0, viewportGeometry == nil {
            viewportGeometry = captureGeometry()
        }
    }

    private func captureGeometry() -> GeometrySnapshot {
        GeometrySnapshot(
            viewport: bounds.size, content: contentSize, insets: adjustedContentInset,
            axis: scrollDirection, reverse: isReverse, direction: textDirection,
            keyboardRange: keyboardExtraEndRange, physical: contentOffset,
            logical: currentLogicalOffset())
    }

    private func isViewportOnlyResize(_ previous: GeometrySnapshot) -> Bool {
        previous.axis == 0 && scrollDirection == 0 && previous.reverse && isReverse &&
            previous.viewport.height > 0 && previous.viewport.height != bounds.height &&
            hasUnchangedScrollMapping(previous)
    }

    private func hasUnchangedScrollMapping(_ previous: GeometrySnapshot) -> Bool {
        previous.axis == scrollDirection && previous.reverse == isReverse &&
            previous.direction == textDirection && previous.viewport.width == bounds.width &&
            previous.content == contentSize && previous.insets == adjustedContentInset &&
            previous.keyboardRange == keyboardExtraEndRange
    }

    /// The finger currently holds the physical top elastic boundary and no
    /// explicit command or keyed correction owns the offset (ADR-0017).
    private func isActiveTopOverscroll(_ live: GeometrySnapshot) -> Bool {
        !applyingHostMapping && isTracking && isDragging && scrollDirection == 0 &&
            !statusBarScrollToTopActive && live.physical.y < -live.insets.top &&
            pendingCorrectionTarget == nil && pendingPreparedLogicalOffset == nil
    }

    /// Like hasUnchangedScrollMapping, but a vertical reverse host may also
    /// change its content height when that change is only trailing-edge
    /// anchoring: Dart reports short reversed content as tall as the viewport,
    /// so content equals the viewport before or after the resize. Real content
    /// edits (neither side viewport-sized) keep the existing exclusion.
    private func hasActiveResizeMapping(_ previous: GeometrySnapshot, viewportHeight: CGFloat) -> Bool {
        guard previous.axis == scrollDirection, previous.reverse == isReverse,
              previous.direction == textDirection, previous.viewport.width == bounds.width,
              previous.insets == adjustedContentInset,
              previous.keyboardRange == keyboardExtraEndRange else { return false }
        if previous.content == contentSize { return true }

        return isAnchoringOnlyContentChange(
            fromHeight: previous.content.height - CGFloat(previous.keyboardRange),
            fromViewport: previous.viewport.height,
            to: CGSize(width: contentSize.width, height: baseContentSize.height),
            previousWidth: previous.content.width, viewport: viewportHeight)
    }

    private func isAnchoringOnlyContentChange(fromHeight: CGFloat, fromViewport: CGFloat, to content: CGSize,
                                              previousWidth: CGFloat, viewport: CGFloat) -> Bool {
        guard scrollDirection == 0, isReverse, previousWidth == content.width else { return false }
        let tolerance: CGFloat = 0.001
        return abs(fromHeight - fromViewport) < tolerance || abs(content.height - viewport) < tolerance
    }

    private var pendingScrollLogical: Double?
    private var scrollDispatchScheduled = false
    private var scrollDispatchDisplayLink: CADisplayLink?
    private var lastScrollDispatchUptime: TimeInterval = -.infinity

    private func dispatchScrollCoalesced(_ logical: Double, deferred: Bool = false) {
        guard onScroll != nil else {
            pendingScrollLogical = nil
            scrollDispatchDisplayLink?.invalidate()
            scrollDispatchDisplayLink = nil
            scrollDispatchScheduled = false
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        let minimumInterval = 1.0 / 120.0
        if !deferred && !scrollDispatchScheduled && now - lastScrollDispatchUptime >= minimumInterval {
            lastScrollDispatchUptime = now
            onScroll?(logical)
            return
        }

        pendingScrollLogical = logical
        guard !scrollDispatchScheduled else { return }
        scrollDispatchScheduled = true

        // A timer/GCD delay can be starved while UIScrollView is in
        // UITrackingRunLoopMode. CADisplayLink in `.common` continues to tick
        // during scrollbar/thumb tracking and always delivers the latest sample.
        let link = CADisplayLink(target: self, selector: #selector(flushScrollOnDisplayLink))
        link.add(to: .main, forMode: .common)
        scrollDispatchDisplayLink = link
    }

    @objc private func flushScrollOnDisplayLink() {
        scrollDispatchDisplayLink?.invalidate()
        scrollDispatchDisplayLink = nil
        scrollDispatchScheduled = false
        guard let latest = pendingScrollLogical else { return }
        pendingScrollLogical = nil
        lastScrollDispatchUptime = ProcessInfo.processInfo.systemUptime
        onScroll?(latest)
    }

    private func flushPendingScrollDispatch() {
        scrollDispatchDisplayLink?.invalidate()
        scrollDispatchDisplayLink = nil
        scrollDispatchScheduled = false
        guard let latest = pendingScrollLogical else { return }
        pendingScrollLogical = nil
        lastScrollDispatchUptime = ProcessInfo.processInfo.systemUptime
        onScroll?(latest)
    }

    private var applyingHostMapping = false

    /// Applies a Natively-owned mapping change (axis, direction, extents or
    /// prepared range). Scroll callbacks it causes are not user scrolls.
    public func applyHostMapping(_ body: () -> Void) {
        let previous = applyingHostMapping
        applyingHostMapping = true
        defer { applyingHostMapping = previous }
        body()
    }

    public func beginHostBatchUpdate() {
        if hostBatchDepth == 0 {
            batchInitialLogicalOffset = currentLogicalOffset()
            batchGeometry = captureGeometry()
            viewportGeometry = nil
        }
        hostBatchDepth += 1
    }

    // ADR-0018: a batch's relative correction, as a logical target captured
    // against the geometry the user saw before the batch.
    private var batchInitialLogicalOffset: Double?
    private var pendingCorrectionTarget: Double?

    /// Shifts the current logical offset by [delta] once this batch's geometry
    /// is applied. Relative to the live position, never a jump.
    public func correctOffset(logicalDelta delta: Double) {
        batchGeometry = nil
        viewportGeometry = nil
        pendingCorrectionTarget = (pendingCorrectionTarget ?? batchInitialLogicalOffset ?? currentLogicalOffset()) + delta
        // Leading measurements translate the held offset and any destination
        // waiting for its prepared window into the same content coordinates.
        if let pending = pendingPreparedLogicalOffset {
            pendingPreparedLogicalOffset = pending + delta
        }
    }

    public func endHostBatchUpdate(applyOffset: Bool) {
        if hostBatchDepth == 1, let target = pendingCorrectionTarget {
            pendingCorrectionTarget = nil
            applyCorrection(to: target)
        }
        if hostBatchDepth > 0 {
            hostBatchDepth -= 1
        }
        if hostBatchDepth == 0 {
            batchInitialLogicalOffset = nil
            if applyOffset {
                applyCurrentLogicalOffset()
            }
            batchGeometry = nil
            viewportGeometry = nil
            applyPendingPreparedOffsetIfPossible()
        }
    }

    public func updateContentSize(width: Double, height: Double, applyOffset: Bool = true) {
        let size = CGSize(width: width, height: height)
        let live = captureGeometry()

        // The contentSize setter can clamp the finger's elastic top offset just
        // like a frame change. Restore it in this call only for an
        // anchoring-only change of a reverse host (see hasActiveResizeMapping).
        // Within a batch the frame may already be resized (the engine emits
        // SET_FRAME before SET_PROPERTY), so the old content is also compared
        // with the viewport it was anchored to at batch start.
        let viewports = [bounds.height] + (batchGeometry.map { [$0.viewport.height] } ?? [])
        let preserveDrag = size != baseContentSize && isActiveTopOverscroll(live) &&
            viewports.contains { viewport in
                isAnchoringOnlyContentChange(
                    fromHeight: baseContentSize.height, fromViewport: viewport, to: size,
                    previousWidth: baseContentSize.width, viewport: bounds.height)
            }

        let apply = {
            self.baseContentSize = size
            self.applyEffectiveContentSize()
            self.contentContainer.frame = CGRect(origin: .zero, size: size)
        }

        if preserveDrag {
            applyHostMapping {
                apply()
                if contentOffset != live.physical {
                    #if NATIVELY_SCROLL_DIAGNOSTICS
                    diagnoseScroll(.contentRestore, target: live.physical)
                    #endif
                    contentOffset = live.physical
                }
            }
            currentLogical = currentLogicalOffset()
        } else {
            apply()
        }

        if applyOffset {
            applyCurrentLogicalOffset()
        }
    }

    private func applyEffectiveContentSize() {
        var effective = baseContentSize
        if scrollDirection == 0 {
            effective.height += CGFloat(keyboardExtraEndRange)
        } else {
            effective.width += CGFloat(keyboardExtraEndRange)
        }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        let sizeChanged = contentSize != effective
        if sizeChanged { diagnoseScroll(.contentBefore) }
        #endif
        contentSize = effective
        #if NATIVELY_SCROLL_DIAGNOSTICS
        if sizeChanged { diagnoseScroll(.contentAfter) }
        #endif
    }

    private func normalPhysicalMax() -> Double {
        if scrollDirection == 0 {
            return max(0.0, Double(baseContentSize.height - bounds.height))
        }
        return max(0.0, Double(baseContentSize.width - bounds.width))
    }

    private func focusedMultilineEditor(matching rect: CGRect) -> NativelyTextView? {
        func find(in view: UIView) -> NativelyTextView? {
            guard !view.isHidden else { return nil }
            if let editor = view as? NativelyTextView {
                guard editor.isFirstResponder else { return nil }
                let actual = editor.convert(editor.bounds, to: self)
                let pixel = 1 / max(1, traitCollection.displayScale)
                guard abs(actual.minX - rect.minX) < pixel,
                      abs(actual.minY - rect.minY) < pixel,
                      abs(actual.maxX - rect.maxX) < pixel,
                      abs(actual.maxY - rect.maxY) < pixel else { return nil }
                return editor
            }
            if view is UIScrollView { return nil }
            for child in view.subviews {
                if let editor = find(in: child) { return editor }
            }
            return nil
        }
        return find(in: contentContainer)
    }

    public func ensureVisible(_ request: NativelyEnsureVisibleRequest) {
        if request.hasKeyboardOcclusion {
            keyboardOcclusionEnded = false
            if keyboardRangeCleanupAnimationActive {
                cancelActiveAnimation(notifyCompletion: false)
            }
            pendingKeyboardRangeCleanup = false
        }
        // A user-owned scroll gesture cancels reveal intent. Keyboard avoidance
        // is a one-shot response to focus/occlusion changes, not a persistent
        // constraint that keeps a focused editor pinned inside the viewport.
        if isDragging || isTracking || isDecelerating {
            return
        }

        if !request.hasKeyboardOcclusion {
            clearKeyboardRangeWhenHidden()
        }

        let current = scrollDirection == 0 ? Double(contentOffset.y) : Double(contentOffset.x)
        let viewportExtent = scrollDirection == 0 ? Double(bounds.height) : Double(bounds.width)

        // Two occlusions are measured from the same viewport edges: the
        // keyboard (from Dart, in the request) and the bars/safe area UIKit
        // reports as adjustedContentInset (a translucent large-title bar
        // overlaps the top of the list). The larger one hides content.
        let barInset = adjustedContentInset
        let barStart = scrollDirection == 0 ? Double(barInset.top) : Double(barInset.left)
        let barEnd = scrollDirection == 0 ? Double(barInset.bottom) : Double(barInset.right)
        let insetStart = max(
            barStart,
            scrollDirection == 0
                ? Double(request.viewportInsets.top)
                : Double(request.viewportInsets.left)
        )
        let insetEnd = max(
            barEnd,
            scrollDirection == 0
                ? Double(request.viewportInsets.bottom)
                : Double(request.viewportInsets.right)
        )
        var targetRect = request.descendantRect
        if scrollDirection == 0 && Double(targetRect.height) > viewportExtent - insetStart - insetEnd,
           let editor = focusedMultilineEditor(matching: targetRect) {
            // The whole field cannot fit. Use the current native insertion
            // geometry, after the batch has committed the editor's new size.
            guard let caret = editor.revealableCaretRect else { return }
            targetRect = editor.convert(caret, to: self)
        }
        let targetStart = scrollDirection == 0
            ? Double(targetRect.minY) - request.scrollPadding.top
            : Double(targetRect.minX) - request.scrollPadding.left
        let targetEnd = scrollDirection == 0
            ? Double(targetRect.maxY) + request.scrollPadding.bottom
            : Double(targetRect.maxX) + request.scrollPadding.right
        let visibleStart = current + insetStart
        let visibleEnd = current + viewportExtent - insetEnd

        var desired = current
        if targetStart < visibleStart {
            desired = targetStart - insetStart
        } else if targetEnd > visibleEnd {
            desired = targetEnd - (viewportExtent - insetEnd)
        } else {
            // Minimum-scroll invariant: an already-visible target causes no
            // range, offset, or animation side effect.
            return
        }

        // `desired` is a physical contentOffset. UIKit's physical range runs
        // from -barStart to (logical maximum - barStart), not 0...logical.
        let normalMax = normalPhysicalMax() + barEnd
        if request.hasKeyboardOcclusion && desired > normalMax {
            keyboardExtraEndRange = max(keyboardExtraEndRange, desired - normalMax)
            applyEffectiveContentSize()
        }
        desired = max(-barStart, min(desired, maxLogicalOffset() - barStart))
        if abs(desired - current) <= 0.000001 { return }

        let target = scrollDirection == 0
            ? CGPoint(x: contentOffset.x, y: CGFloat(desired))
            : CGPoint(x: CGFloat(desired), y: contentOffset.y)
        cancelActiveAnimation(notifyCompletion: true)
        suppressEnsureVisibleScrollDispatch = true
        ensureVisibleAnimationActive = request.animated && request.durationMicros > 0
        if ensureVisibleAnimationActive {
            animator?.start(
                from: contentOffset,
                to: target,
                durationMicros: request.durationMicros,
                curveId: request.curveId
            )
        } else {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.ensureVisible, target: target)
            #endif
            setContentOffset(target, animated: false)
            suppressEnsureVisibleScrollDispatch = false
            currentLogical = currentLogicalOffset()
            reportRevealedOffset()
        }
    }

    /// Starts releasing the temporary keyboard-only scroll range in step with
    /// the platform keyboard dismissal instead of snapping immediately back to
    /// the normal content extent. The extra range stays alive until the native
    /// offset reaches the normal range, so shrinking contentSize cannot clamp
    /// the scroll view underneath the keyboard animation.
    public func beginKeyboardRangeCleanup(durationMicros: UInt32, curveId: UInt8) {
        keyboardRangeCleanupDurationMicros = durationMicros
        keyboardRangeCleanupCurveId = curveId
        pendingKeyboardRangeCleanup = true
        startKeyboardRangeCleanupIfPossible()
    }

    public func clearKeyboardRangeWhenHidden(animated: Bool = false) {
        keyboardOcclusionEnded = true

        // Once UIKit says the keyboard is actually gone, its temporary range
        // must stop being real scrollable content immediately. If the user's
        // finger or native inertia still owns the viewport, preserve the exact
        // physical offset while shrinking contentSize. That turns any portion
        // beyond the normal maximum into ordinary UIScrollView overscroll, so
        // native bounce physics can settle it without a snap and without a
        // second fast drag being able to scroll through keyboard-only space.
        if isDragging || isTracking || isDecelerating {
            retireKeyboardRangePreservingPhysicalOffset()
            return
        }

        if keyboardRangeCleanupAnimationActive {
            return
        }
        if animated {
            pendingKeyboardRangeCleanup = true
            startKeyboardRangeCleanupIfPossible()
            return
        }
        finalizeKeyboardRangeCleanup()
    }

    private func retireKeyboardRangePreservingPhysicalOffset() {
        pendingKeyboardRangeCleanup = false
        keyboardRangeCleanupAnimationActive = false
        guard keyboardExtraEndRange != 0 else {
            suppressEnsureVisibleScrollDispatch = false
            return
        }

        let physicalOffset = contentOffset
        suppressEnsureVisibleScrollDispatch = true
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()

        // UIKit is allowed to adjust contentOffset when contentSize changes.
        // Restore the gesture-owned physical position without clamping it to
        // the new maximum; offsets beyond that maximum are now native bounce.
        if contentOffset != physicalOffset {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.keyboardRestore, target: physicalOffset)
            #endif
            setContentOffset(physicalOffset, animated: false)
        }
        currentLogical = currentLogicalOffset()
        suppressEnsureVisibleScrollDispatch = false
    }

    private func startKeyboardRangeCleanupIfPossible() {
        guard pendingKeyboardRangeCleanup, keyboardExtraEndRange != 0 else {
            pendingKeyboardRangeCleanup = false
            return
        }
        guard !isDragging, !isTracking else { return }

        let current = scrollDirection == 0 ? Double(contentOffset.y) : Double(contentOffset.x)
        let targetValue = max(0.0, min(current, normalPhysicalMax()))
        guard abs(targetValue - current) > 0.000001 else {
            finalizeKeyboardRangeCleanup()
            return
        }

        cancelActiveAnimation(notifyCompletion: true)
        pendingKeyboardRangeCleanup = false
        suppressEnsureVisibleScrollDispatch = true

        // A fast interactive keyboard dismissal can leave UIScrollView
        // decelerating inside the temporary keyboard-only range after the
        // finger is up. Stop that inertia at its current physical position
        // before starting our range-retirement animation. Otherwise momentum
        // can continue further into the extra range and reveal blank space.
        if isDecelerating {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.keyboardStop, target: contentOffset)
            #endif
            setContentOffset(contentOffset, animated: false)
        }

        keyboardRangeCleanupAnimationActive = true
        let target = scrollDirection == 0
            ? CGPoint(x: contentOffset.x, y: CGFloat(targetValue))
            : CGPoint(x: CGFloat(targetValue), y: contentOffset.y)
        animator?.start(
            from: contentOffset,
            to: target,
            durationMicros: keyboardRangeCleanupDurationMicros,
            curveId: keyboardRangeCleanupCurveId
        )
    }

    private func finalizeKeyboardRangeCleanup() {
        pendingKeyboardRangeCleanup = false
        keyboardRangeCleanupAnimationActive = false
        guard keyboardExtraEndRange != 0 else {
            suppressEnsureVisibleScrollDispatch = false
            return
        }
        keyboardExtraEndRange = 0
        applyEffectiveContentSize()
        currentLogical = currentLogicalOffset()
        suppressEnsureVisibleScrollDispatch = false
        applyCurrentLogicalOffset()
    }

    private func finishDeferredKeyboardWork() {
        if pendingKeyboardRangeCleanup {
            startKeyboardRangeCleanupIfPossible()
            return
        }
    }

    public func jumpTo(logicalOffset: Double, animated: Bool, durationMicros: UInt32 = 0, curveId: UInt8 = 0) {
        batchGeometry = nil
        viewportGeometry = nil
        cancelActiveAnimation(notifyCompletion: false)
        let maxLogical = maxLogicalOffset()
        let clampedLogical = max(0.0, min(logicalOffset, maxLogical))
        currentLogical = clampedLogical
        let target = physicalOffset(from: clampedLogical)

        if animated && durationMicros > 0 {
            if contentOffset == target {
                flushPendingScrollDispatch()
                onScrollAnimationEnd?(currentLogical)
                return
            }
            animator?.start(from: contentOffset, to: target, durationMicros: durationMicros, curveId: curveId)
        } else {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.jump, target: target, detail: clampedLogical)
            #endif
            setContentOffset(target, animated: false)
            if animated {
                flushPendingScrollDispatch()
                onScrollAnimationEnd?(currentLogicalOffset())
            }
        }
    }

    public func cancelActiveAnimation(notifyCompletion: Bool = false) {
        guard animator?.cancel() == true else {
            return
        }
        currentLogical = currentLogicalOffset()
        let wasEnsureVisible = ensureVisibleAnimationActive
        let wasKeyboardRangeCleanup = keyboardRangeCleanupAnimationActive
        ensureVisibleAnimationActive = false
        keyboardRangeCleanupAnimationActive = false
        suppressEnsureVisibleScrollDispatch = false
        if wasKeyboardRangeCleanup {
            if keyboardOcclusionEnded {
                retireKeyboardRangePreservingPhysicalOffset()
            } else {
                pendingKeyboardRangeCleanup = keyboardExtraEndRange != 0
            }
        }
        if wasEnsureVisible {
            reportRevealedOffset()
        }
        if notifyCompletion && !wasEnsureVisible && !wasKeyboardRangeCleanup {
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    /// A reveal suppresses per-frame scroll reports while it animates, but the
    /// position it reaches (or was interrupted at) is a real scroll offset.
    /// Dart's lazy viewport prepares children from reported offsets; without
    /// this, rapid focus traversal outruns the mounted range and the next
    /// editor does not exist yet.
    private func reportRevealedOffset() {
        dispatchScrollCoalesced(currentLogicalOffset())
    }

    fileprivate func finishAnimation() {
        currentLogical = currentLogicalOffset()
        if keyboardRangeCleanupAnimationActive {
            finalizeKeyboardRangeCleanup()
        } else if ensureVisibleAnimationActive {
            ensureVisibleAnimationActive = false
            suppressEnsureVisibleScrollDispatch = false
            reportRevealedOffset()
        } else {
            flushPendingScrollDispatch()
            onScrollAnimationEnd?(currentLogical)
        }
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if statusBarScrollToTopActive {
            endStatusBarScrollToTop()
        }
        cancelActiveAnimation(notifyCompletion: true)
        super.touchesBegan(touches, with: event)
    }

    public func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        pendingPreparedLogicalOffset = nil
        // UIKit may omit completion when there is no distance to animate.
        // Status-bar scrolling is vertical, independent of list axis or reversal.
        // Fractional chrome insets can leave a resting offset within half a pixel.
        let top = -adjustedContentInset.top
        let tolerance = 0.5 / traitCollection.displayScale
        statusBarScrollToTopActive = contentOffset.y > top + tolerance
        return true
    }

    public func scrollViewDidScrollToTop(_ scrollView: UIScrollView) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.statusBarTop)
        #endif
        endStatusBarScrollToTop()
    }

    // End ownership without releasing a destination retained before the tap.
    // Preparation continues through ordinary coalesced native scroll events.
    func endStatusBarScrollToTop() {
        statusBarScrollToTopActive = false
        pendingPreparedLogicalOffset = nil
        currentLogical = currentLogicalOffset()
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.dragBegin)
        #endif
        endStatusBarScrollToTop()
        cancelActiveAnimation(notifyCompletion: true)
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.dragEnd, detail: decelerate ? 1 : 0)
        #endif
        if !decelerate { finishDeferredKeyboardWork() }
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.decelerationEnd)
        #endif
        finishDeferredKeyboardWork()
    }

    /// ADR-0049. A position that was at the end of the previous geometry is
    /// moved to the new end in this same call. UIKit-owned positions (touch,
    /// drag, deceleration, status-bar scroll-to-top, a running animation) and
    /// explicit intent are left alone; commands and corrections already discard
    /// the snapshot this compares against. Returns true when it handled the
    /// offset.
    private func followEndIfNeeded(_ previous: GeometrySnapshot) -> Bool {
        guard keepsEndVisible, !statusBarScrollToTopActive,
              !isTracking, !isDragging, !isDecelerating,
              animator?.isRunning != true,
              previous.axis == scrollDirection, previous.reverse == isReverse,
              previous.direction == textDirection else { return false }

        // A pending prepared destination is explicit intent unless this rule set it.
        let pending = pendingPreparedLogicalOffset
        if let pending, pending != endFollowPending { return false }
        let stillFollowing = pending != nil

        let vertical = scrollDirection == 0
        let previousMax = max(0.0, vertical
            ? Double(previous.content.height - previous.viewport.height + previous.insets.top + previous.insets.bottom)
            : Double(previous.content.width - previous.viewport.width + previous.insets.left + previous.insets.right))
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : 1
        guard stillFollowing || previous.logical >= previousMax - Double(0.5 / scale) else { return false }

        let end = maxLogicalOffset()
        let (_, upper) = preparedBounds()
        // A gap within one physical pixel between Dart's prepared edge and the
        // native end is the same edge (different rounding), not unprepared rows.
        let reachable = end - upper <= Double(1 / scale) ? end : min(end, upper)
        if reachable < end {
            // ADR-0018: Dart prepares the trailing rows; the existing gate
            // completes the move when they are committed.
            pendingPreparedLogicalOffset = end
            endFollowPending = end
        } else if pending != nil {
            pendingPreparedLogicalOffset = nil
            endFollowPending = nil
        }

        let target = physicalOffset(from: reachable)
        if contentOffset != target {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.followEnd, target: target, detail: end)
            #endif
            applyHostMapping { contentOffset = target }
        }
        currentLogical = reachable
        dispatchScrollCoalesced(end)
        return true
    }

    public func maxLogicalOffset() -> Double {
        if scrollDirection == 0 {
            return max(0.0, Double(contentSize.height - bounds.height + adjustedContentInset.top + adjustedContentInset.bottom))
        } else {
            return max(0.0, Double(contentSize.width - bounds.width + adjustedContentInset.left + adjustedContentInset.right))
        }
    }

    private func applyCorrection(to target: Double) {
        // UIKit owns the offset during status-bar scroll-to-top: the batch's
        // content change applies, the physical offset is left to UIKit.
        guard !statusBarScrollToTopActive else {
            currentLogical = currentLogicalOffset()
            return
        }
        currentLogical = max(0.0, min(target, maxLogicalOffset()))
        let offset = physicalOffset(from: currentLogical)
        guard contentOffset != offset else { return }
        // Assigning contentOffset keeps UIKit's deceleration;
        // setContentOffset(_:animated:) would end it (ADR-0018 momentum probe).
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScroll(.correction, target: offset, detail: target)
        #endif
        applyHostMapping { contentOffset = offset }
    }

    public func applyCurrentLogicalOffset() {
        let previous = batchGeometry ?? viewportGeometry
        viewportGeometry = nil
        let viewportOnly = previous.map(isViewportOnlyResize) ?? false

        if let previous, followEndIfNeeded(previous) {
            return
        }

        // UIKit owns the physical position during status-bar scroll-to-top, touch,
        // and deceleration, including inset changes from collapsing navigation chrome.
        // A geometry/preparation batch must adopt that position, not replay the
        // logical value measured against the previous inset or extent.
        if statusBarScrollToTopActive || isTracking || isDragging || isDecelerating {
            currentLogical = currentLogicalOffset()
            if viewportOnly {
                dispatchScrollCoalesced(currentLogical)
            }
            return
        }

        let maxLogical = maxLogicalOffset()
        if pageSnapping != nil, let previous, pendingPreparedLogicalOffset == nil,
           animator?.isRunning != true {
            let oldExtent = previous.axis == 0 ? previous.viewport.height : previous.viewport.width
            let extent = scrollDirection == 0 ? bounds.height : bounds.width
            if oldExtent > 0, extent > 0, oldExtent != extent {
                // Keep the same logical page in the resized, idle viewport.
                currentLogical = max(0, min(previous.logical * Double(extent / oldExtent), maxLogical))
                let target = physicalOffset(from: currentLogical)
                applyHostMapping { contentOffset = target }
                dispatchScrollCoalesced(currentLogical)
                return
            }
        }

        if viewportOnly, let previous, pendingPreparedLogicalOffset == nil,
           animator?.isRunning != true {
            if previous.logical > 0 {
                let physicalY = max(-adjustedContentInset.top,
                    min(previous.physical.y, CGFloat(maxLogical) - adjustedContentInset.top))
                #if NATIVELY_SCROLL_DIAGNOSTICS
                diagnoseScroll(.viewportRemap, target: CGPoint(x: contentOffset.x, y: physicalY))
                #endif
                applyHostMapping { contentOffset.y = physicalY }
                currentLogical = currentLogicalOffset()
                dispatchScrollCoalesced(currentLogical)
                return
            }
            currentLogical = 0
        }

        currentLogical = max(0.0, min(currentLogical, maxLogical))
        let offset = physicalOffset(from: currentLogical)
        if contentOffset != offset {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.replay, target: offset)
            #endif
            setContentOffset(offset, animated: false)
        }
    }

    private func preparedBounds() -> (Double, Double) {
        let maximum = maxLogicalOffset()
        let normalMaximum = normalPhysicalMax()
        let extensionRange = max(0.0, maximum - normalMaximum)
        let reversed = scrollDirection == 0
            ? isReverse : (textDirection == 0 ? !isReverse : isReverse)

        // The keyboard range reveals already-materialised trailing content.
        // Admit it only when that physical end is backed. Reverse coordinates
        // shift with the effective extent; partially prepared content stays gated.
        let preparedLower = reversed && preparedScrollMin > 0
            ? preparedScrollMin + extensionRange : preparedScrollMin
        let preparedUpper = reversed
            ? preparedScrollMax + extensionRange
            : (preparedScrollMax >= normalMaximum ? maximum : preparedScrollMax)
        let lower = max(0.0, min(preparedLower, maximum))
        let upper = max(lower, min(preparedUpper, maximum))
        return (lower, upper)
    }

    private func applyPendingPreparedOffsetIfPossible() {
        guard !statusBarScrollToTopActive else { return }
        guard let pending = pendingPreparedLogicalOffset else { return }
        let (lower, upper) = preparedBounds()
        guard pending >= lower && pending <= upper else {
            // Dart prepared a window for an earlier report while the finger
            // moved on (a scrollbar thumb outruns a frame of preparation). The
            // new window can exclude the held viewport, so its rows are gone:
            // keep the destination pending and hold UIKit on the nearest
            // backed offset of this window, as scrollViewDidScroll does.
            let current = currentLogicalOffset()
            guard current < lower || current > upper else { return }
            let safeLogical = max(lower, min(pending, upper))
            currentLogical = safeLogical
            let safeOffset = physicalOffset(from: safeLogical)
            if contentOffset != safeOffset {
                #if NATIVELY_SCROLL_DIAGNOSTICS
                diagnoseScroll(.preparedRehold, target: safeOffset, detail: pending)
                #endif
                applyingPreparedGate = true
                contentOffset = safeOffset
                applyingPreparedGate = false
            }
            return
        }

        pendingPreparedLogicalOffset = nil
        currentLogical = pending
        let target = physicalOffset(from: pending)
        if contentOffset != target {
            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.preparedRelease, target: target, detail: pending)
            #endif
            applyingPreparedGate = true
            contentOffset = target
            applyingPreparedGate = false
        }
    }

    #if canImport(UIKit)
    public override func layoutSubviews() {
        super.layoutSubviews()
        viewportChanged?()
        // UIScrollView may lay out while contentOffset changes during an active
        // native gesture. Reapplying currentLogical on every layout pass can
        // fight the user's physical scroll. Only remap when viewport size
        // changes, which is when logical/physical bounds actually change.
        if bounds.size != lastViewportSize {
            lastViewportSize = bounds.size
            if hostBatchDepth == 0 {
                applyCurrentLogicalOffset()
            }
        }

        // UIKit owns the animation. Preparation follows the physical bounds,
        // including the area underneath translucent navigation chrome. It never
        // moves the viewport or admits the synchronous path for touch scrolling.
        if statusBarScrollToTopActive && hostBatchDepth == 0,
           let prepare = prepareVisibleRange {
            let (start, end) = requiredVisibleInterval()
            currentLogical = currentLogicalOffset()
            dispatchScrollCoalesced(currentLogical, deferred: true)
            _ = prepare(currentLogical, Double(bounds.width), Double(bounds.height), start, end)
            // Replace any older queued sample after the acknowledged layout.
            // Listener delivery stays on the existing coalesced event path.
            currentLogical = currentLogicalOffset()
            dispatchScrollCoalesced(currentLogical, deferred: true)
        }
    }

    public override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        guard pageSnapping != nil else { return super.accessibilityScroll(direction) }
        let extent = viewportExtent()
        guard extent > 0, isScrollEnabled, !isTracking, !isDragging, !isDecelerating else {
            return false
        }

        let vertical = scrollDirection == 0
        let reversed = vertical ? isReverse : (textDirection == 0 ? !isReverse : isReverse)
        let forward = reversed ? -1.0 : 1.0
        let step: Double
        switch direction {
        case .next: step = 1
        case .previous: step = -1
        case .left where !vertical, .up where vertical: step = forward
        case .right where !vertical, .down where vertical: step = -forward
        default: return false
        }

        let position = (currentLogicalOffset() / extent).rounded()
        let lastPage = (maxLogicalOffset() / extent).rounded()
        let page = position + step
        let (lower, upper) = preparedBounds()
        let target = page * extent
        guard page >= 0, page <= lastPage, target >= lower, target <= upper else { return false }

        // The adjacent page is already mounted. Publish the same native offset
        // sample as a regular scroll, then tell assistive technology it moved.
        cancelActiveAnimation(notifyCompletion: true)
        jumpTo(logicalOffset: target, animated: false)
        let index = NumberFormatter.localizedString(from: NSNumber(value: page + 1), number: .decimal)
        let count = NumberFormatter.localizedString(from: NSNumber(value: lastPage + 1), number: .decimal)
        UIAccessibility.post(notification: .pageScrolled, argument: "\(index) / \(count)")
        return true
    }

    /// The full physical bounds at UIKit's current position, including content
    /// beneath translucent chrome, as the ADR-0043 required content interval.
    private func requiredVisibleInterval() -> (Double, Double) {
        let vertical = scrollDirection == 0
        let extent = Double(vertical ? contentSize.height : contentSize.width)
        let position = Double(vertical ? contentOffset.y : contentOffset.x)
        var start = max(0, min(extent, position))
        var end = max(start, min(extent, position + viewportExtent()))
        let reversed = vertical ? isReverse : (textDirection == 0 ? !isReverse : isReverse)
        if reversed {
            (start, end) = (extent - end, extent - start)
        }
        return (start, end)
    }

    private func viewportExtent() -> Double {
        Double(scrollDirection == 0 ? bounds.height : bounds.width)
    }
    #endif

    public func physicalOffset(from logicalOffset: Double) -> CGPoint {
        let maximum = maxLogicalOffset()
        let clamped = max(0.0, min(logicalOffset, maximum))
        let inset = adjustedContentInset
        if scrollDirection == 0 {
            let y = (isReverse ? maximum - clamped : clamped) - Double(inset.top)
            return CGPoint(x: -inset.left, y: CGFloat(y))
        }

        let reversed = textDirection == 0 ? !isReverse : isReverse
        let x = (reversed ? maximum - clamped : clamped) - Double(inset.left)
        return CGPoint(x: CGFloat(x), y: -inset.top)
    }

    public func currentLogicalOffset() -> Double {
        let maximum = maxLogicalOffset()
        let position = scrollDirection == 0
            ? Double(contentOffset.y + adjustedContentInset.top)
            : Double(contentOffset.x + adjustedContentInset.left)
        let clamped = max(0.0, min(position, maximum))
        let reversed = scrollDirection == 0
            ? isReverse : (textDirection == 0 ? !isReverse : isReverse)
        return reversed ? maximum - clamped : clamped
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // If UIKit reports scrolling first, the previous insets are still
        // available here. Preserve the bottom anchor in either callback order.
        if restoreEndPositionAfterTopInsetAdjustment() { return }
        #if NATIVELY_SCROLL_DIAGNOSTICS
        diagnoseScrollSample()
        #endif
        viewportChanged?()
        if applyingPreparedGate || applyingHostMapping { return }

        let requested = currentLogicalOffset()
        if suppressEnsureVisibleScrollDispatch {
            currentLogical = requested
            return
        }
        var (lower, upper) = preparedBounds()
        // Tracked relocation (ADR-0043, 2026-11-17 amendment). UIKit owns the
        // touch and has already moved the viewport at least one viewport extent
        // past the prepared window in a single callback, which finger drags never
        // do (scroll-indicator drags do). Ask Dart to prepare the rows at UIKit's
        // position now instead of holding UIKit back. Only Complete with the
        // position inside the new prepared window is adopted; every other result
        // keeps the prepared-window protection below unchanged.
        if !statusBarScrollToTopActive && hostBatchDepth == 0, isTracking,
           requested < lower || requested > upper,
           abs(requested - currentLogical) >= viewportExtent(),
           let prepare = prepareVisibleRange {
            let (start, end) = requiredVisibleInterval()
            pendingPreparedLogicalOffset = nil
            currentLogical = requested
            dispatchScrollCoalesced(requested, deferred: true)

            let result = prepare(requested, Double(bounds.width), Double(bounds.height), start, end)

            #if NATIVELY_SCROLL_DIAGNOSTICS
            diagnoseScroll(.prepareResult, detail: Double(result))
            #endif
            let position = currentLogicalOffset()
            (lower, upper) = preparedBounds()
            if result == 0 && position >= lower && position <= upper {
                currentLogical = position
                dispatchScrollCoalesced(position)
                return
            }
        }

        (lower, upper) = preparedBounds()
        if !statusBarScrollToTopActive && hostBatchDepth == 0 && (requested < lower || requested > upper) {
            // The physical viewport has outrun the children committed by Dart.
            // Keep UIKit on the nearest fully-backed offset, but report the real
            // requested destination. Dart prepares that destination on the next
            // platform-frame flush; endHostBatchUpdate then releases it.
            pendingPreparedLogicalOffset = requested
            let safeLogical = max(lower, min(requested, upper))
            currentLogical = safeLogical
            let safeOffset = physicalOffset(from: safeLogical)
            if contentOffset != safeOffset {
                // Apply the prepared-range hold by assigning contentOffset.
                // The host tests verify that this avoids the explicit
                // setContentOffset(_:animated:) call during a simulated drag.
                #if NATIVELY_SCROLL_DIAGNOSTICS
                diagnoseScroll(.preparedHold, target: safeOffset, detail: requested)
                #endif
                applyingPreparedGate = true
                contentOffset = safeOffset
                applyingPreparedGate = false
            }
            dispatchScrollCoalesced(requested)
            return
        }

        pendingPreparedLogicalOffset = nil
        currentLogical = requested
        if !suppressEnsureVisibleScrollDispatch {
            dispatchScrollCoalesced(requested)
        }
    }

    private func restoreEndPositionAfterTopInsetAdjustment() -> Bool {
        guard scrollDirection == 0, isReverse || keepsEndVisible,
              contentInsetAdjustmentBehavior == .automatic,
              !applyingHostMapping, !applyingPreparedGate, hostBatchDepth == 0,
              !isTracking, !isDragging, !isDecelerating, !statusBarScrollToTopActive,
              animator?.isRunning != true, !ensureVisibleAnimationActive,
              pendingPreparedLogicalOffset == nil, pendingCorrectionTarget == nil,
              viewportGeometry == nil else { return false }

        let insets = adjustedContentInset
        let prior = settledAdjustedInsets
        let topChange = insets.top - prior.top
        guard topChange != 0, insets.bottom == prior.bottom,
              insets.left == prior.left, insets.right == prior.right else { return false }

        if !isReverse {
            // The AppBar inset can arrive after the opening jump. UIKit keeps
            // the old logical position by shifting the offset by -topChange.
            // Only follow a previously reached end, never a new native position.
            let priorY = CGFloat(currentLogical) - prior.top
            guard abs(contentOffset.y + topChange - priorY) <= 0.5 else { return false }
            let previous = GeometrySnapshot(
                viewport: bounds.size, content: contentSize, insets: prior,
                axis: scrollDirection, reverse: isReverse, direction: textDirection,
                keyboardRange: keyboardExtraEndRange, physical: CGPoint(x: contentOffset.x, y: priorY),
                logical: currentLogical)
            return followEndIfNeeded(previous)
        }

        let target = physicalOffset(from: currentLogical)
        // Only undo UIKit's observed top-inset compensation. Other native
        // offset changes and boundary clamps still use the ordinary path.
        guard abs(contentOffset.y + topChange - target.y) <= 0.5,
              abs(contentOffset.y - target.y) > 0.5 else { return false }

        let (lower, upper) = preparedBounds()
        guard currentLogical >= lower, currentLogical <= upper else { return false }

        applyHostMapping { contentOffset.y = target.y }
        return true
    }
}

/// Keeps UIKit's refresh control on the exact retained native scroll.
final class NativelyRefreshViewport: UIView {
    private let indicator = UIRefreshControl()
    private weak var scroll: NativelyScrollView?
    private var requested = false

    var onRequest: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        indicator.addTarget(self, action: #selector(requestRefresh), for: .valueChanged)
    }

    required init?(coder: NSCoder) { return nil }

    func attach(_ scroll: NativelyScrollView) {
        self.scroll = scroll
        scroll.refreshControl = indicator
        applyRefreshing(requested)
    }

    func detach() {
        indicator.endRefreshing()
        if scroll?.refreshControl === indicator { scroll?.refreshControl = nil }
        scroll = nil
    }

    func applyRefreshing(_ active: Bool) {
        requested = active
        guard let scroll else { return }
        if active && !indicator.isRefreshing {
            let restingTop = -scroll.adjustedContentInset.top
            indicator.beginRefreshing()
            // Reveal the attached control at the top without interrupting
            // an active native gesture or moving unrelated scrolled content.
            if !scroll.isTracking && !scroll.isDragging && !scroll.isDecelerating,
               abs(scroll.contentOffset.y - restingTop) < 0.5 {
                let height = indicator.bounds.height
                if height > 0 {
                    let reveal = CGPoint(x: scroll.contentOffset.x, y: restingTop - height)
                    scroll.setContentOffset(reveal, animated: true)
                }
            }
        } else if !active && indicator.isRefreshing {
            indicator.endRefreshing()
        }
    }

    @objc private func requestRefresh() {
        guard !requested else { return }
        guard let onRequest else { indicator.endRefreshing(); return }
        requested = true
        onRequest()
    }
}
#endif

@_cdecl("natively_ios_refresh_indicator_abi_version")
public func natively_ios_refresh_indicator_abi_version() -> UInt32 {
    #if canImport(UIKit)
    return 1
    #else
    return 0
    #endif
}

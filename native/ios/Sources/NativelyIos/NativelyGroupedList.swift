#if canImport(UIKit)
import CoreFoundation
import UIKit
import UIKit.UIGestureRecognizerSubclass

struct NativelyGroupedListConfiguration {
    struct Symbol: Equatable {
        let name: String
        let tint: NativelyColor?

        var image: UIImage? { UIImage(systemName: name) }
    }

    struct Row: Equatable {
        let id: UInt32
        let title: String?
        let subtitle: String?
        let titleLabel: String?
        let subtitleLabel: String?
        let leading: Symbol?
        let trailing: Symbol?
        let trailingLabel: String?
        let hasAction: Bool
        let enabled: Bool
        let trailingEnabled: Bool
        let style: RowStyle?
        var leadingSize: CGSize? = nil
        var trailingSize: CGSize? = nil

        var hasTaggedSlots: Bool { leadingSize != nil || trailingSize != nil }
    }

    struct RowStyle: Equatable {
        struct Text: Equatable {
            let color: NativelyColor?
            let size: Double?
            let weight: UInt16?
            let italic: Bool?
            let family: String?
        }

        let title: Text?
        let subtitle: Text?
        let padding: Double?
        let minimumHeight: Double?
        let headline: Bool
        let hideSeparator: Bool
        let subtitleSpacing: Double?
    }

    struct Section: Equatable {
        let id: UInt32
        let header: String?
        let footer: String?
        let rows: [Row]
    }

    let rtl: Bool
    let sections: [Section]
    let hideSeparators: Bool

    static func decode(_ encoded: String) -> Self? {
        let data = Data(encoded.utf8)
        guard data.count <= 65535,
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [Any],
              envelope.count >= 3,
              let version = integer(envelope[0]),
              (version == 1 && envelope.count == 3 ||
               version == 2 && envelope.count == 4 && boolean(envelope[3]) == true),
              let rtl = boolean(envelope[1]),
              let groups = envelope[2] as? [[Any]] else { return nil }

        var sectionIDs = Set<UInt32>()
        var rowIDs = Set<UInt32>()
        var sections = [Section]()
        sections.reserveCapacity(groups.count)
        for group in groups {
            guard group.count == 4, let id = identifier(group[0]),
                  sectionIDs.insert(id).inserted,
                  isOptionalString(group[1]), isOptionalString(group[2]),
                  let records = group[3] as? [[Any]] else { return nil }
            var rows = [Row]()
            rows.reserveCapacity(records.count)
            for record in records {
                guard record.count == 2, let rowID = identifier(record[0]),
                      rowIDs.insert(rowID).inserted, let fields = record[1] as? [Any],
                      let row = decodeRow(fields, id: rowID, rtl: rtl, grouped: true) else { return nil }
                rows.append(row)
            }
            sections.append(Section(id: id, header: group[1] as? String,
                footer: group[2] as? String, rows: rows))
        }
        return Self(rtl: rtl, sections: sections, hideSeparators: version == 2)
    }

    static func decodeStandalone(_ encoded: String) -> NativelyStandaloneListTile.Configuration? {
        let data = Data(encoded.utf8)
        guard data.count <= 32768,
              var fields = try? JSONSerialization.jsonObject(with: data) as? [Any],
              fields.count >= 13, let direction = integer(fields[1]), (0...1).contains(direction)
        else { return nil }

        var leadingSize: CGSize?
        if integer(fields[0]) == 3 {
            guard fields.count == 15, fields[7] is NSNull,
                  let width = dimension(fields[13]), let height = dimension(fields[14])
            else { return nil }
            leadingSize = CGSize(width: width, height: height)
            fields.removeLast(2)
            fields[0] = 1
        } else if integer(fields[0]) == 4, fields.count == 15, !(fields[13] is NSNull) {
            guard fields[7] is NSNull, let dimensions = fields[13] as? [Any], dimensions.count == 2,
                  let width = dimension(dimensions[0]), let height = dimension(dimensions[1]) else { return nil }
            leadingSize = CGSize(width: width, height: height)
        }
        guard let row = decodeRow(fields, id: 1, rtl: direction == 0, grouped: false) else { return nil }
        return NativelyStandaloneListTile.Configuration(row: row, rtl: direction == 0,
            leadingSize: leadingSize ?? row.leadingSize)
    }

    private static func dimension(_ value: Any) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              (0...65535).contains(number.doubleValue) else { return nil }
        return number.doubleValue
    }

    private static func slotSize(_ value: Any) -> CGSize? {
        guard let pair = value as? [Any], pair.count == 2,
              let width = dimension(pair[0]), let height = dimension(pair[1]) else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func decodeRow(_ fields: [Any], id: UInt32, rtl: Bool, grouped: Bool) -> Row? {
        guard !fields.isEmpty, let version = integer(fields[0]),
              (version == 1 && fields.count == 13 || version == 4 && fields.count == 15 ||
               version == 5 && fields.count == 16),
              integer(fields[1]) == (rtl ? 0 : 1), integer(fields[2]) == 0,
              [3, 4, 5, 6, 9].allSatisfy({ isOptionalString(fields[$0]) }),
              let hasAction = boolean(fields[10]), let enabled = boolean(fields[11]),
              let trailingEnabled = boolean(fields[12]) else { return nil }
        var style: RowStyle?
        let styleRecord: Any = version == 5 ? fields[15] : version == 4 ? fields[14] : NSNull()
        if version == 4 && (styleRecord is NSNull || grouped && !(fields[13] is NSNull)) { return nil }
        style = decodeStyle(styleRecord)
        guard styleRecord is NSNull || style != nil, !grouped || style?.hideSeparator != true else { return nil }

        var leadingSize: CGSize?
        var trailingSize: CGSize?
        if version == 5 {
            leadingSize = slotSize(fields[13])
            trailingSize = slotSize(fields[14])
            guard fields[13] is NSNull || leadingSize != nil,
                  fields[14] is NSNull || trailingSize != nil,
                  leadingSize != nil || trailingSize != nil,
                  !grouped || (leadingSize ?? .zero) == .zero && (trailingSize ?? .zero) == .zero,
                  leadingSize == nil || fields[7] is NSNull,
                  trailingSize == nil || fields[8] is NSNull && fields[9] is NSNull && !trailingEnabled
            else { return nil }
        }
        let title = fields[3] as? String
        let subtitle = fields[4] as? String
        let titleLabel = fields[5] as? String
        let subtitleLabel = fields[6] as? String
        let leading = symbol(fields[7])
        let trailing = symbol(fields[8])
        let trailingLabel = fields[9] as? String
        guard (title != nil || titleLabel == nil), (subtitle != nil || subtitleLabel == nil),
              (leading != nil || fields[7] is NSNull), (trailing != nil || fields[8] is NSNull),
              trailingLabel == nil || trailing != nil && trailing?.tint == nil &&
                  trailingLabel?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
              !trailingEnabled || trailingLabel != nil,
              title != nil || style?.title == nil, subtitle != nil || style?.subtitle == nil else { return nil }
        return Row(id: id, title: title, subtitle: subtitle, titleLabel: titleLabel, subtitleLabel: subtitleLabel,
            leading: leading, trailing: trailing, trailingLabel: trailingLabel,
            hasAction: hasAction, enabled: enabled, trailingEnabled: trailingEnabled, style: style,
            leadingSize: leadingSize, trailingSize: trailingSize)
    }

    private static func decodeStyle(_ value: Any) -> RowStyle? {
        guard let fields = value as? [Any], fields.count == 7,
              let headline = boolean(fields[4]), let hide = boolean(fields[5]) else { return nil }
        let title = decodeTextStyle(fields[0])
        let subtitle = decodeTextStyle(fields[1])
        let padding = dimension(fields[2])
        let minimum = dimension(fields[3])
        let spacing = dimension(fields[6])
        guard (fields[0] is NSNull || title != nil), (fields[1] is NSNull || subtitle != nil),
              (fields[2] is NSNull || padding != nil), (fields[3] is NSNull || minimum != nil),
              fields[6] is NSNull || spacing != nil,
              title != nil || subtitle != nil || padding != nil || minimum != nil || headline || hide || spacing != nil
        else { return nil }
        return RowStyle(title: title, subtitle: subtitle, padding: padding, minimumHeight: minimum,
            headline: headline, hideSeparator: hide, subtitleSpacing: spacing)
    }

    private static func decodeTextStyle(_ value: Any) -> RowStyle.Text? {
        guard let fields = value as? [Any], fields.count == 5,
              !fields.allSatisfy({ $0 is NSNull }) else { return nil }
        let color = try? NativelyColor.decodeRecord(fields[0])
        let size = dimension(fields[1])
        let weight = integer(fields[2]).flatMap(UInt16.init(exactly:))
        let italic = boolean(fields[3])
        let family = fields[4] as? String
        guard fields[0] is NSNull || color != nil,
              fields[1] is NSNull || (size ?? 0) > 0,
              fields[2] is NSNull || weight.map({ (100...900).contains($0) && $0 % 100 == 0 }) == true,
              fields[3] is NSNull || italic != nil,
              fields[4] is NSNull || family.map({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.utf8.count <= 512
              }) == true else { return nil }
        return RowStyle.Text(color: color, size: size, weight: weight, italic: italic, family: family)
    }

    private static func identifier(_ value: Any) -> UInt32? {
        guard let number = integer(value), number > 0 else { return nil }
        return UInt32(exactly: number)
    }

    private static func integer(_ value: Any) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            return nil
        }
        return Int(exactly: number.doubleValue)
    }

    private static func boolean(_ value: Any) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
            return nil
        }
        return number.boolValue
    }

    private static func isOptionalString(_ value: Any) -> Bool {
        value is NSNull || value is String
    }

    private static func symbol(_ value: Any) -> Symbol? {
        guard let resource = value as? [Any], (2...3).contains(resource.count), integer(resource[0]) == 1,
              let name = resource[1] as? String, !name.isEmpty, name.utf8.count <= 512,
              UIImage(systemName: name) != nil else { return nil }
        if resource.count == 2 { return Symbol(name: name, tint: nil) }
        guard let tint = try? NativelyColor.decodeRecord(resource[2]) else { return nil }
        return Symbol(name: name, tint: tint)
    }
}

private extension NativelyGroupedListConfiguration.Row {
    func content(_ base: UIListContentConfiguration, traits: UITraitCollection) -> UIListContentConfiguration {
        var result = base
        result.text = title
        result.secondaryText = subtitle
        result.image = leading?.image
        if let tint = leading?.tint {
            result.imageProperties.tintColor = NativelyTextStyleResolver.resolveColor(tint)
        }
        if let style {
            if style.headline {
                result.textProperties.font = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: traits)
            }
            style.title?.apply(to: &result.textProperties, traits: traits)
            style.subtitle?.apply(to: &result.secondaryTextProperties, traits: traits)
            if let spacing = style.subtitleSpacing { result.textToSecondaryTextVerticalPadding = spacing }
            if let padding = style.padding {
                result.directionalLayoutMargins.top = padding
                result.directionalLayoutMargins.bottom = padding
            }
        }
        return result
    }
}

private extension NativelyGroupedListConfiguration.RowStyle.Text {
    func apply(to properties: inout UIListContentConfiguration.TextProperties, traits: UITraitCollection) {
        if let color { properties.color = NativelyTextStyleResolver.resolveColor(color) }
        let base = properties.font
        let pointSize = size.map { UIFontMetrics.default.scaledValue(for: $0, compatibleWith: traits) } ?? base.pointSize
        guard family != nil || weight != nil || italic != nil else {
            if size != nil { properties.font = base.withSize(pointSize) }
            return
        }
        let descriptorTraits = base.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        let nativeWeight = (descriptorTraits?[.weight] as? NSNumber)?.doubleValue ?? 0
        let weights: [UInt16] = [100, 200, 300, 400, 500, 600, 700, 800, 900]
        let resolvedWeight = weight ?? weights.min {
            abs(NativelyTextStyleResolver.resolveFontWeight($0).rawValue - nativeWeight) <
            abs(NativelyTextStyleResolver.resolveFontWeight($1).rawValue - nativeWeight)
        } ?? 400
        let isItalic = italic ?? base.fontDescriptor.symbolicTraits.contains(.traitItalic)
        properties.font = NativelyTextStyleResolver.resolveFont(fontFamily: family,
            fontSize: pointSize, fontWeight: resolvedWeight, fontStyle: isItalic ? 1 : 0)
    }
}

/// The table is the sole physical owner for this list; its data source reads
/// only descriptors already installed on the UI thread.
final class NativelyGroupedList: UITableView, UITableViewDelegate, NativelyInsetOwner {
    var defaultAdjustment: UIScrollView.ContentInsetAdjustmentBehavior = .never
    var requestedAdjustment: UIScrollView.ContentInsetAdjustmentBehavior?

    enum Action: UInt8 {
        case row, accessory
    }

    private var modelRows: [UInt32: NativelyGroupedListConfiguration.Row] = [:]
    private var modelSections: [UInt32: NativelyGroupedListConfiguration.Section] = [:]
    private(set) var configuration: NativelyGroupedListConfiguration?
    private var hostedBands: [Int: GroupedOrdinaryBand] = [:]
    private var hostedSlots: [UInt32: [Int: OrdinaryAnchor]] = [:]
    private let slotFrame = NativelyRuntimeFrameScheduler()
    private var reportedSlots: [UInt32]?
    private struct Move {
        let offset: Double
        let animated: Bool
        let durationMicros: UInt32
        let curveID: UInt8
    }
    private var waitingMove: Move?
    var onDemand: (([UInt8]) -> Void)? {
        didSet {
            reportedSlots = nil
            if onDemand == nil { slotFrame.cancel() }
            setNeedsLayout()
        }
    }
    var onAction: ((UInt32, Action) -> Void)?
    var onMetrics: ((Double, Double) -> Void)? {
        didSet {
            reportedMetrics = nil
            if onMetrics == nil {
                waitingMove = nil
                animator.cancel()
                cancelDeferredCompletion()
                metricsFrame.cancel()
            } else {
                setNeedsLayout()
            }
        }
    }
    var onAnimationEnd: ((Double) -> Void)?

    private let metricsFrame = NativelyRuntimeFrameScheduler()
    private var reportedMetrics: (offset: Double, maximum: Double)?
    private var deferredCompletion: DispatchWorkItem?
    private lazy var nativeSeparatorStyle = separatorStyle
    private lazy var nativeCanvasColor = backgroundColor

    private lazy var animator = NativelyScrollAnimator(applyOffset: { [weak self] offset in
        guard let self else { return false }
        let bounds = self.physicalScrollRange
        self.setContentOffset(CGPoint(x: offset.x, y: min(max(offset.y, bounds.lowerBound), bounds.upperBound)),
            animated: false)
        return true
    }, finish: { [weak self] in self?.completeAnimation() })

    private lazy var source = GroupedListDataSource(tableView: self) { [weak self] table, path, id in
        guard let self, let row = self.modelRows[id] else { return nil }
        let cell = table.dequeueReusableCell(withIdentifier: "row", for: path) as! GroupedListCell
        let slots = self.hostedSlots[id] ?? [:]
        cell.configure(row, leading: slots[0], trailing: slots[1],
                       semanticDirection: self.semanticContentAttribute) { [weak self, weak cell] in
            guard let cell else { return }
            self?.activateAccessory(in: cell, id: id)
        }
        return cell
    }

    init() {
        super.init(frame: .zero, style: .insetGrouped)
        rowHeight = UITableView.automaticDimension
        contentInsetAdjustmentBehavior = .never
        register(GroupedListCell.self, forCellReuseIdentifier: "row")
        delegate = self
        addGestureRecognizer(NativelyScrollTouchObserver { [weak self] in
            guard let self else { return }
            let wasAwaiting = self.waitingMove?.animated == true
            self.waitingMove = nil
            if self.animator.cancel() || wasAwaiting { self.completeAnimation() }
        })
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    var isRouteContentScrollView = false
    private(set) var usesAutomaticSystemInsets = false

    func setIndicatorBottomInset(_ amount: CGFloat) {
        guard verticalScrollIndicatorInsets.bottom != amount else { return }
        verticalScrollIndicatorInsets.bottom = amount
    }

    func setAutomaticSystemInsets(_ enabled: Bool) {
        usesAutomaticSystemInsets = enabled
        applyDefaultAdjustment(enabled ? .always : .never)
    }

    func setCanvasColor(_ color: UIColor?) {
        let inheritedCanvas = nativeCanvasColor
        backgroundColor = color ?? inheritedCanvas
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scheduleMetrics()
        scheduleSlotDemand()
    }

    private var physicalScrollRange: ClosedRange<CGFloat> {
        let top = -adjustedContentInset.top
        let bottom = contentSize.height - bounds.height + adjustedContentInset.bottom
        return top...max(top, bottom)
    }

    func move(to offset: Double, animated: Bool, durationMicros: UInt32, curveId: UInt8) {
        animator.cancel()
        cancelDeferredCompletion()
        reportedMetrics = nil
        waitingMove = Move(offset: offset, animated: animated, durationMicros: durationMicros, curveID: curveId)
        applyReadyMove()
    }

    private func target(of move: Move) -> CGPoint {
        let range = physicalScrollRange
        return CGPoint(x: contentOffset.x, y: min(range.lowerBound + CGFloat(move.offset), range.upperBound))
    }

    private func applyReadyMove() {
        guard let move = waitingMove else { return }
        // The current mutation may also replace the table's rows or frame.
        // UIKit settles their metrics before clamping this explicit request.
        layoutIfNeeded()
        let target = target(of: move)
        if !requiredSlots(at: target, nearby: false).allSatisfy(isSlotRowReady) {
            scheduleSlotDemand()
            return
        }
        waitingMove = nil
        if move.animated && move.durationMicros > 0 && contentOffset != target {
            animator.start(from: contentOffset, to: target, durationMicros: move.durationMicros, curveId: move.curveID)
        } else {
            setContentOffset(target, animated: false)
            if move.animated {
                // A no-distance move still completes after its native batch
                // is acknowledged, even if UIKit produces no display tick.
                let completion = DispatchWorkItem { [weak self] in self?.completeAnimation() }
                deferredCompletion = completion
                DispatchQueue.main.async(execute: completion)
            }
        }
        scheduleMetrics()
    }

    private func requiredSlots(at origin: CGPoint, nearby: Bool) -> [UInt32] {
        var area = CGRect(origin: origin, size: bounds.size)
        if nearby { area = area.insetBy(dx: 0, dy: -area.height * 0.25) }
        return (indexPathsForRows(in: area) ?? []).compactMap { path in
            guard let id = source.itemIdentifier(for: path), modelRows[id]?.hasTaggedSlots == true else {
                return nil
            }
            return id
        }
    }

    private func isSlotRowReady(_ id: UInt32) -> Bool {
        guard let row = modelRows[id] else { return true }
        let slots = hostedSlots[id]
        return (row.leadingSize == nil || slots?[0] != nil) &&
            (row.trailingSize == nil || slots?[1] != nil)
    }

    private func scheduleSlotDemand() {
        guard onDemand != nil, bounds.width > 0, bounds.height > 0 else { return }
        slotFrame.request { [weak self] _ in self?.reportSlotDemand() }
    }

    private func reportSlotDemand() {
        var needed = requiredSlots(at: contentOffset, nearby: true)
        if let move = waitingMove { needed += requiredSlots(at: target(of: move), nearby: false) }
        for (id, slots) in hostedSlots where slots.values.contains(where: { hasResponder($0.view) }) {
            needed.append(id)
        }
        let ids = Set(needed.prefix(96)).sorted()
        guard ids != reportedSlots else { return }
        reportedSlots = ids
        var bytes: [UInt8] = [1, 0, UInt8(ids.count), 0]
        for id in ids {
            var value = id.littleEndian
            withUnsafeBytes(of: &value) { bytes.append(contentsOf: $0) }
        }
        onDemand?(bytes)
    }

    private func hasResponder(_ view: UIView) -> Bool {
        view.isFirstResponder || view.subviews.contains(where: hasResponder)
    }

    struct OrdinaryAnchor: Equatable {
        let view: UIView
        let frame: CGRect
    }

    func publishBands(_ records: [Int: [OrdinaryAnchor]],
                      slots: [UInt32: [Int: OrdinaryAnchor]] = [:],
                      configuration replacement: NativelyGroupedListConfiguration?) {
        let previous = hostedBands
        let previousSlots = hostedSlots
        let changedSlots = Set(previousSlots.keys).union(slots.keys).filter { previousSlots[$0] != slots[$0] }
        hostedSlots = slots
        let changed = Set(previous.keys) != Set(records.keys) ||
            records.contains { slot, anchors in previous[slot]?.anchors != anchors }
        guard changed || replacement != nil || !changedSlots.isEmpty else { return }

        if changed { keepRelocatingAnchorsInWindow(from: previous, to: records) }

        var next: [Int: GroupedOrdinaryBand] = [:]
        var middleHeightChanged = false
        for (slot, anchors) in records {
            let band = previous[slot] ?? GroupedOrdinaryBand(supplementary: slot > 1)
            if band.prepare(anchors) && slot > 1 { middleHeightChanged = true }
            next[slot] = band
        }
        middleHeightChanged = middleHeightChanged || previous.keys.contains { $0 > 1 && next[$0] == nil }
        hostedBands = next

        let header = next[0].flatMap { $0.content.bounds.height > 0 ? $0.content : nil }
        let footer = next[1].flatMap { $0.content.bounds.height > 0 ? $0.content : nil }
        if tableHeaderView !== header || next[0]?.heightChanged == true { tableHeaderView = header }
        if tableFooterView !== footer || next[1]?.heightChanged == true { tableFooterView = footer }

        if let replacement {
            configure(replacement, refreshedSlots: Set(changedSlots))
        } else {
            if !changedSlots.isEmpty {
                var snapshot = source.snapshot()
                snapshot.reconfigureItems(changedSlots.filter { snapshot.indexOfItem($0) != nil })
                source.apply(snapshot, animatingDifferences: false)
            }
            if middleHeightChanged && window != nil {
                UIView.performWithoutAnimation { beginUpdates(); endUpdates() }
            }
        }

        if changed {
            if window != nil { layoutIfNeeded() }
            for band in next.values { band.install() }
            setNeedsLayout()
        }
        applyReadyMove()
        scheduleSlotDemand()
    }

    private func keepRelocatingAnchorsInWindow(from previous: [Int: GroupedOrdinaryBand],
                                               to upcoming: [Int: [OrdinaryAnchor]]) {
        guard let window, let stagingParent = superview else { return }
        let oldSlots = Dictionary(uniqueKeysWithValues: previous.flatMap { slot, band in
            band.anchors.map { (ObjectIdentifier($0.view), slot) }
        })
        for (slot, anchors) in upcoming {
            for anchor in anchors where anchor.view.window === window {
                guard let old = oldSlots[ObjectIdentifier(anchor.view)], old != slot else { continue }

                // Keep a canonical view in the same UIKit window while its
                // supplementary owner is replaced during this committed batch.
                let currentFrame = anchor.view.convert(anchor.view.bounds, to: stagingParent)
                stagingParent.addSubview(anchor.view)
                anchor.view.frame = currentFrame
            }
        }
    }

    private func ordinaryHeader(in section: Int) -> GroupedOrdinaryBand? {
        guard let sectionID = source.sectionIdentifier(for: section) else { return nil }
        return hostedBands[Int(sectionID) + 1]
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        ordinaryHeader(in: section)?.header
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        ordinaryHeader(in: section)?.content.bounds.height ?? UITableView.automaticDimension
    }

    func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        ordinaryHeader(in: section) == nil ? UITableView.automaticDimension : 0
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        scheduleMetrics()
        scheduleSlotDemand()
    }

    private func cancelDeferredCompletion() {
        deferredCompletion?.cancel()
        deferredCompletion = nil
    }

    private func completeAnimation() {
        deferredCompletion = nil
        metricsFrame.cancel()
        let metrics = scrollMetrics
        publishMetrics(metrics)
        onAnimationEnd?(metrics.offset)
    }

    private var scrollMetrics: (offset: Double, maximum: Double) {
        let range = physicalScrollRange
        let maximum = Double(range.upperBound - range.lowerBound)
        let offset = min(max(0, Double(contentOffset.y - range.lowerBound)), maximum)
        return (offset, maximum)
    }

    private func scheduleMetrics() {
        guard onMetrics != nil, bounds.width > 0, bounds.height > 0 else { return }
        metricsFrame.request { [weak self] _ in
            guard let self else { return }
            self.publishMetrics(self.scrollMetrics)
        }
    }

    private func publishMetrics(_ metrics: (offset: Double, maximum: Double)) {
        if reportedMetrics?.offset != metrics.offset || reportedMetrics?.maximum != metrics.maximum {
            reportedMetrics = metrics
            onMetrics?(metrics.offset, metrics.maximum)
        }
    }

    private func activateAccessory(in cell: UITableViewCell, id: UInt32) {
        guard let path = indexPath(for: cell), source.itemIdentifier(for: path) == id,
              modelRows[id]?.trailingEnabled == true else { return }
        onAction?(id, .accessory)
    }

    func configure(_ input: NativelyGroupedListConfiguration, refreshedSlots: Set<UInt32> = []) {
        let previousSeparatorPolicy = configuration?.hideSeparators ?? false
        let directionChanged = configuration.map { $0.rtl != input.rtl } ?? false
        configuration = input
        semanticContentAttribute = input.rtl ? .forceRightToLeft : .forceLeftToRight
        if input.hideSeparators != previousSeparatorPolicy {
            let defaultStyle = nativeSeparatorStyle
            separatorStyle = input.hideSeparators ? .none : defaultStyle
        }
        let oldRows = modelRows
        let oldSections = modelSections
        var snapshot = NSDiffableDataSourceSnapshot<UInt32, UInt32>()
        var changedSections: [UInt32] = []
        var changedRows: [UInt32] = []
        var nextRows: [UInt32: NativelyGroupedListConfiguration.Row] = [:]
        var nextSections: [UInt32: NativelyGroupedListConfiguration.Section] = [:]

        for section in input.sections {
            snapshot.appendSections([section.id])
            snapshot.appendItems(section.rows.map(\.id), toSection: section.id)
            nextSections[section.id] = section
            let labelsChanged = oldSections[section.id].map {
                $0.header != section.header || $0.footer != section.footer
            } ?? false
            if labelsChanged { changedSections.append(section.id) }

            for row in section.rows {
                nextRows[row.id] = row
                if !labelsChanged, let oldRow = oldRows[row.id],
                   oldRow != row || refreshedSlots.contains(row.id) || directionChanged && row.hasTaggedSlots {
                    changedRows.append(row.id)
                }
            }
        }

        modelRows = nextRows
        modelSections = nextSections
        source.labels = nextSections.mapValues { ($0.header, $0.footer) }
        snapshot.reloadSections(changedSections)
        snapshot.reconfigureItems(changedRows)
        source.apply(snapshot, animatingDifferences: false)
        setNeedsLayout()
    }

    func tableView(_ tableView: UITableView, willSelectRowAt indexPath: IndexPath) -> IndexPath? {
        guard let id = source.itemIdentifier(for: indexPath),
              let row = modelRows[id], row.enabled, row.hasAction else { return nil }
        return indexPath
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard let id = source.itemIdentifier(for: indexPath),
              let row = modelRows[id], row.enabled, row.hasAction else { return }
        deselectRow(at: indexPath, animated: false)
        onAction?(id, .row)
    }
}

/// Reports touch-down without claiming the gesture from the table or accessory.
final class NativelyScrollTouchObserver: UIGestureRecognizer {
    private let onTouch: () -> Void

    init(_ onTouch: @escaping () -> Void) {
        self.onTouch = onTouch
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouch()
        state = .failed
    }
}

private final class GroupedOrdinaryBand {
    let content: UIView
    let header: GroupedOrdinaryHeader?
    private(set) var anchors: [NativelyGroupedList.OrdinaryAnchor] = []
    private(set) var heightChanged = false

    init(supplementary: Bool) {
        content = UIView()
        header = supplementary ? GroupedOrdinaryHeader(content: content) : nil
    }

    @discardableResult
    func prepare(_ next: [NativelyGroupedList.OrdinaryAnchor]) -> Bool {
        let first = next.first?.frame.minY ?? 0
        let height = (next.last?.frame.maxY ?? first) - first
        let width = next.map { $0.frame.maxX }.max() ?? 0
        heightChanged = content.bounds.height != height
        anchors = next
        content.frame.size = CGSize(width: width, height: height)
        return heightChanged
    }

    func install() {
        let top = anchors.first?.frame.minY ?? 0
        for anchor in anchors {
            if anchor.view.superview !== content { content.addSubview(anchor.view) }
            anchor.view.frame = anchor.frame.offsetBy(dx: 0, dy: -top)
        }
        if let header {
            // Expose the canonical children in authored order inside this section.
            header.accessibilityElements = anchors.map(\.view)
        }
    }
}

/// A custom native section header. The stock label content view remains
/// unused so the authored control occupies the header's full public bounds.
private final class GroupedOrdinaryHeader: UITableViewHeaderFooterView {
    private let band: UIView

    init(content: UIView) {
        band = content
        super.init(reuseIdentifier: nil)
        isAccessibilityElement = false
        addSubview(content)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if band.frame != bounds { band.frame = bounds }
    }
}

private final class GroupedListDataSource: UITableViewDiffableDataSource<UInt32, UInt32> {
    var labels: [UInt32: (header: String?, footer: String?)] = [:]

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sectionIdentifier(for: section).flatMap { labels[$0]?.header }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        sectionIdentifier(for: section).flatMap { labels[$0]?.footer }
    }
}

private final class GroupedListCell: UITableViewCell {
    private var accessoryAction: (() -> Void)?
    private var minimumRowHeight: CGFloat = 0
    private var composedContent: GroupedCellLeadingContent?
    private let trailingHost = UIView()
    private lazy var actionButton: UIButton = {
        let button = UIButton(configuration: .plain())
        button.addAction(UIAction { [weak self] _ in self?.accessoryAction?() }, for: .primaryActionTriggered)
        return button
    }()
    private lazy var decoration = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: .subtitle, reuseIdentifier: reuseIdentifier)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func systemLayoutSizeFitting(_ targetSize: CGSize,
        withHorizontalFittingPriority horizontal: UILayoutPriority,
        verticalFittingPriority vertical: UILayoutPriority) -> CGSize {
        var size = super.systemLayoutSizeFitting(targetSize, withHorizontalFittingPriority: horizontal,
            verticalFittingPriority: vertical)
        if vertical != .required { size.height = max(size.height, minimumRowHeight) }
        return size
    }

    func configure(_ row: NativelyGroupedListConfiguration.Row,
                   leading: NativelyGroupedList.OrdinaryAnchor?,
                   trailing: NativelyGroupedList.OrdinaryAnchor?,
                   semanticDirection: UISemanticContentAttribute,
                   accessoryAction: @escaping () -> Void) {
        semanticContentAttribute = row.hasTaggedSlots ? semanticDirection : .unspecified
        minimumRowHeight = row.style?.minimumHeight ?? 0
        selectionStyle = row.enabled && row.hasAction ? .default : .none
        isUserInteractionEnabled = row.enabled || row.trailingEnabled || leading != nil || trailing != nil

        if let leading {
            if composedContent == nil {
                contentConfiguration = nil
                composedContent = GroupedCellLeadingContent(parent: contentView)
            }
            composedContent?.install(leading, direction: semanticDirection)
        } else {
            composedContent?.removeFromSuperview()
            composedContent = nil
        }
        apply(row.content(defaultContentConfiguration(), traits: traitCollection))

        if row.titleLabel != nil || row.subtitleLabel != nil {
            accessibilityLabel = [row.titleLabel ?? row.title, row.subtitleLabel ?? row.subtitle]
                .compactMap { $0 }.joined(separator: ", ")
        } else {
            accessibilityLabel = nil
        }

        automaticallyUpdatesContentConfiguration = row.enabled && row.style == nil && leading == nil
        if automaticallyUpdatesContentConfiguration {
            configurationUpdateHandler = nil
        } else {
            configurationUpdateHandler = { [weak self] _, incoming in
                guard let self else { return }
                var state = incoming
                state.isDisabled = !row.enabled
                let content = row.content(self.defaultContentConfiguration(), traits: state.traitCollection)
                self.apply(content.updated(for: state))
            }
        }
        setNeedsUpdateConfiguration()

        self.accessoryAction = nil
        let image = row.trailing?.image
        if let trailing {
            if trailing.view.superview !== trailingHost {
                for obsolete in trailingHost.subviews { obsolete.removeFromSuperview() }
                trailingHost.addSubview(trailing.view)
            }
            trailing.view.frame = CGRect(origin: .zero, size: trailing.frame.size)
            if trailingHost.frame.size != trailing.frame.size {
                trailingHost.frame.size = trailing.frame.size
                setNeedsLayout()
            }
            if accessoryView !== trailingHost { accessoryView = trailingHost }
        } else if let label = row.trailingLabel {
            self.accessoryAction = accessoryAction
            var configuration = UIButton.Configuration.plain()
            configuration.image = image
            actionButton.configuration = configuration
            actionButton.accessibilityLabel = label
            actionButton.isEnabled = row.trailingEnabled
            actionButton.sizeToFit()
            accessoryView = actionButton
        } else if let image {
            decoration.image = image.withRenderingMode(.alwaysTemplate)
            decoration.tintColor = row.trailing?.tint.map(NativelyTextStyleResolver.resolveColor)
            decoration.isAccessibilityElement = false
            decoration.sizeToFit()
            accessoryView = decoration
        } else {
            accessoryView = nil
        }
        if trailing == nil {
            for obsolete in trailingHost.subviews { obsolete.removeFromSuperview() }
        }
    }

    private func apply(_ configuration: UIListContentConfiguration) {
        if let composedContent {
            composedContent.update(configuration)
        } else {
            contentConfiguration = configuration
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        accessoryAction = nil
        composedContent?.removeFromSuperview()
        composedContent = nil
        if accessoryView === trailingHost { accessoryView = nil }
        for obsolete in trailingHost.subviews { obsolete.removeFromSuperview() }
    }
}

/// Preserves UIKit's label/button configurations while allowing the table
/// cell to fit a real leading view. The canonical anchor measures its own
/// subtree and keeps that identity when the cell reconfigures.
private final class GroupedCellLeadingContent: UIStackView {
    private let host = UIView()
    private let labels = UIListContentView(configuration: .cell())
    private var leadingInset: NSLayoutConstraint!
    private var anchorWidth: NSLayoutConstraint!
    private var anchorHeight: NSLayoutConstraint!

    init(parent: UIView) {
        super.init(frame: .zero)
        alignment = .center
        translatesAutoresizingMaskIntoConstraints = false
        labels.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addArrangedSubview(host)
        addArrangedSubview(labels)
        parent.addSubview(self)
        leadingInset = leadingAnchor.constraint(equalTo: parent.leadingAnchor)
        anchorWidth = host.widthAnchor.constraint(equalToConstant: 0)
        anchorHeight = host.heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            leadingInset, trailingAnchor.constraint(equalTo: parent.trailingAnchor),
            topAnchor.constraint(equalTo: parent.topAnchor),
            bottomAnchor.constraint(equalTo: parent.bottomAnchor),
            anchorWidth, anchorHeight,
        ])
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func install(_ anchor: NativelyGroupedList.OrdinaryAnchor, direction: UISemanticContentAttribute) {
        semanticContentAttribute = direction
        if anchor.view.superview !== host {
            for obsolete in host.subviews { obsolete.removeFromSuperview() }
            host.addSubview(anchor.view)
        }
        anchorWidth.constant = anchor.frame.width
        anchorHeight.constant = anchor.frame.height
        anchor.view.frame = CGRect(origin: .zero, size: anchor.frame.size)
    }

    func update(_ content: UIListContentConfiguration) {
        let margins = content.directionalLayoutMargins
        leadingInset.constant = margins.leading
        spacing = content.imageToTextPadding
        var adapted = content
        adapted.directionalLayoutMargins.leading = 0
        labels.configuration = adapted
    }
}

/// UIKit owns the single plain cell. The enclosing viewport owns all scrolling.
final class NativelyStandaloneListTile: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
    struct Configuration: Equatable {
        let row: NativelyGroupedListConfiguration.Row
        let rtl: Bool
        let leadingSize: CGSize?
    }

    let leadingSlot = UIView()
    let trailingSlot = UIView()
    private var localList: NativelyNonScrollingTileCollection?
    private let indexPath = IndexPath(item: 0, section: 0)
    private(set) var input: Configuration?

    var onTap: (() -> Void)?
    var onTrailingTap: (() -> Void)?
    var hasLeadingSlot: Bool { input?.leadingSize != nil }
    var hasTrailingSlot: Bool { input?.row.trailingSize != nil }

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        leadingSlot.isAccessibilityElement = false
        trailingSlot.isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func requireLocalList() -> NativelyNonScrollingTileCollection {
        if let localList { return localList }

        var appearance = UICollectionLayoutListConfiguration(appearance: .plain)
        appearance.backgroundColor = .clear
        appearance.itemSeparatorHandler = { [weak self] _, inherited in
            guard self?.input?.row.style?.hideSeparator == true else { return inherited }
            return inherited.hidingBoundaries()
        }
        let list = NativelyNonScrollingTileCollection(
            frame: .zero,
            collectionViewLayout: UICollectionViewCompositionalLayout.list(using: appearance)
        )
        list.isScrollEnabled = false
        list.scrollsToTop = false
        list.showsVerticalScrollIndicator = false
        list.showsHorizontalScrollIndicator = false
        list.contentInsetAdjustmentBehavior = .never
        list.backgroundColor = .clear
        list.register(OrdinaryListTileCell.self, forCellWithReuseIdentifier: OrdinaryListTileCell.identifier)
        list.dataSource = self
        list.delegate = self
        localList = list
        addSubview(list)
        if let input { updateLocalList(list, configuration: input, initial: true) }
        return list
    }

    func configure(_ next: Configuration) {
        guard input != next else { return }
        let createsRow = input == nil
        input = next

        leadingSlot.frame.size = next.leadingSize ?? .zero
        trailingSlot.frame.size = next.row.trailingSize ?? .zero
        if let localList { updateLocalList(localList, configuration: next, initial: createsRow) }
    }

    private func updateLocalList(_ list: NativelyNonScrollingTileCollection,
                                 configuration next: Configuration, initial: Bool) {
        list.semanticContentAttribute = next.rtl ? .forceRightToLeft : .forceLeftToRight
        list.allowsSelection = next.row.hasAction && next.row.enabled
        if initial {
            list.reloadData()
        } else if let cell = list.cellForItem(at: indexPath) as? OrdinaryListTileCell {
            configureCell(cell, input: next)
        }

        list.collectionViewLayout.invalidateLayout()
    }

    private func configureCell(_ cell: OrdinaryListTileCell, input: Configuration) {
        cell.configure(input, leading: hasLeadingSlot ? leadingSlot : nil,
            trailingView: hasTrailingSlot ? trailingSlot : nil)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            _ = requireLocalList()
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard window != nil || localList != nil else { return }
        let list = requireLocalList()
        if list.frame != bounds { list.frame = bounds }
    }

    func fit(width: CGFloat, maxHeight: CGFloat?, traits: UITraitCollection? = nil) -> CGFloat {
        if width == 0 || maxHeight == 0 { return 0 }
        let list = requireLocalList()
        if #available(iOS 17.0, *), let traits {
            let textSizeChanged = list.traitCollection.preferredContentSizeCategory != traits.preferredContentSizeCategory
            let weightChanged = list.traitCollection.legibilityWeight != traits.legibilityWeight
            if textSizeChanged { list.traitOverrides.preferredContentSizeCategory = traits.preferredContentSizeCategory }
            if weightChanged { list.traitOverrides.legibilityWeight = traits.legibilityWeight }
            if textSizeChanged || weightChanged { list.updateTraitsIfNeeded() }
        }

        // One point exposes the first item to native self-sizing. The viewport
        // height cap applies to the resulting allocation rather than the cell.
        list.frame = CGRect(x: 0, y: 0, width: width, height: 1)
        list.layoutIfNeeded()
        guard let cell = list.cellForItem(at: indexPath) else { return .nan }
        let height = cell.bounds.height
        return maxHeight.map { min($0, height) } ?? height
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        input == nil ? 0 : 1
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: OrdinaryListTileCell.identifier, for: indexPath)
            as! OrdinaryListTileCell
        cell.onTrailingTap = { [weak self] in self?.onTrailingTap?() }
        if let input { configureCell(cell, input: input) }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        guard let row = input?.row, row.hasAction, row.enabled else { return }
        onTap?()
    }
}

private final class NativelyNonScrollingTileCollection: UICollectionView {
    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        // UIKit can continue the action at the enclosing viewport.
        false
    }
}

class OrdinaryListTileCell: UICollectionViewListCell {
    static let identifier = "NativelyOrdinaryListTile"
    var onTrailingTap: (() -> Void)?

    private let trailing = UIButton(type: .system)
    private let decoration = UIImageView()
    private var minimumRowHeight: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        automaticallyUpdatesBackgroundConfiguration = false
        decoration.isAccessibilityElement = false
        trailing.addAction(UIAction { [weak self] _ in self?.onTrailingTap?() }, for: .primaryActionTriggered)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func updateConfiguration(using state: UICellConfigurationState) {
        super.updateConfiguration(using: state)
        var background = UIBackgroundConfiguration.listPlainCell().updated(for: state)
        // The surrounding viewport supplies the resting surface. UIKit still
        // resolves the native interaction backgrounds for this plain cell.
        if !state.isHighlighted && !state.isSelected && !state.isFocused {
            background.backgroundColor = .clear
        }
        backgroundConfiguration = background
    }

    func clearTile() {
        minimumRowHeight = 0
        onTrailingTap = nil
        accessories = []
        contentConfiguration = nil
        configurationUpdateHandler = nil
        automaticallyUpdatesContentConfiguration = true
        accessibilityLabel = nil
        accessibilityTraits.remove(.notEnabled)
        accessibilityElementsHidden = false
        trailing.configuration = nil
        decoration.tintColor = nil
    }

    func configure(_ input: NativelyStandaloneListTile.Configuration, leading: UIView?,
                   trailingView: UIView? = nil) {
        let row = input.row
        semanticContentAttribute = input.rtl ? .forceRightToLeft : .forceLeftToRight

        minimumRowHeight = row.style?.minimumHeight ?? 0
        contentConfiguration = row.content(defaultContentConfiguration(), traits: traitCollection)
        automaticallyUpdatesContentConfiguration = row.enabled && row.style == nil
        configurationUpdateHandler = automaticallyUpdatesContentConfiguration ? nil : { [weak self] cell, incoming in
            guard let self else { return }
            var state = incoming
            state.isDisabled = !row.enabled
            let content = row.content(self.defaultContentConfiguration(), traits: state.traitCollection)
            cell.contentConfiguration = content.updated(for: state)
        }
        setNeedsUpdateConfiguration()

        accessibilityLabel = row.titleLabel == nil && row.subtitleLabel == nil ? nil :
            [row.titleLabel ?? row.title, row.subtitleLabel ?? row.subtitle]
                .compactMap { $0 }.joined(separator: ", ")
        if row.hasAction && !row.enabled {
            accessibilityTraits.insert(.notEnabled)
        } else {
            accessibilityTraits.remove(.notEnabled)
        }

        var items = [UICellAccessory]()
        if let leading {
            items.append(.customView(configuration: .init(
                customView: leading,
                placement: .leading(),
                reservedLayoutWidth: .actual,
                maintainsFixedSize: true
            )))
        }
        if let trailingView {
            items.append(.customView(configuration: .init(
                customView: trailingView,
                placement: .trailing(),
                reservedLayoutWidth: .actual,
                maintainsFixedSize: true
            )))
        } else if let symbol = row.trailing, let image = symbol.image {
            let accessory: UIView
            if let label = row.trailingLabel {
                var configuration = UIButton.Configuration.plain()
                configuration.image = image
                trailing.configuration = configuration
                trailing.isEnabled = row.trailingEnabled
                trailing.accessibilityLabel = label
                let size = trailing.sizeThatFits(UIView.layoutFittingCompressedSize)
                trailing.frame.size = CGSize(width: max(44, size.width), height: max(44, size.height))
                accessory = trailing
            } else {
                decoration.image = image.withRenderingMode(.alwaysTemplate)
                decoration.tintColor = symbol.tint.map(NativelyTextStyleResolver.resolveColor)
                decoration.sizeToFit()
                accessory = decoration
            }
            items.append(.customView(configuration: .init(
                customView: accessory,
                placement: .trailing(),
                reservedLayoutWidth: .actual,
                maintainsFixedSize: true
            )))
        }
        accessories = items
    }

    override func preferredLayoutAttributesFitting(_ attributes: UICollectionViewLayoutAttributes)
        -> UICollectionViewLayoutAttributes {
        let fitted = super.preferredLayoutAttributesFitting(attributes)
        fitted.size.height = max(fitted.size.height, minimumRowHeight)
        return fitted
    }
}

private extension UIListSeparatorConfiguration {
    func hidingBoundaries() -> Self {
        var configuration = self
        configuration.topSeparatorVisibility = .hidden
        configuration.bottomSeparatorVisibility = .hidden
        return configuration
    }
}

// MARK: - Shared plain list

/// A plain UIKit list backed by already committed native row anchors.
final class NativelyPlainList: UICollectionView, UICollectionViewDataSource,
    UICollectionViewDelegate, UICollectionViewDataSourcePrefetching, NativelyInsetOwner {
    var defaultAdjustment: UIScrollView.ContentInsetAdjustmentBehavior = .never
    var requestedAdjustment: UIScrollView.ContentInsetAdjustmentBehavior?

    struct Row: Equatable {
        let anchor: UIView
        let allocation: CGRect
        let tile: NativelyStandaloneListTile?
        let input: NativelyStandaloneListTile.Configuration?
    }

    private enum Destination {
        case offset(Double)
        case reveal(UIView, NativelyEnsureVisibleRequest)
    }

    private struct Move {
        let destination: Destination
        let animated: Bool
        let durationMicros: UInt32
        let curveId: UInt8
    }

    private typealias Metrics = (offset: Double, maximum: Double)
    private typealias RangeDemand = [Range<UInt32>]

    private(set) var declaredCount = 0
    private var rows: [Int: Row] = [:]
    private var pendingMove: Move?
    private var reportedViewport: RangeDemand?
    private var reportedDestination: RangeDemand?
    private var reportedMetrics: Metrics?
    private var prefetch = Set<Int>()
    private var animationCompletion: DispatchWorkItem?
    private var reportsAnimationEnd = false
    private var baseBottomInset: CGFloat = 0
    private var keyboardExtra: CGFloat = 0

    private let observer = NativelyRuntimeFrameScheduler()
    private lazy var animator = NativelyScrollAnimator(applyOffset: { [weak self] point in
        guard let self else { return false }
        let range = self.physicalRange
        self.setContentOffset(CGPoint(x: 0, y: min(max(range.lowerBound, point.y), range.upperBound)),
            animated: false)
        return true
    }, finish: { [weak self] in self?.completeAnimation() })

    var onMetrics: ((Double, Double) -> Void)?
    var onAnimationEnd: ((Double) -> Void)?
    var onDemand: (([UInt8]) -> Void)? {
        didSet {
            reportedViewport = nil
            reportedDestination = nil
            if onDemand == nil { observer.cancel() }
            else { scheduleObservation() }
        }
    }

    init() {
        weak var owner: NativelyPlainList?
        var appearance = UICollectionLayoutListConfiguration(appearance: .plain)
        appearance.backgroundColor = .clear
        appearance.itemSeparatorHandler = { path, inherited in
            guard let row = owner?.rows[path.item]?.input?.row,
                  row.style?.hideSeparator != true else { return inherited.hidingBoundaries() }
            return inherited
        }
        super.init(frame: .zero,
            collectionViewLayout: UICollectionViewCompositionalLayout.list(using: appearance))
        owner = self

        backgroundColor = .clear
        contentInsetAdjustmentBehavior = .never
        alwaysBounceVertical = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        register(PlainListCell.self, forCellWithReuseIdentifier: PlainListCell.reuseID)
        dataSource = self
        delegate = self
        prefetchDataSource = self
        addGestureRecognizer(NativelyScrollTouchObserver { [weak self] in
            self?.cancelMoveForNativeInput()
        })
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func publish(count: Int, rows next: [Int: Row]) {
        let countChanged = count != declaredCount
        guard countChanged || rows != next else { return }
        let old = rows
        rows = next

        if countChanged {
            declaredCount = count
            prefetch = prefetch.filter { $0 < count }
            reloadData()
        } else {
            moveRetainedRows(from: old)
            synchronizeVisibleCells()
        }

        scheduleObservation()
    }

    private func moveRetainedRows(from previous: [Int: Row]) {
        let oldIndices = Dictionary(uniqueKeysWithValues: previous.map {
            (ObjectIdentifier($0.value.anchor), $0.key)
        })
        var moves = rows.compactMap { index, row -> (Int, Int)? in
            guard let old = oldIndices[ObjectIdentifier(row.anchor)], old != index else { return nil }
            return (old, index)
        }
        guard !moves.isEmpty else { return }

        // These are disjoint changes in a finite indexed data source. Complete
        // open paths with the unretained slots to preserve all unaffected indices.
        let sources = Set(moves.map { $0.0 })
        let destinations = Set(moves.map { $0.1 })
        moves += zip(destinations.subtracting(sources).sorted(), sources.subtracting(destinations).sorted())
        prefetch.removeAll()

        // UIKit moves its actual cells. Moving a responder's subtree between
        // two cell content views would detach it from the window and end editing.
        UIView.performWithoutAnimation {
            performBatchUpdates {
                for (source, destination) in moves {
                    moveItem(at: IndexPath(item: source, section: 0),
                        to: IndexPath(item: destination, section: 0))
                }
            }
        }
    }

    private func synchronizeVisibleCells() {
        let visible: [(IndexPath, PlainListCell)] = visibleCells.compactMap { element in
            guard let cell = element as? PlainListCell, let path = indexPath(for: cell) else { return nil }
            return (path, cell)
        }

        let layoutChanged = visible.contains { path, cell in
            let previous = cell.boundRow
            let next = rows[path.item]
            return previous?.allocation.size != next?.allocation.size ||
                (previous?.input == nil) != (next?.input == nil) ||
                previous?.input?.row.style?.hideSeparator != next?.input?.row.style?.hideSeparator
        }
        for (path, cell) in visible where cell.boundRow?.anchor !== rows[path.item]?.anchor {
            cell.bind(nil)
        }
        for (path, cell) in visible where cell.boundRow != rows[path.item] {
            bind(cell, at: path)
        }
        if layoutChanged { collectionViewLayout.invalidateLayout() }
    }

    func move(to offset: Double, animated: Bool, durationMicros: UInt32, curveId: UInt8) {
        animator.cancel()
        animationCompletion?.cancel()
        animationCompletion = nil
        pendingMove = Move(destination: .offset(offset), animated: animated,
            durationMicros: durationMicros, curveId: curveId)
        reportsAnimationEnd = animated
        reportedMetrics = nil
        scheduleObservation()
    }

    func setBaseBottomInset(_ inset: CGFloat) {
        baseBottomInset = inset
        setEffectiveBottomInset()
    }

    private func setEffectiveBottomInset() {
        let inset = baseBottomInset + keyboardExtra
        if contentInset.bottom != inset { contentInset.bottom = inset }
    }

    func clearKeyboardRangeWhenHidden() {
        guard keyboardExtra != 0 else { return }
        keyboardExtra = 0
        UIView.animate(withDuration: 0.2, animations: {
            self.setEffectiveBottomInset()
        })
        scheduleObservation()
    }

    func reveal(_ anchor: UIView, request: NativelyEnsureVisibleRequest) {
        guard !isTracking, !isDragging, !isDecelerating else { return }
        if !request.hasKeyboardOcclusion { clearKeyboardRangeWhenHidden() }
        guard revealOffset(for: anchor, request: request) != nil else { return }

        cancelMoveForNativeInput()
        pendingMove = Move(destination: .reveal(anchor, request), animated: request.animated,
            durationMicros: request.durationMicros, curveId: request.curveId)
        scheduleObservation()
    }

    private func revealOffset(for anchor: UIView, request: NativelyEnsureVisibleRequest) -> CGFloat? {
        guard let index = rows.first(where: { $0.value.anchor === anchor })?.key,
              let attributes = collectionViewLayout.layoutAttributesForItem(at: IndexPath(item: index, section: 0))
        else { return nil }

        let rect = request.descendantRect.offsetBy(dx: 0, dy: attributes.frame.minY)
        let current = contentOffset.y
        let startInset = max(adjustedContentInset.top, CGFloat(request.viewportInsets.top))
        let endInset = max(baseBottomInset, CGFloat(request.viewportInsets.bottom))
        let start = rect.minY - CGFloat(request.scrollPadding.top)
        let end = rect.maxY + CGFloat(request.scrollPadding.bottom)

        if start < current + startInset { return start - startInset }
        if end > current + bounds.height - endInset { return end - bounds.height + endInset }
        return nil
    }

    private func cancelMoveForNativeInput() {
        let interrupted = reportsAnimationEnd
        animator.cancel()
        animationCompletion?.cancel()
        animationCompletion = nil
        pendingMove = nil
        reportedMetrics = nil
        if interrupted { completeAnimation() }
        scheduleObservation()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scheduleObservation()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            observer.cancel()
            animator.cancel()
            animationCompletion?.cancel()
            animationCompletion = nil
            pendingMove = nil
            reportsAnimationEnd = false
        } else {
            scheduleObservation()
        }
    }

    private var physicalRange: ClosedRange<CGFloat> {
        let top = -adjustedContentInset.top
        let bottom = contentSize.height - bounds.height + adjustedContentInset.bottom
        return top...max(top, bottom)
    }

    private var metrics: Metrics {
        let range = physicalRange
        let offset = min(max(range.lowerBound, contentOffset.y), range.upperBound)
        return (Double(offset - range.lowerBound), Double(range.upperBound - range.lowerBound))
    }

    private func publishMetrics() {
        let current = metrics
        guard reportedMetrics?.offset != current.offset || reportedMetrics?.maximum != current.maximum else { return }
        reportedMetrics = current
        onMetrics?(current.offset, current.maximum)
    }

    private func completeAnimation() {
        animationCompletion = nil
        publishMetrics()
        if reportsAnimationEnd {
            reportsAnimationEnd = false
            onAnimationEnd?(metrics.offset)
        }
    }

    private func scheduleObservation() {
        guard window != nil, onDemand != nil, bounds.width > 0, bounds.height > 0 else { return }
        observer.request { [weak self] _ in self?.observeViewport() }
    }

    private func rowIndices(at y: CGFloat, extra: CGFloat) -> Set<Int> {
        let rect = CGRect(x: 0, y: y - extra,
            width: bounds.width, height: bounds.height + 2 * extra)
        let attributes = collectionViewLayout.layoutAttributesForElements(in: rect) ?? []
        return Set(attributes.compactMap { attribute in
            guard attribute.representedElementCategory == .cell,
                  attribute.frame.intersects(rect), attribute.indexPath.item < declaredCount else { return nil }
            return attribute.indexPath.item
        })
    }

    private func observeViewport() {
        let destination = advancePendingMove()
        let visible = rowIndices(at: contentOffset.y, extra: 250)
            .union(indexPathsForVisibleItems.map(\.item))
            .union(prefetch)
        emitDemand(visible, destination: false)
        emitDemand(destination, destination: true)

        // A cold programmatic target remains the controller's immediate
        // intent until native movement or cancellation supplies a new sample.
        if pendingMove == nil { publishMetrics() }
    }

    private func advancePendingMove() -> Set<Int> {
        guard let move = pendingMove else { return [] }

        let y: CGFloat
        switch move.destination {
        case .offset(let offset):
            let range = physicalRange
            y = min(range.upperBound, range.lowerBound + CGFloat(offset))
        case .reveal(let anchor, let request):
            guard let desired = revealOffset(for: anchor, request: request) else {
                pendingMove = nil
                return []
            }
            let normalEnd = max(physicalRange.lowerBound,
                contentSize.height - bounds.height + baseBottomInset)
            if request.hasKeyboardOcclusion && desired > normalEnd {
                keyboardExtra = max(keyboardExtra, desired - normalEnd)
                setEffectiveBottomInset()
            }
            let range = physicalRange
            y = min(max(range.lowerBound, desired), range.upperBound)
        }
        let target = CGPoint(x: 0, y: y)
        // Include the adjacent cache when estimated heights resolve during
        // layout at the eventual physical destination.
        let required = rowIndices(at: y, extra: 250)
        if declaredCount > 0 && (required.isEmpty || required.contains(where: { rows[$0] == nil })) {
            return required
        }

        pendingMove = nil
        if move.animated && move.durationMicros > 0 && target != contentOffset {
            animator.start(from: contentOffset, to: target, durationMicros: move.durationMicros, curveId: move.curveId)
        } else {
            setContentOffset(target, animated: false)
            layoutIfNeeded()
            if reportsAnimationEnd {
                let work = DispatchWorkItem { [weak self] in self?.completeAnimation() }
                animationCompletion = work
                DispatchQueue.main.async(execute: work)
            }
        }
        return []
    }

    private func emitDemand(_ indices: Set<Int>, destination: Bool) {
        var ranges: RangeDemand = []
        for index in indices.sorted().filter({ $0 >= 0 && $0 < declaredCount }) {
            let value = UInt32(index)
            if let last = ranges.last, last.upperBound == value {
                ranges[ranges.count - 1] = last.lowerBound..<(value + 1)
            } else {
                ranges.append(value..<(value + 1))
            }
        }
        let previous = destination ? reportedDestination : reportedViewport
        guard previous != ranges, let count = UInt16(exactly: ranges.count) else { return }
        if destination { reportedDestination = ranges }
        else { reportedViewport = ranges }

        var payload: [UInt8] = [1, destination ? 1 : 0]
        append(count, to: &payload)
        for range in ranges {
            append(range.lowerBound, to: &payload)
            append(range.upperBound, to: &payload)
        }
        onDemand?(payload)
    }

    private func append<Integer: FixedWidthInteger>(_ value: Integer, to bytes: inout [UInt8]) {
        var input = value.littleEndian
        withUnsafeBytes(of: &input) { bytes.append(contentsOf: $0) }
    }

    func numberOfSections(in collectionView: UICollectionView) -> Int { 1 }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        declaredCount
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt path: IndexPath) -> UICollectionViewCell {
        let cell = dequeueReusableCell(withReuseIdentifier: PlainListCell.reuseID, for: path) as! PlainListCell
        bind(cell, at: path)
        return cell
    }

    private func bind(_ cell: PlainListCell, at path: IndexPath) {
        let row = rows[path.item]
        cell.bind(row)
        cell.onTrailingTap = { [weak self, weak cell, weak anchor = row?.anchor] in
            guard let self, let cell, let anchor,
                  let position = self.indexPath(for: cell),
                  let current = self.rows[position.item], current.anchor === anchor,
                  current.input?.row.trailingEnabled == true else { return }
            current.tile?.onTrailingTap?()
        }
    }

    func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt path: IndexPath) -> Bool {
        guard let row = rows[path.item]?.input?.row else { return false }
        return row.enabled && row.hasAction
    }

    func collectionView(_ collectionView: UICollectionView, shouldHighlightItemAt path: IndexPath) -> Bool {
        self.collectionView(collectionView, shouldSelectItemAt: path)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt path: IndexPath) {
        deselectItem(at: path, animated: true)
        guard let tile = rows[path.item]?.tile, tile.input?.row.enabled == true else { return }
        tile.onTap?()
    }

    func collectionView(_ collectionView: UICollectionView, prefetchItemsAt paths: [IndexPath]) {
        prefetch.formUnion(paths.map(\.item))
        scheduleObservation()
    }

    func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt paths: [IndexPath]) {
        prefetch.subtract(paths.map(\.item))
        scheduleObservation()
    }

    func collectionView(_ collectionView: UICollectionView, willDisplay cell: UICollectionViewCell, forItemAt path: IndexPath) {
        prefetch.remove(path.item)
        scheduleObservation()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        scheduleObservation()
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        cancelMoveForNativeInput()
    }

    func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        cancelMoveForNativeInput()
        return true
    }
}

private final class PlainListCell: OrdinaryListTileCell {
    static let reuseID = "NativelyPlainListRow"
    private var row: NativelyPlainList.Row?
    var boundRow: NativelyPlainList.Row? { row }

    override var isAccessibilityElement: Bool {
        get { row?.input != nil && super.isAccessibilityElement }
        set { super.isAccessibilityElement = newValue }
    }

    func bind(_ next: NativelyPlainList.Row?) {
        guard row != next else { return }
        if let previous = row, previous.anchor !== next?.anchor {
            if previous.anchor.superview === contentView { previous.anchor.removeFromSuperview() }
            clearTile()
        }
        row = next

        if let next, let input = next.input, let tile = next.tile {
            if next.anchor.superview === contentView { next.anchor.removeFromSuperview() }
            configure(input, leading: tile.hasLeadingSlot ? tile.leadingSlot : nil,
                trailingView: tile.hasTrailingSlot ? tile.trailingSlot : nil)
        } else if let next {
            clearTile()
            if next.anchor.superview !== contentView { contentView.addSubview(next.anchor) }
            next.anchor.frame = next.allocation
        } else {
            clearTile()
        }
        accessibilityElementsHidden = next == nil
    }

    override func preferredLayoutAttributesFitting(_ attributes: UICollectionViewLayoutAttributes)
        -> UICollectionViewLayoutAttributes {
        guard let row else { return attributes }
        let fitted = attributes.copy() as! UICollectionViewLayoutAttributes
        fitted.size.height = row.allocation.height
        return fitted
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        bind(nil)
    }
}
#endif

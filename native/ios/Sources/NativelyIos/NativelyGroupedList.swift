#if canImport(UIKit)
import CoreFoundation
import UIKit
import UIKit.UIGestureRecognizerSubclass

struct NativelyGroupedListConfiguration {
    struct Row: Equatable {
        let id: UInt32
        let title: String?
        let subtitle: String?
        let titleLabel: String?
        let subtitleLabel: String?
        let leading: String?
        let trailing: String?
        let trailingLabel: String?
        let hasAction: Bool
        let enabled: Bool
        let trailingEnabled: Bool
    }

    struct Section: Equatable {
        let id: UInt32
        let header: String?
        let footer: String?
        let rows: [Row]
    }

    let rtl: Bool
    let sections: [Section]

    static func decode(_ encoded: String) -> Self? {
        let data = Data(encoded.utf8)
        guard data.count <= 65535,
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [Any],
              envelope.count == 3, integer(envelope[0]) == 1,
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
                      let row = decodeRow(fields, id: rowID, rtl: rtl) else { return nil }
                rows.append(row)
            }
            sections.append(Section(id: id, header: group[1] as? String,
                footer: group[2] as? String, rows: rows))
        }
        return Self(rtl: rtl, sections: sections)
    }

    private static func decodeRow(_ fields: [Any], id: UInt32, rtl: Bool) -> Row? {
        guard fields.count == 13, integer(fields[0]) == 1,
              integer(fields[1]) == (rtl ? 0 : 1), integer(fields[2]) == 0,
              [3, 4, 5, 6, 9].allSatisfy({ isOptionalString(fields[$0]) }),
              let hasAction = boolean(fields[10]), let enabled = boolean(fields[11]),
              let trailingEnabled = boolean(fields[12]) else { return nil }
        let title = fields[3] as? String
        let subtitle = fields[4] as? String
        let titleLabel = fields[5] as? String
        let subtitleLabel = fields[6] as? String
        let leading = symbol(fields[7])
        let trailing = symbol(fields[8])
        let trailingLabel = fields[9] as? String
        guard (title != nil || titleLabel == nil), (subtitle != nil || subtitleLabel == nil),
              (leading != nil || fields[7] is NSNull), (trailing != nil || fields[8] is NSNull),
              trailingLabel == nil || trailing != nil &&
                  trailingLabel?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
              !trailingEnabled || trailingLabel != nil else { return nil }
        return Row(id: id, title: title, subtitle: subtitle, titleLabel: titleLabel, subtitleLabel: subtitleLabel,
            leading: leading, trailing: trailing, trailingLabel: trailingLabel,
            hasAction: hasAction, enabled: enabled, trailingEnabled: trailingEnabled)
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

    private static func symbol(_ value: Any) -> String? {
        guard let resource = value as? [Any], resource.count == 2, integer(resource[0]) == 1,
              let name = resource[1] as? String, !name.isEmpty, name.utf8.count <= 512,
              UIImage(systemName: name) != nil else { return nil }
        return name
    }
}

/// The table is the sole physical owner for this list; its data source reads
/// only descriptors already installed on the UI thread.
final class NativelyGroupedList: UITableView, UITableViewDelegate {
    enum Action: UInt8 {
        case row, accessory
    }

    private var modelRows: [UInt32: NativelyGroupedListConfiguration.Row] = [:]
    private var modelSections: [UInt32: NativelyGroupedListConfiguration.Section] = [:]
    var onAction: ((UInt32, Action) -> Void)?
    var onMetrics: ((Double, Double) -> Void)? {
        didSet {
            reportedMetrics = nil
            if onMetrics == nil {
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
        cell.configure(row) { [weak self, weak cell] in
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
        addGestureRecognizer(GroupedListTouchObserver { [weak self] in
            guard let self, self.onAnimationEnd != nil, self.animator.cancel() else { return }
            self.completeAnimation()
        })
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        scheduleMetrics()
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
        // The current mutation may also replace the table's rows or frame.
        // UIKit settles their metrics before clamping this explicit request.
        layoutIfNeeded()
        let range = physicalScrollRange
        let y = min(range.lowerBound + CGFloat(offset), range.upperBound)
        let target = CGPoint(x: contentOffset.x, y: y)
        if animated && durationMicros > 0 && contentOffset != target {
            animator.start(from: contentOffset, to: target, durationMicros: durationMicros, curveId: curveId)
        } else {
            setContentOffset(target, animated: false)
            if animated {
                // A no-distance move still completes after its native batch
                // is acknowledged, even if UIKit produces no display tick.
                let completion = DispatchWorkItem { [weak self] in self?.completeAnimation() }
                deferredCompletion = completion
                DispatchQueue.main.async(execute: completion)
            }
        }
        scheduleMetrics()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        scheduleMetrics()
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

    func configure(_ input: NativelyGroupedListConfiguration) {
        semanticContentAttribute = input.rtl ? .forceRightToLeft : .forceLeftToRight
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
                if !labelsChanged, let oldRow = oldRows[row.id], oldRow != row {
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
private final class GroupedListTouchObserver: UIGestureRecognizer {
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

    func configure(_ row: NativelyGroupedListConfiguration.Row, accessoryAction: @escaping () -> Void) {
        var content = defaultContentConfiguration()
        content.text = row.title
        content.secondaryText = row.subtitle
        content.image = row.leading.flatMap { UIImage(systemName: $0) }
        contentConfiguration = content
        selectionStyle = row.enabled && row.hasAction ? .default : .none
        isUserInteractionEnabled = row.enabled || row.trailingEnabled

        if row.titleLabel != nil || row.subtitleLabel != nil {
            accessibilityLabel = [row.titleLabel ?? row.title, row.subtitleLabel ?? row.subtitle]
                .compactMap { $0 }.joined(separator: ", ")
        } else {
            accessibilityLabel = nil
        }

        automaticallyUpdatesContentConfiguration = row.enabled
        if row.enabled {
            configurationUpdateHandler = nil
        } else {
            configurationUpdateHandler = { cell, incoming in
                var state = incoming
                state.isDisabled = true
                cell.contentConfiguration = content.updated(for: state)
            }
        }
        setNeedsUpdateConfiguration()

        self.accessoryAction = nil
        let image = row.trailing.flatMap { UIImage(systemName: $0) }
        if let label = row.trailingLabel {
            self.accessoryAction = accessoryAction
            var configuration = UIButton.Configuration.plain()
            configuration.image = image
            actionButton.configuration = configuration
            actionButton.accessibilityLabel = label
            actionButton.isEnabled = row.trailingEnabled
            actionButton.sizeToFit()
            accessoryView = actionButton
        } else if let image {
            decoration.image = image
            decoration.isAccessibilityElement = false
            decoration.sizeToFit()
            accessoryView = decoration
        } else {
            accessoryView = nil
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        accessoryAction = nil
    }
}
#endif

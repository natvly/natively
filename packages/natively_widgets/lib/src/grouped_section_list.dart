import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'curves.dart';
import 'directionality.dart';
import 'flex.dart';
import 'list_tile.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'padding.dart';
import 'primary_scroll.dart';
import 'scroll_controller.dart'
    show
        ScrollController,
        ScrollPosition,
        maxNativeScrollAnimationDurationMicros;
import 'scroll_view.dart';
import 'section.dart';
import 'sized_box.dart';
import 'text.dart';

typedef _GroupedRow = ({
  ListTile tile,
  List<Object?> fields,
  bool trailingIsLive,
});

typedef GroupedSection = ({
  Key? key,
  String? header,
  String? footer,
  List<_GroupedRow> rows,
});

typedef GroupedListBands = ({
  List<Widget> sections,
  Map<int, List<Widget>> ordinaryRuns,
});

GroupedListBands? groupedListBands(List<Widget> entries) {
  final groups = <Widget>[];
  final runs = <int, List<Widget>>{};
  for (final entry in entries) {
    if (entry is! Section) {
      (runs[groups.length] ??= []).add(entry);
      continue;
    }
    if (!_validLabel(entry.header) ||
        !_validLabel(entry.footer) ||
        directSectionRows(entry)?.every((child) => child is ListTile) != true) {
      return null;
    }
    groups.add(entry);
  }
  if (groups.isEmpty) return null;
  return (sections: groups, ordinaryRuns: runs);
}

bool requestsGroupedSections(List<Widget> entries) {
  for (final entry in entries) {
    if (entry is Section &&
        (directSectionRows(entry)?.any((row) => row is ListTile) ?? false)) {
      return true;
    }
  }
  return false;
}

bool canRetainEmptyGroupedSections(List<Widget> entries) => entries.every(
  (entry) =>
      entry is Section &&
      entry.runtimeType == Section &&
      directSectionRows(entry)?.isEmpty == true &&
      _validLabel(entry.header) &&
      _validLabel(entry.footer),
);

List<GroupedSection> readGroupedSections(
  List<Widget> entries,
  BuildContext context,
  ConfiguredButtonMeasurementContext host,
) {
  final sections = <GroupedSection>[];
  final root = groupedSectionRootOf(context);
  for (final entry in entries) {
    if (entry is! Section || entry.runtimeType != Section) {
      throw UnsupportedError(
        'ListTile requires a ListView of direct Sections.',
      );
    }
    final children = directSectionRows(entry);
    if (children == null) {
      throw UnsupportedError(
        'ListTile cannot be combined with Section.builder.',
      );
    }
    final header = _readLabel(entry.header, 'header');
    final footer = _readLabel(entry.footer, 'footer');
    final rowKeys = <Key>{};
    final rows = <_GroupedRow>[];

    for (final child in children) {
      if (child is! ListTile || child.runtimeType != ListTile) {
        throw UnsupportedError(
          'ListTile cannot be mixed with ordinary section rows.',
        );
      }
      if (child.key case final key? when !rowKeys.add(key)) {
        throw ArgumentError('Duplicate ListTile key $key in one Section.');
      }
      final trailingIsLive = listTileComposesTrailing(child, context, root);
      rows.add((
        tile: child,
        trailingIsLive: trailingIsLive,
        fields: describeGroupedListRow(
          child,
          context,
          host,
          supportsStyles: root?.supportsListTileStyles ?? false,
          supportsLiveSlots: root?.supportsListTileChildSlots ?? false,
          supportsIconColor: root?.supportsListTileIconColor ?? false,
          trailingIsLive: trailingIsLive,
        ),
      ));
    }
    sections.add((key: entry.key, header: header, footer: footer, rows: rows));
  }
  return sections;
}

bool _validLabel(Widget? child) =>
    child == null ||
    child is Text &&
        canProjectListText(child) &&
        child.key == null &&
        child.semanticsLabel == null;

String? _readLabel(Widget? child, String slot) {
  if (!_validLabel(child)) {
    throw UnsupportedError(
      'A grouped Section $slot requires plain unstyled Text.',
    );
  }
  return (child as Text?)?.data;
}

/// Retains the physical table and its scoped row identities while mounted.
class UIKitGroupedSectionList extends StatefulWidget {
  const UIKitGroupedSectionList({
    required this.sections,
    this.controller,
    this.padding,
    this.bands,
    this.hideSeparators = false,
    this.supportsAutomaticInsets = false,
    this.bodyScrollCandidate = false,
    this.supportsManagedAppBar = false,
    this.supportsIndicatorInset = false,
    this.adjustment,
  });

  final List<GroupedSection> sections;
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final GroupedListBands? bands;
  final bool hideSeparators;
  final bool supportsAutomaticInsets;
  final bool bodyScrollCandidate;
  final bool supportsManagedAppBar;
  final bool supportsIndicatorInset;
  final int? adjustment;

  @override
  State<UIKitGroupedSectionList> createState() =>
      _UIKitGroupedSectionListState();
}

class _UIKitGroupedSectionListState extends State<UIKitGroupedSectionList> {
  Map<Object, int> _sectionIDs = {};
  Map<Object, int> _bandIDs = {};
  Map<(Object, Object), int> _rowIDs = {};
  Map<int, _GroupedRow> _rows = {};
  Set<int> _requested = {};
  int _lastID = 0;

  @override
  Widget build(BuildContext context) {
    final sections = <Object>[];
    final bands = widget.bands;
    final sectionIDs = <Object, int>{};
    final bandIDs = <Object, int>{};
    final ordinary = <(int, Widget)>[
      for (final child in bands?.ordinaryRuns[0] ?? const <Widget>[])
        (0, child),
    ];
    final rowIDs = <(Object, Object), int>{};
    final rows = <int, _GroupedRow>{};
    var lastID = _lastID;

    for (final (index, section) in widget.sections.indexed) {
      final sectionKey = section.key ?? index;
      if ((index, bands?.ordinaryRuns[index]) case (
        final bandIndex,
        final run?,
      ) when bandIndex > 0) {
        const syntheticSectionBit = 0x80000000;
        final id = _bandIDs[sectionKey] ?? (syntheticSectionBit + ++lastID);
        bandIDs[sectionKey] = id;
        sections.add([id, null, null, const <Object>[]]);
        ordinary.addAll(run.map((child) => (id + 1, child)));
      }
      final sectionRows = <Object>[];
      for (final (localIndex, row) in section.rows.indexed) {
        final key = (sectionKey, row.tile.key ?? localIndex);
        final id = _rowIDs[key] ?? ++lastID;
        rowIDs[key] = id;
        rows[id] = row;
        sectionRows.add([id, row.fields]);
      }

      final id = _sectionIDs[sectionKey] ?? ++lastID;
      sectionIDs[sectionKey] = id;
      sections.add([id, section.header, section.footer, sectionRows]);
    }

    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final encoded = jsonEncode(
      widget.hideSeparators ? [2, rtl, sections, true] : [1, rtl, sections],
    );
    final maxID = bands == null ? 0xffffffff : 0x7fffffff;
    if (lastID > maxID || utf8.encode(encoded).length > 65535) {
      throw ArgumentError(
        'Native grouped ListView exceeds the descriptor limit.',
      );
    }

    _sectionIDs = sectionIDs;
    _bandIDs = bandIDs;
    _rowIDs = rowIDs;
    _rows = rows;
    _lastID = lastID;

    if (bands?.ordinaryRuns[widget.sections.length] case final suffix?) {
      ordinary.addAll(suffix.map((child) => (1, child)));
    }

    final canCompose =
        groupedSectionRootOf(context)?.supportsListTileChildSlots ?? false;
    final composed =
        canCompose &&
        rows.values.any(
          (row) => listTileComposesLeading(row.tile) || row.trailingIsLive,
        );
    final anchors = <Widget>[
      if (composed)
        for (final id in _requested)
          if (rows[id] case final row?) ...[
            if (listTileComposesLeading(row.tile))
              ListTileChildAnchor(
                rowID: id,
                side: ListTileSide.leading,

                child: row.tile.leading!,
              ),

            if (row.trailingIsLive)
              ListTileChildAnchor(
                rowID: id,
                side: ListTileSide.trailing,

                child: row.tile.trailing!,
              ),
          ],
    ];
    final viewport = _UIKitGroupedViewport(
      descriptor: encoded,
      onAction: _handleNativeAction,
      onDemand: composed ? _handleNativeDemand : null,
      controller: widget.controller,
      padding: widget.padding,
      usesBands: bands != null,
      supportsAutomaticInsets: widget.supportsAutomaticInsets,
      supportsIndicatorInset: widget.supportsIndicatorInset,
      adjustment: widget.adjustment,

      hideSeparators: widget.hideSeparators,
      ordinary: ordinary,
      slots: anchors,
    );
    if (!widget.supportsAutomaticInsets) return viewport;
    return NativelyPrimaryScroll(
      candidate: widget.bodyScrollCandidate,
      vertical: true,
      groupedTable: true,
      supportsGroupedAppBar: widget.supportsManagedAppBar,
      content: viewport,
    );
  }

  void _handleNativeDemand([Object? payload]) {
    if (payload is! Uint8List || payload.length < 4) return;
    final data = ByteData.sublistView(payload);
    final count = data.getUint16(2, Endian.little);
    if (payload[0] != 1 ||
        payload[1] != 0 ||
        count > 96 ||
        payload.length != 4 + count * 4) {
      return;
    }
    final next = <int>{
      for (var index = 0; index < count; index++)
        data.getUint32(4 + index * 4, Endian.little),
    };
    if (next.length == _requested.length && _requested.containsAll(next)) {
      return;
    }
    setState(() => _requested = next);
  }

  void _handleNativeAction([Object? payload]) {
    if (payload is! Uint8List || payload.length != 5) return;
    final id = ByteData.sublistView(payload).getUint32(1, Endian.little);
    final row = _rows[id];
    if (row == null) return;

    if (payload[0] == 0 && row.tile.enabled) {
      row.tile.onTap?.call();
    } else if (payload[0] == 1 && !row.trailingIsLive) {
      activateGroupedListAccessory(row.tile);
    }
  }
}

class _UIKitGroupedViewport extends StatelessWidget {
  const _UIKitGroupedViewport({
    required this.descriptor,
    required this.onAction,
    required this.onDemand,
    required this.controller,
    required this.padding,
    required this.usesBands,
    required this.supportsAutomaticInsets,
    required this.supportsIndicatorInset,
    required this.adjustment,
    required this.hideSeparators,
    required this.ordinary,
    required this.slots,
  });

  final String descriptor;
  final void Function([Object?]) onAction;
  final void Function([Object?])? onDemand;
  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final bool usesBands;
  final bool supportsAutomaticInsets;
  final bool supportsIndicatorInset;
  final int? adjustment;
  final bool hideSeparators;
  final List<(int, Widget)> ordinary;
  final List<Widget> slots;

  MediaQueryData _bandMedia(
    MediaQueryData media,
    EdgeInsets authored,
    bool automatic,
  ) {
    final content = automatic
        ? media.removePadding(removeTop: true, removeBottom: true)
        : media;
    if (authored.left == 0 && authored.right == 0) return content;

    EdgeInsets remaining(EdgeInsets insets) => insets.copyWith(
      left: math.max(0, insets.left - authored.left),
      right: math.max(0, insets.right - authored.right),
    );
    return content.copyWith(
      padding: remaining(content.padding),
      viewPadding: remaining(content.viewPadding),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authored =
        padding?.resolve(Directionality.maybeOf(context)) ?? EdgeInsets.zero;
    final scope = supportsAutomaticInsets
        ? NativelyPrimaryScrollScope.of(context)
        : null;
    final automatic = scope?.automatic == true;
    final consumesSafeArea =
        automatic &&
        adjustment != IOSContentInsetAdjustmentBehavior.never.index;
    final supplement = scope?.standaloneBottomPadding ?? 0.0;
    final media = supportsAutomaticInsets ? MediaQuery.maybeOf(context) : null;
    final background =
        groupedSectionRootOf(context)?.supportsUIKitGroupedCanvasColor == true
        ? groupedListBackgroundOf(context)
        : null;
    final bands = _UIKitGroupedBands(ordinary: ordinary);
    final children = ListTileSeparatorScope(
      hidden: hideSeparators,

      child: ListTileSlots(
        children: [
          if (ordinary.isNotEmpty)
            // UIKit insets its cells horizontally. Ordinary headers and
            // footers span the table, so their SafeAreas need the side insets.
            media == null
                ? bands
                : MediaQuery(
                    data: _bandMedia(media, authored, consumesSafeArea),

                    child: bands,
                  ),

          ...slots,
        ],
      ),
    );
    final table = _UIKitGroupedList(
      descriptor: descriptor,
      onAction: onAction,
      onDemand: onDemand,
      controller: controller,
      automaticInsets: automatic,
      adjustment: adjustment,
      routeContent: scope?.groupedRouteContent == true,
      indicatorBottomInset:
          supportsIndicatorInset && automatic && supplement > 0
          ? supplement
          : null,
      canvas: background == null
          ? null
          : usesBands
          ? const NativeValue.bool(false)
          : NativeValue.fromColor(background),
      contentPadding: usesBands
          ? authored.copyWith(bottom: authored.bottom + supplement)
          : null,

      child: media == null
          ? children
          : MediaQuery(
              data: consumesSafeArea
                  ? media.removePadding(
                      removeLeft: true,
                      removeTop: true,
                      removeRight: true,
                      removeBottom: true,
                    )
                  : media,
              child: children,
            ),
    );
    if (!usesBands) return SizedBox.expand(child: table);

    return SizedBox.expand(
      child: _UIKitGroupedCanvas(
        background: background,

        child: Padding(
          padding: EdgeInsets.only(left: authored.left, right: authored.right),

          child: table,
        ),
      ),
    );
  }
}

class _UIKitGroupedCanvas extends NativeControl {
  const _UIKitGroupedCanvas({required this.background, required super.child});

  final Color? background;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'groupedListCanvas': background == null
        ? const NativeValue.bool(true)
        : NativeValue.fromColor(background!),
  };
}

class _UIKitGroupedBands extends StatelessWidget {
  const _UIKitGroupedBands({required this.ordinary});

  final List<(int, Widget)> ordinary;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        for (final (slot, child) in ordinary)
          _UIKitGroupedAnchor(
            key: child.key == null ? null : ValueKey<Key>(child.key!),
            slot: slot,

            child: child,
          ),
      ],
    );
  }
}

class _UIKitGroupedAnchor extends NativeControl {
  const _UIKitGroupedAnchor({
    super.key,
    required this.slot,
    required super.child,
  });

  final int slot;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'groupedListContentSlot': NativeValue.int(slot),
  };
}

class _UIKitGroupedList extends NativeControl {
  const _UIKitGroupedList({
    required this.descriptor,
    required this.onAction,
    this.onDemand,
    this.controller,
    this.canvas,
    this.contentPadding,
    this.automaticInsets = false,
    this.adjustment,
    this.routeContent = false,
    this.indicatorBottomInset,
    super.child,
  });

  final String descriptor;
  final void Function([Object?]) onAction;
  final void Function([Object?])? onDemand;
  final ScrollController? controller;
  final NativeValue? canvas;
  final EdgeInsets? contentPadding;
  final bool automaticInsets;
  final int? adjustment;
  final bool routeContent;
  final double? indicatorBottomInset;

  @override
  NativeViewType get viewType => const NativeViewType('NativeGroupedList');

  @override
  Map<String, NativeValue> get properties => {
    'groupedList': NativeValue.string(descriptor),
    'groupedListCanvas': ?canvas,
    if (adjustment case final mode?)
      'contentInsetAdjustmentBehavior': NativeValue.int(mode),
    if (automaticInsets)
      'groupedListAutomaticInsets': const NativeValue.bool(true),
    if (routeContent) 'contentScrollView': const NativeValue.bool(true),
    if (indicatorBottomInset case final inset?)
      'groupedListIndicatorBottomInset': NativeValue.double(inset),
    if (contentPadding case final padding?) ...{
      'contentPaddingTop': NativeValue.double(padding.top),
      'contentPaddingBottom': NativeValue.double(padding.bottom),
    },
  };

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SingleChildScrollLayoutNode();

  @override
  Map<String, Function> get callbacks => {
    'groupedListAction': onAction,
    'groupedListDemand': ?onDemand,
  };

  @override
  NativeControlElement createElement() => _UIKitGroupedListElement(this);
}

class _UIKitGroupedListElement extends NativeControlElement
    implements ScrollPosition {
  _UIKitGroupedListElement(_UIKitGroupedList super.widget);

  ScrollController? _controller;
  double? _initialOffset;
  bool _hasMetrics = false;
  double _pixels = 0;
  double _confirmedPixels = 0;
  double _maximum = 0;

  Object? _scrollCommand;
  bool _jumpPending = false;
  Completer<void>? _pendingAnimation;
  Completer<void>? _activeAnimation;

  @override
  Map<String, Function> get callbacks => {
    ...super.callbacks,
    if (_controller != null) ...{
      'groupedListScroll': _receiveMetrics,
      'scrollAnimationEnd': _receiveCompletion,
    },
  };

  @override
  double get pixels => _pixels;

  @override
  double get maxScrollExtent => _maximum;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _bindController((widget as _UIKitGroupedList).controller);
  }

  @override
  void update(NativeControl newWidget) {
    final previous = (widget as _UIKitGroupedList).controller;
    super.update(newWidget);
    final next = (newWidget as _UIKitGroupedList).controller;
    if (!identical(previous, next)) _bindController(next);
  }

  @override
  void unmount() {
    _replaceController(null);
    super.unmount();
  }

  @override
  void detachController(ScrollController controller) {
    if (identical(_controller, controller)) _bindController(null);
  }

  void _bindController(ScrollController? next) {
    if (identical(_controller, next)) return;
    final observedBefore = _controller != null;
    _replaceController(next);
    if (observedBefore != (_controller != null)) {
      root.markEventsChanged(nativeId);
    }
    _applyInitialOffset();
  }

  void _replaceController(ScrollController? next) {
    if (next != null && !next.initialScrollOffset.isFinite) {
      throw ArgumentError.value(
        next.initialScrollOffset,
        'initialScrollOffset',
        'must be finite',
      );
    }
    _controller?.detach(this);
    _scrollCommand = null;
    _jumpPending = false;
    _settleAnimations();

    _controller = null;
    next?.attach(this);
    _controller = next;
    _initialOffset = next?.initialScrollOffset;
  }

  void _applyInitialOffset() {
    if (!_hasMetrics || _initialOffset == null) return;
    final requested = _initialOffset!;
    _initialOffset = null;
    _jump(requested, notify: false, clampAtNativeLayout: true);
  }

  void _receiveMetrics([Object? payload]) {
    if (_controller == null || payload is! Uint8List || payload.length != 16) {
      return;
    }
    final data = ByteData.sublistView(payload);
    final offset = data.getFloat64(0, Endian.little);
    final maximum = data.getFloat64(8, Endian.little);
    if (!offset.isFinite ||
        !maximum.isFinite ||
        offset < 0 ||
        maximum < offset) {
      return;
    }

    final previousPixels = _pixels;
    final previousMaximum = _maximum;
    _hasMetrics = true;
    _maximum = maximum;
    _confirmedPixels = offset;
    if (!_jumpPending) _pixels = offset;
    _applyInitialOffset();
    if (previousPixels != _pixels || previousMaximum != _maximum) {
      notifyListeners();
    }
  }

  void _receiveCompletion([Object? payload]) {
    final active = _activeAnimation;
    if (active == null ||
        _controller == null ||
        payload is! Uint8List ||
        payload.length != 8) {
      return;
    }
    _activeAnimation = null;
    if (identical(_scrollCommand, active)) _scrollCommand = null;
    active.complete();
  }

  @override
  void jumpTo(double value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'offset', 'must be finite');
    }
    _initialOffset = null;
    _settleAnimations();
    _jump(value, notify: true);
  }

  void _jump(
    double value, {
    required bool notify,
    bool clampAtNativeLayout = false,
  }) {
    final clamped = value.clamp(0.0, _maximum);
    final nativeOffset = clampAtNativeLayout
        ? (value < 0 ? 0.0 : value)
        : clamped;
    final command = Object();
    _scrollCommand = command;
    _jumpPending = true;
    _pixels = clamped;
    bool isCurrent() => isActive && identical(_scrollCommand, command);

    root.queueMutation(
      ScrollToMutation(id: nativeId, offset: nativeOffset, animated: false),
      isCurrent: isCurrent,
      onSuccess: () {
        if (!isCurrent()) return;
        _jumpPending = false;
        _setPixels(clamped);
      },
      onFailure: () {
        if (isCurrent()) _setPixels(_confirmedPixels);
      },
    );
    if (notify) notifyListeners();
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    if (!to.isFinite ||
        duration.isNegative ||
        duration.inMicroseconds > maxNativeScrollAnimationDurationMicros) {
      throw ArgumentError('Invalid grouped ListView scroll animation.');
    }
    final curveId = curveToWireId(curve);
    if (duration == Duration.zero) {
      jumpTo(to);
      return Future<void>.value();
    }

    _initialOffset = null;
    _settleAnimations();
    _jumpPending = false;
    final animation = Completer<void>();
    _pendingAnimation = animation;
    _scrollCommand = animation;
    bool isCurrent() => isActive && identical(_scrollCommand, animation);

    root.queueMutation(
      ScrollToMutation(
        id: nativeId,
        offset: to.clamp(0.0, _maximum),
        animated: true,
        duration: duration,
        curveId: curveId,
      ),
      isCurrent: isCurrent,
      onSuccess: () {
        if (!isCurrent()) return;
        _pendingAnimation = null;
        _activeAnimation = animation;
      },
    );
    return animation.future;
  }

  void _settleAnimations() {
    _pendingAnimation?.complete();
    _activeAnimation?.complete();
    _pendingAnimation = null;
    _activeAnimation = null;
  }

  void _setPixels(double value) {
    if (_pixels == value) return;
    _pixels = value;
    notifyListeners();
  }

  @override
  void notifyListeners() => _controller?.notifyListeners();
}

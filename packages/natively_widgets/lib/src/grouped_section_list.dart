import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'curves.dart';
import 'directionality.dart';
import 'list_tile.dart';
import 'native_control.dart';
import 'scroll_controller.dart'
    show
        ScrollController,
        ScrollPosition,
        maxNativeScrollAnimationDurationMicros;
import 'section.dart';
import 'sized_box.dart';
import 'text.dart';

typedef GroupedSection = ({
  Key? key,
  String? header,
  String? footer,
  List<({ListTile tile, List<Object?> fields})> rows,
});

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
    final rows = <({ListTile tile, List<Object?> fields})>[];

    for (final child in children) {
      if (child is! ListTile || child.runtimeType != ListTile) {
        throw UnsupportedError(
          'ListTile cannot be mixed with ordinary section rows.',
        );
      }
      if (child.key case final key? when !rowKeys.add(key)) {
        throw ArgumentError('Duplicate ListTile key $key in one Section.');
      }
      rows.add((
        tile: child,
        fields: describeGroupedListRow(child, context, host),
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
  const UIKitGroupedSectionList({required this.sections, this.controller});

  final List<GroupedSection> sections;
  final ScrollController? controller;

  @override
  State<UIKitGroupedSectionList> createState() =>
      _UIKitGroupedSectionListState();
}

class _UIKitGroupedSectionListState extends State<UIKitGroupedSectionList> {
  Map<Object, int> _sectionIDs = {};
  Map<(Object, Object), int> _rowIDs = {};
  Map<int, ListTile> _rows = {};
  int _lastID = 0;

  @override
  Widget build(BuildContext context) {
    final sections = <Object>[];
    final sectionIDs = <Object, int>{};
    final rowIDs = <(Object, Object), int>{};
    final rows = <int, ListTile>{};
    var lastID = _lastID;

    for (final (index, section) in widget.sections.indexed) {
      final sectionKey = section.key ?? index;
      final sectionRows = <Object>[];
      for (final (localIndex, row) in section.rows.indexed) {
        final key = (sectionKey, row.tile.key ?? localIndex);
        final id = _rowIDs[key] ?? ++lastID;
        rowIDs[key] = id;
        rows[id] = row.tile;
        sectionRows.add([id, row.fields]);
      }

      final id = _sectionIDs[sectionKey] ?? ++lastID;
      sectionIDs[sectionKey] = id;
      sections.add([id, section.header, section.footer, sectionRows]);
    }

    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final encoded = jsonEncode([1, rtl, sections]);
    if (lastID > 0xffffffff || utf8.encode(encoded).length > 65535) {
      throw ArgumentError(
        'Native grouped ListView exceeds the descriptor limit.',
      );
    }

    _sectionIDs = sectionIDs;
    _rowIDs = rowIDs;
    _rows = rows;
    _lastID = lastID;

    return SizedBox.expand(
      child: _UIKitGroupedList(
        descriptor: encoded,
        onAction: _handleNativeAction,
        controller: widget.controller,
      ),
    );
  }

  void _handleNativeAction([Object? payload]) {
    if (payload is! Uint8List || payload.length != 5) return;
    final id = ByteData.sublistView(payload).getUint32(1, Endian.little);
    final row = _rows[id];
    if (row == null) return;

    if (payload[0] == 0 && row.enabled) {
      row.onTap?.call();
    } else if (payload[0] == 1) {
      activateGroupedListAccessory(row);
    }
  }
}

class _UIKitGroupedList extends NativeControl {
  const _UIKitGroupedList({
    required this.descriptor,
    required this.onAction,
    this.controller,
  });

  final String descriptor;
  final void Function([Object?]) onAction;
  final ScrollController? controller;

  @override
  NativeViewType get viewType => const NativeViewType('NativeGroupedList');

  @override
  Map<String, NativeValue> get properties => {
    'groupedList': NativeValue.string(descriptor),
  };

  @override
  Map<String, Function> get callbacks => {'groupedListAction': onAction};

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

import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'indexed_stack.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'text.dart';

/// Describes one segment of a [SegmentedButton].
class ButtonSegment<T> {
  const ButtonSegment({required this.value, this.label, this.enabled = true});

  final T value;

  /// A nonempty single-line plain [Text] used as the native accessible title.
  final Widget? label;

  final bool enabled;
}

/// A horizontal single-selection control with platform appearance and input.
///
/// Provide exactly one listed value in [selected]. An activation proposes a
/// new set through [onSelectionChanged]. Keep [selected] unchanged to reject
/// that proposal. A null callback disables the whole control.
class SegmentedButton<T> extends StatefulWidget {
  const SegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  /// Whether the mounted native host provides stock segmented controls.
  static bool isSupported(BuildContext context) {
    for (
      Element? element = context is Element ? context : null;
      element != null;
      element = element.parent
    ) {
      if (element is NativeControlRootElement) {
        return element.segmentedButtonVersion == 1;
      }
      if (element is NativeControlElement) {
        return element.root.segmentedButtonVersion == 1;
      }
    }
    return false;
  }

  @override
  State<SegmentedButton<T>> createState() => _SegmentedButtonState<T>();
}

class _SegmentedButtonState<T> extends State<SegmentedButton<T>> {
  static final _lineBreak = RegExp(r'[\x00\r\n\u0085\u2028\u2029]');
  final _tokens = <T, int>{};
  int _lastToken = 0;

  @override
  Widget build(BuildContext context) {
    final byValue = <T, ({String title, bool enabled})>{};
    for (final segment in widget.segments) {
      if (byValue.containsKey(segment.value)) {
        throw ArgumentError('SegmentedButton requires unique segment values.');
      }
      byValue[segment.value] = (
        title: _plainTitle(segment.label),
        enabled: segment.enabled,
      );
    }
    if (widget.selected.length != 1 ||
        !byValue.containsKey(widget.selected.single)) {
      throw ArgumentError(
        'SegmentedButton requires exactly one listed value in selected.',
      );
    }

    final proposedTokens = <T, int>{};
    final valuesByToken = <int, ({T value, bool enabled})>{};
    final descriptorRows = <List<Object>>[];
    var lastToken = _lastToken;
    for (final entry in byValue.entries) {
      final token = _tokens[entry.key] ?? ++lastToken;
      if (token > 0x7fffffff) {
        throw StateError('SegmentedButton exhausted its segment tokens.');
      }

      proposedTokens[entry.key] = token;
      valuesByToken[token] = (value: entry.key, enabled: entry.value.enabled);
      descriptorRows.add([token, entry.value.title, entry.value.enabled]);
    }
    final descriptor = jsonEncode([1, descriptorRows]);
    if (utf8.encode(descriptor).length > 32768) {
      throw ArgumentError(
        'SegmentedButton titles exceed the native descriptor limit.',
      );
    }

    _tokens
      ..clear()
      ..addAll(proposedTokens);
    _lastToken = lastToken;
    return _SegmentedControl<T>(
      descriptor: descriptor,
      titles: jsonEncode([for (final entry in byValue.values) entry.title]),
      segments: valuesByToken,
      selected: proposedTokens[widget.selected.single]!,
      direction: Directionality.maybeOf(context),
      onSelectionChanged: widget.onSelectionChanged,
    );
  }

  static String _plainTitle(Widget? label) {
    if (label.runtimeType == Text && label is Text) {
      final title = label.data;
      if (title != null &&
          title.trim().isNotEmpty &&
          !_lineBreak.hasMatch(title) &&
          label.key == null &&
          label.style == null &&
          label.textAlign == null &&
          label.textDirection == null &&
          label.semanticsLabel == null &&
          (label.maxLines == null || label.maxLines == 1) &&
          label.softWrap == null &&
          label.overflow == null &&
          label.textScaleFactor == null &&
          label.textScaler == null) {
        return title;
      }
    }
    throw UnsupportedError(
      'ButtonSegment.label must be a nonempty single-line plain Text. '
      'The native title supplies the accessible label and uses platform typography.',
    );
  }
}

class _SegmentedControl<T> extends NativeControl {
  const _SegmentedControl({
    required this.descriptor,
    required this.titles,
    required this.segments,
    required this.selected,
    required this.direction,
    required this.onSelectionChanged,
  });

  final String descriptor;
  final String titles;
  final Map<int, ({T value, bool enabled})> segments;
  final int selected;
  final TextDirection? direction;
  final ValueChanged<Set<T>>? onSelectionChanged;

  @override
  NativeViewType get viewType => const NativeViewType('NativeSegmentedButton');

  @override
  Map<String, NativeValue> get properties => {
    'segmentDescriptor': NativeValue.string(descriptor),
    'segmentSelection': NativeValue.int(selected),
    'enabled': NativeValue.bool(onSelectionChanged != null),
    if (direction case final textDirection?)
      'textDirection': NativeValue.string(textDirection.name),
  };

  @override
  NativeControlElement createElement() => _SegmentedElement<T>(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _SegmentedLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final measurement = root.measurementContext;
    if (root.segmentedButtonVersion != 1 || measurement == null) {
      throw UnsupportedError(
        'SegmentedButton requires native capability 1 and intrinsic measurement. '
        'Rebuild the native host or use SegmentedButton.isSupported(context).',
      );
    }
    (node as _SegmentedLayoutNode).configure(
      SegmentedButtonMeasurementRequest(
        measurement.metricContextSerial,
        titles,
      ),
    );
  }
}

class _SegmentedElement<T> extends NativeControlElement {
  _SegmentedElement(_SegmentedControl<T> super.widget);

  @override
  Map<String, Function> get callbacks => {'segmentChanged': _changed};

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) =>
      markNeedsBuild();

  void _changed(Object? event) {
    if (event is! Uint8List || event.length != 4) {
      throw const FormatException('Invalid native segmentChanged payload.');
    }
    final token = ByteData.sublistView(event).getUint32(0, Endian.little);
    if (token == 0 || token > 0x7fffffff) {
      throw const FormatException('Invalid native segmentChanged token.');
    }
    if (!mounted) return;

    root.adoptNativeProperties(
      nativeId,
      {'segmentSelection': NativeValue.int(token)},
      () {
        final configuration = widget as _SegmentedControl<T>;
        final segment = configuration.segments[token];
        if (segment == null ||
            !segment.enabled ||
            token == configuration.selected ||
            !isIndexedStackBranchVisible(this) ||
            !NavigationActivity.acceptsNativeAction(this)) {
          return;
        }
        configuration.onSelectionChanged?.call({segment.value});
      },
    );
  }
}

class _SegmentedLayoutNode extends LayoutNode {
  _SegmentedLayoutNode(this.measurement);

  final IntrinsicMeasurementService? measurement;
  SegmentedButtonMeasurementRequest? _request;

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

  void configure(SegmentedButtonMeasurementRequest request) {
    if (_request == request) return;
    _request = request;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final service = measurement;
    if (service == null) {
      throw StateError('SegmentedButton requires native measurement.');
    }

    final fit = service.measureSegmentedButton(_request!).size;
    final offer = constraints!;
    if (!fit.width.isFinite ||
        !fit.height.isFinite ||
        fit.width <= 0 ||
        fit.height <= 0 ||
        fit.width > offer.maxWidth ||
        fit.height > offer.maxHeight) {
      throw StateError(
        'Cannot fit the native SegmentedButton of size $fit in $offer.',
      );
    }
    size = offer.constrain(fit);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

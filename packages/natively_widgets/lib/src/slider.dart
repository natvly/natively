import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'indexed_stack.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'padding.dart';

/// A controlled continuous slider with native touch and accessibility.
///
/// Give the slider a bounded width. It fits the native track to that width.
/// The native thumb follows the active gesture while [onChanged] reports
/// proposals. The current [value] is reconciled when tracking ends.
class Slider extends StatelessWidget {
  const Slider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.padding,
    this.semanticsLabel,
  });

  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final EdgeInsetsGeometry? padding;
  final String? semanticsLabel;

  static final _nativeFloat = Float32List(1);

  bool get _enabled => onChanged != null && min != max;

  double get _position {
    if (value == min) return 0;
    if (value == max) return 1;

    final span = max - min;
    final fraction = span.isFinite
        ? (value - min) / span
        : (value / 2 - min / 2) / (max / 2 - min / 2);
    _nativeFloat[0] = fraction;
    return _nativeFloat[0];
  }

  double _valueAt(double position) {
    if (position == 0) return min;
    if (position == 1) return max;
    return (min * (1 - position) + max * position).clamp(min, max);
  }

  /// Whether this native host binary supports the Slider contract.
  static bool isSupported(BuildContext context) {
    for (
      Element? element = context is Element ? context : null;
      element != null;
      element = element.parent
    ) {
      if (element is NativeControlRootElement) {
        return element.sliderVersion == 1;
      }
      if (element is NativeControlElement) {
        return element.root.sliderVersion == 1;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!min.isFinite ||
        !max.isFinite ||
        !value.isFinite ||
        min > max ||
        value < min ||
        value > max) {
      throw ArgumentError(
        'Slider requires a finite value within finite ordered endpoints.',
      );
    }
    return Padding(
      padding: padding ?? EdgeInsets.zero,

      child: _SliderControl(this, Directionality.maybeOf(context)),
    );
  }
}

class _SliderControl extends NativeControl {
  const _SliderControl(this.configuration, this.direction);

  final Slider configuration;
  final TextDirection? direction;

  @override
  NativeViewType get viewType => const NativeViewType('NativeSlider');

  @override
  Map<String, NativeValue> get properties => {
    'sliderPosition': NativeValue.double(configuration._position),
    'enabled': NativeValue.bool(configuration._enabled),
    if (direction case final textDirection?)
      'textDirection': NativeValue.string(textDirection.name),
    if (configuration.semanticsLabel case final label?)
      'semanticsLabel': NativeValue.string(label),
  };

  @override
  NativeControlElement createElement() => _SliderElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _SliderLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final measurement = root.measurementContext;
    if (root.sliderVersion != 1 || measurement == null) {
      throw UnsupportedError(
        'Slider requires native capability 1 and intrinsic measurement. '
        'Rebuild the native host or choose a fallback with Slider.isSupported(context).',
      );
    }
    (node as _SliderLayoutNode).configure(measurement.metricContextSerial);
  }
}

class _SliderElement extends NativeControlElement {
  _SliderElement(_SliderControl super.widget);

  double? _lastProposal;

  @override
  Map<String, Function> get callbacks => {'sliderChanged': _changed};

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) =>
      markNeedsBuild();

  void _changed(Object? event) {
    if (event is! Uint8List || event.length != 5 || event[0] > 2) {
      throw const FormatException('Invalid native sliderChanged payload.');
    }
    final position = ByteData.sublistView(event).getFloat32(1, Endian.little);
    if (!position.isFinite || position < 0 || position > 1) {
      throw const FormatException('Invalid native sliderChanged position.');
    }
    if (!mounted) return;

    final phase = event[0];
    if (phase == 0) {
      if (_lastProposal != position) {
        _lastProposal = position;
        _propose(position);
      }
      return;
    }

    // The native value can have changed even when a canceled interaction
    // didn't produce a final proposal or the app never rebuilt its widget.
    _lastProposal = null;
    root.adoptNativeProperties(
      nativeId,
      {'sliderPosition': NativeValue.double(position)},
      () {
        if (phase == 2) _propose(position);
      },
    );
  }

  void _propose(double position) {
    final configuration = (widget as _SliderControl).configuration;
    if (configuration._enabled &&
        position != configuration._position &&
        isIndexedStackBranchVisible(this) &&
        NavigationActivity.acceptsNativeAction(this)) {
      configuration.onChanged!.call(configuration._valueAt(position));
    }
  }
}

class _SliderLayoutNode extends LayoutNode {
  _SliderLayoutNode(this.measurement);

  final IntrinsicMeasurementService? measurement;
  int? _serial;

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

  void configure(int serial) {
    if (_serial == serial) return;
    _serial = serial;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final offer = constraints!;
    final width = offer.maxWidth;
    if (!width.isFinite || width <= 0) {
      throw StateError(
        'Slider requires a bounded positive width. Received $offer.',
      );
    }
    final service = measurement;
    if (service == null) {
      throw StateError('Slider requires native intrinsic measurement.');
    }
    final fit = service
        .measureSlider(SliderMeasurementRequest(_serial!, width))
        .size;
    if (fit.width != width || !fit.height.isFinite || fit.height <= 0) {
      throw StateError('Invalid native Slider fit $fit for width $width.');
    }
    if (offer.maxHeight < fit.height) {
      throw StateError(
        'Slider needs bounds that can contain its height ${fit.height}. Received $offer.',
      );
    }
    size = offer.constrain(fit);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

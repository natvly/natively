import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'native_control.dart';

/// Reports progress with the platform's native indicator.
///
/// A numeric [value] displays a bar. A null value displays a UIKit activity
/// spinner on iOS and an indeterminate Material bar on Android. On iOS the
/// change also affects the indicator's fitted height.
class LinearProgressIndicator extends StatelessWidget {
  const LinearProgressIndicator({super.key, this.value, this.semanticsLabel});

  /// Finite progress, clamped to zero through one, or null for unknown work.
  final double? value;

  /// Accessible name of the native indicator.
  final String? semanticsLabel;

  /// Whether the current host binary can present both native modes.
  static bool isSupported(BuildContext context) {
    for (
      Element? element = context is Element ? context : null;
      element != null;
      element = element.parent
    ) {
      if (element is NativeControlRootElement) {
        return element.linearProgressVersion == 1;
      }
      if (element is NativeControlElement) {
        return element.root.linearProgressVersion == 1;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final requested = value;
    if (requested != null && !requested.isFinite) {
      throw ArgumentError.value(requested, 'value', 'must be finite or null');
    }
    return _LinearProgressControl(
      value: requested?.clamp(0.0, 1.0),
      direction: Directionality.maybeOf(context),
      semanticsLabel: semanticsLabel,
    );
  }
}

class _LinearProgressControl extends NativeControl {
  const _LinearProgressControl({
    this.value,
    this.direction,
    this.semanticsLabel,
  });

  final double? value;
  final TextDirection? direction;
  final String? semanticsLabel;

  @override
  NativeViewType get viewType => const NativeViewType('NativeLinearProgress');

  @override
  Map<String, NativeValue> get properties => {
    if (value case final progress?)
      'linearProgressValue': NativeValue.double(progress),
    if (direction case final textDirection?)
      'textDirection': NativeValue.string(textDirection.name),
    if (semanticsLabel case final label?)
      'semanticsLabel': NativeValue.string(label),
  };

  @override
  NativeControlElement createElement() => _LinearProgressElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _LinearProgressLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final measurement = root.measurementContext;
    if (root.linearProgressVersion != 1 || measurement == null) {
      throw UnsupportedError(
        'LinearProgressIndicator requires native capability 1 and intrinsic measurement. '
        'Rebuild the native host or choose a fallback with LinearProgressIndicator.isSupported(context).',
      );
    }
    (node as _LinearProgressLayoutNode).configure(
      measurement.metricContextSerial,
      value == null,
    );
  }
}

class _LinearProgressElement extends NativeControlElement {
  _LinearProgressElement(_LinearProgressControl super.widget);

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) =>
      markNeedsBuild();
}

class _LinearProgressLayoutNode extends LayoutNode {
  _LinearProgressLayoutNode(this.measurement);

  final IntrinsicMeasurementService? measurement;
  int? _serial;
  bool _indeterminate = true;

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

  void configure(int serial, bool indeterminate) {
    if (_serial == serial && _indeterminate == indeterminate) return;
    _serial = serial;
    _indeterminate = indeterminate;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final offer = constraints!;
    final width = offer.maxWidth;
    if (!width.isFinite || width <= 0) {
      throw StateError(
        'LinearProgressIndicator requires a bounded positive width. Received $offer.',
      );
    }
    final service = measurement;
    if (service == null) {
      throw StateError(
        'LinearProgressIndicator requires native intrinsic measurement.',
      );
    }
    final fit = service
        .measureLinearProgress(
          LinearProgressMeasurementRequest(_serial!, width, _indeterminate),
        )
        .size;
    if (fit.width != width ||
        !fit.height.isFinite ||
        fit.height <= 0 ||
        offer.maxHeight < fit.height) {
      throw StateError(
        'Cannot fit the native linear progress indicator of size $fit in $offer.',
      );
    }
    size = offer.constrain(fit);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

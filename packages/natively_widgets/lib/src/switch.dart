import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'indexed_stack.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'padding.dart';

/// A controlled Boolean switch backed by UISwitch or MaterialSwitch.
///
/// The platform owns the control's appearance, touch gestures and accessible
/// on/off state. A completed native change proposes a new [value] to the app.
/// To accept it, rebuild with that value. A rejected proposal restores the
/// configured value in the next native commit, even when the callback did not
/// request a rebuild.
///
/// The parent must be able to contain the stock native control's fitted size.
/// Use [isSupported] to choose an alternative on older native host binaries.
class Switch extends StatelessWidget {
  const Switch({
    super.key,
    required this.value,
    required this.onChanged,
    this.padding,
    this.semanticsLabel,
  });

  /// The requested on/off value. Programmatic updates do not call [onChanged].
  final bool value;

  /// A completed user change. Null disables control activation.
  final ValueChanged<bool>? onChanged;

  /// Structural padding outside the native control, resolved by [Padding].
  /// Null adds no padding.
  final EdgeInsetsGeometry? padding;

  /// Accessible name. The native control provides its role, state and actions.
  final String? semanticsLabel;

  /// Whether this context's native host has the required switch capability.
  ///
  /// Use this when providing an app-authored fallback for an older host binary.
  static bool isSupported(BuildContext context) {
    for (
      Element? element = context is Element ? context : null;
      element != null;
      element = element.parent
    ) {
      if (element is NativeControlRootElement) {
        return element.switchVersion == 1;
      }
      if (element is NativeControlElement) {
        return element.root.switchVersion == 1;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.zero,

      child: _SwitchControl(this),
    );
  }
}

class _SwitchControl extends NativeControl {
  const _SwitchControl(this.configuration);

  final Switch configuration;

  @override
  NativeViewType get viewType => const NativeViewType('NativeSwitch');

  @override
  Map<String, NativeValue> get properties => {
    'checked': NativeValue.bool(configuration.value),
    'enabled': NativeValue.bool(configuration.onChanged != null),
    if (configuration.semanticsLabel case final label?)
      'semanticsLabel': NativeValue.string(label),
  };

  @override
  NativeControlElement createElement() => _SwitchElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _SwitchLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final measurement = root.measurementContext;
    if (root.switchVersion != 1 || measurement == null) {
      throw UnsupportedError(
        'Switch requires native capability 1 and intrinsic measurement. '
        'Rebuild the native host or use Switch.isSupported(context) '
        'to provide an alternative.',
      );
    }
    (node as _SwitchLayoutNode).configure(measurement.metricContextSerial);
  }
}

class _SwitchElement extends NativeControlElement {
  _SwitchElement(_SwitchControl super.widget);

  @override
  Map<String, Function> get callbacks => {'switchChanged': _changed};

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) =>
      markNeedsBuild();

  void _changed(Object? event) {
    if (event is! Uint8List || event.length != 1 || event[0] > 1) {
      throw const FormatException('Invalid native switchChanged payload.');
    }
    if (!mounted) return;
    final proposed = event[0] == 1;

    // Compare the next Dart configuration with the native control's actual
    // terminal value. A rejection can require a write even without a rebuild.
    root.adoptNativeProperties(
      nativeId,
      {'checked': NativeValue.bool(proposed)},
      () {
        final configuration = (widget as _SwitchControl).configuration;
        // A programmatic value change may already have met the user's intent
        // while the native gesture was still in progress.
        if (proposed != configuration.value &&
            isIndexedStackBranchVisible(this) &&
            NavigationActivity.acceptsNativeAction(this)) {
          configuration.onChanged?.call(proposed);
        }
      },
    );
  }
}

class _SwitchLayoutNode extends LayoutNode {
  _SwitchLayoutNode(this.measurement);

  final IntrinsicMeasurementService? measurement;
  SwitchMeasurementRequest? _request;

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

  void configure(int serial) {
    final request = SwitchMeasurementRequest(serial);
    if (_request == request) return;
    _request = request;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final service = measurement;
    if (service == null) {
      throw StateError('Switch requires native intrinsic measurement.');
    }
    final intrinsic = service.measureSwitch(_request!).size;
    final offer = constraints!;

    if (!intrinsic.isFinite || intrinsic.width <= 0 || intrinsic.height <= 0) {
      throw StateError('Invalid native Switch size: $intrinsic.');
    }
    if (offer.maxWidth < intrinsic.width ||
        offer.maxHeight < intrinsic.height) {
      throw StateError(
        'Switch needs bounds that can contain its native size $intrinsic. '
        'Received $offer.',
      );
    }
    size = offer.constrain(intrinsic);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

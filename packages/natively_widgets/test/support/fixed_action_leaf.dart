import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/src/native_control.dart';

/// Raw transport fixture for tests that supply tight geometry and no native
/// measurement service. Exercises native event identity without label fitting.
class FixedActionLeaf extends NativeControl {
  const FixedActionLeaf({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final void Function()? onPressed;

  @override
  NativeViewType get viewType => const NativeViewType('UIButton');

  @override
  Map<String, NativeValue> get properties => {
    'title': NativeStringValue(label),
    'enabled': NativeBoolValue(onPressed != null),
  };

  @override
  Map<String, void Function()> get callbacks => {'onPressed': ?onPressed};
}

import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';
import 'text_button.dart';

/// An experimental native UIKit/Android button under finite tight constraints.
///
/// A null [onPressed] disables the native control. This Natively-specific API
/// does not implement Flutter's Material button families. Standalone geometry
/// requires finite tight constraints; AppBar hosting uses constrained native fitting.
class Button extends NativeControl {
  const Button({
    super.key,
    required this.label,
    required this.onPressed,
    this.ios,
  });

  /// Optional UIKit configuration; null keeps the native default. Android retains
  /// its own appearance. A bar-item configuration requires AppBar hosting.
  final IOSButtonConfiguration? ios;

  @override
  NativeControlElement createElement() =>
      TextButton.createConfiguredElement(this);

  /// Plain native title, including its accessibility label.
  final String label;

  /// Native activation callback. Required but nullable: null disables the control
  /// and removes activation delivery. It is not invoked by a rebuild.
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

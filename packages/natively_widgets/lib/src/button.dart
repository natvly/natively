import 'package:natively_native_model/natively_native_model.dart';
import 'native_control.dart';

/// Natively-specific experimental iOS button with a logical press callback.
/// Requires finite tight constraints. This is not a Flutter Button API.
class Button extends NativeControl {
  const Button({super.key, required this.title, required this.onPressed});
  final String title;
  final void Function() onPressed;
  @override
  NativeViewType get viewType => const NativeViewType('UIButton');
  @override
  Map<String, NativeValue> get properties => {
    'title': NativeStringValue(title),
  };
  @override
  Map<String, void Function()> get callbacks => {'onPressed': onPressed};
}

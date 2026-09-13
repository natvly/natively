import 'package:natively_native_model/natively_native_model.dart';
import 'native_control.dart';

/// Experimental iOS text display under finite tight constraints.
/// Typography and intrinsic measurement are intentionally unsupported in Phase 4.
class Text extends NativeControl {
  const Text(this.data, {super.key});
  final String data;
  @override
  NativeViewType get viewType => const NativeViewType('UILabel');
  @override
  Map<String, NativeValue> get properties => {'text': NativeStringValue(data)};
}

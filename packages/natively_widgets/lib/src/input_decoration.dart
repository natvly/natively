// InputDecoration for Natively.
//
// Conforms to docs/API_FIDELITY.md and the Flutter 3.47.2 baseline.

/// The decoration for a [TextField].
///
/// In Phase 13, Natively admits [hintText], which
/// maps directly to native placeholder text on iOS (`UITextField.placeholder`)
/// and Android (`EditText.hint`).
class InputDecoration {
  /// Creates an input decoration with optional hint text.
  const InputDecoration({this.hintText});

  /// Text that suggests what sort of input the field accepts.
  ///
  /// Maps to `UITextField.placeholder` on iOS and `EditText.hint` on Android.
  final String? hintText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InputDecoration && other.hintText == hintText);

  @override
  int get hashCode => hintText.hashCode;

  @override
  String toString() => 'InputDecoration(hintText: "$hintText")';
}

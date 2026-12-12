import 'text_style.dart';

bool _listEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return a == b;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// An immutable span of inline content within a paragraph of text.
///
/// In Natively, inline spans are flattened into a canonical platform-neutral
/// attributed text model that drives both native leaf measurement and native
/// platform view rendering (`UILabel` / `UITextView` on iOS, `TextView` on Android).
abstract class InlineSpan {
  /// Creates an inline span with the given [style].
  const InlineSpan({this.style});

  /// The text style to apply to this span and its descendants.
  final TextStyle? style;

  @override
  bool operator ==(Object other);

  @override
  int get hashCode;
}

/// An immutable span of text within an [InlineSpan] tree.
///
/// A [TextSpan] can contain a plain [text] string, a list of child [InlineSpan]s,
/// or both. Descendant spans inherit and override properties from their ancestors'
/// styles.
class TextSpan extends InlineSpan {
  /// Creates a text span.
  const TextSpan({this.text, this.children, super.style});

  /// The text contained in this span.
  final String? text;

  /// The child spans contained in this span.
  final List<InlineSpan>? children;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextSpan &&
        other.text == text &&
        other.style == style &&
        _listEquals(other.children, children);
  }

  @override
  int get hashCode => Object.hash(
    text,
    style,
    children == null ? null : Object.hashAll(children!),
  );

  @override
  String toString() =>
      'TextSpan(text: $text, style: $style, children: $children)';
}

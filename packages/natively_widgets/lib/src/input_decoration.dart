// InputDecoration and input borders for Natively.
//
// Conforms to docs/API_FIDELITY.md and the Flutter 3.47.2 baseline.

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'borders.dart';
import 'text_style.dart';

/// The border used by an [InputDecoration].
///
/// Natively admits the immutable configuration needed to compose a native
/// editor. Flutter's painting and path APIs remain outside this native-backed
/// surface.
abstract class InputBorder {
  /// Creates an input border with the given side.
  const InputBorder({this.borderSide = BorderSide.none});

  /// A border that draws no line around the input.
  static const InputBorder none = _NoInputBorder();

  /// The line used to draw this border.
  final BorderSide borderSide;

  /// Whether the border surrounds all four sides of the editor.
  bool get isOutline;

  /// Returns a copy with [borderSide] replaced.
  InputBorder copyWith({BorderSide? borderSide});
}

final class _NoInputBorder extends InputBorder {
  const _NoInputBorder() : super(borderSide: BorderSide.none);

  @override
  bool get isOutline => false;

  @override
  InputBorder copyWith({BorderSide? borderSide}) => this;

  @override
  bool operator ==(Object other) => other is _NoInputBorder;

  @override
  int get hashCode => Object.hash(_NoInputBorder, borderSide);

  @override
  String toString() => 'InputBorder.none';
}

/// A border that draws a horizontal line at the bottom of an input.
class UnderlineInputBorder extends InputBorder {
  /// Creates an underline input border.
  const UnderlineInputBorder({
    super.borderSide = const BorderSide(),
    this.borderRadius = const BorderRadius.only(
      topLeft: Radius.circular(4.0),
      topRight: Radius.circular(4.0),
    ),
  });

  /// The corner radii used by the native editor's fill shape.
  final BorderRadius borderRadius;

  @override
  bool get isOutline => false;

  @override
  UnderlineInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
  }) => UnderlineInputBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnderlineInputBorder &&
          other.borderSide == borderSide &&
          other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius);

  @override
  String toString() =>
      'UnderlineInputBorder(borderSide: $borderSide, borderRadius: $borderRadius)';
}

/// A border that draws a rounded rectangle around an input.
class OutlineInputBorder extends InputBorder {
  /// Creates an outline input border.
  const OutlineInputBorder({
    super.borderSide = const BorderSide(),
    this.borderRadius = const BorderRadius.all(Radius.circular(4.0)),
  });

  /// The corner radii of the outline.
  final BorderRadius borderRadius;

  @override
  bool get isOutline => true;

  @override
  OutlineInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
  }) => OutlineInputBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutlineInputBorder &&
          other.borderSide == borderSide &&
          other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius);

  @override
  String toString() =>
      'OutlineInputBorder(borderSide: $borderSide, borderRadius: $borderRadius)';
}

/// The decoration for a `TextField`.
class InputDecoration {
  /// Creates a native-backed input decoration.
  const InputDecoration({
    this.hintText,
    this.hintStyle,
    this.isCollapsed,
    this.filled,
    this.fillColor,
    this.contentPadding,
    this.prefixIcon,
    this.prefix,
    this.suffix,
    this.suffixIcon,
    this.border,
    this.enabledBorder,
    this.focusedBorder,
    this.disabledBorder,
  });

  /// Defines a decoration that adds no minimum height or content padding.
  ///
  /// This is the native-backed subset of Flutter's collapsed constructor. It
  /// retains the native editor and lets that editor own its text interaction;
  /// the editor's intrinsic geometry and native content inset both collapse.
  const InputDecoration.collapsed({
    required this.hintText,
    this.hintStyle,
    this.filled = false,
    this.fillColor,
    this.border = InputBorder.none,
  }) : isCollapsed = true,
       contentPadding = EdgeInsets.zero,
       prefixIcon = null,
       prefix = null,
       suffix = null,
       suffixIcon = null,
       enabledBorder = null,
       focusedBorder = null,
       disabledBorder = null;

  /// Text that suggests what sort of input the field accepts.
  final String? hintText;

  /// Style used for [hintText], independently of the editable text style.
  final TextStyle? hintStyle;

  /// Whether the decoration is the same size as the editable content.
  ///
  /// When true, omitted [contentPadding] resolves to zero and the ordinary
  /// decorated-field minimum height is not imposed.
  final bool? isCollapsed;

  /// Whether the native editor has a fill.
  final bool? filled;

  /// The fill color used when [filled] is true.
  final Color? fillColor;

  /// Insets applied directly by the retained platform editor around its text.
  final EdgeInsetsGeometry? contentPadding;

  /// A leading icon widget.
  ///
  /// This Flutter-compatible constructor parameter is currently not admitted:
  /// a non-null value fails loudly because Natively has no complete symmetric
  /// native accessory mapping for UITextField, UITextView, and EditText.
  final Widget? prefixIcon;

  /// A widget placed immediately before the editable text.
  ///
  /// A non-null value is currently not admitted and fails loudly.
  final Widget? prefix;

  /// A widget placed immediately after the editable text.
  ///
  /// A non-null value is currently not admitted and fails loudly.
  final Widget? suffix;

  /// A widget inside the decoration at its logical trailing end.
  ///
  /// The native editor and accessory occupy disjoint allocations. The accessory
  /// has a parent-constrained 48-unit minimum; style its native controls explicitly.
  /// Material IconTheme and suffixIconConstraints are not admitted.
  final Widget? suffixIcon;

  /// Base border used when a state-specific border is absent.
  final InputBorder? border;

  /// Border used while the field is enabled and not focused.
  final InputBorder? enabledBorder;

  /// Border used while the field is focused.
  final InputBorder? focusedBorder;

  /// Border used while the field is disabled.
  final InputBorder? disabledBorder;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InputDecoration &&
          other.hintText == hintText &&
          other.hintStyle == hintStyle &&
          other.isCollapsed == isCollapsed &&
          other.filled == filled &&
          other.fillColor == fillColor &&
          other.contentPadding == contentPadding &&
          other.prefixIcon == prefixIcon &&
          other.prefix == prefix &&
          other.suffix == suffix &&
          other.suffixIcon == suffixIcon &&
          other.border == border &&
          other.enabledBorder == enabledBorder &&
          other.focusedBorder == focusedBorder &&
          other.disabledBorder == disabledBorder;

  @override
  int get hashCode => Object.hash(
    hintText,
    hintStyle,
    isCollapsed,
    filled,
    fillColor,
    contentPadding,
    prefixIcon,
    prefix,
    suffix,
    suffixIcon,
    border,
    enabledBorder,
    focusedBorder,
    disabledBorder,
  );

  @override
  String toString() =>
      'InputDecoration(hintText: $hintText, hintStyle: $hintStyle, '
      'isCollapsed: $isCollapsed, '
      'filled: $filled, fillColor: $fillColor, contentPadding: $contentPadding, '
      'prefixIcon: $prefixIcon, prefix: $prefix, suffix: $suffix, '
      'suffixIcon: $suffixIcon, '
      'border: $border, enabledBorder: $enabledBorder, '
      'focusedBorder: $focusedBorder, disabledBorder: $disabledBorder)';
}

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

import 'text_overflow.dart';
import 'text_style.dart';

/// Inherited native paragraph defaults for Text and Text.rich on both platforms.
///
/// Explicit Text values override this scope. A replacement scope with null
/// maxLines removes an inherited cap; [merge] preserves unspecified values.
/// Missing scopes retain Natively's system-font defaults, not Material typography.
/// textWidthBasis/textHeightBehavior remain outside the admitted surface.
class DefaultTextStyle extends InheritedWidget {
  const DefaultTextStyle({
    super.key,
    required this.style,
    this.textAlign,
    this.softWrap = true,
    this.overflow = TextOverflow.clip,
    this.maxLines,
    required super.child,
  }) : assert(maxLines == null || maxLines > 0);

  /// Value returned by [of] when there is no scope. It uses an empty
  /// [TextStyle], native alignment, soft wrapping, clipping and no line cap.
  /// Reading its values is valid, but mounting this widget throws.
  const DefaultTextStyle.fallback({super.key})
    : style = const TextStyle(),
      textAlign = null,
      softWrap = true,
      overflow = TextOverflow.clip,
      maxLines = null,
      super(child: const _FallbackChild());

  /// Native visual defaults, merged by inheriting Text styles and [merge].
  /// Replacing this scope restores fields absent from the replacement style.
  final TextStyle style;

  /// Default alignment; null uses native natural alignment. Explicit Text wins.
  final TextAlign? textAlign;

  /// Native soft wrapping, true by default; explicit newlines remain when false.
  final bool softWrap;

  /// Default overflow, below explicit Text and resolved style.
  final TextOverflow overflow;

  /// Positive native line cap, or null for unlimited. Replace, rather than merge,
  /// this scope with null to remove its cap. Explicit Text.maxLines wins.
  final int? maxLines;

  /// Subscribes to the nearest text style scope and returns its widget.
  /// Returns null when the context has no such ancestor.
  static DefaultTextStyle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DefaultTextStyle>();

  /// Subscribes to the nearest scope, or returns [DefaultTextStyle.fallback]
  /// for reading defaults when no scope is present.
  static DefaultTextStyle of(BuildContext context) =>
      maybeOf(context) ?? const DefaultTextStyle.fallback();

  /// Builds a scope that resolves its parent at build time. Non-null scalar
  /// arguments override the parent and [style] uses [TextStyle.merge].
  /// A null [maxLines] retains the parent cap. To clear it, use a replacement
  /// [DefaultTextStyle] with no cap.
  static Widget merge({
    Key? key,
    TextStyle? style,
    TextAlign? textAlign,
    bool? softWrap,
    TextOverflow? overflow,
    int? maxLines,
    required Widget child,
  }) {
    return _MergedTextStyle(
      key: key,
      style: style,
      textAlign: textAlign,
      softWrap: softWrap,
      overflow: overflow,
      maxLines: maxLines,

      child: child,
    );
  }

  @override
  bool updateShouldNotify(DefaultTextStyle oldWidget) =>
      style != oldWidget.style ||
      textAlign != oldWidget.textAlign ||
      softWrap != oldWidget.softWrap ||
      overflow != oldWidget.overflow ||
      maxLines != oldWidget.maxLines;
}

class _MergedTextStyle extends StatelessWidget {
  const _MergedTextStyle({
    super.key,
    required this.style,
    required this.textAlign,
    required this.softWrap,
    required this.overflow,
    required this.maxLines,
    required this.child,
  });

  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final int? maxLines;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final parent = DefaultTextStyle.of(context);

    return DefaultTextStyle(
      style: parent.style.merge(style),
      textAlign: textAlign ?? parent.textAlign,
      softWrap: softWrap ?? parent.softWrap,
      overflow: overflow ?? parent.overflow,
      maxLines: maxLines ?? parent.maxLines,

      child: child,
    );
  }
}

class _FallbackChild extends StatelessWidget {
  const _FallbackChild();

  @override
  Widget build(BuildContext context) {
    throw StateError('DefaultTextStyle.fallback cannot be mounted.');
  }
}

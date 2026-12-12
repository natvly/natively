import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'borders.dart';
import 'center.dart';
import 'container.dart';
import 'decoration.dart';
import 'divider_theme.dart';
import 'media_query.dart';
import 'native_theme.dart';
import 'sized_box.dart';

/// A horizontal line centered in a reserved row of space.
class Divider extends StatelessWidget {
  const Divider({
    super.key,
    this.height,
    this.thickness,
    this.indent,
    this.endIndent,
    this.color,
    this.radius,
  }) : assert(height == null || height >= 0),
       assert(thickness == null || thickness >= 0),
       assert(indent == null || indent >= 0),
       assert(endIndent == null || endIndent >= 0);

  final double? height;
  final double? thickness;
  final double? indent;
  final double? endIndent;
  final Color? color;
  final BorderRadius? radius;

  /// Resolves the corresponding border values, without applying widget layout.
  static BorderSide createBorderSide(
    BuildContext? context, {
    Color? color,
    double? width,
  }) {
    if (context == null) {
      return BorderSide(color: color ?? Colors.black, width: width ?? 0);
    }

    final theme = DividerTheme.of(context);
    return BorderSide(
      color: color ?? theme.color ?? dividerDefaultColorOf(context),
      width: width ?? theme.thickness ?? _DividerLine.defaultThickness,
    );
  }

  @override
  Widget build(BuildContext context) {
    return _DividerLine(
      axis: Axis.horizontal,
      extent: height,
      thickness: thickness,
      indent: indent,
      endIndent: endIndent,
      color: color,
      radius: radius,
    );
  }
}

/// A vertical line centered in a reserved column of space.
class VerticalDivider extends StatelessWidget {
  const VerticalDivider({
    super.key,
    this.width,
    this.thickness,
    this.indent,
    this.endIndent,
    this.color,
    this.radius,
  }) : assert(width == null || width >= 0),
       assert(thickness == null || thickness >= 0),
       assert(indent == null || indent >= 0),
       assert(endIndent == null || endIndent >= 0);

  final double? width;
  final double? thickness;
  final double? indent;
  final double? endIndent;
  final Color? color;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    return _DividerLine(
      axis: Axis.vertical,
      extent: width,
      thickness: thickness,
      indent: indent,
      endIndent: endIndent,
      color: color,
      radius: radius,
    );
  }
}

class _DividerLine extends StatelessWidget {
  const _DividerLine({
    required this.axis,
    required this.extent,
    required this.thickness,
    required this.indent,
    required this.endIndent,
    required this.color,
    required this.radius,
  });

  static const defaultThickness = 1.0;

  final Axis axis;
  final double? extent;
  final double? thickness;
  final double? indent;
  final double? endIndent;
  final Color? color;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final theme = DividerTheme.of(context);
    final horizontal = axis == Axis.horizontal;
    final space = extent ?? theme.space ?? 16.0;
    final start = indent ?? theme.indent ?? 0.0;
    final end = endIndent ?? theme.endIndent ?? 0.0;
    final lineThickness = thickness ?? theme.thickness ?? defaultThickness;
    final paintThickness = lineThickness == 0
        ? 1 / MediaQuery.devicePixelRatioOf(context)
        : lineThickness;

    return SizedBox(
      height: horizontal ? space : null,
      width: horizontal ? null : space,

      child: Center(
        child: Container(
          height: horizontal ? paintThickness : null,
          width: horizontal ? null : paintThickness,
          margin: horizontal
              ? EdgeInsetsDirectional.only(start: start, end: end)
              : EdgeInsets.only(top: start, bottom: end),
          decoration: BoxDecoration(
            color: color ?? theme.color ?? dividerDefaultColorOf(context),
            borderRadius: radius ?? theme.radius,
          ),
        ),
      ),
    );
  }
}

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

/// The style of line to draw for a [BorderSide].
enum BorderStyle {
  /// Skip the border.
  none,

  /// Draw the border as a solid line.
  solid,
}

/// A side of a border of a box.
class BorderSide {
  /// Creates the side of a border.
  const BorderSide({
    this.color = const Color(0xFF000000),
    this.width = 1.0,
    this.style = BorderStyle.solid,
  }) : assert(width >= 0.0, 'A border side width cannot be negative.');

  /// A hairline border side that is not rendered.
  static const BorderSide none = BorderSide(
    width: 0.0,
    style: BorderStyle.none,
  );

  /// The color of this side of the border.
  final Color color;

  /// The width of this side of the border.
  final double width;

  /// The style of this side of the border.
  final BorderStyle style;

  /// Creates a copy of this border side with given values replaced.
  BorderSide copyWith({Color? color, double? width, BorderStyle? style}) {
    return BorderSide(
      color: color ?? this.color,
      width: width ?? this.width,
      style: style ?? this.style,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is BorderSide &&
        other.color == color &&
        other.width == width &&
        other.style == style;
  }

  @override
  int get hashCode => Object.hash(color, width, style);

  @override
  String toString() =>
      'BorderSide($color, ${width.toStringAsFixed(1)}, $style)';
}

/// An immutable border of a box consisting of four [BorderSide]s:
/// [top], [right], [bottom], and [left].
class Border {
  /// Creates a border whose sides are specified individually.
  const Border({
    this.top = BorderSide.none,
    this.right = BorderSide.none,
    this.bottom = BorderSide.none,
    this.left = BorderSide.none,
  });

  /// A uniform border with all sides identical.
  factory Border.all({
    Color color = const Color(0xFF000000),
    double width = 1.0,
    BorderStyle style = BorderStyle.solid,
  }) {
    final side = BorderSide(color: color, width: width, style: style);
    return Border.fromBorderSide(side);
  }

  /// Creates a border where all sides have the same given [side].
  const Border.fromBorderSide(BorderSide side)
    : top = side,
      right = side,
      bottom = side,
      left = side;

  /// The top side of this border.
  final BorderSide top;

  /// The right side of this border.
  final BorderSide right;

  /// The bottom side of this border.
  final BorderSide bottom;

  /// The left side of this border.
  final BorderSide left;

  /// The dimensions of this border as an [EdgeInsets].
  EdgeInsets get dimensions => EdgeInsets.fromLTRB(
    left.style == BorderStyle.none ? 0.0 : left.width,
    top.style == BorderStyle.none ? 0.0 : top.width,
    right.style == BorderStyle.none ? 0.0 : right.width,
    bottom.style == BorderStyle.none ? 0.0 : bottom.width,
  );

  /// Whether all four sides of the border are identical.
  bool get isUniform => top == right && top == bottom && top == left;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Border &&
        other.top == top &&
        other.right == right &&
        other.bottom == bottom &&
        other.left == left;
  }

  @override
  int get hashCode => Object.hash(top, right, bottom, left);

  @override
  String toString() {
    if (isUniform) {
      return 'Border.all($top)';
    }
    return 'Border(top: $top, right: $right, bottom: $bottom, left: $left)';
  }
}

/// Native-supported uniform outline. Rendering/path APIs are not admitted.
abstract class OutlinedBorder {
  const OutlinedBorder({this.side = BorderSide.none});

  /// Uniform native outline stroke. Defaults to [BorderSide.none].
  final BorderSide side;
}

/// A rounded-rectangle button shape description, not a Dart-painted path.
///
/// Defaults to no border and square corners. The native button mapping admits
/// uniform circular radii on iOS; unequal or elliptical corners and explicit
/// Android button shapes are outside the admitted button styling contract.
class RoundedRectangleBorder extends OutlinedBorder {
  const RoundedRectangleBorder({
    super.side,
    this.borderRadius = BorderRadius.zero,
  });

  /// Defaults to square corners. For native iOS buttons, all corners must
  /// share the same circular radius.
  final BorderRadius borderRadius;

  @override
  bool operator ==(Object other) =>
      other is RoundedRectangleBorder &&
      side == other.side &&
      borderRadius == other.borderRadius;

  @override
  int get hashCode => Object.hash(side, borderRadius);
}

/// A capsule button shape description with an optional border [side].
///
/// The admitted explicit button-shape mapping is iOS-only. Android buttons keep
/// their native variant's shape and state motion; this value is not a request
/// for a custom renderer.
class StadiumBorder extends OutlinedBorder {
  const StadiumBorder({super.side});

  @override
  bool operator ==(Object other) =>
      other is StadiumBorder && side == other.side;

  @override
  int get hashCode => side.hashCode;
}

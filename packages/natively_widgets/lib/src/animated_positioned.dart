part of 'implicit_layout_animation.dart';

/// Transitions a [Stack] child's physical offsets and dimensions.
class AnimatedPositioned extends _ImplicitLayoutWidget {
  const AnimatedPositioned({
    super.key,
    required this.child,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    super.curve,
    required super.duration,
    super.onEnd,
  }) : assert(left == null || right == null || width == null),
       assert(top == null || bottom == null || height == null);

  AnimatedPositioned.fromRect({
    super.key,
    required this.child,
    required Rect rect,
    super.curve,
    required super.duration,
    super.onEnd,
  }) : left = rect.left,
       top = rect.top,
       right = null,
       bottom = null,
       width = rect.width,
       height = rect.height;

  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;
  final Widget child;

  @override
  State<AnimatedPositioned> createState() => _AnimatedPositionedState();
}

class _AnimatedPositionedState
    extends _ImplicitLayoutState<AnimatedPositioned> {
  final _left = _AnimatedValue<double>(_lerpDouble);
  final _top = _AnimatedValue<double>(_lerpDouble);
  final _right = _AnimatedValue<double>(_lerpDouble);
  final _bottom = _AnimatedValue<double>(_lerpDouble);
  final _width = _AnimatedValue<double>(_lerpDouble);
  final _height = _AnimatedValue<double>(_lerpDouble);

  @override
  void visitValues(_ValueVisitor visit) {
    visit(_left, widget.left);
    visit(_top, widget.top);
    visit(_right, widget.right);
    visit(_bottom, widget.bottom);
    visit(_width, widget.width);
    visit(_height, widget.height);
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: evaluate(_left),
      top: evaluate(_top),
      right: evaluate(_right),
      bottom: evaluate(_bottom),
      width: evaluate(_width),
      height: evaluate(_height),

      child: widget.child,
    );
  }
}

/// Transitions a [Stack] child's direction-aware offsets and dimensions.
class AnimatedPositionedDirectional extends _ImplicitLayoutWidget {
  const AnimatedPositionedDirectional({
    super.key,
    required this.child,
    this.start,
    this.top,
    this.end,
    this.bottom,
    this.width,
    this.height,
    super.curve,
    required super.duration,
    super.onEnd,
  }) : assert(start == null || end == null || width == null),
       assert(top == null || bottom == null || height == null);

  final double? start;
  final double? top;
  final double? end;
  final double? bottom;
  final double? width;
  final double? height;
  final Widget child;

  @override
  State<AnimatedPositionedDirectional> createState() =>
      _AnimatedPositionedDirectionalState();
}

class _AnimatedPositionedDirectionalState
    extends _ImplicitLayoutState<AnimatedPositionedDirectional> {
  final _start = _AnimatedValue<double>(_lerpDouble);
  final _top = _AnimatedValue<double>(_lerpDouble);
  final _end = _AnimatedValue<double>(_lerpDouble);
  final _bottom = _AnimatedValue<double>(_lerpDouble);
  final _width = _AnimatedValue<double>(_lerpDouble);
  final _height = _AnimatedValue<double>(_lerpDouble);

  @override
  void visitValues(_ValueVisitor visit) {
    visit(_start, widget.start);
    visit(_top, widget.top);
    visit(_end, widget.end);
    visit(_bottom, widget.bottom);
    visit(_width, widget.width);
    visit(_height, widget.height);
  }

  @override
  Widget build(BuildContext context) {
    return PositionedDirectional(
      start: evaluate(_start),
      top: evaluate(_top),
      end: evaluate(_end),
      bottom: evaluate(_bottom),
      width: evaluate(_width),
      height: evaluate(_height),

      child: widget.child,
    );
  }
}

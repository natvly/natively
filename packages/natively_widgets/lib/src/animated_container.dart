part of 'implicit_layout_animation.dart';

/// A container that transitions its alignment, insets, constraints and color.
///
/// Intermediate dimensions participate in normal parent and sibling layout.
/// Nullable values appear or disappear immediately, and [child] changes are
/// reconciled normally. Decoration and transform arguments are outside this
/// experimental surface.
class AnimatedContainer extends _ImplicitLayoutWidget {
  AnimatedContainer({
    super.key,
    this.alignment,
    this.padding,
    this._color,
    double? width,
    double? height,
    BoxConstraints? constraints,
    this.margin,
    super.curve,
    required super.duration,
    super.onEnd,
    this.child,
  }) : assert(padding == null || padding.isNonNegative),
       assert(margin == null || margin.isNonNegative),
       constraints = width != null || height != null
           ? constraints?.tighten(width: width, height: height) ??
                 BoxConstraints.tightFor(width: width, height: height)
           : constraints;

  final AlignmentGeometry? alignment;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? margin;
  final Widget? child;

  final Color? _color;

  @override
  State<AnimatedContainer> createState() => _AnimatedContainerState();
}

class _AnimatedContainerState extends _ImplicitLayoutState<AnimatedContainer> {
  final _alignment = _AnimatedValue<AlignmentGeometry>(_lerpAlignment);
  final _padding = _AnimatedValue<EdgeInsetsGeometry>(_lerpInsets);
  final _color = _AnimatedValue<Color>(_lerpColor);
  final _constraints = _AnimatedValue<BoxConstraints>(_lerpConstraints);
  final _margin = _AnimatedValue<EdgeInsetsGeometry>(_lerpInsets);

  @override
  void visitValues(_ValueVisitor visit) {
    visit(_alignment, widget.alignment);
    visit(_padding, widget.padding);
    visit(_color, widget._color);
    visit(_constraints, widget.constraints);
    visit(_margin, widget.margin);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: evaluate(_alignment),
      padding: evaluate(_padding),
      color: evaluate(_color),
      constraints: evaluate(_constraints),
      margin: evaluate(_margin),

      child: widget.child,
    );
  }
}

Color _lerpColor(Color a, Color b, double t) {
  int channel(int from, int to) =>
      _lerpDouble(from.toDouble(), to.toDouble(), t).round().clamp(0, 255);

  return Color(
    (channel(a.alpha, b.alpha) << 24) |
        (channel(a.red, b.red) << 16) |
        (channel(a.green, b.green) << 8) |
        channel(a.blue, b.blue),
  );
}

BoxConstraints _lerpConstraints(BoxConstraints a, BoxConstraints b, double t) {
  double bound(double from, double to) {
    if (from.isFinite && to.isFinite) return _lerpDouble(from, to, t);
    if (from == to) return from;
    throw ArgumentError(
      'AnimatedContainer cannot interpolate a finite constraint boundary '
      'to or from an unbounded one.',
    );
  }

  return BoxConstraints(
    minWidth: bound(a.minWidth, b.minWidth),
    maxWidth: bound(a.maxWidth, b.maxWidth),
    minHeight: bound(a.minHeight, b.minHeight),
    maxHeight: bound(a.maxHeight, b.maxHeight),
  );
}

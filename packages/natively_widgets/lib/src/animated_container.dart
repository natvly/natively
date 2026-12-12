part of 'implicit_layout_animation.dart';

/// A container that transitions its alignment, insets, constraints and decoration.
///
/// Intermediate dimensions participate in normal parent and sibling layout.
/// Nullable values appear or disappear immediately, and [child] changes are
/// reconciled normally. Supported [BoxDecoration] values are projected by
/// [Container]. Image changes that require two different paints switch at
/// the midpoint. Transform arguments are outside this experimental surface.
class AnimatedContainer extends _ImplicitLayoutWidget {
  AnimatedContainer({
    super.key,
    this.alignment,
    this.padding,
    Color? color,
    Decoration? decoration,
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
       assert(
         color == null || decoration == null,
         'Cannot provide both a color and a decoration\n'
         'To provide both, use "decoration: BoxDecoration(color: color)".',
       ),
       decoration =
           decoration ?? (color != null ? BoxDecoration(color: color) : null),
       constraints = width != null || height != null
           ? constraints?.tighten(width: width, height: height) ??
                 BoxConstraints.tightFor(width: width, height: height)
           : constraints;

  final AlignmentGeometry? alignment;
  final EdgeInsetsGeometry? padding;

  /// The target background decoration. The constructor's color shorthand
  /// creates a solid [BoxDecoration].
  final Decoration? decoration;

  final BoxConstraints? constraints;
  final EdgeInsetsGeometry? margin;
  final Widget? child;

  @override
  State<AnimatedContainer> createState() => _AnimatedContainerState();
}

class _AnimatedContainerState extends _ImplicitLayoutState<AnimatedContainer> {
  final _alignment = _AnimatedValue<AlignmentGeometry>(_lerpAlignment);
  final _padding = _AnimatedValue<EdgeInsetsGeometry>(_lerpInsets);
  final _decoration = _AnimatedValue<Decoration>(_lerpDecoration);
  final _constraints = _AnimatedValue<BoxConstraints>(_lerpConstraints);
  final _margin = _AnimatedValue<EdgeInsetsGeometry>(_lerpInsets);

  @override
  void visitValues(_ValueVisitor visit) {
    visit(_alignment, widget.alignment);
    visit(_padding, widget.padding);
    visit(_decoration, widget.decoration);
    visit(_constraints, widget.constraints);
    visit(_margin, widget.margin);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: evaluate(_alignment),
      padding: evaluate(_padding),
      decoration: evaluate(_decoration),
      constraints: evaluate(_constraints),
      margin: evaluate(_margin),

      child: widget.child,
    );
  }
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

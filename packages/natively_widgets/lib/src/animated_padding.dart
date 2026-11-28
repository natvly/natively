part of 'implicit_layout_animation.dart';

/// A padding widget that transitions between insets in ordinary layout.
class AnimatedPadding extends _ImplicitLayoutWidget {
  AnimatedPadding({
    super.key,
    required this.padding,
    super.curve,
    required super.duration,
    super.onEnd,
    this.child,
  }) : assert(padding.isNonNegative);

  final EdgeInsetsGeometry padding;
  final Widget? child;

  @override
  State<AnimatedPadding> createState() => _AnimatedPaddingState();
}

class _AnimatedPaddingState extends _ImplicitLayoutState<AnimatedPadding> {
  final _padding = _AnimatedValue<EdgeInsetsGeometry>(_lerpInsets);

  @override
  void visitValues(_ValueVisitor visit) => visit(_padding, widget.padding);

  @override
  Widget build(BuildContext context) {
    return Padding(padding: evaluate(_padding)!, child: widget.child);
  }
}

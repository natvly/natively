part of 'implicit_layout_animation.dart';

/// An alignment widget that transitions its child position and size factors.
class AnimatedAlign extends _ImplicitLayoutWidget {
  const AnimatedAlign({
    super.key,
    required this.alignment,
    this.heightFactor,
    this.widthFactor,
    super.curve,
    required super.duration,
    super.onEnd,
    this.child,
  }) : assert(heightFactor == null || heightFactor >= 0),
       assert(widthFactor == null || widthFactor >= 0);

  final AlignmentGeometry alignment;
  final double? heightFactor;
  final double? widthFactor;
  final Widget? child;

  @override
  State<AnimatedAlign> createState() => _AnimatedAlignState();
}

class _AnimatedAlignState extends _ImplicitLayoutState<AnimatedAlign> {
  final _alignment = _AnimatedValue<AlignmentGeometry>(_lerpAlignment);
  final _heightFactor = _AnimatedValue<double>(_lerpDouble);
  final _widthFactor = _AnimatedValue<double>(_lerpDouble);

  @override
  void visitValues(_ValueVisitor visit) {
    visit(_alignment, widget.alignment);
    visit(_heightFactor, widget.heightFactor);
    visit(_widthFactor, widget.widthFactor);
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: evaluate(_alignment)!,
      heightFactor: evaluate(_heightFactor),
      widthFactor: evaluate(_widthFactor),

      child: widget.child,
    );
  }
}

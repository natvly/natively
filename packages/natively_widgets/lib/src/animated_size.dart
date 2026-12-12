import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'curves.dart';
import 'decoration.dart';
import 'directionality.dart';
import 'implicit_animation_clock.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'rect_clipped_multi_child_element.dart';

/// A box that transitions its allocated size when its child's size changes.
class AnimatedSize extends SingleChildLayoutWidget {
  const AnimatedSize({
    super.key,
    this.alignment = Alignment.center,
    this.curve = Curves.linear,
    required this.duration,
    this.reverseDuration,
    this.clipBehavior = Clip.hardEdge,
    this.onEnd,
    super.child,
  });

  /// The child's placement inside the current animated allocation.
  final AlignmentGeometry alignment;

  /// Easing applied to the elapsed fraction of the current transition.
  final Curve curve;

  /// The time to reach a stable new child size in either direction.
  final Duration duration;

  /// The reverse duration retained for Flutter compatibility.
  ///
  /// Growth and shrinkage both run forward through [duration].
  final Duration? reverseDuration;

  /// Clips the measured child while its target exceeds this box.
  final Clip clipBehavior;

  /// Called after a completed endpoint reaches the native hierarchy.
  final VoidCallback? onEnd;

  @override
  AnimatedSizeLayoutNode createLayoutNode() => AnimatedSizeLayoutNode();

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant AnimatedSizeLayoutNode layoutNode,
  ) {
    validateClipBehavior(clipBehavior);
    if (duration.isNegative || reverseDuration?.isNegative == true) {
      throw ArgumentError('AnimatedSize durations must be non-negative.');
    }
    layoutNode.alignment = alignment.resolve(Directionality.maybeOf(context));
  }

  @override
  SingleChildLayoutElement createElement() => _AnimatedSizeElement(this);
}

class _AnimatedSizeElement extends SingleChildLayoutElement
    with RectClippedElement<SingleChildLayoutWidget> {
  _AnimatedSizeElement(AnimatedSize super.widget);

  ImplicitAnimationClock? _clock;
  Duration _nextDuration = Duration.zero;
  Duration _runDuration = Duration.zero;
  Duration? _startTime;
  double _fraction = 1;
  bool _reachedEnd = true;
  VoidCallback? _completion;

  AnimatedSize get _configuration => widget as AnimatedSize;
  AnimatedSizeLayoutNode get _sizedLayout =>
      layoutNode as AnimatedSizeLayoutNode;

  @override
  Clip get requestedClip => _configuration.clipBehavior;

  @override
  Clip get effectiveClip =>
      _sizedLayout.hasOverflow ? requestedClip : Clip.none;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _sizedLayout
      ..onRunChanged = _handleRunChange
      ..onOverflowChanged = markClipChanged;
  }

  @override
  void performRebuild() {
    final clock = ImplicitAnimationClockScope.of(this);
    assert(_clock == null || identical(_clock, clock));
    _clock = clock;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(this) ?? false;
    final duration = _configuration.duration;
    _nextDuration = reduceMotion ? duration * 0.05 : duration;
    _sizedLayout.animateChanges =
        clock.canAnimate && _nextDuration > Duration.zero;
    _sizedLayout.sample(
      _configuration.curve.transform(_fraction),
      reachedEnd: _reachedEnd,
    );
    super.performRebuild();
  }

  void _handleRunChange(AnimatedSizeRunChange change) {
    _cancelCompletion();
    final clock = _clock!;
    switch (change) {
      case AnimatedSizeRunChange.restart:
        _startTime = null;
        _fraction = 0;
        _reachedEnd = false;
        _runDuration = _nextDuration;
        clock.listen(_tick);
      case AnimatedSizeRunChange.cancel:
        _fraction = 1;
        _reachedEnd = true;
        clock.unlisten(_tick);
      case AnimatedSizeRunChange.finish:
        _fraction = 1;
        _reachedEnd = true;
        clock.unlisten(_tick);
        _completeAfterCommit(clock);
    }
  }

  void _tick(Duration timestamp) {
    final start = _startTime ??= timestamp;
    final elapsed = timestamp - start;
    final fraction = (elapsed.inMicroseconds / _runDuration.inMicroseconds)
        .clamp(0.0, 1.0);
    final reachedEnd = elapsed > _runDuration;
    if (fraction == _fraction && reachedEnd == _reachedEnd) return;

    _fraction = fraction;
    _reachedEnd = reachedEnd;
    _sizedLayout.sample(
      _configuration.curve.transform(fraction),
      reachedEnd: reachedEnd,
    );
    // Even a curve with a flat interval must observe whether the child settled.
    _sizedLayout.markNeedsLayout();
    markNativeGeometryChanged();
  }

  void _completeAfterCommit(ImplicitAnimationClock clock) {
    void complete() {
      if (!mounted || !identical(_completion, complete)) return;
      _completion = null;
      _configuration.onEnd?.call();
    }

    _completion = complete;
    clock.afterNextCommit(complete);
  }

  void _cancelCompletion() {
    final completion = _completion;
    if (completion == null) return;

    _completion = null;
    _clock?.cancelCompletion(completion);
  }

  @override
  void unmount() {
    _sizedLayout
      ..onRunChanged = null
      ..onOverflowChanged = null;
    _clock?.unlisten(_tick);
    _cancelCompletion();
    super.unmount();
  }
}

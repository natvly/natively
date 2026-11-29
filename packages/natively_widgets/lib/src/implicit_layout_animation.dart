import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'align.dart';
import 'borders.dart';
import 'box_shadow.dart';
import 'color_interpolation.dart';
import 'container.dart';
import 'curves.dart';
import 'decoration.dart';
import 'decoration_image.dart';
import 'gradients.dart';
import 'implicit_animation_clock.dart';
import 'media_query.dart';
import 'padding.dart';
import 'stack.dart';

part 'animated_align.dart';
part 'animated_container.dart';
part 'animated_padding.dart';
part 'animated_positioned.dart';
part 'implicit_box_decoration.dart';
part 'implicit_decoration_gradient.dart';

abstract class _ImplicitLayoutWidget extends StatefulWidget {
  const _ImplicitLayoutWidget({
    super.key,
    this.curve = Curves.linear,
    required this.duration,
    this.onEnd,
  });

  /// Easing applied to the animation's elapsed fraction.
  final Curve curve;

  /// Duration of a new transition.
  final Duration duration;

  /// Called once after the completed endpoint is committed.
  final VoidCallback? onEnd;
}

typedef _ValueVisitor = void Function<T>(_AnimatedValue<T> value, T? target);

abstract class _ImplicitLayoutState<W extends _ImplicitLayoutWidget>
    extends State<W> {
  ImplicitAnimationClock? _clock;

  Duration _runDuration = Duration.zero;
  Duration? _startTime;
  double _fraction = 1;
  bool _running = false;
  VoidCallback? _completion;

  void visitValues(_ValueVisitor visit);

  @override
  void initState() {
    super.initState();
    _validateDuration();
    visitValues(<T>(_AnimatedValue<T> value, T? target) => value.snap(target));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clock = ImplicitAnimationClockScope.of(context);
    assert(_clock == null || identical(_clock, clock));
    _clock = clock;
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    _validateDuration();

    var retarget = false;
    visitValues(<T>(_AnimatedValue<T> value, T? target) {
      if (value.target == null || target == null) {
        value.snap(target);
      } else if (value.target != target) {
        retarget = true;
      }
    });
    if (!retarget) return;

    // The pinned widget applies the new curve to the old raw fraction.
    final current = widget.curve.transform(_fraction);
    visitValues(<T>(_AnimatedValue<T> value, T? target) {
      value.restartFrom(current, target);
    });
    _cancelCompletion();

    final duration = widget.duration;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final clock = _clock!;
    _runDuration = reduceMotion ? duration * 0.05 : duration;
    _startTime = null;
    if (_runDuration == Duration.zero || !clock.canAnimate) {
      _fraction = 1;
      _running = false;
      clock.unlisten(_tick);
      _complete();
      return;
    }

    _fraction = 0;
    _running = true;
    clock.listen(_tick);
  }

  void _validateDuration() {
    if (widget.duration.isNegative) {
      throw ArgumentError.value(
        widget.duration,
        'duration',
        'must be non-negative',
      );
    }
  }

  T? evaluate<T>(_AnimatedValue<T> value) {
    return value.evaluate(widget.curve.transform(_fraction));
  }

  void _tick(Duration timestamp) {
    if (!_running) return;
    final start = _startTime ??= timestamp;
    final elapsed = timestamp - start;
    final fraction = (elapsed.inMicroseconds / _runDuration.inMicroseconds)
        .clamp(0.0, 1.0);
    final finished = elapsed > _runDuration;
    if (!finished && fraction == _fraction) return;

    setState(() {
      _fraction = fraction;
      if (finished) {
        _running = false;
        _clock!.unlisten(_tick);
        _complete();
      }
    });
  }

  void _complete() {
    void complete() {
      if (!mounted || _completion != complete) return;
      _completion = null;
      widget.onEnd?.call();
    }

    _completion = complete;
    _clock!.afterNextCommit(complete);
  }

  void _cancelCompletion() {
    final completion = _completion;
    if (completion == null) return;

    _completion = null;
    _clock?.cancelCompletion(completion);
  }

  @override
  void dispose() {
    _clock?.unlisten(_tick);
    _cancelCompletion();
    super.dispose();
  }
}

class _AnimatedValue<T> {
  _AnimatedValue(this._lerp);

  final T Function(T begin, T end, double t) _lerp;
  T? _begin;
  T? target;

  void snap(T? value) {
    _begin = target = value;
  }

  void restartFrom(double t, T? end) {
    _begin = evaluate(t);
    target = end;
  }

  T? evaluate(double t) {
    final begin = _begin;
    final end = target;
    if (begin == null || end == null || begin == end || t == 1) return end;
    if (t == 0) return begin;
    return _lerp(begin, end, t);
  }
}

double _lerpDouble(double a, double b, double t) => a + (b - a) * t;

AlignmentGeometry _lerpAlignment(
  AlignmentGeometry a,
  AlignmentGeometry b,
  double t,
) {
  final result = a * (1 - t) + b * t;
  if (result is Alignment || result is AlignmentDirectional) return result;

  // Retargeting must keep mixed physical/directional geometry bounded in size.
  final ltr = result.resolve(TextDirection.ltr);
  final rtl = result.resolve(TextDirection.rtl);
  return Alignment((ltr.x + rtl.x) / 2, ltr.y) +
      AlignmentDirectional((ltr.x - rtl.x) / 2, 0);
}

EdgeInsetsGeometry _lerpInsets(
  EdgeInsetsGeometry a,
  EdgeInsetsGeometry b,
  double t,
) {
  final result = a * (1 - t) + b * t;
  if (result is EdgeInsets || result is EdgeInsetsDirectional) return result;

  final ltr = result.resolve(TextDirection.ltr);
  final rtl = result.resolve(TextDirection.rtl);

  // Keep both resolved directions equivalent without retaining a tree of old
  // retargets. Interpolation between equivalent pairs gives equivalent insets.
  final start = (ltr.left - rtl.left).clamp(0.0, double.infinity);
  final end = (rtl.left - ltr.left).clamp(0.0, double.infinity);
  return EdgeInsets.fromLTRB(
        ltr.left - start,
        ltr.top,
        ltr.right - end,
        ltr.bottom,
      ) +
      EdgeInsetsDirectional.only(start: start, end: end);
}

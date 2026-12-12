import 'package:natively_geometry/natively_geometry.dart';

import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// Internal run changes reported by child-size layout.
enum AnimatedSizeRunChange { restart, cancel, finish }

enum _ChildSizePhase { stable, changed, following }

/// Sizes a single child by its original offer, and reports a sampled size.
class AnimatedSizeLayoutNode extends SingleChildLayoutNode {
  Alignment _alignment = Alignment.center;
  Size? _begin;
  Size? _target;
  _ChildSizePhase _phase = _ChildSizePhase.stable;
  double _sample = 1;
  bool _reachedEnd = true;
  bool _transitioning = false;

  /// Whether a new target can use intermediate display samples.
  bool animateChanges = true;

  /// Signals the mounting element to arrange or retire a display run.
  void Function(AnimatedSizeRunChange)? onRunChanged;

  /// Signals a change in whether the child's target exceeds the allocation.
  void Function()? onOverflowChanged;

  bool _hasOverflow = false;

  bool get hasOverflow => _hasOverflow;

  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  /// Applies one eased sample. Completion is resolved after measuring again.
  void sample(double value, {required bool reachedEnd}) {
    if (_sample == value && _reachedEnd == reachedEnd) return;
    _sample = value;
    _reachedEnd = reachedEnd;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final offer = constraints!;
    final content = child;
    if (content == null || offer.isTight) {
      content?.layout(offer);
      if (_target != null) onRunChanged?.call(AnimatedSizeRunChange.cancel);
      _target = null;
      _phase = _ChildSizePhase.stable;
      _transitioning = false;
      size = offer.smallest;
      if (content != null) {
        (content.parentData! as BoxParentData).offset = Offset.zero;
      }
      _updateOverflow(false);
      return;
    }

    content.layout(offer, parentUsesSize: true);
    final target = content.size;
    if (!target.isFinite) {
      throw StateError('AnimatedSize child must resolve a finite size.');
    }
    final change = _measureTarget(target);

    final begin = _begin!;
    final sampledSize = Size(
      begin.width + (target.width - begin.width) * _sample,
      begin.height + (target.height - begin.height) * _sample,
    );
    size = offer.constrain(sampledSize);
    final difference = Offset(
      size.width - target.width,
      size.height - target.height,
    );
    (content.parentData! as BoxParentData).offset = _alignment.alongOffset(
      difference,
    );
    _updateOverflow(difference.dx < 0 || difference.dy < 0);
    if (change != null) onRunChanged?.call(change);
  }

  AnimatedSizeRunChange? _measureTarget(Size measured) {
    if (_target == null) {
      _settle(measured);
    } else if (_target != measured) {
      _target = measured;
      if (!animateChanges) {
        _settle(measured);
        return AnimatedSizeRunChange.finish;
      }

      // A second change before a confirming layout indicates a moving child.
      // Follow it until a subsequent layout measures the same target.
      final follow = _phase != _ChildSizePhase.stable;
      _phase = follow ? _ChildSizePhase.following : _ChildSizePhase.changed;
      _begin = follow ? measured : size;
      _sample = 0;
      _reachedEnd = false;
      _transitioning = !follow;
      return AnimatedSizeRunChange.restart;
    } else if (_phase == _ChildSizePhase.following) {
      _settle(measured);
      return AnimatedSizeRunChange.cancel;
    } else {
      _phase = _ChildSizePhase.stable;
      if (_reachedEnd && _transitioning) {
        _settle(measured);
        return AnimatedSizeRunChange.finish;
      }
    }
    return null;
  }

  void _settle(Size target) {
    _target = _begin = target;
    _sample = 1;
    _reachedEnd = true;
    _transitioning = false;
    _phase = _ChildSizePhase.stable;
  }

  void _updateOverflow(bool value) {
    if (_hasOverflow == value) return;
    _hasOverflow = value;
    onOverflowChanged?.call();
  }
}

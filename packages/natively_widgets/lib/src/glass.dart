import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';
import 'padding.dart';

/// One native Liquid Glass surface fitted to its child's layout.
///
/// On iOS and iPadOS 26 or later with a compatible host, UIKit draws the
/// regular glass material. Other hosts preserve the child with a transparent
/// layout proxy. The surface adds no padding, action or accessibility element.
class GlassContainer extends StatelessWidget {
  /// Creates one glass surface around [child].
  const GlassContainer({super.key, required this.child});

  /// The ordinary content above the glass.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!_hasNativeGlass(context)) {
      return Padding(padding: EdgeInsets.zero, child: child);
    }
    return _GlassEffect(
      viewType: const NativeViewType('GlassContainer'),
      child: child,
    );
  }
}

/// Lets UIKit visually merge nearby descendant [GlassContainer] surfaces.
///
/// The group adds no surface of its own. Use ordinary layout to place the
/// children. Unsupported hosts preserve the same layout and child interaction.
class GlassGroup extends StatelessWidget {
  /// Creates a native visual grouping scope around [child].
  const GlassGroup({super.key, this.spacing, required this.child});

  /// The merge distance in logical pixels. Null uses UIKit's default.
  ///
  /// This must be finite and nonnegative. It does not set child spacing.
  final double? spacing;

  /// The content containing the surfaces to group.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final distance = spacing;
    if (distance != null && (!distance.isFinite || distance < 0)) {
      throw ArgumentError.value(
        distance,
        'spacing',
        'Must be finite and nonnegative.',
      );
    }

    if (!_hasNativeGlass(context)) {
      return Padding(padding: EdgeInsets.zero, child: child);
    }
    return _GlassEffect(
      viewType: const NativeViewType('GlassGroup'),
      spacing: distance,

      child: child,
    );
  }
}

bool _hasNativeGlass(BuildContext context) {
  Element? ancestor = context is Element ? context : null;
  while (ancestor != null && ancestor is! NativeControlRootElement) {
    ancestor = ancestor.parent;
  }
  final native = (ancestor as NativeControlRootElement?)?.measurementContext;
  return native != null &&
      native.platform == 1 &&
      native.iosGlassVersion == 1 &&
      (native.osMajorVersion ?? 0) >= 26;
}

class _GlassEffect extends NativeControl {
  const _GlassEffect({
    required this.viewType,
    this.spacing,
    required super.child,
  });

  @override
  final NativeViewType viewType;
  final double? spacing;

  @override
  Map<String, NativeValue> get properties => {
    if (spacing case final distance?)
      'glassSpacing': NativeDoubleValue(distance),
  };
}

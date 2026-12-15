import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

import 'native_control.dart';

/// Takes a fixed numeric snapshot using this mounted native environment.
///
/// The original declaration remains adaptive. The operation runs outside the
/// current build/layout/commit stack and rejects a context removed before the
/// read. Numeric input needs no native query. Other-platform sources select their\n/// authored fallback; matching sources use the destination native context.
Future<Color> resolveColor(BuildContext context, Color color) {
  return Future<Color>(() {
    if (!context.mounted || context is! Element || !context.isActive) {
      throw StateError('resolveColor requires an active mounted context.');
    }
    if (!color.isAdaptiveColor) return color;
    final ancestors = <NativeHostElement>[];
    var crossedPresentationRoot = false;
    NativeControlRootElement? root;
    for (
      Element? current = context;
      current != null;
      current = current.parent
    ) {
      if (current is NativeHostElement && !crossedPresentationRoot) {
        ancestors.add(current);
        crossedPresentationRoot = current.isPresentationRoot;
      }
      if (current is NativeControlRootElement) {
        root = current;
        break;
      }
    }
    if (root == null) throw StateError('resolveColor requires a native root.');
    final projected = color.forColorPlatform(
      android: root.measurementContext?.platform == 2,
    );
    if (!projected.isAdaptiveColor) return projected;
    final service = root.colorSnapshotService;
    if (service == null ||
        service.version < (projected.requiresAndroidColorHost ? 2 : 1)) {
      throw UnsupportedError(
        'Adaptive iOS colors require color host capability 1. Rebuild the native host.',
      );
    }
    final target = ancestors
        .where((element) => root!.hasCommittedNativeNode(element.nativeId))
        .firstOrNull;
    final id =
        target?.nativeId ??
        (!crossedPresentationRoot && root.hasCommittedNativeNode(root.nativeId)
            ? root.nativeId
            : null);
    if (id == null) {
      throw StateError(
        'resolveColor target has not been committed or was retired.',
      );
    }
    return service.resolve(id.value, projected);
  });
}

/// Internal descriptor projection. Inspection without a mounted context retains
/// data; an actual native root applies its negotiated compatibility policy.
Color projectColorForHost(
  Color color,
  BuildContext? context, {
  bool asIOSViewTint = false,
}) {
  if (context is Element) {
    for (
      Element? current = context;
      current != null;
      current = current.parent
    ) {
      if (current is NativeControlRootElement) {
        final projected = current.colorForHost(color);
        if (asIOSViewTint &&
            current.measurementContext?.platform != 2 &&
            !projected.canBeIOSViewTint) {
          throw UnsupportedError(
            'A transformed IOSSystemColor.tintColor cannot define the UIView tint it resolves from. Use an explicit resolveColor snapshot, a different system role, or an alpha-only withValues change.',
          );
        }
        return projected;
      }
    }
  }
  return color;
}

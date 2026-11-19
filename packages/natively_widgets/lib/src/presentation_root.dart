import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'native_control.dart';

/// Internal retained content root measured in its native container.
///
/// Before measurement this is an empty registry reservation. The owning
/// subsystem controls presentation: navigation retains its publication gate;
/// search uses ordinary scheduling without a navigation transaction. Once
/// measured, the same element/native ID hosts the container-local subtree.
class NativePresentationRoot extends NativeControl {
  factory NativePresentationRoot({
    required Key key,
    required MediaQueryData? environment,
    required TextDirection textDirection,
    required Widget? content,
  }) {
    if (environment == null && content != null) {
      throw ArgumentError(
        'Presentation content requires measured environment.',
      );
    }
    final size = environment?.size;
    if (size != null &&
        (!size.width.isFinite ||
            !size.height.isFinite ||
            size.width <= 0 ||
            size.height <= 0)) {
      throw ArgumentError('Presentation bounds must be positive and finite.');
    }
    return NativePresentationRoot._(
      key: key,
      environment: environment,
      content: content,
      child: content == null
          ? null
          : MediaQuery(
              data: environment!,
              child: Directionality(
                textDirection: textDirection,
                child: content,
              ),
            ),
    );
  }

  NativePresentationRoot._({
    required super.key,
    required this.environment,
    required this.content,
    super.child,
  });

  final MediaQueryData? environment;
  final Widget? content;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _PresentationLayoutNode(
        width: environment?.size.width ?? 0,
        height: environment?.size.height ?? 0,
      );

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    final box = node as SizedBoxLayoutNode;
    box.width = environment?.size.width ?? 0;
    box.height = environment?.size.height ?? 0;
  }

  @override
  NativeControlElement createElement() => _PresentationElement(this);
}

class _PresentationElement extends NativeControlElement {
  _PresentationElement(super.widget);

  @override
  bool get isPresentationRoot => true;

  @override
  void markNativeGeometryChanged([LayoutElement? source]) {
    // Presentation layout is attached to the application layout owner, not its
    // logical native-owned search/route ancestor. Invalidate this local subtree
    // without looking for a layout node along that separate ownership path.
    root.markNativeGeometryChanged(source ?? this);
  }
}

/// Uses ordinary SizedBox layout, rejecting a parent that would silently clamp
/// authoritative native bounds (or expand an empty preparation reservation).
class _PresentationLayoutNode extends SizedBoxLayoutNode {
  _PresentationLayoutNode({
    required double super.width,
    required double super.height,
  });

  @override
  void performLayout() {
    final expected = Size(width!, height!);
    if (constraints!.constrain(expected) != expected) {
      throw StateError(
        'Presentation parent constraints conflict with native bounds.',
      );
    }
    super.performLayout();
  }
}

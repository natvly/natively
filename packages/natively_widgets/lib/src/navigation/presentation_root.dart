import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import '../directionality.dart';
import '../media_query.dart';
import '../native_control.dart';

/// Internal content reservation for an ADR-0023 presentation.
///
/// Before measurement this is an empty registry container, not route content or
/// a viewport estimate. Navigation must keep native presentation unreleased.
/// Once measured, its parent supplies compatible constraints through ordinary
/// layout, and the same element/native ID hosts the route-local subtree.
class NavigationPresentationRoot extends NativeControl {
  factory NavigationPresentationRoot({
    required Key key,
    required MediaQueryData? environment,
    required TextDirection textDirection,
    required Widget? content,
  }) {
    if ((environment == null) != (content == null)) {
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
    return NavigationPresentationRoot._(
      key: key,
      environment: environment,
      child: environment == null
          ? null
          : MediaQuery(
              data: environment,
              child: Directionality(
                textDirection: textDirection,
                child: content!,
              ),
            ),
    );
  }

  NavigationPresentationRoot._({
    required super.key,
    required this.environment,
    super.child,
  });

  final MediaQueryData? environment;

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

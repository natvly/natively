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
    ({double width, double height})? layoutOffer,
    bool ownsSearchScrollEdges = false,
    bool ownsMaterialSheetScroll = false,
  }) {
    if (layoutOffer case final offer?) {
      if (environment == null ||
          !offer.width.isFinite ||
          offer.width <= 0 ||
          !offer.height.isFinite ||
          offer.height <= 0) {
        throw ArgumentError(
          'Sheet layout requires a positive finite native offer.',
        );
      }
    }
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
      layoutOffer: layoutOffer,
      ownsSearchScrollEdges: ownsSearchScrollEdges,
      ownsMaterialSheetScroll: ownsMaterialSheetScroll,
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
    this.layoutOffer,
    required this.ownsSearchScrollEdges,
    required this.ownsMaterialSheetScroll,
    super.child,
  });

  final MediaQueryData? environment;
  final Widget? content;
  final ({double width, double height})? layoutOffer;
  final bool ownsSearchScrollEdges;
  final bool ownsMaterialSheetScroll;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _PresentationLayoutNode(
        width: environment?.size.width ?? 0,
        height: environment?.size.height ?? 0,
        offer: layoutOffer,
      );

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    final box = node as _PresentationLayoutNode;
    box.width = environment?.size.width ?? 0;
    box.height = environment?.size.height ?? 0;
    if (box.offer != layoutOffer) {
      box.offer = layoutOffer;
      box.markNeedsLayout();
    }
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

/// Tight native bounds normally use SizedBox layout. A sheet's independent
/// native offer instead lets the child return its ordinary constrained size.
class _PresentationLayoutNode extends SizedBoxLayoutNode {
  _PresentationLayoutNode({
    required double super.width,
    required double super.height,
    this.offer,
  });

  ({double width, double height})? offer;

  @override
  void performLayout() {
    if (offer case final bounds?) {
      final offered = BoxConstraints(
        minWidth: bounds.width,
        maxWidth: bounds.width,
        maxHeight: bounds.height,
      );
      child?.layout(offered, parentUsesSize: true);
      size = child?.size ?? offered.smallest;
      if (constraints!.constrain(size) != size) {
        throw StateError(
          'Presentation parent constraints conflict with native offer.',
        );
      }
      return;
    }
    final expected = Size(width!, height!);
    if (constraints!.constrain(expected) != expected) {
      throw StateError(
        'Presentation parent constraints conflict with native bounds.',
      );
    }
    super.performLayout();
  }
}

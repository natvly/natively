import 'package:natively_foundation/natively_foundation.dart' show Color;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'native_control.dart';

/// Reports the surface of a sheet's direct Scaffold through its existing root.
bool reportSheetScaffoldSurface(Element source, Color? color) {
  for (
    var ancestor = source.parent;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (ancestor is _PresentationElement) {
      // Material derives its shape fill from the existing Scaffold decoration.
      if (ancestor.root.measurementContext?.platform == 2) return false;
      ancestor.setScaffoldSurface(source, color);
      return true;
    }
    if (ancestor is LayoutElement) return false;
  }
  return false;
}

/// Send only updates for existing native alert slots.
void reportStockAlertUpdate(Element source, String payload) {
  for (
    var ancestor = source.parent;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (ancestor is _PresentationElement) {
      if (ancestor._alertUpdate != payload) {
        ancestor._alertUpdate = payload;
        ancestor.root.markPropertyChanged(ancestor.nativeId);
      }
      return;
    }
  }
  throw StateError('Missing dialog presentation root.');
}

/// Sends the stock route's paint through its existing detached root.
void reportStockAlertTheme(
  Element source,
  NativeValue? Function(NativeControlRootElement root) resolve,
) {
  for (
    var ancestor = source.parent;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (ancestor is _PresentationElement) {
      ancestor.setStockAlertTheme(resolve(ancestor.root));
      return;
    }
  }
  throw StateError('A stock alert requires a detached presentation root.');
}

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
    MediaQueryData? preparationEnvironment,
    ({double width, double height})? layoutOffer,
    bool ownsSearchScrollEdges = false,
    bool looseDialogWidth = false,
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
    if (environment == null &&
        preparationEnvironment == null &&
        content != null) {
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
      looseDialogWidth: looseDialogWidth,
      ownsMaterialSheetScroll: ownsMaterialSheetScroll,
      child: content == null
          ? null
          : MediaQuery(
              data: environment ?? preparationEnvironment!,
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
    required this.looseDialogWidth,
    required this.ownsMaterialSheetScroll,
    super.child,
  });

  final MediaQueryData? environment;
  final Widget? content;
  final ({double width, double height})? layoutOffer;
  final bool ownsSearchScrollEdges;
  final bool looseDialogWidth;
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
        looseWidth: looseDialogWidth,
        offer: layoutOffer,
      );

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    final box = node as _PresentationLayoutNode;
    box.width = environment?.size.width ?? 0;
    box.height = environment?.size.height ?? 0;
    if (box.offer != layoutOffer || box.looseWidth != looseDialogWidth) {
      box.looseWidth = looseDialogWidth;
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

  Color? _scaffoldSurface;

  Element? _surfaceOwner;

  NativeValue? _stockAlertTheme;
  String? _alertUpdate;

  void setScaffoldSurface(Element source, Color? color) {
    final owner = color == null ? null : source;
    if (identical(_surfaceOwner, owner) && _scaffoldSurface == color) return;
    _surfaceOwner = owner;
    _scaffoldSurface = color;
    root.markPropertyChanged(nativeId);
  }

  void setStockAlertTheme(NativeValue? theme) {
    if (_stockAlertTheme == theme) return;
    _stockAlertTheme = theme;
    root.markPropertyChanged(nativeId);
  }

  @override
  Map<String, NativeValue> get properties => {
    ...super.properties,
    if (_surfaceOwner?.isActive == true && _scaffoldSurface != null)
      'backgroundColor': NativeValue.fromColor(_scaffoldSurface!),
    'nativeTheme': ?_stockAlertTheme,
    if (_alertUpdate case final update?)
      'stockDialogUpdate': NativeStringValue(update),
  };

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
    required this.looseWidth,
    this.offer,
  });

  bool looseWidth;
  ({double width, double height})? offer;

  @override
  void performLayout() {
    if (offer case final bounds?) {
      final offered = BoxConstraints(
        minWidth: looseWidth ? 0 : bounds.width,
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

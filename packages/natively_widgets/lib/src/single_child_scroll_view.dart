// SingleChildScrollView widget for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/LAYOUT.md, ADR-0017,
// and the pinned Flutter baseline.

import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'native_control.dart';
import 'scroll_controller.dart';

/// A box in which a single widget can be scrolled.
///
/// This widget is useful when you have a single box that will normally be
/// entirely visible, for example a clock face, but you need to make sure it
/// can be scrolled if the container gets too small in one dimension.
class SingleChildScrollView extends NativeControl {
  /// Creates a box in which a single widget can be scrolled.
  const SingleChildScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.padding,
    this.controller,
    super.child,
  });

  /// The axis along which the scroll view scrolls.
  ///
  /// Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Whether the scroll view scrolls in the reading direction.
  ///
  /// Defaults to false.
  final bool reverse;

  /// The amount of space by which to inset the child.
  final EdgeInsetsGeometry? padding;

  /// An object that can be used to control the position to which this scroll
  /// view is scrolled.
  final ScrollController? controller;

  @override
  NativeViewType get viewType => const NativeViewType('UIScrollView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final textDirection = context != null
        ? Directionality.maybeOf(context)
        : null;
    return {
      // Native wire contract: 0 = vertical, 1 = horizontal. Do not use
      // Axis.index here because Axis is declared horizontal, vertical.
      'scrollDirection': NativeValue.int(
        scrollDirection == Axis.vertical ? 0 : 1,
      ),
      'reverse': NativeValue.bool(reverse),
      if (textDirection != null)
        'textDirection': NativeValue.int(
          textDirection == TextDirection.rtl ? 0 : 1,
        ),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SingleChildScrollLayoutNode(scrollDirection: scrollDirection);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {}

  @override
  SingleChildScrollViewElement createElement() =>
      SingleChildScrollViewElement(this);
}

/// Element for [SingleChildScrollView] managing native scroll host properties,
/// layout synchronization, [ScrollController] attachment, and scroll events.
class SingleChildScrollViewElement extends NativeControlElement
    implements ScrollPosition {
  SingleChildScrollViewElement(SingleChildScrollView super.widget);

  SingleChildScrollView get scrollWidget => widget as SingleChildScrollView;

  ScrollController? _controller;
  double _pixels = 0.0;
  double _confirmedPixels = 0.0;
  Size _lastContentSize = Size.zero;
  EdgeInsets _resolvedPadding = EdgeInsets.zero;
  bool _initialJumpPending = false;

  SingleChildScrollLayoutNode get _scrollLayoutNode =>
      layoutNode as SingleChildScrollLayoutNode;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _resolvePadding();
    _scrollLayoutNode.onLayout = () {
      root.markNativeGeometryChanged(this);
      if (_initialJumpPending && _scrollLayoutNode.hasSize) {
        _initialJumpPending = false;
        // Synchronise native even when the requested logical offset is zero.
        // A newly attached controller must not inherit an old physical offset.
        _synchroniseNativeOffset(_pixels);
      }
      _checkContentSize();
    };
    _attachController(scrollWidget.controller);
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _resolvePadding();
  }

  void _resolvePadding() {
    final textDir = Directionality.maybeOf(this);
    final resolved = scrollWidget.padding?.resolve(textDir) ?? EdgeInsets.zero;
    if (_resolvedPadding != resolved) {
      _resolvedPadding = resolved;
      _scrollLayoutNode.padding = _resolvedPadding;
      if (_scrollLayoutNode.hasSize) {
        _scrollLayoutNode.markNeedsLayout();
      }
    }
  }

  @override
  void update(NativeControl newWidget) {
    final oldWidget = scrollWidget;
    super.update(newWidget);
    final updated = scrollWidget;
    _resolvePadding();

    _scrollLayoutNode.scrollDirection = updated.scrollDirection;
    _scrollLayoutNode.padding = _resolvedPadding;

    if (oldWidget.controller != updated.controller) {
      _detachController(oldWidget.controller);
      _attachController(updated.controller);
    }
  }

  @override
  void unmount() {
    _detachController(scrollWidget.controller);
    super.unmount();
  }

  void _attachController(ScrollController? controller) {
    final hadObservers = _controller != null;
    _controller = controller;
    if (controller != null) {
      _pixels = controller.initialScrollOffset;
      controller.attach(this);
      // Always synchronise the newly attached controller with native,
      // including logical zero. Without this, attaching a default controller
      // to an already-scrolled native view would leave Dart/native divergent.
      if (_scrollLayoutNode.hasSize) {
        _synchroniseNativeOffset(controller.initialScrollOffset);
      } else {
        _initialJumpPending = true;
      }
    }
    if (hadObservers != (_controller != null)) {
      root.markEventsChanged(nativeId);
    }
  }

  void _detachController(ScrollController? controller) {
    final hadObservers = _controller != null;
    controller?.detach(this);
    if (identical(_controller, controller)) {
      _controller = null;
    }
    if (hadObservers != (_controller != null)) {
      root.markEventsChanged(nativeId);
    }
  }

  void _checkContentSize() {
    if (_scrollLayoutNode.hasSize) {
      if (_scrollLayoutNode.contentSize != _lastContentSize) {
        _lastContentSize = _scrollLayoutNode.contentSize;
        root.markPropertyChanged(nativeId);
      }
      if (_pixels > maxScrollExtent) {
        // This intentionally includes maxScrollExtent == 0.0. Content can
        // shrink below the viewport and must clamp an existing offset to zero.
        jumpTo(maxScrollExtent);
      }
    }
  }

  @override
  Map<String, NativeValue> get properties {
    final props = Map<String, NativeValue>.of(super.properties);
    props['contentWidth'] = NativeValue.double(
      _scrollLayoutNode.hasSize ? _scrollLayoutNode.contentSize.width : 0.0,
    );
    props['contentHeight'] = NativeValue.double(
      _scrollLayoutNode.hasSize ? _scrollLayoutNode.contentSize.height : 0.0,
    );
    return props;
  }

  @override
  Map<String, Function> get callbacks {
    if (_controller != null) {
      return {'scroll': handleScrollEvent};
    }
    return const {};
  }

  void handleScrollEvent([Object? payload]) {
    double? offset;
    if (payload is double) {
      offset = payload;
    } else if (payload is num) {
      offset = payload.toDouble();
    } else if (payload is List<int> && payload.length >= 8) {
      final bytes = Uint8List.fromList(payload);
      final byteData = ByteData.sublistView(bytes);
      offset = byteData.getFloat64(0, Endian.little);
    }
    if (offset != null) {
      _confirmedPixels = offset;
      _pixels = offset;
      notifyListeners();
    }
  }

  // --- ScrollPosition Implementation ---

  @override
  double get pixels => _pixels;

  @override
  double get maxScrollExtent {
    if (!_scrollLayoutNode.hasSize) return 0.0;
    final contentExtent = scrollWidget.scrollDirection == Axis.vertical
        ? _scrollLayoutNode.contentSize.height
        : _scrollLayoutNode.contentSize.width;
    final viewportExtent = scrollWidget.scrollDirection == Axis.vertical
        ? _scrollLayoutNode.size.height
        : _scrollLayoutNode.size.width;
    final maxExtent = contentExtent - viewportExtent;
    return maxExtent > 0.0 ? maxExtent : 0.0;
  }

  void _synchroniseNativeOffset(double value) {
    final clamped = value.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: false);
  }

  @override
  void jumpTo(double value) {
    final clamped = value.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: true);
  }

  void _queueScrollTo(double clamped, {required bool notifyImmediately}) {
    final previousConfirmed = _confirmedPixels;
    _pixels = clamped;
    root.queueMutation(
      ScrollToMutation(id: nativeId, offset: clamped, animated: false),
      onSuccess: () {
        _confirmedPixels = clamped;
        // A retry may have rolled the optimistic Dart offset back while the
        // command remained pending. Commit success is authoritative even if a
        // fake/test host does not emit a native scroll event synchronously.
        if (_pixels != clamped) {
          _pixels = clamped;
          notifyListeners();
        }
      },
      onFailure: () {
        if (_pixels != previousConfirmed) {
          _pixels = previousConfirmed;
          notifyListeners();
        }
      },
    );
    if (notifyImmediately) {
      notifyListeners();
    }
  }

  @override
  void notifyListeners() {
    _controller?.notifyListeners();
  }
}

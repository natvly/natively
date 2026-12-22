part of 'lazy_viewport.dart';

/// Finite ordinary ListView with an indexed, UIKit-owned viewport.
final class PlainUIKitLazyScrollView extends LazyScrollView {
  const PlainUIKitLazyScrollView({
    super.scrollDirection,
    super.reverse,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.contentInsetAdjustmentBehavior,
    super.padding,
    super.controller,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    required super.childrenDelegate,
    required super.strategy,
  });

  @override
  NativeViewType get viewType => const NativeViewType('NativePlainList');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final direction = context == null ? null : Directionality.maybeOf(context);
    final scrollbar = context == null
        ? null
        : NativelyScrollbarScope.maybeOf(context);
    scrollbar?.validateForController(controller);
    final insets = padding?.resolve(direction) ?? EdgeInsets.zero;

    return {
      if (contentInsetAdjustmentBehavior case final mode?)
        if (context is NativeControlElement &&
            context.root.measurementContext?.platform == 1 &&
            context.root.supportsIOSContentInsetAdjustmentBehavior)
          'contentInsetAdjustmentBehavior': NativeValue.int(mode.index),
      'plainListCount': NativeValue.int(childrenDelegate.estimatedChildCount!),
      'contentPaddingTop': NativeValue.double(insets.top),
      'contentPaddingBottom': NativeValue.double(insets.bottom),
      'contentPaddingLeft': NativeValue.double(insets.left),
      'contentPaddingRight': NativeValue.double(insets.right),
      'scrollbarVisible': NativeValue.bool(scrollbar != null),
      if (direction != null)
        'textDirection': NativeValue.int(
          direction == TextDirection.rtl ? 0 : 1,
        ),
    };
  }

  @override
  LazyScrollViewElement createElement() => _PlainUIKitLazyElement(this);
}

final class _PlainUIKitLazyElement extends LazyScrollViewElement {
  _PlainUIKitLazyElement(super.widget);

  List<(int, int)>? _nativeWindow;
  List<(int, int)> _nativeDestination = const [];
  double? _initialOffset;
  double? _nativeMaximum;

  @override
  Map<String, NativeValue> get properties => super._plainProperties;

  @override
  Map<String, Function> get callbacks => {
    'plainListDemand': _receiveDemand,
    'groupedListScroll': _receiveMetrics,
    if (_isAnimating) 'scrollAnimationEnd': handleScrollAnimationEnd,
  };

  @override
  double get maxScrollExtent => _nativeMaximum ?? 0.0;

  @override
  void ensureDescendantVisible(
    LayoutNode descendant, {
    required EdgeInsets viewInsets,
    required EdgeInsets scrollPadding,
  }) {
    final boundary = visibilityBoundary(this);
    final geometry = ensureVisibleGeometry(
      descendant: descendant,
      scrollNode: _lazyLayoutNode,
      rootNode: boundary.node,
      viewInsets: boundary.insets,
    );
    if (geometry == null) return;

    for (final row in _childElements.values.cast<NativeControlElement>()) {
      final rect = rectInVisibilityAncestor(descendant, row.layoutNode);
      if (rect == null) continue;

      root.queueMutation(
        EnsureVisibleMutation(
          id: row.nativeId,
          descendantRect: rect,
          scrollPadding: scrollPadding,
          viewportInsets: geometry.viewportInsets,
        ),
        isCurrent: () =>
            row.isActive &&
            identical(row.parent, this) &&
            rectInVisibilityAncestor(descendant, row.layoutNode) == rect,
      );
      return;
    }
  }

  @override
  void _synchroniseNativeOffset(double offset) {
    if (_nativeMaximum == null) {
      _initialOffset = offset;
      return;
    }
    super._synchroniseNativeOffset(offset);
  }

  @override
  void _queueScrollTo(double clamped, {required bool notifyImmediately}) {
    _pixels = clamped;
    _uncommittedScrollTos++;
    root.queueMutation(
      ScrollToMutation(id: nativeId, offset: clamped, animated: false),
      onSuccess: () => _uncommittedScrollTos--,
      onFailure: () {
        _uncommittedScrollTos--;
        if (_uncommittedScrollTos == 0 && _pixels != _confirmedPixels) {
          _pixels = _confirmedPixels;
          _controller?.notifyListeners();
        }
      },
    );
    if (notifyImmediately) {
      _controller?.notifyListeners();
    }
  }

  void _receiveMetrics([Object? payload]) {
    if (payload is! List<int> || payload.length != 16) return;
    final bytes = ByteData.sublistView(Uint8List.fromList(payload));
    final offset = bytes.getFloat64(0, Endian.little);
    final maximum = bytes.getFloat64(8, Endian.little);
    if (!offset.isFinite ||
        !maximum.isFinite ||
        offset < 0 ||
        maximum < offset) {
      return;
    }

    final previousMaximum = _nativeMaximum;
    _nativeMaximum = maximum;
    final initial = _initialOffset;
    _initialOffset = null;
    if (initial != null && initial != offset && _controller != null) {
      _confirmedPixels = offset;
      _synchroniseNativeOffset(initial);
    } else if (_uncommittedScrollTos == 0) {
      final changed = _pixels != offset || previousMaximum != maximum;
      _confirmedPixels = _pixels = offset;
      if (changed) _controller?.notifyListeners();
    }
  }

  void _receiveDemand([Object? payload]) {
    if (payload is! List<int> || payload.length < 4) return;
    final bytes = ByteData.sublistView(Uint8List.fromList(payload));
    final version = bytes.getUint8(0);
    final reason = bytes.getUint8(1);
    final length = bytes.getUint16(2, Endian.little);
    if (version != 1 || reason > 1 || bytes.lengthInBytes != 4 + length * 8) {
      return;
    }

    var last = 0;
    final ranges = <(int, int)>[];
    for (var i = 0; i < length; i++) {
      final start = bytes.getUint32(4 + i * 8, Endian.little);
      final end = bytes.getUint32(8 + i * 8, Endian.little);
      if (start < last || end <= start) return;
      ranges.add((start, end));
      last = end;
    }

    final previous = reason == 0 ? _nativeWindow : _nativeDestination;
    if (previous != null &&
        previous.length == ranges.length &&
        previous.indexed.every((entry) => entry.$2 == ranges[entry.$1])) {
      return;
    }
    if (reason == 0) {
      _nativeWindow = ranges;
    } else {
      _nativeDestination = ranges;
    }
    _requestVirtualisationLayout();
  }

  @override
  bool _updateContentGeometry({
    bool reconcileChildren = false,
    bool forceGeometry = false,
  }) => _evaluateVirtualisation(
    reconcileChildren: reconcileChildren,
    forceGeometry: forceGeometry,
  );

  @override
  bool _evaluateVirtualisation({
    bool reconcileChildren = false,
    bool forceGeometry = false,
  }) {
    if (!_lazyLayoutNode.hasSize || _viewportExtent <= 0.0) return false;

    final count = _itemCount;
    final (first, last) = lazyWidget.strategy.computeRetainedRange(
      scrollOffset: 0,
      viewportExtent: _viewportExtent,
      cacheExtentBefore: 0,
      cacheExtentAfter: _baseCacheExtent,
      itemCount: count,
      padding: _resolvedPadding,
      scrollDirection: Axis.vertical,
      constraints: _lazyLayoutNode.constraints!,
      mainAxisReversed: false,
    );
    final windows = [
      ...(_nativeWindow?.isNotEmpty == true
          ? _nativeWindow!
          : [(first, last + 1)]),
      ..._nativeDestination,
    ];
    final requested = <int>{
      for (final (start, end) in windows)
        for (var index = start; index < min(end, count); index++) index,
    }.toList()..sort();

    return _syncMountedRange(
      requested.isEmpty ? 0 : requested.first,
      requested.isEmpty ? -1 : requested.last,
      indexedWindow: requested.toSet(),
      keepAlive: _focusedChildIndex(),
      reconcileExisting: reconcileChildren,
      forceGeometry: forceGeometry,
    );
  }

  @override
  bool _recordMeasuredExtentsAfterLayout() => false;

  @override
  Offset _rowLayoutOffset(Rect frame) => Offset(frame.left, 0);

  @override
  Widget _buildRow(int index) {
    final child = super._buildRow(index);
    final key = child?.key;
    final strategy = lazyWidget.strategy as ListViewportStrategy;

    return _PlainListRow(
      key: key == null ? null : ValueKey<Key>(key),
      rowKey: key,
      index: index,
      child: child ?? SizedBox(height: strategy._effectiveItemExtent(index)),
    );
  }

  @override
  Key? _rowKey(Widget widget) => (widget as _PlainListRow).rowKey;
}

final class _PlainListRow extends NativeControl {
  const _PlainListRow({
    super.key,
    required this.rowKey,
    required this.index,
    super.child,
  });

  final Key? rowKey;
  final int index;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'plainListIndex': NativeValue.int(index),
  };

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      ProxyLayoutNode();
}

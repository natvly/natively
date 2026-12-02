part of 'text_button.dart';

/// Selects the native slot before ordinary component inflation. Components keep
/// their normal Elements; the first structural terminal starts ordinary hosting.
class _AppBarSlot extends Widget {
  const _AppBarSlot({
    super.key,
    required this.content,
    required this.role,
    required this.bar,
  });

  final Widget content;
  final int role;
  final _AppBarElement bar;

  @override
  Element createElement() => _AppBarSlotElement(this);
}

class _AppBarSlotElement extends Element {
  _AppBarSlotElement(_AppBarSlot super.widget);

  Element? content;

  _AppBarSlot get configuration => widget as _AppBarSlot;

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is StatelessWidget ||
        candidate is StatefulWidget ||
        candidate is InheritedWidget) {
      return null;
    }
    if (configuration.role == 1 && candidate.runtimeType == Text) {
      _AppBarElement._validateTitle(candidate as Text);
      return _AppBarTitleTextElement(candidate, configuration.bar);
    }
    if (configuration.role != 1 &&
        (candidate is IconButton ||
            candidate is TextButton ||
            candidate is Button)) {
      return _ConfiguredButtonElement(candidate as NativeControl, hosted: true);
    }
    return _HostedContentElement(
      candidate,
      bar: configuration.bar,
      role: configuration.role,
    );
  }

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    performRebuild();
  }

  @override
  void update(covariant _AppBarSlot newWidget) {
    super.update(newWidget);
    performRebuild();
  }

  @override
  void performRebuild() {
    final slot = configuration;
    Widget item = slot.content;
    if (slot.role != 1) {
      final bar = slot.bar.widget as AppBar;
      final component = AppBarTheme.of(slot.bar);
      final overall = bar.iconTheme ?? component.iconTheme;
      final icon = slot.role == 2
          ? bar.actionsIconTheme ?? component.actionsIconTheme ?? overall
          : overall;
      item = _AppBarItemDefaults(
        icon: icon,
        label: bar.toolbarTextStyle ?? component.toolbarTextStyle,

        child: item,
      );
    }

    content = updateChild(content, item, null);
    super.performRebuild();
    configuration.bar.markNeedsBuild();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (content != null) visitor(content!);
  }
}

class _AppBarItemDefaults extends InheritedWidget {
  const _AppBarItemDefaults({
    required this.icon,
    required this.label,
    required super.child,
  });

  final IconThemeData? icon;
  final TextStyle? label;

  @override
  bool updateShouldNotify(_AppBarItemDefaults oldWidget) =>
      icon != oldWidget.icon || label != oldWidget.label;
}

Element? _appBarTerminal(Element? element) {
  while (true) {
    if (element is ComponentElement) {
      element = element.child;
    } else if (element is _AppBarSlotElement) {
      element = element.content;
    } else {
      return element;
    }
  }
}

/// One adapter for every admitted slot. It stores the original terminal widget,
/// so compatible updates retain both the ordinary child Element and native root.
class _HostedContentElement extends Element {
  _HostedContentElement(
    super.widget, {
    required this.bar,
    required this.role,
    this.button,
    this.artwork = false,
  });

  final _AppBarElement? bar;
  final int role;
  final _ConfiguredButtonElement? button;
  final bool artwork;

  Element? _attachment;
  _HostedRootElement? contentRoot;
  Size? offer;
  Size? allocation;
  Size? preferred;
  String? publishedStatus;

  NativeControlRootElement get root =>
      ((bar as NativeControlElement?) ?? button!).root;
  bool get interactive => button != null;
  bool get body => button != null && !button!.hosted;
  bool get hasAllocation => allocation != null;
  NativeNodeId get rootId => contentRoot!.nativeId;
  NativeNodeId get itemId => (_attachment as NativeControlElement).nativeId;

  @override
  Element? scopedChildElement(Widget candidate) => candidate.createElement();

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    _requireCapability();
    performRebuild();
  }

  void _requireCapability() {
    if (role == 2 &&
        !interactive &&
        root.measurementContext?.passiveAppBarActionsVersion != 1) {
      throw UnsupportedError(
        'Passive AppBar actions require native capability 1. Rebuild the native host.',
      );
    }
    if (!(body ? const [2, 3] : const [1, 2, 3]).contains(
      root.measurementContext?.appBarSubtreeVersion,
    )) {
      throw UnsupportedError(
        'Composed AppBar content requires native subtree hosting capability 1. Rebuild the native host.',
      );
    }
  }

  @override
  void update(Widget newWidget) {
    super.update(newWidget);
    performRebuild();
  }

  @override
  void performRebuild() {
    _requireCapability();
    _attachment = updateChild(
      _attachment,
      role != 1 && !interactive ? _PassiveLeading(this) : _HostedRoot(this),
      null,
    );
    // The composed component may live above this adapter. Updating its
    // structural terminal can dirty only the child's tight allocation boundary;
    // the host must also remeasure that child against the loose native offer.
    if (artwork) {
      final viewport = MediaQuery.sizeOf(this);
      offer = viewport;
    }
    contentRoot?.layoutNode.markNeedsLayout();
    contentRoot?.markNativeGeometryChanged();
    super.performRebuild();
  }

  void bounds(Object? payload) {
    if (!isActive) return;
    if (payload is! Uint8List || payload.length != 48) {
      throw ArgumentError('hostedBounds requires exactly 48 bytes.');
    }
    final data = ByteData.sublistView(payload);
    final format = data.getUint32(0, Endian.little);
    final flags = data.getUint32(4, Endian.little);
    final serial = data.getUint64(8, Endian.little);
    final nextOffer = Size(
      data.getFloat64(16, Endian.little),
      data.getFloat64(24, Endian.little),
    );
    final nextAllocation = Size(
      data.getFloat64(32, Endian.little),
      data.getFloat64(40, Endian.little),
    );
    if (format != 1 ||
        flags > 1 ||
        serial == 0 ||
        !nextOffer.width.isFinite ||
        !nextOffer.height.isFinite ||
        nextOffer.width <= 0 ||
        nextOffer.height <= 0 ||
        !nextAllocation.width.isFinite ||
        !nextAllocation.height.isFinite ||
        nextAllocation.width < 0 ||
        nextAllocation.height < 0 ||
        nextAllocation.width > nextOffer.width ||
        nextAllocation.height > nextOffer.height ||
        (flags == 1 &&
            (nextAllocation.width == 0 || nextAllocation.height == 0))) {
      throw ArgumentError(
        'Invalid hostedBounds format, flags or content geometry.',
      );
    }
    if (serial != root.measurementContext?.metricContextSerial) return;
    final visible = flags == 1;
    if (offer == nextOffer && (!visible || allocation == nextAllocation)) {
      return;
    }
    if (!body) offer = nextOffer;
    if (visible) {
      final firstAllocation = allocation == null;
      allocation = nextAllocation;
      if (firstAllocation) root.markNativeStructureChanged();
    }
    contentRoot?.layoutNode.markNeedsLayout();
    markNeedsBuild();
    bar?.markNeedsBuild();
    button?.markNeedsBuild();
  }

  String get statusText {
    final entries = <String>[];
    void collect(Element element) {
      if (element is NativeControlElement) {
        final control = element.widget as NativeControl;
        final properties = control.computeProperties(element);
        final passiveText =
            control.viewType.value == 'UITextView' &&
            properties['interactiveSelectionEnabled'] ==
                const NativeBoolValue(false);

        if (!control.viewType.isPassiveContent && !passiveText) {
          throw UnsupportedError(
            'Passive AppBar status cannot contain interactive native content.',
          );
        }
        if (control.viewType.isPassiveLeaf || passiveText) {
          final label =
              (properties['semanticsLabel'] as NativeStringValue?)?.value;
          if (label == '') return;
          final text = switch (properties['text']) {
            NativeStringValue(:final value) => value,
            NativeAttributedTextValue(:final value) => value.text,
            _ => null,
          };
          final value =
              (properties['semanticsValue'] as NativeStringValue?)?.value;
          final number =
              (properties['progressValue'] as NativeDoubleValue?)?.value;
          final name = label ?? text ?? '';
          final status =
              value ?? (number == null ? '' : '${(number * 100).round()}%');
          if (name.trim().isNotEmpty) {
            entries.add(
              [name, if (status.trim().isNotEmpty) status].join(', '),
            );
          }
          return;
        }
      }
      element.visitChildren(collect);
    }

    if (contentRoot != null) collect(contentRoot!);
    final summary = entries.join(' ');
    if (summary.trim().isEmpty || utf8.encode(summary).length > 65535) {
      throw ArgumentError(
        'A passive AppBar action needs a nonempty status summary. Supply Text or a CircularProgressIndicator semanticsLabel; use an empty label only for decorative leaves.',
      );
    }
    return summary;
  }

  void preferredSize(Size value) {
    if (preferred == value) return;
    preferred = value;
    root.markPropertyChanged(rootId);
    if (body) button!.layoutNode.markNeedsLayout();
  }

  AppBarSubtreeSize descriptor(int index) => AppBarSubtreeSize(
    role: role,
    mode: interactive ? 1 : 0,
    actionIndex: role == 2 ? index : 0,
    width: preferred?.width ?? 0,
    height: preferred?.height ?? 0,
  );

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_attachment != null) visitor(_attachment!);
  }
}

class _HostedRoot extends NativeControl {
  _HostedRoot(this.owner) : super(child: owner.widget);

  final _HostedContentElement owner;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    if (owner.artwork) 'navigationArtwork': const NativeValue.bool(true),
    if (owner.preferred case final size? when !owner.artwork) ...{
      'hostedPreferredWidth': NativeValue.double(size.width),
      'hostedPreferredHeight': NativeValue.double(size.height),
    },
  };

  @override
  Map<String, Function> get callbacks => {
    if (!owner.artwork) 'hostedBounds': owner.bounds,
  };

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _HostedLayoutNode(owner);

  @override
  NativeControlElement createElement() => _HostedRootElement(this);
}

class _HostedRootElement extends NativeControlElement
    implements ComposedIconHost {
  _HostedRootElement(_HostedRoot super.widget);

  _HostedContentElement get owner => (widget as _HostedRoot).owner;

  @override
  ({double? size, Color? color, FontWeight? weight})? get iconDefaults =>
      root.measurementContext?.appBarSubtreeVersion == 3
      ? owner.button?._composedIconDefaults(this)
      : null;

  @override
  Object? get fitRevision => owner.button?._composedIconFitRevision;

  @override
  Size fitGlyph(IconResource resource, FontWeight weight, double scale) =>
      owner.button!._fitComposedIcon(resource, weight, scale);

  void rebuildIcons() {
    void visit(Element element) {
      if (element.widget is Icon) {
        element.markNeedsBuild();
      } else {
        element.visitChildren(visit);
      }
    }

    if (child case final element?) visit(element);
  }

  @override
  bool get isPresentationRoot => true;

  @override
  bool get hasIndependentPresentation => false;

  @override
  bool get publishesNativeChildren => owner.artwork || owner.hasAllocation;

  @override
  void Function(Element? replacement)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) {
    // The retained host publishes its passive descendants in the ordinary
    // native batch. Their slots have no independent presentation to stage.
    return null;
  }

  @override
  void mount(Element? parent, Object? slot) {
    owner.contentRoot = this;
    super.mount(parent, slot);
  }

  @override
  void attachToLayoutHost() => root.attachPresentationLayout(this);

  @override
  void markNativeGeometryChanged([LayoutElement? source]) {
    // Descendant inherited updates can stop at the tight allocation boundary.
    // Remeasure against the native offer before publishing preferred geometry.
    if (source != null && !identical(source, this)) {
      layoutNode.markNeedsLayout();
    }

    root.markNativeGeometryChanged(source ?? this);
  }

  @override
  Element? scopedChildElement(Widget candidate) {
    // Passivity is a native capability restriction, not a widget-class list.
    final passiveText =
        candidate is NativeControl &&
        candidate.viewType.value == 'UITextView' &&
        candidate.computeProperties(this)['interactiveSelectionEnabled'] ==
            const NativeBoolValue(false);

    if (candidate is NativeControl &&
        ((!candidate.viewType.isPassiveContent && !passiveText) ||
            candidate.callbacks.keys.any((event) => event != 'imageState'))) {
      throw UnsupportedError(
        'Composed AppBar content must be passive native-backed content; ${candidate.runtimeType} introduces a native control or interaction. Use the enclosing IconButton for input.',
      );
    }
    if (owner.interactive &&
        root.measurementContext?.appBarSubtreeVersion != 3 &&
        candidate is Icon &&
        (candidate.size == null || candidate.color == null)) {
      throw UnsupportedError(
        'Nested Icon inheritance in composed IconButton content is deferred. Set an explicit Icon.size and Icon.color, or use image, decoration and explicitly styled Text content.',
      );
    }
    return null;
  }

  @override
  void scopedChildReconciled() {
    layoutNode.markNeedsLayout();
    if (owner.body) owner.button!.layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
    if (owner.role == 2 &&
        !owner.interactive &&
        owner.publishedStatus != owner.statusText) {
      owner.publishedStatus = owner.statusText;
      (_appBarTerminal(owner._attachment) as NativeControlElement)
          .markNeedsBuild();
      owner.bar?.markNeedsBuild();
    }
  }
}

class _HostedLayoutNode extends ProxyLayoutNode {
  _HostedLayoutNode(this.contentOwner);

  final _HostedContentElement contentOwner;

  @override
  void performLayout() {
    final offer = contentOwner.offer;
    if (offer == null || child == null) {
      size = Size.zero;
      return;
    }
    child!.layout(
      BoxConstraints(maxWidth: offer.width, maxHeight: offer.height),
      parentUsesSize: true,
    );
    if (contentOwner.artwork) {
      size = child!.size;
      return;
    }
    contentOwner.preferredSize(child!.size);
    final allocated = contentOwner.allocation;
    if (allocated != null) {
      child!.layout(BoxConstraints.tight(allocated), parentUsesSize: true);
      size = allocated;
    } else {
      // Preferred geometry never enters the canonical native snapshot.
      size = Size.zero;
    }
  }
}

class _PassiveLeading extends NativeControl {
  _PassiveLeading(this.owner) : super(child: _HostedRoot(owner));

  final _HostedContentElement owner;

  @override
  NativeViewType get viewType => const NativeViewType('AppBarIconButton');

  @override
  Map<String, NativeValue> get properties => {
    'hostedSubtreeRoot': NativeValue.int(owner.rootId.value),
    'hostedSubtreeMode': const NativeValue.int(0),
    if (owner.role == 2)
      'hostedStatusText': NativeValue.string(owner.statusText),
  };

  @override
  NativeControlElement createElement() => _PassiveLeadingElement(this);
}

class _PassiveLeadingElement extends NativeControlElement {
  _PassiveLeadingElement(super.widget);

  @override
  bool get hasNativeOwnedGeometry => true;

  @override
  bool get reconcileChildBeforeProperties => true;
}

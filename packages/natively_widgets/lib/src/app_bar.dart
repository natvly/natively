part of 'text_button.dart';

/// Native title presentation. Medium and large share UIKit's large title.
enum AppBarTitleSize { standard, medium, large }

/// Explicit route intent; predecessor-dependent automatic mode is not admitted.
enum IOSLargeTitleDisplayMode { always }

/// MDC presentation size. Android remains expanded in stage 1.
enum AndroidCollapsingSize { medium, large }

class AndroidAppBarStyle {
  const AndroidAppBarStyle({this.collapsingSize});

  final AndroidCollapsingSize? collapsingSize;

  @override
  bool operator ==(Object other) =>
      other is AndroidAppBarStyle && collapsingSize == other.collapsingSize;

  @override
  int get hashCode => collapsingSize.hashCode;
}

/// An ordered group of top-level AppBar action keys. iOS-only.
class IOSBarActionGroup {
  const IOSBarActionGroup(this.keys);

  final List<Key> keys;

  @override
  bool operator ==(Object other) =>
      other is IOSBarActionGroup && _orderedStyleValuesEqual(keys, other.keys);

  @override
  int get hashCode => Object.hashAll(keys);
}

/// UIKit-owned action grouping. Requires iOS 26 when groups are specified.
/// Android retains its ordinary menu actions.
class IOSAppBarStyle {
  const IOSAppBarStyle({this.actionGroups, this.largeTitleDisplayMode});

  final IOSLargeTitleDisplayMode? largeTitleDisplayMode;

  final List<IOSBarActionGroup>? actionGroups;

  @override
  bool operator ==(Object other) =>
      other is IOSAppBarStyle &&
      largeTitleDisplayMode == other.largeTitleDisplayMode &&
      _orderedStyleValuesEqual(actionGroups, other.actionGroups);

  @override
  int get hashCode => Object.hash(
    largeTitleDisplayMode,
    actionGroups == null ? null : Object.hashAll(actionGroups!),
  );
}

/// Native route chrome on iOS; a structurally allocated Toolbar on Android.
class AppBar extends NativeControl {
  const AppBar({
    super.key,
    this.title,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.leadingWidth,
    this.actions,
    this.toolbarHeight,
    this.ios,
    this.android,
    this.titleSize = AppBarTitleSize.standard,
  });

  final Widget? title;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final double? leadingWidth;
  final List<Widget>? actions;
  final double? toolbarHeight;
  final IOSAppBarStyle? ios;
  final AndroidAppBarStyle? android;
  final AppBarTitleSize titleSize;

  @override
  Widget get child => _AppBarContents(
    title: title,
    leading: leading,
    actions: actions ?? const [],
  );

  @override
  NativeViewType get viewType => const NativeViewType('AppBar');

  @override
  Map<String, NativeValue> get properties =>
      throw StateError('AppBar requires mounted title configuration.');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (context is! _AppBarElement || context._configuration == null) {
      throw StateError('AppBar title configuration is unresolved.');
    }
    return context._configuration!;
  }

  double _height(NativeControlRootElement root) {
    _validateTitleSize();
    // MDC 1.13 m3_appbar_size_medium/large aliases its 112/152 dp tokens.
    // UIKit's route chrome does not consume this structural slot.
    final height = switch (titleSize) {
      AppBarTitleSize.standard => toolbarHeight ?? 56,
      AppBarTitleSize.medium => 112.0,
      AppBarTitleSize.large => 152.0,
    };
    if (!height.isFinite || height < 0) {
      throw ArgumentError.value(height, 'toolbarHeight');
    }
    return height;
  }

  void _validateTitleSize() {
    if (titleSize == AppBarTitleSize.standard &&
        (ios?.largeTitleDisplayMode != null ||
            android?.collapsingSize != null)) {
      throw ArgumentError(
        'AppBar standard titleSize cannot use '
        'IOSAppBarStyle.largeTitleDisplayMode or AndroidAppBarStyle.collapsingSize; '
        'select medium/large or remove the tuning.',
      );
    }
    if (titleSize != AppBarTitleSize.standard && toolbarHeight != null) {
      throw ArgumentError(
        'AppBar.toolbarHeight must be omitted with medium/large titleSize.',
      );
    }
    final size = android?.collapsingSize;
    if (size != null && size.name != titleSize.name) {
      throw ArgumentError(
        'AndroidAppBarStyle.collapsingSize must match AppBar.titleSize.',
      );
    }
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SizedBoxLayoutNode(width: double.infinity, height: _height(root));

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    (node as SizedBoxLayoutNode).height = _height(root);
  }

  @override
  NativeControlElement createElement() => _AppBarElement(this);
}

class _AppBarElement extends NativeControlElement {
  _AppBarElement(AppBar super.widget);

  Map<String, NativeValue>? _configuration;
  Element? _selectionBoundary;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _selectionBoundary = nativelyPrimaryScrollBoundary(this);
    invalidateNativelyPrimaryScrolls(this);
  }

  @override
  void deactivate() {
    super.deactivate();
    invalidateNativelyPrimaryScrolls(_selectionBoundary ?? this);
    _selectionBoundary = null;
  }

  @override
  Map<String, Function> get callbacks => {
    if (!_iosManaged &&
        _configuration?['appBarImpliedUp'] == const NativeValue.bool(true))
      'onPressed': () {
        if (!mounted ||
            !NavigationActivity.acceptsNativeAction(this) ||
            !NavigationActivity.canImplyPageBack(this)) {
          return;
        }
        final navigator = Navigator.maybeOf(this);
        if (navigator?.canPop() == true) navigator!.pop();
      },
  };

  /// UIKit's navigation controller owns every iOS AppBar's chrome.
  bool get _iosManaged => root.measurementContext?.platform == 1;

  /// ADR-0042 stage 2: inside an Android collapsing envelope, MDC owns the
  /// bar's height and collapse; it has no Dart slot.
  bool get _androidCollapsing {
    if (root.measurementContext?.platform != 2) return false;
    for (
      Element? ancestor = parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is AppBarEnvelopeElement) return ancestor.isNativeContainer;
    }
    return false;
  }

  @override
  bool get hasNativeOwnedGeometry => _iosManaged || _androidCollapsing;

  @override
  bool get reconcileChildBeforeProperties => true;

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is _AppBarContents) {
      return _AppBarContentsElement(candidate, this);
    }
    if (candidate is TextButton ||
        candidate is IconButton ||
        candidate is Button) {
      return _ConfiguredButtonElement(candidate as NativeControl, hosted: true);
    }
    if (candidate.runtimeType == Text) {
      final text = candidate as Text;
      _validateTitle(text);
      return _AppBarTitleTextElement(text, this);
    }
    if (candidate is StatelessWidget ||
        candidate is StatefulWidget ||
        candidate is InheritedWidget) {
      return null;
    }
    throw UnsupportedError('AppBar admits a Text title and button actions.');
  }

  /// The admitted title contract, enforced on creation and compatible updates.
  static void _validateTitle(Text text) {
    _ConfiguredButtonElement._validateText(text);
    if (text.textSpan != null ||
        text.textAlign != null ||
        text.semanticsLabel != null) {
      throw UnsupportedError(
        'AppBar admits a plain Text title with native font, colour and direction; native title alignment and accessibility remain platform-owned.',
      );
    }
  }

  @override
  void scopedChildReconciled() => markNeedsBuild();

  @override
  void completeChildConfiguration() {
    final bar = widget as AppBar;
    bar._validateTitleSize();
    if (bar.leadingWidth != null) {
      throw UnsupportedError(
        'AppBar.leadingWidth is owned by UIKit and Android Toolbar; omit leadingWidth.',
      );
    }
    if (_iosManaged && bar.toolbarHeight != null) {
      throw UnsupportedError(
        'iOS AppBar.toolbarHeight is owned by UINavigationController.',
      );
    }
    final contents = child as _AppBarContentsElement?;
    Element? terminal = contents?.title;
    while (terminal is ComponentElement) {
      terminal = terminal.child;
    }
    if (terminal != null && terminal is! _AppBarTitleTextElement) {
      throw UnsupportedError('AppBar title must resolve to Text.');
    }
    final projected = terminal as _AppBarTitleTextElement?;
    projected?.resolveAndPublish();

    for (final action in contents?.actions ?? const <Element>[]) {
      Element? current = action;
      while (current is ComponentElement) {
        current = current.child;
      }
      if (current is! _ConfiguredButtonElement || !current.hosted) {
        throw UnsupportedError(
          'AppBar actions must resolve to a supported button.',
        );
      }
    }
    Element? leading = contents?.leading;
    while (leading is ComponentElement) {
      leading = leading.child;
    }
    if (leading != null &&
        (leading is! _ConfiguredButtonElement || !leading.hosted)) {
      throw UnsupportedError(
        'AppBar leading must resolve to one supported button.',
      );
    }
    final leadingItem = leading as _ConfiguredButtonElement?;
    final groups = bar.ios?.actionGroups;
    if (groups != null) {
      final actions = contents?.actions ?? const <Element>[];
      final keys = actions.map((action) => action.widget.key).toList();
      final flattened = groups.expand((group) => group.keys).toList();
      if (keys.contains(null) ||
          keys.toSet().length != keys.length ||
          groups.any((group) => group.keys.isEmpty) ||
          flattened.length != keys.length ||
          List.generate(
            keys.length,
            (i) => keys[i] != flattened[i],
          ).contains(true)) {
        throw ArgumentError(
          'IOSAppBarStyle.actionGroups must partition unique action keys exactly in reading order.',
        );
      }
      var index = 0;
      for (final group in groups) {
        for (final key in group.keys) {
          Element? action = actions[index++];
          while (action is ComponentElement) {
            action = action.child;
          }
          final appearance =
              (action as _ConfiguredButtonElement)._hostedBarStyle;
          if (group.keys.length > 1 && appearance?._isolated == true) {
            throw ArgumentError(
              'Isolated AppBar action $key (standalone or prominent) must have a singleton group.',
            );
          }
        }
      }
    }
    if (_iosManaged && groups != null) {
      _requireIOS26(root.measurementContext!, 'IOSAppBarStyle.actionGroups');
    }
    final pageBack = NavigationActivity.canImplyPageBack(this);
    final previousTitleSize = _configuration?['appBarTitleSize'];
    _configuration = Map.unmodifiable({
      if (bar.titleSize != AppBarTitleSize.standard)
        'appBarTitleSize': NativeValue.int(bar.titleSize.index),
      if (leadingItem != null)
        'appBarLeadingId': NativeValue.int(leadingItem.nativeId.value),
      if (_iosManaged)
        'appBarAutomaticallyImplyLeading': NativeValue.bool(
          bar.automaticallyImplyLeading,
        ),
      if (!_iosManaged)
        'appBarImpliedUp': NativeValue.bool(
          leadingItem == null && bar.automaticallyImplyLeading && pageBack,
        ),
      if (_iosManaged && groups != null)
        'appBarIOSActionGroups': NativeValue.string(
          groups.map((group) => group.keys.length).join(','),
        ),
      if (projected != null)
        for (final entry in projected.resolved!.entries)
          'appBarTitle.${entry.key}': entry.value,
    });
    if (previousTitleSize != _configuration?['appBarTitleSize']) {
      invalidateNativelyPrimaryScrolls(this);
    }
  }

  @override
  void ensureNativeConfigurationReady() {
    if (_configuration == null || childConfigurationPending) {
      throw StateError('AppBar title configuration is unresolved.');
    }
  }

  @override
  bool get childConfigurationPending {
    bool pending(Element element) {
      if (element is ComponentElement && element.dirty) return true;
      var found = false;
      element.visitChildren((child) => found |= pending(child));
      return found;
    }

    return child != null && pending(child!);
  }
}

/// Title and action keys occupy separate reconciliation domains.
class _AppBarContents extends Widget {
  const _AppBarContents({
    required this.title,
    required this.leading,
    required this.actions,
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Element createElement() =>
      throw StateError('AppBar contents require an AppBar owner.');
}

class _AppBarContentsElement extends Element {
  _AppBarContentsElement(_AppBarContents super.widget, this.bar);

  final _AppBarElement bar;

  Element? title;
  Element? leading;
  List<Element> actions = [];

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    performRebuild();
  }

  @override
  void update(covariant _AppBarContents widget) {
    super.update(widget);
    performRebuild();
  }

  @override
  void performRebuild() {
    final contents = widget as _AppBarContents;
    title = updateChild(title, contents.title, 'title');
    final previousLeading = leading;
    leading = updateChild(leading, contents.leading, 'leading');
    if (!identical(previousLeading, leading)) {
      bar.root.markNativeStructureChanged();
    }
    final previous = actions;
    actions = updateChildren(actions, contents.actions);
    if (previous.length != actions.length ||
        List.generate(
          actions.length,
          (i) => identical(previous[i], actions[i]),
        ).contains(false)) {
      bar.root.markNativeStructureChanged();
    }
    super.performRebuild();
    scopedChildReconciled();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (title != null) visitor(title!);
    if (leading != null) visitor(leading!);
    for (final action in actions) {
      visitor(action);
    }
  }
}

class _AppBarTitleTextElement extends Element {
  _AppBarTitleTextElement(Text super.widget, this.bar);

  final _AppBarElement bar;
  Map<String, NativeValue>? resolved;

  void resolveAndPublish() {
    final title = widget as Text;
    final properties = title.computeProperties(this);
    final style = title.style;
    if ((bar.hasNativeOwnedGeometry ||
            (bar.widget as AppBar).titleSize != AppBarTitleSize.standard) &&
        style?.fontSize == null &&
        style?.fontWeight == null &&
        style?.fontStyle == null &&
        style?.fontFamily == null) {
      // A native navigation title uses UIKit typography unless the application
      // requests a font. Ordinary Text defaults are not title overrides.
      properties.remove('fontSize');
      properties.remove('fontWeight');
      properties.remove('fontStyle');
      properties.remove('fontFamily');
    }
    resolved = Map.unmodifiable(properties);
    super.performRebuild();
  }

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    resolveAndPublish();
  }

  @override
  void update(covariant Text widget) {
    // Validate before adopting the widget so a rejected update leaves the
    // retained title and its published configuration unchanged.
    _AppBarElement._validateTitle(widget);
    super.update(widget);
    resolveAndPublish();
    bar.markNeedsBuild();
  }

  @override
  void performRebuild() {
    resolveAndPublish();
    bar.markNeedsBuild();
  }
}

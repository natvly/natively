part of 'text_button.dart';

/// Native route chrome on iOS; a structurally allocated Toolbar on Android.
class AppBar extends NativeControl {
  const AppBar({super.key, this.title, this.actions, this.toolbarHeight});

  final Widget? title;
  final List<Widget>? actions;
  final double? toolbarHeight;

  @override
  Widget get child =>
      _AppBarContents(title: title, actions: actions ?? const []);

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
    final height = toolbarHeight ?? 56;
    if (!height.isFinite || height < 0) {
      throw ArgumentError.value(height, 'toolbarHeight');
    }
    return height;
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

  @override
  bool get hasNativeOwnedGeometry => root.measurementContext?.platform == 1;

  @override
  bool get reconcileChildBeforeProperties => true;

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is _AppBarContents) {
      return _AppBarContentsElement(candidate, this);
    }
    if (candidate is IconButton) {
      candidate._validateHosted();
      return _TextButtonElement(candidate, hosted: true);
    }
    if (candidate.runtimeType == Text) {
      final text = candidate as Text;
      _TextButtonElement._validateText(text);
      if (text.textSpan != null ||
          text.textAlign != null ||
          text.semanticsLabel != null) {
        throw UnsupportedError(
          'AppBar admits a plain Text title with native font, colour and direction; native title alignment and accessibility remain platform-owned.',
        );
      }
      return _AppBarTitleTextElement(text, this);
    }
    if (candidate is StatelessWidget ||
        candidate is StatefulWidget ||
        candidate is InheritedWidget) {
      return null;
    }
    throw UnsupportedError(
      'AppBar admits a Text title and default IconButton actions.',
    );
  }

  @override
  void scopedChildReconciled() => markNeedsBuild();

  @override
  void completeChildConfiguration() {
    if (hasNativeOwnedGeometry && (widget as AppBar).toolbarHeight != null) {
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
      if (current is! _TextButtonElement || !current.hosted) {
        throw UnsupportedError(
          'AppBar actions must resolve to default IconButton.',
        );
      }
    }
    _configuration = Map.unmodifiable({
      if (projected != null)
        for (final entry in projected.resolved!.entries)
          'appBarTitle.${entry.key}': entry.value,
    });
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
  const _AppBarContents({required this.title, required this.actions});

  final Widget? title;
  final List<Widget> actions;

  @override
  Element createElement() =>
      throw StateError('AppBar contents require an AppBar owner.');
}

class _AppBarContentsElement extends Element {
  _AppBarContentsElement(_AppBarContents super.widget, this.bar);

  final _AppBarElement bar;

  Element? title;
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
    if (bar.hasNativeOwnedGeometry &&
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

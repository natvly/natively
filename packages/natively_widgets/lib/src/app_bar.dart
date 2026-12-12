part of 'text_button.dart';

/// Native title presentation. Medium and large share UIKit's large title.
enum AppBarTitleSize {
  /// Compact title. The default and the only size that accepts an explicit
  /// [AppBar.toolbarHeight].
  standard,

  /// UIKit large title or Android medium expanded title. With an admitted
  /// scrolling body, the native host owns collapse.
  medium,

  /// The same large-title appearance as [medium] on UIKit. Android uses its
  /// larger expanded presentation.
  large,
}

/// Explicit route intent; predecessor-dependent automatic mode is not admitted.
enum IOSLargeTitleDisplayMode {
  /// Enables UIKit large-title display for an expanded route. UIKit can
  /// still collapse the title during scrolling.
  always,
}

/// MDC presentation size. Static slots stay expanded; Scaffold envelopes collapse.
enum AndroidCollapsingSize {
  /// Confirms [AppBarTitleSize.medium] for the Android AppBar.
  medium,

  /// Confirms [AppBarTitleSize.large] for the Android AppBar.
  large,
}

/// Android-native AppBar size, title-placement and compact-row padding.
///
/// Null alignment values preserve the themed native placement; clearing an
/// override restores that default. Compact and expanded placement are separate.
/// The alignment fields intentionally have no effect on iOS. Native title
/// wrapping and truncation remain platform-owned.
class AndroidAppBarStyle {
  /// Creates Android AppBar overrides. Omit a field to preserve native styling.
  const AndroidAppBarStyle({
    this.collapsingSize,
    this.titleAlignment,
    this.expandedTitleAlignment,
    this.startPadding,
    this.endPadding,
  });

  /// Optional confirmation of medium/large titleSize; it must match the AppBar.
  /// Static placement does not become collapsible merely by setting this field.
  final AndroidCollapsingSize? collapsingSize;

  /// Compact Android placement, overriding AppBar.centerTitle when supplied.
  /// Null restores native placement; intentionally has no effect on iOS.
  final AndroidAppBarTitleAlignment? titleAlignment;

  /// Expanded Android title placement, independent of compact alignment.
  /// Null restores native placement; intentionally has no effect on iOS.
  final AndroidAppBarTitleAlignment? expandedTitleAlignment;

  /// Logical start padding of the compact row, in dp.
  ///
  /// Values must be finite and nonnegative. Null keeps the active native
  /// style. Zero removes only its start padding.
  /// The configured leading control moves with the row. Native content insets
  /// and button insets still apply. This has no effect on iOS or older hosts.
  final double? startPadding;

  /// Logical end padding of the compact row, in dp.
  ///
  /// Values must be finite and nonnegative. Null keeps the active native
  /// style. Zero removes only its end padding.
  /// The native toolbar end margin and button insets still apply. This has no
  /// effect on iOS or older hosts.
  final double? endPadding;

  @override
  bool operator ==(Object other) =>
      other is AndroidAppBarStyle &&
      collapsingSize == other.collapsingSize &&
      titleAlignment == other.titleAlignment &&
      expandedTitleAlignment == other.expandedTitleAlignment &&
      startPadding == other.startPadding &&
      endPadding == other.endPadding;

  @override
  int get hashCode => Object.hash(
    collapsingSize,
    titleAlignment,
    expandedTitleAlignment,
    startPadding,
    endPadding,
  );
}

/// An ordered group of top-level AppBar action keys. iOS-only.
class IOSBarActionGroup {
  const IOSBarActionGroup(this.keys);

  /// Ordered top-level trailing-action keys in this group; leading is not grouped.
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
  const IOSAppBarStyle({
    this.actionGroups,
    this.largeTitleDisplayMode,
    this.leadingSupplementsBackButton,
    this.backButtonTitle,
    this.backIndicatorText,
  });

  /// Expanded UIKit title intent; requires medium/large AppBar.titleSize.
  /// Supplying it for standard titleSize is invalid, including on Android.
  final IOSLargeTitleDisplayMode? largeTitleDisplayMode;

  /// Native trailing-action grouping on iOS 26+. Null retains native grouping.
  /// Android retains its ordinary action presentation.
  final List<IOSBarActionGroup>? actionGroups;

  /// Keep UIKit's native back control beside the supplied leading content.
  /// Null/false retains replacement behavior. Android intentionally ignores this.
  final bool? leadingSupplementsBackButton;

  /// The back title UIKit displays when navigating away from this bar's route.
  /// Null restores the native default; an empty string requests no title.
  /// This configures the predecessor item, not a custom back control.
  /// Android intentionally ignores this iOS-only extension.
  final String? backButtonTitle;

  /// Decorative text beside UIKit's native Back indicator on this route.
  /// This Natively iOS extension preserves the previous route's actual title in
  /// native navigation history. UIKit announces Back, not this decorative text.
  /// Null restores ordinary appearance; empty text requests an arrow only.
  /// Native preferred text sizing and fitting remain authoritative. Root routes
  /// do not acquire a Back control. Android intentionally ignores this property.
  final String? backIndicatorText;

  @override
  bool operator ==(Object other) =>
      other is IOSAppBarStyle &&
      largeTitleDisplayMode == other.largeTitleDisplayMode &&
      leadingSupplementsBackButton == other.leadingSupplementsBackButton &&
      backButtonTitle == other.backButtonTitle &&
      backIndicatorText == other.backIndicatorText &&
      _orderedStyleValuesEqual(actionGroups, other.actionGroups);

  @override
  int get hashCode => Object.hash(
    largeTitleDisplayMode,
    leadingSupplementsBackButton,
    backButtonTitle,
    backIndicatorText,
    actionGroups == null ? null : Object.hashAll(actionGroups!),
  );
}

/// Native route chrome on iOS; a structurally allocated Toolbar on Android.
class AppBar extends NativeControl {
  const AppBar({
    super.key,
    this.title,
    this.subtitle,
    this.centerTitle,
    this.search,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.leadingWidth,
    this.actions,
    this.toolbarHeight,
    this.titleSpacing,
    this.actionsPadding,
    this.elevation,
    this.scrolledUnderElevation,
    this.statusBarIconBrightness,
    this.backgroundColor,
    this.foregroundColor,
    this.shadowColor,
    this.titleTextStyle,
    this.subtitleTextStyle,
    this.iconTheme,
    this.actionsIconTheme,
    this.toolbarTextStyle,
    this.ios,
    this.android,
    this.titleSize = AppBarTitleSize.standard,
  });

  /// Optional title content in the admitted native title/composition subset.
  /// Native fitting owns available space and may truncate around other bar items.
  final Widget? title;

  /// Secondary plain Text. Supported iOS versions earlier than 26 display neither
  /// its content nor styling. Query the measurement context's supportsAppBarSubtitle
  /// when supplying alternative content; no prompt or custom titleView is installed.
  final Widget? subtitle;

  /// Compact native title placement; null preserves the native default.
  /// The nearest [AppBarTheme] can supply a default. Native fitting applies.
  ///
  /// On Android, [AndroidAppBarStyle.titleAlignment] takes precedence. Otherwise
  /// true requests native center and false requests logical start. Returning to
  /// null clears the shared request, revealing any Android override or restoring
  /// the native default without replacing the bar or its hosted content.
  /// Expanded titles remain controlled by
  /// [AndroidAppBarStyle.expandedTitleAlignment]. Compact native subtitles follow
  /// compact alignment. Composed compact titles use native root placement;
  /// descendant layout and text alignment are unchanged.
  ///
  /// Android centers within the retained Toolbar, which excludes a configured
  /// leading sibling. Native fitting may narrow, truncate or shift composed
  /// content to fit leading/actions. Integrated search can leave no visible
  /// compact title space. No compensating offsets are applied.
  ///
  /// On iOS 16+, false selects UIKit's browser-style leading title region.
  /// True and null restore the native navigator representation. UIKit owns final
  /// fitting and transitions; true does not force geometric centering or center
  /// large titles. Title content remains in title/titleView, separate from Back.
  /// Descendant text alignment is unchanged. False requires host AppBar content
  /// capability 3; older hosts retain their existing true/null behavior.
  final bool? centerTitle;

  /// Optional native search editor/results declaration. Null removes its owner;
  /// the application retains and disposes the external search controller.
  final AppBarSearch? search;

  /// One admitted Button/TextButton/IconButton, optionally through component wrappers.
  /// Its callback owns the action; custom leading does not implicitly pop a route.
  /// UIKit custom/hidden back can disable native back swipes; no synthetic gesture
  /// fallback is installed.
  final Widget? leading;

  /// Supplies native back/up when no explicit leading exists and the nearest stack
  /// has a predecessor. Defaults true; roots do not infer an outer stack's back.
  /// False hides implied back. Drawer/close-button inference is not admitted.
  final bool automaticallyImplyLeading;

  /// Must remain null: explicit leading width is not admitted and throws.
  /// Native bars own leading geometry, insets and RTL placement.
  final double? leadingWidth;

  /// Ordered admitted trailing native actions; null is an empty action list.
  /// Keep semantic keys stable to retain compatible action identity.
  final List<Widget>? actions;

  /// Optional finite nonnegative standard-toolbar height request. Must be omitted
  /// for medium/large titleSize; native iOS chrome retains its geometry ownership.
  final double? toolbarHeight;

  /// Logical horizontal margins of the native title on a standard Android
  /// toolbar. Null follows the nearest AppBarTheme or the native style.
  /// Native fitting, content insets and centering still apply.
  ///
  /// UIKit, expanded bars and older hosts keep native title placement.
  final double? titleSpacing;

  /// Space around the native trailing menu on a standard Android toolbar.
  /// Directional insets follow the bar's direction. The native menu owns item
  /// fitting and overflow. Null follows the AppBarTheme or native defaults.
  /// UIKit, expanded bars and older hosts keep native action placement.
  final EdgeInsetsGeometry? actionsPadding;

  /// Finite nonnegative elevation in dp for a static Android toolbar. Zero is an
  /// explicit level. Null uses the AppBarTheme or native default.
  ///
  /// UIKit, expanded bars and bars with a custom leading or Search host keep
  /// their own elevation. Older Android hosts keep their native appearance.
  final double? elevation;

  /// Finite nonnegative dp for the lifted state of an Android medium or large
  /// AppBar with a primary vertical scroll view. Null follows the component
  /// theme or native lift style. The native AppBar owns the resting state.
  /// Standard toolbars, Search, UIKit and older hosts keep native elevation.
  final double? scrolledUnderElevation;

  /// Light or dark status bar icons while this ordinary full-window page is
  /// visible. Null follows the component theme or the current native default.
  /// Applies with a participating Android API 30+ root. UIKit, Search, nested
  /// navigation, paired tabs and modals retain native appearance.
  final Brightness? statusBarIconBrightness;

  /// Explicit paint for the supported native background surfaces.
  /// An omitted value follows [AppBarTheme] or the platform appearance.
  final Color? backgroundColor;

  /// Default paint for native labels and ordinary native bar items.
  /// Explicit child and item styles take precedence.
  final Color? foregroundColor;

  /// Paint for the native separator or outline shadow where available.
  /// The platform owns whether the current bar draws a shadow.
  final Color? shadowColor;

  /// Color, family, size, weight and italic for a plain native title.
  /// An explicit child Text field takes precedence.
  final TextStyle? titleTextStyle;

  /// Like [titleTextStyle], for a plain native subtitle. On iOS it requires
  /// the same operating-system support as [subtitle].
  final TextStyle? subtitleTextStyle;

  /// Default size and color for a projected native icon in the leading
  /// or action slots. Explicit item styles keep precedence.
  final IconThemeData? iconTheme;

  /// Native trailing-icon defaults, independent of the leading icon theme.
  /// If omitted, the resolved component action theme or overall icon theme
  /// is used. Native overflow and implied Back retain platform styling.
  final IconThemeData? actionsIconTheme;

  /// Native font and color defaults for plain hosted button labels.
  /// Title, subtitle, composed content and Search retain their own styling.
  final TextStyle? toolbarTextStyle;

  /// UIKit-specific grouping/leading/title policy; valid foreign-platform tuning
  /// has no effect on Android, but invalid combinations still fail validation.
  final IOSAppBarStyle? ios;

  /// Android-native sizing/alignment policy; valid foreign-platform tuning has
  /// no effect on iOS, but contradictory title-size declarations still fail.
  final AndroidAppBarStyle? android;

  /// Native title mode, initially standard. Medium and large share UIKit's large
  /// title. Android collapses only in the admitted direct Scaffold composition;
  /// static/wrapped bars use content fitting. Explicit toolbarHeight is forbidden
  /// with an expanded mode.
  final AppBarTitleSize titleSize;

  @override
  Widget get child => _AppBarContents(
    title: title,
    subtitle: subtitle,
    search: search,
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

  double? _explicitHeight() {
    _validateTitleSize();
    final height = toolbarHeight;
    if (height != null && (!height.isFinite || height < 0)) {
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
      _StaticAppBarLayoutNode(height: _explicitHeight());

  @override
  NativeControlElement createElement() => _AppBarElement(this);
}

/// Dart sizes the surface from the safe row's intrinsic height and slot insets.
/// Native placement stays inside the leaf.
class _StaticAppBarLayoutNode extends SizedBoxLayoutNode {
  _StaticAppBarLayoutNode({super.height}) : super(width: double.infinity);

  MeasurementResult Function(double)? measure;
  EdgeInsets surfaceInsets = EdgeInsets.zero;

  @override
  BoxConstraints get additionalConstraints {
    final fit = measure;
    if (height case final rowHeight?) {
      return BoxConstraints.tightFor(
        width: width,
        height: rowHeight + surfaceInsets.top,
      );
    }
    if (fit == null) {
      throw StateError('AppBar native intrinsic measurement is unresolved.');
    }
    final bounds = constraints!;
    final safeWidth = bounds.maxWidth - surfaceInsets.horizontal;
    if (!safeWidth.isFinite || safeWidth <= 0) {
      throw StateError('AppBar requires a finite positive width.');
    }
    final surfaceHeight = fit(safeWidth).size.height + surfaceInsets.top;
    if (surfaceHeight > bounds.maxHeight) {
      throw StateError(
        'Static AppBar needs $surfaceHeight points including its insets; '
        'parent permits ${bounds.maxHeight}.',
      );
    }
    return BoxConstraints.tightFor(
      width: bounds.maxWidth,
      height: surfaceHeight,
    );
  }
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
  void performRebuild() {
    if (WrappedAppBarSlot.owns(this)) {
      synchronizeNativeGeometryOwnership();
    }
    super.performRebuild();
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

  @override
  void update(NativeControl newWidget) {
    _validateSearchEntry(newWidget as AppBar);
    super.update(newWidget);
  }

  void _validateSearchEntry(AppBar bar) {
    if (bar.search case final search?) {
      search._validateContent();
      if (search.entry != AppBarSearchEntry.adaptive &&
          root.measurementContext?.appBarSearchEntryVersion != 1) {
        throw UnsupportedError(
          'AppBarSearch.entry requires entry capability 1. Update the native host.',
        );
      }
    }
  }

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
      if (ancestor is AppBarEnvelopeElement) {
        return ancestor.isNativeContainer &&
            (!ancestor.resolvesWrappedAppBar || WrappedAppBarSlot.owns(this));
      }
    }
    return false;
  }

  @override
  bool get hasNativeOwnedGeometry => _iosManaged || _androidCollapsing;

  @override
  bool get reconcileChildBeforeProperties => true;

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is _AppBarSlot) return candidate.createElement();
    if (candidate is _AppBarSearchControl) {
      return candidate.createElement();
    }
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

  bool get _supportsPaint {
    final context = root.measurementContext;
    return context?.appBarPaintVersion == 1 ||
        (context?.platform == 2 &&
            (context?.appBarPaintVersion == 2 ||
                context?.appBarPaintVersion == 3));
  }

  @override
  void scopedChildReconciled() => markNeedsBuild();

  @override
  void completeChildConfiguration() {
    final bar = widget as AppBar;
    // A resolved slot may be dropping its existing envelope during this
    // rebuild. Scaffold settles the new terminal before publishing it.
    if (_androidCollapsing &&
        isInsideIndexedStack(this) &&
        !WrappedAppBarSlot.owns(this) &&
        bar.titleSize != AppBarTitleSize.large) {
      throw UnsupportedError(
        'An Android collapsing AppBar in an IndexedStack branch requires '
        'a large title.',
      );
    }
    _validateSearchEntry(bar);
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
    _AppBarTitleTextElement? label(Element? element, String slot) {
      element = _appBarTerminal(element);
      if (slot == 'title' && element is _HostedContentElement) return null;
      if (element != null && element is! _AppBarTitleTextElement) {
        throw UnsupportedError('AppBar $slot must resolve to plain Text.');
      }
      final projected = element as _AppBarTitleTextElement?;
      projected?.resolveAndPublish();
      return projected;
    }

    final customTitle = _appBarTerminal(contents?.title);
    final titleHost = customTitle is _HostedContentElement ? customTitle : null;
    if (titleHost != null &&
        (bar.subtitle != null ||
            bar.titleSize != AppBarTitleSize.standard ||
            bar.ios?.largeTitleDisplayMode != null ||
            bar.android?.collapsingSize != null ||
            bar.android?.expandedTitleAlignment != null)) {
      throw UnsupportedError(
        'Composed AppBar titles require standard/compact presentation and no external subtitle or expanded-title intent. Put status Text inside the title composition.',
      );
    }
    final projected = label(contents?.title, 'title');
    final subtitle = label(contents?.subtitle, 'subtitle');
    final theme = AppBarTheme.of(this);
    final androidTheme = theme.android;
    AndroidAppBarTitleAlignment? alignment(bool? center) => switch (center) {
      true => AndroidAppBarTitleAlignment.center,
      false => AndroidAppBarTitleAlignment.start,
      null => null,
    };

    final contentVersion = root.measurementContext?.appBarContentVersion;
    final supportsAlignment = const [1, 2, 3, 4, 5].contains(contentVersion);
    final supportsIOSPlacement = const [3, 4, 5].contains(contentVersion);
    final explicitCompact = _iosManaged
        ? alignment(bar.centerTitle)
        : bar.android?.titleAlignment ?? alignment(bar.centerTitle);
    final compactAlignment =
        explicitCompact ??
        (_iosManaged
            ? (supportsIOSPlacement ? alignment(theme.centerTitle) : null)
            : (supportsAlignment
                  ? androidTheme?.titleAlignment ?? alignment(theme.centerTitle)
                  : null));
    final expandedAlignment =
        bar.android?.expandedTitleAlignment ??
        (supportsAlignment && bar.titleSize != AppBarTitleSize.standard
            ? androidTheme?.expandedTitleAlignment
            : null);

    final paddingContext = root.measurementContext;
    final paddingDensity = paddingContext?.density ?? 1;
    final direction = Directionality.maybeOf(this) ?? TextDirection.ltr;
    final supportsPadding =
        paddingContext?.platform == 2 &&
        const [6, 7].contains(paddingContext?.staticAppBarMeasurementVersion);
    final supportsCompactSpacing =
        paddingContext?.platform == 2 &&
        paddingContext?.staticAppBarMeasurementVersion == 7 &&
        bar.titleSize == AppBarTitleSize.standard;
    final startPadding =
        bar.android?.startPadding ?? androidTheme?.startPadding;
    final endPadding = bar.android?.endPadding ?? androidTheme?.endPadding;
    final titleSpacing = bar.titleSpacing ?? theme.titleSpacing;
    final actionInsets = (bar.actionsPadding ?? theme.actionsPadding)?.resolve(
      direction,
    );
    final actionStart = direction == TextDirection.rtl
        ? actionInsets?.right
        : actionInsets?.left;
    final actionEnd = direction == TextDirection.rtl
        ? actionInsets?.left
        : actionInsets?.right;
    for (final (name, value) in [
      ('AndroidAppBarStyle.startPadding', startPadding),
      ('AndroidAppBarStyle.endPadding', endPadding),
      ('AppBar.titleSpacing', titleSpacing),
      ('AppBar.actionsPadding.start', actionStart),
      ('AppBar.actionsPadding.top', actionInsets?.top),
      ('AppBar.actionsPadding.end', actionEnd),
      ('AppBar.actionsPadding.bottom', actionInsets?.bottom),
    ]) {
      if (value != null &&
          (!value.isFinite ||
              value < 0 ||
              value * paddingDensity > 0x1fffffff)) {
        throw ArgumentError.value(
          value,
          name,
          'must be finite, nonnegative and fit in native pixels',
        );
      }
    }
    if ((subtitle != null ||
            (!_iosManaged &&
                (explicitCompact != null ||
                    bar.android?.expandedTitleAlignment != null))) &&
        !const [1, 2, 3, 4, 5].contains(contentVersion)) {
      throw UnsupportedError(
        'AppBar subtitle/alignment requires host content projection capability 1. Update the native host.',
      );
    }

    if (_iosManaged &&
        bar.centerTitle == false &&
        !const [3, 4, 5].contains(contentVersion)) {
      throw UnsupportedError(
        'iOS AppBar.centerTitle: false requires title-placement capability 3. Update the native host.',
      );
    }

    if (_iosManaged &&
        (bar.ios?.leadingSupplementsBackButton != null ||
            bar.ios?.backButtonTitle != null) &&
        !const [2, 3, 4, 5].contains(contentVersion)) {
      throw UnsupportedError(
        'Supplementary leading/back title requires AppBar content capability 2.',
      );
    }

    if (_iosManaged &&
        bar.ios?.backIndicatorText != null &&
        !const [4, 5].contains(contentVersion)) {
      throw UnsupportedError(
        'Decorative Back text requires AppBar content capability 4. Update the native host.',
      );
    }

    for (final action in contents?.actions ?? const <Element>[]) {
      final current = _appBarTerminal(action);
      if (current is! _HostedContentElement &&
          (current is! _ConfiguredButtonElement || !current.hosted)) {
        throw UnsupportedError(
          'AppBar actions must resolve to a supported button.',
        );
      }
    }
    final leading = _appBarTerminal(contents?.leading);
    if (leading != null &&
        leading is! _HostedContentElement &&
        (leading is! _ConfiguredButtonElement || !leading.hosted)) {
      throw UnsupportedError(
        'AppBar leading must resolve to one supported button.',
      );
    }
    final leadingId = switch (leading) {
      _ConfiguredButtonElement() => leading.nativeId,
      _HostedContentElement() => leading.itemId,
      _ => null,
    };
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
          final action = _appBarTerminal(actions[index++]);
          final appearance = action is _ConfiguredButtonElement
              ? action._hostedBarStyle
              : null;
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
    if (bar.search != null &&
        (root.measurementContext?.appBarSearchVersion != 1 ||
            root.measurementContext?.appBarSearchResultsLifecycleVersion != 1 ||
            root.measurementContext?.searchResultsReleasePublication != 1)) {
      throw UnsupportedError(
        'AppBar.search requires native search, results-lifecycle and release-publication capabilities 1. Update the native host.',
      );
    }
    if (bar.search?.placement == AppBarSearchPlacement.appBar) {
      if (root.measurementContext?.appBarSearchPlacementVersion != 1) {
        throw UnsupportedError(
          'AppBar-integrated search requires placement capability 1. Update the native host.',
        );
      }
      if (!_iosManaged &&
          bar.search?.entry != AppBarSearchEntry.icon &&
          bar.search?.entry != AppBarSearchEntry.none &&
          bar.titleSize != AppBarTitleSize.standard &&
          (subtitle?.resolved?['text'] as NativeStringValue?)
                  ?.value
                  .isNotEmpty ==
              true &&
          ((projected?.resolved?['text'] as NativeStringValue?)?.value ?? '')
              .isEmpty) {
        throw UnsupportedError(
          'Android integrated medium/large search with subtitle requires a title. Use automatic placement.',
        );
      }
    }
    final paint = [
      bar.backgroundColor ?? theme.backgroundColor,
      bar.foregroundColor ?? theme.foregroundColor,
      bar.shadowColor ?? theme.shadowColor,
    ];
    for (final channel in paint.nonNulls) {
      _validateAppBarColor(channel);
    }
    final elevation = bar.elevation ?? theme.elevation;
    final scrolledElevation =
        bar.scrolledUnderElevation ?? theme.scrolledUnderElevation;
    final statusBrightness =
        bar.statusBarIconBrightness ?? theme.statusBarIconBrightness;
    for (final (name, value) in [
      ('AppBar.elevation', elevation),
      ('AppBar.scrolledUnderElevation', scrolledElevation),
    ]) {
      if (value != null &&
          (!value.isFinite ||
              value < 0 ||
              value * paddingDensity > 3.4028234663852886e38)) {
        throw ArgumentError.value(
          value,
          name,
          'must fit in finite nonnegative native pixels',
        );
      }
    }
    final usesStaticToolbar =
        paddingContext?.platform == 2 &&
        bar.titleSize == AppBarTitleSize.standard &&
        bar.leading == null &&
        bar.search == null;
    final pageBack = NavigationActivity.canImplyPageBack(this);
    final previousTitleSize = _configuration?['appBarTitleSize'];
    final paintVersion = paddingContext?.appBarPaintVersion;
    final surfaceInsets = ScaffoldAppBarInsets.ofDirectChild(this);
    _configuration = Map.unmodifiable({
      ...nativeThemeProperties(this, root.measurementContext),
      if (surfaceInsets != null)
        'appBarScaffoldInsets': NativeValue.string(
          jsonEncode([
            surfaceInsets.top,
            surfaceInsets.left,
            surfaceInsets.right,
          ]),
        ),
      if ((paintVersion == 2 || paintVersion == 3) &&
          usesStaticToolbar &&
          elevation != null)
        'appBarElevation': NativeValue.double(elevation),
      if (paintVersion == 3 &&
          _androidCollapsing &&
          bar.search == null &&
          scrolledElevation != null)
        'appBarScrolledUnderElevation': NativeValue.double(scrolledElevation),
      if (paddingContext?.appBarStatusIconVersion == 1 &&
          bar.search == null &&
          statusBrightness != null)
        'appBarStatusBarDarkIcons': NativeValue.bool(
          statusBrightness == Brightness.dark,
        ),
      if (_supportsPaint && paint.any((color) => color != null))
        'appBarPaint': NativeValue.string(
          jsonEncode([
            1,
            for (var index = 0; index < paint.length; index++)
              paint[index] == null
                  ? null
                  : projectColorForHost(
                      paint[index]!,
                      this,
                      asIOSViewTint: index == 1,
                    ).toColorRecord(),
          ]),
        ),
      if (contents?.search case final _AppBarSearchElement element)
        'searchNode': NativeValue.int(element.nativeId.value),
      if (bar.titleSize != AppBarTitleSize.standard)
        'appBarTitleSize': NativeValue.int(bar.titleSize.index),
      if (supportsPadding && startPadding != null)
        'appBarStartPadding': NativeValue.double(startPadding),
      if (supportsPadding && endPadding != null)
        'appBarEndPadding': NativeValue.double(endPadding),
      if (supportsCompactSpacing && titleSpacing != null)
        'appBarTitleSpacing': NativeValue.double(titleSpacing),
      if (supportsCompactSpacing && actionInsets != null) ...{
        'appBarActionsPaddingStart': NativeValue.double(actionStart!),
        'appBarActionsPaddingTop': NativeValue.double(actionInsets.top),
        'appBarActionsPaddingEnd': NativeValue.double(actionEnd!),
        'appBarActionsPaddingBottom': NativeValue.double(actionInsets.bottom),
      },
      if (titleHost != null)
        'appBarTitleRoot': NativeValue.int(titleHost.rootId.value),
      if (leadingId != null)
        'appBarLeadingId': NativeValue.int(leadingId.value),
      if (_iosManaged)
        'appBarAutomaticallyImplyLeading': NativeValue.bool(
          bar.automaticallyImplyLeading,
        ),
      if (!_iosManaged)
        'appBarImpliedUp': NativeValue.bool(
          leadingId == null && bar.automaticallyImplyLeading && pageBack,
        ),
      if (_iosManaged && groups != null)
        'appBarIOSActionGroups': NativeValue.string(
          groups.map((group) => group.keys.length).join(','),
        ),
      if (_iosManaged && bar.ios?.leadingSupplementsBackButton != null)
        'iosLeadingSupplementsBackButton': NativeValue.bool(
          bar.ios!.leadingSupplementsBackButton!,
        ),
      if (_iosManaged && bar.ios?.backButtonTitle != null)
        'iosBackButtonTitle': NativeValue.string(bar.ios!.backButtonTitle!),
      if (_iosManaged && bar.ios?.backIndicatorText != null)
        'iosBackIndicatorText': NativeValue.string(bar.ios!.backIndicatorText!),
      if (compactAlignment != null &&
          (!_iosManaged || const [3, 4, 5].contains(contentVersion)))
        'appBarTitleAlignment': NativeValue.int(compactAlignment.index + 1),
      if (!_iosManaged && expandedAlignment != null)
        'appBarExpandedTitleAlignment': NativeValue.int(
          expandedAlignment.index + 1,
        ),
      // Leading, title and actions lay out in the ambient direction, with or
      // without a title. An explicit title or subtitle direction applies only
      // to that text, as Text.textDirection does.
      'appBarDirection': NativeValue.int(
        direction == TextDirection.rtl ? 0 : 1,
      ),
      if (subtitle != null)
        for (final entry in subtitle.resolved!.entries)
          'appBarSubtitle.${entry.key}': entry.value,
      if (projected != null)
        for (final entry in projected.resolved!.entries)
          'appBarTitle.${entry.key}': entry.value,
    });
    if (!hasNativeOwnedGeometry) {
      final node = layoutNode as _StaticAppBarLayoutNode;
      final themedHeight =
          paddingContext?.platform == 2 &&
              bar.titleSize == AppBarTitleSize.standard
          ? theme.toolbarHeight
          : null;
      if (themedHeight != null &&
          (!themedHeight.isFinite || themedHeight < 0)) {
        throw ArgumentError.value(
          themedHeight,
          'AppBarThemeData.toolbarHeight',
        );
      }
      final height = bar._explicitHeight() ?? themedHeight;
      node.height = height;
      node.measure = _measureStatic;
      node.surfaceInsets = surfaceInsets ?? EdgeInsets.zero;
      node.markNeedsLayout();
      // A label's native typography can change the measured height even when
      // there is no explicit toolbarHeight. Publish the resulting frame.
      markNativeGeometryChanged();
    }
    if (previousTitleSize != _configuration?['appBarTitleSize']) {
      invalidateNativelyPrimaryScrolls(this);
    }
  }

  MeasurementResult _measureStatic(double width) => _measureIntrinsic(width);

  MeasurementResult _measureIntrinsic(double width, {int? presentation}) {
    final context = root.measurementContext;
    final service = root.measurementService;
    if (context == null || service == null) {
      throw StateError('Static AppBar requires native intrinsic measurement.');
    }
    final bar = widget as AppBar;
    final contents = child as _AppBarContentsElement;
    _ConfiguredButtonElement? button(Element? element) {
      element = _appBarTerminal(element);
      return element is _ConfiguredButtonElement ? element : null;
    }

    final leading = button(contents.leading);
    final passiveLeading = _appBarTerminal(contents.leading);
    final titleContent = _appBarTerminal(contents.title);
    final terminals = contents.actions.map(_appBarTerminal).toList();
    final actions = terminals
        .map((e) => e is _ConfiguredButtonElement ? e : null)
        .toList();
    ConfiguredButtonMeasurementRequest metrics(
      _ConfiguredButtonElement element,
    ) {
      element.ensureNativeConfigurationReady();
      return element._configuration!.measurementWithin(const BoxConstraints());
    }

    int representation(_ConfiguredButtonElement element) =>
        !element._hostedControl
        ? 0
        : element.widget is Button
        ? 2
        : 1;
    final properties = _configuration!;
    final request = StaticAppBarMeasurementRequest(
      context: context,
      width: width,
      startPadding:
          (properties['appBarStartPadding'] as NativeDoubleValue?)?.value,
      endPadding: (properties['appBarEndPadding'] as NativeDoubleValue?)?.value,
      titleSpacing:
          (properties['appBarTitleSpacing'] as NativeDoubleValue?)?.value,
      actionsPadding: switch (properties['appBarActionsPaddingStart']) {
        NativeDoubleValue(:final value) => (
          start: value,
          top: (properties['appBarActionsPaddingTop'] as NativeDoubleValue)
              .value,
          end: (properties['appBarActionsPaddingEnd'] as NativeDoubleValue)
              .value,
          bottom:
              (properties['appBarActionsPaddingBottom'] as NativeDoubleValue)
                  .value,
        ),
        _ => null,
      },
      presentation: presentation ?? bar.titleSize.index,
      title:
          (properties['appBarTitle.text'] as NativeStringValue?)?.value ?? '',
      direction: (properties['appBarDirection'] as NativeIntValue).value,
      brightness:
          (getInheritedWidgetOfExactType<Theme>() == null
                  ? MediaQuery.maybePlatformBrightnessOf(this) ??
                        Brightness.light
                  : Theme.brightnessOf(this)) ==
              Brightness.dark
          ? 0
          : 1,
      textScale: MediaQuery.maybeTextScaleFactorOf(this) ?? 1,
      fontFamily:
          (properties['appBarTitle.fontFamily'] as NativeStringValue?)?.value ??
          '',
      fontSize:
          (properties['appBarTitle.fontSize'] as NativeDoubleValue?)?.value ??
          0,
      fontWeight:
          (properties['appBarTitle.fontWeight'] as NativeIntValue?)?.value ?? 0,
      fontStyle:
          (properties['appBarTitle.fontStyle'] as NativeIntValue?)?.value ??
          255,
      compactAlignment:
          (properties['appBarTitleAlignment'] as NativeIntValue?)?.value ?? 0,
      expandedAlignment:
          (properties['appBarExpandedTitleAlignment'] as NativeIntValue?)
              ?.value ??
          0,
      searchPresent: bar.search != null,
      searchPlacement: bar.search?.placement.index ?? 0,
      searchEntry: bar.search?.entry.index ?? 0,
      searchHint: bar.search?.hintText ?? '',
      searchColor: bar.search?.queryTextStyle?.color?.isLegacyColor == true
          ? bar.search!.queryTextStyle!.color!.toARGB32()
          : null,
      searchFamily: bar.search?.queryTextStyle?.fontFamily,
      searchSize: bar.search?.queryTextStyle?.fontSize,
      searchWeight: bar.search?.queryTextStyle?.fontWeight?.value,
      searchStyle: bar.search?.queryTextStyle?.fontStyle?.index,
      subtitlePresent: properties.containsKey('appBarSubtitle.text'),
      subtitle:
          (properties['appBarSubtitle.text'] as NativeStringValue?)?.value ??
          '',
      subtitleDirection: switch ((properties['appBarSubtitle.textDirection']
              as NativeIntValue?)
          ?.value) {
        0 => 2,
        1 => 1,
        _ => 0,
      },
      subtitleFontFamily:
          (properties['appBarSubtitle.fontFamily'] as NativeStringValue?)
              ?.value ??
          '',
      subtitleFontSize:
          (properties['appBarSubtitle.fontSize'] as NativeDoubleValue?)
              ?.value ??
          0,
      subtitleFontWeight:
          (properties['appBarSubtitle.fontWeight'] as NativeIntValue?)?.value ??
          0,
      subtitleFontStyle:
          (properties['appBarSubtitle.fontStyle'] as NativeIntValue?)?.value ??
          255,
      automaticLeading:
          (properties['appBarImpliedUp'] as NativeBoolValue?)?.value ?? false,
      leading: leading == null ? null : metrics(leading),
      leadingPresentation: leading == null ? 1 : representation(leading),
      subtrees: [
        if (passiveLeading is _HostedContentElement)
          passiveLeading.descriptor(0),
        if (leading?._composedContent case final content?)
          content.descriptor(0),
        if (titleContent is _HostedContentElement) titleContent.descriptor(0),
        for (var i = 0; i < actions.length; i++) ...[
          if (actions[i]?._composedContent case final content?)
            content.descriptor(i),
          if (terminals[i] case final _HostedContentElement content)
            content.descriptor(i),
        ],
      ],
      actions: actions.map((e) => e == null ? null : metrics(e)).toList(),
      actionPresentations: actions
          .map((e) => e == null ? 3 : representation(e))
          .toList(),
    );
    request.validate();
    final result = service.measureAppBar(request);
    request.validateResult(result);
    return result;
  }

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    if (!hasNativeOwnedGeometry) layoutNode.markNeedsLayout();
    markNeedsBuild();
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
      // The detached results cannot change the AppBar's projected children.
      if (element is _AppBarSearchElement) return false;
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
    required this.subtitle,
    required this.search,
    required this.leading,
    required this.actions,
  });

  final Widget? title;
  final Widget? subtitle;
  final AppBarSearch? search;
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
  Element? subtitle;
  Element? search;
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
    contents.search?._validateContent();
    title = updateChild(
      title,
      contents.title == null
          ? null
          : _AppBarSlot(content: contents.title!, role: 1, bar: bar),
      'title',
    );
    subtitle = updateChild(subtitle, contents.subtitle, 'subtitle');
    final previousSearch = search as _AppBarSearchElement?;
    final nextSearch = contents.search;
    final endsComposition =
        previousSearch != null &&
        nextSearch != null &&
        previousSearch.search.entry != nextSearch.entry &&
        identical(previousSearch.search.controller, nextSearch.controller);
    search = updateChild(
      previousSearch,
      nextSearch == null
          ? null
          : _AppBarSearchControl(nextSearch, key: ValueKey(nextSearch.entry)),
      'search',
    );
    if (endsComposition) nextSearch.controller.clearComposing();

    final previousLeading = leading;
    leading = updateChild(
      leading,
      contents.leading == null
          ? null
          : _AppBarSlot(content: contents.leading!, role: 0, bar: bar),
      'leading',
    );
    if (!identical(previousLeading, leading)) {
      bar.root.markNativeStructureChanged();
    }
    final previous = actions;
    actions = updateChildren(actions, [
      for (final content in contents.actions)
        _AppBarSlot(key: content.key, content: content, role: 2, bar: bar),
    ]);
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
    if (subtitle != null) visitor(subtitle!);
    if (search != null) visitor(search!);
    if (leading != null) visitor(leading!);
    for (final action in actions) {
      visitor(action);
    }
  }
}

void _validateAppBarColor(Color color) {
  color.toColorRecord();
}

class _AppBarTitleTextElement extends Element {
  _AppBarTitleTextElement(Text super.widget, this.bar);

  final _AppBarElement bar;
  Map<String, NativeValue>? resolved;

  bool get isSubtitle {
    Element element = this;
    while (element.parent != null &&
        element.parent is! _AppBarContentsElement) {
      element = element.parent!;
    }
    return element.slot == 'subtitle';
  }

  void resolveAndPublish() {
    final title = widget as Text;
    final properties = title.computeProperties(this);
    // Native navigation titles keep their single-line title owner. Passive
    // paragraph configuration belongs only to ordinary/composed Text leaves.
    properties.remove('interactiveSelectionEnabled');
    properties.remove('textSoftWrap');
    properties.remove('textOverflow');

    final style = title.style;
    final declaration = bar.widget as AppBar;
    final theme = AppBarTheme.of(bar);
    final componentStyle = isSubtitle
        ? theme.subtitleTextStyle
        : theme.titleTextStyle;
    final barStyle = isSubtitle
        ? declaration.subtitleTextStyle
        : declaration.titleTextStyle;
    if (bar._supportsPaint) {
      final color =
          style?.color ??
          barStyle?.color ??
          declaration.foregroundColor ??
          componentStyle?.color ??
          theme.foregroundColor;
      if (color != null) {
        _validateAppBarColor(color);
        properties['textColor'] = NativeValue.fromColor(color);
      }
    }
    if (isSubtitle || bar.root.measurementContext?.platform == 2) {
      // An explicit field overrides only that native title metric. Ordinary
      // Text defaults must not fill in the remaining Expressive typography.
      if (style?.fontSize == null) properties.remove('fontSize');
      if (style?.fontWeight == null) properties.remove('fontWeight');
      if (style?.fontStyle == null) properties.remove('fontStyle');
      if (style?.fontFamily == null) properties.remove('fontFamily');
    } else if (style?.fontSize == null &&
        style?.fontWeight == null &&
        style?.fontStyle == null &&
        style?.fontFamily == null) {
      // Native toolbar/navigation typography is the default. Ordinary Text
      // defaults are not an explicit title-font request.
      properties.remove('fontSize');
      properties.remove('fontWeight');
      properties.remove('fontStyle');
      properties.remove('fontFamily');
    }
    if (bar._supportsPaint && (barStyle != null || componentStyle != null)) {
      final effective = (componentStyle ?? const TextStyle())
          .merge(barStyle)
          .merge(style);
      properties
        ..remove('fontSize')
        ..remove('fontWeight')
        ..remove('fontStyle')
        ..remove('fontFamily');
      if (effective.fontSize case final size?) {
        if (!size.isFinite || size <= 0 || size > 4096) {
          throw ArgumentError.value(size, 'AppBar label fontSize');
        }
        properties['fontSize'] = NativeValue.double(size);
      }
      if (effective.fontWeight case final weight?) {
        properties['fontWeight'] = NativeValue.int(weight.value);
      }
      if (effective.fontStyle case final variant?) {
        properties['fontStyle'] = NativeValue.int(variant.index);
      }
      if (effective.fontFamily case final family?) {
        properties['fontFamily'] = NativeValue.string(family);
      }
    }
    if (title.textDirection == null) properties.remove('textDirection');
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

/// Package-internal Scaffold bridge to the existing AppBar measurement owner.
/// The native pinned row supplies intrinsic information; Scaffold owns the slot.
double measureCollapsedAppBarHeight(Element subtree, double width) {
  final height = _findCollapsedAppBarHeight(subtree, width);
  if (height == null) {
    throw StateError('Collapsing Scaffold has no AppBar measurement owner.');
  }
  return height;
}

double? _findCollapsedAppBarHeight(Element subtree, double width) {
  if (subtree is _AppBarElement) {
    return subtree._measureIntrinsic(width, presentation: 3).size.height;
  }
  double? height;
  subtree.visitChildren((child) {
    height ??= _findCollapsedAppBarHeight(child, width);
  });
  return height;
}

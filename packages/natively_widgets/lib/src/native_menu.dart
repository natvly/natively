part of 'text_button.dart';

/// Builds the native trigger associated with this menu.
typedef MenuAnchorChildBuilder =
    Widget Function(
      BuildContext context,
      MenuController controller,
      Widget? child,
    );

/// Associates native menu declarations with one eligible body or AppBar button.
///
/// Use [MenuAnchor.toolbar] for an automatically opened toolbar menu. With the
/// ordinary constructor a null button callback keeps the trigger disabled, and
/// on controller-driven triggers the button callback requests opening.
/// Android uses Compose Expressive; automatic AppCompat overflow can look
/// different. UIKit 17.4+ uses the retained UIButton; automatic More keeps its
/// separately approved edit-menu wrapper. Matched iOS16–17.3 hosts use a native action sheet for flat, unstyled,
/// text-only MenuItemButton actions; checked items, submenus and icons reject.
/// With AppBar button capability 4 or 5 on iOS 17.4+, the system AppBar [IconButton]
/// carries a `UIBarButtonItem.menu`, including when UIKit moves it into overflow.
/// A nonnull `onPressed` enables the trigger. UIKit opens the menu without
/// invoking that callback. Menu row callbacks still run.
/// Capability 3 hosts retain their controller-driven menu. The flat legacy
/// action sheet uses the system item as its source. Use [TextButton.icon] or
/// a supported body trigger when the application needs to authorize, control or
/// observe opening.
/// Check [isSupported] before declaring an anchor
/// and provide an application alternative; unsupported declarations reject
/// before publication. See docs/NATIVE_MENUS.md and ADR-0047.
/// Native components own placement, motion, focus, dismissal and accessibility.
/// An open menu may retain its snapshot; callbacks and membership stay current.
/// A body IconButton with passive composed content requires finite max-width and
/// max-height from its parent (for example ConstrainedBox). Its outer frame stays
/// Dart-owned; native fitting supplies intrinsic control information only.
/// Recursive SubmenuButton declarations use native hierarchy. Root callbacks
/// report root presentation, not navigation between children.
class MenuAnchor extends StatefulWidget {
  const MenuAnchor({
    super.key,
    this.controller,
    this.onOpen,
    this.onClose,
    required this.menuChildren,
    this.builder,
    this.child,
  });

  /// An automatic native menu trigger for [AppBar.leading] or [AppBar.actions].
  ///
  /// Return a supported button from `builder` and pass the supplied
  /// `onPressed` directly to it. The callback is null when `enabled` is false.
  /// Set the icon, tooltip and styling on the returned button. An icon-only
  /// [IconButton] requires a nonempty tooltip. Disabled and empty menus cannot
  /// open. The trigger does not support an independent long-press action.
  ///
  /// iOS admits [IconButton] and a plain, title-only [TextButton]. Android also
  /// admits the label variants and buttons with both a label and an icon.
  ///
  /// Use the ordinary [MenuAnchor] with a supported trigger for application
  /// control or root lifecycle callbacks.
  const factory MenuAnchor.toolbar({
    Key? key,
    required Widget Function(BuildContext context, VoidCallback? onPressed)
    builder,
    bool enabled,
    required List<Widget> menuChildren,
  }) = _ToolbarMenuAnchor;

  /// Optional retained controller; null lets this anchor supply an internal one.
  /// An external controller attaches to this owner and has no dispose method.
  final MenuController? controller;

  /// Reports accepted native root presentation on triggers that can observe it.
  /// This callback is unused for a direct iOS system toolbar menu.
  final VoidCallback? onOpen;

  /// Reports completed native root dismissal on triggers that can observe it.
  /// This callback is unused for a direct iOS system toolbar menu.
  final VoidCallback? onClose;

  /// Native menu declarations: command, checkbox or submenu entries, rather than
  /// arbitrary layout rows. An open native presentation may retain its snapshot;
  /// current callback membership is checked when an action is delivered.
  final List<Widget> menuChildren;

  /// Builds the admitted native trigger using this anchor's controller and child.
  /// Null uses [child] directly. It must not replace native menu presentation
  /// with a Dart overlay or assume arbitrary trigger composition is admitted.
  final MenuAnchorChildBuilder? builder;

  /// Trigger content passed to [builder], or used directly when builder is null.
  final Widget? child;

  /// Whether the nearest native root admits a flat native menu declaration.
  ///
  /// This experimental Natively extension is not a Flutter API. It reads the
  /// host snapshot without subscribing or creating a native control. Missing
  /// roots/snapshots and unknown protocols return false. Matched iOS16–17.3
  /// capability6 admits flat, unstyled text-only actions through a native sheet.
  /// True does not admit arbitrary triggers, body hosting, hierarchy or styling;
  /// their existing composition and capability checks still apply independently.
  /// Applications choose a functional alternative when this returns false.
  static bool isSupported(BuildContext context) => _supportsNativeMenu(
    _nearestNativeControlRoot(context)?.measurementContext,
  );

  @override
  State<MenuAnchor> createState() => _MenuAnchorState();
}

class _ToolbarMenuAnchor extends MenuAnchor {
  const _ToolbarMenuAnchor({
    super.key,
    required Widget Function(BuildContext context, VoidCallback? onPressed)
    builder,
    this.enabled = true,
    required super.menuChildren,
  }) : _toolbarBuilder = builder;

  final Widget Function(BuildContext context, VoidCallback? onPressed)
  _toolbarBuilder;
  final bool enabled;
}

/// Requests native presentation; [isOpen] reports observed native activity.
///
/// Opening is asynchronous. The state remains open through native dismissal
/// until completion. Detached open throws a [StateError]. Detached close is
/// harmless.
/// On UIKit 17.4+, a fresh request after dismissal starts may immediately reopen
/// the same retained button. UIKit decides acceptance. If accepted before the
/// old completion, observation stays open without another onOpen/onClose pair.
/// A different visible button may request opening once every earlier button menu
/// is dismissing. Each controller remains open until its own matching completion;
/// exit and entry observations may overlap. Older completions cannot close a newer
/// presentation on either owner. An interactive menu still blocks another owner.
/// A direct iOS system toolbar menu owns its activation and dismissal in UIKit.
/// Its [isOpen] is always false. [open] and [close] throw [UnsupportedError]
/// while attached to that trigger. Use [TextButton.icon] or a supported body
/// trigger when programmatic control is required.
class MenuController {
  _MenuAnchorScopeElement? _attachment;
  bool _open = false;

  /// Observed native root activity; remains true through dismissal until completion.
  bool get isOpen => _open;

  /// Requests presentation on the attached trigger; detached use throws StateError.
  /// [MenuAnchor.onOpen] observes native presentation.
  void open() {
    final owner = _attachment;
    if (owner == null) throw StateError('MenuController is not attached.');
    owner._request(true);
  }

  /// Requests root dismissal. Detached use is harmless; completion is asynchronous.
  void close() => _attachment?._request(false);

  /// Intentional no-op on an attached flat menu. Throws UnsupportedError for
  /// hierarchical menus: native child-only control has no admitted mapping.
  /// Use close() to dismiss the complete native presentation.
  void closeChildren() {
    final attachment = _attachment;
    if (attachment == null) {
      throw StateError('MenuController is not attached.');
    }
    if (attachment._hierarchical) {
      throw UnsupportedError(
        'Native hierarchical menus do not support closeChildren(). Use close() for the root.',
      );
    }
  }

  /// Finds the nearest anchor controller without subscribing to open-state changes.
  /// Returns null outside a controller-driven anchor scope and for
  /// [MenuAnchor.toolbar].
  static MenuController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MenuAnchorScope>()?.controller;

  /// Observes the nearest anchor's open state and subscribes to scope updates.
  /// Returns null outside a controller-driven anchor scope and for
  /// [MenuAnchor.toolbar].
  static bool? maybeIsOpenOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_MenuAnchorScope>()
      ?.controller
      ?.isOpen;
}

/// A native command declaration, not a standalone button or arbitrary row.
/// Only a plain Text label and a supported Icon leading resource are admitted.
/// Icon.color explicitly tints the resource; omission/clearing restores defaults.
class MenuItemButton extends Widget {
  const MenuItemButton({
    super.key,
    this.onPressed,
    this.style,
    this.destructive = false,
    this.leadingIcon,
    this.closeOnActivate = true,
    this.child,
  });

  /// Runs the current command on native activation. Null disables the row.
  final VoidCallback? onPressed;

  /// Natively-specific destructive intent; requires native menu capability 5.
  ///
  /// UIKit uses UIAction's destructive attribute. Android uses the current
  /// Material error color for enabled labels/icons unless explicitly styled;
  /// Compose has no destructive action role. Disabled rows retain native colors
  /// unless an admitted state-resolved override applies. This never enables an
  /// item, changes its callback or adds confirmation. False/clearing restores
  /// ordinary appearance on reopening; an open native menu may keep a snapshot.
  final bool destructive;

  /// Experimental native row styling; requires menu capability 4 or 5.
  ///
  /// Android projects foregroundColor (label/image fallback), backgroundColor,
  /// iconColor, textStyle (fontSize/weight/style/family), padding (directional
  /// logical dp) and iconSize. UIKit projects only image tint; foregroundColor
  /// is an image fallback and does not color the title. UIKit keeps native row
  /// typography, padding, background and image sizing. TextStyle.color is a
  /// no-op on both; use foregroundColor for Android labels.
  ///
  /// overlayColor, minimumSize, fixedSize, maximumSize, alignment,
  /// iconAlignment, side, shape, visualDensity, tapTargetSize and enableFeedback
  /// are intentional contextual no-ops on both platforms. Valid shared styles
  /// do not throw merely for lacking a mapping; invalid values still fail.
  ///
  /// Properties resolve only for {} or {WidgetState.disabled}. Native controls
  /// own transient feedback. A disabled foregroundColor/iconColor override does
  /// not enable the row. Android applies it to the label/image; UIKit applies
  /// image tint while retaining its native disabled title color.
  /// Image tint precedence is leading Icon.color,
  /// iconColor, foregroundColor, Android destructive fallback, native default.
  /// Null fields/resolutions retain
  /// native defaults. Replace the style without a field, or pass null, to clear;
  /// copyWith(null) retains. An open menu may keep its native snapshot until
  /// reopened; callback membership/enabled authority remains current.
  final ButtonStyle? style;

  /// Optional [Icon] resource. The host sizes it and the label names the row.
  final Widget? leadingIcon;

  /// Must stay true. Native activation dismisses the menu.
  final bool closeOnActivate;

  /// Required at publication. Supply nonempty, plain [Text].
  final Widget? child;

  /// Whether this command has an activation callback.
  bool get enabled => onPressed != null;

  @override
  Element createElement() => _MenuRowElement(this);
}

/// Application-controlled checked command. The native checked-menu affordance
/// replaces Flutter checkbox drawing. Null value and persistent menus are not
/// admitted. Selection invokes the latest callback with !value, then native
/// dismissal proceeds. No native state is replayed into application State.
class CheckboxMenuButton extends Widget {
  const CheckboxMenuButton({
    super.key,
    required this.value,
    required this.onChanged,
    this.closeOnActivate = true,
    required this.child,
  });

  /// Application-owned checked state. Null is outside the native contract.
  final bool? value;

  /// Receives the opposite of the current value on activation. Null disables
  /// the row. Update [value] in application state to retain the new choice.
  final ValueChanged<bool?>? onChanged;

  /// Must stay true. Native activation dismisses the menu.
  final bool closeOnActivate;

  /// The row's nonempty, plain [Text] label.
  final Widget? child;

  /// Whether this row has an activation callback.
  bool get enabled => onChanged != null;

  @override
  Element createElement() => _MenuRowElement(this);
}

/// A native submenu declaration. Empty children disable this branch; a nonempty
/// branch remains enabled even when all its leaf commands are disabled.
/// Only plain Text and a supported leading Icon resource are admitted. Native
/// components own child navigation; no child controller or lifecycle is exposed.
class SubmenuButton extends Widget {
  const SubmenuButton({
    super.key,
    this.leadingIcon,
    required this.menuChildren,
    required this.child,
  });

  /// Optional [Icon] resource. The host sizes it and the label names the row.
  final Widget? leadingIcon;

  /// Native commands, checked rows, or submenus. An empty list disables entry.
  final List<Widget> menuChildren;

  /// The submenu's nonempty, plain [Text] label.
  final Widget? child;

  @override
  Element createElement() => _MenuRowElement(this);
}

bool _isMenuDeclaration(Widget widget) =>
    widget is MenuItemButton ||
    widget is CheckboxMenuButton ||
    widget is SubmenuButton;

NativeControlRootElement? _nearestNativeControlRoot(BuildContext context) {
  if (context is! Element) return null;

  for (
    Element? ancestor = context;
    ancestor != null;
    ancestor = ancestor.parent
  ) {
    if (ancestor is NativeControlRootElement) {
      return ancestor;
    }
  }

  return null;
}

bool _usesActionSheet(ConfiguredButtonMeasurementContext? context) {
  if (context?.platform != 1 || context?.appBarMenuVersion != 6) return false;

  final major = context?.osMajorVersion ?? 0;
  final minor = context?.osMinorVersion ?? 0;
  return major == 16 || major == 17 && minor < 4;
}

bool _supportsNativeMenu(ConfiguredButtonMeasurementContext? context) {
  if (_usesActionSheet(context)) return true;

  final version = context?.appBarMenuVersion;
  final runtimeAdmitted =
      context?.platform == 2 ||
      (context?.platform == 1 &&
          ((context?.osMajorVersion ?? 0) > 17 ||
              (context?.osMajorVersion == 17 &&
                  (context?.osMinorVersion ?? 0) >= 4)));

  return runtimeAdmitted &&
      (version == 2 || version == 3 || version == 4 || version == 5);
}

void _requireMenuCapability(
  ConfiguredButtonMeasurementContext? context, {
  bool requiresVersion3 = false,
  bool requiresVersion4 = false,
  bool requiresVersion5 = false,
}) {
  final version = context?.appBarMenuVersion;
  final actionSheet = _usesActionSheet(context);
  if (!_supportsNativeMenu(context) ||
      (requiresVersion3 &&
          !actionSheet &&
          version != 3 &&
          version != 4 &&
          version != 5) ||
      (requiresVersion4 && version != 4 && version != 5) ||
      (requiresVersion5 && !actionSheet && version != 5)) {
    throw UnsupportedError(
      'MenuAnchor requires an admitted native menu host. iOS16–17.3 capability6 admits only flat, unstyled, text-only actions; Android/iOS17.4+ require capability2/3/4/5 (3+ for body/submenus, 4+ for styling, 5 for destructive intent). Check MenuAnchor.isSupported(context); upgrade incompatible hosts.',
    );
  }
}

class _MenuAnchorState extends State<MenuAnchor> {
  MenuController? _internal;

  MenuController? get controller => widget is _ToolbarMenuAnchor
      ? null
      : widget.controller ?? (_internal ??= MenuController());

  void observed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      _MenuAnchorScope(state: this, controller: controller);
}

class _MenuAnchorScope extends InheritedWidget {
  _MenuAnchorScope({required this.state, required this.controller})
    : super(child: state.widget.child ?? const Text(''));

  final _MenuAnchorState state;
  final MenuController? controller;

  @override
  bool updateShouldNotify(_MenuAnchorScope oldWidget) => true;

  @override
  InheritedElement createElement() => _MenuAnchorScopeElement(this);
}

// Row Elements provide ordinary key/type reconciliation and continuous
// membership without introducing layout nodes, native row Views or callbacks
// into the platform snapshot. The existing button remains the native anchor.
class _MenuRowElement extends Element {
  _MenuRowElement(super.widget);

  static int _nextToken = 0;
  final int token = ++_nextToken;
  List<Element> rows = [];

  @override
  void mount(Element? parent, Object? slot) {
    if (parent is! _MenuAnchorScopeElement && parent is! _MenuRowElement) {
      throw StateError(
        'Menu rows must belong to MenuAnchor or SubmenuButton declarations.',
      );
    }
    super.mount(parent, slot);
    performRebuild();
  }

  @override
  void update(Widget newWidget) {
    super.update(newWidget);
    performRebuild();
  }

  @override
  void performRebuild() {
    final declarations = widget is SubmenuButton
        ? (widget as SubmenuButton).menuChildren
        : const <Widget>[];
    if (declarations.any((row) => !_isMenuDeclaration(row))) {
      throw UnsupportedError(
        'SubmenuButton accepts native row declarations only.',
      );
    }
    rows = updateChildren(rows, List<Widget>.of(declarations));
    super.performRebuild();
  }

  @override
  Element? scopedChildElement(Widget candidate) => _isMenuDeclaration(candidate)
      ? candidate.createElement()
      : super.scopedChildElement(candidate);

  @override
  void visitChildren(ElementVisitor visitor) {
    for (final row in rows) {
      visitor(row);
    }
  }
}

class _MenuAnchorScopeElement extends InheritedElement {
  _MenuAnchorScopeElement(_MenuAnchorScope super.widget);

  static int _nextOwner = 0;
  int _owner = ++_nextOwner;
  List<Element> _rows = [];
  bool get _hierarchical => _rows.any((row) => row.widget is SubmenuButton);
  _ConfiguredButtonElement? _button;
  MenuController? _controller;

  _MenuAnchorScope get scope => widget as _MenuAnchorScope;
  MenuAnchor get anchor => scope.state.widget;

  bool get _isToolbar => anchor is _ToolbarMenuAnchor;

  void _attachController() {
    final controller = scope.controller;
    if (identical(_controller, controller)) return;
    _retire();
    if (controller == null) return;
    if (controller._attachment != null) {
      throw StateError('MenuController already has an attachment.');
    }
    _controller = controller;
    controller._attachment = this;
    _owner = ++_nextOwner;
  }

  void _retire() {
    final button = _button;
    if (button != null && button.isActive && !button._usesDirectIOSMenu) {
      button.root.queueMutation(
        MenuActiveMutation(id: button.nativeId, owner: _owner, active: false),
      );
    }
    _controller?._attachment = null;
    _controller?._open = false;
    _controller = null;
  }

  @override
  Widget build() {
    // Reject unavailable declarations before attaching a controller or rows.
    // Applications select their alternative using this same ingress snapshot.
    _requireMenuCapability(_nearestNativeControlRoot(this)?.measurementContext);
    _attachController();
    for (final row in anchor.menuChildren) {
      if (!_isMenuDeclaration(row)) {
        throw UnsupportedError(
          'MenuAnchor accepts direct native row declarations only.',
        );
      }
    }
    _rows = updateChildren(_rows, List<Widget>.of(anchor.menuChildren));
    if (anchor case final _ToolbarMenuAnchor toolbar) {
      final onPressed = toolbar.enabled ? _openToolbarMenu : null;
      return toolbar._toolbarBuilder(this, onPressed);
    }
    final trigger =
        anchor.builder?.call(this, scope.controller!, anchor.child) ??
        anchor.child;
    if (trigger == null) {
      throw ArgumentError('MenuAnchor requires a builder or child.');
    }
    return trigger;
  }

  @override
  void performRebuild() {
    final wasOpen = scope.controller?.isOpen;
    super.performRebuild();

    // A terminal replacement is discovered during child reconciliation. Publish
    // its detached observation through the same inherited scope before returning
    // from this build, without scheduling the ancestor that is still building.
    if (wasOpen != scope.controller?.isOpen) {
      notifyClients(scope);
      super.performRebuild();
    }
  }

  @override
  void scopedChildReconciled() {
    if (_button == null) {
      throw UnsupportedError(
        'MenuAnchor must resolve to one eligible native button.',
      );
    }
  }

  @override
  Element? scopedChildElement(Widget candidate) {
    if (_isMenuDeclaration(candidate)) {
      return candidate.createElement();
    }
    if (_isToolbar && candidate is _LabelButton && candidate is! TextButton) {
      Element? ancestor = parent;
      while (ancestor is ComponentElement) {
        ancestor = ancestor.parent;
      }
      if (ancestor is _AppBarSlotElement && ancestor.configuration.role != 1) {
        return _ConfiguredButtonElement(candidate, hosted: true);
      }
    }
    return super.scopedChildElement(candidate);
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    super.visitChildren(visitor);
    for (final row in _rows) {
      visitor(row);
    }
  }

  void _attachButton(_ConfiguredButtonElement button) {
    if (anchor case final _ToolbarMenuAnchor toolbar) {
      if (!button.hosted) {
        throw UnsupportedError(
          'MenuAnchor.toolbar requires AppBar.leading or AppBar.actions. '
          'Use MenuAnchor for a body button.',
        );
      }
      if (button.button.iconButton == null &&
          button.button.control is! _LabelButton) {
        throw UnsupportedError(
          'MenuAnchor.toolbar builder requires an IconButton, TextButton, '
          'FilledButton, OutlinedButton, or ElevatedButton.',
        );
      }
      final onPressed = toolbar.enabled ? _openToolbarMenu : null;
      if (button.button.onPressed != onPressed ||
          button.button.onLongPress != null) {
        throw ArgumentError(
          'Pass the toolbar builder\'s onPressed directly to the button '
          'and omit onLongPress.',
        );
      }
    }
    if (_button != null && !identical(button, _button)) {
      throw StateError('MenuAnchor requires exactly one terminal button.');
    }
    _button = button;
  }

  void _detachButton(_ConfiguredButtonElement button) {
    if (!identical(_button, button)) return;
    _button = null;
    _controller?._open = false;
    _owner = ++_nextOwner;
  }

  // UIKit system items do not dispatch an ordinary activation; the other
  // admitted toolbar hosts use the same one-shot intent as MenuController.
  void _openToolbarMenu() => _request(true);

  void _request(bool active) {
    final button = _button;
    if (button == null || !button.isActive || !isActive) return;
    if (button._usesDirectIOSMenu) {
      throw UnsupportedError(
        'UIKit owns opening and closing this AppBar IconButton menu. '
        'Use TextButton.icon in the AppBar or a supported body trigger for '
        'programmatic menu control.',
      );
    }
    if (active &&
        (!button.button.enabled ||
            _rows.isEmpty ||
            !NavigationActivity.acceptsNativeAction(button))) {
      return;
    }
    final owner = _owner;
    button.root.queueMutation(
      MenuActiveMutation(id: button.nativeId, owner: owner, active: active),
      isCurrent: () =>
          isActive &&
          button.isActive &&
          identical(_button, button) &&
          _owner == owner,
    );
  }

  NativeValue _descriptor(_ConfiguredButtonElement button) {
    final context = button.root.measurementContext!;
    bool styled(Element element) =>
        element.widget is MenuItemButton &&
            (element.widget as MenuItemButton).style != null ||
        element is _MenuRowElement && element.rows.any(styled);
    final hasStyle = _rows.any(styled);
    bool destructive(Element element) =>
        element.widget is MenuItemButton &&
            (element.widget as MenuItemButton).destructive ||
        element is _MenuRowElement && element.rows.any(destructive);
    final hasDestructive = _rows.any(destructive);
    if (_usesActionSheet(context) &&
        _rows.any((element) {
          final row = element.widget;
          return row is! MenuItemButton ||
              row.style != null ||
              row.leadingIcon != null;
        })) {
      throw UnsupportedError(
        'The iOS16–17.3 action sheet supports only flat, unstyled, text-only MenuItemButton actions; checked items, submenus and icons are not admitted.',
      );
    }
    final version = hasDestructive
        ? 5
        : hasStyle
        ? 4
        : context.appBarMenuVersion == 2
        ? 2
        : 3;

    _requireMenuCapability(
      context,
      requiresVersion3: !button.hosted || _hierarchical,
      requiresVersion4: hasStyle,
      requiresVersion5: hasDestructive,
    );
    if (button.button.iconButton != null &&
        button.button.iconButton!.tooltip?.trim().isNotEmpty != true) {
      throw ArgumentError('A menu IconButton requires a nonempty tooltip.');
    }
    final direction = Directionality.maybeOf(this) ?? TextDirection.ltr;
    return NativeValue.string(
      jsonEncode({
        'version': version,
        'owner': _hex(_owner),
        'enabled': button.button.enabled,
        'iosPreferredElementSize': null,
        'items': [
          for (final element in _rows)
            _row(
              element as _MenuRowElement,
              context.platform,
              direction,
              version,
            ),
        ],
      }),
    );
  }

  static String _hex(int value) {
    if (value <= 0 || value > 0x7fffffffffffffff) {
      throw StateError('Menu identity exhausted.');
    }
    return value.toRadixString(16).padLeft(16, '0');
  }

  Map<String, Object?> _row(
    _MenuRowElement element,
    int platform,
    TextDirection direction,
    int version,
  ) {
    final row = element.widget;
    final (label, close, enabled, checked, leading) = switch (row) {
      MenuItemButton() => (
        row.child,
        row.closeOnActivate,
        row.enabled,
        null,
        row.leadingIcon,
      ),
      CheckboxMenuButton() => (
        row.child,
        row.closeOnActivate,
        row.enabled,
        row.value,
        null,
      ),
      SubmenuButton() => (
        row.child,
        true,
        row.menuChildren.isNotEmpty,
        null,
        row.leadingIcon,
      ),
      _ => throw StateError('Invalid menu declaration.'),
    };
    if (!close) {
      throw UnsupportedError('Native menu rows require closeOnActivate: true.');
    }
    if (row is CheckboxMenuButton && row.value == null) {
      throw ArgumentError('Native checked rows require a bool value.');
    }
    if (label is! Text ||
        label.data?.trim().isNotEmpty != true ||
        label.style != null ||
        label.textAlign != null ||
        label.textDirection != null ||
        label.semanticsLabel != null) {
      throw ArgumentError(
        'Native menu rows require nonempty plain Text labels.',
      );
    }
    if (leading != null && leading is! Icon) {
      throw UnsupportedError('Menu leadingIcon requires an Icon resource.');
    }
    final icon = leading as Icon?;
    if (icon != null &&
        (icon.size != null ||
            icon.fontWeight != null ||
            icon.applyTextScaling != null ||
            icon.semanticLabel != null)) {
      throw UnsupportedError(
        'Native menu icons own sizing and accessibility; only resource, direction and color are admitted.',
      );
    }
    final resource = icon?.resolveResource(
      this,
      _button!.root.measurementContext,
    );
    final projection = row is MenuItemButton && row.style != null
        ? _resolveMenuStyle(row.style!, enabled, direction, this)
        : null;
    return {
      'token': _hex(element.token),
      'label': label.data,
      'enabled': enabled,
      'checked': checked,
      'icon': resource?.glyph != null
          ? {
              'kind': 'glyph',
              'selector': resource!.glyph!.selector(null),
              'codePoint': resource.glyph!.codePoint,
              'mirror':
                  resource.glyph!.matchTextDirection &&
                  (icon?.textDirection ?? direction) == TextDirection.rtl,
            }
          : resource?.symbol != null
          ? {'kind': 'symbol', 'name': resource!.symbol}
          : null,
      'iconColor': _menuColor(icon?.color, this) ?? projection?.$2,
      if (version >= 3)
        'children': row is SubmenuButton
            ? [
                for (final child in element.rows)
                  _row(child as _MenuRowElement, platform, direction, version),
              ]
            : null,
      if (version >= 4) 'style': projection?.$1,
      if (version >= 5) 'destructive': row is MenuItemButton && row.destructive,
    };
  }

  void _select(Object? payload) {
    if (payload is! Uint8List || payload.length != 8) {
      throw const FormatException('nativeMenuSelect requires eight bytes.');
    }
    final token = ByteData.sublistView(payload).getUint64(0, Endian.little);
    if (token <= 0 || token > 0x7fffffffffffffff) {
      throw const FormatException('Invalid native menu token.');
    }
    final button = _button;
    if (!isActive ||
        button == null ||
        !button.button.enabled ||
        !NavigationActivity.acceptsNativeAction(button)) {
      return;
    }
    void select(List<Element> rows) {
      for (final element in rows.cast<_MenuRowElement>()) {
        // Walk only current, nonempty ancestors. Removed descendants cannot
        // retain callback authority even if a native menu retains its snapshot.
        if (element.widget is SubmenuButton) {
          if (element.rows.isNotEmpty) select(element.rows);
          continue;
        }
        if (element.token != token) continue;
        switch (element.widget) {
          case MenuItemButton(:final onPressed):
            onPressed?.call();
          case CheckboxMenuButton(:final value, :final onChanged):
            onChanged?.call(!value!);
        }
        return;
      }
    }

    select(_rows);
  }

  void _observe(Object? payload) {
    if (payload is! Uint8List || payload.length != 9 || payload[8] > 1) {
      throw const FormatException(
        'nativeMenuLifecycle requires owner and bool.',
      );
    }
    final owner = ByteData.sublistView(payload).getUint64(0, Endian.little);
    if (owner <= 0 || owner > 0x7fffffffffffffff) {
      throw const FormatException('Invalid menu owner.');
    }
    if (!isActive || owner != _owner || _controller == null) return;
    final open = payload[8] == 1;
    if (_controller!._open == open) return;
    _controller!._open = open;
    scope.state.observed();
    (open ? anchor.onOpen : anchor.onClose)?.call();
  }

  @override
  void unmount() {
    _retire();
    super.unmount();
  }
}

Object? _menuColor(Color? color, BuildContext context) {
  return color == null
      ? null
      : projectColorForHost(color, context).toColorRecord();
}

/// Resolves only observable command state, never native transient interaction.
(Map<String, Object?>, Object?) _resolveMenuStyle(
  ButtonStyle style,
  bool enabled,
  TextDirection direction,
  BuildContext context,
) {
  final states = enabled ? <WidgetState>{} : {WidgetState.disabled};
  T? resolve<T>(WidgetStateProperty<T?>? property) => property?.resolve(states);
  void nonnegative(double? value, {bool infinity = false}) {
    if (value != null &&
        (value.isNaN || value < 0 || !infinity && !value.isFinite)) {
      throw ArgumentError(
        'Menu style dimensions must be nonnegative and finite.',
      );
    }
  }

  final foreground = _menuColor(resolve(style.foregroundColor), context);
  final background = _menuColor(resolve(style.backgroundColor), context);
  final tint = _menuColor(resolve(style.iconColor), context) ?? foreground;
  final text = resolve(style.textStyle);
  _menuColor(text?.color, context);
  nonnegative(text?.fontSize);
  final weight = text?.fontWeight?.value;
  if (weight != null && (weight < 100 || weight > 900 || weight % 100 != 0)) {
    throw ArgumentError('Invalid menu font weight.');
  }
  final iconSize = resolve(style.iconSize);
  nonnegative(iconSize);
  final padding = resolve(style.padding)?.resolve(direction);
  final insets = padding == null
      ? null
      : [padding.left, padding.top, padding.right, padding.bottom];
  insets?.forEach(nonnegative);

  // Contextual no-ops still validate current resolved data, without imposing
  // ordinary button mapping restrictions or observing unavailable states.
  _menuColor(resolve(style.overlayColor), context);
  final minimum = resolve(style.minimumSize);
  final maximum = resolve(style.maximumSize);
  final fixed = resolve(style.fixedSize);
  for (final size in [minimum, maximum, fixed]) {
    nonnegative(size?.width, infinity: size != minimum);
    nonnegative(size?.height, infinity: size != minimum);
  }
  if (minimum != null &&
      maximum != null &&
      (maximum.width < minimum.width || maximum.height < minimum.height)) {
    throw ArgumentError('Menu style maximumSize is below minimumSize.');
  }
  final alignment = style.alignment?.resolve(direction);
  if (alignment != null && (!alignment.x.isFinite || !alignment.y.isFinite)) {
    throw ArgumentError('Menu style alignment must be finite.');
  }
  void side(BorderSide? side) {
    _menuColor(side?.color, context);
    nonnegative(side?.width);
  }

  side(resolve(style.side));
  final shape = resolve(style.shape);
  side(shape?.side);
  if (shape is RoundedRectangleBorder) {
    final radius = shape.borderRadius;
    for (final corner in [
      radius.topLeft,
      radius.topRight,
      radius.bottomLeft,
      radius.bottomRight,
    ]) {
      nonnegative(corner.x);
      nonnegative(corner.y);
    }
  }
  final density = style.visualDensity;
  if (density != null &&
      [
        density.horizontal,
        density.vertical,
      ].any((v) => !v.isFinite || v < -4 || v > 4)) {
    throw ArgumentError('Menu style density must be finite in -4..4.');
  }

  return (
    {
      'foregroundColor': foreground,
      'backgroundColor': background,
      'textStyle': text == null
          ? null
          : {
              'fontSize': text.fontSize,
              'fontWeight': weight,
              'fontStyle': text.fontStyle?.index,
              'fontFamily': text.fontFamily,
            },
      'padding': insets,
      'iconSize': iconSize,
    },
    tint,
  );
}

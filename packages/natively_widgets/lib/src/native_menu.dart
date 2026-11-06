part of 'text_button.dart';

/// Builds an ordinary button whose callback may request a native menu.
typedef MenuAnchorChildBuilder =
    Widget Function(
      BuildContext context,
      MenuController controller,
      Widget? child,
    );

/// Associates native menu declarations with one eligible body or AppBar button.
///
/// The button's callback controls opening; a null callback keeps it disabled.
/// Android uses Compose Expressive; automatic AppCompat overflow can look
/// different. UIKit 17.4+ uses the retained UIButton; automatic More keeps its
/// separately approved edit-menu wrapper. Menus are unavailable on iOS 16–17.3.
/// Inspect the root measurement-context capability before declaring an anchor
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

  final MenuController? controller;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;
  final List<Widget> menuChildren;
  final MenuAnchorChildBuilder? builder;
  final Widget? child;

  @override
  State<MenuAnchor> createState() => _MenuAnchorState();
}

/// Requests native presentation; [isOpen] reports observed native activity.
///
/// Opening is asynchronous. A rejected request does not call onOpen. The state
/// remains open through native dismissal until completion. Detached open is an
/// error; detached close is harmless. There is no pending-open replay or dispose.
/// On UIKit 17.4+, a fresh request after dismissal starts may immediately reopen
/// the same retained button. UIKit decides acceptance. If accepted before the
/// old completion, observation stays open without another onOpen/onClose pair.
/// A different visible button may request opening once every earlier button menu
/// is dismissing. Each controller remains open until its own matching completion;
/// exit and entry observations may overlap. Older completions cannot close a newer
/// presentation on either owner. An interactive menu still blocks another owner.
class MenuController {
  _MenuAnchorScopeElement? _attachment;
  bool _open = false;

  bool get isOpen => _open;

  void open() {
    final owner = _attachment;
    if (owner == null) throw StateError('MenuController is not attached.');
    owner._request(true);
  }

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

  static MenuController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_MenuAnchorScope>()?.controller;

  static bool? maybeIsOpenOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_MenuAnchorScope>()
      ?.controller
      .isOpen;
}

/// A native command declaration, not a standalone button or arbitrary row.
/// Only a plain Text label and a supported Icon leading resource are admitted.
/// Icon.color explicitly tints the resource; omission/clearing restores defaults.
class MenuItemButton extends Widget {
  const MenuItemButton({
    super.key,
    this.onPressed,
    this.leadingIcon,
    this.closeOnActivate = true,
    this.child,
  });

  final VoidCallback? onPressed;
  final Widget? leadingIcon;
  final bool closeOnActivate;
  final Widget? child;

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

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final bool closeOnActivate;
  final Widget? child;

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

  final Widget? leadingIcon;
  final List<Widget> menuChildren;
  final Widget? child;

  @override
  Element createElement() => _MenuRowElement(this);
}

bool _isMenuDeclaration(Widget widget) =>
    widget is MenuItemButton ||
    widget is CheckboxMenuButton ||
    widget is SubmenuButton;

void _requireMenuCapability(
  ConfiguredButtonMeasurementContext? context, {
  bool requiresVersion3 = false,
}) {
  final version = context?.appBarMenuVersion;
  final runtimeAdmitted =
      context?.platform == 2 ||
      (context?.platform == 1 &&
          ((context?.osMajorVersion ?? 0) > 17 ||
              (context?.osMajorVersion == 17 &&
                  (context?.osMinorVersion ?? 0) >= 4)));
  if (!runtimeAdmitted ||
      version != 2 && version != 3 ||
      (requiresVersion3 && version != 3)) {
    throw UnsupportedError(
      'MenuAnchor requires Android or iOS 17.4+ with native menu capability 2/3 (3 for body anchors/submenus). Check the root measurementContext before constructing it and provide an application alternative; upgrade incompatible native hosts.',
    );
  }
}

class _MenuAnchorState extends State<MenuAnchor> {
  final _internal = MenuController();

  MenuController get controller => widget.controller ?? _internal;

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
  final MenuController controller;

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

  void _attachController() {
    if (identical(_controller, scope.controller)) return;
    _retire();
    final controller = scope.controller;
    if (controller._attachment != null) {
      throw StateError('MenuController already has an attachment.');
    }
    _controller = controller;
    controller._attachment = this;
    _owner = ++_nextOwner;
  }

  void _retire() {
    final button = _button;
    if (button != null && button.isActive && _controller != null) {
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
    NativeControlRootElement? root;
    for (
      Element? ancestor = parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is NativeControlRootElement) {
        root = ancestor;
        break;
      }
    }
    // Reject unavailable declarations before attaching a controller or rows.
    // Applications select their alternative using this same ingress snapshot.
    _requireMenuCapability(root?.measurementContext);
    _attachController();
    for (final row in anchor.menuChildren) {
      if (!_isMenuDeclaration(row)) {
        throw UnsupportedError(
          'MenuAnchor accepts direct native row declarations only.',
        );
      }
    }
    _rows = updateChildren(_rows, List<Widget>.of(anchor.menuChildren));
    final trigger =
        anchor.builder?.call(this, scope.controller, anchor.child) ??
        anchor.child;
    if (trigger == null) {
      throw ArgumentError('MenuAnchor requires a builder or child.');
    }
    return trigger;
  }

  @override
  void performRebuild() {
    final wasOpen = scope.controller.isOpen;
    super.performRebuild();

    // A terminal replacement is discovered during child reconciliation. Publish
    // its detached observation through the same inherited scope before returning
    // from this build, without scheduling the ancestor that is still building.
    if (wasOpen != scope.controller.isOpen) {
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

  void _request(bool active) {
    final button = _button;
    if (button == null || !button.isActive || !isActive) return;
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
    final version = context.appBarMenuVersion;
    _requireMenuCapability(
      context,
      requiresVersion3: !button.hosted || _hierarchical,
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
      'iconColor': icon?.color?.value,
      if (version == 3)
        'children': row is SubmenuButton
            ? [
                for (final child in element.rows)
                  _row(child as _MenuRowElement, platform, direction, version),
              ]
            : null,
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

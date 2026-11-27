part of 'navigation_shell.dart';

bool _isAdaptiveTabIcon(Widget icon) =>
    icon is Icon &&
    icon.sfSymbol != null &&
    icon.icon != null &&
    icon.size == null &&
    icon.color == null &&
    icon.semanticLabel == null &&
    icon.textDirection == null &&
    icon.applyTextScaling == null &&
    icon.fontWeight == null;

bool _hostsNavigationArtwork(ConfiguredButtonMeasurementContext? host) =>
    host?.navigationArtworkVersion == 1;

List<_NavigationArtworkRoot> _navigationArtworkRoots(
  List<NavigationDestination> destinations,
  int selectedIndex,
  ConfiguredButtonMeasurementContext? host,
  NavigationBarThemeData style, {
  required bool nativeSearch,
}) {
  if (!_hostsNavigationArtwork(host)) return const [];

  final androidSize =
      host?.platform == 2 && (host?.navigationBarOptionsVersion ?? 0) >= 2
      ? style.android?.iconSize
      : null;
  final extent = androidSize ?? 24.0;
  if (!extent.isFinite || extent <= 0) {
    throw ArgumentError.value(
      extent,
      'iconSize',
      'Must be positive and finite.',
    );
  }

  return [
    for (final (index, destination) in destinations.indexed)
      if (!(nativeSearch && destination._search != null))
        if ((index == selectedIndex
                ? destination.selectedIcon ?? destination.icon
                : destination.icon)
            case final icon? when !_isAdaptiveTabIcon(icon))
          _NavigationArtworkRoot(
            index: index,
            label: destination.label,
            selected:
                selectedIndex == index && destination.selectedIcon != null,
            extent: extent,
            child: icon,
          ),
  ];
}

String? _navigationArtworkAssociation(Element? group) {
  if (group is! MultiChildLayoutElement) return null;

  final pairs = [
    for (final child in group.children)
      if (child case final _NavigationArtworkElement artwork)
        [artwork.artwork.index, artwork.nativeId.value],
  ];
  return pairs.isEmpty ? null : jsonEncode([1, pairs]);
}

/// Detached native layout only. The native item consumes its painted pixels.
class _NavigationArtworkRoot extends NativeControl {
  _NavigationArtworkRoot({
    required this.index,
    required this.label,
    required this.selected,
    required this.extent,
    required Widget child,
  }) : super(key: _NavigationArtworkKey(index), child: child);

  final int index;
  final String label;
  final bool selected;
  final double extent;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {
    'navigationArtwork': NativeBoolValue(true),
  };

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SizedBoxLayoutNode(width: extent, height: extent);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    final box = node as SizedBoxLayoutNode;
    box.width = extent;
    box.height = extent;
  }

  @override
  NativeControlElement createElement() => _NavigationArtworkElement(this);
}

class _NavigationArtworkKey extends ValueKey<int> {
  const _NavigationArtworkKey(super.value);
}

class _NavigationArtworkElement extends NativeControlElement {
  _NavigationArtworkElement(_NavigationArtworkRoot super.widget);

  _NavigationArtworkRoot get artwork => widget as _NavigationArtworkRoot;

  @override
  bool get isPresentationRoot => true;

  @override
  bool get hasIndependentPresentation => false;

  @override
  void Function(Element?)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) => null;

  @override
  Element? scopedChildElement(Widget candidate) {
    _validatePassive(candidate);
    return super.scopedChildElement(candidate);
  }

  @override
  void scopedChildReconciled() {
    void validate(Element element) {
      if (!element.isActive) return;
      _validatePassive(element.widget);
      element.visitChildren(validate);
    }

    if (child case final content?) validate(content);
  }

  void _validatePassive(Widget candidate) {
    if (candidate is Navigator ||
        candidate is NativeControl &&
            (!candidate.viewType.isPassiveContent ||
                candidate.callbacks.keys.any(
                  (event) => event != 'imageState',
                ))) {
      final slot = artwork.selected ? 'selectedIcon' : 'icon';
      throw UnsupportedError(
        'NavigationDestination "${artwork.label}" $slot must be passive. '
        '${candidate.runtimeType} introduces an independent native interaction.',
      );
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show
        Color,
        ColorDescription,
        TextDirection,
        ValueChanged,
        reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import '../borders.dart';
import '../color_resolution.dart';
import '../directionality.dart';
import '../icon.dart';
import '../media_query.dart';
import '../multi_child_layout_widget.dart';
import '../native_control.dart';
import '../native_environment.dart';
import '../native_theme.dart';
import '../padding.dart';
import '../primary_scroll.dart' show supportsLegacyTabAccessoryOverlap;
import '../safe_area.dart';
import '../scaffold.dart' show PairedLegacyAccessoryBody;
import '../sized_box.dart';
import '../text_button.dart'
    show AppBarSearch, AppBarSearchController, PairedNavigationSearchControl;
import '../widget_state.dart';
import 'activity.dart';
import 'android_navigation_bar_appearance.dart';
import 'navigation_bar_theme_data.dart';
import 'navigator.dart';
import 'presentation_root.dart';
import 'transaction.dart' show NavigationFailure, isReportedNavigationFailure;

export 'navigation_bar_theme_data.dart'
    show
        IOSNavigationBarAppearance,
        IOSNavigationBarBadgeAppearance,
        IOSNavigationBarThemeData,
        NavigationBarBadgeAppearance,
        NavigationBarThemeData,
        NavigationDestinationLabelBehavior;

part 'navigation_artwork.dart';

/// One retained destination with its own scoped routes.
///
/// The first route supplies the starting path and, by default, branch identity.
/// A keyed [body] is also accepted for an existing widget or Navigator.
final class NavigationBranch {
  const NavigationBranch({this.routes, this.key, this.body});

  /// Nonempty route declarations for this branch; mutually exclusive with [body].
  /// The first must be a concrete page path with no parameter segment and becomes
  /// the initial location of the branch's retained Navigator.
  final List<NativeRoute<dynamic>>? routes;

  /// Stable branch identity. Required with [body]; otherwise derived from the
  /// first route's default location. Keep it stable to retain branch state.
  final LocalKey? key;

  /// Existing branch content instead of route declarations. Requires an explicit
  /// [key]; null is valid only when [routes] supplies the branch.
  final Widget? body;

  _ResolvedBranch _resolve() {
    final definitions = routes;
    final legacyBody = body;
    final explicitKey = key;
    if (definitions == null) {
      if (legacyBody == null || explicitKey == null) {
        throw ArgumentError('A branch requires routes or a keyed body.');
      }
      return (key: explicitKey, body: legacyBody, routeFirst: false);
    }
    if (legacyBody != null || definitions.isEmpty) {
      throw ArgumentError('Supply nonempty branch routes or a body, not both.');
    }

    final first = definitions.first;
    if (first.presentation != NavigationPresentation.page ||
        first.path.split('/').any((segment) => segment.startsWith(':'))) {
      throw ArgumentError('The first branch route must be a concrete page.');
    }
    final router = Router(routes: definitions, defaultLocation: first.path);
    return (
      key: explicitKey ?? _RouteBranchKey(router.defaultLocation),
      body: Navigator(
        router: router,
        onGenerateInitialRoutes: (_, _) => const [],
      ),
      routeFirst: true,
    );
  }
}

typedef _ResolvedBranch = ({LocalKey key, Widget body, bool routeFirst});

class _RouteBranchKey extends ValueKey<Uri> {
  const _RouteBranchKey(super.value);
}

/// Applies navigation bar defaults to descendant bars.
class NavigationBarTheme extends InheritedWidget {
  const NavigationBarTheme({
    super.key,
    required this.data,
    required super.child,
  });

  /// Defaults for descendants. Explicit values on a bar take precedence.
  final NavigationBarThemeData data;

  /// Resolves the nearest component scope or the application bar theme.
  static NavigationBarThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavigationBarTheme>()?.data ??
      navigationBarThemeOf(context);

  /// Applies the same defaults to a different child subtree.
  Widget wrap(BuildContext context, Widget child) =>
      NavigationBarTheme(data: data, child: child);

  @override
  bool updateShouldNotify(NavigationBarTheme oldWidget) =>
      data != oldWidget.data;
}

/// A native navigation destination declaration.
class NavigationDestination extends StatelessWidget {
  const NavigationDestination({
    super.key,
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.tooltip,
    this.badge,
    this.enabled = true,
  }) : _search = null;

  /// A controller-managed Search destination on iOS 26 and later.
  ///
  /// Declare it last. The label and icon identify the app's ordinary Search
  /// destination on other runtimes. The app supplies its fallback content.
  /// In a standalone bar the launcher preserves the selected body.
  const NavigationDestination.search({
    super.key,
    required this.icon,
    this.selectedIcon,
    required this.label,
    this.tooltip,
    this.badge,
    this.enabled = true,
    required AppBarSearch this._search,
  });

  /// Visual content for the unselected destination.
  ///
  /// Default adaptive icons follow native tint. Hosts advertising
  /// [NavigationBar.supportsComposedDestinationIcons] also accept passive
  /// compositions and preserve their authored colors. The tab owns interaction.
  final Widget icon;

  /// Alternate source image for the selected destination. Null uses [icon].
  ///
  /// UIKit resolves the system symbol appearance for its presentation.
  /// Native iOS Search supplies its own source image.
  final Widget? selectedIcon;

  /// Destination label and native accessibility identity; independent of whether
  /// Android's [NavigationDestinationLabelBehavior] displays the text visually.
  final String label;

  /// Native Android tooltip. Null uses the label and empty suppresses it.
  /// UIKit retains its native behavior and accessibility name.
  final String? tooltip;

  /// Native tab badge. Null removes it, empty shows a dot and text stays as
  /// supplied subject to the platform's display limits.
  final String? badge;

  /// Whether the destination accepts user activation.
  final bool enabled;

  final AppBarSearch? _search;

  @override
  Widget build(BuildContext context) {
    throw StateError(
      'NavigationDestination belongs in NavigationBar.destinations.',
    );
  }
}

/// A controlled destination selector.
///
/// In an ordinary Scaffold, the application owns the body and commits selection
/// with [selectedIndex] on Android. Standalone UIKit tabs select immediately
/// and report the user's choice. Update the body in [onDestinationSelected]
/// to follow UIKit. A changed [selectedIndex] requests programmatic selection.
/// A paired [NavigationShell] lets the app decline before UIKit selects.
class NavigationBar extends StatelessWidget {
  NavigationBar({
    super.key,
    this.selectedIndex = 0,
    required List<Widget> destinations,
    this.onDestinationSelected,
    this.labelBehavior,
    this.height,
    this.backgroundColor,
    this.elevation,
    this.indicatorColor,
    this.maintainBottomViewPadding = false,
    this.ios,
  }) : destinations = List.unmodifiable(destinations);

  /// Zero-based selected destination, initially 0 and always within [destinations].
  /// In standalone use the application owns body selection and rebuilds this
  /// value after activation. UIKit selects immediately; Android waits for the
  /// application update. A changed value requests programmatic native selection.
  final int selectedIndex;

  /// Two through five [NavigationDestination] declarations, copied unmodifiable.
  /// Order defines callback indices. A Search destination, if used, must be last.
  /// This list configures native items; it does not supply page bodies.
  final List<Widget> destinations;

  /// Reports the index activated by the user; update application selection/body
  /// here. Null disables user activation across the bar; use
  /// NavigationDestination.enabled to disable only an individual destination.
  /// Standalone UIKit activation has already selected its item. Paired shell
  /// selection remains application-controlled before the native selection.
  final ValueChanged<int>? onDestinationSelected;

  /// Android label policy. Null uses the scoped theme, then the native default.
  /// UIKit retains its native label policy.
  final NavigationDestinationLabelBehavior? labelBehavior;

  /// Preferred standalone Android content height before adding safe area.
  final double? height;

  /// Explicit Android bar background, otherwise component theme/native default.
  /// UIKit retains its native appearance.
  final Color? backgroundColor;

  /// Android native elevation; null uses the component theme/native default.
  /// Does not request custom shadow painting or alter UIKit appearance.
  final double? elevation;

  /// Android selected-item indicator color, otherwise component theme/native default.
  final Color? indicatorColor;

  /// Preserves the local system padding when the standalone Android IME opens.
  final bool maintainBottomViewPadding;

  /// Requests native iOS navigation bar presentation policies.
  ///
  /// Put this bar directly in [Scaffold.bottomNavigationBar]. The same
  /// declaration applies to a paired [NavigationShell] and to a standalone
  /// footer. With a standalone footer the app owns the body and its selected
  /// index. See [IOSNavigationBarOptions] for runtime behavior.
  final IOSNavigationBarOptions? ios;

  NavigationBarThemeData _style(BuildContext context) {
    final style = NavigationBarTheme.of(context).copyWith(
      height: height,
      backgroundColor: backgroundColor,
      elevation: elevation,
      indicatorColor: indicatorColor,
      labelBehavior: labelBehavior,
    );
    if (style.height case final height? when !height.isFinite || height <= 0) {
      throw ArgumentError.value(
        height,
        'height',
        'Expected a positive finite height.',
      );
    }
    if (style.elevation case final elevation?
        when !elevation.isFinite || elevation < 0) {
      throw ArgumentError.value(
        elevation,
        'elevation',
        'Expected a nonnegative finite elevation.',
      );
    }
    return style;
  }

  List<NavigationDestination> _validatedDestinations() {
    RangeError.checkValidIndex(selectedIndex, destinations, 'selectedIndex');
    if (destinations.length < 2 || destinations.length > 5) {
      throw ArgumentError('NavigationBar requires two to five destinations.');
    }
    final items = <NavigationDestination>[
      for (final destination in destinations)
        if (destination is NavigationDestination)
          destination
        else
          throw ArgumentError(
            'NavigationBar requires NavigationDestination widgets.',
          ),
    ];
    for (var index = 0; index < items.length; index++) {
      if (items[index]._search != null && index != items.length - 1) {
        throw ArgumentError('A native Search destination must be last.');
      }
    }
    if (ios?.prominentDestinationIndex case final index?) {
      RangeError.checkValidIndex(index, items, 'prominentDestinationIndex');
      if (items[index]._search != null) {
        throw ArgumentError(
          'NavigationBar prominence requires an ordinary destination.',
        );
      }
    }
    if (ios?.customization case final customization?) {
      if (ios?.mode != IOSTabPresentation.tabSidebar) {
        throw ArgumentError('Tab customization requires iOS tabSidebar mode.');
      }
      final ordinary = items.where((item) => item._search == null).toList();
      final entries = customization.destinations;
      if (customization.id.trim().isEmpty ||
          entries.length != ordinary.length ||
          entries.map((entry) => entry.id).toSet().length != entries.length ||
          entries.any(
            (entry) =>
                entry.id.trim().isEmpty ||
                entry.hiddenByDefault && !entry.allowsHiding ||
                entry.allowsHiding &&
                    (entry.placement == IOSTabCustomizationPlacement.fixed ||
                        entry.placement == IOSTabCustomizationPlacement.pinned),
          )) {
        throw ArgumentError('Invalid iOS tab customization declaration.');
      }
      if (!entries.indexed.any(
        (entry) =>
            entry.$2.placement == IOSTabCustomizationPlacement.fixed &&
            ordinary[entry.$1].enabled,
      )) {
        throw ArgumentError(
          'Tab customization requires an enabled fixed destination.',
        );
      }
      if (customization.reorderGroup && ios?.sidebarGroup == null) {
        throw ArgumentError(
          'Group reordering requires a paired iOS sidebar group.',
        );
      }
    }
    if (ios?.sidebarGroup case final group?
        when group.sections.any((section) => section._requestsVisibility)) {
      if (ios?.customization == null ||
          group.sections.first._requestsVisibility ||
          group.sections.any(
            (section) => section.hiddenByDefault && !section.allowsHiding,
          )) {
        throw ArgumentError(
          'Invalid iOS sidebar section visibility declaration.',
        );
      }
    }
    return items;
  }

  /// Whether the current host supports passive destination artwork.
  ///
  /// Use a default [Icon.adaptive] for the same destination on older hosts.
  static bool supportsComposedDestinationIcons(BuildContext context) =>
      _hostsNavigationArtwork(_tabMeasurementContext(context));

  @override
  Widget build(BuildContext context) {
    return StandaloneNavigationBarProjection(bar: this);
  }

  bool _usesDetachedSearch(ConfiguredButtonMeasurementContext? host) =>
      host?.platform == 1 &&
      (host?.osMajorVersion ?? 0) >= 26 &&
      host?.detachedSearchVersion == 1 &&
      (ios?.automaticallyActivatesSearch != false ||
          _usesStandalonePersistentSearch(host)) &&
      destinations.lastOrNull is NavigationDestination &&
      (destinations.last as NavigationDestination)._search != null;

  bool _usesStandalonePersistentSearch(
    ConfiguredButtonMeasurementContext? host,
  ) =>
      ios?.automaticallyActivatesSearch == false &&
      host?.platform == 1 &&
      (host?.osMajorVersion ?? 0) >= 26 &&
      host?.detachedSearchVersion == 1 &&
      host?.iosStandalonePersistentSearchVersion == 1;
}

bool usesStandaloneNavigationController(BuildContext context, Widget? footer) {
  if (footer is! NavigationBar) return false;
  final host = _tabMeasurementContext(context);
  return footer._usesDetachedSearch(host) ||
      _standaloneMinimizeBehavior(host, footer) != null ||
      _standaloneMode(host, footer) != null ||
      _standaloneProminence(host, footer) != null ||
      _usesStandaloneAccessory(host, footer);
}

bool _usesStandaloneAccessory(
  ConfiguredButtonMeasurementContext? host,
  NavigationBar bar,
) =>
    host?.platform == 1 &&
    (host?.osMajorVersion ?? 0) >= 26 &&
    (host?.navigationBarOptionsVersion ?? 0) >= 10 &&
    bar.ios?.bottomAccessory != null;

bool _supportsLegacyAccessory(ConfiguredButtonMeasurementContext? host) {
  final version = host?.osMajorVersion ?? 0;
  return host?.platform == 1 &&
      version >= 15 &&
      version < 26 &&
      (host?.navigationBarOptionsVersion ?? 0) >= 12;
}

IOSTabBarMinimizeBehavior? _standaloneMinimizeBehavior(
  ConfiguredButtonMeasurementContext? host,
  NavigationBar bar,
) => host?.platform == 1 && (host?.osMajorVersion ?? 0) >= 26
    ? bar.ios?.minimizeBehavior
    : null;

IOSTabPresentation? _standaloneMode(
  ConfiguredButtonMeasurementContext? host,
  NavigationBar bar,
) =>
    host?.platform == 1 &&
        (host?.osMajorVersion ?? 0) >= 26 &&
        (bar.ios?.sidebarGroup == null ||
            (host?.navigationBarOptionsVersion ?? 0) >= 4)
    ? bar.ios?.mode
    : null;

int? _standaloneProminence(
  ConfiguredButtonMeasurementContext? host,
  NavigationBar bar,
) => host?.platform == 1 && (host?.osMajorVersion ?? 0) >= 27
    ? bar.ios?.prominentDestinationIndex
    : null;

void invalidateStandaloneNavigationScroll(Element footer) {
  if (footer is _StandaloneNavigationBarElement) {
    footer.root.markPropertyChanged(footer.nativeId);
    return;
  }
  footer.visitChildren(invalidateStandaloneNavigationScroll);
}

bool usesStandaloneFloatingNavigationBar(BuildContext context, Widget? footer) {
  if (footer is! NavigationBar) return false;
  final host = _tabMeasurementContext(context);
  return host?.platform == 1 && (host?.osMajorVersion ?? 0) >= 26;
}

bool usesLegacyStandaloneAccessoryUnderlap(
  BuildContext context,
  Widget? footer,
) =>
    footer is NavigationBar &&
    footer.ios?.bottomAccessory != null &&
    supportsLegacyTabAccessoryOverlap(_tabMeasurementContext(context));

/// Binds the route's native chrome measurement to its owning Scaffold.
class StandaloneNavigationBarProjection extends StatefulWidget {
  const StandaloneNavigationBarProjection({
    super.key,
    required this.bar,
    this.onNativeTop,
    this.onNativeObstruction,
    this.primaryScroll,
    this.hostableScroll,
    this.onHostedScroll,
    this.onLegacyAccessoryClearance,
  });

  final NavigationBar bar;
  final ValueChanged<double?>? onNativeTop;
  final ValueChanged<EdgeInsets?>? onNativeObstruction;
  final NativeNodeId? Function()? primaryScroll;
  final NativeNodeId? Function()? hostableScroll;
  final ValueChanged<NativeNodeId?>? onHostedScroll;
  final ValueChanged<double>? onLegacyAccessoryClearance;

  @override
  State<StandaloneNavigationBarProjection> createState() =>
      _StandaloneNavigationBarProjectionState();
}

class _StandaloneNavigationBarProjectionState
    extends State<StandaloneNavigationBarProjection> {
  double? _nativeTop;
  ({IOSTabAccessoryPlacement placement, NativeEnvironmentSnapshot environment})?
  _accessoryViewport;
  _TabAccessoryContent? _accessoryContent;
  double _accessoryClearance = 0;
  int? _nativeArtworkIndex;

  @override
  void didUpdateWidget(StandaloneNavigationBarProjection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bar.selectedIndex != widget.bar.selectedIndex ||
        oldWidget.bar.ios?.automaticallyActivatesSearch !=
            widget.bar.ios?.automaticallyActivatesSearch) {
      _nativeArtworkIndex = null;
    }
    if (widget.bar.ios?.bottomAccessory == null) {
      _accessoryViewport = null;
      _accessoryClearance = 0;
    }
    if (_nativeTop != null &&
        !usesStandaloneNavigationController(context, widget.bar)) {
      _nativeTop = null;
    }
  }

  void _chromeChanged(double value) {
    final top = value < 0 ? null : value;
    if (!mounted || _nativeTop == top) return;
    setState(() => _nativeTop = top);
    widget.onNativeTop?.call(top);
  }

  void _updateAccessoryViewport(
    IOSTabAccessoryPlacement placement,
    NativeEnvironmentSnapshot environment,
    double clearance,
  ) {
    final viewport = (placement: placement, environment: environment);
    final resting = placement == IOSTabAccessoryPlacement.regular
        ? clearance
        : _accessoryClearance;
    if (_accessoryViewport == viewport && _accessoryClearance == resting) {
      return;
    }
    setState(() {
      _accessoryViewport = viewport;
      _accessoryClearance = resting;
    });
    if (usesLegacyStandaloneAccessoryUnderlap(context, widget.bar)) {
      widget.onLegacyAccessoryClearance?.call(resting);
    }
  }

  @override
  Widget build(BuildContext context) {
    final declaration = widget.bar;
    final host = _tabMeasurementContext(context);
    final destinations = declaration._validatedDestinations();
    final legacyHost = _supportsLegacyAccessory(host);
    final legacyUnderlap = supportsLegacyTabAccessoryOverlap(host);
    final legacyAccessory =
        legacyHost && declaration.ios?.bottomAccessory != null;
    final modernAccessory = _usesStandaloneAccessory(host, declaration);
    final accessory = legacyAccessory || modernAccessory
        ? declaration.ios?.bottomAccessory
        : null;
    final persistentSearch = declaration._usesStandalonePersistentSearch(host);
    if (persistentSearch && destinations.last._search == null) {
      throw ArgumentError(
        'Persistent native Search requires a final NavigationDestination.search.',
      );
    }
    final prominence = _standaloneProminence(host, declaration);
    if (prominence != null && (host?.navigationBarOptionsVersion ?? 0) < 6) {
      throw UnsupportedError(
        'Standalone NavigationBar prominence requires iOS host capability 6.',
      );
    }
    final mode = _standaloneMode(host, declaration);
    if (mode != null && (host?.navigationBarOptionsVersion ?? 0) < 4) {
      throw UnsupportedError(
        'Standalone NavigationBar mode requires iOS host capability 4.',
      );
    }
    final minimize = _standaloneMinimizeBehavior(host, declaration);
    if (minimize != null && (host?.navigationBarOptionsVersion ?? 0) < 3) {
      throw UnsupportedError(
        'Standalone NavigationBar minimization requires iOS host capability 3.',
      );
    }
    final platform = host?.platform;
    final search = declaration._usesDetachedSearch(host)
        ? destinations.last._search
        : null;
    final customization = _supportsIOSNavigationCustomization(host)
        ? declaration.ios?.customization
        : null;
    if (customization?.reorderGroup == true) {
      throw ArgumentError(
        'Group reordering requires a paired NavigationShell.',
      );
    }
    final usesController =
        search != null ||
        minimize != null ||
        mode != null ||
        prominence != null ||
        modernAccessory;
    if ((usesController || legacyAccessory) && widget.onNativeTop == null) {
      throw UnsupportedError(
        'Standalone native tab presentation requires a direct Scaffold bottomNavigationBar.',
      );
    }
    if (search != null &&
        !persistentSearch &&
        declaration.selectedIndex == destinations.length - 1) {
      throw ArgumentError(
        'Standalone native Search preserves an ordinary selectedIndex. '
        'Use its controller to open Search programmatically.',
      );
    }
    final media = MediaQuery.maybeOf(context);
    final inset = declaration.maintainBottomViewPadding
        ? media?.viewPadding.bottom
        : media?.padding.bottom;
    // A detached UIKit measurement has no safe area. Legacy tab bars need
    // the effective bottom inset in addition to that measured content height.
    final iosVersion = platform == 1 ? host?.osMajorVersion : null;
    final reservesBottomInset =
        platform == 2 || (iosVersion != null && iosVersion < 26);
    final accessoryViewport = _accessoryViewport;
    _accessoryContent = accessory == null || accessoryViewport == null
        ? null
        : _TabAccessoryContent.retaining(
            previous: _accessoryContent,
            declaration: declaration,
            builder: accessory,
            placement: accessoryViewport.placement,
          );
    final accessoryContent = _accessoryContent;
    final style = declaration._style(context);
    final followsNativeIndex =
        platform == 1 && !persistentSearch && _hostsNavigationArtwork(host);
    final tracksArtwork =
        followsNativeIndex &&
        destinations.any((destination) {
          if (search != null && destination._search != null) return false;
          final selected = destination.selectedIcon;
          return !_isAdaptiveTabIcon(destination.icon) ||
              selected != null && !_isAdaptiveTabIcon(selected);
        });
    final artwork = _navigationArtworkRoots(
      destinations,
      followsNativeIndex
          ? _nativeArtworkIndex ?? declaration.selectedIndex
          : declaration.selectedIndex,
      host,
      style,
      nativeSearch: search != null,
    );

    final bar = _StandaloneNavigationBar(
      customization: customization,
      badgeAppearance: declaration.ios?.badgeAppearance,
      standardAppearance: declaration.ios?.standardAppearance,
      persistentSearch: search != null && persistentSearch,
      destinations: destinations,
      selectedIndex: declaration.selectedIndex,
      onDestinationSelected:
          declaration.onDestinationSelected == null || !followsNativeIndex
          ? declaration.onDestinationSelected
          : (index) {
              if (_nativeArtworkIndex != index) {
                _nativeArtworkIndex = index;
                if (tracksArtwork) setState(() {});
              }
              declaration.onDestinationSelected!(index);
            },
      hasSearch: search != null,
      rightToLeft: Directionality.maybeOf(context) == TextDirection.rtl,
      bottomInset: reservesBottomInset ? inset ?? 0 : 0,
      style: style,
      usesTopChrome: usesController && _nativeTop != null,
      onNativeTop: usesController && mode == null ? _chromeChanged : null,
      onNativeObstruction: mode == null ? null : _obstructionChanged,
      mode: mode,
      minimizeBehavior: minimize,
      prominentDestinationIndex: prominence,
      primaryScroll: widget.primaryScroll,
      hostableScroll:
          host?.platform == 1 &&
              (host?.osMajorVersion ?? 0) >= 27 &&
              (host?.navigationBarOptionsVersion ?? 0) >= 11 &&
              mode == null &&
              minimize == IOSTabBarMinimizeBehavior.onScrollDown
          ? widget.hostableScroll
          : null,
      onHostedScroll: widget.onHostedScroll,
      onAccessoryViewport: accessory == null ? null : _updateAccessoryViewport,
      isolatedAccessoryEnvironment:
          media != null &&
              search != null &&
              accessoryViewport?.placement == IOSTabAccessoryPlacement.regular
          ? accessoryViewport?.environment
          : null,
      accessoryClearance: modernAccessory ? _accessoryClearance : 0,
      legacyAccessory: legacyAccessory,
      legacyUnderlap: legacyUnderlap,

      child: DetachedPresentationChildren(
        children: [
          if (search != null)
            PairedNavigationSearchControl(search, avoidOccludedResults: true),

          ...artwork,

          if (accessory != null)
            NativePresentationRoot(
              key: const _TabAccessoryKey(),
              environment: accessoryViewport == null
                  ? null
                  : snapshotToMediaQueryData(accessoryViewport.environment),
              textDirection:
                  Directionality.maybeOf(context) ?? TextDirection.ltr,
              content: media == null || accessoryContent == null
                  ? accessoryContent
                  : MediaQuery(data: media, child: accessoryContent),
            ),
        ],
      ),
    );
    final footer = legacyHost && widget.onNativeTop != null
        ? _LegacyAccessoryFooter(
            clearance: legacyAccessory ? _accessoryClearance : 0,
            passesUncoveredHits: legacyUnderlap,
            bar: bar,
          )
        : bar;
    return media == null
        ? footer
        : SafeArea(top: false, bottom: platform == null, child: footer);
  }

  void _obstructionChanged(EdgeInsets? edges) {
    if (!mounted) return;
    final top = edges?.top;
    if (_nativeTop != top) setState(() => _nativeTop = top);
    widget.onNativeObstruction?.call(edges);
  }
}

/// An ordinary native parent for the legacy strip and its stock selector.
class _LegacyAccessoryFooter extends NativeControl {
  _LegacyAccessoryFooter({
    required double clearance,
    required this.passesUncoveredHits,
    required _StandaloneNavigationBar bar,
  }) : super(
         child: Padding(
           padding: EdgeInsets.only(top: clearance),

           child: bar,
         ),
       );

  final bool passesUncoveredHits;

  @override
  NativeViewType get viewType => passesUncoveredHits
      ? const NativeViewType('LegacyAccessoryFooter')
      : const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

ConfiguredButtonMeasurementContext? _tabMeasurementContext(
  BuildContext context,
) {
  Element? root = context as Element;
  while (root != null && root is! NativeControlRootElement) {
    root = root.parent;
  }
  return (root as NativeControlRootElement?)?.measurementContext;
}

class _StandaloneNavigationBar extends NativeControl {
  const _StandaloneNavigationBar({
    required this.customization,
    required this.badgeAppearance,
    required this.standardAppearance,
    required this.persistentSearch,
    required this.hasSearch,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.rightToLeft,
    required this.bottomInset,
    required this.style,
    required this.usesTopChrome,
    required this.onNativeTop,
    required this.onNativeObstruction,
    required this.mode,
    required this.minimizeBehavior,
    required this.prominentDestinationIndex,
    required this.primaryScroll,
    required this.hostableScroll,
    required this.onHostedScroll,
    required this.onAccessoryViewport,
    required this.isolatedAccessoryEnvironment,
    required this.accessoryClearance,
    required this.legacyAccessory,
    required this.legacyUnderlap,
    super.child,
  });

  final List<NavigationDestination> destinations;
  final IOSNavigationBarCustomization? customization;
  final IOSNavigationBarAppearance? standardAppearance;
  final bool persistentSearch;
  final bool hasSearch;
  final IOSNavigationBarBadgeAppearance? badgeAppearance;
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;
  final bool rightToLeft;
  final double bottomInset;
  final NavigationBarThemeData style;
  final bool usesTopChrome;
  final ValueChanged<double>? onNativeTop;
  final ValueChanged<EdgeInsets?>? onNativeObstruction;
  final IOSTabPresentation? mode;
  final IOSTabBarMinimizeBehavior? minimizeBehavior;
  final int? prominentDestinationIndex;
  final NativeNodeId? Function()? primaryScroll;
  final NativeNodeId? Function()? hostableScroll;
  final ValueChanged<NativeNodeId?>? onHostedScroll;
  final void Function(
    IOSTabAccessoryPlacement,
    NativeEnvironmentSnapshot,
    double,
  )?
  onAccessoryViewport;
  final NativeEnvironmentSnapshot? isolatedAccessoryEnvironment;
  final double accessoryClearance;
  final bool legacyAccessory;
  final bool legacyUnderlap;

  @override
  NativeViewType get viewType => const NativeViewType('NavigationBar');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final element = context! as _StandaloneNavigationBarElement;
    final artwork = _navigationArtworkAssociation(element.child);
    return {
      if (artwork != null) 'navigationArtwork': NativeValue.string(artwork),
      'navigationBar': NativeValue.string(
        element.configuration(includeNativeAssociations: true),
      ),
      if (element.root.measurementContext?.platform == 2 && bottomInset != 0)
        'navigationBarBottomInset': NativeValue.double(bottomInset),
      ...nativeThemeProperties(
        element,
        element.root.measurementContext,
        accentOverride: element.root.measurementContext?.platform == 1
            ? NavigationBarTheme.of(element).ios?.selectedItemColor
            : null,
      ),
    };
  }

  @override
  Map<String, Function> get callbacks => {
    'tabIntent': _intent,
    if (onNativeTop != null) 'tabChrome': _chrome,
    if (onNativeObstruction != null) 'tabObstruction': _obstruction,
  };

  void _obstruction(Object? payload) {
    if (payload is! Uint8List ||
        payload.length != 36 ||
        payload[0] != 1 ||
        payload[1] > 1 ||
        payload[2] != 0 ||
        payload[3] != 0) {
      throw const FormatException('Invalid native tab obstruction header.');
    }
    final bytes = ByteData.sublistView(payload);
    final values = [
      for (var offset = 4; offset < 36; offset += 8)
        bytes.getFloat64(offset, Endian.little),
    ];
    final compact = payload[1] == 0;
    if (values.any((value) => !value.isFinite || value < 0) ||
        compact && values.any((value) => value != 0)) {
      throw const FormatException('Invalid native tab obstruction distances.');
    }
    onNativeObstruction?.call(
      compact
          ? null
          : EdgeInsets.fromLTRB(values[0], values[1], values[2], values[3]),
    );
  }

  void _chrome(Object? payload) {
    if (payload is! Uint8List || payload.length != 8) {
      throw ArgumentError('Invalid native tab chrome geometry.');
    }
    final top = ByteData.sublistView(payload).getFloat64(0, Endian.little);
    if (!top.isFinite || (top < 0 && top != -1)) {
      throw ArgumentError('Invalid native tab chrome position.');
    }
    onNativeTop?.call(top);
  }

  void _intent(Object? payload) {
    if (payload is! Uint8List || payload.length != 1) {
      throw ArgumentError('Invalid native tab destination.');
    }
    final index = payload.single;
    RangeError.checkValidIndex(index, destinations);
    if (destinations[index].enabled) onDestinationSelected?.call(index);
  }

  @override
  NativeControlElement createElement() => _StandaloneNavigationBarElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _StandaloneNavigationBarLayout();

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final element = context as _StandaloneNavigationBarElement;
    (node as _StandaloneNavigationBarLayout).configure(
      root.measurementService ??
          (throw StateError('NavigationBar needs native measurement.')),
      element.configuration(),
      root.textScaleFactor,
      bottomInset,
      root.measurementContext?.platform == 2 ? style.height : null,
      usesTopChrome,
      accessoryClearance,
    );
  }
}

class _StandaloneNavigationBarElement extends NativeControlElement {
  _StandaloneNavigationBarElement(super.widget);

  NativeControlElement? get _accessory {
    final group = child;
    if (group is! MultiChildLayoutElement) return null;
    final candidate = group.children.lastOrNull;
    return candidate is NativeControlElement && candidate.isPresentationRoot
        ? candidate
        : null;
  }

  @override
  void update(covariant _StandaloneNavigationBar newWidget) {
    final hadAccessory =
        (control as _StandaloneNavigationBar).onAccessoryViewport != null;
    final hadHosting =
        (control as _StandaloneNavigationBar).hostableScroll != null;
    final previousArtwork = _navigationArtworkAssociation(child);
    super.update(newWidget);
    if (previousArtwork != _navigationArtworkAssociation(child)) {
      root.markPropertyChanged(nativeId);
    }
    if (hadAccessory != (newWidget.onAccessoryViewport != null)) {
      root.markPropertyChanged(nativeId);
      root.markEventsChanged(nativeId);
    }
    if (hadHosting != (newWidget.hostableScroll != null)) {
      root.markPropertyChanged(nativeId);
      root.markEventsChanged(nativeId);
      if (hadHosting) newWidget.onHostedScroll?.call(null);
    }
  }

  @override
  Map<String, Function> get callbacks => {
    ...super.callbacks,
    if ((control as _StandaloneNavigationBar).onAccessoryViewport != null)
      'tabAccessoryViewport': _acceptAccessoryViewport,
    if ((control as _StandaloneNavigationBar).hostableScroll != null)
      'tabHostedScroll': _acceptHostedScroll,
  };

  void _acceptHostedScroll(Object? payload) {
    if (payload is! Uint8List || payload.lengthInBytes != 8) {
      throw ArgumentError('Invalid standalone hosted scroll acknowledgement.');
    }
    final bar = control as _StandaloneNavigationBar;
    if (bar.hostableScroll == null) return;
    final value = ByteData.sublistView(payload).getUint64(0, Endian.little);
    if (value == 0) {
      bar.onHostedScroll?.call(null);
    } else if (bar.hostableScroll?.call()?.value == value) {
      bar.onHostedScroll?.call(NativeNodeId(value));
    }
  }

  void _acceptAccessoryViewport(Object? payload) {
    final callback = (control as _StandaloneNavigationBar).onAccessoryViewport;
    if (callback == null) return;
    if (payload
            is! ({
              int placement,
              int rootId,
              NativeEnvironmentSnapshot environment,
              double restingClearance,
            }) ||
        !payload.restingClearance.isFinite ||
        payload.restingClearance < 0) {
      throw ArgumentError('Invalid standalone bottom accessory viewport.');
    }
    final accessory = _accessory;
    if (accessory == null || payload.rootId != accessory.nativeId.value) return;
    callback(
      _accessoryPlacement(payload.placement),
      payload.environment,
      payload.restingClearance,
    );
    root.didAttachNativePresentationRoot(accessory.nativeId);
  }

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
    root.markPropertyChanged(nativeId);
  }

  String configuration({bool includeNativeAssociations = false}) {
    final bar = control as _StandaloneNavigationBar;
    var options = _navigationBarOptions(
      bar.destinations,
      bar.style,
      root.measurementContext,
      owner: this,
      direction: bar.rightToLeft ? TextDirection.rtl : TextDirection.ltr,
      iosBadgeAppearance: bar.badgeAppearance,
      iosStandardAppearance: bar.standardAppearance,
    );
    final minimize = bar.minimizeBehavior;
    final mode = bar.mode;
    final prominence = bar.prominentDestinationIndex;
    final accessory =
        includeNativeAssociations && bar.onAccessoryViewport != null
        ? _accessory?.nativeId.value
        : null;
    if (minimize != null ||
        mode != null ||
        prominence != null ||
        accessory != null ||
        bar.persistentSearch) {
      final scroll = includeNativeAssociations && minimize != null
          ? bar.primaryScroll?.call()
          : null;
      var version = mode == null ? 3 : 4;
      if (prominence != null) version = 6;
      if (accessory != null) {
        version = bar.legacyUnderlap ? 13 : (bar.legacyAccessory ? 12 : 10);
      }
      final hostsScroll =
          scroll != null && bar.hostableScroll?.call() == scroll;
      if (hostsScroll) version = 11;
      final customization = bar.customization;
      final extendedCustomization =
          customization?._hasExtendedPlacements == true &&
          (root.measurementContext?.navigationBarOptionsVersion ?? 0) >= 16;
      if (customization != null) version = extendedCustomization ? 16 : 14;
      options = {
        ...?options,
        'version': bar.persistentSearch
            ? 18
            : options?.containsKey('iosBarAppearance') == true
            ? 17
            : (version < 16 &&
                      options?.containsKey('iosBadgeAppearance') == true
                  ? 15
                  : version),
        if (bar.persistentSearch) 'iosAutomaticallyActivatesSearch': false,
        if (mode != null) 'iosMode': mode.name,
        if (minimize != null) 'iosMinimizeBehavior': minimize.name,
        'iosProminentDestinationIndex': ?prominence,
        if (scroll != null) 'iosPrimaryScroll': scroll.value,
        'iosBottomAccessoryRoot': ?accessory,
        if (hostsScroll) 'iosHostedPrimaryScroll': true,
        if (customization != null)
          'iosCustomization': customization._wire(
            extended: extendedCustomization,
          ),
      };
    }
    return jsonEncode([
      bar.selectedIndex,
      bar.onDestinationSelected != null,
      bar.rightToLeft,
      [
        for (final item in bar.destinations)
          _navigationDestinationProperties(
            item,
            this,
            standalone: true,
            nativeSearch: bar.hasSearch && item._search != null,
          ),
      ],
      ?options,
    ]);
  }
}

/// Resolves the retained direct footer association without rebuilding or
/// re-reading application dependencies inside native layout.
NativeControlElement? standaloneAccessoryLayoutRoot(
  NativeHostElement? footer,
  NativeNodeId rootId,
  NativeEnvironmentSnapshot offered,
) {
  if (footer is! _StandaloneNavigationBarElement || !footer.isActive) {
    return null;
  }
  final root = footer._accessory;
  final configuration = footer.control as _StandaloneNavigationBar;
  final prior = configuration.isolatedAccessoryEnvironment;
  if (root == null ||
      !root.isActive ||
      root.nativeId != rootId ||
      configuration.onAccessoryViewport == null ||
      prior == null ||
      prior.textDirection != offered.textDirection ||
      prior.orientation != offered.orientation) {
    return null;
  }

  final oldMedia = snapshotToMediaQueryData(prior);
  final newMedia = snapshotToMediaQueryData(offered);
  // This width-only path requires the route MediaQuery around the authored
  // subtree. The private allocation's keyboard intersection can disappear
  // during Close without changing any of that subtree's layout inputs.
  if (oldMedia.size.height != newMedia.size.height ||
      oldMedia.copyWith(size: newMedia.size, viewInsets: newMedia.viewInsets) !=
          newMedia) {
    return null;
  }
  return root;
}

class _StandaloneNavigationBarLayout extends SingleChildLayoutNode {
  late IntrinsicMeasurementService _service;
  String? _configuration;
  double? _textScaleFactor;
  double _bottomInset = 0;
  double? _preferredHeight;
  bool _usesTopChrome = false;
  double _accessoryClearance = 0;

  void configure(
    IntrinsicMeasurementService service,
    String configuration,
    double textScaleFactor,
    double bottomInset,
    double? preferredHeight,
    bool usesTopChrome,
    double accessoryClearance,
  ) {
    if (_configuration == configuration &&
        _textScaleFactor == textScaleFactor &&
        _bottomInset == bottomInset &&
        _preferredHeight == preferredHeight &&
        _usesTopChrome == usesTopChrome &&
        _accessoryClearance == accessoryClearance &&
        identical(_service, service)) {
      return;
    }
    _service = service;
    _configuration = configuration;
    _textScaleFactor = textScaleFactor;
    _bottomInset = bottomInset;
    _preferredHeight = preferredHeight;
    _usesTopChrome = usesTopChrome;
    _accessoryClearance = accessoryClearance;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final bounds = constraints!;
    final width = bounds.maxWidth;
    if (!width.isFinite) {
      throw StateError('NavigationBar needs a finite width.');
    }
    final height = width == 0 || _usesTopChrome
        ? 0.0
        : _service.measureNavigationBar(
            width: width,
            maxHeight: math.max(0, bounds.maxHeight - _bottomInset),
            configuration: _configuration!,
          );
    final contentHeight = width == 0
        ? 0.0
        : math.max(
            math.max(height, _preferredHeight ?? 0),
            _accessoryClearance,
          );
    size = bounds.constrain(Size(width, contentHeight + _bottomInset));
    child?.layout(BoxConstraints.tight(size));
  }
}

/// Preferred UIKit presentation for the destinations in a [NavigationBar].
enum IOSTabPresentation {
  /// Lets UIKit choose a presentation for the available window.
  automatic,

  /// Requests a tab bar. UIKit determines its placement in the window.
  tabBar,

  /// Offers a sidebar in eligible iPad windows and tabs in compact layouts.
  tabSidebar,
}

/// How UIKit responds to scrolling in a tab on iOS 26 and later.
enum IOSTabBarMinimizeBehavior {
  /// Uses UIKit's minimization policy for the current presentation.
  automatic,

  /// Keeps the bar expanded while scrolling.
  never,

  /// Requests minimization when scrolling down in the active content.
  onScrollDown,

  /// Requests minimization when scrolling up, useful for bottom-anchored lists.
  onScrollUp,
}

/// Configures the native iOS tab presentation through [NavigationBar.ios].
///
/// A standalone bar keeps the app's body, including an [IndexedStack].
/// A paired [NavigationShell] retains a navigation stack for each branch.
/// Android uses its ordinary Material bar for either composition.
final class IOSNavigationBarOptions {
  /// Creates a declaration with independently optional presentation policies.
  const IOSNavigationBarOptions({
    this.mode,
    this.minimizeBehavior,
    this.prominentDestinationIndex,
    this.automaticallyActivatesSearch,
    this.bottomAccessory,
    this.sidebarGroup,
    this.customization,
    this.badgeAppearance,
    this.standardAppearance,
    this.scrollEdgeAppearance,
  });

  /// Preferred tab or sidebar presentation. Omit to keep the platform default.
  ///
  /// Paired shells can request a sidebar from iOS 18. Standalone bars use the
  /// controller-backed presentation from iOS 26. On earlier standalone hosts,
  /// all three values preserve the flat selector and its destinations.
  final IOSTabPresentation? mode;

  /// Scroll behavior for a native tab bar that supports minimization.
  ///
  /// From iOS 26, a standalone bar can observe the first eligible outer
  /// vertical scroll in the visible body. Earlier iOS keeps the bar expanded.
  /// Omission preserves the platform behavior for the chosen composition.
  final IOSTabBarMinimizeBehavior? minimizeBehavior;

  /// An ordinary index in [NavigationBar.destinations].
  ///
  /// On iOS 27 and later UIKit can emphasize the indexed tab. Null restores
  /// UIKit's default, including automatic emphasis for an eligible Search tab.
  /// Earlier iOS and Android keep the destination as an ordinary tab.
  /// Use a direct Scaffold footer. The applicable iOS host capability is
  /// version 5 for a paired [NavigationShell], or version 6 for standalone use.
  final int? prominentDestinationIndex;

  /// Whether the final [NavigationDestination.search] opens its editor when
  /// selected on iOS 26 and later. Defaults to true.
  ///
  /// False selects the authored Search browse content in a direct Scaffold.
  /// Its attached [AppBarSearchController] can open the editor while the
  /// browse destination is selected. Dismissal stays on that destination.
  /// Earlier iOS and Android use the ordinary destination. A standalone
  /// footer with an earlier host also uses its authored Search entry.
  final bool? automaticallyActivatesSearch;

  /// Content of one retained bottom accessory in a direct Scaffold footer.
  /// On iOS 26+, UIKit supplies regular or inline placement with host version
  /// 8 for a paired shell or 10 standalone. On iOS 15–18 with host version 12,
  /// the builder receives regular placement in a 52-point strip above the
  /// visible stock bottom tab bar. A top bar or sidebar has no bottom slot.
  ///
  /// The builder retains compatible state as UIKit changes placement. Use
  /// ordinary display widgets and native buttons. Keep essential actions
  /// reachable in the app body on iOS, Android and earlier hosts.
  final Widget Function(
    BuildContext context,
    IOSTabAccessoryPlacement placement,
  )?
  bottomAccessory;

  /// One route-first branch presented as a group in an eligible paired iPad
  /// sidebar. Use with [IOSTabPresentation.tabSidebar].
  ///
  /// Requires iPadOS 27 and paired host capability 9. Compact and fallback
  /// presentations keep the ordinary destination. Include links to essential
  /// section routes in the branch's ordinary landing page.
  final IOSNavigationSidebarGroup? sidebarGroup;

  /// Native sidebar editing and persistence on regular iPadOS 27 and later.
  ///
  /// Use with [IOSTabPresentation.tabSidebar] and iOS host capability 14.
  /// Older hosts and other platforms keep their ordinary destinations.
  final IOSNavigationBarCustomization? customization;

  /// Explicit paint for a strip backed by presented UIKit tab bar items.
  /// This includes the ordinary automatic standalone iPhone strip on iOS 27
  /// and later when UIKit presents the matching pane items. Search, the
  /// sidebar and paired modern tabs keep their native badge paint.
  final IOSNavigationBarBadgeAppearance? badgeAppearance;

  /// Explicit paint for a visible bottom UIKit tab bar on iOS 18.
  final IOSNavigationBarAppearance? standardAppearance;

  /// Explicit scroll-edge paint for a controller-backed bottom bar on iOS 18.
  final IOSNavigationBarAppearance? scrollEdgeAppearance;
}

/// UIKit placement for an ordinary customizable tab.
enum IOSTabCustomizationPlacement {
  automatic,
  fixed,
  movable,
  optional,

  /// UIKit keeps this tab at the trailing end of the regular iPad tab bar.
  pinned,

  /// Reachable in the regular iPad sidebar and the ordinary compact tab bar.
  sidebarOnly;

  bool get _requiresExtendedCustomization =>
      this == pinned || this == sidebarOnly;
}

/// An app-scoped customization namespace for one mounted tab controller.
///
/// Use an ID unique to the logical bar in the app, stable across launches.
/// Keep destination IDs and customization defaults stable while mounted.
/// The system owns Edit, Reset and persistence. Destination indices always
/// refer to the authored order.
final class IOSNavigationBarCustomization {
  IOSNavigationBarCustomization({
    required this.id,
    required List<IOSTabCustomization> destinations,
    this.reorderGroup = false,
  }) : destinations = List.unmodifiable(destinations);

  final String id;

  /// Ordinary destinations in authored order, excluding the Search role.
  final List<IOSTabCustomization> destinations;

  /// Allows native editing to reorder the existing paired group's sections.
  final bool reorderGroup;

  bool get _hasExtendedPlacements =>
      destinations.any((tab) => tab.placement._requiresExtendedCustomization);

  Map<String, Object> _wire({
    required bool extended,
    List<IOSNavigationSidebarSection>? sectionVisibility,
  }) => {
    'id': id,
    'destinations': [
      for (final tab in destinations)
        [
          tab.id,
          !extended && tab.placement._requiresExtendedCustomization
              ? IOSTabCustomizationPlacement.automatic.name
              : tab.placement.name,
          tab.allowsHiding,
          tab.hiddenByDefault,
        ],
    ],
    if (reorderGroup) 'reorderGroup': true,
    if (sectionVisibility != null)
      'sectionVisibility': [
        for (final section in sectionVisibility)
          [section.allowsHiding, section.hiddenByDefault],
      ],
  };
}

/// A stable persistent identity and native defaults for one ordinary tab.
final class IOSTabCustomization {
  const IOSTabCustomization({
    required this.id,
    this.placement = IOSTabCustomizationPlacement.automatic,
    this.allowsHiding = false,
    this.hiddenByDefault = false,
  });

  /// Keep this ID across relaunch, translation, and visual reordering.
  final String id;
  final IOSTabCustomizationPlacement placement;
  final bool allowsHiding;
  final bool hiddenByDefault;
}

bool _supportsIOSNavigationCustomization(
  ConfiguredButtonMeasurementContext? host,
) =>
    host?.platform == 1 &&
    (host?.osMajorVersion ?? 0) >= 27 &&
    (host?.navigationBarOptionsVersion ?? 0) >= 14;

/// A single grouped destination using the paired shell's existing branch.
final class IOSNavigationSidebarGroup {
  const IOSNavigationSidebarGroup({
    required this.destinationIndex,
    required this.sections,
    this.shouldSelectSection,
  });

  /// The ordinary route-first branch index. The destination supplies its title,
  /// icon, enablement and compact representation.
  final int destinationIndex;

  /// Ordered sections. The first identifies the branch's landing page. Each
  /// subsequent location identifies a distinct concrete child page.
  /// Keep the section locations and their order stable while mounted.
  final List<IOSNavigationSidebarSection> sections;

  /// Allows a user tap on a native sidebar row before changing route or
  /// destination. Defaults to allowing the intent. Programmatic navigation
  /// and Back do not invoke this callback.
  final bool Function(IOSNavigationSidebarSection section)? shouldSelectSection;
}

/// One native sidebar row that opens a page in the existing branch Navigator.
final class IOSNavigationSidebarSection {
  const IOSNavigationSidebarSection({
    required this.location,
    required this.label,
    required this.symbol,
    this.allowsHiding = false,
    this.hiddenByDefault = false,
  });

  /// Absolute concrete path, without a query or fragment.
  final String location;

  /// The visible and accessible native row label.
  final String label;

  /// Native glyph for the row.
  final SFSymbol symbol;

  /// Allows UIKit to hide this row during native sidebar editing.
  ///
  /// Requires a paired iPad sidebar group, a customization namespace and
  /// host capability 16. The first section must remain visible.
  final bool allowsHiding;

  /// The row starts hidden on a fresh customization and after native Reset.
  /// Requires [allowsHiding]. Programmatic routes remain reachable.
  final bool hiddenByDefault;

  bool get _requestsVisibility => allowsHiding || hiddenByDefault;
}

/// The current UIKit allocation of a tab bar's hosted bottom accessory.
enum IOSTabAccessoryPlacement { regular, inline }

IOSTabAccessoryPlacement _accessoryPlacement(int value) => switch (value) {
  1 => IOSTabAccessoryPlacement.regular,
  2 => IOSTabAccessoryPlacement.inline,
  _ => throw ArgumentError('Invalid native bottom accessory placement.'),
};

/// A shell body supplied by a mounted branch configuration.
class NavigationShell extends StatelessWidget {
  const NavigationShell._(this._owner);

  /// Creates two through five retained branches and supplies a shell to builder.
  /// Put that shell directly in Scaffold.body with a direct NavigationBar whose
  /// selectedIndex is shell.currentIndex. An outer Scaffold.appBar stays above
  /// the active branch's own appBar, when present, and is retained across tabs.
  /// Mounted branch count, order, keys and
  /// route-first/body form cannot change; remount for a different configuration.
  /// Supply iOS presentation policies on the paired [NavigationBar.ios].
  static Widget builder({
    Key? key,
    required List<NavigationBranch> branches,
    required Widget Function(BuildContext context, NavigationShell shell)
    builder,
  }) {
    if (branches.length < 2 || branches.length > 5) {
      throw ArgumentError('A shell requires two to five branches.');
    }
    final retainedBranches = [for (final branch in branches) branch._resolve()];
    if (retainedBranches.map((branch) => branch.key).toSet().length !=
        retainedBranches.length) {
      throw ArgumentError('A shell requires two to five distinct branch keys.');
    }
    return _ShellConfiguration(
      key: key,
      branches: retainedBranches,
      builder: builder,
    );
  }

  final _ShellState _owner;

  /// Current branch index, initially 0. Use it as the paired bar's selectedIndex.
  int get currentIndex => _owner._selected;

  /// Selects a retained branch without resetting its route stack. The same index
  /// is a no-op; an out-of-range index throws while mounted. This method has no
  /// pop-to-root-on-reselect behavior.
  void goBranch(int index) => _owner._select(index);

  @override
  Widget build(BuildContext context) {
    throw StateError(
      'NavigationShell requires a direct NavigationBar in Scaffold.',
    );
  }
}

/// Resolves the two directly declared Scaffold roles without invoking or
/// introspecting an application's button callback.
({Widget body, bool ownsKeyboard})? pairNavigationShell(
  BuildContext context,
  Widget? body,
  Widget? footer,
) {
  if (body is! NavigationShell) return null;
  if (footer is! NavigationBar) {
    throw StateError('A NavigationShell body requires a NavigationBar.');
  }
  final owner = body._owner;
  if (!owner.mounted) {
    throw StateError(
      'This NavigationShell is no longer mounted. Use the shell supplied by '
      'the current NavigationShell.builder.',
    );
  }
  final destinationCount = footer.destinations.length;
  final branchCount = owner.widget.branches.length;
  if (destinationCount != branchCount) {
    throw StateError(
      'NavigationBar has $destinationCount destinations and NavigationShell '
      'has $branchCount branches. Supply one destination per branch.',
    );
  }
  if (footer.selectedIndex != body.currentIndex) {
    throw StateError(
      'NavigationBar.selectedIndex is ${footer.selectedIndex} and '
      'NavigationShell.currentIndex is ${body.currentIndex}. '
      'Use selectedIndex: shell.currentIndex.',
    );
  }
  final platform = _tabMeasurementContext(context);
  final candidate = footer.destinations.last;
  final search =
      platform?.platform == 1 &&
          (platform?.osMajorVersion ?? 0) >= 26 &&
          candidate is NavigationDestination
      ? candidate._search
      : null;
  return (
    body: _PairedNavigationShell(
      key: ValueKey(owner),
      owner: owner,
      bar: footer,
      search: search,
    ),
    ownsKeyboard:
        search != null &&
        footer.selectedIndex == footer.destinations.length - 1,
  );
}

class _ShellConfiguration extends StatefulWidget {
  const _ShellConfiguration({
    super.key,
    required this.branches,
    required this.builder,
  });

  final List<_ResolvedBranch> branches;
  final Widget Function(BuildContext context, NavigationShell shell) builder;

  @override
  State<_ShellConfiguration> createState() => _ShellState();
}

class _ShellState extends State<_ShellConfiguration> {
  int _selected = 0;
  _PairedNavigationShellState? _mountedPair;

  void _select(int index) {
    if (!mounted) return;
    RangeError.checkValidIndex(index, widget.branches, 'index');
    if (index != _selected) {
      _mountedPair?._pendingSection = null;
      setState(() => _selected = index);
    }
  }

  @override
  void didUpdateWidget(_ShellConfiguration oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.branches;
    final next = widget.branches;
    if (old.length != next.length) {
      throw UnsupportedError(
        'Changing a mounted navigation shell branch list.',
      );
    }
    for (var index = 0; index < old.length; index++) {
      if (old[index].key != next[index].key ||
          old[index].routeFirst != next[index].routeFirst) {
        throw UnsupportedError(
          'Changing a mounted navigation shell branch identity, form, or order.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, NavigationShell._(this));
  }
}

class _PairedNavigationShell extends StatefulWidget {
  const _PairedNavigationShell({
    super.key,
    required this.owner,
    required this.bar,
    required this.search,
  });

  final _ShellState owner;
  final NavigationBar bar;
  final AppBarSearch? search;

  @override
  State<_PairedNavigationShell> createState() => _PairedNavigationShellState();
}

class _PairedNavigationShellState extends State<_PairedNavigationShell> {
  final _viewports = <int, NativeEnvironmentSnapshot>{};
  final _legacyClearances = <int, double>{};
  final _measuredPanes = <int>{};
  final _attempts = <int, ({int serial, Key navigatorKey})>{};
  final _verified = <int>{};
  final _recoveries = <int, TabMountRecovery>{};
  final _retryable = <int>{};
  List<Uri>? _sidebarLocations;
  int? _sidebarDestination;
  int? _selectedSection;
  String? _pendingSection;
  Future<void> Function(String)? _goSidebarPath;
  bool _didResolveSidebar = false;
  bool _sidebarIsProjected = false;

  ({IOSTabAccessoryPlacement placement, NativeEnvironmentSnapshot environment})?
  _accessoryViewport;
  _TabAccessoryContent? _accessoryContent;
  int _nextAttempt = 0;
  int? _lastVerified;

  @override
  void initState() {
    super.initState();
    final owner = widget.owner;
    if (owner._mountedPair != null) {
      throw StateError('This NavigationShell already has a paired Scaffold.');
    }
    if (!(context as Element).isActiveDescendantOf(owner.context as Element)) {
      throw StateError(
        'The paired Scaffold must be built inside its NavigationShell.builder.',
      );
    }
    owner._mountedPair = this;
  }

  @override
  void dispose() {
    if (identical(widget.owner._mountedPair, this)) {
      widget.owner._mountedPair = null;
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(_PairedNavigationShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bar.ios?.bottomAccessory == null) {
      _accessoryViewport = null;
      _legacyClearances.clear();
    }
  }

  void _updateAccessoryViewport(
    IOSTabAccessoryPlacement placement,
    NativeEnvironmentSnapshot environment,
  ) {
    final viewport = (placement: placement, environment: environment);
    if (_accessoryViewport == viewport) return;
    setState(() => _accessoryViewport = viewport);
  }

  void _viewport(
    int index,
    NativeEnvironmentSnapshot environment,
    double clearance,
  ) {
    if (_verified.contains(index)) _lastVerified = index;
    final retry = _retryable.remove(index);
    if (!retry &&
        _viewports[index] == environment &&
        (_legacyClearances[index] ?? 0) == clearance) {
      return;
    }
    setState(() {
      if (retry) {
        _recoveries.remove(index);
        _attempts.remove(index);
      }
      _viewports[index] = environment;
      _legacyClearances[index] = clearance;
    });
  }

  void _viewportCommitted(int index) {
    if (!mounted || widget.owner._selected != index) return;
    if (_measuredPanes.contains(index)) return;
    setState(() => _measuredPanes.add(index));
  }

  bool _initialFailure(int index, ({int serial, Key navigatorKey}) attempt) {
    if (!mounted || _attempts[index] != attempt) return true;
    if (_recoveries.containsKey(index)) return true;
    if (index == _sidebarDestination) {
      _pendingSection = null;
      _goSidebarPath = null;
    }
    final restore = _lastVerified;
    if (restore == null) return false;
    scheduleMicrotask(() {
      if (!mounted ||
          _attempts[index] != attempt ||
          _recoveries.containsKey(index)) {
        return;
      }
      setState(() {
        _recoveries[index] = TabMountRecovery(
          key: _TabAttemptKey(_nextAttempt++),
          failedNavigatorKey: attempt.navigatorKey,
          onPublished: () {
            if (!mounted || _attempts[index] != attempt) return;
            _retryable.add(index);
            if (widget.owner._selected == index) widget.owner._select(restore);
          },
        );
      });
    });
    return true;
  }

  void _intent(Object? payload) {
    if (payload is! Uint8List || payload.length != 1) {
      throw ArgumentError('Invalid native tab destination.');
    }
    final index = payload.single;
    RangeError.checkValidIndex(index, widget.owner.widget.branches);
    _pendingSection = null;
    if ((widget.bar.destinations[index] as NavigationDestination).enabled) {
      widget.bar.onDestinationSelected?.call(index);
    }
  }

  List<Uri>? _resolveSidebarLocations(
    List<_ResolvedBranch> branches,
    List<NavigationDestination> destinations,
  ) {
    final ios = widget.bar.ios;
    final group = ios?.sidebarGroup;
    List<Uri>? locations;
    if (group != null) {
      final index = group.destinationIndex;
      RangeError.checkValidIndex(index, branches, 'destinationIndex');
      final branch = branches[index];
      if (ios?.mode != IOSTabPresentation.tabSidebar ||
          destinations[index]._search != null ||
          !branch.routeFirst ||
          group.sections.length < 2 ||
          group.sections.length > 256 ||
          group.sections.any((section) => section.label.trim().isEmpty)) {
        throw ArgumentError(
          'A sidebar group requires tabSidebar mode, an ordinary route-first '
          'destination and 2 to 256 labelled sections.',
        );
      }
      locations = validatePairedSidebarLocations(
        (branch.body as Navigator).router! as Router,
        [for (final section in group.sections) section.location],
      );
    }
    final oldLocations = _sidebarLocations;
    if (_didResolveSidebar &&
        (_sidebarDestination != group?.destinationIndex ||
            oldLocations?.length != locations?.length ||
            (locations != null &&
                locations.indexed.any(
                  (item) => item.$2 != oldLocations![item.$1],
                )))) {
      throw UnsupportedError('Changing a mounted sidebar group identity.');
    }
    _sidebarLocations = locations;
    _sidebarDestination = group?.destinationIndex;
    _didResolveSidebar = true;
    return locations;
  }

  void _sectionIntent(Object? payload) {
    if (payload is! Uint8List || payload.length != 2) {
      throw ArgumentError('Invalid native tab section intent.');
    }
    final group = widget.bar.ios?.sidebarGroup;
    if (!_sidebarIsProjected ||
        group == null ||
        payload[0] != group.destinationIndex) {
      return;
    }
    final index = group.destinationIndex;
    final sectionIndex = payload[1];
    RangeError.checkValidIndex(sectionIndex, group.sections, 'sectionIndex');
    final selectBranch = widget.bar.onDestinationSelected;
    if (!(widget.bar.destinations[index] as NavigationDestination).enabled ||
        selectBranch == null) {
      return;
    }

    final section = group.sections[sectionIndex];
    if (group.shouldSelectSection?.call(section) == false || !mounted) return;
    final owner = widget.owner;
    if (owner._selected != index) {
      selectBranch(index);
      if (!mounted || owner._selected != index) return;
    }
    _pendingSection = _sidebarLocations![sectionIndex].toString();
    _openPendingSection();
  }

  void _sidebarPageCommitted(
    Future<void> Function(String) goPath,
    Uri? location,
  ) {
    _goSidebarPath = goPath;
    final selected = _sidebarLocations!.indexWhere(
      (path) => path.path == location?.path,
    );
    final section = selected < 0 ? null : selected;
    if (section != _selectedSection) setState(() => _selectedSection = section);
  }

  void _openPendingSection() {
    if (!mounted || widget.owner._selected != _sidebarDestination) return;
    final path = _pendingSection;
    final goPath = _goSidebarPath;
    if (path == null || goPath == null) return;
    _pendingSection = null;
    unawaited(_navigateToSection(goPath, path));
  }

  Future<void> _navigateToSection(
    Future<void> Function(String) goPath,
    String path,
  ) async {
    try {
      await goPath(path);
    } catch (error, stack) {
      if (error is NavigationFailure &&
          error.message == 'Router intent was superseded') {
        return;
      }
      if (!isReportedNavigationFailure(error)) {
        reportFrameworkError('sidebar section navigation', error, stack);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final configuration = widget.owner.widget;
    final branches = configuration.branches;
    final destinations = widget.bar._validatedDestinations();
    final nativeSearch = widget.search;
    final host = _tabMeasurementContext(context);
    final sidebarLocations = _resolveSidebarLocations(branches, destinations);
    _sidebarIsProjected =
        sidebarLocations != null &&
        host?.platform == 1 &&
        (host?.osMajorVersion ?? 0) >= 27 &&
        (host?.navigationBarOptionsVersion ?? 0) >= 9;
    final modernAccessory =
        host?.platform == 1 && (host?.osMajorVersion ?? 0) >= 26;
    final accessory = modernAccessory || _supportsLegacyAccessory(host)
        ? widget.bar.ios?.bottomAccessory
        : null;
    final legacyUnderlap = supportsLegacyTabAccessoryOverlap(host);
    if (accessory != null &&
        modernAccessory &&
        (host?.navigationBarOptionsVersion ?? 0) < 8) {
      throw UnsupportedError(
        'A paired bottom accessory requires iOS host capability 8.',
      );
    }
    final accessoryViewport = _accessoryViewport;
    final direction = Directionality.maybeOf(context);
    _accessoryContent = accessory == null || accessoryViewport == null
        ? null
        : _TabAccessoryContent.retaining(
            previous: _accessoryContent,
            declaration: widget.bar,
            builder: accessory,
            placement: accessoryViewport.placement,
          );
    final accessoryContent = _accessoryContent;
    final routeMedia = accessoryContent == null
        ? null
        : MediaQuery.maybeOf(context);

    final style = widget.bar._style(context);
    final artwork = _navigationArtworkRoots(
      destinations,
      widget.bar.selectedIndex,
      host,
      style,
      nativeSearch: nativeSearch != null,
    );

    return _NativeTabShell(
      destinations: destinations,
      selectedIndex: widget.bar.selectedIndex,
      onIntent: _intent,
      onSectionIntent: _sidebarIsProjected ? _sectionIntent : null,
      sidebarLocations: _sidebarIsProjected ? sidebarLocations : null,
      selectedSection: _selectedSection,
      onViewport: _viewport,
      onViewportCommitted: _viewportCommitted,
      onAccessoryViewport: accessory == null ? null : _updateAccessoryViewport,
      hasSearch: nativeSearch != null,
      ios: widget.bar.ios,
      style: style,
      direction: direction,

      child: DetachedPresentationChildren(
        children: [
          for (var index = 0; index < branches.length; index++)
            NativePresentationRoot(
              key: branches[index].key,
              environment: _viewports[index] == null
                  ? null
                  : snapshotToMediaQueryData(_viewports[index]!),
              textDirection: _viewports[index]?.textDirection == 0
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              content: _measuredPanes.contains(index)
                  ? _MountedTabBranch(
                      owner: this,
                      index: index,
                      branch: branches[index],
                      legacyAccessoryClearance: legacyUnderlap
                          ? _legacyClearances[index] ?? 0
                          : null,
                    )
                  : null,
            ),
          if (nativeSearch != null) PairedNavigationSearchControl(nativeSearch),

          ...artwork,

          if (accessory != null)
            NativePresentationRoot(
              key: const _TabAccessoryKey(),
              environment: accessoryViewport == null
                  ? null
                  : snapshotToMediaQueryData(accessoryViewport.environment),
              textDirection: direction ?? TextDirection.ltr,
              content: routeMedia == null || accessoryContent == null
                  ? accessoryContent
                  : MediaQuery(data: routeMedia, child: accessoryContent),
            ),
        ],
      ),
    );
  }
}

class _TabAccessoryContent extends StatelessWidget {
  const _TabAccessoryContent._(this.declaration, this.builder, this.placement);

  factory _TabAccessoryContent.retaining({
    required _TabAccessoryContent? previous,
    required NavigationBar declaration,
    required Widget Function(BuildContext, IOSTabAccessoryPlacement) builder,
    required IOSTabAccessoryPlacement placement,
  }) {
    // The surrounding presentation root always consumes the live bounds.
    // Reuse the app subtree for allocation-only updates while leaving its
    // inherited dependencies and local State on the normal rebuild path.
    if (previous != null &&
        identical(previous.declaration, declaration) &&
        previous.placement == placement) {
      return previous;
    }
    return _TabAccessoryContent._(declaration, builder, placement);
  }

  final NavigationBar declaration;
  final Widget Function(BuildContext, IOSTabAccessoryPlacement) builder;
  final IOSTabAccessoryPlacement placement;

  @override
  StatelessElement createElement() => _TabAccessoryContentElement(this);

  @override
  Widget build(BuildContext context) => builder(context, placement);
}

class _TabAccessoryKey extends ValueKey<int> {
  const _TabAccessoryKey() : super(0);
}

class _TabAccessoryContentElement extends StatelessElement {
  _TabAccessoryContentElement(_TabAccessoryContent super.widget);

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is Navigator) {
      throw UnsupportedError(
        'A bottom accessory supports display content and native buttons.',
      );
    }
    if (candidate is NativeControl) {
      final type = candidate.viewType;
      final isButton = const {
        'UIButton',
        'TextButton',
        'IconButton',
      }.contains(type.value);
      if (!isButton &&
          (!type.isPassiveContent ||
              candidate.callbacks.keys.any((event) => event != 'imageState'))) {
        throw UnsupportedError(
          'A bottom accessory supports display content and native buttons.',
        );
      }
    }
    return null;
  }
}

class _MountedTabBranch extends StatelessWidget {
  const _MountedTabBranch({
    required this.owner,
    required this.index,
    required this.branch,
    required this.legacyAccessoryClearance,
  });

  final _PairedNavigationShellState owner;
  final int index;
  final _ResolvedBranch branch;
  final double? legacyAccessoryClearance;

  @override
  Widget build(BuildContext context) {
    final child = branch.body;
    if (child is! Navigator || (child.router != null && !branch.routeFirst)) {
      final clearance = legacyAccessoryClearance;
      return clearance == null
          ? child
          : PairedLegacyAccessoryBody(clearance: clearance, child: child);
    }

    final attempt = owner._attempts.putIfAbsent(index, () {
      final serial = owner._nextAttempt++;
      return (
        serial: serial,
        navigatorKey: child.key ?? _TabAttemptKey(serial),
      );
    });

    return NavigationBranchActivity(
      navigatorKey: attempt.navigatorKey,
      legacyAccessoryClearance: legacyAccessoryClearance,
      onReady: () {
        if (!owner.mounted || owner._attempts[index] != attempt) return;
        owner._verified.add(index);
        if (owner.widget.owner._selected == index) owner._lastVerified = index;
        if (owner._sidebarIsProjected && owner._sidebarDestination == index) {
          scheduleMicrotask(owner._openPendingSection);
        }
      },
      onFailure: () => owner._initialFailure(index, attempt),
      onPageCommitted:
          owner._sidebarIsProjected && owner._sidebarDestination == index
          ? (goPath, location) {
              if (owner.mounted && owner._attempts[index] == attempt) {
                owner._sidebarPageCommitted(goPath, location);
              }
            }
          : null,

      child:
          owner._recoveries[index] ??
          Navigator(
            key: attempt.navigatorKey,
            initialRoute: child.initialRoute,
            onGenerateInitialRoutes: child.onGenerateInitialRoutes,
            router: child.router,
          ),
    );
  }
}

class _TabAttemptKey extends ValueKey<int> {
  const _TabAttemptKey(super.value);
}

/// A canonically published empty pane after the failed candidate is released.
/// The replacement uses the ordinary UIView role and the same measured slot.
class TabMountRecovery extends NativeControl {
  const TabMountRecovery({
    required super.key,
    required this.failedNavigatorKey,
    required this.onPublished,
  }) : super(child: const SizedBox.expand());

  final Key failedNavigatorKey;
  final void Function() onPublished;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _NativeTabShell extends NativeControl {
  const _NativeTabShell({
    required this.destinations,
    required this.selectedIndex,
    required this.onIntent,
    required this.onSectionIntent,
    required this.sidebarLocations,
    required this.selectedSection,
    required this.onViewport,
    required this.onViewportCommitted,
    required this.onAccessoryViewport,
    required this.hasSearch,
    required this.ios,
    required this.style,
    required this.direction,
    required super.child,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final void Function(Object?) onIntent;
  final void Function(Object?)? onSectionIntent;
  final List<Uri>? sidebarLocations;
  final int? selectedSection;
  final void Function(int, NativeEnvironmentSnapshot, double) onViewport;
  final void Function(int) onViewportCommitted;
  final void Function(IOSTabAccessoryPlacement, NativeEnvironmentSnapshot)?
  onAccessoryViewport;
  final bool hasSearch;
  final IOSNavigationBarOptions? ios;
  final NavigationBarThemeData style;
  final TextDirection? direction;

  @override
  NativeViewType get viewType => const NativeViewType('NavigationShell');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      (context! as _NativeTabShellElement)._resolvedProperties;

  @override
  Map<String, Function> get callbacks => {
    'tabIntent': onIntent,
    'tabSectionIntent': ?onSectionIntent,
  };

  @override
  NativeControlElement createElement() => _NativeTabShellElement(this);
}

class _NativeTabShellElement extends NativeControlElement {
  _NativeTabShellElement(super.widget);

  void Function()? _cancelViewportWait;

  @override
  Map<String, Function> get callbacks => {
    ...super.callbacks,
    'tabViewport': _acceptViewport,
    if ((control as _NativeTabShell).onAccessoryViewport != null)
      'tabAccessoryViewport': _acceptAccessoryViewport,
  };

  void _acceptAccessoryViewport(Object? payload) {
    final shell = control as _NativeTabShell;
    final callback = shell.onAccessoryViewport;
    if (callback == null) return;
    if (payload
        is! ({
          int placement,
          int rootId,
          NativeEnvironmentSnapshot environment,
        })) {
      throw ArgumentError('Invalid native bottom accessory viewport.');
    }
    final children = (child! as MultiChildLayoutElement).children;
    final accessory = children.last as NativeControlElement;
    if (payload.rootId != accessory.nativeId.value) return;
    callback(_accessoryPlacement(payload.placement), payload.environment);
    root.didAttachNativePresentationRoot(accessory.nativeId);
  }

  void _acceptViewport(Object? payload) {
    final shell = control as _NativeTabShell;
    final children = (child! as MultiChildLayoutElement).children;
    final expectsLegacyUnderlap =
        shell.onAccessoryViewport != null &&
        supportsLegacyTabAccessoryOverlap(root.measurementContext);
    final int index;
    final NativeEnvironmentSnapshot environment;
    final double clearance;
    switch (payload) {
      case (
        index: final int selected,
        accessoryRootId: final int accessoryRootId,
        restingClearance: final double resting,
        environment: final NativeEnvironmentSnapshot viewport,
      ):
        if (!expectsLegacyUnderlap ||
            (children.last as NativeControlElement).nativeId.value !=
                accessoryRootId) {
          return;
        }
        if (!resting.isFinite ||
            resting < 0 ||
            resting >= viewport.logicalHeight) {
          throw ArgumentError('Invalid native tab accessory clearance.');
        }
        (index, environment, clearance) = (selected, viewport, resting);
      case (
        index: final int selected,
        environment: final NativeEnvironmentSnapshot viewport,
      ):
        if (expectsLegacyUnderlap) return;
        (index, environment, clearance) = (selected, viewport, 0);
      default:
        throw ArgumentError(
          'Invalid native tab viewport: ${payload.runtimeType}.',
        );
    }
    RangeError.checkValidIndex(index, shell.destinations);
    if (index != shell.selectedIndex) return;

    shell.onViewport(index, environment, clearance);
    final pane = children[index] as NativeControlElement;
    root.didAttachNativePresentationRoot(pane.nativeId);
    if (root.measurementContext?.platform != 1) {
      shell.onViewportCommitted(index);
      return;
    }
    final size = snapshotToMediaQueryData(environment).size;
    _cancelViewportWait?.call();
    _cancelViewportWait = root.whenNativeNodeMounted(
      pane.nativeId,
      () => shell.onViewportCommitted(index),
      committedGeometry: (node) => node.dartFrame?.size == size,
    );
  }

  @override
  void unmount() {
    _cancelViewportWait?.call();
    super.unmount();
  }

  @override
  void update(covariant _NativeTabShell newWidget) {
    final previous = control as _NativeTabShell;
    if (supportsLegacyTabAccessoryOverlap(root.measurementContext) &&
        (previous.selectedIndex != newWidget.selectedIndex ||
            (previous.onAccessoryViewport == null) !=
                (newWidget.onAccessoryViewport == null))) {
      _cancelViewportWait?.call();
      _cancelViewportWait = null;
    }
    super.update(newWidget);
    root.markPropertyChanged(nativeId);
  }

  Map<String, NativeValue> get _resolvedProperties {
    final shell = control as _NativeTabShell;
    final children = (child! as MultiChildLayoutElement).children;
    final options = _navigationBarOptions(
      shell.destinations,
      shell.style,
      root.measurementContext,
      owner: this,
      paired: true,
      direction: shell.direction,
      ios: shell.ios,
      sidebarLocations: shell.sidebarLocations,
      selectedSection: shell.selectedSection,
      accessoryRootId: shell.onAccessoryViewport == null
          ? null
          : (children.last as NativeControlElement).nativeId.value,
    );
    final artwork = _navigationArtworkAssociation(child);
    return {
      if (artwork != null) 'navigationArtwork': NativeValue.string(artwork),
      ...nativeThemeProperties(
        this,
        root.measurementContext,
        accentOverride: root.measurementContext?.platform == 1
            ? NavigationBarTheme.of(this).ios?.selectedItemColor
            : null,
      ),
      'navigationShell': NativeValue.string(
        jsonEncode([
          shell.selectedIndex,
          [
            for (var index = 0; index < shell.destinations.length; index++)
              _destination(
                shell.destinations[index],
                children[index] as NativeControlElement,
              ),
          ],
          if (shell.hasSearch)
            (children[shell.destinations.length] as NativeControlElement)
                .nativeId
                .value,
          ?options,
        ]),
      ),
    };
  }

  List<Object?> _destination(
    NavigationDestination item,
    NativeControlElement pane,
  ) {
    return [
      pane.nativeId.value,
      ..._navigationDestinationProperties(
        item,
        this,
        nativeSearch:
            (control as _NativeTabShell).hasSearch && item._search != null,
      ),
    ];
  }
}

Map<String, Object>? _iosBarPaint(
  BuildContext? owner,
  IOSNavigationBarAppearance? appearance,
) {
  final colors = {
    'backgroundColor': ?appearance?.backgroundColor == null
        ? null
        : projectColorForHost(
            appearance!.backgroundColor!,
            owner,
          ).toColorRecord(),
    'separatorColor': ?appearance?.separatorColor == null
        ? null
        : projectColorForHost(
            appearance!.separatorColor!,
            owner,
          ).toColorRecord(),
  };
  return colors.isEmpty ? null : colors;
}

Map<String, Object>? _badgePaint(
  BuildContext? owner,
  NavigationBarBadgeAppearance? appearance,
) {
  final colors = {
    'backgroundColor': ?appearance?.backgroundColor == null
        ? null
        : projectColorForHost(
            appearance!.backgroundColor!,
            owner,
          ).toColorRecord(),
    'foregroundColor': ?appearance?.foregroundColor == null
        ? null
        : projectColorForHost(
            appearance!.foregroundColor!,
            owner,
          ).toColorRecord(),
  };
  return colors.isEmpty ? null : colors;
}

Map<String, Object?>? _navigationBarOptions(
  List<NavigationDestination> destinations,
  NavigationBarThemeData style,
  ConfiguredButtonMeasurementContext? context, {
  BuildContext? owner,
  bool paired = false,
  TextDirection? direction,
  IOSNavigationBarOptions? ios,
  IOSNavigationBarBadgeAppearance? iosBadgeAppearance,
  IOSNavigationBarAppearance? iosStandardAppearance,
  int? accessoryRootId,
  List<Uri>? sidebarLocations,
  int? selectedSection,
}) {
  final android = context?.platform == 2;
  final iosVersion = context?.platform == 1 ? context?.osMajorVersion ?? 0 : 0;
  final capability = context?.navigationBarOptionsVersion ?? 0;
  final mode =
      iosVersion >= 18 && (ios?.sidebarGroup == null || capability >= 2)
      ? ios?.mode
      : null;
  final minimizeBehavior = iosVersion >= 26 ? ios?.minimizeBehavior : null;
  final prominence = paired && iosVersion >= 27
      ? ios?.prominentDestinationIndex
      : null;
  final persistentSearch =
      paired && iosVersion >= 26 && ios?.automaticallyActivatesSearch == false;
  if (persistentSearch && destinations.last._search == null) {
    throw ArgumentError(
      'Persistent native Search requires a paired NavigationDestination.search.',
    );
  }
  var version = mode != null || minimizeBehavior != null ? 2 : 1;
  final androidStyle = android ? style.android : null;
  final layout = androidStyle != null
      ? _androidNavigationLayout(androidStyle)
      : const <String, Object>{};
  final sendsAndroidLayout = capability >= 3 && layout.isNotEmpty;
  final expanded = androidStyle != null
      ? _androidNavigationExpandedLayout(androidStyle)
      : const <String, Object>{};
  final sendsAndroidExpanded = capability >= 4 && expanded.isNotEmpty;
  final labelControls = androidStyle != null
      ? _androidNavigationLabelControls(androidStyle)
      : const <String, Object>{};
  final sendsAndroidLabelControls = capability >= 5 && labelControls.isNotEmpty;
  final androidAppearance = androidStyle != null
      ? {
          ..._androidNavigationAppearance(androidStyle, direction, owner),
          if (sendsAndroidLayout) ...layout,
          if (sendsAndroidExpanded) ...expanded,
          if (sendsAndroidLabelControls) ...labelControls,
        }
      : null;
  final sendsAndroidAppearance =
      capability >= 2 && androidAppearance?.isNotEmpty == true;
  if (sendsAndroidAppearance) {
    version = sendsAndroidLabelControls
        ? 5
        : (sendsAndroidExpanded ? 4 : (sendsAndroidLayout ? 3 : 2));
  }
  if (prominence != null) version = 5;
  if (persistentSearch) version = 7;
  if (accessoryRootId != null) {
    version = supportsLegacyTabAccessoryOverlap(context)
        ? 13
        : (_supportsLegacyAccessory(context) ? 12 : 8);
  }
  if (sidebarLocations != null) version = 9;
  final customization = paired && _supportsIOSNavigationCustomization(context)
      ? ios?.customization
      : null;
  final sections =
      customization != null && capability >= 16 && sidebarLocations != null
      ? ios?.sidebarGroup?.sections
      : null;
  final sectionVisibility =
      sections?.any((section) => section._requestsVisibility) == true
      ? sections
      : null;
  final extendedCustomization =
      capability >= 16 &&
      (customization?._hasExtendedPlacements == true ||
          sectionVisibility != null);
  if (customization != null) version = extendedCustomization ? 16 : 14;
  final badges = [for (final destination in destinations) destination.badge];
  final badgeAppearance =
      context?.platform == 1 &&
          context?.iosNavigationBarBadgeAppearanceVersion == 1
      ? _badgePaint(
          owner,
          ios?.badgeAppearance ?? iosBadgeAppearance ?? style.badgeAppearance,
        )
      : null;
  final sendsBadgeAppearance = badgeAppearance != null;
  final androidBadgeAppearance = android && capability >= 6
      ? _badgePaint(owner, style.badgeAppearance)
      : null;
  if (androidBadgeAppearance != null) version = 6;
  final barAppearance =
      iosVersion == 18 &&
          capability >= 13 &&
          context?.iosNavigationBarAppearanceVersion == 1
      ? {
          'standard': ?_iosBarPaint(
            owner,
            ios?.standardAppearance ??
                iosStandardAppearance ??
                style.ios?.standardAppearance,
          ),
          if (paired)
            'scrollEdge': ?_iosBarPaint(
              owner,
              ios?.scrollEdgeAppearance ?? style.ios?.scrollEdgeAppearance,
            ),
        }
      : null;
  final sendsBarAppearance = barAppearance?.isNotEmpty == true;

  final options = <String, Object?>{
    if (android && style.labelBehavior != null)
      'labels': style.labelBehavior!.name,
    if (android && style.backgroundColor != null)
      'backgroundColor': projectColorForHost(
        style.backgroundColor!,
        owner,
      ).toColorRecord(),
    if (android && style.indicatorColor != null)
      'indicatorColor': projectColorForHost(
        style.indicatorColor!,
        owner,
      ).toColorRecord(),
    if (android && style.elevation != null) 'elevation': style.elevation,
    if (sendsAndroidAppearance) 'androidAppearance': androidAppearance,
    if (android &&
        destinations.any((destination) => destination.tooltip != null))
      'tooltips': [for (final destination in destinations) destination.tooltip],
    if (paired && destinations.any((destination) => !destination.enabled))
      'enabled': [for (final destination in destinations) destination.enabled],
    if (paired && direction != null && capability >= 1)
      'rtl': direction == TextDirection.rtl,
    if (badges.any((badge) => badge != null)) 'badges': badges,
    'androidBadgeAppearance': ?androidBadgeAppearance,
    if (sendsBadgeAppearance) 'iosBadgeAppearance': badgeAppearance,
    if (sendsBarAppearance) 'iosBarAppearance': barAppearance,
    if (mode != null) 'iosMode': mode.name,
    if (minimizeBehavior != null) 'iosMinimizeBehavior': minimizeBehavior.name,
    'iosProminentDestinationIndex': ?prominence,
    if (persistentSearch) 'iosAutomaticallyActivatesSearch': false,
    'iosBottomAccessoryRoot': ?accessoryRootId,
    if (customization != null)
      'iosCustomization': customization._wire(
        extended: extendedCustomization,
        sectionVisibility: sectionVisibility,
      ),
    if (sidebarLocations != null)
      'iosSidebarGroup': {
        'destinationIndex': ios!.sidebarGroup!.destinationIndex,
        'sections': [
          for (final (index, section) in ios.sidebarGroup!.sections.indexed)
            [
              sidebarLocations[index].toString(),
              section.label,
              section.symbol.resolve(direction ?? TextDirection.ltr),
            ],
        ],
        'selectedSection': selectedSection,
      },
  };
  if (options.isEmpty) return null;
  if (capability < version && (!sendsBadgeAppearance || options.length > 1)) {
    throw UnsupportedError(
      'The requested NavigationBar options require host capability $version.',
    );
  }
  return {
    'version': sendsBarAppearance
        ? 17
        : (sendsBadgeAppearance && version < 16 ? 15 : version),
    ...options,
  };
}

Map<String, Object> _androidNavigationLayout(
  AndroidNavigationBarAppearance appearance,
) {
  final lengths = {
    'indicatorWidth': appearance.indicatorWidth,
    'indicatorHeight': appearance.indicatorHeight,
    'indicatorHorizontalMargin': appearance.indicatorHorizontalMargin,
    'itemPaddingTop': appearance.itemPaddingTop,
    'itemPaddingBottom': appearance.itemPaddingBottom,
  };
  _validateAndroidNavigationLengths(lengths);

  final lines = appearance.labelMaxLines;
  if (lines != null && (lines < 1 || lines > 0x7fffffff)) {
    throw ArgumentError.value(
      lines,
      'labelMaxLines',
      'Must be a positive int32.',
    );
  }
  return {
    for (final MapEntry(:key, :value) in lengths.entries) key: ?value,
    'labelMaxLines': ?lines,
  };
}

Map<String, Object> _androidNavigationExpandedLayout(
  AndroidNavigationBarAppearance appearance,
) {
  final width = appearance.expandedIndicatorWidth;
  final lengths = {
    'expandedIndicatorWidth': width?.logicalWidth,
    'expandedIndicatorHeight': appearance.expandedIndicatorHeight,
    'expandedIndicatorHorizontalMargin':
        appearance.expandedIndicatorHorizontalMargin,
  };
  _validateAndroidNavigationLengths(lengths);

  return {
    for (final MapEntry(:key, :value) in lengths.entries) key: ?value,
    if (width != null && width.logicalWidth == null)
      'expandedIndicatorWidth': width.matchesAvailableWidth
          ? 'matchAvailable'
          : 'wrapContent',
  };
}

Map<String, Object> _androidNavigationLabelControls(
  AndroidNavigationBarAppearance appearance,
) {
  final lengths = {
    'activeIndicatorLabelPadding': appearance.activeIndicatorLabelPadding,
    'iconLabelHorizontalSpacing': appearance.iconLabelHorizontalSpacing,
  };
  _validateAndroidNavigationLengths(lengths);

  return {
    'activeIndicatorEnabled': ?appearance.activeIndicatorEnabled,
    'labelFontScalingEnabled': ?appearance.labelFontScalingEnabled,
    for (final MapEntry(:key, :value) in lengths.entries) key: ?value,
  };
}

void _validateAndroidNavigationLengths(Map<String, double?> lengths) {
  for (final MapEntry(key: name, value: length) in lengths.entries) {
    if (length != null && (!length.isFinite || length < 0)) {
      throw ArgumentError.value(
        length,
        name,
        'Must be finite and nonnegative.',
      );
    }
  }
}

Map<String, Object?> _androidNavigationAppearance(
  AndroidNavigationBarAppearance appearance,
  TextDirection? direction,
  BuildContext? owner,
) {
  final shape = appearance.indicatorShape;
  Object? indicator;
  if (shape != null) {
    if (shape.side.style != BorderStyle.none) {
      throw ArgumentError(
        'Android navigation indicators do not paint a border.',
      );
    }
    switch (shape) {
      case StadiumBorder():
        indicator = 'stadium';
      case RoundedRectangleBorder(:final borderRadius):
        final rtl =
            appearance.mirrorIndicatorShapeInRtl &&
            direction == TextDirection.rtl;
        final corners = rtl
            ? [
                borderRadius.topRight,
                borderRadius.topLeft,
                borderRadius.bottomLeft,
                borderRadius.bottomRight,
              ]
            : [
                borderRadius.topLeft,
                borderRadius.topRight,
                borderRadius.bottomRight,
                borderRadius.bottomLeft,
              ];
        if (corners.any(
          (corner) =>
              corner.x != corner.y || !corner.x.isFinite || corner.x < 0,
        )) {
          throw ArgumentError(
            'Android navigation indicator radii must be finite, nonnegative and circular.',
          );
        }
        indicator = [for (final corner in corners) corner.x];
      default:
        throw ArgumentError(
          'Use a stadium or rounded rectangle for an Android navigation indicator.',
        );
    }
  }

  final size = appearance.iconSize;
  if (size != null && (!size.isFinite || size <= 0)) {
    throw ArgumentError.value(size, 'iconSize', 'Must be positive and finite.');
  }
  List<Object?>? resolve(
    WidgetStateProperty<Color?>? property,
    List<Set<WidgetState>> states,
  ) {
    if (property == null) return null;
    final colors = [
      for (final state in states)
        if (property.resolve(state) case final color?)
          projectColorForHost(color, owner).toColorRecord()
        else
          null,
    ];
    return colors.any((color) => color != null) ? colors : null;
  }

  const tintStates = [
    {WidgetState.disabled},
    {WidgetState.selected},
    <WidgetState>{},
  ];
  final ripple = resolve(appearance.rippleColor, [
    for (final selected in [true, false])
      for (final interaction in [
        WidgetState.pressed,
        WidgetState.focused,
        WidgetState.hovered,
        null,
      ])
        {if (selected) WidgetState.selected, ?interaction},
  ]);
  return {
    'indicatorShape': ?indicator,
    'ripple': ?ripple,
    'activeLabel': ?appearance.activeLabelStyle?.name,
    'inactiveLabel': ?appearance.inactiveLabelStyle?.name,
    'labelTint': ?resolve(appearance.labelColor, tintStates),
    'iconTint': ?resolve(appearance.iconColor, tintStates),
    'iconSize': ?size,
    'shadowColor': ?appearance.shadowColor == null
        ? null
        : projectColorForHost(appearance.shadowColor!, owner).toColorRecord(),
  };
}

List<Object?> _navigationDestinationProperties(
  NavigationDestination item,
  NativeControlElement element, {
  bool standalone = false,
  required bool nativeSearch,
}) {
  if (item.label.isEmpty) {
    throw ArgumentError('A destination label must not be empty.');
  }

  final ordinary = _navigationDestinationIcon(
    item.icon,
    element,
    nativeSearch: nativeSearch,
  );
  final selected = item.selectedIcon;
  if (selected != null) {
    requireNativeThemeCapability(element.root.measurementContext);
  }

  return [
    item.label,
    ...ordinary,
    if (standalone) item.enabled,
    if (selected != null)
      ..._navigationDestinationIcon(
        selected,
        element,
        nativeSearch: nativeSearch,
      ),
  ];
}

List<Object?> _navigationDestinationIcon(
  Widget icon,
  NativeControlElement element, {
  required bool nativeSearch,
}) {
  if (!_isAdaptiveTabIcon(icon)) {
    if (!nativeSearch &&
        !_hostsNavigationArtwork(element.root.measurementContext)) {
      throw ArgumentError(
        'Use Icon.adaptive with default styling or choose a host that supports '
        'NavigationBar composed destination icons.',
      );
    }

    // Standard descriptors also drive native intrinsic tab measurement.
    // The native association replaces this measurement glyph before paint.
    icon = const Icon.adaptive(
      material: Icons.circle,
      sfSymbol: SFSymbols.circle,
    );
  }

  final resource = (icon as Icon).resolveResource(
    element,
    element.root.measurementContext,
  );
  final glyph = resource?.glyph;
  return [
    resource?.symbol,
    if (glyph != null)
      jsonEncode([glyph.selector(null), glyph.codePoint, 24.0])
    else
      null,
  ];
}

# Native NavigationBar

Declare a direct `Scaffold.bottomNavigationBar` with two to five
`NavigationDestination` values. The selected index follows
the authored destination order. Use `onDestinationSelected` to commit the
choice in the app. A standalone UIKit strip can select immediately. A paired
shell accepts or vetoes the intent before UIKit changes destination.
Destination badges use native paint and semantics. A string shows its value,
an empty string requests a dot, and null clears it.

Use a standalone bar when the app owns the body, including an `IndexedStack`.
Use `NavigationShell.builder` when each tab needs a retained Navigator. Put
the supplied shell directly in `Scaffold.body` and use `shell.currentIndex`
with the paired bar. Each branch owns its routes and Back. Routes and authored
destination identifiers stay stable across visual reordering.

## Composed destination artwork

On a capable host, `icon` and `selectedIcon` can use passive visual
widgets such as an image and a status dot. The selected variant follows
the current tab selection. Compatible keys and types retain their state.
The destination remains a single native accessibility and interaction
target. An editor, button, scrollable, or other independent interaction
inside the artwork reports which destination and slot are invalid.

Artwork uses its authored colors, including for disabled destinations.
Default adaptive icons use native tint, and UIKit Search keeps its
system image when it owns the Search tab. An ordinary Search fallback
uses the authored destination icon. Both standalone and paired bars
follow the same artwork rules.

Use an adaptive alternative when the host lacks the capability.

```dart
final accountIcon = NavigationBar.supportsComposedDestinationIcons(context)
    ? const AccountArtwork()
    : const Icon.adaptive(
        material: Icons.person,
        sfSymbol: SFSymbols.person,
      );
```

The framework publishes pixels after layout and refreshes them when
committed content changes, including after image loading. Artwork fits
the native icon allocation. Platform render-tree animations and hardware-only
rendering are outside this composition contract.
[ADR-0061](adr/0061-passive-navigation-destination-artwork.md).

## Appearance

Use `ThemeData.navigationBarTheme` for app-wide defaults or a
`NavigationBarTheme` for a subtree. Explicit bar properties have precedence.
A local component theme replaces the application component value completely.
An empty local theme uses component defaults. Removing it restores the
application value.

```dart
const ThemeData(
  brightness: Brightness.light,
  navigationBarTheme: NavigationBarThemeData(
    indicatorColor: Color(0xffa4d5bf),
    android: AndroidNavigationBarAppearance(labelMaxLines: 2),
  ),
)
```

Android uses the Material bar's native layout, indicator, states and label
resources. Android capability 2 admits the scoped Android appearance, and
capability 3 adds icon-top indicator width, height and horizontal margin, item
padding above and below, and the maximum label line count. Logical lengths
convert to native pixels. Wide icon-start items use Material's distinct
expanded indicator. Clearing restores the native numeric defaults. On API 24,
stock Material can leave the ellipsis absent after returning a multiline
label to one line.

Android capability 4 adds expanded indicator geometry when MDC uses its
icon-start layout. Declare `expandedIndicatorWidth` as
`AndroidNavigationBarExpandedIndicatorWidth.fixed(110.25)`,
`.matchAvailable()`, or `.wrapContent()`. The optional
`expandedIndicatorHeight` sets a minimum height and
`expandedIndicatorHorizontalMargin` sets each horizontal margin. All
three numeric lengths use logical units. Clearing restores the current
Material defaults. The original icon-top fields remain independent.
Stock Material can render the same width for match and wrap when
the measured content occupies the available width.
[Android expanded indicator decision](adr/0059-native-navigation-bar-appearance-and-customization.md#approved-android-expanded-indicator-geometry)

Android capability 5 adds four independent options in both compositions.
`activeIndicatorEnabled` controls whether the selected item draws its
indicator. `labelFontScalingEnabled` controls whether item text follows
the system font scale. `activeIndicatorLabelPadding` sets logical space
between the indicator and the label in Material's icon-top layout.
`iconLabelHorizontalSpacing` sets logical space between the icon and label
in the icon-start layout. Clearing a value restores its current Material
default. Older Android hosts keep their prior appearance options and use
the native defaults for these four fields. UIKit ignores them.

UIKit continues to own system bar appearance. In a presented
`UITabBarItem` strip, `IOSNavigationBarOptions.badgeAppearance` opts into
foreground and background colors independently. Omitted colors use their
native defaults. A dot uses only the background. On iPhone with iOS 27 or
later this can also color the ordinary standalone automatic strip with
scroll minimization or a bottom accessory. Search, the sidebar, other
modern presentations and older hosts without the independent badge capability
retain native badge paint. For shared colors and Android defaults, see the
[navigation bar theme](NAVIGATION_BAR_THEME.md).

### UIKit standard and scroll-edge colors

Use `NavigationBar.ios` to configure a visible bottom tab bar on iOS 18.

```dart
const IOSNavigationBarOptions(
  standardAppearance: IOSNavigationBarAppearance(
    backgroundColor: Color(0xffedf5ee),
    separatorColor: Color(0xff668970),
  ),
  scrollEdgeAppearance: IOSNavigationBarAppearance(
    separatorColor: Color(0xff668970),
  ),
)
```

UIKit selects the scroll-edge appearance for an eligible paired controller.
An independent bar uses its standard appearance at both scroll positions.
Pass null to restore either appearance. A missing color keeps the native
value for that slot, including the transparent background of a native nil
edge. Top tabs, the sidebar, modern glass, earlier iOS, Android and older
hosts use their native appearance. The physical verification covers iOS
18.7.12 on iPhone XS. [Appearance decision](adr/0059-native-navigation-bar-appearance-and-customization.md#approved-ios-standard-and-scroll-edge-paint)

## iOS presentation and Search

Set iOS policies on `NavigationBar.ios`. UIKit chooses compact and regular
geometry, controls the system editor, and manages minimization. On iOS 26
and later the existing host capabilities admit native Search and native
bottom accessories.

### Prominent destination

`prominentDestinationIndex` projects the authored ordinary tab in supported
iOS 27 presentations, with host capability 5 paired or 6 standalone.
Clearing restores UIKit's default, and earlier hosts use the ordinary tab.

Place `NavigationDestination.search` last and give it an `AppBarSearch`
controller and results source. A standalone Search launch preserves the
ordinary app-owned body.

### Persistent Search in a paired shell

In the paired shell,
`automaticallyActivatesSearch: false` selects the authored browse route
without opening the editor. Open it explicitly from that route. Dismissing
the editor returns to the browse branch. Earlier iOS and Android use the
ordinary authored Search destination. Keep a functional search entry there.

### Persistent Search in a standalone Scaffold

In a direct Scaffold footer on iOS 26 or later with standalone persistent
Search capability 1, use the same `automaticallyActivatesSearch: false`.
The final Search destination is an authored index in your body, for example
in an `IndexedStack`. The selection callback commits that index as it does
for other destinations. Selecting it shows the browse body. Call its
`AppBarSearchController.open()` while that index is selected to present the
editor. Native Close restores the browse body and its state without a new
selection. A branch change during editing closes the editor and selects
the committed destination.

An older standalone host, earlier iOS and Android use the ordinary
destination. Provide a functional authored search entry for that path.
Omission and true keep the detached launcher where supported. When changing
back to launcher policy, commit an ordinary selected index.
[Standalone Search decision](adr/0053-scaffold-navigation-shell.md#approved-standalone-persistent-search)

### Paired bottom accessory

On iOS 26 and later, paired host capability 8 uses the controller's
`UITabAccessory`. The older-allocation rules below also apply.

### Standalone bottom accessory

On iOS 26 and later, standalone host capability 10 uses a route-local
controller with one accessory. A `bottomAccessory` builder returns one
compatible interactive subtree.
Use the supplied regular or inline placement, and keep essential actions
reachable in the body. On eligible iOS 26+ presentations UIKit owns the
accessory. Earlier iOS with a visible bottom strip and capability 12
uses a 52-point regular retained accessory above the native bar. On iOS 18,
capability 13 makes the regular allocation 64 points. An eligible primary
list can underlap and settles with the final row above the accessory.
On Android, an older host without the feature, or a presentation without
the required bottom allocation, applications use the authored body action.
[Legacy accessory decision](adr/0058-legacy-ios-bottom-accessory.md)

On compact iPhone iOS 27, an eligible committed regular standalone
accessory can respond to an actual width offer during detached Search.
UIKit owns placement and transitions. Natively measures and lays out the
complete supported subtree for that offer. Ineligible or older hosts use
ordinary allocation. [Coherent accessory decision](adr/0057-coherent-standalone-accessory-geometry.md)

## UIKit sidebar customization

With explicit `.tabSidebar`, iPadOS 27 and host capability 14 support
native customization for standalone and paired bars. Supply a stable
customization namespace, stable ordinary destination identifiers in
authored order and an enabled fixed destination. UIKit owns Edit, Reset,
ordering and visibility preferences. App callbacks keep authored
indices. Capability 16 adds trailing `.pinned` and `.sidebarOnly`
placements. Compact windows keep both ordinary destinations reachable.
Capability 14 maps the new placement values to `.automatic`.

### One grouped sidebar branch

With iPadOS 27 and host capability 9, one paired route-first group can expose its app routes as native sidebar
sections. On capability 16 a nonlanding section can opt into native hiding
under the group's customization namespace. Hiding a row preserves its route
and existing Back behavior. Keep the landing section visible and keep app
links to essential sections for compact and fallback presentations.

[Support matrix](SUPPORTED_SURFACE.md#paired-scaffold-navigation-shell) · [Acceptance checks](tasks/navigation_bar_release_candidate.md) · [Application theme decision](adr/0060-navigation-bar-application-theme.md)

## Shared component paint

Use [the navigation bar theme](NAVIGATION_BAR_THEME.md) to apply one badge
appearance across eligible Material and UIKit bars and to set defaults for
UIKit standard and scroll-edge paint.

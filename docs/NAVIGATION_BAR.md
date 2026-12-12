# NavigationBar

Use `NavigationBar` as an ordinary `Scaffold.bottomNavigationBar`
when the application owns the body. Put an `IndexedStack` in the body if each destination
needs to retain its own mounted widget state. An ordinary arbitrary body works
with the same bar API.

```dart
return Scaffold(
  body: IndexedStack(
    index: selected,
    children: const [
      ChatsPage(),

      SettingsPage(),
    ],
  ),

  bottomNavigationBar: NavigationBar(
    selectedIndex: selected,
    onDestinationSelected: (index) => setState(() => selected = index),
    destinations: const [
      NavigationDestination(
        icon: Icon.adaptive(
          material: Icons.chat_bubble,
          sfSymbol: SFSymbols.bubbleLeft,
        ),
        label: 'Chats',
      ),

      NavigationDestination(
        icon: Icon.adaptive(
          material: Icons.settings,
          sfSymbol: SFSymbols.gearshape,
        ),
        label: 'Settings',
      ),
    ],
  ),
);
```

Each enabled tap or reselect invokes the callback once. On Android, highlight
and accessibility selection follow the app's committed index, including when
the app declines or defers the callback. On iOS, UIKit selects an enabled
item immediately and the app decides whether to update the sibling body.
Rebuilds with the same index preserve the current UIKit selection. A changed
index selects programmatically on both platforms without invoking the callback.
A null callback disables activation across the bar. `enabled: false` disables
activation of one destination while preserving programmatic selection.

The bar takes two to five labeled destinations. Android uses Material
BottomNavigationView and includes the local
bottom safe area in the native bar's measured height and surface. The
destinations remain above the gesture region. iOS uses UITabBar and its native
bottom placement. A standalone magnifier is an ordinary tab with
application-owned search activation.

The `icon` and `selectedIcon` identify source images. UIKit's modern
`UITab` presentation can use a filled SF Symbol variant for both
selection states. An explicit selected icon can choose a different
symbol. [Matched UIKit and Natively symbol captures](tasks/phase_15_ios_tab_symbol_variants.md)

### Composed destination artwork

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

On iOS 26 and later, a bottom standalone bar directly in a Scaffold
overlays its eligible vertical scroll body. The scroll viewport passes
under the floating glass and its resting content clears the bar. This
includes ordinary destinations beside a detached Search launcher. An
IndexedStack's active branch can carry the viewport through a nested
Scaffold without bottom chrome and through a Scrollbar. An active
non-scrolling branch keeps the ordinary footer exclusion.

Earlier iOS places the standalone tab bar below the body. The footer
reserves UIKit's measured content height and the local bottom safe area
once so UIKit can lay out both the tab items and the home-indicator area.

The destination label supplies its native title and accessibility name.
Android accepts `NavigationDestinationLabelBehavior.alwaysShow`, `alwaysHide`
and `onlyShowSelected`. A null setting keeps Material's automatic policy.
Android uses the destination title for a null tooltip, uses the supplied
text for a custom tooltip, and suppresses a tooltip for an empty string.
UIKit keeps its system label policy and derives accessibility names from
the item title.

Android supports bar-level `backgroundColor`, `elevation` and
`indicatorColor`. Explicit properties take precedence over a scoped
`NavigationBarTheme`, then the application palette where applicable, then
Material defaults. UIKit keeps native appearance and geometry. A standalone
Android `height` supplies the preferred content height above the bottom
inset, subject to Material's measured minimum and parent constraints.
An explicit height must be positive and finite. An explicit elevation must
be nonnegative and finite.
`maintainBottomViewPadding` uses local system padding when the keyboard is
visible. Paired Android follows its native viewport for height and keyboard
insets.

On Android, scope `NavigationBarThemeData.android` around either
composition to style the existing Material items.

```dart
const NavigationBarThemeData(
  android: AndroidNavigationBarAppearance(
    indicatorShape: StadiumBorder(),
    activeLabelStyle: AndroidNavigationBarLabelStyle.large,
    inactiveLabelStyle: AndroidNavigationBarLabelStyle.small,
    rippleColor: WidgetStateProperty.fromMap({
      WidgetState.pressed: Color(0x331B5E20),
    }),
    iconSize: 28,
    indicatorWidth: 56,
    indicatorHeight: 34,
    indicatorHorizontalMargin: 6,
    itemPaddingTop: 8,
    itemPaddingBottom: 8,
    labelMaxLines: 2,
  ),
)
```

The label presets use Material's named label resources in stacked and
horizontal layouts. The indicator accepts a stadium or rounded
rectangle with circular corners. `mirrorIndicatorShapeInRtl` mirrors
asymmetric corners when requested. `iconColor` and `labelColor`
resolve for disabled, selected and ordinary items. `rippleColor`
resolves independently for press, focus, hover and idle in selected and
ordinary items. An unresolved color preserves the corresponding native
or semantic theme value. `shadowColor` sets the native elevation shadow
color from Android API 28 onward. The bar's native elevation and
outline still determine where a shadow is drawn.

Removing the Android theme value restores Material and app semantic
defaults on the retained bar. Hosts with options capability 1 and
other platforms apply their existing appearance.

Android host capability 3 adds logical indicator width, height and
horizontal margin for Material's icon-top items, item top and bottom
padding, and a positive maximum label line count. The host rounds
lengths once to display pixels. Material fits the indicator to the
available item width. Its wide icon-start indicator keeps its own
expanded geometry. A capability 2 host still applies the earlier
appearance fields. Omitted geometry restores the matching stock values.
Label truncation follows Material. On API 24 a stock one-line label's
ellipsis disappeared when moved to multiline and stayed absent when
returned to one line. The Expressive configuration tested on that
runtime started with no ellipsis and restored its initial line limit
and geometry. This earlier truncation behavior is present in the
pinned MDC source through API 34.

The enclosing `Theme` can supply iOS tab tint through its accent or
primary color and can supply an unselected tint through
`ColorScheme.onSurfaceVariant`. For a paired shell, scope the theme
around its Scaffold. UIKit owns prominent contrast, sidebar styling
and badge placement.

Set `NavigationDestination.badge` to a string such as `'04'`, to an empty
string for a dot, or to null to clear it. The native control owns the badge
layout and accessibility treatment. UIKit's separate compact Search
control may clip the dot. The Search control retains the title “Search”
in the tested accessibility tree. The native host must advertise
NavigationBar options version 1 for badges, paired disablement or explicit
Material label, tooltip and appearance options.

On Android, the enclosing `Theme` can supply both badge colors through
`ColorScheme.error` and `ColorScheme.onError`. Clearing the scheme restores
Material's badge colors. The scope updates retained badge styling without
changing its value, selection or accessibility.

On iOS, set `NavigationBar.ios.badgeAppearance` to
`IOSNavigationBarBadgeAppearance(backgroundColor: ..., foregroundColor: ...)`
to color badges on a presented strip backed by `UITabBarItem`. Each omitted
color keeps that item's native default. A dot uses only the background.
Removing the appearance or setting both fields to null restores native
paint. The app's error colors have no effect on UIKit badges.

The independent standalone strip supports the override on the tested
iOS 26.4 and 27 runtimes. The ordinary paired strip supports it on iOS 26.4.
On iPhone with iOS 27 or later, the ordinary automatic standalone
controller also styles its matching presented items while retaining a
native accessory and scroll minimization. Search, the sidebar and the
paired modern strip supply their own badge paint. Older hosts without the
independent badge capability also keep their native colors. Switching to a
qualifying strip applies the current appearance.

An app-owned IndexedStack can give each branch its own Scaffold and AppBar.
On iOS the selected AppBar uses the enclosing route's navigation item, and
selecting a headerless branch leaves that route without a bar. On Android
the selected branch displays its own native toolbar. Branch state and scroll
positions are retained. A separate AppBar on the outer Scaffold remains
active across tabs. On iOS each route can have one active AppBar.

Within an IndexedStack branch, AppBarSearch, Android collapsing AppBars, and
separately attached native route presentations are outside the supported
composition.

Use a paired [NavigationShell](adr/0053-scaffold-navigation-shell.md) when
destinations need independent native navigation stacks and UIKit's system tab
presentation. Each branch has an ordinary Navigator. The first declared
route identifies and opens its branch by default. Disabled destinations keep
their mounted branch and can be selected programmatically.

### AppBars in a paired NavigationShell

For a title or action that belongs to every tab, set `appBar` on the
Scaffold whose body is `shell`. For branch-specific actions or Search,
set `appBar` on the Scaffold for that branch route. Use both to place
the shell bar above the selected branch's bar. Either slot can be
empty, and the shell bar and its actions are retained when tabs change.

```dart
return Scaffold(
  appBar: const AppBar(title: Text('Workspace')),

  body: shell,

  bottomNavigationBar: NavigationBar(
    selectedIndex: shell.currentIndex,
    onDestinationSelected: shell.goBranch,
    destinations: destinations,
  ),
);
```

Each bar follows its route's Back, Search and primary scroll. For
example, scrolling a branch list affects that branch's bar without
collapsing the shell's bar. On Android use a standard title size for
the shell bar. A branch Scaffold can still use the existing Android
medium or large title with an eligible vertical scroll body.

## Native appearance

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

### Android expanded indicator sizing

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

## iOS presentation with an app-owned IndexedStack

Put the options on the direct `Scaffold.bottomNavigationBar`. In this example
`selectedIndex` is a field on the app’s State. The pages and destinations
are in the same order. UIKit observes the selected page’s eligible vertical
scroll view, and the app keeps ownership of its pages.

```dart
return Scaffold(
  body: IndexedStack(
    index: selectedIndex,
    children: pages,
  ),

  bottomNavigationBar: NavigationBar(
    selectedIndex: selectedIndex,
    onDestinationSelected: (index) {
      setState(() => selectedIndex = index);
    },

    ios: const IOSNavigationBarOptions(
      mode: .tabSidebar,
      minimizeBehavior: .onScrollDown,
    ),

    destinations: destinations,
  ),
);
```

### iOS presentation with a NavigationShell

Declare UIKit policies on the paired Scaffold's `NavigationBar`. This
footer requests an iPad sidebar and scroll minimization on eligible iPhone
chrome:

```dart
NavigationBar(
  selectedIndex: shell.currentIndex,
  onDestinationSelected: shell.goBranch,
  ios: const IOSNavigationBarOptions(
    mode: .tabSidebar,
    minimizeBehavior: .onScrollDown,
  ),
  destinations: destinations,
)
```

The type can also be inferred with `ios: const .new(...)`.
`NavigationBar.ios` is the sole declaration for both compositions.
Move any previous shell options to the paired footer when migrating.

On iOS 18 and later, `mode` is `.automatic`, `.tabBar` or `.tabSidebar`.
UIKit resolves the bar location from the window. `.tabSidebar` offers
the native sidebar toggle in supported iPad windows. A compact window
still has access to the same flat destinations. Earlier iOS uses its
ordinary flat tabs.

On iOS 26 and later, `minimizeBehavior` is `.automatic`, `.never`,
`.onScrollDown` or `.onScrollUp`. UIKit responds to the selected pane's
native primary scroll where that presentation supports minimization.
`.onScrollUp` suits content anchored to the bottom. On earlier iOS, the
native tab bar stays expanded. Android uses its ordinary Material tab bar.

Leaving either option out, or clearing it on a mounted shell, uses its UIKit
default. Earlier Natively paired shells forced minimization off. Pass
`minimizeBehavior: .never` when your layout requires an expanded tab bar
while scrolling. Updating either policy retains the current branch and its
navigation state. An applicable explicit policy requires iOS navigation bar
options version 2. Rebuild the native host if it advertises an earlier version.

An ordinary Scaffold footer can also declare `NavigationBar(ios: const
.new(minimizeBehavior: .onScrollDown), …)`. The controller observes the
first eligible outer vertical scroll in the visible body, with or without
an AppBar. The body still owns its IndexedStack and its Navigator.
Omitting the policy keeps the existing standalone bar behavior.
Standalone minimization requires the iOS 26+ host capability 3.

On compact iPhone with iOS 27 and host capability 11, `.onScrollDown` can
minimize on the first eligible drag after a list mounts. This applies to one
automatic-inset primary list that fills the normal standalone body, including
the active list in an `IndexedStack`. UIKit supplies the list's bottom inset
while it is in the selected pane. Earlier iOS, older hosts and other body
layouts continue to use the ordinary route's scroll observation.
[Cold launch and containment checks](tasks/phase_15_navigation_bar_release_checks.md#hosted-primary-scroll-production)

Standalone mode uses the route-local native controller on iOS 26+ with
host capability 4. On earlier iOS, `.automatic` follows the existing
standalone behavior for flat destinations, `.tabBar` uses the expanded
flat UIKit bar, and `.tabSidebar` falls back to the same flat bar.
Omission retains the ordinary standalone selector. The earlier mapping
keeps every destination and its selection behavior. Native acceptance
on iOS 18–25 remains open. On Android, iOS policies keep ordinary
Material behavior.
[UIKit presentation](https://developer.apple.com/documentation/uikit/uitabbarcontroller/mode-swift.property) · [UIKit minimization](https://developer.apple.com/documentation/uikit/uitabbarcontroller/minimizebehavior)

### One grouped sidebar branch

Use the paired footer's `ios` options to expose one route-first branch
as a native group on iPadOS 27 with host capability 9. This example
assumes the Library branch is at index 1 and declares `artists` as a
child of `/library`.

```dart
NavigationBar(
  selectedIndex: shell.currentIndex,
  onDestinationSelected: shell.goBranch,
  ios: const IOSNavigationBarOptions(
    mode: .tabSidebar,
    sidebarGroup: IOSNavigationSidebarGroup(
      destinationIndex: 1,
      sections: [
        IOSNavigationSidebarSection(
          location: '/library',
          label: 'Overview',
          symbol: SFSymbols.book,
        ),
        IOSNavigationSidebarSection(
          location: '/library/artists',
          label: 'Artists',
          symbol: SFSymbols.person,
        ),
      ],
    ),
  ),
  destinations: destinations,
)
```

Declare 2 to 256 rows. The first row identifies the branch's initial
page. Additional rows identify concrete child pages of that route.
Each location must be unique and absolute, without a query or fragment. Keep the group
index and ordered locations stable while mounted. The destination
supplies the group and compact tab's title and icon.

The optional `shouldSelectSection` callback runs once per sidebar
intent. Returning false leaves the current branch and page selected.
From another tab, accept the destination in `onDestinationSelected`
with `shell.goBranch(index)` during that callback to open the requested
section when the branch is ready. A later programmatic branch switch
shows the branch's retained page or initial page. The ordinary
Navigator resolves section routes, preserves route guards, and handles
Back. Deep links and in-app navigation use the same route tree and
update the selected sidebar row on commit without generating a tap.

Keep ordinary links to every essential section in the Library landing
page. A link can call `Navigator.goPath(context, '/library/artists')`
from inside the Library branch. Compact iPad windows, iPhone, Android,
earlier iPadOS, older hosts and standalone bars keep the ordinary
destination. UIKit decides whether the sidebar docks or temporarily
covers the content. [Grouped navigation decision](adr/0055-grouped-navigation-and-compact-routing.md)

### UIKit sidebar customization

On a regular iPadOS 27 window with host capability 14, set
`NavigationBar.ios.customization` and `mode: .tabSidebar` to expose
UIKit's Edit and Reset in either bar composition.

```dart
ios: IOSNavigationBarOptions(
  mode: .tabSidebar,
  customization: IOSNavigationBarCustomization(
    id: 'com.example.library.main-tabs',
    destinations: const [
      IOSTabCustomization(id: 'home', placement: .fixed),

      IOSTabCustomization(
        id: 'saved',
        placement: .optional,
        allowsHiding: true,
      ),
    ],
  ),
),
```

Supply one entry for each ordinary destination in authored order. Leave
Search out of this list. Use a namespace unique to this logical bar
within the app and stable IDs for destinations across launches and
translations. Keep the namespace, IDs and customization defaults fixed
while the bar is mounted. At least one ordinary destination must be
fixed, enabled and visible. An existing paired sidebar group can request
native section reordering via `reorderGroup` using its stable route
locations.

On iPadOS 27 with host capability 16, either bar composition can use
`IOSTabCustomizationPlacement.pinned` for a trailing tab or `sidebarOnly`
for a regular-width sidebar destination. Pinned items remain visible.
Both destinations are reachable as ordinary tabs in compact windows.
A capability 14 host treats these placements as `.automatic`.

In a paired group with a customization namespace, a nonlanding
`IOSNavigationSidebarSection` can set `allowsHiding: true` for native
sidebar editing. Add `hiddenByDefault: true` to start hidden on a fresh
customization and after Reset. Keep the landing row visible. Hide
preferences affect the sidebar only. The existing Navigator still accepts
the section route, keeps it selected if the row is hidden while active,
and owns Back. Hosts without capability 16 keep the section rows visible
by default.

UIKit persists visibility and order. Selection callbacks still use the
authored indices, and hiding an active tab retains its pane. App code
can still select a hidden destination by index. Relaunch uses the app's
initial selection and UIKit restores the user's presentation preferences.
Keep ordinary destinations and essential route links for compact windows,
earlier hosts and other platforms. See the
[release checks](tasks/phase_15_navigation_bar_release_checks.md) for
the verified window and composition combinations.

### Prominent destination

Use `NavigationBar(ios: const .new(prominentDestinationIndex: 1), …)`
to emphasize the second destination on iOS 27 and later where UIKit
supports it. Use the direct Scaffold footer with either composition.
The index uses the declared order and must address an ordinary destination.
Setting, changing or clearing it does not select a tab or invoke the
destination callback. When cleared, UIKit can emphasize a native Search
tab automatically. Earlier iOS and Android keep the ordinary destinations.

UIKit decides whether the current presentation shows the prominence.
Pairing requires iOS host capability 5 for this option, and standalone
requires capability 6. Prominence alone leaves standalone minimization
off. If clearing it releases the standalone controller, the expanded
selector keeps UIKit's last selection, including when the app declined
to change its body.
[UIKit prominence](https://developer.apple.com/videos/play/wwdc2026/278/?time=653)

### Persistent Search in a paired shell

Put `ios: const .new(automaticallyActivatesSearch: false)` on a paired
footer with a final `NavigationDestination.search`. On iOS 26 and later,
selecting Search opens its ordinary browse route. Provide an explicit
entry to the editor. For example, a browse-page button can call the
attached `AppBarSearchController.open()`. Dismissing the editor keeps
Search selected, and the branch's Navigator handles Back from its routes.

Keep the app's search functionality available in the ordinary browse route
on Android and earlier iOS. A button may check `controller.isAttached` and
open a normal app route with a text field when the native editor is
unavailable. Omitting the option or passing `true` keeps UIKit's existing
automatic launcher. The persistent option requires a paired iOS host with
navigation bar options capability 7. Standalone iOS continues to offer its
detached launcher.
[UIKit Search activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)

### Paired bottom accessory

Use `NavigationBar.ios.bottomAccessory` for a playback control or another
small accessory that belongs to the paired shell. The builder receives
`IOSTabAccessoryPlacement.regular` or `.inline`. UIKit supplies the
available bounds and animates the same host between placements. Return
one compatible widget tree to retain its local state. Use ordinary
display widgets and native buttons inside the accessory.

On iOS 26 and later, UIKit manages this accessory with host capability 8.
On iOS 18 with host capability 13, the builder receives `.regular` in
a 64-point transparent allocation above the stock bottom tab bar. A
qualifying primary scroll can draw behind the pinned accessory and
still settles with its last row above it. Other bodies keep the reserved
clearance. Size content to the supplied bounds and paint its surface
as needed. On iOS 15–17 and on iOS 18 hosts with capability 12, the
builder uses the reserved 52-point strip. On iPad, a tab bar at the
top or a sidebar offers no bottom slot.

Keep an accessible entry to the same actions in ordinary content. UIKit can
hide the accessory. Android and earlier host versions can also omit the
slot. Keep text entry, independent scroll views and nested navigation in
the ordinary route.
[UIKit tab accessory](https://developer.apple.com/documentation/uikit/uitabaccessory)

### Standalone bottom accessory

The same `NavigationBar.ios.bottomAccessory` builder works in a direct
standalone Scaffold footer on iOS 26 and later with host capability 10.
Keep the app's existing body, including an `IndexedStack`, its selection
callback and its Navigator. The accessory can coexist with detached
Search and `minimizeBehavior`. UIKit can resize, reposition or hide the
accessory while Search is active. Visible controls use the current allocation
and remain interactive wherever UIKit exposes them. A compatible widget
subtree retains its state across these changes.

On iOS 18 with host capability 13, the builder receives `.regular` in
a 64-point transparent allocation above the stock tab bar. A direct
Scaffold extends one eligible vertical primary scroll into that area
and keeps its resting content clear. Exposed margins pass touches
through to the body. Other bodies keep the ordinary reservation. On
iOS 15–17 and on iOS 18 hosts with capability 12, Scaffold uses a
reserved 52-point strip above the stock tab bar.
Android and earlier host versions keep the ordinary footer. Keep a
functional entry to essential actions in the route. Clearing the builder
retires its subtree and removes its extra resting clearance.
[Legacy accessory contract](adr/0058-legacy-ios-bottom-accessory.md)

### Detached Search with an app-owned body

Put the `NavigationBar` directly in the route's
`Scaffold.bottomNavigationBar`. Declare `NavigationDestination.search` last
and pass `AppBarSearch` with an `AppBarSearchController` and one results source.
Keep `entry` and `placement` at their defaults. The standalone Search launcher
preserves the current ordinary destination and a retained body such as an
`IndexedStack`. The result builder receives the native query and fits in
the unobscured results area. UIKit dismisses Search and restores its
previous selection. The attached controller can open or close Search from
application code. Its owner must dispose it after it detaches.

While Search is selected, the origin route's AppBar and its safe-area
reservation are hidden. The AppBar follows the ordinary branch again
on return. The results scroll uses UIKit's scroll-edge treatment and its
explicit application padding stays inside the scroll content.

The detached role requires iOS 26 or later and a host that advertises
detached Search version 1. Keep `selectedIndex` on an ordinary item in
that configuration. UIKit adapts the tab strip and dismissal affordance
to the window. Android, earlier iOS and hosts without the capability
present the declared icon and label as an ordinary destination. Use the
normal selection callback and the body at that index to supply a fallback.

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

### Paired Search during device verification

The candidate API declares `NavigationDestination.search` as the last paired destination to
request UIKit's native Search role on iOS 26 and later. Pass the app's
`AppBarSearch` controller and query/results configuration. Leave its entry
and placement at their defaults so UIKit can adapt the presentation. UIKit
activates the editor after the app accepts the selection with `goBranch`.
Close and a tap on the collapsed previous tab dismiss the editor and ask
the app to select that destination. A decline leaves the Search pane selected.
On Android and earlier iOS runtimes the destination
uses its declared icon and label and opens the app-supplied branch.
[Search verification and remaining cases](tasks/phase_15_navigation_bar_release_checks.md#paired-search-implementation-checks).

Android capability 5 adds four independent options in both compositions.
`activeIndicatorEnabled` controls whether the selected item draws its
indicator. `labelFontScalingEnabled` controls whether item text follows
the system font scale. `activeIndicatorLabelPadding` sets logical space
between the indicator and the label in Material's icon-top layout.
`iconLabelHorizontalSpacing` sets logical space between the icon and label
in the icon-start layout. Clearing a value restores its current Material
default. Older Android hosts keep their prior appearance options and use
the native defaults for these four fields. UIKit ignores them.


## Shared component paint

Use [the navigation bar theme](NAVIGATION_BAR_THEME.md) to apply one badge
appearance across eligible Material and UIKit bars and to set defaults for
UIKit standard and scroll-edge paint.

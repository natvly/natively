# Native NavigationBar

Declare a direct `Scaffold.bottomNavigationBar` with two to five
`NavigationDestination` values and adaptive icons. The selected index follows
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

UIKit continues to own system bar appearance. In a presented
`UITabBarItem` strip, `IOSNavigationBarOptions.badgeAppearance` opts into
foreground and background colors independently. Omitted colors use their
native defaults. A dot uses only the background. Other UIKit presentations
and hosts without the independent badge capability retain native badge paint.
Android retains its existing app palette roles for badge paint.

## iOS presentation and Search

Set iOS policies on `NavigationBar.ios`. UIKit chooses compact and regular
geometry, controls the system editor, and manages minimization. On iOS 26
and later the existing host capabilities admit native Search and native
bottom accessories. On iOS 27 the supported controllers can project a
prominent destination.

Place `NavigationDestination.search` last and give it an `AppBarSearch`
controller and results source. A standalone Search launch preserves the
ordinary app-owned body. In the paired shell,
`automaticallyActivatesSearch: false` selects the authored browse route
without opening the editor. Open it explicitly from that route. Dismissing
the editor returns to the browse branch. Earlier iOS and Android use the
ordinary authored Search destination. Keep a functional search entry there.

A `bottomAccessory` builder returns one compatible interactive subtree.
Use the supplied regular or inline placement, and keep essential actions
reachable in the body. On eligible iOS 26+ presentations UIKit owns the
accessory. Earlier iOS with an appropriate host and visible bottom strip
uses the regular retained accessory above the native bar. On eligible iOS 18
the primary list can underlap and settles with the final row above the
accessory. On Android, an older host without the feature, or a presentation
without the required bottom allocation, applications use the authored body
action.

On compact iPhone iOS 27, an eligible committed regular standalone
accessory can respond to an actual width offer during detached Search.
UIKit owns placement and transitions. Natively measures and lays out the
complete supported subtree for that offer. Ineligible or older hosts use
ordinary allocation. [Coherent accessory decision](adr/0057-coherent-standalone-accessory-geometry.md)

## iPad customization

With explicit `.tabSidebar`, iPadOS 27 and host capability 14 support
native customization for standalone and paired bars. Supply a stable
customization namespace, stable ordinary destination identifiers in
authored order and an enabled fixed destination. UIKit owns Edit, Reset,
ordering and visibility preferences. App callbacks keep authored
indices. Capability 16 adds trailing `.pinned` and `.sidebarOnly`
placements. Compact windows keep both ordinary destinations reachable.
Capability 14 maps the new placement values to `.automatic`.

One paired route-first group can expose its app routes as native sidebar
sections. On capability 16 a nonlanding section can opt into native hiding
under the group's customization namespace. Hiding a row preserves its route
and existing Back behavior. Keep the landing section visible and keep app
links to essential sections for compact and fallback presentations.

[Application theme decision](adr/0060-navigation-bar-application-theme.md)

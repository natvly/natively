## Keep tab content mounted

Place a `NavigationBar` in `Scaffold.bottomNavigationBar`. Keep the selected index in your state, then update it in `onDestinationSelected`. Use an `IndexedStack` for the body if a tab needs to keep its mounted state after the user switches away.

Use a `NavigationShell` for routed branches that need independent navigation stacks, such as a detail screen inside one tab while another tab stays at its root.

## Choose where tabs appear

Both platforms can show a bottom bar. UIKit can choose a tab or sidebar presentation on compatible iPad versions and window sizes. Test the compact and expanded layouts if people use your app in split view.

On iOS 26 and later, the floating bottom bar can overlap an eligible scrolling body. Earlier iOS versions lay out the standalone bar in a footer. Android uses its Material bottom navigation.

## Keep destinations actionable

Keep destination labels short and give each destination a meaningful icon. Use the app's selected index to change which tab is active. On iOS a bar may use different native appearance for an icon while selected, so check recognizability in both states.

## Choose selection and Back behavior

| Composition | A user selects a destination | Programmatic choice and Back |
| --- | --- | --- |
| Standalone `NavigationBar` | An enabled tap or reselect calls `onDestinationSelected` once. Android highlights the committed `selectedIndex`. UIKit can highlight immediately, while your app still decides which body to show. | A changed `selectedIndex` selects without firing the callback. `IndexedStack` retains mounted bodies, but gives them no independent route stacks. |
| Paired `NavigationShell.builder` | Match two to five `NavigationBranch` entries with destinations in the same order. Commit a tap by calling `shell.goBranch` in the callback. Declining leaves the previous branch selected. | `goBranch` retains each branch stack and does not emit a tap. Reselecting a branch does not pop it to its root. Back first uses the active Navigator's route history. Root operations use the enclosing app navigator. |

A null `onDestinationSelected` disables user activation. `NavigationDestination.enabled: false` disables activation for that item while retaining programmatic selection. A branch can own path or name operations through its local routes. For an app link, configure the app Router and test what opens from cold and warm launch. The [routed example](/tabs/#add-history-per-tab) opens a detail, switches tabs, and then uses Back in the original branch.

## Configure NavigationDestination

Give each `NavigationDestination` a label and a default-styled `Icon.adaptive`. `selectedIcon` can select another source image. UIKit may pick its filled SF Symbol variant even with one source. On Android, `tooltip: null` uses the title, an empty tooltip suppresses it, and a nonempty string supplies the tooltip. UIKit uses native labels and accessibility names.

Set `badge` to a string for a count or other short text, `''` for a dot, or null to clear it. Android can take `ColorScheme.error` and `onError` from the app theme. With a matching iOS badge-capable host, `IOSNavigationBarBadgeAppearance` sets `backgroundColor` and `foregroundColor` only on presented `UITabBarItem` strips. Omitted colors keep native values and a dot uses only the background. Modern `UITab`, Search and sidebar presentations keep UIKit's paint.

## Use NavigationDestination.search

| Composition | Matching iOS 26+ host | Android, earlier iOS, or host without the Search capability |
| --- | --- | --- |
| Standalone | Declare Search last. A detached launcher keeps the app on its ordinary index and preserves its `IndexedStack`. Dismissal restores the previous bar and AppBar. | Search is an ordinary destination. Supply a real body at its declared index. |
| Paired `NavigationShell` | Search opens after `goBranch` accepts the selection. With the default automatic activation, closing Search requests the previous branch through selection handling. | Search is an ordinary branch. Build the browsing page and text-field fallback there. |
| Paired with `automaticallyActivatesSearch: false` | On a host with options capability 7, opens ordinary browse content. Call the attached `AppBarSearchController.open()` from that content. Closing the editor keeps the Search branch selected. | Keep the browse page actionable with an app-owned text field or route. |

The standalone launcher requires the detached Search host capability. Both variants use an `AppBarSearch` with its default entry and placement and one `results` or `resultsBuilder` source. Check `controller.isAttached` before calling `open` or `close`. Dispose it after its owner detaches. Avoid placing `AppBarSearch` inside an app-owned `IndexedStack` branch's own AppBar. Use the detached role or put the editor in a separate route. See [the complete Search and accessory example](/tabs/#open-detached-search-and-keep-the-active-tab).

## Use IOSNavigationBarOptions

| Option | When it applies | Fallback or combination |
| --- | --- | --- |
| `mode` with `IOSTabPresentation.automatic`, `.tabBar`, `.tabSidebar` | Paired UIKit mode starts at iOS 18 with matching option support. Standalone controller-backed mode requires iOS 26+ and capability 4. | Older standalone hosts keep flat destinations. Android keeps its Material bar. Window width still controls UIKit presentation. |
| `minimizeBehavior` with `IOSTabBarMinimizeBehavior.automatic`, `.never`, `.onScrollDown`, `.onScrollUp` | iOS 26+ uses eligible primary vertical content. Standalone needs capability 3. An eligible automatic-inset standalone list on compact iOS 27 can react on the initial drag with capability 11. | Earlier bars stay expanded. Omit for native default or use `never` to keep the bar expanded. Android keeps its Material bar. |
| `prominentDestinationIndex` | iOS 27+ with capability 5 for paired or 6 for standalone. Choose an ordinary destination by authored index. | Prominence does not select the destination. UIKit may emphasize Search when the value is cleared. Earlier iOS and Android keep ordinary tabs. |
| `automaticallyActivatesSearch` | Controls editor entry and dismissal for paired Search. | Standalone keeps the detached launcher. [Search behavior](#use-navigationdestinationsearch) |
| `bottomAccessory` | iOS bottom presentation. The builder receives `IOSTabAccessoryPlacement`. | May coexist with standalone Search and minimization. [Accessory behavior](#add-a-bottomaccessory) |
| `sidebarGroup` | One route-first branch on regular iPadOS 27, paired with a matching shell. | Compact windows, standalone and other platforms use ordinary destinations. [Group tabs](#group-and-customize-tabs-on-ipad) |
| `customization` | Native sidebar editing on regular iPadOS 27 in either composition. | Stable IDs preserve user preferences. [Customize tabs](#group-and-customize-tabs-on-ipad) |
| `badgeAppearance` | Presented UIKit tab bar item strips on a matching host. | Modern tabs, Search, and sidebar keep native paint. [Destination behavior](#configure-navigationdestination) |

## Add a bottomAccessory

Return one compatible widget tree for `IOSTabAccessoryPlacement.regular` and `.inline`. Size it to the bounds UIKit offers and let the platform move it between placements. Text, display widgets and native buttons belong here. Keep text entry, nested navigation and independent scroll views in ordinary page content. Put an equivalent action there so it stays reachable when the accessory is unavailable or hidden.

| Host and placement | Result |
| --- | --- |
| iOS 26+, paired capability 8 or standalone capability 10 | UIKit supplies the slot and its placement. Search or tab minimization can resize or hide it. |
| iOS 18 stock bottom presentation, capability 13 | A regular 64-point allocation appears above the bar. Eligible primary scrolling content may draw behind it while resting content clears it. |
| Earlier supported iOS bottom presentations, or iOS 18 with capability 12 | A regular reserved 52-point strip where legacy support is present. |
| Android, iPad top bar or sidebar, or older host without the accessory capability | Use the ordinary in-content control. |

Clearing the builder removes its subtree and the clearance. In the [preview playback example](/tabs/#open-detached-search-and-keep-the-active-tab), the accessory and the in-page button act on one playback value.

## Style the Android bar

Scope `NavigationBarTheme` around the Scaffold and supply `NavigationBarThemeData`. Explicit bar properties win over the scoped component values for `labelBehavior`, `height`, `backgroundColor`, `elevation`, and `indicatorColor`. Android supports `alwaysShow`, `alwaysHide`, and `onlyShowSelected`; omit to use Material's default label policy. Standalone height is a positive finite preferred content height above system padding. `maintainBottomViewPadding` uses local system padding while the keyboard is visible. Paired height and keyboard insets follow the native viewport.

| `AndroidNavigationBarAppearance` options | Behavior |
| --- | --- |
| `indicatorShape`, `mirrorIndicatorShapeInRtl` | A filled stadium or rounded rectangle with circular corners. The mirror option handles asymmetric radii in RTL. |
| `activeLabelStyle`, `inactiveLabelStyle` | `AndroidNavigationBarLabelStyle.small`, `.medium`, or `.large` select named Material roles. |
| `labelColor`, `iconColor`, `rippleColor`, `iconSize` | Labels and icons resolve selected, ordinary and disabled colors. Ripple paint resolves interaction states independently. Unresolved paint uses platform defaults. |
| `shadowColor` | Native elevation shadow on Android API 28+. The elevation and outline control whether a shadow is visible. |
| `indicatorWidth`, `indicatorHeight`, `indicatorHorizontalMargin`, `itemPaddingTop`, `itemPaddingBottom`, `labelMaxLines` | Capability 3 adds logical sizing and label limits. Icon-top indicators fit the available item width. Wide icon-start indicators keep native geometry. |

Appearance options before the geometry additions require Android capability 2. Capability 1 keeps stock appearance. Removing the theme value restores Material and app colors. UIKit retains its own styling. Run the [Library example](/tabs/#open-detached-search-and-keep-the-active-tab) to try the Android settings.

## Group and customize tabs on iPad

Use `IOSNavigationSidebarGroup` on one paired route-first branch with `mode: IOSTabPresentation.tabSidebar`. The first `IOSNavigationSidebarSection` is its landing page. Add 1–255 further rows for distinct concrete child paths, with no parameters, query or fragment. Keep order and identities stable. On iPadOS 27 with capability 9, the rows act on the branch's existing Navigator. `shouldSelectSection` can decline a user's row intent. It does not intercept a programmatic path or Back. To accept a section tapped from another branch, call `goBranch` inside `onDestinationSelected`.

Set `IOSNavigationBarCustomization` with a unique app-scoped `id` and an `IOSTabCustomization` for every ordinary destination in authored order. Search is excluded from this list. Use durable IDs, keep at least one fixed, enabled and visible destination, and keep the configuration stable while mounted. `reorderGroup` allows UIKit's native section ordering for a paired group.

Capability 14 on regular iPadOS 27 enables Edit and Reset with `IOSTabCustomizationPlacement.automatic`, `.fixed`, `.movable`, or `.optional`. Capability 16 adds `.pinned` and `.sidebarOnly`, plus `allowsHiding` and `hiddenByDefault` for eligible nonlanding sidebar rows. A pinned tab stays visible. A sidebar-only item is still reachable as an ordinary destination in compact presentation. Older qualifying hosts treat the newer placements as automatic. Hiding a row leaves its route callable. Callbacks continue to use the original app indices even if UIKit visually reorders items.

Use ordinary page links to keep essential routes reachable across hosts. The [iPad example](/tabs/#edit-and-group-tabs-on-ipad) shows this for Saved notes.

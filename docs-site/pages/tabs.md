Start with a standalone `NavigationBar` for sections that share one page. Choose a routed shell when tabs need independent detail history or their own links.

## Keep two sections mounted

Place the native `NavigationBar` directly in `Scaffold.bottomNavigationBar`. Supply two to five `NavigationDestination`s with labels and adaptive icons. The app owns the selected index in a standalone bar. Set that value in `onDestinationSelected` and use it to choose the visible content in `IndexedStack`.

Replace `lib/main.dart` with this example. Add a draft in **Notes**, switch to **Home**, and switch back. The draft count remains because the Notes tab stays mounted. `IndexedStack` lays out its children to determine its size, so keep this pattern for a small number of sections.

{{example:workspace_tabs.dart}}

## Add history per tab

When selecting a note pushes a detail screen that should stay open while another tab is active, use `NavigationShell` with `NavigationBranch` declarations. Give a branch its own routes if it has locations that people can open from a link. Pair the shell in `Scaffold.body` with its `NavigationBar` in `bottomNavigationBar`. Put app bars inside the branch pages. The paired shell owns the outer navigation chrome and disallows additional outer top bars, floating actions and body-extension options.

The first route starts the branch and supplies its default identity. Keep the branch order and identities stable. Pair one destination with each branch, bind `selectedIndex` to `shell.currentIndex`, and pass `shell.goBranch` to `onDestinationSelected`.

Replace the standalone example with this version. Open note 42, switch to **Home**, then return to **Notes**. The branch retains the detail screen. Use Back inside Notes to return to the branch's starting page.

{{example:routed_tabs.dart}}

## Check tabs on your target devices

On supported iPad configurations, native presentation can adapt to a top tab bar or sidebar. Check compact windows as well as full screen. iOS 26 and later can float an eligible bar over scrolling content. Older iOS standalone bars use a footer. Android uses Material bottom navigation, and bar options such as label policy and indicator color have a platform-specific effect. See [Navigation bars](/contracts/navigation-bar/) for details.

Next, [choose how paths open](/navigation/) or [guard a route that needs sign-in](/contracts/router-policy/).

## Open detached Search and keep the active tab

Put `NavigationDestination.search` last in a standalone `NavigationBar`. Give it an `AppBarSearchController` and one results source. Use the same three indices for the bar and `IndexedStack`: Library, Saved, and a fallback Search page. Keep the `AppBarSearch` entry and placement at their defaults.

On a matching iOS 26+ host, the native Search launcher temporarily covers the current tab and hides its AppBar. Enter **train** and expect **Train times**. Dismiss Search and the previous tab and draft count return. The ordinary index remains selected in Dart. On Android and earlier iOS hosts, Search is a normal third tab and shows the fallback `TextField`. Both paths use the same results widget.

The example also sets `IOSNavigationBarOptions.bottomAccessory`. Use **Play preview** in the Library or the iOS accessory, when visible. Both buttons update the same app state. Scroll the Library and look for the compact allocation on a host that minimizes. The sample uses a shorter label for `IOSTabAccessoryPlacement.inline`; the action stays the same when UIKit changes the allocation. Playback is simulated by the label change.

The `NavigationBarTheme` in the same app supplies `NavigationBarThemeData.android`. Run it on Android, switch between Library and Saved, and look for the stadium indicator and different selected label size. The iOS bar keeps its native styling. See [Android appearance](/contracts/navigation-bar/#style-the-android-bar) for the host requirements.

{{example:tab_search_and_accessory.dart}}

## Edit and group tabs on iPad

The [routed example above](#add-history-per-tab) requests `IOSTabPresentation.tabSidebar` and groups **Overview** and **Saved** under Notes. Open it in a regular-width iPadOS 27 window on a matching host. Open the sidebar, select **Saved**, and check that the Notes branch shows `/notes/saved`. Use the sidebar's **Edit** and **Reset** actions where available. Notes stays fixed. The example permits hiding **Home** and the nonlanding **Saved** row.

Make the window compact and open **Saved notes** from the Notes page. That in-content link also works on Android and earlier iOS versions. See [iPad grouping and customization](/contracts/navigation-bar/#group-and-customize-tabs-on-ipad).

## Browse before opening the native Search editor

In a paired shell, set `IOSNavigationBarOptions.automaticallyActivatesSearch` to false and keep a Search branch with its own route. On a matching iOS 26+ host with options capability 7, tapping **Search** first opens the ordinary browse page. Tap **Find a trip** to call `AppBarSearchController.open` while it is attached. Type **train**, close the native editor, and check that **Browse trips** remains selected.

On Android and older hosts without the native editor for this composition, the branch remains reachable and **Find a trip** focuses its local `TextField`. Both paths use the same `TripMatches` result widget. Keep the fallback field available because UIKit attachment depends on the active presentation.

{{example:browse_search.dart}}

## Try a badge, prominence and older accessory placement

In the [Library example](#open-detached-search-and-keep-the-active-tab), edit the **Saved** destination’s `badge` from `'2'` to `''` for a dot or `null` to clear it. Set `prominentDestinationIndex: 1` in `IOSNavigationBarOptions` on a matching iOS 27 standalone host. Saved can gain prominence while Library remains selected. Use an ordinary destination’s authored index. Do not pass the Search role’s index.

To try custom badge colors, set `badgeAppearance: const IOSNavigationBarBadgeAppearance(backgroundColor: Colors.blue, foregroundColor: Colors.white)` and use an iOS host and presentation that back the visible strip with `UITabBarItem`. UIKit paints badge colors for modern tabs, the sidebar and Search independently. On Android, change the app’s error and on-error palette roles to compare badge colors.

On an eligible older iOS bottom bar, look for the regular accessory strip and use **Play preview**. Expect the same label state as the body’s action. Android and presentations without an accessory still use the body action. The [accessory placement table](/contracts/navigation-bar/#add-a-bottomaccessory) gives the version and host requirements.

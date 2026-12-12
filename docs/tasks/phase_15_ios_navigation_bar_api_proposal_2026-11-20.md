# Phase 15 iOS navigation bar API proposal

Current implementation inventory and proposed next slices · 20 November 2026

Use `NavigationBar(ios: …)` as the sole declaration for Apple presentation intent in both compositions. The paired host applies flat mode and minimization to the selected UIKit pane. On iOS 26 and later the standalone controller can observe the visible body scroll and apply sidebar obstruction while the app retains the body. Review persistent identity, grouped navigation, customization and hosted accessories as separate slices.

This report compares the public UIKit headers in the installed iPhoneSimulator 27.1 SDK with Apple's guidance, ADR-0053 and the current Dart and Swift source. Availability below is SDK availability. Runtime behavior for new proposals still needs validation on iPhone and iPadOS. Both detached and paired Search are experimental. The release record tracks native input and accessibility evidence for each composition. [ADR-0053](../adr/0053-scaffold-navigation-shell.md) · [NavigationBar guide](../NAVIGATION_BAR.md) · [Supported surface](../SUPPORTED_SURFACE.md) · [Paired Search checks](phase_15_navigation_bar_release_checks.md#paired-search-implementation-checks) · [UIKit tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller)

## Current owners

- **Independent bar.** The app owns the body, selected index and optional retained `IndexedStack`. `NativelyNavigationBarView` uses a native `UITabBar` for ordinary items. From iOS 26, applicable options and detached Search use a route-local tab controller with placeholder ordinary panes and an optional Search navigation controller. The app body is a sibling of that controller. The direct Scaffold can give UIKit the visible body’s eligible outer vertical scroll to observe and consume the controller’s native obstruction. UIKit owns native selection visuals, placement of Search, and system accessibility. [NavigationBar guide](../NAVIGATION_BAR.md#detached-search-with-an-app-owned-body) · [iOS host source](../../native/ios/Sources/NativelyIos/NativelyTabShellView.swift)
- **Paired shell.** Dart owns branch declarations, routing and accepted selection through `goBranch`. Natively associates retained roots, panes, viewport and selection callbacks. UIKit owns presentation and scroll-based interaction. The direct footer’s experimental `NavigationBar(ios: …)` applies optional mode and minimization on the existing controller. Omission inherits UIKit's default. The host uses modern `UITab` on iOS 27 and later and for paired Search on iOS 26. Earlier ordinary shells use `setViewControllers`. The array uses session-local native root handles for ordinary identifiers. [Dart shell](../../packages/natively_widgets/lib/src/navigation/navigation_shell.dart) · [iOS host](../../native/ios/Sources/NativelyIos/NativelyTabShellView.swift) · [Primary scroll contract](../API_FIDELITY.md#primary-scroll-correction--2026-10-13)
- **Reusable owners.** The shell owns tab association and the primary scroll path supplies the selected viewport. `AppBarSearch` owns the editor and results contract. The app palette supplies semantic tint. The ADR-0045 amendment reuses the retained subtree for the paired bottom accessory. [AppBarSearch ADR](../adr/0044-adaptive-native-appbar-search.md) · [Hosted subtree ADR](../adr/0045-native-subtree-hosting-for-appbar-composition.md)
- **Proposed additions.** The existing immutable iOS bar configuration is the entry point. The paired accessory has a scoped admission. Typed group declarations need their own decision. The existing public slots accept a flat list of branches and destinations. These declarations carry presentation intent to the native owner selected by the composition.

## Apple-first gap matrix

| Area | Public UIKit and automatic outcomes | Independent bar today | Paired shell today | Dart intent and compatibility decision |
| --- | --- | --- | --- | --- |
| Scroll minimization | iOS 26+ controller policy supports automatic, never, on-scroll-down and on-scroll-up where the presentation supports it. UIKit chooses the collapsed presentation and drives reversal, safe-area changes and taps. Apple illustrates scroll-down for TV browsing and inline media controls. [WWDC25 UIKit design](https://developer.apple.com/videos/play/wwdc2025/284/) | From iOS 26 the route-local controller observes the active ordinary scroll when requested. Detached Search uses its own result pane. | The optional paired policy applies to the native controller. An eligible primary scroll view already has a native viewport path. | Admitted in both compositions. Omission keeps the native default for the composition. Earlier systems preserve the expanded selector. UIKit decides whether the current window and pane can collapse. See the release record for gesture and pane coverage. |
| Visibility and coverage | iOS 18+ controller APIs can hide the active tab bar. Sidebar visibility is separate. UIKit also covers underlying chrome during presentations. HIG favors stable top-level navigation, with temporary modal coverage. [UIKit controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller) · [Tab bars HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars) | The app supplies its Scaffold slot. Detached Search already manages the origin AppBar while Search is active. | The paired bar occupies the shell viewport. The current route/presentation contract determines coverage. | Keep existing route and modal composition for a photo viewer, checkout or sign-in. Defer an explicit route-scoped policy until an embedded immersive flow proves the need and tab/sidebar/older iOS behavior is specified. Scroll collapse and system visibility callbacks stay host-owned. |
| Bottom accessory | iOS 26+ `UITabAccessory` hosts a view and supplies a regular or inline environment. UIKit moves the same accessory above or inline with the bar and may place regular content at the controller bottom. Effective presentation varies with window and active chrome. [UIKit accessory](https://developer.apple.com/documentation/uikit/uitabaccessory) · [WWDC25 UIKit design](https://developer.apple.com/videos/play/wwdc2025/284/) | Ordinary Scaffold composition can put app controls in its body. The detached controller does not manage ordinary content. | Experimental paired slot with a retained builder and the native regular/inline placement. | UIKit owns motion, background, hit region and available bounds. The app makes the shared actions reachable in ordinary content on every runtime. |
| iPad mode and compact subset | iPadOS 18+ modern tabs support automatic, tab bar and tab/sidebar modes. Automatic can resolve to tab/sidebar for groups. The compact filter selects **root-level** tabs, with all available by default. UIKit applies the window adaptation. In UIKit, legacy More exists for overflowing view controllers. Apple advises avoiding overflow. [UIKit controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller) · [WWDC24 tab and sidebar](https://developer.apple.com/videos/play/wwdc2024/10147/) | Standalone mode maps to the controller on iOS 26+; earlier iOS keeps the expanded flat selector. The ordinary body remains app-owned. | The flat controller supports mode for its fixed 2–5 branches. There is no explicit compact filter. | Flat mode is admitted in both compositions. Evaluate `compactTabIds` with grouped navigation, an accessible route to omitted content, and resize selection rules. iOS/iPadOS 17 and earlier and Android use the same reachable compact information architecture through ordinary destinations and branch routes. |
| Groups and sidebar | iPadOS 18+ groups can contain children and have a default child. A managing navigation controller can display ancestor and leaf controllers as a stack. iOS 26 adds selectable sidebar groups, 26.1 adds initial collapse, and 27 adds sidebar availability and placement APIs. A sidebar-only app layout is a split-view concern in HIG. [UIKit group](https://developer.apple.com/documentation/uikit/uitabgroup) · [WWDC25 adaptive UIKit](https://developer.apple.com/videos/play/wwdc2025/282/) · [Tab bars HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars) | No grouped pane ownership. | Independent retained branch navigators, fixed membership, no UIKit group graph. | Review an initial single-level group with a landing/default child and declared compact access. Probe native selection when a child loses visible placement. Defer native managed ancestor-stack composition and group-as-destination until routing and back ownership are agreed. |
| Customization and identity | iPadOS 18+ UIKit persists customization per controller identifier. `UITab` supplies stable identity and hide permissions/defaults. `UITabGroup` exposes child reorder and display order. Placement controls movement and removal from the strip. Hiding in the sidebar and removing from the strip are distinct. [UIKit controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller) · [UIKit tab](https://developer.apple.com/documentation/uikit/uitab) · [WWDC24 customization](https://developer.apple.com/videos/play/wwdc2024/10147/?time=758) | App controls its fixed list. | Current root handles are session-scoped and indexed. No persistent customization. | Stable app tab IDs and a shell customization ID. Let UIKit persist edits and reorder its presentation while Dart branch indices stay canonical. Require a reachable landing destination. Add user hiding only after active/last-visible selection and restore are verified. Older systems and Android retain the authored compact navigation. |
| Subtitle and tab placement | iOS 18+ `UITab.subtitle` appears in specific contexts such as the sidebar. Native placement distinguishes default, optional, movable, pinned trailing, fixed and sidebar-only. A pin and iOS 27 prominence express different intent. [UIKit tab](https://developer.apple.com/documentation/uikit/uitab) | Native item title and icon, no subtitle contract. | Legacy items or flat modern Search array. No configured placement. | Offer `sidebarSubtitle` as supplementary metadata and a small `placement` enum for the customization slice. Put essential information in the title or content. UIKit can render a single title in compact or fallback presentations. |
| Prominent tab | iOS 27+ can emphasize one tab where supported. Apple describes keeping the prominent tab visible during scroll collapse. With a nil identifier, an eligible auto-activating system Search tab can receive the system treatment. [UIKit controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller#Accessing-the-tab-bar-controller-properties) · [WWDC26 UIKit](https://developer.apple.com/videos/play/wwdc2026/278/?time=653) | Experimental direct-footer mapping on iOS 27+ uses the existing route-local controller. | Experimental paired mapping on iOS 27+ uses the current branch’s native tab identifier. | `IOSNavigationBarOptions.prominentDestinationIndex` addresses one ordinary destination in either composition. Clearing restores the UIKit default. Earlier iOS and Android keep an ordinary destination. |
| Search role and options | `UISearchTab` has a localized title/image on iOS 18+. iOS 26 adds auto-activation and prior-tab restoration when search is cancelled. Its public system identifier begins at 26.4. UIKit adapts the field and affordance to the window. [UIKit Search tab](https://developer.apple.com/documentation/uikit/uisearchtab) · [Auto-activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch) · [Search fields HIG](https://developer.apple.com/design/human-interface-guidelines/search-fields) | iOS 26+ detached launcher, retained app body, existing AppBarSearch editor/results. Earlier iOS, Android and non-capable hosts use the declared ordinary destination. | iOS 26+ integrated launcher or persistent browse, with selection committed by the app and an ordinary fallback. | The launcher is the default. Paired `automaticallyActivatesSearch: false` opens authored browse content. Dismissal keeps Browse selected. Standalone keeps the detached launcher. Suggestions, recent queries, tokens and scopes are separate `AppBarSearch` questions. Preserve accessible search content in the ordinary fallback. |
| Bar and per-item appearance | `standardAppearance` from iOS 13 and `scrollEdgeAppearance` from iOS 15, with selected-item overrides. Apple's detailed docs specify that a standalone bar uses standard appearance. A controller-managed edge can use a transparent derivation when unset. UIKit selects stacked, inline and compact-inline item appearances and normal, selected, disabled and focused state. Legacy backgrounds, shadows, indicators and offsets exist. Apple advises removing overrides that interfere with Liquid Glass and scroll edges. [Scroll-edge appearance](https://developer.apple.com/documentation/uikit/uitabbar/scrolledgeappearance) · [UIKit bar appearance](https://developer.apple.com/documentation/uikit/uitabbarappearance) · [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) | UIKit appearance and application palette. The ordinary bar uses the standard appearance. Eligible iOS 26+ body scroll can draw behind the floating bar. | UIKit appearance and application palette. Eligible branch content participates in native scroll edges. | System-managed appearance and adaptive state stay automatic. Preserve semantic tint. Keep legacy surface overrides and layout/state token matrices outside this proposal. Their presence in the SDK does not establish a mapping across current system presentations. |
| Item and badge styling | `UITabBarItem` supports titles, images, selected images, badge values, badge background/text attributes and per-item appearance. Modern `UITab` provides title, symbol and badge value, plus a selected image from iOS 26.1. HIG reserves badges for important information and favors legible system treatment. [UIKit item](https://developer.apple.com/documentation/uikit/uitabbaritem) · [UIKit tab](https://developer.apple.com/documentation/uikit/uitab) · [Tab bars HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars) | Adaptive symbols, selected icon, label, enabled state and native badge string. Detached role has existing Search and selected-image boundaries. | Same intent via legacy items or modern Search tabs with a selected-image workaround on iOS 26.0. | Continue public icon/label/selected icon, disabled and badge values. Assess badge tint only if a real semantic intent survives native strip, sidebar and Search with contrast and spoken meaning. Fonts, positional offsets, indicator imagery and independent per-state styling remain outside the initial surface. |

## Material native inventory

Both Android compositions use MDC 1.14.0 `BottomNavigationView`. The
current mapping covers native sizing, checked and disabled menu items,
ordinary and selected glyphs, labels, tooltips, badges, appearance
tokens and application callbacks. Standalone reserves the locally
resolved system inset. Paired uses its native viewport and M3
measurement. Native Search uses the app's ordinary destination on
Android. Material's expressive layout can change item geometry with
available width and font scale. [Material implementation and design](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomNavigation.md)

Material also exposes active indicator dimensions and shape, icon
gravity, item padding, text appearance, label scaling and transitions.
The framework uses the native defaults for those policies. A separate
Material navigation rail or drawer would need a responsive destination
projection with its own compact route and Back tests. The existing iOS mode and
minimization declarations keep the ordinary Material bar. Native iOS
Search uses the app’s ordinary Android destination. Future iOS-specific
capabilities have proposed Android fallbacks in the matrix above. [Android BottomNavigationView](https://developer.android.com/reference/com/google/android/material/bottomnavigation/BottomNavigationView) · [Android NavigationBarView](https://developer.android.com/reference/com/google/android/material/navigation/NavigationBarView)

## Proposed Dart surface

Flat mode, minimization and indexed prominence are public. The paired accessory names are public. ID-based routing examples use proposed names. The examples use the existing route-first shell, Scaffold slot and selection flow. Leaf labels and icons continue to come from the matching `NavigationDestination`.

### Flat shell and scroll intent

```dart
return NavigationShell.builder(
  branches: [
    NavigationBranch(routes: browseRoutes),
    NavigationBranch(routes: savedRoutes),
  ],
  builder: (context, shell) {
    return Scaffold(
      body: shell,

      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: shell.goBranch,
        ios: const IOSNavigationBarOptions(
          mode: .tabSidebar,
          minimizeBehavior: .onScrollDown,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.explore,
              sfSymbol: SFSymbols.safari,
            ),
            label: 'Browse',
          ),

          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.bookmark,
              sfSymbol: SFSymbols.bookmark,
            ),
            label: 'Saved',
          ),
        ],
      ),
    );
  },
);
```

- `IOSNavigationBarOptions.mode` is optional. An omitted mode keeps UIKit's default presentation. Explicit values are `automatic`, `tabBar` and `tabSidebar`. Use `tabBar` for a small flat information architecture and `tabSidebar` for an app offering both presentations.
- `minimizeBehavior` is independent of identity and mode. Omission inherits the native default. Explicit values are `automatic`, `never`, `onScrollDown` and `onScrollUp`. A catalog or news feed can opt into scroll-down. A bottom-anchored conversation can consider scroll-up. UIKit resolves the active presentation and owns its scroll reaction.
- `NavigationBranch.id` is optional for existing callers. Require an explicit stable ID for every branch in a shell using ID-based options or persistence. Its scope is the shell, its value is independent of labels, keys, route positions and native handles, and it remains fixed for the mounted branch. The first cut still uses the existing branch key for Dart retention and the existing index for app selection. UIKit delegate events map a tab back to that branch.
- Use modern `UITab` on iOS 18+ only where the requested presentation and all existing item semantics have a verified mapping. Prove disabled appearance and accessibility on 18.0–18.3 (`UITab.isEnabled` starts in 18.4), plus selected images before 26.1. If modern presentation cannot preserve an existing declaration, use the legacy flat fallback for the affected declaration/runtime and document the boundary. Evaluate a concrete primary probe before settling that fallback. A tap veto alone fails to preserve disabled appearance and semantics.

#### Forwarding and migration

- The constructor type gives `ios: const .new(minimizeBehavior: .onScrollDown)` the same meaning as `ios: const IOSNavigationBarOptions(minimizeBehavior: .onScrollDown)`. Paired migration moves the entire options value from `NavigationShell.builder` to its direct Scaffold footer.
- Pairing already receives the shell and footer together. Resolve the single declaration there and pass it into the existing paired shell projection. The current metadata keys and controller setters can carry both options. Keep branch selection, primary scroll association and UIKit attachment in their existing owners.
- The owner approved the paired footer as the only source. Its options reach the existing paired metadata encoder and UIKit controller.
- On iOS 26 and later, the standalone controller explicitly observes the active sibling scroll and projects UIKit's content guide into the route. Back stays with the outer route. [UIKit controller policies](https://developer.apple.com/documentation/uikit/uitabbarcontroller) · [Standalone probe](phase_15_ios_standalone_tab_containment_2026-11-20.md)

### iPad library and personalization

```dart
const libraryPresentation = IOSNavigationBarOptions(
  mode: IOSTabPresentation.tabSidebar,
  compactTabIds: ['home', 'library'],
  groups: [
    IOSTabGroup(
      id: 'library',
      label: 'Library',
      icon: Icon.adaptive(
        material: Icons.library_music,
        sfSymbol: SFSymbols.musicNoteList,
      ),
      childIds: ['albums', 'artists'],
      defaultChildId: 'albums',
      allowsReordering: true,
    ),
  ],
  customizationId: 'music.main.v1',
);
```

In this example the canonical branches are Home, Albums and Artists. The proposed group declaration adds a presentation node for Library and uses Albums as the default Library branch. Albums includes links to both Albums and Artists content in compact and fallback navigation. Before admitting this shape, verify that UIKit can present the Library root and select its leaf using the shell's existing independent pane controllers. If that requires a shared managing navigation stack, pause the group slice for an ADR decision. Use a flat Library branch with ordinary internal routes until that decision.

The initial grouped surface would put typed per-branch iOS presentation options on `NavigationBranch` (`sidebarSubtitle` and later `placement`). Start placement with `automatic`, `fixed`, `optional` and `sidebarOnly` where each has a validated reachable fallback. Add movable or pinned treatments only when a use case needs those distinct constraints. Introduce `allowsHiding` and `hiddenByDefault` in the sidebar user-hiding slice, separate from removing an optional tab from the strip.

Reject empty and duplicate IDs, unknown references, duplicate group membership and filters that reference child IDs. Define which branch stays active when a compact resize hides a presented leaf, when a user hides the active destination, and when restored preferences refer to a removed ID. Preserve retained routes whenever the logical branch survives. For fallback, require a reachable flat projection of two to five ordinary destinations and an in-branch route to each essential hidden section. The proposed projection uses the authored compact ID list, with a group entry displaying its own label and icon and opening its default branch. For this app, a deep link to an artist must work through Library in the flat projection. The routing and selection mapping needs agreement before lifting any existing branch-count limit. [Apple's iPad sidebar integration guide](https://developer.apple.com/documentation/uikit/elevating-your-ipad-app-with-a-tab-bar-and-sidebar)

The app authors defaults and stable identifiers. UIKit owns display order and edit persistence through `customizationIdentifier` and native placement/hide permissions. Natively translates native events to existing branch identity. Raw display-order arrays, sidebar flags, resolved layout, controller callbacks and reset implementation details stay private until an app-facing use case establishes a need for them. Verify relaunch, adding newly authored IDs across app versions, removed IDs, locale changes and user reset. Dynamic mutation of a mounted Dart branch list remains outside this slice.

### Mini-player, Search and prominent destination

```dart
final playerPresentation = IOSNavigationBarOptions(
  minimizeBehavior: IOSTabBarMinimizeBehavior.onScrollDown,
  bottomAccessory: (context, placement) {
    return MiniPlayer(compact: placement == IOSTabAccessoryPlacement.inline);
  },
);
```

`IOSTabAccessoryPlacement` exposes `regular` and `inline` to the builder for the same active content. UIKit sizes and moves the accessory. A trait change can rebuild the subtree at the existing host identity. In a media app, the app uses a shared playback controller and keeps Now Playing available in Library or a normal app-owned control when an accessory is unavailable. If needed for that layout choice, expose a read-only effective accessory capability through the paired shell environment. A host capability alone cannot prove placement in the current window. Determine the capability contract after observing iPad top-bar/sidebar, bar hidden, keyboard and modal behavior. Validate state, focus, dismissal, content padding and touch targets through regular/inline transitions.

For a Chats app with an app-owned IndexedStack, use the existing final Search launcher and the same `AppBarSearch` query/results contract. Supply ordinary Search content for earlier iOS and Android. For a store with categories before text entry, a paired footer can declare `automaticallyActivatesSearch: false`. The browse route supplies the explicit editor action and the ordinary fallback. The Search branch remains after dismissal. Suggestions, scopes and recent searches remain separate AppBarSearch capabilities.

A live-scores app with Live as its second destination can request `IOSNavigationBarOptions(prominentDestinationIndex: 1)`. A tap follows the composition’s existing selection contract. With the option omitted, UIKit can apply its default Search emphasis. Earlier runtimes retain the ordinary Live tab and access to the same route. [Prominent destination](../NAVIGATION_BAR.md#prominent-destination)

## Phase order and review decisions

The paired and standalone implementations share the footer declaration.
The release checks cover both minimization directions on eligible iPhone
content, paired and detached Search, branch Back, and regular and narrow
iPad windows. The narrow paired Back check compared UIKit and Natively
in the same window. Spoken accessibility and broader runtime coverage
remain open. [Release checks](phase_15_navigation_bar_release_checks.md#apple-first-native-api-sequence)

Decisions for the next acceptance review:

| Capability | Proposed decision and proof required |
| --- | --- |
| Grouped tabs and compact adaptation | The approved capability-9 slice projects one route-first Library branch into a native iPad sidebar. The same Navigator owns section links, incoming paths and Back. Customization, nested groups and live group identity changes remain deferred. [ADR-0055](../adr/0055-grouped-navigation-and-compact-routing.md) |
| Customization | Start with native reordering and persistence under a versioned customization identifier. Translate user interactions to canonical branch IDs. Require one fixed landing destination. Admit hiding separately after UIKit active-destination and last-visible behavior is verified. The proposed fallback when the active item disappears is the fixed destination, with a single ordinary selection intent and retention of the previous route. |
| Hosted accessory | One experimental retained subtree in a paired shell or a direct standalone footer, admitted through the ADR-0045 amendments. UIKit owns placement and motion. The public-entry device checks record interaction, retention and fallback. [Paired checks](phase_15_navigation_bar_release_checks.md#paired-bottom-accessory) · [Standalone checks](phase_15_navigation_bar_release_checks.md#standalone-bottom-accessory) |
| Persistent Search | Experimental for paired shells on iOS 26+. Real browse, keyboard, query, results, dismissal, Back and omitted launcher checks passed. Older iOS and Android keep the ordinary browse route. Standalone keeps its existing launcher. [Release checks](phase_15_navigation_bar_release_checks.md#paired-persistent-search) |
| Prominence | The indexed mapping is experimental in both compositions. Stock UIKit confirmed that emphasis can change while the same tab stays selected. The paired and standalone release checks record actual selection, Search, scrolling and clear behavior. [Release checks](phase_15_navigation_bar_release_checks.md#ios-27-prominent-destinations) |
| Visibility, sidebar extension and appearance | Keep modal/route composition for coverage. Require a concrete case for route-scoped bar/side­bar visibility, iPhone sidebar placement, sidebar actions, headers, drops or nested groups. Keep adaptive iOS state and Material geometry with their native components. Evaluate badge tint only with a semantic use case and contrast and spoken evidence. |

1. **Flat controller foundation and iPad mode.** ADR-0053 admits the current flat mode and minimization. Review the footer declaration and reserve stable Apple identity for options that require it. Preserve route-first keys, retained roots, index callbacks, programmatic selection and app veto. Use a bounded modern flat path that proves icon, disabled, badge, selection and native Search behavior on its admitted OS range. Confirm iPad bar/sidebar presentation and resize against native references. Leave release acceptance tracked independently.
2. **Paired minimization.** Reuse native primary-scroll ownership. Validate expanded/collapsed geometry, safe area, rotation, RTL, large text and VoiceOver, both scroll directions, overlays, branch retention, Search activation and closing. Check compact iPhone, regular and compact iPad windows, and the defined expanded fallback. Follow native scroll and view-controller lifecycle with an empirical probe only where the platform contract leaves a material ambiguity.
3. **Grouped and compact navigation, then customization.** Validate one group with two leaves, default branch, compact fallback, window resize, inactive route retention and accessibility. Obtain an ADR decision for managing stacks or any change to identity/routing. Then verify UIKit-persisted reorder/strip removal, sidebar hiding and reset through app relaunch. Treat selectable group landing pages, nested groups, sidebar header/footer/actions, drop handling, explicit sidebar placement and live branch graph changes as separate decisions.
4. **Hosted accessory.** ADR-0045 uses one retained subtree through measured regular and inline bounds in either direct footer composition. Release checks track runtime, focus and app fallback evidence independently of the group implementation.
5. **Scoped appearance, Search extensions and iOS 27 prominence.** Start from the existing palette and badge value. Review targeted badge/tint intent only after observing contrast and behavior in the current strip, edge, sidebar and Search roles, including reduced transparency. The paired persistent Search policy has its own verified UIKit mapping. Indexed prominence has an independent iOS 27 mapping in both compositions. Earlier iOS and Android retain the ordinary destination.

### Scoped badge tint probe

Stock UIKit rendered a scoped blue, green and purple badge background in
light, dark and increased-contrast mode on the iOS 27 compact strip.
`UITabBarItem.badgeColor` and white foreground attributes changed the Inbox
badge while Saved retained UIKit styling. `UITabBarAppearance` changed both
ordinary badges and also reached the separate native Search badge on
iOS 26.4. The three authored colors against white have contrast ratios of
7.46:1, 7.62:1 and
10.04:1, respectively. These are palette calculations and cover the
tested colors only.
[UIKit item badge color](https://developer.apple.com/documentation/uikit/uitabbaritem/badgecolor) ·
[UIKit badge appearance](https://developer.apple.com/documentation/uikit/uitabbaritemstateappearance/badgebackgroundcolor)

The docked iPadOS 26.4 sidebar retained UIKit's number treatment. For each
appearance mode its badge pixel crop was identical with default styling,
the per-item override and the bar-wide override. The public `UITab` badge
value carries the count or text. iPadOS 27 sidebar tint remains unverified.

On Android API 37, stock Material 1.14.0 used the same three scoped
`colorError` backgrounds and white `colorOnError` text. Its badge crops
matched with theme attributes alone and with the public `BadgeDrawable`
setters applied. The setters give a retained Natively bar a way to apply
the existing semantic pair without rebuilding menu items. The existing iOS
accent and primary colors represent destination selection. UIKit continues
to use its native badge colors when the app sets `ColorScheme.error`
and `onError`. ADR-0059 records the separate badge-specific opt-in under
consideration for `UITabBarItem`-backed paths.
The approved Android mapping passed live transitions through all
three colors and reset to Material's default on clearing the pair.
The accessibility tree still exposed `Library, 8` and `Search, 4`.

The retained modern UIKit strip and Search did not update reliably.
Natively delivered all four palettes on iOS 26.4, while the regular
and Search badge pixels retained the dark tint on the next increased
contrast scope. Stock UIKit on iOS 27 reproduced the retained color
with its public appearance APIs. Changing the scroll-edge appearance
restored the native default on clearing. Per-item color, layout
invalidation, the order of applying interface style, and deferring the
appearance until after the trait change did not establish correct live
color updates. Keep native styling on the docked sidebar and on
unverified UIKit paths. Spoken output stays open.
[UIKit tab](https://developer.apple.com/documentation/uikit/uitab) ·
[Material BadgeDrawable](https://developer.android.com/reference/com/google/android/material/badge/BadgeDrawable#setBackgroundColor(int))

Each implementation slice belongs to `natively_widgets` for declarations and app intent, the existing projection and transport boundary for capability and data, and the UIKit host for presentation. Review any ABI change in the ADR before implementation. For each slice verify declared behavior separately from native geometry, input, accessibility and runtime availability. Update the supported surface after that evidence passes. [Platform capabilities](../PLATFORM_CAPABILITIES.md) · [Compatibility alternatives](../COMPATIBILITY.md#native-alternatives-across-platforms-and-runtime-versions)

**Flutter API verified** — The existing complete `NavigationBar`, `NavigationDestination`, theme and route-first audits apply. The proposal uses Natively-specific shell and branch extensions and adds no Flutter constructor parameters. **Flutter baseline** — Flutter 3.47.2 / Dart 3.13.2 at `d3b14c876900e553bc736ca19295fc09e3853e8e`. **Intentional deviations** — UIKit-native sizing, labels, adaptive iPad chrome, scroll response and Search, with scoped platform behavior owned by UIKit. The pinned Material appearance inventory keeps its existing classification. [API fidelity inventory](../API_FIDELITY.md#navigationbar--adr-0053)

**Deferred** — Nested groups, authored compact subsets, customization, standalone accessories, route-scoped visibility, live branch mutations, advanced sidebar content and placement, persistent standalone Search, additional Search input options, and cross-presentation badge tint. **Outside the proposed surface** — public controller or trait handles, replayed transition and customization state, app-drawn Liquid Glass, UIKit appearance-dictionary passthrough, and per-state geometry.

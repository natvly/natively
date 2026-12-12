# ADR-0042: Native AppBar large titles — staged Android mapping

## iOS 27 interactive Back to a barless page

On iOS 27.0, UIKit can reparent its expanded title for a second interactive
pop after cancellation and position it above the title's native clipping
boundary. Stock UIKit and FreshLine reproduced the same 46-point vertical
shift with a full-bleed primary scroll view. Starting the primary scroll
viewport below the measured bar kept its title intact, held the payout row
and receiving page at their original height, and preserved UIKit's horizontal
gesture, Back item, and vertical title collapse and expansion.

The same clipping was recorded after a Profile launch on an iPhone running
iOS 27.2.1 (24B156). The iOS 27.1 iPhone Duo simulator did not reproduce it
in its tested layout. The owner approved enabling the fallback on exactly
27.2.1 for a device trial. The existing 27.0 range stays enabled.

For a pushed ordinary page using a controller-managed expanded title with a
barless page immediately below it, an affected iOS host may recommend a
below-bar primary viewport. The existing Scaffold body obstruction uses the
measured UIKit top padding for this fallback. The page and its background
still fill the presentation. The primary scroll remains nominated to UIKit
and receives automatic insets for its new viewport. Managed scroll content
stops below the compact bar for this configuration. Explicit
`extendBodyBehindAppBar: true` keeps the full viewport and UIKit's original
behavior. UIKit owns the entire interactive pop; geometry is never switched
as part of the gesture.

The iOS host supplies the recommendation with the route metrics generation.
An optional epoch-scoped bootstrap opt-in admits navigation metrics v4,
whose body is identical to v1 and whose version denotes the below-bar
recommendation. Only positive page recommendations use v4. Other route
metrics, sheet offers, commands, Android hosts, and legacy pairings keep
their existing bytes. Root environment packets are unchanged.

- Status: **Accepted for stage 1, owner 2026-10-23; stage-1 implementation and integration verified on iOS 26.4/27.0 and Pixel_9_Pro_Fold. Stage-2 decisions 1–6 accepted by the owner 2026-10-24, with decisions 1–2 amended by accepted amendment C (envelope inside Scaffold, natively measured bar heights); stage 2 is implemented with retained acceptance evidence. The owner-approved MDC 1.14.0 Expressive migration is in progress; static fitting and fresh collapse acceptance remain open. Static intrinsic fitting below is owner-approved (2026-10-27); implementation acceptance remains in progress.**
- Date: 2026-10-23
- Scope: Phase 15 AppBar extension; neither this subphase nor Phase 15 is complete.
- Evidence: [disposable probes](../tasks/stage_3_appbar_evidence/large_titles_2026-10-23/README.md).

## Problem and existing owners

AppBar currently projects a plain Text title and retained leading/action items into
the route's UIKit navigation bar or Android Toolbar. It has no large-title switch.
On iOS, `configureContentScrollViews` already associates the primary scroll view
using `setContentScrollView(_:for: .top)` and automatic inset adjustment. On Android,
Scaffold allocates a structural toolbar slot (56 logical pixels by default).
`NativelyScrollView` owns scrolling but does not implement the nested-scrolling child
contract. Existing CoordinatorLayout usage in sheet containment does not supply a
collapsing page app bar.

Existing abstractions inspected:
- AppBar/Scaffold layout and hosted IconButton projection;
- IOSAppBarStyle, IOSBarActionGroup and IOSBarItemStyle;
- NativelyPageNavigation, route controllers and per-sheet navigation containment;
- primary-scroll association, native environment/viewPadding reporting;
- Android page Fragment/Toolbar ownership and NativelyScrollView;
- MDC 1.13.0 CoordinatorLayout/AppBarLayout/CollapsingToolbarLayout.

Reason for new public types: title intent and Android-specific configuration have
no existing typed owner. Extend AppBar and its existing route chrome projection;
do not introduce a second navigation owner, renderer or scroll controller.

## Approved stage-1 API and validation

```dart
enum AppBarTitleSize { standard, medium, large }
enum IOSLargeTitleDisplayMode { always }
enum AndroidCollapsingSize { medium, large }

// New immutable value type; null means use titleSize.
const AndroidAppBarStyle({AndroidCollapsingSize? collapsingSize});

AppBar(
  title: const Text('Documents'),
  titleSize: AppBarTitleSize.large,
  ios: const IOSAppBarStyle(
    largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
  ),
  android: const AndroidAppBarStyle(
    collapsingSize: AndroidCollapsingSize.large,
  ),
)
```

The declaration above is the approved stage-1 shape. `collapsingSize` selects the MDC style; collapse itself is deferred to stage 2.
`AppBar.titleSize` is non-null and defaults to `standard`; `android` is nullable;
`IOSAppBarStyle.largeTitleDisplayMode` and `AndroidAppBarStyle.collapsingSize` are
nullable. Extend IOSAppBarStyle equality/hashCode; AndroidAppBarStyle compares all
fields by value. Enum identities are transport-independent public values.

| Selection | UIKit | Android |
|---|---|---|
| standard, no tuning | Existing small title; explicit `.never` | Existing Toolbar/56-point default slot, unchanged |
| medium, no tuning | `.always`, UIKit large title | Static expanded MDC 1.13 Material3 medium style |
| large, no tuning | `.always`, same UIKit large title | Static expanded MDC 1.13 Material3 large style |
| medium/large + iOS always | Explicit `.always` | Android selection unchanged |


**Medium and large intentionally look the same on iOS.** `title` remains the same
plain Text for expanded and collapsed presentation; no second `largeTitle` widget.
Native typography owns expansion/collapse. No arbitrary title-height parameter.
Explicit Text styling is applied to both native title appearances. The native
regression compares the expanded and collapsed font configuration with an
independent UIFont (22-point bold), and verifies that clearing restores defaults.
This is a configuration assertion, not a claim of pixel-identical Flutter typography.

Validate configuration on both platforms, before native mutation:
- standard plus either non-null platform tuning is contradictory: name the field
  and tell the caller to select medium/large or remove the tuning;
- Android collapsingSize, when supplied, must equal titleSize (medium or large).
  Reject mismatch rather than applying hidden platform precedence;
- non-null toolbarHeight with medium/large is rejected: the selected native style determines height (Dart allocates the fixed
  expanded height on Android in stage 1). Standard retains the existing platform rules;
- retain all existing title, leading, action-group and per-item validation;
- unsupported iOS scroll compositions must fail explicitly, not leave a bar that
  silently cannot collapse. Initial admission is one vertical primary scroll view,
  or a non-scrolling body. Nested horizontal/competing primary scroll owners remain
  outside this slice until independently verified.

The first `android:` config establishes the same pattern as `ios:`: typed,
immutable, value-equal, structurally validated on both platforms, and emits native
properties only on its target platform. Valid foreign-platform tuning is an
explicitly documented no-op. Device availability checks apply on the target OS.
An empty config is valid and equivalent in rendering to no config.

### iOS automatic and inline: decisions that must not be hidden

Apple's `.automatic` inherits from the preceding navigation item. That conflicts
with explicit route intent. **Omit automatic** from the public enum;
null resolves deterministically from titleSize. An alias named automatic that
actually means always/never would misrepresent UIKit. No predecessor inspection,
state cache or inheritance emulation is proposed.

Apple's `.inline` does **not** mean the conventional small title (that is `.never`).
It uses a large title at the top, reverts to always with a back button and can move
leading/centre items to overflow. It is available from iOS 17. Preserve that meaning
if admitted; use the existing numeric OS capability reporting for availability,
never a localized version string. Current dynamic-mode probes do not establish
fresh-route inline layout or all overflow interactions. The owner deferred inline;
it is absent from the stage-1 API.

## Platform mapping and layout ownership

### UIKit

Set `prefersLargeTitles` on the existing navigation controller before its first
large-title route is shown, and set every item's mode explicitly. Apply the same
mapping to ADR-0040's per-sheet navigation controllers. A standard route always
gets `.never`, even after a large route. Do not toggle controller-wide capability
based on the currently visible route during an interactive pop.

UIKit owns bar height, title transition, scroll-edge treatment, content inset
adjustment and native swipe navigation. Dart owns body composition/constraints.
Natively associates the existing primary scroll view and reports the actual route
environment; it does not compute a second bar inset or replay scroll offsets.
The probe's temporary mode tags and programmatic scroll offsets are instrumentation,
not proposed production machinery.

Direction follows the existing route direction at the navigation-controller trait
boundary on iOS 17+. A bar-only override is insufficient: UIKit places expanded
titles in the content scroll view on iOS 26+, as described in Apple's
[UIKit update](https://developer.apple.com/videos/play/wwdc2025/284/).
Independent scrolling-container probes on iOS 26.4 and 27.0 verified fresh LTR,
fresh RTL and updates in both directions with the controller trait override.
Standard routes remove this override and retain their existing semantic mapping.
No title positioning, symbol mirroring or scroll replay is introduced. iOS 16
large-title direction remains unverified and is not claimed by these results.

Real-touch evidence shows 106-point expanded and 54-point collapsed bars on the
tested iOS configurations. These are observations, **not constants**. Safe-area
and viewPadding values follow UIKit. Non-scrolling content consumes the existing
safe-area contract once. A large title is a native presentation preference, not
a promise of constant expanded height in every UIKit lifecycle state.

### Android stage 1 — fixed expanded chrome within Dart layout

The owner approved a static medium/large mapping, subject to a focused native
feasibility probe on Pixel_9_Pro_Fold (`emulator-5554`). Dart allocates the complete
expanded height from MDC 1.13 resource dimensions; the native component fills that
slot. There is no collapse, nested-scroll extension, CoordinatorLayout body
ownership, or exception to Dart structural layout. If faithful native rendering
cannot work under this ownership, stop rather than approximate it.

iOS native scroll collapse versus Android static expansion is an intentional,
temporary platform deviation. The feasibility probe passed all eight size/direction/brightness cells. MDC 1.13
`m3_appbar_size_medium` and `m3_appbar_size_large` alias the tokens
`m3_comp_app_bar_medium_container_height` (112dp) and
`m3_comp_app_bar_large_container_height` (152dp), respectively, in
[appbar/res/values/tokens.xml](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/appbar/res/values/tokens.xml).
Dart uses these pinned logical dimensions; native typography remains MDC-owned.
A stable native leaf container holds the retained Toolbar. In medium/large it
hosts that Toolbar inside the native CollapsingToolbarLayout style; without an
AppBarLayout parent no collapse offset listener is installed. Standard retains
its ordinary Toolbar filling the slot. Style changes may replace the internal
MDC title container, but retain the Toolbar, menu items and registered leaf.
This is native leaf composition, not body or structural layout ownership.

### Android stage 2 — deferred, NOT approved

The analysis below is retained for a separately approved follow-up. It does not
authorise implementation or a layout-ownership exception in stage 1.


Use the documented MDC hierarchy within the existing route container:
CoordinatorLayout containing AppBarLayout/CollapsingToolbarLayout/MaterialToolbar,
plus the route body with appbar_scrolling_view_behavior. Reuse native leading/menu
items and their callbacks. Keep the existing standard Toolbar path unchanged.
MDC 1.13.0 styles are the scope; adopting newer Expressive/flexible styles is a
separate theme/API decision, not an implicit library upgrade.

The current Dart 56-point toolbar slot **cannot coexist** with an additional native
collapsing envelope: that would double-count chrome. For medium/large only, propose
a native-owned route chrome envelope. It owns bar position/height and the body's
viewport placement/clipping during collapse. Dart continues to lay out all ordinary
body widgets inside the supplied viewport constraints. Native ownership does not
extend to Row/Column/Flex or arbitrary Dart child layout.

The probe's CoordinatorLayout measures a stable body viewport against the collapsed
bar and offsets its top during expansion (the body's far edge can extend beyond the
visible clip). Preserve native behavior; do not shrink/re-layout the Dart tree at
every animation tick. Report the actual measured viewport through the existing
route/environment geometry owner when its constraints change, and use native
placement/clipping for intermediate collapse. Do not add expanded height to
viewPadding *and* subtract it from the body. System insets remain separately owned
by the existing edge-to-edge environment path.

This is a proposed narrow exception to the current structural-toolbar ownership in
LAYOUT.md. Before implementation, approve its exact viewport/coordinate contract,
including fixed bottom content, SafeArea, extendBodyBehindAppBar, IME and sheet
containment. The overlay probe establishes the native geometry, not that integration.
If existing route metrics cannot express it coherently, return for ADR review before
adding transport fields or reconciliation machinery.

The actual NativelyScrollView did not dispatch nested scrolling, so body drags did
not collapse the bar in any tested configuration. Extend its existing native scroll
owner with Android's NestedScrollingChild3/helper contract (touch and non-touch
pre/post scroll, consumed deltas, fling and stop). AppBarLayout consumes its own
portion; NativelyScrollView consumes the remainder. No Dart per-frame coordination,
second scroll view, offset replay, timer or new synchronization state machine.
That extension requires independent gesture/physics tests before acceptance; the
current probe did not implement it.

Ownership analysis:
- Dart owns public configuration, widget identity, body structure and layout inside
  supplied viewport constraints.
- Natively owns native-resource identity, projection, primary-scroll association,
  validated transport and reporting measured viewport/environment changes.
- UIKit owns navigation bar geometry, title transitions, scroll insets and iOS
  gestures; Android/MDC owns collapsing chrome and nested-scroll consumption;
  the existing Android scroll view retains content scrolling.
- Existing page/Fragment/navigation owners retain route lifecycle and back policy.

Platform requirement: native collapsing components need their real scroll and
containment contracts. Existing ownership is insufficient on Android because a
fixed Dart slot and a non-nested scroll child cannot express that contract.

## Phase 14 audit — stage 2 analysis, no new navigation coordination

For stage 1, keep the existing fixed Dart toolbar allocation and existing native
scroll owner. Only the selected fixed height changes. The replacement and
nested-scroll extension analysed below are deferred to stage 2.


| Question | Task-scoped answer |
|---|---|
| 1. Observable requirement | Bar expands/collapses with primary content and remains part of the same route through push/pop/sheet transitions. |
| 2. Platform imposed? | UIKit navigation-item/scroll association and MDC nested-scroll/Coordinator containment are native requirements. |
| 3. Flutter compatibility? | No; large-title AppBar is a Natively extension. Ordinary route/back identity remains the existing public contract. |
| 4. Framework-created? | The Android conflict with a second 56-point slot is created by retaining Natively's standard layout model; remove that duplicate owner in this mode. |
| 5. Native lifecycle | UIKit keeps navigation items on controllers. Android keeps chrome/body under one existing route view; Fragment/back lifecycle does not become AppBarLayout's responsibility. |
| 6. Relevant precedent | Flutter uses sliver layout for collapsing headers; MDC uses CoordinatorLayout/nested scrolling. Neither justifies another navigation queue. |
| 7. State owners | Dart configuration; native bar collapse and scroll interaction; existing route owner for navigation/session lifetime. |
| 8. Simplification | Remove the structural toolbar slot in native-collapsing mode; use native nested-scroll dispatch rather than Dart offset synchronization. |
| 9. Focused uncertainties | Route-integrated Android viewport/IME/bottom content and predictive back; iOS fresh non-scroll/inline modes, effective RTL placement and appearance transitions. Probe these at the relevant boundary before admission. |
| 10. Required tests | Real scroll collapse/re-expansion, retained identity, correct constraints/insets, native back and sheet dismissal. Tests that assume a fixed 56-point slot for this new mode encode the old implementation, not its contract. |

Classification: **keep** existing navigation ownership and native scroll ownership;
**replace** the fixed structural toolbar allocation only in Android collapsing mode;
**extend** the native scroll child contract without a new coordination owner.
Queues, epochs, preparation/rollback, acknowledgements and page-back guards are
unchanged; their presence is not evidence that additional machinery is justified.
A future pop-veto admission must still govern Android's implied up path (ADR-0041).

## Flutter fidelity audit and alternatives

Verified against Flutter 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, reading the pinned Material app_bar.dart
and Cupertino nav_bar.dart, not the checkout's current HEAD.
Material AppBar has no large-title parameter. SliverAppBar.medium/.large supply
collapsing Material headers; CupertinoNavigationBar.large is static and
CupertinoSliverNavigationBar is scroll-collapsing. Natively currently has no
CustomScrollView/sliver subsystem. No Flutter-equivalence claim is made for these
new enums/configs, native geometry or medium/large equality on iOS.

The complete existing AppBar 34-entry audit in
[API_FIDELITY](../API_FIDELITY.md#appbar-34-entries) was rechecked for this proposal:

| Classification | Baseline constructor entries |
|---|---|
| Admitted, unchanged | key, title, actions, leading, automaticallyImplyLeading; toolbarHeight in standard Android mode only |
| Deferred, existing named scopes | flexibleSpace (collapsing scope, but arbitrary widget composition still not admitted by this ADR), bottom (tabs), backgroundColor, foregroundColor, shadowColor, iconTheme, actionsIconTheme, toolbarTextStyle, titleTextStyle, elevation, scrolledUnderElevation (native appearance); notificationPredicate (scroll-linked appearance); centerTitle, titleSpacing, actionsPadding (native placement); systemOverlayStyle (window/system UI) |
| Not admitted, unchanged | leadingWidth, automaticallyImplyActions, surfaceTintColor, shape, primary, excludeHeaderSemantics, useDefaultSemanticsOrder, toolbarOpacity, bottomOpacity, forceMaterialTransparency, clipBehavior, animateColor |

preferredSize/preferredHeightFor remain deferred to preferred-size compatibility;
createState compatibility remains not admitted. The existing Scaffold 28-entry audit
is unchanged; this ADR proposes a native geometry mapping, not new Scaffold fields.
The new titleSize/ios mode/android config are intentional **Natively extensions**,
experimental after the stage-1 integration below. SUPPORTED_SURFACE records the
platform difference and limits; no additional Flutter parameters are admitted.

Alternatives:
1. Flutter-faithful SliverAppBar.medium/.large and CupertinoSliverNavigationBar:
   defer to a real sliver subsystem. A Dart structural header would leave the managed
   native navigation bar and cannot be called this same native mapping.
2. Larger Text/custom header inside today's AppBar: reject; no native collapse and
   wrong geometry/interaction ownership.
3. iOS-only large titles: feasible smaller slice, but does not satisfy the owner's
   cross-platform design target; keep as an explicit scope decision if Android
   viewport work is not approved.
4. Dart scroll listener driving bar height: reject; duplicates native interaction.
5. Native NestedScrollView around the existing scroll view: reject as a default;
   creates competing scroll owners instead of extending the existing child contract.

## Evidence and limits

See the evidence README for per-runtime measurements, captures, failed exploratory
attempts excluded from conclusions, and restoration hashes. Probes run on iOS 27.0,
iOS 26.4 and Pixel_9_Pro_Fold emulator-5554 only. No older-iOS acceptance follows.
The original semantic-attribute RTL attempt was inconclusive. The executed stage-1
controller-trait probes and real-touch flows below resolve effective RTL on both
runtimes. Android overlay predictive-back evidence remains unrelated to deferred
collapsing-bar acceptance.

## Validation after approval

- Dart validation/equality/emission, whole existing AppBar/Scaffold regression
  suites; native transport rejection before partial mutation; no standard-mode drift.
- iOS fresh route modes, non-scroll initial layout, real-touch scroll both ways,
  explicit Text style/large-content-size changes, identity across updates, real
  completed/cancelled back swipes, custom/hidden back, groups/prominence, RTL and
  sheet detents/dismissal on both tested runtimes.
- Android stage 1: fixed 112/152 dp slots during body scrolling, native
  title/action/leading identity, standard-page transitions and implied up, RTL
  and dark appearance on the Fold. No nested-scroll implementation is admitted.
- Android stage 2 (deferred): NestedScrollingChild touch/non-touch/fling/stop,
  body-driven collapse/re-expansion, changing viewport/IME/bottom-content geometry,
  fold/rotation and predictive-back commit/cancellation with collapsing chrome.
- Revise LAYOUT/NATIVE_HOSTS/FFI_ABI only for the approved mapping, then update
  API_FIDELITY/SUPPORTED_SURFACE after acceptance; no silent ABI extension.

## Owner decision — 2026-10-23

The owner also accepts late rejection of nested scroll views: a nested scroll
first entering a lazy window fails on its own first layout, before successful
publication. An iOS medium/large-title route may therefore fail after scrolling
rather than at initial build. Do not statically prevalidate builder content.

Owner approved decisions 1, 2, 3 and 5:
- `titleSize: standard | medium | large`; standard unchanged; medium/large share
  UIKit's single large-title appearance.
- Omit automatic. Defer inline from the first implementation.
- Typed AndroidAppBarStyle, value equality and validated foreign-platform no-op;
  reject contradictory tuning and explicit toolbarHeight for medium/large.
- Existing probe limits are design-stage evidence only. Integration acceptance
  below remains required before exposing or completing the capability.

Decision 4 is **not approved**. Stage 1 is static Android expanded chrome within
Dart layout, conditional on the native feasibility probe. Stage 2's collapsing
chrome envelope and nested-scroll extension require separate owner approval.

Before iOS admission, establish effective RTL placement and fresh non-scrolling
initial layout on both iOS 27.0 and 26.4. Stage-1 validation includes Dart
validation/equality/emission, both full iOS suites and real-touch flows, Android
host tests and an instrumented Fold flow covering static medium/large, leading,
actions, implied up, RTL and dark mode. No stage-2 collapse tests are claimed by
stage-1 static scroll evidence. Other relevant integration checks above remain.

## Executed stage-1 acceptance — 2026-10-23

[Evidence and per-runtime logs](../tasks/stage_3_appbar_evidence/large_titles_stage1_2026-10-23/README.md).
The independent Fold probe confirmed static MDC medium/large in Dart-owned fixed
slots without CoordinatorLayout/AppBarLayout body ownership or nested scrolling.
112/152 dp are pinned MDC resources, not invented geometry.

- iOS 27.0 and 26.4: full suites each 142 tests, one skip, zero failures. Grouped
  and prominent action frames match independent UIKit references in standard and
  large modes, with retained identities. Explicit title fonts apply/clear in both
  appearances against independent UIFont configuration.
- Both runtimes: real-touch leading/actions, effective RTL, scroll collapse and
  re-expansion, standard page, cancelled/completed back swipes, fresh non-scrolling
  layout, prominent close, hidden back, sheet detent expansion and native dismissal.
  Fresh/hidden-back/sheet flow also passes at accessibility-extra-large.
- Fold light/dark instrumented flows: static medium/large, retained Toolbar/items,
  leading/actions, RTL, scrolling without collapse, standard page and implied up.
- Dart widgets 926, natively 109, tool 33; Android host 206; relevant analysis clean.

Existing abstractions inspected: AppBar/Scaffold slots, primary-scroll selection,
route chrome/UINavigationItem and sheet controllers, Android Toolbar/MenuItems,
and MDC CollapsingToolbarLayout. The only new native composition wrapper retains
one Toolbar while switching its native expanded presentation; it owns no body
layout, scroll interaction or navigation lifecycle. Typed style/enums express the
approved public selection rather than adding another renderer.

Ownership: Dart owns structural constraints, fixed Android slots and immutable
configuration; Natively projects retained chrome and selects the primary scroll;
UIKit owns dynamic bar geometry/collapse/back/sheet interaction; Android/MDC owns
leaf typography, controls and internal chrome geometry. The existing single
Toolbar cannot supply MDC's expanded title presentation; the wrapper extends that
leaf only. No new synchronization mechanism or layout-ownership exception.

Open: Android stage 2 requires separate approval. Automatic is omitted, inline
deferred, competing/nested-horizontal primary scroll compositions rejected.
Runtime acceptance does not extend to iOS 16–25. Phase 15 remains in progress.

## Proposed amendment — Android stage 2: native collapsing (2026-10-24)

**Status: Accepted, owner 2026-10-24 (decisions 1–6 as written).** The
implementation must meet the acceptance gates below before stage 2 is complete.
It builds on the stage-2 analysis above with new evidence.

### Evidence

[Android collapse probe](../tasks/stage_3_appbar_evidence/android_collapse_probe_2026-10-24/README.md)
(Pixel_9_Pro_Fold, MDC 1.13, disposable, restored). It closes the gap noted
above ("the current probe did not implement it"):

- The production `NativelyScrollView` gained about 60 lines of AndroidX
  `NestedScrollingChildHelper` dispatch: touch pre/post scroll, unbounded flings
  reported as non-touch scroll, and stop.
- Real MDC `CoordinatorLayout` / `AppBarLayout` / large `CollapsingToolbarLayout`
  then behaved like Material 3 `exitUntilCollapsed` under injected touch:
  - the bar consumes upward drags first, then the list scrolls;
  - downward drags return the list first, and the bar expands only at the top;
  - flings collapse and expand the bar;
  - rapid repeated flicks stay coherent.
- `ScrollingViewBehavior` keeps the body height constant (parent height minus
  the collapsed bar) and moves only its top. Collapse never resizes the Dart
  viewport, so Dart does no per-frame work.

Not yet covered: route fragments and Scaffold integration, the prepared-window
gate during collapse, RTL, insets, IME, predictive back, sheets and
accessibility scrolling.

### Proposed decisions

1. **Same ownership model as the iOS managed AppBar.** For Android medium/large,
   the AppBar has native-owned geometry and no Dart structural slot. The route's
   top chrome lives in a native envelope inside the existing route fragment
   viewport: `CoordinatorLayout` → `AppBarLayout` → `CollapsingToolbarLayout`
   (MDC 1.13 medium/large style) → the retained `Toolbar`, with its existing
   leading/menu items and callbacks. The route's Dart content root is the
   envelope's body (`ScrollingViewBehavior`). Standard titles keep today's path.
2. **Layout boundary.** Android/MDC owns the bar's height and the body's vertical
   position. Dart owns the body's size and everything inside it. The body
   viewport reported to Dart is the stable value MDC measures (parent height
   minus the collapsed bar), published through the existing route-environment
   path only when it actually changes, never per animation frame. The bar is not
   added to `viewPadding`. System insets stay on the existing edge-to-edge path.
   This is the narrow LAYOUT.md exception stage 2 needs.
3. **Nested scrolling in `NativelyScrollView`.** Vertical scroll views dispatch
   the standard `NestedScrollingChild3` contract, as the probe did. The bar
   consumes its share and the list consumes the rest. No Dart offset
   synchronisation, replay, timer, queue or state machine.
4. **Admission, failing loudly first.** The first slice admits only the
   composition proven on iOS: one vertical primary scroll view or a
   non-scrolling body, matching the iOS large-title rule, with the same late
   nested-scroll rejection. These are rejected with a clear error on Android
   medium/large until each is separately verified:
   - `bottomNavigationBar` and `floatingActionButton`, because bottom-anchored
     body content would sit 88 dp below the screen while the bar is expanded;
   - `extendBodyBehindAppBar`;
   - use inside sheets.
5. **Nested scrolling outside the envelope.** Decide whether every vertical
   `NativelyScrollView` dispatches nested scrolling, or only one inside a
   collapsing envelope. Dispatching everywhere is the native default, but it
   changes existing behaviour: inside a modal bottom sheet, `BottomSheetBehavior`
   would start consuming list scrolls to drag the sheet. Recommendation: enable it
   only inside the collapsing envelope in this slice, and decide sheet behaviour
   separately.
6. **Style scope.** MDC 1.13 medium/large styles only, as in stage 1. No library
   upgrade or Expressive styles.

### Ownership analysis

- Dart owns: public configuration, widget identity, body structure, and layout
  inside the supplied stable viewport.
- Natively owns: the native resources and their identity, building the
  envelope, the primary-scroll association, admission checks, and reporting
  measured viewport changes.
- Android/MDC owns: chrome height and collapse, body placement, nested-scroll
  consumption, and fling physics. `NativelyScrollView` keeps content scrolling.
- Existing owners keep route lifecycle, back policy, and implied up (ADR-0041,
  including its future pop-veto condition).

Platform requirement being satisfied: MDC's collapsing components only work
through their real containment and nested-scrolling contracts. Existing ownership
is insufficient because a fixed Dart slot plus a scroll view that doesn't
dispatch nested scrolling cannot express that contract.

### Proposed amendment C — envelope placement and body viewport (2026-10-24)

**Status: Accepted, owner 2026-10-24 (approved as drafted).** It amends
accepted decisions 1 and 2 above; where they conflict, this amendment wins.
Implementation must meet its proof obligation and the acceptance gates below.

#### Why decisions 1 and 2 need changing

Android route publication requires each route's content to stay a direct child
of its fragment viewport. `NativelyRouteFragment` checks
`content.parent === viewport` before staged publication counts as drawable.
Decision 1 places the envelope around the route content root, which would mean
reparenting live route content and changing those Phase 14 publication checks.
A route's need for a collapsing bar is also only known after Dart builds the
route, later than when the fragment creates its viewport.

#### Amended decision 1 — placement

In Android medium/large mode, Scaffold emits one native envelope container
(`CoordinatorLayout`) as ordinary route content. It holds two children:

- the bar: `AppBarLayout` → `CollapsingToolbarLayout` (MDC 1.13 medium/large
  style, `SCROLL | EXIT_UNTIL_COLLAPSED`) → the retained `Toolbar`, with its
  existing leading/menu items and callbacks;
- the Scaffold body (`ScrollingViewBehavior`).

The envelope is the body's parent, instead of the route content root. Route
fragments, the content root's parent, route publication, and route
environment metrics are unchanged. The envelope is a new native container type
with one purpose: MDC's collapsing containment. Its admission is part of this
amendment.

#### Amended decision 2 — body viewport

The stable body viewport comes from Scaffold layout, not from the route
environment path:

- Dart gives the envelope its full Scaffold area. Scaffold keeps its existing
  top safe-area handling; `AppBarLayout` does not consume window insets
  (`fitsSystemWindows = false`).
- Dart sizes the body to the envelope height minus the bar's **measured**
  collapsed height, and lays out everything inside it.
- MDC (`ScrollingViewBehavior`) positions the body vertically while collapsing.
  Collapse never changes the body size, so there is no Dart relayout per frame.

The bar's expanded and collapsed heights come from native measurement of the
configured bar, through the existing intrinsic-measurement path (as configured
buttons do), not from constants. They are measured for the current density,
font scale, configuration and title. The 112/152/64 dp MDC tokens are expected
values, not inputs.

#### Proof obligation (before acceptance)

Dart's body size must agree with what MDC measures:

- After each layout, the host compares `ScrollingViewBehavior`'s measured body
  height with Dart's body frame. A difference above 1 physical pixel fails
  loudly (a reported error, not a silent correction).
- The Fold acceptance matrix asserts agreement with independent measurements of
  the native views, across:
  - status-bar and display-cutout insets, and gesture and three-button
    navigation;
  - IME closed and open;
  - portrait and landscape, folded and unfolded;
  - font scale 1.0 and 2.0;
  - LTR and RTL;
  - medium and large, and live medium↔large changes.

If agreement can't be shown for one of these, stop and report rather than
compensate.

#### Owner amendment M2 — bar heights (2026-10-24)

The owner replaced "native measurement of the bar heights" with MDC 1.13's
published token values, used in Dart: `m3_appbar_size_compact` 64 dp,
`m3_appbar_size_medium` 112 dp and `m3_appbar_size_large` 152 dp. Stage 1
already uses the same values. Measuring natively would have needed a
cross-platform measurement ABI bump (v11), for values MDC 1.13 fixes as dp
resources that don't vary with font scale, locale or configuration.
`AppBarLayout` does not consume insets, so MDC allocates exactly the envelope
height minus 64 dp.

Agreement is proven where it matters rather than assumed:

- the host's runtime check compares Dart's body height with MDC's real
  allocation after every layout and reports any disagreement loudly;
- the Fold acceptance matrix above asserts agreement across insets, IME,
  rotation, folding, font scale and direction.

A disagreement in either is the trigger to add native measurement through a
reviewed ABI change. Upgrading MDC beyond 1.13 requires re-checking these
values (decision 6).

#### Unchanged

Decisions 3–6 stand: nested scrolling is enabled only on the primary vertical
scroll view inside the envelope; admission rejections are loud; MDC 1.13 styles
only. Route publication checks are preserved.

Slice-1 status: `NativelyScrollView` implements `NestedScrollingChild3` by
delegating to `NestedScrollingChildHelper`, with nested scrolling off by
default. Flings dispatch pre-fling and fling to the touch-phase parent before
non-touch scrolling. Robolectric tests cover drags, cancel, disabling, flings,
a parent taking the whole fling, downward-fling expansion and touch
interruption (11 tests; Android host suite 217 passed). Nothing enables it yet.

### Acceptance gates before stage 2 is complete

All on Pixel_9_Pro_Fold `emulator-5554`, driven by automated real touch:

- Collapse and expand by drag, fling and rapid repeated flicks, through the real
  Natively route.
- The body viewport reported to Dart is stable during collapse: no relayout per
  frame.
- The prepared-window gate does not fight the collapse (no offset writes while
  the bar consumes scroll).
- RTL, dark mode, largest font scale, IME, rotation and system insets.
- Push, pop, implied up and predictive back with a collapsed bar, with retained
  identity.
- Each admission rejection fails loudly.
- Existing standard-title, sheet and scrolling suites stay unchanged and pass.

Tests that assume a fixed 112/152 dp slot for this mode encode the stage-1
implementation, not the stage-2 contract, and are replaced.

### Owner decision — 2026-10-24

The owner approved stage-2 decisions 1–6 as written:
1. the iOS-style managed ownership model for Android medium/large;
2. the layout boundary, with a stable body viewport and no `viewPadding` for the bar;
3. `NestedScrollingChild3` dispatch in `NativelyScrollView`;
4. loud admission rejections for bottom content, `extendBodyBehindAppBar` and sheets;
5. nested scrolling only inside the collapsing envelope in this slice;
6. MDC 1.13 styles only.

This accepts the narrow LAYOUT.md exception in decision 2. The "Android stage 2 —
deferred, NOT approved" heading above is superseded by this amendment for
these decisions. Anything outside decisions 1–6 still needs approval.

### Identity and requested-frame correction checkpoint — 2026-10-25

Scaffold retains its logical body slot across standard/medium/large changes;
changing native containment must not dispose body State or replace retained body
controls. The bar may still be replaced when its geometry ownership changes.
Envelope insertion and reattachment preserve the body frame supplied before
insertion. The runtime mismatch check compares both requested dimensions against
MDC’s allocation, and the Fold acceptance reads the actual recorded Dart request.
This enforces the existing contract without an ownership or ABI amendment.

[Tests and remaining runtime limits](../tasks/stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/README.md).
The subphase and Phase 15 remain open.

## Owner amendment — Expressive foundation (2026-10-26)

The owner approves replacing the ordinary Material 3 / MDC 1.13 foundation with
**MDC Android Views 1.14.0** and `Theme.Material3Expressive.DayNight.NoActionBar`.
This supersedes the earlier decision 6 dependency/style restriction, not the
accepted envelope, navigation, scrolling or identity contracts. Construction and
native fitting must use the same Expressive theme and component attributes;
generated projects inherit the same configuration as the maintained example.

The official flexible AppBar resources are
`m3_comp_app_bar_medium_flexible_container_height` (112 dp) and
`m3_comp_app_bar_large_flexible_container_height` (120 dp). These are minimum
container dimensions, **not a verified complete static-slot fitting contract**.
An independent MDC 1.14.0 probe measured 116.51/125.95 dp at the fixture's pixel
density with a single-line title, even under an EXACT resource-height spec.
`CollapsingToolbarLayout.onMeasure` adds title-dependent height. The in-progress
resource migration therefore leaves a static-slot allocation mismatch; it is not
accepted as complete and must not be hidden with padding or clipping.

The native collapsing envelope retains the existing stable body allocation
(envelope minus the 64 dp pinned action row) and native allocation guard. No new
layout-ownership exception or wire version has been implemented. Explicit title
and button styling remains authoritative. A fitting proposal for static slots
needs separate review before any measurement-boundary expansion.

MDC 1.14.0 requires Android API 23; Natively's API 24 minimum remains unchanged.
The existing example/tooling versions already meet its published build requirements.
The migration does not admit Compose-only components, a new motion engine,
connected button groups or missing button families.

The public legacy `Button` decision remains **open**. It is not the parent of
IconButton/TextButton and keeps its existing mapping until the owner decides its
public migration policy. This approval does not make temporary retention permanent.

### Owner decision — native Android button shapes (2026-10-26)

**Approved by the owner.** Android buttons retain the native Expressive shape
configuration selected by their constructor, supported native style and toolbar
context throughout their mounted lifetime. Arbitrary `ButtonStyle.shape`
overrides, including component-theme and `styleFrom(shape:)` inputs, are **not
admitted on Android** and must fail explicitly before native publication. This
supersedes the earlier requirement to support custom shapes and restore their
animated defaults after clearing. It does not authorize replacing native controls.

This is a compatibility narrowing of ADR-0037's previous rounded-rectangle and
stadium admission on Android. The public field remains for the existing iOS
mapping; iOS shape behavior is unchanged. Stroke (`side`), colors, sizing and
supported native variants remain available. Omitting `shape` selects the native
configuration; selecting a variant is not an arbitrary shape override.

Enforcement covers local and component-theme properties, including a non-null
state resolver whose current result is null, and `styleFrom`/`copyWith`/`merge`
outputs. The native property and measurement paths independently reject nonzero
shape overrides. Existing wire fields stay reserved/zero on Android; this is a
capability narrowing, not an ABI shape change. Other widgets' decoration shapes
and the iOS native corner/shape mapping are unaffected.

The correction also removes copying `template.shapeAppearanceModel` during
ordinary resource/stroke updates: that static setter itself discarded MDC's
stateful shape even without a developer shape override. The mounted control now
retains its native stateful configuration. Real-input evidence compares five
configured profiles against independently constructed MDC controls, including
repeated color/stroke override/clear cycles, disabled states and light/dark
configuration updates. Native identity, focus and current callbacks are retained.

The independent MDC 1.14.0 comparison reproduced the loss of shape motion on
both ordinary and icon buttons after the public static shape setter. Restoring
a saved or fresh public default restored only a static outline. The complete
stateful setter is library-restricted. The owner chooses native ownership rather
than restricted APIs, custom animation, a static substitute or identity replacement.
The retained reproduction and screenshots are in
[Expressive foundation evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md).

References: [1.14.0 release](https://github.com/material-components/material-components-android/releases/tag/1.14.0),
[Expressive setup](https://github.com/material-components/material-components-android/blob/1.14.0/docs/getting-started.md),
[AppBar resources](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/res/values/dimens.xml),
[MaterialButton public API](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/button/MaterialButton.java).

## Accepted amendment — static Expressive AppBar intrinsic fitting (2026-10-27)

**ACCEPTED — owner, 2026-10-27.** The owner approved the scoped intrinsic
extension, independent Android capability and NATM/NATR v12, with the corrected
contract below recorded before codec implementation. No scheduling, suspension,
structural-layout ownership or additional public API is approved. The existing
collapsing envelope and iOS paths are unchanged.

### Exact problem and evidence

The retained [public-MDC probe and observations](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/README.md#static-appbar-fitting)
use a 600 dp-wide, single-line `Documents` title, default font scale, no explicit
title font, LTR and no window-inset dispatch. The native height spec is EXACTLY
the official resource dimension; density is 2.4375 px/dp.

| Presentation | Resource minimum after pixel rounding | Independent MDC measured height | Natively outer slot / inner title component |
| --- | ---: | ---: | ---: |
| Medium | 112.000 dp | 116.513 dp | 112.000 / 116.513 dp |
| Large | 120.205 dp | 125.949 dp | 120.205 / 125.949 dp |

These observations establish a mismatch, not universal replacement constants.
The probe does not establish long-title, narrow-width, custom-type or scaling
metrics. `CollapsingToolbarLayout.onMeasure` computes title/content requirements
from native font metrics and title margins and can grow beyond its resource
minimum even under this exact spec. Its optional top-inset contribution is
separate. There is **zero system-inset contribution in this probe**. Native title
margins are already inside the measured result; neither Dart nor Scaffold should
add them again.

The affected production case is medium/large AppBar outside its directly admitted
collapsing Scaffold envelope, including a statically wrapped AppBar. Before this
amendment, `_height` selected 112/120 dp and allocated a fixed slot while the MDC
child requested more. The implemented intrinsic query replaces that static
allocation. Standard mode and the native collapsing envelope retain their existing
paths. Passing this sizing slice alone does not complete the resource migration.

### Existing owners inspected and corrected premise

ADR-0012 already permits a synchronous intrinsic query on a cache miss. Its
`measure(request)` operation resolves the information needed immediately by the
current layout; `measureBatch` deduplicates independently known requests.
`CachedIntrinsicMeasurementService` owns the session-bounded LRU and validates a
whole result batch before caching. `FfiMeasurementService` translates neutral
requests, and `FfiMeasurementTransport` owns encoding, optional capabilities and
the synchronous exchange. Neither the layout algorithm nor its request type
needs `dart:ffi`, a native pointer, a Kotlin class or transport selection.

The earlier owner wording, “no synchronous FFI-dependent layout”, was corrected
by the owner on 2026-10-26. **Platform-neutral synchronous intrinsic measurement
is not direct layout dependence on FFI.** The preceding cache-only suspension
proposal was based on that overly broad premise and is superseded by this
revision. No demonstrated requirement calls for layout suspension, withheld
transaction publication, an unresolved-dependency registry, or a resumption
contract. Do not implement them.

The missing capability is an AppBar-specific intrinsic request/result, not a new
scheduler. Text-only fitting omits MDC component minimums, title margins and
Toolbar configuration; button fitting measures a different component. The
existing AppBar element, title projection, `NativelyAppBar` construction and
shared button factory already own those inputs. ADR-0035's measured Scaffold
slot can consume the final Dart bar size without a new publication boundary.

### Approved measurement capability and wire contract

Extend the existing service, session LRU and transport with typed single/batch
static-AppBar intrinsic queries. ADR-0012 synchronous misses and deduplicated
batches apply; a failed batch caches nothing. No provisional size, suspension,
resumption or new publication boundary is introduced.

The optional Android export
`natively_android_static_appbar_measurement_abi_version()` returns **1**. Absence,
zero or an unknown value fails explicitly when static fitting is requested.
Capability 1 alone selects NATM/NATR **12**, kind **3**, on the existing exchange.
It does not upgrade configured-button measurement: Android continues advertising
content ABI **5 / mapping 3**; iOS and existing v1–v11 records are unchanged.
Context queries continue using their independently negotiated button version.

The exact framing, bounds, canonicalisation and validation are normative in
[FFI_ABI — Static AppBar intrinsic measurement v12](../FFI_ABI.md#static-appbar-intrinsic-measurement-v12).
Results correlate by batch order, as existing measurements do, not invented
request IDs. Titles use the currently admitted plain-Text projection with its
resolved optional family/size/weight/style. This does not admit rich AppBar titles.

**Public `AppBar.leadingWidth` remains rejected.** Native Toolbar's internal
leading allocation is neither that public parameter nor a new Dart allocation
rule. Native Toolbar/IF_ROOM owns placement and overflow. A fitted button's
preferred intrinsic size is not a promise of its final toolbar allocation.

Nested configured-button inputs reuse **v5** records, including their own record
length and tag, without another NATM header. Context identity equals the outer
context. Metric content, constructor profile, typography, direction, image order,
padding and effective bounds are retained; iOS-only bytes are canonical zero.
Colors, callbacks, node IDs and state without metric effects are absent.

The existing hosted sizing resolver is shared with ordinary button layout:
resolve style precedence/state first; enforce the resolved minimum/maximum against
the hosting constraints; clamp supported fixedSize to those effective constraints
and tighten each finite fixed axis. Encode that result as the existing min/max
fields (unbounded maximum = -1 on the wire). There are no fixed-size wire fields.
This is the same resolution used by mounted hosted controls, not a second sizing
algorithm. Native fitting applies those bounds through the existing button factory
and fitting method before Toolbar performs placement.

### Pure native fitting and layout ownership

Android constructs detached, unpublished components through the existing themed
AppBar/button factories. It applies the same admitted title configuration and
public MDC measurement used for rendering: exact allocated width, unconstrained
height, default resource minimums retained. No mounted control is mutated, no
view is attached, no event is dispatched, and no framework reentry occurs. This
is UI-thread intrinsic information under ADR-0012; it is not a second title-height
algorithm. Native fitting must be compared independently with a plain MDC
reference before exposure.

The result is the complete **content-only intrinsic expanded height** at that
width, including native component minimums, title metrics and margins. It
excludes status/navigation-bar/IME insets; no window-inset dispatch is performed
on measurement instances. Existing Scaffold/safe-area ownership counts those
once. Medium/large static bars remain expanded, not a scroll association.

Dart selects a finite structural width, requests that intrinsic input through
the abstraction, applies parent constraints and positions the bar/body. Cache
identity includes every metric input above, not nodes, callbacks or color-only
state. Width/title/style/text-scale/locale/resource-context changes remeasure;
reset clears the existing session cache. Existing pure-cache hits and bounded
batch deduplication apply. One immediate dependent width request may miss in
layout, just as ADR-0012 permits; do not claim arbitrary recursive queries batch
automatically. No concrete insufficiency of that contract has been identified.

### Constraints, updates and compatibility

- Keep the current public rejection of `toolbarHeight` with medium/large. No new
  explicit-height public semantics are proposed. An enclosing tight/min/max
  constraint is still honored: extra minimum height can be allocated, but a
  maximum smaller than the native usable height throws an actionable layout
  error before publication. Do not shrink, clip or silently overrun it. Native
  must be validated to fill the accepted larger slot without exceeding it.
- Width changes, title/content changes, typography/text-scale changes and native
  theme/resource-serial changes produce a new key and remeasure. Theme updates
  that change only colors reuse geometry; native style defaults remain native.
  Stale-context replies cannot be applied to a later request.
- Runtime/system insets remain outside this content-only metric. Rotation may
  change width and insets separately; tests must prove each is counted once.
- Older hosts without capability 1 fail explicitly for static medium/large,
  naming the required capability; standard and already supported collapsing
  paths remain unaffected. Do not pretend an older host supplied safe metrics.
- No change to iOS, the collapsing envelope's 64 dp body-allocation contract,
  scroll association, native collapse or interaction ownership is proposed.

### Alternatives and recommendation

Retain 112/120 as total heights: rejected; the independent comparison already
contradicts it. Add padding or derive title metrics in Dart: rejected; magic
geometry/second algorithm. Let MDC resize the static bar/body structurally:
rejected; a new ownership exception. Reuse configured-button fitting: wrong
component and missing title/layout rules. Restrict medium/large to envelopes:
a possible smaller compatibility restriction, but it removes previously exposed
static capability rather than completing it and requires its own owner decision.

**Approved: the content-only intrinsic extension through ADR-0012 above.**
Implementation and native acceptance remain required. This approval does not
complete the migration or approve a lifecycle/publication change.

### Focused acceptance before exposure

Independent MDC fixtures at finite narrow/wide widths, medium/large, one/long
titles, explicit title typography, RTL and relevant font scales must establish
native fitting and containment. Test unconstrained height, extra minimum and
insufficient tight/max height; initial mount, title/theme/width changes and
clearing; correct body dimensions and once-only insets. Wire tests cover capability
absence/version mismatch, bounds, stale-context replies and dev/FFI equivalence.
Service tests prove zero-crossing cache hits, synchronous miss completion,
complete metric keys, bounded/deduplicated batches and no caching on failures;
layout tests inject a neutral fake to establish transport independence. Existing
error-recovery behavior is reused, not extended. Retain native identity and
current events. Re-run static visible geometry and the existing collapsing
acceptance separately; passing static fitting cannot imply collapse acceptance.

Primary implementation contract:
[MDC 1.14.0 CollapsingToolbarLayout.onMeasure](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java).

### Implementation checkpoint — 2026-10-27

The approved capability 1 / v12 kind-3 extension is implemented through the existing
measurement service, session cache and synchronous exchange. Nested v5 inputs
reuse the mounted constraint resolver; public leadingWidth remains rejected.
Detached construction uses the same themed factories without attachment, callbacks
or inset dispatch. Dart applies parent constraints, including rejecting inadequate
maximum height and honoring extra minimum height. No scheduler or ownership change.

[Fresh static fitting evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/static-fitting.md)
records 36 independent MDC comparisons, codec/cache/layout checks, a real static
fixture and generated-project acceptance. Five collapsing checks pass separately;
no production scrolling change is part of the finite-fling test correction.
Bounded iOS 26.4/27.0 increased-contrast/large-text toolbar flows pass. Broader
palette/accessibility and generated-iOS runtime acceptance remain open; the
migration and Phase 15 are not complete.

## Primary sources

- [Apple prefersLargeTitles](https://developer.apple.com/documentation/uikit/uinavigationbar/preferslargetitles)
- [Apple largeTitleDisplayMode](https://developer.apple.com/documentation/uikit/uinavigationitem/largetitledisplaymode-swift.enum), including automatic and inline cases.
- [MDC 1.13.0 top app bars](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/TopAppBar.md)
- [Android NestedScrollingChild3](https://developer.android.com/reference/androidx/core/view/NestedScrollingChild3)
- [Pinned Flutter Material source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart)
- [Pinned Flutter Cupertino source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/cupertino/nav_bar.dart)

## Owner correction — native default dimensions, 2026-10-27

The owner requires native-owned natural design dimensions for **all** Android
AppBars, not only static medium/large. Dart's 56/112/120 initialization values and
its separately selected 64-point collapsed allocation are superseded. Explicit
standard `toolbarHeight` remains an application request; expanded toolbarHeight
and public leadingWidth remain rejected. UIKit geometry is unchanged.

Extend the existing ADR-0012 query, cache and v12 kind-3 record without changing
its framing, fields, button mapping, or synchronous pure-query lifecycle.
Independent AppBar capability **2** adds presentation 0 (standard MaterialToolbar
natural height) and 3 (the native pinned action row used by collapsing bars).
Presentations 1/2 retain their capability-1 meaning. Older capability-1 hosts can
still answer 1/2; 0/3 require capability 2 and fail explicitly otherwise. This is
an additive intrinsic-information extension within the owner's requested sizing
correction, not a transfer of structural layout or native interaction ownership.

The native factory owns the pinned row dimension. The presentation-3 query fits
that row with the same native design constraint as its mounted counterpart;
Dart reserves the returned content-only height plus the separately owned top
inset once. The envelope still owns collapse and body positioning. Static bars
query at their allocated width unless an admitted explicit standard toolbarHeight
is supplied. No numerical premeasurement height or fallback is needed.

Ordinary Text defaults must not replace native toolbar title typography. Explicit
title typography remains admitted. Existing native margins and supported hosted
button constraints remain in effect; this change does not add public padding,
height, leadingWidth, overflow or arbitrary-shape support.

Acceptance remains open until independent MDC comparisons, constrained Dart
layout, updates/clearing, body/inset accounting, and static/collapsing live checks
are recorded. The migration and Phase 15 remain open.


### Implementation checkpoint — native defaults, 2026-10-27

The scoped sizing correction is implemented and independently checked:
[measurements, tests, live geometry and limits](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-default-sizing.md).
All Android default heights use intrinsic queries; explicit standard height remains
separate. Partial native title typography is preserved. No new public sizing API,
scheduler, inset ownership or collapsing ownership is introduced.

This does not establish whole-migration acceptance. The shared button typography
correction is now implemented under the owner-approved
[ADR-0037 amendment](0037-button-content-projection-and-native-fitting.md#accepted-amendment--native-default-android-button-typography-2026-10-27),
with optional values rather than replacing 400 with 500. Outstanding platform
acceptance and the separate public generic Button decision remain open.


### Native collapsing-title animation — owner correction, 2026-10-27

Unspecified collapse animation belongs to the themed MDC component. The previous
Natively assignment of TITLE_COLLAPSE_MODE_SCALE and its cross-fade replacement
explanation were implementation choices, not an accepted policy. They are removed
for medium and large construction and theme reconstruction. Do not replace them
with an explicit FADE assignment. Native default configuration determines the mode;
Dart title styling, constraints and placement, native pinned row, nested scrolling,
and retained toolbar/control identity remain unchanged.

[Independent native comparison and visual evidence](../tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26/native-title-transition.md)
cover partial/full collapse, expansion, reversal, larger text, explicit title style
and light → dark → light on MDC 1.14.0. This is not new ABI or lifecycle authority.


## Accepted amendment — shared subtitles and native title placement, 2026-10-27

**Status: Accepted — owner, 2026-10-27.** Approval covers shared plain-Text
subtitle, Android start/center alignment, native automatic wrapping/truncation and
the scoped v15 extension below. It does not approve adaptive search or new
scheduling/structural ownership. The accepted sizing decisions remain unchanged.

### Smallest public contract

Admit `AppBar.subtitle: Widget?`, using the existing plain Text and admitted
component-wrapper projection. It is a Natively extension, not a Flutter AppBar
parameter. The first slice carries one secondary label through compact/expanded
states; no separate large-subtitle public parameter is needed without a concrete
use case. Preserve supported partial Text typography/color and direction, omission,
update/removal and clearing. Native defaults remain absent configuration, not
values resolved from ordinary Text defaults. Arbitrary interactive/rich toolbar
widgets and forced line counts are outside this slice, not silently flattened.

For alignment, admit separate nullable `AndroidAppBarStyle.titleAlignment` and
`expandedTitleAlignment`, using
`AndroidAppBarTitleAlignment { start, center }`. Null restores the current native
default. Compact alignment applies to both title and subtitle via
MaterialToolbar and the CTL collapsed gravity; expanded alignment applies through
CTL expanded gravity. This is an explicitly Android configuration, subject to the
existing foreign-platform rule, not shared `Text.textAlign` emulation. No iOS
alignment or line-count property is admitted by this proposal. The scoped wrapping
assessment is resolved: MDC 1.14.0 exposes XML title/subtitle limits, but runtime
setMaxLines is library-restricted and couples both labels. UIKit has no managed
max-lines scalar. Retain native automatic wrapping/truncation without a new
exact-line-count or forced-newline API in this slice. A construction-only Android
XML policy remains a concrete alternative requiring separate retained-update/
clearing decisions, not unbounded investigation or permission to use restricted
setters. The current plain-title projection's multiline rejection is unchanged;
there is no new silent no-op for a requested exact line count.

### Native mapping and alternatives

Android: set Toolbar and CTL subtitle explicitly on every content update, including
clear; relying on CTL's initial Toolbar inference would retain stale content.
Reuse Expressive themed factories and supported subtitle text appearances. Pure
fitting receives exactly the mounted content/optional metric intent. Expanded,
collapsed, static and standard bars retain existing native layout/measurement
ownership; no replacement heights or extra system insets.

iOS 26+: use the public compact and expanded attributed subtitle APIs for the
same shared string. Set both forms: the large attributed fallback is to the large
string, not to compact attributes. With no explicit styling, each string has an
empty attribute dictionary so UIKit supplies its current native defaults. Partial
font styling derives independently from the native compact/expanded appearance,
retaining unspecified fields. Clearing styling restores empty dictionaries;
removing content clears both plain and attributed forms. Validate both appearances
without injecting ordinary Text defaults. No
custom titleView is needed on that preferred path. Native navigation geometry,
dimming, content-scroll association and item groups remain intact.

**Approved older-runtime behavior:** on iOS 16–25 subtitle content and styling
have a deliberate no-op. Do not invoke unavailable APIs, install `prompt` or
`titleView`, concatenate with the title, change navigation geometry, or throw
solely for OS availability. Host protocol support and OS feature availability
remain separate: the existing measurement context exposes subtitle availability
from its content-projection capability and numeric OS fields so developers can
provide alternative content. Availability-branch tests do not establish execution
on a legacy runtime; iOS 16–25 runtime coverage remains unavailable here.

Android's pinned native stack already supplies compact and flexible subtitles;
no version rejection is justified there. Any unsupported explicit line/alignment
request requires the same native-alternative/no-op assessment, not an
availability-only error. Nullable Android-only alignment continues the established
foreign-platform no-op contract; it must be documented and tested, not classified
as an unsupported iOS alignment request. Native wrapping stays native-owned; an
unavailable optional line-limit tuning could have a documented/tested no-op only
if that becomes the approved public contract. Neither tuning API is admitted here.

Old hosts must not receive unknown records. Reuse a supported encoding when it
can express the selected compatibility behavior (including no effect for optional
tuning). Require a host upgrade only when the actual requested content or behavior
cannot be expressed under an admitted contract. This is a transport limitation,
not evidence against a native fallback on an older OS.

### Versioned measurement and projection boundary

Extend the existing NativeMeasurementService, request/cache types, transport and
detached AppBar factory. No layout suspension, withheld publication or new lifecycle.
Independent Android intrinsic capability **3**, NATM/NATR **v15**, AppBar
record kind 3 are approved for this extension. Existing capability 2/v12 requests without new inputs stay supported;
button mapping, v13 typography and v14 icon-metrics capabilities remain independent.
The subtitle feature also requires explicit host projection support, including on
iOS where UIKit owns bar geometry; numeric OS version alone is not transport
support. The independent `natively_{platform}_app_bar_content_abi_version` export returns
1 for mounted subtitle/alignment projection; absent export means 0. This does not
change button mapping or OS availability.

Exact kind-3 extension: retain the v12 prefix and nested action records,
then append a u32 extension-byte-length and the following extension:
`u8 compactAlignment` (0 native, 1 start, 2 center), `u8 expandedAlignment` (same),
`u8 subtitlePresent` (0/1), `u8 subtitleDirection` (0 inherit, 1 LTR, 2 RTL),
`u16 textByteLength`,
`u16 familyByteLength`, UTF-8 text/family bytes, `f64 fontSize`, `u16 fontWeight`,
`u8 fontStyle`, `u8 reserved` (zero). As existing intrinsic title intent: size/weight
zero and style 255 mean native; explicit values retain existing supported bounds.
The extension length excludes its own u32 and is exactly 20 bytes plus text/family
UTF-8 byte lengths. Absent subtitle canonicalizes strings empty, direction inherit
and all typography to native.
A present empty label is distinct in the cache from absence. No colors, callbacks,
node identities or system insets enter intrinsic metrics. Lengths must consume the
record exactly; reject reserved bits, invalid UTF-8/enums/non-finite metrics,
truncation and excess trailing bytes. Retain the existing 16-MiB exchange, 1-MiB
record, 1..4096 top-level count and u16 string bounds, finite font size 0 or
positive <=4096, weights 0 or 100..900 in hundreds, finite positive allocated width
and Android 30-bit MeasureSpec bounds. The declared extension length must fit
inside its kind-3 record; nested lengths must fit inside that same enclosing
record. No field may consume another record.
Retain existing 52-byte success/12-byte error result shapes with response version
15, exact count/order, matching positive context serial and requested width,
finite positive height, zero baseline fields and existing status validation.
Retain context/version checks, atomic failed-batch/cache behavior and current
nested record compatibility for v12/v13/v14 unchanged.
Every nested button in v15 uses **exactly the established v14 kind-1 record**,
including its u32 record length, kind and flags, but no exchange header. The outer
v15 selects that format unambiguously; neither lengths nor optional fields select
versions. Both independent button typography and icon-metrics capabilities must
be 1 if any nested button is present, even if that button's optional intent is
legacy concrete data. With no hosted buttons neither nested capability is
required. Missing required capabilities fail before exchange, not by upgrading
button mapping or capability values. v12 nests v5, v13 nests v13, v14 nests v14.
Dev/FFI resolve identical optional intent.

Mounted content uses `appBarSubtitle.*` plain-label properties and optional
`appBarTitleAlignment` / `appBarExpandedTitleAlignment` integers (1 start, 2 center).
Absence restores current native defaults; removing subtitle clears text and both
attributed UIKit forms. Partial subtitle typography stays optional. Color is
mounted-only. Projection capability 1 is required for requested subtitle or
alignment on its target platform; numeric iOS availability is not a protocol
version. Android-only alignment emits nothing on iOS. Legacy iOS accepts and
validates subtitle projection but performs the approved no-op. Both mutation
transports share these properties and validation.

Cache key extends existing width, presentation, context/resource/theme, locale,
direction, scale, title and hosted-button metric keys with subtitle presence/text/
direction/optional metrics and both alignments. Detached fitting uses actual configured
native components, not mounted controls or a parallel algorithm. Explicit standard
height and parent constraints remain authoritative and insufficient space is
reported; no public leadingWidth support, fallback geometry or inset double count.

### Approval and acceptance boundaries

Owner approval above supersedes the proposed prompt mapping. Implementation and
acceptance are tracked separately; acceptance of this amendment is not a claim
that the six-area AppBar task or Phase 15 is complete.

Required validation: plain-native comparisons across compact/expanded/static,
width, RTL, text scaling and mixed items; updates/removal, partial styling/clear,
theme changes, retained identity/callbacks and header announcements; content-only
height/body allocation/insets; capability absence, malformed/golden records,
cache hits/synchronous misses/batch deduplication; both transports and generated
integration. On iOS test current preferred APIs on 26.4/27.0 and the approved older-runtime no-op
on an available supported legacy runtime before claiming that coverage.

Fresh rendered/input follow-up now covers an actual medium Counter bar against
independent UIKit controls on iOS 26.4/27.0, and five Android fixed/collapsing modes
against independent MDC controls. Android's 15 settled rendered pairs match; action
input remains functional. Collapsing lift/edge behavior must not be attributed to
standard/static fixed surfaces. No production correction or redundant setter is
justified. The subtitle follow-up adds iOS standard/light/theme-transition and subtitle
coexistence evidence. Frame-by-frame animation equivalence, older-runtime execution
and search coexistence remain open.
These checks do not admit new explicit surface customization. See the
[joint audit](../reports/joint_appbar_capability_audit_2026-10-27.md) and
[focused evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/README.md).


### Owner decision — preserve native defaults with documented transition limitation, 2026-10-27

The owner accepts the exact observed iOS **26.4 (23E244)** transition-legibility
limitation for this experimental subtitle/alignment slice and directs Natively to
keep native defaults. **Do not apply a hard scroll-edge workaround.** This resolves
the appearance-policy decision; it does not resolve the native visual defect.

In the retained light-mode reproduction, a large-title root with green rows and
black image-sized blocks transitions to a compact, system-background destination.
Titles/subtitles become white or very pale against white in inspected push and
interactive-pop frames, including held cancellation and completed pop. Legibility
returns after cancellation settles; the pushed title can become readable late.
Independent UIKit reproduces this with plain subtitles, attributed subtitles and
no subtitles, without Natively or navigation-time appearance writes. Changing the
backdrop affects reproduction. Default dark-mode and matched iOS **27.0 (24A434)**
transitions remained readable in inspected samples. These are bounded observations,
not a diagnosis of UIKit internals, a claim about all iOS 26 releases, or complete
transition/contrast acceptance.

No native-default-preserving remedy was established. The public hard-edge
comparison was readable but changes scroll-under appearance and is not admitted
as an automatic correction. Keep UIKit-owned placement, Liquid Glass, transitions
and gestures; retain explicit developer styling and the pre-26 subtitle no-op.
Do not force foregrounds, substitute title views, remove content, or add
transition-time replay/coordination to conceal this limitation.

The combined implementation may be reviewed for commit with this known limitation
stated explicitly. Older-runtime execution, generated-project and comprehensive
accessibility/large-text acceptance remain open, as do the broader six-area task
and Phase 15. Adaptive search remains separately Proposed. See the
[bounded native reproduction and transition evidence](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-navigation-remedy-followup.md)
and [scoped commit review](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment-commit-review.md).

## Accepted amendment — bar direction and title text direction (owner decision, 2026-11-01)

Implementation correction, 2026-11-04: the existing navigation-container trait
override now follows an explicitly directed AppBar at compact as well as expanded
title sizes. Keeping only semantic placement on compact bars left native pointer
hit regions inconsistent after an LTR→RTL update. This implements the accepted
ambient-direction rule below; no public direction API or navigation coordination
is added. Clearing removes the override. Failed-before application input,
independent native geometry and final runtime checks are recorded in the
[MenuAnchor fitting follow-up](../tasks/app_bar_native_menu_2026-11-03/implementation/content-only-fitting-2026-11-04/README.md).


**Decision:** an explicit `Text.textDirection` on `AppBar.title` (or subtitle)
applies to that text only. Leading, title and actions always lay out in the
ambient direction, with or without a title, matching Flutter's AppBar and this
ADR's rule that bar direction follows the route direction.

**Projection:** the AppBar publishes `appBarDirection` (0 RTL, 1 LTR) from the
ambient `Directionality` on every configuration. `appBarTitle.textDirection`,
like `appBarSubtitle.textDirection`, is published only when the Text sets it.
Static measurement uses `appBarDirection`. Removing a title or clearing its
direction leaves no title direction key behind.

**Hosts:** Android sets `Toolbar.layoutDirection` from `appBarDirection` and
wraps an explicitly directed title with `BidiFormatter`, as the subtitle path
already did. iOS derives the route's semantic attribute and large-title trait
override from `appBarDirection`, and wraps an explicitly directed title in a
Unicode directional isolate (LRI/RLI … PDI), which applies on every supported
iOS version and to compact and large titles. Both hosts validate
`appBarDirection` as 0 or 1.

**Replaces:** the previous implementation, in which both hosts read bar
direction from `appBarTitle.textDirection`, so an explicit title direction
flipped the whole Android bar while iOS kept ambient layout.

**Evidence:** Dart, Android host and iOS host regressions plus emulator and
simulator checks recorded in
`docs/tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-followup-2026-11-01/README.md`.
The separate iOS standard-route boundary question (inline search field under
Dart-only RTL) was resolved separately by retiring that mapping (ADR-0044
amendment, 2026-11-01).

**Measurement (closed 2026-11-01):** the Android intrinsic record carries no
title direction, so static measurement lays out the plain title while the
mounted bar holds the BidiFormatter-wrapped one. No field is added. Through the
production `measureBatch` path, the plain title fits to the same height as
independent MDC bars holding the wrapped title (64 cases:
`StaticAppBarMeasurementTest.explicitTitleDirectionNeedsNoMeasurementField`, all
four sizes, both bar and title directions, font scale 1 and 2, mixed-script text,
explicit typography, subtitle and hosted controls). A wider 108-case independent
MDC comparison (`AppBarTitleDirectionMeasurementTest`) agrees. Directional
isolates change only bidi ordering, never which glyphs appear, and titles are
single-line, so line breaking cannot differ. This proof is bounded to single-line
titles: admitting multi-line titles would need the title direction in the record
(an ABI change requiring approval). iOS chrome is UIKit-measured and has no Dart
title measurement. The subtitle record already carries `subtitleDirection`.

## Accepted amendment — shared compact centerTitle (2026-11-03)

**Status: accepted by the owner on 2026-11-03**, approving the four scoped
decisions and this corresponding amendment. Implementation and runtime acceptance
remain separately evidenced in [the scoped task](../tasks/app_bar_center_title_2026-11-03/).

Admit experimental nullable `AppBar.centerTitle` with a null default, controlling
only the compact title representation. On Android resolve
`android.titleAlignment` first, then shared true→center / false→logical start;
otherwise omit the request and retain the native default. Keep
`android.expandedTitleAlignment` independent. Compact native subtitles follow the
same effective compact alignment. Existing composed standard titles receive that
alignment as native Toolbar custom-child gravity; descendant layout is unchanged.

The initial iOS mapping (superseded by the accepted amendment below) preserved the existing UIKit title/titleView,
subtitle, large-title, search and navigation-transition mapping. Both explicit
values are documented compatibility no-ops. In particular false does not force
leading compact placement, and true does not force centered large placement.
Do not change UINavigationItem style or introduce a renderer/offset to enforce
these requests. The newly documented iOS 27.2 titleAlignment preference remains
deferred pending independent native verification/admission; this initial host
does not opt into it on newer runtimes.

Clearing reveals any remaining Android override and eventually restores the
selected native representation's default. Alignment updates preserve compatible
Element, native bar/control/root and descendant State identity. Use the existing
projection capability, mounted property/removal, measurement fields/cache and
transport framing. No new protocol, capability or interaction state is required.

Native fitting may narrow/shift/truncate titles or leave zero visible space.
Configured leading centers compact content within the remaining Toolbar, not the
whole bar; expanded CTL bounds stay independent. Existing invalid composition
combinations and search/menu rules remain unchanged. This is native compatibility,
not Flutter appearance parity or an admission of shared theme/expanded placement.

## Accepted amendment — iOS compact title-region placement (2026-11-07)

Owner approved the bounded contract in
[the title-placement task](../tasks/app_bar_title_placement_2026-11-07/README.md).
This supersedes the preceding iOS no-op, not Android precedence or expanded-title
semantics. `AppBar.centerTitle` remains nullable, default null. On iOS 16 and later,
false selects public `UINavigationItem.style = .browser`, placing the native title
region toward Back. True and null select `.navigator`, restoring ordinary native
placement. True is a native compact preference, not forced geometric centering or
centered expanded titles. Clearing false restores navigator on the same item.

Both plain projected text and live composition remain AppBar.title/titleView.
Native Back remains separate; no leading-slot substitution, offsets, frame forcing,
new overflow slot or navigation coordinator is admitted. UIKit owns final fitting
and transitions; a child alignment inside a centered region is insufficient.
Android-specific styling has no effect on this iOS selection. Existing compact
composition restrictions, subtitle/search and large-title ownership remain intact.
Fitting may narrow or truncate; no automatic contact relocation is added.

Internal representation reuses `appBarTitleAlignment` (1=start, 2=center,
absence=native default). iOS publishes the shared explicit value only. The iOS
AppBar-content capability becomes 3; explicit false requires it, while true/null
retain compatibility with earlier hosts. Capabilities 1/2/3 retain earlier
projection; supplementary leading/back-title accepts 2/3. No new mutation, opcode,
transport or native node type is introduced. Removing an AppBar also restores
navigator. Compatible title State, native descendants and item identity survive.

Independent UIKit evidence establishes browser placement and native ownership on
iOS 27; it does not establish every supported runtime or integrated acceptance.
Acceptance includes plain/live title, updates/clearing, RTL, narrow/larger text,
ordinary bars, search/subtitle/expanded titles and actual navigation transitions.
The independent visible-count/history-title requirement is not resolved or approved
as complete by this amendment. The previous route's actual title is unchanged.

## Accepted amendment — resolve a wrapped Android AppBar in the Scaffold top slot

**Status: approved in coordinating review, 2026-11-26.**

An IndexedStack branch can declare a large Android AppBar through a
stateful or stateless wrapper in its Scaffold top slot. Today Scaffold
looks at the immediate declaration, so a wrapper takes the static
toolbar path even when its mounted child is the same large AppBar that
would collapse if authored directly. The Android recording and the
native two-branch fixture show moving list rows with fixed title and
Search bounds.

Resolve the top slot's single terminal AppBar through ordinary
component reconciliation. A transparent wrapper contributes identity
and configuration. The terminal AppBar supplies the title intent.
Scaffold owns the decision to enable its existing Android envelope
and body slot. Limit the new path to a single AppBar reached through
component-only wrappers in a branch Scaffold and apply the same large
title, body, footer, action and sheet eligibility as the direct form.
Other top widgets keep their measured slot. Search retains its existing
active AppBar association.

Resolve the mode within the normal build queue before native
publication. During Scaffold's own build, one additional slot
reconciliation can settle its configuration with the newly mounted
terminal. A later independent wrapper rebuild uses ordinary dirty
work. Both reuse the retained top slot, AppBarEnvelope, body boundary
and keyboard-inset calculation. Compatible wrapper and terminal
Elements retain their identity. When the resolved mode changes,
update the AppBar's layout attachment and the existing envelope's
native membership before publishing. The native toolbar keeps its
mode-specific MDC projection and owns collapse. The app's wrapper is
reconciled normally, once per authored configuration change. The
mapping uses the current transport and host.

A structural wrapper around the AppBar retains the existing static
projection. Hosts without pinned-row measurement capability 2 also
keep the wrapped bar's static fitting. Search still requires its existing
measurement capability. Clearing or replacing the component terminal
restores the appropriate measured slot and retires the unused envelope. The earlier
dismissal, results and active-branch rules in
[ADR-0014](0014-stack-layout-and-parent-data.md) continue to govern Search.

Validate initial selection, a branch initially hidden, compatible title
and action updates, replacement or clearing of the terminal and size
transitions. Compare the direct and wrapped paths through a loaded Chat
list, forward and reverse drags, Search, tab return, keyboard and Back.

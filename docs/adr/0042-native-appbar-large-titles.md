# ADR-0042: Native AppBar large titles — staged Android mapping

- Status: **Accepted for stage 1, owner 2026-10-23; stage-1 implementation and integration verified on iOS 26.4/27.0 and Pixel_9_Pro_Fold. Stage-2 decisions 1–6 accepted by the owner 2026-10-24, with decisions 1–2 amended by accepted amendment C (envelope inside Scaffold, natively measured bar heights); stage 2 is not yet implemented or verified.**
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

## Primary sources

- [Apple prefersLargeTitles](https://developer.apple.com/documentation/uikit/uinavigationbar/preferslargetitles)
- [Apple largeTitleDisplayMode](https://developer.apple.com/documentation/uikit/uinavigationitem/largetitledisplaymode-swift.enum), including automatic and inline cases.
- [MDC 1.13.0 top app bars](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/TopAppBar.md)
- [Android NestedScrollingChild3](https://developer.android.com/reference/androidx/core/view/NestedScrollingChild3)
- [Pinned Flutter Material source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/app_bar.dart)
- [Pinned Flutter Cupertino source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/cupertino/nav_bar.dart)

# ADR-0041: AppBar leading and native up navigation

- **Status: Accepted — owner, 2026-10-23, with the pop-veto forward constraint below.**
- **Date:** 2026-10-23
- **Scope:** Phase 15 AppBar leading; no phase completion.
- **Related:** ADR-0023, ADR-0024, ADR-0037, ADR-0038 and ADR-0040.

## Approval boundary

The owner approved decisions 1–4 on 2026-10-23, conditional on the following
forward constraint. Implementation follows the hidesBackButton probe; a material
contract change requires returning for review.

**Future pop veto:** if PopScope, WillPopScope, or an equivalent
onPopInvoked/canPop mechanism is admitted later, Android's implied up arrow MUST
enter the same veto path as system back and predictive back, never bypass it.
Natively currently admits no pop veto, so the existing guarded canPop/pop path
is correct today. Admission of a veto must include up-arrow routing tests.

## Existing abstractions inspected

- AppBar, _AppBarContentsElement and its separate title/action reconciliation slots.
- IconButton._validateHosted and _TextButtonElement(hosted: true).
- iOS hosted UIBarButtonItem projection, NativelyPageNavigation.navigationItem,
  configureAppBars, applyChrome and setInteractiveBackEnabled.
- Android Toolbar, PlatformNode.NativeItem and the existing hosted icon resolver.
- NavigatorState.canPop/pop, route lifetime identity and the existing transaction
  admission, settlement, acknowledgement and retirement paths.

Reason a new abstraction is necessary: none. Extend existing AppBar slots and
hosted item projection; do not introduce another navigation owner, back queue,
button renderer, gesture recognizer or public back-navigation API.

## Evidence and platform contract

Owner-supplied disposable real-touch XCUITest results dated 2026-10-23, on both
iOS 27.0 and 26.4:

| Pushed page configuration | Edge swipe | Content swipe |
| --- | --- | --- |
| System back item | Pops | Pops |
| Custom left item replacing back | Does not pop | Does not pop |
| Custom left item supplementing back | Pops | Pops |

Recognizer isEnabled and delegate shouldBegin both reported true in the replacement
case. Those flags are insufficient evidence of working gestures. These results
are supplied evidence, not rerun in this drafting task; raw probe paths were not
included in the request. No claim is made for earlier iOS versions.

Apple documents that [leftItemsSupplementBackButton](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton)
controls whether custom left items supplement or replace back; hidesBackButton
still controls back visibility. This documents placement, not a promise about
swipe availability. Android's [Toolbar](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar)
provides a navigation icon, content description and click listener independently
of menu actions. It does not turn a click into a Dart logical pop automatically.

Before implementing false-with-no-leading, run disposable real-touch probes of
hidesBackButton=true on both specified iOS runtimes. Compare edge and content
swipes against a fresh baseline, record actual route outcomes and restore the
fixture. Accept native behavior without compensation; if it changes the proposed
contract materially, return for review. Do not infer results from recognizer flags.

## Approved public contract

Retain Flutter's parameter types: Widget? leading, bool automaticallyImplyLeading
(default true), double? leadingWidth. Leading must resolve to exactly one default
IconButton through the same admitted component wrappers as actions. Arbitrary
widgets, multiple controls, and standalone styling fail with the hosted actionable
error. Non-null leadingWidth always fails: native leading geometry is authoritative.

The current sealed `ios: IOSBarItemStyle.shared/standalone/prominent` cases are
admitted under the existing gates and colour rules. Prominent requires fill via
its own case, not Icon.color/IconButton.color/textColor. Android ignores valid
iOS style as already documented. No obsolete iosStyle/iosBarItem API is restored.
Leading occupies a separate reconciliation slot; actionGroups partitions trailing
actions only and cannot name leading. A leading item is intrinsically a singleton.
Moving a key between leading and actions is a slot change, not an item-retention
promise. Compatible updates within leading retain its Element and native control.

| Explicit leading | automaticallyImplyLeading | iOS | Android |
| --- | --- | --- | --- |
| Present | Either | Replace back with left item | Toolbar navigation button with supplied icon/callback |
| Absent | true, page can pop | UIKit system back | Theme up indicator; click requests Dart pop |
| Absent | true, root/no applicable predecessor | No implied item | No implied item |
| Absent | false | hidesBackButton=true | No navigation icon |

Custom leading does **not** automatically pop: application onPressed decides its
action. A disabled custom leading can therefore leave no button-back route on iOS;
there is no fallback gesture added. Android system/predictive back is unchanged.

Drawer implication is deferred: Scaffold has no admitted drawer. CloseButton
implication is deferred: NativePageRoute has no Flutter fullscreenDialog flag.
Native overlay/sheet presentation is not evidence of that Flutter contract.
A sheet's singleton UIKit wrapper does not imply a page-back item merely because
its presenting Navigator can pop. Nested Navigator inference must use the nearest
owning page stack, never an outer stack. Sheet dismissal remains native-owned.

## Platform projection and transport

**iOS:** use the existing hosted item's property resolution and identity, assigned
to route.navigationItem.leftBarButtonItems=[item], with
leftItemsSupplementBackButton=false. Clear the left items and update hidesBackButton
when configuration changes; removing the AppBar must also clear leading state.
Preserve right-item identities and sheet wrapper identity. UIKit owns size, position,
RTL placement, highlighting and gesture consequences. No custom view is proposed.

**Android:** bind the supplied icon to Toolbar.setNavigationIcon, its accessible
name to setNavigationContentDescription, and its existing Dart callback to
setNavigationOnClickListener. Preserve enabled/disabled and selection semantics;
do not confuse this navigation slot with a MenuItem. Resolve icons using the
existing resource/direction contract; do not mirror twice. Native Toolbar owns
insets and button geometry.

For implied up, resolve the AppCompat/MDC homeAsUpIndicator from the Toolbar's
scoped theme and use the platform localized navigate-up resource; no hard-coded
English or hand-drawn arrow. Verify the resource's mirroring on the pinned Android
dependency. A click dispatches through existing event transport to the owning
Dart Navigator's guarded canPop/pop path, rechecking route lifetime and eligibility
at delivery. It must not call FragmentManager pop directly. There is currently no
public maybePop method; this contract does not claim Flutter's complete pop-veto
semantics or add that method.

Use additive, documented properties/slot metadata on the existing AppBar and
hosted node types to distinguish leading from trailing, and the existing press
event for up. Final names and host validation are recorded below and in FFI_ABI. No measurement record, wire opcode or navigation command change
is proposed. Older hosts must reject unsupported metadata explicitly, never
silently treat leading as another trailing action.

## Ownership and Phase 14 audit

- Dart owns widget configuration, callbacks, logical stack, route lifetime and
  eligibility for an implied up request.
- Natively owns validated slot projection, event routing, retained native identity
  and the existing transaction admission/settlement boundary.
- UIKit/Android own native chrome geometry, interaction, gesture admission,
  transitions and platform accessibility presentation.

Platform requirement being satisfied: native bars expose dedicated leading slots;
Android Toolbar clicks need an application navigation callback. Existing ownership
is sufficient; its projection currently omits the leading slot and Android up item.

1. **Observable requirement:** display one leading control, restore implied back
   when removed, and make Android up request exactly one eligible logical pop.
2. **Platform requirement:** UIKit left-item replacement affects native gestures;
   Toolbar navigation icons have their own click slot. Neither requires a queue.
3. **Compatibility:** explicit leading overrides inference; inference defaults true.
   Arbitrary leading widgets, leadingWidth and Flutter's retained iOS swipe differ.
4. **Natively-created machinery:** projection and transaction correlation exist
   because logical routes live in Dart. Do not add another coordinator for a button.
5. **Native lifecycle:** UIKit handles its own back interactions; Android button
   press is an event preceding the existing Dart-requested native transition.
6. **Precedent:** pinned Flutter AppBar selects explicit leading first, otherwise
   DrawerButton or BackButton/CloseButton. Its BackButton calls maybePop. Reuse the
   selection semantics, not Flutter's rendered bar or gesture implementation.
7. **Ownership by stage:** Dart configures; host displays; platform handles touch;
   explicit callbacks/implied up enter Dart; existing transaction machinery settles.
8. **Simplification:** keep existing guarded public pop and native settlement;
   add only a projection/callback source. No new synchronization mechanism.
9. **Uncertainty:** hidesBackButton gesture behavior needs the named probe. Tests
   must also establish root/sheet/nested scope and Android RTL/disabled behavior.
10. **Tests:** actual touch outcomes, retained item identity and one logical pop
    protect requirements. Enabled recognizer flags alone encode insufficient evidence.

Classification: **keep** existing transaction admission, acknowledgement and
page-back guard; **keep** ADR-0024 fallback restricted to chrome-less pages. A
custom leading or hidden back item on a visible bar must never activate that
fallback, force a gesture delegate, or repeatedly re-enable gestures to defeat
UIKit. Existing setInteractiveBackEnabled is transaction eligibility, not proof
that UIKit permits a gesture. **Remove from consideration** any compensating
swipe path. ADR-0040 sheet recovery and its accepted limits are unchanged.

## API fidelity audit

Verified directly against local Flutter revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Flutter 3.47.2 / Dart 3.13.2,
`packages/flutter/lib/src/material/app_bar.dart`, including its complete 34-entry
constructor. The complete classification in API_FIDELITY's AppBar table remains
the baseline; all entries except the following retain their recorded classification.
These classifications are admitted by the approved implementation and validation below:

| Entry | Classification | Deviation / deferred scope |
| --- | --- | --- |
| leading: Widget? | Admit one hosted default IconButton | Arbitrary widgets not admitted; UIKit replacement disables tested swipe-back |
| automaticallyImplyLeading: bool = true | Admit page-back inference | Drawer and fullscreen-dialog CloseButton deferred to their route/scaffold scopes |
| leadingWidth: double? | Not admitted; reject non-null | UIKit/Toolbar own leading geometry; Flutter defaults effective width to 56 |

preferredSize/preferredHeightFor remain deferred; createState compatibility remains
not admitted. IOSBarItemStyle is an intentional Natively extension. Full Flutter
rendering, pop policy and swipe compatibility are not claimed.

## Validation after approval

- Dart: explicit leading validation and updates; every selection-table case;
  root/pushed/sheet/nested route scope; callback replacement; disabled items;
  leadingWidth and styling errors; unchanged trailing grouping; one pop on repeated
  up input, no stale callback after retirement. Existing navigation regressions pass.
- iOS native: left item apply/update/clear and restoration of back with retained
  identities; transaction eligibility and no fallback on visible custom-leading bar.
- Real Natively XCUITest edge/content swipe baseline and custom-leading no-pop,
  custom tap, removal restoring back; hidesBackButton probe. Run on iOS 27.0
  394B2939-328F-412D-9199-74C45E9164E6 and iOS 26.4
  21D1D23A-4F67-45D6-8002-4522F9BC3403, reporting separately.
- Android host tests: native navigation slot, accessible name, click routing,
  enabled state, RTL, themed implied indicator, removal, unchanged menu output.
  Instrumented Pixel_9_Pro_Fold flow, explicit emulator-5554: up pops once and custom
  leading runs its callback; system/predictive back remain unchanged.
- All affected Dart suites, analyze, both full iOS native suites and Android host
  tests. Remove XCTestDevices clones afterwards. Executed results are recorded below.
- Update SUPPORTED_SURFACE/API_FIDELITY admission only after approved implementation
  and passing tests; no Phase 15 completion.

## Owner decisions approved (2026-10-23)

1. Approve this leading-slot mapping and lifecycle reuse, including the already
   selected iOS replacement/no-swipe trade-off and singleton/group separation.
2. Approve page-only implied Android up through existing guarded Dart pop, with
   drawer/CloseButton implication deferred and no new maybePop API claim.
3. Approve rejecting leadingWidth and retaining existing hosted styling/gating
   restrictions on both platforms.
4. Authorize implementation after the hidesBackButton probe, retaining its observed
   native swipe behavior without compensation; return for review if the result
   requires a material change to this proposal.

## Executed prerequisite probe and transport names

Both fresh-baseline real-touch probes passed on 2026-10-23: iOS 27.0 and 26.4
pop for edge/content swipes with system back, and remain on the detail page
with hidesBackButton=true. [Evidence](../tasks/stage_3_appbar_evidence/leading_swipes_2026-10-23/README.md).
Both fixture files were restored byte for byte. No contract change is needed.

The existing AppBar scalar properties add `appBarLeadingId` (positive native
child ID; null means absent), `appBarAutomaticallyImplyLeading` (iOS boolean;
null defaults true), and `appBarImpliedUp` (Android boolean; null defaults false).
The referenced leading ID must be a direct AppBarIconButton child in the final
validated tree. It is excluded from trailing groups and menu ordering.
Android AppBar alone admits the existing `onPressed` event for implied up.
Explicit leading dispatches its own existing item's event. No new opcode,
measurement record, or navigation command is introduced. FFI_ABI admission is
published after validation as requested by the owner.

## Implementation and validation checkpoint — 2026-10-23

Implemented using existing AppBar element slots, hosted items, Toolbar navigation
button and guarded Navigator.pop. No new navigation coordination mechanism.
The approval condition is recorded above and in API_FIDELITY's PopScope entry.

Both complete native iOS suites pass: 142 tests, one pre-existing skip, zero failures
on each of iOS 27.0 and 26.4. Real Natively XCUITest edge/content cases pass on each:
system back pops, custom leading stays, callback runs, removing it restores pop.
Android host: 205 tests pass, including navigation-slot identity, disabling, click
routing, themed up and RTL. Pixel_9_Pro_Fold (`emulator-5554`) live flow passes up,
custom callback, unchanged trailing menu, system back and device-injected edge back.
Dart validates root/pushed/sheet/nested eligibility, repeated/stale up events,
separate-slot retention and hosted restrictions. Full suites and evidence are
listed in the [evidence record](../tasks/stage_3_appbar_evidence/leading_swipes_2026-10-23/README.md).

Runtime claims are limited to iOS 27.0/26.4 and the tested Fold. Drawer, fullscreen
CloseButton, arbitrary leading widgets and configurable leading width remain
outside this admission. No phase completion or commit is implied.

## Proposed amendment — Android hosted leading placement (2026-11-01)

- Status: **Open — no option approved.** No implementation has been made. Option
  A was declined on 2026-11-01: dropping container styling or visible text, or
  rejecting text-only leading that is admitted today, is not accepted. The
  placement defect stays open.
- Scope: Android `AppBar.leading` when the leading control is hosted as a
  configured native button (for example `IconButton.filled`, tonal, outlined or a
  text-bearing button). iOS, actions and the plain navigation-slot path are
  unchanged.

### Observable defect and platform evidence

This ADR's contract binds Android leading to `Toolbar.setNavigationIcon`. Later
hosting work places configured leading controls in the Toolbar as a START
custom view instead. MDC/AppCompat `Toolbar` lays out its navigation button, then
its title, then START custom views. It measures custom views in child order and
lays them out in reverse child order in RTL. A `CollapsingToolbarLayout` title is a
full-width START placeholder custom view. Independent MDC 1.14.0 evidence
(`AppBarDirectionReferenceTest.mdcStartCustomViewCannotPrecedeTitleExceptCollapsingLtr`,
8 cases) shows:

- standard bars: the custom view follows the title in LTR and RTL, whatever the
  child order;
- collapsing bars, LTR: the first child precedes the title placeholder;
- collapsing bars, RTL: the child measured before the placeholder lays out after
  it, and a child added after the placeholder receives zero width.

So no child order, offset-free, puts a hosted control before the title in
standard bars or RTL collapsing bars. Only the navigation slot precedes the title
in every configuration (`mdcStartSlotTitleAndMenuOrderInBothDirections`).

### Ownership

Toolbar owns leading placement, insets, touch target and RTL. Natively owns which
native representation it selects. The defect comes from selecting a custom view
for a slot Toolbar reserves for its navigation button.

### Options

- **A (declined 2026-11-01): Android leading always uses the navigation slot.** A hosted
  leading configuration that has an icon is projected as the navigation icon,
  keeping its callback, enabled and selected state, semantics label and explicit
  icon colour. Fill, outline and container appearance are not represented on
  Android's leading slot; this is documented as the Android mapping (Material's
  top app bar navigation icon is a plain icon button). A leading control with no
  icon (text only) is rejected on Android with guidance, instead of being placed
  after the title. Intrinsic measurement uses the existing navigation-icon mode,
  so it matches mounted construction. No ABI change; Dart projection and both
  Android hosts change.
- **B: keep the hosted control and move the title into a custom view after it.**
  Rejected: it replaces MDC title ownership (styles, centring, subtitle,
  measurement) and still cannot precede the collapsing title in RTL.
- **C: keep the current mapping as a documented deviation.** Rejected: it breaks
  this ADR's leading contract.
- Styling the navigation button through `toolbarNavigationButtonStyle` is not an
  option: AppCompat reads it once when it creates the button, so plain↔filled
  updates would need a new Toolbar and would lose native identity.

### Supported-mapping assessment (2026-11-01)

The public API of AppCompat 1.7.1 `Toolbar`, MDC 1.14.0 `MaterialToolbar` and
`CollapsingToolbarLayout` has no leading slot that hosts a view. Before the title it
offers only the navigation button (an `ImageButton` taking a drawable, a content
description and a click listener) and the logo (a non-interactive `ImageView`).
Custom views, including the collapsing title placeholder, follow the title as
recorded above. No supported mapping preserves the admitted contract for all
variants. Exact limitation by variant:

- default plain icon: already the navigation slot (no defect);
- filled, tonal or outlined icon-only: the slot can hold the icon, callback,
  enabled state and label, but not a MaterialButton container; drawing one onto
  the navigation button's background would emulate MaterialButton;
- text-bearing (text or icon+text): no slot before the title can show text.

Remaining choices, none approved:

1. keep the admitted hosted controls with their current placement and record it
   as an Android placement deviation per variant;
2. a new hosting model placing the hosted control as a native sibling outside
   `Toolbar` (needs its own probe of insets, centred and collapsing titles, RTL,
   measurement and an ADR, because Natively would own bar-chrome layout);
3. per-variant changes, each approved separately.

### Acceptance if approved

LTR and RTL; automatic and explicit leading; standard, medium and large bars
including collapse; plain↔filled updates; title and subtitle updates; search
coexistence; constrained widths; callbacks, enabled state and TalkBack name;
measured height equal to mounted construction; Pixel_9_Pro_Fold emulator checks.

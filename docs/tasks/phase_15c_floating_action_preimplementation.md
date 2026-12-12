# Phase 15C — next Stage 2 slice: generic floating action placement

- Date: 2026-10-10; branch: `phase/15-theme-adaptive-design`.
- Preflight: **APPROVED** by explicit project-owner instruction on 2026-10-10.
  The bounded implementation and finite acceptance are **COMPLETE experimentally**;
  see [Section 7](#7-implementation-and-final-acceptance).
- Scope: one optional `Scaffold.floatingActionButton` application-widget slot.
  Stage 2 and Phase 15 remain incomplete; Stage 3 is outside scope.

Reviewed authorities: AGENTS required reading, [pre-implementation gate](../PRE_IMPLEMENTATION_GATE.md)
(spike passed with accepted limitations), [supported surface](../SUPPORTED_SURFACE.md),
[API fidelity](../API_FIDELITY.md), accepted
[Stack layout](../adr/0014-stack-layout-and-parent-data.md),
[environment](../adr/0016-environment-viewport-insets-and-directionality.md),
[native animation](../adr/0007-native-animation-execution.md),
[navigation](../adr/0023-native-navigation-and-routing.md) and
[no-chrome interaction](../adr/0024-ios-no-chrome-interactive-page-pop.md) decisions.
No accepted decision is reopened.

Owner approval recorded before implementation: exactly one nullable
`Widget? floatingActionButton` parameter/property, default null, fixed trailing-bottom
placement within the measured body, 16 logical pixels beyond residual safe padding,
generic native content, existing resize policy, deferred interior-content avoidance
and no implicit FAB animation. Existing defaults, owners and ABI contracts remain.
No location/animator, Hero, docking, styling or aliases are approved. Implement
and accept this slice only; **do not stage, commit or push** its changes.

The approved [2026-10-11 keyboard-policy completion](phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11)
supersedes historical bottom-slot/IME arithmetic in this record. Current body end
is H−max(K,D), with the generic action's existing residual-safe-area/16-pixel
pocket; the bar remains at H. Earlier native test expectations are aligned for
future reuse without repeating this completed programme. Original evidence,
public API, native identity and no-implicit-motion boundaries remain.

## 1. Accepted checkpoint

Reviewed implementation, tests, public demos, specifications, task records and
changed-file manifests were checkpointed locally in two logical commits:

| Commit | Reviewed scope |
|---|---|
| `32db3e86a1d6a22591e20a6cdc05a987c785e293` | Accepted integrated theme/Scaffold implementation, rotation/application generation, native corrections, tests, demos and oracle; 53 files. |
| `9608389600be870e40e188451c151c4e431e69eb` | Accepted specifications, ADR-0023 viewport clarification, task records and retained acceptance evidence; 263 files. |

No push, amend, history rewrite or discarded work. Generated Android build
fingerprints and Flutter/Xcode environment metadata were excluded. Scoped native
logs and XCTest attachments are intentional evidence; failed attempts remain
visible. The working tree was clean after these commits. **This record remains
uncommitted pending review.**

Final hygiene: 31 Dart files already formatted; six repository hygiene suites and
the architecture check across 12 packages reported zero violations. Authored
changes passed whitespace and relative-link checks. All 38 hashes in the latest
[viewport manifest](phase_15b_evidence/continuation/android_viewport/changed_files.json)
matched before checkpoint documentation cleanup. Cleanup aligned roadmap status,
current slot/theme names and the first-slice completion paragraph; historical
manifests were not rewritten. Completed acceptance programmes were not rerun.

The approved minimum [theme foundation](phase_15a_theme_foundation_preimplementation.md),
[iOS rotation/application-generation correction](phase_15_ios_rotation.md), and
[first experimental Scaffold slice](phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction)
are complete at their recorded evidence level. Final Android acceptance is
**7 affected unit tests plus 1 overall public-demo native test, all passing**, on
the API 36 second emulator, with genuine full software-keyboard geometry,
clipped-sheet viewport mapping, hide propagation and retained native identity.
Earlier failures are not counted as passes. The historical **Android API 37 ANR
remains unresolved**; this checkpoint makes no broader responsiveness claim.
Physical-device/all-version acceptance and the recorded theme-demo landscape
overflow are not newly claimed or reopened.

## 2. Selection and existing ownership

The [roadmap](../ROADMAP.md#stage-2-optional-scaffold-and-screen-composition)
still defers native chrome integration, body extension, floating placement and
page overlays. They do not form one implementation slice:

- **Select floating placement:** existing virtual Stack/Positioned/Align can
  place caller content inside the already measured body without querying sibling
  heights, adding a native wrapper or introducing a new control.
- **Defer native chrome:** native bars and their occupied/obscured-region reports
  need a separate mapping against accepted presentation ownership.
- **Defer body extension:** extending behind measured bars also requires an
  explicit descendant-media contract. The existing Scaffold has no measured
  sibling-to-build geometry facility; do not add post-frame feedback merely to
  admit these flags.
- **Defer general overlays:** banners, snack bars, persistent sheets, overlay
  coordination, docking/notches and interior-obstruction avoidance are separate
  contracts. Existing native sheet routes remain navigation presentations.

Existing abstractions inspected:
- [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart): stable
  three-branch Column, keyboard exclusion, generic bars and body media.
- [Stack/Positioned](../../packages/natively_widgets/lib/src/stack.dart),
  [Align](../../packages/natively_widgets/lib/src/align.dart), Padding and
  [SafeArea](../../packages/natively_widgets/lib/src/safe_area.dart): finite
  structural placement, directional alignment and canonical inset consumption.
- [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), Theme,
  native control measurement, Element reconciliation and
  [materializer](../../packages/natively_engine/lib/src/materializer.dart):
  inherited values, intrinsic metrics, compatible identity and ordered leaves.
- [Visibility](../../packages/natively_widgets/lib/src/scroll_visibility.dart),
  existing scroll hosts, runtime scheduling, navigation presentation roots and
  [ADR-0023](../adr/0023-native-navigation-and-routing.md): measured local
  viewport, root-space reveal and native interaction ownership.
- [UIKit host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) and
  [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt):
  indexed native child insertion/reordering and property/frame updates.

Reason a new abstraction is necessary: **none at the architectural level**. Extend the widgets
module's existing Scaffold composition; reuse existing layout nodes and native
leaves. Private const `_ScaffoldBody` and `_ScaffoldBar` widget classes express
those existing composition responsibilities under AGENTS widget-class composition.
The directly relevant demo helper becomes `_DemoButton`; no new layout owner.

Ownership analysis:
- Dart owns: immutable slot configuration, inherited media/theme, constraints,
  measurement coordination, structural rectangles and ordinary invalidation.
- Natively owns: compatible Element/native identity, materialization order,
  transport and lifecycle delivery through existing owners.
- Native platform owns: control feedback/accessibility, hit testing, scroll and
  focus interactions, keyboard and navigation/presentation animation.

Platform requirement being satisfied: correctly ordered native content with
ordinary native touch dispatch, placed inside the effective presentation viewport.
Why existing ownership is insufficient: **it is sufficient**; only the optional
Scaffold composition is missing. No new scheduler, layout engine, environment
channel, navigation owner, native renderer or interaction state machine.

## 3. Verified public/native contracts

Flutter API verified: **yes**, public declarations and placement/default logic
inspected from tag **Flutter 3.47.2 / Dart 3.13.2**, framework commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`:
[Scaffold source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
(blob `efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`) and
[floating placement source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/floating_action_button_location.dart)
(blob `7fdb7492d69e709f2805bc758ac2171e05def01c`). Upstream declares
`Widget? floatingActionButton = null`; null location resolves to `endFloat`,
with directional trailing alignment and a 16-pixel margin. Its bottom placement
also consults Material sheet/snack-bar geometry and its default animator supplies
entrance/exit/move motion. Those Material coordination/animation semantics do not
follow from admitting the nullable slot.

The complete 28-argument/matching-property inventory and relevant public helpers
in [15B Section 3](phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit)
were reviewed against the pinned declarations. Final admission: only
`floatingActionButton` moves from deferred to experimental. Current `key`, `body`, `appBar`, `bottomNavigationBar`,
`backgroundColor`, `resizeToAvoidBottomInset` retain their accepted mappings.
`floatingActionButtonLocation`, footer buttons/alignment/decoration,
`extendBody`, `extendBodyBehindAppBar` remain deferred to separate Stage 2 work;
`geometryOf`/supporting geometry types remain deferred, with no new geometry
publication mechanism proposed. `floatingActionButtonAnimator`, drawer/endDrawer
and callbacks, primary, drawer drag/barrier/scrim/edge/enable parameters,
`bottomSheet`, `bottomSheetScrimBuilder`, restorationId and ScaffoldState helpers
remain not admitted under that audit. No supporting location/animator/control
class is exposed here; inherited framework members are unchanged.

Intentional deviations: generic existing native content, fixed placement inside
Natively's allocated body, no Material FAB styling/Hero/docking/overlay movement
or implicit FAB animation; existing generic `Widget? appBar` and keyboard bar
placement deviations remain. Shared basic placement cases require pinned oracle
evidence; this is not a claim of complete Material `endFloat` compatibility.

On iOS, ordinary UIKit subview order provides visual stacking; existing host
indexed insertion is sufficient ([Apple view hierarchy contract](https://developer.apple.com/library/archive/documentation/WindowsViews/Conceptual/ViewPG_iPhoneOS/CreatingViews/CreatingViews.html)).
On Android, existing indexed `ViewGroup.addView` and native touch dispatch remain
the owners ([ViewGroup API](https://developer.android.com/reference/android/view/ViewGroup),
[touch interception contract](https://developer.android.com/develop/ui/views/touch-and-input/gestures/viewgroup)).
There is no reason to intercept body touches or install a full-screen hit shield
for a floating child. Actual overlap/touch delivery still requires native evidence.
These hierarchy APIs predate the repository floors: iOS example deployment 15
and Swift package 16; Android min 24, compile/target 36, Material Components
1.13.0. No new version branch, SDK increase or dependency upgrade is required.
Existing accepted safe-area/IME/presentation behaviour is reused, not reprobed.

## 4. Exact proposed API and composition

**Approved and implemented:** add `Widget? floatingActionButton` to the existing constructor
and matching final property, default **null**. All six current constructor entries
and defaults remain unchanged, including effective resize **true**. Placement is
fixed **trailing-bottom**, with **16 logical pixels beyond residual safe padding**.
No public location, safe-area policy, margin, animator or new control constructor.

```dart
// Approved usage; existing Button remains a native text control.
Scaffold(
  appBar: const Text('Notes'),
  body: notes,
  bottomNavigationBar: footer,
  floatingActionButton: Button(title: 'Add', onPressed: addNote),
)
```

Use incoming finite constraints W×H and resolved ambient media M, not
MediaQuery.size or recovered native/root values. Preserve the accepted
[15B arithmetic](phase_15b_scaffold_preimplementation.md#5-exact-minimum-proposal-and-composition-arithmetic):
K=M.viewInsets.bottom for resize true, otherwise 0; C=max(0,H−K).
Q=M.removeViewInsets(bottom) when resizing, otherwise M. Present bars consume
only their admitted edges. If measured outer bar heights are T and D, the body
B is `(0,T,W,max(0,C−T−D))` when bars fit; existing Flex overflow behaviour remains.
R=Q.removePadding(top: appBar present, bottom: bottomNavigationBar present).

Inside that Expanded region, retain a stable virtual Stack: body first, a stable
floating branch second. The latter uses Positioned.fill, existing SafeArea on
all four edges (minimum zero, maintainBottomViewPadding false), Padding(16) and
Align(AlignmentDirectional.bottomEnd). Alignment requires ambient Directionality
as the existing primitive does; NativeApp already supplies it. Omit SafeArea/media
wrappers when no media exists; never fabricate an environment snapshot.

The body continues receiving **R unchanged**; the floating content receives
**F=R.removePadding(all four)** through SafeArea. For each consumed edge,
F.padding=0, F.viewPadding=max(0,R.viewPadding−R.padding), and F.viewInsets is
unchanged. Preserve source size, scale, DPR, appearance provenance/availability
and unmatched inset fields. The 16-pixel application margin is not an environment
intrusion. Never reconstruct padding from viewPadding/viewInsets; explicit
overrides and ancestor transformations remain authoritative.

For a fitting child of measured w×h, in Scaffold coordinates:

- LTR x=W−R.padding.right−16−w; RTL x=R.padding.left+16.
- y=T+B.height−R.padding.bottom−16−h.

Top/side residual padding also constrains the loose child pocket. Child size must
obey ordinary constraints; an exhausted pocket has ordinary zero available
extent, not guessed window geometry or swallowed layout errors. Application
content must fit; no impossible-viewport touch-size guarantee is introduced.

The floating child **does not shrink the body or alter its scroll padding**.
It can obscure interior body content; callers arrange explicit content spacing.
Its rectangle is not a full-width viewInset. Automatic focused-field avoidance
of this interior action is deferred. Existing IME reveal/coalescing/native gesture
rejection and keyboard-hidden cleanup remain unchanged.

Resize true moves the action with B above the represented keyboard, without
subtracting K twice. Resize false leaves it in the unresized body and it may be
obscured, just as the accepted generic bottom slot may be. Bar/ancestor consumption
is never repeated. Smaller/clipped routes use their measured local constraints,
insets and existing presentation-to-root mapping. Scaffold adds no page lifecycle.

No full-area native container is needed: unclipped Stack, Align, SafeArea and
Padding remain virtual. Floating native leaves are ordered after body leaves;
empty space retains native body hit testing and scrolling. Compatible body and
action identities survive property/metric changes and unrelated slot toggles;
null removes only action content. Typography changes use existing measurement,
colour changes existing property updates. Show/hide/reposition uses ordinary
rebuild/layout delivery, with no implicit FAB tween. Native leaf feedback and
existing keyboard/route animation remain platform-owned; reload/restart use the
existing lifecycle without a second path.

### Independently calculated fixture expectations

All units logical; w=56, h=48, LTR, side insets zero. Unless stated otherwise,
W=400, H=800, M.padding.top=M.viewPadding.top=24,
M.viewPadding.bottom=20; other insets zero. Bars, where present, have content
heights t=56/d=48. P/V/I below are **bottom fields**, not rebuilt native samples.

| Input | Body y..bottom | R(P,V,I) | Action (x,y) | F(P,V,I) |
|---|---|---|---|---|
| No bars/IME; P=20 | 0..800 | (20,20,0) | (328,716) | (0,0,0) |
| No bars; I=10, P=10, resize true | 0..790 | (10,10,0) | (328,716) | (0,0,0) |
| Both bars, no IME; P=20 | 80..732 (D=68) | (0,0,0) | (328,668) | (0,0,0) |
| Both bars; I=300, P=0, resize true | 80..452 (D=48) | (0,0,0) | (328,388) | (0,0,0) |
| Same media, resize false | 80..752 (D=48) | (0,20,300) | (328,688), potentially obscured | (0,20,300) |
| Route W=360/H=500; local P=V=0/I=120; t=40/d=30 | 40..350 | (0,0,0) | (288,286) | (0,0,0) |

Also assert direction/override consumption in the same deterministic layer:
R.padding.left=30/right=10 gives x=318 LTR or 46 RTL at W=400.
An ancestor that consumed the bottom safe edge and supplied H=780/P=V=I=0
gives body 0..780 and y=716; one that consumed IME and supplied H=500/P=V=I=0
gives body 0..500 and y=436. No second exclusion. Explicit R.P=7/R.V=20/R.I=0
gives y=729 and F.V=13 for body-only H=800. These are manual requirements for
tests, not results computed using the implementation under test.

## 5. Finite acceptance and stopping conditions

One shared public Dart demo extends
[scaffold_demo.dart](../../examples/counter/lib/scaffold_demo.dart), running through
the actual NativeApp/runtime on one existing iOS simulator and the API 36 second
Android emulator. No native-only fixture substitutes for this demo. Keep tests
bounded; do not form platform × configuration × version combinations.

| Requirement | Exact evidence layer / finite expectation |
|---|---|
| API, rectangles, residual media | Widgets `scaffold_floating_action_test.dart`: manual table above, directional/ancestor/override checks, null/body-only unchanged, bounded child constraints. Add a small pinned Flutter no-IME placement fixture using the existing `flutter_theme_oracle` disposable-project/provenance-check pattern; there is no existing Scaffold oracle. Keep theme fixtures unchanged and label divergent keyboard/Material policy independently. |
| Composition and dependency/identity isolation | Mounted `scaffold_floating_action_test.dart` checks using the existing `stack_widget_test.dart`, `stack_lifecycle_test.dart` and `presentation_materialization_test.dart` patterns: action insertion/removal leaves body State/native IDs intact; stable action colour update retains ID; text metrics remeasure; native leaf order has no full-area wrapper. Existing Stack tests need no duplicate assertions. |
| Actual overlap and native interaction | iOS `RunnerTests.swift` inspectors plus `tool/ios_navigation_control/ControlTests.swift` genuine taps/drags; Android `CounterAcceptanceTest.kt` genuine inputs. In one public-demo flow per platform: action tap updates its counter without invoking the overlapped body control; body tap/scroll outside it still works; compatible IDs retained. |
| Keyboard and route-local action placement | Same two native demo flows: root and existing smaller native sheet, actual software keyboard show/hide, record measured viewport/action/bar rectangles and retained focused editor selection. Android screenshot must show the actual full keyboard; use its observed IME top, not an assumed compact height. Reuse accepted clipping/hide mapping; verify only new floating placement. Resize-false policy is deterministic; the same native flows also check it during a real full-keyboard session, without another device programme. |
| Geometry, typography and lifecycle | Mounted media-size/text-scale update and reassembly assertions in `scaffold_floating_action_test.dart`: new action repositions/remeasures, body State persists. Reuse accepted rotation, native text measurement and restart/reset evidence where owners are unchanged. Capture one changed-viewport step in each native flow; repeat lifecycle/native measurement programmes only if implementation changes their contracts. |
| Architecture/public/regression gates | Formatting/analyse of touched packages, repository hygiene/architecture checks; affected Scaffold/visibility/Stack suites and existing stack layout/property tests if structural composition changes. Repeat complete pinned API audit, then update supported-surface status only after passes. No completed Stage 1/native acceptance rerun. |

Accept only when new deterministic checks and both genuine public-runtime flows
pass with retained evidence and documented deviations; screenshots alone or one
platform passing do not close the slice. Stop if required hit testing, interior
occlusion, animation or geometry cannot use existing owners without architectural
change. Draft a narrow ADR and await approval rather than adding a coordinator,
focus replay, new native view or geometry/environment channel. Preserve root
**NATE v3/192 bytes**, route **NATE v2/176 bytes** and **mutation ABI v5**; no
new native mechanism or ABI modification is required. The initially unexpected,
bounded Android retirement-filter defect is documented in Section 7. Preserve
API 37 ANR as unresolved.

## 6. Approval and ordered implementation sequence

Owner decisions **explicitly approved on 2026-10-10**:
1. Admit experimental `Widget? floatingActionButton = null` on Scaffold.
2. Approve fixed trailing-bottom placement, residual safe avoidance plus 16-pixel
   margin, generic content and no location/animator/control API in this slice.
3. Approve explicit resize-false obscuration and deferred interior-content
   avoidance/implicit FAB motion as intentional compatibility deviations.

No ADR/ABI amendment is required **for this bounded proposal**. Accepted Dart
layout, environment, native animation/interaction and no-chrome presentation
contracts remain sufficient. A request for native chrome, docking, automatic
interior-obstruction management or FAB animation requires its own contract review.

Approved implementation sequence, now completed:
1. Add independent failing placement/media/identity cases and bounded oracle
   fixtures; preserve previously accepted evidence.
2. Extend Scaffold with the nullable slot and stable virtual body/action branches
   using the existing primitives, without production changes outside this owner
   unless a demonstrated bounded defect requires them.
3. Add a readable shared public demo action/toggle, overlapping body control and
   existing sheet path; do not change generated-app defaults or add Stage 3 APIs.
4. Run the affected deterministic suites and final architecture/public hygiene.
5. Execute the two finite genuine native demo flows and retain new-only evidence.
6. Repeat the pinned API audit, record limitations and update experimental surface
   documentation after acceptance. Stop at this slice; no automatic next stage.

Current stopping point: this bounded implementation is accepted at the finite
evidence level below and remains uncommitted. No unresolved public/architectural
decision or ADR/ABI amendment is required for this slice. **Stop here; await
explicit owner approval for any further Stage 2 work.**


## 7. Implementation and final acceptance

Completed 2026-10-10 on `phase/15-theme-adaptive-design`, without staging,
committing, pushing, discarded work or a later-stage start. [Retained evidence](phase_15c_evidence/README.md)
and [changed-file manifest](phase_15c_evidence/changed_files.json) record exact scope.
The prior AGENTS convention change is preserved separately in the manifest.

The widgets module extends only the existing Scaffold owner: nullable generic
slot, stable body/action virtual Stack branches, residual SafeArea, 16-pixel
Padding and directional Align. `_ScaffoldBar` replaces the relevant widget-returning
helper without changing its media policy. Body keys/State/native IDs and compatible
action IDs persist through admitted updates. `_DemoButton` replaces the demo's
widget-returning helper; the shared public Dart example adds a toggle, ordinary
native Button action and genuinely overlapping body control. No private framework
imports, FFI, service extension or platform-specific workaround enters the demo.

One demonstrated native defect required six production lines in the existing
Android `applyPublicationPublish` owner. Canonical action retirement includes
`UnregisterEvent`; the Android old-branch filter rejected that existing command
with `INVALID_PUBLICATION` (-23), whereas the accepted iOS publication handler
already admits it. The fix admits it only for nodes within the old publication,
then uses existing validation/atomic mutation/event cleanup. An independently
reasoned host test verifies out-of-scope rejection, unchanged sibling/event state,
valid retirement, retained sibling, terminal replay and successor behavior. This
corrects an incomplete mapping of the accepted single mutation pipeline; it does
not change ABI shape, publication semantics, reconciliation or navigation ownership.
No ADR amendment, new synchronization mechanism or iOS production-host change.

| Evidence | Final result / stopping criterion |
|---|---|
| New independent Dart coverage | **17 passed**, including nine manual media/geometry cases, asymmetric LTR/RTL, smaller local viewport, explicit overrides/ancestor consumption, null-slot legacy behavior, body State/native IDs, ordered native leaves, colour versus metrics and reassembly. |
| Affected Dart regression/property suites | **74 passed total**, including the 17 new checks plus existing Scaffold, visibility, Stack widget/lifecycle and randomized Stack layout properties. Previously completed Stage 1/platform programmes were not rerun. |
| Pinned Flutter oracle | **4 cases generated and matched**: no-IME LTR/RTL with/without bars, Flutter 3.47.2 / Dart 3.13.2. These are fixture cases inside one Dart conformance test, not four additional test-run passes. |
| Android host regression | **1 affected unit test passed**, covering the old-publication event-retirement defect and its sibling-scope boundary. |
| Android public-runtime acceptance | **1 overall native test passed** on second Pixel 9 Pro/API 36 emulator. Actual overlapping taps dispatch independently; genuine drag reaches body controls; bar height, full 1008-physical-pixel IME, resize-false obscuration, clipped native sheet, hide propagation and exact editor/scroll/action objects checked. Root `floating` selection 8 and sheet `sheet` selection 5 retained. |
| iOS public-runtime acceptance | **1 genuine external UI flow + 1 mounted inspector passed together** on iPhone 17 Pro/iOS 26.0. Actual overlapping taps/drags, bar-height geometry, full software keyboard (345 logical pixels), resize-off/on within the active IME, smaller native sheet/show/hide, focus/text/selection and exact native object identity verified. Local measured rectangles are used independently of UIKit presentation transforms. |
| Final gates | Touched Dart sources formatted and analysed; six repository hygiene suites and architecture check across 12 packages pass, with zero violations. Complete pinned Scaffold constructor/member inventory rechecked; only the floating slot changes admission. Whitespace, documentation links and manifest hashes checked. |

Earlier failed attempts are recorded in the evidence index and are not passes.
The iOS driver initially mistook a keyboard accessibility element for actual
software-keyboard obstruction on a second focus request; the final resize check
uses the already visible keyboard and independent native geometry. Android Back
leaves field focus intact, so its second focus request is preceded by the demo's
existing Hide keyboard action. Inspector assertions no longer demand focus during
legitimate keyboard-dismissal animation. None of these fixture corrections changes
production focus, keyboard or layout ownership.

ABI boundaries remain root NATE v3 **192 bytes**, route NATE v2 **176 bytes**,
mutation ABI **v5**. Existing Theme/ThemeData, appBar/bottomNavigationBar,
Navigator/Router, SDK/dependencies and native animation owners are unchanged.
Supported-surface/API-fidelity records were updated only after both native flows
passed. No broader version/device/responsiveness claim: historical Android API 37
ANR remains unresolved; physical devices, Stage 3, native chrome, body extension,
general overlays, custom FAB locations/animations, docking and interior-content
avoidance remain deferred or not admitted as classified in Section 3. Stage 2 and
Phase 15 remain incomplete. Acceptance stops at this completed floating-slot slice.
## 8. Owner-approved bottom-spacing impact — 2026-10-10

The [focused spacing revision](phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10)
removes implicit bottom/side SafeArea from the generic bottom child. Actual D
shrinks by residual safe padding for a bare child; the unchanged action pocket
therefore ends lower by that amount with the keyboard hidden. Explicit caller
SafeArea recovers that reservation once. Full-keyboard cases whose residual
bottom padding is zero are unchanged. The historical pinned floating fixture
already contains explicit bottom SafeArea and is preserved; the matching Dart
oracle case now supplies that same wrapper explicitly. All earlier native
measurements stay historical. The affected deterministic suites and focused
public-runtime spacing flows pass with retained native identity; no completed
15C programme is repeated. Fixed placement, constructor/defaults and motion
deferral are unchanged. Proposed ADR-0036 does not admit implicit motion.

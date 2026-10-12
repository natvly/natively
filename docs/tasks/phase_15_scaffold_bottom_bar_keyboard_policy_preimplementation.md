# Scaffold bottom navigation keyboard policy — preflight and implementation checkpoint

- Date: 2026-10-11; branch: `phase/15-theme-adaptive-design`.
- Status: **COMPLETE for the approved experimental correction** (2026-10-11).
  The owner approved the Section 8 decisions and bounded implementation.
  Sections 1–8 preserve the preflight at approval; Section 9 preserves the
  historical Android blocker. Section 10 records final native acceptance and
  experimental-surface/API-fidelity completion.
- Scope: anchor the generic `bottomNavigationBar` at the local Scaffold bottom;
  resize body/action geometry by the larger of its measured height and the
  effective keyboard obstruction. Preserve the accepted no-implicit-SafeArea
  correction. Phase 15E and keyboard motion remain separate proposals.

AGENTS mandatory reading order, Widget-class composition, relevant accepted ADRs
0001, 0003, 0007, 0014, 0016, 0017, 0023 and 0035, runtime/API-fidelity/baseline/
definition-of-done contracts and the Phase 15 roadmap were reviewed. Reuse the
completed [15B](phase_15b_scaffold_preimplementation.md),
[15C](phase_15c_floating_action_preimplementation.md),
[15D](phase_15d_body_extension_preimplementation.md) and
[spacing evidence](phase_15_scaffold_spacing_evidence/README.md).
The [pending 15E record](phase_15e_bottom_body_extension_preimplementation.md)
and [Proposed ADR-0036](../adr/0036-ios-keyboard-following-geometry.md) were read
and remain unchanged. Completed native acceptance programmes were not rerun.

## 1. Pinned Flutter contract and bounded oracle

Flutter API verified: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
The actual SDK version and source hashes were checked, not inferred from the
default SDK or the recording. Source authorities:
[Scaffold](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
(blob `efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`) and
[FAB locations](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/floating_action_button_location.dart)
(blob `7fdb7492d69e709f2805bc758ac2171e05def01c`). No implementation is copied.
Live [resize documentation](https://api.flutter.dev/flutter/material/Scaffold/resizeToAvoidBottomInset.html)
describes body/floating-widget avoidance; the pinned algorithm governs details.

For finite local height H, measured bottom child D, effective
K = `resize ? localMedia.viewInsets.bottom : 0`, and body top Y:

- `_ScaffoldLayout.performLayout` (1026 onward) positions the bottom child at
  `max(0, H - D)`. Its rectangle does not move upward by K. The native keyboard
  can cover it. Generic children receive no implicit SafeArea.
- Content bottom is `max(0, H - max(K, D))`. Body maximum height is
  `max(0, contentBottom - Y)`, not `H - K - D - Y`.
- With resizing disabled, K=0. Body still reserves D; keyboard obscuration
  remains real. Bottom-child media preserves bottom viewPadding as padding when
  its viewInset is nonzero (`_addIfNonNull`, 2904 onward). An explicit SafeArea
  can therefore keep its bottom height, without an implicit wrapper being added.
- Body media removes padding for present bars, then removes bottom viewInsets
  only when resizing. Independent local P/V/I overrides are not reconstructed.
- Flutter `endFloat` uses contentBottom and its own `minViewPadding` margin;
  it is independent of an extended body's final height. Existing Natively fixed
  residual-SafeArea placement is a narrower contract; see Section 3.
- `extendBody` adds D back only when **K <= D**. When K>D, layout passes zero
  bottomWidgetsHeight to `_BodyBuilder`; its synthetic bottom padding becomes
  `max(residual padding.bottom, 0)`. Resize false uses K=0, even with a real IME.

The historical [six-case bottom-spacing oracle](../../tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json)
is preserved. A disposable **new** oracle ran one Flutter widget test covering
16 fixed-slot/resize/extension/local-override cases. All captured rectangles and
media matched independently calculated literal expectations. These establish
Flutter semantics, not Natively implementation/native acceptance.

Oracle setup: W=400, H=800, actual app-bar T=80; `primary: false` with a generic
PreferredSize adapter of that height, expanding body with an explicit SafeArea
content probe, fixed 40×40 action, ordinary bottom child h=48. Bottom P/V/I are
specified independently; top P/V=24. Each row records `[y0,y1]` full-width body/
bar bounds; action is `[344,y,40,40]`. Body media notation is
`(P.top; P.bottom,V.bottom,I.bottom)`; bar media is sampled **before** an explicit
child SafeArea. "extend" rows are upstream evidence only, not an API admission.

| Oracle case / inputs | Body; safe-content | Bar | Action y | Body media; bar bottom P/V/I |
|---|---|---|---|---|
| hidden (20,20,0) | [80,752]; same | [752,800] | 696 | (0;0,0,0); (20,20,0) |
| short (10,20,10) | [80,752]; same | [752,800] | 696 | (0;0,0,0); (10,20,10) |
| equal (0,20,48) | [80,752]; same | [752,800] | 696 | (0;0,0,0); (0,20,48) |
| tall (0,20,300) | [80,500]; same | [752,800] | 444 | (0;0,0,0); (0,20,300) |
| resize false, tall | [80,752]; same | [752,800] | 696 | (0;0,20,300); (20,20,300) |
| explicit bar SafeArea, short; D=58 | [80,742]; same | [742,800] | 686 | (0;0,0,0); (10,20,10) |
| explicit bar SafeArea, resize false/tall; D=68 | [80,732]; same | [732,800] | 676 | (0;0,20,300); (20,20,300) |
| override (7,40,10), explicit bar SafeArea; D=55 | [80,745]; same | [745,800] | 689 | (0;0,23,0); (7,40,10) |
| null bar, short | [80,790]; [80,780] | absent | 734 | (0;10,10,0); absent |
| present zero-height bar, hidden | [80,800]; same | [800,800] | 724 | (0;0,0,0); (20,20,0) |
| extend, short | [80,800]; [80,752] | [752,800] | 696 | (0;48,0,0); (10,20,10) |
| extend, equal | [80,800]; [80,752] | [752,800] | 696 | (0;48,0,0); (0,20,48) |
| extend, tall | [80,500]; same | [752,800] | 444 | (0;0,0,0); (0,20,300) |
| extend, resize false/tall | [80,800]; [80,752] | [752,800] | 696 | (0;48,20,300); (20,20,300) |
| both extension flags, tall | [0,500]; [80,500] | [752,800] | 444 | (80;0,0,0); (0,20,300) |
| smaller constraints H=420, T=56, I=180; media.size still 400×800 | [56,240]; same | [372,420] | 184 | (0;0,0,0); (0,20,180) |

Reproduction retained outside the repository at
`/var/folders/x4/4pgtj8zd6_595_nccwcd4h_00000gn/T/natively_bottom_keyboard_policy_oc1fwvgn`:
`test/oracle_test.dart`, `oracle.json`, `oracle.log`. Execute with
`/tmp/natively-phase15-flutter-oracle/bin/flutter test --reporter=expanded test/oracle_test.dart`
in that project; output marker `NATIVELY_KEYBOARD_POLICY_ORACLE=`. Inputs and
results above remain self-contained if disposable files expire. Probe-source
SHA-256 `36d3b0644b7959d7da23add5e97929124094e065c31df0a9662f88367d6a3c4c`;
captured JSON `4e6640ec0325f6619a15cc92d294d13a5d260e90ce6ac85bdaf0a73d74ac224f`.
Only disposable probe files and this record were created for this investigation.

## 2. Current cause and existing owners

Existing abstractions inspected:

| Existing owner / source | Current mechanism; proposed reuse |
|---|---|
| [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart), `build` | Outer Padding subtracts K from **all** slots; outer MediaQuery removes bottom I before either bar measures. Retain the ancestor path but use zero outer padding and full local media; pass resize/effective K into the existing slot adapter. |
| `_ScaffoldSlotsElement`, `_ScaffoldBar`, `_ScaffoldBodyBoundaryElement`, `_ScaffoldBody` | Stable body/top/bottom and body/action branches. Derive each slot's media separately; preserve top synthesis and dedicated widget classes. Keep null-slot/key/State paths. |
| [Measured node](../../packages/natively_layout/lib/src/multi_child_layout_node.dart), `MultiChildLayoutNode.measuredSlots` / `_MeasuredSlotLayoutNode.performLayout` | Currently receives C=H−K, measures T/D, then subtracts D again. Extend this existing internal adapter with a numeric bottom-obstruction input and normal layout invalidation; receive H and choose body end from max(K,D). No new node or pass. |
| [MultiChildLayoutElement](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart), [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart) | Ordinary retained-child reconciliation/attachment and layout/native invalidation. `configureChild` remains inside the existing body scope. |
| [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart), [SafeArea](../../packages/natively_widgets/lib/src/safe_area.dart) | Existing aspect dependencies, P/V/I transforms and appearance provenance; no new environment or safe-area policy. |
| [Dirty queue](../../packages/natively_engine/lib/src/dirty_queue.dart), [engine](../../packages/natively_engine/lib/src/engine.dart), [LayoutOwner](../../packages/natively_layout/lib/src/layout_owner.dart) | ADR-0035 scoped completion during layout, shared rebuild allowance, failure/retry, no recursive flush, pending-work publication checks and one canonical commit. Unchanged. |
| [Bootstrap](../../packages/natively/lib/src/bootstrap.dart), [presentation root](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart), ADR-0023 | Paired measured root/route constraints and environment, existing frame handoff. Never substitute media.size/global device dimensions or recover ancestor-consumed K. |
| [Scroll visibility](../../packages/natively_widgets/lib/src/scroll_visibility.dart), [scroll padding](../../packages/natively_widgets/lib/src/scroll_view_internal.dart) | Measured viewport/root-space intersection, geometry-triggered deferred reveal and admitted automatic padding. Retain native gesture rejection/coalescing and lifecycle boundaries. |
| [Native projection](../../packages/natively_widgets/lib/src/native_control.dart), [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt), [route fragment](../../native/android/src/main/kotlin/com/natively/android/NativelyRouteFragment.kt) | Retained native IDs and ordinary SET_FRAME/property updates; sampled IME overlap and clipped route-local viewport already exist. No host change is indicated. |

Reason a new abstraction is necessary: **none**. The missing capability is an
obstruction input and corrected body rectangle in the existing measured slots,
plus per-slot media configuration. Retaining the existing zero-valued Padding
avoids removing an ancestor that could remount compatible descendants. It does
not consume a region or create a second layout pass.

Ownership analysis:
- Dart owns immutable slot configuration, finite structural rectangles and
  derived local media; Natively owns reconciliation/scoped dependency completion
  and the single mutation transaction.
- Native platforms own controls, keyboard, physical scrolling/input, presentation
  and animation. Native intrinsic text measurement still determines D.
- Platform requirement being satisfied: let the real IME obscure bottom-anchored
  app content while body/action avoidance follows the public Scaffold contract.
- Why existing ownership is insufficient: ownership is sufficient; the present
  whole-composition exclusion encodes the wrong public policy.

UIKit already converts/intersects the keyboard frame with actual viewport bounds;
Android API 30+ samples `WindowInsets.Type.ime()` and maps its overlap to the
measured/clipped route viewport. Existing API 24–29 fallbacks remain unchanged.
[Android's documented inset observation](https://developer.android.com/develop/ui/views/layout/sw-keyboard#check-keyboard-software-visibility)
does not require moving every app child above the IME. No Auto Layout/Android
structural layout, native wrapper, root pan/resize, SDK/dependency change or new
keyboard animation is proposed. Existing full-width bottom-inset limits remain;
floating/interior/split keyboard avoidance is unclaimed.

## 3. Exact proposed geometry, media and public defaults

**Proposal only:** constructor remains the current eight entries. Nullable
`resizeToAvoidBottomInset = null` still resolves to true; no policy flag or alias
is added. `appBar`/`bottomNavigationBar` remain generic Widget slots. No implicit
bottom/side SafeArea is restored. Body-only Scaffold still retains safe padding
for explicit SafeArea/automatic scroll consumers.

Let M be the effective local media; H/W are incoming finite constraints **after**
ancestor consumption. K=`resize ? M.I.bottom : 0`, or zero without media. Measure
actual T/D once at the available width, including caller wrappers once; absent
slots have zero height. Let A=top-extension flag with a present appBar, Y=A?0:T.

```text
E = max(0, H - max(K, D))
body: x=0, y=Y, width=W, height=max(0, E-Y)
appBar: existing measured slot at y=0
fitting bottomNavigationBar: y=H-D, height=D (ends at H)
fitting action: bottom=E-R.padding.bottom-16; top=bottom-actionHeight
```

The action remains in the body's existing positioned branch, with its current
SafeArea and 16-pixel margin; body does not reserve space for it. Exhausted
pockets use existing valid finite constraints, not negative dimensions or a
magic minimum. Existing oversized-bar Flex overflow diagnostics/positioning and
unbounded-constraint rejection remain explicit: fitting-slot formulas do not
claim Flutter parity for bars exceeding available height. In that existing
overflow case, bottom y remains `max(Y,H-D)` and body height clamps to zero.

Per-slot descendant media (P=padding, V=viewPadding, I=viewInsets):

1. Composition retains M. The appBar keeps its existing top/side SafeArea over M;
   it consumes only those actual edges, retaining bottom P/V/I. No global
   keyboard transform is applied to both bars anymore.
2. Bottom child receives G=`M.removePadding(removeTop: true)`. If **resize is
   false and G.I.bottom != 0**, propose Flutter's conditional
   `G.copyWith(padding: G.padding.copyWith(bottom: G.viewPadding.bottom))`.
   Bottom/side regions are otherwise retained. An explicit child SafeArea reads
   G, consumes its padding and contributes to D exactly once. This resize-false
   media correction is an explicit semantic approval item, not a SafeArea change.
3. Body starts with R=`M.removePadding(top: appBar present, bottom: bar present)`;
   then `R.removeViewInsets(removeBottom: true)` only if resize is effective.
   Use the actual API's `removeTop`/`removeBottom` names. Existing top extension
   replaces only R.P.top with `max(R.P.top,T)` before retained body configuration.
4. Thus body bottom P is zero for a present bar, otherwise M.P.bottom;
   V=`max(0, M.V.bottom - (barPresent ? M.P.bottom : 0) - (resize ? M.I.bottom : 0))`;
   I is zero when resizing, otherwise M.I.bottom. Present **zero-height** bars
   still consume P by presence; absent bars do not. The action SafeArea consumes
   R.P once for its descendants, subtracting that P from V with the existing
   clamp. Its additional 16-pixel margin is ordinary spacing, not another inset.

Only explicit geometry/media transforms change fields; size, text scaling,
brightness/contrast/motion provenance and unrelated aspect dependencies survive.
Do not infer P=max(V−I,0) after overrides; do not add V to I or treat
max(P,I)=max(V,I). Ancestor-consumed keyboard geometry must arrive with residual
local media; Scaffold cannot infer whether a caller's inconsistent override was
intentional or already accounted for an obstruction.

Retained intentional FAB difference: Flutter's ordinary endFloat margin is
`max(16, minViewPadding.bottom-(H-E)+16)`; minViewPadding.bottom becomes zero
for resizing with a nonzero I. Natively keeps **16 beyond residual body P**.
For the oracle's null/short row, proposed Natively action y=724, Flutter y=734;
for present-zero/hidden, Natively y=744, Flutter y=724. Body/bar/media match;
these already-narrow generic-action semantics are not silently broadened into
Material endFloat compatibility. Fixed bars with D=48 in the table have matching
action endpoints. No FAB location/animator admission or motion claim is made.

## 4. Before/after and independently calculated local examples

W=400, H=800, T=80, bare D=48, action h=40; fitting slots, top extension off.
Bottom triples refer to effective M; R is body media. Bar G is **proposed**.

| Case M(P,V,I) | Current body; bar | Proposed body; bar | Proposed R; G | Action y: current → proposed |
|---|---|---|---|---|
| hidden (20,20,0) | [80,752]; [752,800] | unchanged | (0,0,0); (20,20,0) | 696 → 696 |
| short (10,20,10) | [80,742]; [742,790] | [80,752]; [752,800] | (0,0,0); (10,20,10) | 686 → 696 |
| I=V (0,20,20) | [80,732]; [732,780] | [80,752]; [752,800] | (0,0,0); (0,20,20) | 676 → 696 |
| K=D (0,20,48) | [80,704]; [704,752] | [80,752]; [752,800] | (0,0,0); (0,20,48) | 648 → 696 |
| tall (0,20,300) | [80,452]; [452,500] | [80,500]; [752,800] | (0,0,0); (0,20,300) | 396 → 444 |
| resize false, tall | [80,752]; [752,800] | unchanged for bare D=48 | (0,20,300); (20,20,300) | 696 → 696; action may be covered |
| explicit SafeArea, short; child h48 | [80,732]; [732,790], D58 | [80,742]; [742,800], D58 | (0,0,0); (10,20,10) | 676 → 686 |
| explicit SafeArea, resize false/tall; child h48 | [80,752]; [752,800], D48 | [80,732]; [732,800], D68 | (0,20,300); (20,20,300) | 696 → 676 |
| independent override (7,40,10), bare D48 | [80,742]; [742,790] | [80,752]; [752,800] | (0,23,0); (7,40,10) | 686 → 696 |
| ancestor consumed safe area; H=756, T=56, M=(0,0,0) | [56,708]; [708,756] | unchanged | (0,0,0); (0,0,0) | 652 → 652 |
| ancestor consumed keyboard; H=500, T=80, M=(0,0,0) | [80,452]; [452,500] | unchanged | (0,0,0); (0,0,0) | 396 → 396 |

Smaller route: local H=420, T=56, D=48, M=(0,20,180), actual local origin
(40,160). Current body [56,192], bar [192,240], action y136. Proposed body
[56,240], bar [372,420], action y184. In presentation/root coordinates those
become body y[216,400], bar y[532,580], action y[344,384]; actual IME intersects
the route at y[400,580]. No whole-window I is subtracted again. With top extension
on, body becomes [0,240], P.top=56, and explicit SafeArea content remains
[56,240]. This is deterministic evidence geometry, not an emulator cross-product.

For settled real-demo sizes retained in the spacing evidence, predictions are:

| Recorded case | Current body end / bar / action y | Proposed endpoint, using the same independently measured H/T/D/K |
|---|---|---|
| iOS H874,T118,D20,K345,h48 | 509 / [509,529] / 445 | body end529; bar[854,874]; action y465, bottom513 |
| Android H952,T108,D19,K336,h48 | 597 / [597,616] / 533 | body end616; bar[933,952]; action y552, bottom600 |

These are **predictions**, not fresh native passes. Hidden bare-text geometry
and independently measured native text heights are preserved. New acceptance
must measure current H/T/D/K, not hard-code these device dimensions or demand
equal native typography/appBar heights between Flutter and Natively.

## 5. Canonical transaction, contract impact and Phase 15E

Execution stays Rebuild → Layout → Materialise → Commit:

1. Existing environment/configuration delivery rebuilds affected providers and
   bar consumers through the normal dirty drain. Full-height slot constraints
   and current numeric K are installed/invalidate the existing measured node.
2. Its existing layout call measures T/D, calls `_configureBody`, and derives
   current R/top synthesis. `runLayoutConfiguration` updates the retained body
   provider and drains only affected scoped descendants before body layout.
3. Fetch the current body node after configuration; lay it out with the new
   rectangle, assign bar positions. Existing body/action composition resolves
   action constraints once. No body-to-bar height feedback or extra pass.
4. Existing queue/LayoutOwner termination, retry and pending-work checks apply.
   An exception leaves the last committed snapshot intact; unresolved work
   cannot materialise or commit a partially updated geometry batch.
5. Compatible Element/State/native IDs and registered native parents persist.
   Bare bar frames normally remain unchanged across IME show/hide; body/action
   receive ordinary frame mutations in the one canonical batch. Geometry changes
   still wake existing focused reveal even with zero nearest residual I.

Architectural risk is bounded to supplying current K and media before bar/body
measurement. A stale obstruction input, wrong local coordinate space or removing
the retained Padding ancestor could respectively publish stale rectangles,
consume the IME twice or remount compatible children. Normal node invalidation,
measured local constraints and the unchanged ancestor path address these risks;
the deterministic geometry/identity checks below must prove them. No additional
queue, feedback pass or native ownership change is justified.

This proposal intentionally supersedes the accepted above-keyboard policy in
[LAYOUT](../LAYOUT.md#optional-scaffold-composition--approved-phase-15b-first-slice),
the 15B–15D geometry expectations, API fidelity and supported-surface wording.
It also changes [ADR-0035](../adr/0035-layout-local-descendant-configuration.md)'s
"after Scaffold's existing keyboard exclusion"
description. **Before implementation**, obtain approval and amend the existing
LAYOUT/ADR-0035 descriptions narrowly: measure full local H, use max(K,D) for
body allocation, retain bottom anchoring and slot-specific media. No new ADR,
transaction phase or ownership reversal is needed. No accepted text is silently
overridden by this preflight. Preserve historical evidence as evidence of the
previous policy; revise affected expectations, not unrelated assertions.

Pending **15E Sections 4–6 require revision before their own approval**:

- Replace C=H−K, bar C−D and body/action sequential subtraction with the base
  E=H−max(K,D), bar H−D and action pocket ending at E.
- Remove its deliberate K>D extension/above-IME-bar deviation. Future bottom
  extension should activate only when requested, bar present and **K<=D**;
  fitting raw body then ends at H. K>D keeps raw body ending at E and passes
  synthetic occupied height zero. Body P.bottom is `max(R.P.bottom, admittedD)`,
  never unconditionally D and never forcibly zeroing an independent residual P.
- The action pocket always ends at E and receives the pre-bottom-synthesis media;
  extended body height must not displace it. Existing top synthesis is independent.
- Full original M supplies bar media; explicit SafeArea and resize-false media
  preservation change D where appropriate. Apply the guard to **measured** D,
  not content height, old D or viewPadding. Geometry/appearance overrides survive.

With H800,T80,D48,hAction40 and normal media, proposed future extension results:

| Effective K | Extended raw body | Synthetic P.bottom / SafeArea body | Action y |
|---|---|---|---|
| 0, 10, 20 or 48 | [80,800] | 48 / [80,752] | 696 |
| 300 | [80,500], extension suppressed | 0 / [80,500] | 444 |
| real I300, resize false (K0) | [80,800], possibly covered | 48 / [80,752]; R.V/I=20/300 | 696, possibly covered |
| smaller H420,T56,D48,K180 | [56,240], extension suppressed | 0 / [56,240] | 184 |

No `extendBody` API/implementation is approved here. The existing 15E file is
preserved byte-for-byte; this record identifies the required revision separately.

ADR-0036 remains **Proposed / BLOCKED**. The
[timing investigation](phase_15_ios_keyboard_motion_investigation.md) found
busy focus-commit hide ordering and premature actual-hidden cleanup from zero
reveal insets. Neither is resolved by moving the bar. Do not alter focus commits,
UIKit timing, native scroll cleanup, presentation animation or claim smooth FAB
motion. The historical API 37 ANR remains separate and unresolved.

## 6. Complete public-surface decision

All 28 pinned constructor entries/matching properties were rechecked; only the
semantics of existing bar/resize composition are proposed to change. Nullable
entries default null unless shown. Supporting/member classifications retain the
[15B audit](phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit).

| Complete inventory | Decision |
|---|---|
| `key`, `body`, `appBar`, `bottomNavigationBar`, `floatingActionButton`, `backgroundColor`, `resizeToAvoidBottomInset` | Existing experimental APIs; types/defaults unchanged. Generic appBar is Widget?, upstream PreferredSizeWidget?. Bar/resize correction is proposed, not admitted yet. |
| `extendBodyBehindAppBar = false` | Existing experimental admission and measured top-media contract retained. |
| `extendBody = false` | Deferred to separately revised/approved Phase 15E. |
| `floatingActionButtonLocation`, `persistentFooterButtons`, `persistentFooterAlignment = AlignmentDirectional.centerEnd`, `persistentFooterDecoration` | Deferred to separate Stage 2 placement/footer work. |
| `floatingActionButtonAnimator` | Not admitted; no approved mapping for the Flutter motion animator. |
| `drawer`, `onDrawerChanged`, `endDrawer`, `onEndDrawerChanged`, `drawerDragStartBehavior = DragStartBehavior.start`, `drawerBarrierDismissible = true`, `drawerScrimColor`, `drawerEdgeDragWidth`, `drawerEnableOpenDragGesture = true`, `endDrawerEnableOpenDragGesture = true` | Not admitted; native drawer interaction/back/animation mapping remains unapproved. |
| `bottomSheet`, `bottomSheetScrimBuilder = _defaultBottomSheetScrimBuilder` | Not admitted; persistent Material sheet/scrim semantics are not native route-sheet semantics. |
| `primary = true` | Not admitted; no Material PreferredSize/status-bar policy. |
| `restorationId` | Not admitted pending an approved restoration subsystem. |

`of`, `maybeOf`, `hasDrawer(registerForUpdates: true)`, `createState` and
ScaffoldState getters/imperative helpers remain not admitted; `geometryOf` and
ScaffoldGeometry remain deferred. Existing Widget/State lifecycle/debug APIs
retain their own contracts. No controller, geometry publisher or callback added.
Intentional deviations retained: generic top/side-SafeArea appBar, native theme/
typography, stateless Scaffold, fixed generic action placement and absent Material
interaction/motion systems. **Above-keyboard bottom placement is proposed for
removal**, rather than renamed or preserved as another convenience policy.

## 7. Finite acceptance and stopping conditions

Implementation acceptance is **not run or claimed** by this preflight.

| Requirement | Exact existing evidence layer / bounded change |
|---|---|
| Hidden, short, equal and taller K; resize false | `packages/natively_widgets/test/scaffold_test.dart`: literal Section 4 rectangles/media; fixed h/D plus existing bare-text oracle. Change sequential-exclusion expectations only. Compare new pinned rows above without regenerating historical fixtures. |
| Null/zero/explicit SafeArea, ancestor consumption and independent overrides | Same suite: body/media presence distinction, SafeArea h+P once, resize-false h+V, H500/I0 ancestor, P7/V40/I10 override. Retain unbounded/overflow validation; add one exhausted keyboard-pocket bound assertion only where changed. |
| Action endpoint and compatible identities | `scaffold_floating_action_test.dart`: revised K>D/smaller-route endpoints, unchanged hidden/resize-false residual-SafeArea contract; mounted engine/mutation assertions for body/editor/bar/action IDs and parents across show/hide/resize with compatible configuration. Do not require identity through intentionally incompatible subtree replacement. |
| Top extension and dependency isolation | `scaffold_body_extension_test.dart`: top false/true with taller IME and retained/const body; current P.top=T before layout, one commit. Existing unrelated-aspect, failure/retry and ADR-0035 engine tests remain evidence unless their underlying mechanism changes. |
| Viewport/reveal | `scaffold_visibility_test.dart`: smaller local route and zero-residual-I resized viewport; native resize-false overlap is intersection of actual scroll viewport with root IME, not full I added again. For H800,D48,I300 it is 252, not 300. Retain deferred layout-completion reveal/coalescing/gesture rejection. |
| Flutter public comparison | Extend the existing shared [public Dart demo](../../examples/counter/lib/scaffold_demo.dart) comparison with observation adapters from [the retained Flutter demo](phase_15_scaffold_spacing_evidence/flutter/comparison_main.dart.txt). Use actual runtime, generic bare Text and explicit SafeArea variants, resize true/false and fixed generic action; compare independently measured H/T/D/K and D−textHeight, not whole-screen font pixels. Preserve its completed baseline observations. |
| Genuine iOS | One bounded root→smaller-sheet→root flow using `RunnerTests` mounted inspection plus the established external `ControlTests` genuine input driver. Reuse `testScaffoldBottomSpacingMountedInspection` / `testScaffoldBodyExtensionMountedInspection` inspection helpers; select a single focused flow rather than rerunning those completed programmes. Actual UIKit frames/converted keyboard intersection prove bar ends at H and is covered, body ends at E, action clears IME when resize=true; native typing/scroll/action input and hide restoration prove interaction and identity. |
| Genuine Android | One focused `CounterAcceptanceTest` public-runtime flow, reusing measured native MotionEvent scroll/tap helpers from `scaffoldBodyExtensionPublicDemo` and spacing inspection. Responsive preserved Pixel 9 Pro/API 36 only. Require test-method entry, full software keyboard (not floating toolbar), independently clipped route bounds/IME overlap, covered bar at local bottom, body/action endpoints, focus/scroll/hide/dismiss restoration and actual view/parent identity. |
| Final gates | Only affected Dart suites, formatting/analysis, architecture and repository hygiene checks; complete API audit, authored links/whitespace and evidence manifest. Update experimental supported-surface/API-fidelity completion only after both native flows pass. No Stage 1–15D blanket rerun/device-version product. |

Each native flow: measure bare hidden root; show full keyboard by genuine focus;
type and reveal the final editor; verify covered bar plus resized body/action;
check resize false and explicit bar SafeArea using reachable real controls; hide
and verify restored geometry; open one smaller native sheet with existing genuine
bounded return-to-controls touch input; check top extension, full keyboard,
scroll/reveal, retained identities and dismissal/restored root. Collect native
rectangles, original/residual media, actual keyboard intersection and full-keyboard
images. Native inputs use current measured uncovered target/viewport intersections,
not fixed coordinates, direct callbacks or accessibility-only scroll assumptions.
Deterministic short/equal/override cases need no artificial native keyboard matrix.

Pass requires exact independent geometry/media expectations and all selected
native flow assertions. Successful builds/screenshots alone do not pass. If
system control is unhealthy, stop as an environment blocker; if a genuine runtime
failure occurs, report the first requirement without weakening it. Known early-zero
cleanup must not be relabelled resolved from settled frames; any exposed lifecycle
change outside this geometry approval stops for separate review. No speculative
probes, indefinite input loops, new scheduler or native timing workaround.

## 8. Implementation sequence and owner decisions

After explicit approval only:

1. Amend existing LAYOUT/ADR-0035 wording for full-height measurement, body-only
   obstruction and per-slot media; preserve their transaction/ownership rules.
2. Record the new pinned cases as focused conformance evidence and revise the
   affected deterministic expectations first, preserving historical results.
3. Update existing Scaffold composition/media and measured-slot obstruction
   input; keep stable ancestor/slot classes, constructors, keys and identities.
4. Run affected deterministic suites/analysis/formatting and architecture checks.
5. Complete the single shared-demo genuine flow on each platform and the bounded
   pinned-Flutter comparison; archive measured evidence, then update fidelity/
   experimental surface/task records. Stop if native/lifecycle approval is needed.
6. Stop. Revise/reapprove 15E separately; ADR-0036 remains outside this work.

Exact owner decisions required: approve replacing the existing above-keyboard
bottom-bar policy with local-bottom anchoring plus max(K,D) body/action geometry;
approve per-slot media including Flutter's **resize-false nonzero-I bottom padding
preservation**; approve the corresponding narrow accepted-document amendment and
bounded implementation/acceptance scope. This mapping requires no new public
member, ADR, ABI amendment, scheduler, environment channel or native-host change;
approval of the existing ADR's narrow policy amendment remains required.
Root NATE v3 **192 bytes**, route NATE v2 **176 bytes**, mutation **v5**,
Navigator/Router, native view/interaction/animation owners remain unchanged.

Verification for this investigation: new pinned oracle **1 test / 16 cases** and
independent literal comparisons passed; documentation links and authored
whitespace checked. Only this new repository record is created; pre-existing
ADR-0036/motion/spacing/15E work is preserved. No production/test/export/native
source, historical fixtures or accepted classifications changed; nothing staged,
committed or pushed. **Stop for explicit owner approval.**

## 9. Approved implementation checkpoint — 2026-10-11 (historical)

This preceding blocked checkpoint is preserved. [Section 10](#10-final-acceptance--2026-10-11)
records the resumed acceptance and supersedes its completion status.

The owner's subsequent approval supersedes the historical approval requests
above. [LAYOUT](../LAYOUT.md) and [ADR-0035](../adr/0035-layout-local-descendant-configuration.md)
were amended first, explicitly superseding above-keyboard bottom-slot placement.
Their lifecycle, failure/retry and one-commit guarantees are unchanged.

Implementation reuses `Scaffold`, `_ScaffoldSlotsElement`, `_ScaffoldBar`,
`MultiChildLayoutNode.measuredSlots`, MediaQuery/SafeArea transforms and ADR-0035
descendant completion. The existing measured-node factory accepts an optional
numeric obstruction callback reading the retained element's latest configuration.
It validates finite nonnegative obstruction, measures bars against full H,
configures the body, then lays it out before materialisation. No new owner,
production class, scheduler, layout pass, environment channel or mutation path.

The bottom bar now ends at local H; body/action exclusion uses `max(K,D)`.
The retained outer Padding is zero. Bar media retains local bottom insets;
resize-false/nonzero-I restores bottom padding from viewPadding. Body removes
present-slot padding before the resize-dependent bottom-viewInset transform.
Public constructors/defaults, top extension, explicit SafeArea, generic action
placement, independent overrides and environment provenance remain as specified
in Section 3. ABI, native hosts, navigation and dependencies are unchanged.

Evidence and the exact [changed-file manifest](phase_15_scaffold_keyboard_policy_evidence/file_manifest.md)
are retained in the [correction evidence index](phase_15_scaffold_keyboard_policy_evidence/README.md).

| Gate | Current outcome |
|---|---|
| Affected deterministic checks | **93 distinct tests passed**. The first four-suite run passed 92; the subsequently added resize-false viewport case passed with its six-test suite, five of which overlap. Do not total these as 98. |
| Independent Flutter reference | Approved preflight's **1 test / 16 cases** preserved without regeneration; 12 applicable rows plus the prior six-case spacing fixture have focused Natively expectations. Four bottom-extension-only rows remain reference for deferred 15E. |
| iOS genuine public-runtime flow | **1 external UI test + 1 mounted inspection passed**, one paired root→sheet→root flow on iPhone 17 Pro/iOS 26.0. Actual full keyboard, covered anchored bar, body/action endpoints, explicit bar SafeArea, resize false, final-editor typing/reveal, native drag, smaller route, hide/dismiss restoration and registry-selected native identity assertions pass. |
| Android public-runtime flow | **Not started; environmental blocker**. Correct target boots but unrelated Settings repeatedly times out; its input-dispatch ANR and a later Google Play services ANR are recorded. Current UI-tree inspection failed. APK builds pass; successful builds/install do not establish acceptance. |
| Extended Flutter public-demo comparison | Prior accepted shared-demo spacing comparison preserved. The new resize-false native comparison remains pending; the 16-case widget oracle is semantic reference, not a substitute for that flow. |
| Affected final gates | Analysis, six-file formatting, architecture (12 packages/zero violations), repository hygiene (six suites/zero violations), authored documentation links/whitespace and preservation checks pass; exact logs are indexed. |

iOS independently measured root H=874, bare D=20, top T=118 and K=345:
bar [854,874], body [118,529], action bottom 513. With explicit bar SafeArea and
resize false, D=54, body end 820 and action bottom 804; the real keyboard still
covers the bar. The keyboard-visible sheet's **own** H=812, T=56, D=20, K=345
gives body [56,467], local bar [792,812], action bottom 451. Its hidden viewport
returns to approximately H=469.667; no device-size fallback is used.

The Android target remains `emulator-5558`, AVD
`Natively_Phase15D_Pixel9Pro_API36`, API 36/arm64, automatic graphics with
observed ANGLE/SwiftShader. Host has 63 GiB free disk and 32 GiB RAM; final memory
pressure reports 40% free. Settings launches returned timeout (12,340 and
12,979 ms waits); UI-tree inspection first returned a null root and then exceeded
a bounded 15-second host deadline. The blocked test-APK install was cancelled;
no instrumentation method or feature checkpoint is claimed. The first proven
failure is system-control responsiveness, not a Natively assertion. Its root
cause is unestablished. No wipe/reboot/renderer loop or framework workaround.

**Stop condition reached:** preserve the passing deterministic/iOS evidence;
resume Android only after an independently healthy system control, then run the
existing selected test without weakening assertions. Finish the bounded Flutter
comparison and completion documentation after both native flows pass. Existing
API-fidelity/supported-surface classifications and historical 15B–15D acceptance
records are deliberately not promoted or rewritten at this blocked checkpoint.
Older native programme assertions encoding the superseded geometry must be
aligned before those programmes are reused; they were not selected or rerun.

Remaining deviations: generic top/side-SafeArea appBar, native theme/typography,
stateless Scaffold and the Section 3 generic-action residual-padding policy.
No Material endFloat/motion semantics added. ADR-0036 remains Proposed/BLOCKED,
15E remains a proposal requiring reassessment, and historical API 37 ANR is
separate. Pre-existing motion/spacing/15E files are hash-preserved. No staging,
commit, push or later-stage implementation.

## 10. Final acceptance — 2026-10-11

**COMPLETE for the approved experimental keyboard-policy correction.** The
existing production implementation was preserved during this continuation.
Neither all Stage 2 nor Phase 15 is complete.

Existing owners and public API remain those in Section 9. Flutter API verified:
the complete pinned Scaffold constructor/property/static/State inventory in
Section 6, plus bottom layout/media and floating-placement source contracts at
Flutter **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. All eight admitted constructor entries
and every deferred/not-admitted classification remain; no public member/default
or new Material promise is added.

| Gate | Final evidence |
|---|---|
| Deterministic and reference | **93 distinct passes** and the **1 test / 16-case** oracle retained unchanged; neither programme rerun. |
| iOS | Prior paired **1 external UI + 1 mounted test** retained; no repeat. |
| Android required public flow | `CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo`: **OK (1 test)**, 24.286 s, 9 root + 4 sheet measurement checkpoints. Full software IME, real editing/touch/scroll/hide, top extension, explicit SafeArea/resize false, local sheet/dismiss restoration and compatible native identities pass. |
| Paired public comparison | Existing Android bottom-spacing inspection expanded to eight previously unverified policy states: **OK (1 test)**, 18.125 s. Pinned Flutter public adapter independently measures the same eight configurations. All eight paired rectangle/root-media/bar-media comparisons pass; typography/top-safe handling and generic action differences remain explicit. |
| Final checks | Canonical formatting, affected analysis, architecture (12 packages), hygiene (six suites), Swift syntax, authored documentation links/whitespace and manifest/preservation hashes pass. Swift parsing is not a new iOS native acceptance. |

The separate clean control is `emulator-5560`, AVD
`Natively_KeyboardPolicy_Pixel9Pro_API36_Control`, API 36 Google APIs Play Store
16-KiB-page ARM64 image revision 7, emulator 37.2.12.0/build 16428233, automatic
graphics (actual ANGLE/Vulkan SwiftShader/GLES 3.1), HVF, four cores/4096 MiB.
Boot, unrelated Settings/launcher input, ADB, APK installation, instrumentation
registration and no system ANR were independently checked. Host initially had
62 GiB free disk, 32 GiB RAM and 38% reported free memory. Original AVDs/data
were preserved. One host QEMU hang interrupted the extra comparison after the
required flow and Flutter comparison passed; one same-configuration recovery,
independent system checks and APK restoration led to the final eight-state pass.
No renderer loop, wipe, global ADB reset or production workaround was used.

The first resumed required flow exposed a **test measurement discrepancy**:
the sheet's raw off-window view height equalled root H. The existing ADR-0023
contract requires its window/ancestor-clipped visible viewport. A public native
touch diagnostic measured raw [0,720,1280,3576] and visible [0,720,1280,2856].
The test now uses `getGlobalVisibleRect`, converts to screen coordinates and
intersects the actual root window before asserting a smaller viewport. All
geometry, input, keyboard and identity assertions remain. No production fix or
weakened smaller-sheet requirement was necessary.

Android density is 3: root H=952, T=108, bare Text D=19, persistent bottom V=24,
full keyboard K=336 logical pixels. Bar ends at 952; keyboard-visible body end
616/action bottom 600. Explicit SafeArea with resize false gives D=43, body end
909/action bottom 893. The sheet's independently clipped H=712, local T=56,
D=19 and K=336 give body [56,376], bar [693,712], action bottom 360. Retained
editor/scroll/action/parent identities and return to the root pass.

The [eight-state table and actual measurements](phase_15_scaffold_keyboard_policy_evidence/README.md#paired-public-runtime-comparison--eight-states)
show that added safe padding agrees (0 or 24) without demanding identical Text
height (Natively 19, Flutter 23). Flutter Material endFloat's short-bar minimum
also leaves a 17-pixel gap in bare/no-IME-obstruction cases; Natively retains its
approved 16-pixel generic-action gap. Root and bar media are actual observations
on both runtimes; Natively body-media dependencies are proved by retained
deterministic checks, rather than inferred from a native window field.

Earlier native-test expectations were aligned before future reuse: measured Text
height replaces fixed old bar heights; bottom anchoring and body `max(K,D)` are
used in the root/floating/sheet inspections, including resize-false explicit bar
SafeArea. These older programmes were **not rerun**. Exact files and evidence are
in the [manifest](phase_15_scaffold_keyboard_policy_evidence/file_manifest.md).

Stop: the approved experimental correction is accepted; no further production
work is authorised here. ADR-0036 remains **Proposed/BLOCKED**; motion,
focus/commit sequencing and scroll cleanup are unchanged. Phase 15E remains
unapproved and needs a separate revision against this corrected policy.
Historical API 37 ANR and physical-device/all-version coverage remain separate.
No staging, commit, push, new ABI/host/dependency work or later stage.

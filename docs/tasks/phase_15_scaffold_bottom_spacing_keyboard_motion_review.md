# Scaffold bottom spacing and iOS keyboard motion — focused review

- Date: 2026-10-10; branch: `phase/15-theme-adaptive-design`.
- Status: **owner-approved bottom-spacing correction implemented and accepted**
  at the focused deterministic, pinned Flutter, iOS Simulator and Android API 36
  evidence levels below. Keyboard motion is **Proposed / BLOCKED**, not implemented.
  Phase 15E remains a separate, unapproved proposal.
- Findings: implicit bottom SafeArea explains the extra spacing. Keyboard
  geometry is delivered as an endpoint without a UIKit frame-animation context;
  dismissal geometry is deliberately withheld until `keyboardDidHide`.

AGENTS mandatory reading order, Widget-class composition, animation/API-fidelity
contracts, relevant accepted ADRs (particularly 0007, 0016, 0017 and 0035), and
the [15B](phase_15b_scaffold_preimplementation.md),
[15C](phase_15c_floating_action_preimplementation.md),
[15D](phase_15d_body_extension_preimplementation.md) and
[15E](phase_15e_bottom_body_extension_preimplementation.md) records were reviewed.
The existing demo change from a fixed 48-high bottom child to bare Text and the
uncommitted 15E record were preserved. Completed acceptance was not rerun.

Sections 1–6 retain the original investigation and pre-approval observations.
Their old implicit-SafeArea description and pending approval language are
historical. Section 7 records the owner's subsequent narrow approval, revised
current contract and new evidence; it does not relabel earlier measurements.

## 1. Existing owners and verified references

Existing abstractions inspected:

| Owner / source | Responsibility reused |
|---|---|
| [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart): `_ScaffoldBar`, `_ScaffoldSlotsElement`, `_ScaffoldBody` | Bar composition, measured body media, stable body/action branches and action placement. |
| [Measured slots](../../packages/natively_layout/lib/src/multi_child_layout_node.dart) | Measure T/D before body configuration; local constraints own the rectangles. |
| [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), [SafeArea](../../packages/natively_widgets/lib/src/safe_area.dart) | Existing P/V/I transforms, appearance provenance and aspect dependencies. |
| [Text](../../packages/natively_widgets/lib/src/text.dart), intrinsic measurement service and [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) | Native font measurement supplies the Text's intrinsic information; Dart owns its allocated rectangle. |
| [Bootstrap](../../packages/natively/lib/src/bootstrap.dart), [runtime adapter](../../packages/natively_runtime/lib/src/runtime_adapter.dart) | Environment delivery, staged constraints, coalesced pending flush and `__natively_runtime_frame__` handoff. |
| [Engine](../../packages/natively_engine/lib/src/engine.dart), [dirty queue](../../packages/natively_engine/lib/src/dirty_queue.dart) | Rebuild → Layout, including ADR-0035 scoped configuration → Materialise → one canonical Commit. |
| iOS host: `sampleEnvironment`, keyboard observers, `applyMutations` | Screen-to-local keyboard intersection, existing environment channel, retained UIKit frame/property updates. |
| [iOS pages](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift), [application rotation handoff](../../examples/counter/ios/Runner/AppDelegate.swift) | Native measured route bounds; precedent for applying canonical frames inside a UIKit transition. |
| iOS `NativelyScrollView` | Native gestures, focused reveal, temporary keyboard range and hide cleanup. |

Reason a new abstraction is necessary: **none established**. Spacing can change
the existing private bar composition. Keyboard motion is a proposed extension of
existing native notification/commit coordination, subject to the lifecycle risks
below. Extracted composition must remain dedicated private widget classes with
constructor dependencies and stable keys; no widget-returning helper workaround.

Ownership analysis:

- Dart owns immutable widget configuration, inherited media and target structural
  rectangles, including the floating action's endpoint.
- Natively owns measurement adaptation, reconciliation, transaction ordering,
  canonical mutations and environment transport.
- UIKit owns keyboard transitions, native view presentation interpolation,
  focus/scroll gestures and sheet/navigation presentation.

The platform requirement is coordination with the keyboard's actual transition.
Existing ownership is sufficient for endpoint layout and identity; the missing
part is an approved native timing handoff for these layout changes. Do not add
a scheduler, layout pipeline, environment channel or native view owner.

Flutter API verified: generic `Scaffold.bottomNavigationBar` composition/media,
Scaffold layout/FAB location computation, and iOS keyboard-inset delivery.
Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`. Local tag source was inspected;
the installed newer Flutter checkout is not a pinned runtime oracle.
Scaffold blob: `efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
The complete 28-entry audit in [API fidelity](../API_FIDELITY.md) and the 15E
record remains the inventory; this review proposes no new public member.

References:
[pinned Scaffold](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart),
[pinned FAB locations](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/floating_action_button_location.dart),
[pinned iOS keyboard manager](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/engine/src/flutter/shell/platform/darwin/ios/framework/Source/FlutterKeyboardInsetManager.mm).

## 2. Bottom spacing: cause, measurements and residual media

`_ScaffoldBar.build` wraps a present bottom child in
`SafeArea(left: true, top: false, right: true, bottom: true)`. The measured slot
therefore includes its residual bottom padding. Pinned Flutter's bottom-slot
assembly passes the application child directly into its layout slot, removing
top media padding but retaining bottom/side padding for that child's consumers.
It does not automatically add a SafeArea.

The [15D native observations](phase_15d_evidence/ios/D912245F-533F-4E7F-8092-4E9B69444930.json)
independently establish the following **local** allocated geometry. Sample
indices are zero-based. The old child was `SizedBox(height: 48, child: Text(...))`:
the UILabel's allocated 48 is not the bare Text's intrinsic height.

| Recorded sample / local geometry | Local H; raw bottom P/V/I | UILabel y/height | Slot outer D, independently derived |
|---|---|---|---|
| Root, bars, keyboard hidden (2) | 874; 34/34/0 | 792 / 48 | 874 − 792 = **82 = 48 + 34** |
| Root, full keyboard (5) | 874; 0/34/345 | 481 / 48 | (874 − 345) − 481 = **48** |
| Smaller sheet, restored/hidden (30) | 469.667; 34/34/0 | 387.667 / 48 | 469.667 − 387.667 = **82** |
| Keyboard-expanded sheet (22) | 812; 0/34/345 | 419 / 48 | (812 − 345) − 419 = **48** |

For the current bare Text at font size 16, let **hN** be its independently
measured native intrinsic height at the current effective width/text scale.
It is not justified to call it 16 or reuse the old 48. Current code allocates
`D = hN + Q.padding.bottom` when side padding does not change wrapping;
with side padding, hN is measured at the reduced width. The source-level extra
bottom padding is confirmed; hN has **not been measured in this review**.
A bounded debugger inspection of the running Counter failed to return a usable
expression result; it was interrupted/detached and Counter was resumed. No
fresh Flutter run or keyboard interaction was claimed as native evidence.

Let M be effective ambient media and H the incoming finite local height:

```text
K = resize ? M.viewInsets.bottom : 0
C = max(H − K, 0)
Q = resize ? M.removeViewInsets(removeBottom: true) : M
current bottom outer height D = measured SafeArea(child) height
fitting bottom slot = [C − D, C]
body residual R = Q.removePadding(top: appBar present, bottom: bottom slot present)
```

Existing transforms are significant: removing bottom viewInsets sets I to zero,
reduces V by the old I with a zero floor, and leaves P unchanged. Removing
padding zeros P and reduces V by the old P; it leaves I unchanged. They preserve
appearance provenance. Do not reconstruct native insets after local overrides.

| Raw root bottom P/V/I | Q bottom P/V/I | Current bottom child after SafeArea | Body R bottom |
|---|---|---|---|
| 34/34/0 | 34/34/0 | 0/0/0 | 0/0/0 |
| 0/34/345 | 0/0/0 | 0/0/0 | 0/0/0 |
| 10/20/10, illustrative partial obstruction | 10/10/0 | 0/0/0 | 0/0/0 |

There is **one implicit bottom-safe-padding charge**, not evidence of double
consumption in this composition: D includes it, body stops above D, and body/FAB
media has that edge removed. The root keyboard exclusion consumes K separately.
For raw native fields, the text's bottom gap is K + P.bottom = max(V.bottom, K)
when resizing. This is not V + K. It is also not an identity to impose on explicit
overrides or ancestor-transformed media. Standalone SafeArea and automatic
ListView/GridView padding retain their established behaviour.

### Minimal proposed correction — approval required

1. A generic `bottomNavigationBar` gets **no implicit SafeArea on any edge**.
   Measure the application child itself. No safe-area policy parameter or alias.
2. Give that slot `Q.removePadding(removeTop: true)`, following the pinned generic
   bottom-slot contract. Retain Q's bottom/side P/V/I for explicit child consumers.
   This is also a revision to the currently accepted bottom-child residual media,
   which instead retains top and consumes bottom/sides.
3. Keep the existing body presence-based top/bottom media removal and measured
   occupied-slot exclusion. A present bare bar can overlap the unsafe screen edge;
   its presence does not prove it avoids the whole native safe inset. This is the
   application child's responsibility, as with Flutter's generic slot.
4. Callers wanting safe placement use their own
   `SafeArea(top: false, child: ...)`. It consumes the retained bottom/side fields
   once; the measured D includes that explicit wrapper naturally.
5. Keep appBar composition, constructor/defaults, names, resizing and the accepted
   **above-keyboard** bottom-slot policy. Flutter positions its generic bottom slot
   at H and computes body content bottom using the larger of IME and slot height;
   Natively positions the slot at C. These remain intentionally different.

With default resize and hidden keyboard, the bare bar retains bottom 34/34/0;
the body retains 0/0/0. With the full keyboard, both receive bottom 0/0/0 after
the existing keyboard transform. With resize false, the bar retains ambient
bottom P/V/I; this review does not add Flutter's conditional
`maintainBottomViewPadding` media rewrite. An explicit override can therefore
have a different result from native raw relationships. No ABI or new owner is
needed for this spacing correction.

## 3. Keyboard motion: concrete delivery and remaining uncertainty

The iOS host's `keyboardWillChangeFrame` observer caches the notification's
screen-space endpoint. `sampleEnvironment(in:)` converts it into the current
root/route view coordinates, intersects measured bounds, and admits full-width
bottom-edge obstruction. A positive endpoint immediately updates the existing
root environment and refreshes live route environments.

Bootstrap replaces root MediaQuery, stages constraints and requests a normal
coalesced flush. The existing action subtree computes its new rectangle from
current body geometry, residual SafeArea and 16-point margin. The engine lays out,
materialises and commits; `applyMutations`' ordinary `setFrame` assigns the retained
UIView's frame. **That path has no keyboard animation duration/curve context.**
It supplies correct endpoints, not a transition between them.

On a will-change endpoint with no remaining obstruction, the observer restores
the previous cached keyboard frame. It reads duration/curve only to start native
scroll-range cleanup. Dart/root/route viewInsets remain at the old value until
`keyboardDidHide`, which then clears the cache, publishes environment and schedules
endpoint layout. Consequently, hiding cannot animate the action's target layout
during the keyboard's dismissal merely by wrapping the existing did-hide commit.

Retained [15C native observations](phase_15c_evidence/ios-native-observations.json)
show root action y=417 with I=345 (sample 1), and y=728 with I=0 and bars present
(sample 3), height 48 and retained action/body identities. Travel is 311, explained
by 345 keyboard exclusion minus the 34-point change in implicit bar padding.
These samples prove endpoints/identity, **not motion quality or timing**.
The 15D root sample 14 also has external keyboard overlap zero while body geometry
still ends at 481; settled sample 15 returns it to 792. Intermediate sheet samples
must not be treated as settled route geometry.

Apple supplies a will-change notification, screen-space end frame, duration and
animation curve. Its documented conversion preserves the raw curve bits in
`UIView.AnimationOptions` (`curve << 16`). Reuse those notification values rather
than translating them through Natively's smaller scroll-curve enum or choosing
an application duration. Zero-duration changes need immediate endpoint application.
See Apple's [will-change notification](https://developer.apple.com/documentation/uikit/uiresponder/keyboardwillchangeframenotification),
[end frame](https://developer.apple.com/documentation/uikit/uiresponder/keyboardframeenduserinfokey),
[duration](https://developer.apple.com/documentation/uikit/uiresponder/keyboardanimationdurationuserinfokey)
and [animation curve](https://developer.apple.com/documentation/uikit/uiresponder/keyboardanimationcurveuserinfokey).

Pinned Flutter's iOS keyboard manager interpolates the keyboard inset with native
animation/spring information and supplies intermediate viewport metrics on vsync.
Scaffold then recomputes geometry from those metrics. Its FAB location transition
is not the sole explanation of keyboard motion. Copying that per-frame viewport
delivery would introduce the very extra scheduling/layout activity excluded here.
Study it as precedent for the observed contract, not a Natively implementation.

### Proposed native coordination — conditional, not an accepted design

Retained UIKit frames can participate in a native animation while Dart computes
the target rectangles once. The existing rotation handoff already delivers an
environment callback, lets it return, and invokes `__natively_runtime_frame__`
inside UIKit's animation context. The runtime service consumes pending work only
when idle and invalidates the older scheduled flush. Reuse this ordering, not
rotation's two-flush root/route sizing sequence.

The minimum candidate for an ordinary docked keyboard transition is:

1. On the main-thread will-change notification, capture its endpoint/duration/raw
   curve and derive existing environment snapshots in actual measured root/live
   route coordinates. Do not create an environment packet or animation ABI field.
2. Deliver those existing environment callbacks synchronously and let all of them
   return. Install a private synchronous host timing scope for the runtime handoff;
   only eligible retained frame assignments in validated mutation application
   enter UIKit's keyboard-timed animation closure.
3. Invoke the existing pending-runtime-frame service once while idle. Its ordinary
   rebuild/layout/configuration/materialisation produces one canonical target
   mutation batch. UIKit interpolates compatible retained view frames; Dart's
   model geometry describes the endpoint, not intermediate keyboard frames.
4. Retarget from current native presentation when interrupted. Preserve existing
   recycled-rebind suppression, native gesture authority and compatible identities.
   Only the admitted compatible frame changes may join keyboard timing; do not
   implicitly animate unrelated properties that coalesce in the same batch or
   interpolate/replay contentOffset and editing state. That restriction belongs
   in the existing host mutation application, not another mutation pass. No Dart
   completion state or FAB entrance/exit contract is added.
5. Keep context local to this synchronous handoff. Failure/non-idle delivery must
   not leave animation metadata for a later unrelated commit or recurse into the
   engine. Existing failed-commit retry semantics remain authoritative.

Two material issues must be resolved in a narrow ADR/test design **before code**:

- **Hide lifecycle:** publish the target zero inset at will-change to animate the
  target frames, while the native scroll owner keeps keyboard-only range until
  the keyboard is actually hidden. [ADR-0017](../adr/0017-native-backed-scrolling.md)
  requires that boundary. Currently a zero-occlusion ensure-visible request can
  call `clearKeyboardRangeWhenHidden` immediately. Advancing Dart's zero inset
  without reconciling that existing path can prematurely retire range or disturb
  an active gesture. This is not solved by adding a UIView animation closure alone.
- **Sheet timing:** UIKit changes the accepted demo sheet from local H≈469.667
  to H=812 during keyboard presentation. The will-change notification does not
  establish that target route bounds are already measured. Reuse the existing
  route measurement callback/handoff only when current bounds are authoritative;
  never predict sheet size or substitute root dimensions. Whether that callback
  can place the target canonical commit inside the same native transition remains
  unverified. If it cannot, stop for review rather than add another layout pass,
  timer, frame callback or navigation coordinator to conceal it.

Smooth ordinary show/hide is a reasonable bounded target, but exact Flutter
spring/interactively dragged keyboard phase matching is **not proven** by the
notification metadata or endpoint tests. Apple's
[keyboard transition discussion](https://developer.apple.com/videos/play/wwdc2023/10281/)
also explains timing implications of the modern out-of-process keyboard.
Floating/undocked keyboard geometry and general interactive-keyboard parity stay
outside this proposal. UIKit keyboard-layout-guide constraints must not take over
Dart structural layout. This is keyboard-following geometry, not action admission,
removal, route animation, Material motion or a new FAB animator API.

## 4. Accepted-contract and pending-15E impact

Spacing requires an explicit public-semantic revision to
[LAYOUT's optional Scaffold contract](../LAYOUT.md#optional-scaffold-composition--approved-phase-15b-first-slice),
15B's per-slot/media contract and corresponding API-fidelity deviation. Do not
silently overturn its accepted implicit bottom SafeArea. ADR-0035 ordering and
dependency isolation are still sufficient; its reference to SafeArea-wrapped bars
would need a descriptive correction after approval, not a new layout owner.

Affected deterministic expectations are in
[scaffold_test](../../packages/natively_widgets/test/scaffold_test.dart),
[floating-action tests](../../packages/natively_widgets/test/scaffold_floating_action_test.dart)
and [top-extension tests](../../packages/natively_widgets/test/scaffold_body_extension_test.dart):
bar D, bottom-child residual media, body height and action endpoints where bottom
padding was nonzero. Const-body/aspect-isolation/failure tests retain their contract;
only expectations tied to D change. Top extension, keys, State, native identity,
standalone SafeArea, scroll padding, visibility-space corrections and Navigator
ownership stay intact. Prior native evidence remains valid for its old contract;
it must not be relabelled as evidence of the proposed behaviour.

Pending 15E reserves **measured D**, not a prescribed bar safe inset. Its algorithm
can remain the proposal, but the bare-bar fixtures must change if spacing is
approved. These are independently calculated conditional revisions, not a change
to that record or approval to implement `extendBody`. Use its fixed illustrative
child height d=48, W=400/H=800/T=80, default resize, ordinary top/bottom slots:

| Ambient bottom P/V/I | C; proposed D | Bottom slot | Ordinary body | Proposed extended body / B bottom P/V/I | Extended body's default SafeArea |
|---|---|---|---|---|---|
| 20/20/0 | 800; 48 | [752,800] | [80,752] | [80,800] / 48/0/0 | [80,752] |
| 10/20/10 | 790; 48 | [742,790] | [80,742] | [80,790] / 48/0/0 | [80,742] |
| 0/20/20 | 780; 48 | [732,780] | [80,732] | [80,780] / 48/0/0 | [80,732] |
| 0/20/300 | 500; 48 | [452,500] | [80,452] | [80,500] / 48/0/0 | [80,452] |
| Independent override 70/20/10 | 790; 48 | [742,790] | [80,742] | [80,790] / 48/0/0 | [80,742] |

The separate 40-high action pocket still ends at C−D: action bottom is 736, 726,
716 and 436 respectively, with the override matching the I=10 case. An explicit
bar SafeArea restores the old D/fixtures when its inputs are the same. A present
zero-height bare bar now has D=0 even with P.bottom=20; absence still preserves
the body's residual safe padding. Ancestor-consumed safe/keyboard fields are not
recovered and cases whose effective P was already zero do not change.

For 15E's smaller route, origin (40,160), W=320/H=420/T=56 and bottom 12/12/0:
bare D=48, local bar [372,420], extended body [56,420], B.bottom=48/0/0,
safe content [56,372]. Root-space bar y=[532,580], safe content y=[216,532].
Its full-keyboard case already has zero bottom padding and retains the old
geometry. Automatic scroll padding uses the revised B.P.bottom=D; no separate
scroll algorithm changes. Body extension remains independent of keyboard motion.

Keyboard coordination would affect the accepted hide-publication/scroll lifecycle
and the native structural-animation boundary in
[ADR-0007](../adr/0007-native-animation-execution.md) / [ANIMATIONS](../ANIMATIONS.md).
It needs a narrow owner-approved ADR before changing that behaviour. ADR-0016's
environment owner and ADR-0035's canonical ordering remain; root NATE v3 192 bytes,
route NATE v2 176 bytes and mutation ABI v5 need no amendment for this candidate.
Android keyboard animation is not newly admitted by an iOS correction. Historical
API 37 ANR, native chrome and Stage 3 remain separate.

## 5. Finite verification after approval

| Check | Exact evidence layer / stopping condition |
|---|---|
| Generic bar vs explicit SafeArea; child/outer height and descendant media | Pinned `tool/flutter_scaffold_oracle` comparison, plus existing `scaffold_test.dart` deterministic table: hidden, partial/full bottom I, one consumed ancestor and one independent override. Expected rectangles derived independently. Record Text intrinsic and allocated heights separately. Stop if removal changes unrelated body/scroll contracts. |
| No bar and zero-height present bar; affected action/top-extension geometry | Affected cases in the existing floating-action/top-extension tests; one retained const consumer and existing aspect-isolation assertions. Reuse unchanged tests/evidence. Do not run an inset/configuration cross-product. |
| Same public Dart bare Text on Flutter and Natively, iOS | One pinned Flutter comparison and one Natively public-runtime flow on the existing iPhone 17 Pro/iOS 26 simulator. Log H/W, Text frame/intrinsic measurement, slot D, local P/V/I, full keyboard overlap, body/action endpoints; repeat only with explicit caller SafeArea. Compare D−child height, not assumed font pixels. Above-keyboard divergence remains expected. |
| Shared spacing change on Android | One affected public-demo geometry segment on the responsive API 36 AVD after a bounded health check: hidden/full keyboard and explicit SafeArea, retained objects. Preserve earlier full 15B–15D acceptance; no API 37 investigation or new Android motion claim. |
| Keyboard handoff ordering/failure | Existing runtime `flushPendingNow`, engine transaction and RunnerTests mounted-inspection layers: endpoint callbacks unwind before flush, one accepted target batch, old scheduled callback cannot duplicate it; zero duration immediate, interruption/removal and failed/non-idle delivery leave no stale animation context. Unit success is not proof of UIKit motion. |
| Actual docked iOS show/hide motion | Public Dart demo driven by genuine input plus concurrent RunnerTests inspector. Record notification times/end frame/duration/raw curve, environment delivery and canonical batch times, and intermediate **presentation-layer** action/viewport frames with system keyboard observations. Require motion during the keyboard's transition interval, a non-endpoint sample for nonzero duration, and the correct final rectangle without a did-hide snap. Retain editor/scroll/action/parent identities; screenshots/endpoints alone cannot pass. Test one interrupted transition within the same flow. |
| Native scroll/hide and smaller sheet | In that iOS flow, retain focused reveal, full software keyboard, one active native-scroll hide, cleanup only when actually hidden, and restored smaller-route geometry. Use measured route/root conversion. Stop at the first timing/ownership failure; no predicted sheet bounds or relaxed assertion. Resolve the sheet timing question before claiming the native-coordination design sufficient. |
| Final affected gates | Documentation/links/whitespace, analysis and architecture checks for changed files; lifecycle checks only if animation context survives callbacks/reload/restart. Keep prior passing lifecycle evidence otherwise. No Stage 1 or full completed acceptance reruns. |

Test-only presentation sampling is evidence, not a production polling mechanism.
Record pinned toolchain, actual runtime entry, device/OS and keyboard overlap.
The public demo must remain shared Dart through the real runtime; a native-only
animation fixture cannot replace that evidence. Existing mounted layers are
`RunnerTests`' Scaffold inspectors and the external genuine-input driver; Android
uses the corresponding `CounterAcceptanceTest` public-demo flow.

## 6. Owner decisions and implementation boundary

1. Approve removal of implicit bottom/side SafeArea and the Flutter-aligned
   bottom-slot residual-media correction, preserving the above-keyboard policy.
   Then revise the narrow accepted contract/tests and the conditional 15E fixtures.
2. Separately approve developing the narrow iOS keyboard-coordination ADR,
   including will-change hide endpoints without premature native range retirement,
   one canonical handoff, interruption/failure rules and measured sheet timing.
   The root reuse path is concrete; full route timing and smooth motion remain
   unverified. Do not grant general layout animation or interactive-keyboard parity
   from the existing endpoint evidence.

Minimum subsequent sequence: spacing contract/tests → existing bar composition
correction → focused Flutter/iOS/Android spacing evidence; independently, resolve
the two keyboard lifecycle questions → owner-approved narrow ADR → native timing
handoff through existing owners → focused iOS transition evidence → affected gates.
Do not couple either correction to implementing 15E.

## 7. Approved spacing correction and focused acceptance — 2026-10-10

The owner approved Part A only for production. Before editing the existing
`natively_widgets` bar composition, [LAYOUT](../LAYOUT.md#optional-scaffold-composition--approved-phase-15b-first-slice)
and [accepted ADR-0035](../adr/0035-layout-local-descendant-configuration.md)
were amended to describe the revised measured bottom child. No new owner is
required. The existing `_ScaffoldBar` now supplies the bottom child directly
inside `MediaQuery(data: Q.removePadding(removeTop: true), ...)`. It preserves
bottom/side fields and appearance provenance; an explicit caller SafeArea
consumes its own edges and contributes to D once. The appBar wrapper, body
presence-based media removal, above-keyboard policy and constructor/defaults
remain unchanged. A present zero-height bare bar has D=0 and consumes the body's
bottom media edge; an absent bar leaves residual information available.

The shared public demo has a separate **Bar safe** control. **SafeArea** still
controls the body only. Dedicated private widget classes retain compatible keys,
State and native identity. Bare Text height was measured independently using
UIKit font line height and a separate Android TextView with equivalent native
font settings, rather than the historical fixed 48-high child.

Settled rectangles below are `[x,y,width,height]` in local logical units. P/V/I
are ambient bottom fields; Natively's bottom child receives Q after the admitted
keyboard transform. See the [evidence index](phase_15_scaffold_spacing_evidence/README.md)
for raw snapshots, source adapters, full-keyboard screenshots and exact test names.

| Runtime / case | Text h / slot D | Bottom P/V/I | Body rectangle | Action rectangle |
|---|---|---|---|---|
| Natively iOS, bare hidden | 20 / 20 | 34/34/0 | [0,118,402,736] | [274,790,112,48] |
| Natively iOS, explicit SafeArea hidden | 20 / 54 | 34/34/0 | [0,118,402,702] | [274,756,112,48] |
| Natively iOS, full keyboard, either wrapper | 20 / 20 | 0/34/345 | [0,118,402,391] | [274,445,112,48] |
| Flutter iOS, bare hidden | 23 / 23 | 34/34/0 | [0,56,402,795] | [274,776,112,48] |
| Flutter iOS, explicit SafeArea hidden | 23 / 57 | 34/34/0 | [0,56,402,761] | [274,753,112,48] |
| Flutter iOS, full keyboard, either wrapper | 23 / 23 | 0/34/345 | [0,56,402,473] | [274,465,112,48] |
| Natively Android, bare hidden | 19 / 19 | 24/24/0 | [0,108,426.667,825] | [298.667,869,112,48] |
| Natively Android, explicit SafeArea hidden | 19 / 43 | 24/24/0 | [0,108,426.667,801] | [298.667,845,112,48] |
| Natively Android, full keyboard, either wrapper | 19 / 19 | 0/24/336 | [0,108,426.667,489] | [298.667,533,112,48] |

Natively iOS root is 402×874; Android is 426.667×952. The adapted Flutter
comparison uses the same public Dart subtree with framework-required control,
application and PreferredSizeWidget adapters. Its native typography and generic
appBar handling differ: compare **D−h**, not font-pixel or whole-screen equality.
Hidden extra height is 0 for bare Text and 34/24 for explicit SafeArea. Full
keyboard extra height is 0. Flutter's bottom slot remains at y=851 under the
keyboard; Natively's slot ends at its keyboard boundary. This accepted placement
deviation was not changed to obtain a matching screenshot.

| Executed check | Result |
|---|---|
| Three affected Scaffold Dart suites | **72 passed**; independent bare Text/oracle cases, partial/full insets, ancestors/overrides, null/zero slot, affected action/top-extension rectangles, existing retained State/aspect isolation and failure assertions. |
| Pinned Flutter generic-slot oracle | **Passed**, six hidden/partial/full × bare/explicit-SafeArea cases at 3.47.2 / Dart 3.13.2. Historical floating/top-extension fixtures remain intact; their explicit wrapper composition is preserved. |
| Natively iOS mounted inspector and genuine external input | **1 passed each**, iPhone 17 Pro / iOS 26.0 Simulator; measured keyboard overlap 345, four geometry checkpoints and retained editor/scroll/action objects. Genuine typing, hide and Count updates pass. |
| Pinned Flutter iOS public comparison | **1 passed**, same simulator; both wrappers, full software keyboard and restored hidden geometry. A logging-only second run captured the previously missing inherited-media keyboard checkpoint. |
| Android public-runtime flow | **1 passed**, responsive `Natively_Phase15D_Pixel9Pro_API36`, Android 16, arm64 google_play_ps16k revision 7; five geometry checkpoints, full 336-high keyboard, genuine input and retained objects. |

Earlier harness attempts are recorded in the evidence index: iOS completion
signalling raced teardown, Android first launch raced APK installation, and an
editor lookup compared CharSequence directly to String. Corrections were local
to test input/inspection. No production assertion was weakened or native host
changed. Completed 15A–15D acceptance programmes were preserved and not repeated.

Final affected analysis reports no issues; six edited Dart files are formatter
clean. Architecture validation covers 12 packages with zero violations; all six
repository hygiene suites pass. Relative-file/heading links, authored whitespace
and the evidence checksums are verified in the [final check logs](phase_15_scaffold_spacing_evidence/file_manifest.md#retained-focused-evidence).
The new oracle case also passes after its fixture parsing was made statically
typed. Native test source received whitespace-only readability cleanup after
acceptance; those completed programmes were not repeated for formatting.

Affected 15B–15D records, API fidelity and experimental supported surface link
this approved revision. Pending 15E's fixtures now use actual D for a bare child;
its proposed API/architecture and implementation remain unapproved. Root NATE
v3 **192 bytes**, route NATE v2 **176 bytes**, mutation **v5**, navigation owners,
standalone SafeArea/scroll behaviour and native measurement ownership are intact.

Part B is delivered as [proposed ADR-0036](../adr/0036-ios-keyboard-following-geometry.md).
It maps notification timing to retained frame application through existing host
and idle runtime owners, one canonical commit, and UIKit interpolation. It
requires earlier hide endpoints to remain distinct from actual-hidden native
scroll cleanup. At this completion, source and endpoint evidence did not prove
authoritative smaller-sheet bounds were available within that timing opportunity. No timing
probe or motion acceptance is claimed. Motion remains **BLOCKED** until that
bounded trace and cleanup rules resolve, followed by explicit architectural
approval; a root-only limitation would need separate owner approval.

Flutter API verified: complete existing 28-entry Scaffold constructor/member
inventory, with generic bottom-slot composition/media rechecked against pinned
source and independently generated fixtures. Flutter baseline: **3.47.2 / Dart
3.13.2**, revisions recorded in Section 1. Intentional deviations: generic
Widget appBar with top/side SafeArea, above-keyboard generic bottom slot, existing
resize-false media transforms, native typography/token defaults, stateless
Scaffold and fixed floating placement; no implicit keyboard/FAB motion admission.

Stop: approved spacing acceptance is complete. Keyboard motion and Phase 15E
await explicit approval. No staging, commits, pushes, ABI/dependency changes or
later-stage production work are authorised by this completion.

Historical investigation-only verification (before the approval recorded in
Section 7): documentation/link/whitespace checks only; the two pre-existing
working-tree files stayed unchanged and no production implementation was made.
Section 7 records the subsequently approved spacing correction separately.

## 8. Authorized checkpoint and bounded timing investigation — 2026-10-11

The owner subsequently authorized local spacing checkpoints and a disposable
root/sheet timing investigation, without keyboard-motion production work.
Reviewed spacing changes are committed locally as
`12431fa89f95b83be0a92ebc784d854a362826d0` (implementation/tests/demo) and
`4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f` (contracts/evidence, Proposed ADR).
Completed acceptance was preserved and not repeated. No push or history rewrite.

The [new investigation record](phase_15_ios_keyboard_motion_investigation.md)
and [trace index](phase_15_ios_keyboard_motion_evidence/README.md) now establish
that measured sheet-show bounds reach the existing idle handoff inside UIKit
timing, with retained-view presentation interpolation. Ordinary root/sheet hide
instead occurs inside the focus native commit; the handoff correctly refuses
recursive work. Zero reveal requests also prematurely establish native hidden
state. The [updated ADR-0036](../adr/0036-ios-keyboard-following-geometry.md)
remains **Proposed / BLOCKED** for complete show/hide. New passing probes are
characterization, not motion acceptance. Section 7's no-probe/commit boundary
describes its earlier approval state; this section records the new authorization.

The current investigation documentation/evidence remain unstaged and uncommitted.
Phase 15E remains paused, unchanged and unapproved. Production keyboard-motion
implementation still requires explicit architectural approval.

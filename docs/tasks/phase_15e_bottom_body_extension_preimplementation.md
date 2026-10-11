# Phase 15E — bounded bottom body extension preflight

- Date: 2026-10-10; revised 2026-10-11 after the accepted keyboard-policy checkpoint; branch: `phase/15-theme-adaptive-design`.
- Status: **COMPLETE for the owner-approved experimental scope**, dated
  2026-10-11, using accepted ADR-0035 unchanged. Deterministic, pinned Flutter,
  iOS and complete Android public-runtime acceptance pass. Stage 2/Phase 15
  remain open.
- Recommend one slice: `Scaffold.extendBody = false` behind the existing generic
  `bottomNavigationBar`, with independent floating-action placement.

AGENTS mandatory order and Widget-class composition reviewed: README,
NATIVELY_CONTEXT, ARCHITECTURE, QUALITY_BAR, module/node/reconciliation/layout/
ABI/native-host/testing/compatibility/supported-surface specifications, then
relevant accepted ADRs 0001, 0003, 0007, 0014–0017, 0023, 0024 and 0035.
[Roadmap](../ROADMAP.md#phase-15-theme-and-adaptive-design-systems),
[gate](../PRE_IMPLEMENTATION_GATE.md), [definition of done](../DEFINITION_OF_DONE.md),
[API fidelity](../API_FIDELITY.md), [baseline](../COMPATIBILITY_BASELINE.md),
[runtime lifecycle](../RUNTIME_LIFECYCLE.md), animation/text-input contracts and
completed [15A](phase_15a_theme_foundation_preimplementation.md),
[15B](phase_15b_scaffold_preimplementation.md),
[15C](phase_15c_floating_action_preimplementation.md) and
[15D](phase_15d_body_extension_preimplementation.md) records inform this proposal.
The Flutter Zero gate remains passed with accepted limitations.

Owner approved bounded implementation on **2026-10-11**. Implementation and
the finite acceptance below are complete. Android acceptance passed after one
clean API 36 control was independently verified; earlier environment failures
remain evidence, not passing runs.

## 1. Checkpoints and retained evidence

| Phase 15D local commit | Reviewed scope |
|---|---|
| `cb9a209c9724d493f78a17becf8c9f2353d3c81c` | Accepted measured top extension, scoped dependency delivery/root handoff, tests, shared public demo, pinned oracle and Android test-input correction; 28 files. |
| `01ca2479b3d683cdb0fb5956e6824a923abe75fb` | Accepted ADR-0035 including root handoff, specifications, task record, evidence index/manifest and retained evidence; 111 files. |

These follow `70b3ee967ba59c25fc1c251e6519349a3478a919`. All 34 authored and
104 evidence hashes in the [15D manifest](phase_15d_evidence/changed_files.json)
matched; previous-HEAD hashes and the exact changed-file set were checked.
Authored whitespace and 153 local references/18 heading links passed. Raw logs
were preserved byte-for-byte, including generated whitespace, and deliberately
included by exact manifest path. No unrelated/generated build files were included.
The working tree was clean after checkpointing. No acceptance rerun, push,
amend, history rewrite or discarded work. This new record remains uncommitted.

15D is **complete experimentally**. Retained evidence includes deterministic
architecture/public-contract checks, pinned top-extension oracle, independent
iOS public-runtime acceptance, and Android
`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo`: **OK (1 test), zero
failures, 15.38 s**, with seven root/four smaller-sheet checkpoints inside that
one test. Full software keyboard, native touch/scroll/focus, route-local geometry,
hide/restoration and editor/scroll/action/parent identity evidence is retained in
the [evidence index](phase_15d_evidence/README.md#android-input-correction-and-final-acceptance).
The measured return-to-controls touch correction and all assertions are retained.

The subsequent owner-approved bottom-spacing and bottom-navigation keyboard
corrections supersede the historical above-keyboard policy in 15B–15D. Their
current authority is [LAYOUT](../LAYOUT.md#optional-scaffold-composition--approved-phase-15b-first-slice), accepted
[ADR-0035](../adr/0035-layout-local-descendant-configuration.md) and the
[completed keyboard-policy record](phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md).

| Keyboard-policy local commit, 2026-10-11 | Reviewed scope |
|---|---|
| `294e6e99c9d37a1fda29250695e496d33dcf0862` | Two production files, four Dart tests, three native acceptance/inspection files and the pinned JSON test fixture; 10 files. |
| `6a9b95298f70eb818032736b0f9ce3a8d5d3bd96` | Accepted specifications/API classifications/task cross-references and frozen documentation/evidence; 138 files. |

Both follow entry HEAD `4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f` without amend,
reset, history rewrite or push. All 145 accepted entry hashes matched before
review. [Checkpoint review](phase_15_scaffold_keyboard_policy_evidence/checks/checkpoint-review.json)
records the sole test-literal repair (`flutter/` → existing `pinned_flutter/`
fixture folder), the obsolete task-header correction, one affected test pass,
format/analysis and documentation checks. The two indexes have checkpoint
addenda; the other 141 accepted files retain entry bytes. The current
[147-file SHA manifest](phase_15_scaffold_keyboard_policy_evidence/SHA256SUMS)
plus itself covers the exact 148 committed paths. Raw evidence is preserved;
ignored frozen logs were staged by exact reviewed path, while live logs,
checksum-verification output and generated build metadata were excluded.

Retained keyboard-policy results: 93 distinct deterministic checks; the pinned
16-case oracle; the paired iOS public-input/mounted-object flow; Android
`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo`, **OK (1 test), 24.286 s**,
with nine root/four smaller-sheet checkpoints; and the additional eight-state
Android inspection, **OK (1 test), 18.125 s**, compared with eight recorded pinned
Flutter public-runtime states. See the [final evidence index](phase_15_scaffold_keyboard_policy_evidence/README.md).
Measured local bar anchoring, body/action exclusion, explicit SafeArea,
software-keyboard/hide, touch/scroll/focus and retained native identities passed.
Text metrics/top-slot/FAB placement differences remain documented deviations.
None of these completed programmes was rerun for this checkpoint or preflight.

The last accepted Android target was
`Natively_KeyboardPolicy_Pixel9Pro_API36_Control` / `emulator-5560`, API 36,
`system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`, revision 7,
fingerprint `google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
Its recorded emulator 37.2.12/build 16428233 used arm64/HVF, four cores/4096 MiB
and `-gpu auto` (actual ANGLE/Vulkan SwiftShader); the recorded iOS target was
iPhone 17 Pro/iOS 26.0. These are retained identities, not fresh availability
claims. A bounded boot/control check belongs immediately before future native
acceptance. Preserve all existing AVDs/data. Historical API 37 ANR, physical-device
and all-version coverage remain separate/unclaimed.

The pending [ADR-0036](../adr/0036-ios-keyboard-following-geometry.md),
[motion investigation](phase_15_ios_keyboard_motion_investigation.md), its evidence
and [spacing/motion review](phase_15_scaffold_bottom_spacing_keyboard_motion_review.md)
were excluded and retain their entry bytes. ADR-0036 remains **Proposed/BLOCKED**.
This revised 15E proposal is separate and uncommitted.

## 2. Existing owners and smallest missing capability

| Existing abstraction inspected | Reuse / precise extension |
|---|---|
| [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart): `_ScaffoldSlotsElement`, `_ScaffoldBodyBoundaryElement`, `_ScaffoldBody`, `_ScaffoldBar` | Already measures both bars and configures retained body media before body layout. Add the proposed bottom flag to this path; separate action media/placement from the body's new synthetic bottom padding. |
| [MultiChildLayoutElement](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart) / [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart) | Existing `configureChild` reconciles the retained slot and attaches current layout nodes. No new adapter or ownership system. |
| [Measured slot node](../../packages/natively_layout/lib/src/multi_child_layout_node.dart): `MultiChildLayoutNode.measuredSlots`, private `_MeasuredSlotLayoutNode` | Already measures T/D and samples effective K. Compute existing E before the callback; pass measured local H/K/E with T/D, and return plain top/bottom overlap decisions. Configure descendants once before body layout; no second primitive/pass. |
| [LayoutOwner](../../packages/natively_layout/lib/src/layout_owner.dart) / [bootstrap](../../packages/natively/lib/src/bootstrap.dart) | Existing staged finite root constraints and coalesced canonical flush; unchanged. Actual incoming/local constraints size Scaffold, never `MediaQuery.size`. |
| [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart) / [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart) | Existing transforms, appearance provenance and aspect dependencies deliver current padding to unchanged/const consumers. No environment extension. |
| [ProductionDirtyQueue](../../packages/natively_engine/lib/src/dirty_queue.dart) / [NativelyEngine](../../packages/natively_engine/lib/src/engine.dart) | Existing `runLayoutConfiguration` scope, shared allowance, failure/retry and pre-materialisation pending-work checks; unchanged. |
| [Stack](../../packages/natively_widgets/lib/src/stack.dart), [parent data](../../packages/natively_layout/lib/src/parent_data.dart), SafeArea/Padding/Align | Stable body/action branches and finite positioned action pocket. Keep action placement independent of new body padding; reuse normal native projection. |
| [Scroll padding](../../packages/natively_widgets/lib/src/scroll_view_internal.dart) / [scroll visibility](../../packages/natively_widgets/lib/src/scroll_visibility.dart) | Existing ListView/GridView main-axis automatic padding; measured viewport/root-space focused reveal, coalescing and native gesture rejection. No general interior-bar occlusion registry exists. |
| [Presentation root](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart), accepted [ADR-0023](../adr/0023-native-navigation-and-routing.md) | Native measured route-local content bounds/environment remain paired and authoritative; no Navigator/Router change. |
| [iOS host](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [Android host](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt), [Android scroll](../../native/android/src/main/kotlin/com/natively/android/NativelyScrollView.kt) | Existing ordered insertion, retained property/frame updates, real native scrolling/IME callbacks, deferred reveal and keyboard-only range cleanup; unchanged. |

Reason a new abstraction is necessary: **none at framework/lifecycle/native level**.
Any directly extracted composition must be a private widget class with constructor
dependencies, const construction where possible, stable keys/slots and compatible
State. Do not introduce widget-returning helpers. A private action subtree may be
extracted to express its independent media and positioning responsibility.

Ownership analysis: Dart owns configuration, inherited dependencies and structural
rectangles; Natively owns canonical reconciliation/layout/materialisation and
transport; UIKit/Android own native views, focus, gestures, scrolling, presentation
and animations. The requirement is measured bottom-slot geometry reaching body
consumers before materialisation. ADR-0035 already supplies that ordering. Missing
capabilities are only bottom overlap selection and independent action inputs.

## 3. Pinned Flutter API audit and semantic precedent

Flutter API verified against **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`, local tag source (Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`). Authorities:
[pinned Scaffold](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart),
[pinned FAB locations](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/floating_action_button_location.dart),
[pinned BoxScrollView](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/scroll_view.dart).
Public [extendBody](https://api.flutter.dev/flutter/material/Scaffold/extendBody.html)
and [resize](https://api.flutter.dev/flutter/material/Scaffold/resizeToAvoidBottomInset.html)
documentation were checked; the pinned implementation governs version details.

All **28 constructor entries and their corresponding properties** are accounted
for below. Nullable entries default to null unless another default is stated.
Existing admission remains experimental; the ninth entry is owner-approved and
has completed its bounded experimental acceptance. No other admission changes.

| Complete constructor/property inventory | Admission decision / mapping |
|---|---|
| `key`, `body`, `appBar`, `bottomNavigationBar`, `floatingActionButton`, `backgroundColor`, `resizeToAvoidBottomInset` | Existing admission retained. Natively's appBar is `Widget?`, upstream `PreferredSizeWidget?`; effective nullable resize default is true in both. |
| `extendBodyBehindAppBar = false` | Existing experimental top extension retained. |
| `extendBody = false` | Owner approved one `bool` parameter/final property through measured slots, with the shared K<=D guard and Section 5 padding contract. |
| `floatingActionButtonLocation`, `persistentFooterButtons`, `persistentFooterAlignment = AlignmentDirectional.centerEnd`, `persistentFooterDecoration` | Deferred to separately approved Stage 2 placement/footer slices. Persistent footer APIs are excluded here. |
| `floatingActionButtonAnimator` | Not admitted: no approved mapping for Flutter's Dart-driven motion animator. |
| `drawer`, `onDrawerChanged`, `endDrawer`, `onEndDrawerChanged`, `drawerDragStartBehavior = DragStartBehavior.start`, `drawerBarrierDismissible = true`, `drawerScrimColor`, `drawerEdgeDragWidth`, `drawerEnableOpenDragGesture = true`, `endDrawerEnableOpenDragGesture = true` | Not admitted: no approved native drawer interaction/back/animation mapping. |
| `bottomSheet`, `bottomSheetScrimBuilder = _defaultBottomSheetScrimBuilder` | Not admitted: persistent Material sheet/scrim lifecycle has no admitted mapping to native sheet routes. |
| `primary = true` | Not admitted: no PreferredSizeWidget/Material status-bar policy. |
| `restorationId` | Not admitted until an approved restoration subsystem. |

Relevant public members retain the [15B audit](phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit):
static `of`, `maybeOf`, `hasDrawer` (including `registerForUpdates = true`) and
`createState` are not admitted; `geometryOf`/ScaffoldGeometry are deferred.
ScaffoldState getters `hasAppBar`, `hasDrawer`, `hasEndDrawer`,
`hasFloatingActionButton`, `appBarMaxHeight`, `isDrawerOpen`,
`isDrawerBarrierDismissible`, `isEndDrawerOpen`, `restorationId` and methods
`openDrawer`, `closeDrawer`, `openEndDrawer`, `closeEndDrawer`, `showBottomSheet`,
`showBodyScrim`, `handleStatusBarTap` remain not admitted. Framework lifecycle/debug
members retain Natively's own Widget/State contracts, not Flutter rendering State.
No new controller, geometry notifier, callback, height or safe-policy parameter.

Exact upstream findings (`_BodyBoxConstraints`, `_BodyBuilder`, `_ScaffoldLayout`):

- Measured D combines bottom navigation/footer occupied heights. Without keyboard,
  extension adds that height back to body constraints. Body media uses the maximum
  of residual bottom padding and the bottom height passed in those constraints.
  Top and bottom synthetic padding are independent when both flags are true.
- With effective resize, Flutter sets K to bottom viewInset and content bottom
  to `max(0, H - max(K, D))`. It extends only when **K <= D**. When K > D it passes
  zero bottom-widgets height to `_BodyBuilder`, suppressing bottom extension and
  synthetic D. For K <= D, the added D is capped at H minus body top, so a fitting
  extended body reaches H even with a small positive K. Its bottom navigation
  remains at the local Scaffold bottom. The corrected Natively baseline now
  shares E=max(0,H-max(K,D)); the proposed extension uses the same guard and
  fitting endpoint H. The former above-keyboard-slot deviation is superseded.
- SafeArea consumes padding explicitly; null ListView/GridView padding consumes
  the main-axis padding as scroll content space. Explicit padding bypasses it.
  Extension itself does not reserve interior content space or move the keyboard.
- Flutter computes FAB placement from separate `ScaffoldPrelayoutGeometry`:
  content bottom is unaffected by body extension. Default endFloat uses the
  content bottom, a 16-pixel margin and minViewPadding; its animator/overlays can
  further affect placement. Body synthetic padding is not its placement input.
- Absent/zero bottom widgets contribute no measured height. Extended constraints
  carry T/D in equality checks so height changes reach the layout-time builder.
  Natively uses its existing measured callback instead of copying that renderer.

## 4. Proposed public contract and intentional deviations

Add **only** `bool extendBody = false` and its final property to the existing
experimental Scaffold. The eight existing entries/defaults remain unchanged:
nullable body/appBar/bottomNavigationBar/floatingActionButton/backgroundColor/
resize and key; `extendBodyBehindAppBar = false`; effective nullable resize is true.

False preserves the accepted body and floating-action geometry. True extends
behind a **present generic bottomNavigationBar only while K <= D**. A fitting
extended body ends at local H; if K > D, extension and synthetic D are suppressed,
and the body retains its keyboard-limited endpoint E. Equality permits extension.
An absent bar has no effect. A present zero-height bar retains the current
presence-based media transform, adds no synthetic height, and cannot extend past
a positive effective keyboard obstruction. Resize false sets K=0, so extension
remains active even when a real keyboard covers the content/bar.

The bottom bar remains anchored at local `[H-D,H]` for fitting slots. It receives
its own media transform and **no implicit bottom/side SafeArea**. Actual D is the
supplied child's measured height, including an explicit caller SafeArea once.
AppBar's accepted top/side SafeArea and measured top extension remain unchanged.
Bar leaves retain their existing native projection order above body/action leaves.
No bar placement, constructor alias, preferred-size chrome or new safe-policy API.

The action uses the **unextended content bottom E**, its existing residual safe
padding, trailing alignment and 16-logical-pixel margin under either body flag.
Supply independent pre-bottom-synthesis media and a finite measured action pocket;
body padding must never move the action. Top extension's action/media semantics
remain unchanged. No body-content avoidance of the action, docking, location,
animator, Hero, entrance/exit or keyboard-motion animation is admitted here.
Present actions continue to require Directionality.

SafeArea/ListView/GridView retain their standalone contracts. Default SafeArea
can consume synthetic bar padding; vertical null scroll padding uses it as end
content space without shrinking the viewport. Explicit zero permits underlap.
`maintainBottomViewPadding` uses residual viewPadding, not synthetic padding, and
therefore does not promise bar avoidance. Appearance provenance and unrelated
media survive. Optional MediaQuery remains optional: no snapshot is invented.

Interior occlusion remains bounded: existing focus reveal intersects measured
scroll/root/keyboard geometry and has no generic bar/action occlusion registry.
Use explicit SafeArea for native editor-reveal acceptance so the actual scroll
viewport excludes bars. Automatic padding makes final content scrollable clear of
the bar but alone does not guarantee automatic focus reveal clears an interior
bar. Transparent slots intercept only actual native leaf bounds. General interior
obstruction tracking remains outside this slice.

Flutter API verified: complete pinned Scaffold constructor/property and relevant
static/State inventory in Section 3. Flutter baseline: **3.47.2 / Dart 3.13.2**.
Intentional deviations retained: stateless Scaffold, tight finite body allocation,
generic `Widget?` appBar with top/side SafeArea, optional media, native leaf metrics
and fixed residual-safe action placement rather than Material endFloat's complete
minViewPadding/short-action/location/animator semantics. The K>D guard, local-bottom
bar anchoring and lack of implicit bottom SafeArea are shared contracts, no longer
intentional keyboard deviations. Persistent footers, native chrome, overlays,
drawers, notches, scrims and Stage 3 retain their Section 3 classifications.

Illustrative **owner-approved API**, implemented with acceptance in progress:

```dart
class _ExtendedScreen extends StatelessWidget {
  const _ExtendedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: const SizedBox(height: 56, child: Text('Screen')),
      bottomNavigationBar: const SizedBox(height: 48, child: Text('Actions')),
      body: ListView(
        children: const [Text('Automatic content padding avoids the slots')],
      ),
    );
  }
}
```

## 5. Rectangles, descendant media and independent fixtures

All rectangles use **current incoming Scaffold coordinates**, after ancestor
constraint/inset consumption. H/W come from finite local constraints, never
`MediaQuery.size`. M is the effective ambient snapshot and may contain explicit
P/V/I overrides. It is not reconstructed from root/native media.

Measure the existing slots first:

- AppBar receives full M and its existing explicit top/side SafeArea; T includes
  those actually consumed edges. It does not receive body keyboard removal.
- Bottom child receives G=`M.removePadding(removeTop: true)`, retaining its
  bottom/side fields. If resize is false and G.I.bottom>0, the accepted slot policy
  restores G.P.bottom to G.V.bottom. No implicit SafeArea; D includes only supplied
  child/wrapper height. Neither slot receives synthetic body padding.
- K=`resize ? M.I.bottom : 0`, or zero without media. Existing unextended content
  bottom E=`max(0,H-max(K,D))`. Persistent safe padding is never added to keyboard
  height. A fitting bottom bar remains `[H-D,H]`, even when IME covers it.

Let A=`extendBodyBehindAppBar && appBar present` and
J=`extendBody && bottomNavigationBar present && K<=D`. Body top Y=`A ? 0 : T`.
Body height=`max(0,(J ? H : E)-Y)`, positioned at Y. The independent action pocket
starts at Y and has height `max(0,E-Y)`. Its bottom offset inside the body branch is
`bodyHeight-actionPocketHeight`; it is D for ordinary fitting extension, zero
when suppressed, and can differ from D under finite shortage. No duplicate D
reservation. Existing overflow positioning remains `max(Y,H-D)` for a bottom slot
that cannot fit; the fitting `[H-D,H]` guarantee excludes that diagnosed case.

Derive **residual body/action media in the accepted order**:

1. R=`M.removePadding(top: appBar present, bottom: bottom slot present)`. Consumed
   P edges become zero, V becomes `max(old V-old P,0)`, and I is retained. Other
   edges remain intact; side-edge avoidance is still the explicit consumer's
   responsibility inside body/action content.
2. If resize, R=`R.removeViewInsets(bottom: true)`: bottom I becomes zero and
   bottom V becomes `max(old V-old I,0)`; P is retained. Do this after step 1.
3. F is R with top P=`max(R.P.top,T)` only when A. **Action receives F**.
4. B is F with bottom P=`max(F.P.bottom,J ? D : 0)` only when extendBody is true.
   **Body receives B**. With a present bar and K>D, its synthetic contribution is
   zero. With no bar, original residual padding survives. With both flags, top
   and bottom synthesis are independent. Synthetic P never changes V/I.

Preserve appearance provenance in existing transforms/copyWith; preserve size,
scale and all unrelated fields. Removing safe padding and removing obstruction
are distinct local operations. No-media geometry remains valid, with no B/F
fabrication. Explicit consumers keep their ordinary missing-media errors.

For a present bottom bar and resize, independently:
`B.V.bottom=max(0,max(0,M.V.bottom-M.P.bottom)-M.I.bottom)`,
`B.I.bottom=0`, and admitted extension gives `B.P.bottom=D`.
For resize false, V after padding removal is `max(0,M.V.bottom-M.P.bottom)` and
I is retained; G's restored padding does not rewrite M or body/action fields.
Never assume `P=max(V-I,0)` survives an override/transform. Even raw V=20/I=10/P=10
shows `max(P,I)=10`, unlike `max(V,I)=20`.

Independent fixtures: W=400/H=800, top child 56 and raw top P/V=24/I=0, so T=80;
bottom child D=48 without implicit SafeArea. Bottom extension true and top false
unless stated. `[a,b]` denotes a full-width local rectangle. Bottom P/V/I shown;
ordinary body/action top P/V=0. Values are manually derived, not layout output.

| Case / ambient bottom (P,V,I) | K; E; T/D | Bottom slot | Body | B bottom (P,V,I) | Default SafeArea content |
|---|---|---|---|---|---|
| Default extendBody=false; (20,20,0) | 0; 752; 80/48 | [752,800] | [80,752] | (0,0,0) | [80,752] |
| Extend, hidden; (20,20,0) | 0; 752; 80/48 | [752,800] | [80,800] | (48,0,0) | [80,752] |
| Both flags, hidden; (20,20,0) | 0; 752; 80/48 | [752,800] | [0,800] | (48,0,0), top P=80 | [80,752] |
| 0<I<V and K<D; (10,20,10) | 10; 752; 80/48 | [752,800] | [80,800] | (48,0,0) | [80,752] |
| I=V and K<D; (0,20,20) | 20; 752; 80/48 | [752,800] | [80,800] | (48,0,0) | [80,752] |
| K=D; (0,20,48) | 48; 752; 80/48 | [752,800] | [80,800] | (48,0,0) | [80,752] |
| K>D; (0,20,300) | 300; 500; 80/48 | [752,800] | [80,500] | (0,0,0) | [80,500] |
| Both flags, K>D; (0,20,300) | 300; 500; 80/48 | [752,800] | [0,500] | (0,0,0), top P=80 | [80,500] |
| Same I=300, resize=false | 0; 752; 80/48 | [752,800] | [80,800] | (48,20,300) | [80,752]; real IME covers below 500 |
| Ancestor SafeArea consumed edges; H=756, top/bottom P/V=0, I=0 | 0; 708; 56/48 | [708,756] | [56,756] | (48,0,0) | [56,708] |
| Ancestor consumed keyboard; H=500, bottom (0,0,0) | 0; 452; 80/48 | [452,500] | [80,500] | (48,0,0) | [80,452] |
| Explicit override (70,20,10) | 10; 752; 80/48 | [752,800] | [80,800] | (48,0,0) | [80,752] |
| Independent residual V; override (7,40,10) | 10; 752; 80/48 | [752,800] | [80,800] | (48,23,0) | [80,752] |
| No bottom slot; (20,20,0) | 0; 800; 80/0 | none | [80,800] | (20,20,0) | [80,780] |
| Present zero-height slot; (20,20,0) | 0; 800; 80/0 | [800,800] | [80,800] | (0,0,0) | [80,800] |
| Present zero-height slot; (0,20,0) | 0; 800; 80/0 | [800,800] | [80,800] | (0,20,0) | [80,800] |
| Explicit bottom SafeArea around 48; (20,20,0) | 0; 732; 80/68 | [732,800] | [80,800] | (68,0,0) | [80,732] |
| Same explicit bar SafeArea, resize=false; (0,20,300) | 0; 732; 80/68 | [732,800] | [80,800] | (68,20,300) | [80,732]; real IME covers below 500 |
| No MediaQuery | 0; 752; 56/48 | [752,800] | [56,800] | none | No implicit avoidance; explicit media consumer retains missing-context error |

The override (70,20,10) gives D=48, not max(70,48): bottom-slot presence first
removes the ambient body P=70, then synthesis uses **residual** P. The independent
(7,40,10) override retains V=40-7-10=23, proving synthetic P does not invent V.
The ancestor-keyboard case uses H=500/I=0 once, without subtracting 300 again.
A hidden keyboard with explicit bar SafeArea yields D=48+20=68 exactly once;
resize=false restores G.P=20 for that wrapper even though ambient P=0.

Action fixtures use a fitting 40-high action and no unrelated obstruction. For
hidden/K<D/K=D, F.bottom=(0,0,0), pocket [80,752], bottom=736/top=696. Both flags
move pocket top to 0 without changing the bottom. For K=300>D, pocket [80,500],
bottom=484/top=444; resize=false keeps bottom=736 beneath the real IME. Explicit
bar SafeArea D=68 gives pocket end=732, bottom=716/top=676. No bottom slot retains
F.P.bottom=20, so pocket end=800 and action bottom=764/top=724. No-media action
bottom=736/top=696. **All are invariant under the bottom flag**; body synthetic
P must not become action input. Fixed action placement retains documented Flutter
endFloat differences for short actions/minViewPadding and absent bars.

Hidden extended vertical null-padding ListView/GridView: viewport [80,800],
content-end padding 48, descendant main-axis P=0. SafeArea then scroll: viewport
[80,752], end padding 0. Explicit zero scroll padding keeps [80,800] and B available
to descendants. `maintainBottomViewPadding:true` uses B.V=0 in the ordinary case,
so does not avoid D; in the independent override it uses 23. Horizontal automatic
padding consumes left/right and retains top/bottom B. For K>D, viewport ends at
500 and synthetic bottom/end padding is zero; both flags independently preserve
synthetic top 80. No standalone SafeArea/scroll algorithm changes.

Smaller presentation: measured root-space origin (40,160), local W=320/H=420,
T=56/D=48, top P/V=0, bottom P/V=12/I=0, ambient M.size may remain 400x800.
K=0/E=372: bar [372,420], body [56,420], B.bottom=(48,0,0), safe [56,372].
Root body x=[40,360], y=[216,580]; safe y=[216,532]; bar y=[532,580]. Both flags
move raw body top to root y=160 with B.P.top=56; safe content remains unchanged.
With **local** I=180/P=0/V=12, K>D/E=240: bar still [372,420], body [56,240],
B.bottom=(0,0,0), safe [56,240]; root body/safe y=[216,400], bar y=[532,580].
The real keyboard covers below local 240/root 400; it does not relocate the bar.
Both flags give body [0,240], B.top=56/bottom=0, safe [56,240]. Action bottom=224,
top=184 (root bottom=384/top=344) under either flag. Resize=false with that I uses
K=0/E=372, body [56,420], B=(48,12,180), safe [56,372] with actual keyboard cover.
No root-size/inset substitution; dismissal restores compatible parent identities.

Directionality: W=320, F.P.left=4/right=8 and 40-wide action gives LTR
right=296/left=256; RTL left=20/right=60. Bottom extension cannot affect these.
Height/media changes recompute T/D/B/F in the same transaction; retained const
padding consumers see current values, brightness-only dependencies do not rebuild
for padding alone, and equal values avoid unnecessary dependency work.

Finite shortage: H=100/T=80/D=48, A=false/J=true/E=52 gives body [80,100],
bar [80,128] and zero-height action pocket. Offset inside the body is 20, **not
48**. Existing bar-overflow diagnostic remains 28; no fabricated fitting bar or
promise of a tappable oversized action. Unbounded constraints still fail. This
retains Natively's diagnosed shortage semantics, not a Flutter overflow claim.

## 6. Owner-approved concrete implementation mapping

1. In widgets `scaffold.dart`, add only the approved flag, thread it through
   `_ScaffoldSlots`, mark layout when it changes and retain all three slots.
2. In layout `multi_child_layout_node.dart`, retain bar-first measurement and
   finite checks. Move the **existing** E calculation before `configureBody` and
   supply T/D/H/K/E as plain measured numeric inputs. Extend its top-only result
   to a top/bottom overlap record; choose the tight body rectangle from Y and J.
   The callback does not read a stale prior layout-node size. Fetch the body node
   after configuration. Bar position/order and overflow reporting stay unchanged.
   No new public layout class or second measurement pass. Update existing callback
   fixtures in `packages/natively/test/bootstrap_test.dart` and
   `measured_configuration_test.dart`, preserving their old assertions.
3. `_configureBody` uses these current inputs plus existing flags/media to derive
   A/J, B/F, body/action pocket heights and their nonnegative difference. Enter
   `scheduler.runLayoutConfiguration(boundary, ...)` once to configure retained
   descendants. Extend boundary cache inputs with B/F and action offset; record
   them only after successful `configureChild`. Enter even for equal values so
   pending scoped work drains. This is ADR-0035's existing extension point.
4. Keep `_ScaffoldBody`'s stable body/action Stack branches. Position the action
   pocket with top/left/right=0 and bottom=the measured height difference, rather
   than synthetic padding or unconditional D. Give the action F through a stable
   private widget/media scope; give the body B through its retained scope. Keep
   scopes present across flag transitions. Extracted responsibilities use private
   widget classes, constructor dependencies and const where possible. Preserve
   keys, compatible State and native IDs; null action remains virtual.
5. One canonical transaction remains initial dirty rebuild → LayoutOwner layout
   (measure bars → compute E → configure retained scoped dependencies → complete
   their pending work → lay out current body/action) → materialise → one commit.
   Root staging, engine and dirty queue need no changes. Existing shared allowance,
   FIFO/dedup ordering, scope-escape/reentrancy checks and pending-work guard remain.
   Failure rethrows before publication; retry uses current inputs. No State rollback
   promise, recursive flush, extra rebuild phase or post-frame geometry update.

Compatible body/editor/scroll/bar/action Elements, State, keys and native objects
persist across both flags, height, theme/media and direction changes. Actual
slot insertion/removal retains existing reconciliation semantics. Dart remains
structural-layout owner. No native wrapper, scheduler, environment channel,
animation path or navigation change. Root NATE v3 **192 bytes**, route NATE v2
**176 bytes** and mutation ABI v5 remain unchanged.

Native mapping reuses ordered UIKit
[insertSubview(_:at:)](https://developer.apple.com/documentation/uikit/uiview/insertsubview(_:at:))
(official DocC declaration/parameters checked) and Android
[ViewGroup.addView(child,index)](https://developer.android.com/reference/android/view/ViewGroup#addView(android.view.View,%20int))
(API 1), as already implemented by both hosts. Frames/properties update retained
objects. Native scroll batching/reveal and keyboard-hide cleanup remain unchanged:
iOS keyboard notifications/updateEnvironment/page refresh, Android current inset
sampling and clearKeyboardRangeWhenHidden even when residual insets are equal.
[Android IME insets](https://developer.android.com/reference/android/view/WindowInsets.Type#ime())
represent edge obstruction; floating/undocked IMEs can return no inset despite
covering content. No new arbitrary keyboard-occlusion promise or SDK/dependency
change. Native platform owns presentation/keyboard/scroll animations; the flag
adds no animation. Proposed/BLOCKED ADR-0036 keyboard-motion coordination, focus-
commit ordering and native scroll actual-hidden lifecycle are not changed. This
slice needs no new native component or host modification.

## 7. Risks, known issue and stop conditions

The [15D system log](phase_15d_evidence/android-input-correction-system.log)
records five shrinking-viewport overflow messages at 20:23:49.091–49.272:
available/required heights 90.7/128, 36/128, 11.7/115.7, 4.3/108.3 and 0.7/104.7.
The passing flow restores the retained parent and reports no ANR. Existing
measured-slot and Flex implementations diagnose non-flex content exceeding finite
height; the log lacks a node-specific stack identifying the exact emitting node.
The evidence is consistent with transient dismissal constraints smaller than the
fixed content, rather than a missing bottom-measurement dependency. Classify as a
**separate known nonfatal constraint diagnostic**, not a proven resolved defect
or a reason to expand 15E. Preserve the log and existing diagnostic behaviour;
do not suppress or silently fix it. Settled fitting bottom-extension geometry
must have no new overflow; unexpected persistence/identity failure is a stop,
not permission to broaden this slice into presentation repair.

Other stops: bottom height cannot arrive through the existing scope; scheduling
escapes/reenters or exceeds bounds; pending work/stale frames reach commit;
compatible identities are lost; action must rely on synthetic padding alone;
new bar-aware focus guarantees require occlusion architecture; platform input
conflicts with ownership; ABI/host/navigation changes become necessary. Stop for
owner review rather than weaken assertions or invent another mechanism. No new
ADR is required by the proposed bounded mapping; an architectural expansion
would require explicit approval before implementation.

## 8. Finite acceptance and ordered implementation

The approved checks below define completion; current results are recorded in the
[15E evidence index](phase_15e_evidence/README.md).
Reuse 15A–15D and accepted keyboard-policy evidence for unchanged theme, keyboard
sources/hide, local presentation mapping, root handoff, queue/lifecycle, input and
navigation. No emulator/version/configuration cross-product or completed-programme
rerun. Synthetic small/equal insets belong in deterministic fixtures.

| Additional requirement | Exact evidence layer / stopping expectation |
|---|---|
| Default false; hidden, K<D, K=D, K>D; resize=false; both flags; ancestor consumption, overrides, absent/zero bars, no media, shortage and smaller local constraints | Independent Section 5 fixtures in `packages/natively_widgets/test/scaffold_bottom_body_extension_test.dart`; affected measured-slot tests for callback inputs/decisions only. Assert bar [H-D,H], correct extended/suppressed endpoint and residual fields. Unbounded fails; no synthetic-inset device programme. |
| Retained const body sees current measured D; both-edge dependencies complete before body layout; unrelated brightness aspect untouched; equal/pending configurations and one current batch | Bottom-height/both-flag cases in `packages/natively_widgets/test/scaffold_bottom_body_extension_test.dart`, with native projection snapshots and stable State/key IDs; existing measured-configuration assertions retained. Adjust the existing bootstrap callback fixture. Reuse ADR-0035's eight accepted lifecycle families; queue/engine owners must remain unchanged. Failure must not publish stale geometry. |
| Explicit SafeArea; null vertical/horizontal ListView/GridView padding; explicit zero; maintainBottomViewPadding; suppression while K>D | Mounted cases in `scaffold_bottom_body_extension_test.dart`; retained `box_scroll_view_media_query_padding_test.dart` evidence for unchanged standalone algorithms. Independently verify viewport, content-end padding and descendant P/V/I. Do not change standalone algorithms. |
| Action placement independent of new bottom padding under both flags, optional media, residual overrides and finite shortage; nullable action, LTR/RTL and identity | New focused cases in `packages/natively_widgets/test/scaffold_bottom_body_extension_test.dart`, plus affected existing `scaffold_floating_action_test.dart` checks. Compare unextended E, action pocket/offset and independently reasoned bounds, including offset 20 rather than D=48 in shortage. No new location/style/animation API. |
| Shared pinned Flutter extension guard/media/rectangles, including K<D, equality, suppression and both flags | Reuse existing 16-case keyboard-policy oracle, which already includes short/equal/tall IME and resize=false bottom extension. Add only missing hidden/both-flag/common fitting captures to `tool/flutter_scaffold_oracle/bottom_body_extension_test.dart.template` and its fixture. Match admitted common geometry/media; record tight-layout/generic-bar/action deviations explicitly. Never regenerate unchanged accepted evidence merely to create new counts. |
| Genuine iOS and Android underlap, slot/action touch, full software keyboard and hide, final editor scroll, smaller sheet and retained identities | One shared public Dart path in `example/counter/lib/scaffold_demo.dart`, through actual Natively runtime. One bounded external-input/mounted-object paired flow on iOS using `RunnerTests.swift` and `tool/ios_navigation_control/ControlTests.swift`; one overall method in Android `CounterAcceptanceTest.kt`. Independently measure raw/SafeArea viewports, local bar/body/action rectangles, editor/scroll/action/bar/parent native IDs and genuine inputs. |
| Final admission and hygiene | Affected deterministic tests, formatter plus human scanning, analysis, architecture/hygiene, documentation/links/whitespace and changed-file hashes. Reaudit all 28 constructor/property entries and relevant public members before experimental surface completion. No ABI/native-host change is expected. |

Bound the public native path to a fitting root with bar/action: hidden-keyboard
bottom-extension toggle and measured bar-height change; both flags; raw underlap
and real bar/action taps without body leakage; explicit SafeArea with genuine
scroll to the final editor; **full docked software keyboard** (normally K>D)
with suppressed extension/bar still at H/action using E; keyboard hide restoring
extension; one resize=false checkpoint recording actual cover. Repeat the new
extension/suppression and hide geometry in one smaller native sheet, dismiss,
and compare retained parent objects/text/selection. Automatic scroll-padding and
small/equal-inset permutations are deterministic, not extra native combinations.

Tap controls only at measured uncovered points; use real native drags based on
current viewport/target bounds. No direct callbacks, native-only fixture, fixed
screen coordinates or `isVisibleToUser` substitute for overlap checks. Preserve
accepted measured-touch reachability assertions and appBar tap-count protection.
Native evidence must measure each platform independently, include full keyboard
screenshots/route-local bounds and exact runtime/device/image/test identities.
Successful builds alone are insufficient. Physical/all-version coverage is not
claimed. Before each new run, make one bounded boot/unrelated-control check on
the recorded API 36/iOS targets; stop for an unhealthy environment or the first
genuine requirement failure without weakening assertions.

Ordered implementation: (1) approve the single public contract and fixtures;
(2) add the focused independent Dart/oracle cases; (3) extend only the existing
measured-slot callback and private widget configuration; (4) run affected
checks; (5) add the shared demo toggle using dedicated widget classes and run
one independent flow per platform; (6) after both pass, complete experimental
API fidelity/supported surface, task/evidence/manifest and final hygiene. Stop
on any failing requirement or unapproved ownership expansion.

## 9. Owner approval, implementation and acceptance status

Owner explicitly approved the single `bool extendBody = false` contract and
bounded implementation on **2026-10-11**. The existing measured slots, widget
adapter, MediaQuery dependencies and ADR-0035 scoped completion are sufficient.
Implementation is written in the two existing production owners, with callback
fixture updates, focused tests, pinned fixtures and the shared demo toggle.
No architectural expansion, new ADR/ABI amendment, engine/queue/native-host or
navigation modification was needed. The extracted action subtree uses a private
StatelessWidget with constructor dependencies; body/action branches stay stable.

**COMPLETE for the approved experimental bottom-extension slice.** The
[15E evidence index](phase_15e_evidence/README.md) records current results and
preserved limitations. Deterministic checks pass: 211 distinct affected Dart
cases, including 39 new bottom-extension cases. This count excludes overlapping
intermediate and targeted reruns. Six missing pinned Flutter captures were added;
unchanged keyboard cases reuse the accepted 16-case oracle. Analysis, formatting,
architecture and hygiene pass. All 28 pinned Scaffold constructor/property
entries remain classified; only this ninth entry received new public approval.

The earlier Android API 36 control health failed before Counter instrumentation:
Settings reported an input-dispatch ANR, system UI inspection/screenshots timed out, and
one non-destructive reboot attempt was followed by a bounded wait with the device
offline. Those APK/test builds prove compilation only. Its AVD/data and failure
logs remain preserved; no API 37 performance investigation was undertaken.
The complete iOS public flow passes: one mounted inspection (117.413 seconds)
and one external-input test (115.398 seconds), each with zero failures. All 17
geometry checkpoints, full keyboard, real touch/scroll/editing, smaller native
sheet and restoration pass; 42 independent observations retain compatible
native identities. The test-runner array-index crash was corrected with a fresh
root precondition and checked rectangles, preserving every assertion. Exact
geometry, screenshots, commands and interrupted/final outcomes are recorded in
the evidence index.
No completed Phase 15A–15D programme was rerun; only the approved extended public
path and checks affected by these edits were exercised.

The approved Android-only completion attempt first inspected host resources,
HVF, image/renderer, boot, ADB and unrelated controls. One existing AVD then
reported a System UI startup ANR before Counter. One fresh compatible Pixel 9 Pro
control, `Natively_Phase15E_Pixel9Pro_API36_Control_20261011` / `emulator-5562`,
passed boot, real Settings navigation, launcher touch, installation and
instrumentation-service checks before the unchanged public acceptance ran.
Image: API 36, `google_apis_playstore_ps16k/arm64-v8a`, revision 7, 16 KiB pages;
Emulator 37.2.12/build 16428233, HVF, four cores/4096 MiB, `-gpu auto`
(ANGLE/Vulkan SwiftShader). No renderer change, wipe or original-data deletion.

`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo`, through
`androidx.test.runner.AndroidJUnitRunner`, **passes one test, zero failures,
28.289 seconds**. TestRunner confirms actual method entry and completion.
All 17 geometry checkpoints and remaining genuine touch, final-editor focus/edit,
native scroll, full keyboard/hide, smaller clipped sheet, dismissal and retained
parent/native-identity assertions pass. Root viewport is 1280×2856 physical
pixels; sheet raw [0,720][1280,3576] clips to [0,720][1280,2856], independently
of the root height. Full IME obstruction is 1008 pixels; measured bare bar D=57;
root/sheet body ends at 1848 with action bottom 1800 while the bar stays at H.
The [Android completion record](phase_15e_evidence/README.md#android-recovery-and-complete-public-runtime-acceptance)
links exact commands, 17 measured observations and six screenshots, including
both full keyboards. Assertions and production/test source bytes are unchanged
in this completion task. The 211 Dart tests, oracle and iOS flow were not rerun.

A post-run ADB file-transfer stall cleared with one target-only reconnect;
all screenshots were recovered. A later unrelated Google Photos startup ANR
at 11:01:55.735 is preserved separately from the completed 10:57:28–10:57:57
acceptance. This establishes the required responsive test interval, not long-term
AVD stability. Existing nonfatal shrinking-sheet overflow diagnostics remain
separate and uninvestigated. Physical-device/all-version coverage is not claimed.

[API fidelity](../API_FIDELITY.md#phase-15e-approved-bottom-body-extension-complete--2026-10-11)
and [supported surface](../SUPPORTED_SURFACE.md#phase-15e-approved-bottom-body-extension)
now admit only the ninth experimental entry after both complete native flows
pass. Accepted keyboard-policy, bottom-spacing and ADR-0036 investigation/evidence
bytes are preserved. ADR-0036 remains **Proposed/BLOCKED**; animation,
focus-commit ordering, actual-hidden
cleanup, native chrome, footers, overlays and Stage 3 remain outside this work.
No further public or architectural approval is required for the approved slice;
any broader mechanism revealed by acceptance must stop for owner review.

Nothing is staged, committed or pushed. Stop after this approved experimental
slice; no further Stage 2 slice, native chrome, overlays or Stage 3 begins.

# Phase 15D — native-chrome boundary and bounded top body extension

- Date: 2026-10-10; branch: `phase/15-theme-adaptive-design`.
- Architecture and public proposal approved by the owner on 2026-10-10.
  Root-layout and deterministic architecture admission: **PASSED**. The approved
  public parameter and finite acceptance are **COMPLETE experimentally**.
  Independent iOS acceptance and the complete Android API 36 public-demo flow
  pass. Section 12 records the approved test-input correction and final result;
  Section 11 retains the preceding failed transition as historical evidence.
  The historical blocker and its approved resolution are in Sections 9–10.
- Recommend one slice only: `Scaffold.extendBodyBehindAppBar`, for the existing
  generic application-widget slot. Native chrome need not precede this slice.
  Bottom extension, native chrome and overlays remain deferred.

Authorities reviewed in AGENTS order, including Widget-class composition:
README, NATIVELY_CONTEXT, ARCHITECTURE, QUALITY_BAR, module/node/reconciliation/
layout/ABI/native-host/testing/compatibility/supported-surface specifications;
[Phase 15 roadmap](../ROADMAP.md#phase-15-theme-and-adaptive-design-systems),
[implementation gate](../PRE_IMPLEMENTATION_GATE.md),
[definition of done](../DEFINITION_OF_DONE.md), [API fidelity](../API_FIDELITY.md),
compatibility baseline, environment, runtime lifecycle, animation and relevant
text-input contracts. The Flutter Zero gate remains passed with accepted
limitations. Accepted ADRs 0001, 0003, 0007, 0014–0017 and 0023–0025 govern this
proposal; the proposed ADR-0018 is not treated as accepted authority.
Completed [15A](phase_15a_theme_foundation_preimplementation.md),
[rotation](phase_15_ios_rotation.md), [15B](phase_15b_scaffold_preimplementation.md)
and [15C](phase_15c_floating_action_preimplementation.md) evidence is reused.

The approved [2026-10-11 keyboard-policy completion](phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11)
supersedes historical bottom-slot/IME geometry in this record. Current bars stay
at local H, body exclusion uses max(K,D) and explicit bar SafeArea with resize
false restores bottom padding from viewPadding. The resumed Android assertion
uses ADR-0023's independently clipped sheet viewport rather than raw off-window
view height. Earlier evidence is retained; ADR-0035 transaction ordering,
top-extension API, inset ownership and navigation/ABI contracts remain.

## 1. Local checkpoint and retained limitations

| Local commit | Reviewed scope |
|---|---|
| `0a21691a9bc75d0b0f415b006c0e0feed91d2422` | AGENTS Widget-class composition requirement; documentation only. |
| `70b3ee967ba59c25fc1c251e6519349a3478a919` | Experimental floating slot, relevant private widget classes, Android canonical event-unregistration correction, tests, public demo, oracle, specifications and retained evidence; 35 files. |

The preceding accepted 15A/15B checkpoints remain
`32db3e86a1d6a22591e20a6cdc05a987c785e293` and
`9608389600be870e40e188451c151c4e431e69eb`. All 15 authored and 20 retained-evidence
hashes in the [15C manifest](phase_15c_evidence/changed_files.json) matched before
staging. Relative documentation links and authored whitespace checks passed.
Raw retained test logs have generated trailing whitespace/blank EOF lines;
they were deliberately preserved byte-for-byte, not reported as whitespace clean.
Tracked/untracked files and the exact manifest scope were reviewed; generated
build metadata and temporary artifacts were excluded. Working tree was clean
after checkpointing, before this new record. No acceptance rerun, push, amend,
history rewrite, reset, discarded work or deletion.

15C is complete **experimentally**, at the evidence level in its
[evidence index](phase_15c_evidence/README.md): 74 affected Dart checks including
17 floating-slot checks; one Android retirement unit and one overall public-demo
native flow; one iOS external UI flow with one concurrent mounted inspector.
Failures remain separately identified. The inherited 15B Android completion
remains seven affected units and one overall public-demo native test.
Historical API 37 ANR, physical-device/all-version acceptance and the recorded
theme-demo landscape overflow remain limitations. Stage 2 and Phase 15 are not
complete. Historical no-commit statements describe those earlier acceptance
runs; this checkpoint has separate explicit owner authorisation. **This 15D
record remains uncommitted pending review.**

## 2. Existing owners and the precise missing capability

Existing abstractions inspected:

| Existing owner/source | Reuse and limit |
|---|---|
| [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart), `_ScaffoldBody`, `_ScaffoldBar` | Own generic slot composition, background, keyboard exclusion and per-slot media. The preceding Column reserved both bars; approved measured-slot composition now supports top overlap. |
| [Stack](../../packages/natively_widgets/lib/src/stack.dart), [StackLayoutNode](../../packages/natively_layout/lib/src/stack_layout_node.dart), Flex, Padding, SafeArea | Existing constraint/position/overlap/inset semantics. Stack alone cannot pass a measured sibling height into inherited body configuration before body layout. |
| [MultiChildLayoutElement](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart), [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart), LayoutNode/LayoutOwner | Own persistent layout nodes, parent data, reconciliation and relayout boundaries. Extend these owners; no independent layout engine. |
| [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart), InheritedModel/InheritedElement | Own aspect dependencies, inset transforms and appearance provenance. Existing transforms are reused for current measured body padding; no second environment channel. |
| [NativelyEngine](../../packages/natively_engine/lib/src/engine.dart), [ProductionDirtyQueue](../../packages/natively_engine/lib/src/dirty_queue.dart) | Rebuild, then layout, then materialise/diff/commit. Approved scoped completion drains affected body descendants inside LayoutOwner, using existing records and shared transaction allowance. |
| [LazyScrollLayoutNode](../../packages/natively_layout/lib/src/lazy_scroll_layout_node.dart), [LazyScrollViewElement](../../packages/natively_widgets/lib/src/lazy_viewport.dart) | Existing layout-time child materialisation and bounded extent refinement. Useful precedent, not proof that arbitrary inherited-media consumers rebuild synchronously in layout. |
| [NavigationPresentationRoot](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart), Navigator/Router/native-model navigation | Own measured route constraints, logical identity, transactions and presentation lifetime. Route root properties are empty; no public chrome configuration or separate chrome-region descriptor exists. |
| [iOS page adapter](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift), [Android page adapter](../../native/android/src/main/kotlin/com/natively/android/NativelyPageNavigation.kt), [route Fragment](../../native/android/src/main/kotlin/com/natively/android/NativelyRouteFragment.kt) | Own platform containers, transitions, back interaction and route-local environment delivery. Retain these owners unchanged for the proposed slice. |

Reason a new abstraction is necessary:

- A private slot-layout node/Element adapter inside the existing layout/widgets
  owners measures bars before laying out overlapping body content. This is a
  single composition algorithm, not a new layout system.
- Its measured-height-to-body-media handoff is approved and implemented.
  [Accepted ADR-0035](../adr/0035-layout-local-descendant-configuration.md) maps a
  private fixed-slot configuration callback to bounded body-scoped completion in
  the existing dirty queue. A provider update alone leaves retained dependencies
  pending; no public LayoutBuilder, previous-frame output or subtree recreation
  is proposed. Section 7 gates this extension and its failure handling.

Ownership analysis:

- Dart owns slot measurement, constraints, offsets, body media and compatible
  Element/State identity.
- Natively owns dependency/layout invalidation, native materialisation and the
  single mutation pipeline.
- Native platforms own leaf measurement, real controls, gestures, scrolling,
  focus, IME, navigation/presentation and animations.
- Platform requirement being satisfied: preserve actual control interaction and
  presentation bounds; platforms do not require a Flutter-style body extension.
- Why existing ownership is insufficient: ownership is correct, but the current
  rebuild-before-layout lifecycle lacks the synchronous measured-media handoff
  required by the proposed public semantics. Do not transfer layout to native.

## 3. Native chrome investigation and sequencing

UIKit already supplies the relevant component: each existing contained
UINavigationController owns its UINavigationBar, with route content configured
through UIViewController.navigationItem. Apple requires showing/hiding through
the controller and forbids changing the controller-owned bar's geometry or view
hierarchy directly. Reuse that bar, its navigation-item lifecycle and UIKit's
transitions; do not introduce a standalone bar with another item stack.
Sources: [controller bar contract](https://developer.apple.com/documentation/uikit/uinavigationcontroller/navigationbar),
[navigation items](https://developer.apple.com/documentation/uikit/uinavigationitem).

The repository currently hides that bar. [ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md)
already distinguishes UIKit's visible-bar gesture path from the no-chrome
fallback. That distinction must survive future chrome integration; no Phase 14
rediscovery is needed. UIKit safe areas can include container bars, and are local
to each view. Existing route sampling can deliver the resulting aggregate safe
insets, but cannot separately describe a particular bar's occupied versus
obscured rectangle. Do not subtract an assumed 44-point height or rewrite route
bounds from Dart. Source: [safe-area contract](https://developer.apple.com/documentation/uikit/positioning-content-relative-to-the-safe-area).
The host's supported iOS floor is 16; these APIs need no floor increase.

Android routes currently contain only NativelyViewGroup; no Toolbar is installed.
The app is FragmentActivity-based with NoTitleBar themes. A future route-owned
Toolbar can live under the existing route Fragment/container, using Toolbar APIs
directly; an activity-global ActionBar would obscure scoped ownership. Google's
fragment guidance explicitly distinguishes these choices. Framework Toolbar is
available from API 21, below the current API 24 floor. Compile/target SDK are 36
through the pinned Flutter Gradle defaults. Material Components remains 1.13.0;
its presence does not establish that today's platform NoTitleBar themes satisfy
MaterialToolbar's theme requirements. No dependency/theme upgrade is proposed.
Sources: [fragment app bars](https://developer.android.com/guide/fragments/appbar),
[framework Toolbar](https://developer.android.com/reference/android/widget/Toolbar),
[pinned Material setup](https://github.com/material-components/material-components-android/blob/1.13.0/docs/getting-started.md).
Native toolbar internal measurement belongs to that component; surrounding
Natively body structure still belongs to Dart.

Future chrome must choose one explicit local content policy: an occupied bar
reduces the native content viewport, **or** an overlapping bar leaves that
viewport full and reports obstruction. Account for system insets already covered
by the bar/container, never both paths. Keep Android's accepted visible-viewport
origin mapping, route-local IME intersection and keyboard-hide sampling. Do not
add bar height to viewInsets or apply native content padding plus the same Dart
padding. Source: [Android edge-to-edge/insets](https://developer.android.com/develop/ui/views/layout/edge-to-edge).
Existing packets carry aggregate insets and measured bounds, not arbitrary
chrome rectangles. Future overlapping native chrome needs an approved mapping;
this record does not assert that current ABI fields can express every policy.

Established precedent confirms that bar existence and content extension are
separate policies: React Navigation's native-stack transparent header overlaps
content and exposes measured height for caller avoidance. This informs ownership,
not a dependency or copied implementation.
Source: [native-stack header contract](https://reactnavigation.org/docs/native-stack-navigator/).

**Select only generic top body extension.** It works without Navigator and
requires no native chrome metadata, controls, host changes or ABI amendment.
Native chrome is a larger slice requiring route configuration, platform-specific
bar lifecycle and an occupied/obscured-region contract under ADR-0023/0024.
Generic bottom extension couples keyboard/bottom-slot/floating-action exclusions;
defer it independently. General page overlays, footer catalogue, persistent
sheets, ScaffoldMessenger, docking/notches and all Stage 3 styling remain deferred
or not admitted under the existing audits. No native AppBar API is proposed here.

## 4. Proposed public contract and pinned Flutter audit

**Owner-approved implementation, experimentally accepted:** constructor parameter and final property
`bool extendBodyBehindAppBar = false` to existing experimental Scaffold.
False preserves 15B/15C. True extends the body to the top of the Scaffold's
incoming local rectangle when appBar is present; the top slot overlays it.
With no appBar the flag has no effect. It does not reveal native navigation chrome.
Without ambient MediaQuery, preserve the existing geometry-only composition:
zero environment exclusions, actual measured T/D, and no invented media snapshot.
The flag still changes body geometry; consumers requiring MediaQuery retain their
ordinary missing-context error. Synthetic body padding below applies when media
exists. This preserves the existing intentional optional-media deviation.

Flutter API verified: **yes**, complete Scaffold constructor/properties plus
relevant static/state members, using the existing 15B inventory and 15C updates.
Flutter baseline: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
[Pinned source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart):
Scaffold declaration at 1686, constructor at 1688; `_BodyBuilder` at 947;
`_ScaffoldLayout` at 991.
Upstream aligns the extended body with the app-bar top and derives body top
padding from its measured app-bar height. Its LayoutBuilder/extended constraints
are precedent for the requirement, not an implementation to copy into Natively.

| Complete constructor/property inventory | Decision for this slice |
|---|---|
| `key`, `body`, `appBar`, `bottomNavigationBar`, `floatingActionButton`, `backgroundColor`, `resizeToAvoidBottomInset` | Already admitted experimentally; retain existing types/defaults and 15B/15C deviations. |
| `extendBodyBehindAppBar = false` | Admitted experimentally after owner approval, all eight architecture families, deterministic/oracle checks and independent iOS/Android public-runtime acceptance. |
| `extendBody = false` | Deferred to a separate bottom-extension Stage 2 slice. |
| `floatingActionButtonLocation`, `persistentFooterButtons`, `persistentFooterAlignment = AlignmentDirectional.centerEnd`, `persistentFooterDecoration` | Deferred to separate Stage 2 placement/footer contracts; no new admission. |
| `floatingActionButtonAnimator` | Not admitted: no approved native mapping for Flutter's Dart-driven animator. |
| `drawer`, `onDrawerChanged`, `endDrawer`, `onEndDrawerChanged`, `drawerDragStartBehavior = DragStartBehavior.start`, `drawerBarrierDismissible = true`, `drawerScrimColor`, `drawerEdgeDragWidth`, `drawerEnableOpenDragGesture = true`, `endDrawerEnableOpenDragGesture = true` | Not admitted: no approved drawer interaction/back/animation mapping. |
| `bottomSheet`, `bottomSheetScrimBuilder = _defaultBottomSheetScrimBuilder` | Not admitted: persistent Material sheet/scrim lifecycle differs from existing native sheet routes. |
| `primary = true` | Not admitted: no PreferredSizeWidget/Material status-bar policy. |
| `restorationId` | Not admitted until an approved restoration subsystem. |

Relevant public members retain the [complete 15B classifications](phase_15b_scaffold_preimplementation.md#3-verified-references-and-pinned-api-audit):
`of`, `maybeOf`, `hasDrawer`, `createState`/ScaffoldState getters and imperative
drawer/sheet/scrim/status-bar methods are not admitted; `geometryOf` and supporting
ScaffoldGeometry remain deferred. No new geometry notifier, controller, builder
callback, preferred-height argument or safe-area-policy parameter is proposed.

Intentional deviations remain: stateless Scaffold; generic `Widget? appBar`
rather than PreferredSizeWidget; native controls rather than Material painting;
generic bottom slot above the IME when resize is effective; fixed generic
floating placement. For top extension, use the actual measured generic slot,
including its admitted safe padding, rather than a Material preferred-size bar
or banner height. Theme/ThemeData and all existing names remain unchanged.

Illustrative owner-approved usage; extracted content is a dedicated widget class:

```dart
class _ExtendedScreen extends StatelessWidget {
  const _ExtendedScreen({required this.header, required this.content});

  final Widget header;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true, // Owner-approved experimental implementation.
      appBar: header,
      body: SafeArea(child: content),
    );
  }
}
```

Bare body content deliberately draws underneath the generic bar. SafeArea is an
explicit unobscured viewport choice. ListView/GridView retain admitted automatic
padding; initial content padding does not promise permanent clipping below the
bar after scrolling. For an editor that must remain outside the top overlay,
place its scroll viewport inside SafeArea. No new top-bar-aware focus algorithm
or synthetic top viewInset is included. App-bar leaves paint/hit-test above body
leaves; no full-area hit shield, automatic opacity/blur or implicit animation.
Changing the flag must preserve compatible keyed body/bar/action State and native
IDs under stable logical slots, not reparent between alternative trees.

## 5. Local rectangles and descendant media

Use incoming finite constraints `(W,H)` and the ambient **local, possibly already
transformed** media `M`; never size from device bounds or MediaQuery.size.
Let `P`, `V`, `I` be its padding/viewPadding/viewInsets, independently supplied.

1. Effective resize: `K = I.bottom` and `C = max(0, H-K)`; use the existing
   `Q = M.removeViewInsets(removeBottom: true)`. Otherwise `K=0`, `C=H`, `Q=M`.
   This removes bottom I, reduces bottom V by I with a zero floor, and leaves P
   unchanged. Keyboard geometry is consumed once, not added to persistent V.
2. Present appBar receives the existing top-slot SafeArea media; bottom slot
   receives the existing bottom-slot media. Neither reads synthetic body media.
   Let their measured outer heights be `T` and `D` (zero for absent slots).
3. For bars fitting the composition, normal body is `(0,T,W,C-T-D)`; extended
   body with a present appBar is `(0,0,W,C-D)`. Top bar stays `(0,0,W,T)`;
   bottom bar stays `(0,C-D,W,D)`. Retain intentional finite constraints and
   established overflow/error behaviour; no arbitrary fallback sizes.
4. Start body media `R0 = Q.removePadding(removeTop: appBar != null,
   removeBottom: bottomNavigationBar != null)`. It zeroes only consumed P edges
   and subtracts those P values from V
   with zero floors; all other fields retain their existing transform semantics.
5. Extended body media is `R0.copyWith(padding:
   R0.padding.copyWith(top: max(R0.padding.top,T)))`; otherwise it is `R0`.
   Only this top padding is a synthetic local occupied-edge signal. Do not set
   V to T, erase all V/P, change I again, or recompute P from V-I. Left/right
   residuals, size, text scale, appearance provenance and all other fields remain.
   No appBar means no synthetic top padding, even with the flag true.

The appBar has consumed ambient top safety; extension reintroduces its **whole
measured occupied height** as body padding because that region now overlaps the
body. Body SafeArea/automatic scroll padding consumes it once. Bottom remains
occupied outside the body. Floating content stays within the body with its
existing residual SafeArea plus 16-pixel placement and no reserved body region.
Changing measured T invalidates only its dependent body-media/layout consumers
through the approved mechanism still required by Section 7.

Independently calculated examples: `W=400`, content bar heights `t=56`, `d=48`,
only top/bottom fields shown. `T=t+Q.P.top`, `D=d+Q.P.bottom` in these fixed-content
fixtures. All have both slots and resize true. Media size is retained, not
rewritten to the resulting body size. Appearance provenance is unchanged.

| Ambient local input | C; T; D | Normal body y,height | Extended body y,height | Extended residual P; V; I (top,bottom) |
|---|---|---|---|---|
| H=800; P=(24,20), V=(24,20), I=(0,0) | 800; 80; 68 | 80,652 | 0,732 | P=(80,0); V=(0,0); I=(0,0) |
| H=800; P=(24,10), V=(24,20), I=(0,10) | 790; 80; 58 | 80,652 | 0,732 | P=(80,0); V=(0,0); I=(0,0) |
| H=800; P=(24,0), V=(24,20), I=(0,20) | 780; 80; 48 | 80,652 | 0,732 | P=(80,0); V=(0,0); I=(0,0) |
| H=800; P=(24,0), V=(24,20), I=(0,300) | 500; 80; 48 | 80,372 | 0,452 | P=(80,0); V=(0,0); I=(0,0) |
| Explicit independent top fields: H=800; P=(10,20), V=(40,20), I=(0,0) | 800; 66; 68 | 66,666 | 0,732 | P=(66,0); V=(30,0); I=(0,0) |
| Ancestor consumed safe edges: H=756; P=V=I=(0,0), local origin root y=24 | 756; 56; 48 | 56,652 | 0,708 | P=(56,0); V=(0,0); I=(0,0) |
| Ancestor consumed keyboard: H=500; P=(24,0), V=(24,0), I=(0,0) | 500; 80; 48 | 80,372 | 0,452 | P=(80,0); V=(0,0); I=(0,0) |
| Smaller route/explicit override: W=320,H=420; P=(0,12), V=(0,12), I=(0,90) | 330; 56; 60 | 56,214 | 0,270 | P=(56,0); V=(0,0); I=(0,0) |

For the first row, bottom bar y=732 and top bar occupies y=0..80; explicit body
SafeArea gives child y=80,height=652. For the smaller route at root origin
`(30,180)`, extended body root rectangle is `(30,180,320,270)`, bottom bar starts
at root y=450, and excluded IME starts at root y=510. Its local P.bottom=12 is
an explicit override, **not** a raw-native P=max(V-I,0) relationship. No root
keyboard height is substituted. With resize false in the 300-inset case, C=800,
D=48, extended body height=752 and residual I.bottom=300 remains for existing
visibility handling; bottom slot may be obscured, as already admitted.

For arbitrary overrides, retain the fields rather than assuming
`max(P,I)=max(V,I)`; e.g. V=20,I=10,P=10 gives 10 versus 20. No formula adds the
full V to the full I. These examples are deterministic fixtures, not a new
device/version test programme.

## 6. Finite acceptance after approval

Reuse earlier evidence whenever the underlying contract is unchanged. Exact
case count can follow fixtures; do not run an Android × iOS × configuration
cross-product. Native evidence is independent from synthetic environment tests.

| Requirement | Existing evidence layer to extend; stopping condition |
|---|---|
| False/default, no appBar, no MediaQuery, null body, both slots, residual side insets | Widgets `scaffold_test.dart`, `scaffold_floating_action_test.dart`; manually calculated rectangles/media match Section 5; default outcomes unchanged. |
| True top overlap and synthetic measured padding; changing t/text scale/local overrides | Widget mounted tests plus pure layout-node tests/property invariants; first committed geometry uses current T, not previous-frame T, and all successful child sizes meet constraints. |
| Flutter admitted semantics | Existing `tool/flutter_scaffold_oracle` and independent fixture comparison, limited to false/true top extension with simple bar/body and no IME. No Material/bottom-slot parity claim. |
| Layout-time dependency delivery | Existing framework inherited/scheduler/lifecycle, layout-node, engine flush/dirty-queue and widgets mounted tests; the eight deterministic families in [ADR-0035](../adr/0035-layout-local-descendant-configuration.md#finite-deterministic-evidence-required-before-production-admission) prove first-build measurement, retained const dependencies, aspect isolation, shared bounds, failure/retry and one commit. This is the Section 7 approval gate. |
| Stable State/native identity, paint and hit ordering | Existing Scaffold/Stack lifecycle and mutation tests; toggle flag and change bar height without replacing compatible body/editor/scroll/bar/action IDs; only actual bar bounds intercept hits. |
| Genuine UIKit behaviour | Extend existing public Dart demo and iOS external UI + mounted inspection: one flow toggles top extension, changes height, scrolls a SafeArea-enclosed editor with a real keyboard and verifies geometry, taps and retained native objects. No native-only replacement fixture. |
| Genuine Android behaviour | Same Dart demo through actual runtime/FFI/JNI on the accepted second API 36 emulator; one corresponding native flow with independently measured full IME overlap, geometry, taps and retained objects. Preserve API 37 ANR limitation. |
| Local presentation geometry | In those two flows include one existing smaller sheet viewport, extension toggle and keyboard hide; compare native local bounds independently. Retain clipping/origin mapping and existing native dismiss/back rejection; no new navigation programme. |
| Lifecycle and repository gates | Relevant reload check preserves compatible State/IDs after the new composition exists; restart uses established reset. Run affected analysis/hygiene/architecture/ABI-shape checks only, API re-audit and supported-surface update after acceptance. Earlier full theme/navigation suites remain evidence. |

Keep existing coalesced reveal after effective viewport geometry/occlusion changes,
layout-completion/deferred reveal, measured root/presentation-space mapping,
native gesture rejection and keyboard-hidden cleanup. No continuous offset replay
or Dart-driven native animation. Native-chrome tests are outside this matrix
because native chrome is not admitted by this slice.

## 7. Approved source mapping and root-layout handoff

The blocking contract is **layout-measured configuration of a retained body
before body layout and native materialisation**. The investigation now recommends
the concrete mapping in [accepted ADR-0035](../adr/0035-layout-local-descendant-configuration.md).
Owner approval on 2026-10-10 covers execution inside the existing layout step,
preserving rebuild → layout → materialise → commit, under
[AGENTS](../../AGENTS.md#architecture-changes) and the
[runtime contract](../RUNTIME_LIFECYCLE.md). The omitted root-layout handoff received explicit narrow approval on
2026-10-10; its implemented mapping is recorded in Section 10.

Within one engine transaction:

1. Drain ordinary dirty work, then measure the existing bar widgets through a
   private multi-child composition node in LayoutOwner.
2. Call the widgets adapter with current measured T/D; configure its fixed body
   slot through MultiChildLayoutElement's normal-reconciliation hook.
   The first actual body mount waits for measurement. Subsequent actual
   MediaQuery/Element/State branches remain compatible and retained.
3. Through the internal ElementScheduler operation, ProductionDirtyQueue
   completes only active dirty descendants under the stable body boundary using
   its existing records, depth/FIFO order and one transaction-wide allowance.
   MediaQuery's existing aspect rules preserve unrelated dependencies.
4. Fetch the reconciled body layout child, lay it out, and finish LayoutOwner.
   Engine checks both build and layout work are resolved before one native
   materialisation/diff/commit. No additional global rebuild phase or queue.

The source mapping also covers missed failure notifications, directly updated
dirty children, rebuild-limit record retention, clean-node layout failure and
recursive LayoutOwner entry. These corrections belong to existing framework,
layout and engine owners. Failure keeps pending work and the last native snapshot;
it cannot publish partial or stale geometry. Ancestor/sibling build work raised
inside the body scope rejects the transaction and retries through the normal
initial drain. No rollback of arbitrary application State is promised.

Pinned Flutter `_BodyBuilder`, `_BodyBoxConstraints` and its layout-time build
scope support the ordering precedent; ADR-0035 records exact sources. Existing
lazy-child callbacks support the adapter boundary, but neither establishes this
new contract by itself. A callback alone is insufficient; a general LayoutBuilder
or engine-wide repeated build/layout loop is unnecessary. Risk is **moderate**
because shared failure/queue owners change, despite the narrow composition.
If deterministic checks require a wider ownership or rollback mechanism, keep
the public parameter deferred rather than expanding this slice.

The single boolean/default, Sections 4–5 limitations and arithmetic, ADR-0035's
scoped completion/failure rules and bounded production implementation were
explicitly approved. Do not ask for those approvals again. The root-layout handoff described in Section 9 was separately approved;
no architectural or public API decision remains pending for this slice.

No ABI amendment is required for **generic** top extension: synthetic padding
stays in Dart and existing geometry/property mutations suffice. Preserve root
NATE v3/192 bytes, route NATE v2/176 bytes and mutation ABI v5. Future native
chrome will need its own explicit ADR-0023/0024 configuration/region decision;
it is not requested as approval for this slice.

## 8. Ordered implementation sequence and stop

1. Architectural, public and bounded implementation approval received
   2026-10-10. Approved root-layout handoff and all eight families now pass.
2. Add the eight bounded deterministic case families in ADR-0035 first, plus
   independent top-extension oracle/manual fixtures. Implement the approved
   existing-owner scope/failure hooks; stop if they require wider lifecycle or
   ownership work. Do not change native hosts or ABI.
3. Extend the existing multi-child layout/widgets adapter for measured slots and
   stable body/bar branches; use dedicated private widget classes and const
   constructors, preserving keys. Admit the flag with default false only after
   deterministic contract checks exist. Keep remaining defaults unchanged.
4. Extend the shared public Dart demo; run the two finite platform flows above,
   preserving prior evidence and distinguishing genuine native measurements.
5. Complete affected hygiene/invariants/conformance and API re-audit; then update
   experimental surface/documentation and retain the finite evidence. Stop at
   top extension; no native chrome, bottom extension, overlays or Stage 3.

The earlier documentation-only investigation ended without production changes
or acceptance runs. The subsequently approved partial implementation is recorded
below. Sections 10–12 supersede that checkpoint; Section 12 closes final Android acceptance.

## 9. Historical bounded checkpoint — resolved by subsequent approval

Existing owners extended: framework Element ancestry/failure-only retry,
InheritedElement fan-out and scheduler contract; ProductionDirtyQueue's existing
records/shared allowance; NativelyEngine's layout permission and final pending
build check; LayoutNode retry and LayoutOwner reentrancy; existing
MultiChildLayoutElement fixed-slot reconciliation/attachment and an internal
plain-values measured-slot layout adapter. Widget subtrees use dedicated private
classes. No Scaffold public flag, export, demo, supported-surface classification,
native host, ABI or dependency has been changed.

Within the tested engine transaction: ordinary drain → LayoutOwner measures
bars → widget callback updates retained body media and drains only active body
descendants → current body layout → final build/layout checks → one native
materialisation/commit. The tested failure paths retain the previous committed
snapshot and records for ordinary retry. Arbitrary application State rollback is
not promised.

**Blocker:** actual `runApp` directly lays out the root before the engine
transaction. `updateEnvironment` also directly lays out a changed viewport before
updating root media and requesting a flush. The approved queue permission rightly
rejects the measured callback there. The real bootstrap fixture verifies this
rejection and zero native publication. Isolated measured-slot tests grant fixture
permission during initial layout; they do not prove real bootstrap ordering.
Consequently architecture families 1 and 8 remain blocked at runtime admission;
internal evidence for the other families is retained in the
[evidence index](phase_15d_evidence/README.md).

**One owner decision required:** approve ADR-0035's proposed narrow addendum to
stage root constraints through the existing LayoutOwner and route bootstrap and
environment delivery through its engine-owned layout step. The proposal identifies
the exact bootstrap call sites, staging/failed-request retention and execution
order. It adds no scheduler, owner, phase or commit, but changes an omitted
application entry-point mapping and is not implemented under this approval.
The approved public proposal and Section 5 arithmetic remain unchanged.

After that approval: implement and prove staged initial/viewport layout and failure
retry in real bootstrap tests; complete the eight-family admission gate; only
then add the boolean, independent semantics/oracle fixtures and shared public
demo; run one bounded genuine-input flow on each approved platform. Preserve
earlier acceptance and the separate historical API 37 ANR limitation.

That checkpoint stopped under the owner's exact-owner/architecture rule.
The subsequent explicit approval supersedes its stop; Section 10 records the
resolution, without treating the original isolated evidence as bootstrap proof.
No staging, commit, push, reset or discarded work. iOS/Android acceptance has not
started for 15D. Stage 2 and Phase 15 remain incomplete.


## 10. Approved root handoff and bounded implementation — 2026-10-10

Historical checkpoint; the Android blocker below is closed by Sections 11–12.

`LayoutOwner.stageRootConstraints` queues the latest finite request, including
first layout with no previous constraints. Startup attaches/stages, installs the
materialiser and performs the canonical engine flush before native mounting.
`NativelySession.updateEnvironment` replaces root/inherited configuration before
staging constraints and requesting the existing coalesced runtime turn. Failure
retains staged work and the previous native snapshot; acknowledgement occurs
only after successful applicable layout. No second scheduler or global phase.

The real bootstrap cases establish A–H: first/current measurement, current
viewport/media ordering, latest-request coalescing, same-size media changes,
failed layout with zero publication, retry with one commit, compatible reassembly
and reset on restart. The affected architecture run passed **102** checks (18
layout, 8 measured adapter, 76 bootstrap), with unchanged earlier queue/engine/
inherited checks retained. A separate public-Scaffold bootstrap lifecycle check
passed after admission. See [evidence index](phase_15d_evidence/README.md).

The approved `bool extendBodyBehindAppBar = false` now uses private measured-slot
and body-boundary Elements through existing multi-child adapters. Stable logical
slots preserve reconciliation; native projection paints actual bar leaves above
body/action leaves. The current measured T reaches retained body consumers before
body layout/materialisation. Section 5 arithmetic and explicit SafeArea versus
automatic scroll-padding semantics remain unchanged. Dedicated private widget
classes compose all extracted subtrees.

The shared public Dart demo adds an extension toggle and tappable generic appBar.
The completed earlier 15A–15C native programmes remain evidence. New native
acceptance uses only the approved iPhone 17 Pro/iOS 26.0 and second Pixel 9 Pro/API
36, through the actual runtime. iOS external genuine-input flow: **1 passed**;
concurrent mounted native inspector: **1 passed**, zero failures. Eleven
screenshots and native geometry/identity JSON are retained in the evidence index.
The initial UI coordinate assertion mixed sheet-local and transformed window
coordinates; final independent comparisons use the measured route-local space.

Android APK and instrumentation builds pass. Correctly selected instrumentation
never reached a test-start event or geometry checkpoint: initial Activity launch
timeout, subsequent process crash, then another process crash after a cold boot
of the same emulator with data preserved. Cold-boot logs record startup ANRs in
System UI, the launcher and Counter. This establishes an unusable acceptance run,
not the cause of the stalls or a successful product result. No assertion was
weakened, device/version substituted or unrelated performance investigation begun.
A subsequent ordinary Activity launch also timed out after 29,086 ms.
The separate historical API 37 ANR remains unresolved.

**Phase 15D remains BLOCKED solely on the unproved Android public-demo flow.**
All eight architecture families, 17 extension checks (including independent
ListView padding), 57 affected existing Scaffold checks, pinned Flutter fixture,
strict changed-file analysis, architecture and hygiene pass. Overlapping runs
are distinguished in the evidence index. Supported-surface promotion and the
final API-fidelity completion entry remain withheld until Android acceptance.
No new owner approval is required to rerun the already approved bounded flow on
a responsive Pixel 9 Pro/API 36. Do not rerun completed 15A–15C or iOS programmes.
No native host, ABI or dependency change; no staging, commit or push.

## 11. Android environment recovery and remaining flow blocker — 2026-10-10

Historical recovery checkpoint; explicit owner approval and Section 12 supersede
its test-input permission boundary and incomplete acceptance status.

The Section 10 pre-entry blocker is superseded. The original `Pixel_9_Pro`
(`emulator-5556`) still timed out launching Settings: 11,878 ms reported wait;
its UI hierarchy dump also timed out. Boot completion alone was insufficient.
The earlier system-server/System UI/launcher/phone startup diagnostics remain
evidence of instability, without establishing its underlying cause.

Host checks found 32 GiB physical RAM, arm64, HVF available, approximately
70 GiB free disk initially and 68 GiB before acceptance; memory-pressure free
percentage was 38% initially and 35% before acceptance. No cleanup was required.
Following official [emulator troubleshooting](https://developer.android.com/studio/run/emulator-troubleshooting)
and [graphics/VM acceleration guidance](https://developer.android.com/studio/run/emulator-acceleration),
one separate clean Pixel 9 Pro AVD was created. The ordinary installed API 36
Play Store image directory was incomplete and rejected by avdmanager; the
existing complete API 36 16-KiB-page image was used instead, without downloads,
dependency changes or SDK upgrades.

| Recovered control | Exact configuration/evidence |
|---|---|
| AVD / target | `Natively_Phase15D_Pixel9Pro_API36`, `emulator-5558`; original AVD/data/snapshots preserved. |
| Image | `system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`, revision 7; API 36 / Android 16. |
| Build fingerprint | `google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`. |
| Emulator / VM | 37.2.12.0, build 16428233; arm64/HVF, four cores, effective 4096 MiB RAM, six-GiB data partition; 1280×2856, density 480. |
| Graphics | Requested `-gpu auto`; emulator selected software GLES ANGLE/SwiftShader and lavapipe Vulkan. No alternative renderer or reboot loop. |
| Launch | `-no-snapshot-load -no-snapshot-save`, port 5558; software keyboard enabled on this clean AVD. |
| OS/control | Boot complete; Settings launch 1,733 ms wait; real Network & internet tap and Home/launcher response; activity/package services and ADB respond. |
| Before acceptance | Guest RAM status normal, 2,304,247 KiB free; no ANR since boot. |
| After failure | Settings hot launch 371 ms wait; last-ANR check still reports none; after the second failure ADB/UI hierarchy services respond. |

The auto renderer emits display-context/post-worker errors in its host log.
Actual screenshots, unrelated system interaction and runtime input remain
responsive; these messages do not establish a graphics root cause or justify a
renderer change. Original environmental failures are not attributed to Natively
or host resource exhaustion. The historical API 37 ANR remains separate.

Current Counter was built with `lib/scaffold_demo.dart`; the application and
existing instrumentation APK were built and installed successfully. The exact
selected method was
`com.natively.android.CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo`,
using `com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`.
Both bounded attempts emit a test-start event and seven independently measured
`EXTEND_NATIVE` root checkpoints. Each overall run reports **1 test, 1 failure**
at `Smaller sheet public content` (`CounterAcceptanceTest.kt:162`), after
26.639 s and 24.857 s respectively. A successful shell exit is not acceptance.

The root portion verifies default/top overlap, explicit SafeArea, real appBar
touch, a full 1008-pixel software keyboard, text `extended` with selection 8/8,
56→80 logical-pixel bar height, genuine drag/native offset, keyboard hiding and
editor/scroll/action identity retention. Recorded screen-space geometry is:

| Checkpoint | Scroll body rectangle | Bottom slot rectangle | IME / route obstruction |
|---|---|---|---|
| Default / SafeArea | `[0,324][1280,2640]` | `[0,2640][1280,2784]` | 0 / 0 |
| Extended without SafeArea | `[0,0][1280,2640]` | Same | 0 / 0 |
| Keyboard, 56-height bar | `[0,324][1280,1704]` | `[0,1704][1280,1848]` | 1008 / 1008 |
| Keyboard, 80-height bar | `[0,396][1280,1704]` | Same keyboard rectangle | 1008 / 1008 |
| Hidden / extension restored | `[0,396][1280,2640]` | `[0,2640][1280,2784]` | 0 / 0 |

The measured root route is `[0,0][1280,2856]`, system top is 156 pixels and
bottom slot height is 144 pixels. These are checkpoints in one failed test,
not seven passing tests or completed smaller-route acceptance.

**Earliest remaining failure is the test's transition to the sheet.** Source
inspection finds its return-to-controls step assumes an accessibility scroll
action on nodes advertising `isScrollable`. The actual demo hierarchy advertises
none, and existing `NativelyScrollView` is a ViewGroup with genuine touch scrolling
but no corresponding accessibility action implementation. The helper ignores
action results and treats `isVisibleToUser` as sufficient for a tap. Captures
around the failed transition show the body remains scrolled, with Open sheet
covered by the appBar; the attempted tap changes `Bar taps: 1` to `Bar taps: 2`.
This supports a test-input/occlusion diagnosis, rather than a failed route push.
No new Dart/layout exception was found in the captured failure diagnostics.

A separate narrow diagnostic cold-launches the same actual public runtime and
taps the uncovered Open sheet control at its observed hierarchy bounds
`[0,774][1280,888]`; the sheet heading and smaller presentation appear. This
establishes that an uncovered control can open the sheet. It does **not** prove
the required sheet extension, route-local geometry, full keyboard/hide or parent
identity-restoration checks. They remain unexecuted in the selected flow.

Existing abstractions inspected: Counter's real-input acceptance helper;
Scaffold measured slots/native projection; `NativelyScrollView` touch ownership;
TextField's coalesced, geometry-sensitive reveal path; Navigator presentation.
Dart owns composition/configuration; the existing framework owns measured layout
and mutation production; Android owns hit testing, scrolling, focus and IME.
No new abstraction or production change is justified by these results.

Stop after two identical failures. No assertions, test implementation, native
host or production source were changed. The next bounded action requires owner
permission to correct the test's return-to-controls input: use genuine scrolling,
verify Open sheet has an uncovered hit point in the measured body viewport, then
tap it and retain every existing sheet/keyboard/geometry/identity assertion.
This permission is required because the recovery task explicitly requires the
existing test implementation. Do not add a native-host accessibility mechanism
solely to satisfy this harness, or claim acceptance from the manual diagnostic.

The [evidence index](phase_15d_evidence/README.md#android-recovery-control-and-entered-test)
and [file manifest](phase_15d_evidence/changed_files.json) retain exact controls,
builds, both failed runs, full-keyboard/root measurements and diagnostic sheet
capture. Documentation/link/whitespace and manifest consistency checks are
recorded separately. Accepted implementation/test hashes and earlier passing
evidence remain unchanged; completed programmes were not rerun. Phase 15D remains
**BLOCKED**, with supported-surface/API-fidelity completion withheld. No staging,
commit, push, ABI/dependency change or later-stage work.

## 12. Approved Android test-input correction and final acceptance — 2026-10-10

The owner explicitly approved correcting only the return-to-controls interaction
in `CounterAcceptanceTest.scaffoldBodyExtensionPublicDemo`. Its local helper now
measures the actual retained native scroll viewport and target Button, intersects
the visible bounds with the window, and excludes the measured appBar, bottom slot
and current IME. It checks native shown/enabled/clickable state and an uncovered
hit point. At most six genuine touchscreen drags are permitted; inability to
reach the control fails explicitly. Input uses the existing MotionEvent injection
path, without fixed screen coordinates, accessibility scroll actions, direct
scroll commands or callback/navigation invocation. Other tests are unchanged.

In the final flow, Open sheet initially measured `[0,234][1280,348]`, behind the
appBar ending at y=396. One downward native drag changed scrollY from 780 to 0;
the Button then measured `[0,1014][1280,1128]` within the actual unobstructed
viewport `[0,396][1280,2640]`. The independently checked hit point `(640,1071)`
opened the smaller sheet. The retained parent appBar remained `Bar taps: 1`.
The extension toggle also uses its measured uncovered portion rather than the
covered accessibility-bounds centre. Every original assertion is retained.

The test APK build/install passes. On the same responsive
`Natively_Phase15D_Pixel9Pro_API36` / `emulator-5558`, API 36, revision-7
`google_apis_playstore_ps16k;arm64-v8a` image and auto-selected renderer recorded
in Section 11, AndroidJUnitRunner enters the selected method and reports
**OK (1 test), zero failures, 15.38 s**. Seven root and four smaller-sheet geometry
checkpoints are evidence within this one overall test, not eleven separate tests.

| Final smaller-sheet checkpoint | Measured route | Scroll body | Bottom slot | IME / obstruction |
|---|---|---|---|---|
| Extended with explicit SafeArea | `[0,720][1280,2856]` | `[0,888][1280,2640]` | `[0,2640][1280,2784]` | 0 / 0 |
| Full software keyboard | Same smaller route | `[0,888][1280,1704]` | `[0,1704][1280,1848]` | 1008 / 1008 |
| Keyboard hidden / extension restored | Same smaller route | `[0,888][1280,2640]` | `[0,2640][1280,2784]` | 0 / 0 |

The actual shared Dart demo verifies sheet presentation, native editing/focus,
keyboard hide propagation, genuine scrolling/touch, extension/restoration and
retained parent editor/scroll/action objects and text/selection (`extended`, 8/8)
after dismissal. Four screenshots retain the full software keyboard and actual
smaller viewport. The captured last-ANR report remains empty. Dismissal emits
nonfatal Flex overflow diagnostics while the native presentation shrinks; these
are retained in the log, not suppressed or investigated outside this task.

The complete 28-entry Flutter 3.47.2 / Dart 3.13.2 constructor/property inventory,
body-media precedent and relevant public members were rechecked against the
same pinned source blob. Only the approved top-extension entry is newly admitted;
all remaining classifications and intentional deviations in Section 4 remain.
[API-fidelity completion](../API_FIDELITY.md#phase-15d-approved-bounded-contract--top-extension-complete)
and [experimental surface](../SUPPORTED_SURFACE.md#phase-15d-approved-top-body-extension)
are now recorded after native acceptance.

[Final evidence and hygiene](phase_15d_evidence/README.md#android-input-correction-and-final-acceptance)
retain exact test/device/image, input geometry, result and hashes. Existing
production/native-host/ABI/dependency files, deterministic/oracle checks and iOS/
15A–15C evidence were preserved without rerunning completed programmes. No new
abstraction, public decision or architectural approval is required by this input
correction. Phase 15D is complete only for its approved experimental top-extension
scope; Stage 2/Phase 15 remain incomplete. Native chrome, bottom extension,
overlays, Stage 3, physical-device/all-version evidence and the historical API 37
ANR remain outside this completion. No staging, commit or push. Stop here.
## 13. Owner-approved bottom-spacing impact — 2026-10-10

The [approved focused revision](phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10)
changes only the generic bottom child's composition/media and resulting measured
D: no implicit bottom/side SafeArea, only top padding removed from child media,
explicit caller SafeArea measured once. Top-extension synthesis/ordering under
ADR-0035, retained const body updates and unrelated dependency isolation remain
unchanged. Affected body/action expectations now use actual bare-child D; the
existing independent top-extension oracle and historical native evidence remain
intact. Focused replacement spacing evidence passes on Dart, pinned Flutter,
iOS and Android API 36 without repeating the completed 15D programme. Original
implicit-wrapper observations above are historical, not revised measurements.
No ABI/runtime/native-host change or new API was needed. Only description of
the bottom measurement in accepted ADR-0035 was amended before production.
Top extension remains complete experimentally; 15E and proposed keyboard motion
remain separately unapproved.

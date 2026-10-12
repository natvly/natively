# Phase 15B — Stage 2 optional Scaffold pre-implementation

- Date: 2026-10-09
- Branch: `phase/15-theme-adaptive-design`
- Preflight readiness: **READY** at approval; the approved bounded first slice is **COMPLETE**, with final Android acceptance in Section 14. All Stage 2 and Phase 15 are not complete.
- Naming correction: explicit owner direction approves `appBar` and `bottomNavigationBar` in place of `topBar` and `bottomBar`, retaining both generic `Widget?` slots and existing behaviour, with no compatibility aliases.
- Owner implementation approval: **2026-10-09**, corrected Section 5 constructor, defaults, per-slot transforms and generic bottomNavigationBar keyboard policy; mechanical NativeTheme → Theme scope rename, initially keeping NativeThemeData. Subsequent explicit owner correction approves **ThemeData**, replacing NativeThemeData without aliases or semantic expansion.
- Execution status: bounded implementation and shared demo created; accepted iOS/Dart/manual evidence retained. The owner-approved Android clipped-viewport and settled-route flush corrections pass affected unit tests and one overall public-demo native test. Earlier blocked outcomes remain historical in Sections 11–13.

The existing layout, environment, reconciliation and native-scroll owners are
the intended composition owners. The two narrow visibility extensions below
are implemented in Dart. Native acceptance exposed an existing iOS route
environment refresh gap, now corrected through the existing presentation owner;
the original sufficiency assessment did not establish live keyboard propagation. No ABI amendment is indicated. This record
covers application widget slots. Genuine native bars, body extension and
page overlays remain later Stage 2 work. Stage 3 is outside scope.

The approved [2026-10-11 keyboard-policy completion](phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#10-final-acceptance--2026-10-11)
supersedes this record's historical implicit bottom SafeArea/above-keyboard slot
geometry. Current bottom bars have no implicit SafeArea and stay at local H;
body exclusion is max(K,D), with resize-false bar media restoring bottom padding
from viewPadding when the IME is present. Original measurements/evidence below
are retained. Owners, constructor/defaults and navigation boundaries remain.

## 1. Authority, prior evidence and naming direction

Followed the [AGENTS](../../AGENTS.md) reading sequence: [README](../../README.md),
[history](../../NATIVELY_CONTEXT.md), [architecture](../../ARCHITECTURE.md),
[quality](../../QUALITY_BAR.md), [modules](../MODULE_BOUNDARIES.md),
[nodes](../NODE_MODEL.md), [reconciliation](../RECONCILIATION.md),
[layout](../LAYOUT.md), [ABI](../FFI_ABI.md), [native hosts](../NATIVE_HOSTS.md),
[testing](../TESTING.md), [compatibility](../COMPATIBILITY.md), and
[surface](../SUPPORTED_SURFACE.md). Scoped contracts include
[Phase 15](../ROADMAP.md#phase-15-theme-and-adaptive-design-systems),
[gate](../PRE_IMPLEMENTATION_GATE.md), [definition of done](../DEFINITION_OF_DONE.md),
[API fidelity](../API_FIDELITY.md), [baseline](../COMPATIBILITY_BASELINE.md),
[capabilities](../PLATFORM_CAPABILITIES.md), [runtime](../RUNTIME_LIFECYCLE.md), and
[text input](../TEXT_INPUT.md#focused-editor-visibility).

Relevant ADRs: [composition root 0008](../adr/0008-canonical-application-package-and-composition-root.md),
[Stack 0014](../adr/0014-stack-layout-and-parent-data.md),
[decoration 0015](../adr/0015-box-decoration-and-container-composition.md),
[environment 0016](../adr/0016-environment-viewport-insets-and-directionality.md),
[scrolling 0017](../adr/0017-native-backed-scrolling.md),
[editing 0021](../adr/0021-native-text-input-and-editing.md),
[navigation 0023](../adr/0023-native-navigation-and-routing.md),
[no-chrome iOS policy 0024](../adr/0024-ios-no-chrome-interactive-page-pop.md),
and [application naming 0029](../adr/0029-native-app-api-naming.md).
The [Flutter Zero result](../../spikes/flutter_zero/RESULTS.md) contains
`GATE: PASSED WITH ACCEPTED LIMITATIONS`.

Reuse the completed [Stage 1 record, sections 11–12](phase_15a_theme_foundation_preimplementation.md#11-stage-1-implementation-and-acceptance--2026-10-09)
and [shared theme demo evidence](phase_15a_evidence/theme_demo/README.md).
Their passing evidence is retained, not rerun or broadened by this preflight.

**Owner naming direction:** `Scaffold`, `Theme`, and, following the latest
explicit correction, `ThemeData`. Repository declaration/export inspection found
no naming collision. The scope/data rename is implemented mechanically across
active declarations, exports, callers, tests and examples. No compatibility
aliases or Material semantics are added. The original Stage 1 evidence and its
historical names remain valid for unchanged behavior; new affected Dart results
are recorded separately below.

## 2. Existing capabilities, exact owners and gaps

| Capability | Existing owner / source inspected | Decision |
|---|---|---|
| Bounded screen sizing and child measurement | `layout`: [FlexLayoutNode.performLayout](../../packages/natively_layout/lib/src/flex_layout_node.dart), [LayoutNode.layout / markNeedsLayout](../../packages/natively_layout/lib/src/layout_node.dart); `widgets`: [Column/Expanded](../../packages/natively_widgets/lib/src/flex.dart), [layout adapter](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart) | Reuse finite Column with stretched width, non-flex bars and Expanded body. No custom multi-child algorithm or layout engine needed. Native intrinsic leaves retain measurement/cache ownership. |
| Insets and descendant provenance | `widgets`: [MediaQueryData transforms / MediaQuery._resolveData](../../packages/natively_widgets/lib/src/media_query.dart), [SafeArea.build](../../packages/natively_widgets/lib/src/safe_area.dart), [native conversion](../../packages/natively_widgets/lib/src/native_environment.dart) | Reuse resolved ambient data and copy/transform it. Public fresh MediaQueryData construction would incorrectly claim local appearance ownership; do not reconstruct packets or scopes from geometry alone. |
| Automatic scroll padding | [buildNativelyBoxScrollView](../../packages/natively_widgets/lib/src/scroll_view_internal.dart), [BoxScrollView](../../packages/natively_widgets/lib/src/scroll_view.dart) | Null ListView/GridView padding consumes only the main-axis ambient padding; descendants retain cross-axis padding. Explicit padding bypasses that automation. SingleChildScrollView has explicit padding only. |
| Focused-editor reveal | [TextFieldElement.performRebuild / _scheduleEnsureVisible](../../packages/natively_widgets/lib/src/text_field.dart), [ensureVisibleGeometry](../../packages/natively_widgets/lib/src/scroll_visibility.dart), [single-child host](../../packages/natively_widgets/lib/src/single_child_scroll_view.dart), [lazy host](../../packages/natively_widgets/lib/src/lazy_viewport.dart) | Already intersects viewport with unobscured bounds and sends existing ENSURE_VISIBLE. Missing: reveal after viewport geometry changes when consumed local insets stay zero; use the correct presentation boundary and its unconsumed occlusion. See section 6. |
| Root / route geometry | [bootstrap environment update](../../packages/natively/lib/src/bootstrap.dart), [NavigationPresentationRoot](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart), [Navigator](../../packages/natively_widgets/lib/src/navigation/navigator.dart) | Native-measured route size constrains the existing route subtree. Route v2 appearance resolves through root v3. Scaffold never substitutes global device dimensions or reports route metrics. |
| Actual environment sampling | [iOS sampleEnvironment(in:)](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), [Android sampleEnvironment / onWindowInsetsChanged](../../native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt), [Counter activity](../../examples/counter/android/app/src/main/kotlin/com/natively/counter/MainActivity.kt) | Reuse conversion, deduplication and the one environment channel. The original callback-sufficiency assessment is superseded by Section 11’s iOS keyboard refresh failure; no new wire field is indicated. |
| Presentation / real bars | ADR-0023/0024; [iOS page adapter](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift), [presentation root](../../packages/natively_widgets/lib/src/navigation/presentation_root.dart) | Current Navigator is deliberately no-chrome. No approved Scaffold-native bar registration/region contract exists. Defer native navigation-bar/toolbar integration; ordinary slot widgets do not establish it. |
| Optional application composition / theme | [NativeApp](../../packages/natively/lib/src/native_app.dart), [current theme implementation](../../packages/natively_widgets/lib/src/native_theme.dart) | NativeApp still accepts any home widget; routes still accept any widget. Existing token lookup supplies explicit properties, without ambient text styling or global OS appearance changes. |
| Native identity and property updates | [NativeControlElement / NativeControlRootElement](../../packages/natively_widgets/lib/src/native_control.dart), [DecoratedBox](../../packages/natively_widgets/lib/src/decorated_box.dart), [engine flush](../../packages/natively_engine/lib/src/engine.dart) | Reuse compatible element/native IDs, dirty layout and property domains, canonical frames/properties and normal flush. No new native view type. |

Existing abstractions inspected: all owners above, plus existing SafeArea,
Padding, SizedBox, Container, Stack/Positioned and keyed reconciliation.

Reason a new abstraction is necessary: one optional public `Scaffold` groups
already-owned composition policies into a reusable screen contract. It can be a
StatelessWidget composed from existing primitives. No new service, scheduler,
presentation owner, dependency graph or native adapter is necessary.

Ownership analysis:
- Dart owns: supplied slot configuration, finite structural layout and resolved
  inset consumption; framework state and explicit theme token choices.
- Natively owns: existing dependencies, layout/measurement scheduling,
  compatible identity, local geometry translation and canonical reveal commands.
- Native platform owns: environment observations, actual controls, focus/IME,
  physical scroll offsets/gestures, and existing navigation presentation.

Platform requirement being satisfied: avoid represented system obstruction once
and reveal focused content through the existing native scroll host.
Why existing ownership is insufficient: ownership is sufficient; the reveal
implementation needs geometry-trigger and coordinate-boundary corrections.

## 3. Verified references and pinned API audit

Flutter API verified: **yes**, declarations inspected with `git show 3.47.2`,
not the default SDK checkout. Flutter baseline **3.47.2 / Dart 3.13.2**;
framework commit `d3b14c876900e553bc736ca19295fc09e3853e8e`;
`packages/flutter/lib/src/material/scaffold.dart` blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
[Pinned source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
contains Scaffold at 1686, constructor 1688, static helpers 2046–2159,
ScaffoldState at 2195, and body media transformation at 3010 onwards.
No upstream implementation is copied.

Live [Scaffold documentation](https://api.flutter.dev/flutter/material/Scaffold-class.html)
confirms body resize defaults to enabled, focused scrollable reveal is separate,
and body safe-area padding is not automatically applied. This proposal now
preserves those body semantics. [extendBody](https://api.flutter.dev/flutter/material/Scaffold/extendBody.html)
extends under bottom chrome and changes body padding; [extendBodyBehindAppBar](https://api.flutter.dev/flutter/material/Scaffold/extendBodyBehindAppBar.html)
extends under top chrome. Both are deferred. [SafeArea](https://api.flutter.dev/flutter/widgets/SafeArea-class.html)
consumes avoided descendant padding; [viewInsets](https://api.flutter.dev/flutter/widgets/MediaQueryData/viewInsets.html)
describes full-edge obscuration separately from persistent viewPadding.

Every pinned constructor argument is classified below; its matching public
field has the same classification. **Proposed** means reviewable, not admitted
or exported. Deferred means a concrete existing-owner path for later Stage 2;
not admitted means no approved mapping for that Flutter contract.

| Flutter 3.47.2 parameter/type/default | First-slice decision and mapping |
|---|---|
| `Key? key = null` | Proposed unchanged: ordinary compatible identity. |
| `Widget? body = null` | Proposed unchanged type/default; no blanket safe-area inset. SafeArea and admitted automatic scroll padding remain body-consumer policies. |
| `PreferredSizeWidget? appBar = null` | Admitted name/default with an intentional type/behaviour deviation: `Widget? appBar`, measured by existing Dart layout. Owner explicitly approves this naming correction. No PreferredSizeWidget, Material AppBar or native navigation-bar promise. |
| `Widget? floatingActionButton = null` | Deferred: later Stage 2 bounded Stack/Positioned application-widget placement, with independent avoidance/ordering contract. No adaptive Button implied. |
| `FloatingActionButtonLocation? floatingActionButtonLocation = null` | Deferred to that placement slice; audit the supporting geometry/location types before admission. |
| `FloatingActionButtonAnimator? floatingActionButtonAnimator = null` | Not admitted: no approved mapping of Dart-driven FAB motion to native animation ownership. |
| `List<Widget>? persistentFooterButtons = null` | Deferred to later Stage 2 footer composition using existing Row/Column; first slice accepts a caller-composed bottomNavigationBar instead. |
| `AlignmentDirectional persistentFooterAlignment = AlignmentDirectional.centerEnd` | Deferred with footer composition using existing directional alignment. |
| `BoxDecoration? persistentFooterDecoration = null` | Deferred with footer composition using existing decoration. |
| `Widget? drawer = null`, `DrawerCallback? onDrawerChanged = null` | Not admitted: Flutter animated drawer/gesture/back lifecycle has no approved native mapping. |
| `Widget? endDrawer = null`, `DrawerCallback? onEndDrawerChanged = null` | Not admitted for the same reason. |
| `Widget? bottomNavigationBar = null` | Admitted name/type/default by owner naming direction. Generic application content, with the approved Natively-specific keyboard placement policy; no native tabs or navigation ownership is added. |
| `Widget? bottomSheet = null` | Not admitted as persistent Material sheet. Existing native sheet routes are presentations, not a substitute for ScaffoldState sheet/local-history semantics. |
| `Color? backgroundColor = null` | Proposed: existing decoration; null resolves explicit ambient background token, then no colour override. No Material/scaffoldBackgroundColor default. |
| `bool? resizeToAvoidBottomInset = null` | Proposed same nullable type/default, effective true. Bottom viewInset reduces the composition viewport; body gets the corresponding removeViewInsets transform. Moving the generic bottomNavigationBar above the keyboard is a separate Natively-specific policy requiring approval, not Flutter bottomNavigationBar compatibility. |
| `bool primary = true` | Not admitted: no preferred-size AppBar/status-bar policy. Safe-area consumption is limited to present generic slots; the body retains unconsumed edges. |
| `DragStartBehavior drawerDragStartBehavior = DragStartBehavior.start` | Not admitted with drawer interaction. |
| `bool extendBody = false` | Deferred to later Stage 2 obscured-body contract; omitted now, never silently accepted. |
| `bool drawerBarrierDismissible = true` | Not admitted with drawer interaction. |
| `bool extendBodyBehindAppBar = false` | Deferred with body extension; omitted now. |
| `Color? drawerScrimColor = null` | Not admitted with drawer interaction. |
| `Widget? Function(BuildContext, Animation<double>) bottomSheetScrimBuilder = _defaultBottomSheetScrimBuilder` | Not admitted: no persistent-sheet/scrim animation mapping. |
| `double? drawerEdgeDragWidth = null` | Not admitted with drawer interaction. |
| `bool drawerEnableOpenDragGesture = true` | Not admitted with drawer interaction. |
| `bool endDrawerEnableOpenDragGesture = true` | Not admitted with drawer interaction. |
| `String? restorationId = null` | Not admitted until an approved restoration subsystem exists; compatible live State retention is not state restoration. |

Relevant public members audited:
- `Scaffold.of`, `maybeOf` returning ScaffoldState: not admitted; this slice
  has no imperative Scaffold state owner. `geometryOf`/ScaffoldGeometry:
  deferred to later Stage 2 placement, not a post-frame measurement channel.
  `hasDrawer(context, registerForUpdates: true)`: not admitted with drawers.
- Scaffold's overridden `createState`: not admitted as ScaffoldState; proposed
  Scaffold is stateless. Existing inherited Widget/key/element/debug/object
  members remain their current framework contracts, not new admissions of
  Flutter DiagnosticsNode/RenderObject machinery.
- ScaffoldState getters `hasAppBar`, `hasDrawer`, `hasEndDrawer`,
  `hasFloatingActionButton`, `appBarMaxHeight`, `isDrawerOpen`,
  `isDrawerBarrierDismissible`, `isEndDrawerOpen`, `restorationId`:
  not admitted as public state members. `openDrawer`, `openEndDrawer`,
  `closeDrawer`, `closeEndDrawer`, `showBottomSheet`, `showBodyScrim`:
  not admitted with their associated interaction systems.
  `handleStatusBarTap`: not admitted as a synthetic cross-platform action.
  Standard State lifecycle/restore overrides are not a proposed Scaffold API.
- ScaffoldMessenger, ScaffoldPrelayoutGeometry, FAB animator/location details,
  PersistentBottomSheetController and restoration support are not supporting
  types needed by the proposed constructor; no new admissions or completeness
  claims for them. Key, Widget, Color and bool reuse existing admitted types.

The `Theme` name change preserves the complete Stage 1 audit and its intentional
deviations. It does not add Flutter's Material localisation/fallback behavior,
Cupertino/selection defaults or ThemeData catalogue. Re-audit the renamed
declaration against the Stage 1 inventory before exporting it. No Flutter source
compatibility is claimed merely by adopting Theme or Scaffold.

## 4. Platform mapping and representation limits

| Source-backed platform contract | Existing mapping / first-slice policy |
|---|---|
| [UIKit safe areas](https://developer.apple.com/documentation/uikit/positioning-content-relative-to-the-safe-area): each view has measured insets; native containers already account for their bars | `sampleEnvironment(in:)` reads that actual view's bounds/safeAreaInsets. Use raw geometry in Dart, not Auto Layout for child layout. Never add an inferred native bar height to route padding. |
| [UIKit keyboard guide](https://developer.apple.com/documentation/uikit/adjusting-your-layout-with-keyboard-layout-guide): docked and undocked keyboards have different geometry; tracking undocked keyboards requires additional guide behavior | Existing keyboard frame notifications convert/intersect the frame in the sampled viewport. Full-width bottom intersection becomes bottom viewInsets. Floating/interior and split-gap shapes cannot be faithfully represented by edge insets; no avoidance claim for those. Do not install tracking constraints or enlarge the ABI here. |
| [Android edge-to-edge](https://developer.android.com/develop/ui/views/layout/edge-to-edge): system bars and cutouts can overlap app content, including side cutouts; their union needs avoidance | Existing API 30+ sampler unions systemBars/displayCutout, samples ime/systemGestures separately, and intersects regions with actual route bounds. API 24–29 uses stable/current insets, API 28 cutouts, API 29 gesture insets. Legacy transient obstruction is the full current inset when it exceeds stable/cutout, not a second additive height. Accuracy remains the existing host contract; no new legacy IME guarantee. |
| [React Navigation safe-area composition](https://reactnavigation.org/docs/handling-safe-area/) | Reuse only the principle that supplied/custom chrome and content must account for insets deliberately. Do not apply whole-window safe padding twice or count native header geometry again. No dependency, automatic UIKit scroll adjustment or scheduling precedent is adopted. |

Apple article content was inspected through its official documentation JSON
because the HTML is a JavaScript shell. No empirical probe is needed: sources
answer the layout/ownership question, and the visibility gaps are directly
observable in source. No simulators/emulators or acceptance suites were run.

Preserve repository constraints: Counter iOS deployment floor 15, standalone
Swift package iOS 16/macOS 13; Android configured Flutter Zero minSdk 24,
compile/target 36, Material 1.13.0. Values were checked in project files and the
configured runtime's FlutterExtension, not inferred from the default Flutter SDK.
Android retains edge-to-edge and `adjustNothing`; iOS scroll hosts retain
`contentInsetAdjustmentBehavior = .never`. No root pan/resize, dependency/SDK
upgrade, native bar appearance policy, Liquid Glass or Material rendering.

Category A: appBar/bottomNavigationBar are app widgets with Dart-measured occupied space.
Category B: actual native navigation/tool bars belong to the presentation
adapter; they are not supplied by this slice. A future adapter must express
already-reduced bounds or residual obscuration once, through the existing
route environment owner. That later contract needs its own approval.
Category C: OS bars/cutouts/IME are sampled obstructions; systemGestureInsets
are interaction advice, not extra padding automatically added by Scaffold.

## 5. Exact minimum proposal and composition arithmetic

**Approved constructor; implemented and exported. Final bounded acceptance is
complete; see [Section 14](#14-approved-android-clipped-viewport-correction).**

```dart
const Scaffold({
  Key? key,
  Widget? body,
  Widget? appBar,
  Widget? bottomNavigationBar,
  Color? backgroundColor,
  bool? resizeToAvoidBottomInset,
});
```

All parameters default to null; resize null resolves true. Fields expose those
same types. Proposed owner: `natively_widgets`, later canonical re-export by
`natively`. A body-only Scaffold applies **no safe-area padding**. `appBar` and
`bottomNavigationBar` are generic app widgets, not native navigation, tabs or
PreferredSizeWidget; there are no aliases or new safe-area policy parameters.
Background is explicit colour or the existing ambient background token, then
null outside a theme. Keep the existing DecoratedBox branch stable across colour
changes so compatible content is not recreated.

### Coordinate space, keyboard exclusion and existing transforms

Incoming finite constraints determine W×H, with local origin (0,0); source
MediaQuery.size is not a sizing fallback. M is the resolved ambient media,
already transformed by any ancestor consumers. P, V and I mean its independent
padding, viewPadding and viewInsets fields. Do not reconstruct P from V and I,
infer consumption from a smaller height alone, or recover original root insets
for structural layout. An ancestor applying avoidance must pass corresponding
transformed media as well as reduced constraints. Plain visual Padding does not
declare environment consumption. A native presentation supplies its own measured
route-local geometry/insets; a bar outside those bounds contributes nothing here.

The **only whole-composition exclusion** is keyboard K:

- Resize true: `K = I.bottom`; column height `C = max(0, H-K)`.
- Resize false: `K = 0`; column height `C = H`.
- Width remains W, with no automatic top/left/right safe exclusion.

For resize true, establish `Q = M.removeViewInsets(removeBottom: true)` for the
resized column. Otherwise Q=M. This existing transform sets I.bottom to zero,
sets V.bottom to `max(0, V.bottom-I.bottom)`, and **leaves P unchanged**. Other
edges and appearance provenance remain unchanged. Do not replace it with only
`copyWith(viewInsets: ...)`, or zero viewPadding wholesale. The pinned Scaffold
body path at 2899–2937 / 3010 onwards uses these same removePadding and
removeViewInsets operations; body-only avoids the keyboard, not safe padding.
The [transform documentation](https://api.flutter.dev/flutter/widgets/MediaQueryData/removeViewInsets.html)
also specifies consumption through descendant media.

`max(P.bottom, I.bottom)` is not generally `max(V.bottom, I.bottom)`.
For V=20, I=10, P=10 they are respectively 10 and 20. Neither is the new
body-only safe exclusion: K=10 and residual P=10 remains available to an explicit
body SafeArea or automatic scroll padding. Only at an unmodified native sample
does P=`max(V-I,0)` hold. There, keyboard K plus an explicit residual safe
consumer P equals `max(V,I)`; that derived total is not a Scaffold-wide default
and is not assumed for overrides or transformed ancestors. Never add full V to
full I. Explicit independent P overrides remain deliberate consumer padding,
even when they differ from `max(V-I,0)`.

With no media ancestor, use zero keyboard/slot safe exclusions and omit the
media/SafeArea wrappers; do not invent a snapshot declaring appearance defaults.
Body consumers retain their existing requirements for a MediaQuery ancestor.

### Per-slot allocation and descendant media

**Proposed generic-slot policy requiring approval:** a present appBar is composed
inside the existing `SafeArea(left: true, top: true, right: true, bottom: false)`;
a present bottomNavigationBar uses `SafeArea(left: true, top: false, right: true, bottom: true)`.
Both read Q, with minimum zero and maintainBottomViewPadding false. This is
explicit SafeArea composition around the slot, not a safe-body default or native
bar integration. It guarantees the edge is accounted for before removing it from
body media, even with an empty supplied widget. Absent slots consume nothing.
No child-height query or post-frame media feedback is required.

| Part | Constraints / occupied rectangle | Media received by supplied content |
|---|---|---|
| Surface / column | Surface fills W×H. Existing bottom Padding K and bounded stretched Column allocate W×C. | Q is the resized-column media; no safe edges removed here. |
| appBar | Outer slot measured as non-flex: tight width W, unbounded/loose height. SafeArea insets its supplied content by Q.padding.left/top/right. Let content's actual measured height be t; outer height `T = Q.padding.top+t`. Outer origin y=0; content y=Q.padding.top. | `Q.removePadding(removeLeft: true, removeTop: true, removeRight: true)`. Bottom fields remain unchanged. This is the existing SafeArea descendant transform, not an all-edge reset. |
| bottomNavigationBar | Same measurement policy, using Q.padding.left/right/bottom. Content height d; outer height `D = d+Q.padding.bottom`, outer y=`C-D` when slots fit, content starts there. | `Q.removePadding(removeLeft: true, removeRight: true, removeBottom: true)`. Top fields remain unchanged. |
| body | Expanded tight rectangle x=0, y=T, width W, height `max(0, C-T-D)`. Missing slots have T/D=0; missing body leaves a virtual empty Expanded region. | `Q.removePadding(removeTop: appBar != null, removeBottom: bottomNavigationBar != null)`. Left/right padding and viewPadding remain available: bar-side avoidance does not inset the body. An absent bar's edge remains available. |

For each removed padding edge e, the existing transform sets P[e]=0 and
V[e]=`max(0, incoming V[e]-incoming P[e])`; it does not automatically erase V[e].
I is unchanged by padding removal. All supplied-content scopes preserve source
size, DPR, scale, appearance values/availability/provenance, other insets and
systemGestureInsets. Media size remains source window/presentation size, not a
slot's dimensions. Preserve unmatched explicit V values; an app choosing
maintainBottomViewPadding can deliberately consume them. Do not silently change
the existing SafeArea transform to suppress that choice.

With resize true, **bottomNavigationBar moves above the represented keyboard with the
column**. With false, it remains at the original bottom and may be obscured.
This Natively-specific generic-slot placement is not an inherited guarantee
from Flutter bottomNavigationBar, whose body/keyboard layout uses a different
relationship between bottom widgets and IME. No keyboard accessory promise.
Safe padding inside D is only residual Q.padding.bottom, not full V.bottom
added to keyboard height. T/D occupy space; neither becomes keyboard viewInsets.

An explicit SafeArea inside the body consumes only residual edges. Body-only
null-padding vertical ListView/GridView still consumes residual top/bottom P;
with both slots present those edges are already removed, while side P remains.
An explicit scroll padding value still overrides admitted automatic padding;
SingleChildScrollView still has only explicit padding. Nested SafeArea inside a
bar sees its selected edges consumed; the opposite edge remains observed and
is not part of that bar's avoidance policy. These existing contracts are unchanged.

Bar content must be intrinsic or explicitly height-constrained, not expanding
under an unbounded main axis. Measurement at the inset content width determines
t/d; narrower windows or text metrics use ordinary remeasurement. If K exhausts
H, the column has zero available height; oversized bars retain existing Flex
overflow diagnostics with valid child constraints and zero body extent. For
`T+D>C`, sequential Column placement puts bottomNavigationBar at y=T, overflowing the
column; the fitting-slot bottom-anchor formula does not apply. No
hidden fallback or guarantee that oversized content fits. Compatible slot State
and native identity remain governed by existing reconciliation on size changes.

Body extension, floating/page overlays and native chrome remain deferred. No
synthetic obscured-body insets or overlay avoidance policy is admitted. Keyboard
resizing remains bottom-edge only; other I edges remain observed. Floating/split
IME, interior occlusion and keyboard-frame animation parity are not promised.
System gesture insets are advice, not added padding. Physical left/right fields
are not swapped in RTL; existing directional geometry resolves child alignment.
Without Scaffold, existing app/SafeArea/scroll behavior is unchanged.

### Independently calculated examples

Logical units; all side insets zero except example 9. Notation `(top,bottom)`
for P/V, `I` for bottom viewInset, `(y,height)` for full-width rectangles.
Unless noted W=400/H=800, top content t=56, bottom content d=48, resize true.
The first body column is **without bars**; its media is Q. The both-slot columns
use body media R after the two padding removals. Slot heights
include their explicit SafeArea padding; no extra OS/bar height is added.

| Case / incoming media | K; Q: P / V / I | Body-only rectangle | Both slots: T / D; body; bottomNavigationBar outer | Body R: P / V / I |
|---|---|---|---|---|
| 1. No keyboard: P=(24,20), V=(24,20), I=0 | 0; (24,20) / (24,20) / 0 | (0,800) | 80 / 68; (80,652); (732,68) | (0,0) / (0,0) / 0 |
| 2. Small positive inset: P=(24,10), V=(24,20), I=10 | 10; (24,10) / (24,10) / 0 | (0,790) | 80 / 58; (80,652); (732,58) | (0,0) / (0,0) / 0 |
| 3a. Equal inset: P=(24,0), V=(24,20), I=20 | 20; (24,0) / (24,0) / 0 | (0,780) | 80 / 48; (80,652); (732,48) | (0,0) / (0,0) / 0 |
| 3b. Larger inset: P=(24,0), V=(24,20), I=300 | 300; (24,0) / (24,0) / 0 | (0,500) | 80 / 48; (80,372); (452,48) | (0,0) / (0,0) / 0 |
| 4. Resize false, incoming media as 3b | 0; (24,0) / (24,20) / 300 | (0,800) | 80 / 48; (80,672); (752,48) | (0,0) / (0,20) / 300 |
| 5. Ancestor SafeArea consumed example 1: local H=756, root origin y=24, P=V=(0,0), I=0 | 0; (0,0) / (0,0) / 0 | (0,756) | 56 / 48; (56,652); (708,48) | (0,0) / (0,0) / 0 |
| 6. Ancestor resized by example 3b's 300 and applied removeViewInsets: local H=500, P=V=(24,0), I=0 | 0; (24,0) / (24,0) / 0 | (0,500) | 80 / 48; (80,372); (452,48) | (0,0) / (0,0) / 0 |
| 7. Measured route H=500, t=40/d=30, P=(0,0), V=(0,10), I=120 | 120; (0,0) / (0,0) / 0 | (0,380) | 40 / 30; (40,310); (350,30) | (0,0) / (0,0) / 0 |
| 8. Explicit independent override: P=(8,7), V=(30,40), I=10 | 10; (8,7) / (30,30) / 0 | (0,790) | 64 / 55; (64,671); (735,55) | (0,0) / (22,23) / 0 |

In examples 1–3, adding an explicit body SafeArea without bars gives y=24 and
heights 756/756/756/476 respectively. The *body rectangle* remains the table's
full rectangle; consumer avoidance is a separate result. Null-padding vertical
ListView/GridView without a SafeArea instead keeps that viewport and applies
content padding (24,20)/(24,10)/(24,0)/(24,0), respectively. Within both slots,
body main-axis automatic padding is zero; explicit app padding remains explicit.

Per-slot descendant values can also be read independently: appBar content has
P=(0,Q.P.bottom), V=(max(0,Q.V.top-Q.P.top),Q.V.bottom); bottomNavigationBar content has
P=(Q.P.top,0), V=(Q.V.top,max(0,Q.V.bottom-Q.P.bottom)). Both keep Q.I. Thus in
example 2 appBar gets P/V=(0,10), bottomNavigationBar gets P/V=(24,0), I=0; in example 4
appBar gets P=(0,0), V=(0,20), bottomNavigationBar gets P=(24,0), V=(24,20), I=300.
Example 8 preserves appBar V=(22,30), bottomNavigationBar V=(30,23), body V=(22,23).
Those remaining explicit V values are not silently treated as consumed.

Example 2's bottomNavigationBar content is y=732..780, its residual safe segment is
780..790, and keyboard exclusion is 790..800. In 3b content is 452..500 and
keyboard exclusion 500..800, with no extra 20. In example 4 the unresized body
scroll viewport y=80..752 intersects the unobscured root y<=500: bottom overlap
is **252**, not a blindly added 300. Native reveal remains separate from resize.
Example 5's local body y=56 is root y=80, with no repeated safe exclusion;
example 6 must not recover/subtract the ancestor's original 300 again. Example 7
uses only route-local overlap; global window keyboard height is irrelevant.

Example 9. Side/RTL case: W=700, H=420, P=V=(left 30, top 0, right 10, bottom 12),
   I=0. Body-only rectangle is (x=0,y=0,width=700,height=420), with media
   unchanged. With t=56/d=48, T=56/D=60; body (0,56,700,304), bottomNavigationBar
   outer (0,360,700,60). Both bars' content width is 660 at x=30. Body P/V
   retains left 30/right 10 and zero top/bottom; an explicit body SafeArea
   produces (30,56,660,304). LTR and RTL keep these same physical rectangles.

These are deterministic documentation cases, not additional native-device or
configuration acceptance runs. Parent transformations do not automatically
rewrite MediaQuery.size into local constraints. Deliberately inconsistent local
overrides remain explicit inputs, as in example 8; no native P/V/I relationship
is inferred to normalise them.

## 6. Focused visibility: precise missing capabilities

The present TextField reveal trigger compares its closest media viewInsets;
the two scroll hosts pass global `root.layoutNode` to ensureVisibleGeometry.
Therefore source inspection does **not** prove resized or sheet-local reveal:
consumed insets can remain zero across keyboard transitions, and route-local
insets cannot be subtracted from an unrelated application-root height.

Extend the existing owners, without a new public environment abstraction:

1. `scroll_visibility.dart` and current scroll elements resolve the nearest
   existing measured NavigationPresentationRoot as coordinate boundary, or
   NativeControlRoot for root content. Use that boundary's original environment
   occlusion in that same coordinate space. The measured presentation already
   stores its environment; root geometry already has its ancestor media scope.
   Do not derive the original occlusion by reversing consumed descendant data.
2. Keep viewport/root intersection arithmetic: a viewport already ending above
   the keyboard has zero additional occlusion. With resize false, only the
   actual overlap becomes viewportInsets in the existing mutation. Never add
   the same keyboard height to content extent or scrollPadding.
3. Extend existing TextField/native-scroll visibility scheduling to request one
   coalesced reveal when the focused target's effective viewport rectangle or
   its boundary occlusion changes, including when local residual insets stay
   zero. Reuse current layout completion callbacks and the existing deferred
   reveal path after ordinary layout is clean. Do not measure via native probes,
   schedule post-frame sizing feedback or add a new engine flush phase.
   Include moved viewport origins, not only changed width/height. Unchanged
   geometry/unrelated rebuilds cause no repeated reveal.
4. Reveal eligibility and dragging/deceleration rejection remain the existing
   native policy. Do not poll offsets or retry dropped requests after a gesture.
   Keyboard-hidden native cleanup still removes temporary end range even when
   descendants see consumed zero insets. No mutation format change is needed.

These changes preserve ADR-0017/0021 ownership, but require new deterministic
and genuine native acceptance before claiming the new composition works.
They do not authorise redesigning focus or Navigator. A failure in existing
route preparation/presentation must be reported separately, not worked around
inside Scaffold. Root NATE v3 **192**, route NATE v2 **176**, mutation ABI **v5**
remain exact. No ADR/ABI approval is required for this proposed slice.

## 7. Illustrative application usage

**Approved public Dart usage for the bounded slice; names are `Theme` and
`ThemeData`. Native acceptance remains incomplete.**

```dart
import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: EditScreen()));

class EditScreen extends StatelessWidget {
  const EditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.textStyleOf(context);

    return Scaffold(
      appBar: Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Edit profile', style: style),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text('Display name'),
              TextField(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Changes remain on this screen', style: style),
      ),
    );
  }
}
```

The explicit body SafeArea avoids residual side intrusions here; the present
slots have already accounted for top/bottom safe padding. Removing either slot
restores that edge's residual media to the body consumer. Without this SafeArea,
the body may draw behind residual system UI. Text styling remains explicitly
consumed; no DefaultTextStyle, adaptive Button or OS-chrome expansion is implied.
Passing the body widget directly as NativeApp.home remains valid.

## 8. Approved ordered implementation sequence

1. Apply the owner-directed Theme/ThemeData rename as a mechanical, behavior-neutral
   update of declarations, exports, callers and authoritative naming docs;
   retain Stage 1 evidence. Check the existing token contract/fidelity inventory,
   analysis and affected compile tests; do not rerun the native theme programme.
2. Add independent deterministic composition and visibility regression cases
   for section 5 arithmetic and the two section 6 gaps. Extend existing test
   harnesses; no new exploratory framework or oracle derived from implementation.
3. Implement Scaffold by existing stateless/decoration/padding/SafeArea/flex composition,
   with stable internal slot branches/keys so adding/removing a bar does not
   recreate the compatible body. Keep all choices within this proposed API.
4. Make the scoped visibility extensions in existing widget/scroll owners.
   Validate root and presentation-local coordinates and geometry-triggered
   requests; no native host changes planned.
5. Add one readable public `example/counter/lib/scaffold_demo.dart`, using
   actual NativeApp, existing route presentation, scrolling/TextField and State.
   Run the finite sequence below sequentially on the two existing targets.
6. Complete affected analysis/format/architecture/regression gates, repeat the
   pinned API audit, then document only the verified experimental subset in
   supported surface and update this record with bounded evidence/limitations.

## 9. Finite acceptance and stopping conditions

These define acceptance, not an aggregate pass. Section 11 and the
[evidence index](phase_15b_evidence/README.md) distinguish executed results from
failed and unverified checkpoints. Existing test layers remain the required owners.

| Requirement | Exact evidence layer / finite assertion |
|---|---|
| Optional body-only and slot arithmetic | Mounted Dart widget tests using existing `safe_area_test.dart`, `flex_widget_test.dart` harnesses, plus a focused Scaffold test file. Independently calculated cases 1–9: full body-only rectangle versus explicit SafeArea child, slot heights including only their SafeArea padding, absent/one/both slots, bar resize, finite/unbounded/overflow boundaries. No new layout algorithm needs a broad new property suite. |
| Single consumption / media provenance | Dart `media_query_test.dart`, `safe_area_test.dart`, `box_scroll_view_media_query_padding_test.dart` layers: exact distinct body/appBar/bottomNavigationBar fields, small/equal/large I, safe-consumed and keyboard-consumed ancestors, independent P/V/I overrides including remaining V, nested SafeArea, null/explicit List/Grid padding, single-child explicit padding, route v2 inheriting root appearance. Body-only retains automatic top/bottom scroll padding; occupied slots remove only their accounted body edges; side padding remains. Check provenance and dependency notifications. These arithmetic cases add no native configuration matrix. |
| Geometry-triggered focus reveal | Dart `text_field_test.dart` and `scroll_view_test.dart` mounted layers with independently built rectangles: resized viewport + local inset unchanged, moved viewport origin, route root smaller than application root, false resize overlap, no reveal on unchanged geometry. Canonical mutation padding/insets checked independently. Include lazy host in the same bounded cases. |
| Compatible identity / minimal work | Dart `container_lifecycle_test.dart`, `container_mutation_minimality_test.dart`, `flex_lifecycle_test.dart` harnesses: retained State/native IDs across bar insertion/removal, changed height, theme background and IME geometry. Colour-only change has no extra text measurement/frame mutation when geometry is unchanged. Screenshots are not this evidence. |
| Genuine keyboard, scrolling and exact platform geometry | One shared Dart demo on iOS and Android, externally driven. Extend existing Counter `RunnerTests` and Android `CounterAcceptanceTest` inspection paths for actual Dart-mounted views: compare native frames with independently calculated residual keyboard exclusion and SafeArea-inclusive slot dimensions, verify proposed bottomNavigationBar-above-keyboard placement separately from body resize, retain exact UIView/View object references across resize/theme changes. Verify real focus/text/selection retention, already-visible field stays put, last field reveal and keyboard-hidden range cleanup. Native substitute fixtures alone do not pass this row. |
| Route-local screen and unchanged presentation ownership | One existing native sheet route containing the shared demo's composition; genuine container bounds/keyboard overlap, body/bar frame checks, root appearance still available, dismiss returns to retained counter/editor state. Dart `navigation_presentation_root_test.dart` / `navigation_environment_lifetime_test.dart` layers protect the media boundary. No new navigation transaction/gesture matrix. |
| Lifecycle and quality/public gates | Reuse unchanged Stage 1 reload/restart contract evidence. For new composition, deterministic reassembly retains compatible slots; reset follows existing bootstrap test lifecycle. Run analysis/format, affected widget tests, architecture/import/hygiene checks required by existing gate scripts; check untouched wire/golden contracts by diff. Re-run existing regressions only where new code changes their inputs/ownership. Repeat full constructor/member audit before surface admission. |

**One actual public Dart sequence, on each platform:** use existing iPhone 17 Pro
iOS 26 simulator `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, then existing Pixel 9 Pro
API 36 (verify the serial rather than infer it from this historical entry). The
continuation verified Pixel 9 Pro/API 36 as `emulator-5556`; the owner then explicitly
selected the second emulator, Pixel 10 Pro/API 37 `emulator-5554`, for the remaining
Android run. These are separate evidence targets. Launch from `example/counter` through
`../../bin/natively run -d <target> -t lib/scaffold_demo.dart`; record the selected
entrypoint and visible labels. Existing external iOS UI harness and Android
ADB/UIAutomator drive genuine controls. Later test-only inspection may use the
existing native harness; the public demo has no testing/FFI/service-extension
imports or element-tree access.

1. Compare a no-Scaffold screen and body-only Scaffold with the same consumers;
   distinguish the full body rectangle from explicit SafeArea/content padding.
   Increment retained count.
2. Toggle top/bottom widgets; change one bar's content height. Show nested
   SafeArea and a null-padding ListView; compare first/last content frames as
   accounted top/bottom padding changes, with residual side padding retained.
3. Focus an initially visible field, then a final field; genuine keyboard show,
   native scroll reveal and hide, with resize true. Repeat show/hide with false.
   Type and retain editing content; verify no duplicate obstruction compensation.
4. Change one application theme selection while the screen/controls remain
   mounted; retain count/editing state. This checks new consumer integration,
   not the completed OS appearance/preferences acceptance programme.
5. Present/dismiss one sheet using existing navigation and repeat the relevant
   keyboard/geometry checkpoint within its smaller measured viewport.

Overlays/body extension are absent from the API and demo; their acceptance is
explicitly deferred, not marked passed. Deterministic resize/RTL/side-inset
cases cover arithmetic; do not multiply the native sequence by orientation,
every configuration, SDK, theme mode or device. Record native identity and
independent geometry evidence separately from screenshots/counter retention.

Stop when every applicable row has its stated evidence and affected gates pass.
A provisioning failure is an evidence blocker, not permission to substitute a
native fixture for the Dart app. Stop and seek a narrow owner decision if the
implementation requires a changed ABI, native ownership, route coordination,
new dependency, custom rendering, second environment path/scheduler, or APIs
outside this approved slice. Do not reopen Phase 14 or begin Stage 3.

## 10. Owner decisions and present stop

The constructor/defaults in Section 5, per-slot transforms and generic bottomNavigationBar
keyboard placement were explicitly approved on 2026-10-09. Naming is resolved:
`Scaffold`, `Theme`, `ThemeData`; no aliases or Material semantic expansion.
Later Stage 2 native chrome, body extension and overlays, and all Stage 3 work,
remain deferred. No further public constructor decision is needed for this slice.

**BLOCKED for acceptance:** the original iOS authorization stop in Section 11
was superseded by the owner's narrow continuation request. Its source-confirmed
environment refresh and manual-scroll corrections are implemented and verified.
The same manual-scroll defect was independently reproduced on Android before
changing its existing range owner. The owner selected Pixel 10 Pro/API 37 for
continuation; that is not a Pixel 9 Pro/API 36 full-sequence pass. Android sheet
acceptance remains incomplete, as recorded in Section 12. Keep the first slice
unpromoted until every applicable Section 9 row passes. Changes to native sheet
viewport allocation/presentation ownership beyond the authorized keyboard/range
corrections require a precise owner scope decision; no navigation redesign or
self-approved ADR is authorized.

## 11. Bounded implementation and evidence — 2026-10-09

**Historical first attempt.** Its failures and original authorization boundary
remain below; the continuation and current status are in Section 12.

Implemented the exact nullable constructor and effective resize=true using
existing StatelessWidget, DecoratedBox, Padding, SafeArea, Column and Expanded.
The body retains residual safe-area fields; slot media uses the existing
transforms, and size comes from incoming finite constraints. Decoration and all
three internal slot branches remain structurally stable. The two approved
visibility extensions reuse TextField’s coalesced deferred reveal, the existing
root geometry notification and single-child/lazy geometry calculation; they use
the nearest measured presentation/root and its original occlusion. No new
scheduler, native type, layout engine or native ownership is introduced.

Existing abstractions inspected:
- The Section 2 owners, including inherited dependencies, layout/composition,
  MediaQuery/SafeArea, decoration, native-control reconciliation and theme tokens.
- Existing TextField reveal, single-child/lazy scroll hosts, measured
  NavigationPresentationRoot and NativeControlRoot geometry notifications.
- iOS host keyboard observation/environment sampling and route metric publication.

Reason a new abstraction is necessary:
- Scaffold is the approved optional public composition widget; it adds no layout
  primitive or native view type.
- The internal unexported FocusedVisibilityClient interface permits the existing
  root notification to request a geometry check on its focused editor. It reuses
  the editor’s microtask/layout-completion path rather than introducing scheduling.

Ownership analysis:
- Dart owns immutable slot/theme configuration and explicit focus requests.
- Natively owns structural rectangles, dependency/layout invalidation and reveal
  request geometry at the measured presentation boundary.
- UIKit/Android own actual keyboard, editing/selection, physical scrolling and
  native gesture rejection; native hosts own sampling/publishing local geometry.
- Platform requirement being satisfied: a keyboard obstruction must reach its
  measured presentation so resize and focused-editor reveal use actual overlap.
- Why existing ownership is insufficient: ownership itself is retained; the iOS
  route refresh callback mapping fails the observed keyboard checkpoint.

### Executed deterministic and quality evidence

- `scaffold_test.dart`: **34 passed** after all independently calculated inset,
  ancestor-consumption, override, side/RTL, overflow/unbounded, nested consumer
  and retained State/native-ID cases. The overflow case deliberately records the
  existing 10px Flex overflow rather than concealing it.
- `scaffold_visibility_test.dart` + existing TextField/scroll tests: **86 passed**;
  five new cases cover consumed local insets, changed viewport size/origin,
  single-child/lazy hosts and presentation-local overlap.
- Focused Scaffold/theme/media/SafeArea/scroll-padding/presentation suites:
  **72 passed** at the earlier 25-Scaffold-case revision; the nine subsequently
  added cases are included in the separate final 34-case run above.
- `natively` theme selection + bootstrap: **78 passed** with Theme/ThemeData names.
- Affected widget/application/demo analysis passed; repository format check
  formatted 352 files with 0 changes (existing oracle lint-include resolution
  warning recorded). Architecture: 12 packages, 0 violations. Hygiene: 6 suites,
  0 violations. This is not a claim that the full aggregate gate ran.
- Unchanged Stage 1 native theme/reload/restart evidence is carried forward,
  not rerun. New composition reassembly is checked deterministically. Native
  Scaffold reload/restart, complete work-count assertions and full remaining
  acceptance are not established by these results.

### Actual shared Dart demo and iOS failure

Created [scaffold_demo.dart](../../examples/counter/lib/scaffold_demo.dart), using
only canonical public Dart APIs. Its controls cover the finite Section 9
sequence, including the existing sheet presentation. The installed iOS build
actually launched this entrypoint on iPhone 17 Pro / iOS 26.0,
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`; see the
[run guide](../../examples/counter/README.md#shared-stage-2-scaffold-demo).

External UI test: **1 executed, failed with 4 assertions**. It exercised actual
controls/typing and observed unchanged keyboard geometry; two assertions were
harness problems (keyboard suggestion scroll-view query and duplicate parent/
sheet button labels). Those queries were scoped afterward but have not been
rerun. The two keyboard failures remain independently confirmed, not dismissed
as query failures. Sheet presentation opened; its keyboard/dismissal checkpoint
is unverified.

In-process test-only inspection of the actual Dart-mounted views:
- First invocation executed **0 tests** and is not evidence of a pass.
- First executed observation: **1 test, 2 failures** because the DidShow-only
  notification observer did not receive a frame. No geometry claim follows.
- Corrected observer uses UIKit keyboardWillChangeFrame, matching the existing
  host source: **1 test, 1 failure**. Frame `(0,529,402,345)`, window `402×874`,
  sampled original root bottom inset **345**. This is a represented full-width
  bottom keyboard, not an unrepresented floating/interior obstruction.
- With top content 56 and safe top 62, expected T=118. With represented keyboard
  exclusion K=345, C=529 and residual bottom padding 0, expected bottom label
  y=481..529 (height 48), body y=118..481 (height 363). Observed bottom
  y=792..840 and scroll viewport y=118..792 (height 674): geometry is stale.
- That test retained the exact UITextField, UIScrollView and bottom UILabel
  objects across the theme change, and asserted first responder, text and native
  selection retention. Editor/scroll objects also retained across bar insertion.
  This is narrowly passing identity evidence inside a **failed test**, not a pass
  for resize identity, final-editor visibility or keyboard-hidden range cleanup.

The existing iOS host’s keyboard notification updates the application environment
and its sampler reports 345. `NativelyRouteViewController` republishes its sampled
local metrics from viewDidLayoutSubviews; no corresponding keyboard refresh is
wired there. NavigationPresentationRoot consumes that route environment, so the
approved Dart composition cannot invent the missing refreshed local obstruction.
The public demo, Scaffold and ABI were not changed to work around it.

Android was not launched: the recorded emulator was not running, and the explicit
insufficiency stop condition was reached on the required first iOS target. No
Android Scaffold geometry/object/keyboard evidence is claimed. No settings were
changed by these runs; the in-process diagnostic ends editing in cleanup.

### Admission and next bounded action

Flutter API verified: complete pinned Scaffold constructor/public-member
inventory in Section 3; the implementation exposes only Section 5’s approved
subset. Flutter baseline: **3.47.2 / Dart 3.13.2**, commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
Intentional deviations: generic appBar/bottomNavigationBar and their safe-edge/keyboard
policies; explicit theme token background fallback; existing finite/overflow and
keyboard representation limits; Theme/ThemeData keep the native token contract,
not Material catalogues or default text inheritance.

Do not promote Scaffold in SUPPORTED_SURFACE, mark this slice complete, or start
later work. After narrow native refresh authorization, correct the existing
owner, rerun the failed keyboard and scoped sheet checkpoints, then execute the
same Android demo sequence and remaining designated finite assertions/gates.
Stop only when every applicable Section 9 row has its required independent
proof; a launch/screenshot, zero-test run or retained counter cannot substitute.

The [evidence index and changed-file manifest](phase_15b_evidence/README.md)
separate these changes from preserved Stage 1 work. Root NATE v3 192 bytes, route
NATE v2 176 bytes and mutation ABI v5, SDK/dependencies and production native hosts
remain unchanged from this task’s starting state. No staging, commit or push.

## 12. Authorized continuation — generation, keyboard refresh and manual range

Current status: **BLOCKED for first-slice acceptance**, pending Android sheet
geometry/keyboard/return evidence. Generation delivery and the reported manual
scroll defect are resolved; this is not Stage 2 or Phase 15 completion.
The owner explicitly authorized narrow native corrections, superseding the older
native prohibition only for the recorded failures. Names are `Theme`, `ThemeData`,
`Scaffold.appBar` and `Scaffold.bottomNavigationBar`, without aliases. The complete
pinned constructor/member classifications in Section 3 still apply; names retain
familiar ergonomics while intentional generic-slot deviations remain explicit.

### Delivery and existing owners

The real creation path uses Counter's current platform source as its template.
The existing CLI creation test now compares the complete generated AppDelegate
with that source. Package-cwd and repository-cwd focused runs each passed one
case. The real `bin/natively create phase15_bootstrap_delivery --output /tmp`
command emitted `/tmp/phase15_bootstrap_delivery`; the real generated project's
`build ios --simulator --debug` succeeded. Source and emitted AppDelegate hashes
both equal `d1a63569e412a9a6b4d8eb747dbe155b8bf2b8fce126fe074c4ed10939f4bbd0`.
This proves generation/build delivery, not runtime acceptance of the generated
app. Counter remains the current source of truth; no separate generator or
starter-app redesign was introduced.

Existing abstractions inspected:
- CLI `create`, Counter AppDelegate and the existing generation test.
- iOS keyboard observer, environment sampler, page adapter/route controller,
  transaction eligibility and complete route-metric deduplication.
- UIKit/Android scroll owners, prepared-content limits, temporary reveal range,
  gesture rejection, native clamping, deferred hide cleanup and reverse mapping.
- Dart lazy viewport geometry update, existing native offset events and engine
  mutation acknowledgement; existing focused visibility paths.
- Existing public demo, native inspection and external genuine-input harnesses.

Reason a new abstraction is necessary: **none**. All changes extend these owners.

Ownership analysis:
- Dart owns structural composition, dependencies, prepared content and geometry
  changes; an ordinary native offset sample does not change base content extent.
- Natively owns transport, eligibility, presentation-local measurement publication
  and backed-content range gating through existing owners.
- Native platforms own editor focus/selection, drag/deceleration, legal offsets,
  keyboard notifications, window/container geometry and sheet movement.
- Platform requirement being satisfied: keep measured keyboard obstruction current
  and let a user scroll away and return within the valid native range.
- Why existing ownership was insufficient: iOS keyboard changes did not refresh
  route metrics; both native prepared-content gates excluded valid trailing reveal
  range; Dart could replay the base maximum on an unchanged-extent offset sample.

### Corrected contracts and independent observations

After the existing iOS keyboard owner stores its geometry, it asks the existing
presentation owner to refresh eligible routes, including unchanged bounds and
hide. Each route uses actual container conversion/intersection and existing
metrics deduplication. Closed, retired, wrong-epoch/registry, unattached or
ineligible route sessions are guarded. No per-Scaffold observer, second channel,
new registry, rotation-style synchronous flush or packet change was added.
The mounted root/sheet test proves unchanged root bounds, show/hide, deduplication
and presentation-local keyboard geometry. Eligibility/retirement ownership is
unchanged; the new entry-point guards were source-reviewed, not claimed as a new
native retirement test programme.

The manual failure was **not removal of temporary range**. On iOS, initial reveal
reached offset 521 with extra range 365; away reached 0 and retained that range;
manual return settled at the base maximum 156. After correction return settles
at 521 and the editor is `(0,461,402,48)`, above keyboard top 529. Extra range
remains 365 while needed, then becomes zero on hide. Exact editor/scroll objects,
focus, text `manual` and selection 6/6 are retained. Genuine external drags and
settled native samples are separate evidence; elastic visibility is not a pass.

The prepared-content gates now admit extra range only when the corresponding
physical tail is already backed. Partially prepared content remains gated;
reverse logical coordinates shift with effective native extent. Dart's existing
lazy owner clamps to a changed base extent only when that extent actually changes;
unchanged-extent native samples retain the native offset without emitting a replay.
Gesture rejection remains one-shot reveal cancellation, not range cancellation.

On the owner-selected Pixel 10 Pro/API 37 (`emulator-5554`, density 3), the real
full keyboard occupies 1008 physical pixels (336 logical). Base content is 968,
viewport height 772, normal maximum 196, extra range 308. Before: reveal 504 →
away 0 → settled return 196, with extra 308 retained. After: 504 → 0 → **504**;
field `[0,1644][1280,1788]` is above keyboard top 1848. Native references, focus,
text and selection 6/6 survive; the user stays away for the explicit settled
interval. Hide removes extra range; normal geometry restoration follows. An earlier
independent Pixel 9 Pro/API 36 run also failed return at its base maximum, using
a smaller represented IME region; it is not full-keyboard acceptance on that SDK.

The full Android sequence additionally measured resize=false viewport
`[0,396][1280,2712]` with bottom content ending at 2856, and resize=true viewport
`[0,396][1280,1704]` with bottom content ending at keyboard top 1848. Resize=true
final reveal is 532 with **zero** extra range. Theme change retains actual editor
and scroll objects, focus, text `retained`, selection 8/8 and the already-visible
editor's offset. These assertions occurred inside a later failed full test;
only the focused manual sequence is an overall Android passing test so far.

UIKit may legitimately expand a sheet when an editor receives focus. The iOS
check uses its actual post-keyboard container `(0,62,402,812)`, rather than freezing
its earlier height or substituting root size. Keyboard `(0,529,402,345)` intersects
that container by 345; measured viewport `(0,118,402,363)` and bottom slot end at
529. Sheet text/selection and retained parent state pass the actual public demo.

### Android sheet checkpoint: bounded unresolved evidence

The settled public Android sheet reported route rectangle
`[0,720][1280,3576]` in window `[0,0][1280,2856]`: a full-height native route
translated downward by the existing Material sheet owner. With no keyboard,
actual top content is `[0,720][1280,888]`, body `[0,888][1280,3360]` and bottom
content `[0,3360][1280,3504]`. The bottom content lies below the visible window.
These are measured native rectangles, not a passing smaller-sheet checkpoint.

Two earlier full-test failures were harness assumptions: comparing the raw sheet
height against its parent before keyboard expansion, and treating the distance
from window bottom to route bottom (792) as persistent safe padding. The correct
independent bottom safe-region intersection is 72, not 792. The harness now
intersects actual route/window/bar/IME rectangles separately. It retains the
keyboard-visible window-fit and smaller measured viewport requirements; they
were not weakened to accept root-sized or clipped-away content.

The first corrected-intersection invocation stalled during root manual input;
its partial log has no final verdict. A reconnect retry executed one test and
failed during Activity launch after the 45-second timeout, before sheet geometry
was measured. One final retry after restarting the app also executed one test
and failed at the same launch timeout (47.663 seconds overall). The owner's
subsequent screenshot shows the public demo followed by an Android ANR dialog.
The [focused responsiveness follow-up](phase_15b_evidence/continuation/android_anr.md)
records a 15,083 ms native focus delivery timeout, substantial scheduler
contention, and repeated emulator UWB service crashes. Exclusive cause remains
unclassified; no sheet defect or ANR correction is claimed. Neither establishes
a keyboard source defect or sheet correction.
The recorded geometry raises the raw-container versus visible-presentation
viewport question. Material owns sheet translation; no production change to
sheet allocation, navigation, dialog soft-input policy or environment sourcing
has been made. Resolve that boundary before extending the authorized narrow
keyboard/range correction. No ABI amendment is proposed on this evidence.

### Exact executed evidence and remaining stop

Durable logs, summaries, samples and focused movies are in the linked
[evidence continuation](phase_15b_evidence/continuation/README.md). Failed, zero-test
and harness-only failures remain separate; counts below are not additive totals.

| Layer / exact selection | Final executed outcome |
|---|---|
| CLI `create_test.dart`, paths-with-spaces case, package and root cwd | 1 passed per invocation; emitted-controller equality. |
| Widgets: list/grid/separated geometry/hot-reload position/Scaffold visibility/scroll files | 66 passed, including unchanged-extent native offset regression. |
| Widgets: `scaffold_test.dart` + `scaffold_visibility_test.dart` | 40 passed; includes independent colour-only no-measure/no-frame work count and composition reassembly. |
| UIKit `testKeyboardRangeRemainsReachableInsideFullyPreparedLazyContent` + inspection companion | 2 passed after focused before failure. |
| UIKit `testScaffoldManualInputMountedInspection` + external `testNativelyScaffoldManualReturn` | 1 passed each; real input, settled return, exact native identity/selection and hide cleanup. |
| External UIKit `testNativelyScaffoldDemo` | 1 passed; full public root/sheet sequence. |
| UIKit `testScaffoldDemoMountedKeyboardGeometryAndIdentity` | 1 passed; actual root/sheet geometry, hide/deduplication, editing and retained parent. |
| UIKit `testThemeDemoRotationGeometryAndIdentity` | 1 passed after shared iOS changes; four existing light/dark rotations. Public theme demo unchanged. |
| Non-UIKit iOS stub focused ensure-visible / user-cancel / reverse-RTL | 3 passed; separate from genuine UIKit evidence. Initial bad filter executed zero tests. |
| Android Robolectric existing ensure-visible/range test | 1 failed before correction, 1 passed after; fully backed, partial and reverse ranges plus hide cleanup. |
| Android Robolectric active-touch rejection / no reveal replay / reverse-RTL mapping | 3 passed. |
| Pixel 10 Pro/API 37 public manual sequence | 1 failed before, 1 passed after; actual full keyboard and genuine native drags. |
| Pixel 10 Pro/API 37 full public sequence | Root checkpoints measured; sheet acceptance incomplete. Preserve failed and interrupted attempts in the evidence index. |
| Analysis / format / architecture / hygiene | No analysis issues; 352 files/0 formatting changes; 12 packages/0 architecture violations; 6 suites/0 hygiene violations. Existing oracle include warning retained. Kotlin harness and affected native source compiled. |

Carried-forward evidence in Section 11 remains valid for unchanged inset/media
arithmetic, single-child visibility, bootstrap reset, navigation media boundaries
and Stage 1 reload/restart ownership. No completed Phase 14/15A programme was run.
No physical-device or cross-SDK acceptance claim is made.

The finite stop is: complete Android's actual sheet-local measured geometry,
keyboard, exact editing/identity and retained-parent return checkpoint; resolve
any demonstrated out-of-scope native sheet viewport allocation issue with owner
approval before production changes. Do not replace this with a fixture, remove
its assertions, use root dimensions as a fallback, or promote Scaffold on the
strength of passing root assertions inside a failed full test. Then update only
the experimental six-parameter first-slice surface. Later chrome/overlays/body
extension/Stage 3 and configurable native sheet behaviour remain deferred.

Root NATE v3 remains 192 bytes, route NATE v2 remains 176 bytes and mutation ABI
v5 is unchanged from the continuation snapshot. Dependencies, SDK constraints,
router/navigation protocols and identity rules remain unchanged. Nothing was
staged, committed or pushed. The linked continuation changed-file manifest
compares this continuation against its own baseline and preserves the older
slice manifest/history.

Flutter API verified: complete pinned Scaffold constructor/member inventory in
Section 3, with active field names rechecked against upstream source.
Flutter baseline: **3.47.2 / Dart 3.13.2**, commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
Intentional deviations: generic `Widget? appBar` versus PreferredSizeWidget;
existing generic bottomNavigationBar keyboard placement; no Material/native bar
or extra ScaffoldState/member semantics admitted. Names do not redefine mapping.

## 13. Bounded Android responsiveness and final sheet continuation

**First-slice acceptance remains BLOCKED.** The
[bounded Android record](phase_15b_evidence/continuation/android_final/README.md)
contains exact native samples, logs, all three failed verdicts and its own
changed-file manifest. Sections 11–12 and their completed evidence remain intact;
none of the completed Stage 1, iOS, Dart or Android manual programmes was rerun.

### Responsive target and ANR finding

The initial Pixel 10 Pro/API 37 check reported boot complete, but substantial
system load and repeated UWB HAL aborts persisted with Counter absent. The
authorized existing Pixel 9 Pro/API 36 was independently verified as
`emulator-5556`, 1280×2856 at DPR 3, with keyboard setting unchanged. The actual
`lib/scaffold_demo.dart` was launched through Natively CLI and ordinary controls,
scroll-away/return, focus, typing and genuine Gboard show/hide were responsive
before instrumentation. No ANR reproduced in captured normal or selected-test
logs. This does not diagnose or permanently fix the historical 15,083 ms ANR;
no exclusive emulator/framework cause or responsiveness correction is claimed.

### Actual public-sheet verdict and classification

Only `CounterAcceptanceTest#scaffoldPublicDemoMountedInspection` was executed.
Three invocations each executed **1 test, 1 failure** (31.233, 32.877 and 47.521
seconds). Three affected test-APK builds succeeded; build success is compilation
evidence. The first failure exposed the remaining incorrect raw-sheet-height
comparison in the harness. It now measures the native visible region separately,
retains raw geometry/overlap assertions, and requires the bottom slot to be above
the actual keyboard. The final run collects hide and return before issuing its
aggregate failing geometry verdict; assertions were not removed to obtain a pass.

The actual collapsed Material sheet's raw route is
`[0,720][1280,3576]`; window/dialog root are `[0,0][1280,2856]`, and native visible
route is `[0,720][1280,2856]`. Its off-window raw tail is legitimate native
collapsed positioning, not by itself a sheet defect. Genuine keyboard top is
1848, height 1008. Independent route intersection is
`min(3576,2856) − max(720,1848) = 1008`, matching 336 logical local inset.

Two observed integration failures remain:

1. Keyboard-shown body is y=888..2424 and bottom slot y=2424..2568. Raw arithmetic
   subtracts the measured 1008 overlap from raw bottom 3576, but the bottom slot
   ends **720 pixels below keyboard top 1848**. It violates the visible,
   unobscured bottom-slot placement requirement. This is a presentation viewport
   mapping deficiency, not evidence that Material should be forced to expand.
2. After hide, actual/local sampled IME is zero while body/slot remain at those
   keyboard frames beyond the existing harness's 15-second semantic completion
   deadline. Independently calculated raw hidden body/slot ends are 3360/3504
   (72 physical safe-bottom intersection). Stale post-hide environment/layout
   propagation is demonstrated; the exact missing dispatch/commit is not yet
   isolated. No speculative callback or navigation fix is approved by this result.

Passing assertions **within that failed final test** establish fully visible
focused editor y=1620..1764, exact retained sheet editor/scroll/bar objects,
text `sheet`, selection 5/5 and focus. Hide reports extra range zero with editing
objects retained. This resized sheet produced no nonzero extension, so it does
not independently prove extension removal; accepted root manual evidence remains
the unchanged range-owner proof. Native dismissal retains exact parent views,
count 1/dark, `manual`/`retained` editing text and selection 8/8. Increment after
return changes count to 2/dark. These do not complete the failed geometry row.

### Existing owners, required decision and finite stop

Existing abstractions inspected: `NativelySheetFragment` (public Material
behavior/dialog), `NativelyRouteFragment` (actual container bounds and pre-draw
metrics), `NativelyAndroidHost.sampleEnvironment` (local intersections and root
inset source), `NativelyViewGroup` (root callbacks), Dart Scaffold composition
and the existing public-demo acceptance harness. Reason a new abstraction is
necessary: **none established**.

Ownership analysis: Dart owns configuration and structural layout; Natively owns
measured presentation media, local obstruction mapping, invalidation and control
identity; Android owns IME/editing/clipping, and Material owns sheet positioning,
motion and dismissal. Raw route size plus an intersected IME height cannot locate
the promised bottom slot at the visible keyboard boundary for this translated
container. Existing owners remain the required implementation path.

**Owner decision required:** authorize the narrow effective presentation viewport
contract for clipped Android sheets, including coordinate origin and residual
inset mapping, through the existing route/environment owners. Accepted ADR-0023
uses actual container bounds; Section 12 stops before changing native viewport
allocation outside the approved keyboard/range correction. Clarify or amend that
mapping before production changes if the normative contract changes. No ABI
amendment is demonstrated: existing route dimensions/insets can express an
approved mapping. Do not add the off-window tail to keyboard height, introduce a
second environment channel, use root-size fallback, force expansion or conceal
the failure in application/Scaffold code.

After explicit owner approval, resolve that mapping and the demonstrated
post-hide delivery through their existing owners, then rerun this same finite
public-sheet sequence and only affected regressions. Require one **overall
passing verdict** covering visible slot geometry, local keyboard, completed hide
layout, exact identity/editing, applicable range cleanup and interactive parent
return. Stop on a further ownership/ADR conflict; do not repeat unrelated accepted
programmes. Historical ANR attribution remains an explicitly unresolved limitation.

No production source, exports, native host, ABI, dependencies, SDK requirements or
supported-surface classifications changed in this bounded follow-up. Root NATE
v3/192 bytes, route v2/176 bytes and mutation v5 remain unchanged. The existing
Android test harness and documentation/evidence alone changed; the public demo
was restored through CLI and left running on API 36. No staging, commit, push or
later-stage work occurred. Scaffold remains experimental and unpromoted.

Flutter API verified: existing complete Section 3 inventory; no new public
constructor/member or compatibility promise. Flutter baseline: **3.47.2 / Dart
3.13.2**. Intentional deviations: existing generic appBar/bottomNavigationBar and
approved safe-edge/keyboard policy retained; Theme/ThemeData naming unchanged.

## 14. Approved Android clipped viewport correction

**The approved first Scaffold slice is COMPLETE and experimental.** The owner
explicitly approved this narrow Android presentation clarification before code;
[ADR-0023](../adr/0023-native-navigation-and-routing.md#android-clipped-content-viewport-clarification--owner-approved-2026-10-09)
was amended first. This closes the two Section 13 integration failures.
All Stage 2, Phase 15 and Stage 3 are not complete.

### Confirmed causes and existing-owner corrections

The raw route dimensions entered Dart constraints in
`NativelyRouteFragment.publishMetrics → NativelyAndroidHost.sampleEnvironment →
route NATE v2 → NavigationPresentationRoot`. The last owner constrains its
subtree using the reported size. Sampling the raw height therefore admitted the
720-pixel off-window tail into structural layout. Scaffold's existing arithmetic
was operating on the wrong presentation viewport.

The route now uses Android's
[View.getGlobalVisibleRect(Rect, Point)](https://developer.android.com/reference/android/view/View#getGlobalVisibleRect(android.graphics.Rect,%20android.graphics.Point))
for actual ancestor clipping in root-view coordinates, intersects the containing
window root, subtracts the returned raw-view origin, and bounds the result to
the raw route. Positive visible width/height feed the existing metric packet.
The raw-local left/top remain native coordinate information:
`NativelyViewGroup.presentationContentOrigin` offsets the existing content-root
frame application and layout. Canonical Dart frame parameters remain unchanged.
Origin changes also participate in deduplication even when the environment's
size/insets are equal. Fully clipped/unmeasured routes publish no guessed
metrics and cannot qualify as content-ready or begin entry.

`sampleEnvironment(view, contentViewport)` intersects each existing system,
gesture and IME edge region with that effective rectangle once; clipping itself
adds no IME inset. The application cache remains valid for its own window.
A separate dialog samples its own `rootWindowInsets`, instead of being superseded
by cached application-window insets. A focused regression independently reproduces
that existing source mismatch. It is not asserted to be the sole historical
post-hide cause: Section 13 already recorded a zero sampled IME.

The confirmed stale-layout connection is `beforeDraw`'s `released` early return.
Metrics were published after settlement, but the existing
`__natively_runtime_frame__` pending-work hook was below that return. A focused
test reproduces changed IME metrics with no hook call. The hook now runs after
changed metrics dispatch unwinds, before the released-route return; preparation
retains its existing service path. Unchanged settled metrics do not invoke it.
The existing bootstrap hook consumes pending work, the Navigator accepts later
metrics for the live presentation, its existing environment invalidation
rebuilds/relayouts Scaffold, and ordinary frame mutations update the same views.
No route-specific traversal, scheduler or nested mutation flush is added.

Existing abstractions inspected:
- NativelySheetFragment / Material BottomSheetBehavior; NativelyRouteFragment,
  its measurement eligibility, generation deduplication and pre-draw lifecycle.
- NativelyAndroidHost environment sampling/window source; NativelyViewGroup
  canonical child frame application and layout.
- Bootstrap pending runtime work, navigation metric consumption,
  NavigationPresentationRoot, Scaffold, native scroll and native editors.

Reason a new abstraction is necessary: **none**. Three existing Android owners
are extended; the sheet adapter, Dart owners and wire encoders are unchanged.

Ownership analysis:
- Dart owns structural layout, inherited media, application state and canonical frames.
- Natively owns effective viewport measurement, coordinate conversion,
  environment publication and compatible identity through the existing pipeline.
- Native platform owns the raw sheet container, collapsed/expanded state,
  movement, gestures, animation/dismissal, IME, editing and scrolling.
- Platform requirement being satisfied: legitimate translated/clipped Material
  containers and independent dialog-window insets.
- Why existing ownership is insufficient: owners were appropriate; raw sampling
  and the released-route flush placement were incomplete mappings.

### Independent native evidence and geometry

The actual `example/counter/lib/scaffold_demo.dart` was rebuilt/installed through
Natively CLI on verified Pixel 9 Pro/API 36, `emulator-5556`, 1280×2856, DPR 3.
Only `CounterAcceptanceTest#scaffoldPublicDemoMountedInspection` was selected.
The final execution is **1 test, 0 failures, 33.597 seconds overall**. Its
individual semantic deadline remains 15 seconds.

| Physical y-coordinates | Section 13 before | Final passing execution |
|---|---|---|
| Raw Material route | 720..3576 | 720..3576; collapsed state 4 retained |
| Effective content viewport | Raw 2856-high constraints | 720..2856, height 2136; actual content root matches |
| Keyboard / local obstruction | top 1848, height 1008 | top 1848, height 1008 / 336 logical |
| appBar content | 720..888 | 720..888 |
| Body, keyboard shown | 888..2424 | 888..1704 |
| bottomNavigationBar, keyboard shown | 2424..2568 | 1704..1848 |
| Body after hide | Stale 888..2424 beyond deadline | 888..2640 |
| bottomNavigationBar after hide | Stale 2424..2568 | 2640..2784; 72-pixel safe region retained |

Expected frames are independently calculated from actual native visible
rectangles, containing-window bounds and system/IME regions; no production helper
produces expected geometry. The harness additionally verifies actual content-root
placement. Full Gboard screenshots prove this was the docked keyboard, rather than
the compact hardware-keyboard toolbar in the owner's recording.

The final test retains exact sheet editor, scroll, appBar and bottom slot objects;
`sheet` text, selection 5/5 and focus survive genuine native Back keyboard hide.
The focused editor is fully visible at y=1500..1644 above keyboard top 1848.
Sheet extra range is zero before/after hide; unchanged root manual evidence
proves cleanup of nonzero extension. Dismissal returns the exact parent views,
`manual`/`retained` text, selection 8/8 and count 1/dark; Increment yields 2/dark.

There were **two** current native test executions: the first failed in 32.907
seconds on an added post-hide focus assertion, despite corrected shown/hidden
geometry. That attempt used Enter/Done, which invokes the existing default
editing-completion unfocus contract. The second uses native Back to dismiss IME
without submission and keeps the stronger focus assertion. No assertion or
deadline was removed or weakened. Earlier failed verdicts are preserved, not
counted as acceptance.

### Finite regression results, audit and stopping condition

The affected final unit selection is **7 passed / 0 failed / 0 skipped**:
five NativelyRouteFragment tests plus the containing-window inset and unchanged
application-root sampling tests. Independent expectations cover unclipped and
translated clipped rectangles, top/bottom ancestor clipping, same-size origin
change, fully clipped eligibility, IME show/hide, settled flush/deduplication,
generation/lifecycle protections and canonical-frame identity. Nine unit
invocations are retained: initial raw-height/window-source failures, fixture
attachment/display corrections, the isolated flush failure, an existing
unmeasured-parent fixture correction, and the final passing selection. Full
counts and logs are in the [focused evidence](phase_15b_evidence/continuation/android_viewport/README.md).

Accepted Stage 1, iOS, Dart Scaffold/visibility, manual scrolling, generation,
rotation and earlier architecture gates from Sections 11–12 were reused. No
completed programme was rerun. Current native source and selected instrumentation
compiled; mutation v5, root NATE v3/192 and route NATE v2/176 remain unchanged.

Flutter API verified: the complete Section 3 constructor/public-member inventory
was rechecked against the pinned source before surface promotion, including all
28 constructor entries. The approved six entries are key, body, appBar,
bottomNavigationBar, backgroundColor and resizeToAvoidBottomInset; every omitted
member retains its existing deferred/not-admitted classification.
Flutter baseline: **3.47.2 / Dart 3.13.2**, commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`, source blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.
Intentional deviations: generic Widget appBar, stateless composition without
ScaffoldState helpers, the approved above-keyboard generic bottom slot, existing
native/token defaults; no Material/native-bar semantics or new parameters.

The finite first-slice acceptance conditions are satisfied by the final overall
native pass plus retained independent earlier evidence. The six-entry constructor
is now recorded as experimental in SUPPORTED_SURFACE. Stop here: native chrome,
overlays, body extension, configurable sheet behaviour and Stage 3 remain deferred
or not admitted as individually audited. No cross-SDK or physical-device acceptance
is claimed. Continuous interactive sheet-drag geometry is protected by native
ownership and deterministic origin/lifecycle coverage, not a new exhaustive
gesture programme.

The historical API 37 ANR remains separately unresolved; no permanent fix or
exclusive cause is claimed from this responsive API 36 run. No new ANR appeared
in the captured current test interval. SDK/dependencies, SheetFragment, navigation
transactions, back/retirement rules and public production APIs were not changed.
Three production files changed: NativelyAndroidHost.kt, NativelyRouteFragment.kt
and NativelyViewGroup.kt. Documentation, two existing unit files and the selected
instrumentation file also changed. The [current manifest](phase_15b_evidence/continuation/android_viewport/changed_files.json)
compares against this task's starting snapshot and preserves older manifests.
Nothing was staged, committed, pushed, reset or discarded.
## 15. Owner-approved generic bottom-spacing revision — 2026-10-10

The [focused correction and acceptance](phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10)
supersedes this record's original implicit bottom/side SafeArea contract and
bottom-child media rows. The generic bottom child now receives
`Q.removePadding(removeTop: true)`, retains bottom/side media and contributes only
its actual measured height D. Caller-supplied SafeArea contributes once.
The body still removes its bottom media edge based on slot presence. Above-IME
placement, appBar handling, resize behaviour and visibility/navigation ownership
are unchanged. Old tables, screenshots and tests/results remain historical
observations of the preceding composition, not current bare-slot expectations.
Focused replacement evidence passes without rerunning the completed first-slice
programme. Scaffold stays experimental; keyboard motion and 15E are unapproved.

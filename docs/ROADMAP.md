# Roadmap

The roadmap is ordered by architectural risk, not by demo attractiveness.

## Phase 0: Constitution

**Status: COMPLETE**

Deliver:

- repository structure
- AGENTS rules
- architecture docs
- ADR system
- dependency checks
- linting
- test harness
- canonical verification pipeline
- toolchain reproducibility rules
- repository hygiene and Phase 0 boundary enforcement
- Flutter compatibility conformance harness

Exit criteria:

- a new contributor can identify ownership without reading implementation code
- package dependency boundaries are machine-enforced
- repository hygiene rules are machine-enforced
- canonical Dart CI is pinned and reproducible
- minimum supported Dart SDK is tested independently
- Phase -1 runtime provenance remains pinned and isolated
- full Phase 0 verification pipeline passes

## Phase 1: Framework lifecycle

**Status: COMPLETE**

Implement:

- Widget
- Element
- StatelessWidget
- StatefulWidget
- State
- BuildContext
- keys
- dirty state / dirty flag semantics
- mark-needs-build style behaviour
- framework scheduling contract/interface
- deterministic in-memory scheduling mechanism required to test lifecycle behaviour
- lifecycle transitions
- element update compatibility rules

Ownership boundary:

`natively_framework` (Phase 1) owns:

- dirty state / dirty flag semantics
- mark-needs-build style behaviour
- framework scheduling contract/interface
- deterministic in-memory scheduling mechanism required to test lifecycle behaviour
- lifecycle and rebuild semantics

`natively_engine` (Phase 3) owns:

- production dirty-element queue
- production framework execution/flush loop
- coordination between reconciliation, layout, native diffing, and mutation commits

Phase 1 proves counter-style rebuilds, setState-like invalidation semantics, deterministic rebuilds, lifecycle ordering, State preservation/disposal, and keyed movement entirely in memory.

Phase 1 must NOT pull forward:

- production engine scheduling
- native rendering
- MutationBatch production pipeline
- FFI transport
- layout
- UIKit/Android host behaviour

Exit criteria:

- counter-style rebuild works entirely in memory
- compatible updates preserve State
- incompatible updates dispose correctly
- keyed child movement is tested
- dirty elements rebuild deterministically
- lifecycle ordering is covered by tests
- no layout, native rendering, FFI transport, or platform host implementation is introduced

## Phase 2: Layout kernel

**Status: COMPLETE**

Compatibility note: Phase completion records the architectural/layout milestone.
The public Phase 2 compatibility surface remains `experimental` in
`docs/SUPPORTED_SURFACE.md` until reproducible Flutter-oracle provenance is
retained for promotion to `supported`.

Implement:

- Size
- Offset
- Rect
- BoxConstraints
- LayoutNode
- parent data
- invalidation
- fake intrinsic measurement service

Then:

- SizedBox
- Padding
- Align
- Center

Layout model remains:

```text
Constraints go down.
Sizes go up.
Parents set positions.
```

Exit criteria:

- property/invariant suite passes
- Flutter conformance fixtures exist for supported primitives
- layout is deterministic and independent of native layout engines
- no Yoga dependency
- native platforms do not own structural layout semantics

## Phase 3: Native model and mutation engine

**Status: COMPLETE**

Implement:

- NativeNodeId
- native logical descriptors
- property model
- event model
- production dirty-element queue
- production framework execution/flush loop
- coordination between reconciliation, layout, native diffing, and mutation commits
- diffing
- mutation batch
- in-memory fake host

Exit criteria:

- property updates do not recreate controls unnecessarily
- stable native identities are preserved across compatible updates
- structural changes produce deterministic mutation batches
- event descriptors are platform-neutral
- transport is not yet required

## Pre-Phase-4: Performance Architecture Gate

**Status: COMPLETE**

This gate hardens Natively's platform-neutral update pipeline against known performance scaling traps before native host integration.

Central invariant:

> The cost of an update should scale primarily with what changed, not with the total size of the application tree.

Deliver:

- canonical performance architecture specification (`docs/PERFORMANCE_ARCHITECTURE.md`)
- permanent `PERF-001` through `PERF-010` risk register
- scalable framework dirty scheduling without repeated whole-queue selection
- scalable `LayoutOwner` dirty scheduling without repeated whole-queue selection
- precise platform-neutral native changes (`NativeChangeSet`)
- immutable native snapshots with persistent-map/node/collection reuse for local updates
- incremental native materialisation capability while retaining full-materialiser compatibility
- incremental native diff path that avoids total-tree traversal for precise local property/frame/event updates
- non-quadratic changed-parent sibling reorder derivation
- canonical full diff retained as correctness oracle/fallback
- deterministic full-vs-incremental mutation equivalence tests
- phase-specific invalidation seam and O(1)-with-respect-to-tree clean flush when the materialiser can prove no native work is pending
- virtual layout-only native-tree flattening requirement
- future batch-oriented typed native transport contract; production JSON render transport prohibited
- future text measurement caching/batching requirement
- future large-list virtualisation requirement
- deterministic performance invariant tests with no wall-clock pass/fail thresholds
- benchmark suite for dirty Element scheduling, dirty LayoutNode scheduling, snapshot updates, and diffing across representative large trees

Exit criteria:

- production Element and LayoutNode dirty scheduling have no repeated full-list shallowest-node selection
- canonical performance architecture document and permanent risk register exist
- precise native change tracking seam exists
- local native property/frame/event updates can avoid total-tree native diff work when precise metadata is supplied
- snapshot local updates do not clone the complete native node map
- changed-parent sibling reorder derivation avoids repeated linear list removal/insertion
- full diff remains available as correctness oracle/fallback
- full-vs-incremental mutation equivalence is covered by deterministic tests
- virtual/layout-only nodes remain native-view-free
- clean invalidation-aware engine passes can skip materialisation/diff
- future host transport is explicitly batch-oriented and production JSON is prohibited
- text measurement caching/batching and large-list virtualisation requirements are documented
- benchmark harness measures snapshot-update cost separately from diff cost
- all existing Phase 0–3 behaviour continues to pass local verification

## Phase 4: iOS vertical slice

**Status: COMPLETED**

Implement:

- runtime adapter
- bootstrap/host-ready lifecycle
- stable C ABI
- UIKit host
- Text
- Button
- event callback
- Dart-owned geometry application
- reuse supported Phase 2 layout primitives
- test-only deterministic vertical composition fixture

Do not implement public Flex/Column semantics in this phase.

The vertical counter fixture may arrange controls using deterministic Dart-owned geometry without introducing the Phase 7 Flex API early.

Text sizing in this phase must use:

- explicit geometry, or
- the Phase 2 fake measurement abstraction where appropriate

Do not introduce production character-width heuristics or production native intrinsic text measurement before Phase 6.

Canonical app:

```text
Counter
```

Exit criteria:

- native UIButton event updates Dart State
- same UILabel identity persists through compatible updates
- geometry comes from Dart layout
- UIKit tree verified by integration test
- native callback reentrancy follows the documented event/flush model
- runtime startup readiness is explicit
- no UIKit Auto Layout or native stack-layout system owns Natively structural layout

## Phase 5: Android vertical slice

**Status: COMPLETED**

Implement equivalent Android host through:

```text
Dart FFI
→ C/C++
→ JNI
→ Kotlin/Java
→ Android Views
```

Use the same logical fixture and Dart-owned geometry semantics as iOS.

As in Phase 4, Text must use explicit geometry or the fake measurement abstraction until Phase 6.

Exit criteria:

- [x] same semantic fixture passes on Android (`test/native_integration/android_counter_vertical_slice_test.dart`)
- [x] native Button event updates Dart State (verified via `NativelyAndroidHostTest` and Dart integration test)
- [x] stable TextView identity persists through compatible updates (verified via `NativelyAndroidHostTest.testStableTextViewIdentityAcrossUpdates`)
- [x] density conversion tested (`NativelyDensityTest` across densities 1.0f - 4.0f)
- [x] JNI threading tested (`NativelyAndroidHostTest.testUiThreadingEnforcement` rejecting off-thread mutations with code -14)
- [x] startup readiness tested (`NativelyAndroidHostTest.testStartupReadiness` rejecting mutations prior to root view attachment with code -19)
- [x] Android native layout systems do not own Natively structural layout (`NativelyViewGroup` positions children via Dart-computed coordinates)
- [x] existing phases remain green (`./tool/verify.sh` passes completely)

## Pre-Phase-6: Cross-platform Bootstrap & Distribution Gate

**Status: COMPLETE**

See `docs/reports/pre_phase_6_repair_evidence.md` for executed commands, native
acceptance evidence and limitations. The former completion claim is superseded.
The generated Counter remains experimental; public release and general viewport
support are not established by this gate.

### Goal

Turn the Phase 4/5 runtime bootstrap into a developer-facing framework experience.

Application developers should be able to create, run, and build a Natively app without knowing about the internal FFI wiring, runtime session setup, native root mounting, or Flutter Zero installation.

The target entry point is:

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const MyApp());
}
```

### Public bootstrap API

Introduce the canonical public application bootstrap:

```dart
void runApp(Widget app)
```

`runApp()` must own or initialise the internal runtime components required to mount and execute a Natively application.

Application code must not be responsible for manually creating or wiring:

- `RuntimeSession`
- `NativeControlRoot`
- engine instances
- layout/runtime ownership
- FFI event bridges
- native host connections
- content-root mounting
- platform-specific bootstrap objects

The application entry point should remain platform-neutral.

### Cross-platform bootstrap

The same public bootstrap model must work for both:

- iOS
- Android

Platform-specific startup behaviour must remain behind the Natively runtime boundary.

Conceptually:

```text
runApp(widget)
    ↓
Natively runtime bootstrap
    ↓
framework scheduler
    ↓
element tree
    ↓
layout ownership
    ↓
native model
    ↓
engine
    ↓
platform transport
    ├── iOS host
    └── Android host
```

No platform-specific setup should appear in application code.

### Flutter Zero provisioning

Application developers must NOT be required to:

- install Flutter Zero manually
- clone the Flutter Zero repository
- configure `FLUTTER_ROOT`
- select the correct Flutter Zero revision
- keep their local Flutter Zero checkout synchronized with Natively

Natively must own the exact runtime/toolchain version it depends on.

The preferred distribution model is:

```text
Natively CLI
    ↓
resolve required runtime version
    ↓
check local Natively runtime cache
    ↓
download exact pinned runtime/toolchain if missing
    ↓
verify it
    ↓
cache it locally
    ↓
use it for create/run/build
```

Example cache layout:

```text
~/.natively/
└── runtimes/
    └── <runtime-version>/
        ├── flutter-zero/
        ├── engine/
        └── metadata/
```

The runtime/toolchain is a Natively implementation detail.

Users should not need to know where Flutter Zero is installed or even that Natively currently uses it internally.

### Version pinning

Each Natively release must identify the exact compatible runtime/toolchain revision.

The CLI must never silently use an arbitrary Flutter Zero checkout from the user's machine.

Runtime resolution should be deterministic:

```text
Natively version
    ↓
runtime manifest
    ↓
exact Flutter Zero revision
    ↓
exact compatible engine/toolchain artifacts
```

A future runtime manifest may resemble:

```text
Natively 0.x.y
Flutter Zero revision: <exact commit>
Engine revision: <exact revision>
Dart version: <exact compatible version>
```

### CLI surface

The gate should establish the initial canonical CLI workflow:

```bash
natively create my_app
cd my_app
natively run
natively build
```

#### `natively create`

Creates a new Natively application using the supported project structure.

It must not require users to manually configure Flutter Zero paths.

#### `natively run`

Ensures the pinned runtime is available, provisions it if necessary, then builds and launches the application on the selected platform/device.

Example first-run behaviour:

```text
$ natively run

Checking Natively runtime...
Runtime 0.x.y not found locally.
Downloading pinned runtime...
Verifying runtime...
Runtime ready.

Launching application...
```

Subsequent runs should use the cached runtime.

#### `natively build`

Builds distributable platform artifacts using the pinned Natively-managed runtime/toolchain.

The application must not depend on a globally installed Flutter Zero checkout.

### Build-time vs application runtime

Flutter Zero/toolchain distribution must remain separate from the final application package.

Conceptually:

```text
Developer machine
────────────────────────────
Natively CLI
Pinned Flutter Zero/toolchain
Compiler/build infrastructure
Cached under ~/.natively/


Built application
────────────────────────────
Compiled Dart application
Natively runtime components
Natively native host
Required engine/runtime binaries
Platform application bundle
```

The full Flutter Zero SDK should not simply be copied into every generated application.

Only the runtime components required by the built application should ship in the final app bundle.

### Package ecosystem boundary

The project-local `natively_sdk/` source snapshot used by apps created with
`natively create` is an intentional pre-release distribution mechanism for this
gate.

It does **not** establish the final third-party package/plugin ecosystem.

Pre-Phase-6 does not freeze:

- public third-party package dependency/versioning policy
- native plugin discovery or auto-registration
- native plugin build integration
- a public plugin registrar
- third-party native-view registration
- plugin lifecycle APIs
- plugin ABI/version compatibility rules
- final Natively package publication/distribution

Dart-only third-party packages should ultimately depend on the public
`package:natively` surface rather than internal engine, runtime, FFI, native-host,
or Flutter Zero implementation packages.

The final package and native-plugin model is defined by the architectural
direction in `docs/PACKAGE_ECOSYSTEM.md` and is admitted in Phase 17.

### Acceptance criteria

This gate is complete when:

- [x] `void main() => runApp(const MyApp());` is the canonical entry point.
- [x] iOS and Android use the same public bootstrap API.
- [x] Application code performs no direct FFI setup.
- [x] Application code does not manually create `NativeControlRoot`.
- [x] Application code does not manually create or wire `RuntimeSession`.
- [x] Platform root mounting is internal.
- [x] Native event bridge setup is internal.
- [x] No user-managed `FLUTTER_ROOT` is required.
- [x] No separately installed Flutter Zero checkout is required.
- [x] Natively pins its required Flutter Zero/runtime revision.
- [x] The Natively CLI automatically downloads the pinned runtime/toolchain when absent.
- [x] Downloaded runtimes are cached locally and reused.
- [x] Runtime downloads are verified before use.
- [x] `natively create` works.
- [x] `natively run` works.
- [x] `natively build` works.
- [x] The canonical Counter example can use the public bootstrap rather than Phase 4/5 manual runtime wiring.
- [x] Phase -1 spike remains isolated and is not involved in application distribution.

Additional repair acceptance:

- [x] Bootstrap failure rollback and pre-side-effect thread checks have regressions.
- [x] Generated projects resolve dependencies and build outside the monorepo.
- [x] Real generated Android instrumentation and iOS XCTest passed locally.
- [x] Cold managed provisioning and identity/completeness validation passed locally.
- [x] Failed generation activation retains the prior runtime; legacy migration limits are documented.
- [x] Updated GitHub platform CI executed remotely.

### Out of scope

This gate does not require:

- native text measurement
- public Flex/Row/Column
- Flexible/Expanded
- Stack

Those remain subsequent roadmap phases.

The purpose of this gate is specifically to complete the public bootstrap and distribution story before Phase 6 adds more framework functionality.
## Phase 6: Native text measurement

Implement:

- measurement request model
- host measurement
- platform text measurement adapters
- cache
- invalidation
- measurement/style identity contract

Exit criteria:

- no production character-width heuristics
- measurement and rendered style are guaranteed to match
- iOS and Android measurement paths are independently tested
- measurement cache invalidates when relevant style/environment inputs change
- measurement remains a leaf capability, not ownership of structural layout

Known deferral:

- full device viewport propagation, edge-to-edge window ownership, system-bar/cutout
  insets, safe-area semantics, keyboard/IME insets, and device-orientation propagation are Phase 10 responsibilities
- Phase 6 physical-device validation may use the admitted fixed bootstrap viewport;
  clipping/placement caused by missing environment insets is not text-measurement
  correctness evidence

## Phase 7: Flex

**Status: COMPLETE**

Compatibility note: Phase completion records the architectural and multi-child layout milestone.
The public Phase 7 compatibility surface remains `experimental` in `docs/SUPPORTED_SURFACE.md`
per Natively policy until prolonged real-world usage and full baseline conformance prove stability.

Implement:

- Flex
- Row
- Column
- Flexible
- Expanded
- main-axis alignment
- cross-axis alignment
- flex factors
- tight/loose fit behaviour
- unbounded error cases

Exit criteria:

- extensive Flutter conformance suite (46 fixtures covering all supported semantics and error cases)
- property tests (`flex_property_test.dart`)
- nested flex tests (`flex_layout_test.dart`, `flex_nested.json`, `flex_acceptance_test.dart`)
- Row and Column behaviour match supported Flutter semantics
- Expanded/Flexible behaviour matches supported Flutter semantics
- unbounded constraint failures are tested explicitly (`flex_unbounded_test.dart`, `flex_unbounded_error.json`)
- pure Dart layout kernel authority preserved (no Yoga, UIStackView, or LinearLayout)
- complete layout virtualization (0 NativeNodes for Flex, Row, Column, Flexible, Expanded)
- native control identity preserved across state updates and layout changes
- layout-only geometry changes use precise affected-frame materialization; structural native membership/order changes retain the full fallback
- generated iOS applications pass cold managed-runtime build acceptance and real Runner XCTest on a booted simulator; generated Android applications additionally pass connected acceptance and explicit launch smoke tests
- Phase 7 benchmark source, methodology, and recorded evidence agree after the final cleanup run
- finite main-axis Flex overflow is detected and printed to the debug console with a `[Natively.Layout]` prefix without changing Flutter-compatible layout semantics; visual overflow decoration is deferred
- failed rebuild/layout work remains retryable after exceptions; unresolved geometry cannot reach native materialisation

## Phase 8: Stack

**Status: COMPLETED**

Compatibility note: Phase completion records the architectural and multi-child layout milestone.
The public Phase 8 compatibility surface remains `experimental` in `docs/SUPPORTED_SURFACE.md`
per Natively policy until prolonged real-world usage and full baseline conformance prove stability.

Implement:

- Stack
- Positioned
- Stack parent data
- alignment
- positioned/non-positioned child interaction
- partially positioned children
- child paint/native order semantics for overlapping children
- overflow behaviour for the supported surface
- clipping surface classification without giving native hosts structural layout authority

Architectural requirements:

- `Stack` remains a Dart-owned structural layout primitive
- `Positioned` is a virtual ParentData widget and must not create a native wrapper view
- Phase 7 multi-child lifecycle, ParentData, incremental frame invalidation, and
  native identity machinery must be reused rather than duplicated
- native UIKit/Android layout systems must not calculate Stack geometry

Exit criteria:

- [ ] Stack geometry matches regenerated Phase 8 Stack oracle fixtures pinned to Flutter 3.44.8 / Dart 3.12.2 after the positioned-constraint/oracle repair
- [x] positioned, partially positioned, and non-positioned child interactions are tested
- [x] parent data updates are tested (`stack_lifecycle_test.dart`)
- [x] overlapping child order is deterministic and covered by native host tests
- [x] positioned child movement emits only the necessary native frame mutation and does not recreate native controls (`stack_mutation_minimality_test.dart`)
- [x] layout-only Stack/Positioned objects remain virtual with 0 NativeNodes and 0 native wrapper views
- [x] unsupported clipping/overflow surface is classified explicitly (visual clipping deferred; `PositionedDirectional` deferred to Phase 10)
- [x] real native acceptance is rerun after the repair, including Android `connectedDebugAndroidTest`
- [x] warm/cold generated application acceptance is rerun with the source-checkout guard actually executing
- [x] Phase 8 benchmarks are rerun after the repair; reports must not claim per-child visit counts that are not instrumented

## Phase 9: Box decoration and Container composition

**Status: COMPLETED**

Phase 9 adds the first general-purpose box-decoration surface. Decoration is
rendering/native-state work, not a new structural layout authority.

Implement:

- `BoxDecoration`
- `DecoratedBox`
- `Container`
- foundational border primitives required by the admitted `BoxDecoration` surface
  (`BorderSide`, `Border`, `BorderRadius`/`Radius`, and `BoxShape` or equivalent)
- background colour
- border
- border radius / shape
- explicit classification of gradients, shadows, images, blend modes, and complex
  clipping as supported or deferred
- `Container` composition over existing layout primitives rather than a duplicate
  layout algorithm

`Container` should primarily compose existing semantics such as:

```text
margin
  ↓
constraints / width / height
  ↓
decoration
  ↓
padding
  ↓
alignment
  ↓
child
```

Exact composition order must be proven against the supported Flutter surface rather
than inferred from this conceptual diagram.

Architectural requirements:

- simple decoration may map to native view/layer properties where semantics match
- a decorative native wrapper is allowed when decoration must remain semantically
  separate from the child's own native control
- decoration must not be implemented by mutating an unrelated child control in ways
  that change that control's semantics
- native hosts apply Dart-authored decoration state; they do not become layout
  authorities
- `Container` must not introduce an independent layout engine

Exit criteria:

- supported `BoxDecoration` properties have deterministic iOS and Android rendering
  tests
- `DecoratedBox` preserves child layout semantics and native identity
- `Container` composition matches the admitted Flutter fixtures
- render-only decoration changes avoid unnecessary structural relayout
- geometry-affecting `Container` updates invalidate only the necessary layout scope
- unsupported decoration properties fail or remain unavailable explicitly rather
  than silently approximating semantics

Current Phase 9 repair admission is intentionally narrower than Flutter's full
painting API: generic `ClipPath`, save-layer clipping, non-normal shadow blur
styles, non-clamp gradient tiles, focal radial gradients, partial sweep ranges,
generic gradient transforms, unimplemented blend modes, and non-2D transforms
remain deferred. Phase 9 remains **IN PROGRESS** until its targeted repair
acceptance is complete.

## Phase 10: Environment, viewport, insets and device orientation

**Status: COMPLETED**

Phase 10 establishes the canonical full-window environment model for Natively.

The native root viewport must represent the full drawable application window. System
safe areas and obscured regions are environment data; they must not globally shrink
the Natively root viewport.

Conceptually:

```text
native application window
        ↓
full Natively root viewport
        +
environment metrics
  ├── viewport/display metrics
  ├── safe-area/system-bar insets
  ├── display cutout/notch insets
  ├── navigation/gesture insets
  ├── keyboard/IME insets
  ├── text scale
  ├── directionality
  └── device/viewport orientation
        ↓
widgets consume only the environment values they depend on
```

`SafeArea` is therefore a subtree layout policy, not a host/root-view policy.
Content that does not opt into safe-area avoidance must remain capable of drawing
behind system UI.

Device orientation is environment/lifecycle data, not structural layout authority.
Rotation must update viewport metrics, insets, and orientation coherently before
dependent Dart layout consumes the new environment.

Platform responsibilities:

- iOS host supplies the full root-view size, current `safeAreaInsets`, display
  metrics, and orientation/rotation lifecycle changes
- Android host uses an edge-to-edge root window and supplies `WindowInsets`,
  display metrics, and orientation/configuration changes
- Dart owns the structural response to those metrics, including `SafeArea` and any
  orientation-dependent widget behaviour
- native hosts must not make UIKit safe-area layout guides, Android layout managers,
  Compose, or any other native layout system authoritative for Natively geometry

Implement:

- full native viewport/display-size propagation
- replacement of bootstrap fixed root dimensions with live logical viewport metrics
- edge-to-edge root-window support
- safe area
- status-bar/system-bar insets
- navigation/gesture insets
- display cutout/notch insets
- keyboard/IME insets
- text scale
- inherited directionality/environment dependency propagation
- current portrait/landscape viewport orientation
- device rotation/orientation change propagation
- environment dependency tracking and invalidation
- display metrics propagation
- lifecycle propagation for viewport/inset changes such as rotation, resize,
  multi-window changes, and system UI changes
- specification of supported/preferred orientation policy before exposing any
  public orientation-lock API

Exit criteria:

- the Natively root viewport spans the full native application window on iOS and
  Android rather than the safe rectangle
- Android edge-to-edge rendering is verified on modern Android behaviour, including
  Android 15/16 system-bar handling
- content outside `SafeArea` can intentionally render behind system bars/cutouts
- `SafeArea` keeps opted-in content clear of the relevant iOS and Android system UI
  without globally shrinking the root viewport
- iOS safe-area changes around status-bar/cutout/home-indicator regions propagate
  correctly
- Android status-bar, navigation/gesture and display-cutout inset changes propagate
  correctly
- keyboard/IME insets are distinct from persistent safe-area/system-bar insets and
  are tested independently
- viewport/inset changes invalidate only environment-dependent layout/render state
- text scale participates in text-measurement cache identity/invalidation
- directionality-dependent layout is tested
- portrait ↔ landscape rotation updates viewport size, insets, and orientation
  coherently before dependent layout is committed
- orientation/resize changes preserve compatible Element, LayoutNode, NativeNode,
  and native platform-view identity where semantics permit
- any supported/preferred orientation policy is tested independently from merely
  observing the current orientation

## Phase 11: Scrolling

### Phase 11A: Native Scrolling Primitives (Complete)

Phase 11A establishes native-backed scrolling with Dart-owned structural layout (ADR-0017).

Architectural boundary:
- Dart owns: widget tree, element lifecycle, structural layout (`SingleChildScrollLayoutNode`), child geometry, scrollable content extent, reconciliation, native model identity, programmatic scroll intent (`ScrollController.jumpTo`).
- Native platform owns: touch gesture handling, active physical scrolling, momentum, deceleration, platform scroll physics (iOS `UIScrollView` bounce; Android clamped scrolling with `OverScroller` fling), viewport clipping.
- Zero-mutation active scrolling invariant: platform-driven scrolling causes 0 Dart rebuilds, 0 Dart layout passes, 0 native child `SET_FRAME` mutations, and 0 native view recreations.

Implemented surface:
- `SingleChildScrollView` supporting `scrollDirection` (`Axis.vertical`, `Axis.horizontal`), `reverse`, `padding` (directional padding auto-updating upon `Directionality` rebuilds), `controller`, and `child`.
- `ScrollController` supporting `initialScrollOffset` (synchronised with native physical offset), `offset`, `jumpTo`, `animateTo` (native-backed with duration and curve support), `hasClients`, `hasListeners`, `addListener`, `removeListener`, `attach`, `detach`, and `dispose`. `keepScrollOffset` is explicitly deferred.
- Native hosts: iOS `UIScrollView` (real touch, momentum, active-axis bounce even when content is shorter than the viewport, `contentOffset`/`contentSize`, `contentInsetAdjustmentBehavior = .never`), Android `NativelyScrollView` (real touch interception, multi-pointer tracking, `OverScroller` fling/momentum, viewport clipping; Android platform `EdgeEffect`/stretch overscroll is explicitly deferred to avoid synthetic physics).
- Dynamic event subscription: native `"scroll"` events are registered only when an observer (`ScrollController`) is attached. When unobserved, native scroll event emission is completely disabled (0 FFI dispatches, 0 Dart callbacks, 0 flush requests).
- Event ingress work isolation: incoming scroll offset events update Dart controller state without scheduling an engine flush pass unless a listener explicitly invokes `setState()`.
- Success-aware transaction staging: imperative `SCROLL_TO` mutations participate in transactional staging with acknowledgement on commit success and rollback/retry on commit failure.
- Opcode `0x0A: SCROLL_TO` wire protocol encoder/decoder with strict, symmetric geometry validation (rejecting negative, NaN, and Infinite offsets across Dart, iOS Swift, and Android Kotlin), with support for duration and curve parameters for animated scrolling.
- Native-to-Dart scroll event ingress with Little-Endian IEEE-754 64-bit float payload.
- Full composition with Phase 10 `SafeArea`, `MediaQuery`, orientation changes, and ambient `Directionality` (normalised LTR/RTL offsets preserved across runtime directionality switches).

Exit criteria:
- [x] simple scroll container works on both native hosts (`UIScrollView`, `NativelyScrollView`)
- [x] content geometry remains Dart-owned where required (`contentWidth`, `contentHeight`)
- [x] scroll offset/events are observable from Dart via `ScrollController`
- [x] programmatic `animateTo` executed natively (CADisplayLink on iOS, ValueAnimator on Android) with duration and curve mapping
- [x] dynamic event subscription: 0 events registered when no observer attached
- [x] no per-frame mutation noise during user scrolling (0 rebuilds, 0 layouts, 0 frame mutations)
- [x] native identity preserved across scrolling, orientation changes, and state mutations
- [x] transactional rollback for failed imperative scroll commands

### Phase 11B: Lazy/Virtualised Scrolling (Implementation added, verification pending)

Phase 11B introduces virtualised scrolling via a shared, Dart-owned lazy viewport architecture (ADR-0018).

Architectural boundary:
- Dart owns: which logical children exist, which children are mounted, child identity, child geometry, content extent, and lifecycle.
- Native platform owns: physical scrolling container (`UIScrollView` / `NativelyScrollView`), touch handling, momentum, and deceleration.
- Safe materialisation window invariant: scrolling within the cache window causes 0 child builds, 0 disposals, 0 structural layouts, 0 FFI mutations, and 0 view recreations.
- Bounded scalability: 100,000+ items run with bounded Dart Element, LayoutNode, and native View counts proportional strictly to viewport + cache extent.
- Direct large jumps: `jumpTo` on fixed-extent lists or grids computes target index ranges in O(1) time without building intermediate items.

Implemented surface:
- Flutter-like public hierarchy: `ScrollView` -> `BoxScrollView` -> `ListView` / `GridView`; Natively's existing `LazyScrollView` remains an internal implementation detail. With null explicit padding, BoxScrollView automatically consumes ambient `MediaQuery.padding` on the scroll main axis while leaving cross-axis padding available to descendants, so already-consumed insets (for example a future Scaffold/AppBar body contract) are not re-added.
- `ListView`, `ListView.builder`, `ListView.separated`, and `ListView.custom` expose the native-backed axis, reverse, controller, padding, pixel cache extent, fixed item extent, keyboard-dismiss behaviour, and delegate capabilities Natively currently implements. Builder item counts are required so virtualisation remains bounded.
- `GridView`, `GridView.builder`, `GridView.count`, `GridView.extent`, and `GridView.custom` expose the corresponding native-backed scrolling options and grid delegates. Builder item counts are required.
- `Scrollbar` opts supported descendants into the real platform-native transient scroll indicator and optionally validates an explicit controller association.
- `SliverChildDelegate`: `SliverChildBuilderDelegate`, `SliverChildListDelegate`.
- `SliverGridDelegate`: `SliverGridDelegateWithFixedCrossAxisCount`, `SliverGridDelegateWithMaxCrossAxisExtent`.
- `GridTileGeometry` and `LazyScrollLayoutNode` in `natively_layout`.
- Unified `LazyScrollView` and `LazyScrollViewElement` in `natively_widgets`.

Deferred scope (not exposed as public constructor options until implemented):
- `prototypeItem`, `itemExtentBuilder`, and unknown/unbounded builder child-count discovery
- PrimaryScrollController inheritance, custom ScrollPhysics/ScrollBehavior, restoration, viewport-relative cache extents, and non-default hit-test/drag policies
- persistent/custom-painted scrollbar thumbs and tracks, thickness/radius styling, notification filtering, explicit scrollbar interaction/orientation, RawScrollbar/CupertinoScrollbar
- `CustomScrollView`, `SliverList`, `SliverGrid`, `SliverAppBar`, `SliverPersistentHeader`
- `KeepAlive` / persistent offscreen state retention
- native `RecyclerView` / `UICollectionView` view pooling
- complex nested scrolling gesture coordination
- saved scroll offsets (`keepScrollOffset`)

## Phase 12: Read-only text selection, rich text, and clipboard

**Status: COMPLETED**

Plain `Text` remains intentionally non-selectable. Phase 12 admits dedicated
single-control native selection through `SelectableText`, rich attributed text through
`Text.rich` / `SelectableText.rich`, and a synchronous native clipboard platform service.
ADR-0020 records the final architecture and capability boundary.

Implemented surface:

- `SelectableText` backed by one native selectable text control per widget
- operating-system-owned selection gestures, handles, menus, copy/select-all behaviour,
  and accessibility affordances
- synchronous platform clipboard integration
- `InlineSpan`, `TextSpan`, `Text.rich`, and `SelectableText.rich`
- one shared attributed-text representation for native rendering and measurement
- native view identity preservation across compatible plain/rich content updates
- native-backed `SelectableText.enableInteractiveSelection`, `onTap`, `semanticsLabel`, and `selectionEnabled`
- `Text` / `Text.rich` alignment, directionality, and semantics-label parity for the admitted surface
- exhaustive pinned-baseline API-fidelity classification for `InlineSpan`, `TextSpan`, `TextStyle`, `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich` constructor/property surfaces touched by Phase 12
- explicit hot-reload/hot-restart lifecycle handling for the admitted platform services

Architectural requirements:

- UIKit and Android own selection interaction inside each native text control
- Natively does not custom-render selection highlights, handles, magnifiers, menus,
  or cross-view selection coordination
- Phase 12 does not mirror platform selection ranges into a framework-owned Dart
  selection engine merely for Flutter API parity
- plain `Text` remains non-selectable; selection is opt-in through `SelectableText`
- Phase 13 may reuse the native control, lifecycle, clipboard, and text foundations,
  while editable selection/composing/IME semantics remain Phase 13 responsibilities

Exit criteria:

- users can select and copy read-only text on iOS and Android through native controls
- plain and rich selectable text retain genuine platform selection behaviour
- compatible updates preserve the underlying native control instance
- clipboard behaviour is independently tested through the platform service boundary
- plain/rich transitions do not require native view recreation
- every Flutter 3.47.2 constructor parameter/relevant public property touched by Phase 12 across `InlineSpan`, `TextSpan`, `TextStyle`, `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich` is classified as admitted now, deferred to an explicit later subsystem, or not admitted with a native-capability reason
- APIs that would require framework-emulated selection, painting, gesture, menu, or magnifier behaviour are explicitly documented as not admitted

### API-fidelity closure

Phase 12 was closed only after an exhaustive audit of the pinned Flutter 3.47.2 `InlineSpan`, `TextSpan`, `TextStyle`, `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich` constructor/property surfaces touched by the phase. The normative classification lives in `docs/API_FIDELITY.md`.

Newly admitted native-backed surface from that audit:

- `enableInteractiveSelection` -> `UITextView.isSelectable` / `TextView.setTextIsSelectable`
- `selectionEnabled` -> getter equivalent to `enableInteractiveSelection`
- `onTap` -> native tap/click delivery without replacing platform selection gestures
- `semanticsLabel` -> native accessibility label/content description
- `Text` / `Text.rich` now expose the already-native-backed `textAlign`, `textDirection`, and `semanticsLabel` surface consistently with selectable text

The remaining Flutter parameters are not silently missing. They are explicitly classified in `docs/API_FIDELITY.md` as either deferred to a named later subsystem (`focusNode`, `autofocus`, `onSelectionChanged`, per-widget text scaling) or not admitted because exact cross-platform native semantics have not been proven or would require Natively-owned Flutter-style UI.

### Native capability boundary

Natively does not treat Flutter API compatibility as a requirement to reproduce behaviour that the underlying native platforms do not provide.

A Flutter API is admitted only when its semantics can be implemented using genuine platform-native capabilities on the supported platforms without introducing a custom rendering, interaction, selection, or gesture system solely to emulate Flutter behaviour.

The following APIs are therefore intentionally not part of Phase 12:

#### `SelectionArea`

Not admitted.

`SelectionArea` coordinates selection across multiple independently rendered descendants. Natively's text widgets are backed by independent native controls such as `UILabel`, `UITextView`, and Android `TextView`.

UIKit and Android provide native text selection within an individual text control, but Natively does not currently have a corresponding native platform capability that provides Flutter-style selection spanning arbitrary independent native views.

Implementing this behaviour would require Natively to introduce its own cross-view selection engine, including selection coordination, gesture handling, ranges, overlays, handles, and clipboard aggregation.

That would violate Natively's native-first architecture.

`SelectionArea` must not be introduced unless a future implementation can be demonstrated to map cleanly to genuine native platform capabilities.

#### `SelectableRegion`

Not admitted.

`SelectableRegion` is part of Flutter's framework-level selection infrastructure for coordinating selectable descendants.

Natively deliberately relies on the operating system's native text-selection behaviour rather than implementing an equivalent framework-managed selection system.

Introducing `SelectableRegion` would therefore require infrastructure that Natively intentionally does not own.

#### Rich text and rich selectable text

**Status: COMPLETE**

Phase 12 provides a complete native rich-text architecture for the admitted Phase 12 surface:
- `InlineSpan` and `TextSpan`
- `Text.rich(...)` for read-only display rich text (`UILabel` / `TextView`)
- `SelectableText.rich(...)` for native selectable rich text (`UITextView` / selectable `TextView`)
- Unified recursive flattening (`FlattenedText`) and coalescing of style runs with UTF-16 code unit range indexing
- Native binary wire protocol tag `0x08` (`ATTRIBUTED_TEXT`)
- Version 2 Native Text Measurement protocol (`NATM`) with mixed styled measurement spans, fully backwards-compatible with v1
- Preservation of native view identity across compatible property updates
- Preservation of native selection across multiple styled runs within a single control

`WidgetSpan` is **not admitted at this time**. Inline subview embedding would require cross-layer layout negotiation and native subview attachment lifecycles, and Phase 12 has not established a genuine cross-platform native capability that provides Flutter-style `WidgetSpan` semantics. It must not become future roadmap work unless that native mapping is first proven.

### Deferred versus unsupported

Roadmap entries must preserve the following distinction:

```text
Deferred
    = supported by the native architecture,
      but intentionally scheduled for later work.

Not admitted / unsupported
    = would require Natively to emulate behaviour
      that is not represented by the underlying
      native platform capability.
```

Unsupported Flutter APIs must not automatically become future roadmap work.

They may only be reconsidered if a genuine native implementation path is identified on all supported platforms.


## Phase 13: Native text input

**Status: COMPLETED**

Text input requires its own lifecycle/focus/editing specification and must build on
the selection foundations established in Phase 12.

Do not treat it as merely Text plus an event callback.

Implement only after defining:

- focus ownership
- editable selection model
- editing state
- IME interaction
- composing ranges
- platform callbacks
- Dart/native state synchronisation
- reset/hot-restart behaviour
- deterministic form-field registration, synchronous validation, save/reset,
  and interaction-driven autovalidation
- native autofill hints, group lifecycle, and native-first autofill edits
- deterministic Next/Previous text-action traversal across eligible mounted
  fields without application-authored `requestFocus()` calls

Exit criteria:

- text editing lifecycle is deterministic
- selection and composing state round-trip correctly
- native controls remain the actual platform text-input controls
- reentrancy and update ordering are tested
- text input reuses the shared selection/clipboard foundations rather than defining
  incompatible semantics
- validation/error state preserves native editor identity, focus, selection,
  composing state, IME, and autofill association
- iOS and Android hosts prove autofill hint mapping, one-edit delivery, and
  destruction/reset cleanup independently of real OS suggestion availability
- iOS and Android keyboard Next/Previous actions traverse eligible `TextField`
  and `TextFormField` editors, skip disabled/removed/non-requestable fields, and
  preserve editor identity and selection during focus transfer

## Phase 14: Navigation

**Status: COMPLETE — project-owner approval on 8 October 2026. Phase 14A COMPLETE (2 October 2026); Phase 14B
COMPLETE with project-owner approval (5 October 2026); Phase 14C COMPLETE
with project-owner approval (6 October 2026); Phase 14D COMPLETE with
project-owner approval (7 October 2026); Phase 14E COMPLETE under ADR-0032
with project-owner approval (8 October 2026).
Public APIs below are admitted only as recorded in the supported-surface record.**

Create and accept a dedicated navigation ADR/spec before implementation. Navigation
precedes Phase 15 visual design and must work without a Scaffold, app bar or tab bar.

Phase 14 owns navigation state, routing policy, native presentation mechanics, route
guards, deep links, route results and native back/dismiss interactions. Phase 15 may
style navigation chrome and advanced presentation appearance, but must not redefine
the routing or route-lifecycle contract established here.

### Sequential implementation gates

Work through **14A → 14B → 14C → 14D → 14E**. Each gate depends on the
previous gate's exit condition. The detailed Phase 14 contract and overall exit
criteria below remain required; assigning a requirement to a gate does not remove
it from the milestone. Completing one gate does not complete Phase 14 as a whole.

Across the gates, Dart owns committed logical navigation state. UIKit and Android
own native presentation, transitions, gestures and transient interactive state.
Native outcomes enter Dart at explicit ownership boundaries. Do not continuously
replay stale Dart state over an active native interaction or create a second native
logical router.

Coordination details must follow the accepted ADR and the specific contract being
verified. Before extending a guard, queue, acknowledgement, epoch or other state
mechanism, identify the observable requirement, check the relevant native lifecycle
and public semantics, and use a focused probe only if a material uncertainty remains.
The Phase 14 architecture audit in `AGENTS.md` applies to existing mechanisms under
review. A change to an accepted ADR's ownership or protocol requires an approved
amendment; these gates do not silently reverse ADR-0023.

#### Phase 14A — Navigation ownership and native presentation foundation

**Status: COMPLETE (2 October 2026).** The accepted ownership model, platform
presentation foundation, and iOS/Android interactive behavior satisfy this
gate's exit condition. The final iOS no-chrome visual checks passed by
project-owner acceptance on both claimed iOS 26.0 simulators, including Reduce
Motion; the exact physical iPhone configuration was accepted earlier. See
[Phase 14A acceptance](tasks/phase_14a_ios_interactive_fallback_acceptance.md)
and [ADR-0024](adr/0024-ios-no-chrome-interactive-page-pop.md). This status does
not complete the broader Phase 14 contract or begin Phase 14B.

Establish the authoritative Dart navigation state and the Navigator/native
ownership boundary. Define route, page, lifetime and presentation identity well
enough to correlate native outcomes without giving the native host a competing
logical stack. Prove ordinary programmatic page push/pop, native page, modal and
sheet presentation, and native-initiated dismissal identity/correlation.

Integrate iOS native navigation and verify interactive back begin, cancellation
and completion. Integrate Android system back and verify predictive start,
progress, cancellation and completion on the admitted platform range. Native
presentation owns its transition visuals and temporary gesture state. Prevent
duplicate Dart/native feedback loops and prove that Dart does not continuously
replay a committed stack over an active native interaction.

**Exit condition:** The native ownership model and platform behaviour are
understood and verified well enough that page presentation and interactive
back/dismissal operate without unexplained compensating guards, replay loops or
duplicated authority. Investigate any such workaround before entering 14B.

#### Phase 14B — Navigator semantics and lifecycle

**Status: COMPLETE (5 October 2026).** Technical acceptance passed and
project-owner sign-off was granted on 2026-10-05. The
[Phase 14B scoped-retirement acceptance record](tasks/phase_14b_scoped_retirement_acceptance.md)
contains the final native temporal-overlap proofs, the corrected iOS Simulator
Debug cold-start initial-route settlement regression, and the exit audit.
Phase 14C is complete with project-owner approval dated 2026-10-06 under
accepted ADR-0030.

The [Phase 14 core navigation smoke gate](tasks/phase_14_navigation.md#phase-14-core-navigation-smoke-gate)
is a permanent prerequisite for accepting native navigation changes in this
gate and later Phase 14 gates. Ordinary page visibility, Back, sheet presenter
continuity and modal presenter continuity must pass before advanced lifecycle
evidence can close a gate.

Build an independent Navigator contract on the 14A foundation: nearest-scope
`Navigator.of(context)` lookup; imperative push, pop, logical replace, remove and
`canPop`; typed results completed exactly once; stable route/page identity; route
lifecycle; and native dismissal reconciliation. Add declarative stack
reconciliation and preserve shared-prefix elements and native controllers where
semantics allow. Keep logical route replacement distinct from a presentation
replacement that preserves the route lifetime and pending result.

Integrate focus, text input, selection, composing and autofill cleanup with route
coverage, reveal and disposal. Verify that interactive cancellation preserves
valid active editing state, and that compatible hot reload retains Navigator state
and native identity.

**Exit condition:** Navigator works as an independent framework primitive,
including lifecycle and editing hand-off, without built-in Router assumptions.

#### Phase 14C — Router and location resolution

**Status: COMPLETE with project-owner approval (6 October 2026).**

The [pre-implementation audit](tasks/phase_14c_router_location_preflight.md)
records the approved application name and the accepted Router/location
contract in ADR-0030. Its acceptance authorises Phase 14C implementation only.
The project owner approved the `NativeRoute.presentation` amendment on
6 October 2026. It reuses `NavigationPresentation`, defaults to `.page`, and
admits `.modal` and `.sheet` only with a valid base-page presenter.
The [Phase 14C acceptance record](tasks/phase_14c_router_location_preflight.md)
contains the completed Router checks and permanent native-gate evidence.
The project owner accepted the technical evidence and completed this gate on
2026-10-06. At Phase 14C completion, Phase 14 overall remained in progress;
14D and 14E had not started.

Layer the built-in Router above Navigator through the public driver contract.
Establish `NativeApp(home: ...)` and its `NativeApp.router` alternative on one
application root, plus static and nested relative paths, path and query
parameters, named routes, a canonical route/location model, path generation and
deterministic unmatched-location handling. Define location-based push, logical
replace and declarative go semantics, including their effects on the desired
route hierarchy. In 14C, `NativeApp.router` starts from the driver's
`defaultLocation`; it has no separate initial-location parameter. Keep nested
route matching distinct from independent nested
Navigator stacks. Advanced shell and stateful-tab navigation remains deferred
except for any minimal scope explicitly required by the detailed Phase 14 contract.

**Exit condition:** The built-in Router produces deterministic Navigator
configurations; Navigator does not depend on built-in Router internals.

#### Phase 14D — Routing policy, redirects, guards and races

**Status: COMPLETE — project-owner approval dated 2026-10-07.**

ADR-0031 architecture was accepted by explicit project-owner approval on
2026-10-06; its nullable-string public guard contract and direct
`NativeRouteState` callback parameter were explicitly corrected on 2026-10-06.
Phase 14D production implementation began on 2026-10-06. The project owner
accepted the `refreshListenable` amendment to ADR-0031 on 2026-10-06, and
implementation resumed. The reconciled technical acceptance matrix, affected
iOS and Android runtime evidence, resolved iOS sheet-test ordering issue and
complete repository verification gate were accepted at completion. The public
policy surface remains experimental as recorded in `SUPPORTED_SURFACE.md`.

Add generic guards, redirects, redirect-loop detection and deterministic policy
resolution. Support authentication and onboarding as use cases of the generic
policy contract, including asynchronous decisions and preservation of the
intended destination through a redirect. Prevent stale asynchronous navigation
from overwriting newer state. Justify any policy generation/transaction identity
by the concrete race it solves and the accepted ADR; do not add a separate,
sprawling policy framework.

**Exit condition:** Redirects and guards are deterministic and composable, and
stale asynchronous work cannot overwrite a newer navigation decision.

#### Phase 14E — Deep links, extensibility, integration and completion

**Status: COMPLETE — ADR-0032 accepted on 7 October 2026; final Phase 14E
acceptance and Phase 14 completion approved by the project owner on
8 October 2026.**

The project owner approved deferring normal physical-device iOS Universal Link
association and OS selection against a production sample app's real domain.
This is **DEFERRED — OWNER APPROVED**, not verified; the narrow acceptance-timing
amendment to ADR-0032 is accepted as ADR-0033 by project-owner approval dated
8 October 2026. ADR-0034's configuration-only navigation transaction and ABI
amendment are also accepted. The later explicit Phase 14E completion approval
follows the final technical reconciliation.
Framework cold/warm URI callbacks, routing and native-interaction checks remain
Phase 14E requirements. The production sample app must later verify signed app
identity, Associated Domains, AASA, normal physical selection, cold/warm
navigation and native interaction on its production domain.

The 8 October final technical reconciliation records **35 current, 3 retained,
1 owner-approved deferred** requirements out of 39 and **18 verified** races
out of 18. The project owner accepted completion on 8 October. The public
navigation subset remains experimental; N02 alone retains the ADR-0033
deferral. Phase 15 has not begun.

Integrate cold-start and warm deep links, initial location resolution and
reconciliation of a deep-linked desired hierarchy with the current Navigator.
Preserve ingress identity across existing bootstrap and host entry points. Prove
the third-party Router boundary and application-specific Router extensibility
through public Navigator hooks.

Finish iOS and Android native verification, focus/text-input regressions, hot
reload, performance and mutation-minimality checks, documentation and supported
surface updates, and the full Phase 14 definition of done. Phase 15 navigation
chrome and advanced presentation styling remain out of scope.

**Exit condition:** All required Phase 14 behaviour is implemented and verified,
with no unresolved ownership or native-interaction contract. Only then may Phase
14 be marked complete.

### Detailed Phase 14 contract and overall acceptance

### Ownership and extension contract

- `Navigator` owns the authoritative Dart page/route stack, route identity, lifecycle,
  reconciliation, results and disposal. Support imperative operations and declarative
  pages through one consistent state model.
- A public router abstraction connects location changes, deep links, guards, redirects
  and back/dismiss events to navigation state. `NativeApp`/`NativeApp.router` accepts that
  abstraction, not only the built-in concrete implementation.
- The built-in path router is named `Router`, not `AppRouter`. It supplies nested path
  matching, parameters, guards, redirects and location-to-route-stack construction.
- Third-party package developers can implement alternative routers using the same
  public hooks as the built-in router, without importing engine/runtime internals or
  reimplementing native navigation. Prove this contract in Phase 14; broader package
  distribution and compatibility acceptance belongs to Phase 17.
- Native hosts perform agreed page/modal/sheet presentation transitions and platform
  back/dismiss gestures. They must not maintain a competing authoritative route stack.
- Dart retains structural layout ownership inside presented route content. Specify the
  boundary between native controller/presentation ownership, page-root viewport
  metrics and Dart child geometry.
- Route identity and route presentation are separate concerns. Presenting a route as a
  page, modal or sheet must not by itself redefine the logical identity of that route.
- `Navigator.of(context)` is the canonical application-facing navigation entry point
  from within the widget tree. The supplied `BuildContext` resolves the nearest
  navigation scope rather than assuming one global Navigator for the entire app.
- The public Navigator surface should support direct route/page operations as well as
  path-based and named navigation through that same nearest scope. Illustrative API
  only:

  ```dart
  Navigator.of(context).push(...);
  Navigator.of(context).pushPath('/orders/42');
  Navigator.of(context).pushNamed('order');

  Navigator.of(context).goPath('/orders/42');
  Navigator.of(context).goNamed('order');

  Navigator.of(context).replacePath('/login');
  Navigator.of(context).replaceNamed('login');

  Navigator.of(context).pop();
  Navigator.of(context).canPop();
  ```

  Phase 14C method names and argument shapes are fixed by accepted ADR-0030.
- Path-based and named Navigator operations delegate resolution to the configured
  router abstraction when required. The router owns matching, names, guards,
  redirects, deep links and location-to-route-hierarchy construction; the Navigator
  remains the canonical widget-tree access point for navigation actions.
- Natively must not require a global `Navigator.instance` or global router for ordinary
  widget-tree navigation. Direct Navigator/router references may still be used when
  deliberately retained or injected for code operating outside a `BuildContext`.
- This context-scoped lookup must remain compatible with future nested Navigators,
  shell routes and independent branch stacks if those capabilities are admitted.

### Routing surface and nested routes

The ADR must specify push, pop, replace, removal, typed route results, unknown
locations, parameter decoding/validation, redirects, asynchronous navigation races,
route identity and restoration expectations before freezing the API. It must also
define nearest-Navigator lookup through `BuildContext`, root-vs-nested scope
selection, the relationship between direct Navigator operations and router-resolved
path/name operations, and how an explicitly retained Navigator/router reference may
be used outside the widget tree without introducing a global navigation authority.

Illustrative accepted Phase 14C application syntax; technical acceptance and
project-owner completion approval are complete:

```dart
final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute<Object?>(
      path: '/',
      builder: (context, state) => const HomePage(),
      routes: [
        NativeRoute<Object?>(
          path: 'filters',
          presentation: NavigationPresentation.sheet,
          builder: (context, state) => const FiltersPage(),
        ),
      ],
    ),

    NativeRoute<Object?>(
      path: '/store/:storeId',
      builder: (context, state) => StorePage(
        storeId: state.pathParameters['storeId']!,
      ),
      routes: [
        NativeRoute<Object?>(
          path: 'product/:productId',
          builder: (context, state) => ProductPage(
            storeId: state.pathParameters['storeId']!,
            productId: state.pathParameters['productId']!,
          ),
        ),
      ],
    ),
  ],
);

void main() {
  runApp(NativeApp.router(router: router));
}
```

To start at `/store/42` instead, configure `Router(defaultLocation: '/store/42',
routes: [...])`. Cold/warm platform URI ingress remains Phase 14E.

Required semantics:

- Child paths are relative and inherit ancestor path parameters. Specify collision
  rules for repeated parameter names.
- `Navigator.of(context).goPath('/store/42/product/100')` constructs the matched
  hierarchy: StorePage(42) below ProductPage(42, 100). A cold-start deep link
  constructs that same stack.
- Popping the product returns to `/store/42` and updates the router location.
- Compatible navigation within store 42 preserves its existing page state.
  Changing `storeId` follows the explicitly specified route identity policy.
- A separately declared `/` route is not automatically placed below every route.
- Specify how `push` differs from hierarchy-replacing `go`, including duplicate
  destinations and imperative/declarative reconciliation.
- Nested paths do not inherently require nested navigators or visually nested
  widgets. Specify shell layouts and independent tab stacks separately; explicitly
  admit or defer their public APIs before closing the phase.
- Route results use one deterministic contract across ordinary pages, modals and
  sheets. Dismissing/popping a presented route completes its result exactly once.

### Route guards and protected routes

Protected navigation must be modelled as a general route-guard capability rather
than an authentication-specific feature.

Accepted Phase 14D guard syntax (implemented experimentally during Phase 14D);
guards and redirects were not admitted in Phase 14C:

```dart
NativeRoute(
  path: '/account',
  guard: (state) {
    if (!session.isSignedIn) {
      return '/login';
    }
    return null;
  },
  builder: (context, state) => const AccountPage(),
)
```

ADR-0031 defines:

- the accepted nullable-string guard result contract: `null` allows and a
  location string redirects; no ordinary public denial decision
- synchronous and asynchronous guard evaluation semantics
- ordering when multiple ancestor/route guards apply
- inheritance of a parent guard across a protected route subtree
- guard re-evaluation rules when application state changes
- accepted Router-scoped `refreshListenable` notification input, converging
  with explicit `NavigatorState.reevaluateRoutes()` under the same Navigator
  policy path
- redirect-loop detection and deterministic failure behaviour
- races between in-flight guard/redirect work and newer navigation intents
- how imperative `push` and hierarchy-changing `go` use the guard pipeline,
  with Phase 14E ingress using that same pipeline later
- how route results behave if entry is redirected or policy fails

Authentication is one use case, not the ownership model. The same guard mechanism
must be capable of representing policies such as onboarding completion, permissions,
roles/entitlements or application-defined access checks without adding separate
navigation subsystems.

When a protected destination redirects to an intermediate route such as login, the
router must be able to preserve the intended destination so a successful flow can
resume deterministically:

```text
/orders/500
    ↓ guard
/login
    ↓ success
/orders/500
```

ADR-0031's accepted 2026-10-07 correction keeps the original redirected intent
inside Navigator. A `refreshListenable` notification automatically retries it;
applications do not handle continuation tokens. This remains generic policy,
not an authentication-specific service.
The same day's project-owner result amendment keeps a redirected `pushPath<T>`
or `replacePath<T>` caller Future privately pending while redirect routes are
current. Only the admitted original destination's real route lifetime can
eventually supply `T`; dismissal of the redirect flow before admission
completes the pending caller with `null` after native settlement.

### Route presentation: page, modal and sheet

Phase 14 must define route presentation as part of navigation mechanics.

Illustrative syntax only:

```dart
NativeRoute(
  path: 'filters', // Child of an explicit base-page NativeRoute.
  presentation: NavigationPresentation.sheet,
  builder: (context, state) => const FiltersPage(),
)
```

At minimum, investigate and explicitly admit or defer presentation intents equivalent
to:

- `page`
- `modal`
- `sheet`

The same logical route model should drive native presentation on both platforms while
allowing each platform to use its genuine presentation behaviour.

Conceptually:

```text
NavigationPresentation.page
    iOS     → normal native navigation presentation
    Android → normal native screen presentation

NavigationPresentation.modal
    iOS     → native modal presentation
    Android → native modal/full-screen presentation chosen by the host contract

NavigationPresentation.sheet
    iOS     → native sheet presentation
    Android → native bottom-sheet presentation
```

Do not require iOS and Android presentations to look identical. Presentation is an
intent that maps to the appropriate native mechanism on each platform.

The ADR must specify:

- how presentation metadata participates in route-stack reconciliation
- that presentation style alone does not redefine route identity
- push/pop/result semantics for pages, modals and sheets
- whether deep links may construct modal/sheet routes and, if so, how their parent
  route hierarchy is built
- programmatic dismissal and native interactive dismissal
- lifecycle ordering when a presented route appears, disappears, is cancelled or is
  replaced
- focus, keyboard, selection and accessibility hand-off for presented routes
- races between native interactive dismissal and Dart navigation commands
- whether nested navigation inside a presented modal/sheet is admitted or deferred
- how presentation behaves across viewport/orientation changes

Native interactive dismissal must reconcile at commit/cancel boundaries:

```text
native dismissal begins
    ↓
gesture cancelled
    ↓
Dart route remains
```

```text
native dismissal begins
    ↓
gesture completes
    ↓
Dart route is removed exactly once
```

Advanced presentation styling and design-system policy are deferred to Phase 15.
Examples include sheet detents, Material 3 Expressive styling, Liquid Glass styling,
navigation chrome and other visual treatment. Phase 14 establishes the route,
lifecycle, presentation and dismissal mechanics those features depend on.

The architecture should leave room for future adaptive presentation without requiring
it in Phase 14. For example, a future policy may choose a sheet in a compact
environment and another native presentation in a regular-width environment while
preserving the same logical route identity.

### Native navigation, back/dismiss protocol and acceptance

Specify native controller integration, page visibility, focus/keyboard hand-off,
selection cleanup, event ordering and hot restart. Native transitions and their
interactive correctness belong here, even though their visual styling evolves in
Phase 15.

The back protocol must cover iOS interactive swipe completion/cancellation and
Android system/predictive-back integration on supported platform versions. A
cancelled gesture retains the route; a completed transition commits exactly once.
Define back eligibility before an interactive gesture begins and test races with
programmatic navigation.

The same commit/cancel discipline applies to native modal/sheet dismissal. A native
back or dismiss action must never create a second authoritative stack or cause Dart
and the native host to pop/dismiss the same route twice.

### Exit criteria

- accepted ADR documents ownership, router contract, identity, guards, presentation
  semantics and supported scope
- push/pop/replace, results and declarative reconciliation are deterministic
- nested parameters and cold/warm deep links have route-stack acceptance tests
- generic route guards are supported for the admitted surface and can protect a route
  subtree without authentication-specific coupling
- protected-route redirects preserve and automatically retry the original intent
  through the accepted Navigator-owned policy contract
- redirect loops, asynchronous navigation races and guard/navigation races are
  deterministic and tested for the admitted surface
- page/modal/sheet presentation uses genuine native host mechanisms on both platforms
  for the admitted presentation surface
- route results behave consistently across pages, modals and sheets
- cancelled/completed native back transitions keep Dart and native state coherent
- cancelled/completed native modal/sheet dismissals keep Dart and native state
  coherent and commit route removal exactly once
- compatible routes preserve state and native identity where semantics permit;
  removed routes dispose exactly once
- focus, keyboard, selection and callbacks follow route lifecycle and presentation
  transitions correctly
- a minimal alternative router works entirely through public extension points
- `Navigator.of(context)` resolves the nearest navigation scope and supports the
  admitted direct/path/named operations without requiring a global Navigator/router
- nested/shell navigation tests prove that context-scoped lookup reaches the intended
  Navigator when more than one navigation scope exists for the admitted surface
- routes navigate and present on both native hosts without requiring Scaffold or
  navigation chrome
- advanced presentation styling remains a Phase 15 concern and does not alter the
  Phase 14 routing contract
- restoration, shell routes, independent tab stacks, nested modal navigators,
  adaptive-presentation policy and other deferred capabilities are explicitly listed

## Phase 15: Theme and Adaptive Design Systems

**Status: IN PROGRESS.** The approved minimum theme foundation and first
experimental Scaffold slice have completed acceptance. Remaining Stage 2 and
Stage 3 capabilities remain proposals requiring separate approval. See the
[theme record](tasks/phase_15a_theme_foundation_preimplementation.md),
[rotation correction](tasks/phase_15_ios_rotation.md) and
[final Scaffold acceptance](tasks/phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction).

One phase owns the theme foundation, optional Scaffold, Material 3 Expressive on
Android and iOS Liquid Glass. Implement in internal stages so the common contracts
are proven before platform-specific styling is frozen.

Dependencies: layout primitives, Phase 9 decoration/composition, Phase 10 viewport
and environment, Phase 11 scrolling, Phase 13 input and Phase 14 navigation.

### Stage 1: Theme foundation

- inherited theme propagation with precise dependency tracking/invalidation
- colour, typography, shape, spacing and component tokens
- light/dark mode, system appearance changes and explicit application overrides
- platform-adaptive defaults and component-level overrides
- accessibility preferences, text scaling, contrast and reduced-motion policies
- explicit platform/version capability and fallback policy

Theme changes must invalidate measurement when typography or other metrics change,
while render-only changes avoid unnecessary layout and native recreation.
Theme tokens and component overrides remain subject to the native-capability gate. Phase 15 must not introduce a cross-platform selection-highlight colour merely for Flutter parity while Phase 12 records no equivalent UIKit selectable-text property; native selection appearance remains platform-owned unless that capability audit changes.

### Stage 2: Optional Scaffold and screen composition

`Scaffold` is an optional screen-composition widget. Routes can present any widget
without requiring Scaffold. Scaffold does not own routing or a second page stack.

Define:

- body, `appBar` and `bottomNavigationBar` generic application-widget slots
- floating-action placement and page-level overlay coordination
- safe-area consumption and keyboard-avoidance policies
- body extension behind translucent bars and explicit content insets
- interaction with scrolling, text scale, rotation and viewport changes
- page lifecycle integration without coupling navigation to visual components

Reuse existing Dart layout/composition primitives. Do not introduce an independent
layout engine. Add native wrappers only where their semantic purpose is documented.
Native chrome must report occupied/obscured regions through an explicit contract;
test that Scaffold, bars and SafeArea do not apply the same inset twice.

### Stage 3: Adaptive controls and platform design systems

Revisit the foundational text-only Button explicitly. It is not the final content
or styling contract.

Define and implement the admitted surface for:

- text, icon, icon-with-label, loading indicator and arbitrary button child content
- convenient text-only construction alongside richer content, with clear exclusivity
  rules and compatibility/migration policy
- button variants, sizes, shapes and pressed/focused/disabled/selected/loading states
- app/top bars, tab/bottom bars and other admitted adaptive controls
- Material 3 Expressive appearance and interaction on Android
- Liquid Glass appearance and interaction on supported iOS versions
- native feedback, component animations, accessibility and semantic actions

Specify how custom button content integrates with native control measurement,
hit-testing, focus, state feedback and accessibility before freezing its API.
Do not assume any arbitrary subtree can be inserted into a native control unchanged.

Verify current native APIs and dependencies during implementation. Record supported
OS/SDK versions and explicit fallbacks. Preserve genuine native material/control
behaviour where supported rather than substituting a generic blur or rounded box.
Dart continues to own structural layout; platform-owned control internals and
presentation effects require explicit boundaries.

Navigation transitions and back correctness remain Phase 14 responsibilities.
This phase styles navigation chrome and integrates it with Scaffold without
changing the routing contract. Classify additional controls and advanced effects
as supported or deferred instead of implicitly promising an entire component set.

Exit criteria:

- theme changes propagate precisely, including metric-changing typography updates
- optional Scaffold works with and without bars, with correct inset consumption
- full-screen routes work without Scaffold
- keyboard, rotation, scrolling and translucent-bar composition are tested
- richer Button content and state changes preserve compatible native identity
- admitted controls have real iOS and Android visual/interaction acceptance
- platform capabilities, fallbacks and accessibility behaviour are documented/tested
- built-in and third-party routers remain independent of visual design components
- supported surface documentation distinguishes implemented APIs from proposals

### Stage 3 follow-up: standalone SearchBar

**Status: PLANNED — documentation and bounded native-mapping assessment only,
2026-11-03. No implementation or API admission approved. Phase 15 remains open.**

Allow an application-positioned search entry in ordinary content, including a
screen without `AppBar.search` or an AppBar. Preserve every existing AppBar search
default, placement/entry option and behavior. Reuse the current search controller,
query events, results composition, retention/disposal and native presentation;
do not add a search engine, results renderer, navigation coordinator or
synchronization mechanism.

The [existing AppBar composition plan](reports/appbar-widget-composition-scope-2026-11-03.md#standalone-searchbar--planning-and-native-mapping-assessment)
contains proposed usage, entry/editor/results distinctions, ownership,
duplicate-entry rules, platform mappings, runtime limits, bounded probes and the
approval ledger. The [complete pinned SearchBar audit](API_FIDELITY.md#standalone-searchbar--proposed-api-audit-2026-11-03)
classifies the Flutter surface; proposed admission is not implemented support.
ADR-0044's [planning addendum](adr/0044-adaptive-native-appbar-search.md#standalone-searchbar-planning-addendum-2026-11-03--not-approved)
preserves its accepted decisions, especially retirement of the iOS inline title
field. Standalone content placement does not admit SearchBar in toolbar slots.

Dependencies: Stage 1 theme/intrinsic invalidation, ordinary Dart layout and
reconciliation, Phase 13 editing, ADR-0044 search/results/cleanup and Phase 14's
existing route/presentation ownership. ADR-0045 hosting is relevant precedent,
not permission to host another editor in an AppBar slot.

Completion requires later approval of the exact public API, content-owner and
entry association, capability/wire and native compatibility decisions; resolution
of the listed narrow mapping questions; independent Flutter semantics and native
references; actual input/accessibility, retained-update, teardown, theme and
reload/restart evidence on both platforms and declared runtime branches. Repeat
the complete API audit and update supported-surface status only after checks
pass. Record deferred/not-admitted properties separately. No checkbox or Phase 15
exit criterion is completed by this planning entry.

### Separate follow-up: framework error content

**Status: PLANNED; separate investigation and implementation approval required.**
Record Option B from the
[ADR-0023 handshake decision](adr/0023-native-navigation-and-routing.md#accepted-correction-current-generation-readiness-and-recovery--2026-10-13)
as a framework-wide follow-up for error content on application build **and layout**
exceptions. It is outside the accepted Option C navigation recovery correction
and is not a prerequisite for that decision's acceptance.

Define which recoverable failures can publish valid framework error content,
how the original exception remains reported, and what happens if error-content
layout or native commit also fails. Build-error substitution alone must not be
claimed as layout-error recovery. Separately decide whether successfully committed
error content permits a route transition to complete instead of rolling back;
do not silently change Option C's failed-preparation guarantee. Preserve canonical
publication, native interaction ownership and current-generation validation.
No public error-widget API, production implementation or navigation-policy change
is approved by recording this item.

### Future investigation: native shape decoration and custom painting

Recorded at the owner's request on 8 November 2026 for later proposal work;
unscheduled and not an implementation or public-API admission. The motivating
case is a rounded chat bubble with a curved tail, dynamic theme colors and real
child widgets, without image-backed shape artwork. The owner clarified that
historical approval wording must not be treated as approval of raster bubbles.

Investigate two complementary authoring approaches together:

- Declarative shapes through the existing `DecoratedBox` decoration owner.
  Compare a bounded callout descriptor with an audited `ShapeDecoration` /
  shape-abstraction approach before selecting names or signatures.
- Application-defined drawing through a native-backed `CustomPaint` /
  `CustomPainter` approach, using Core Graphics/Core Animation on iOS and
  Android Canvas/Path rather than requiring image assets or a separate Skia
  renderer. These names describe the investigation target, not admitted APIs.

Both approaches should preserve Natively structural layout and real native child
controls. Investigate whether reusable native geometry facilities can serve both
without duplicate geometry/update systems or forcing existing decorations through
a general painter. A shared foundation is a design question, not an approved
new abstraction. Search existing decoration, shape, property transport and native
layer/drawable owners first; justify any new abstraction and its owning module.

The proposal must establish sizing and tight-constraint geometry, content padding,
RTL/tail placement, dynamic fill updates, background/foreground ordering, clipping
versus filling, hit testing, accessibility, repaint invalidation, retained identity,
disposal, and development/FFI transport equivalence. Define independent geometry,
native rendering, public-semantic and lifecycle validation on supported runtimes.
Do not replace the image workaround with overlapping decorative fragments or
image masks to avoid resolving the shape contract.

Before implementation, complete the pinned-baseline API-fidelity audits for any
Flutter-like surface and present the architecture/API proposal for owner review.
The current [native capability policy](PLATFORM_CAPABILITIES.md#custom-painting)
and [ADR-0006](adr/0006-native-first-capability-model.md) still govern: a general
graphics surface requires its own isolated module and approved ADR. Review
[ADR-0015](adr/0015-box-decoration-and-container-composition.md) for decoration
extensions. This roadmap item changes neither those boundaries nor supported
surface status, and does not authorize changing the chat implementation.

Public precedent: DartNative's [native canvas example](https://github.com/DartNative/dartnative/blob/f29f38b2a01c0ddbde3ed9e0eb54d73f18694464/tutorials/native_canvas/lib/screens/custom_paint_demo.dart)
demonstrates Dart path construction and fill/stroke operations; its
[architecture documentation](https://github.com/DartNative/dartnative/blob/f29f38b2a01c0ddbde3ed9e0eb54d73f18694464/docs/architecture.md#custom-painting)
describes native platform backends. This is public API/documentation precedent,
not independently verified private engine implementation or permission to copy
proprietary code. Recheck relevant platform contracts during the scoped proposal.

## Phase 16: Platform-Specific UI Authoring

**Status: PLANNED; file-resolution rules, API names and signatures remain proposals.**

Phase 16 adds an optional platform-first authoring layer for screens or components
that should deliberately follow iOS or Android design idioms more closely than the
portable `package:natively` surface.

The default Natively programming model remains cross-platform. Platform-specific
source files are an escape hatch, not a requirement and not a replacement for the
portable widget API.

Dependencies: Phase 10 environment and viewport semantics, Phase 11 scrolling,
Phase 13 input, Phase 14 navigation and Phase 15 theme/adaptive design systems.

### Stage 1: Platform-specific source resolution

Create and accept a dedicated ADR/spec before freezing source-resolution behaviour.
The target developer experience is conceptually:

```text
profile_screen.dart
profile_screen.ios.dart
profile_screen.android.dart
```

with deterministic target selection:

```text
iOS build
    profile_screen.ios.dart
        ↓ fallback when no iOS override exists
    profile_screen.dart

Android build
    profile_screen.android.dart
        ↓ fallback when no Android override exists
    profile_screen.dart
```

Application code should continue to depend on one logical screen/component import
rather than performing runtime platform checks throughout the widget tree.

The ADR must define:

- exact filename precedence and fallback rules
- how stable logical imports resolve without requiring application-level
  `Platform.isIOS` / `Platform.isAndroid` branches
- whether resolution is implemented by the Natively CLI/build graph, generated
  entry points, package configuration or another deterministic build-time mechanism
- package-boundary behaviour and whether platform variants may live in dependencies
- diagnostics for missing, conflicting or incompatible variants
- symbol/API compatibility expectations between fallback and platform overrides
- hot reload, hot restart and incremental-build behaviour
- test-target selection and deterministic CI coverage for both platforms
- analyser, formatter, IDE and language-server behaviour before the feature is
  considered stable

Do not require users to understand or edit generated resolution machinery directly.
The final mechanism must remain reproducible under `natively run`, `natively build`
and generated-project CI.

### Stage 2: iOS-native authoring surface

Introduce an iOS-specific Dart authoring surface whose concepts intentionally feel
familiar to SwiftUI developers while remaining valid Dart.

Illustrative import and API shape only:

```dart
import 'package:natively/swiftui.dart';

class SettingsScreen extends SwiftUIView {
  @override
  View body() {
    return NavigationStack(
      content: List(
        children: [
          Section(
            header: Text('Account'),
            children: [
              NavigationLink(
                destination: ProfileScreen(),
                label: Text('Profile'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
```

The admitted surface may include concepts such as:

- `VStack`, `HStack` and `ZStack`
- `Text`, `Image` and `Button`
- `NavigationStack` and `NavigationLink`
- `List`, `Section` and `ScrollView`
- SwiftUI-like modifier composition where Dart syntax can represent it clearly
- iOS-specific presentation, navigation chrome and control variants admitted by
  the underlying Natively runtime

The API should preserve iOS-native behaviour and terminology where practical rather
than presenting a generic cross-platform control with an iOS skin.

### Stage 3: Android-native authoring surface

Introduce an Android-specific Dart authoring surface whose concepts intentionally
feel familiar to Jetpack Compose developers while remaining valid Dart.

Illustrative import and API shape only:

```dart
import 'package:natively/compose.dart';

class SettingsScreen extends Composable {
  @override
  Widget content() {
    return Scaffold(
      appBar: TopAppBar(
        title: Text('Settings'),
      ),
      content: LazyColumn(
        modifier: Modifier()
            .fillMaxSize()
            .padding(16),
        children: [
          Text('Account'),
        ],
      ),
    );
  }
}
```

The admitted surface may include concepts such as:

- `Column`, `Row` and `Box`
- `Text`, `Image` and `Button`
- `Scaffold`, app bars and floating actions
- `LazyColumn` / `LazyRow` where Phase 11's lazy-list architecture supports them
- `Modifier` composition
- `MaterialTheme` and Android-specific controls/design-system behaviour admitted
  by Phase 15

The API should preserve Android-native behaviour and terminology where practical
rather than presenting a generic cross-platform control with an Android skin.

### Shared lifecycle and interoperability contract

Platform-specific screens remain part of the same Natively application lifecycle.
They must integrate with the established framework/runtime contracts rather than
forming independent application frameworks inside one process.

Specify:

- Element/State ownership and disposal across portable and platform-specific screens
- navigation interoperability with Phase 14, including route results and back
  gestures
- environment propagation, safe areas/insets, text scale and orientation
- focus, selection, keyboard/IME and clipboard interoperability
- theme/design-system hand-off from Phase 15
- event ordering and native callback reentrancy
- native identity preservation across compatible rebuilds
- transitions between portable `package:natively` screens and platform-specific
  screens without duplicating route or lifecycle state

A platform-specific source override should be able to replace only the screen or
component that needs it. The rest of the application may continue to use portable
Natively widgets and shared Dart business logic.

### Architectural boundary

This phase changes the authoring experience, not Natively's existing ownership model
by default.

- Dart remains authoritative for Natively structural layout semantics unless a
  separately accepted ADR explicitly introduces a different ownership boundary.
- `package:natively/swiftui.dart` and `package:natively/compose.dart` must map as
  directly as practical to genuine platform concepts, but must not silently make
  SwiftUI or Jetpack Compose independent competing layout/navigation authorities.
- Direct hosting of SwiftUI or Compose subtrees, if later admitted, requires an
  explicit specification for layout, measurement, lifecycle, state, navigation,
  accessibility and native-view ownership rather than being implied by API naming.
- Platform-specific APIs must not be thin visual aliases that behave materially
  differently from the native concepts their names imply.
- Shared Dart models, services, state and domain logic must remain reusable from
  portable, iOS-specific and Android-specific UI code.

### Exit criteria

- accepted ADR defines deterministic `.ios.dart` / `.android.dart` resolution,
  fallback behaviour, diagnostics and build/analyser integration
- a generated application can mix portable screens with iOS- and Android-specific
  overrides without application-level runtime platform branching
- iOS builds select iOS overrides and Android builds select Android overrides while
  the portable `.dart` implementation remains the fallback
- hot reload/restart and incremental builds select the correct target sources
- the initial `swiftui.dart` surface demonstrates native-feeling iOS composition,
  navigation and control behaviour on a real iOS host
- the initial `compose.dart` surface demonstrates native-feeling Android composition,
  navigation and control behaviour on a real Android host
- portable and platform-specific screens interoperate through the same navigation,
  lifecycle, environment, focus/input and state contracts
- compatible updates preserve native identity and do not create duplicate native or
  route ownership
- the supported surface clearly distinguishes SwiftUI/Compose-inspired Dart APIs
  from APIs or semantics that Natively does not implement
- source-resolution and authoring contracts are proven before Phase 17 freezes
  third-party package/plugin integration rules

## Phase 17: Package & Plugin Ecosystem

Freeze native plugin APIs only after core framework, runtime, host, and ABI
patterns are proven.

See `docs/PACKAGE_ECOSYSTEM.md`.

This phase establishes two supported extension categories:

1. Dart-only Natively packages that compose the public `package:natively` API.
2. Native Natively packages/plugins that integrate platform-native behaviour
   through explicit Natively-owned extension contracts.

### Public package dependency policy

Define and verify:

- the supported dependency surface for third-party Dart packages
- how third-party packages declare Natively version compatibility
- how application and package dependency resolution avoids incompatible duplicate
  Natively framework instances
- the transition from the Pre-Phase-6 project-local `natively_sdk/` snapshot to
  the intended package distribution model
- which internal packages remain implementation details

Default rule:

```text
third-party package
        ↓
package:natively
```

Third-party packages must not treat `natively_engine`, `natively_runtime`,
`natively_ffi`, native-host internals, or Flutter Zero as public extension APIs.

### Dart-only package support

Prove that an external Dart-only package can:

- depend only on the public Natively API
- define reusable Natively widgets and framework behaviour
- be consumed by an app created with `natively create`
- resolve and build outside the Natively repository
- work on iOS and Android without native package integration

### Native package/plugin support

Before admitting native plugins, create a dedicated ADR that defines:

- plugin discovery/registration
- lifecycle
- platform capability declaration
- native build integration
- ABI/version compatibility
- event delivery
- binary transport integration
- native-view registration rules
- interaction with hot reload/hot restart
- package signing/distribution expectations where relevant

Exit criteria:

- external Dart-only package acceptance passes outside the Natively monorepo
- native plugin architecture has an accepted ADR before public APIs are frozen
- an example native plugin can integrate through Natively-owned contracts without
  importing Flutter Zero internals
- package versioning and compatibility rules are documented and tested

### Phase15 scoped update — application MenuAnchor, 4 November 2026

ADR-0047 D1–D4 is implemented experimentally: Flutter-shaped bounded MenuAnchor /
MenuController and native row declarations; ordinary-button nativeMenu removed.
Native Android Compose Expressive and UIKit presenters/anchors/lifecycle remain the
owners. AppCompat automatic overflow is retained. The implemented UIKit
fallback/More wrapper adds a native activation; its earlier approval does not
resolve the owner's latest direct-opening requirement. Visible older-runtime
admission remains open, and F1 is rejected. D5 public size API remains unapproved.
The [existing-owner fitting correction](tasks/app_bar_native_menu_2026-11-03/implementation/content-only-fitting-2026-11-04/README.md)
adds fresh26.4/27.0 matched native/application evidence for implicit default and
filled icons/live avatars, while preserving ordinary system items, direct opening,
explicit factories and redundant-background suppression. F2 is not implemented.

Current public examples, complete pinned API classification, exact inventory,
fresh application input versus reused independent references, inspected visual/motion
evidence and actual release costs are linked from the
[implementation report](tasks/app_bar_native_menu_2026-11-03/implementation/README.md).
The [approved rapid-reopening correction](tasks/app_bar_native_menu_2026-11-03/implementation/rapid-reopen-2026-11-04/README.md)
adds native completion-authority regressions, matched UIKit transitions, actual
26.4/27.0 and authorized XS18.7.11 release input, plus Android keyboard, overflow
and reload/restart evidence. Full assistive traversal, iOS16–17.3 application
execution, fallback admission and Phase15's separate completion requirements
remain open. The earlier
occupied-target failure remains historical evidence. The owner subsequently made
both modern simulators available; the [background follow-up](tasks/app_bar_native_menu_2026-11-03/implementation/ios-background-2026-11-04/README.md)
adds fresh26.4/27.0 application/reference input and native regressions for toolbar
background ownership, with no public API or interaction-ownership change.
No Phase15 completion or commit-readiness claim follows from this implementation.

### Phase15 scoped extension — body anchors and submenus, 4 November 2026

Owner-approved ADR-0047/0045 E1–E4 is implemented experimentally through the existing
menu, subtree and measurement owners. It adds eligible body triggers, live body
avatars with finite constraints, recursive SubmenuButton declarations, menu3 /
subtree2 capability negotiation and NATM/NATR23; mutation ABI8 remains unchanged.
[Current extension report](tasks/app_bar_native_menu_2026-11-03/body-submenus-2026-11-04/implementation.md)
separates fresh production checks from independent probes and unverified cases.
Full runtime/accessibility/reload acceptance and actual iOS16–17.3 input remain
open. This extension does not complete Phase15 or settle its fallback conflict.

### Phase15 scoped correction — rapid switching and implicit tonal fitting

Owner-approved ADR-0047 R2/T1 reuse the current menu completion authority and
contextual AppBar button/background owners. Fresh explicit cross-button intent
may reach UIKit after earlier button menus begin dismissal; matching completions
remain per controller. Eligible implicit filled-tonal icons/live content use the
existing content-only fitting and one isolated toolbar background in both slots;
explicit factories/groups and body fitting remain intact.
[Current focused evidence and limitations](tasks/app_bar_native_menu_2026-11-03/implementation/rapid-tonal-2026-11-04/README.md)
separate native tests, actual application input and independent UIKit references.
This correction does not settle older-runtime direct opening, full accessibility
acceptance or Phase15 completion.

The owner subsequently accepted T1/R2 as the bounded baseline. The
[rapid-navigation/menu follow-up](tasks/app_bar_native_menu_2026-11-03/implementation/rapid-navigation-2026-11-04/README.md)
adds actual Counter and generated-application navigation, explicit search and
resident reload/restart evidence. A separate automatic-search destination
preparation defect is recorded; N1 remains pending and unimplemented. Android,
older-runtime and full accessibility gaps remain explicit. Phase15 stays open.

### Phase15 scoped follow-up — menu positioning and remaining acceptance

The [5 November consolidated report](tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/README.md)
corrects Android content-scroll contamination of the native popup anchor through
the existing presenter; official native placement remains authoritative. It adds
independent red/green coordinate tests, current-route callback coverage, inspected
body/AppBar/scroll/RTL application input on Android and UIKit26.4/27.0, Android
D-pad/TalkBack checks with restored settings, and open-update/owner-removal flows.
The formerly unexplained rapid contact reached Dart and met existing route
authority rejection. No navigation/public API/ABI mapping change was made.
The [actual-input continuation](tasks/app_bar_native_menu_2026-11-03/implementation/remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md)
now verifies five eligible cross-page overlap sequences, both directions and
AppBar/body icon/live-avatar switching. Older completions leave the current menu
intact. Matched native Android keyboard/submenu/dismissal checks pass; UIKit
Return/Escape attempts are limited by verified driver delivery. Manual UIKit
VoiceOver, actual hardware-keyboard checks and iOS16–17.3 execution remain open.
The owner declines older-runtime access/download. N1 stays pending/unimplemented;
Phase15 and complete menu acceptance remain open.

### Phase15 approved initial menu availability — 5 November 2026

The owner approves initial MenuAnchor/MenuController support on Android24+ and
iOS17.4+. iOS16–17.3 reports menu capability0 without changing Natively's minimum16.
Applications choose a meaningful alternative through the existing capability
snapshot before declaring an unavailable anchor. The rejected visible edit-wrapper
fallback is removed; separately approved automatic overflow remains unchanged.
This supersedes older-runtime execution as a blocker for the initial scope, not
its unproven mapping/execution. The [current availability report](tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/README.md)
tracks the prepared older-runtime follow-up and distinguishes fresh checks from
reused overlap/native evidence. Manual UIKit VoiceOver and hardware-keyboard
acceptance were unverified at that amendment; the later owner confirmation below
accepts them as satisfactory without inferred per-case evidence. N1 stays
pending/unimplemented; Phase15 stays open.

### Phase15 MenuItemButton styling continuation — 5 November 2026

Owner-approved ADR-0047 S1–S3 adds the bounded native ButtonStyle projection and
menu descriptor/capability4 through existing owners. The [consolidated styling report](tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/README.md)
records the implemented per-platform mapping, defaults, no-ops and clearing,
52 Dart / 27 transport / 8 Android / 60 UIKit passing tests, and inspected actual
application/native-reference input and visuals. It is not an exported commit validation.
Checkbox/Submenu styles and full Flutter menu styling remain outside admission.
The supplemental search-group/retained-avatar fixes remain part of the baseline.
Manual UIKit keyboard and VoiceOver are owner-confirmed; no individual results are
invented. Initial Android24+/UIKit17.4+ availability is unchanged. N1 remains
pending and unimplemented. This does not complete Phase15.

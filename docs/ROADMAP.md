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
direction in `docs/PACKAGE_ECOSYSTEM.md` and is admitted in Phase 13.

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
## Phase 6: Native text measurement & foundational text styling

**Status: IN PROGRESS — repair review**

Phase 6 replaces fake/explicit production text sizing with native text measurement
while preserving Dart-owned structural layout.

Repair verification completed on 2026-09-14: canonical verification, Swift and Android unit tests, real Counter XCTest/instrumentation, and both fresh generated-app builds and native acceptance passed. See `docs/reports/phase_6_repair_acceptance.md`. The status remains IN PROGRESS pending acceptance of the completion recommendation; this report does not promote public APIs or close PERF-006. Generic cross-node batching remains limited to independently known constraints.

Native measurement is a **leaf capability**. UIKit and Android may determine the
intrinsic size of a text leaf, but they must not own Natively structural layout,
parent positioning, flex allocation, or subtree geometry.

### Measurement execution model

Before implementation, define and test the text-measurement execution model.

The layout contract should remain synchronous and deterministic from the point of
view of Natively layout:

```text
layout needs text size
        ↓
resolve measurement
        ↓
continue/finalise layout
```

Do not expose a naive `Future<Size>` intrinsic-measurement contract that requires
mounting guessed geometry and correcting it later.

Synchronous layout semantics do **not** imply one FFI call per `Text`.

Prefer:

```text
layout pass
    ↓
measurement cache lookup
    ├── hit → Size
    └── miss
          ↓
      collect requests
          ↓
      batch native measurement
          ↓
      populate cache
          ↓
      continue or deterministically rerun affected layout work
```

The exact internal pass/batching mechanism must be documented before the public
measurement contract is frozen.

The design must define:

- cache-hit behaviour
- cache-miss behaviour
- batch formation
- expected FFI crossings per measurement pass
- required platform thread for host measurement
- reentrancy rules
- failure behaviour
- how unresolved measurements are represented internally, if needed
- how affected layout work resumes after a measurement batch

### Foundational `TextStyle`

Introduce the first deliberate text-style model needed to prove correct
measurement/render invalidation.

Keep the public surface intentionally small and limited to properties required by
this phase.

Initial properties may include:

- `color`
- `fontSize`
- `fontWeight`
- `fontStyle`
- `fontFamily`
- `letterSpacing`
- `height`

Do not attempt to implement the complete Flutter `TextStyle` API in this phase.

Every admitted style property must be classified as either:

1. **measurement-affecting**, or
2. **render-only**.

Conceptually:

```text
TextStyle
    ├── measurement identity
    │     ├── fontSize
    │     ├── fontWeight
    │     ├── fontStyle
    │     ├── fontFamily
    │     ├── letterSpacing
    │     └── height
    │
    └── render-only state
          └── color
```

The exact classification must be based on actual platform text behaviour rather
than assumption.

### Measurement/style identity contract

Measurement and rendering must use the same effective native text-style
resolution.

Do not maintain separate style-conversion logic that can cause one style to be
measured and another to be rendered.

Conceptually:

```text
Natively TextStyle
        ↓
shared native style resolution
        ├── measurement
        └── rendering
```

The measurement identity must include every input that can change intrinsic text
geometry and exclude properties that cannot affect intrinsic size.

At minimum, the measurement model must account for the admitted equivalents of:

- text content
- measurement-affecting text style
- width constraint
- line-count constraint where supported
- relevant platform/environment identity

The cache design must be extensible to future environment inputs such as text
scale, directionality, locale, and platform typography changes without requiring
a new measurement architecture in Phase 9.

Phase 9 remains responsible for introducing the full environment propagation and
invalidation signals.

Until those later semantics are admitted, the Phase 6 production measurement path
must fail loudly rather than silently ignore `lineHeight`, `maxLines`, explicit
wrapping modes, non-default text scale, locale, or arbitrary measurement
properties. `maxHeight` remains a Dart post-measure constraint rather than part of
intrinsic text identity.

### Native host measurement

Implement:

- platform-neutral measurement request/result model
- iOS host text measurement
- Android host text measurement
- platform text-style adapters shared by measurement and rendering
- batch-oriented measurement transport where practical
- deterministic mapping from native measurement results back to requesting text
  leaves

iOS and Android may return different intrinsic sizes for the same logical
text/style when native platform typography differs.

Natively must preserve native text behaviour rather than manufacture
cross-platform pixel equality.

### Measurement cache and invalidation

Implement a measurement cache whose identity is based only on
measurement-affecting inputs.

Examples:

```text
text changes
    → invalidate measurement

fontSize changes
    → invalidate measurement

fontWeight changes
    → invalidate measurement when native metrics can change

available width changes
    → invalidate measurement

color changes
    → do NOT invalidate measurement
    → emit native render-property update only
```

A render-only style change must preserve:

- cached intrinsic measurement
- compatible Element identity
- compatible native control identity

while still producing the required native property mutation.

### Performance constraints

Production text measurement must not:

- use character-count/average-character-width heuristics
- perform an unconditional native measurement for every `Text` on every frame
- introduce one avoidable FFI crossing per text leaf when requests can be batched
- invalidate cached measurement for render-only changes
- allow native hosts to take ownership of structural layout

Fake measurement may remain available for isolated framework/layout tests where
the production native host is intentionally not present.

### Exit criteria

- [x] no production character-width heuristics (prohibited in production; fake measurement retained only in test harness)
- [x] layout observes deterministic/synchronous measurement semantics (no `Future<Size>` or post-mount geometry pop-in)
- [x] cache hits avoid native measurement (verified in `text_measurement_regression_test.dart` and benchmarks: 0 FFI calls)
- [x] cache misses can be resolved without exposing async intrinsic layout semantics (synchronous single-request resolution or an explicit independently constrained batch)
- [x] native measurement transport is cached and batch-oriented where applicable (`CachedIntrinsicMeasurementService` + wire protocol v1 `NATM`/`NATR`)
- [x] measurement and rendered style use the same effective native style resolution (`NativelyTextStyleResolver.swift` and `NativelyTextStyleResolver.kt`)
- [x] foundational `TextStyle` exists with every admitted property explicitly classified as measurement-affecting or render-only (`fontSize`, `fontWeight`, `fontStyle`, `fontFamily` vs `color`)
- [x] `color` is supported as a render-only text property (emits `textColor` native property mutation without touching layout)
- [x] changing only text color does not invalidate measurement (Scenario A regression test passing)
- [x] changing text or a measurement-affecting style property invalidates the appropriate cached measurement (Scenarios B & C regression tests passing)
- [x] render-only style updates preserve compatible native control identity (stable `NativeNodeId` and live `UILabel`/`TextView` instances)
- [x] iOS and Android measurement paths are independently tested (21 macOS Swift tests, Android Robolectric host tests, and real UIKit/TextView wrapping comparisons in platform acceptance)
- [x] cache design can incorporate future Phase 9 environment identity/invalidation without redesigning the measurement architecture (`MeasurementRequest.environmentVersion` extension point)
- [x] measurement remains a leaf capability, not ownership of structural layout (constraints go down, sizes go up, parents set positions)
- [ ] Phase 6-unadmitted measurement inputs fail loudly, `maxHeight` is post-measure only, and custom-family weight/style semantics pass the real UIKit acceptance after final contract hardening

### Post-review repair acceptance checklist — 2026-09-14

- [x] Canonical formatter, strict analyzer, architecture/hygiene, root, conformance and all package suites pass (`./tool/verify.sh`).
- [x] Swift package tests: 21 passed, zero failures (macOS/CoreText; separate from UIKit acceptance).
- [x] Android unit tests: 35 passed, zero failures.
- [x] Real iOS Simulator RunnerTests: 2 passed, including retained control identity/local update and UIKit wrapping comparison.
- [x] Real Android connected instrumentation: 2 passed, including retained control identity/default density and TextView wrapping comparison.
- [x] Completely fresh `natively create` application: project-local dependencies resolve and both native applications build.
- [x] Generated Xcode source phase includes and compiles `NativelyTextStyleResolver.swift` and `NativelyMeasurementHost.swift`.
- [x] Generated Android build compiles both measurement/style Kotlin classes.
- [x] Generated application native acceptance: 2 XCTest tests and 2 Android connected tests pass; generated Android unit suite also passes all 35 tests.
- [x] Canonical metric identity, equivalent defaults, true LRU, duplicate miss deduplication, render-only colour invalidation and per-result failure handling covered by source review/regressions.
- [x] Documentation limits batching claims to explicit independent batches; historical synthetic timings are not claimed as repaired native performance.
- [ ] Representative physical-device native measurement profiling (PERF-006 remains OPEN; not established by simulator correctness).

Recommendation: Phase 6 can return to COMPLETE for this tested functional scope, with PERF-006 and the documented Phase 7/9 work retained separately. No public API is promoted from experimental.

## Phase 7: Flex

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

- extensive Flutter conformance suite
- property tests
- nested flex tests
- Row and Column behaviour match supported Flutter semantics
- Expanded/Flexible behaviour matches supported Flutter semantics
- unbounded constraint failures are tested explicitly

## Phase 8: Stack

Implement:

- Stack
- Positioned
- Stack parent data
- alignment
- positioned/non-positioned child interaction
- overflow behaviour for supported surface

Exit criteria:

- Stack geometry matches supported Flutter fixtures
- parent data updates are tested
- positioned child movement does not unnecessarily recreate native controls

## Phase 9: Environment and insets

Implement:

- safe area
- keyboard
- text scale
- directionality
- locale/typography environment inputs where required by admitted text semantics
- environment invalidation
- display metrics propagation

Phase 9 supplies the live environment signals used by the Phase 6 text
measurement identity/cache. It must extend that identity rather than replacing
the Phase 6 measurement architecture.

Exit criteria:

- environment changes invalidate only affected layout/render state
- safe-area changes propagate correctly
- keyboard inset changes are tested
- text scale participates in measurement invalidation
- directionality-dependent layout is tested

## Phase 10: Scrolling

Start with a simple native scroll container.

Define clearly which responsibilities belong to:

- Dart layout
- native viewport/scroll mechanics
- event propagation
- content geometry
- offset synchronisation

Then design lazy-list architecture separately.

Do not infer lazy-list semantics from the simple scroll container.

Exit criteria:

- simple scroll container works on both native hosts
- content geometry remains Dart-owned where required
- scroll offset/events are observable from Dart
- no lazy-list API is frozen prematurely

## Phase 11: Native text input

Text input requires its own lifecycle/focus/selection specification.

Do not treat it as merely Text plus an event callback.

Implement only after defining:

- focus ownership
- selection model
- editing state
- IME interaction
- composing ranges
- platform callbacks
- Dart/native state synchronisation
- reset/hot-restart behaviour

Exit criteria:

- text editing lifecycle is deterministic
- selection and composing state round-trip correctly
- native controls remain the actual platform text-input controls
- reentrancy and update ordering are tested

## Phase 12: Navigation

Create a dedicated ADR/spec before implementation.

The specification must decide:

- navigation state ownership
- route identity
- native navigation-controller interaction
- lifecycle semantics
- back behaviour
- restoration expectations
- transition ownership
- deep-link integration boundaries

Do not implement navigation before the ADR is accepted.

## Phase 13: Package & Plugin Ecosystem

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

### Native plugin manifest and discovery

Define:

- plugin manifest/schema
- supported platform declarations
- plugin discovery after package resolution
- validation of plugin metadata
- deterministic generated registration
- unsupported-platform behaviour
- duplicate registration/type errors

Flutter Zero must remain an internal implementation detail rather than the
public plugin API.

### Plugin registration contract

Define a Natively-owned plugin registration API for capabilities such as:

- native-view type registration
- native method registration
- native event registration
- capability declaration/querying
- selected lifecycle participation

Plugins must not manipulate raw mutation buffers, private C ABI wire structures,
internal callback registries, engine reconciliation state, or native node tables
directly.

### Native-view integration

Define how a package-provided native view participates in:

```text
Widget
  ↓
Element
  ↓
NativeNode
  ↓
canonical mutation pipeline
  ↓
registered native implementation
  ├── UIKit view
  └── Android View
```

Package-defined native views must not introduce a parallel renderer.

Natively retains structural layout ownership. Native packages may provide
explicitly admitted leaf measurement capabilities, but must not make Auto Layout,
Android layout managers, Compose, Yoga, or another system authoritative for the
Natively structural tree.

### Plugin lifecycle

Define selected public lifecycle contracts for native packages, including where
appropriate:

- registration
- application start
- reassemble
- hot restart
- host recreation
- shutdown/disposal
- foreground/background transitions

Plugins must receive lifecycle through Natively-owned abstractions and must not
hook Flutter Zero internals directly.

### Platform build integration

Define deterministic package-native integration for:

- Android Gradle builds
- JNI/CMake where required
- Kotlin/Java sources
- iOS Xcode builds
- Swift/Objective-C sources
- native dependency resolution
- generated plugin registration

Ordinary package installation must not require application developers to
manually edit native host files.

### Versioning and compatibility

Define and distinguish as needed:

- Natively framework API compatibility
- native host ABI compatibility
- plugin API compatibility
- native-view/plugin protocol compatibility

Incompatible native plugins must fail clearly before undefined native behaviour
or crashes.

### Package testing harness

Provide test infrastructure for package authors covering:

- Dart-only package tests
- plugin manifest validation
- registration tests
- native-view integration tests
- lifecycle tests
- compatibility/version mismatch tests
- iOS and Android native acceptance

### External package acceptance

Create an external Dart-only fixture package outside the Natively repository and
prove:

```text
external Dart package
        ↓
public package:natively only
        ↓
app created with natively create
        ↓
iOS + Android build/acceptance
```

Create an external native fixture package outside the Natively repository with:

- a Dart widget/API
- an Android native View
- an iOS native UIView

Prove:

```text
package resolution
        ↓
plugin discovery
        ↓
native build integration
        ↓
registration
        ↓
native view creation
        ↓
Dart-owned geometry
        ↓
native event
        ↓
Dart callback
        ↓
State update
        ↓
canonical mutation pipeline
```

The same logical package API must work on iOS and Android.

### Architectural constraints

Do not make the plugin layer a dependency sink.

Third-party packages and plugins must not:

- bypass framework reconciliation
- bypass the native model or canonical mutation pipeline
- take ownership of Natively structural layout
- depend directly on private FFI transport
- depend directly on runtime implementation details
- hook Flutter Zero as a public API
- use phase-specific acceptance symbols as production contracts

Any new extension point that crosses an existing module boundary requires an ADR
before the affected architecture is frozen.

Exit criteria:

- public third-party package dependency policy is documented and tested
- an external Dart-only Natively package works on iOS and Android
- plugin manifest and discovery contracts are versioned
- plugin registration ownership boundaries are documented and machine-enforced
- native package build integration works without manual application host edits
- package-defined native views use the canonical native model/mutation pipeline
- plugin lifecycle contracts are deterministic and tested
- plugin/framework/host compatibility failures are explicit
- ABI/plugin versioning strategy exists
- external native fixture plugin works on iOS and Android
- plugins cannot bypass framework, layout, native-model, runtime, or transport invariants

## Release policy

Do not call Natively beta until:

- lifecycle is stable
- core layout invariants are stable
- mutation pipeline is stable
- both native hosts run canonical apps
- native text measurement is production-ready
- ABI versioning exists
- third-party package dependency and plugin compatibility rules are explicit
- external Dart-only and native package acceptance is backed by reproducible fixtures
- unsupported surface is explicit
- compatibility claims are backed by conformance fixtures
- startup/reset/reentrancy behaviour is documented and tested

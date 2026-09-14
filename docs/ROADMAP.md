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

**Status: IN REVIEW — local repair acceptance passed; remote CI NOT VERIFIED**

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
- [ ] Updated GitHub platform CI executed remotely: **NOT VERIFIED**.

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
- environment invalidation
- display metrics propagation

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

## Phase 13: Plugin SDK

Freeze only after core ABI patterns are proven.

Define:

- plugin registration
- lifecycle
- capability declaration
- FFI/native integration boundaries
- event delivery
- versioning
- compatibility rules

Do not make the plugin layer a dependency sink.

Exit criteria:

- ABI versioning strategy exists
- plugin ownership boundaries are documented
- plugins cannot bypass framework/native-model invariants
- example plugin works on iOS and Android

## Release policy

Do not call Natively beta until:

- lifecycle is stable
- core layout invariants are stable
- mutation pipeline is stable
- both native hosts run canonical apps
- native text measurement is production-ready
- ABI versioning exists
- unsupported surface is explicit
- compatibility claims are backed by conformance fixtures
- startup/reset/reentrancy behaviour is documented and tested

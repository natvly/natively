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

**Status: IN REVIEW (implemented, corrected, awaiting local verification/review/merge)**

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

- same semantic fixture passes
- native Button event updates Dart State
- stable TextView identity persists through compatible updates
- density conversion tested
- JNI threading tested
- startup readiness tested
- Android native layout systems do not own Natively structural layout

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

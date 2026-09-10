# Roadmap

The roadmap is ordered by architectural risk, not by demo attractiveness.

## Phase 0: Constitution

Deliver:

- repository structure
- AGENTS rules
- architecture docs
- ADR system
- dependency checks
- linting
- test harness

Exit criteria:

- a new contributor can identify ownership without reading implementation code

## Phase 1: Framework lifecycle

Implement:

- Widget
- Element
- StatelessWidget
- StatefulWidget
- State
- keys
- dirty scheduling

Exit criteria:

- counter-style rebuild works entirely in memory
- compatible updates preserve State
- incompatible updates dispose correctly
- keyed child movement is tested

## Phase 2: Layout kernel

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

Exit criteria:

- property/invariant suite passes
- Flutter conformance fixtures exist for supported primitives

## Phase 3: Native model and mutation engine

Implement:

- NativeNodeId
- native logical descriptors
- property model
- event model
- diffing
- mutation batch
- in-memory fake host

Exit criteria:

- property updates do not recreate controls unnecessarily
- transport is not yet required

## Phase 4: iOS vertical slice

Implement:

- runtime adapter
- C ABI
- UIKit host
- Text
- Button
- Column
- Padding
- event callback

Canonical app:

```text
Counter
```

Exit criteria:

- native UIButton event updates Dart State
- same UILabel identity persists through compatible updates
- geometry comes from Dart layout
- UIKit tree verified by integration test

## Phase 5: Android vertical slice

Implement equivalent Android host through FFI to C/C++ to JNI.

Exit criteria:

- same semantic fixture passes
- density conversion tested
- JNI threading tested

## Phase 6: Native text measurement

Implement:

- measurement request model
- host measurement
- cache
- invalidation

Exit criteria:

- no production character-width heuristics
- measurement and rendered style are guaranteed to match

## Phase 7: Flex

Implement:

- Flex
- Row
- Column
- Flexible
- Expanded
- main/cross alignment
- unbounded error cases

Exit criteria:

- extensive conformance suite
- property tests
- nested flex tests

## Phase 8: Stack

Implement:

- Stack
- Positioned
- Stack parent data
- alignment

## Phase 9: Environment and insets

Implement:

- safe area
- keyboard
- text scale
- directionality
- environment invalidation

## Phase 10: Scrolling

Start with a simple native scroll container.

Then design lazy-list architecture separately.

## Phase 11: Native text input

Text input requires its own lifecycle/focus/selection specification.

Do not treat it as merely Text plus an event callback.

## Phase 12: Navigation

Create a dedicated ADR/spec before implementation.

## Phase 13: Plugin SDK

Freeze only after core ABI patterns are proven.

## Release policy

Do not call Natively beta until:

- lifecycle is stable
- core layout invariants are stable
- mutation pipeline is stable
- both native hosts run canonical apps
- ABI versioning exists
- unsupported surface is explicit

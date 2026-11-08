# Approved reverse viewport anchoring — implementation and evidence

7 November 2026. Implemented in the existing native scroll owners on both
platforms. [Chat integration acceptance](../chat_example_2026-11-07/VIEWPORT_ANCHORING_VALIDATION.md)
is separate from these native regressions. The original Chat goal remains open.

## Cause and correction

The former idle reverse conversion kept logical distance from the content end
when viewport height changed. A history reader at physical 57 / logical 136 in
1062-point content and an 869-point viewport was moved to physical 370 when the
viewport became 556. That moved the same content upward by 313 points.

`NativelyScrollView` on iOS and Android now snapshots the initial geometry in its
existing frame/batch owner. A vertical reverse height-only change with unchanged
content, width, direction, mapping, reveal range and insets/density preserves an
idle history reader's physical coordinate, clamping to the new native range.
Logical zero continues to follow the content end. Existing native scroll
observations publish the resulting logical coordinate to Dart. Active native
tracking/dragging/deceleration/fling/status-bar scrolling adopts live physical
geometry; it never writes the old snapshot back over a gesture. Pending explicit
preparation and animator ownership remain authoritative. Commands/corrections
invalidate the resize snapshot. Content changes and horizontal/forward mapping
retain their prior path. N1 is unchanged.

The first integrated build exposed a second producer: rebuilding LazyViewport's
sparse prefix index changed floating-point addition order, yielding a correction
of -2.842e-14 for unchanged rows. That false CorrectScrollOffset invalidated the
native resize decision. The existing lazy owner now uses the same 1e-9 geometric
tolerance as measured extents before emitting a keyed correction. It does not
suppress a meaningful data edit, compare the full history or replay offsets.

Existing abstractions inspected:
- Native scroll frame/batch, logical mapping and observation owners on both platforms.
- LazyViewport's retained sparse extents, keyed reconciliation and correction producer.
- ScrollController, lazy delegate and Chat's revision-owned MessageRows.

Reason a new abstraction is necessary: none. The private geometry snapshot extends
the existing batch owner. No service, public API, opcode, queue, timer or animation
mechanism was introduced.

Ownership analysis:
- Dart owns content, keys, layout constraints and explicit scroll intent.
- Natively owns coordinate conversion and committed native frame batches.
- Native platform owns keyboard motion, physical scroll, bounce and active gestures.

Platform requirement being satisfied: viewport-only geometry must not displace an
idle history reader; native gestures remain authoritative.
Why existing ownership is insufficient: the old idle conversion introduced its
own physical displacement, and a numerically zero lazy command falsely overrode
the corrected owner. Both are fixed at their existing producers.

## Contract and Flutter boundary

Owner approval preceded the ADR-0017 section 4 and Native Hosts amendments, and
those amendments preceded production implementation. No public constructor changed.
Internal representation: batch/standalone initial geometry snapshot; eligibility
predicate; native physical preservation/clamping or existing end mapping; existing
logical scroll observation. It is not a retained intent or end-of-gesture replay.

Flutter API verified: existing ListView reverse/controller/delegate contracts;
no new Flutter-like API. Flutter baseline: 3.47.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviation: owner-approved idle history physical preservation during a
vertical reverse viewport-only resize. The pinned oracle preserves logical pixels
and moves the fixed row by -313. The earlier oracle and plain UIKit evidence are
reused without changing their historical checksums.

## Executed regressions

[evidence/implementation/PROVENANCE.json](evidence/implementation/PROVENANCE.json)
records exact source snapshots, red/green logs and hashes. Shared snapshots can
include concurrent hunks; this is not ownership of every diff in those files.

- iOS: five final focused tests pass. Before logs fail on the old resize mapping.
  Cover history/end/clamp, standalone repeated shrink/expand/reversal, live native
  gesture adoption, explicit commands and content/mapping exclusions.
- Android: five Robolectric tests pass after recompilation with --rerun-tasks;
  before logs fail. Cover density 2/2.5, physical/logical conversion, end/clamping,
  repeated resize, explicit/content/mapping exclusions and an active native fling.
- Dart: 50 focused Chat/list tests pass, including a failing-before fractional-row
  regression that inspects root pending mutations for false scroll commands.
  Focused analysis is clean. Dart formatting makes no further changes; source was
  visually reviewed for logical groups and readable widget composition.

The broader iOS class run is **not green**: 105 tests, one skipped, 13 assertion
failures across five tests. Exact failures are archived in ios-broader-failures.log:
`testHostHotPathsDoNotReadDiagnosticRegistryProjection` (2),
`testOnPressedUnregisterAndResetLifetime` (1), `testResetClearsAllHostState` (2),
`testSearchEnvironmentRefreshesKeyboardWithoutResultsRelayout` (5), and
`testSubtreeAssociationsRejectMalformedFinalGraphsBeforeEffects` (3).
The search fixture expects a posted notification endpoint to replace geometry while
a live native keyboard guide remains authoritative; it does not actually move the
guide. The other assertions touch shared registry/reset/subtree work. No isolated
clean baseline establishes these as pre-existing, and no unrelated production or
fixture changes were made to hide them. Full repository readiness is withheld.

## Reproduction commands

From native/ios, use the existing approved simulator only:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:NativelyIosTests/NativelyIosTests/testReverseViewportOnlyResizePreservesHistoryAndReportsNewLogicalPosition \
  -only-testing:NativelyIosTests/NativelyIosTests/testReverseViewportOnlyResizeFollowsNewestAndClampsHistory \
  -only-testing:NativelyIosTests/NativelyIosTests/testStandaloneReverseViewportResizesRetainReaderThroughRepeatedReversal \
  -only-testing:NativelyIosTests/NativelyIosTests/testReverseViewportResizeDoesNotOverrideCommandsContentOrMappingChanges \
  -only-testing:NativelyIosTests/NativelyIosTests/testViewportResizeAdoptsActiveNativeGestureWithoutWritingSnapshot
```

From examples/chat/android, after the normal Chat APK build:

```sh
./gradlew :app:testDebugUnitTest \
  --tests com.natively.android.ScrollViewportAnchoringTest \
  -x compileFlutterBuildDebug --rerun-tasks
```

The skipped Flutter compile avoids another session's shared startup lock; Kotlin,
Java and tests were recompiled. The earlier invocation blocked at that lock was
stopped without interrupting the other Flutter process. A first independent command
used a nonexistent task exclusion and failed; it is not counted as validation.
Normal iOS/Android application builds and actual motion checks are recorded by Chat.
Tests establish mapping and ownership requirements, not measured scrolling speed.

# Disposal focused review follow-up — 2026-10-29

The cleanup-specific scoped-retirement protection regression and the UIKit
interrupted-opening harness correction are closed by the focused checks below.
**No production behavior or protocol was changed in this follow-up.** Default
completed-dismissal disposal remains the implemented policy. Optional results
retention was a separate proposal at this checkpoint. It is now owner-approved and
implemented experimentally with query composition; see the
[separate follow-up](../query-retention-implementation.md). This does not change
the two focused-review results recorded here.

## Cleanup-specific retirement protection

The existing hidden-results cleanup tests now acquire the actual native scoped
retirement owner over the exact retired results envelope. This exercises cleanup
admission/revalidation, rather than substituting the general Dart lease test.
Native hosts represent the protection as their scoped navigator owner; Dart's
separate retirement lease token is not a native wire field.

- **iOS:** with completed-dismissal authority and a detached root, OPEN rejects
  `publicationPlatformUnavailable` while the scoped owner protects the envelope.
  The old envelope/control hierarchy, control targets, registry IDs and unconsumed
  release proof remain unchanged. Legitimate owner retirement then permits the
  same expected baseline zero to OPEN/STAGE/PUBLISH and remove exactly those IDs.
- **Android:** acquire the scoped owner after a valid hidden-cleanup OPEN/STAGE.
  PUBLISH revalidation rejects `PUBLICATION_SCOPE_MISMATCH` before deletion or event
  removal. Hierarchy, registry, event registrations and release authority remain
  unchanged. Legitimate owner retirement permits the same publication/baseline to
  finish. No baseline promotion occurred on rejection.
- Both tests then register fresh content and repeat the old completed PUBLISH.
  It is idempotent and leaves fresh identity/registration/hierarchy intact; old
  IDs are gone and the native search/root survive. Normal actual Dart disposal
  counts are reused from the application runs, not asserted by these native tests.

Initial Android test setup was invalid: one attempt acquired protection before
OPEN (so no valid release-only proof was acquired); another tried to construct a
scoped owner in a detached, activity-unowned container. The final test deliberately
attaches for legitimate owner acquisition, then detaches before cleanup revalidation.
No production guard was changed to accommodate either invalid setup.

## Why the old UIKit harness was unsuitable

The [preserved old source](scene-less-interrupted-opening-reproduction.swift)
uses any connected scene if one exists, otherwise falls back to
`UIWindow(frame:)`. It never requires a foreground-active scene or verifies real
window association. In the failing package context, appearance callbacks did not
establish the scene-backed presentation/dismissal lifecycle that its terminal
assertion requires. The retained independent scene-less UIKit
reproduction also lacked the terminal completion; the earlier package run remains
historically **8 passing / 1 failing** per runtime. It is not evidence of an
accepted real-scene platform limitation or a fixed production defect.

The replacement is `RunnerTests.testSearchResultsInterruptedOpeningCompletesCleanupInScene`.
It requires a foreground-active scene, owns a window in that scene, waits for page
appearance, and prepares/commits the real native route through authoritative
metrics/content-ready/BEGIN. It asserts actual window association and transition
completion before testing search. There is no scene-less fallback or skip.
An initial Runner setup tried BEGIN before authoritative metrics and was correctly
rejected; the harness now follows the existing readiness protocol, without
weakening it or adding sleeps.

The test reverses opening on the next main turn, as in the original reproduction.
It requires actual hidden UIKit completion, `searchResultsRequired: 1,0`, no public
activity completion, inactive search and no presenting controller. It then runs
actual native cleanup OPEN/STAGE/PUBLISH, asserts old descendant deletion and
consumed authority, retains the root/editor, mounts fresh descendants and opens
again. A duplicate prior dismissal cannot release the presented fresh lifetime.
Second dismissal/cleanup and teardown cannot duplicate release. It captures the
hidden/presented/hidden checkpoints below.

Cancellation leaving search presented is independently protected by the existing
native completion-context tests, rerun in this follow-up. The real-scene Runner
case tests actual hidden reversal, not a simulated claim that a still-presented
controller is dismissed. Exactly-once State.dispose/listener cleanup remains
covered by the unchanged full-Dart tests and application flows. No manual dispose,
new production completion path, timer or coordinator was introduced.

![Actual scene checkpoints; top iOS 26.4, bottom iOS 27.0](scene-review-checkpoints.jpg)

These minimal native harness controls intentionally contain no realistic results
labels. The images establish surface presence/absence, not polished visual or
interactive-result acceptance. They are settled checkpoints, not a new transition
recording. Existing full-Dart reversal/reopening recordings and interaction evidence
are reused for the application-level result; they are linked from the parent
[implementation report](../results-lifecycle-implementation.md).

## Fresh checks versus reused evidence

| Check | Fresh result | Scope |
| --- | --- | --- |
| iOS 26.4 package search + hidden cleanup | 10 passed | Nine search/completion tests plus one cleanup test with eight ordering branches |
| iOS 27.0 same selection | 10 passed | Same independent runtime execution |
| Android hidden cleanup | 1 passed | Nine ordering branches, including new scoped retirement revalidation |
| iOS 26.4 scene-backed Runner | 1 passed | Hidden opening reversal, native cleanup, fresh usable presentation and stale completion |
| iOS 27.0 same Runner | 1 passed | Same actual scene-backed lifecycle |
| Root test-selection metadata | 17 passed | New Runner regression classified as self-contained native; no exclusion/expected failure |
| Diff/format | Checked | Dart formatting and whitespace checks; no production changes |

Debug simulator/emulator checks are not performance measurements. Exact local log
and result-bundle locations and concise results are in
[focused-review-validation.txt](focused-review-validation.txt). Raw local artifacts
are not included in Git. Initial harness/setup failures are recorded above rather
than erased by the passing reruns.

Reused: full-Dart Android and iOS 26.4/27.0 disposal/listener counts, asynchronous
results, rapid phase reopening, controller/theme and page/sheet teardown flows;
cancelled-dismissal completion tests and prior inspected transition recordings.
No fresh full-Dart rerun is necessary for this test-only correction. No claim of
fresh real-gesture cancelled dismissal, physical VoiceOver, supported older-runtime
execution, live Dev or complete matched visual/motion acceptance is made. Historical
ordinary-Column/publication failures remain separate. Complete adaptive search and
Phase 15 remain open.

## Precise follow-up inventory

- `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`: add the cleanup
  `retirementLease` branch and fresh-registration/idempotence checks.
- `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`:
  matching actual hidden-cleanup scoped-owner rejection/release checks.
- `native/ios/Tests/NativelyIosTests/NativelyAppBarSearchTests.swift`: move the
  invalid scene-less behavioral test/helpers into the retained reproduction source;
  retain its completion-context and stale/cancellation unit regressions.
- `examples/counter/ios/RunnerTests/RunnerTests.swift`: real-scene replacement and
  its small page-appearance helper, using the existing navigation readiness owner.
- `tool/src/ios_acceptance_selection.dart`, `test/tool/ios_acceptance_selection_test.dart`:
  classify/protect the new native Runner selection. Earlier unrelated publication
  classifications in the working diff predate this follow-up and remain preserved.
- ADR-0044/parent implementation report: update the two review-item statuses and
  link this evidence; append optional-retention proposal clearly marked unapproved.
- This report, validation excerpt, old source and compact checkpoint image are
  supporting evidence. The large pre-existing search/ABI/publication working diff
  is not presented as new work in this follow-up.

## Ownership and abstraction report

Existing abstractions inspected: hidden cleanup admission/revalidation, native
scoped retirement owners, release proofs, search completion delegates, Runner
scene/readiness infrastructure and test-selection metadata.
Reason a new abstraction is necessary: none; tests exercise those existing owners.

Ownership analysis:
- Dart owns application results State, resource/listener lifecycle and layout.
- Natively owns reconciliation, validated cleanup and exact publication baseline.
- UIKit/Android own search presentation, cancellation, editing and native controls.
Platform requirement being satisfied: cleanup must respect a live scoped native
owner and release only after actual native dismissal.
Why existing ownership is insufficient: it is sufficient; the gaps were missing
cleanup-specific protection coverage and an invalid presentation harness.

Flutter API verified: no public API changes implemented; prior search audit reused.
Flutter baseline: pinned 3.47.2. Intentional deviations: existing AppBarSearch
lifecycle is a Natively extension; optional retention was still proposed at this
checkpoint and is now covered by the separate follow-up.

Protected example and Xcode project SHA-256 values match the initial snapshot:

```text
d21d537912f85dbe355df0ad976a927759108ef9330164a96f015b8b99c12dc7 examples/counter/lib/icon_button.dart
cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7 examples/counter/ios/Runner.xcodeproj/project.pbxproj
```

No restoration was performed over concurrent work. No physical device operations,
staging, commits, pushes or evidence deletion. Both focused review items are closed;
that is not full adaptive-search acceptance.

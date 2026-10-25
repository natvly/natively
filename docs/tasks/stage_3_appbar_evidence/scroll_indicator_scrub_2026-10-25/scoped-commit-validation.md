# Exact scoped commit-tree validation — 2026-10-25

This packaging check validates HEAD `b34f0063281bc3aa9adcd59cb2f7118025d12467`
plus only the pending-destination translation, its tests/classification and
supporting evidence. The earlier inventory is historical guidance; the proposed
blobs were inspected independently. No owner source/fixture bytes were changed.

## Scope and dependency check

Production: only the existing pending prepared destination is translated by each
relative correction, twice in Swift and once in Kotlin. This narrow fix adds no
new state. It does not include `batchInitialLogicalOffset`, host batch ordering,
Scaffold identity, AppBar/envelope geometry, unrelated wire fixtures, owner example
edits or the separate geometry-review evidence folder.

Included tests: the Swift and Kotlin pending-destination matrices (8 direction
configurations × 4 requests), the supporting Dart corrected-coordinate/row-overlap
test, and the two-entry native classification repair plus focused regression.
ADR-0018 and task-record additions contain only the indicator investigation,
narrow owner decision and reviewed follow-up. Compact simulator, physical-clamp
and blank-frame evidence is included; raw movies, full logs, builds and probes
remain outside Git. Reports label their local raw-artifact paths explicitly.

The patch was applied in a detached temporary checkout of clean HEAD, without any
excluded work. New regressions pass there; removing only the destination
translation makes the new native tests fail. The translation therefore does not
depend on the excluded batch-baseline fix. Geometry changes before corrections
remain a separate reviewed change, not claimed fixed by this commit.

## Fresh checks on the isolated scoped tree

| Check | Result |
|---|---|
| Root `dart test test/tool --reporter expanded` | 34 passed |
| `packages/natively_widgets`: `dart test --reporter expanded` | 945 passed |
| `packages/natively_layout`: `dart test --reporter expanded` | 292 passed |
| `dart analyze packages/natively_widgets packages/natively_layout tool/src/ios_acceptance_selection.dart test/tool` | No issues |
| Android `testDebugUnitTest` | 230 passed, zero failures/errors |
| Full NativelyIos, iOS 27.0 | 156 executed, 1 skipped; 7 assertion failures across 5 existing methods |
| Full NativelyIos, iOS 26.4 | Same 156 / 1 skip / 7 assertions across the same 5 methods |
| New pending-destination matrix on both iOS runtimes | Passed in both full runs and final focused runs after restoring ablation |
| Swift translation-only removal, iOS 27.0 | New test fails: 128 assertions / 32 cases |
| Kotlin translation-only removal | New test fails, first mismatch expected 20,300 vs actual 800 |
| Restored Kotlin, full Android suite | 230 passed |

Android initially lacked ignored bundled font assets in the disposable checkout;
the existing CLI asset-sync routine generated them, then the full suite passed.
No production or fixture source change was used to make the suite pass.

Both iOS full suites return failure, not green. The five failing methods are:

- `NativelyIosTests.testCanonicalAbiGoldenVectors`
- `NativelyIosTests.testMalformedHugeCountDoesNotAllocateFromUntrustedHeader`
- `NativelyIosTests.testRegistryLifecycleAndSameObjectIdentity`
- `NavigationWireTests.testCanonicalBeginAndAllTruncatedPrefixes`
- `NavigationWireTests.testZeroEditPrepareLiteralFrameRejectsInvalidIdentityAndTruncation`

All five were rerun on a second, clean HEAD checkout on **each runtime**, reproducing
the identical seven assertion failures. Their v5 literal headers disagree with
HEAD's v6 wire contract (`unsupportedVersion`); their existing working-tree repairs
are deliberately excluded. This commit adds no iOS failure. Historical full-owner-
checkout counts (947 widgets, 232 Android, 157 iOS with repaired fixtures) in the
earlier records are not the results for this isolated tree; this table supersedes
those counts for the commit validation only.

Native commands: scheme `NativelyIos`, `xcodebuild test`, simulator destinations
iOS 27.0 / iOS 26.4, parallel testing disabled, separate result bundles; focused
baseline and restored checks use the named methods. Android uses Java 17 and the
existing counter Gradle wrapper. The checked-out production/test blobs were
verified identical to the proposed index after ablation restoration. Full local
validation output is outside Git in the temporary validation directory; the
[retained excerpt](scoped-commit-validation.excerpt.txt) contains only result lines.

## Evidence and unresolved limits

No new visual/device capture was needed for packaging. Simulator recordings show
zero complete blank-body candidates detected in the recorded fixed runs, not
universal absence of blanks. Android evidence is ordinary drag/fling, not an
acquired native fast-scroll thumb. Physical release measurements came from the
full then-dirty owner checkout, not this isolated tree. The two complete blank-body
samples in those physical recordings remain unresolved, as the saved-evidence
investigation explains. No physical finger latency or display hitch conclusion is
claimed from internal clocks or encoded frames. Clamp lag remains by policy;
broader synchronous preparation and Phase 15 completion are not approved here.

Two report copies omit the unnecessary physical-device serial in the committed
blob. Two retained text excerpts have trailing spaces removed in the blob. The
owner's original files remain byte-for-byte intact; these local differences may
remain unstaged after the scoped commit.

## Ownership and abstraction report

Existing abstractions inspected:
- Native `correctOffset`, prepared interval, pending prepared destination and batch release.
- Dart leading measurement/relative correction and the row-overlap test fixture.
- Existing iOS native-test classification and complete-inventory checks.
Reason a new abstraction is necessary:
- None. The approved translation reuses existing fields and admission/release.

Ownership analysis:
- Dart owns: measured row extents, structural layout and corrected content coordinates.
- Natively owns: native mapping, pending-destination coordinate consistency and existing admission.
- Native platform owns: scrolling interaction, momentum and rendering.
Platform requirement being satisfied:
- Pending destinations and committed rows must refer to the same content coordinates.
Why existing ownership is insufficient:
- No ownership change is needed for this fix. Asynchronous clamp lag is retained;
  eliminating it requires a separate owner decision and measurements.

No ABI/public API change, new interaction detection, queue, timer or coordination
mechanism is included. No claim of completed Phase 15, lag-free scrolling or
resolution of the physical captured blanks is made.

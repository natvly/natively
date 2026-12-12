> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Status-bar return: lazy viewport relayout boundary — 2026-10-26

## Result and source scope

Corrected unnecessary ancestor invalidation in `natively_layout`. No native offset,
interaction, ABI, preparation-scope or engine admission change. This narrow fix adds
no new state. The existing relayout-boundary field now recognizes a viewport whose
size depends only on incoming constraints. Phase 15 and toolbar visual acceptance remain open.

Source: HEAD `c437785`, branch `phase/15-android-page-transition`, plus the captured
pre-existing uncommitted hosting work and the four layout/test files listed in
[the inventory](status-return-inventory.md). Builds used pinned Flutter Zero
`0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`,
in **debug** on installed simulators only. No physical-device operation.
The owner's example was preserved, not used as a writable fixture.

### Owner verification — 2026-10-26

The owner reports testing this fix on their physical iPhone in **profile mode**:
status-bar scroll-to-top worked correctly. This is owner verification of the
interaction, not an instrumented release-performance measurement. No physical
device was operated during commit preparation.

### Commit isolation

The native suites and recordings below were collected from the combined working
checkout described above. They are reused evidence, not native runs of the exact
scoped commit tree. The layout fix changes no native source and requires none of
the uncommitted toolbar implementation. Exact-tree checks are recorded below.
The original mixed-toolbar diagnostic fixture intentionally retains its historical
inputs; it needs the excluded button-hosting work. A separate
[system-only reproduction](status-return-system-fixture.dart.txt) uses the existing
committed IconButton path, with the same viewport, rows and deep-jump interaction.
It was added for standalone reproduction; the historical captures were not made
with this adapted fixture.

## Proven invalidation chain

The dirty `FlexLayoutNode` is the **body Column**, below zero-padding SafeArea,
with unchanged tight 440 × 956 constraints and size. Its Expanded child receives
a tight main axis but **loose cross-axis** constraints. Consequently the old
boundary test propagated viewport invalidation into the Column, although the lazy
viewport's size is determined entirely by its incoming constraints. Row extents
and retained row membership cannot change that size.

[First clean-to-dirty transitions and caller stacks](status-return-cause.excerpt.log)
identify widget/inherited updates, row adoption, ordinary scroll-event
virtualisation, and `prepareVisibleRange` itself. The latter two demonstrate that
work can predate admission in the current event turn or be created within the
request. Row attachment and measurement then perpetuate it. The geometry remains
440 × 956 across the captured transitions; there is no demonstrated AppBar/inset
size change requiring this ancestor work. The trace does not prove that every
possible refusal has the same cause.

The causal chain is:

1. Row/viewport work calls `markNeedsLayout`.
2. With loose cross-axis constraints the old viewport boundary is its Column.
3. The Column becomes dirty and pending layout is outside the admitted viewport.
4. `LayoutOwner.workIsConfinedTo` correctly refuses synchronous preparation;
   `RangePreparationResult` is scope escape, not readiness.
5. UIKit continues its native animation. Asynchronous fallback prepares older
   ranges, leaving no attached rows at some intervening physical positions.

Clean or detached entries in the layout queue are already ignored by the scope
check. This was **not stale completed work left in the scheduler**. No queue or
admission bypass is needed. The earlier report's native observations establish
zero visible rows at refusals; this task establishes the invalidation origin.
The historical commit introducing this sensitivity was not bisected and remains
unknown; the cause and correction do not depend on naming that commit.

## Correction and independent regression

`LayoutNode.sizedByConstraints` defaults to false and is constant for a node's
lifetime. `LazyScrollLayoutNode` declares true: its finite maxima (or minima on
unbounded axes) determine viewport size, independently of children. The existing
relayout-boundary decision uses that fact even with loose constraints. No other
node opts in. Parent constraint changes still traverse and relayout the viewport.

The low-level regression creates a Column/Expanded viewport, inserts, resizes and
removes a row, and checks that the Column stays clean. A real parent resize from
100 × 200 to 160 × 300 still escapes viewport scope and updates row width. The
widget/engine regression runs real scoped layout both directly and inside
Column/Expanded with a sibling. An ordinary scroll event precedes the request;
expected 50-point row frames are manually reasoned, retained identity and deferred
listeners are checked, and incompatible width is rejected. Before the fix the
Column case fails confinement; after it all 21 focused tests pass.
[Fail-before/pass-after excerpt](status-return-regression.excerpt.log).

This is the existing constraint/layout ownership model, not approval for broader
synchronous work. Actual ancestor geometry changes, scope escape, reentrancy and
unresolved build failures retain their existing refusal paths. Existing engine
and direct/FFI failure-barrier tests passed unchanged.

## Comparable simulator coverage

The retained 100,000-row deterministic colored fixture matches the previous
report: large-title AppBar, Column/Expanded list, deep jump beyond Item 99,970,
two mixed-toolbar returns then two system-only returns. Each status-bar tap is
real XCUITest input. Item 0 must appear; after initial stability its position is
checked unchanged for 1.2 seconds. Large-title collapse/expansion occurs naturally
in these returns; there is no newly injected rotation or changed-safe-area test.
The real parent-constraint regression covers refusal during genuine size changes.

| Runtime | Before: recorded complete blank-body candidates | After: recorded candidates | After: native coverage samples |
| --- | --- | --- | --- |
| iOS 27.0 | 148 / 764 frames, four returns | **0 / 761**, four returns | 384 / 384 Complete; minimum 7 visible rows; maximum uncovered vertical interval 0 pt |
| iOS 26.4 | 206 / 1,160 frames, four returns | **0 / 1,114**, four returns | 383 / 383 Complete; minimum 7 visible rows; maximum uncovered vertical interval 0 pt |

Before counts are transcribed from the earlier local investigation
(`icon-variants-scroll-return-followup.md`, excluded from this scoped commit),
with unchanged-toolbar projection already suppressed. Both toolbar types had gaps
before; every return reached Item 0 before and after. Arrival alone is not the
coverage result.

Native observation runs immediately after each scoped preparation call, recording
physical/logical position, requested/prepared interval, result and attached row
frames. It unions actual row backgrounds across the full scroll-view bounds,
**including behind the translucent AppBar**, clipped to content extent. It does
not merely count registered labels. [Aggregates](status-return-coverage.json),
[representative samples](status-return-coverage.excerpt.log),
[disposable observation patch](status-return-observation.patch).

Video screening decodes original variable-rate frames without duplication and
uses frame PTS. After initial colored content, an interior crop (x100, y650,
1100 × 1800, scaled to 110 × 180) is a complete blank-body candidate if >=99.5%
of pixels have every RGB component >245, the observed white blank state.
Method (`dart run tool/evidence/video.dart status-return VIDEO OUTPUT.json`),
[results](status-return-video-candidates.json),
[27.0 contact sheet](status-return-27-contact.jpg),
[26.4 contact sheet](status-return-264-contact.jpg).

**Zero complete blank-body candidates were detected in these recorded runs.**
That is not universal absence of blanks: the video crop excludes edges and the
behind-bar area; geometry observations cover that area but are sampled after
layout, not at display refresh. Partial missing-row pixels and between-sample
transients are not exhaustively counted. Contact sheets were visually inspected.
Startup/idle time and variable-rate encoding make frame denominators unsuitable
for comparing blank rates. Instrumentation/recording overhead is unquantified.
These are debug correctness results, not release frame-budget, display-hitch or
physical finger-latency measurements.

Native samples use one `CACurrentMediaTime` clock. Dart dirty transitions use a
separate wall-clock diagnostic; their caller/geometry attribution is used, not
an unaligned cross-clock latency calculation. No such timing claim is made.

## Input and suite validation actually executed

| Check | Result |
| --- | --- |
| natively_layout | 293 passed |
| natively_widgets | 999 passed |
| natively_engine | 105 passed |
| natively_framework | 55 passed |
| natively | 110 passed |
| root test/tool | 34 passed |
| iOS 27.0 full native suite | 158 tests, 1 skipped, 0 failures; 22.741 s |
| iOS 26.4 full native suite | 158 tests, 1 skipped, 0 failures; 19.551 s |
| Deep return input, each runtime | 1 test / four returns passed; Item 0 stable 1.2 s after settlement |
| Interruption / ordinary finger scrolling, each runtime | 1 test passed; content tap stops before Item 0, then fast finger swipes move content |

Analysis: no errors/warnings; six pre-existing deprecated compatibility-alias infos
in `natively`. The native clipboard test is skipped because its non-app harness
cannot exercise system pasteboard access. Full-suite and input summaries are in
[the validation excerpt](status-return-validation.excerpt.log).

A 26.4 app-build attempt failed before launch with a missing Swift object file;
the rebuild used for the successful run completed. The first 27.0 interruption
attempt stalled on simulator/service Busy, was stopped, and passed after simulator
restart. These are retained local execution limitations, not passing attempts.
No Android native/runtime rerun: no native Android change; shared Dart layout
suites above were run. Earlier unrelated mutation-ABI golden mismatches and the
native-library-dependent root integration test were not repaired or included in
these scoped suite counts. This is not a claim that the whole repository is green.

The existing native offset-write/lifetime regressions passed in both full suites.
No new offset-write probe was needed because native production code is unchanged.
The interruption input verifies resumed ordinary finger scrolling; it does not
claim release momentum/frame-time acceptance.

## Exact scoped snapshot validation — 2026-10-26

An archive exported from a temporary Git index contained only the proposed fix,
regressions, specifications and evidence on top of `c437785`. It had no `.git`
directory and none of the excluded working-tree toolbar/native/ABI changes.
Dependency resolution succeeded. The following checks passed in that snapshot:

- `dart test packages/natively_layout packages/natively_widgets/test/visible_range_preparation_test.dart packages/natively_engine/test test/tool --reporter expanded`:
  **434 passed** (layout 293, visible-range preparation 2, engine 105, tool 34).
- `dart analyze packages/natively_layout packages/natively_widgets`: no issues.
- The adapted system-only fixture, checked in the counter package's dependency
  context with `dart analyze lib/status_return_reproduction.dart`: no issues.

This verifies that the scoped source/tests do not depend on the uncommitted
hosting changes. The native results above remain reused combined-checkout
evidence, not repeated exact-snapshot native runs. Packaging-only documentation
and evidence filtering do not change the tested Dart source. No new physical
or simulator interaction was performed during packaging.

## Repeatable integration scenario and restoration

The integration scenario remains **manually invoked**, not a new CI selection.
Retained [fixture source](status-return-fixture.dart.txt) and
[two scroll-focused ControlTests methods](status-return-driver.swift.txt) reproduce it:

1. Copy the fixture to a disposable counter Dart entry point; build/run with the
   pinned Flutter Zero on the desired existing simulator.
2. Temporarily add the first two methods inside the existing ControlTests class.
   Build the fixture into Counter, then select one method at a time through
   `xcodebuild test` on Control, with parallel testing disabled. For coverage,
   apply the retained observation patch before building, and capture simulator
   logs plus `simctl io <udid> recordVideo` during the deep-return method.
3. To reproduce using only this commit, use the system-only fixture instead;
   replace `Toggle mixed` with `Toggle actions` in the first driver method. The
   optional action is an ordinary system icon; both action configurations retain
   the same Column/Expanded viewport. This adaptation was checked by analysis,
   not presented as a fresh native acceptance run. The toolbar-state-only third
   method and its unrelated hosting fixture are excluded from this commit.
4. Decode original frames, run the retained screening method, and inspect full
   frames/contact sheets. Restore every disposable source byte-for-byte afterward.

Devices used: iOS 27.0 `394B2939-328F-412D-9199-74C45E9164E6`,
iOS 26.4 `21D1D23A-4F67-45D6-8002-4522F9BC3403` (simulator identifiers only).
Raw recordings/full logs/result bundles remain **local only**, not included in
Git; [manifest](status-return-local-artifacts.md). Compact excerpts and source
make the method reproducible without committing bulky artifacts.

Native host, engine, LayoutOwner diagnostics and ControlTests are restored to
pre-task bytes. The disposable Dart fixture is removed. The owner example was not written by this task. It changed during execution; its
current contents are preserved, not overwritten from the baseline. Baseline
SHA-256: `1788631e9a5398a6d3d4d360df7e0175c42eb8d945287c4ec1509dafdc97cafd`;
final observed SHA-256: `48e8096a50ebac3b3e10b902bd662a7993261709b4a78fcc6772b07b7cb3fe5d`.
At the end of the diagnostic task there had been no staging, commit, push or
agent-operated physical-device run; no XCTestDevices clones remained. See [the precise follow-up inventory](status-return-inventory.md).

## Ownership, abstractions and remaining decisions

Existing abstractions inspected:
- LayoutNode relayout boundary and lazy viewport intrinsic sizing.
- LayoutOwner pending-layout queue and `workIsConfinedTo`.
- LazyScrollViewElement scroll events, retained-range preparation and measurement.
- Engine scoped configuration/layout/materialisation/commit and failure barriers.
- Native status-bar lifetime, coverage observation and coalesced scroll events.

Reason a new abstraction is necessary:
- No independent subsystem is necessary. One constraint-sizing declaration extends
  the existing boundary decision so it represents a fact the lazy layout already
  guarantees. No new coordination, state, timer, queue or replay rule is added.

Ownership analysis:
- Dart owns incoming constraints, structural layout, row geometry and identity.
- Natively owns invalidation, scoped admission, canonical publication and transport.
- UIKit owns the status-bar animation and physical offset.

Platform requirement being satisfied: rows must cover UIKit's current visible
position during the approved status-bar-only synchronous lifetime.
Why existing ownership was insufficient: ownership was sufficient; the generic
boundary test unnecessarily involved the parent despite independent viewport size.
The correction does not assign parent layout or native animation to the viewport.

Flutter API verified: no Flutter-like widget parameter or constructor changed;
existing button audit reused. Flutter baseline: pinned 3.47.2. Intentional
deviations: none added; native point-size, toolbar and status-bar-only preparation
contracts remain. Flutter's open-source viewport constraint-sized layout is a
precedent for the boundary, not a new claim of complete rendering compatibility.

Remaining: release/device frame-cost acceptance, exhaustive partial-row pixel
analysis, historical introducing-commit attribution and general synchronous
preparation remain unverified/unapproved as applicable. The current source cause
is fixed and the focused simulator acceptance passes; those limits do not justify
broadening ADR-0043 or changing UIKit offset ownership.

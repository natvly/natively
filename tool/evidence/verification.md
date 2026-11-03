# Tooling migration verification — 2026-11-03

This is a tooling review, not renewed AppBar acceptance. The initial checkout was
`c72366e433d4833f956a9fcfcbdb4b6b42885e86`; concurrent owner commits/edits continued.
No production framework file, owner example or Xcode project was edited by this
verification. Accepted conformance fixtures and historical captures were not changed.
The subsequent scoped commit's staged-snapshot checks are recorded in
[commit-validation.md](commit-validation.md); device/oracle execution below is reused.

## Workflow audit

All 40 inventory entries were reviewed. The 38 recoverable originals were read from
Git and every original SHA256 matched `previousSourceSha256` in
[migration.json](migration.json). The two untracked sources in rows 8–9 were lost
before this review. Their requirements are checked from retained recipes/media,
not reconstructed source. Exact source parity is unknown for those two rows.

The inventory's `auditEntry` numbers correspond to this table. Each entry gives its
replacement command; argument schemas and executable examples are in
[README.md](README.md). Historical hardcoded device IDs, directories, labels, test
selectors, build mode and time windows are explicit inputs now. Recipe generation
must be followed by execution; it alone is not a capture/check. No claim is made
that every historical application suite was rerun.

Evidence: **A** archived independent expectations; **S** fresh synthetic/process
regressions; **I** actual iOS simulator input/capture; **D** actual Android emulator
input/capture; **C** actual emulator-console gesture transport; **R** reused committed
native/Swift reproduction. A source review plus shared-path execution is sufficient
for a fixture-specific orchestration variant; it is not fresh feature acceptance.

| # | Original workflow | Preserved inputs, assertions, failures and usable outputs | Verification / replay status |
|---:|---|---|---|
| 1 | Public Scaffold driver | Eight policy cases; UI bounds/clickability, IME settled state, native measurements, screenshots and interaction records | A/S: archived eight-case comparison; D: real dump/tap/type/screenshot. Original fixture matrix not rerun |
| 2 | Public measurement comparison | Eight fixed expected tuples, native/Flutter typography and media/identity comparison; mismatches fail; JSON summary | A/S: eight archived cases and invalid/mismatching inputs |
| 3 | Completion checker | Frozen HEAD/branch, protected hashes, allowed tracked paths, source manifests, doc links, patch/diff checks; nonzero on disagreement, explicit result/manifest | S: shared audit checks. Exact replay blocked by lost temporary source/preservation manifests; frozen inputs not replaced |
| 4 | Navigation summary | Five variants, last matching label, optional/missing metrics shown as null; logs to text summary | S: independent last-row/null expectations |
| 5 | Keyboard analysis | Complete log ordering, notifications/samples, relative timeline; JSONL trace plus JSON summary and archived text format | A: all 4,510 rows and exact timeline text match; 3,996 retained samples / four notifications |
| 6 | Keyboard checkpoint validator | Original branch/HEAD, seven-file patch application and executed-source equality, checksums, links, complete trace and timeline comparison | A/S: trace/text and rejection coverage. Exact executed-source replay blocked by lost `/tmp/natively-adr0036-probe`; do not substitute patched output as executed evidence |
| 7 | Avatar TalkBack driver | Original instrumentation selector, gesture markers, console authentication/acknowledgements, instrumentation result log and failure propagation | C/S shared transport and invalid instrumentation; R avatar acceptance. No fresh full traversal claim |
| 8 | Lost composition assembly | Retained source paths, extraction sampling, crop/scale/labels and comparison sheet | A/R: retained recipe plus successful committed Swift reproduction; fresh media extraction/sheet. Source parity unknown |
| 9 | Lost title-reference assembly | Independent native/title viewport comparisons, source crops/labels, output dimensions | A/R: both retained recipes rebuilt and inspected; source parity unknown |
| 10 | White-row scan | Original interval and full-white thresholds/row count; CSV timestamps/candidates | S: exact half-second interval rows on independent lossless movie |
| 11 | Image-scroll spine scan | 10 fps, original sample locations/thresholds; JSON blank candidates and frame count | S: known red/white/blue intervals, exact white candidate count |
| 12 | Image timing summary | Directory of run logs; per-mode windows, timezone handling, hold median/nearest-rank p95/max, requested extent and first/last batch; incomplete evidence fails | S: literal timing/statistics and malformed/missing inputs |
| 13 | Range video analysis | Video-command epoch and telemetry timestamps, interpolation, original visibility/blank windows; correlated JSON | S: independently chosen offsets/window expectations |
| 14 | Physical range capture | Explicit original selector/workload/build configuration, RANGE_READY, app-to-PID association, 38 s trace, required collection files, table of contents | S: fake native command/PID/export/failure checks; I: shared marker/capture/collection. Physical execution intentionally not performed |
| 15 | Simulator range capture | RANGE_READY before recording, command epoch, selected test and collection inputs; movie/log/result metadata | I/S: real readiness-triggered recorder and app-container collection; original range suite reused |
| 16 | Trace summary | Six schemas, references, selected PID/time range/swap association, percentiles/phases and display telemetry; malformed references fail | S: independent six-table XML fixture, other-process/out-of-window exclusion, missing reference rejection |
| 17 | Trace export | Actual trace input, six original schemas plus required TOC; command failure/missing XML fails | S fake native execution checks all seven outputs. Fresh output paths required; no overwrite/skip of archived tables |
| 18 | Subtitle navigation sheets | All 12 retained times, runtime pairing, crop, canvas/cell layout and labels | S: explicit recipe inventory and shared real extraction/sheet execution; historical movies external |
| 19 | Native-remedy sheets | Video epoch + REMEDY events, summary offsets and 18 detail samples per mode/runtime, dimension-derived crops | S: both runtime recipe branches with independent epochs/offsets and six configs; shared sheet path executed |
| 20 | Button video analysis | Three original crops, frame-difference median/activity threshold; JSON changed-frame windows | S: independent changes; EOF run now included (old source dropped it) |
| 21 | Button recorder/input | BUTTON_COMPARISON_READY ordering, recorder/driver, selected Xcode test, movie/result log | I: actual UIKit button tap and text entry, ready-triggered driver/recording and nonempty decoded movie |
| 22 | Color/contrast | Six original screenshot regions and seven RGB pairs; dominant pixel counts and sRGB WCAG ratios | A: exact archived colors, 6.12/10.91 ratios and all seven pairs. Device-RGB conversion defect corrected |
| 23 | Presentation dimming capture | FG_THEME, FG_CAPTURE, delayed FG_PRESS, explicit simulator/test, capture files/logs | I: light/dark, screenshots and pressed-marker branch; native input separately. Old feature result reused |
| 24 | Status-return video | Original thresholds and full-row/colored-body intervals; JSON counts/first colored frame | S: independently colored intervals and exact frame/count expectations |
| 25 | Prominent foreground capture | Same theme/capture/press protocol with separate original selector | I/S: same shared orchestration; no rerun of unrelated prominent suite |
| 26 | Remaining strips | Five reference/owner pairs, 12 samples per row at 4 fps, original starts and sheet positions | S: exact five-pair inventory/timing; shared extraction and visible sheets |
| 27 | Dart search accessibility | Original async-removal selector, gesture/log listener and instrumentation failure checks | C/S shared paths; original fixture required for full traversal |
| 28 | Search capture | Explicit app install, runtime log stream, movie recorder, selected Xcode test, result/command timestamps | I: real Xcode install/test/input plus log stream/recording shared paths; no stale installed marker shortcut |
| 29 | Final search TalkBack | Original native traversal selector/reference argument, console gestures, result logs | C/S shared transport; full fixture traversal remains its own acceptance check |
| 30 | Simulator appearance host | Local HTTP light/dark mapping, explicit target, invalid path rejection | I: HTTP requests applied to actual simulator; prior appearance restored, server terminated |
| 31 | Search keyboard policy | Three original policy variants, search vs ordinary IME, swipe/input assertions and dumps/screens | Source assertions retained; D shared actual UI/tap/query; historical app suite not rerun |
| 32 | Search extra driver | Default/explicit/clear, theme/error/empty/retention/callback assertions and captured states | Source assertions retained; D/S shared input/parser/failure paths |
| 33 | Entry-option driver | Original eight-case entry/placement matrix, IME assertions and 1080×2424 fixture geometry gate | Source assertions retained; D shared UI/input. Coordinate-specific fixture remains required |
| 34 | Entry TalkBack driver | Original reference/entry/placement arguments, gestures/instrumentation and three required screenshots | C/S shared transport; failed pulls cannot succeed; actual entry traversal not rerun |
| 35 | Dark motion recording | Original three dark PROBE_MODES, Xcode test, SIGINT-finalized movie and logs | I shared recording/test cleanup; selector/build argument review |
| 36 | Evidence packaging | Recursive Control project/source copy, named XCResult attachments, comparison media, hierarchy excerpts, filtered logs/tails and optional native callbacks | S: trees, selection/ambiguity/missing/excerpt/overwrite checks; I collection. Lost historical input root prevents exact old package rebuild |
| 37 | Android instrumentation capture | Explicit emulator/theme, original activity/test selector, OK result + forbidden failures, own recorder, movie and app files pulled | D: real record/input/pull/decode/cleanup on API37; S: instrumentation failures. API24 encoder failure propagated |
| 38 | Motion packaging | All eight original start/duration/crop pairs, 1× 20 fps playback, short-input final-frame hold, paired movie/contact sheet and provenance | S: exact timing inventory and actual generated clip frame count/duration/hold test; old feature media external |
| 39 | Inline motion recording | Original two inline PROBE_MODES, explicit Xcode inputs and completed movie/log | I shared path; original selectors retained |
| 40 | Other motion recording | Original three light PROBE_MODES, explicit Xcode inputs and completed movie/log | I shared path; original selectors retained |

## Fresh execution and independent expectations

[Compact logs and captures](verification/README.md) include checksums and source hashes.
The offline commands in README reproduce the regressions without devices. Process
failures, stalled tests/triggers, absent markers/artifacts, recorder failures,
cleanup failure and stale output reuse all reject success. Cleanup failure in the
protocol log is deliberately injected. The initial pre-correction timeout attempt
used a nonexistent command; it is not cited as failing-before evidence.

Corrections found during verification:

- Capture now refuses stale output directories, bounds auxiliary command timeouts,
  always runs requested cleanup and records cleanup failures in `run.json`.
- Android recording stops only the remotely published PID it started. It uses a
  unique remote movie path, propagates encoder errors, and deletes that movie only
  after successful collection. It never issues a broad screenrecord kill.
- The Android command deadline again matches the original 15 s behavior.
- Oracle SDK parsing tolerates a cold SDK's bootstrap prefix, still rejects malformed
  JSON, and validates exact framework/engine pins for both generators.
- Continuous fps sampling is explicit: direct 12.50 s seeking is not equivalent to
  zero-based sample 50 after the continuous 4 fps filter. All three retained review
  samples now match pixel-for-pixel (50/52/53 → archived 51/53/54 filenames).
- Screenshot contrast no longer converts pixels to the Mac's device RGB. The new
  regression failed with the old converted colors (light ink 123,103,179; 4.56:1)
  and passes with archived encoded colors (103,80,164; 6.12:1). No expected value was
  derived from the corrected implementation.
- Recursive source-project packaging and historical sampling recipe generation were
  missing conveniences required for complete old workflows; these now use shared
  copy/media owners. Missing captures/trace XML cannot become successful outputs.
- Range recipes accept the original explicit Release configuration. The keyboard
  analyzer/validator preserves the archived human-readable timeline as well as JSON.

Both final oracle runs succeeded in new `/tmp` directories; no accepted fixture was
replaced. `oracle_check.dart` compared inputs and every recorded geometry field to
independent accepted fixtures, plus error class/message fragments and SDK revisions:

| Oracle | Flutter / Dart | Framework / engine | Result |
|---|---|---|---|
| Flex | 3.47.2 / 3.13.2 | `d3b14c876900e553bc736ca19295fc09e3853e8e` / `a804b261645ef8c13eb3d5c44a5c2fb0340c5539` | 40 geometry + 6 error cases |
| Stack | 3.44.8 / 3.12.2 | `058e0af2c2b57e369d905a03ac9748b0ebf543c6` / `0cd610717bde95fd88343c64f81c11ba4e5c0010` | 34 geometry + 1 error case |

Real native execution used a dedicated disposable iPhone SE3 / iOS26.4 simulator,
not owner simulators. XCTest performed a Count0→Count1 button tap and typed
“migration”; collection independently read `count=1`. The captured screen was
inspected. The Android API37/Android17 read-only Pixel10Pro emulator captured native
screenrecord, verified a Settings “display” query in its UI tree, and produced an
inspected screenshot/movie. An API24 read-only emulator accepted input but its native
encoder failed (`Encoder failed (err=-38)`, exit218); capture correctly failed.
Console acknowledgements prove transport only, not TalkBack accessibility acceptance.
Only the two emulators created for this verification were stopped; owner targets
were not stopped. Prior appearance was restored and owned recorders/servers ended.

Reused evidence: archived Scaffold/keyboard/contrast data; original source hashes;
composition commit's successful Swift assembly, recipes and native reference captures.
Specifically, commit `c72366e` records the independent Swift helper reproducing both
review JPEGs byte-for-byte in its [packaging checks](../../docs/tasks/app_bar_composition_2026-11-03/commit-validation.md).
The [committed helper](../../docs/tasks/app_bar_composition_2026-11-03/evidence/assemble_review.swift)
is reused as evidence, without changing the composition slice.
This review newly rebuilt and inspected both comparison sheets. AppKit scaling and
font rasterization differ from Pillow, so contact-sheet byte parity is not claimed.
The check's purpose survives: same samples/crops, visible transitions, independent
reference ordering and legible labels; extracted source frames are pixel-identical.

## Remaining inputs and verdict

**No missing replacement capability was found after the corrections. The migration
is ready for its own scoped commit.** Required checking capabilities remain runnable
with their explicit fixtures/targets. This is not a claim that all historical
checkpoints can be replayed from the repository alone.

Precise historical replay blockers:

- Row3: `/tmp/natively-keyboard-policy-source-manifest.json` and
  `/tmp/natively-keyboard-policy-preserved-hashes.json` are absent. Their original
  frozen content cannot be reconstructed from today's checkout without inventing
  evidence. The checker remains runnable when those original inputs are supplied.
- Row6: `/tmp/natively-adr0036-probe` executed sources are absent. The retained patch
  and trace exist, but patch-generated sources are not independent executed sources.
  Historical HEAD/branch assertions also intentionally reject a current checkout.
- Row36 and several historical media workflows depended on external temporary
  sources/movies (e.g. `/tmp/natively-search-entry-review-20261031/ios`), not all of
  which survive. They must be restored, or a distinctly labeled new capture made.
- Rows8–9: deleted untracked source is unrecoverable; exact source parity cannot be
  certified. Required extraction/contact-sheet capabilities are demonstrated against
  retained inputs. No missing historical material was manufactured.

Physical-device branches were reviewed and exercised only with fake native commands,
as required by the task restriction. Fresh simulator/emulator shared-path coverage
is not a physical tracing or full historical-feature execution claim. VoiceOver,
older-iOS, Live Dev and baseline bootstrap gaps belong to their original feature
reports; tooling verification does not resolve or reopen them. Phase15 remains open.

Existing abstractions inspected:
- Existing Android selection/JUnit counting, native capture CLI paths, archived
  evidence drivers/sampling, Flutter oracle templates and conformance schema.
- Shared command/capture, measurement, audit, copying and media/image/XML owners.
Reason new tooling is necessary:
- SDK-only Dart/native replacements retain those responsibilities after Python
  removal; small independent tests exercise observable outputs and failure paths.
Ownership: Dart orchestrates checks and validates evidence; Swift decodes images/XML;
native tools own capture/input. No renderer, transport, framework or scheduling
mechanism was introduced. No public Flutter API was changed; existing oracle pins
and accepted public-semantic expectations were reused.

The inline generated-Android shell replacements are checked in addition to the 40
inventory rows: the existing 12 selection/report tests pass, and
`android_support_test.dart --include-timeout` checks five-test totals (2 passed,
2 failed, 1 skipped), malformed reports, readiness marker/nonzero failures and the
actual 120-second timeout terminating its fake process. The replacement command
schema retains status/phase/exit without flattening failures into success.

> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Adaptive search review gaps — 29 October 2026

**Audit correction:** the [automated reproduction audit](automated-reproduction-audit.md)
supersedes this checkpoint's causal diagnosis and supersession recommendation.
The pre-tap publication rejection is real, but its real-host trigger and causal
connection to the missing result callback remain unresolved. The mocked negative
tests withhold native acknowledgements; they do not establish normal-input
reachability. Owner recordings and two fresh iOS 26.4 application tests pass.
No publication expansion is justified on this record. Guards and ABI 8 remain
unchanged; complete acceptance and Phase 15 remain open.

The historical failures, diagnostics and comparison evidence below are retained.
They must be read with that qualification; historical assertions of a resolved
production diagnosis are withdrawn. The earlier optional-submit and reference
corrections remain valid within their stated bounds.

## Issue classification

| Reviewed issue | Classification | Outcome |
|---|---|---|
| Original iOS 26.4 result activation / empty results | **Rejection confirmed; trigger/callback causality unresolved** | Pre-tap errors and later diagnostic rejection are retained. See the audit for provenance gaps, successful owner/fresh runs and limits of the mocked ordering. |
| Obsolete Cancel selector | **Driver defect** | Native `close` is also accepted; it is separate from the earlier failures. |
| Optional keyboard submission | **Driver/evidence defect corrected** | Search key is mandatory; application must display `Submission 1: report`, with no second callback during a bounded observation. Failures remain failures. |
| Android closed reference shows placeholder instead of query | **Reference defect corrected** | Reference synchronizes editor text into SearchBar through its application listener. Both retain `report`. Production unchanged. |
| Android fixture titles beneath status bar | **Fixture containment defect corrected** | Both fixtures allocate the structural top inset from actual window insets; SearchView retains its own fullscreen inset behavior. No fixed padding or production geometry compensation. |
| VoiceOver | **Unavailable evidence**, not a passed check | Physical operation is not authorized. [Prepared manual test](voiceover-manual-check.md). |
| Supported legacy-runtime execution | **Partially available / still unverified** | API 36 native-owner essential input passes; Android 23–35 and iOS 16–25 images unavailable. Full legacy Dart lifecycle/accessibility is not proven. |
| Matched visual/motion acceptance | **Bounded evidence improved; incomplete overall** | Corrected Android light/dark comparisons and iOS light/dark larger-text captures inspected. Fresh 27.0 light application failure prevents acceptance of that sequence. Theme-interruption and explicit-style motion coverage remain bounded by prior evidence. |

## Original failure and deterministic isolation

The original retained run is `/tmp/search-acceptance-20261029/ios26-owner.xcresult`
and `ios26-owner.mp4` (local raw artifacts, not included in Git). Its exact driver
is retained as [OriginalFailedControlTests.swift.txt](review-gap-2026-10-29/OriginalFailedControlTests.swift.txt).
At **08:52:49.247**, before the result activation, the runtime reports:

```text
Bad state: Coupled removal changed retained native structure.
NativeControlRootElement._captureLazyEntries.visitRetained
_captureCoupledRemovalGeometry -> _resolvePublicationBoundary
```

At 08:52:49.250 it also reports `Publication exit manifest changed after OPEN`.
The editing and empty-result attachments retain old document rows, including
Annual report, despite the changed query and loading label. Thus waiting for
`Annual report` existence can succeed against old held pixels; it does not prove
new results were published. The result's recorded element frame is present. Actual action-receiver delivery
is not established; there is no positive evidence of occlusion or a wrong
coordinate. The audit withdraws the implication that this surviving result was
necessarily retired/inert. The error and later isolation do not fully explain
the original result-tap failure.

The original run did not log the changed node IDs. Its pre-tap rejection is
confirmed; the exact same-slot node sequence below is established by the fresh
diagnostic and deterministic reproduction, rather than retrospectively measured
in the original run. The original touch's physical delivery is not independently
instrumented. These limits do not turn its failed publication into a passing run.

Fresh iOS 27.0 light/XXXL run fails mandatory submission, activation and empty-result
assertions (**3 failures / 52.822 s**) with the same publication error. Two narrow
diagnostic repeats also fail. The error-only diagnostic identifies:

```text
boundary=6 UIView / NativePresentationRoot, oldRoot=43
before=[27,28,43,30] after=[27,28,44,30]
fresh=44 UILabel, text="Searching documents…"
```

The fresh diagnostic identifies an insertion outside the approved nested-scroll
fresh-entry scope. The earlier checkpoint inferred a previous loading removal
remaining unacknowledged. The original run did not capture publication identities
and acknowledgement timing, so that inference is not an established native-host
sequence. Follow-on manifest errors do not justify weakening the guard.

Relevant existing owners in `packages/natively_widgets/lib/src/native_control.dart`:
`prepareIncompatibleChildReplacement`, `_resolvePublicationBoundary`,
`_captureRetainedExits`, `_captureLazyEntries`. The temporary diagnostic changes
only error text, is retained as a [reproducible patch](review-gap-2026-10-29/error-only-diagnostic.patch),
and was restored byte-for-byte after use. No such production diagnostic is retained.

Two permanent full-bootstrap regressions in `packages/natively/test/bootstrap_test.dart`
exercise Android/iOS semantics without bypassing publication resolution: initial
loading → completion → pending OPEN → loading restart before acknowledgement.
They assert the rejection, unchanged published snapshot, no additional native
batch, and mounted results State. **Both pass as negative guard/reproduction
tests. They do not make the desired successful search flow pass.** Three existing
search/ordinary async handoff tests still pass. The selected bootstrap run also
includes two existing asynchronous URI-policy tests: **7 passed in total**.

The audit confirms these negative tests omit DRAWABLE/PUBLISHED entirely. They
protect the guard but do not prove ordinary real-host scheduling reaches their
held state. A valid ordinary-input causal reproduction is needed before proposing
same-slot supersession. No disposal-on-close, guard removal or admission change
is authorized.

## Mandatory native submission

The [revised retained iOS driver](review-gap-2026-10-29/RequiredSubmissionControlTests.swift.txt)
requires an actual software-keyboard Search key, taps it and requires the
application callback count/query. Missing key or callback fails. It then checks
result activation independently, reopens, requests empty results and closes.
The Dart fixture adds a persistent submission-observation label; filtering,
asynchronous loading and results retention are unchanged. Independent UIKit uses
`UISearchBarDelegate.searchBarSearchButtonClicked` and exposes the same count/query.

The executed driver's final informational print said `SEARCH_VISUAL PASS` even
after nonfatal XCTest assertions. That print is **not a verdict**; XCTest failures
above are authoritative. The retained reproducible driver corrects that wording
to “completed; XCTest assertions determine outcome,” with identical assertions.

| Fresh iOS run, XXXL text | Owner full Dart | Independent UIKit |
|---|---|---|
| 26.4 dark | 1 passed / 22.291 s | 1 passed / 26.455 s |
| 27.0 dark | 1 passed / 24.512 s | 1 passed / 24.859 s |
| 26.4 light | 1 passed / 22.695 s | 1 passed / 26.213 s |
| 27.0 light | **1 test, 3 failures / 52.822 s** | 1 passed / 25.065 s |

Passing runs establish one native Search action → one observed application
callback with `report`, independently of result activation. Current-callback
replacement/removal is separately covered by the existing widget regression;
the live fixture does not replace its callback mid-run. No global exactly-once
claim is inferred from a bounded one-second duplicate observation.
In the failed run, the callback-status label itself depends on publication: its
failure does not separately prove the native submit callback was absent. That
run provides no passing submission acceptance.

Android's revised native-owner/reference test taps actual Gboard keys and the
Search key identified in the IME accessibility window, then checks count 1 and
query `report`. Prior programmatic editor-action evidence remains supplementary.
Four API 37.2 runs pass: owner light **11.882 s**, native light **11.322 s**, owner
dark **11.447 s**, native dark **14.000 s** (one test each). Additional API 36
native-owner run: **1 passed / 14.611 s**. These Android checks construct the
native search owner directly; they are not a new full-Dart submission proof.
An initial attempt with a Japanese-keyboard/Latin-key mismatch failed; it is
retained and excluded from the successful English-keyboard result count.

## Matched native comparisons

All fresh builds are **debug**, MDC **1.14.0** / Material3Expressive, Android
Pixel 9 Pro Fold API 37.2 (`emulator-5554`, component text scale 1.3), iOS 26.4
23E244 and 27.0 24A434 simulators (accessibility XXXL). No physical operations.
Timing is test duration, not animation performance, finger latency or hitch rate.

Android reference now matches the application's query retention and system inset
allocation. The owner and independent MDC reference show the same closed query,
readable titles below status chrome, comparable editor/keyboard/native surface
placement in inspected states. Results are deliberately simple equivalent native
controls; this does not validate full-Dart publication.

- [Android light](review-gap-2026-10-29/android-light-matched.jpg)
- [Android dark](review-gap-2026-10-29/android-dark-matched.jpg)
- [Android dark opening samples](review-gap-2026-10-29/android-dark-opening.jpg)
- [Android light opening samples](review-gap-2026-10-29/android-light-opening.jpg)
- [Android interrupted hide/show samples](review-gap-2026-10-29/android-dark-interrupt.jpg)
- [iOS 26.4 light](review-gap-2026-10-29/ios26-light-matched.jpg)
- [iOS 26.4 dark](review-gap-2026-10-29/ios26-dark-matched.jpg)
- [iOS 27.0 dark](review-gap-2026-10-29/ios27-dark-matched.jpg)
- [iOS 26.4 dark opening](review-gap-2026-10-29/ios26-dark-opening.jpg)
- [iOS 26.4 light opening](review-gap-2026-10-29/ios26-light-opening.jpg)
- [iOS 27.0 dark opening](review-gap-2026-10-29/ios27-dark-opening.jpg)
- [iOS 26.4 dark result-activation dismissal](review-gap-2026-10-29/ios26-dark-result-close.jpg)
- [iOS 26.4 light result-activation dismissal](review-gap-2026-10-29/ios26-light-result-close.jpg)
- [iOS 27.0 dark result-activation dismissal](review-gap-2026-10-29/ios27-dark-result-close.jpg)
- [Original and fresh publication failures](review-gap-2026-10-29/publication-failure-comparison.jpg)

Native reference is the top row; owner is below. iOS native search placement,
software keyboard and editor are comparable in inspected passing states. UIKit
UITableView application results differ from Dart headings/buttons; those content
differences are not a native-search styling defect. The query clearing during
close can change application headings, independently of native closing motion.
Strips use four or eight samples/second (labelled on each image), with approximate
phase alignment and explicit
local movie timestamps: they do **not** prove equal animation timing or absence
of unsampled transient defects. The 27.0 light failure is not presented as a
matched successful visual result. Native theme-interrupted and explicit-style
motion acceptance remains incomplete; unchanged successful cases are reused.

Additional inspected strips show native search entry/keyboard motion and
result-activation dismissal in 26.4 light and 27.0 dark. The 27.0 dark owner
opening sample at movie **16.550 s** has an empty application-results surface
before the populated surface at **16.800 s**. This is retained rather than
cropped out; sparse samples do not establish its full duration or whether the
reference had equivalent application readiness. It is not evidence of complete
matched content-publication acceptance. No timing, opacity or geometry
compensation was added. Frame-extraction source (`dart run tool/evidence/media.dart MEDIA.json`)
retains the local movie timestamps and sampling method; raw inputs remain local.

## Updated acceptance matrix

| Requirement | Evidence status | Remaining boundary |
|---|---|---|
| Original failure classification | **Superseded by audit: unresolved cause** | Rejection is confirmed; real-host ordering and missing callback cause are not established. No supersession decision justified yet. |
| Keyboard submission | **Fresh bounded passes** as above; 27.0 light failed | iOS callback assertion is full Dart; Android actual IME proof is native-owner/reference. Not all asynchronous orderings pass. |
| Existing async loading/populated/fewer/empty/stale-completion sequence | **Reused passing runs** in retained-exit and handoff reports | Mocked restart with withheld acknowledgements rejects as expected; real-host reachability remains unresolved. Historical acceptance remains bounded. |
| TalkBack traversal / focused-row async removal | **Reused pass** | Matched actual swipe runs and full-Dart row-removal evidence in previous reports; no repeat justified by driver-only changes. |
| Actual VoiceOver | **Unavailable** | Physical-device manual protocol prepared; direct AX actions do not substitute. |
| Android theme reconstruction / actual composition | **Reused bounded pass** | Existing English/Japanese composition restart, editor retirement, callback and page/sheet checks preserved. Complete matched theme-interruption visuals still open. |
| iOS removal timing / cancellation / teardown | **Reused pass** | Reviewed 35 native checks per runtime and full-Dart late activation/removal; no timing-gap change. |
| Legacy runtimes | **API 36 fresh native pass**; **iOS 16–25 / Android 23–35 unavailable** | No matching installed system images; full legacy application/accessibility/removal checks unverified. |
| Native visuals/motion | **Fresh bounded improvements**; **incomplete** | Linked matched captures/strips inspected; failed 27 light and remaining theme/style-interrupted cases preclude complete visual acceptance. |
| iPad / generated / normal builds | **Reused bounded passes** | Prior iPad27 async and unsigned profile/generated inclusion evidence unchanged; not legacy or physical VoiceOver proof. |
| Originating ListView resizing | **Owner verified existing policy** | `resizeToAvoidBottomInset: false`; default unchanged. AppBar movement retains independent UIKit explanation. |

Installed iOS runtimes: 26.4, 27.0, 27.1. Installed Android images: API 36 and
37.2. Newer runtime availability does not close older-runtime coverage. No
availability-only exception or essential-function no-op was introduced.

## Changes, checks and restoration

Task-owned changes, separate from the large pre-existing working diff:

- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchMotionAcceptanceTest.kt`:
  mandatory actual submission, native-reference query synchronization and real
  system-inset containment. Existing test file was already untracked.
- `examples/counter/lib/app_bar_search_acceptance.dart`: observable callback count
  and query, no loading/filtering/retention simplification. Already untracked.
- `packages/natively/test/bootstrap_test.dart`: two deterministic negative
  guard/reproduction tests, no modification to the existing publication guard.
- This report, compact evidence, manual VoiceOver protocol, and superseding
  checkpoint links in ADR-0044 and the previous report.

Fresh checks: selected bootstrap **7 passed** (including two new guard tests),
search-widget **10 passed**, separate fixture analysis clean; pinned-runtime
fixture build and Android instrumentation APK build passed. Native application
and comparison runs are counted above. No unrelated full-suite claim is made.
No failing-before/passing-after product correction is claimed: this follow-up
establishes a failing application ordering and retains rejection regression
coverage pending the required decision.

Diagnostic production source restored byte-for-byte (SHA-256
`c2c43deff3db01ee0b3274114b27f2ce972b817326cee14f124c8d049cab92d4`). Disposable
UIKit sources restored to their pre-task bytes after retaining reproducible
sources. No project source registration changed. Emulator appearance/text size
and the changed Gboard subtype were restored. No XCTestDevices clone directory
was present. No evidence or user recordings were deleted.

Protected hashes before/after this follow-up:

- `examples/counter/lib/icon_button.dart`:
  `d21d537912f85dbe355df0ad976a927759108ef9330164a96f015b8b99c12dc7`.
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj`:
  `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.

[Run excerpts](review-gap-2026-10-29/run-excerpts.txt), small task-only patches and
reproduction sources are retained. [Raw-artifact manifest](review-gap-2026-10-29/local-raw-manifest.json)
identifies **local-only temporary** recordings/full logs and hashes; those raw
artifacts are not included in Git and may expire. No staging, commits or pushes.

## Ownership and next decision

Existing abstractions inspected:
- Existing search owner/editor, application controller/results and callbacks.
- Native comparison fixtures, keyboard input and screenshot/transition drivers.
- NativeControl publication admission, removal supersession, retained-exit and
  fresh-entry validation; full bootstrap/materializer and exact acknowledgements.

Reason a new abstraction is necessary: none added. This is evidence and driver
correction plus a deterministic guard test; it does not invent another owner.

Ownership analysis:
- Dart owns: query/application intent, results State/content, structural layout.
- Natively owns: translation, coherent validated publication and approved removal handoff.
- Native platform owns: editing/submission, accessibility, presentation and motion.

Platform requirement being satisfied: actual query submission must reach the
current application callback; application results must remain coherently usable.
Why existing ownership is insufficient: not established by this checkpoint.
The rejected mocked structure is outside admission, but the original real-host
ordering remains unproven. No new owner or replay mechanism is justified.

Flutter API verified: accepted ADR-0044 audit reused; no public API changed.
Flutter baseline: pinned 3.47.2. Intentional deviations: approved adaptive native
search, native lifecycle differences and construction-theme editor replacement.

**Current recommendation:** use the [audit verdict](automated-reproduction-audit.md).
Do not implement supersession from this evidence. Preserve failed artifacts and
current guards; obtain a causal ordinary-input trace before a publication design
decision. Complete remaining accessibility/runtime/visual acceptance separately.

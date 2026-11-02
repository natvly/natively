# Query-driven results and optional retention — 29 October 2026

**Implemented experimentally within the owner-approved ADR-0044 amendment.** Exactly
one direct results widget or query builder is required; completed-dismissal disposal
remains the default. No native production code, event bytes, capability value,
publication admission or ABI version changed in this slice. Phase 15 and complete
adaptive-search acceptance remain open.

**Final-review update (29 October):** the fixture-only top-origin Text presentation
described below is superseded by a shared `SafeArea` around all four results states.
Fresh full-application checks and inspected captures pass on iOS 26.4 and 27.0.
Historical captures and failures remain evidence of the earlier fixture; they do
not describe its current safe-area handling. See the
[combined commit review](final-commit-review/README.md) for the precise changes,
validation limits and proposed packaging inventory.

## Contract and correction

Previously the application had to subscribe to the controller to configure results
with the current query, and completed dismissal always disposed those results.
`AppBarSearch` now accepts `resultsBuilder: (context, query) => Results(query: query)`
and `retainResultsOnClose: true`. Existing `results: widget` calls keep their
behavior; the explicitly approved compatibility consequence is that the public
`results` field is now `Widget?`. Supplying both sources or neither fails before
feature effects in assertions-enabled and assertions-disabled execution.

The existing Element/controller listener observes changed **text**, not selection
or composing-only changes. A private StatelessWidget evaluates direct/builder
composition below the existing presentation-local MediaQuery/Directionality.
Compatible type/key updates preserve results State and descendants. Native edits
are still adopted without replay; programmatic text changes do not synthesize
onChanged. Submission remains a separate current callback.

Existing `searchResultsRequired` events define mounting and hidden-query suspension,
independently of public completed activity. Retention keeps the existing branch
hidden, using its last delivered query during unrelated rebuilds. A later required
presentation delivers the current controller text even if bounds/keys are unchanged.
Enabling retention while hidden does not create or revive State. Disabling it while
hidden records an irreversible release; toggling it back cannot cancel cleanup.
The retained native search/root survive; the ordinary transparent lifetime envelope
and existing pending release/reconciliation owners manage fresh descendants.
Application futures, subscriptions, timers, external controllers and caches remain
application-owned. Retention does not pause arbitrary work or clear query/data.

## Precise change inventory

These are this follow-up's changes, **not the full working diff**:

| File | Follow-up ownership/hunks |
| --- | --- |
| `packages/natively_widgets/lib/src/app_bar_search.dart` | Approved nullable results/builder/retention fields and docs; all-mode content validation; existing controller listener's text-only observation; hidden last-delivered query; sticky policy release; stable private `_AppBarSearchResults` composition adapter. This file already contained the uncommitted search/disposal implementation. |
| `packages/natively_widgets/lib/src/app_bar.dart` | Only the `_AppBarContentsElement.performRebuild` call to `_validateContent()` is new to this slice; other search hunks predate it. |
| `packages/natively_widgets/test/app_bar_search_test.dart` | Query/content-source/context/retention policy regressions, alongside existing disposal tests. |
| `packages/natively_widgets/test/support/search_content_validation.dart` | Assertions-disabled validation entry point. |
| `packages/natively/test/bootstrap_test.dart` | `_QueryCompositionOwner` and tests named `query builder ADR async example…`, `bootstrap results completed-close boundary…`, and `bootstrap retained results cleanup…`; uses the real resolver, not a widget-only bypass. Existing publication tests/hunks are separate. |
| `examples/counter/lib/search_query_retention_acceptance.dart` | Executable ADR async widget: loading/error/empty **Text**, populated **ListView**, request-identity/query/mounted stale-response checks; dedicated row and page widgets; observable lifetime/request/callback counts. |
| `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchQueryRetentionAcceptanceTest.kt` | Native-input full-Dart application driver, registry/descendant cleanup and owner removal checks. |
| `tool/ios_navigation_control/ControlTests.swift` | Only `testSearchQueryRetentionComposition` and `testSearchQueryRetainedOwnerRemoval` are new to this slice. Other existing search drivers are preserved. |
| ADR-0044, SUPPORTED_SURFACE, joint AppBar audit | Approval, implemented experimental API, compatibility and evidence status. |
| Disposal implementation report / focused-review follow-up | Dated cross-reference superseding the earlier unimplemented-retention status; historical results retained. |
| This report and `query-retention/` | Compact excerpts, state sheets, inspected transition strips and manifest. |

No scrolling, toolbar styling, Xcode source registration, native validators or
historical publication-supersession policy was changed.

## Fresh validation matrix

| Check | Result | What this establishes / limit |
| --- | --- | --- |
| Search widget + shared presentation-root tests | **26 passed** (22 search, 4 root) | Both/neither validation including assertions-disabled subprocess; initial/native/programmatic/clear/submit/current callbacks; text-only invalidation; local 320×400 context; retained identity; hidden delivery/toggles/controller replacement, coalescing and stale events. |
| Selected actual bootstrap tests | **14 passed** | Two platform configurations: actual ADR async branches, out-of-order successes/errors, unchanged-query/service request deduplication, hidden completion/latest-query catch-up, disposal/listener cleanup, retained controller replacement and session teardown. Also before-OPEN coalescing, lease rejection then release, OPEN/STAGE reopening with irreversible policy changes and injected PUBLISH failure/recovery. |
| Existing binary results-event FFI bridge | **1 passed** | Unchanged internal lifecycle event semantics; no new wire. Does not establish live Dev acceptance. |
| Focused Dart analysis | **No issues** | Search owner/test and executable fixture. |
| Android API 37, Pixel_9_Pro_Fold, Debug | **1 application test passed**, including expanded owner-removal tail | Real native taps; loading/populated/empty/error; retained hidden requests; stale failure after newer results; controller replacement; retained mount 1/dispose 0; disabling retention 1/1; default pending close 2/2; fresh reopening 3/3. Hidden retained owner removal additionally reaches 4/4 and removes search/root/descendant registrations; new owner reopens and activates a result. Root identity and fresh descendant IDs checked in-process. |
| iOS 26.4, Debug | **2 application tests passed** | Async/query/retention flow (134.6 s), then separate retained owner removal (18.219 s). Same 1/0 → 1/1 → 2/2 → 3/3 visible counters; owner removal 1/1 and usable newly added search. Native result taps and transition samples inspected. Native registry identity is covered by bootstrap/prior native evidence, not asserted by this UI driver. |
| iOS 27.0, Debug | **2 application tests passed** | Same paths; composition 136.1 s, owner removal 21.916 s. |

Selected commands, from the corresponding package directory:

```text
dart test test/app_bar_search_test.dart test/navigation_presentation_root_test.dart
dart test test/bootstrap_test.dart --name 'query builder ADR async example|bootstrap results completed-close boundary|bootstrap retained results cleanup'
dart test test/search_results_event_bridge_test.dart
```

Android uses the pinned Flutter Zero runtime, Java 17 and explicit emulator serial
5554. Gradle target is `lib/search_query_retention_acceptance.dart`; test class is
`com.natively.android.SearchQueryRetentionAcceptanceTest`. iOS Runner was built with
that FLUTTER_TARGET and run by the two named Control UI tests, separately on 26.4
and 27.0 with parallel testing disabled. These are behavioral Debug results, not
release timing, display-hitch or physical-finger latency measurements.

[Widget/root excerpt](query-retention/widget-root.txt) ·
[Bootstrap trace](query-retention/bootstrap.txt) ·
[Transport](query-retention/transport.txt) ·
[Android summary](query-retention/android.txt) / [application trace](query-retention/android-application.txt) ·
[iOS 26.4 composition](query-retention/ios26-extended.txt) / [owner removal](query-retention/ios26-owner.txt) ·
[iOS 27 composition](query-retention/ios27-extended.txt) / [owner removal](query-retention/ios27-owner.txt).

The application fixture uses the ADR's composition rather than replacing loading
with a ListView. Its request delay/completers are deterministic **service inputs**,
not framework retries or publication coordination. Bootstrap additionally completes
older success and failure after the newer result and asserts they cannot overwrite
it; post-disposal completions are ignored. Actual listener removal is independently
checked by widget/bootstrap probes, not inferred from screenshot counters.

## Inspected visuals and driver failures

![Android populated/latest/error/empty/disposed states](query-retention/android-states.jpg)

![iOS 26.4 states](query-retention/ios26-states.jpg)

![iOS 27 states](query-retention/ios27-states.jpg)

Inspected iOS opening, closing and retained reopening samples show native movement,
results becoming available, and no stranded surface in the sampled transitions.
These are not matched independent-native comparisons or a claim that every video
frame is free of defects. Plain Text branches deliberately retain the ADR's direct
composition: on iOS their top-origin text can extend behind status content. No
padding/renderer change was introduced to conceal this; this fixture is functional
composition evidence, **not polished visual/layout acceptance**. The two populated
rows remain visible and tappable. Broader search inset/visual acceptance is separate.

[iOS 26.4 opening](query-retention/ios26-opening-strip.jpg) ·
[closing](query-retention/ios26-closing-strip.jpg) ·
[iOS 27 opening](query-retention/ios27-opening-strip.jpg) ·
[closing](query-retention/ios27-closing-strip.jpg) ·
[latest-query reopening](query-retention/ios27-reopening-strip.jpg).

One Android capture driver failed: its hidden `Pending error query` tap occurred
while the IME window was finishing dismissal. Correlated log times: active false
15:47:48.975, requested body tap 49.155, IME finishInputView 49.208, requested Open
49.233, IME windowHidden 49.235. No pending-error query request was delivered;
Team stayed current. The driver now waits for both HIDDEN and no actual input-method
window, and verifies the intended hidden editor text before reopening. No arbitrary
retry/delay or product compensation was added. [Failed excerpt](query-retention/android-missed-input.txt),
[corrected run](query-retention/android-driver-correction.txt). A requested tap is
not counted as successful input without those checks.

Earlier iOS driver errors used a top-origin fixture button beneath the status bar,
obsolete Cancel selector, or assumed the search field becomes unhittable when
closed. The fixture's page controls were centered; the driver uses the native close
control and waits on actual closed UI/keyboard state. Native field retention is
legitimate. These were fixture/driver corrections, not production fixes.

An exploratory bootstrap teardown replaced the **entire** mounted NativeApp with a
Text widget and hit `Publication boundary disappeared before OPEN` ([excerpt](query-retention/root-replacement-observation.txt)).
That broad root-replacement path remains unverified/unfixed; it was not suppressed.
Final bootstrap checks use normal session teardown, and fresh actual Android/iOS
application tests separately remove the hidden retained search owner and reopen a
new one. This does not prove arbitrary application-root replacement or resolve the
historical automated ordinary-Column publication failure.

## Reused evidence and remaining gaps

The two closed disposal review items remain closed: native cleanup-specific
retirement protection and scene-backed UIKit interrupted-opening regression.
[Focused review evidence](results-lifecycle/focused-review-followup.md) is reused,
including unchanged native failure/abort, cancelled/interrupted completion,
rapid-reopening phase protection and Android theme-reconstruction semantics.
Those tests were not needlessly rerun; this slice changes Dart policy, not native
completion, editing or animation code. Native theme/cancellation and fresh abort
coverage are **reused**, not new live checks in the query fixture.

Unverified/unavailable: actual VoiceOver on physical hardware; declared older-runtime
execution; live Dev transport; full matched-native visual/motion acceptance; this
slice's actual-keyboard submission (query/callback submission is unit-tested and
prior native input evidence is separate). No full repository suite or performance
claim. iOS 26.4's previously accepted native navigation-legibility limitation remains.
The exact original ordinary-Column loading/removal reproduction remains separate;
passing this Text/ListView async example does not prove that different composition.

**Verdict:** the approved query/retention API and existing-guard integration have
focused passing behavioral evidence on all three requested runtimes. This does not
establish complete adaptive-search commit readiness or Phase 15 completion; the
visual/accessibility/compatibility gaps above remain explicit.

## Ownership, API audit and preservation

Existing abstractions inspected:
- AppBarSearch Element/controller listener and native-edit adoption.
- NativePresentationRoot local inherited environment and measured-empty root.
- Ordinary child reconciliation, lifetime envelope, pending release and existing
  hidden-cleanup/publication/retirement lease owners.

Reason a new abstraction is necessary: only a private StatelessWidget adapter is
needed to invoke the callback below the local presentation environment. It adds no
native view, scheduling owner, controller or lifetime.

Ownership analysis:
- Dart owns application query intent, results widget configuration/State, retention
  choice, explicit resources/async work, constraints and structural placement.
- Natively owns controller observation, text-only invalidation/delivered query,
  policy translation, normal reconciliation and exact-lifetime validated cleanup.
- UIKit/MDC own editing/selection/composition, presentation, keyboard, dismissal,
  cancellation, accessibility, control identity and motion.

Platform requirement being satisfied: application content remains available until
native dismissal completes. Retention changes its Dart lifetime, never native
presentation. Why existing ownership is insufficient: it is sufficient internally;
only explicit public composition/lifetime policy and local-context adaptation were
missing. No synchronization machinery was introduced.

Flutter API verified: SearchDelegate/query/buildSuggestions/buildResults/showSearch
semantics from pinned **Flutter 3.47.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`, using the local Git object. Existing complete
AppBar audit reused. Intentional deviations: these are experimental Natively APIs,
not Flutter API equivalence; query argument, text-only invalidation, native editing
and optional application-results retention have their own documented contracts.

Protected example initial SHA-256:
`d21d537912f85dbe355df0ad976a927759108ef9330164a96f015b8b99c12dc7`.
Observed final: `6ba7f6c842d6aa2d700fc1170f33b5e9f38b3e6825de9345d9decda3d46722be`.
It changed externally during this task; it was not edited or restored by this work.
Protected Xcode project stayed
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
Final scoped formatting check: four Dart files unchanged by the formatter.
`git diff --check` passed; local documentation links resolve; the Git index remains
empty. No physical-device operations, staging, commits, pushes or evidence deletion.

[Manifest](query-retention/manifest.json) identifies retained compact files and raw
**local-only** artifacts. `/tmp/query-retention-ios26.mov` and
`/tmp/query-retention-ios27.mov` are local recordings, not Git artifacts or durable
remote links. No owner recording was removed.

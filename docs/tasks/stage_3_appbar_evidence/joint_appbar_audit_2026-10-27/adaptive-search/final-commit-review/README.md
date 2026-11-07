# Adaptive search — combined final commit review

> **30 October acceptance update:** The later confirmed Column/loading/results defect is fixed and accepted, with the original composition verified on Android and both iOS runtimes. Bounded physical VoiceOver and targeted matched native comparisons now pass. Complete acceptance still requires legacy-iOS execution and an implemented production Dev transport; Android API 23 also has a runtime-substrate minimum mismatch. This dated packaging inventory is not a verified current staged snapshot. [Current completion record](../acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md).

29 October 2026. Source: `773cd7c` on `phase/15-android-page-transition`, plus the
working changes recorded in [the exact inventory](inventory.tsv). No staged tree
or new commit was created. This is a review of the combined implementation, not
an assertion that the working tree was clean or that all platform acceptance passed.

**Verdict: ready to package for a bounded, explicitly experimental commit review;
not ready for an unqualified complete-search or Phase 15 acceptance claim.** No
new confirmed production blocker was found. The fixture presentation and stale
ADR cross-reference were corrected. The unresolved historical publication
observation remains a risk, not a demonstrated cause that authorizes supersession.
Packaging must preserve the required four Xcode registration additions separately
from unrelated project edits. No commit or push is authorized by this review.

## Findings and corrections

| Classification | Location | Finding and disposition |
| --- | --- | --- |
| Fixture defect, corrected | `examples/counter/lib/search_query_retention_acceptance.dart:111` | Loading/error/empty Text used the presentation origin without consuming its local safe area. One existing `SafeArea` now wraps every branch, including the populated list. No framework geometry, native placement, transition, padding constant or inset policy changed. |
| Documentation defect, corrected | `docs/adr/0044-adaptive-native-appbar-search.md:100` | An obsolete link still called the subsequently approved query/retention extension unapproved and targeted a nonexistent heading. It now links to the accepted amendment. |
| Packaging dependency, not a production defect | `examples/counter/ios/Runner.xcodeproj/project.pbxproj:26` | Four additions register `NativelyAppBarSearch.swift` as a source. They are necessary for the normal Counter build. The same file contains unrelated symbol-catalogue ordering edits. Leave the protected file untouched now; include only those four additions in later authorized selective packaging. Do not include the whole file or omit the required registration. |
| Unresolved historical observation | [Automated reproduction audit](../automated-reproduction-audit.md) | The original pre-tap publication rejection is real; its input/acknowledgement trigger remains unexplained. Owner manual flows and corrected ordinary-input runs pass. Driver defects do not explain away that rejection. No supersession or guard change follows from this record. |
| Separate framework restriction | [Root replacement excerpt](../query-retention/root-replacement-observation.txt) | Replacing the entire application root with Text reaches `Publication boundary disappeared before OPEN`. This is not the admitted close/reopen, query update or search-owner/page/sheet removal path; those have separate evidence. Arbitrary root replacement remains unfixed. |
| Original composition, subsequent correction | [Original ordinary-Column reproduction](../results-lifecycle/ordinary-column-publication-reproduction.dart.txt) | This review originally did not prove it. The later accepted [Column correction](../acceptance-extended-2026-10-29/column-publication-fix/README.md) now verifies that original flow; no new publication admission. |

The last three rows are not silently accepted as fixed. They prevent claims of
unrestricted asynchronous composition or complete search acceptance. No additional
architectural change was implemented to resolve them in this review.

## Combined implementation review

| Area | Reviewed owner/path | Assessment |
| --- | --- | --- |
| Native mapping | `NativelyAppBarSearch.kt`, `NativelyAppBarSearch.swift`, AppBar attachment and detached fitting | Uses MDC 1.14 Expressive SearchBar/SearchView and UIKit UISearchController. Native components own editing, placement, presentation and motion. The Android effective-construction-theme exception remains limited to search controls, preserving actual editing text/valid selection and the results/page/root identities. |
| Editing/submission/current callbacks | Shared `editor_payload.dart`, existing event bridge and search Element | Reuses validated editing/submission payloads. Native editing is adopted without stale replay. Public completed activity remains distinct from internal results-required lifecycle. Callback replacement reads current configuration; teardown and retired editor checks remain in their existing owners. |
| Query composition | `app_bar_search.dart:238`, `:265`, `:405` | Changed text invalidates the search/results Element, not the owning page. Selection/composition-only changes do not deliver a new query. The builder runs below the presentation-local inherited environment; compatible widgets retain State/native identity. A builder invocation is not a new lifetime. Existing characterization/bootstrap tests cover these boundaries. |
| Default disposal and retention | `app_bar_search.dart:176`, `:265`, `:379` | Completed native dismissal records release; ordinary reconciliation unmounts the old lifetime. The measured empty root and native search/container remain. Coalesced close/reopen processes old release before fresh State. Hidden retained results keep their last framework-delivered query and receive the latest query when required again. This does not pause application futures, streams, subscriptions or arbitrary rebuilding. |
| Asynchronous example | `search_query_retention_acceptance.dart:48–107` | Starts requests in init/update lifecycle, not build. Success and failure require mounted State, the current request identity and current widget query. Disposal retires the request reference; stale completions cannot update a new lifetime. No controller-listener plumbing is required by the results widget. Application-owned service/data/controller lifetime is not implicitly cleared. |
| ABI 8/publication | Native-model immutable OPEN manifest, wire codecs, `native_control.dart`, both host validators | Includes the approved exit-root manifest, nested ordinary entries/exits, unopened same-slot normalization and independently negotiated exact hidden cleanup. No already-open supersession. Release-only authority is not drawable authority for replacement. Existing guards, retirement protection, revalidation and exact matching PUBLISHED baseline promotion remain. |
| Navigation removal | `NativelyPageNavigation.swift:822` and existing transaction/search owner | Rechecks eligibility at BEGIN as well as preparation, schedules dismissal outside the originating commit, and starts removal only from its owned safe native completion. Transaction/association checks prevent duplicate/stale completion authority. Transition guard and recovery are preserved. |
| Measurement/compatibility | Existing cache/service/transports, NATM/NATR v16 kind 3, native construction/fitting | Search measurement extends existing owners and does not upgrade unrelated button records. Search, results-lifecycle and release-publication capabilities are independently negotiated before feature effects. OS availability and transport compatibility remain separate. Dev codec parity is tested; live Dev execution is still missing. |

No new public API, ABI, publication permission, renderer, scheduler or coordination
owner was added in this final review. Existing approved behavior is assessed as a
combined slice, rather than attributing all working changes to the fixture fix.

## Fresh validation

| Check | Result | Scope |
| --- | --- | --- |
| Dedicated Counter Simulator build | **Passed** | Debug, `FLUTTER_TARGET=lib/search_query_retention_acceptance.dart`, current normal Runner project, unsigned simulator target. Uses permanent search source registration; no temporary project edits. |
| iOS 26.4 | **1 UI test passed / 25.071 s** | All four states: populated, pending loading, service error and empty. Actual native opening/close input; content below the observed system status bar, inside the application window and hittable. |
| iOS 27.0 | **1 UI test passed / 25.964 s** | Same fixture and requirements. |
| Actual bootstrap/publication fixture tests | **2 passed** | `query builder ADR async example` under both platform configurations, including stale responses and disposal; actual bootstrap resolver, not widget-only rendering. No native validator is executed by these mocked-host tests. |
| Fixture analysis | **No issues** | The changed dedicated Dart example. |
| Diff/index/protected-file checks | **Passed** | Whitespace check clean, index empty, protected hashes unchanged. |

Permanent new driver: `tool/ios_navigation_control/ControlTests.swift:3393`,
`testSearchQueryResultsSafeArea`. Its expected top boundary comes from the actual
SpringBoard status-bar frame, not Natively's inset calculation. The first attempt
queried `app.statusBars`, which is absent from this app's accessibility hierarchy;
that harness lookup failed before measuring content. The corrected driver queries
the system application. The failed run remains identified in
[validation excerpts](validation.txt); it was not a product failure or hidden retry.

![iOS 26.4: populated, loading, error, empty](ios26-safe-area-states.jpg)

![iOS 27.0: populated, loading, error, empty](ios27-safe-area-states.jpg)

All eight captures were inspected. The messages and rows occupy the safe content
area and remain clear of the native search controls. The test exercises transitions
but adds settled captures, not a new transition recording or timing measurement.
Prior transition strips are reused for unchanged native behavior. Their earlier
unsafe text placement is superseded by these fresh fixture captures.

Reproduction commands (local project paths are relative to the repository):

```text
xcodebuild -project examples/counter/ios/Runner.xcodeproj -scheme Runner -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/query-retention-derived FLUTTER_TARGET=lib/search_query_retention_acceptance.dart CODE_SIGNING_ALLOWED=NO build
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=<26.4 or 27.0 simulator>' -parallel-testing-enabled NO -only-testing:ControlTests/ControlTests/testSearchQueryResultsSafeArea
cd packages/natively
dart test test/bootstrap_test.dart --name 'query builder ADR async example'
```

Install the resulting Simulator Runner app before invoking the Control driver.
The retained [manifest](safe-area-manifest.json) identifies the four state captures
per runtime. Full `/tmp/search-final-review-*` logs, result bundles and derived
builds are local-only artifacts; they are not proposed Git contents.

## Reused evidence and remaining acceptance

These are reused results, not suites rerun in this final review:

| Area | Evidence/status |
| --- | --- |
| Query/retention configuration, identity, listeners and clearing | [Query/retention report](../query-retention-implementation.md): 26 widget/root tests, 14 bootstrap checks, 1 binary lifecycle-event bridge check; Android API 37 application test and two full-application tests on each iOS runtime. |
| Hidden cleanup retirement lease and interrupted-opening harness | [Focused disposal review](../results-lifecycle/focused-review-followup.md): both review items closed; ten focused native package tests per iOS runtime plus one scene-backed Runner test each, Android cleanup rejection/release checks, 17 selection-tool tests. |
| Timing-gap handoff and page/sheet removal | [Handoff report](../search-removal-handoff.md): deterministic failing-before/passing-after regression and actual Dart page/sheet transitions on both iOS runtimes; unchanged guard and transaction recovery. |
| ABI 8, old-host rejection, failed/aborted publications | [Exit/publication report](../retained-exit-publication-followup.md) and [disposal report](../results-lifecycle-implementation.md). Existing validators/capabilities protect effects and baseline promotion. No new validator or framing change in this final review. |
| Actual Android IME, Back, predictive cancellation and TalkBack | [Remaining acceptance](../remaining-acceptance-followup.md), [handoff accessibility](../search-removal-handoff.md#independent-android-accessibility-progress). Bounded real-input evidence; no assertion of every device or accessibility configuration. |
| Submission | [Reproduction audit](../automated-reproduction-audit.md): mandatory actual iOS software-keyboard submission and observed application callback, separate from result activation. Android editor-action checks alone are supplementary; no new complete actual-keyboard submission acceptance is claimed here. |
| Independent native visuals | Reinspected matched Android dark and iOS light/dark images in `review-gap-2026-10-29/`, and query close/reopen transition strips. Native controls are comparable in those states; application result content differs. No complete matched motion/text-scale matrix is inferred from them. |
| Generated/normal build integration | Reused generator source-inclusion test and unsigned profile device-target build, compile only/no installation. Fresh Simulator build above. Not fresh generated-application execution. |
| Originating-page geometry | Owner verified `resizeToAvoidBottomInset: false` resolves the ListView concern through existing Scaffold policy. Default unchanged. Native AppBar collapse/restore comparison remains valid. |
| Accepted native limitation | Tested iOS 26.4 light navigation/backdrop configurations may make native title/subtitle content unreadable; independent UIKit reproduces even without subtitles. Inspected matched 27.0 frames remain readable. Unfixed accepted limitation, no hard-edge workaround. |
| Actual VoiceOver | **Subsequent bounded owner-assisted pass:** default disposal checklist and accessible retained New result after reopening; “Announced; focus usable.” iPhone 14 Pro Max / iOS 27.2, actual gestures, VoiceOver restored OFF. [Record](../voiceover-manual-check.md). |
| Older runtime compatibility | **Subsequent API 24 full-Dart pass** and pre-33 Back correction. Legacy iOS remains unexecuted after official runtime-download failures; API 23 image exists but pinned Flutter requires API 24. [Exact prerequisites](../acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md). |
| Live Dev transport | **Blocked by absent production implementation:** bootstrap selects FFI; development transport remains planned. Implement the framework Dev bridge/selection before live acceptance; debug FFI and codec parity do not substitute. |
| Native visual/motion | **Subsequent targeted matched passes:** MDC API 37.2 and UIKit 26.4/27.0, larger text, light/dark, style clearing and interrupted transitions. [Inspected samples and limits](../acceptance-extended-2026-10-29/acceptance-completion-2026-10-30/README.md). No frame-exact or universal adaptive-device claim. |

No full-repository, performance, display-hitch, physical-finger-latency or full
accessibility claim is made. Broader adaptive-search and Phase 15 gates remain open.

## Exact packaging plan

[inventory.tsv](inventory.tsv) lists every changed/untracked path visible to Git,
its disposition, category, byte count and SHA-256 at this review checkpoint.
[tracked-hunks.txt](tracked-hunks.txt) records tracked hunk headers, and
[packaging-notes.md](packaging-notes.md) explains mixed-file handling and required
dependencies. These are proposed contents, not a staged snapshot; verify again
before any later commit.

Include search implementation, shared-owner adaptations, approved capabilities/
ABI 8, all required tests and golden fixtures, accepted specifications and compact
historical evidence. Probe source snapshots under the evidence directory are
reproducibility records, not active production instrumentation. Raw recordings,
full local logs, caches and build products remain excluded. Retaining a failed
excerpt does not make its historical conclusion authoritative over later audits.

Exclude the owner's example and `assets/sitting 1.png`; preserve unrelated Xcode
ordering changes. The entire protected Xcode file remains untouched during this
task, including the four already-present required registration additions. No
dependency on the owner's example was found: acceptance builds use their own entry
points. A later commit omitting the four required registration lines would be
incomplete; this review does not stage them.

This final follow-up changed only the SafeArea fixture, its focused UI driver,
the ADR link, a dated historical-report qualification and this review evidence.
It did not create further production changes or run unrelated suites.

## Ownership and API-fidelity report

Existing abstractions inspected:
- AppBar search Element/controller listener, shared editor payload and event routing.
- Native search owner, retained presentation root and local MediaQuery/Directionality.
- Ordinary child reconciliation, lifetime envelope, publication admission/holds,
  retirement leases, exact-PUBLISHED promotion and both native validators.
- Existing navigation transaction and removal-only dismissal handoff.
- Measurement cache/service/transports and native configured construction/fitting.
- Existing SafeArea and Control UI-test infrastructure.

Reason a new abstraction is necessary: none in this final review. The fixture
consumes existing local safe-area information; the new UI regression reuses Control.
The already-approved private query composition adapter and shared presentation root
remain their existing owners, not a second renderer or lifecycle coordinator.

Ownership analysis:
- Dart owns application intent/query configuration, results State/resources,
  retention policy, explicit supported styling and structural constraints/placement.
- Natively owns translation, query observation, reconciliation, validated coherent
  publication/cleanup and the approved removal-only transaction handoff.
- UIKit/MDC own native editing, presentation, dismissal/cancellation, keyboard,
  accessibility behavior, internal appearance and transitions.

Platform requirement being satisfied: application results remain available until
native dismissal confirms release, while native surfaces can be detached/retained
according to their platform lifecycle. Why existing ownership is insufficient:
it is sufficient for this correction; the acceptance fixture omitted SafeArea.
No compensating geometry, transition replay or new coordination is warranted.

Flutter API verified: existing complete AppBar and scoped SearchDelegate/showSearch
audit reused. Flutter baseline: 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviations: experimental
Natively AppBarSearch/controller/results composition and retention contracts;
native editing/presentation rather than Flutter's route/rendering architecture.
No public API semantics were changed in this final review and no complete Flutter
equivalence claim is added.

Protected SHA-256 values stayed unchanged from this task's initial checkpoint:

```text
icon_button.dart a9ef451393ea3db98f92ef1e8507e77cdb2518c15da965e99a661c071824aa1b
project.pbxproj cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7
```

No protected-file restoration, physical-device operations, staging, commits or
pushes. No owner recording or excluded evidence was removed.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.

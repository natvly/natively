> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# iOS search-to-owner removal handoff

28 October 2026; timing follow-up 29 October below. **The targeted removal blocker is corrected on iOS 26.4 and
27.0. Complete adaptive-search acceptance remains open; not ready for a complete
search commit.** Owner approval is recorded in ADR-0044’s removal-only amendment.
No ABI, publication admission, public API or Scaffold keyboard-policy change.

## Confirmed cause and native boundary

The failing actual Dart removal reached `NativelyPageNavigation.projectPreparation`
while UIKit’s coordinator was presenting the departing route’s managed
`UISearchController`. That is search presentation, not the route-pop or sheet
transition. The existing generic navigation guard correctly prevented competing
native transitions, but preparation rejected before the search owner could
perform the necessary dismissal. Immediate deactivation/dismissal followed by pop
was already shown insufficient; those historical failures are retained.

A scene-backed independent UIKit reference now verifies the public completion
sequence on both runtimes. Wait for the exact opening/closing transition’s
completion when present, dismiss the owned search controller, then pop from
`dismiss(animated:completion:)`. At the observed dismissal completion, search is
inactive, has no presenter and the navigation coordinator is nil. The comparison
also tries direct explicit dismissal with completion and deactivation/delegate
completion; production uses the exact-transition completion plus explicit
dismissal-completion path, not a delegate-only assumption.

Apple documents [dismissal completion](https://developer.apple.com/documentation/uikit/uiviewcontroller/dismiss(animated:completion:))
after the presented controller’s `viewDidDisappear`. Explicit dismissal does not
reliably invoke the automatic search-dismissal delegate in the tested sequences.
[UIKit source](SearchCompletionUIKit.swift.txt), [Control driver](SearchCompletionControl.swift.txt),
[26.4 events](handoff-uikit26.log.txt), [27.0 events](handoff-uikit27.log.txt).
These are disposable evidence sources, not a second production owner. The fixture
uses a timed test action to acquire opening/closing; no production timer is added.

## Exact correction

- `native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`: side-effect-free
  preparation admits only strict removal-only suffix transactions associated
  with that departing route’s search. Foreign, route and unrelated sheet
  transitions still reject. Reserve the existing transaction, use its existing
  post-commit preparation turn to request search dismissal, and gate ordinary
  removal BEGIN on the owned dismissal completion. Recheck session/active
  transaction/phase/search identity and the ordinary transition guard. Settlement,
  acknowledgement, release and logical-stack promotion remain existing owners.
- `NativelyNavigationTransaction.swift`: expose the existing `beginRequested`
  state read-only; do not introduce another request queue or transaction.
- `NativelyAppBarSearch.swift`: own one exact completion under the approved
  handoff. Native search-transition cancellation preserves authorized removal
  intent, followed by explicit dismissal if needed. Teardown or association loss
  terminates failure; refused completion registration fails instead of leaving a
  pending request. Retired/duplicate completions cannot complete a later request.
  Reconcile activity using the existing deduplicating reporter, without fabricated
  editing, submission or close/open pairs.

A second concrete defect appeared in the keyboard-visible sheet case before any
native PREPARE: `Native item NativeNodeId(10) has no Dart layout node`. Results
bounds changed during keyboard/sheet dismissal. Generic geometry invalidation
walked the logical native-search ancestor, although its presentation layout is
attached directly to the application layout root. The existing
`_PresentationElement` now invalidates its local subtree through that root; it
no longer asks the layout-less native search ancestor for a layout node. This
also preserves the existing shared navigation presentation-root path. No layout
ownership, sizing algorithm, ancestor layout boundary or keyboard compensation
was changed.

## Fresh regression and application validation

All interactive runs below use Debug simulators/emulator, not physical-device or
performance measurements. Source: HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`,
branch `phase/15-android-page-transition`, plus the existing uncommitted
adaptive-search/ABI-8 work and this handoff/local-invalidation correction.

| Check | iOS 26.4 | iOS 27.0 | Scope |
| --- | --- | --- | --- |
| Independent UIKit completion reference | 1 test, 30.381 s | 1 test, 36.664 s | Four public lifecycle sequences/runtime; actual acquired presentation and return Home. |
| Focused native suites | **29 passed**, 14.103 s | **29 passed**, 13.625 s | Six search + 23 navigation tests. Includes cancellation, duplicate/stale completion, teardown, rejected association/registration and exact-once removal settlement. Not a full native-suite run. |
| Full Dart page/sheet lifecycle | **1 passed, 10 cases**, 123.167 s | **1 passed, 10 cases**, 122.822 s | Page/sheet × editing removal, theme/removal, opening/theme/removal, closing/theme/removal, programmatic opening-cancel/removal. |
| Recorded transition inspection | Inspected page, sheet and software-keyboard removal samples | Same | Native dismissal then route removal; no stranded search surface/keyboard in inspected samples. Not all cancellation gestures or visual states. |

[26.4 native](handoff-ios26-native.log.txt) · [27.0 native](handoff-ios27-native.log.txt)
· [26.4 application](handoff-ios26-dart-lifecycle.log.txt) · [27.0 application](handoff-ios27-dart-lifecycle.log.txt).

The permanent `testRemovalDuringOwnedSearchOpeningWaitsForDismissalAndSettlesOnce`
uses the real navigation wire/bootstrap and controlled public coordinator
completion: BEGIN cannot happen early, cancelled search opening still completes
authorized removal, and settlement/acknowledgement are exact-once. The four
owner-removal search regressions independently require one completion, no fabricated
activity/editing, inert retired callbacks and no indefinitely pending request after
teardown or refused registration. Existing rollback/release tests pass as part of
the selected navigation suite. The earlier real application rejection is retained
in [the original failure](final-ios27-opening-removal-failure.log.txt); no claim
that every new native regression was separately run against reverted production.

The new retained-results resize regression **fails before** the local-invalidation
correction ([trace](handoff-dart-geometry-before.log.txt)) and passes afterward:
**10 search widget tests** ([log](handoff-dart.log.txt)) and **7 shared presentation
materialization/navigation-root tests** ([log](handoff-presentation.log.txt)).
It supplies independently chosen 320-wide bounds and heights 400 → 220 → 400 → 300,
asserts actual root/scroll dimensions, stable search/results/scroll IDs and a clean
dirty queue. This tests geometry changes, not just an empty results label.
Targeted analysis of the changed presentation source and search test:
[no issues](handoff-analyze.log.txt).

The actual Dart fixture is
`examples/counter/lib/search_lifecycle_acceptance.dart`; permanent driver
`tool/ios_navigation_control/ControlTests.swift::testSearchDartPageAndSheetLifecycle`.
Build that separate target with the pinned Flutter Zero runtime, then run the
Control test against each named iPhone simulator. The fixture’s short delayed
remove/close actions are input used to interrupt native motion, never a production
retry. Editing-removal cases acquire the software keyboard and type `annual`.
Settled/theme cases assert retained results State and current callback increment
once; every removal returns to a hittable surviving Home with no editor/keyboard.
The opening-cancel action is programmatic fixture input. Controlled native
coordinator cancellation is covered; universal real interactive-gesture
cancellation is **not** established by these runs.

## Transition evidence

Each contact sheet contains samples 125 ms apart from the recorded screen; sample
labels are absolute video time. Extraction uses `fps=8`, timestamp burn-in, 180 px
wide frames and an 8×2 grid. Variable-frame-rate captures may repeat held frames.
This is visual sampling, **not** display pacing, hitch counting or finger latency.
Raw recordings and hashes are [local-only manifest entries](handoff-local-artifacts.json),
not included in Git; capture may finish before the final test case ends. Test logs
establish all ten cases, not a claim that every case is fully recorded.

| Sample | 26.4 | 27.0 |
| --- | --- | --- |
| Search dismissal then page removal | [41.500–43.375 s](handoff-ios26-page.jpg) | [38.750–40.625 s](handoff-ios27-page.jpg) |
| Search dismissal then sheet removal | [109.000–110.875 s](handoff-ios26-sheet.jpg) | [105.000–106.875 s](handoff-ios27-sheet.jpg) |
| Software-keyboard removal | [28.000–29.875 s](handoff-ios26-keyboard.jpg) | [25.000–26.875 s](handoff-ios27-keyboard.jpg) |

Inspected motion shows the owned search/keyboard leaving before the ordinary
navigation completes, then Home remains available. No frozen transition or
compensating geometry was added. Transient native dimming is not claimed fixed by
this work. The accepted **unfixed** iOS 26.4 native navigation-title/backdrop
legibility limitation remains unchanged, including reproduction without subtitles.

## Independent Android accessibility progress

Fresh full-Dart `SearchDartAccessibilityAcceptanceTest.asynchronousFocusedResultRemoval`
passed **1 test / 21.858 s** on the Fold API-37 emulator with MDC 1.14.0 Expressive.
[Result](handoff-android-dart-accessibility.log.txt),
[actual touch/focus events](handoff-android-dart-accessibility-events.log.txt),
public emulator-console driver (`dart run tool/evidence/talkback.dart EMULATOR OUTPUT dart`).
TalkBack reaches editor, enabled/disabled results and retained result using real
exploration/swipes/double taps. Activating Annual triggers actual asynchronous
Dart removal plus a fresh entry; the old view detaches, keyed sibling/results-root
identity stays, current Retained callback activates once, and native dismissal
restores search-entry focus. This closes the earlier Android full-application
focused-result-removal gap, not the iOS VoiceOver gap. No Android production
correction was required. The previous matched independent MDC traversal evidence
is reused. Earlier accessibility-settings restoration was verified; a final
post-run query failed with `Can't find service: settings`, so no fresh final
Android-settings verification is claimed.

## Integration, restoration and remaining gates

The normal owner target builds with the pinned runtime using
`flutter build ios --profile --no-codesign --no-pub -t lib/icon_button.dart`:
**42.2 s, 15.5 MB** ([log](handoff-normal-profile-build.log.txt)), device target
compile only, no device install or operation. Permanent search Swift registration
is retained. Generated-project source inclusion’s earlier passing test is reused;
a new full generated-application run is not claimed. Local build configuration
files were restored byte-for-byte after the separate fixture builds
([restoration manifest](handoff-restoration.json)).

Protected example SHA-256 before/after:
`9c934aa910d59fbc1b11decad731c81b0a1f91a16952cd285325441a415d54a5`.
Protected Xcode project SHA-256 before/after:
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
No overwrite of concurrent edits, physical-device operation, staging, commit or
push. Temporary UIKit roots and diagnostic logging restored; concise reproduction
text retained. No XCTestDevices clones remain. Unrelated working changes are not
part of this handoff inventory.

Still unverified: actual VoiceOver traversal/activation/focus and asynchronous
focused-result removal; iOS 16–25 execution; Android 23–35 essential editing/results/
submission/dismissal execution; comprehensive matched dark/text-scale/style/motion
matrix and owner visual acceptance; all real interactive cancellation combinations.
Existing Android IME/candidate restart, predictive cancellation, ABI-8 asynchronous
results on Android/iOS/iPad, immutable manifest and native styling evidence are
reused, not rerun or relabeled fresh. No additional approval is needed for this
implemented handoff, but these acceptance gaps prevent a complete-search verdict.
Phase 15 remains open.

## Required ownership and abstraction analysis

Existing abstractions inspected:
- Existing navigation preparation/control/rollback/release and transaction
  `beginRequested`; no transport success is treated as observed settlement.
- Existing search association, presentation/delegate activity and teardown owners.
- Existing retained presentation-root local environment/layout invalidation.
- Existing Control, Dart application and native accessibility fixtures.

Reason a new abstraction is necessary: **none**. The approved handoff extends
start eligibility of the same transaction and adds its exact completion to the
existing search owner. No new coordinator, timer, replay or queue.

Ownership analysis:
- Dart owns: application removal intent, controller/results State, keys,
  constraints and structural layout.
- Natively owns: validated transaction admission, current event authority, retained
  lifetime, exact completion correlation and local presentation-root invalidation.
- Native platform owns: search/editor/keyboard presentation and dismissal, native
  transition completion/cancellation, and subsequent route/sheet motion.

Platform requirement being satisfied: do not remove the presenter during its
owned UIKit search transition. Why existing ownership was insufficient: generic
Phase-A transition rejection happened before search dismissal; BEGIN could arrive
before that dismissal finished. The owner approved only that removal-specific
completion handoff. The generic guard remains for other transitions.

Flutter API verified: prior ADR-0044 full public-surface audit reused; no additional
public API here. Flutter baseline: pinned 3.47.2. Intentional deviations: approved
adaptive native search and Android construction-theme editor replacement; this
handoff adds no further public semantics or claim of full Flutter search fidelity.


## 29 October review follow-up: search opens between PREPARE and BEGIN

**The review finding is confirmed and corrected.** Preparation-time search
eligibility was incorrectly treated as lasting until BEGIN. If search was inactive
at PREPARE, or its preparation-time dismissal had already completed, BEGIN could
accept removal while a new opening required dismissal, without owning any
completion that would start removal or fail it. This is a Natively lifecycle gap,
not new evidence of a UIKit failure. The two deterministic ordering regressions
failed before the correction: **2 tests / 26 cascading assertion failures / 28.117 s**
on iOS 27.0 ([before excerpt](timing-before-ios27.log.txt)). Missing completion
registration and no BEGIN/settlement are the primary failures; the later assertions
are consequences, not 26 independent defects. Before-fix execution of every new
negative case or an application-level failure is not claimed.

### Precise change inventory for this follow-up

This inventory is relative to the existing uncommitted search/handoff work, not
an inventory of the entire working diff:

- `native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`: extract the
  preparation-time post-commit dismissal into `dismissSearchBeforeRemoval` and
  use it from BEGIN too. Reevaluate the current exact route/search association.
  Reuse a pending completion rather than registering a competing handoff. A stale
  scheduled turn is inert; missing association or rejected completion follows
  existing preparation rollback. BEGIN/removal still requires UIKit completion
  and the unchanged transition guard.
- `native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift`: expose whether the
  existing `removalCompletion` is pending, read-only. No new stored state. Existing
  completion identity, cancellation, teardown and activity deduplication remain
  the owners.
- `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`: generalize the
  existing opening test and add six regressions for the two new orderings,
  association loss followed by a new transaction, search teardown, owner close
  and refused completion registration. They use the real wire/navigation owner
  with a controlled public native completion boundary, not a fake transaction.
- `tool/ios_navigation_control/ControlTests.swift`: add
  `testSearchActivationAfterRemovalPreparation` for actual Dart page and sheet
  removals, usable surviving page, reopened search/results and exactly one current
  result callback per activation.
- ADR-0044: clarify BEGIN reevaluation as completion of the accepted removal-only
  contract. No new admission, ABI, publication or public API decision.
- This report, concise logs, four sampled transition images, a verbatim diagnostic
  Dart source and the artifact/restoration manifest listed below.

No changes in this follow-up to `NativelyNavigationTransaction`, publication,
Android, presentation-root geometry, Scaffold defaults or native navigation guards.
The earlier presentation-root correction and ABI-8 work remain intact.

### Fresh validation

| Check | iOS 26.4 | iOS 27.0 |
| --- | --- | --- |
| NavigationPageTests + NativelyAppBarSearchTests | **35 passed**, 21.719 s | **35 passed**, 21.437 s |
| Actual Dart lifecycle XCUITest | **1 passed**, 29.252 s | **1 passed**, 30.586 s |
| Application cases inside that test | Page + sheet late activation; both return Home, reopen search and activate a current result callback once | Same |
| Recorded transition output | Inspected page and sheet removal, no stranded search/keyboard in inspected samples; surviving Home is interactive | Same |

[26.4 native](timing-ios26-native.log.txt) · [27.0 native](timing-ios27-native.log.txt)
· [26.4 Dart](timing-ios26-dart.log.txt) · [27.0 Dart](timing-ios27-dart.log.txt).
Native selected suites are 29 navigation and 6 search tests per runtime, not a
full native-suite run. The tests independently require no registration inside the
mutation commit, no early removal, a single owned completion, exact-once BEGIN/
settlement/release, retained destination/results identity, and inert duplicate or
retired completions. Cancelled native opening retains authorized removal intent;
association loss, teardown and refused registration terminate instead of waiting.
A prior failed handoff is acknowledged before a new transaction is admitted;
the prior completion cannot start or settle the latter.

[Diagnostic Dart source](SearchRemovalTimingFixture.dart.txt) retains the complete
separate fixture. Its one-shot observer delegates the unchanged batch to the real
bootstrap consumer, then calls the ordinary search controller after successful
PREPARE and before normal commit-success work queues BEGIN. It neither substitutes
a host nor bypasses publication/navigation resolution. The real emitted order is
PREPARE → search-active command → BEGIN in both page and sheet cases:
[26.4 trace](timing-ios26-batch-trace.log.txt),
[27.0 trace](timing-ios27-batch-trace.log.txt).
A printed BEGIN is the Dart command, not a claim that native removal has begun.
No production instrumentation or diagnostic scheduling hook was added.

The fixture built with pinned Flutter Zero in Debug simulator mode (54.3 s).
Sources: HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297` plus existing uncommitted
search/ABI-8 work and this correction. Exact source hashes and local recording
paths/hashes are in [the manifest](timing-artifacts-restoration.json). These are
functional simulator results, not performance or physical-device measurements.

Reproduce by temporarily copying the retained fixture to
`examples/counter/lib/search_removal_timing_acceptance.dart`, building that target
with the pinned runtime, and running the named Control test. Native focused tests:
`xcodebuild -scheme NativelyIos -parallel-testing-enabled NO
-only-testing:NativelyIosTests/NavigationPageTests
-only-testing:NativelyIosTests/NativelyAppBarSearchTests test` from `native/ios`,
with the explicit simulator destination. Control uses
`tool/ios_navigation_control/Control.xcodeproj`, scheme `Control`,
`-only-testing:ControlTests/ControlTests/testSearchActivationAfterRemovalPreparation`.
Destinations: iOS 26.4 `21D1D23A-4F67-45D6-8002-4522F9BC3403`; iOS 27.0
`394B2939-328F-412D-9199-74C45E9164E6`.

### Transition evidence and scope

The samples show late opening, its dismissal, then ordinary page/sheet removal.
Each image contains 16 frames sampled at 8 fps; timestamps printed on tiles are
recording positions, not measured callback latency. The 26.4 page strip also
includes the start of the intentional reopening at its end.

| Runtime | Page | Sheet |
| --- | --- | --- |
| iOS 26.4 | [13.000–14.875 s](timing-ios26-page.jpg) | [25.625–27.500 s](timing-ios26-sheet.jpg) |
| iOS 27.0 | [20.000–21.875 s](timing-ios27-page.jpg) | [32.000–33.875 s](timing-ios27-sheet.jpg) |

Raw recordings/full logs remain local `/tmp` artifacts, **not included in Git**;
the manifest warns that temporary storage is not durable. Sampling does not prove
all-frame visual/motion fidelity or all real interactive cancellation combinations.
The accepted, unfixed iOS 26.4 native title/backdrop legibility limitation remains;
no foreground or hard-edge workaround is introduced.

### Ownership, reused evidence and verdict

Existing abstractions inspected: PREPARE/control/rollback and current navigation
transaction/phase, `requestBegin`/`hasRequestedBegin`, exact search completion and
teardown owner, real bootstrap consumer and existing Control driver.
Reason a new abstraction is necessary: **none**. One private shared helper and a
read-only query of existing completion state are sufficient. The post-commit turn
already exists; no new timer, queue, retry, epoch or coordinator.

Ownership analysis:
- Dart owns: removal/search intent, results State and structural layout.
- Natively owns: validated current transaction, completion correlation, retained
  lifetime and explicit terminal failure through existing rollback/recovery.
- Native platform owns: search presentation/editing, completion/cancellation and
  subsequent page/sheet motion.

Platform requirement being satisfied: remove an owner only after UIKit safely
relinquishes its search surface. Why existing ownership was insufficient:
preparation-time eligibility could expire before BEGIN, creating a wait with no
owner. BEGIN now uses the same approved completion owner; no ownership transfer.
Flutter API verified: previous ADR-0044 full audit reused, no public API change.
Flutter baseline: pinned 3.47.2. Intentional deviations remain the accepted native
adaptive-search contract; none added here.

Reused without rerun: independent UIKit completion reference, earlier 10-case Dart
lifecycle checks/runtime, presentation-root geometry tests, Android IME/TalkBack/
predictive-back evidence, ABI-8 publication and generated/normal-profile build
checks. The Swift correction does not change those shared/public paths. No fresh
Android, broad Dart-unit, full native suite, generated-project or profile build
claim is made for this narrow follow-up.

The disposable Dart file was retained verbatim as text, then removed from the
example directory. Generated build target files were restored byte-for-byte only
after verifying they still matched this run. Both protected example/Xcode hashes
match their starting values ([manifest](timing-artifacts-restoration.json)). No
XCTestDevices clone directory exists. No physical-device operation, staging,
commit or push. Unrelated working changes are preserved.

**The timing gap is fixed; complete adaptive search is still not ready for a
complete-acceptance commit.** Remaining gates are actual iOS VoiceOver traversal/
activation/focus and asynchronously removed focused results, essential execution
on unavailable supported older runtimes, comprehensive matched dark/text-scale/
style/motion acceptance and owner visual review, plus all real cancellation
combinations not covered by prior evidence. Phase 15 remains open.

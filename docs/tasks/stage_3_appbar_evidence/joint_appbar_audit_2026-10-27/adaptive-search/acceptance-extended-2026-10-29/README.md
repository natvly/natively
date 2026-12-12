# Extended adaptive-search acceptance — 29 October 2026

**Verdict: broader search acceptance remains open.** The confirmed ordinary-input
Column/loading/results publication defect is now corrected and verified in the
original composition on Android and iOS 26.4/27.0; see the
[focused correction and fresh evidence](column-publication-fix/README.md).
Native Back below API 33 was a separate confirmed defect and is corrected.
Actual VoiceOver now has bounded owner-assisted passes for default disposal and
optional retention. Fresh matched native theme/motion checks pass on Android and
iOS 26.4/27.0. Live Dev cannot execute because the production transport is not
implemented. Older iOS execution requires an additional compatible runtime/toolchain.
See the [30 October completion record](acceptance-completion-2026-10-30/README.md)
for exact observations, failed harness evidence and prerequisites. Phase 15 stays open.

This report supersedes stale environment/readiness statements in the previous
acceptance and final-commit-review reports. It does not supersede their retained
failed evidence or accepted native limitations.

## Source and environments

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch
`phase/15-android-page-transition`, plus the existing dirty search/publication
checkout. The [manifest](manifest.json) records relevant source/protected-file
hashes and local raw-artifact paths. No isolated clean commit tree was validated.

- Android 7.0 / API 24 Google APIs ARM64, newly installed system image revision 29,
  explicit `emulator-5558`; separate generated Search Acceptance application,
  debug, MDC 1.14.0 Expressive. New emulator uses **host GPU / Metal**, not software
  rendering. This does not mean the emulator uses no CPU.
- Existing Pixel 9 Pro Fold, API 37.2, `emulator-5554`, same separate app/debug
  fixture and MDC foundation. Its original keyboard subtype is restored after
  input checks. The owner's emulator is preserved.
- Physical iPhone 14 Pro Max (`iPhone15,3`), iOS 27.2 (24B119), identified as
  BinEmmanuel’s iPhone (new). Separate **Search Acceptance**, bundle
  `com.natively.acceptance.searchacceptance`, profile build. Counter was not
  replaced. Device identifiers are unnecessary in this evidence package.
- iOS 26.4 (23E244) and 27.0 (24A434) simulator comparisons and application checks
  below retain their original debug-build provenance. iPad 27 evidence is reused.
- Xcode 27.1 (27A9275), macOS 27.0.1. Pinned Flutter Zero was used. Debug results
  are functional evidence, not release timing, display-hitch or finger-latency data.

## Completed acceptance matrix

Fresh means executed in this extended session; reused refers to the original
linked report and snapshot. Partial or blocked rows are not acceptance claims.

| Area | Status and evidence | Exact remaining prerequisite/action |
| --- | --- | --- |
| Android ordinary Back on API 24 | **Fresh fixed/pass.** Permanent native regression fails before correction (1 failure / 10.513 s), passes after. Search consumes Back before the independently observed route, hidden search yields, teardown retires interception. | API 33+ MDC ownership is unchanged. Not a proof of every older Android release. |
| Full Dart → FFI → native keyboard/results/disposal/retention | **Fresh pass:** API 24 combined Back + full-Dart tests, 2 / 10.539 s; API 37.2 full-Dart, 1 / 11.180 s. Real software keys type `report`, actual keyboard Search key gives submission exactly once, result activation updates asynchronously, normal close disposes once, reopen creates fresh State, hidden retention/reopen preserves its lifetime. | Those earlier runs use the keyed direct ListView. The original Column flow now passes separately below. |
| Native search Back arrow | **Fresh pass:** API 24 full-Dart 1 / 9.539 s, three actual arrow closures. Package/class-qualified target reaches HIDDEN. | Earlier unqualified Back selector matches both system navigation and application arrow. Exact receiver in the old failed tap was not recorded; do not retrospectively claim it is proved. |
| API 24 full-Dart theme/owner lifecycle | **Fresh pass**, 1 / 7.189 s. Page → search → IME Back → theme replacement while keyboard dismissed → current callback once → Dart page removal. Actual results root retained, old SearchView detached, no orphaned owner/IME/modal accessibility after removal. | API 24 theme replacement while keyboard remains visible, actual composition and predictive Back are not established by this run; newer-runtime IME evidence remains separate. |
| Original Column asynchronous composition | **Fresh fixed/pass:** 39 focused publication and 5 full-bootstrap tests; original full-Dart app passes Android API 37.2 (two runs), iOS 26.4 and 27.0 (two query/async cycles per run). Earlier failed evidence remains below. | Retained suffix slot shifts now use existing coupled-removal validation. No new admission, supersession, ABI or validator change. [Exact evidence and limitations](column-publication-fix/README.md). |
| Actual VoiceOver | **Fresh bounded owner-assisted pass, 30 October:** default disposal checklist answered “It works fine”; retention preserved New after close/reopen, clarified “Announced; focus usable.” Identified iPhone 14 Pro Max, iOS 27.2, separate profile acceptance app; actual swipes/double taps. | Checklist-level observation, not a detailed spoken transcript or new instrumented callback count. Reused application logs establish event/disposal counts separately. VoiceOver restored OFF. [Exact record](acceptance-completion-2026-10-30/README.md). |
| TalkBack, focused-row removal | **Reused bounded pass**, matched native traversal plus full-Dart async focused-row removal in final-acceptance/removal-handoff reports. | No rerun invalidated by the legacy-only Back addition. Does not establish iOS VoiceOver. |
| API 36 / iPad 27 | **Reused bounded pass**, native Android essential-input run and full-Dart iPad async/teardown. | Not a substitute for the declared older iOS boundary. |
| Older iOS execution | **Setup attempted, blocked.** Official downloads for iOS 18.5 ARM64/default, 18.6 default, 18.0 default and iOS 17.5 universal return unavailable catalog variants (exit 70). Existing 26.4/27.0/27.1 runtimes do not cover legacy behavior. | Obtain a compatible Apple-distributed iOS 17/18 runtime DMG and import with `xcodebuild -importPlatform`, or use a compatible Xcode/host with that runtime. iOS 16 needs its compatible older toolchain/host. Compile/availability checks do not close execution. |
| Android API 23 | **Image setup attempted/installed, generated build cannot target it:** pinned Flutter `FlutterExtension.kt` minimum is 24. API 24 is the oldest executed generated application here. | Resolve/document declared Android minimum versus runtime substrate minimum before claiming API 23 app support. No dependency/minSdk change made. |
| Live Dev | **Blocked by absent implementation**, not an untried launch. `SUPPORTED_SURFACE` marks development transport planned; bootstrap selects FFI and no production Dev MutationConsumer/bridge exists in the checkout. Debug Flutter still uses FFI. | Implementing a real Dev transport is a separate framework prerequisite/approval; codec parity is not live behavior. No fake Dev mode was added. |
| Native visual/motion | **Fresh bounded comparison:** API 37.2 dark/1.5 scale MDC reference 1 / 12.305 s, Natively owner 1 / 12.221 s; real keyboard submission once, enabled result once, disabled result, keyboard Back, close/reopen/interruption. Reused/fresh-session iOS 26.4/27 dark/XXXL full-Dart and UIKit runs below. | Not physical display/finger timing or complete visual acceptance. API 24 recording encountered OMX/mediaserver failure; settled API 24 images and state/log checks are not a motion recording. |
| Removal, timing gap, ABI 8 cleanup/leases | **Reused pass**, reviewed timing-gap regressions and real Dart page/sheet removal, disposal/lease/scene-backed harness evidence. | No publication or navigation expansion here. |
| Normal/generated/profile builds | **Reused pass** from final acceptance: normal source registration, generated source inclusion and unsigned profile target. New API24/API37 generated Android APKs build/install/run. | No physical Counter installation. Complete generated-project visual acceptance is not inferred from compilation. |

The owner-verified `resizeToAvoidBottomInset: false` remains existing configurable
Scaffold policy. No default, inset compensation or search-specific geometry change.
The accepted iOS 26.4 native navigation-legibility limitation remains unfixed;
matched inspected iOS 27 transitions stayed readable. No hard-edge workaround.

## Confirmed correction: legacy Android system Back

MDC's `MaterialBackOrchestrator` registers its platform dispatcher on API 33+;
its source has no equivalent registration below that boundary. SearchView's
public `handleBackInvoked()` is the supported component operation. The existing
search owner now connects the Activity's existing OnBackPressedDispatcher below
33 while SearchView is not HIDDEN. Detachment, teardown and theme reconstruction
retire the callback; the replacement acquires its own attachment. The callback
calls MDC, which retains native transition/dismissal ownership.

Production: `native/android/src/main/kotlin/com/natively/android/NativelyAppBarSearch.kt`
(legacy attachment/dispatcher registration, transition enablement and disconnect).
Permanent regression:
`examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchLegacyBackAcceptanceTest.kt`.
No new wire/public API, queue, timer, route coordinator or search interaction model.

Primary source:
[MDC 1.14 back orchestrator](https://raw.githubusercontent.com/material-components/material-components-android/1.14.0/lib/java/com/google/android/material/motion/MaterialBackOrchestrator.java),
[SearchView public operation](https://raw.githubusercontent.com/material-components/material-components-android/1.14.0/lib/java/com/google/android/material/search/SearchView.java).
The restricted orchestrator implementation was inspected, not called by Natively.

## Previously confirmed Column publication failure — corrected

The following preserves the original failed run. The
[follow-up correction](column-publication-fix/README.md) diagnoses an implementation
misclassification and verifies the unchanged composition end to end. It does not
need a new publication decision or weaken the fresh-refill guard.

Exact fixture: [ColumnSearchAcceptance.dart.txt](ColumnSearchAcceptance.dart.txt).
SafeArea → Column(query, submission, conditional Refreshing label, Expanded →
ListView(results)). Start the isolated application, open native search, type
`report` with actual keyboard keys, press keyboard Search (submission count 1),
tap Annual once. The 250 ms application future removes the loading label and
replaces Annual with New. No withheld acknowledgement, synthetic publication or
arbitrary root replacement is used.

Correlated log, same run:

- 17:10:54.614: application observes submission 1, query report.
- 17:10:54.913: Annual callback 1 starts the loading update.
- 17:10:55.165: application future commits its results update.
- 17:10:55.174: admission sees old label ID 17, ordinary boundary ID 10,
  candidate retained UIScrollView ID 13, original slot 2, branch Expanded;
  rejects `Unopened replacement must refill the original ordinary slot only`.

Earliest visible symptom: Refreshing/old results remain, although application
state completed the update. [In-app failure capture](api24-diagnostic-in-app.png).
The temporary diagnostic at admission was restored; the fresh-refill guard remains
unchanged by the subsequent classification correction.

`native_control.dart`'s `_normalizeUnopenedSameSlotReplacement` requires fresh
ordinary UIView replacement in the original slot. Here removing a label shifts a
**retained scroll subtree** into that position. That is not the approved fresh
same-slot replacement. The correction leaves this retained branch to the existing
no-slot coupled-removal owner, which already validates its retained structure and
eligible nested result changes. The failure does not establish already-open
supersession or justify weakening that guard. Identity, order, exact publication
and native validator restrictions remain in place.

[DirectListSearchAcceptance.dart.txt](DirectListSearchAcceptance.dart.txt) is the
passing geometry/keyed-content control. Its pass establishes functional input and
lifecycle, not arbitrary async composition. Keep both reproductions; the original
Column fixture now also passes without being replaced by that control.
The historical pre-tap rejection's exact trigger remains unknown; no causal
equivalence to this new, logged failure is asserted. Whole-application root
replacement remains a separate restriction, not an admitted search removal flow.

## Driver corrections and negative evidence

- API24's WindowInsetsCompat IME visibility returned false while the recording/
  capture visibly showed the keyboard. The driver now observes actual interactive
  accessibility windows of TYPE_INPUT_METHOD. A failed observation is preserved.
- API24 `cmd uimode night` responds “No shell command implementation.” The driver
  uses public UiModeManager nightMode for the actual native configuration change,
  alongside the Dart theme request, and restores the original mode. It does not
  introduce a production theme mechanism.
- A global “Back” selector is ambiguous: the system navigation ImageView and app
  ImageButton are both exposed. The focused follow-up logs package/class/window/
  bounds, selects the app ImageButton and observes three HIDDEN completions.
  Its fresh pass does not prove where the earlier unlogged tap landed.
- Early full-Dart attempts tried a result before SHOWN/IME readiness. Corrected
  tests require actual native state/focus/window conditions, not retries or
  arbitrary extra delays. Failed logs remain local and in the manifest.

## Physical-device evidence and boundaries

The initial partial observation was “Unavailable report result, dimmed button”
(normal UIKit disabled announcement); Annual activation showed Refreshing documents.
That initial capture alone did not establish asynchronous discovery or focus recovery.
It is retained as earlier evidence, not reinterpreted as a complete pass.

The subsequent actual-gesture default-disposal checklist received the owner's
“It works fine.” For retention, the owner reported New remained after close/reopen,
then explicitly clarified **“Announced; focus usable.”** This closes the bounded
physical VoiceOver check for both policies. It is an owner observation rather than
a new instrumented event trace; no detailed spoken transcript is claimed.
See the [completion record](acceptance-completion-2026-10-30/README.md).

VoiceOver was restored **OFF**, verified through device status. Counter was not
replaced. A phone-call interruption required foregrounding the acceptance app;
it is not classified as a search failure. CoreDevice recording returned unsupported
operation 1001; no physical transition movie is claimed. The
[manual protocol and completed record](../voiceover-manual-check.md) remain available.

## Visuals, artifacts and reproducibility

[Android dark/larger-text comparison](android-dark-large-comparison.jpg),
[owner transition samples](owner-motion-final.jpg),
[independent MDC samples](reference-motion-samples.jpg),
[API24 final state](api24-passing-final.png), [API37 final state](api37-passing-final.png).
Both final application screenshots retain `report` in the closed native SearchBar
and show Submission 1: report / retention enabled. A later API24 screenshot taken
after instrumentation exited foregrounded Counter; it is deliberately not used
as proof of the fixture's home state.

Android raw movies are **local, not in Git**: owner 59.251 s (final sequence
approximately 48–59 s), reference 22.040 s (approximately 9–20 s). Inspected 2 fps
samples show native containment/keyboard/close-reopen behavior; they cannot measure
physical frame pacing or finger latency. Earlier iOS dark/XXXL full-Dart runs:
26.4 1 / 22.472 s, 27.0 1 / 22.835 s; independent UIKit 1 / 23.009 s and
1 / 22.560 s. Their retained original captures/recordings remain in the previous
acceptance evidence. Not every compared screenshot has identical keyboard phase.

[run-excerpts.txt](run-excerpts.txt) contains selected passes, failing-before Back,
application failure and runtime setup errors. Disposable fixture/driver source
snapshots here reproduce the checks in the isolated generated project. Build with
the pinned Flutter runtime; install Gradle's `build/app/outputs/apk/debug/app-debug.apk`
and matching AndroidTest APK, not a stale Flutter-copied APK. Use explicit serials.
For the native-arrow variant pass `-e closeArrow true`; default uses system Back.
The lifecycle driver uses `-e route 'Open page' -e mode 'Remove owner'`.
No raw videos, full logs, local dependency paths or build products are packaged.

## Ownership and abstraction report

Existing abstractions inspected:
- NativelyAppBarSearch's attachment, native transition and theme retirement paths.
- Activity OnBackPressedDispatcher and SearchView's public back operation.
- Dart bootstrap/publication admission and the retained ordinary-slot proofs.
- Existing results lifecycle/retention, normal reconciliation and event owners.

Reason a new abstraction is necessary: none. The legacy Back connection extends
the existing search owner; test drivers are disposable evidence, not production
architecture. No publication extension was made. The later Column correction
routes retained-slot occupants through existing coupled-removal validation; its
separate ownership/test report is linked above.

Ownership analysis:
- Dart owns application query/results intent, State and structural layout.
- Natively owns configuration translation, lifecycle release, existing Activity
  integration and validated publication.
- Native platform owns editing, keyboard, accessibility, search presentation,
  motion and Back handling through MDC/UIKit.

Platform requirement being satisfied: baseline system Back must dismiss an owned
search surface before the route. Existing ownership was insufficient below API33
because MDC has no platform back registration there; using the existing Activity
dispatcher supplies that connection without taking native motion ownership.

Flutter API verified: no new public API in this correction; existing scoped audit
reused. Flutter baseline: pinned 3.47.2. Intentional deviations: AppBarSearch and
its lifecycle/retention API are documented Natively extensions, not showSearch or
SearchDelegate rendering/navigation equivalence.

Fresh checks: Android runs above, five AppBarSearch unit tests (5 / 5.714 s),
generated APK builds and focused artifact/diff checks. No unrelated suite rerun
or fully green repository claim. Protected example/Xcode hashes remain unchanged;
no staging, commit or push. Full search and Phase 15 remain open.

## 30 October native comparison update

The [completion record](acceptance-completion-2026-10-30/README.md) adds matched
MDC 1.14.0 / API 37.2 and UIKit 26.4/27.0 light/dark, larger-text, style-clearing
and interrupted opening/closing samples. Targeted native tests pass; real iOS
software-keyboard submission is required. These supplement reused full-Dart
lifecycle/publication/IME evidence and do not establish frame-exact motion,
performance, universal accessibility or legacy-iOS execution.

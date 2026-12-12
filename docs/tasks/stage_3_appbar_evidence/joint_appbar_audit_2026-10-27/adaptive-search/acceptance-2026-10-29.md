# Adaptive search acceptance follow-up — 29 October 2026

> **Extended acceptance update:** The extended acceptance session installed/executed API24, corrected legacy Android Back, partially exercised physical VoiceOver, attempted older iOS setup and reproduced a separate ordinary-Column publication failure. Earlier environment and no-production-change statements below are historical. [Current matrix](acceptance-extended-2026-10-29/README.md).

> **Current audit qualification:** the [reproduction audit](automated-reproduction-audit.md)
> confirms pre-tap publication errors but withdraws the intervening review's claim
> that their cause and the result-tap failure were explained. Owner recordings and
> two fresh iOS 26.4 tests pass. The exact original trigger remains unresolved;
> mocked withheld-acknowledgement tests do not justify supersession. Mandatory
> submission and Android reference corrections remain bounded evidence.

**Complete adaptive search is not ready for an unqualified commit-readiness claim.**
No new production defect was established or production correction retained in this
follow-up. Fresh native input/comparison runs pass within the bounds below. Actual
VoiceOver and legacy-runtime execution are unavailable; complete matched motion
acceptance remains unfinished. One initial iOS application failure remains
unexplained and is retained alongside successful reruns. Phase 15 remains open.

The reviewed timing-gap correction is closed; no further handoff or publication
expansion was made. ABI 8, immutable exit manifests, Android construction-theme
replacement and the accepted iOS 26.4 native navigation-legibility limitation are
unchanged. The owner verified that `Scaffold.resizeToAvoidBottomInset: false`
resolves the originating ListView resize concern through existing configurable
Scaffold policy. Its default is unchanged. Native navigation-bar collapse/restore
and corresponding list-offset adjustment remain legitimate UIKit behavior.

## Source, environments and scope

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch
`phase/15-android-page-transition`, with the pre-existing uncommitted search,
publication, test and evidence work. These results do not validate a proposed
clean commit tree. Separate fixtures were used; the owner's example was not
edited. Builds were **debug**; no release-performance, physical finger-latency,
hitch-rate or physical-device claim follows.

- Android Pixel 9 Pro Fold, API 37.2, explicit `emulator-5554`, MDC 1.14.0
  Material3Expressive light/dark themes, component font scale 1.3.
- Android Pixel 9 Pro, API 36, explicit `emulator-5556`: bounded native-owner
  essential-input run. No API 23–35 system images are installed.
- iOS 26.4 (23E244), iPhone 17 Pro Max, and iOS 27.0 (24A434), iPhone 18 Pro
  Max: full-Dart Documents fixture and independent UIKit Documents application.
  Final matched runs use dark appearance and accessibility extra-extra-extra-large
  text. No supported iOS 16–25 runtime is installed. iPad 27 evidence is reused.
- Pinned Flutter Zero was used for the separate iOS Dart fixture; normal Xcode
  project registration was preserved. No physical device was operated.

## Acceptance matrix

“Reused pass” refers to the linked original evidence and its stated limits, not
fresh execution. “Bounded pass” does not imply the complete row is accepted.

| Requirement | Fresh evidence | Reused evidence / remaining boundary |
|---|---|---|
| Actual VoiceOver traversal, editing, results/disabled discovery, activation, dismissal/focus, async focused-result removal | **Unavailable.** Apple's testing instructions require a physical device because VoiceOver is unavailable in Simulator. No authorized physical-device operation. | Direct AX actions, hierarchy inspection and XCTest typing are not VoiceOver. The complete iOS assistive-technology flow remains unverified. |
| Actual TalkBack traversal, disabled discovery, activation/focus restoration | No repeat required. | **Reused pass**, [matched TalkBack driver and comparison](final-acceptance-followup.md#talkback-reproduction); independent native 1 / 23.377 s, owner 1 / 23.158 s. Full-Dart async focused-row removal 1 / 21.858 s, [handoff report](search-removal-handoff.md#independent-android-accessibility-progress). |
| Android essential input on an additional installed runtime | **API 36 bounded pass**, native-owner test 1 / 33.859 s: actual Gboard key input, results activation, supplementary submission, Back dismissal and interruption/reopening. | Native-owner comparison bypasses Dart publication; API 36 full-Dart owner-removal and TalkBack search are not established by this run. API 23–35 unavailable. |
| Older iOS native search mapping | **Unavailable execution**, no iOS 16–25 runtime. | Availability branches/unit coverage are not legacy runtime acceptance. Essential results/edit/submit/dismiss/removal remain unverified there; no new exception or no-op introduced. |
| Android matched native input, light/dark, larger text | **Four final passes**, independently constructed MDC and Natively owner, each light/dark at font scale 1.3. Actual keyboard taps form `report`; submit count 1 and enabled result activation count 1; disabled result remains disabled. | Submission uses editor-action invocation after real typing, supplementary rather than actual keyboard Search-key proof. Native-only fixture, not the full Dart chain. |
| Android theme reconstruction, IME composition, cancellation and lifecycle | No production change invalidated prior evidence. | **Reused bounded pass**: actual English/Japanese IME composition/theme restart, keyboard-dismissed preservation, Back/predictive cancellation, retired-editor inertness; [remaining acceptance](remaining-acceptance-followup.md). Dart page/sheet eight-case lifecycle 1 / 43.263 s. This does not establish every real interactive cancellation or a fully matched theme-interruption movie. |
| iOS full-Dart realistic async results/input | **Final cold runs pass**, 26.4 1 / 22.472 s; 27.0 1 / 22.835 s. Real software keyboard, query/result interaction and callback status, reopen, empty results and close. | Existing async publication/stale completion/retained-identity/teardown sequence reused below. Initial 26.4 attempt failed; see negative evidence. These are not VoiceOver or lifetime leak assertions. |
| iOS independent native visual comparison | **Final native passes**, 26.4 1 / 23.009 s; 27.0 1 / 22.560 s. Dark/XXXL entry, keyboard/editing, results, empty and dismissal captures inspected. | Native search chrome/placement bounded match; application results differ intentionally. Some captures differ in keyboard state/transition phase. Not pixel equality or full visual acceptance. |
| Opening, closing and interrupted motion | **Inspected transition samples** on both iOS runtimes and Android dark native hide/show interruption. | Native search placement and origin-title transitions are comparable in inspected samples; no new compensating geometry. Full light/dark, explicit-style and theme-interrupted matched transitions remain **incomplete**. Final iOS cancel is captured in settled attachments; its entire motion is not in final videos. |
| Removal timing/cancellation, current callbacks, teardown | No repeat needed. | **Reused pass**, [timing-gap section](search-removal-handoff.md#29-october-review-follow-up-search-opens-between-prepare-and-begin): 35 native checks/runtime plus late-activation Dart page/sheet. Original ten Dart removal cases/runtime, independent UIKit four-sequence checks and keyboard-visible removal retained. Controlled cancellation is not proof of every real interactive gesture cancellation. |
| Full application async publication ABI 8 | No publication change. | **Reused pass**, [retained-exit report](retained-exit-publication-followup.md): Android 1 / 11.505 s, 26.4 1 / 38.419 s, 27.0 1 / 38.602 s. Loading/populated/fewer/add-remove/empty/restored, stale completions, interaction, close/reopen/removal. No widened semantics. |
| iPad / generated / normal builds | No repeat justified by test-only change. | Reused iPad 27 async input/teardown 1 / 42.472 s; normal unsigned profile and generated source-inclusion checks in [final report](final-acceptance-followup.md). Not actual VoiceOver, legacy execution or complete generated app visual acceptance. |

Apple's explicit test-environment restriction is documented in
[Performing accessibility testing for your app](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app).
Installing a Simulator runtime or direct accessibility focus cannot close that gap.

## Fresh results and negative evidence

[Selected run output](acceptance-2026-10-29/run-excerpts.txt) preserves successes
and failures. Test durations below are test execution time, **not motion duration**.

| Final Android native comparison | Tests / time |
|---|---|
| Independent MDC, light | 1 passed / 21.478 s |
| Natively owner, light | 1 passed / 14.314 s |
| Independent MDC, dark | 1 passed / 11.984 s |
| Natively owner, dark | 1 passed / 11.462 s |

The instrumentation APK compiled successfully after the final capture-driver
change. Four final API 37.2 runs used that build; API 36 used the preceding driver
before the capture-only keyboard-settling wait. No production code changed.

Failed attempts are not erased from the record:

- Initial Android input attempts used Japanese-keyboard assumptions inconsistent
  with the English-letter protocol. The driver was corrected to select the
  available English keys explicitly. A later independent dark run also timed out
  waiting for `report`; a diagnostic rerun and final run passed. That single input
  delivery failure has no established product cause. Raw attempts are manifested.
- Initial iOS 26.4 full-Dart attempt failed at 38.588 s: the expected opened-result
  status and empty-results assertions were not reached; its obsolete Cancel-only
  selector also failed. Correcting the close selector does **not** explain the
  preceding interaction failures. A warm diagnostic pass (15.758 s), subsequent
  pass and final cold run passed. No root cause established for the initial
  application failure; do not claim universal reliability from the reruns.
- The first independent UIKit 26.4 attempt selected an obscured underlying
  Annual-report cell. Selecting the hittable native result cell corrected this
  **driver** error, after which independent runs passed on both runtimes.
- Raw `ios26-reference-dark` and `ios27-reference-dark` filenames are misleading:
  their trace states `reference=false`, so those are Natively runs, not independent
  controls. Only the `native-dark-final` runs establish the final native comparison.

No unrelated full suite was rerun. Earlier green results remain attributed to their
original source snapshots and evidence; this report does not claim a green repository.

## Visuals and inspected transitions

Each settled sheet has independent native content on the top row and Natively on
its bottom row. Android columns: idle, editing, results, empty, closed, final.
iOS columns: idle, opening, editing, submitted, empty, cancelled.

- [Android light](acceptance-2026-10-29/android-settled-false-comparison.jpg)
  and [dark](acceptance-2026-10-29/android-settled-true-comparison.jpg): the tested
  native search surfaces and editor rendering are comparable. Disabled result is
  visibly differentiated; final captures have no stranded search surface or IME.
- [iOS 26.4 dark/XXXL](acceptance-2026-10-29/ios26-dark-comparison.jpg) and
  [iOS 27.0 dark/XXXL](acceptance-2026-10-29/ios27-dark-comparison.jpg): adaptive
  bottom search placement, native editor/close affordances and software keyboard
  are present. Labels/results are readable in these captures. UIKit reference
  UITableView cells and Natively application buttons/headers intentionally differ
  in typography, tint and composition. This is not an equivalent pixel oracle for
  arbitrary application results or a blanket contrast/accessibility claim.
- Opening: [26.4](acceptance-2026-10-29/ios26-opening-strip.jpg),
  [27.0](acceptance-2026-10-29/ios27-opening-strip.jpg). Result-activation closing:
  [26.4](acceptance-2026-10-29/ios26-result-close-strip.jpg),
  [27.0](acceptance-2026-10-29/ios27-result-close-strip.jpg). The originating title
  changes/fades as UIKit owns presentation; both references show native transition
  overlap. Search replaces the presentation and Documents is restored. Frames are
  phase-aligned approximately, not duration-calibrated or frame-perfect matched.
- [Android dark interrupted hide/show](acceptance-2026-10-29/android-dark-interrupt-strip.jpg)
  shows comparable public MDC motion. The fixture installs a temporary decor
  viewport; its Documents title overlaps the status-bar region **in both variants**.
  This is not full route/AppBar inset acceptance. Window IME styling is not changed
  by the wrapped component theme, so these captures do not prove light/dark IME
  theme reconstruction. Those limitations prevent an unqualified visual verdict.

Transition strips sample at 8 fps over 0.875 seconds, with local movie times shown.
Complete movies and xcresults remain local, not included in Git; see
[local paths, sizes and SHA-256 manifest](acceptance-2026-10-29/local-artifacts.json).
Screen recordings do not establish physical latency or precise hitches. Settled
screenshots cannot establish every transient accessibility or lifecycle state.

## Reproduction and file inventory for this follow-up

New permanent test only:
`examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchMotionAcceptanceTest.kt`.
It compares public independently constructed MDC search controls with the existing
Natively search owner. It does not synthesize another search renderer. Native
input/result expectations are independently supplied labels, query `report`, one
submission/activation, disabled state and native shown/hidden outcomes. The actual
Dart publication path is covered separately, not claimed by this native fixture.

Build the existing counter application and instrumentation APK using Java 17 and
its existing acceptance target. With English Gboard available, invoke:

```sh
adb -s emulator-5554 shell am instrument -w \
  -e class com.natively.android.SearchMotionAcceptanceTest \
  -e reference false -e dark true -e scale 1.3 \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Repeat `reference=true` and light/dark. Use `emulator-5556` for installed API 36.
The test uses real touchscreen keyboard keys, supplementary editor-action submit,
Back IME dismissal, result activation, empty/restore, close and hide/show interruption.
The 90 ms interruption and capture waits are **test input only**, not production
coordination. Select the keyboard subtype before running; preserve/restore settings.

For iOS, use the unchanged separate `app_bar_search_acceptance.dart` application
fixture and a scene-backed independent app with
[UIKit source](acceptance-2026-10-29/UIKitDocuments.swift.txt).
[Retained final XCTest driver](acceptance-2026-10-29/SearchVisualControl.swift.txt)
sets `reference=false`; `true` selects the independent app, as tested separately.
Install each app on the named Simulator, set dark/XXXL for the final comparison,
run `testMatchedSearchVisuals` with the disposable Control project, and record
`simctl io <udid> recordVideo` concurrently. Export XCTest attachments for settled
captures. The driver edits through the actual software keyboard; it is not VoiceOver.
No physical device, private API or production instrumentation was used.

Retained changes attributable to this follow-up: that single Android test; this
report, compact images, run excerpts, reproducible Swift text and local manifest;
checkpoint links in ADR-0044 and `final-acceptance-followup.md`. No production,
wire, public API, publication or navigation change.

## Restoration and protected work

The disposable `/private/tmp/natively-search-ui/ControlTests.swift` was restored
byte-for-byte to its starting copy after retaining the final tested driver.
The independent scene source was reused, not changed. No diagnostic production
logging or disposable Dart fixture was introduced. Simulator appearance/text-size
settings were restored (26.4 light/extra-small; 27.0 light/medium); Android 5554's
original keyboard subtype was restored, font scale remains 1.0 and TalkBack is off.
No XCTestDevices clones were found. Raw recordings were preserved outside Git.
Generated local configuration points to the normal owner target; an older backup
was not restored over concurrent activity. No source registration was removed.

Protected Xcode project initial/final SHA-256:
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
Example initial SHA-256:
`9c934aa910d59fbc1b11decad731c81b0a1f91a16952cd285325441a415d54a5`.
It changed **externally** during the task; latest observed:
`d21d537912f85dbe355df0ad976a927759108ef9330164a96f015b8b99c12dc7`.
No example content was edited, restored or overwritten. Pre-existing unrelated
working changes remain. No staging, commits or pushes were performed.

## Ownership and decision

Existing abstractions inspected:
- `NativelyAppBarSearch` Android/iOS owners and existing native theme/editor paths.
- Native route viewport/search results association and publication owner.
- Existing Dart application fixtures and native accessibility/lifecycle drivers.
- Reviewed removal transaction and exact native completion correlation.

Reason a new abstraction is necessary: none. Only a focused native comparison test
was added; no production abstraction, synchronization rule or scheduler is needed
for the observations established here.

Ownership analysis:
- Dart owns: application intent/controller, results Elements/State/keys and structural layout.
- Natively owns: configuration/event translation, association and coherent validated publication.
- Native platform owns: editing/composition, focus/accessibility, placement, presentation and motion.

Platform requirement being satisfied: users must be able to discover and interact
with application results and dismiss search through supported native lifecycles.
Why existing ownership is insufficient: no deficiency was established by these
fresh passing runs. Missing VoiceOver/runtime access is a validation limitation,
not authority to emulate those interactions or change ownership.

Flutter API verified: prior ADR-0044 complete public-surface audit reused; no public
API changed in this follow-up. Flutter baseline: pinned 3.47.2. Intentional
deviations: approved native adaptive search and Android theme-time editor
replacement, not complete Flutter SearchBar compatibility.

**Remaining before complete acceptance:** actual VoiceOver including async focused
result removal; available execution of supported legacy mappings; fully matched
outstanding light/dark/theme-interrupted motion and explicit-style transitions;
closure or reproducible classification of the initial iOS interaction failure.
No new architectural decision is requested. Keep complete-search readiness open;
do not reopen the reviewed removal timing fix or compensate native geometry.

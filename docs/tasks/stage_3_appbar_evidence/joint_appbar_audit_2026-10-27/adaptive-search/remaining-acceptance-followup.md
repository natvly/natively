# Remaining adaptive-search acceptance — 28 October 2026

**Historical checkpoint; superseded where noted by the [final traversal/application follow-up](final-acceptance-followup.md).** Its matched TalkBack test and Android/iOS settled application lifecycle results replace the unresolved entries below.

**Verdict at this checkpoint: acceptance remained open.** The immutable OPEN-manifest review gap is corrected without changing ABI 8, publication admission or native validators. Real Android IME composition/candidate selection and actual system-back/predictive-cancellation checks now pass in a mounted native-owner fixture. Actual software-keyboard geometry was inspected on iOS 26.4/27.0. TalkBack swipe traversal failed; complete accessibility and matched native-motion acceptance are not established. No production search/keyboard-geometry workaround was added.

## Source and boundaries

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch `phase/15-android-page-transition`, plus the existing uncommitted search/ABI-8 work. The full working diff is not this follow-up. Simulator/emulator executions are **Debug**, not performance measurements. Android: explicit `emulator-5554`, Pixel_9_Pro_Fold, API 37, MDC 1.14.0 Expressive. iOS: iPhone 27.0 and 26.4; existing iPad 27.0. No physical device was operated. [Local artifact/source manifest](remaining-local-artifacts.json) identifies raw recordings/results stored outside Git; those local files are not included in this evidence.

Protected example hash initially `e99630d5f68f8c94211846d8543448759420cd66def817199b81a0fc29d34200`; an external owner edit changed it to `7cfbaff79bdbfc6e869757ffe8e40f855e6c66fa97366c4275af04ecbca4b20c`. It was not overwritten or restored. Xcode project remained `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`; permanent `NativelyAppBarSearch.swift` registration is preserved.

## Status matrix — fresh versus reused

| Item | Result | Evidence and exact boundary |
| --- | --- | --- |
| OPEN manifest ownership | **Passed, fresh** | Constructor copies into `List.unmodifiable`; caller mutation cannot alter manifest, equality/hash/set membership or encoded bytes. Regression fails before snapshotting. 45 affected wire/engine tests pass. [Excerpt](remaining-manifest-tests.log). Removing the const constructor is an internal source-level consequence; wire bytes and admission are unchanged. |
| Android actual IME and candidate | **Passed, fresh, native-owner fixture** | English touch keys/candidate plus Japanese actual composing key → theme reconstruction → another composing key/candidate. Japanese text `か` survives restart, then becomes `か化`; valid selection survives, composition ends as documented, one editing update and no synthetic close/open pair. English no-suggestions configuration has no composing span; equivalent MDC does the same. [English](remaining-android-ime.log), [Japanese](remaining-android-japanese.log). |
| Android repeated theme/lifecycle | **Passed within fixture** | Closed/editing/keyboard-dismissed/opening/closing through dark/light; query/selection, results-root identity, event deduplication and retired-editor inertness asserted. Existing InputConnection scenarios are supplementary, not the real-IME proof. Search-owner teardown during interrupted theme transitions passed. Full Dart page/sheet removal during reconstruction remains **unverified**. |
| Android actual Back/predictive cancellation | **Passed, fresh** | First real Back hides IME while search stays active. Acquired edge-back gesture shows native progress then cancels; no close activity event. Subsequent Back closes search. Teardown leaves retired editing/submission inert after native animations settle. [Excerpt](remaining-android-back.log), [input captures](remaining-android-input.jpg). This does not prove every predictive-back/device configuration. |
| TalkBack results | **Failed / unresolved** | Eight injected actual traversal swipes retained accessibility focus on the search editor; could be input-driver or accessibility behavior, not diagnosed as a framework defect. [Failure retained](remaining-talkback-failure.log). Public accessibility-focus actions reached enabled and disabled results in a separate passing check, but are **not swipe-traversal acceptance**. [Focus-action check](remaining-talkback-focus.log). |
| Removed results / focus restoration | **Partial** | Native test manually removes/disables a result and retires its listener, then checks no activation. This is not full Dart removed-result accessibility proof. ABI-8 inert authority tests are reused below. TalkBack focus return and VoiceOver traversal/restoration remain **unverified**. |
| iOS actual software keyboard | **Passed, fresh, bounded geometry** | Natively plus independent UIKit on each runtime: 2 tests/runtime, 26.4 67.580 s; 27.0 68.342 s. Actual visible software key tapped, text entered, expanded/collapsed presentation and Cancel observed. [26.4](remaining-ios26-keyboard.log), [27.0](remaining-ios27-keyboard.log). |
| iPad actual asynchronous application | **Passed, fresh, bounded** | iPad 27.0 full Dart bootstrap/publication, real result activation once, close/reopen, stale completion suppression, empty/restored results and removal: 1 test, 42.472 s. [Excerpt](remaining-ipad.log), [capture](remaining-ipad-async.jpg). Tiny diagnostic fixture controls do not establish polished visual/accessibility acceptance. |
| Older-runtime compatibility | **Unverified execution** | Installed iOS runtimes are 26.4/27.x; no iOS 16–25 execution. Existing availability branches and earlier compatibility analysis remain evidence, not runtime functionality proof. Android execution here is API 37 only. |
| Independent complete native appearance/motion | **Incomplete** | Current-theme native surfaces compared in mounted owner test; retained earlier reference evidence reused. No fresh equivalent-content, dimensions-and-states comparison covering every idle/open/edit/update/keyboard-dismiss/back/close transition. Native class usage does not close visual acceptance. |
| Explicit partial styles / clearing | **Reused, bounded** | Existing approved style tests/evidence retained; this follow-up does not freshly establish every real-input/accessibility/theme combination. Omission/clearing implementation not changed. |
| Normal / generated build | See final build checkpoint below | Generated project test passes with permanent Swift source inclusion. Profile device-target compile is performed without install or physical-device operations. |

### Visual evidence and limitations

[Android input montage](remaining-android-input.jpg) shows actual Japanese composition, restart/candidate, predictive progress/cancellation and dismissal. Diagnostic result TextViews in the native fixture retain their initial light Context while search reconstructs dark: the dark result labels in these captures are **not** evidence for application-results contrast acceptance. The search-surface theme check and full Dart asynchronous-results evidence answer separate questions.

[iOS full-view comparison](remaining-keyboard-comparison.png) contains Natively/reference captures. Reference results differ from the application fixture, so this comparison establishes geometry/keyboard observations, **not matched-content visual fidelity**. Opening/closing sequences were inspected as transition strips (4 samples/s): [26.4 opening](remaining-ios26-opening.jpg), [26.4 closing](remaining-ios26-closing.jpg), [27.0 opening](remaining-ios27-opening.jpg), [27.0 closing](remaining-ios27-closing.jpg). Sampling does not prove absence of every display-frame defect or quantify hitches.

## iOS originating page: AppBar and ListView separately

Fresh public telemetry uses `CACurrentMediaTime` sampled every third display-link tick; clocks are not compared across processes/runtimes. Full raw JSON is local; [selected geometry tuples and raw paths](remaining-keyboard-telemetry.json) are retained. Owner/root bounds stay 440 × 956 points.

**AppBar:** expanded top inset/bar region 187.333 → 62 → 187.333; collapsed 116 → 62 → 116. Associated native list offsets adjust by the corresponding top-inset difference and restore. This agrees with the prior independent UIKit comparison. Native collapse/restore is preserved; no compensating offsets or transition freeze is added. The accepted iOS 26.4 backdrop-dependent navigation-legibility limitation is unchanged.

**ListView viewport:** Natively height 956 → 609 → 956 on 27.0, and 956 → 611 → 956 on 26.4. Keyboard frames are respectively y=609/h=347 and y=611/h=345. Bottom adjusted inset changes 86 → 68 → 86 (27), 86 → 70 → 86 (26). The independent UIKit table keeps its 956-point viewport and instead increases bottom inset from 86 to 415 (with larger transient samples). These are genuinely different avoidance models, not a claimed geometry match.

The current approved [Scaffold contract](../../../../LAYOUT.md#optional-scaffold-composition--approved-phase-15b-first-slice) explicitly resizes body content by the local keyboard exclusion, `H - max(K,D)`, and does not exempt an underlying page when native search edits. Search results have their own local environment. The observed underlying resize follows that existing contract; it is not evidence of duplicate keyboard consumption or an offset-replay defect. No implementation ownership error was established in these runs. The owner subsequently verified that `Scaffold.resizeToAvoidBottomInset: false` resolves the originating ListView resize concern. This is the existing configurable policy, not a search-specific exception or change to the default. Settled captures showed no additional empty gap attributable to a second exclusion, but complete per-frame empty-space coverage is not established.

Reproduce using the [retained Control tests](RemainingSearchControlTests.swift.txt), the real application search fixture, and [independent UIKit source](RemainingKeyboardUIKit.swift.txt). Temporary Control/reference sources were restored byte-for-byte after recording; no temporary source registration remains required for the normal owner project.

## Application results and ABI 8 evidence reused

The [retained-exit publication follow-up](retained-exit-publication-followup.md) remains the source for actual full-bootstrap proof, both native validators, failure/abort/successor, immediately preceding validator before-effect rejection and exact-PUBLISHED promotion. No publication boundary or admitted diff subset was expanded here.

Reused application asynchronous runs: Android 1 passed / 11.505 s; iOS 27.0 1 / 38.602 s; iOS 26.4 1 / 38.419 s. These cover loading/populated/fewer/add-remove/empty/restored content, stale completions, current result callbacks and close/reopen/removal through the actual application path. Fresh iPad adds that environment. Native owner interaction tests in this report do not replace these application runs.

## Changes and existing owners

Production change this follow-up: `PublicationOpenMutation` snapshots caller-owned exit IDs. Related tests remove const construction and add independent byte/equality stability checks. Android acceptance source gains actual keyboard, candidate, back and screen-reader scenarios; generated-project regression checks permanent Swift source inclusion. Reports/log excerpts/images are compact evidence; raw videos/build products remain outside Git. No new search state, observer, queue, timer, epoch, transport or ABI revision was added.

Existing abstractions inspected:
- `PublicationOpenMutation`, its existing value equality and binary encoder.
- Android `NativelyAppBarSearch` construction-theme/editor/event/teardown owner.
- Scaffold keyboard environment and search results-local environment.
- Existing CLI project generator/source registration and native Control acceptance harness.

Reason a new abstraction is necessary: **none**. Copying an input list establishes the existing immutable-mutation boundary; acceptance extends existing test owners.

Ownership analysis:
- Dart owns application intent, query/controller/results State, constraints and structural layout.
- Natively owns immutable mutation snapshots, approved publication validation, native configuration/association and current event delivery.
- Native platform owns editing/composition, keyboard, native search motion, focus, accessibility and back.
- Platform requirement being satisfied: preserve actual native editing through approved theme reconstruction and retire obsolete event authority.
- Why existing ownership is insufficient: no new ownership mechanism is needed; the caller-owned list violated immutable value ownership. Search acceptance gaps remain tests/decisions, not permission for compensating machinery.

Flutter API verified: prior ADR-0044/API audit reused; no new public API in this follow-up. Flutter baseline: pinned 3.47.2. Intentional deviations: native adaptive search/presentation and the approved Android theme-time native-editor reconstruction; this is not complete Flutter SearchBar compatibility.

## Final normal-build checkpoint

After restoring temporary UIKit/Control fixtures, the owner's normal Counter entry point built successfully with the pinned Flutter Zero runtime: `flutter build ios --profile --no-codesign --no-pub -t lib/icon_button.dart`, Xcode build 21.0 s, Runner.app 15.1 MB. [Concise build log](remaining-normal-build.log). This is an unsigned device-target **compile only**, not device execution or performance acceptance. No physical device was selected, installed to or operated. Permanent `NativelyAppBarSearch.swift` registration remains in the unchanged Xcode project.

Generated-project integration regression passed (1 test): a project outside the repository, in a path containing spaces, includes the Swift search source in Sources and generated search theme configuration. [Excerpt](remaining-generated-project.log). This is generation/source-inclusion validation; no fresh generated-project iOS/Android application execution is claimed.

Analyzer: no errors, one existing directive-ordering info in `ffi_event_bridge.dart:8`; [exact output](remaining-analyze.log). `git diff --check` passes. Full native/root suites were not rerun or represented as green.

### Follow-up inventory, excluding the pre-existing search implementation

- `packages/natively_native_model/lib/src/mutation.dart`: defensive immutable manifest snapshot/constructor.
- `packages/natively_ffi/test/publication_open_wire_test.dart`: source-list mutation/equality/hash/encoding regression; const call sites adjusted in OPEN/STAGE/PUBLISH tests and `packages/natively_engine/test/engine_flush_test.dart`.
- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchThemeAcceptanceTest.kt`: real-IME, back, interrupted teardown and accessibility acceptance branches, including the retained failing traversal check. It is a native-owner fixture, not an application-bootstrap substitute.
- `packages/natively_cli/test/create_test.dart`: generated permanent Swift-source inclusion assertion.
- ADR-0026/ADR-0044/task checkpoint and this evidence folder: updated results, limitations, excerpts, compact images and reproducible disposable test sources. Existing search/ABI-8 production changes are preserved, not attributed to this follow-up.

## Restoration and next decision

Emulator language/IME and accessibility settings restored (English QWERTY, hardware-keyboard IME setting 0, TalkBack disabled, temporary notification permission revoked); simulator hardware-keyboard setting restored. Temporary UIKit/Control sources and generated build settings restored byte-for-byte after the final compile, XCTestDevices directory absent. Protected files were never restored over concurrent owner edits. No staging, commits, pushes or physical-device operations.

**Current next steps:** see the [final follow-up matrix](final-acceptance-followup.md) for the resolved TalkBack driver, new iOS opening-removal failure and remaining VoiceOver/runtime/motion checks. Owner verification of the existing Scaffold opt-out is recorded above. Do not broaden preparation/publication or claim search/Phase 15 complete from these checks.

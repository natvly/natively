# Chat continuation: inspected result and evidence

7 November 2026. This record supplements the consolidated [report](REPORT.md).
It does not declare full reference parity. [Framework gaps](FRAMEWORK_GAPS.md)
contains the remaining boundaries and minimal reproductions.

Current continuation: [approved focus implementation and integrated application evidence](ACKNOWLEDGED_FOCUS_VALIDATION.md).
The [18 November regression follow-up](#consolidated-native-regression-follow-up--18-november-2026)
and [newest-message viewport checks](#newest-message-viewport-follow-up--18-november-2026)
record the host-suite and running-app results.
The following entries retain their historical scope; old pending/failure wording
does not override REPORT.md or REMAINING_WORK.md.

## Fresh remaining-work continuation

The latest scoped source correction uses the actual right safe-edge inset for the
message viewport, rather than the left inset on both edges. An asymmetric-inset
regression fails before this change and passes afterwards; it also retains the
editor native ID and row projection. No new scrolling synchronization was added.

Fresh `remaining/dart-final.log`: **49 tests pass**, covering AppBar subtree
composition, Chat state/identity, rows, boundaries, the environment scheduling
probe and existing RuntimeSession regressions. Fresh `remaining/analysis-final.log`:
**no issues** in Chat and the two changed root tests. The root dev dependency on
the existing workspace runtime package is explicit for this cross-owner test.
Formatting changed no files; the changed widget/test composition was reviewed
for semantic spacing after formatting.

Fresh actual app reader checks are in [READER_POSITION.md](READER_POSITION.md).
iOS passes `testReaderPaginationAtLargerText` in 39.303 seconds, retaining the same
label at y=274 through prepend, incoming and theme update. Android's completed
reader driver retains `[84,516][879,696]`, verifies an off-end precondition, checks
both themes and returns to end-following. Captures were inspected. This resolves
the recorded 58-point finding with its original native frames: the earlier run
was exactly at the end, where incoming content must move existing messages.

Fresh independent native/oracle/scheduling probes and their limitations are in
[framework contracts](FRAMEWORK_WORK.md). They are pre-implementation contract evidence, not complete Chat visual acceptance.
The owner subsequently approved bounded production implementation. Reused compositor,
keyboard endpoint, sizing, wallpaper and icon evidence below remains scoped to
those unchanged corrections. New continuous keyboard motion, combined reference
parity, live CJK composition, assistive exploration and older runtimes are still
unverified. The investigation-only evidence predates that production approval; later
implementation needs fresh verification and does not retroactively change those results.

## Corrections and owners

- **Framework — widgets:** the separately approved ADR-0045 admission permits
  explicitly sized/colored passive native icons in one composed native button.
  Unresolved inheritance still rejects; native button identity, menu, target,
  feedback, disabled behavior and accessibility ownership stay with the button.
  ChatCallIcon is a dedicated per-file Stack composition. The latest owner
  positioning is retained. SF bold weight is applied only on iOS; Android's
  bundled regular Material face cannot accept bold and correctly rejects it.
- **Framework — Android native frame owner:** setChildFrame measures a native
  child EXACTLY at its Dart allocation before layout. The previous ordering could
  record old TextView wrapping in a display list, leaving complete accessible text
  partly unpainted on cold layout. No Dart geometry or measurement algorithm changed.
- **Framework — Android intrinsic text:** API 28+ StaticLayout fallback-font line
  spacing matches TextView. Independently observed Arabic heights at density 1/2/3
  are 46/92/138, versus 38/76/114 without fallback spacing. Latin was unchanged.
- **Framework — Android decoration drawable:** source pixels / asset scale are
  converted to Canvas pixels using device density once. The 1254/2.4 wallpaper tile
  is now 522.5 logical units on both platforms, rather than 174.2 on density-3 Android.
- **Example:** the narrow development option once again constrains the actual body
  to 280 units, through one retained ConstrainedBox. The owner's removed SafeArea
  stays removed. The native editor, controller and focus object survive width changes.
- **Example:** dark/light avatar-ring colors follow the reference treatment. The
  local CC0 sunflower and fictional contact/content remain intentional substitutions.

The preceding approved native sizing/suffix work remains applied: button visible
size is independent of tapTargetSize; TextField.tapTargetSize is explicitly a
Natively extension. The shared suffix decoration has separate editor/accessory
native allocations. The withdrawn overlapping-hit-area approach is not used.

## Matched inspected visuals

The [light comparison](evidence/continuation/comparison/composer-light.png) includes
reference, supplied before, current iOS and current Android. The
[dark comparison](evidence/continuation/comparison/composer-dark.png) uses the earlier
dark reference. Crops are at one raster pixel per logical unit; device widths are
430 reference, 440 iOS and 426.7 Android, without horizontal stretching.
ContinuationComparison.swift records exact source paths, crop rectangles and scales.
The full source images/manifest remain retained. These final composer crops use
the freshly built app containing the theme-aware avatar-ring correction.

| Visible measurement, logical units (approximately ±1) | Reference | Current iOS | Current Android |
| --- | --- | --- | --- |
| Initial input paint height | 27 | 30 | 29 |
| Microphone/send painted background | 32 × 32 | 32 × 32 | 32 × 32 |
| Plus ink | 20 × 20 | 20.3 × 20.7 | 20.3 × 20.3 |
| Camera ink | 23 × 18 | 23.7 × 18.7 | 22.7 × 20.3 |
| Sticker ink | 18.3 square | 18 square | 18 square |
| Native button touch allocation | Cannot infer from image | 48 × 48 | 48 × 48 |

The input's additional two units follow the owner's explicit clarification that
its height was too small; it remains native-fitted, not a fixed 30-unit editor.
Multiline and larger text grow intentionally to the existing line limit. Android
retains its native Material camera/plus shapes; differing glyph outlines are an
explicit native visual substitution, not a framework capability gap.

Inspected complete cold Android [before](evidence/continuation/comparison/android-text-before.png)
and [after](evidence/continuation/comparison/android-text-after.png) show the emoji,
last outgoing word and mixed-direction final word restored. Text accessibility
alone did not establish that correction: actual paint was compared.

Final iOS full-screen captures and attachment names are in
[evidence/continuation/ios-appearance/manifest.json](evidence/continuation/ios-appearance/manifest.json).
Final Android full-screen light/dark captures are under
`evidence/continuation/android-appearance/`. All four were inspected: the light
avatar ring is gray, dark ring green, composer accessories plain, and native action
paint circular. The iOS sent capture retains the open keyboard and empty editor.
Earlier call/RTL captures remain in `ios-call-final/`; actual narrow/multiline
captures are in `ios-narrow/` and `android-narrow/`.
Actual narrow tests measure width; screenshots with older misleading labels are
excluded from narrow acceptance below.

## Fresh checks

- **40 Dart tests pass:** composed-button admission/update/clearing/rejection plus
  Chat draft/send-once/identity/theme/selection/composition, rows/index/revision,
  date boundaries, lazy history, retained anchor and real narrow-width identity.
  [Log](evidence/continuation/dart-tests.log). Focused analysis reports no issues.
  Dart formatting was followed by visual source review for sibling/configuration
  spacing, block-bodied builds and per-file dedicated composition.
- **Six Android native tests pass:** FrameTextFittingTest (1), TextFittingTest (1),
  DecorationImageDensityTest (2), NativeControlSizingTest (2). Native TextView and
  BitmapDrawable/Canvas comparisons supply independent expected behavior. Before
  failures and after XML are retained under `evidence/continuation/android/`.
- **iOS actual native call UI passes:** `/tmp/chat-owner-call-final.xcresult`, one
  76.9-second run. One native call target/menu; light/dark; RTL/1.6×/280 width;
  call-return, retained draft and immediate further typing. Re-tapping legitimately
  moves selection, so assertions check all retained characters rather than assume
  an append-only caret. No refocus or caret replay was added to the app.
- **iOS actual narrow composer UI passes:** `/tmp/chat-actual-narrow.xcresult`, one
  51-second run. Measured 280-unit body, native 48-unit targets, keyboard, typing,
  camera removal, RTL/larger text, multiline growth, send clearing and restored
  camera/microphone. The driver records the exercised sequence. The capture
  manifest and contact sheet in `evidence/continuation/ios-narrow/` document
  sampled visual states from the simulator recording.
- **Android actual composer flow passes:** ComposerQA.mjs completed on emulator-5554;
  `android-final/android-checks.json` records edge targeting, reclaimed camera space,
  deletion, three rapid single sends, immediate subsequent typing, native keyboard
  taps, selection retained through theme updates and multiline behavior.
- **Android actual narrow/reader flow passes:** ContinuationQA.mjs measures 280 dp,
  verifies pairwise disjoint editor/sticker/send/attachment native frames at 1.6×
  RTL, types multiline, sends and verifies the still-open keyboard/empty controls.
  After loading older history and scrolling away, an incoming action retains the
  same reader bounds `[506,562][1196,619]`. The final completion record is
  [android-narrow/android-checks.json](evidence/continuation/android-narrow/android-checks.json).
  `android-progress.json` is deliberately an intermediate record; it is not the
  completion result.
- **iOS actual reader flow passes:** `/tmp/chat-continuation-reader.xcresult`, one
  66.8-second run. It loads enough history first, checks end-following, scrolls
  away, then checks an incoming/theme anchor within one point. Before/after frames
  were inspected (`evidence/continuation/ios-reader/`). The recovered historic
  58-point trace is now explained in READER_POSITION.md: it was at the end.
- **Final appearance recheck passes:** after the theme-ring change, both managed
  platform builds and installations passed. iOS `testFinalAppearance` passed in
  24.969 seconds (`/tmp/chat-final-appearance.xcresult`); its three exported
  attachments cover cold light, dark and sent-with-keyboard. Android performed
  both palettes and native Voice call/return on the same final build.
  `ContinuationQA.mjs --appearance-only` retains that focused sequence (the actual
  completed run used the identical temporary driver, now consolidated).
- Managed debug APK and explicit approved-iOS-simulator builds passed. Packaging
  independently matches 14 managed files against source, APK and simulator .app,
  including both unchanged wallpaper images, avatar, icons and license/provenance.
  [Hashes](../native_control_sizing_2026-11-07/evidence/asset-packaging.json).

Native test reproduction from `examples/chat/android`:

```sh
./gradlew --no-daemon \
  -I ../../../docs/tasks/native_control_sizing_2026-11-07/probes/relocated/android-tests.gradle \
  -I ../../../docs/tasks/native_control_sizing_2026-11-07/native/android-tests.gradle \
  :app:testDebugUnitTest \
  --tests com.natively.android.FrameTextFittingTest \
  --tests com.natively.android.TextFittingTest \
  --tests com.natively.android.DecorationImageDensityTest \
  --tests com.natively.android.NativeControlSizingTest
```

## Reused, invalidated and unavailable evidence

The earlier 161 widget, 28 layout, 24 wire, 27 iOS native and pinned Flutter oracle
results are reused for the unchanged sizing/suffix representation. Native frame,
density and explicit icon changes have the fresh focused checks above. The row
projection's 1,000-message bounded-construction/preparation measurements remain
valid model evidence, not a native scrolling-speed claim.

Earlier Android `android-final/*narrow-large*` and iOS `ios-call-retained/*narrow*`
labels were generated while the owner's body edit had removed the width wrapper.
Those are full-width/larger-text captures, **not** validated 280-unit layouts. Fresh
measured runs replace the narrow claim. Earlier Android driver attempts raced app
startup or pressed Back when the keyboard was already hidden, popping the page;
the driver now waits for the start control and checks native keyboard visibility
before dismissing it. These driver failures are not represented as app passes.

Recordings of the real app were inspected through extracted frames as well as
full-screen stills. The iOS narrow recording begins partway through that test;
it demonstrates typing, RTL/larger text, multiline, send restoration and menu
return, not startup. Android's recording uses 720 × 1606 encoding because this
emulator's encoder cannot record its full display resolution; assertions/captures
use the original 1280 × 2856 surface. Recording scope is supplementary to the UI
assertions, not proof of every animation frame or native identity pointer.

Continuous interactive keyboard motion and cancellation are still an architectural
boundary (G6), not accepted by endpoint checks. The independent UIKit guide probe
records 75 distinct positions in 1,000 records with one editor pointer, retained in
`../interactive_keyboard_geometry_2026-11-07/evidence/native-keyboard/`; it is platform evidence, not approval to
implement the blocked ADR-0036 proposal. No keyboard-height constants, synthetic
app gestures, timers, replay or new synchronization mechanism were introduced.

Real CJK marked-text IME, VoiceOver/TalkBack exploration, older OSes, physical-device
input, reload and native large-history frame profiling are not newly verified.
Composing-state retention and native ID retention have model coverage, not a claim
of executed CJK interaction or instrumented app pointer checks. The latest genuine
history-reader prepend/incoming runs above supersede the earlier absence of that
application check; focused models additionally cover date-boundary/history edits.

## Remaining differences and scope

G1: iOS composed title is centered and lacks supplementary back count; UIKit can
support the intended arrangement, but Natively's existing mapping does not.
G4: rounded rectangles lack tails; native path or nine-slice mapping is not admitted.
G5: metadata remains a separate line; inline native image/icon spans are not admitted.
G7: large-text header fitting remains visibly clipped on iOS. G6: continuous native
keyboard presentation ownership requires its own approved framework contract.
These are documented limitations, not completed visual fixes or platform impossibilities.
The owner's retained physical-right chevron placement also remains physical-right
in RTL. No unapproved replacement positioning was applied.

The approved iOS simulator was returned to light appearance and the existing
Counter app (`com.natively.example.counter`) was launched; its restored screen was
captured and inspected. Android night mode was restored to yes.

Only the approved emulator and iOS 27 simulator were used. No device creation,
clone, runtime download, physical operation, cross-chat message, staging, commit
or push occurred. Counter/sample, Xcode/signing and concurrent Image work were
preserved. The [exact cumulative source inventory](CHANGED_FILES.txt) distinguishes
shared-file task hunks from unrelated concurrent changes. The accompanying
[continuation evidence inventory](evidence/continuation/FILES.sha256) records every
retained capture, recording, log and native result by relative path and SHA-256.

## Consolidated native regression follow-up — 18 November 2026

All eight reported regressions pass on the corrected working tree. The earlier
CoreSimulator access blocker cleared. The remaining physical checks and the
intermittent scrollbar snap stay open.

### Reported failures and verification

| Failure | Owner, cause and correction | Before and after |
| --- | --- | --- |
| iOS `testCanonicalRangeReplacementReusesAndScrubsCompatibleViews` | Production host and fixture. The shared properties table includes legacy buttons. Treating every entry as a configured button excluded plain `UIButton` from the pool. The host now uses the configured family marker and keeps menu-bearing controls out of the pool. The fixture dispatches the `.primaryActionTriggered` event the host registers. | The pre-fix iOS run failed button identity, reuse and action delivery. The corrected focused test and both complete suites passed. |
| iOS `testRepeatedCompatibleRangeReplacementDoesNotAllocateAfterWarmup` | Production host. The same classification forced a new button into each compatible replacement batch. The existing transaction-local pool now receives eligible plain buttons. | The pre-fix run reported one creation and one reuse per replacement where the fixture expected zero creations and two reuses. The corrected focused test and both complete suites passed. |
| iOS `testNativeTextMeasurementWithMixedStylesVersion2` | Incorrect fixture expectation. A one-line UILabel measured an unwrapped `Small BIG` title with a 36 pt run. Core Text now independently wraps the full string at 60 pt, and the test verifies that the first visible word is `Small` and measures that attributed line with UILabel. The two-line and unlimited comparisons still use the full string. | The pre-fix comparison returned 15 pt against a 43 pt expectation at a one-line limit. The corrected focused test and both complete suites passed. The saved independent macOS probe found separate 12 pt and 36 pt runs at the same width. |
| iOS 26.4 `testAvatarRemovalRetainsConfiguredButtonsAndMenuEventsInBothAppBarSlots` | Fixture lifecycle. Its event receiver retained the last metrics generation and treated a generic runtime frame as a request to resend `contentReady` and `begin` after settlement. It now consumes pending metrics once and closes readiness after submission. The configured-button, identity, press and menu assertions remain in place. | The old fixture passed alone. A fresh replay in suite order returned `invalidNavigation` at the same readiness/begin assertion identified in the saved failing suites. The corrected test passed alone, in the sequence and in both complete suites. |
| iOS 26.4 `testDecorativeBackIndicatorRetainsHistoryAndRestoresOwnedAppearance` | The same fixture lifecycle error. It now consumes readiness once and acknowledges settlement through the normal release path before checking the UIKit chrome and restored appearance. | The old fixture passed alone. The same fresh replay returned `invalidNavigation` at its readiness/begin assertion. The corrected test passed alone, in the sequence and in both complete suites. |
| Android `canonicalRangeReplacementReusesAndScrubsCompatibleViews` | Production host. The shared properties table misclassified plain buttons. The existing pool accepts exact legacy button views and excludes configured and menu-bearing controls. | The pre-fix host failed object identity with the current regression. The corrected host passed in the complete suite. |
| Android `repeatedCompatibleRangeReplacementDoesNotAllocateAfterWarmup` | Production host. The same misclassification allocated a new button in each replacement after warmup. Eligible buttons now reuse the existing transaction-local pool. | The pre-fix host reported one allocation where zero were expected. The corrected host passed in the complete suite. |
| Android `NativeButtonTypographyTest.partialOverridesAndScalingAreFieldwiseAndAppliedOnce` | Production measurement. The optional-typography path installed an absolute zero-pixel span when a rich run omitted its size. The existing text resolver now lets that run inherit the resolved button text size and still applies explicit run sizes once. | The pre-fix host measured the inherited run as 0 px against 21 px expected. The current regression checks both the inherited and explicitly sized runs and passed in the complete suite. |

[ADR-0019](../../adr/0019-transaction-local-native-view-recycling.md)
defines compatible transaction-local reuse and scrubbing.
[ADR-0037](../../adr/0037-button-content-projection-and-native-fitting.md)
excludes configured families on creation and deletion and retains the existing
generic button behavior. The native hosts own pool admission, view reset and platform
action registration. Dart retains logical node identity. The configured-button
measurement path interprets the existing wire representation. No new framework
abstraction, public API, transaction or ownership change was needed.

For navigation, the saved 26.4 runs record both failures at the fixture's
readiness/begin batch. In the saved 297-test execution, the immediate predecessor
was `testVisibleRangeRequestsOnlyDuringStatusTopLayoutWithoutOffsetWrites`, then
avatar removal, then the decorative Back indicator. The new unmodified pre-fix
isolations and serial full run passed both navigation cases. In a scratch copy,
the same three cases ran in that order with an unrelated runtime frame injected
after settlement and before acknowledgement in each old fixture. The predecessor
passed and both navigation cases reproduced `invalidNavigation`. The iOS host
had already moved the transaction from the active slot to pending release at
settlement. The duplicate readiness/begin batch names a transaction whose active
slot has ended. In the corrected fixtures, unrelated frames on both sides of
the acknowledgement have no readiness work to submit. The saved macOS replay
also showed three submissions with acceptance `[true, false, false]` from each
old receiver and one with `[true]` from each corrected receiver. The simulator
replay demonstrates the failure mechanism. The producer of the extra frame in
the original failing runs was not captured.

### Fresh execution

| Check | Result |
| --- | --- |
| iOS 26.4, iPhone 17 Pro Max, complete package suite | 302 selected, 301 passed, 0 failed, 1 existing clipboard skip |
| iOS 27.0, iPhone 18 Pro Max, complete package suite | 302 selected, 301 passed, 0 failed, 1 existing clipboard skip |
| iOS 26.4, corrected navigation isolation and focused sequence | Each navigation case passed alone (1/1 each). The five named iOS cases and the historical predecessor passed together (6/6). |
| iOS 26.4, scratch pre-fix comparison | The unmodified serial run selected 302, with 289 passed, 12 failed and 1 clipboard skip. The failing cases include the two requested recycling regressions and mixed text. The nine other failures occurred in this comparison using reverted host and test files. Both unmodified navigation cases passed alone and in the complete run. The injected-frame sequence passed the predecessor and failed both old navigation cases. |
| Android, complete host suite | 317 passed, 0 failed. Counter host and test Kotlin sources were recompiled and run with standalone JUnit/Robolectric. With the three old host files restored in scratch, the two focused test classes had 6 passes and 3 failures, all requested. |
| Dart, focused workspace and FFI checks | 126 workspace tests and 10 FFI tests passed. The workspace checks cover list estimates, focused editor identity and editing state, routed pushes, scroll mutations, reader anchoring and Chat composer state. The FFI checks cover configured-button measurement and typography. |

Xcode 27.1 built the package once for both approved runtimes with deployment
target 26.4 as a command-line override, which allows the existing test target
to compile its newer UIKit calls. Testing used the two existing device IDs and
serial execution with cloning disabled. `testClipboardCAbiFunctions` used its
existing conditional skip when UIKit's own pasteboard read could not round-trip
in the package runner. On 26.4 the test runner's paste prompt was dismissed
without granting access. The regression checks added no skips or retries.
The full iOS runs also passed the registry projection guard, keyboard geometry
handoff, prepared-range offset checks and active-overscroll resize tests.

Compact fresh logs and XCTest summaries are in
`/tmp/natively-nov18-complete.R49nl2/` (`final-*`, `before-*`,
`android-{before-full,full,smoke}.log`, `dart.log` and `dart-ffi.log`).
Saved macOS probe and replay evidence is in `/tmp/natively-ios-validation.nr31su/`.
The historical iOS result extracts are in `/tmp/natively-resume-xcresult.DhECPu/`.
The earlier attempts in the restricted environment stopped before XCTest.

### Preserved behavior and evidence limits

- **Composer and reader.** The installed Chat APK on the approved Android API 37
  emulator matched the earlier current-source build by SHA-256
  `36c18b9cc2b7dbb553c397b6b32224c3347323fb62bb8cbdfc6586425cd5417f`.
  The fresh interaction run checked keyboard Back and reopening with a retained
  draft, send and camera restoration with the keyboard open, immediate typing,
  and draft retention through native menu dismissal. It returned to the Chat
  home screen. The outcome is recorded in `android-smoke.log`. Earlier
  keyboard reversal, native editor retention, reader and oldest-boundary app
  traces remain scoped to the interactions recorded in [viewport anchoring](VIEWPORT_ANCHORING_VALIDATION.md)
  and [oldest-boundary overscroll](OLDEST_BOUNDARY_SNAP.md).
- **Scrollbar.** `NativelyScrolling.swift` describes assigning `contentOffset`
  directly at the prepared-range hold. The host fixture controls interaction
  flags and counts calls to `setContentOffset(_:animated:)`. These assertions
  verify the offset and setter path under simulated conditions. The two prior
  physical snaps followed the same observed tracking signature. The post-change
  log contains 5,722 tracking updates without that signature or a snap. Those
  observations support an inferred mechanism. The exact causal chain and
  whether the intermittent snap is resolved remain provisional.
  [Remaining work](REMAINING_WORK.md)
- **Keyboard and navigation recordings.** The contact sheets illustrate visible
  states at sampled instants. The keyboard geometry trace separately records
  positions and gaps during reversals. The ADR's simulator log records action
  rejection in the old dismissal window, and the Dart regression exercises
  acceptance before settlement and deferred push afterwards. The recordings
  leave exact first-tap timing, continuous motion between samples and
  physical-device acceptance unverified. ADR-0023 retains the owner's limited
  approval of revealed-page actions and deferred routed pushes with cancellation
  semantics. [Keyboard evidence](MANUAL_KEYBOARD_ACCEPTANCE.md),
  [ADR-0023](../../adr/0023-native-navigation-and-routing.md)

### Changed-file inventory and verdict

- **This continuation:** `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`
  adds the pre-acknowledgement frame to the two existing fixtures. This report
  records the observed before-and-after results.
- **Pre-existing regression changes verified:** iOS `NativelyIosHost.swift`,
  `NativelyScrolling.swift`, `NativeRecyclingTests.swift`, `NativelyIosTests.swift`
  and the earlier hunks in `NavigationPageTests.swift`. Android
  `NativelyAndroidHost.kt`, `NativelyMeasurementHost.kt`,
  `NativelyTextStyleResolver.kt` and Counter's `NativeButtonTypographyTest.kt`.
- **Pre-existing checks and evidence wording verified:**
  `packages/natively_widgets/test/text_field_test.dart`,
  `test/mutation/scroll_mutation_minimality_test.dart`,
  `test/native_integration/scroll_acceptance_test.dart`,
  `test/unit/chat_example_identity_test.dart`, `docs/FFI_ABI.md`, ADR-0023,
  `MANUAL_KEYBOARD_ACCEPTANCE.md`, `REMAINING_WORK.md` and earlier report entries.
- **Owner and concurrent changes:** `AGENTS.md`, `examples/counter/lib/icon_button.dart`,
  existing Xcode files and pre-existing untracked evidence were preserved.
  No staging, commit, push, new device or clone was performed.
- **Cleanup:** Removed the raw XCTest bundles, temporary simulator capture and
  Android UI dumps, scratch source copies and disposable Swift/Kotlin builds.
  The compact logs and result summaries remain, with no test or recording
  process running against the devices.

The reported regression scope passes. Full Chat and navigation acceptance stays
open. The intermittent physical scrollbar snap is provisional, and this
continuation added no physical-device validation.

## Newest-message viewport follow-up — 18 November 2026

### Android API 37

Both normal Chat runs opened Garden chat, selected **Development tools → Load
older messages**, returned, swiped to the end and focused the composer. The
emulator used density 2.4375. The native message body and timestamp were fully
within the bubble at each passing stage. Edges below are physical pixels.

| Stage | Keyboard | Viewport bottom | Newest bubble top–bottom | Gap |
| --- | --- | ---: | ---: | ---: |
| Both builds before focus | Closed | 2238 | 2062–2204 | 13.95 dp |
| Baseline after focus | Open | 1478 | Top remained 2062, below the viewport | Outside viewport |
| Corrected after focus | Open | 1478 | 1302–1444 | 13.95 dp |
| Corrected after native editor wrapping | Open | 1386 | 1210–1352 | 13.95 dp |
| Corrected after Back from either Attachments or Stickers | Closed | 2146 | 1970–2112 | 13.95 dp |
| Corrected after tapping the editor on either return | Open | 1386 | 1210–1352 | 13.95 dp |

The wrapped draft remained exact across both Back paths and another keyboard
dismissal and reopening. Android returned with the keyboard closed. The
short-history baseline also kept the newest bubble visible during focus, with
a 14.36 dp gap. That narrower baseline started with all content in the viewport.
The extended replay also passed on the final app build with the public
composed-icon capability query (APK SHA-256
`8b527d08f61dc129a6aef048265c4e5991f0310a7c681206e5091448da21fb69`).

`NativelyScrollView` owns the Android prepared-range gate. A logical prepared
bound of 100.75 rounds to the last physical pixel, 101. The old forward
comparison treated that terminal pixel as pending even after it became visible.
On a subsequent shrink, `followEndIfNeeded` interpreted the pending offset as
explicit intent and preserved the stale position. The correction compares the
prepared bound and terminal offset in the same physical pixel units.
`lastPreparedPixelFollowsTheEndThroughViewportResize` failed with 101 where
the resized viewport required 121, then passed with the correction.
`unpreparedTerminalPixelWaitsUntilTheRangeCoversIt` covers a horizontal list
at density 2.4375. A prepared bound that rounds to pixel 100 holds an actual
request for 101 until the range update covers that pixel. `NativelyScrollbarTest`
and `NativelyNestedScrollTest` passed all 18 tests.

Dart owns declared content, layout and lazy range preparation. Natively maps
that range to native pixel coordinates. The platform retains the live scroll
and IME interaction. The existing native prepared gate and end follower provide
the entire correction.

### iOS 26.4

The [application driver](ComposerReturnUITests.swift) checks the actual message
and timestamp frames against the visible history viewport. On the repeat run,
toolbar Back and a completed edge swipe from both Attachments and Stickers
returned to the visible software keyboard and retained the exact draft and
interior caret. The whole newest bubble had a 14-point gap on each return. Send
kept the new bubble fully visible with a 14.67-point gap and accepted the next
keystroke. The older-reader path kept its row within one point through focus,
Attachments, Back and keyboard dismissal while the newest row stayed offscreen.
On the final build with the public composed-icon capability query, the
three-action menu opened and Voice call returned with the draft intact. A
second test on that build repeated the Stickers toolbar return with the
keyboard visible, exact draft and caret, a 14-point gap on return and a
14.67-point gap after Send. Both tests passed.

The multiline draft grew the visible editor from 48 to 68 points and kept the
newest gap at 14 points. A downward interactive dismissal drag also moved the
native list away from the end. After an ordinary upward swipe back to the end,
the 14-point gap was restored and held when a tap reopened the keyboard.
The short downward drag intended to cancel dismissal in one trial dismissed the
keyboard. That gesture supplies no fresh held-reversal acceptance.

An earlier run reached Chat and retained the draft after all four Back paths,
but the keyboard frame was below the app's screen. The Attachments toolbar
recording independently showed the software keyboard absent and the composer at
the bottom after the route settled. Later successful runs included a hittability
check on the retained editor before polling the keyboard. The specific cause of
the earlier absent keyboard is unresolved.

#### Retained evidence comparison

The six-case run that showed the keyboard missing after all four Back paths
also showed the same offscreen frame on the first composer tap in the newest
and older-reader cases, before either test entered a destination from Chat.
The frame was `(0, 1034, 440, 243)` against a 956-point window in all six cases.
In the matched Attachments toolbar logs, the failed run checked the returned
draft at 33.34 seconds and polled the offscreen keyboard through 41.46 seconds.
The successful run found the same draft at 34.39 seconds and the onscreen
keyboard at `(0, 655, 440, 243)` by 35.61 seconds. The successful driver checked
editor hittability before its keyboard poll. It issued no composer tap on the
returned page before the poll. These are observations from the two drivers,
with no isolated causal comparison.

The known route-overlap correction addresses an onscreen keyboard and stale
route geometry. The earlier offscreen symptom occurred without a Back
transition and requires evidence of the UIKit responder and keyboard lifecycle.
An offscreen XCTest keyboard element establishes absence of on-screen keyboard
paint in the recorded case. Its frame alone does not identify whether UIKit
retained the first responder or which keyboard transition it attempted.

#### Bounded replay with UIKit observations

One disposable Chat build logged the native editor's begin/end callbacks, UIKit
keyboard notifications, the host's keyboard-guide sample, route inset
publication and navigation `didShow`. The same existing iOS 26.4 simulator and
keyboard configuration were used for both tests. The control tapped the editor
and typed with the on-screen keyboard without opening a destination. It passed.
The Attachments toolbar return also passed, including the exact draft and
caret, newest-message visibility and Send.

In the Attachments run, the draft's native editor ended editing and the
keyboard hid on push. Both route insets reached zero. After UIKit accepted Back,
the same native editor became first responder again. It began editing 82 ms
after acceptance. The guide showed `(0, 611, 440, 345)` and Chat published its
345-point bottom inset 98 ms after acceptance. At navigation `didShow`, 605 ms
after acceptance, that editor was still first responder. Its composer and
history viewport had returned to their original positions.

The successful run identifies the native focus and keyboard transition before
settled geometry. The earlier failure has no corresponding responder or
notification stream. It remains unexplained. Chat's acceptance case expects
Back to return to an open, editable composer if the keyboard was open before
entering the destination. The framework's general reveal contract is different.
ADR-0023 commits the focus handoff
on coverage and allows reveal without reopening. Chat has no explicit focus
request on return. The replay supplies no evidence for adding a forced focus
request or duplicating the existing route inset refresh.

### Verification against the branch baseline

The final focused Dart run passed 141 tests. Analysis of the edited Dart files
reported no issues. A name-by-name comparison with HEAD `9f350b51281c` found
the same nine remaining root unit/mutation failures and the same 79 remaining
widget failures. Two root tests and one widget test moved from failing to passing.
The repository-wide verification command stopped at the format check on five
files with byte-identical source at HEAD and in this task's working tree. The
pipeline consequently provides no passing repository-wide result.

### Inline Text follow-up

The [owner review and follow-up measurements](INLINE_WIDGET_COMPOSITION_PROPOSAL.md#owner-review-and-follow-up-measurements)
record the iOS 26.4 mounted-label replay and the matched physical Chat
benchmark. They cover the separate inline Text proposal. The Chat composer
and navigation results above retain their original scope.

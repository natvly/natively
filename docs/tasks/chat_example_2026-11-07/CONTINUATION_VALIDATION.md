# Chat continuation: inspected result and evidence

7 November 2026. This record supplements the consolidated [report](REPORT.md).
It does not declare full reference parity. [Framework gaps](FRAMEWORK_GAPS.md)
contains the remaining boundaries and minimal reproductions.

Current continuation: [approved focus implementation and integrated application evidence](ACKNOWLEDGED_FOCUS_VALIDATION.md).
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
  camera/microphone. Capture manifest and inspected recording contact sheet are in
  `evidence/continuation/ios-narrow/`.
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
